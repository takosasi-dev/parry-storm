# 文言。画面に出す文字はここだけに置く(INV-7)。
# 写し元: knock-chain の core/strings.gd(コミット 242bcba)。
extends RefCounted

const TITLE := "ParryStorm"
const BACK := "Esc: もどる"
const HINT := "A/D 走る   Space 跳ぶ   J 弾く(W/S/A/D で向き)   K 転がる      L 遅れを測る   C タイミング合わせ"
const STAGE_ERROR := "面を読めない: "

const LAT_TITLE := "遅れを測る"
const LAT_GUIDE := "J(パッドは X か RB)を何回も押す。押すと右の四角が白くなる"
const LAT_NOTE := "測っているのは Godot が押しを受けてから、そのフレームを描き終えるまで(OS と画面の遅れは入らない)"
const LAT_NONE := "まだ押していない"
const VSYNC_NAMES := ["無効", "有効", "適応", "メールボックス"]  # DisplayServer.VSYNC_* の順

const CALIB_TITLE := "タイミング合わせ(試作)"
const CALIB_GUIDE := "弾が体に届く瞬間に J(パッドは X か RB)を押す(8 発)"
const CALIB_AGAIN := "J でもう一度測る"
const CALIB_FAILED := "測れなかった(数えられる押しが少ない)"


static func stage_clear(grade: String, hurts: int, multis: int, seconds: int) -> String:
	@warning_ignore("integer_division")
	return "面クリア   評価 %s   被弾 %d   まとめ %d   時間 %d:%02d      J でもう一度" % [grade, hurts, multis, seconds / 60, seconds % 60]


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


static func lat_stats(n: int, p50: float, p95: float, top: float) -> String:
	return "回数 %d    中央値 %.1f ms    95%% 値 %.1f ms    最大 %.1f ms" % [n, p50, p95, top]


static func lat_frame(p50: float, p95: float, vsync: String, hz: float) -> String:
	return "1 フレームの時間: 中央値 %.1f ms  95%% 値 %.1f ms    垂直同期 %s    画面 %.0f Hz" % [p50, p95, vsync, hz]


static func calib_count(n: int, total: int) -> String:
	return "%d / %d" % [n, total]


static func calib_now(ticks: int, ms: float) -> String:
	return "今の差 %+d tick(%+.0f ms)" % [ticks, ms]


static func calib_result(median_ticks: int, median_ms: float, sd_ms: float, suggest: int) -> String:
	return "この回: 中央値 %+d tick(%+.0f ms)  標準偏差 %.1f ms    提案する判定のずれ %+d tick" % [median_ticks, median_ms, sd_ms, suggest]


static func calib_total(n: int, median: float, sd: float) -> String:
	return "これまでの全部: %d 回  中央値 %+.0f ms  標準偏差 %.1f ms" % [n, median, sd]
