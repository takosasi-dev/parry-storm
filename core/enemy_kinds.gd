# 敵の決まり(§9.6)。Phase 1 は turret(動かない・体力 1)だけ。撃ち方の json に従って弾を出す。
# 撃つのは、敵が今の区画にいて画面に入っている間だけ(画面の外から撃たない)。最初の弾は画面に入ってから interval_ticks 後。
extends RefCounted

const B := preload("res://core/balance.gd")

const KINDS := ["turret"]


static func make(id: int, kind: String, pos: Vector2, pattern: Dictionary, section: int) -> Dictionary:
	return {"id": id, "kind": kind, "pos": pos, "hp": int(B.ENEMY_HP[kind]), "facing": -1, "telegraph": 0,
		"pattern": pattern, "section": section, "timer": 0, "shots": 0, "radius": float(B.ENEMY_RADIUS[kind])}


## 1 tick。撃てば弾を bullets に足す。target は自分の体の中心。
static func step(e: Dictionary, target: Vector2, bullets: RefCounted) -> void:
	var p: Dictionary = e["pattern"]
	e["facing"] = -1 if target.x < e["pos"].x else 1
	e["timer"] += 1
	if e["timer"] < int(p["interval_ticks"]):
		return
	e["timer"] = 0
	var kind := bullet_kind(p, e["shots"])
	e["shots"] += 1
	var aim: Vector2 = (target - e["pos"]).normalized()  # aim: "player"(Phase 1 の撃ち方はこれだけ)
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
