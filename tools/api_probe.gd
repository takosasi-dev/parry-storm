# このプロジェクトで使う Godot の API 名が、この版の ClassDB に実在するかを確かめて印字する(仕様書 §0「推測で書かない」)。
# 実行: python tools/gd.py run res://tools/api_probe.gd   全部あれば API_OK、無ければ MISSING の行と終了コード 1。
# 写し元: knock-chain の tools/api_probe.gd(コミット 242bcba)。調べる名前はこのゲームの物。
extends SceneTree

const METHODS := {
	"SpriteFrames": ["add_animation", "remove_animation", "has_animation", "set_animation_speed", "set_animation_loop",
		"get_animation_loop", "add_frame", "get_frame_count"],
	"AnimatedSprite2D": ["play", "stop", "pause", "is_playing"],
	"FileAccess": ["get_file_as_string", "file_exists"],
	"JSON": ["parse_string"],
	"RegEx": ["create_from_string", "search_all"],
	"SceneTree": ["create_timer", "quit"],
	"OS": ["get_cmdline_user_args", "get_cmdline_args"],
	"CanvasItem": ["draw_line", "draw_rect", "draw_circle", "draw_arc", "queue_redraw", "draw_colored_polygon",
		"draw_polyline", "draw_string", "draw_string_outline"],
	"Control": ["add_theme_font_size_override", "add_theme_color_override"],
	"Time": ["get_ticks_usec", "get_ticks_msec"],
	"DisplayServer": ["screen_get_refresh_rate", "window_get_vsync_mode", "get_name"],
	"Input": ["parse_input_event", "is_action_pressed"],
	"Engine": ["get_process_frames"],
	"ResourceLoader": ["exists"],
	"AudioStreamPlayer": ["play"],
	"DirAccess": ["get_files_at", "get_directories_at"],
	"InputMap": ["has_action", "action_get_events"],
	"InputEvent": ["is_action_pressed", "is_echo"],
}
const PROPS := {
	"AnimatedSprite2D": ["sprite_frames", "centered", "offset", "flip_h", "frame", "animation", "speed_scale"],
	"AudioStreamPlayer": ["stream", "pitch_scale"],
	"ThemeDB": ["fallback_font"],
	"Node": ["process_mode"],
	"CanvasItem": ["modulate", "visible"],
	"AtlasTexture": ["atlas", "region"],
	"Label": ["text", "horizontal_alignment"],
	"InputEventAction": ["action", "pressed"],
	"InputEventKey": ["physical_keycode", "echo"],
	"InputEventJoypadButton": ["button_index"],
	"InputEventJoypadMotion": ["axis", "axis_value"],
}
const SIGNALS := {
	"AnimatedSprite2D": ["frame_changed", "animation_finished"],
	"RenderingServer": ["frame_post_draw"],
}


func _initialize() -> void:
	var missing := 0
	for cls: String in METHODS:
		for m: String in METHODS[cls]:
			if not ClassDB.class_has_method(cls, m):
				print("MISSING method %s.%s" % [cls, m])
				missing += 1
	for cls: String in PROPS:
		var names := ClassDB.class_get_property_list(cls).map(func(p: Dictionary) -> String: return p["name"])
		for p: String in PROPS[cls]:
			if not p in names:
				print("MISSING property %s.%s" % [cls, p])
				missing += 1
	for cls: String in SIGNALS:
		for s: String in SIGNALS[cls]:
			if not ClassDB.class_has_signal(cls, s):
				print("MISSING signal %s.%s" % [cls, s])
				missing += 1
	print("Godot %s" % Engine.get_version_info()["string"])
	if missing == 0:
		print("API_OK")
	quit(1 if missing else 0)
