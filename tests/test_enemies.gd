# 敵 7 種のテスト(§9.6・core/enemy_kinds.gd): 1 種だけを置いた面で、tick の単位で「この並びでこう動き、こう倒せる」を確かめる。
# 全部の敵と同梱の撃ち方で、撃つ前の予兆が TELEGRAPH_MIN_TICKS 以上続く(sniper は照準の線)。輪に入った弾は普通でも見切りでも選べる速さ。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const World := preload("res://core/world.gd")
const StageStore := preload("res://core/stage_store.gd")
const Patterns := preload("res://core/pattern_store.gd")
const Kinds := preload("res://core/enemy_kinds.gd")
const Bot := preload("res://tests/bot.gd")

const IDLE := {"move_x": 0, "move_y": 0, "jump": false, "parry": false, "roll": false}
const LIMIT := 120 * 60  # 1 種を倒すまでの打ち切り(1 分)


## 区画 1 つ(0〜1280、体力が減る)に敵 1 体。自分は (160, 640) から始め、bot は x 660 に立つ。
func _world(kind: String, pos: Vector2, pattern: String) -> World:
	var got := StageStore.from_dict({"version": 1, "id": "e", "kind": "normal", "width": 1280,
		"solids": [{"x": 0, "y": 640, "w": 1280, "h": 80}], "player_start": [160, 640],
		"sections": [{"x0": 0, "x1": 1280, "enemies": [{"kind": kind, "pos": [pos.x, pos.y], "pattern": pattern}]}],
		"grade": {"par_seconds": 60, "s_multi": 0}})
	ok(got["ok"], "試験の面: %s" % [got["errors"]])
	return World.new(got["stage"], 1, 0)


## bot で倒すまで遊ぶ。{events, steps, w}
func _play(w: World) -> Dictionary:
	var r := Bot.new().play(w, LIMIT)
	ok(w.state() == "cleared", "%s を倒せない(%d step)" % [w.enemies[0]["kind"], r["steps"]])
	eq(Bot.count(r["events"], "hurt"), 0, "%s で bot が被弾" % w.enemies[0]["kind"])
	r["w"] = w
	return r


func _hits(ev: Array) -> Array:
	return ev.filter(func(e: Dictionary) -> bool: return e["type"] == "return_hit")


## 押さずに n step 回し、毎 step の敵 0 の写しと、出た弾を返す。自分は無敵にしておく(被弾の止めで tick がずれないように)。
func _watch(w: World, n: int) -> Dictionary:
	w.player.invuln = n + 1
	var track: Array = []
	var shots: Array = []
	var seen := {}
	for i in n:
		w.step(IDLE)
		track.append(w.enemies[0].duplicate())
		for b: Dictionary in w.bullets.list:
			if not seen.has(b["id"]) and b["owner"] == "enemy":
				seen[b["id"]] = true
				shots.append({"tick": w.tick, "kind": b["kind"], "speed": (b["vel"] as Vector2).length(), "radius": b["radius"]})
	return {"track": track, "shots": shots}


func test_turret_stands_and_dies_to_one_return() -> bool:
	var w := _world("turret", Vector2(1000, 586), "white_single_slow")
	var t := _watch(w, 200)
	ok(t["track"].all(func(e: Dictionary) -> bool: return e["pos"] == Vector2(1000, 586)), "動かない")
	eq(t["shots"].map(func(s: Dictionary) -> String: return s["kind"]), ["white"], "白を撃つ")
	var r := _play(_world("turret", Vector2(1000, 586), "white_single_slow"))
	eq(_hits(r["events"]).map(func(e: Dictionary) -> bool: return e["killed"]), [true], "普通で返した 1 発で倒れる")
	return true


func test_walker_patrols_shoots_white_red_and_dies() -> bool:
	var w := _world("walker", Vector2(1000, 586), "walker_white_red")
	var t := _watch(w, 1200)
	var xs: Array = t["track"].map(func(e: Dictionary) -> float: return e["pos"].x)
	var lo: float = 1000.0 - B.PATROL["walker"]["range"]
	var hi: float = minf(1000.0 + B.PATROL["walker"]["range"], 1280.0 - B.ENEMY_RADIUS["walker"])
	ok(xs.min() >= lo - 0.01 and xs.max() <= hi + 0.01, "区画の中の範囲を往復: %.1f〜%.1f" % [xs.min(), xs.max()])
	ok(is_equal_approx(xs.min(), lo) and is_equal_approx(xs.max(), hi), "端まで歩く: %.1f〜%.1f" % [xs.min(), xs.max()])
	var d: float = absf(xs[1] - xs[0])
	ok(is_equal_approx(d, B.PATROL["walker"]["speed"] / B.TICK_HZ), "1 tick に speed / 120 歩く: %f" % d)
	var facings: Array = t["track"].map(func(e: Dictionary) -> int: return e["facing"])
	ok(facings.has(1) and facings.has(-1), "端で向きを変える")
	ok(t["track"].all(func(e: Dictionary) -> bool: return e["pos"].y == 586.0), "高さは変わらない")
	eq(t["shots"].slice(0, 4).map(func(s: Dictionary) -> String: return s["kind"]), ["white", "red", "white", "red"], "白と赤を交互に撃つ")
	var r := _play(_world("walker", Vector2(1000, 586), "walker_white_red"))
	ok(_hits(r["events"]).back()["killed"], "返した白で倒れる")
	return true


