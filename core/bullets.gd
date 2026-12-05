# 弾の全部(敵の弾と返した弾)を持ち、位置を進める。弾の位置を進めるのはここだけ(INV-2)。
# 数は MAX_BULLETS を超えない(INV-5。超える分は出さない)。画面の外へ出た弾と、床・壁に当たった弾は消す(§10: 反射しない)。
# 向きと持ち主を変えるのは parry.gd(返す時)。ここは決めない。
extends RefCounted

const B := preload("res://core/balance.gd")

## 弾 1 つ: {id, kind, pos, vel, owner, level, radius, shooter, touch, perfect, pierce, kills, hit}
## touch: 体に重なってからの tick 数(重なっていなければ -1。parry.gd が数える)。hit: 返した弾が当てた敵の id。
## section: 撃った敵の区画。返した弾はこの区画より先の区画の敵に当たらない(world.gd)
## speed0・radius0: 撃った時の速さと大きさ(返す・打ち合いの速さと大きさは、ここから段で計算し直す。積み上がらないように)
## rallied: 盾で返されて来た弾(もう一度弾くと段が上がる、D-9)
var list: Array = []
var _next_id := 1


## 敵の弾を出す。上限なら出さずに -1。
func spawn(kind: String, pos: Vector2, vel: Vector2, shooter: int, section: int = 0) -> int:
	if list.size() >= B.MAX_BULLETS:
		return -1
	var id := _next_id
	_next_id += 1
	list.append({"id": id, "kind": kind, "pos": pos, "vel": vel, "owner": "enemy", "level": 1,
		"radius": float(B.BULLET_RADIUS[kind]), "shooter": shooter, "touch": -1, "perfect": false,
		"pierce": 0, "kills": 0, "hit": [], "section": section, "speed0": vel.length(),
		"radius0": float(B.BULLET_RADIUS[kind]), "rallied": false})
	return id


## b の写しを新しい id で足す(分かれる弾、FR-9)。上限なら足さずに {}。
func clone(b: Dictionary) -> Dictionary:
	if list.size() >= B.MAX_BULLETS:
		return {}
	var c := b.duplicate(true)
	c["id"] = _next_id
	_next_id += 1
	list.append(c)
	return c


## 1 tick 進める。view は消す範囲(画面)、rects は床と壁(Rect2 の配列)。
func step(view: Rect2, rects: Array) -> void:
	var dt := 1.0 / B.TICK_HZ
	var keep: Array = []
	var area := view.grow(B.BULLET_MARGIN)
	for b: Dictionary in list:
		b["pos"] += b["vel"] * dt
		if area.has_point(b["pos"]) and not _in_rect(b["pos"], rects):
			keep.append(b)
	list = keep


func remove(id: int) -> void:
	list = list.filter(func(b: Dictionary) -> bool: return b["id"] != id)


func get_by_id(id: int) -> Dictionary:
	for b: Dictionary in list:
		if b["id"] == id:
			return b
	return {}


static func _in_rect(p: Vector2, rects: Array) -> bool:
	for r: Rect2 in rects:
		if r.has_point(p):
			return true
	return false


func snapshot() -> Array:
	return list.map(func(b: Dictionary) -> Dictionary: return {"id": b["id"], "kind": b["kind"], "pos": b["pos"],
		"vel": b["vel"], "owner": b["owner"], "level": b["level"], "radius": b["radius"], "perfect": b["perfect"]})
