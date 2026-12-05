# 弾く判定のテスト(core/parry.gd、§9.5・§10・§11): 見切りと普通の境目(AC-5)・100 回同じ(AC-4)・赤は捕まらない(AC-6)・
# ずれが正の時に重なった弾を捕まえられる長さ・ずれが負でも被弾は早まらない・ずれは弾の位置を変えない(INV-3)・
# 空振りの硬直・転がりの無敵が切れた時・ヒットストップの間の押しが 1 度だけ効く・返す向き(D-3)。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const World := preload("res://core/world.gd")
const StageStore := preload("res://core/stage_store.gd")
const Parry := preload("res://core/parry.gd")
const Rng := preload("res://core/rng.gd")

const IDLE := {"move_x": 0, "move_y": 0, "jump": false, "parry": false, "roll": false}
const CX := 400.0  # 自分の足元の x。体の中心は (400, 586)
const CY := 586.0


## 広い面。自分は (400, 640) に立つ。区画は 1 つ。画面の外(x 2500)に撃たない砲台を 1 つ置き、面が済まないようにする
## (面が済むと残った弾が消えるため)。
func _world(offset: int = 0) -> World:
	var got := StageStore.from_dict({"version": 1, "id": "t", "kind": "normal", "width": 2560,
		"solids": [{"x": 0, "y": 640, "w": 2560, "h": 80}], "player_start": [CX, 640],
		"sections": [{"x0": 0, "x1": 2560, "tutorial": false, "enemies": [{"kind": "turret", "pos": [2500, 586], "pattern": "white_single_slow"}]}],
		"grade": {"par_seconds": 60, "s_multi": 0}})
	ok(got["ok"], "試験の面: %s" % [got["errors"]])
	return World.new(got["stage"], 1, offset)


func _inp(parry: bool = false, mx: int = 0, my: int = 0, roll: bool = false, jump: bool = false) -> Dictionary:
	return {"move_x": mx, "move_y": my, "jump": jump, "parry": parry, "roll": roll}


## 右から左へ 2 px/tick(240 px/秒)で来る白い弾を、体の中心から dx の所に出す。
func _shoot(w: World, dx: float, kind: String = "white") -> int:
	return w.bullets.spawn(kind, Vector2(CX + dx, CY), Vector2(-240.0, 0.0), 0)


## press_at 回目の step で押して(以後は離す)、結果を "perfect" / "normal" / "hurt" / "none" で返す。
func _result(w: World, press_at: int, steps: int = 200) -> String:
	for i in steps:
		w.step(_inp(i == press_at))
		for e: Dictionary in w.events():
			if e["type"] == "parry":
				return "perfect" if e["perfect"] else "normal"
			if e["type"] == "hurt":
				return "hurt"
	return "none"


func test_ac5_perfect_boundary() -> bool:
	# 1 回目の step で弾が 2 px 進んでから判定する。隙間 = 距離 - 24 - 8。残り 6 tick → 隙間 12 → 距離 44
	var w := _world()
	_shoot(w, 44.0 + 2.0)
	eq(_result(w, 0), "perfect", "残り PERFECT_TICKS(6)は見切り")
	w = _world()
	_shoot(w, 46.0 + 2.0)
	eq(_result(w, 0), "normal", "残り PERFECT_TICKS + 1(7)は普通")
	# 残り tick の数え方そのもの
	var b := {"touch": -1, "pos": Vector2(CX + 44.0, CY), "vel": Vector2(-240, 0), "radius": 8.0}
	eq(Parry.remain_ticks(b, Vector2(CX, CY)), 6, "隙間 12 px・2 px/tick で 6")
	b["pos"] = Vector2(CX + 44.5, CY)
	eq(Parry.remain_ticks(b, Vector2(CX, CY)), 7, "端数は切り上げ")
	b["vel"] = Vector2(240, 0)
	eq(Parry.remain_ticks(b, Vector2(CX, CY)), null, "離れていく弾は捕まえない")
	return true


func test_ac4_same_tick_same_result_100_times() -> bool:
	for press_at: int in [0, 8, 30]:
		var first := ""
		for k in 100:
			var w := _world()
			_shoot(w, 60.0)
			var r := _result(w, press_at)
			if k == 0:
				first = r
			elif r != first:
				errors.append("押す step %d の %d 回目が %s(1 回目は %s)" % [press_at, k + 1, r, first])
				break
	# 3 つの押す時機で、普通・見切り・被弾が出ていること(試験が意味を持つ)
	var got := []
	for press_at: int in [0, 8, 30]:
		var w := _world()
		_shoot(w, 60.0)
		got.append(_result(w, press_at))
	eq(got, ["normal", "perfect", "hurt"], "押す時機ごとの結果")
	return true


