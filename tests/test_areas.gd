# 区域の面のテスト(Phase 3・4): 区域ごとに面 5 とボス面 1(AC-10)・全部の面を bot が通す・同じ記録で snapshot が毎回同じ(INV-1)・
# 1-1 は §1 の教える区画 1〜4 の形・区域 1 に敵 7 種・ボス(balance の BOSS の全部)の段と打ち合いの決まり・段の撃ち方を順に撃つ・
# 全部の段の予兆・やり直すとボスは全快。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const World := preload("res://core/world.gd")
const StageStore := preload("res://core/stage_store.gd")
const Kinds := preload("res://core/enemy_kinds.gd")
const Bot := preload("res://tests/bot.gd")

const IDLE := {"move_x": 0, "move_y": 0, "jump": false, "parry": false, "roll": false}


## 面がある区域(N/1.json がある区域)。
func _areas() -> Array:
	return range(1, B.AREAS + 1).filter(func(a: int) -> bool: return FileAccess.file_exists(StageStore.DIR.path_join("%d/1.json" % a)))


## ボス面がある区域のボス(区域 N のボスは boss_N)。
func _bosses() -> Array:
	return B.BOSS.keys().filter(func(k: String) -> bool: return FileAccess.file_exists(StageStore.DIR.path_join("%s/%d.json" % [k.trim_prefix("boss_"), B.BOSS_STAGE])))


func _load(area: int, n: int) -> Dictionary:
	var got := StageStore.load_stage(area, n)
	ok(got["ok"], "%d-%d を読めない: %s" % [area, n, got["errors"]])
	return got["stage"]


func test_areas_have_five_stages_and_boss() -> bool:
	eq(_areas(), range(1, B.AREAS + 1), "区域 1〜4 に面がある(AC-10)")
	eq(_bosses().size(), B.BOSS.size(), "ボス 4 体のボス面がある")
	eq(B.BOSS.size(), B.AREAS, "ボスは区域の数だけ(§3)")
	for a: int in _areas():
		for n in range(1, B.STAGES_PER_AREA + 1):
			eq(_load(a, n).get("kind", ""), "normal", "%d-%d は普通の面" % [a, n])
		var boss := _load(a, B.BOSS_STAGE)
		eq(boss.get("kind", ""), "boss", "%d-%d はボス面" % [a, B.BOSS_STAGE])
		var kinds: Array = []
		for sec: Dictionary in boss.get("sections", []):
			for en: Dictionary in sec["enemies"]:
				kinds.append(en["kind"])
		ok("boss_%d" % a in kinds, "区域 %d のボス面に boss_%d: %s" % [a, a, kinds])
	var s := _load(1, 1)
	eq(s["sections"].size(), 4, "1-1 は §1 の区画 1〜4")
	eq(s["sections"].map(func(c: Dictionary) -> bool: return bool(c.get("tutorial", false))), [true, true, true, false], "区画 1〜3 だけ tutorial(§1)")
	return true


func test_bot_clears_every_stage() -> bool:
	for a: int in _areas():
		for n in range(1, B.BOSS_STAGE + 1):
			var w := World.new(_load(a, n), 1, 0)
			var bot := Bot.new()
			var r := bot.play(w, B.SMOKE_MAX_TICKS)
			var ev: Array = r["events"]
			var clear: Array = ev.filter(func(e: Dictionary) -> bool: return e["type"] == "stage_clear")
			print("    %d-%d: steps=%d hurt=%d respawn=%d multi=%d grade=%s" % [a, n, r["steps"], Bot.count(ev, "hurt"), Bot.count(ev, "respawn"),
				w.multis, clear[0]["grade"] if clear.size() == 1 else "-"])
			eq(w.state(), "cleared", "%d-%d を最後まで済ませる" % [a, n])
			eq(clear.size(), 1, "%d-%d の stage_clear" % [a, n])
			var sid := "%d-%d" % [a, n]
			if a >= 2 and n < B.BOSS_STAGE:  # 区域 2〜4 の面は、見切りで前へ返すとまとめが s_multi 回取れる並び(評価 S に手が届く)
				ok(bot.perfect_sections.has(sid) and w.multis >= int(w.stage["grade"]["s_multi"]), "%s: まとめ %d が s_multi に届く" % [sid, w.multis])
			for e: Dictionary in ev:
				if e["type"] == "parry":
					for id: int in e["bullet_ids"]:
						if bot.kinds[id] == "red":
							errors.append("%d-%d で赤い弾 %d を弾いた" % [a, n, id])
	return true


