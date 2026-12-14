# このプロジェクトで使う Godot の API 名が、この版の ClassDB に実在するかを確かめて印字する(仕様書 §0「推測で書かない」)。
# 実行: python tools/gd.py run res://tools/api_probe.gd   全部あれば API_OK、無ければ MISSING の行と終了コード 1。
# 写し元: knock-chain の tools/api_probe.gd(コミット 242bcba)。調べる名前はこのゲームの物。
extends SceneTree

const METHODS := {
	"SpriteFrames": ["add_animation", "remove_animation", "has_animation", "set_animation_speed", "set_animation_loop",
		"get_animation_loop", "add_frame", "get_frame_count", "get_frame_texture", "get_animation_speed"],
	"AnimatedSprite2D": ["play", "stop", "pause", "is_playing"],
	"FileAccess": ["get_file_as_string", "file_exists", "open", "store_string", "close"],
	"Font": ["has_char"],
	"JSON": ["parse_string"],
	"RegEx": ["create_from_string", "search_all", "compile"],
	"SceneTree": ["create_timer", "quit"],
	"OS": ["get_cmdline_user_args", "get_cmdline_args", "get_keycode_string"],
	"CanvasItem": ["draw_line", "draw_rect", "draw_circle", "draw_arc", "queue_redraw", "draw_colored_polygon",
		"draw_polyline", "draw_string", "draw_string_outline", "draw_set_transform", "draw_texture", "draw_texture_rect"],
	"Texture2D": ["get_width", "get_height"],
	"Control": ["add_theme_font_size_override", "add_theme_color_override", "add_theme_constant_override", "grab_focus", "has_focus"],
	"AudioServer": ["set_bus_volume_db", "get_bus_volume_db", "set_bus_mute", "is_bus_mute", "get_bus_index", "add_bus", "set_bus_name",
		"set_bus_send", "get_bus_count", "add_bus_effect", "get_bus_effect_count", "get_bus_effect"],
	"AudioStream": ["get_length"],
	"Viewport": ["gui_get_focus_owner", "set_input_as_handled"],
	"Range": ["set_value_no_signal"],
	"Time": ["get_ticks_usec", "get_ticks_msec"],
	"DisplayServer": ["screen_get_refresh_rate", "window_get_vsync_mode", "get_name"],
	"Input": ["parse_input_event", "is_action_pressed", "action_press", "action_release"],
	"Engine": ["get_process_frames"],
	"ResourceLoader": ["exists"],
	"AudioStreamPlayer": ["play", "stop"],
	"DirAccess": ["get_files_at", "get_directories_at", "copy_absolute", "remove_absolute"],
	"InputMap": ["has_action", "action_get_events", "load_from_project_settings", "action_erase_event", "action_add_event"],
	"InputEvent": ["is_action_pressed", "is_echo"],
}
const PROPS := {
	"AnimatedSprite2D": ["sprite_frames", "centered", "offset", "flip_h", "frame", "animation", "speed_scale"],
	"AudioStreamPlayer": ["stream", "pitch_scale", "volume_db", "bus", "playing"],
	"AudioStreamWAV": ["loop_mode", "loop_begin", "loop_end", "mix_rate", "format", "stereo"],
	"ThemeDB": ["fallback_font"],
	"Theme": ["default_font", "default_font_size"],
	"Control": ["focus_mode", "custom_minimum_size", "theme", "mouse_filter"],
	"Button": ["text", "alignment"],
	"BaseButton": ["disabled", "button_pressed"],
	"Range": ["min_value", "max_value", "step", "value"],
	"GridContainer": ["columns"],
	"ColorRect": ["color"],
	"Node": ["process_mode"],
	"CanvasItem": ["modulate", "visible", "material"],
	"ShaderMaterial": ["shader"],
	"AudioEffectHardLimiter": ["ceiling_db", "pre_gain_db", "release"],
	"Shader": ["code"],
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
	"Input": ["joy_connection_changed"],
	"BaseButton": ["pressed", "toggled"],
	"Range": ["value_changed"],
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
