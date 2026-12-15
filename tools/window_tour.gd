# 窓を出す確かめの台本(窓なし・--headless では意味が無い。gd.py からは呼ばない)。本物の GPU で描いた画面を見るため。
# 画面を Movie Maker で連番の PNG と音(f.wav)に書くか(tour・ui)、実時間で 1 フレームの時間を測る(perf)。
#   godot --path <正本> --resolution 1280x720 --write-movie <置き場>/f.png --fixed-fps 60 --script res://tools/window_tour.gd -- tour
#   godot --path <正本> --resolution 960x540  --write-movie <置き場>/f.png --fixed-fps 60 --script res://tools/window_tour.gd -- ui
#   godot --path <正本> --resolution 1280x720 --script res://tools/window_tour.gd -- perf
#   godot --path <正本> --resolution 1920x1080 --script res://tools/window_tour.gd -- ui <置き場>   Movie Maker を使わず、場面ごとに窓の画面を PNG に(Movie Maker は --resolution を見ず 1280x720 で書いたため)
# 手元の保存に触らないよう、環境変数 APPDATA を別の場所へ向けて起動する(保存はさらに tour_save.json に分ける)。
# 面は bot が実時間の速さで遊ぶ(stage_view の held_input を bot の決めに差し替えた子。1 tick に 1 回決める)。
# 印字の「TOUR mark <フレーム> <名前>」で、どのコマが何の場面かが分かる。
extends SceneTree

const Bot := preload("res://tests/bot.gd")
const StageStore := preload("res://core/stage_store.gd")
const Pause := preload("res://ui/pause.gd")


class RtView extends "res://ui/stage_view.gd":
	var rt_bot: RefCounted

	func held_input(_first: bool) -> Dictionary:
		return rt_bot.decide(world)


var main: Node
var frame := 0
var shot_dir := ""  # 空でなければ、場面の印から 10 フレーム後の窓の画面を <場面>.png に書く
var _shot := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args() + PackedStringArray(["tour", ""])
	var mode: String = args[0]
	shot_dir = args[1] if args.size() > 3 else ""
	main = load("res://ui/main.tscn").instantiate()
	main.save_path = "user://tour_save.json"
	root.add_child(main)
	_run(mode)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
		frame += 1
		if _shot.has(frame):
			root.get_texture().get_image().save_png(shot_dir.path_join(_shot[frame].replace(" ", "_") + ".png"))
		# 窓から離れて自動で止まった時は閉じて続ける(台本が止まらないように)
		if not main.stack.is_empty() and main.stack.back() is Pause and main.stack.back().reason != "":
			print("TOUR focus_out_pause %d" % frame)
			main.pop()
		var v: Node = main.stage_view
		if v != null and not v.fx.flashes.is_empty():
			_mark("flash")
		if v != null and v.world.freeze_left > 0:
			_mark("freeze")


func _mark(name: String) -> void:
	print("TOUR mark %d %s" % [frame, name])
	if shot_dir != "" and name not in ["flash", "freeze"]:
		_shot[frame + 10] = name


## main.start_stage と同じ手順で、bot が実時間で遊ぶ面を始める。
func _start(area: int, number: int, passive := false) -> Node:
	var got := StageStore.load_stage(area, number)
	var v: Node2D = RtView.new()
	v.rt_bot = Bot.new()
	v.rt_bot.passive = passive
	v.stage = got["stage"]
	v.sheet = main.sheet
	v.offset = main.save.offset()
	v.finished.connect(main._on_stage_finished)
	v.pause_requested.connect(main.open_pause.bind(""))
	main.stage_at = {"area": area, "number": number}
	main._set_screen(v)
	main._apply_to_stage()
	main.bgm.play("area%d" % area)
	return v


func _run(mode: String) -> void:
	await _frames(2)
	match mode:
		"tour":
			await _tour()
		"ui":
			await _ui()
		"perf":
			await _perf()
	print("TOUR done frames=%d" % frame)
	quit(0)


