# Phase 0 の画面: Blender で描いた自分の 待機・走る・弾く をシートから並べて動かす。L で遅れを測る画面、C でタイミング合わせ(試作)、Esc でもどる。
# --smoke: 絵のコマが進んだか → タイミング合わせの core を決めた tick の押しで回して提案を照合 → 遅れを測る画面に押しを流して数えたか
#   → タイミング合わせの画面で tick が進むか。全部通れば SMOKE_OK。
# 写し元: knock-chain の ui/main.gd(コミット 242bcba)。
extends Node2D

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Calib := preload("res://core/calib.gd")
const Sprites := preload("res://ui/sprites.gd")
const Actor := preload("res://ui/actor.gd")
const Kit := preload("res://ui/kit.gd")
const LatencyView := preload("res://ui/latency_view.gd")
const CalibView := preload("res://ui/calib_view.gd")
const FLOOR_Y := 520.0

var sheet: Dictionary = {}
var actors: Array = []
var marks_seen := 0
var page: Node = null  # 開いている画面(遅れ・タイミング合わせ)。null なら絵の画面
var _menu: Node2D


func _ready() -> void:
	_menu = Node2D.new()
	add_child(_menu)
	Kit.label(_menu, S.TITLE, Vector2(0, 70), 64)
	Kit.label(_menu, S.SUBTITLE, Vector2(0, 150), 28)
	Kit.label(_menu, S.MENU, Vector2(0, 600), 26)
	Kit.label(_menu, S.PHASE0_NOTE, Vector2(0, 660), 18, Kit.C_DIM)
	sheet = Sprites.load_sheet("player")
	if sheet.is_empty():
		Kit.label(_menu, S.SHEET_MISSING, Vector2(0, 360), 28)
	else:
		var row := [["idle", 1], ["run", 1], ["parry", 1], ["parry", -1]]
		for i in row.size():
			var x := 1280.0 * (i + 1) / (row.size() + 1)
			var a: AnimatedSprite2D = Actor.new()
			a.position = Vector2(x, FLOOR_Y)
			_menu.add_child(a)
			a.setup(sheet, row[i][0], row[i][1])
			if row[i][0] == "parry":  # 弾くは繰り返さない動きなので、終わったら最初から
				a.animation_finished.connect(func() -> void: a.stop(); a.play("parry"))
			a.mark.connect(func(_m: String) -> void: marks_seen += 1)
			actors.append(a)
			var text: String = S.ANIM_LABELS[row[i][0]] + (S.LEFT if row[i][1] < 0 else "")
			Kit.label(_menu, text, Vector2(x - 640, FLOOR_Y + 24), 22)
	if "--smoke" in OS.get_cmdline_user_args() or "--smoke" in OS.get_cmdline_args():
		get_tree().create_timer(B.SMOKE_SECONDS).timeout.connect(_smoke)


func _draw() -> void:
	if page == null:
		draw_line(Vector2(80, FLOOR_Y), Vector2(1200, FLOOR_Y), Kit.C_FLOOR, 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if page != null:
		if event.is_action_pressed("pause"):
			close_page()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_L:
			open_page(LatencyView)
		elif event.physical_keycode == KEY_C:
			open_page(CalibView)


func open_page(script: GDScript) -> Node:
	page = script.new()
	page.sheet = sheet
	add_child(page)
	_menu.visible = false
	queue_redraw()
	return page


func close_page() -> void:
	page.queue_free()
	page = null
	_menu.visible = true
	queue_redraw()


# ---------- --smoke ----------

func _smoke() -> void:
	var moved := actors.filter(func(a: AnimatedSprite2D) -> bool: return a.frames_seen > 0).size()
	var sheet_ok := not actors.is_empty() and moved == actors.size()
	print("SMOKE actors=%d moved=%d marks=%d" % [actors.size(), moved, marks_seen])
	var calib_ok := _smoke_calib()
	var view: Node = open_page(LatencyView)
	var start := Time.get_ticks_msec()
	var frames := 0
	while Time.get_ticks_msec() - start < B.SMOKE_LATENCY_SECONDS * 1000.0:
		if frames % B.SMOKE_PRESS_EVERY == 0:
			_smoke_press(true)
		elif frames % B.SMOKE_PRESS_EVERY == 1:
			_smoke_press(false)
		await get_tree().process_frame
		frames += 1
	# 窓なし(headless)では描かないので frame_post_draw が来ず、標本は 0 のまま。その時は押しを数えたことだけを見る
	var headless := DisplayServer.get_name() == "headless"
	print("SMOKE latency frames=%d presses=%d samples=%d display=%s" % [frames, view.presses, view.lat.size(), DisplayServer.get_name()])
	var lat_ok: bool = view.presses > 0 and (headless or view.lat.size() > 0)
	close_page()
	# タイミング合わせの画面も開き、経った時間ぶん tick が進むことを見る
	view = open_page(CalibView)
	await get_tree().create_timer(B.SMOKE_LATENCY_SECONDS).timeout
	var calib_tick: int = view.calib.tick
	print("SMOKE calib_view tick=%d" % calib_tick)
	var view_ok := calib_tick > 0
	var all_ok := sheet_ok and calib_ok and lat_ok and view_ok
	if all_ok:
		print("SMOKE_OK")
	get_tree().quit(0 if all_ok else 1)


func _smoke_press(down: bool) -> void:
	var e := InputEventAction.new()
	e.action = "parry"
	e.pressed = down
	Input.parse_input_event(e)


# 弾が届く 2 tick 後に毎回押すと、差は全部 +2、提案も +2 になる。
func _smoke_calib() -> bool:
	var c := Calib.new()
	var contacts: Array = []
	for k in B.CALIB_COUNT:
		contacts.append(B.CALIB_LEAD + k * B.CALIB_INTERVAL + B.CALIB_TRAVEL)
	while not c.done:
		if c.tick in contacts.map(func(t: int) -> int: return t + 2):
			c.press()
		c.step()
	print("SMOKE calib diffs=%s suggest=%s" % [c.diffs, c.result()])
	return c.result() == 2 and c.valid_diffs().size() == B.CALIB_COUNT - B.CALIB_SKIP
