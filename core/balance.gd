# 調整値。数値はここだけに置く(INV-7)。§9.10 の初期値は根拠なし(Phase 1 で依頼者が遊んで決める)。
# 「§9.10」と書いた物は仕様書の初期値、書いていない物は Phase 1 で足した値(仕様書に無い)。
# 写し元: knock-chain の core/balance.gd(コミット 242bcba)。CALIB_* は parry-duel の core/balance.gd(コミット df8197f)の値。
extends RefCounted

const TICK_HZ := 120
const MAX_STEPS_PER_FRAME := 8
const SMOKE_SECONDS := 1.0  # --smoke でタイトルを出してから、画面を通す試験へ移るまで(§9.11)
const SMOKE_LATENCY_SECONDS := 0.6  # --smoke でタイミング合わせの画面に押しを流す長さ
const SMOKE_MAX_TICKS := 120 * 600  # 自動で遊ぶ試験の打ち切り(10 分)
const SMOKE_STEPS_PER_FRAME := 400  # --smoke で面の画面を bot で遊ぶ時、1 フレームに回す step の数(実時間を待たない)
const SMOKE_WAIT_SECONDS := 30.0  # --smoke で画面が替わるのを待つ上限
const STAGE_END_SECONDS := 1.5  # 面が済んでから結果の画面へ移るまで(「面クリア」を見せる)
const BENCH_BULLETS := 300  # §8.2: 弾 300 発の時の step の時間
const BENCH_STEPS := 600

# 判定のずれの設定の範囲(FR-19、tick)。既定は 0(R-1 は未測定。設定の画面とタイミング合わせで変える)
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
const HURT_FREEZE_TICKS := 60  # §9.10。被弾の止め(D-8)。この間 core の tick は進まない
const HEAVY_PUSH_SPEED := 420.0  # 重い弾を普通で捕まえた時に押し返される速さ(D-7。仕様書に値は無い)
const CHECKPOINT_DX := 80.0  # やり直す位置: 区画の左端からこれだけ右(D-11。仕様書に値は無い)

# 弾(D-6 の形の大きさ)
const BULLET_RADIUS := {"white": 8.0, "red": 10.0, "heavy": 11.0, "split": 10.0, "orb": 22.0}
# 打ち合い(D-9・FR-10)。段 L の弾の大きさ・速さは 元の値 ×(1 + STEP ×(L − 1))、止めは + RALLY_HITSTOP_STEP ×(L − 1)、敵への傷は L
const RALLY_MAX_LEVEL := 4  # §9.10
const RALLY_RADIUS_STEP := 0.3
const RALLY_SPEED_STEP := 0.2
const RALLY_HITSTOP_STEP := 2
const SPLIT_SPREAD_DEG := 20.0  # 分かれる弾を返した時、3 つの弾の間の角度
const ORB_GROW := 1.5  # 返した大玉が弾を 1 つ巻き込むごとに大きくなる px
const ORB_MAX_RADIUS := 44.0
const BULLET_MARGIN := 64.0  # 画面の外へこれだけ出たら消す

# 敵(§9.6)。体力は §9.6 の値。shielder の体力は仕様書に無い(2 にした)
# ボスの体力と大きさは Phase 3(boss_1)・Phase 4(boss_2〜4)の案(仕様書に無い。Q-5「おすすめで作る」)
const ENEMY_HP := {"turret": 1, "walker": 1, "heavy_gun": 2, "splitter": 1, "orb_mage": 2, "shielder": 2, "sniper": 1,
	"boss_1": 12, "boss_2": 14, "boss_3": 16, "boss_4": 20}
const ENEMY_RADIUS := {"turret": 26.0, "walker": 24.0, "heavy_gun": 30.0, "splitter": 22.0, "orb_mage": 26.0, "shielder": 26.0, "sniper": 22.0,
	"boss_1": 56.0, "boss_2": 50.0, "boss_3": 64.0, "boss_4": 60.0}
