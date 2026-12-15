# 字体のテスト: 同梱の Noto Sans JP(絞った物)に、strings.gd と画面に理由を出す検査の文字列の全部の字がある・
# project.godot の既定の字体がそれを指す・_draw で使う Kit.font() が同じ字体。strings.gd を変えたら python tools/subset_font.py。
extends "res://tests/suite.gd"

const Kit := preload("res://ui/kit.gd")
const SOURCES := ["res://core/strings.gd", "res://core/stage_store.gd", "res://core/pattern_store.gd"]  # tools/subset_font.py と同じ


func test_every_string_char_is_in_font() -> bool:
	var font := load(Kit.FONT) as FontFile
	ok(font != null, "字体を読めない")
	if font == null:
		return true
	var re := RegEx.new()
	re.compile("\"((?:[^\"\\\n]|\\.)*)\"")
	var missing := {}
	var n := 0
	for path: String in SOURCES:
		for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(path)):
			for ch in m.get_string(1):
				n += 1
				if not font.has_char(ch.unicode_at(0)):
					missing[ch] = true
	ok(n > 500, "見た字の数 %d" % n)
	eq("".join(missing.keys()), "", "字体に無い字(python tools/subset_font.py を回す)")
	return true


func test_font_is_regular_weight() -> bool:
	# 原本は太さを変えられる字体で既定が 100(一番細い)。そのままだと 960x540 の窓で細い線が消えたので、tools/subset_font.py が 400 に固める
	var font := load(Kit.FONT) as FontFile
	eq(font.font_weight, 400, "字の太さ")
	return true


func test_project_default_font_is_bundled() -> bool:
	eq(ProjectSettings.get_setting("gui/theme/custom_font"), Kit.FONT, "既定の字体")
	eq((Kit.font() as Resource).resource_path, Kit.FONT, "_draw の字体")
	return true
