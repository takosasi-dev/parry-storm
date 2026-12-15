# 演出と画面のテスト(窓なし): 揺れ 0 でカメラが動かない・光を切ったら白を重ねない(共通 §4)・同じ音を同じフレームに重ねない・
# 面の画面が経った時間ぶん step する(1 フレームの上限つき)・そのフレームに押して離した押しを最初の tick に渡す・揺れ 0 と光なしでも被弾の止めと囲み(AC-9・INV-6)。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const Fx := preload("res://ui/fx.gd")
const Sfx := preload("res://audio/sfx.gd")
const StageView := preload("res://ui/stage_view.gd")
const StageStore := preload("res://core/stage_store.gd")
const Sprites := preload("res://ui/sprites.gd")

const HIT := {"type": "return_hit", "bullet": 1, "enemy": 1, "killed": true, "pos": Vector2(100, 100), "kind": "turret"}
const PARRY := {"type": "parry", "bullet_ids": [1], "perfect": true, "dir": Vector2i(1, 0), "pos": Vector2(50, 50)}
const HURT := {"type": "hurt", "bullet": 2, "hp": 5, "pos": Vector2(50, 50), "kind": "white"}


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## 無敵の点滅は 1 秒に 3 回より少なく、暗い側も半分より濃い(光に弱い人向け。0.5.1 までは約 6 回・0.35)。
func test_invuln_blink_is_slow_and_soft() -> bool:
	ok(1000.0 / (2.0 * B.BLINK_MS) < 3.0, "1 秒の点滅の回数 %.2f" % (1000.0 / (2.0 * B.BLINK_MS)))
	ok(B.BLINK_ALPHA >= 0.5, "暗い側の濃さ %.2f" % B.BLINK_ALPHA)
	return true


func test_shake_zero_never_moves_camera() -> bool:
	var fx := Fx.new()
	fx.shake_scale = 0.0
	var moved := 0
	for e: Dictionary in [PARRY, HIT, HURT]:
		fx.on_event(e, 1000)
	for t in range(1000, 1000 + B.SHAKE_MS + 20, 3):
		if fx.shake_offset(t) != Vector2.ZERO:
			moved += 1
	eq(moved, 0, "揺れ 0 でずれた時刻の数")
	fx.shake_scale = 1.0
	fx.on_event(HURT, 2000)
	ok(fx.shake_offset(2010) != Vector2.ZERO, "揺れ 1 なら揺れる")
	return true


func test_flash_off_never_overlays() -> bool:
	var fx := Fx.new()
	fx.flash_on = false
	fx.on_event(HIT, 1000)
	var lit := 0
	for f: Dictionary in fx.flashes:
		for t in range(1000, 1000 + B.FLASH_MS, 5):
			if fx.flash_alpha(f, t) > 0.0:
				lit += 1
	eq(lit, 0, "光を切ったら白く塗らない")
	fx.flash_on = true
	ok(fx.flash_alpha(fx.flashes[0], 1010) > 0.0, "光が入っていれば塗る")
	return true


func test_multi_kill_popup_replaced() -> bool:
	var fx := Fx.new()
	fx.on_event({"type": "multi_kill", "count": 2, "bullet": 7, "pos": Vector2.ZERO}, 0)
	fx.on_event({"type": "multi_kill", "count": 3, "bullet": 7, "pos": Vector2.ZERO}, 10)
	eq(fx.popups.size(), 1, "同じ弾のまとめの数は 1 か所")
	ok(fx.popups[0]["text"].begins_with("3"), "新しい数: " + fx.popups[0]["text"])
	return true


func test_sfx_no_double_in_same_frame() -> bool:
	var s: Node = Sfx.new()
	_root().add_child(s)
	ok(s.has_sound("parry") and s.has_sound("multi"), "音のファイルを読めた")
	s.play("parry")
	s.play("parry")
	s.play("kill")
	eq(s.played, 2, "同じフレームの同じ音は 1 回")
	eq(s.skipped, 1, "重ねなかった数")
	s.free()
	return true


func _view() -> Node2D:
	var v: Node2D = StageView.new()
	v.stage = StageStore.load_stage(1, 1)["stage"]
	v.sheet = Sprites.load_sheet("player")
	v.fx.shake_scale = 0.0
	_root().add_child(v)
	return v


