# 面の画面の描く関数(_draw・_draw_top・白い光の層)を、中身のある状態で窓なしのまま実際に回す確かめ。
# 構え・弾 5 種と見切りで返した弾と段 3 の弾・敵 7 種の絵と予兆・倒した敵の白い光と倒れる絵・傷の絵・まとめの数・打ち合いの段・弾いた輪・
# 被弾の止めの囲み(自分はのけぞりの絵)を置いて数フレーム回し、描いた回数を印字する。さらに敵 7 種とボス 4 体の全部の動き
# (待機・歩く・予兆の全部のコマ・撃った・傷・倒れる・白い光・左右の向き)を、面の画面の描く時に 1 回ずつ描かせて数える(面では出ない組も通す)。
# 実行: python tools/gd.py run res://tools/draw_check.gd [面の番号] [区域]   描く関数が呼ばれ、スクリプトの誤りが無ければ DRAW_OK。
# 面の番号の既定は 5(1-5 に敵 7 種がいる)。6 でボス面(ボスの絵・盾の輪・体力の帯)。区域の既定は 1(例: 6 3 で砂の城塞)。
extends SceneTree

const StageView := preload("res://ui/stage_view.gd")
const StageStore := preload("res://core/stage_store.gd")
const Sprites := preload("res://ui/sprites.gd")
const EnemyArt := preload("res://ui/enemy_art.gd")
const Kinds := preload("res://core/enemy_kinds.gd")
const B := preload("res://core/balance.gd")

var _v: Node2D
var _frames := 0
var _combos := 0  # 全部の組を描いた数
var _combo_fail := 0


func _initialize() -> void:
	_v = StageView.new()
	var args := OS.get_cmdline_user_args()
	_v.stage = StageStore.load_stage(int(args[1]) if args.size() > 1 else 1, int(args[0]) if args.size() > 0 else 5)["stage"]
	_v.sheet = Sprites.load_sheet("player")
	_v.offset = 10
	root.add_child(_v)
	_v.draw.connect(_draw_every_combo)


## 全部の種類 × 動きの組を、面の画面の描く時に描く(画面の外の位置でもよい。描く関数が誤り無く通るかを見る)。
func _draw_every_combo() -> void:
	var art: RefCounted = _v.art
	var now := Time.get_ticks_msec()
	var target := Vector2(100, 600)
	for kind: String in EnemyArt.KINDS:
		var total := Kinds.telegraph_ticks(kind)
		var states: Array = [{"telegraph": 0, "timer": 99, "shots": 1}, {"telegraph": 0, "timer": 0, "shots": 1}]
		for left in range(total, 0, -maxi(1, total / 6)):
			states.append({"telegraph": left, "timer": 99, "shots": 1})
		for facing in [-1, 1]:
			for st: Dictionary in states:
				for hurt_t: float in [-1.0, 0.0, 0.5, 0.99]:
					var e := {"id": 900, "kind": kind, "facing": facing}
					e.merge(st)
					for tick in [0, 7, 13, 29]:
						_combos += 1
						if not art.draw(_v, e, Vector2(640, 360), target, tick, hurt_t):
							_combo_fail += 1
			for t: float in [0.0, 0.3, 0.6, 0.95]:
				art.draw_down(_v, kind, Vector2(640, 360), facing, t)
				_combos += 1
			_combos += 1
			if not art.draw_silhouette(_v, kind, Vector2(640, 360), facing, 0.5):
				_combo_fail += 1


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		var w = _v.world
		var c: Vector2 = w.player.center()
		w.player.stance_left = 6
		w.bullets.spawn("white", c + Vector2(20, 0), Vector2(-240, 0), 1, 0)  # 体に重なった白(Q-4)
		w.bullets.spawn("red", c + Vector2(200, -40), Vector2(-240, 0), 1, 0)
		var id: int = w.bullets.spawn("white", c + Vector2(120, -60), Vector2(360, 0), 1, 0)
		var b: Dictionary = w.bullets.get_by_id(id)
		b["owner"] = "player"
		b["perfect"] = true
		b["radius"] = 12.0
		var x := c + Vector2(260, -120)
		for k: String in ["heavy", "split", "orb"]:
			w.bullets.spawn(k, x, Vector2(-240, 0), 1, 0)
			x += Vector2(60, 0)
		var lv: Dictionary = w.bullets.get_by_id(w.bullets.spawn("white", x, Vector2(-240, 0), 1, 0))
		lv["level"] = 3
		for e: Dictionary in w.enemies:  # 敵の絵と予兆(画面の外の敵も描く関数は通る)
			e["telegraph"] = 10
			if e.has("phase"):  # ボスは盾の輪が出る段
				e["hp"] = 6
				Kinds.update_phase(e)
		w.freeze_left = 30  # 被弾の止め(体の右の白に当たった)
		w.hurt_mark = {"pos": c + Vector2(30, 0), "radius": 8.0, "kind": "white", "vel": Vector2(-240, 0)}
		var now := Time.get_ticks_msec()
		_v.fx.on_event({"type": "rally", "bullet": lv["id"], "level": 3, "pos": x}, now)
		_v.fx.on_event({"type": "return_hit", "bullet": id, "enemy": 9, "killed": true, "pos": Vector2(1100, 586), "kind": "shielder", "facing": 1}, now)
		_v.fx.on_event({"type": "parry", "bullet_ids": [id], "perfect": true, "dir": Vector2i(1, 0), "pos": c}, now)
		_v.fx.on_event({"type": "return_hit", "bullet": id, "enemy": 1, "killed": true, "pos": Vector2(1020, 586), "kind": "turret"}, now)
		_v.fx.on_event({"type": "multi_kill", "count": 2, "bullet": id, "pos": Vector2(1020, 586)}, now)
		_v.downs.append({"kind": "turret", "pos": Vector2(1020, 586), "facing": -1, "at": now})
		if not w.enemies.is_empty():
			_v.hurt_at[w.enemies[0]["id"]] = now  # 傷の絵
	if _frames >= 6:
		var kinds := {}
		for e: Dictionary in _v.world.enemies:
			kinds[e["kind"]] = true
		print("DRAW enemy_kinds=%d mark_drawn=%d sheets=%d bg=%s player_anim=%s" % [kinds.size(), _v.mark_drawn, _v.art.sheets.size(),
			not _v.bg_sheet.is_empty(), _v._actor.animation if _v._actor != null else "-"])
		print("DRAW draw=%d draw_top=%d bullets=%d sparks=%d flashes=%d popups=%d downs=%d" % [_v.draw_count, _v.draw_top_count,
			_v.world.bullets.list.size(), _v.fx.sparks.size(), _v.fx.flashes.size(), _v.fx.popups.size(), _v.downs.size()])
		print("DRAW combos=%d failed=%d" % [_combos, _combo_fail])
		var stage_kinds: int = _v.stage["sections"].reduce(func(acc: Dictionary, sec: Dictionary) -> Dictionary:
				for en: Dictionary in sec["enemies"]:
					acc[en["kind"]] = true
				return acc, {}).size()
		if _v.draw_count > 0 and _v.draw_top_count > 0 and _v.mark_drawn > 0 and kinds.size() == stage_kinds and _combos > 0 \
				and _combo_fail == 0 and _v.art.sheets.size() == EnemyArt.KINDS.size() and not _v.bg_sheet.is_empty():
			print("DRAW_OK")
		else:
			print("DRAW_NOT_OK(描く関数が呼ばれない・絵の無い組がある・シートが足りない)")
		quit(0)
	return false
