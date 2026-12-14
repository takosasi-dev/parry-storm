# 効果音の再生。assets/sfx/*.wav(tools/gen_sfx.py が作る)を読み、プレイヤーを順繰りに使って重ねて鳴らす。知らない名前・読めないファイルは音なしで続ける。
# 同じ音を同じフレームに重ねない(共通 §4。2 回目からは鳴らさない)。
# 写し元: parry-duel の audio/sfx.gd(コミット df8197f)。Web 用の unlock と音量の設定(Phase 3)を外し、同じフレームの重なりを止めた。
# 鳴らすのは母線 Sfx(音量の設定は main が母線に掛ける。曲は母線 Bgm)。母線 Sfx の出口に上限を置き、重なった音の和が割れないようにする。
extends Node

const BUS := "Sfx"
const B := preload("res://core/balance.gd")

const NAMES: Array = ["parry", "perfect", "whiff", "roll", "hurt", "kill", "multi", "clear",
	"hit", "shield", "rally", "boss_phase", "respawn", "stage_clear"]
# vary で鳴らす時に順に足す音程のずれ(半音)。同じ音が続いても機械的に聞こえないように
const VARY := [0.0, 0.3, -0.25, 0.15, -0.4, 0.4, -0.1]
# 同時に鳴らせる数。1 つのプレイヤーの max_polyphony で重ねると、pitch_scale を変えた時に鳴っている音まで動くので、分けて持つ
const VOICES := 8

var dir := "res://assets/sfx/"
var played := 0  # 再生を始めた回数(テストが読む)
var skipped := 0  # 同じフレームに重なって鳴らさなかった回数(テストが読む)
var last_pitch := 1.0

var _streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _frame := -1
var _this_frame := {}
var _vary_at := {}  # 音の名前 → 次に使う VARY の番号


func _ready() -> void:
	for sound_name: String in NAMES:
		var path := dir + sound_name + ".wav"
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				_streams[sound_name] = stream
	var bi: int = preload("res://audio/bgm.gd").bus(BUS)
	# 同じ時に重なった効果音の和が割れないよう、母線 Sfx の出口に上限(HardLimiter)を 1 つだけ置く
	var has_limiter := false
	for k in AudioServer.get_bus_effect_count(bi):
		has_limiter = has_limiter or AudioServer.get_bus_effect(bi, k) is AudioEffectHardLimiter
	if not has_limiter:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = B.SFX_CEILING_DB
		AudioServer.add_bus_effect(bi, lim)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = BUS
		add_child(voice)
		_voices.append(voice)


func has_sound(sound_name: String) -> bool:
	return _streams.has(sound_name)


## semitones だけ音程を上げて鳴らす。vary なら鳴らすたびに VARY のずれを順に足す。
func play(sound_name: String, semitones: int = 0, vary: bool = false) -> void:
	if not _streams.has(sound_name):
		return
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_this_frame = {}
	if _this_frame.has(sound_name):
		skipped += 1
		return
	_this_frame[sound_name] = true
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	var st := float(semitones)
	if vary:
		var k: int = _vary_at.get(sound_name, 0)
		st += VARY[k % VARY.size()]
		_vary_at[sound_name] = k + 1
	last_pitch = pow(2.0, st / 12.0)
	voice.stream = _streams[sound_name]
	voice.pitch_scale = last_pitch
	voice.play()
	played += 1