func test_stage_view_steps_by_time_with_cap() -> bool:
	var v := _view()
	v._process(0.5)  # 60 tick ぶん。1 フレームの上限で切る
	eq(v.steps_done, B.MAX_STEPS_PER_FRAME, "1 フレームの上限")
	v._process(1.0 / 60.0)
	eq(v.steps_done, B.MAX_STEPS_PER_FRAME + 2, "1/60 秒で 2 tick")
	eq(v.frame_shake, Vector2.ZERO, "揺れ 0")
	eq(v.to_screen(v.world.player.pos).x, v.world.player.pos.x - v.world.camera_x, "揺れ 0 なら画面の位置は世界の位置 - カメラ")
	v.free()
	return true


func test_short_press_reaches_first_tick() -> bool:
	var v := _view()
	v._process(1.0 / 60.0)
	var e := InputEventAction.new()
	e.action = "parry"
	e.pressed = true
	v._input(e)  # 押して、同じフレームの間に離した(Input の状態は押していない)
	v._process(1.0 / 60.0)
	ok(v.world.player.stance_left > 0 or v.world.player.whiff_left > 0, "短い押しで構えた")
	eq(v._actor.animation, &"parry", "構えると弾くの絵")
	v.free()
	return true


func test_gate_band_is_on_screen() -> bool:
	var v := _view()
	for i in 600:  # 区画 1 の壁まで走る
		v.world.step({"move_x": 1, "move_y": 0, "jump": false, "parry": false, "roll": false})
	var band: Rect2 = v.gate_screen_rect()
	ok(Rect2(0, 0, B.SCREEN_W, B.SCREEN_H).encloses(band), "壁の帯が画面の中: %s(カメラ %f)" % [band, v.world.camera_x])
	ok(band.position.x > v.to_screen(v.world.player.pos).x, "帯は自分より右")
	v.free()
	return true


func test_actor_follows_jump() -> bool:
	var v := _view()
	v._process(1.0 / 60.0)
	var e := InputEventAction.new()
	e.action = "jump"
	e.pressed = true
	v._input(e)
	v._process(1.0 / 60.0)
	ok(v.world.player.vel.y < 0.0, "跳んだ")
	eq(v._actor.animation, &"jump", "跳ぶの絵")
	eq(v._actor.frame, 0, "上っている間は 1 コマ目")
	v.free()
	return true


func test_actor_follows_roll() -> bool:
	var v := _view()
	v._process(1.0 / 60.0)
	var e := InputEventAction.new()
	e.action = "roll"
	e.pressed = true
	v._input(e)
	v._process(1.0 / 60.0)
	ok(v.world.player.roll_left > 0, "転がった")
	eq(v._actor.animation, &"roll", "転がるの絵")
	ok(v._actor.speed_scale > 1.0, "転がるの絵を ROLL_TICKS に合わせて速める: %f" % v._actor.speed_scale)
	v.free()
	return true


## AC-9・INV-6: 揺れ 0・白い光なしでも、被弾の後 HURT_FREEZE_TICKS の間 core の tick が進まず、当たった弾を囲む輪を出す。
func test_ac9_freeze_and_mark_without_shake_or_flash() -> bool:
	var v := _view()
	v.fx.flash_on = false
	v._process(1.0 / 60.0)
	var w = v.world
	var c: Vector2 = w.player.center()
	w.bullets.spawn("white", c + Vector2(30, 0), Vector2(-240, 0), 1, 0)
	var t := -1
	for i in 10:
		v._process(1.0 / 120.0)
		if w.freeze_left > 0:
			t = w.tick
			break
	ok(t >= 0, "被弾した")
	var ring: Dictionary = v.hurt_ring()
	ok(not ring.is_empty(), "揺れ 0・光なしでも囲む輪がある")
	if not ring.is_empty():
		ok(ring["center"].distance_to(v.to_screen(w.hurt_mark["pos"])) < 0.01, "輪は当たった弾の所")
	var frames := 0
	while w.freeze_left > 0 and frames < 200:
		v._process(1.0 / 120.0)
		frames += 1
		if w.freeze_left > 0:
			eq(w.tick, t, "止めの間 tick が進まない")
	eq(frames, B.HURT_FREEZE_TICKS, "止めの長さ(1 フレーム 1 tick)")
	ok(v.hurt_ring().is_empty(), "止めが明けたら輪は消える")
	eq(v.frame_shake, Vector2.ZERO, "揺れ 0 のまま")
	v.free()
	return true
