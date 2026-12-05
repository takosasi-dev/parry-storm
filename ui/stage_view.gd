# 面の画面: world を経った時間ぶん step し(1 フレームの上限は MAX_STEPS_PER_FRAME)、snapshot を描くだけ。当たりは決めない(INV-2)。
# 押した瞬間は _input で掴み、そのフレームの最初の tick に渡す(短い押しを落とさない)。events から演出(fx)と音(sfx)を出す。
# 弾は自分の絵の上に描く(§10: ずれが正の時、体に重なった弾を被弾の確定まで見せる。Q-4)。敵は形だけ(Phase 1)。
extends Node2D

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const World := preload("res://core/world.gd")
const Actor := preload("res://ui/actor.gd")
const Kit := preload("res://ui/kit.gd")
const Fx := preload("res://ui/fx.gd")
const Sfx := preload("res://audio/sfx.gd")

var stage: Dictionary = {}
var sheet: Dictionary = {}
var offset := 0
var world: World
var fx := Fx.new()
var sfx: Node
var steps_done := 0  # 回した step の数(テストと --smoke が読む)
var frame_shake := Vector2.ZERO  # このフレームの揺れ(テストが読む)
var draw_count := 0  # _draw と _draw_top が呼ばれた回数(tools/draw_check.gd が読む)
var draw_top_count := 0
var _acc := 0.0
var _edge := {"jump": false, "parry": false, "roll": false}
var _actor: AnimatedSprite2D
var _top: Node2D
var _end: Label
var _last_anim := ""


func _ready() -> void:
	sfx = Sfx.new()
	add_child(sfx)
	if not sheet.is_empty():
		_actor = Actor.new()
		add_child(_actor)
		_actor.setup(sheet, "idle", 1)
	_top = Node2D.new()  # 自分の絵の上に描く物(弾・輪・まとめの数)
	add_child(_top)
	_top.draw.connect(_draw_top)
	Kit.label(self, S.HINT, Vector2(0, 690), 15, Kit.C_DIM)
	if offset != 0:
		Kit.label(self, S.offset_note(offset), Vector2(20, 12), 18, Kit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 400.0)
	_end = Kit.label(self, S.PHASE1_END, Vector2(0, 300), 30)
	restart()


func restart() -> void:
	world = World.new(stage, 1, offset)
	_end.visible = false
	_acc = 0.0


func _input(event: InputEvent) -> void:
	for k: String in _edge:
		if event.is_action_pressed(k) and not event.is_echo():
			_edge[k] = true
	if world.all_cleared() and event.is_action_pressed("parry") and not event.is_echo():
		restart()


## 今押している状態(§9.1)。first なら、このフレームに押して離した物も押していることにする。
func held_input(first: bool) -> Dictionary:
	var inp := {
		"move_x": int(Input.is_action_pressed("move_right")) - int(Input.is_action_pressed("move_left")),
		"move_y": int(Input.is_action_pressed("aim_down")) - int(Input.is_action_pressed("aim_up")),
	}
	for k: String in _edge:
		inp[k] = Input.is_action_pressed(k) or (first and _edge[k])
	return inp


func _process(delta: float) -> void:
	_acc += delta * B.TICK_HZ
	var n := int(_acc)
	_acc -= n
	n = mini(n, B.MAX_STEPS_PER_FRAME)
	var now := Time.get_ticks_msec()
	for i in n:
		world.step(held_input(i == 0))
		steps_done += 1
		for e: Dictionary in world.events():
			fx.on_event(e, now)
			_sound(e)
	if n > 0:
		for k: String in _edge:
			_edge[k] = false
	fx.update(now)
	frame_shake = fx.shake_offset(now)
	_end.visible = world.all_cleared()
	_place_actor(now)
	queue_redraw()
	_top.queue_redraw()


func _sound(e: Dictionary) -> void:
	match e["type"]:
		"parry":
			sfx.play("perfect" if e["perfect"] else "parry")
		"whiff":
			sfx.play("whiff")
		"roll":
			sfx.play("roll")
		"hurt":
			sfx.play("hurt")
		"return_hit":
			if e["killed"]:
				sfx.play("kill")
		"multi_kill":
			sfx.play("multi", 2 * (int(e["count"]) - 2))  # 数が増えるほど音程を上げる
		"section_clear":
			sfx.play("clear")


## 世界の座標 → 画面の座標。
func to_screen(p: Vector2) -> Vector2:
	return p - Vector2(world.camera_x, 0.0) + frame_shake


func _place_actor(now: int) -> void:
	if _actor == null:
		return
	var p := world.player
	_actor.position = to_screen(p.pos)
	_actor.flip_h = p.facing < 0
	var core_anim := p.anim()
	var want := "idle"
	match core_anim:
		"roll":
			want = "roll"
		"jump", "fall":
			want = "jump"
		"run":
			want = "run"
	if not _actor.sprite_frames.has_animation(want):
		want = "idle"
	var started := core_anim == "parry" and _last_anim != "parry"
	_last_anim = core_anim
	if started:
		_play("parry")
	elif _actor.animation == "parry" and _actor.is_playing() and want in ["idle", "run"]:
		pass  # 構え(100 ms)より絵の動きが長いので、走る・待機の間は最後まで見せる
	elif want == "jump":  # 上る・頂上・落ちるの 3 コマを速さで選ぶ
		_actor.animation = "jump"
		_actor.pause()
		_actor.frame = 0 if p.vel.y < -200.0 else (1 if p.vel.y < 200.0 else 2)
	elif _actor.animation != want or not _actor.is_playing():
		_play(want)
	@warning_ignore("integer_division")
	var blink := p.invuln > 0 and (now / B.BLINK_MS) % 2 == 0
	_actor.modulate = Color(1, 1, 1, 0.35 if blink else 1.0)
	if p.whiff_left > 0:
		_actor.modulate = Color(0.6, 0.6, 0.65, _actor.modulate.a)


