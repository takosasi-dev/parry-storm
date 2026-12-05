# タイミング合わせの画面(FR-18、設定から入る)。core/calib.gd を経った時間ぶん進め、右から体へ飛ぶ白い弾と、押したずれ・提案する判定のずれを出す。
# 終わると「このずれを使う」(押すと chose("approve", ずれ)。main が保存して効かせる)・もう一度・もどる。押しは弾くの動作(J・X・RB)。
# Phase 0 の遅れを測る画面をまとめた: 押しを受けてからそのフレームを描き終えるまで(frame_post_draw)の遅れも集めて出す(R-1 の材料。窓なしでは来ない)。
# 写し元: parry-duel の ui/calib_view.gd(コミット df8197f)の進め方と ui/debug.gd の遅れの測り方。描き方はこのゲームの物。
extends Node2D

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Calib := preload("res://core/calib.gd")
const Actor := preload("res://ui/actor.gd")
const Kit := preload("res://ui/kit.gd")
const FLOOR_Y := 520.0
const BODY := Vector2(360, 466)  # 体の中心(足元から 0.9 m 上)

signal chose(what: String, arg: Variant)

var sheet: Dictionary = {}
var current_offset := 0  # 今の判定のずれ(出すだけ)
var calib: Calib
var all_ms: Array = []  # これまでの全部の回の、数えた押しのずれ(ms)
var lat: Array = []  # 押しを受けてから描き終えるまで(ms)
var presses := 0
var use_button: Button
var again_button: Button
var _acc := 0.0
var _pending := false
var _t_input := 0
var _actor: AnimatedSprite2D
var _count: Label
var _now: Label
var _result: Label
var _total: Label
var _lat: Label
var _menu: Control


func _ready() -> void:
	RenderingServer.frame_post_draw.connect(_after_draw)
	Kit.label(self, S.CALIB_TITLE, Vector2(0, 30), 40)
	Kit.label(self, S.CALIB_GUIDE, Vector2(0, 95), 22)
	Kit.label(self, S.calib_current(current_offset), Vector2(0, 135), 18, Kit.C_DIM)
	_count = Kit.label(self, "", Vector2(60, 540), 26, Kit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 300.0)
	_now = Kit.label(self, "", Vector2(0, 540), 26)
	_result = Kit.label(self, "", Vector2(0, 580), 22)
	_total = Kit.label(self, "", Vector2(0, 615), 18, Kit.C_DIM)
	_lat = Kit.label(self, "", Vector2(0, 660), 16, Kit.C_DIM)
	Kit.label(self, S.LAT_NOTE, Vector2(0, 688), 14, Kit.C_DIM)
	if not sheet.is_empty():
		_actor = Actor.new()
		_actor.position = Vector2(BODY.x, FLOOR_Y)
		add_child(_actor)
		_actor.setup(sheet, "idle", 1)
		_actor.animation_finished.connect(func() -> void: _actor.play("idle"))
	_menu = Control.new()
	_menu.theme = Kit.theme()
	add_child(_menu)
	var box := Kit.menu(_menu, Vector2(800, 200), 420)
	use_button = Kit.button(box, "", func() -> void: chose.emit("approve", calib.result()))
	again_button = Kit.button(box, S.CALIB_AGAIN, _restart)
	Kit.button(box, S.BACK_BUTTON, func() -> void: chose.emit("back", null))
	_restart()


func _exit_tree() -> void:
	RenderingServer.frame_post_draw.disconnect(_after_draw)


func _restart() -> void:
	calib = Calib.new()
	_acc = 0.0
	_now.text = ""
	_result.text = ""
	_menu.visible = false  # 測っている間はボタンを出さない(押しが弾くのキーと重ならないように)


func focus_first() -> void:
	if _menu.visible:
		(use_button if not use_button.disabled else again_button).grab_focus()


func _input(event: InputEvent) -> void:
	if calib.done or not (event.is_action_pressed("parry") and not event.is_echo()):
		return
	calib.press()
	presses += 1
	_t_input = Time.get_ticks_usec()
	_pending = true
	if _actor != null:
		_actor.stop()
		_actor.play("parry")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		chose.emit("back", null)


## 押したフレームを描き終えた時刻(窓なしでは来ない。テストは手で呼ぶ)。
func _after_draw() -> void:
	if not _pending:
		return
	_pending = false
	lat.append(snappedf((Time.get_ticks_usec() - _t_input) / 1000.0, 0.01))
	if lat.size() > B.LAT_MAX_SAMPLES:
		lat.pop_front()


func _process(delta: float) -> void:
	_acc += delta * B.TICK_HZ
	var n := int(_acc)
	_acc -= n
	for i in mini(n, B.MAX_STEPS_PER_FRAME):
		calib.step()
		for e: Dictionary in calib.events():
			_on_event(e)
	_count.text = S.calib_count(calib.snapshot()["count"], B.CALIB_COUNT)
	if not lat.is_empty():
		_lat.text = S.lat_stats(lat.size(), Calib.median(lat), Calib.p95(lat), lat.max())
	queue_redraw()


func _on_event(e: Dictionary) -> void:
	match e["type"]:
		"calib_hit":
			_now.text = S.calib_now(e["diff"], Calib.ticks_to_ms(e["diff"]))
		"calib_done":
			var valid := calib.valid_diffs()
			var got: Variant = calib.result()
			for d: int in valid:
				all_ms.append(Calib.ticks_to_ms(d))
			var ms := valid.map(func(d: int) -> float: return Calib.ticks_to_ms(d))
			if got == null:
				_result.text = S.CALIB_FAILED
			else:
				_result.text = S.calib_result(int(Calib.median(valid)), Calib.ticks_to_ms(Calib.median(valid)), Calib.sd(ms), got)
			if not all_ms.is_empty():
				_total.text = S.calib_total(all_ms.size(), Calib.median(all_ms), Calib.sd(all_ms))
			use_button.disabled = got == null
			use_button.text = S.calib_use(got) if got != null else S.CALIB_FAILED
			_menu.visible = true
			focus_first()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Kit.color("line"))
	draw_line(Vector2(80, FLOOR_Y), Vector2(1200, FLOOR_Y), Kit.C_FLOOR, 2.0)
	draw_arc(BODY, B.BODY_RADIUS, 0.0, TAU, 48, Color(Kit.C_RING, 0.5), 2.0)
	for s: Dictionary in calib.snapshot()["shots"]:
		var c := BODY + Vector2(float(s["x"]), 0.0)
		if c.x > 1300.0:
			continue
		draw_circle(c, B.CALIB_BULLET_RADIUS, Kit.C_WHITE_BULLET)
		draw_arc(c, B.CALIB_BULLET_RADIUS, 0.0, TAU, 24, Kit.color("line"), 2.0)
