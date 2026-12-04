# 入力の割り当てのテスト: 仕様書 §9.1 の動作が全部あり、キーボードとゲームパッドの両方が初期から付いている(共通 §3)。
extends "res://tests/suite.gd"

const ACTIONS := ["move_left", "move_right", "aim_up", "aim_down", "jump", "parry", "roll", "pause"]


func _keys(action: String) -> Array:
	return InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return e is InputEventKey).map(
		func(e: InputEventKey) -> int: return e.physical_keycode)


func _buttons(action: String) -> Array:
	return InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return e is InputEventJoypadButton).map(
		func(e: InputEventJoypadButton) -> int: return e.button_index)


func _axes(action: String) -> Array:
	return InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion).map(
		func(e: InputEventJoypadMotion) -> Array: return [e.axis, e.axis_value])


func test_all_actions_have_key_and_pad() -> bool:
	for a: String in ACTIONS:
		ok(InputMap.has_action(a), "動作 %s が無い" % a)
		ok(_keys(a).size() == 1, "%s のキーは 1 つ" % a)
		ok(_buttons(a).size() + _axes(a).size() >= 1, "%s にゲームパッドが無い" % a)
	return true


func test_spec_bindings() -> bool:
	eq(_keys("move_left"), [KEY_A], "左は A")
	eq(_keys("move_right"), [KEY_D], "右は D")
	eq(_keys("aim_up"), [KEY_W], "上は W")
	eq(_keys("aim_down"), [KEY_S], "下は S")
	eq(_keys("jump"), [KEY_SPACE], "跳ぶは Space")
	eq(_keys("parry"), [KEY_J], "弾くは J")
	eq(_keys("roll"), [KEY_K], "転がるは K")
	eq(_keys("pause"), [KEY_ESCAPE], "一時停止は Esc")
	eq(_buttons("jump"), [JOY_BUTTON_A], "跳ぶはパッドの A")
	eq(_buttons("parry"), [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER], "弾くはパッドの X か RB")
	eq(_buttons("roll"), [JOY_BUTTON_B], "転がるはパッドの B")
	eq(_buttons("pause"), [JOY_BUTTON_START], "一時停止は Start")
	eq(_buttons("move_left"), [JOY_BUTTON_DPAD_LEFT], "左は十字キー")
	eq(_buttons("move_right"), [JOY_BUTTON_DPAD_RIGHT], "右は十字キー")
	eq(_buttons("aim_up"), [JOY_BUTTON_DPAD_UP], "上は十字キー")
	eq(_buttons("aim_down"), [JOY_BUTTON_DPAD_DOWN], "下は十字キー")
	eq(_axes("move_left"), [[JOY_AXIS_LEFT_X, -1.0]], "左は左スティック")
	eq(_axes("move_right"), [[JOY_AXIS_LEFT_X, 1.0]], "右は左スティック")
	eq(_axes("aim_up"), [[JOY_AXIS_LEFT_Y, -1.0]], "上は左スティック")
	eq(_axes("aim_down"), [[JOY_AXIS_LEFT_Y, 1.0]], "下は左スティック")
	return true
