# 自動で遊ぶ相手(テストと --smoke が使う。書き出しにも入れる)。world を見て決めた決まりで押し、押した列を record に残す。
# 普通の区画では弾が輪に入った tick に押し(普通)、perfect の区画では右の同じ高さの敵の弾を、残り tick が PERFECT_TICKS - 2 で押して右へ返す(見切り)。
# 重い弾はいつも残り PERFECT_TICKS - 2 まで待って見切りで返す(D-7)。赤い弾は残り ROLL_AT tick で転がる。区画が済んだら次の区画の立つ所まで歩く。
# passive なら、体力の減る区画で一度倒れて戻る(respawn)までは弾かず転がらない(被弾・やり直し・評価の確かめ)。bench は §8.2 の「弾 300 発の step の時間」。
extends RefCounted

const B := preload("res://core/balance.gd")
const Parry := preload("res://core/parry.gd")
const World := preload("res://core/world.gd")
const StageStore := preload("res://core/stage_store.gd")
const Rng := preload("res://core/rng.gd")

const STAND := 660.0  # 区画の左端からここまで歩いて立つ(画面がちょうど区画を映す所)
const ROLL_AT := 10
const SAME_HEIGHT := 40.0  # 見切りで前へ返す時、撃った敵がこれより近い高さにいる

# 面の id → 見切りを狙う区画(0 始まり)。1-1 の区画 2 と、区域 2〜4 の「砲台が横に並ぶ区画」(前へ見切りで返すとまとめになる。評価 S の s_multi の分)
var perfect_sections := {"1-1": [1], "2-1": [1], "2-2": [1], "2-3": [1], "2-4": [3], "2-5": [0, 4], "3-1": [3], "3-2": [3], "3-3": [2], "3-4": [4],
	"3-5": [0, 2], "4-1": [3], "4-2": [4], "4-3": [3], "4-4": [2, 4], "4-5": [2, 4]}
var passive := false  # true の間は、体力の減る区画で何もしない(play が respawn を見たら false に戻す)
var record: Array = []
var kinds := {}  # 見た弾の id → 種類


func decide(w: World) -> Dictionary:
	var inp := {"move_x": 0, "move_y": 0, "jump": false, "parry": false, "roll": false}
	for b: Dictionary in w.bullets.list:
		kinds[b["id"]] = b["kind"]
	if w.all_cleared():
		return inp
	var p := w.player
	var c := p.center()
	if p.pos.x < float(w.sections[w.cleared]["x0"]) + STAND:
		inp["move_x"] = 1
	# 見切りを狙うのは、その区画に入ってから(前の区画の残りの弾は普通で返す)
	var perfect: bool = w.cleared in perfect_sections.get(w.stage["id"], []) and p.pos.x >= float(w.sections[w.cleared]["x0"])
	var free := p.stance_left == 0 and p.whiff_left == 0 and p.roll_left == 0
	if passive and not w.in_tutorial():
		return inp
	for b: Dictionary in w.bullets.list:
		if b["owner"] != "enemy":
			continue
		var r: Variant = Parry.remain_ticks(b, c)
		if r == null:
			continue
		if b["kind"] == "red":
			if int(r) <= ROLL_AT and p.on_ground and free and p.roll_cd == 0:
				inp["roll"] = true
			continue
		if c.distance_to(b["pos"]) > B.PARRY_RADIUS or not free:
			continue
		# 前へ見切りで返すのは、撃った敵が右の同じ高さにいる弾だけ(左や宙の敵の弾は普通で撃った敵へ返す)
		var shooter: Dictionary = w.enemy_alive(int(b["shooter"]))
		var forward: bool = perfect and not shooter.is_empty() and shooter["pos"].x > c.x and absf(shooter["pos"].y - c.y) < SAME_HEIGHT
		var wait: bool = forward or b["kind"] == "heavy"
		if not wait or int(r) + w.offset <= B.PERFECT_TICKS - 2:
			inp["parry"] = true
			if forward:
				inp["move_x"] = 1  # 前(右)へ返す
	return inp


## 面が全部済むか max_steps まで遊ぶ。{steps, events, record}
func play(w: World, max_steps: int) -> Dictionary:
	var events: Array = []
	var steps := 0
	while not w.all_cleared() and steps < max_steps:
		var inp := decide(w)
		record.append(inp)
		w.step(inp)
		events.append_array(w.events())
		if passive and w.events().any(func(e: Dictionary) -> bool: return e["type"] == "respawn"):
			passive = false
		steps += 1
	return {"steps": steps, "events": events, "record": record}


## 記録を流す。{events, snapshots(1 step ごとの var_to_str)}
static func replay(w: World, rec: Array) -> Dictionary:
	var events: Array = []
	var snaps: Array = []
	for inp: Dictionary in rec:
		w.step(inp)
		events.append_array(w.events())
		snaps.append(var_to_str(w.snapshot()))
	return {"events": events, "snapshots": snaps}


static func load_1_1() -> Dictionary:
	return StageStore.load_stage(1, 1)


static func count(events: Array, type: String) -> int:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type).size()


## §8.2: 画面に弾 n 発を保ったまま steps 回 step し、1 回の時間(マイクロ秒)の中央値と最大。
## 弾は画面の中にばらまき、ゆっくり動かす(消えたら足す)。自分は 12 tick ごとに弾く。
static func bench(n: int, steps: int) -> Dictionary:
	var got := StageStore.from_dict({"version": 1, "id": "bench", "kind": "normal", "width": 1280,
		"solids": [{"x": 0, "y": 640, "w": 1280, "h": 80}], "player_start": [640, 640],
		"sections": [{"x0": 0, "x1": 1280, "tutorial": true, "enemies": []}], "grade": {"par_seconds": 60, "s_multi": 0}})
	var w := World.new(got["stage"], 1, 0)
	var rng := Rng.new(7)
	var times: Array = []
	for i in steps:
		while w.bullets.list.size() < n:
			var pos := Vector2(rng.unit() * B.SCREEN_W, rng.unit() * 600.0)
			var vel := Vector2(rng.unit() - 0.5, rng.unit() - 0.5) * 120.0
			w.bullets.spawn("white", pos, vel, 0)
		var t0 := Time.get_ticks_usec()
		w.step({"move_x": 0, "move_y": 0, "jump": false, "parry": i % 12 == 0, "roll": false})
		times.append(Time.get_ticks_usec() - t0)
	times.sort()
	return {"median_us": times[times.size() / 2], "max_us": times[-1], "bullets": n, "steps": steps}