func _play(anim: String) -> void:
	_actor.speed_scale = 1.0
	if anim == "roll":  # 転がりの動き全体を ROLL_TICKS に合わせる
		var frames := _actor.sprite_frames.get_frame_count("roll")
		_actor.speed_scale = frames / _actor.sprite_frames.get_animation_speed("roll") / (float(B.ROLL_TICKS) / B.TICK_HZ)
	_actor.stop()
	_actor.play(anim)


## 先へ進む壁の帯(画面の座標)。壁の手前側に描く(カメラは壁の x までしか映さないので、奥側だと画面に入らない)。無ければ空。
func gate_screen_rect() -> Rect2:
	var g: Variant = world.gate_x()
	if g == null:
		return Rect2()
	return Rect2(to_screen(Vector2(float(g) - B.GATE_W, 0.0)), Vector2(B.GATE_W, B.SCREEN_H))


func _draw() -> void:
	draw_count += 1
	draw_rect(Rect2(0, 0, B.SCREEN_W, B.SCREEN_H), Kit.C_BG)
	var cam := Vector2(-world.camera_x, 0.0) + frame_shake
	for r: Rect2 in world._solids:
		draw_rect(Rect2(r.position + cam, r.size), Kit.C_SOLID)
	if world.gate_x() != null:
		draw_rect(gate_screen_rect(), Kit.C_GATE)
	var target := world.player.center()
	for e: Dictionary in world.enemies:
		if e["hp"] > 0:
			_draw_turret(self, e["pos"] + cam, float(e["radius"]), target + cam, Kit.C_ENEMY)
	var now := Time.get_ticks_msec()
	for f: Dictionary in fx.flashes:  # 倒した敵を白で塗って重ねる(光を切ると出さない)
		var a := fx.flash_alpha(f, now)
		if a > 0.0:
			_draw_turret(self, f["pos"] + cam, B.ENEMY_RADIUS[f["kind"]], target + cam, Color(Kit.C_FLASH, a))


## 砲台の形: 床まで伸びる柱・丸い胴・自分へ向く砲身。
func _draw_turret(ci: CanvasItem, c: Vector2, r: float, target: Vector2, col: Color) -> void:
	var floor_y := c.y + 54.0
	ci.draw_rect(Rect2(c.x - r * 0.35, c.y, r * 0.7, floor_y - c.y), Color(Kit.C_ENEMY_DARK, col.a))
	var aim := (target - c).normalized()
	ci.draw_line(c, c + aim * r * 1.5, col, r * 0.55)
	ci.draw_circle(c, r, col)
	ci.draw_arc(c, r, 0.0, TAU, 32, Color(Kit.C_ENEMY_DARK, col.a), 3.0)


func _draw_top() -> void:
	draw_top_count += 1
	var now := Time.get_ticks_msec()
	var p := world.player
	if p.stance_left > 0:  # 弾く輪(FR-3: 薄く)
		_top.draw_arc(to_screen(p.center()), B.PARRY_RADIUS, 0.0, TAU, 48, Color(Kit.C_RING, 0.45), 3.0)
	for s: Dictionary in fx.sparks:
		var t := float(now - int(s["at"])) / B.SPARK_MS
		var r := B.PARRY_RADIUS * (0.4 + 0.8 * t)
		var col := Kit.C_FLASH if s["perfect"] else Kit.C_RING
		_top.draw_arc(to_screen(s["pos"]), r, 0.0, TAU, 40, Color(col, 1.0 - t), 6.0 if s["perfect"] else 3.0)
	for b: Dictionary in world.bullets.list:
		_draw_bullet(b)
	for pop: Dictionary in fx.popups:
		var t := float(now - int(pop["at"])) / B.POPUP_MS
		var at := to_screen(pop["pos"]) + Vector2(-200.0, -60.0 - 40.0 * t)
		var f := ThemeDB.fallback_font
		_top.draw_string_outline(f, at, pop["text"], HORIZONTAL_ALIGNMENT_CENTER, 400.0, 44, 8, Color(Kit.C_BG, 1.0 - t))
		_top.draw_string(f, at, pop["text"], HORIZONTAL_ALIGNMENT_CENTER, 400.0, 44, Color(Kit.C_TEXT, 1.0 - t))


## 弾は形で見分ける(D-6): 白 = 丸、赤 = とげ、返した弾 = 自分の色(青緑)と尾。
func _draw_bullet(b: Dictionary) -> void:
	var c := to_screen(b["pos"])
	var r: float = b["radius"]
	var line := Kit.color("line")
	if b["owner"] == "player":
		var back: Vector2 = -(b["vel"] as Vector2).normalized()
		_top.draw_line(c, c + back * r * 4.0, Color(Kit.C_RING, 0.45), r * 1.2)
		_top.draw_circle(c, r, Kit.C_RING)
		_top.draw_arc(c, r, 0.0, TAU, 24, Kit.C_FLASH if b["perfect"] else line, 2.0)
	elif b["kind"] == "red":
		var pts := PackedVector2Array()
		for i in 16:
			pts.append(c + Vector2.RIGHT.rotated(TAU * i / 16.0) * (r * 1.35 if i % 2 == 0 else r * 0.8))
		_top.draw_colored_polygon(pts, Kit.C_RED_BULLET)
		pts.append(pts[0])
		_top.draw_polyline(pts, line, 2.0)
	else:
		_top.draw_circle(c, r, Kit.C_WHITE_BULLET)
		_top.draw_arc(c, r, 0.0, TAU, 24, line, 2.0)
