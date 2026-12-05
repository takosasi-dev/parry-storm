# 面の画面の描く関数(_draw・_draw_top)を、中身のある状態で窓なしのまま実際に回す確かめ。
# 構え・白と赤と見切りで返した弾・倒した敵の白い光・まとめの数・弾いた輪を置いて数フレーム回し、描いた回数を印字する。
# 実行: python tools/gd.py run res://tools/draw_check.gd   描く関数が呼ばれ、スクリプトの誤りが無ければ DRAW_OK。
extends SceneTree

const StageView := preload("res://ui/stage_view.gd")
const StageStore := preload("res://core/stage_store.gd")
const Sprites := preload("res://ui/sprites.gd")

var _v: Node2D
var _frames := 0


func _initialize() -> void:
	_v = StageView.new()
	_v.stage = StageStore.load_stage(1, 1)["stage"]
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
		var now := Time.get_ticks_msec()
		_v.fx.on_event({"type": "parry", "bullet_ids": [id], "perfect": true, "dir": Vector2i(1, 0), "pos": c}, now)
		_v.fx.on_event({"type": "return_hit", "bullet": id, "enemy": 1, "killed": true, "pos": Vector2(1020, 586), "kind": "turret"}, now)
		_v.fx.on_event({"type": "multi_kill", "count": 2, "bullet": id, "pos": Vector2(1020, 586)}, now)
	if _frames >= 6:
		print("DRAW draw=%d draw_top=%d bullets=%d sparks=%d flashes=%d popups=%d" % [_v.draw_count, _v.draw_top_count,
			_v.world.bullets.list.size(), _v.fx.sparks.size(), _v.fx.flashes.size(), _v.fx.popups.size()])
		if _v.draw_count > 0 and _v.draw_top_count > 0:
			print("DRAW_OK")
		else:
			print("DRAW_NOT_CALLED(窓なしでは描く関数が呼ばれない)")
		quit(0)
	return false
