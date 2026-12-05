# Phase 2 の決まりのテスト: 重い弾(D-7・AC-7)・分かれる弾・大玉の巻き込み(FR-9)・打ち合い(D-9・FR-10)・被弾の止め(D-8・AC-9)・
# チェックポイントとやり直し(D-11)・評価(§9.9)。1-1 を bot で通すと S、わざと倒れて戻ると C。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const World := preload("res://core/world.gd")
const StageStore := preload("res://core/stage_store.gd")
const Parry := preload("res://core/parry.gd")
const Grade := preload("res://core/grade.gd")
const Bot := preload("res://tests/bot.gd")

const IDLE := {"move_x": 0, "move_y": 0, "jump": false, "parry": false, "roll": false}
const CX := 400.0
const CY := 586.0


## 敵のいない面(体力が減る区画)。自分は (400, 640) に立つ。enemies を渡せば区画に置く。
func _world(enemies: Array = []) -> World:
	var got := StageStore.from_dict({"version": 1, "id": "t", "kind": "normal", "width": 2560,
		"solids": [{"x": 0, "y": 640, "w": 2560, "h": 80}], "player_start": [CX, 640],
		"sections": [{"x0": 0, "x1": 2560, "enemies": enemies}], "grade": {"par_seconds": 60, "s_multi": 0}})
	ok(got["ok"], "試験の面: %s" % [got["errors"]])
	var w := World.new(got["stage"], 1, 0)
	w.step(IDLE)  # 床に着く
	return w


func _inp(parry: bool = false, mx: int = 0, my: int = 0) -> Dictionary:
	return {"move_x": mx, "move_y": my, "jump": false, "parry": parry, "roll": false}


## 右から 2.5 px/tick で来る弾。dx は体の中心からの距離(この後の 1 step で 2.5 px 進む)。
func _shoot(w: World, dx: float, kind: String) -> int:
	return w.bullets.spawn(kind, Vector2(CX + dx, CY), Vector2(-300.0, 0.0), 0)


func _first(w: World, type: String) -> Dictionary:
	for e: Dictionary in w.events():
		if e["type"] == type:
			return e
	return {}


# ---------- 重い弾(D-7) ----------

func test_ac7_heavy_normal_timing_hurts_and_pushes() -> bool:
	var w := _world()
	var gap := 12.0 * 2.5  # 残り 12 tick(普通の時機。輪の中)
	_shoot(w, B.BODY_RADIUS + B.BULLET_RADIUS["heavy"] + gap + 2.5, "heavy")
	w.step(_inp(true))
	var hurt := _first(w, "hurt")
	ok(not hurt.is_empty(), "重い弾を普通の時機で捕まえると hurt")
	eq(_first(w, "parry"), {}, "返していない")
	eq(w.player.hp, B.PLAYER_HP - 1, "体力が 1 減る")
	ok(w.player.vel.x < -100.0, "弾と反対(左)へ押し返される: %f" % w.player.vel.x)
	eq(w.bullets.list.size(), 0, "重い弾は消える")
	return true


func test_heavy_perfect_returns() -> bool:
	var w := _world()
	var id := _shoot(w, B.BODY_RADIUS + B.BULLET_RADIUS["heavy"] + 4 * 2.5 + 2.5, "heavy")  # 残り 4
	w.step(_inp(true))
	var p := _first(w, "parry")
	ok(not p.is_empty() and p["perfect"], "残り 4 は見切りで返る")
	eq(w.bullets.get_by_id(id)["owner"], "player", "持ち主が自分になる")
	eq(w.player.hp, B.PLAYER_HP, "体力は減らない")
	return true


# ---------- 分かれる弾・大玉(FR-9) ----------

