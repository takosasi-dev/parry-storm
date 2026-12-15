# 文言。画面に出す文字はここだけに置く(INV-7)。変えたら python tools/subset_font.py で字体を作り直す(tests/test_font.gd が見る)。
# 写し元: knock-chain の core/strings.gd(コミット 242bcba)。
extends RefCounted

const TITLE := "ParryStorm"
const SUBTITLE := "弾を弾き返して、敵をまとめて落とす"
const STAGE_ERROR := "面を読めない: "
const BOSS_NAMES := {"boss_1": "嵐の番人", "boss_2": "霧の渡り鳥", "boss_3": "砂の城塞", "boss_4": "嵐の目"}  # ボスの名前(Q-5 の案。仮)。区域 N のボスは boss_N
const SAVE_BROKEN := "保存を読めなかったので、新しく始めた(読めなかった物は save.broken.json に残した)"

# タイトル
const START := "はじめる"
const SETTINGS := "設定"
const QUIT := "終わる"

# 区域選択
const AREA_TITLE := "区域と面を選ぶ"
const NOT_PLAYED := "まだ"
const BACK_BUTTON := "もどる"

# 結果
const NEW_BEST := "最高を更新"
const NEXT := "次の面"
const RETRY := "もう一度"
const TO_AREA := "区域選択へ"

# 一時停止
const PAUSE_TITLE := "一時停止"
const RESUME := "続ける"
const RESTART := "最初からやり直す"
const PAUSE_FOCUS := "窓から離れたので止めた"
const PAUSE_PAD := "ゲームパッドが抜けたので止めた"

# 設定
const SET_SFX := "効果音の音量"
const SET_BGM := "曲の音量"
const SET_SHAKE := "画面の揺れ"
const SET_FLASH := "白い光"
const SET_OFFSET := "判定のずれ"
const SET_OFFSET_NOTE := "押すのが遅れがちなら +、早すぎるなら −。タイミング合わせで測って決められる"
const SET_CALIB := "タイミング合わせ"
const SET_KEYS := "キーの割り当て"
const SHAKE_NAMES := {"full": "普通", "half": "半分", "off": "なし"}
const ON := "あり"
const OFF := "なし"

# キーの割り当て(FR-22)
const KEYS_TITLE := "キーの割り当て(キーボード)"
const KEYS_GUIDE := "変えたい動作を選んで、新しいキーを押す。Esc でやめる。ゲームパッドは変わらない"
const KEYS_WAIT := "キーを押す"
const KEYS_RESET := "初期に戻す"
const ACTION_NAMES := {"move_left": "左へ走る", "move_right": "右へ走る", "aim_up": "上を向く", "aim_down": "下を向く",
	"jump": "跳ぶ", "parry": "弾く", "roll": "転がる", "pause": "一時停止"}

# タイミング合わせ(FR-18)と、押してから描くまでの遅れ(Phase 0 の遅れを測る画面をここにまとめた)
const CALIB_TITLE := "タイミング合わせ"
const CALIB_GUIDE := "弾が体に届く瞬間に、弾くのキー(パッドは X か RB)を押す(8 発)"
const CALIB_FAILED := "測れなかった(数えられる押しが少ない)"
const CALIB_AGAIN := "もう一度測る"
const LAT_NOTE := "遅れ: Godot が押しを受けてから、そのフレームを描き終えるまで(OS と画面の遅れは入らない)"


static func stage_clear(grade: String) -> String:
	return "面クリア   評価 %s" % grade


static func section(index: int, total: int) -> String:
	return "区画 %d / %d" % [index + 1, total]


static func respawn(index: int) -> String:
	return "区画 %d の入口から" % (index + 1)


static func rally(level: int) -> String:
	return "打ち合い 段 %d" % level


static func multi(count: int) -> String:
	return "%d 体まとめ" % count


static func offset_note(ticks: int) -> String:
	return "判定のずれ %+d tick" % ticks


static func boss_rally(level: int) -> String:
	return "段 %d の弾から通る" % level


## 面の画面の下の操作の案内。キーの名前は今の割り当て(キーの割り当てを変えると変わる)。
static func hint(k: Dictionary) -> String:
	return "走る %s/%s   跳ぶ %s   弾く %s(%s/%s/%s/%s で向き)   転がる %s   一時停止 %s" % [k["move_left"], k["move_right"], k["jump"],
		k["parry"], k["aim_up"], k["aim_down"], k["move_left"], k["move_right"], k["roll"], k["pause"]]


const DEV_STATUS := "Phase 5 前半"  # README の一番上の「開発の状況: 」と揃える(tests/test_screens.gd が見る)


static func version(v: String) -> String:
	return "版 %s(開発の状況: %s)" % [v, DEV_STATUS]


static func time_text(ticks: int, hz: int) -> String:
	@warning_ignore("integer_division")
	var s := ticks / hz
	@warning_ignore("integer_division")
	return "%d:%02d" % [s / 60, s % 60]


static func area_tab(area: int, open: bool, has_stages: bool) -> String:
	if not open:
		return "区域 %d(まだ開いていない)" % area
	if not has_stages:
		return "区域 %d(準備中)" % area
	return "区域 %d" % area


static func stage_row(area: int, number: int, is_boss: bool, boss_name: String, best: String) -> String:
	var head := "%d-%d  ボス  %s" % [area, number, boss_name] if is_boss else "%d-%d" % [area, number]
	return "%s      %s" % [head, best]


static func best_text(grade: String, time: String) -> String:
	return "評価 %s   %s" % [grade, time]


static func result_title(stage_id: String) -> String:
	return "%s  クリア" % stage_id


static func result_line(hurts: int, multis: int, time: String) -> String:
	return "被弾 %d    まとめ %d    時間 %s" % [hurts, multis, time]


static func result_prev(best: String) -> String:
	return "これまでの最高: %s" % best


static func area_opened(area: int) -> String:
	return "区域 %d が開いた" % area


static func sfx_value(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


static func offset_value(ticks: int, ms: float) -> String:
	return "%+d tick(%+.0f ms)" % [ticks, ms]


static func key_row(action_name: String, key: String) -> String:
	return "%s      %s" % [action_name, key]


static func calib_count(n: int, total: int) -> String:
	return "%d / %d" % [n, total]


static func calib_now(ticks: int, ms: float) -> String:
	return "今の差 %+d tick(%+.0f ms)" % [ticks, ms]


static func calib_result(median_ticks: int, median_ms: float, sd_ms: float, suggest: int) -> String:
	return "この回: 中央値 %+d tick(%+.0f ms)  標準偏差 %.1f ms    提案する判定のずれ %+d tick" % [median_ticks, median_ms, sd_ms, suggest]


static func calib_total(n: int, median: float, sd: float) -> String:
	return "これまでの全部: %d 回  中央値 %+.0f ms  標準偏差 %.1f ms" % [n, median, sd]


static func calib_use(ticks: int) -> String:
	return "このずれを使う(%+d tick)" % ticks


static func calib_current(ticks: int) -> String:
	return "今の判定のずれ %+d tick" % ticks


static func lat_stats(n: int, p50: float, p95: float, top: float) -> String:
	return "遅れ: 回数 %d    中央値 %.1f ms    95%% 値 %.1f ms    最大 %.1f ms" % [n, p50, p95, top]
