# 1 面の全状態と step()(§9.2)。区画・先へ進む壁・チェックポイントとやり直し・カメラ・ヒットストップと被弾の止め・返した弾の当たり・評価。
# step の順(AC-4・AC-5 はこの順に依存する): 入力 → 自分 → 敵が撃つ → 弾が進む → 返した大玉の巻き込み → parry.gd(重なり → 被弾 → 捕まえる → 空振り)
#   → 返した弾の当たり(盾は打ち合い) → 区画 → カメラ。止め(被弾の止め・ヒットストップ)の間は tick を進めず、押した瞬間だけ貯めて次に進む tick に渡す。
extends RefCounted

const B := preload("res://core/balance.gd")
const Rng := preload("res://core/rng.gd")
const Player := preload("res://core/player.gd")
const Bullets := preload("res://core/bullets.gd")
const Parry := preload("res://core/parry.gd")
const Kinds := preload("res://core/enemy_kinds.gd")
const Grade := preload("res://core/grade.gd")

const EDGE_KEYS := ["jump", "parry", "roll"]
const WALL := 4000.0  # 面の端と先へ進む壁の高さ・厚み(画面より十分大きく)

var stage: Dictionary
var rng: Rng  # 今は使う所が無い(種を受ける口だけ。共通 §3)
var offset := 0
var tick := 0
var hitstop_left := 0
var freeze_left := 0  # 被弾の止め(D-8)の残り
var hurt_mark := {}  # 止めの間に囲んで見せる、当たった弾 {pos, radius, kind, vel}。止めが明けたら空
var player: Player
var bullets: Bullets
var enemies: Array = []
var sections: Array = []
var cleared := 0  # 済んだ区画の数(区画は左から順に済む)。今いる区画の番号でもある
var camera_x := 0.0
var checkpoint := {}  # {section, pos, hp}。区画の入口(D-11)。体力 0 でここから
var hurts := 0  # 評価に数える被弾(体力が減った物。tutorial の区画の被弾は数えない。やり直しをまたいで数える)
var multis := 0  # まとめ(FR-15)の数。2 体以上を倒した返した弾の数(同じ弾が 3 体目を倒しても 1)
var grade := ""  # 面が済んだ時の評価(§9.9)
var _solids: Array = []
var _events: Array = []
var _prev := {"jump": false, "parry": false, "roll": false}
var _pending := {"jump": false, "parry": false, "roll": false}


