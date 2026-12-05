# 敵の決まり(§9.6): 7 種の動き・撃ち方・予兆。撃つのは、敵が今の区画にいて画面に入っている間だけ(画面の外から撃たない)。
# 撃つ前の TELEGRAPH_TICKS(全部 TELEGRAPH_MIN_TICKS 以上)の間、telegraph に撃つまでの残り tick を出す。sniper は照準の線(ui)。
# 歩く敵は家の位置から左右に往復し、向きは歩く向き(shielder は前に盾)。他は自分の方を向く。返した弾を盾で返すかもここで決める。
extends RefCounted

const B := preload("res://core/balance.gd")

const KINDS := ["turret", "walker", "heavy_gun", "splitter", "orb_mage", "shielder", "sniper"]


## x0・x1 は敵の区画の左右の端(歩く範囲を区画の中に収める)。
static func make(id: int, kind: String, pos: Vector2, pattern: Dictionary, section: int, x0: float, x1: float) -> Dictionary:
	var r := float(B.ENEMY_RADIUS[kind])
	var e := {"id": id, "kind": kind, "pos": pos, "home": pos, "hp": int(B.ENEMY_HP[kind]), "facing": -1, "telegraph": 0,
		"pattern": pattern, "section": section, "timer": 0, "shots": 0, "radius": r, "age": 0, "x0": x0, "x1": x1}
	if B.PATROL.has(kind):
		var range_px: float = B.PATROL[kind]["range"]
		e["lo"] = maxf(pos.x - range_px, x0 + r)
		e["hi"] = minf(pos.x + range_px, x1 - r)
	return e


static func telegraph_ticks(kind: String) -> int:
	return int(B.TELEGRAPH_TICKS.get(kind, B.TELEGRAPH_MIN_TICKS))


## 1 tick。動く → 撃つ時刻を数える → 撃てば弾を bullets に足す。target は自分の体の中心。
static func step(e: Dictionary, target: Vector2, bullets: RefCounted) -> void:
	_move(e, target)
	var p: Dictionary = e["pattern"]
	var interval := int(p["interval_ticks"])
	e["timer"] += 1
	if e["timer"] >= interval:
		e["timer"] = 0
		_shoot(e, target, bullets)
	var left: int = interval - int(e["timer"])
	e["telegraph"] = left if left <= telegraph_ticks(e["kind"]) else 0


static func _move(e: Dictionary, target: Vector2) -> void:
	e["age"] += 1
	var kind: String = e["kind"]
	if B.PATROL.has(kind):  # 往復。端で向きを変える
		var v: float = B.PATROL[kind]["speed"] / B.TICK_HZ
		var x: float = e["pos"].x + v * e["facing"]
		if x <= e["lo"]:
			x = e["lo"]
			e["facing"] = 1
		elif x >= e["hi"]:
			x = e["hi"]
			e["facing"] = -1
		e["pos"] = Vector2(x, e["pos"].y)
		return
	if kind == "splitter":  # 宙に浮いて上下に揺れる
		e["pos"] = e["home"] + Vector2(0.0, B.BOB_PX * sin(TAU * int(e["age"]) / B.BOB_TICKS))
	e["facing"] = -1 if target.x < e["pos"].x else 1


static func _shoot(e: Dictionary, target: Vector2, bullets: RefCounted) -> void:
	var p: Dictionary = e["pattern"]
	var kind := bullet_kind(p, e["shots"])
	e["shots"] += 1
	var aim: Vector2 = (target - e["pos"]).normalized()  # aim: "player"(撃ち方はこれだけ)
	var n := int(p["count"])
	var spread := deg_to_rad(float(p["spread_deg"]))
	for i in n:
		var a := 0.0 if n == 1 else -spread / 2.0 + spread * i / (n - 1)
		bullets.spawn(kind, e["pos"], aim.rotated(a) * float(p["speed"]), e["id"], e["section"])


## 撃ち方の "bullet" は文字列か、撃つたびに順に使う配列(区画 3 の「赤と白を順に撃つ」のため。§9.7 に足した)。
static func bullet_kind(p: Dictionary, shot: int) -> String:
	var k: Variant = p["bullet"]
	if k is Array:
		return k[shot % k.size()]
	return k


## 返した弾 b を、敵 e が盾で返すか(D-9)。shielder の前(向いている側)から来た段 RALLY_MAX_LEVEL 未満の弾だけ。
## 後ろから来た弾と、段 4 の弾は盾を貫いて当たる(§10)。
static func blocks(e: Dictionary, b: Dictionary) -> bool:
	if e["kind"] != "shielder" or int(b["level"]) >= B.RALLY_MAX_LEVEL:
		return false
	return (b["vel"] as Vector2).x * float(e["facing"]) < 0.0