func _menus(wait: int) -> void:
	_mark("title")
	await _frames(wait)
	_mark("settings")
	main.open_settings()
	await _frames(wait)
	_mark("keys")
	main.open_keys()
	await _frames(wait)
	main.pop()
	_mark("calib")
	main.open_calib()
	await _frames(wait)
	main.pop()
	main.pop()
	_mark("area_select")
	main.show_area(1)
	await _frames(wait)


func _tour() -> void:
	await _menus(30)
	# 面ごとに見る区画(0 始まり)。1-5 は敵 7 種が全部出る。ほかは大玉使い・盾持ち・重砲・狙撃手の区画
	for st: Array in [[1, 5, [0, 1, 2, 3, 4]], [2, 5, [1, 3]], [3, 5, [1, 3]], [4, 5, [1, 5]]]:
		_mark("stage %d-%d" % [st[0], st[1]])
		var v := _start(st[0], st[1], st[0] == 1)  # 1-5 は初めにわざと被弾する(止め・無敵の点滅)
		for k: int in st[2]:
			await _skip_to(v, k)
			_mark("stage %d-%d section %d" % [st[0], st[1], k])
			await _frames(180)
			v.rt_bot.passive = false
		if st[0] == 1:
			_mark("pause")
			main.open_pause("")
			await _frames(30)
			main.pop()
	for a in range(1, 5):
		_mark("boss %d-6" % a)
		var v := _start(a, 6)
		await _frames(200)
	_mark("boss 4-6 to result")
	await _skip_to(main.stage_view, 99)
	for i in 200:
		await _frames(1)
		if main.stage_view == null:
			break
	_mark("result")
	await _frames(60)


## 区画 k に着くまで 1 フレームに多く step して早送りする(bot を差す)。着いたら実時間に戻す。
func _skip_to(v: Node, k: int) -> void:
	if v.world.cleared >= k:
		return
	v.bot = v.rt_bot
	for i in 600:
		await _frames(1)
		if v.world.cleared >= k or v.world.all_cleared():
			break
	v.bot = null


func _ui() -> void:
	await _menus(20)
	_mark("stage 4-5")
	var v := _start(4, 5)
	await _skip_to(v, 1)
	await _frames(60)
	_mark("pause")
	main.open_pause("")
	await _frames(20)
	main.pop()
	_mark("boss 1-6")
	v = _start(1, 6)
	await _frames(40)
	await _skip_to(v, 99)
	for i in 200:
		await _frames(1)
		if main.stage_view == null:
			break
	_mark("result")
	await _frames(30)


## 実時間で 1 フレームの間隔と描く時間(CPU・GPU)を測る。面ごとに区画 k まで早送りしてから 12 秒。一時停止の間(窓から離れた)のフレームは数えない。
## 垂直同期が効いていれば間隔は画面の更新の周期になるので、--disable-vsync を付けて回すと描く重さが間隔に出る。
func _perf() -> void:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for st: Array in [[4, 5, 5], [4, 5, 2], [4, 6, 0], [1, 5, 1]]:
		var v := _start(st[0], st[1])
		await _skip_to(v, st[2])
		await _frames(30)  # 立ち上がりを捨てる
		var gaps: Array = []
		var cpu: Array = []
		var gpu: Array = []
		var bullets := 0
		var last := Time.get_ticks_usec()
		var t0 := last
		while Time.get_ticks_usec() - t0 < 12000000 and main.stage_view == v and not v.world.all_cleared():
			await _frames(1)
			var now := Time.get_ticks_usec()
			if main.stack.is_empty():
				gaps.append((now - last) / 1000.0)
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu())
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
				bullets = maxi(bullets, v.world.bullets.list.size())
			last = now
		print("PERF %d-%d from_section=%d frames=%d bullets_max=%d frame_ms %s cpu_draw_ms %s gpu_ms %s" % [st[0], st[1], st[2], gaps.size(), bullets,
			_stat(gaps), _stat(cpu), _stat(gpu)])


func _stat(a: Array) -> String:
	a.sort()
	return "med=%.2f p99=%.2f max=%.2f" % [a[a.size() / 2], a[int(a.size() * 0.99)], a[-1]]