func test_inv1_every_stage() -> bool:
	for a: int in _areas():
		for n in range(1, B.BOSS_STAGE + 1):
			var rec: Array = Bot.new().play(World.new(_load(a, n), 1, 0), B.SMOKE_MAX_TICKS)["record"]
			var x := World.new(_load(a, n), 1, 0)
			var y := World.new(_load(a, n), 1, 0)
			var same := true
			for i in rec.size():
				x.step(rec[i])
				y.step(rec[i])
				if i % 60 == 0 and var_to_str(x.snapshot()) != var_to_str(y.snapshot()):
					same = false
					break
			ok(same and var_to_str(x.snapshot()) == var_to_str(y.snapshot()), "%d-%d: 同じ記録で snapshot が同じ" % [a, n])
			eq(x.state(), "cleared", "%d-%d: 記録を流すと済む" % [a, n])
	return true


## 床と足場は弾を消すので、どの敵にも区画の中の広い範囲(CLEAR_MIN_PX 以上)から弾が通る(撃ってくる弾も、返した弾も)。
## 足場の上の敵の真下近くに立つと通らない。区域 2〜4 の足場の上の敵は、区画の左端 + 200 か + 1100 以上、足場は幅 60。
const CLEAR_MIN_PX := 700.0


func test_every_enemy_reachable_from_wide_range() -> bool:
	for a: int in _areas():
		for n in range(1, B.BOSS_STAGE + 1):
			var s := _load(a, n)
			var rects: Array = s["solids"].map(func(r: Dictionary) -> Rect2: return Rect2(r["x"], r["y"], r["w"], r["h"]))
			for sec: Dictionary in s["sections"]:
				for en: Dictionary in sec["enemies"]:
					var e := Vector2(en["pos"][0], en["pos"][1])
					var clear := 0.0
					for x in range(int(sec["x0"]) + 40, int(sec["x1"]) - 40, 10):
						var c := Vector2(x, float(s["player_start"][1]) - B.BODY_CENTER_Y)
						var blocked := false
						for k in range(1, 100):  # 自分の中心から敵の中心まで 1/100 ずつ
							var q := c.lerp(e, k / 100.0)
							if rects.any(func(r: Rect2) -> bool: return r.has_point(q)):
								blocked = true
								break
						if not blocked:
							clear += 10.0
					ok(clear >= CLEAR_MIN_PX, "%s の %s %s: 弾が通る立ち位置が %d px しかない" % [s["id"], en["kind"], e, clear])
	return true


## 区域 1 の面に、敵 7 種が全部出る(Phase 2 の 1-1 の区画 5〜9 を区域 1 に配り直した)。
func test_area1_uses_all_enemy_kinds() -> bool:
	var seen := {}
	for n in range(1, 6):
		for sec: Dictionary in _load(1, n)["sections"]:
			for en: Dictionary in sec["enemies"]:
				seen[en["kind"]] = true
	for k: String in Kinds.KINDS:
		ok(seen.has(k), "区域 1 に %s がいない" % k)
	return true


# ---------- ボス(Q-5 の案。決まりは balance の BOSS。区域 N のボス面 N-6 に boss_N) ----------

func _boss_world(kind: String) -> World:
	var w := World.new(_load(int(kind.trim_prefix("boss_")), B.BOSS_STAGE), 1, 0)
	w.player.pos = Vector2(660, 640)
	return w


func _boss(w: World) -> Dictionary:
	for e: Dictionary in w.enemies:
		if e.has("phase"):
			return e
	return {}


## 自分の返した弾(段 level)をボスへまっすぐ飛ばし、届くまで回す。ボスの打ち合いの弾は消す(返ってくる前に止める)。
func _shoot_at_boss(w: World, level: int) -> Array:
	var boss := _boss(w)
	w.bullets.list.clear()
	var from: Vector2 = boss["pos"] + Vector2(-200, 100)
	var id := w.bullets.spawn("white", from, (boss["pos"] - from).normalized() * 600.0, 0, 0)
	var b := w.bullets.get_by_id(id)
	b["owner"] = "player"
	b["level"] = level
	b["pierce"] = 1
	var ev: Array = []
	for i in 60:
		boss["timer"] = 0  # ボスに撃たせない
		w.step(IDLE)
		ev.append_array(w.events())
		if ev.any(func(e: Dictionary) -> bool: return e["type"] in ["return_hit", "shield"]):
			break
	return ev