func test_ac6_red_never_parried() -> bool:
	var rng := Rng.new(2024)
	var parried := 0
	for k in 1000:
		var w := _world()
		var ang := rng.unit() * TAU
		var dist := 40.0 + rng.unit() * 300.0
		var speed := 60.0 + rng.unit() * 900.0
		var pos := Vector2(CX, CY) + Vector2.RIGHT.rotated(ang) * dist
		w.bullets.spawn("red", pos, (Vector2(CX, CY) - pos).normalized() * speed, 0)
		var press_at := k % 60
		for i in 90:
			w.step(_inp(i == press_at or i == press_at + 45))
			for e: Dictionary in w.events():
				if e["type"] == "parry":
					parried += 1
			if w.bullets.list.is_empty():
				break
	eq(parried, 0, "赤い弾が parry の event に入った数")
	return true


## 弾がはじめて体に重なる step(0 始まり)を、押さずに回して探す。
func _first_touch(offset: int) -> int:
	var w := _world(offset)
	_shoot(w, 80.0)
	for i in 100:
		w.step(IDLE)
		if not w.bullets.list.is_empty() and int(w.bullets.list[0]["touch"]) == 0:
			return i
	return -1


func _hurt_step(offset: int) -> int:
	var w := _world(offset)
	_shoot(w, 80.0)
	for i in 100:
		w.step(IDLE)
		if w.events().any(func(e: Dictionary) -> bool: return e["type"] == "hurt"):
			return i
	return -1


func test_positive_offset_catches_overlapped_bullet() -> bool:
	var n := 6
	var t0 := _first_touch(n)
	ok(t0 > 0, "重なる step が見つからない")
	eq(_hurt_step(0), t0 + 1, "ずれ 0 は重なった次の step で被弾")
	eq(_hurt_step(n), t0 + n + 1, "ずれ +N は重なって N+1 step 後に被弾")
	var w := _world(n)
	_shoot(w, 80.0)
	eq(_result(w, t0 + n), "perfect", "重なって N step 後の押しは捕まる(残り -N + N = 0 で見切り)")
	w = _world(n)
	_shoot(w, 80.0)
	eq(_result(w, t0 + n + 1), "hurt", "N+1 step 後の押しは被弾")
	return true


func test_negative_offset_does_not_hurt_earlier() -> bool:
	eq(_hurt_step(-10), _hurt_step(0), "ずれが負でも被弾の確定は早まらない")
	# §9.5 の式どおり、負のずれは見切りの窓を早い側へ広げる(残り 9 でも -3 なら見切り)
	var w := _world(-3)
	_shoot(w, 50.0 + 2.0)  # 残り 9
	eq(_result(w, 0), "perfect", "ずれ -3 で残り 9 は見切り")
	w = _world(0)
	_shoot(w, 50.0 + 2.0)
	eq(_result(w, 0), "normal", "ずれ 0 で残り 9 は普通")
	return true


func test_inv3_offset_does_not_move_bullets() -> bool:
	var tracks := []
	for off: int in [-10, 0, 10]:
		var w := _world(off)
		_shoot(w, 300.0)
		var t := []
		for i in 160:
			w.step(IDLE)
			t.append(var_to_str(w.bullets.list[0]["pos"]) if not w.bullets.list.is_empty() else "gone")
		tracks.append(t)
	var n := 0
	for i in 160:
		if tracks[0][i] != "gone" and tracks[2][i] != "gone":
			n += 1
			if tracks[0][i] != tracks[1][i] or tracks[1][i] != tracks[2][i]:
				errors.append("step %d で弾の位置が違う: %s" % [i, [tracks[0][i], tracks[1][i], tracks[2][i]]])
				break
	ok(n > 120,"比べた step が少ない: %d" % n)
	return true


func test_whiff_locks_parry_and_roll_but_not_walk() -> bool:
	var w := _world()
	var whiffs := 0
	for i in B.STANCE_TICKS:
		w.step(_inp(i == 0))
		whiffs += w.events().filter(func(e: Dictionary) -> bool: return e["type"] == "whiff").size()
	eq(whiffs, 1, "何も捕まえずに構えが終わると空振り")
	eq(w.player.whiff_left, B.WHIFF_TICKS, "空振りの硬直")
	w.step(_inp(true))
	eq(w.player.stance_left, 0, "硬直の間は弾けない")
	w.step(_inp(false, 0, 0, true))
	eq(w.player.roll_left, 0, "硬直の間は転がれない")
	var x := w.player.pos.x
	for i in 10:
		w.step(_inp(false, 1))
	ok(w.player.pos.x > x, "硬直の間も歩ける")
	return true


