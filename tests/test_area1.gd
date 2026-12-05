# 区域 1 の面のテスト(Phase 3): 1-1〜1-5 とボス面を bot が通す・同じ記録で snapshot が毎回同じ(INV-1)・
# 1-1 は §1 の教える区画 1〜4 の形・区域 1 に面 5 とボス面 1(AC-10 の区域 1 の分)・各面で出る敵の種類。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const World := preload("res://core/world.gd")
const StageStore := preload("res://core/stage_store.gd")
const Bot := preload("res://tests/bot.gd")


func _load(n: int) -> Dictionary:
	var got := StageStore.load_stage(1, n)
	ok(got["ok"], "1-%d を読めない: %s" % [n, got["errors"]])
	return got["stage"]


func test_area1_has_five_stages_and_boss() -> bool:
	for n in range(1, 6):
		eq(_load(n).get("kind", ""), "normal", "1-%d は普通の面" % n)
	eq(_load(B.BOSS_STAGE).get("kind", ""), "boss", "1-%d はボス面" % B.BOSS_STAGE)
	var s := _load(1)
	eq(s["sections"].size(), 4, "1-1 は §1 の区画 1〜4")
	eq(s["sections"].map(func(c: Dictionary) -> bool: return bool(c.get("tutorial", false))), [true, true, true, false], "区画 1〜3 だけ tutorial(§1)")
	return true


func test_bot_clears_every_area1_stage() -> bool:
	for n in range(1, B.BOSS_STAGE + 1):
		var w := World.new(_load(n), 1, 0)
		var bot := Bot.new()
		var r := bot.play(w, B.SMOKE_MAX_TICKS)
		var ev: Array = r["events"]
		var clear: Array = ev.filter(func(e: Dictionary) -> bool: return e["type"] == "stage_clear")
		print("    1-%d: steps=%d hurt=%d respawn=%d multi=%d grade=%s" % [n, r["steps"], Bot.count(ev, "hurt"), Bot.count(ev, "respawn"),
			w.multis, clear[0]["grade"] if clear.size() == 1 else "-"])
		eq(w.state(), "cleared", "1-%d を最後まで済ませる" % n)
		eq(clear.size(), 1, "1-%d の stage_clear" % n)
		for e: Dictionary in ev:
			if e["type"] == "parry":
				for id: int in e["bullet_ids"]:
					if bot.kinds[id] == "red":
						errors.append("1-%d で赤い弾 %d を弾いた" % [n, id])
	return true


func test_inv1_every_area1_stage() -> bool:
	for n in range(1, B.BOSS_STAGE + 1):
		var rec: Array = Bot.new().play(World.new(_load(n), 1, 0), B.SMOKE_MAX_TICKS)["record"]
		var a := World.new(_load(n), 1, 0)
		var b := World.new(_load(n), 1, 0)
		var same := true
		for i in rec.size():
			a.step(rec[i])
			b.step(rec[i])
			if i % 60 == 0 and var_to_str(a.snapshot()) != var_to_str(b.snapshot()):
				same = false
				break
		ok(same and var_to_str(a.snapshot()) == var_to_str(b.snapshot()), "1-%d: 同じ記録で snapshot が同じ" % n)
		eq(a.state(), "cleared", "1-%d: 記録を流すと済む" % n)
	return true


## 区域 1 の面に、敵 7 種が全部出る(Phase 2 の 1-1 の区画 5〜9 を区域 1 に配り直した)。
func test_area1_uses_all_enemy_kinds() -> bool:
	var seen := {}
	for n in range(1, 6):
		for sec: Dictionary in _load(n)["sections"]:
			for en: Dictionary in sec["enemies"]:
				seen[en["kind"]] = true
	for k: String in preload("res://core/enemy_kinds.gd").KINDS:
		ok(seen.has(k), "区域 1 に %s がいない" % k)
	return true


# ---------- ボス 1(嵐の番人、Q-5 の案。決まりは balance の BOSS) ----------

const Kinds := preload("res://core/enemy_kinds.gd")
const IDLE := {"move_x": 0, "move_y": 0, "jump": false, "parry": false, "roll": false}


func _boss_world() -> World:
	var w := World.new(_load(B.BOSS_STAGE), 1, 0)
	w.player.pos = Vector2(660, 640)
	return w


func _boss(w: World) -> Dictionary:
	return w.enemies[0]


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


