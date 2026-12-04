# タイミング合わせの画面(試作、FR-18)。core/calib.gd を経った時間ぶん進め、右から体へ飛ぶ白い弾と、押したずれ・提案する判定のずれを出す。
# 押しは弾くの動作(J・X・RB)。終わった後に押すと測り直す。何回測っても、押したずれ(ms)を足して中央値と標準偏差を出す(R-1 の材料)。
# 写し元: parry-duel の ui/calib_view.gd(コミット df8197f)の進め方。描き方はこのゲームの物。
extends Node2D

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Calib := preload("res://core/calib.gd")
const Actor := preload("res://ui/actor.gd")
const Kit := preload("res://ui/kit.gd")
const FLOOR_Y := 520.0
const BODY := Vector2(360, 466)  # 体の中心(足元から 0.9 m 上)

var sheet: Dictionary = {}
var calib: Calib
var all_ms: Array = []  # これまでの全部の回の、数えた押しのずれ(ms)
var _acc := 0.0
var _actor: AnimatedSprite2D
var _count: Label
var _now: Label
var _result: Label
var _total: Label


func _ready() -> void:
	Kit.label(self, S.CALIB_TITLE, Vector2(0, 40), 40)
	Kit.label(self, S.CALIB_GUIDE, Vector2(0, 110), 22)
	_count = Kit.label(self, "", Vector2(60, 560), 26, Kit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 300.0)
	_now = Kit.label(self, "", Vector2(0, 560), 26)
	_result = Kit.label(self, "", Vector2(0, 600), 22)
	_total = Kit.label(self, "", Vector2(0, 640), 18, Kit.C_DIM)
	Kit.label(self, S.BACK, Vector2(0, 680), 16, Kit.C_DIM)
	if not sheet.is_empty():
		_actor = Actor.new()
		_actor.position = Vector2(BODY.x, FLOOR_Y)
		add_child(_actor)
		_actor.setup(sheet, "idle", 1)
		_actor.animation_finished.connect(func() -> void: _actor.play("idle"))
	_restart()


func _restart() -> void:
	calib = Calib.new()
	_acc = 0.0
	_now.text = ""
	_result.text = ""


func _input(event: InputEvent) -> void:
	if not (event.is_action_pressed("parry") and not event.is_echo()):
		return
	if calib.done:
		_restart()
		return
	calib.press()
	if _actor != null:
		_actor.stop()
		_actor.play("parry")


func _process(delta: float) -> void:
	_acc += delta * B.TICK_HZ
	var n := int(_acc)
	_acc -= n
	for i in mini(n, B.MAX_STEPS_PER_FRAME):
		calib.step()
		for e: Dictionary in calib.events():
			_on_event(e)
	_count.text = S.calib_count(calib.snapshot()["count"], B.CALIB_COUNT)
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
				_total.text = S.calib_total(all_ms.size(), Calib.median(all_ms), Calib.sd(all_ms)) + "    " + S.CALIB_AGAIN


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
