# Phase 2 の画面: 起動すると 1-1(区画 1〜9)を遊ぶ。L で遅れを測る画面、C でタイミング合わせ(Phase 0 のまま)、Esc で面へもどる。
# 起動引数: --offset=N(判定のずれ、-10〜10 tick)・--shake=0|0.5|1(揺れ)・--flash=0|1(白い光)。設定の画面は Phase 3。
# --smoke: 面の画面が進む → 1-1 を bot で通して events を数える → わざと倒れて戻る走り → 弾 300 発の step の時間 → タイミング合わせ
#   → 遅れを測る画面。全部通れば SMOKE_OK。
extends Node2D

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Calib := preload("res://core/calib.gd")
const World := preload("res://core/world.gd")
const StageStore := preload("res://core/stage_store.gd")
const Sprites := preload("res://ui/sprites.gd")
const Kit := preload("res://ui/kit.gd")
const StageView := preload("res://ui/stage_view.gd")
const LatencyView := preload("res://ui/latency_view.gd")
const CalibView := preload("res://ui/calib_view.gd")
const Bot := preload("res://tests/bot.gd")
const Kinds := preload("res://core/enemy_kinds.gd")

var sheet: Dictionary = {}
var stage_view: Node2D = null
var page: Node = null  # 開いている画面(遅れ・タイミング合わせ)。null なら面


func _ready() -> void:
	sheet = Sprites.load_sheet("player")
	var got := StageStore.load_stage(1, 1)
	if not got["ok"]:
		Kit.label(self, S.STAGE_ERROR + ", ".join(got["errors"]), Vector2(0, 340), 22)
	else:
		stage_view = StageView.new()
		stage_view.stage = got["stage"]
		stage_view.sheet = sheet
		stage_view.offset = clampi(int(arg("offset", str(B.OFFSET_DEFAULT))), B.OFFSET_MIN, B.OFFSET_MAX)
		stage_view.fx.shake_scale = clampf(float(arg("shake", "1")), 0.0, 1.0)
		stage_view.fx.flash_on = arg("flash", "1") != "0"
		add_child(stage_view)
	if has_arg("--smoke"):
		get_tree().create_timer(B.SMOKE_SECONDS).timeout.connect(_smoke)


static func _args() -> Array:
	return Array(OS.get_cmdline_user_args()) + Array(OS.get_cmdline_args())


static func has_arg(a: String) -> bool:
	return a in _args()


## --name=値 の値。無ければ fallback。
static func arg(arg_name: String, fallback: String) -> String:
	for a: String in _args():
		if a.begins_with("--%s=" % arg_name):
			return a.split("=", true, 1)[1]
	return fallback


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
	if stage_view != null:  # 面は止めて隠す
		stage_view.process_mode = Node.PROCESS_MODE_DISABLED
		stage_view.visible = false
	add_child(page)
	return page


func close_page() -> void:
	page.queue_free()
	page = null
	if stage_view != null:
		stage_view.process_mode = Node.PROCESS_MODE_INHERIT
		stage_view.visible = true


# ---------- --smoke ----------

func _smoke() -> void:
	var view_ok: bool = stage_view != null and stage_view.steps_done > 0
	var actor_frames: int = stage_view._actor.frames_seen if view_ok and stage_view._actor != null else 0
	if stage_view != null:  # 起動引数を読めたか(--offset・--shake・--flash)
		print("SMOKE args offset=%d shake=%.1f flash=%s" % [stage_view.offset, stage_view.fx.shake_scale, stage_view.fx.flash_on])
	print("SMOKE stage_view steps=%d actor_frames=%d" % [stage_view.steps_done if view_ok else 0, actor_frames])
	var play_ok := _smoke_play()
	var fail_ok := _smoke_fail()
	var b := Bot.bench(B.BENCH_BULLETS, B.BENCH_STEPS)
	print("SMOKE bench bullets=%d steps=%d median_us=%d max_us=%d(書き出した exe で測った値)" % [b["bullets"], b["steps"], b["median_us"], b["max_us"]])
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
	view = open_page(CalibView)
	await get_tree().create_timer(B.SMOKE_LATENCY_SECONDS).timeout
	print("SMOKE calib_view tick=%d" % view.calib.tick)
	var calib_view_ok: bool = view.calib.tick > 0
	close_page()
	var all_ok: bool = view_ok and actor_frames > 0 and play_ok and fail_ok and calib_ok and lat_ok and calib_view_ok
	if all_ok:
		print("SMOKE_OK")
	get_tree().quit(0 if all_ok else 1)


