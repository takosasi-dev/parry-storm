# 面と自分の動きのテスト(core/world.gd・player.gd): bot が 1-1 の区画 1〜3 を通す・見切りで砲台 2 つを 1 発で落とす(AC-8)・
# 同じ記録で snapshot が毎回同じ(INV-1)・区画を済ませるまで先へ進めない(D-10)・区画 3 で赤と白が同時に届かない・
# 跳ぶ高さが押す長さで変わる(FR-1)・転がりの待ち(FR-2)・弾の上限(INV-5)・ヒットストップの長さ。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const World := preload("res://core/world.gd")
const StageStore := preload("res://core/stage_store.gd")
const Parry := preload("res://core/parry.gd")
const Bot := preload("res://tests/bot.gd")

const IDLE := {"move_x": 0, "move_y": 0, "jump": false, "parry": false, "roll": false}


func _stage() -> Dictionary:
	var got := StageStore.load_stage(1, 1)
	ok(got["ok"], "1-1 を読めない: %s" % [got["errors"]])
	return got["stage"]


func test_bot_clears_all_sections() -> bool:
	var w := World.new(_stage(), 1, 0)
	var bot := Bot.new()
	var r := bot.play(w, B.SMOKE_MAX_TICKS)
	var ev: Array = r["events"]
	var n: int = w.sections.size()
	eq(w.state(), "cleared", "最後の区画まで済む(%d step)" % r["steps"])
	eq(Bot.count(ev, "section_clear"), n, "区画が済んだ数")
	eq(ev.filter(func(e: Dictionary) -> bool: return e["type"] == "section_clear").map(func(e: Dictionary) -> int: return e["index"]), range(n), "区画は順に済む")
	ok(ev.any(func(e: Dictionary) -> bool: return e["type"] == "parry" and not e["perfect"]), "普通で返した")
	ok(Bot.count(ev, "roll") >= 1, "赤を転がって避けた")
	eq(Bot.count(ev, "hurt"), 0, "bot は被弾しない")
	for e: Dictionary in ev:
		if e["type"] == "parry":
			for id: int in e["bullet_ids"]:
				if bot.kinds[id] == "red":
					errors.append("赤い弾 %d を弾いた" % id)
	return true


