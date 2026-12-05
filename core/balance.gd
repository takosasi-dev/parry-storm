# 調整値。数値はここだけに置く(INV-7)。§9.10 の初期値は根拠なし(Phase 1 で依頼者が遊んで決める)。
# 「§9.10」と書いた物は仕様書の初期値、書いていない物は Phase 1 で足した値(仕様書に無い)。
# 写し元: knock-chain の core/balance.gd(コミット 242bcba)。CALIB_* は parry-duel の core/balance.gd(コミット df8197f)の値。
extends RefCounted

const TICK_HZ := 120
const MAX_STEPS_PER_FRAME := 8
const SMOKE_SECONDS := 1.0  # --smoke で面の画面を出してから、自動で遊ぶ試験へ移るまで(§9.11)
const SMOKE_LATENCY_SECONDS := 0.6  # --smoke で遅れを測る画面に押しを流す長さ
const SMOKE_PRESS_EVERY := 4  # --smoke で何フレームごとに押すか
const SMOKE_MAX_TICKS := 120 * 120  # 自動で遊ぶ試験の打ち切り(2 分)
const BENCH_BULLETS := 300  # §8.2: 弾 300 発の時の step の時間
const BENCH_STEPS := 600

# 判定のずれの設定の範囲(FR-19、tick)。既定は 0(R-1 は未測定。起動引数 --offset=N で変えられる)
const OFFSET_MIN := -10
const OFFSET_MAX := 10
const OFFSET_DEFAULT := 0

# 弾く(§9.10)
const STANCE_TICKS := 12  # 構えの長さ(100 ms)
const PERFECT_TICKS := 6  # 見切りになる残り tick(50 ms)
const WHIFF_TICKS := 40  # 空振りの硬直
const PARRY_RADIUS := 72.0  # 弾く輪の半径(px)
const PERFECT_SPEED_MUL := 1.5  # 見切りの速さ
const PIERCE_MAX := 3  # 見切りの弾が貫く数
const PERFECT_RADIUS_MUL := 1.5  # 見切りで返した弾の大きさ(D-3「大きくなる」。仕様書に値は無い)
const MAX_BULLETS := 300  # INV-5

# ヒットストップ(§9.10: 普通 3・見切り 6・まとめ 1 体ごと +2・上限 14)。
# 弾いた時は普通か見切りの値。返した弾が倒した時は、その弾の普通か見切りの値 + 2 ×(その弾が倒した数 − 1)
const HITSTOP_PARRY := 3
const HITSTOP_PERFECT := 6
const HITSTOP_PER_KILL := 2
const HITSTOP_MAX := 14

# 自分。位置は足元。体は足元から BODY_CENTER_Y 上の、半径 BODY_RADIUS の円(§9.5 の「体の半径」)
const PLAYER_HP := 5  # §9.10
const BODY_CENTER_Y := 54.0  # 足元から体の中心まで(0.9 m。1 m = 60 px)
const PLAYER_HALF_W := 14.0  # 床と壁に当たる箱の半分の幅
const PLAYER_H := 100.0  # 床と壁に当たる箱の高さ
const RUN_SPEED := 300.0  # px/秒
const RUN_ACCEL := 2400.0  # px/秒²(地上)
const AIR_ACCEL := 1600.0
const GRAVITY := 2400.0
const JUMP_SPEED := 780.0  # 押し続けた時の高さ約 127 px
const JUMP_CUT_SPEED := 300.0  # 離した時、上向きの速さをここまで落とす(FR-1: 押す長さで高さが変わる)
const FALL_MAX := 1200.0
const ROLL_TICKS := 24  # §9.10
const ROLL_COOLDOWN := 36  # §9.10。転がり終わってから次に転がれるまで
const ROLL_SPEED := 480.0
const HURT_INVULN_TICKS := 60  # 被弾の後の短い無敵(FR-14)

# 弾(D-6 の形の大きさ)
const BULLET_RADIUS := {"white": 8.0, "red": 10.0}
const BULLET_MARGIN := 64.0  # 画面の外へこれだけ出たら消す

# 敵(§9.6)
const ENEMY_HP := {"turret": 1}
const ENEMY_RADIUS := {"turret": 26.0}

const SCREEN_W := 1280.0
const SCREEN_H := 720.0

# 演出(ui)。揺れは起動引数 --shake=0|0.5|1、白い光は --flash=0|1 で切る(共通 §4)
const SHAKE_PARRY := 4.0  # px
const SHAKE_PERFECT := 9.0
const SHAKE_KILL := 7.0
const SHAKE_HURT := 10.0
const SHAKE_MS := 180
const FLASH_MS := 70  # 倒した敵を白く塗って重ねる長さ
const POPUP_MS := 900  # まとめの数の表示
const SPARK_MS := 220  # 弾いた所の輪
const BLINK_MS := 80  # 無敵の間の点滅の周期
const GATE_W := 12.0  # 先へ進む壁の帯の幅(px)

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
