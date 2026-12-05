# 弾く判定・見切り・空振り・被弾の確定・返す向き(§9.5・D-2〜D-5)。この判定はここにだけ書く(§0・INV-2)。
# 1 tick の順: 重なりを数える → 被弾を確定する → 構えの間なら捕まえて返す → 構えが終われば空振りを決める。
# 判定のずれ offset は残り tick に足すだけで、弾の位置と速さを変えない(INV-3)。赤い弾はどんな時も捕まえない(INV-4)。
extends RefCounted

const B := preload("res://core/balance.gd")


## 残り tick(弾が体に届くまで)。整数。
## 重なりを数えている弾は -(重なってからの tick 数)、今重なっている弾は 0、近づいている弾は ceil(隙間 ÷ 1 tick に近づく距離)。
## 近づいておらず重なってもいない弾は null(捕まえない)。重なった弾は向きを問わない(§10 のずれが正の場合)。
## calib.gd の「届く」(弾の縁が体の縁)と、ここの残り 0 は同じ。
static func remain_ticks(b: Dictionary, center: Vector2) -> Variant:
	if int(b["touch"]) >= 0:
		return -int(b["touch"])
	var d: Vector2 = center - b["pos"]
	var gap: float = d.length() - B.BODY_RADIUS - float(b["radius"])
	if gap <= 0.0:
		return 0
	var closing: float = (b["vel"] as Vector2).dot(d.normalized()) / B.TICK_HZ
	if closing <= 0.0:
		return null
	return ceili(gap / closing - 1e-6)


static func overlaps(b: Dictionary, center: Vector2) -> bool:
	return center.distance_to(b["pos"]) <= B.BODY_RADIUS + float(b["radius"])


## world の 1 tick(弾が進んだ後)。aim は方向の入力(-1|0|1 の 2 つ)。
static func step(w: RefCounted, aim: Vector2i) -> void:
	var p: RefCounted = w.player
	var c: Vector2 = p.center()
	var list: Array = w.bullets.list
	# 1. 重なりを数える。無敵の間は数えない(転がり・被弾の後は弾がすり抜ける)
	var inv: bool = p.is_invulnerable()
	for b: Dictionary in list:
		if b["owner"] != "enemy":
			continue
		if inv:
			b["touch"] = -1
		elif int(b["touch"]) >= 0:
			b["touch"] += 1
		elif overlaps(b, c):
			b["touch"] = 0
	# 2. 被弾の確定: 残り tick + max(offset, 0) が 0 未満。offset が負でも確定は早めない(§9.5)
	for b: Dictionary in list:
		if b["owner"] == "enemy" and int(b["touch"]) >= 0 and -int(b["touch"]) + maxi(w.offset, 0) < 0:
			_hurt(w, b)
			break
	# 3. 構えの間、輪の中の弾を全部捕まえる(D-5)。赤は捕まえない(INV-4)
	if p.stance_left <= 0:
		return
	var perfect_ids: Array = []
	var normal_ids: Array = []
	for b: Dictionary in w.bullets.list:
		if b["owner"] != "enemy" or b["kind"] == "red" or c.distance_to(b["pos"]) > B.PARRY_RADIUS:
			continue
		var r: Variant = remain_ticks(b, c)
		if r == null:
			continue
		var perfect: bool = int(r) + w.offset <= B.PERFECT_TICKS
		_return(w, b, perfect, aim)
		(perfect_ids if perfect else normal_ids).append(b["id"])
	p.stance_caught += perfect_ids.size() + normal_ids.size()
	if not perfect_ids.is_empty():
		w.add_event({"type": "parry", "bullet_ids": perfect_ids, "perfect": true, "dir": aim, "pos": c})
		w.hitstop(B.HITSTOP_PERFECT)
	if not normal_ids.is_empty():
		w.add_event({"type": "parry", "bullet_ids": normal_ids, "perfect": false, "dir": aim, "pos": c})
		w.hitstop(B.HITSTOP_PARRY)
	# 4. 構えが終わって何も捕まえていなければ空振り(D-4)
	p.stance_left -= 1
	if p.stance_left == 0 and p.stance_caught == 0:
		p.whiff_left = B.WHIFF_TICKS
		w.add_event({"type": "whiff"})


## 返す(D-3・FR-4・FR-5)。見切り: 向きの入力の方へ 1.5 倍・貫く・大きく。入力が無ければ普通と同じ向き。
## 普通: 撃った敵へまっすぐ。撃った敵がもう居なければ来た向きの逆へ。
static func _return(w: RefCounted, b: Dictionary, perfect: bool, aim: Vector2i) -> void:
	var shooter: Dictionary = w.enemy_alive(int(b["shooter"]))
	var v: Vector2 = b["vel"]
	var dir: Vector2
	if perfect and aim != Vector2i.ZERO:
		dir = Vector2(aim).normalized()
	elif not shooter.is_empty():
		dir = ((shooter["pos"] as Vector2) - (b["pos"] as Vector2)).normalized()
	else:
		dir = -v.normalized()
	var speed := v.length()
	if perfect:
		speed *= B.PERFECT_SPEED_MUL
		b["radius"] = float(b["radius"]) * B.PERFECT_RADIUS_MUL
		b["pierce"] = B.PIERCE_MAX
	else:
		b["pierce"] = 1
	b["vel"] = dir * speed
	b["owner"] = "player"
	b["perfect"] = perfect
	b["level"] = 1
	b["touch"] = -1


## 被弾(FR-14)。tutorial の区画では体力が減らない(§9.4)。被弾の止めと囲み(D-8)は Phase 2。
static func _hurt(w: RefCounted, b: Dictionary) -> void:
	var p: RefCounted = w.player
	if not w.in_tutorial():
		p.hp = maxi(p.hp - 1, 0)
	p.invuln = B.HURT_INVULN_TICKS
	w.add_event({"type": "hurt", "bullet": b["id"], "hp": p.hp, "pos": b["pos"], "kind": b["kind"]})
	w.bullets.remove(int(b["id"]))