## stage は stage_store が検査して返した物(敵に pattern_data が入っている)。
func _init(stage_data: Dictionary, seed_value: int, offset_ticks: int) -> void:
	stage = stage_data
	rng = Rng.new(seed_value)
	offset = clampi(offset_ticks, B.OFFSET_MIN, B.OFFSET_MAX)
	for r: Dictionary in stage["solids"]:
		_solids.append(Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"])))
	var w := float(stage["width"])
	_solids.append(Rect2(-WALL, -WALL, WALL, WALL * 2.0))  # 面の左端
	_solids.append(Rect2(w, -WALL, WALL, WALL * 2.0))  # 面の右端
	var start := Vector2(float(stage["player_start"][0]), float(stage["player_start"][1]))
	player = Player.new(start)
	bullets = Bullets.new()
	sections = stage["sections"]
	var id := 1
	for i in sections.size():
		for en: Dictionary in sections[i].get("enemies", []):
			enemies.append(_make_enemy(id, en, i))
			id += 1
	checkpoint = {"section": 0, "pos": start, "hp": player.hp}
	_update_camera()


func _make_enemy(id: int, en: Dictionary, section: int) -> Dictionary:
	var sec: Dictionary = sections[section]
	return Kinds.make(id, en["kind"], Vector2(float(en["pos"][0]), float(en["pos"][1])), en["pattern_data"], section,
		float(sec["x0"]), float(sec["x1"]), en.get("patterns_data", {}))


func all_cleared() -> bool:
	return cleared >= sections.size()


## 先へ進む壁の x(D-10)。全部済んだら null。
func gate_x() -> Variant:
	return null if all_cleared() else float(sections[cleared]["x1"])


func in_tutorial() -> bool:
	return bool(sections[mini(cleared, sections.size() - 1)].get("tutorial", false))


func rects() -> Array:
	var out := _solids.duplicate()
	if not all_cleared():
		out.append(Rect2(float(gate_x()), -WALL, WALL, WALL * 2.0))
	return out


func enemy_alive(id: int) -> Dictionary:
	for e: Dictionary in enemies:
		if e["id"] == id and e["hp"] > 0:
			return e
	return {}


func add_event(e: Dictionary) -> void:
	_events.append(e)


func hitstop(n: int) -> void:
	hitstop_left = maxi(hitstop_left, mini(n, B.HITSTOP_MAX))


## 被弾の止め(D-8)。HURT_FREEZE_TICKS の間 tick を進めず、当たった弾を hurt_mark に残す(弾そのものは消える)。
func freeze(b: Dictionary, counted: bool) -> void:
	freeze_left = B.HURT_FREEZE_TICKS
	hitstop_left = 0
	hurt_mark = {"pos": b["pos"], "radius": b["radius"], "kind": b["kind"], "vel": b["vel"]}
	if counted:
		hurts += 1


func events() -> Array:
	return _events


func state() -> String:
	return "cleared" if all_cleared() else "playing"


## inp: {move_x: -1|0|1, move_y: -1|0|1, jump, parry, roll}(押している状態、§9.1)。
func step(inp: Dictionary) -> void:
	_events = []
	var edge := {}
	for k: String in EDGE_KEYS:
		var down := bool(inp.get(k, false))
		edge[k] = (down and not _prev[k]) or _pending[k]
		_prev[k] = down
	if freeze_left > 0:  # 被弾の止め。明けた時に体力 0 ならチェックポイントから
		freeze_left -= 1
		_pending = edge
		if freeze_left == 0:
			hurt_mark = {}
			if player.hp <= 0:
				_respawn()
		return
	if hitstop_left > 0:  # 止めの間は進めない。押した瞬間は貯める
		hitstop_left -= 1
		_pending = edge
		return
	_pending = {"jump": false, "parry": false, "roll": false}
	var held := {"move_x": clampi(int(inp.get("move_x", 0)), -1, 1), "move_y": clampi(int(inp.get("move_y", 0)), -1, 1),
		"jump": bool(inp.get("jump", false)), "parry": bool(inp.get("parry", false)), "roll": bool(inp.get("roll", false))}
	var solid := rects()
	player.step(held, edge, solid, _events)
	var view := Rect2(camera_x, 0.0, B.SCREEN_W, B.SCREEN_H)
	var target := player.center()
	for e: Dictionary in enemies:
		if e["hp"] > 0 and e["section"] == cleared and view.has_point(e["pos"]):
			Kinds.step(e, target, bullets)
	bullets.step(view, solid)
	_orb_absorb()
	Parry.step(self, Vector2i(held["move_x"], held["move_y"]))
	_hit_enemies()
	# 体力 0 の tick は区画を済ませない(止めの後にこの区画をやり直す。チェックポイントの体力に 0 を入れない)
	while player.hp > 0 and not all_cleared() and enemies.all(func(e: Dictionary) -> bool: return e["section"] != cleared or e["hp"] <= 0):
		_events.append({"type": "section_clear", "index": cleared})
		cleared += 1
		if all_cleared():  # 残った弾は消す(済んだ後に被弾しない)
			bullets.list = []
			grade = Grade.grade(hurts, multis, int(stage["grade"]["s_multi"]))
			_events.append({"type": "stage_clear", "grade": grade, "hurts": hurts, "multi": multis, "ticks": tick + 1})
		else:
			var x0 := float(sections[cleared]["x0"])
			checkpoint = {"section": cleared, "pos": Vector2(x0 + B.CHECKPOINT_DX, float(stage["player_start"][1])), "hp": player.hp}
			_events.append({"type": "checkpoint", "index": cleared})
	_update_camera()
	tick += 1


## 体力 0 の後: 最後のチェックポイントから。今の区画の敵を全部戻し、弾を消す。体力はチェックポイントに着いた時の値(D-11)。
func _respawn() -> void:
	bullets.list = []
	var id := 1  # enemies は id の順(id = 番号 + 1)
	for i in sections.size():
		for en: Dictionary in sections[i].get("enemies", []):
			if i == cleared:
				enemies[id - 1] = _make_enemy(id, en, i)
			id += 1
	player = Player.new(checkpoint["pos"])
	player.hp = checkpoint["hp"]
	player.invuln = B.HURT_INVULN_TICKS
	_prev = {"jump": false, "parry": false, "roll": false}
	_pending = _prev.duplicate()
	_events.append({"type": "respawn", "index": cleared, "hp": player.hp})
	_update_camera()


## 返した大玉は、触れた敵の弾を巻き込んで消し、少し大きくなる(FR-9)。持ち主は変えない(赤も返したことにはならない、INV-4)。
func _orb_absorb() -> void:
	for o: Dictionary in bullets.list.duplicate():
		if o["owner"] != "player" or o["kind"] != "orb":
			continue
		for b: Dictionary in bullets.list.duplicate():
			if b["owner"] == "enemy" and (b["pos"] as Vector2).distance_to(o["pos"]) <= float(o["radius"]) + float(b["radius"]):
				bullets.remove(b["id"])
				o["radius"] = minf(float(o["radius"]) + B.ORB_GROW, B.ORB_MAX_RADIUS)


## 返した弾が敵に当たる(FR-8)。同じ敵には 1 度だけ。普通の弾は 1 体で消え、見切りの弾は PIERCE_MAX 体まで貫く。傷は弾の段(D-9)。
## 盾持ちの前から当たった段 4 未満の弾は、盾で返される(打ち合い、D-9)。
## 当たるのは、その弾を撃った敵の区画と、それより前の区画の敵だけ(仕様書に無い決まり。Phase 1 で足し、2026-12-05 の決定で「このまま」)。
## 1 発で 2 体目を倒すと multi_kill(FR-15)。3 体目でもう一度出る(count はその弾が倒した数)。
func _hit_enemies() -> void:
	for b: Dictionary in bullets.list.duplicate():
		if b["owner"] != "player":
			continue
		for e: Dictionary in enemies:
			# 撃った敵の区画より先の区画の敵には当たらない(返した弾が飛び続けて、次の区画の敵を先に落とさないように)
			if e["hp"] <= 0 or e["id"] in b["hit"] or e["section"] > b["section"]:
				continue
			if (b["pos"] as Vector2).distance_to(e["pos"]) > float(b["radius"]) + float(e["radius"]):
				continue
			if Kinds.blocks(e, b):
				Parry.shield_return(self, b, e)
				break
			b["hit"].append(e["id"])
			e["hp"] -= int(b["level"])
			var killed: bool = e["hp"] <= 0
			_events.append({"type": "return_hit", "bullet": b["id"], "enemy": e["id"], "killed": killed, "pos": e["pos"], "kind": e["kind"]})
			if e.has("phase") and Kinds.update_phase(e):  # ボスが次の段へ
				_events.append({"type": "boss_phase", "phase": e["phase"], "enemy": e["id"], "pos": e["pos"]})
			if killed:
				b["kills"] += 1
				var base := B.HITSTOP_PERFECT if b["perfect"] else B.HITSTOP_PARRY
				hitstop(base + B.HITSTOP_PER_KILL * (int(b["kills"]) - 1))
				if b["kills"] >= 2:
					_events.append({"type": "multi_kill", "count": b["kills"], "bullet": b["id"], "pos": e["pos"]})
				if b["kills"] == 2:
					multis += 1
			b["pierce"] -= 1
			if b["pierce"] <= 0:
				bullets.remove(b["id"])
				break


## カメラは自分を真ん中に追い、面の端と、まだ済んでいない区画の右端より先は映さない。
func _update_camera() -> void:
	var limit := float(stage["width"]) if all_cleared() else float(sections[cleared]["x1"])
	camera_x = clampf(player.pos.x - B.SCREEN_W / 2.0, 0.0, maxf(limit - B.SCREEN_W, 0.0))


func snapshot() -> Dictionary:
	var es: Array = []
	for e: Dictionary in enemies:
		if e["hp"] > 0:
			es.append({"id": e["id"], "kind": e["kind"], "pos": e["pos"], "hp": e["hp"], "facing": e["facing"], "telegraph": e["telegraph"]})
	return {"tick": tick, "hitstop_left": hitstop_left, "freeze_left": freeze_left, "hurt_mark": hurt_mark,
		"player": player.snapshot(), "bullets": bullets.snapshot(), "enemies": es, "camera_x": camera_x, "gate_x": gate_x(),
		"section": {"index": mini(cleared, sections.size() - 1), "cleared": all_cleared()}, "checkpoint": checkpoint,
		"hurts": hurts, "multis": multis, "grade": grade, "boss": boss_state(), "offset": offset}


## ボス面のボスの状態 {kind, hp, hp_max, phase, rally_below, pos}。ボスがいなければ null(倒した後も体力 0 で返す)。
func boss_state() -> Variant:
	for e: Dictionary in enemies:
		if e.has("phase"):
			return {"kind": e["kind"], "hp": maxi(int(e["hp"]), 0), "hp_max": int(B.ENEMY_HP[e["kind"]]), "phase": e["phase"],
				"rally_below": int(Kinds.phase_of(e)["rally_below"]), "pos": e["pos"]}
	return null