func test_heavy_gun_needs_two_perfect_returns() -> bool:
	var w := _world("heavy_gun", Vector2(1000, 580), "heavy_single")
	var t := _watch(w, 450)
	ok(t["track"].all(func(e: Dictionary) -> bool: return e["pos"] == Vector2(1000, 580)), "動かない")
	ok(t["shots"].all(func(s: Dictionary) -> bool: return s["kind"] == "heavy"), "重い弾だけ撃つ")
	var r := _play(_world("heavy_gun", Vector2(1000, 580), "heavy_single"))
	var parries: Array = r["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "parry")
	ok(not parries.is_empty() and parries.all(func(e: Dictionary) -> bool: return e["perfect"]), "返せたのは見切りだけ")
	eq(_hits(r["events"]).map(func(e: Dictionary) -> bool: return e["killed"]), [false, true], "体力 2: 2 発目で倒れる")
	return true


func test_splitter_floats_and_split_returns_three() -> bool:
	var w := _world("splitter", Vector2(1000, 440), "split_single")
	var t := _watch(w, B.BOB_TICKS)
	var ys: Array = t["track"].map(func(e: Dictionary) -> float: return e["pos"].y)
	ok(ys.max() - ys.min() > B.BOB_PX and ys.max() <= 440.0 + B.BOB_PX + 0.01 and ys.min() >= 440.0 - B.BOB_PX - 0.01,
		"宙で上下に揺れる: %.1f〜%.1f" % [ys.min(), ys.max()])
	ok(t["track"].all(func(e: Dictionary) -> bool: return e["pos"].x == 1000.0), "横には動かない")
	ok(t["shots"].all(func(s: Dictionary) -> bool: return s["kind"] == "split"), "分かれる弾を撃つ")
	# 返した 1 発が 3 つに分かれる
	var w2 := _world("splitter", Vector2(1000, 440), "split_single")
	var bot := Bot.new()
	var mine := -1
	for i in LIMIT:
		w2.step(bot.decide(w2))
		if w2.events().any(func(e: Dictionary) -> bool: return e["type"] == "parry"):
			mine = w2.bullets.list.filter(func(b: Dictionary) -> bool: return b["owner"] == "player").size()
			break
	eq(mine, 3, "返すと 3 つ")
	var r := _play(_world("splitter", Vector2(1000, 440), "split_single"))
	ok(_hits(r["events"]).back()["killed"], "分かれた真ん中の弾で倒れる")
	return true


func test_orb_mage_drifts_and_needs_two_orbs() -> bool:
	var w := _world("orb_mage", Vector2(1000, 580), "orb_single")
	var t := _watch(w, 1500)
	var xs: Array = t["track"].map(func(e: Dictionary) -> float: return e["pos"].x)
	var range_px: float = B.PATROL["orb_mage"]["range"]
	ok(xs.min() >= 1000.0 - range_px - 0.01 and xs.max() <= 1000.0 + range_px + 0.01 and xs.max() - xs.min() > range_px,
		"ゆっくり往復: %.1f〜%.1f" % [xs.min(), xs.max()])
	ok(t["shots"].all(func(s: Dictionary) -> bool: return s["kind"] == "orb" and s["radius"] == B.BULLET_RADIUS["orb"]), "大玉を撃つ")
	var r := _play(_world("orb_mage", Vector2(1000, 580), "orb_single"))
	var hits := _hits(r["events"])
	eq(hits.filter(func(e: Dictionary) -> bool: return e["killed"]).size(), 1, "倒れるのは 1 度")
	eq(hits.size(), 2, "体力 2: 返した大玉 2 発で倒れる")
	return true


func test_shielder_blocks_front_rallies_and_dies() -> bool:
	var w := _world("shielder", Vector2(1000, 586), "shielder_white")
	var t := _watch(w, 900)
	var xs: Array = t["track"].map(func(e: Dictionary) -> float: return e["pos"].x)
	ok(xs.max() - xs.min() > B.PATROL["shielder"]["range"], "歩く: %.1f〜%.1f" % [xs.min(), xs.max()])
	var r := _play(_world("shielder", Vector2(1000, 586), "shielder_white"))
	var ev: Array = r["events"]
	ok(Bot.count(ev, "shield") >= 1, "前から返した弾を盾で返した")
	var levels: Array = ev.filter(func(e: Dictionary) -> bool: return e["type"] == "rally").map(func(e: Dictionary) -> int: return e["level"])
	ok(not levels.is_empty() and levels.max() >= 2, "打ち合いで段が上がった: %s" % [levels])
	ok(_hits(ev).back()["killed"], "最後は倒れる")
	return true


func test_sniper_aims_line_long_then_fires_fast() -> bool:
	var w := _world("sniper", Vector2(1000, 586), "sniper_fast")
	var t := _watch(w, 700)
	ok(t["track"].all(func(e: Dictionary) -> bool: return e["pos"] == Vector2(1000, 586)), "動かない")
	ok(not t["shots"].is_empty() and t["shots"].all(func(s: Dictionary) -> bool: return s["kind"] == "white" and is_equal_approx(s["speed"], 720.0)), "速い白")
	for s: Dictionary in t["shots"]:  # 撃った tick の直前 TELEGRAPH_TICKS の間、照準を出していた(track[i] は tick i + 1 の後)
		var before: Array = t["track"].slice(int(s["tick"]) - 1 - Kinds.telegraph_ticks("sniper"), int(s["tick"]) - 1)
		ok(before.size() == Kinds.telegraph_ticks("sniper") and before.all(func(e: Dictionary) -> bool: return int(e["telegraph"]) > 0),
			"tick %d の前に照準が %d tick 続く" % [s["tick"], Kinds.telegraph_ticks("sniper")])
	var r := _play(_world("sniper", Vector2(1000, 586), "sniper_fast"))
	ok(_hits(r["events"]).back()["killed"], "返した白で倒れる")
	return true


## 予兆の最短(§9.10 の TELEGRAPH_MIN_TICKS): 同梱の全部の面の全部の敵で、撃つたびに、その前の TELEGRAPH_MIN_TICKS 回の step で telegraph > 0。
func test_telegraph_min_for_every_enemy_and_pattern() -> bool:
	var checked := 0
	for area: String in DirAccess.get_directories_at(StageStore.DIR):
		for f: String in DirAccess.get_files_at(StageStore.DIR.path_join(area)):
			var s: Dictionary = StageStore.load_stage(int(area), int(f.get_basename()))["stage"]
			for i in s["sections"].size():
				var sec: Dictionary = s["sections"][i]
				for en: Dictionary in sec["enemies"]:
					var e := Kinds.make(1, en["kind"], Vector2(en["pos"][0], en["pos"][1]), en["pattern_data"], i, sec["x0"], sec["x1"], en.get("patterns_data", {}))
					var sink := preload("res://core/bullets.gd").new()
					var tel: Array = []
					var shots := 0
					for k in 1200:
						var before: int = sink.list.size()
						Kinds.step(e, Vector2(sec["x0"] + 660.0, 586.0), sink)
						if sink.list.size() > before:
							shots += 1
							var prev: Array = tel.slice(tel.size() - B.TELEGRAPH_MIN_TICKS)
							ok(prev.size() == B.TELEGRAPH_MIN_TICKS and prev.all(func(v: int) -> bool: return v > 0),
								"%s(%s)の %d 発目の前の予兆: %s" % [en["kind"], en.get("pattern", "段の撃ち方"), shots, prev])
						tel.append(int(e["telegraph"]))
						sink.list.clear()
					ok(shots >= 2, "%s が撃たない" % en["kind"])
					checked += 1
	ok(checked >= 10, "見た敵の数: %d" % checked)
	return true


## 同梱の撃ち方の弾が輪に入った時、残り tick は PERFECT_TICKS より多い(普通と見切りを選べる。速すぎて必ず見切りにならない)。
func test_bullets_choosable_on_ring_entry() -> bool:
	for f: String in DirAccess.get_files_at(Patterns.DIR):
		var p: Dictionary = Patterns.load_pattern(f.get_basename())["pattern"]
		var kinds: Array = p["bullet"] if p["bullet"] is Array else [p["bullet"]]
		for k: String in kinds:
			var gap: float = B.PARRY_RADIUS - B.BODY_RADIUS - float(B.BULLET_RADIUS[k])
			var ticks: float = gap / (float(p["speed"]) / B.TICK_HZ)
			ok(ticks > B.PERFECT_TICKS, "%s の %s: 輪に入ってから %.1f tick" % [p["name"], k, ticks])
	return true