## 段ごとに: rally_below 未満の段の弾は盾で返ってくる(自分へ向かう)、rally_below の段の弾は当たって段の数だけ減る。
## 削ると from_hp で次の段へ移り、最後に倒れて面が済む。
func test_boss_phases_and_rally_rule() -> bool:
	for kind: String in _bosses():
		var w := _boss_world(kind)
		var boss := _boss(w)
		eq(w.snapshot()["boss"]["hp_max"], B.ENEMY_HP[kind], "%s: snapshot の boss" % kind)
		var phases: Array = B.BOSS[kind]["phases"]
		for ph in phases.size():
			eq(boss["phase"], ph, "%s: 段 %d" % [kind, ph + 1])
			var need := int(phases[ph]["rally_below"])
			if need > 1:
				eq(Bot.count(_shoot_at_boss(w, need - 1), "shield"), 1, "%s 段 %d: 段 %d の弾は返す" % [kind, ph + 1, need - 1])
				var back: Array = w.bullets.list.filter(func(b: Dictionary) -> bool: return b["owner"] == "enemy" and b["rallied"])
				ok(back.size() == 1 and (back[0]["vel"] as Vector2).dot(w.player.center() - back[0]["pos"]) > 0.0, "%s 段 %d: 返った弾は自分へ向かう" % [kind, ph + 1])
			var hp: int = boss["hp"]
			eq(Bot.count(_shoot_at_boss(w, need), "return_hit"), 1, "%s 段 %d: 段 %d の弾は当たる" % [kind, ph + 1, need])
			eq(boss["hp"], hp - need, "%s 段 %d: 傷は段の数" % [kind, ph + 1])
			var guard := 0
			while boss["phase"] == ph and boss["hp"] > 0 and guard < 40:
				_shoot_at_boss(w, need)
				guard += 1
			if ph + 1 < phases.size():
				ok(boss["hp"] <= int(phases[ph + 1]["from_hp"]), "%s: 体力が from_hp になったら段 %d" % [kind, ph + 2])
		ok(boss["hp"] <= 0 and w.state() == "cleared", "%s: 倒すと面が済む" % kind)
	return true


func test_boss_cycles_patterns_of_phase() -> bool:
	for kind: String in _bosses():
		var w := _boss_world(kind)
		var boss := _boss(w)
		var phases: Array = B.BOSS[kind]["phases"]
		var names: Array = phases[0]["patterns"]
		var seen: Array = []
		for i in 3000:
			var before: Dictionary = boss["pattern"]
			var cycle: int = boss["cycle"]
			Kinds.step(boss, w.player.center(), w.bullets)
			if boss["cycle"] != cycle:  # 撃った
				seen.append(before["name"])
			if seen.size() >= names.size() + 1:
				break
		eq(seen.slice(0, names.size() + 1), names + [names[0]], "%s: 段 1 の撃ち方を順に撃って最初へ戻る" % kind)
		var last := phases.size() - 1
		boss["hp"] = int(phases[last]["from_hp"])
		ok(Kinds.update_phase(boss), "%s: 体力で段が替わる" % kind)
		eq(boss["pattern"]["name"], phases[last]["patterns"][0], "%s: 段が替わると段の最初の撃ち方" % kind)
		eq(boss["timer"], 0, "%s: 撃つまでの時間も最初から" % kind)
	return true


## 全部のボスの全部の段の全部の撃ち方で、撃つ前の予兆が、そのボスの予兆の長さ(TELEGRAPH_MIN_TICKS 以上)の step ずっと出ている(§9.10)。
func test_boss_telegraph_every_phase() -> bool:
	for kind: String in _bosses():
		var need := Kinds.telegraph_ticks(kind)
		ok(need >= B.TELEGRAPH_MIN_TICKS, "%s の予兆の長さ %d" % [kind, need])
		var phases: Array = B.BOSS[kind]["phases"]
		for ph in phases.size():
			var w := _boss_world(kind)
			var boss := _boss(w)
			boss["hp"] = int(phases[ph]["from_hp"])
			Kinds.update_phase(boss)
			eq(boss["phase"], ph, "%s 段 %d" % [kind, ph + 1])
			var seen := {}
			var tel: Array = []
			for k in 2000:
				var before: int = w.bullets.list.size()
				var name: String = boss["pattern"]["name"]
				Kinds.step(boss, w.player.center(), w.bullets)
				if w.bullets.list.size() > before:
					seen[name] = true
					var prev: Array = tel.slice(tel.size() - need)
					ok(prev.size() == need and prev.all(func(v: int) -> bool: return v > 0), "%s 段 %d の %s の前の予兆" % [kind, ph + 1, name])
				tel.append(int(boss["telegraph"]))
				w.bullets.list.clear()
			for n: String in phases[ph]["patterns"]:
				ok(seen.has(n), "%s 段 %d で %s を撃った" % [kind, ph + 1, n])
	return true


## 被弾してチェックポイントから戻るとボスは全快し、段も最初から。
func test_boss_respawn_restores_full_hp() -> bool:
	for kind: String in _bosses():
		var w := _boss_world(kind)
		_shoot_at_boss(w, 1)
		ok(_boss(w)["hp"] < B.ENEMY_HP[kind], "%s: 削れた" % kind)
		w.player.hp = 0
		w.freeze_left = 1
		w.step(IDLE)
		eq(_boss(w)["hp"], B.ENEMY_HP[kind], "%s: やり直すと全快" % kind)
		eq(_boss(w)["phase"], 0, "%s: 段も最初から" % kind)
	return true
