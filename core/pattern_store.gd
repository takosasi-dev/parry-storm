# 撃ち方の json(data/patterns/<名前>.json、§9.7)の読み込みと検査。面が指す名前で 1 つずつ読む。
# 検査: 版・名前とファイル名・弾の種類(5 種)・速さ・数・広がり・間隔・狙い。予兆の長さとの比べは撃つ敵で決まるので stage_store。
extends RefCounted

const B := preload("res://core/balance.gd")

const DIR := "res://data/patterns"
const AIMS := ["player"]


## {ok: bool, pattern: Dictionary, errors: Array}
static func load_pattern(pattern_name: String) -> Dictionary:
	var path := DIR.path_join(pattern_name + ".json")
	if not FileAccess.file_exists(path):
		return {"ok": false, "pattern": {}, "errors": ["撃ち方 %s が無い" % pattern_name]}
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(doc) != TYPE_DICTIONARY:
		return {"ok": false, "pattern": {}, "errors": ["撃ち方 %s の json を読めない" % pattern_name]}
	var errors := validate(doc, pattern_name)
	return {"ok": errors.is_empty(), "pattern": doc, "errors": errors}


static func validate(p: Dictionary, pattern_name: String) -> Array:
	var e: Array = []
	if int(p.get("version", 0)) != 1:
		e.append("%s: version が 1 でない" % pattern_name)
	if p.get("name", "") != pattern_name:
		e.append("%s: name がファイル名と違う" % pattern_name)
	var kinds: Variant = p.get("bullet", null)
	var list: Array = kinds if kinds is Array else [kinds]
	if list.is_empty():
		e.append("%s: bullet が空" % pattern_name)
	for k: Variant in list:
		if not (k is String and B.BULLET_RADIUS.has(k)):
			e.append("%s: 知らない弾 %s" % [pattern_name, k])
	if not (float(p.get("speed", 0)) > 0.0):
		e.append("%s: speed が正でない" % pattern_name)
	if int(p.get("count", 0)) < 1:
		e.append("%s: count が 1 未満" % pattern_name)
	if float(p.get("spread_deg", -1)) < 0.0:
		e.append("%s: spread_deg が負か無い" % pattern_name)
	if int(p.get("interval_ticks", 0)) < 1:
		e.append("%s: interval_ticks が 1 未満" % pattern_name)
	if not p.get("aim", "") in AIMS:
		e.append("%s: 知らない aim %s" % [pattern_name, p.get("aim", "")])
	return e


## §9.8 の見積: 撃つたびに count 発、弾が画面の端から端(対角)を抜けるまで残るとして、同時にある弾の最大の数。
## 分かれる弾は返すと 3 つになるので 3 発に数える(FR-9)。
static func estimate(p: Dictionary) -> int:
	var life := ceili(Vector2(B.SCREEN_W, B.SCREEN_H).length() / float(p["speed"]) * B.TICK_HZ)
	var kinds: Variant = p["bullet"]
	var each := 3 if "split" in (kinds if kinds is Array else [kinds]) else 1
	return int(p["count"]) * each * ceili(float(life) / int(p["interval_ticks"]))