func test_boss_phases_and_rally_rule() -> bool:
	var w := _boss_world()
	var boss := _boss(w)
	eq(w.snapshot()["boss"]["hp_max"], B.ENEMY_HP["boss_1"], "snapshot の boss")
	# 段 1: 普通に返した弾(段 1)が当たる
	var ev := _shoot_at_boss(w, 1)
	eq(Bot.count(ev, "return_hit"), 1, "段 1 は段 1 の弾が当たる")
	eq(boss["hp"], B.ENEMY_HP["boss_1"] - 1, "傷は段の数")
	while boss["phase"] == 0:
		_shoot_at_boss(w, 1)
	eq(boss["hp"], int(B.BOSS["boss_1"]["phases"][1]["from_hp"]), "体力が from_hp になったら段 2")
	# 段 2: 段 1 の弾は打ち合いで返ってくる(自分へ向かう敵の弾になる)、段 2 は当たって 2 減る
	ev = _shoot_at_boss(w, 1)
	eq(Bot.count(ev, "shield"), 1, "段 2 は段 1 の弾を返す")
	var back: Array = w.bullets.list.filter(func(b: Dictionary) -> bool: return b["owner"] == "enemy" and b["rallied"])
	eq(back.size(), 1, "返ってくる弾")
	if back.size() == 1:
		ok((back[0]["vel"] as Vector2).dot(w.player.center() - back[0]["pos"]) > 0.0, "自分へ向かう")
	var hp: int = boss["hp"]
	ev = _shoot_at_boss(w, 2)
	eq(Bot.count(ev, "return_hit"), 1, "段 2 の弾は当たる")
	eq(boss["hp"], hp - 2, "段 2 の傷は 2")
	while boss["phase"] == 1:
		_shoot_at_boss(w, 2)
	eq(boss["phase"], 2, "段 3")
	eq(Bot.count(_shoot_at_boss(w, 2), "shield"), 1, "段 3 は段 2 の弾も返す")
	eq(Bot.count(_shoot_at_boss(w, 3), "return_hit"), 1, "段 3 の弾は当たる")
	return true


func test_boss_cycles_patterns_of_phase() -> bool:
	var w := _boss_world()
	var boss := _boss(w)
	var names: Array = B.BOSS["boss_1"]["phases"][0]["patterns"]
	var seen: Array = []
	for i in 2000:
		var before: Dictionary = boss["pattern"]
		var cycle: int = boss["cycle"]
		Kinds.step(boss, w.player.center(), w.bullets)
		if boss["cycle"] != cycle:  # 撃った
			seen.append(before["name"])
		if seen.size() >= names.size() + 1:
			break
	eq(seen.slice(0, names.size() + 1), names + [names[0]], "段 1 の撃ち方を順に撃って最初へ戻る")
	boss["hp"] = int(B.BOSS["boss_1"]["phases"][2]["from_hp"])
	ok(Kinds.update_phase(boss), "体力で段が替わる")
	eq(boss["pattern"]["name"], B.BOSS["boss_1"]["phases"][2]["patterns"][0], "段が替わると段の最初の撃ち方")
	eq(boss["timer"], 0, "撃つまでの時間も最初から")
	return true


## ボスの全部の段の全部の撃ち方で、撃つ前の TELEGRAPH_MIN_TICKS 回の step に予兆が出ている(§9.10)。
func test_boss_telegraph_every_phase() -> bool:
	var phases: Array = B.BOSS["boss_1"]["phases"]
	for ph in phases.size():
		var w := _boss_world()
		var boss := _boss(w)
		boss["hp"] = int(phases[ph]["from_hp"])
		Kinds.update_phase(boss)
		eq(boss["phase"], ph, "段 %d" % (ph + 1))
		var seen := {}
		var tel: Array = []
		for k in 1500:
			var before: int = w.bullets.list.size()
			var name: String = boss["pattern"]["name"]
			Kinds.step(boss, w.player.center(), w.bullets)
			if w.bullets.list.size() > before:
				seen[name] = true
				var prev: Array = tel.slice(tel.size() - B.TELEGRAPH_MIN_TICKS)
				ok(prev.size() == B.TELEGRAPH_MIN_TICKS and prev.all(func(v: int) -> bool: return v > 0), "段 %d の %s の前の予兆" % [ph + 1, name])
			tel.append(int(boss["telegraph"]))
			w.bullets.list.clear()
		for n: String in phases[ph]["patterns"]:
			ok(seen.has(n), "段 %d で %s を撃った" % [ph + 1, n])
	return true


## ボスを倒すと面が済む(区域の解放は保存の側)。被弾してチェックポイントから戻るとボスは全快する。
func test_boss_respawn_restores_full_hp() -> bool:
	var w := _boss_world()
	_shoot_at_boss(w, 1)
	ok(_boss(w)["hp"] < B.ENEMY_HP["boss_1"], "削れた")
	w.player.hp = 0
	w.freeze_left = 1
	w.step(IDLE)
	eq(_boss(w)["hp"], B.ENEMY_HP["boss_1"], "やり直すとボスは全快")
	eq(_boss(w)["phase"], 0, "段も最初から")
	return true