func test_roll_invuln_then_overlap_hurts_next_step() -> bool:
	# 転がり終わる位置を先に測り、そこに止まった弾を置く。転がっている間は被弾せず、無敵が切れた step で重なりを数え始める
	var dry := _world()
	var end_step := -1
	for i in 60:
		dry.step(_inp(false, 0, 0, i == 1))  # 0 回目の step で床に着く(地上でしか転がれない)
		if i > 1 and dry.player.roll_left == 0:
			end_step = i
			break
	ok(end_step == B.ROLL_TICKS + 1,"転がりの長さ: %d" % end_step)
	var w := _world()
	var x_end := dry.player.pos.x
	w.bullets.spawn("white", Vector2(x_end, CY), Vector2.ZERO, 0)
	w.bullets.spawn("white", Vector2(CX + 40.0, CY), Vector2.ZERO, 0)  # 転がりの途中で通り抜ける弾
	var hurt_at := -1
	for i in 60:
		w.step(_inp(false, 0, 0, i == 1))
		if w.events().any(func(e: Dictionary) -> bool: return e["type"] == "hurt"):
			hurt_at = i
			break
	eq(hurt_at, end_step + 1, "無敵が切れた次の step で被弾(ずれ 0)")
	return true


func test_hitstop_buffers_press_once() -> bool:
	var w := _world()
	_shoot(w, 40.0)
	w.step(_inp(true))
	ok(w.hitstop_left == B.HITSTOP_PARRY or w.hitstop_left == B.HITSTOP_PERFECT, "弾いてヒットストップ: %d" % w.hitstop_left)
	var tick := w.tick
	var stop := w.hitstop_left
	# 止めの 2 step 目で跳ぶを押して離す
	for i in stop:
		w.step(_inp(false, 0, 0, false, i == 1))
		eq(w.tick, tick, "止めの間は tick が進まない")
		eq(w.player.vel.y, 0.0, "止めの間は跳ばない")
	w.step(IDLE)
	ok(w.player.vel.y < 0.0, "止めが明けた最初の step で跳ぶ")
	var vy := w.player.vel.y
	w.step(IDLE)
	ok(w.player.vel.y > vy, "跳ぶは 1 度だけ(2 回目の上向きの力が無い)")
	return true


func test_return_directions() -> bool:
	# 普通: 撃った敵が居なければ来た向きの逆。見切り+向きの入力: その向きへ 1.5 倍・大きく・貫く
	var w := _world()
	var id := _shoot(w, 70.0)
	_result(w, 0)
	var b := w.bullets.get_by_id(id)
	eq(b["owner"], "player", "返した弾は自分の物")
	ok((b["vel"] as Vector2).is_equal_approx(Vector2(240, 0)), "普通は逆向き・同じ速さ: %s" % b["vel"])
	w = _world()
	id = _shoot(w, 44.0 + 2.0)
	w.step(_inp(true, 0, -1))
	b = w.bullets.get_by_id(id)
	ok((b["vel"] as Vector2).is_equal_approx(Vector2(0, -360)), "見切りで上へ 1.5 倍: %s" % b["vel"])
	eq(b["radius"], 8.0 * B.PERFECT_RADIUS_MUL, "見切りは大きくなる")
	eq(b["pierce"], B.PIERCE_MAX, "見切りは貫く")
	w = _world()
	id = _shoot(w, 40.0 + 2.0)  # 左を入れると自分も少し動くので、残り 4 にしておく
	w.step(_inp(true, -1, -1))
	b = w.bullets.get_by_id(id)
	ok((b["vel"] as Vector2).normalized().is_equal_approx(Vector2(-1, -1).normalized()), "斜めの向き(8 方向): %s" % b["vel"])
	return true


func test_white_and_red_together_only_white_returns() -> bool:
	var w := _world()
	var white := _shoot(w, 60.0)
	var red := w.bullets.spawn("red", Vector2(CX - 60.0, CY), Vector2(240, 0), 0)
	w.step(_inp(true))
	eq(w.bullets.get_by_id(white)["owner"], "player", "白は返る")
	eq(w.bullets.get_by_id(red)["owner"], "enemy", "赤はそのまま(§10)")
	return true
