# 弾く判定・見切り・空振り・被弾の確定・返す向き(§9.5・D-2〜D-5)。この判定はここにだけ書く(§0・INV-2)。
# 1 tick の順: 重なりを数える → 被弾を確定する(被弾したらこの tick は終わり) → 構えの間なら捕まえて返す → 構えが終われば空振りを決める。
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
	# 2. 被弾の確定: 残り tick + max(offset, 0) が 0 未満。offset が負でも確定は早めない(§9.5。負の時の読みは 2026-12-05 の決定で §9.5 の式のまま)
	for b: Dictionary in list:
		if b["owner"] == "enemy" and int(b["touch"]) >= 0 and -int(b["touch"]) + maxi(w.offset, 0) < 0:
			_hurt(w, b)
			return  # 被弾の止めに入る(この tick はもう捕まえない)
	# 3. 構えの間、輪の中の弾を全部捕まえる(D-5)。赤は捕まえない(INV-4)。重い弾は見切りでだけ返せ、普通の時機なら被弾(D-7)
	if p.stance_left <= 0:
		return
	var perfect_ids: Array = []
	var normal_ids: Array = []
	var level := {true: 1, false: 1}  # 見切り・普通それぞれで捕まえた弾の段の最大(止めの長さ、FR-10)
	var caught: Array = []  # [弾, 見切りか]。先に全部決めてから返す(重い弾で被弾したら、同じ構えの他の弾も返さない)
	for b: Dictionary in w.bullets.list:
		if b["owner"] != "enemy" or b["kind"] == "red" or c.distance_to(b["pos"]) > B.PARRY_RADIUS:
			continue
		var r: Variant = remain_ticks(b, c)
		if r == null:
			continue
		var perfect: bool = int(r) + w.offset <= B.PERFECT_TICKS
		if b["kind"] == "heavy" and not perfect:
			if not inv:  # 無敵の間は捕まえず、弾はすり抜ける
				_hurt(w, b, true)
				return
			continue
		caught.append([b, perfect])
	for pair: Array in caught:
		var b: Dictionary = pair[0]
		var perfect: bool = pair[1]
		_return(w, b, perfect, aim)
		(perfect_ids if perfect else normal_ids).append(b["id"])
		level[perfect] = maxi(level[perfect], int(b["level"]))
	p.stance_caught += perfect_ids.size() + normal_ids.size()
	if not perfect_ids.is_empty():
		w.add_event({"type": "parry", "bullet_ids": perfect_ids, "perfect": true, "dir": aim, "pos": c})
		w.hitstop(B.HITSTOP_PERFECT + B.RALLY_HITSTOP_STEP * (level[true] - 1))
	if not normal_ids.is_empty():
		w.add_event({"type": "parry", "bullet_ids": normal_ids, "perfect": false, "dir": aim, "pos": c})
		w.hitstop(B.HITSTOP_PARRY + B.RALLY_HITSTOP_STEP * (level[false] - 1))
	# 4. 構えが終わって何も捕まえていなければ空振り(D-4)
	p.stance_left -= 1
	if p.stance_left == 0 and p.stance_caught == 0:
		p.whiff_left = B.WHIFF_TICKS
		w.add_event({"type": "whiff"})


## 段 level の弾の大きさ・速さの倍率(打ち合い、FR-10)。
static func level_mul(level: int) -> Dictionary:
	return {"radius": 1.0 + B.RALLY_RADIUS_STEP * (level - 1), "speed": 1.0 + B.RALLY_SPEED_STEP * (level - 1)}