# 動き(仕様書に値は無い): 歩く敵は家の位置から左右 range px の間を speed px/秒で往復する(区画の中に収める)。
# boss_2・boss_4 も同じ決まりで宙を往復する(Phase 4 の案。普通で返すと「撃った時の位置」へ飛ぶので外れることがあり、見切りで狙う理由になる)
const PATROL := {"walker": {"speed": 60.0, "range": 160.0}, "shielder": {"speed": 50.0, "range": 140.0}, "orb_mage": {"speed": 20.0, "range": 60.0},
	"boss_2": {"speed": 60.0, "range": 300.0}, "boss_4": {"speed": 36.0, "range": 200.0}}
const BOB_PX := 14.0  # splitter が上下に浮く幅(片側)
const BOB_TICKS := 360  # その周期
# 予兆(§9.10 の TELEGRAPH_MIN_TICKS = 48)。全部の敵が、撃つ前の TELEGRAPH_TICKS の間 telegraph を出す。sniper は照準の線
const TELEGRAPH_MIN_TICKS := 48
const TELEGRAPH_TICKS := {"sniper": 72, "boss_1": 60, "boss_2": 60, "boss_3": 72, "boss_4": 60}  # 書いていない敵は TELEGRAPH_MIN_TICKS

# ボス(§9.6。形と撃ち方は Q-5 で「おすすめで作る」→ Phase 3 の案「嵐の番人」、Phase 4 の案 boss_2〜4。依頼者が後で変えられるようにここに寄せる)。
# 体力が from_hp 以下になると次の段へ移り、patterns を順に撃つ(撃ち方は data/patterns)。動くのは PATROL にあるボスだけ。
# rally_below: 段(level)がこれ未満の返した弾は、盾持ちと同じに打ち合いで返す(D-9)。段がこれ以上の弾は当たり、傷は段の数。
# 段 1 は普通に返せば当たる → 段 2 は 1 度打ち合ってから → 段 3 は 2 度打ち合ってから、と打ち合いを教える。重い弾は転がって避けられる(見切りは要らない)
# boss_1 の体力と段 2 の重い弾は 2026-12-09 の決定で「このまま」。
const BOSS := {
	"boss_1": {"phases": [
		{"from_hp": 12, "patterns": ["boss1_fan3", "boss1_fan3", "boss1_red"], "rally_below": 1},
		{"from_hp": 8, "patterns": ["boss1_fan3", "boss1_heavy"], "rally_below": 2},
		{"from_hp": 4, "patterns": ["boss1_fan5", "boss1_split"], "rally_below": 3},
	]},
	# 霧の渡り鳥(区域 2): 宙を左右に渡る。分かれる弾と大玉を混ぜる。動く的に当てる(見切りで狙う)ことを求める
	"boss_2": {"phases": [
		{"from_hp": 14, "patterns": ["boss2_fan3", "boss2_split"], "rally_below": 1},
		{"from_hp": 9, "patterns": ["boss2_orb", "boss2_fan3", "boss2_split"], "rally_below": 2},
		{"from_hp": 4, "patterns": ["boss2_fan5", "boss2_red", "boss2_split"], "rally_below": 3},
	]},
	# 砂の城塞(区域 3): 床に据わる大きな砦。重い弾(見切りでだけ返せる)と、照準の長い速い弾。届く直前まで待つことを求める
	"boss_3": {"phases": [
		{"from_hp": 16, "patterns": ["boss3_heavy", "boss3_snipe"], "rally_below": 1},
		{"from_hp": 11, "patterns": ["boss3_heavy3", "boss3_red3", "boss3_snipe"], "rally_below": 2},
		{"from_hp": 5, "patterns": ["boss3_heavy", "boss3_split", "boss3_snipe", "boss3_red3"], "rally_below": 3},
	]},
	# 嵐の目(区域 4): ゆっくり宙を動き、弾 5 種を全部使う 4 段。最後の段は段 4 の弾(3 度打ち合った弾)だけが通る
	"boss_4": {"phases": [
		{"from_hp": 20, "patterns": ["boss4_fan5", "boss4_red3"], "rally_below": 1},
		{"from_hp": 15, "patterns": ["boss4_heavy", "boss4_split3", "boss4_orb"], "rally_below": 2},
		{"from_hp": 10, "patterns": ["boss4_snipe", "boss4_heavy", "boss4_fan5"], "rally_below": 3},
		{"from_hp": 5, "patterns": ["boss4_fan5", "boss4_split3", "boss4_red3"], "rally_below": 4},
	]},
}

