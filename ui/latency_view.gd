# 遅れを測る画面(Phase 0、R-1 の材料)。弾くの押しを受けた時刻から、そのフレームを描き終えるまで(frame_post_draw)の時間を集め、中央値・95% 値を出す。
# OS が押しを受けてから Godot に届くまでと、描いた絵が画面に出るまでは入らない(下限の値)。押すと白い四角を出すので、カメラで撮って全体を数えられる。
# 測り方は parry-duel の ui/debug.gd(コミット df8197f)の mark_input と frame_post_draw の形を写した。
extends Node2D

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Calib := preload("res://core/calib.gd")
const Actor := preload("res://ui/actor.gd")
const Kit := preload("res://ui/kit.gd")
const FLASH := Rect2(860, 200, 300, 300)
const FLOOR_Y := 500.0

var sheet: Dictionary = {}
var lat: Array = []  # ms
var frame_ms: Array = []
var presses := 0
var _pending := false
var _t_input := 0
var _flash := 0
var _actor: AnimatedSprite2D
var _stats: Label
var _frame: Label


func _ready() -> void:
	RenderingServer.frame_post_draw.connect(_after_draw)
	Kit.label(self, S.LAT_TITLE, Vector2(0, 40), 40)
	Kit.label(self, S.LAT_GUIDE, Vector2(0, 110), 22)
	_stats = Kit.label(self, S.LAT_NONE, Vector2(0, 560), 26)
	_frame = Kit.label(self, "", Vector2(0, 600), 18, Kit.C_DIM)
	Kit.label(self, S.LAT_NOTE, Vector2(0, 640), 16, Kit.C_DIM)
	Kit.label(self, S.BACK, Vector2(0, 680), 16, Kit.C_DIM)
	if not sheet.is_empty():
		_actor = Actor.new()
		_actor.position = Vector2(400, FLOOR_Y)
		add_child(_actor)
		_actor.setup(sheet, "idle", 1)
		_actor.animation_finished.connect(func() -> void: _actor.play("idle"))


func _exit_tree() -> void:
	RenderingServer.frame_post_draw.disconnect(_after_draw)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("parry") and not event.is_echo():
		_t_input = Time.get_ticks_usec()
		_pending = true
		_flash = B.LAT_FLASH_FRAMES
		presses += 1
		if _actor != null:
			_actor.stop()
			_actor.play("parry")
		queue_redraw()


func _after_draw() -> void:
	if not _pending:
		return
	_pending = false
	_push(lat, (Time.get_ticks_usec() - _t_input) / 1000.0)


static func _push(list: Array, v: float) -> void:
	list.append(snappedf(v, 0.01))
	if list.size() > B.LAT_MAX_SAMPLES:
		list.pop_front()


func _process(delta: float) -> void:
	_push(frame_ms, delta * 1000.0)
	if not lat.is_empty():
		_stats.text = S.lat_stats(lat.size(), Calib.median(lat), Calib.p95(lat), lat.max())
	var hz := DisplayServer.screen_get_refresh_rate()
	var vsync: int = DisplayServer.window_get_vsync_mode()
	_frame.text = S.lat_frame(Calib.median(frame_ms), Calib.p95(frame_ms), S.VSYNC_NAMES[vsync] if vsync < S.VSYNC_NAMES.size() else str(vsync), hz)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(Kit.color("line"), 1.0))
	draw_line(Vector2(120, FLOOR_Y), Vector2(700, FLOOR_Y), Kit.C_FLOOR, 2.0)
	draw_rect(FLASH, Kit.C_FLASH if _flash > 0 else Kit.C_PANEL)
	if _flash > 0:
		_flash -= 1
