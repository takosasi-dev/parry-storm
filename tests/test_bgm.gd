# 曲(FR-25)のテスト: メニューの曲と区域 1〜4 の WAV(tools/gen_bgm.py が作る)の形と長さ・繰り返しの継ぎ目の振幅が 0 近く・
# audio/bgm.gd が 5 曲とも読んで頭から尻まで繰り返す・面を始めるとその区域の曲、タイトル・区域選択・設定ではメニューの曲(移っても頭から鳴り直さない)。
# 鳴らして聞く確かめはしない(窓なし)。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const Bgm := preload("res://audio/bgm.gd")
const Main := preload("res://ui/main.gd")

const PATH := "user://test_bgm_save.json"
# tools/gen_bgm.py の曲と同じ {名前: [BPM, 小節の数]}(4/4)。長さはこの拍の数ぴったり
const SONGS := {"title": [96, 8], "area1": [120, 12], "area2": [92, 8], "area3": [132, 12], "area4": [144, 16]}
const RATE := 44100
const SEAM_MAX := 0.01  # 頭と尻の 1 サンプルの振幅の上限(最大を 1 として)


## WAV のバイト列から {channels, rate, bits, samples(-1〜1 の PackedFloat32Array)}。
func _read_wav(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var riff := f.get_buffer(12)
	if riff.slice(0, 4).get_string_from_ascii() != "RIFF" or riff.slice(8, 12).get_string_from_ascii() != "WAVE":
		return {}
	var out := {}
	while f.get_position() < f.get_length():
		var id := f.get_buffer(4).get_string_from_ascii()
		var size := f.get_32()
		if id == "fmt ":
			var fmt := f.get_buffer(size)
			out["channels"] = fmt.decode_u16(2)
			out["rate"] = fmt.decode_u32(4)
			out["bits"] = fmt.decode_u16(14)
		elif id == "data":
			var data := f.get_buffer(size)
			var s := PackedFloat32Array()
			s.resize(size / 2)
			for i in s.size():
				s[i] = data.decode_s16(i * 2) / 32768.0
			out["samples"] = s
		else:
			f.get_buffer(size)
	return out


func test_wav_shape_length_and_seam() -> bool:
	for track: String in Bgm.TRACKS:
		var w := _read_wav("res://assets/bgm/%s.wav" % track)
		ok(w.has("samples"), "%s.wav を読めない(python tools/gen_bgm.py で作る)" % track)
		if not w.has("samples"):
			continue
		eq([w["channels"], w["rate"], w["bits"]], [1, RATE, 16], "%s: モノラル・44100 Hz・16bit" % track)
		var s: PackedFloat32Array = w["samples"]
		var beats: int = SONGS[track][1] * 4
		var want := roundi(beats * 60.0 / SONGS[track][0] * RATE)
		eq(s.size(), want, "%s: 長さは %d 拍ぴったり" % [track, beats])
		ok(s.size() > 15 * RATE and s.size() < 40 * RATE, "%s: 15〜40 秒(%.1f 秒)" % [track, s.size() / float(RATE)])
		ok(absf(s[0]) <= SEAM_MAX and absf(s[s.size() - 1]) <= SEAM_MAX, "%s: 継ぎ目(頭 %.4f・尻 %.4f)が 0 近く" % [track, s[0], s[s.size() - 1]])
		var peak := 0.0
		var sq := 0.0
		for v: float in s:
			peak = maxf(peak, absf(v))
			sq += v * v
		var rms_db := linear_to_db(sqrt(sq / s.size()))
		# 0.5.2: 兄弟のゲームの曲(RMS −17〜−19 dBFS)に揃えた。0.5.1 までは −37 で小さすぎた(窓で聞くと聞こえない)
		ok(rms_db > -20.0 and rms_db < -16.0, "%s: RMS が −18 dBFS 前後(%.2f)" % [track, rms_db])
		ok(peak <= 0.9, "%s: 最大が −1 dBFS 以下(%.3f)" % [track, peak])
	return true


func test_bgm_loads_and_loops_every_track() -> bool:
	var g: Node = Bgm.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(g)
	eq(g.streams.size(), Bgm.TRACKS.size(), "5 曲とも読めた")
	for track: String in g.streams:
		var st: AudioStreamWAV = g.streams[track]
		var w := _read_wav("res://assets/bgm/%s.wav" % track)
		eq(st.loop_mode, AudioStreamWAV.LOOP_FORWARD, "%s は繰り返す" % track)
		eq(st.loop_begin, 0, "%s の繰り返しは頭から" % track)
		if w.has("samples"):
			ok(absi(st.loop_end - (w["samples"] as PackedFloat32Array).size()) <= 1, "%s の繰り返しは尻まで(%d)" % [track, st.loop_end])
	g.free()
	return true


func test_stage_plays_its_area_track() -> bool:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var m: Node2D = Main.new()
	m.save_path = PATH
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	eq(m.bgm.current, "title", "タイトルではメニューの曲")
	for area in range(1, B.AREAS + 1):
		if FileAccess.file_exists("res://data/stages/%d/1.json" % area):
			m.start_stage(area, 1)
			eq(m.bgm.current, "area%d" % area, "%d-1 は区域 %d の曲" % [area, area])
			ok(m.bgm.player.stream == m.bgm.streams.get("area%d" % area), "区域 %d の曲を入れた" % area)
	m.open_pause("")
	ok(m.bgm.current != "", "一時停止でも止めない")
	m.show_area(1)
	eq(m.bgm.current, "title", "区域選択ではメニューの曲")
	m.free()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	return true


func test_menu_track_does_not_restart_between_menus() -> bool:
	# タイトル → 区域選択 → 設定 → 戻る → タイトル と移っても、メニューの曲は 1 回しか頭から鳴らさない。面に入ると区域の曲、
	# 一時停止から開いた設定では区域の曲のまま、結果の画面も区域の曲、区域選択へ戻るとメニューの曲を頭から
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var m: Node2D = Main.new()
	m.save_path = PATH
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	var n0: int = m.bgm.starts
	eq(m.bgm.current, "title", "タイトル")
	m.show_area(1)
	m.open_settings()
	m.top().chose.emit("back", null)
	m.show_title()
	m.show_area(2)
	eq([m.bgm.current, m.bgm.starts - n0], ["title", 0], "メニューの画面の間では鳴らし直さない")
	ok(m.bgm.player.stream == m.bgm.streams.get("title"), "メニューの曲を入れた")
	m.start_stage(1, 1)
	m.open_pause("")
	m.top().chose.emit("settings", null)
	eq([m.bgm.current, m.bgm.starts - n0], ["area1", 1], "面と、一時停止から開いた設定は区域の曲")
	m.show_area(1)
	eq([m.bgm.current, m.bgm.starts - n0], ["title", 2], "区域選択へ戻るとメニューの曲")
	m.free()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	return true
