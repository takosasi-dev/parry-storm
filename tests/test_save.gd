# 保存のテスト(save/save_store.gd): 無い時は既定・壊れた save.json は save.broken.json に退避して新しく始める(共通 §3・§10)・
# 面の最高は評価が上か同じ評価で速い時だけ置き換える(§9.9)・ボスで次の区域が開く(FR-17)・設定と割り当てとずれが読み直しても残る。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const Save := preload("res://save/save_store.gd")

const PATH := "user://test_save.json"


func _clean() -> void:
	for p: String in [PATH, "user://test_save.broken.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _write(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_missing_file_starts_with_defaults() -> bool:
	_clean()
	var s := Save.new(PATH)
	eq(s.data, Save.defaults(), "既定")
	ok(not s.broken, "壊れていない")
	ok(not FileAccess.file_exists(PATH), "読むだけでは書かない")
	_clean()
	return true


func test_broken_save_is_moved_aside_and_new_one_starts() -> bool:
	for text: String in ["{ これは json でない", "[1, 2]", "{\"version\": 99, \"areas_open\": 4}"]:
		_clean()
		_write(text)
		var s := Save.new(PATH)
		ok(s.broken, "壊れていると分かる: %s" % text)
		eq(s.broken_path(), "user://test_save.broken.json", "退避先の名前")
		ok(FileAccess.file_exists(s.broken_path()), "save.broken.json ができる")
		eq(FileAccess.get_file_as_string(s.broken_path()), text, "退避した物は元のまま")
		eq(Save.parse(FileAccess.get_file_as_string(PATH)), Save.defaults(), "新しい save.json は既定の形で読める")
		eq(s.areas_open(), 1, "新しく始まる")
	_clean()
	return true


func test_bad_values_fall_back_one_by_one() -> bool:
	_clean()
	_write(JSON.stringify({"version": 1, "areas_open": 9, "offset_ticks": -50, "stages": {"1-1": {"grade": "Z", "best_ticks": 10}, "1-2": {"grade": "A", "best_ticks": 300}},
		"settings": {"sfx": 3, "bgm": -1, "shake": "big", "flash": "yes"}, "keymap": {"jump": 75, "dance": 70, "parry": -1}}))
	var s := Save.new(PATH)
	ok(not s.broken, "形は読める")
	eq(s.areas_open(), B.AREAS, "区域は上限まで")
	eq(s.offset(), B.OFFSET_MIN, "ずれは範囲に切る")
	eq(s.data["stages"].keys(), ["1-2"], "知らない評価の記録は捨てる")
	eq(s.settings(), {"sfx": 1.0, "bgm": 0.0, "shake": "full", "flash": true}, "変な設定は既定に戻す(音量は切る)")
	eq(s.keymap(), {"jump": 75}, "知らない動作と変な値は捨てる")
	_clean()
	return true


func test_old_save_without_bgm_fills_default() -> bool:
	# 0.3.0 の形(settings に曲の音量が無い)の save で起動すると、曲の音量は既定で埋まり、他は残る(Phase 5 決定 1)
	_clean()
	_write(JSON.stringify({"version": 1, "areas_open": 2, "offset_ticks": 3, "stages": {"1-1": {"grade": "A", "best_ticks": 9000}},
		"settings": {"sfx": 0.4, "shake": "half", "flash": false}, "keymap": {"jump": KEY_L}}))
	var s := Save.new(PATH)
	ok(not s.broken, "退避しない")
	eq(s.settings(), {"sfx": 0.4, "bgm": B.DEFAULT_BGM, "shake": "half", "flash": false}, "曲の音量は既定・他は元のまま")
	eq([s.areas_open(), s.offset(), s.best("1-1"), s.keymap()], [2, 3, {"grade": "A", "best_ticks": 9000}, {"jump": KEY_L}], "記録・ずれ・キーは残る")
	_clean()
	return true


func test_best_record_rules() -> bool:
	_clean()
	var s := Save.new(PATH)
	var r := s.record_stage("1-1", "B", 9000, false, 1)
	ok(r["new_best"] and r["prev"] == null, "初めては最高")
	ok(s.record_stage("1-1", "A", 12000, false, 1)["new_best"], "評価が上なら遅くても最高")
	ok(not s.record_stage("1-1", "B", 5000, false, 1)["new_best"], "評価が下なら速くても違う")
	ok(not s.record_stage("1-1", "A", 12000, false, 1)["new_best"], "同じ評価・同じ時間は違う")
	ok(s.record_stage("1-1", "A", 11000, false, 1)["new_best"], "同じ評価で速ければ最高")
	eq(Save.new(PATH).best("1-1"), {"grade": "A", "best_ticks": 11000}, "読み直しても残る")
	eq(r["opened_area"], 0, "普通の面では区域は開かない")
	_clean()
	return true


func test_boss_opens_next_area_once() -> bool:
	_clean()
	var s := Save.new(PATH)
	eq(s.record_stage("1-6", "A", 3000, true, 1)["opened_area"], 2, "ボス 1 で区域 2")
	eq(s.record_stage("1-6", "S", 2000, true, 1)["opened_area"], 0, "2 回目は開けない")
	eq(Save.new(PATH).areas_open(), 2, "読み直しても開いている")
	eq(s.record_stage("4-6", "A", 3000, true, 4)["opened_area"], 0, "区域 4 の先は無い")
	eq(s.areas_open(), 2, "区域 4 のボスでも区域の数を超えない")
	_clean()
	return true


func test_settings_offset_and_keys_persist() -> bool:
	_clean()
	var s := Save.new(PATH)
	s.set_setting("shake", "off")
	s.set_setting("flash", false)
	s.set_setting("sfx", 0.3)
	s.set_setting("bgm", 0.2)
	s.set_offset(4)
	s.set_key("parry", KEY_L)
	var t := Save.new(PATH)
	eq(t.settings(), {"sfx": 0.3, "bgm": 0.2, "shake": "off", "flash": false}, "設定が残る")
	eq(t.offset(), 4, "ずれが残る")
	eq(t.keymap(), {"parry": KEY_L}, "割り当てが残る")
	t.set_offset(99)
	eq(t.offset(), B.OFFSET_MAX, "ずれは範囲に切る")
	t.reset_keys()
	eq(Save.new(PATH).keymap(), {}, "初期に戻す")
	_clean()
	return true