func test_split_returns_three_spread() -> bool:
	var w := _world()
	var id := _shoot(w, 60.0, "split")
	w.step(_inp(true))
	var mine := w.bullets.list.filter(func(b: Dictionary) -> bool: return b["owner"] == "player")
	eq(mine.size(), 3, "3 つに分かれる")
	var mid: Vector2 = w.bullets.get_by_id(id)["vel"]
	var angles := mine.map(func(b: Dictionary) -> int: return roundi(rad_to_deg(mid.angle_to(b["vel"]))))
	angles.sort()
	eq(angles, [-roundi(B.SPLIT_SPREAD_DEG), 0, roundi(B.SPLIT_SPREAD_DEG)], "真ん中と左右に開く")
	ok(mine.all(func(b: Dictionary) -> bool: return b["kind"] == "white"), "分かれた弾はもう分かれない")
	# 上限の近くでは分かれる数を減らす(INV-5)
	w = _world()
	_shoot(w, 60.0, "split")
	while w.bullets.list.size() < B.MAX_BULLETS - 1:
		w.bullets.spawn("white", Vector2(2000, 100), Vector2.ZERO, 0)
	w.step(_inp(true))
	ok(w.bullets.list.size() <= B.MAX_BULLETS, "上限を超えない: %d" % w.bullets.list.size())
	return true


func test_orb_absorbs_bullets_but_red_never_parried() -> bool:
	var w := _world()
	var orb := w.bullets.spawn("orb", Vector2(800, CY), Vector2(300, 0), 0)
	var o := w.bullets.get_by_id(orb)
	o["owner"] = "player"
	var red := w.bullets.spawn("red", Vector2(830, CY), Vector2.ZERO, 0)
	var white := w.bullets.spawn("white", Vector2(830, CY - 10), Vector2.ZERO, 0)
	var far := w.bullets.spawn("white", Vector2(1200, 100), Vector2.ZERO, 0)
	var r0: float = o["radius"]
	w.step(IDLE)
	eq(w.bullets.get_by_id(red), {}, "大玉は赤も巻き込んで消す")
	eq(w.bullets.get_by_id(white), {}, "白も巻き込む")
	ok(not w.bullets.get_by_id(far).is_empty(), "離れた弾はそのまま")
	eq(o["radius"], r0 + 2 * B.ORB_GROW, "巻き込んだ数だけ大きくなる")
	ok(w.bullets.list.all(func(b: Dictionary) -> bool: return b["kind"] != "red" or b["owner"] == "enemy"), "赤の持ち主は自分にならない(INV-4)")
	return true


# ---------- 打ち合い(D-9・FR-10) ----------

## 盾持ちをその場に止め、向きを決め、撃たせない(打ち合いの決まりだけを見るため)。毎 step の前に呼ぶ。
func _hold(e: Dictionary, facing: int) -> void:
	e["pos"] = Vector2(700, 586)
	e["facing"] = facing
	e["timer"] = 0

## 盾持ち 1 体(左を向いて自分の方へ来る所)と、その前へ返した弾。
func _rally_world(level: int) -> Dictionary:
	var w := _world([{"kind": "shielder", "pos": [700, 586], "pattern": "shielder_white"}])
	var e: Dictionary = w.enemies[0]
	_hold(e, -1)
	var id := w.bullets.spawn("white", Vector2(670, CY), Vector2(-260, 0), 1)
	var b := w.bullets.get_by_id(id)
	b["owner"] = "player"
	b["vel"] = Vector2(260, 0)
	b["pierce"] = 1
	b["level"] = level
	return {"w": w, "b": b, "e": e}


