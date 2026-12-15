# 曲の再生(FR-25)。assets/bgm/<名前>.wav(tools/gen_bgm.py が作る。git に入れない。title はメニュー、area<N> は区域)を読み、頭から尻までの繰り返しを付けて鳴らす。
# 鳴らすのは母線 Bgm(音量の設定は main が母線に掛ける)。読めない曲は鳴らさずに続ける(--smoke が 5 曲とも読めて繰り返すかを見る)。
# 同じ曲を頼まれた時は鳴らし直さない(メニューの画面を移っても頭に戻らない)。写し元: parry-duel の audio/bgm.gd(コミット 09638dc)。
extends Node

const TRACKS: Array = ["title", "area1", "area2", "area3", "area4"]
const BUS := "Bgm"
const B := preload("res://core/balance.gd")

var dir := "res://assets/bgm/"
var streams := {}  # 曲の名前 → AudioStreamWAV(読めた曲だけ)
var current := ""  # 頼まれている曲。"" は無し(テストと --smoke が読む)
var starts := 0  # 曲を頭から鳴らし始めた回数(同じ曲で鳴らし直さないことをテストが見る)
var player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # 一時停止の画面の間も鳴り続ける
	bus(BUS)
	player = AudioStreamPlayer.new()
	player.bus = BUS
	add_child(player)
	for track: String in TRACKS:
		var path := dir + track + ".wav"
		if not ResourceLoader.exists(path):
			continue
		var s := load(path) as AudioStreamWAV
		if s == null:
			continue
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = frames(s)
		streams[track] = s


## 曲の長さ(サンプルの数)。
static func frames(s: AudioStreamWAV) -> int:
	return roundi(s.get_length() * s.mix_rate)


func play(track: String) -> void:
	if track == current:
		return
	current = track
	starts += 1
	player.stop()
	if streams.has(track):
		player.stream = streams[track]
		player.play()


func stop() -> void:
	current = ""
	player.stop()


## 母線 bus_name が無ければ作って Master へ送る(効果音の Sfx もここで作る)。母線の番号を返す。
## Master の出口に上限(HardLimiter、MASTER_CEILING_DB)を 1 つだけ置く。0.5.2 で曲を RMS −18 dBFS 前後まで上げたので、
## 効果音(母線 Sfx の上限 −1 dBFS)と曲の山が重なると和が 1 を超えうる(既定の音量で最大 約 1.3)。
static func bus(bus_name: String) -> int:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, "Master")
	var has_limiter := false
	for k in AudioServer.get_bus_effect_count(0):
		has_limiter = has_limiter or AudioServer.get_bus_effect(0, k) is AudioEffectHardLimiter
	if not has_limiter:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = B.MASTER_CEILING_DB
		AudioServer.add_bus_effect(0, lim)
	return i
