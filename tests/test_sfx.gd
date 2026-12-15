# 効果音のテスト(Phase 5): tools/gen_sfx.py の WAV が全部あって割れない(最大が −1 dBFS 以下)・頭と尻が静か・
# core の出す出来事のうち音にする物が全部鳴る・続けて鳴る音は音程を揺らし、情報を出す音(見切り・まとめ・段)は揺らさない。鳴らして聞く確かめはしない。
extends "res://tests/suite.gd"

const Sfx := preload("res://audio/sfx.gd")
const StageView := preload("res://ui/stage_view.gd")
const StageStore := preload("res://core/stage_store.gd")

const PEAK_MAX := 0.8913  # −1 dBFS
const EDGE_MAX := 0.02  # 頭と尻の 1 サンプルの振幅の上限


## 16bit モノラルの WAV の標本(-1〜1)。読めなければ空。
func _samples(path: String) -> PackedFloat32Array:
	var f := FileAccess.open(path, FileAccess.READ)
	var out := PackedFloat32Array()
	if f == null:
		return out
	f.get_buffer(12)
	while f.get_position() < f.get_length():
		var id := f.get_buffer(4).get_string_from_ascii()
		var size := f.get_32()
		if id == "data":
			var data := f.get_buffer(size)
			out.resize(size / 2)
			for i in out.size():
				out[i] = data.decode_s16(i * 2) / 32768.0
			return out
		f.get_buffer(size)
	return out


func test_every_sound_exists_and_does_not_clip() -> bool:
	for n: String in Sfx.NAMES:
		var s := _samples("res://assets/sfx/%s.wav" % n)
		ok(s.size() > 1000, "%s.wav を読めない(python tools/gen_sfx.py)" % n)
		if s.size() <= 1000:
			continue
		var peak := 0.0
		for v: float in s:
			peak = maxf(peak, absf(v))
		ok(peak <= PEAK_MAX and peak > 0.05, "%s: 最大 %.3f(−1 dBFS 以下で鳴っている)" % [n, peak])
		ok(absf(s[0]) <= EDGE_MAX and absf(s[s.size() - 1]) <= EDGE_MAX, "%s: 頭と尻が静か" % n)
	return true


func test_events_play_their_sound() -> bool:
	var v: Node2D = StageView.new()
	v.stage = StageStore.load_stage(1, 1)["stage"]
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	var events := {
		"parry": {"type": "parry", "perfect": false}, "perfect": {"type": "parry", "perfect": true}, "whiff": {"type": "whiff"},
		"roll": {"type": "roll"}, "hurt": {"type": "hurt"}, "kill": {"type": "return_hit", "killed": true},
		"hit": {"type": "return_hit", "killed": false}, "multi": {"type": "multi_kill", "count": 2},
		"shield": {"type": "shield"}, "rally": {"type": "rally", "level": 2}, "boss_phase": {"type": "boss_phase"},
		"respawn": {"type": "respawn"}, "clear": {"type": "section_clear"}, "stage_clear": {"type": "stage_clear"},
	}
	eq(events.size(), Sfx.NAMES.size(), "音の全部に出来事がある")
	for n: String in events:
		ok(v.sfx.has_sound(n), "%s を読めた" % n)
		var before: int = v.sfx.played
		v.sfx._this_frame = {}  # 同じフレームの重なり止めを外して 1 つずつ見る
		v._sound(events[n])
		eq(v.sfx.played - before, 1, "%s の出来事で 1 回鳴る" % n)
	v.free()
	return true


func test_sfx_bus_has_one_limiter() -> bool:
	# 1 つずつは割れなくても、同じ時に重なる音(見切り + 倒した + まとめ など)の和は 1 を超える
	# (WAV を頭でそろえて足し、既定の音量 0.8 を掛けた最大: 見切り+まとめ 1.23・被弾+倒した 1.16)。母線 Sfx の上限で止める
	var a: Node = Sfx.new()
	var b: Node = Sfx.new()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(a)
	root.add_child(b)  # 2 つ目の効果音の再生(面を何度始めても)で上限が増えない
	var bi := AudioServer.get_bus_index(Sfx.BUS)
	var limiters: Array = []
	for k in AudioServer.get_bus_effect_count(bi):
		if AudioServer.get_bus_effect(bi, k) is AudioEffectHardLimiter:
			limiters.append(AudioServer.get_bus_effect(bi, k))
	eq(limiters.size(), 1, "母線 Sfx に上限が 1 つ")
	if limiters.size() == 1:
		ok((limiters[0] as AudioEffectHardLimiter).ceiling_db <= -1.0, "上限は −1 dBFS 以下")
	var master: Array = []
	for k in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, k) is AudioEffectHardLimiter:
			master.append(AudioServer.get_bus_effect(0, k))
	eq(master.size(), 1, "Master に上限が 1 つ(曲と効果音の和が 0 dBFS を超えない。0.5.2 で曲を上げた)")
	if master.size() == 1:
		ok((master[0] as AudioEffectHardLimiter).ceiling_db < 0.0, "Master の上限は 0 dBFS 未満")
	a.free()
	b.free()
	return true


func test_repeated_sounds_vary_pitch_but_info_sounds_do_not() -> bool:
	var s: Node = Sfx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(s)
	var pitches := {}
	for i in 5:
		s._this_frame = {}
		s.play("kill", 0, true)
		pitches[snappedf(s.last_pitch, 0.0001)] = true
	ok(pitches.size() >= 4, "倒した音は鳴らすたびに音程が揺れる(%d 通り)" % pitches.size())
	ok(pitches.keys().all(func(p: float) -> bool: return absf(12.0 * log(p) / log(2.0)) <= 0.5), "揺れは半音の半分まで")
	for i in 3:
		s._this_frame = {}
		s.play("perfect")
		eq(s.last_pitch, 1.0, "見切りの音程は揺らさない")
	s._this_frame = {}
	s.play("rally", 2)
	ok(absf(s.last_pitch - pow(2.0, 2.0 / 12.0)) < 0.0001, "打ち合いの段は決まった音程")
	s.free()
	return true