func test_shield_returns_front_and_level_goes_up_on_reparry() -> bool:
	var r := _rally_world(1)
	var w: World = r["w"]
	var b: Dictionary = r["b"]
	w.step(IDLE)
	ok(not _first(w, "shield").is_empty(), "前から当たった弾を盾で返す")
	eq(b["owner"], "enemy", "持ち主が敵に戻る")
	eq(b["shooter"], r["e"]["id"], "撃った敵は盾持ち")
	eq(r["e"]["hp"], B.ENEMY_HP["shielder"], "盾で受けた時は傷が無い")
	ok((b["vel"] as Vector2).x < 0.0, "自分の方へ飛ぶ")
	# 自分がもう一度弾くと段 2。大きさ・速さは元の値と段から(積み上がらない)
	var lv := []
	for k in 3:
		for i in 200:
			_hold(r["e"], -1)
			var near: bool = w.player.center().distance_to(b["pos"]) <= B.PARRY_RADIUS
			w.step(_inp(near and w.player.stance_left == 0 and w.player.whiff_left == 0))
			var ral := _first(w, "rally")
			if not ral.is_empty():
				lv.append(ral["level"])
				var mul := Parry.level_mul(ral["level"])
				var want_speed: float = 260.0 * mul["speed"] * (B.PERFECT_SPEED_MUL if b["perfect"] else 1.0)
				ok(is_equal_approx((b["vel"] as Vector2).length(), want_speed), "段 %d の速さ: %f" % [ral["level"], (b["vel"] as Vector2).length()])
				ok(is_equal_approx(b["radius"], B.BULLET_RADIUS["white"] * mul["radius"] * (B.PERFECT_RADIUS_MUL if b["perfect"] else 1.0)),
					"段 %d の大きさ: %f" % [ral["level"], b["radius"]])
				break
		for i in 400:  # 盾持ちに届いて、また返ってくるまで
			if b["owner"] == "enemy" or w.bullets.get_by_id(b["id"]).is_empty():
				break
			_hold(r["e"], -1)
			w.step(IDLE)
	eq(lv, [2, 3, 4], "弾くたびに段が上がる")
	return true


func test_level4_pierces_shield_and_damage_is_level() -> bool:
	var r := _rally_world(B.RALLY_MAX_LEVEL)
	var w: World = r["w"]
	w.step(IDLE)
	eq(_first(w, "shield"), {}, "段 4 は盾で返されない(§10)")
	var hit := _first(w, "return_hit")
	ok(not hit.is_empty() and hit["killed"], "段 4 の弾は盾を貫いて倒す(傷 4)")
	return true


func test_shield_back_hit_damages() -> bool:
	var r := _rally_world(1)
	_hold(r["e"], 1)  # 背中を自分に向けている
	var w: World = r["w"]
	w.step(IDLE)
	eq(_first(w, "shield"), {}, "後ろからは盾で返さない")
	var hit := _first(w, "return_hit")
	ok(not hit.is_empty() and not hit["killed"], "後ろから当たる(体力 2 → 1)")
	eq(r["e"]["hp"], B.ENEMY_HP["shielder"] - 1, "傷 1")
	return true


func test_rally_hitstop_grows_with_level() -> bool:
	var stops := []
	for level: int in [1, 3]:
		var w := _world()
		var id := _shoot(w, 70.0, "white")
		var b := w.bullets.get_by_id(id)
		b["rallied"] = level > 1
		b["level"] = level - 1 if level > 1 else 1
		w.step(_inp(true))
		stops.append(w.hitstop_left)
	eq(stops, [B.HITSTOP_PARRY, B.HITSTOP_PARRY + B.RALLY_HITSTOP_STEP * 2], "段が上がるほど止めが長い")
	return true


# ---------- 被弾の止め(D-8・AC-9) ----------

func test_ac9_hurt_freezes_core_and_keeps_mark() -> bool:
	var w := _world()
	w.bullets.spawn("white", Vector2(CX + 30.0, CY), Vector2(-240, 0), 0)
	var t := -1
	for i in 20:
		w.step(IDLE)
		if not _first(w, "hurt").is_empty():
			t = w.tick
			break
	ok(t > 0, "被弾した")
	ok(not w.hurt_mark.is_empty() and w.hurt_mark["kind"] == "white", "当たった弾を囲む印が残る")
	var other := w.bullets.spawn("white", Vector2(1200, 100), Vector2(-240, 0), 0)
	var pos: Vector2 = w.bullets.get_by_id(other)["pos"]
	for i in B.HURT_FREEZE_TICKS:
		w.step(_inp(false, 1, 0))
		eq(w.tick, t, "止めの間 tick が進まない(%d 回目)" % i)
		if w.tick != t:
			break
	eq(w.bullets.get_by_id(other)["pos"], pos, "止めの間は弾も止まる")
	eq(w.hurt_mark, {}, "止めが明けたら印は消える")
	w.step(IDLE)
	eq(w.tick, t + 1, "明けたら進む")
	return true