## 返す(D-3・FR-4・FR-5)。見切り: 向きの入力の方へ 1.5 倍・貫く・大きく。入力が無ければ普通と同じ向き。
## 普通: 撃った敵へまっすぐ。撃った敵がもう居なければ来た向きの逆へ。
## 盾で返されて来た弾(rallied)なら段を 1 上げる(D-9、上限 RALLY_MAX_LEVEL)。速さと大きさは撃った時の値と段から計算し直す。
## 分かれる弾は 3 つに分かれる(FR-9)。返すたびに、どの敵に当てたかの記録は消す(打ち合いでもう一度同じ敵に当たれる)。
static func _return(w: RefCounted, b: Dictionary, perfect: bool, aim: Vector2i) -> void:
	var shooter: Dictionary = w.enemy_alive(int(b["shooter"]))
	var dir: Vector2
	if perfect and aim != Vector2i.ZERO:
		dir = Vector2(aim).normalized()
	elif not shooter.is_empty():
		dir = ((shooter["pos"] as Vector2) - (b["pos"] as Vector2)).normalized()
	else:
		dir = -(b["vel"] as Vector2).normalized()
	if b["rallied"]:
		b["level"] = mini(int(b["level"]) + 1, B.RALLY_MAX_LEVEL)
		w.add_event({"type": "rally", "bullet": b["id"], "level": b["level"], "pos": b["pos"]})
	var mul := level_mul(int(b["level"]))
	var speed: float = float(b["speed0"]) * mul["speed"] * (B.PERFECT_SPEED_MUL if perfect else 1.0)
	b["radius"] = float(b["radius0"]) * mul["radius"] * (B.PERFECT_RADIUS_MUL if perfect else 1.0)
	b["pierce"] = B.PIERCE_MAX if perfect else 1
	b["vel"] = dir * speed
	b["owner"] = "player"
	b["perfect"] = perfect
	b["rallied"] = false
	b["touch"] = -1
	b["hit"] = []
	if b["kind"] == "split":  # 真ん中は返す向き、左右に SPLIT_SPREAD_DEG ずつ開く。分かれた弾は白(もう分かれない)
		b["kind"] = "white"
		for side: float in [-1.0, 1.0]:
			var c: Dictionary = w.bullets.clone(b)
			if not c.is_empty():
				c["vel"] = (b["vel"] as Vector2).rotated(deg_to_rad(B.SPLIT_SPREAD_DEG) * side)


## 盾持ちが返した弾を返す(打ち合い、D-9)。持ち主を敵にし、自分へまっすぐ。段はそのまま(自分がもう一度弾くと上がる)。
static func shield_return(w: RefCounted, b: Dictionary, e: Dictionary) -> void:
	var mul := level_mul(int(b["level"]))
	b["vel"] = ((w.player.center() as Vector2) - (b["pos"] as Vector2)).normalized() * float(b["speed0"]) * mul["speed"]
	b["radius"] = float(b["radius0"]) * mul["radius"]
	b["owner"] = "enemy"
	b["shooter"] = e["id"]
	b["section"] = e["section"]
	b["perfect"] = false
	b["pierce"] = 0
	b["rallied"] = true
	b["touch"] = -1
	w.add_event({"type": "shield", "bullet": b["id"], "enemy": e["id"], "level": b["level"], "pos": b["pos"]})


## 被弾(FR-14)。tutorial の区画では体力が減らない(§9.4)。止めて当たった弾を示す(D-8、world.freeze)。
## push: 重い弾を普通で捕まえた時、弾と反対の向きへ押し返す(D-7)。
static func _hurt(w: RefCounted, b: Dictionary, push: bool = false) -> void:
	var p: RefCounted = w.player
	var counted: bool = not w.in_tutorial()
	if counted:
		p.hp = maxi(p.hp - 1, 0)
	p.invuln = B.HURT_INVULN_TICKS
	p.stance_left = 0
	if push:
		p.vel.x = (1.0 if p.center().x >= (b["pos"] as Vector2).x else -1.0) * B.HEAVY_PUSH_SPEED
	w.add_event({"type": "hurt", "bullet": b["id"], "hp": p.hp, "pos": b["pos"], "kind": b["kind"], "counted": counted})
	w.freeze(b, counted)
	w.bullets.remove(int(b["id"]))
