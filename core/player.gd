# 自分: 走る・跳ぶ(押す長さで高さが変わる)・転がる(無敵、再使用までの待ち)・弾く構えと空振りの硬直の時間を数える。
# 位置は足元。床と壁(Rect2)には軸ごとに押し戻す。弾を捕まえるか・見切りか・被弾かは parry.gd が決める(ここは時間だけ)。
extends RefCounted

const B := preload("res://core/balance.gd")

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := 1
var on_ground := false
var hp := B.PLAYER_HP
var invuln := 0  # 被弾の後の無敵の残り
var stance_left := 0
var stance_caught := 0  # この構えで捕まえた弾の数(0 のまま終われば空振り)
var whiff_left := 0
var roll_left := 0
var roll_cd := 0


func _init(start: Vector2) -> void:
	pos = start


func center() -> Vector2:
	return pos + Vector2(0, -B.BODY_CENTER_Y)


func is_invulnerable() -> bool:
	return roll_left > 0 or invuln > 0


func rect_at(p: Vector2) -> Rect2:
	return Rect2(p.x - B.PLAYER_HALF_W, p.y - B.PLAYER_H, B.PLAYER_HALF_W * 2.0, B.PLAYER_H)


## 1 tick。inp は {move_x, move_y, jump, parry, roll}(押している状態)、edge は押した瞬間 {jump, parry, roll}。
## 起きた事を events に足す(roll)。
func step(inp: Dictionary, edge: Dictionary, rects: Array, events: Array) -> void:
	var dt := 1.0 / B.TICK_HZ
	if invuln > 0:
		invuln -= 1
	if whiff_left > 0:
		whiff_left -= 1
	if roll_left > 0:
		roll_left -= 1
		if roll_left == 0:
			roll_cd = B.ROLL_COOLDOWN
	elif roll_cd > 0:
		roll_cd -= 1
	var mx: int = inp["move_x"]
	# 転がる: 地上で、構え・硬直・待ちの間はできない(FR-2・FR-6)
	if edge["roll"] and on_ground and roll_left == 0 and roll_cd == 0 and stance_left == 0 and whiff_left == 0:
		roll_left = B.ROLL_TICKS
		events.append({"type": "roll", "dir": facing})
	# 弾く: 転がり・硬直・構えの間はできない(FR-6・§10)
	if edge["parry"] and roll_left == 0 and whiff_left == 0 and stance_left == 0:
		stance_left = B.STANCE_TICKS
		stance_caught = 0
	if roll_left > 0:
		vel.x = facing * B.ROLL_SPEED
	else:
		if mx != 0:
			facing = mx
		var accel := B.RUN_ACCEL if on_ground else B.AIR_ACCEL
		vel.x = move_toward(vel.x, mx * B.RUN_SPEED, accel * dt)
	if edge["jump"] and on_ground and roll_left == 0:
		vel.y = -B.JUMP_SPEED
		on_ground = false
	if not inp["jump"] and vel.y < -B.JUMP_CUT_SPEED:
		vel.y = -B.JUMP_CUT_SPEED
	vel.y = minf(vel.y + B.GRAVITY * dt, B.FALL_MAX)
	_move(Vector2(vel.x * dt, 0.0), rects)
	on_ground = false
	_move(Vector2(0.0, vel.y * dt), rects)


## 1 軸ずつ動かし、当たった箱の面で止める。
func _move(d: Vector2, rects: Array) -> void:
	pos += d
	for r: Rect2 in rects:
		var me := rect_at(pos)
		if not me.intersects(r):
			continue
		if d.x > 0.0:
			pos.x = r.position.x - B.PLAYER_HALF_W
			vel.x = 0.0
		elif d.x < 0.0:
			pos.x = r.end.x + B.PLAYER_HALF_W
			vel.x = 0.0
		elif d.y > 0.0:
			pos.y = r.position.y
			vel.y = 0.0
			on_ground = true
		elif d.y < 0.0:
			pos.y = r.end.y + B.PLAYER_H
			vel.y = 0.0


func anim() -> String:
	if roll_left > 0:
		return "roll"
	if stance_left > 0:
		return "parry"
	if whiff_left > 0:
		return "whiff"
	if not on_ground:
		return "jump" if vel.y < 0.0 else "fall"
	return "run" if absf(vel.x) > 10.0 else "idle"


func snapshot() -> Dictionary:
	return {"pos": pos, "vel": vel, "facing": facing, "anim": anim(), "hp": hp, "invuln": invuln,
		"stance_left": stance_left, "whiff_left": whiff_left, "roll_left": roll_left, "roll_cd": roll_cd, "on_ground": on_ground}