# ---------- チェックポイントとやり直し(D-11) ----------

func _stage_1_1() -> Dictionary:
	return StageStore.load_stage(1, 1)["stage"]


func test_checkpoint_and_respawn_restores_section() -> bool:
	var w := World.new(_stage_1_1(), 1, 0)
	var bot := Bot.new()
	bot.passive = true
	var ev: Array = []
	var cps: Array = []
	var hp_at_respawn := -1
	var respawn_pos := Vector2.ZERO
	for i in B.SMOKE_MAX_TICKS:
		w.step(bot.decide(w))
		for e: Dictionary in w.events():
			if e["type"] == "checkpoint":
				cps.append(e["index"])
			if e["type"] == "respawn":
				hp_at_respawn = w.player.hp
				respawn_pos = w.player.pos
				var restored := w.enemies.filter(func(en: Dictionary) -> bool: return en["section"] == 3)
				ok(restored.all(func(en: Dictionary) -> bool: return en["hp"] == B.ENEMY_HP[en["kind"]] and en["pos"] == en["home"] and en["timer"] == 0),
					"区画 4 の敵が全部戻る")
				eq(w.bullets.list.size(), 0, "弾は消える")
		ev.append_array(w.events())
		if Bot.count(w.events(), "respawn") > 0:
			break
	eq(cps, [1, 2, 3], "区画 2・3・4 の入口でチェックポイント")
	eq(Bot.count(ev, "hurt"), B.PLAYER_HP, "体力 5 を全部失う")
	eq(w.cleared, 3, "区画 4 で倒れた")
	eq(w.checkpoint["hp"], B.PLAYER_HP, "区画 4 の入口に着いた時の体力")
	eq(hp_at_respawn, B.PLAYER_HP, "やり直しはチェックポイントの体力(チェックポイントで回復はしない)")
	eq(respawn_pos, Vector2(3840 + B.CHECKPOINT_DX, 640), "区画 4 の入口から")
	eq(w.hurts, B.PLAYER_HP, "評価の被弾はやり直しで消えない")
	return true


func test_checkpoint_does_not_heal() -> bool:
	var w := World.new(_stage_1_1(), 1, 0)
	w.cleared = 2
	w.player.hp = 2
	for e: Dictionary in w.enemies:
		if e["section"] == 2:
			e["hp"] = 0
	w.player.pos = Vector2(3200, 640)
	w.step(IDLE)
	eq(_first(w, "checkpoint")["index"], 3, "区画 3 が済むと区画 4 の入口")
	eq(w.checkpoint["hp"], 2, "体力は戻らない")
	eq(w.player.hp, 2, "今の体力もそのまま")
	return true


# ---------- 評価(§9.9) ----------

func test_grade_table() -> bool:
	eq(Grade.grade(0, 1, 1), "S", "被弾 0・まとめ足りる")
	eq(Grade.grade(0, 0, 1), "A", "被弾 0 でもまとめが足りなければ A")
	eq(Grade.grade(1, 5, 1), "A", "被弾 1")
	eq(Grade.grade(3, 5, 1), "B", "被弾 3")
	eq(Grade.grade(4, 5, 1), "C", "被弾 4")
	return true


