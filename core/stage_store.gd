# 面の json(data/stages/<区域>/<番号>.json、§9.4)の読み込みと検査。撃ち方は面が指す名前で pattern_store から読む。
# 検査: 版・id・幅・床・始めの位置・区画(左から右へ並び重ならない)・敵の種類と撃ち方がある・撃つ間隔 ≥ その敵の予兆の長さ・
# 評価の s_multi・区画ごとの弾の見積 ≤ MAX_BULLETS(INV-5)。
# 通らない面は読まない(§10)。返す面の敵には、読んだ撃ち方を "pattern_data" に入れる。
extends RefCounted

const B := preload("res://core/balance.gd")
const Patterns := preload("res://core/pattern_store.gd")
const Kinds := preload("res://core/enemy_kinds.gd")

const DIR := "res://data/stages"


## {ok: bool, stage: Dictionary, errors: Array}
static func load_stage(area: int, number: int) -> Dictionary:
	var path := DIR.path_join("%d/%d.json" % [area, number])
	if not FileAccess.file_exists(path):
		return {"ok": false, "stage": {}, "errors": ["面 %d-%d が無い" % [area, number]]}
	return from_text(FileAccess.get_file_as_string(path))


static func from_text(text: String) -> Dictionary:
	var doc: Variant = JSON.parse_string(text)
	if typeof(doc) != TYPE_DICTIONARY:
		return {"ok": false, "stage": {}, "errors": ["面の json を読めない"]}
	return from_dict(doc)


static func from_dict(doc: Dictionary) -> Dictionary:
	var s: Dictionary = doc.duplicate(true)
	var e: Array = []
	if int(s.get("version", 0)) != 1:
		e.append("version が 1 でない")
	if not (s.get("id", "") is String) or s.get("id", "") == "":
		e.append("id が無い")
	var width := float(s.get("width", 0))
	if width < B.SCREEN_W:
		e.append("width が画面より狭い")
	var solids: Variant = s.get("solids", [])
	if not (solids is Array) or solids.is_empty():
		e.append("solids が無い")
	else:
		for r: Variant in solids:
			if not (r is Dictionary and r.has_all(["x", "y", "w", "h"])):
				e.append("solids の形が違う")
	var g: Variant = s.get("grade", null)
	if not (g is Dictionary and int(g.get("s_multi", -1)) >= 0):
		e.append("grade.s_multi が無い")
	var start: Variant = s.get("player_start", null)
	if not (start is Array and start.size() == 2):
		e.append("player_start が [x, y] でない")
	var sections: Variant = s.get("sections", [])
	if not (sections is Array) or sections.is_empty():
		e.append("sections が無い")
		return {"ok": false, "stage": {}, "errors": e}
	var prev_x1 := 0.0
	for i in sections.size():
		var sec: Dictionary = sections[i]
		var x0 := float(sec.get("x0", -1))
		var x1 := float(sec.get("x1", -1))
		if x0 < prev_x1 or x1 <= x0 or x1 > width:
			e.append("区画 %d: 左から右へ並んでいない・重なる・面の外" % (i + 1))
		prev_x1 = x1
		var count := 0
		for en: Dictionary in sec.get("enemies", []):
			if not en.get("kind", "") in Kinds.KINDS:
				e.append("区画 %d: 知らない敵 %s" % [i + 1, en.get("kind", "")])
			var pos: Variant = en.get("pos", null)
			if not (pos is Array and pos.size() == 2) or float(pos[0]) < x0 or float(pos[0]) > x1:
				e.append("区画 %d: 敵の pos が区画の外" % (i + 1))
			var got := Patterns.load_pattern(str(en.get("pattern", "")))
			if not got["ok"]:
				e.append_array(got["errors"])
				continue
			en["pattern_data"] = got["pattern"]
			if en.get("kind", "") in Kinds.KINDS and too_fast(en["kind"], got["pattern"]):
				e.append("区画 %d: %s の撃つ間隔が予兆の長さより短い" % [i + 1, en["kind"]])
			count += Patterns.estimate(got["pattern"])
		if count > B.MAX_BULLETS:
			e.append("区画 %d: 弾の見積 %d が上限 %d を超える" % [i + 1, count, B.MAX_BULLETS])
	return {"ok": e.is_empty(), "stage": s if e.is_empty() else {}, "errors": e}


## 撃つ間隔がその敵の予兆の長さ(TELEGRAPH_MIN_TICKS 以上)より短いか。短いと予兆を出し切れない。
static func too_fast(kind: String, pattern: Dictionary) -> bool:
	return int(pattern["interval_ticks"]) < Kinds.telegraph_ticks(kind)