const AREAS := 4  # 区域の数(§3)
const STAGES_PER_AREA := 5  # 区域ごとの普通の面の数(§3)
const BOSS_STAGE := 6  # ボス面の番号(data/stages/<区域>/6.json)

const SCREEN_W := 1280.0
const SCREEN_H := 720.0

# 設定(FR-21・共通 §4)。揺れは 0・半分・普通、白い光は入り切り。音量は 0〜1 を SFX_STEP ずつ
const SHAKE_LEVELS := {"off": 0.0, "half": 0.5, "full": 1.0}
const SHAKE_ORDER := ["full", "half", "off"]  # 設定の画面で押すたびにこの順に替わる
const DEFAULT_SFX := 0.8
const SFX_STEP := 0.1  # 曲の音量のつまみも同じ刻み
const DEFAULT_BGM := 0.6  # 曲の音量の既定(Phase 4。仕様書に値は無い)
const MASTER_CEILING_DB := -0.3  # 全部の音の和の上限(0.5.2。曲を上げたので、効果音と曲の山が重なっても 0 dBFS を超えない)
const SFX_CEILING_DB := -1.0  # 効果音の母線の上限(Phase 5。弾く・倒した・まとめが同じ時に重なっても割れない)

# 演出(ui)。揺れの大きさは設定の SHAKE_LEVELS を掛け、白い光は設定で切る(共通 §4)
const SHAKE_PARRY := 4.0  # px
const SHAKE_PERFECT := 9.0
const SHAKE_KILL := 7.0
const SHAKE_HURT := 10.0
const SHAKE_MS := 180
const FLASH_MS := 70  # 倒した敵を白く塗って重ねる長さ
const POPUP_MS := 900  # まとめの数の表示
const SPARK_MS := 220  # 弾いた所の輪
const BLINK_MS := 250  # 無敵の間の点滅の半周期(暗い・明るいを 1 つずつ)。0.5.1 までは 80(1 秒に約 6 回)。光に弱い人向けに 1 秒に 3 回を超えない(窓で見た、0.5.2)
const BLINK_ALPHA := 0.55  # 点滅の暗い側の濃さ(0.5.1 までは 0.35。弱くした)
const GATE_W := 12.0  # 先へ進む壁の帯の幅(px)
const HURT_DIM := 0.45  # 被弾の止めの間、画面を暗くする濃さ(INV-6: 揺れ・光の設定に関わらず出す)
const HURT_MARK_PAD := 14.0  # 当たった弾を囲む輪の、弾の縁からの隙間

# 絵(Phase 5。仕様書に値は無い)。敵の動きの長さと背景の流れ方。当たり・時刻は core のまま(絵は描くだけ)
const ATTACK_ART_TICKS := 18  # 撃ってからこの tick の間は「撃った」の絵(後ろへ跳ねる・砲口の火)
const HURT_ART_MS := 200  # 返した弾で傷を受けた(倒れなかった)時の絵の長さ
const DOWN_ART_MS := 420  # 倒れる絵の長さ。進むほど薄くなる(生きている敵と見違えない)
const DOWN_ART_ALPHA := 0.85  # 倒れる絵の始めの濃さ
const BG_PARALLAX := 0.3  # 奥の背景はカメラのこの倍の速さで流れる
const SOLID_LIP := 4.0  # 床と足場の上の縁の太さ(px)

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
