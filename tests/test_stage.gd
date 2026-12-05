# 面と撃ち方の json の検査のテスト(§9.4・§9.7・§9.8): 同梱の全部が通る(AC-2)・壊れた面と撃ち方を落とす・弾の見積が上限を超える面を落とす(INV-5)。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const StageStore := preload("res://core/stage_store.gd")
const Patterns := preload("res://core/pattern_store.gd")


func _base() -> Dictionary:
	return {"version": 1, "id": "t", "kind": "normal", "width": 2560,
		"solids": [{"x": 0, "y": 640, "w": 2560, "h": 80}], "player_start": [160, 640],
		"sections": [{"x0": 0, "x1": 1280, "tutorial": true, "enemies": [{"kind": "turret", "pos": [1000, 586], "pattern": "white_single_slow"}]}], "grade": {"par_seconds": 60, "s_multi": 0}}


func test_ac2_all_bundled_data_passes() -> bool:
	var stages := 0
	for area: String in DirAccess.get_directories_at(StageStore.DIR):
		for f: String in DirAccess.get_files_at(StageStore.DIR.path_join(area)):
			if f.ends_with(".json"):
				var got := StageStore.load_stage(int(area), int(f.get_basename()))
				ok(got["ok"], "面 %s/%s: %s" % [area, f, got["errors"]])
				stages += 1
	var patterns := 0
	for f: String in DirAccess.get_files_at(Patterns.DIR):
		if f.ends_with(".json"):
			var got := Patterns.load_pattern(f.get_basename())
			ok(got["ok"], "撃ち方 %s: %s" % [f, got["errors"]])
			patterns += 1
	ok(stages >= 1 and patterns >= 2, "面 %d・撃ち方 %d" % [stages, patterns])
	var s: Dictionary = StageStore.load_stage(1, 1)["stage"]
	eq(s["id"], "1-1", "1-1 の id")
	eq(s["sections"].size(), 9, "Phase 2 の 1-1 は区画 1〜9(区画 4 から体力が減る。区画 5〜9 は新しい敵 1 種ずつ。見切りが要る重砲は区画 9)")
	eq(s["sections"].map(func(c: Dictionary) -> bool: return bool(c.get("tutorial", false))), [true, true, true, false, false, false, false, false, false], "区画 1〜3 だけ tutorial(§1)")
	return true


func test_bad_stages_rejected() -> bool:
	ok(StageStore.from_dict(_base())["ok"], "元の面は通る")
	var cases := {
		"版": func(s: Dictionary) -> void: s["version"] = 2,
		"id": func(s: Dictionary) -> void: s["id"] = "",
		"重なる区画": func(s: Dictionary) -> void: s["sections"].append({"x0": 1000, "x1": 2000, "enemies": []}),
		"知らない敵": func(s: Dictionary) -> void: s["sections"][0]["enemies"][0]["kind"] = "dragon",
		"無い撃ち方": func(s: Dictionary) -> void: s["sections"][0]["enemies"][0]["pattern"] = "nothing",
		"区画の外の敵": func(s: Dictionary) -> void: s["sections"][0]["enemies"][0]["pos"] = [1500, 586],
		"区画が無い": func(s: Dictionary) -> void: s["sections"] = [],
		"評価の s_multi が無い": func(s: Dictionary) -> void: s["grade"] = {"par_seconds": 60},
	}
	for case_name: String in cases:
		var s := _base()
		cases[case_name].call(s)
		var got := StageStore.from_dict(s)
		ok(not got["ok"] and got["stage"].is_empty(), "%s の壊れた面が通った" % case_name)
	ok(not StageStore.from_text("{ こわれた")["ok"], "json として読めない面")
	return true


func test_bullet_estimate_over_cap_rejected() -> bool:
	var p: Dictionary = Patterns.load_pattern("white_single_slow")["pattern"]
	var each := Patterns.estimate(p)
	ok(each >= 1, "1 体の見積: %d" % each)
	var s := _base()
	var many: Array = []
	for i in ceili(float(B.MAX_BULLETS) / each) + 1:
		many.append({"kind": "turret", "pos": [100 + i, 586], "pattern": "white_single_slow"})
	s["sections"][0]["enemies"] = many
	var got := StageStore.from_dict(s)
	ok(not got["ok"], "見積 %d 発の面が通った" % (many.size() * each))
	return true


func test_bad_patterns_rejected() -> bool:
	var good := {"version": 1, "name": "x", "bullet": "white", "speed": 200, "count": 1, "spread_deg": 0, "interval_ticks": 60, "aim": "player"}
	eq(Patterns.validate(good, "x"), [], "正しい撃ち方")
	var bad := {"bullet": "purple", "speed": 0, "count": 0, "interval_ticks": 0, "aim": "sky", "version": 3, "name": "y"}
	for k: String in bad:
		var p := good.duplicate()
		p[k] = bad[k]
		ok(not Patterns.validate(p, "x").is_empty(), "%s = %s が通った" % [k, bad[k]])
	var arr := good.duplicate()
	arr["bullet"] = ["red", "white"]
	eq(Patterns.validate(arr, "x"), [], "弾の種類の配列(順に撃つ)")
	return true


func test_interval_shorter_than_telegraph_rejected() -> bool:
	var p: Dictionary = Patterns.load_pattern("sniper_fast")["pattern"].duplicate()
	ok(not StageStore.too_fast("sniper", p), "sniper_fast(間隔 220)は通る")
	p["interval_ticks"] = 60
	ok(StageStore.too_fast("sniper", p), "sniper の予兆 72 より短い間隔は落とす")
	ok(not StageStore.too_fast("turret", p), "turret の予兆 48 なら 60 は通る")
	p["interval_ticks"] = B.TELEGRAPH_MIN_TICKS - 1
	for kind: String in preload("res://core/enemy_kinds.gd").KINDS:
		ok(StageStore.too_fast(kind, p), "%s: 予兆の最短より短い間隔を落とす" % kind)
	return true


func test_split_estimate_counts_three() -> bool:
	var p: Dictionary = Patterns.load_pattern("split_single")["pattern"]
	var q := p.duplicate()
	q["bullet"] = "white"
	eq(Patterns.estimate(p), Patterns.estimate(q) * 3, "分かれる弾は 3 発に数える")
	return true