## 1-1 を bot で通し、出るはずの events を数える(見切り・普通・まとめ 2・区画が全部済む・転がる・赤を弾いていない・
## 7 種の敵を全部倒す・盾で返されて打ち合い・評価 S)。
func _smoke_play() -> bool:
	var got := StageStore.load_stage(1, 1)
	if not got["ok"]:
		print("SMOKE play 面を読めない %s" % [got["errors"]])
		return false
	var w := World.new(got["stage"], 1, 0)
	var bot := Bot.new()
	var r := bot.play(w, B.SMOKE_MAX_TICKS)
	var ev: Array = r["events"]
	var perfect := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "parry" and e["perfect"]).size()
	var normal := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "parry" and not e["perfect"]).size()
	var multi2 := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "multi_kill" and e["count"] == 2).size()
	var red := 0
	for e: Dictionary in ev:
		if e["type"] == "parry":
			for id: int in e["bullet_ids"]:
				if bot.kinds.get(id, "") == "red":
					red += 1
	var killed := {}
	for e: Dictionary in ev:
		if e["type"] == "return_hit" and e["killed"]:
			killed[e["kind"]] = true
	var clear := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "stage_clear")
	var grade: String = clear[0]["grade"] if clear.size() == 1 else "-"
	var clears := Bot.count(ev, "section_clear")
	var rolls := Bot.count(ev, "roll")
	print("SMOKE play steps=%d state=%s parry=%d perfect=%d multi_kill2=%d section_clear=%d/%d roll=%d hurt=%d whiff=%d red_parried=%d" % [
		r["steps"], w.state(), normal, perfect, multi2, clears, w.sections.size(), rolls, Bot.count(ev, "hurt"), Bot.count(ev, "whiff"), red])
	print("SMOKE play killed=%s shield=%d rally=%d checkpoint=%d grade=%s" % [
		",".join(killed.keys()), Bot.count(ev, "shield"), Bot.count(ev, "rally"), Bot.count(ev, "checkpoint"), grade])
	return (w.state() == "cleared" and perfect >= 1 and normal >= 1 and multi2 >= 1 and clears == w.sections.size()
		and rolls >= 1 and red == 0 and Kinds.KINDS.all(func(k: String) -> bool: return killed.has(k))
		and Bot.count(ev, "shield") >= 1 and Bot.count(ev, "rally") >= 1 and grade == "S")


## わざと倒れて戻る走り: 区画 4(体力が減る)で何もせず 5 回被弾 → 毎回 HURT_FREEZE_TICKS の間 tick が止まる → 区画 4 の入口からやり直し
## → 最後まで済んで評価 C。
func _smoke_fail() -> bool:
	var w := World.new(StageStore.load_stage(1, 1)["stage"], 1, 0)
	var bot := Bot.new()
	bot.passive = true
	var ev: Array = []
	var frozen := 0  # 被弾の後、tick が進まなかった step の数
	for i in B.SMOKE_MAX_TICKS:
		if w.all_cleared():
			break
		var t := w.tick
		var in_freeze := w.freeze_left > 0
		w.step(bot.decide(w))
		if in_freeze and w.tick == t:
			frozen += 1
		ev.append_array(w.events())
		if bot.passive and w.events().any(func(e: Dictionary) -> bool: return e["type"] == "respawn"):
			bot.passive = false
	var hurts := Bot.count(ev, "hurt")
	print("SMOKE fail hurt=%d frozen_steps=%d respawn=%d hp=%d state=%s grade=%s" % [hurts, frozen, Bot.count(ev, "respawn"), w.player.hp, w.state(), w.grade])
	return hurts >= B.PLAYER_HP and frozen >= hurts * B.HURT_FREEZE_TICKS and Bot.count(ev, "respawn") == 1 and w.state() == "cleared" and w.grade == "C"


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
		contacts.append(B.CALIB_LEAD + k * B.CALIB_INTERVAL + B.CALIB_TRAVEL + 2)
	while not c.done:
		if c.tick in contacts:
			c.press()
		c.step()
	print("SMOKE calib diffs=%s suggest=%s" % [c.diffs, c.result()])
	return c.result() == 2 and c.valid_diffs().size() == B.CALIB_COUNT - B.CALIB_SKIP