func test_bot_run_grades_s_and_passive_run_grades_c() -> bool:
	var r := Bot.new().play(World.new(_stage_1_1(), 1, 0), B.SMOKE_MAX_TICKS)
	var clear: Array = r["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "stage_clear")
	eq(clear.size(), 1, "stage_clear が 1 回")
	if not clear.is_empty():
		eq([clear[0]["grade"], clear[0]["hurts"], clear[0]["multi"]], ["S", 0, 1], "無傷・まとめ 1 で S")
	var bot := Bot.new()
	bot.passive = true
	var w := World.new(_stage_1_1(), 1, 0)
	var r2 := bot.play(w, B.SMOKE_MAX_TICKS)
	eq(w.state(), "cleared", "倒れて戻った後に最後まで済む")
	eq(Bot.count(r2["events"], "respawn"), 1, "やり直しは 1 回")
	eq(w.grade, "C", "被弾 5 で C")
	return true


## 白と重いを同じ構えで捕まえ、重いが普通の時機なら: 被弾だけ。白は返さない(持ち主も変わらない)。
func test_heavy_and_white_same_stance_only_hurt() -> bool:
	var w := _world()
	var white := w.bullets.spawn("white", Vector2(CX - 60.0, CY), Vector2(300, 0), 0)
	_shoot(w, B.BODY_RADIUS + B.BULLET_RADIUS["heavy"] + 12 * 2.5 + 2.5, "heavy")
	w.step(_inp(true))
	ok(not _first(w, "hurt").is_empty(), "重いで被弾")
	eq(_first(w, "parry"), {}, "parry の event は出ない")
	eq(w.bullets.get_by_id(white)["owner"], "enemy", "白は返していない")
	return true


## 面が済んだら残った弾を消す(評価の後に被弾しない)。
func test_no_hurt_after_stage_clear() -> bool:
	var w := _world([{"kind": "turret", "pos": [1000, 586], "pattern": "white_single_slow"}])
	w.bullets.spawn("white", Vector2(CX + 200.0, CY), Vector2(-240, 0), 1)
	w.enemies[0]["hp"] = 0
	w.step(IDLE)
	ok(not _first(w, "stage_clear").is_empty(), "面が済んだ")
	eq(w.bullets.list.size(), 0, "残った弾は消える")
	var hurts := 0
	for i in 200:
		w.step(IDLE)
		hurts += w.events().filter(func(e: Dictionary) -> bool: return e["type"] == "hurt").size()
	eq(hurts, 0, "済んだ後に被弾しない")
	return true


## 体力 0 の tick には区画を済ませない(チェックポイントの体力に 0 を入れない)。止めの後、その区画をやり直す。
func test_hp_zero_blocks_section_clear() -> bool:
	var w := World.new(_stage_1_1(), 1, 0)
	w.cleared = 3
	w.checkpoint = {"section": 3, "pos": Vector2(3920, 640), "hp": 1}
	w.player.pos = Vector2(4400, 640)
	w.camera_x = 3840.0  # 弾が画面の外で消えないように
	w.player.hp = 1
	w.bullets.spawn("white", w.player.center() + Vector2(10, 0), Vector2(-240, 0), 4, 3)  # 重なっている弾 → 2 step 目で被弾
	w.step(IDLE)
	for e: Dictionary in w.enemies:  # 被弾する tick に、区画 4 の最後の敵も倒れる
		if e["section"] == 3:
			e["hp"] = 0
	w.step(IDLE)
	eq(w.player.hp, 0, "体力 0")
	eq(_first(w, "section_clear"), {}, "同じ tick に区画は済まない")
	for i in B.HURT_FREEZE_TICKS:
		w.step(IDLE)
	eq(w.cleared, 3, "区画 4 のまま")
	eq(w.player.hp, 1, "区画 4 の入口の体力でやり直す")
	ok(w.enemies.filter(func(e: Dictionary) -> bool: return e["section"] == 3).all(func(e: Dictionary) -> bool: return e["hp"] > 0), "区画 4 の敵が戻る")
	return true
