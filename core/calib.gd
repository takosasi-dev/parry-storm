# タイミング合わせの進行と計算(FR-18)。弾を CALIB_INTERVAL ごとに CALIB_COUNT 発、右から体へ飛ばし、押したずれ(tick)を集める。
# 判定のずれは足さない(素の差を測る)。弾 1 発につき最初の押しだけを数える。中央値・標準偏差・95% 値の計算もここに 1 つだけ置く。
# 写し元: parry-duel の core/calib.gd(コミット df8197f)。攻撃の頭を、右から体へ飛ぶ弾に変えた。切り詰めは FR-19 の ±10。
extends RefCounted

const B := preload("res://core/balance.gd")

var tick := 0
var done := false
var diffs: Array = []  # 弾ごとの差(押した tick − 届く tick)。押していなければ null
var last_diff: Variant = null  # 直前の数えた押しの差
var _shots: Array = []
var _want := false
var _events: Array = []


func _init() -> void:
	for k in B.CALIB_COUNT:
		var start: int = B.CALIB_LEAD + k * B.CALIB_INTERVAL
		_shots.append({"id": k + 1, "start": start, "contact": start + B.CALIB_TRAVEL})
		diffs.append(null)


func press() -> void:
	_want = true


func events() -> Array:
	return _events


func step() -> void:
	_events = []
	if done:
		_want = false
		return
	if _want:
		_want = false
		_press_now()
	for s: Dictionary in _shots:
		if s["start"] == tick:
			_events.append({"type": "shot", "shot": s, "tick": tick})
	if tick >= _shots[B.CALIB_COUNT - 1]["contact"] + B.CALIB_TAIL:
		done = true
		_events.append({"type": "calib_done", "tick": tick})
	tick += 1


func _press_now() -> void:
	var best := 0
	for k in B.CALIB_COUNT:
		if absi(tick - _shots[k]["contact"]) < absi(tick - _shots[best]["contact"]):
			best = k
	var d: int = tick - _shots[best]["contact"]
	if absi(d) > B.CALIB_MAX_DIFF or diffs[best] != null:
		_events.append({"type": "calib_miss", "tick": tick})
		return
	diffs[best] = d
	last_diff = d
	_events.append({"type": "calib_hit", "shot": _shots[best], "diff": d, "index": best, "tick": tick})


## 描画用。shots は、まだ押されておらず、届く tick を CALIB_MAX_DIFF より過ぎていない物。
## 各弾の x は「体の中心から右へ何 px か」(届く tick で BODY_RADIUS + 弾の半径)。count は済んだ弾の数。
func snapshot() -> Dictionary:
	var live: Array = []
	var count := 0
	for k in B.CALIB_COUNT:
		var s: Dictionary = _shots[k]
		if diffs[k] != null or tick > s["contact"] + B.CALIB_MAX_DIFF:
			count += 1
		elif tick >= s["start"]:
			var left: int = s["contact"] - tick  # 届くまでの残り tick(過ぎると負)
			live.append({"id": s["id"], "x": B.BODY_RADIUS + B.CALIB_BULLET_RADIUS + left * B.CALIB_SPEED / B.TICK_HZ, "left": left})
	return {"tick": tick, "shots": live, "count": count, "last_diff": last_diff, "done": done}


## 最初の CALIB_SKIP 発を除いた、数えた差(tick)。
func valid_diffs() -> Array:
	var out: Array = []
	for k in range(B.CALIB_SKIP, B.CALIB_COUNT):
		if diffs[k] != null:
			out.append(diffs[k])
	return out


## 提案する判定のずれ(tick)。測れなかった時は null。
func result() -> Variant:
	return suggest(valid_diffs())


## 差の配列から、中央値を OFFSET_MIN〜OFFSET_MAX に切り詰めて返す。数えた差が CALIB_MIN_VALID 個未満なら null。
## 押すのが遅れがちな人(差が正)には正のずれを提案する(§9.5: 残り tick に足す。§10 の「ずれの設定が正」)。
static func suggest(valid: Array) -> Variant:
	if valid.size() < B.CALIB_MIN_VALID:
		return null
	return clampi(int(median(valid)), B.OFFSET_MIN, B.OFFSET_MAX)


static func ticks_to_ms(ticks: float) -> float:
	return ticks * 1000.0 / B.TICK_HZ


## 中央値。偶数個なら小さい方の中央(切り詰める前の値が整数のままになる)。空なら 0。
static func median(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var s := values.duplicate()
	s.sort()
	@warning_ignore("integer_division")
	return float(s[(s.size() - 1) / 2])


## 標本の標準偏差(n − 1 で割る)。2 個未満なら 0。
static func sd(values: Array) -> float:
	var n := values.size()
	if n < 2:
		return 0.0
	var mean := 0.0
	for v: Variant in values:
		mean += float(v) / n
	var sq := 0.0
	for v: Variant in values:
		sq += (float(v) - mean) * (float(v) - mean)
	return sqrt(sq / (n - 1))


## 95% 値(小さい順に並べて ceil(0.95 n) 番目)。空なら 0。
static func p95(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var s := values.duplicate()
	s.sort()
	return float(s[mini(int(ceil(s.size() * 0.95)) - 1, s.size() - 1)])
