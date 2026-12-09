# 面の画面の描く関数(_draw・_draw_top)を、中身のある状態で窓なしのまま実際に回す確かめ。
# 構え・弾 5 種と見切りで返した弾と段 3 の弾・敵 7 種の形と予兆・倒した敵の白い光・まとめの数・打ち合いの段・弾いた輪・
# 被弾の止めの囲みを置いて数フレーム回し、描いた回数を印字する。
# 実行: python tools/gd.py run res://tools/draw_check.gd [面の番号] [区域]   描く関数が呼ばれ、スクリプトの誤りが無ければ DRAW_OK。
# 面の番号の既定は 5(1-5 に敵 7 種がいる)。6 でボス面(ボスの形・盾の輪・体力の帯)。区域の既定は 1(例: 6 3 で砂の城塞)。
extends SceneTree

const StageView := preload("res://ui/stage_view.gd")
const StageStore := preload("res://core/stage_store.gd")
const Sprites := preload("res://ui/sprites.gd")

var _v: Node2D
var _frames := 0


func _initialize() -> void:
	_v = StageView.new()
	var args := OS.get_cmdline_user_args()
	_v.stage = StageStore.load_stage(int(args[1]) if args.size() > 1 else 1, int(args[0]) if args.size() > 0 else 5)["stage"]
	_v.sheet = Sprites.load_sheet("player")
	_v.offset = 10
	root.add_child(_v)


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
		for e: Dictionary in w.enemies:  # 敵の形と予兆(画面の外の敵も描く関数は通る)
			e["telegraph"] = 10
			if e.has("phase"):  # ボスは盾の輪が出る段
				e["hp"] = 6
				preload("res://core/enemy_kinds.gd").update_phase(e)
		w.freeze_left = 30  # 被弾の止め(体の右の白に当たった)
		w.hurt_mark = {"pos": c + Vector2(30, 0), "radius": 8.0, "kind": "white", "vel": Vector2(-240, 0)}
		var now := Time.get_ticks_msec()
		_v.fx.on_event({"type": "rally", "bullet": lv["id"], "level": 3, "pos": x}, now)
		_v.fx.on_event({"type": "return_hit", "bullet": id, "enemy": 9, "killed": true, "pos": Vector2(1100, 586), "kind": "shielder"}, now)
		_v.fx.on_event({"type": "parry", "bullet_ids": [id], "perfect": true, "dir": Vector2i(1, 0), "pos": c}, now)
		_v.fx.on_event({"type": "return_hit", "bullet": id, "enemy": 1, "killed": true, "pos": Vector2(1020, 586), "kind": "turret"}, now)
		_v.fx.on_event({"type": "multi_kill", "count": 2, "bullet": id, "pos": Vector2(1020, 586)}, now)
	if _frames >= 6:
		var kinds := {}
		for e: Dictionary in _v.world.enemies:
			kinds[e["kind"]] = true
		print("DRAW enemy_kinds=%d mark_drawn=%d" % [kinds.size(), _v.mark_drawn])
		print("DRAW draw=%d draw_top=%d bullets=%d sparks=%d flashes=%d popups=%d" % [_v.draw_count, _v.draw_top_count,
			_v.world.bullets.list.size(), _v.fx.sparks.size(), _v.fx.flashes.size(), _v.fx.popups.size()])
		if _v.draw_count > 0 and _v.draw_top_count > 0 and _v.mark_drawn > 0 and kinds.size() == _v.stage["sections"].reduce(func(acc: Dictionary, sec: Dictionary) -> Dictionary:
				for en: Dictionary in sec["enemies"]:
					acc[en["kind"]] = true
				return acc, {}).size():
			print("DRAW_OK")
		else:
			print("DRAW_NOT_CALLED(窓なしでは描く関数が呼ばれない)")
		quit(0)
	return false
