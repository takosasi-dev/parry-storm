# 調整値。数値はここだけに置く(INV-7)。仕様書 §9.10 の値は Phase 1 から足す(初期値は根拠なし)。
# Phase 0 では刻み・1 フレームの上限・タイミング合わせ・遅れを測る画面の値だけを使う。
# 写し元: knock-chain の core/balance.gd(コミット 242bcba)。CALIB_* は parry-duel の core/balance.gd(コミット df8197f)の値。
extends RefCounted

const TICK_HZ := 120
const MAX_STEPS_PER_FRAME := 8
const SMOKE_SECONDS := 1.0  # --smoke で絵の画面を出してから、遅れを測る画面へ移るまで(§9.11)
const SMOKE_LATENCY_SECONDS := 0.6  # --smoke で遅れを測る画面に押しを流す長さ
const SMOKE_PRESS_EVERY := 4  # --smoke で何フレームごとに押すか

# 判定のずれの設定の範囲(FR-19、tick)
const OFFSET_MIN := -10
const OFFSET_MAX := 10

# タイミング合わせ(FR-18)。弾を CALIB_INTERVAL ごとに CALIB_COUNT 発、右から体へ飛ばす
const CALIB_COUNT := 8
const CALIB_SKIP := 2  # 最初の 2 発は慣らしで、提案に使わない
const CALIB_MIN_VALID := 4  # 数える押しがこれより少なければ「測れなかった」
const CALIB_INTERVAL := 144
const CALIB_TRAVEL := 96  # 弾が出てから体に届くまで
const CALIB_MAX_DIFF := 36  # これより離れた押しは数えない(空振り)
const CALIB_LEAD := 60  # 最初の弾が出るまで
const CALIB_TAIL := 60  # 最後の弾が届いてから終わりまで
const CALIB_SPEED := 600.0  # 弾の速さ(px/秒)
const BODY_RADIUS := 24.0  # 体の半径(px)。弾の縁がここに届いた時が「当たる時刻」(§9.5 の残り tick の 0)
const CALIB_BULLET_RADIUS := 10.0

# 遅れを測る画面
const LAT_MAX_SAMPLES := 400
const LAT_FLASH_FRAMES := 6  # 押した後、白い四角を出しておくフレームの数(カメラで撮って数える時の目印)