func test_ac8_perfect_forward_kills_two_turrets() -> bool:
	var w := World.new(_stage(), 1, 0)
	var r := Bot.new().play(w, B.SMOKE_MAX_TICKS)
	var ev: Array = r["events"]
	var multi := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "multi_kill")
	eq(multi.map(func(e: Dictionary) -> int: return e["count"]), [2], "multi_kill {count: 2} が 1 回")
	# 2 体を倒したのは見切りで右へ返した弾
	var perfect := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "parry" and e["perfect"] and e["dir"] == Vector2i(1, 0))
	ok(not perfect.is_empty(), "見切りで前(右)へ返した")
	if not multi.is_empty() and not perfect.is_empty():
		ok(multi[0]["bullet"] in perfect[0]["bullet_ids"], "まとめた弾は、最初に見切りで前へ返した弾")
		ok(perfect[0]["pos"].x >= 1280.0 and perfect[0]["pos"].x < 2560.0, "区画 2 の中で返した: %s" % perfect[0]["pos"])
	# 記録を流し直しても同じ
	var again := Bot.replay(World.new(_stage(), 1, 0), r["record"])
	eq(again["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "multi_kill").size(), 1, "記録の再生でも multi_kill")
	return true


func test_inv1_same_record_same_snapshots() -> bool:
	var rec: Array = Bot.new().play(World.new(_stage(), 1, 0), B.SMOKE_MAX_TICKS)["record"]
	var a := Bot.replay(World.new(_stage(), 1, 0), rec)
	var b := Bot.replay(World.new(_stage(), 1, 0), rec)
	eq(a["snapshots"].size(), rec.size(), "step ごとの snapshot")
	ok(a["snapshots"] == b["snapshots"], "同じ面・同じ種・同じ入力で snapshot が全部同じ")
	ok(var_to_str(a["events"]) == var_to_str(b["events"]), "events も同じ")
	return true


## 返した弾 1 発を砲台 2(区画 2、x 2280)の手前に置いて 1 step 回し、当たった敵の id を返す。
func _hits_from_section(section: int) -> Array:
	var w := World.new(_stage(), 1, 0)
	w.enemies[0]["hp"] = 0  # 区画 1 は済んだ(壁は区画 2 の右端へ)
	w.cleared = 1
	var id := w.bullets.spawn("white", Vector2(2266, 586), Vector2(240, 0), 1, section)
	var b := w.bullets.get_by_id(id)
	b["owner"] = "player"
	b["pierce"] = 1
	w.camera_x = 1280.0  # 弾が画面の外で消えないように(step の頭のカメラで消す範囲を決める)
	w.step(IDLE)
	return w.events().filter(func(e: Dictionary) -> bool: return e["type"] == "return_hit").map(func(e: Dictionary) -> int: return e["enemy"])


func test_returned_bullet_does_not_hit_later_section() -> bool:
	# 区画 1 の砲台が倒れた後に飛んでいた弾を普通で返すと、来た向きの逆(右)へ飛ぶ(FR-5)。区画 2 の砲台を先に落とさない
	eq(_hits_from_section(0), [], "区画 1 の敵が撃った弾は、区画 2 の砲台に当たらない")
	eq(_hits_from_section(1), [2], "区画 2 の敵が撃った弾は当たる")
	return true


func test_gate_blocks_until_section_clear() -> bool:
	var w := World.new(_stage(), 1, 0)
	for i in 600:  # 5 秒右へ走るだけ(弾かない)
		w.step({"move_x": 1, "move_y": 0, "jump": false, "parry": false, "roll": false})
	ok(w.player.pos.x <= 1280.0 - B.PLAYER_HALF_W + 0.01, "区画 1 の壁で止まる: %f" % w.player.pos.x)
	eq(w.camera_x, 0.0, "カメラは区画 1 の外を映さない")
	eq(w.cleared, 0, "区画 1 は済んでいない")
	ok(w.player.hp == B.PLAYER_HP, "tutorial の区画では体力が減らない")
	return true


func test_section3_red_and_white_never_arrive_together() -> bool:
	# (a) 詰まない: 1-1 の区画 1〜3 の敵は全部、白を撃つ(普通で返せば自分の弾で倒せる)
	for sec: Dictionary in _stage()["sections"].slice(0, 3):
		for en: Dictionary in sec["enemies"]:
			var k: Variant = en["pattern_data"]["bullet"]
			ok((k is Array and "white" in k) or k == "white", "白を撃たない敵がいる: %s" % en["pattern"])
	# (b) 区画 3 で、赤と白が同時に輪の中に入らない(bot が遊ぶ間ずっと見る)
	var w := World.new(_stage(), 1, 0)
	var bot := Bot.new()
	var both := 0
	var reds := 0
	for i in B.SMOKE_MAX_TICKS:
		if w.cleared > 2:
			break
		w.step(bot.decide(w))
		var c := w.player.center()
		var near := w.bullets.list.filter(func(b: Dictionary) -> bool: return b["owner"] == "enemy" and c.distance_to(b["pos"]) <= B.PARRY_RADIUS)
		var kinds := near.map(func(b: Dictionary) -> String: return b["kind"])
		if "red" in kinds:
			reds += 1
		if "red" in kinds and "white" in kinds:
			both += 1
	ok(reds > 0, "区画 3 で赤が来た")
	eq(both, 0, "赤と白が同時に輪の中にいた step の数")
	return true


func _jump_height(hold_ticks: int) -> float:
	var w := World.new(_stage(), 1, 0)
	w.step(IDLE)
	var y0 := w.player.pos.y
	var top := y0
	for i in 120:
		w.step({"move_x": 0, "move_y": 0, "jump": i < hold_ticks, "parry": false, "roll": false})
		top = minf(top, w.player.pos.y)
	return y0 - top


func test_jump_height_depends_on_hold() -> bool:
	var tap := _jump_height(2)
	var full := _jump_height(60)
	ok(tap > 10.0 and full > tap * 2.0, "短く押すと低く、長く押すと高い: %.1f / %.1f px" % [tap, full])
	return true


func test_roll_cooldown() -> bool:
	var w := World.new(_stage(), 1, 0)
	w.step(IDLE)
	var rolls := 0
	for i in B.ROLL_TICKS + B.ROLL_COOLDOWN + 10:  # 押しっぱなしにはせず、毎 tick 押し直す
		w.step({"move_x": 0, "move_y": 0, "jump": false, "parry": false, "roll": i % 2 == 0})
		rolls += Bot.count(w.events(), "roll")
		if i == 2:
			ok(w.player.is_invulnerable(), "転がりの間は無敵")
	eq(rolls, 2, "転がって、待ちが明けるまで次は出ない")
	return true


func test_inv5_bullet_cap() -> bool:
	var w := World.new(_stage(), 1, 0)
	var last := 0
	for i in B.MAX_BULLETS + 5:
		last = w.bullets.spawn("white", Vector2(600, 300), Vector2.ZERO, 0)
	eq(w.bullets.list.size(), B.MAX_BULLETS, "上限で止まる")
	eq(last, -1, "上限を超える分は出ない")
	return true


func test_hitstop_lengths() -> bool:
	var w := World.new(_stage(), 1, 0)
	w.hitstop(B.HITSTOP_PERFECT + B.HITSTOP_PER_KILL * 10)
	eq(w.hitstop_left, B.HITSTOP_MAX, "上限 14")
	# 見切りで 2 体: 6 → 8(まとめ 1 体ごと +2)
	var r := Bot.new().play(World.new(_stage(), 1, 0), B.SMOKE_MAX_TICKS)
	var w2 := World.new(_stage(), 1, 0)
	var seen := []
	for inp: Dictionary in r["record"]:
		w2.step(inp)
		if w2.events().any(func(e: Dictionary) -> bool: return e["type"] == "multi_kill"):
			seen.append(w2.hitstop_left)
	eq(seen, [B.HITSTOP_PERFECT + B.HITSTOP_PER_KILL], "2 体目を倒した時の止め")
	return true
