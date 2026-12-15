# 画面のテスト(窓なし、ui/main.gd の切り替え): タイトル → 区域選択 → 面(bot)→ 結果 → 保存・ボスで区域が開く・読めない面は区域選択に理由・
# 一時停止(手で・窓から離れた・パッドが抜けた)・設定がすぐ効いて保存される・タイミング合わせの承認でずれが入る・キーの割り当て・
# どの画面も開いた時にボタンが選ばれている(キーボードとパッドで操作できる)・パッドの A と B がメニューの決定と戻る。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Main := preload("res://ui/main.gd")
const Save := preload("res://save/save_store.gd")
const Kit := preload("res://ui/kit.gd")
const Bot := preload("res://tests/bot.gd")
const Title := preload("res://ui/title.gd")
const AreaSelect := preload("res://ui/area_select.gd")
const Result := preload("res://ui/result.gd")
const Pause := preload("res://ui/pause.gd")
const Settings := preload("res://ui/settings.gd")
const CalibView := preload("res://ui/calib_view.gd")
const KeysView := preload("res://ui/keys_view.gd")
const StageView := preload("res://ui/stage_view.gd")

const PATH := "user://test_screens_save.json"


func _main() -> Node2D:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var m: Node2D = Main.new()
	m.save_path = PATH
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	return m


func _done(m: Node2D) -> void:
	m.save.reset_keys()
	m.apply_keys()
	m.free()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


## 面を bot で最後まで回し、結果の画面へ移るまで進める。
func _bot_finish(m: Node2D) -> void:
	m.stage_view.bot = Bot.new()
	var guard := 0
	while m.screen is StageView and guard < 2000:
		m.stage_view._process(1.0 / 60.0)
		guard += 1


func test_title_area_stage_result_saved() -> bool:
	var m := _main()
	ok(m.screen is Title, "最初はタイトル")
	ok(m.screen.first.has_focus(), "タイトルではじめるが選ばれている")
	m.screen.first.pressed.emit()
	ok(m.screen is AreaSelect, "はじめる → 区域選択")
	eq(m.screen.stage_buttons.size(), B.BOSS_STAGE, "区域 1 の面 5 とボス 1")
	ok(m.screen.stage_buttons[0].has_focus(), "1-1 が選ばれている")
	ok(m.screen.area_buttons[1].disabled, "区域 2 はまだ開いていない")
	m.screen.stage_buttons[0].pressed.emit()
	ok(m.screen is StageView and m.stage_view.stage["id"] == "1-1", "1-1 が始まる")
	_bot_finish(m)
	ok(m.screen is Result, "済むと結果の画面")
	if m.screen is Result:
		eq(m.screen.info["id"], "1-1", "結果の面")
		ok(m.screen.info["rec"]["new_best"], "初めては最高")
		eq(m.screen.first.text, S.NEXT, "次の面が選ばれている")
		ok(m.screen.first.has_focus(), "次の面にフォーカス")
	var disk: Variant = Save.parse(FileAccess.get_file_as_string(PATH))
	ok(disk is Dictionary and disk["stages"].has("1-1"), "1-1 の記録が保存された")
	m.screen.first.pressed.emit()
	ok(m.screen is StageView and m.stage_view.stage["id"] == "1-2", "次の面 → 1-2")
	m.show_area(1)
	ok(m.screen.stage_buttons[0].text.contains("評価"), "区域選択に最高が出る: " + m.screen.stage_buttons[0].text)
	_done(m)
	return true


func test_boss_clear_opens_area_2() -> bool:
	var m := _main()
	m.start_stage(1, B.BOSS_STAGE)
	_bot_finish(m)
	ok(m.screen is Result, "ボスの結果")
	if m.screen is Result:
		eq(m.screen.info["rec"]["opened_area"], 2, "区域 2 が開いた")
		eq(m.screen.first.text, S.RETRY, "ボスの後に次の面は無い")
	eq(m.save.areas_open(), 2, "保存の区域")
	m.show_area(1)
	ok(not m.screen.area_buttons[1].disabled and m.screen.area_buttons[1].text == S.area_tab(2, true, true), "区域 2 の札が押せる")
	ok(m.screen.area_buttons[2].disabled, "区域 3 はまだ開いていない")
	m.screen.area_buttons[1].pressed.emit()
	eq(m.screen.stage_buttons.size(), B.BOSS_STAGE, "区域 2 の面 5 とボス 1")
	ok(m.screen.stage_buttons[0].has_focus() and m.screen.stage_buttons[0].text.begins_with("2-1"), "2-1 が選ばれている")
	ok(m.screen.stage_buttons[B.BOSS_STAGE - 1].text.contains(S.BOSS_NAMES["boss_2"]), "ボス 2 の名前")
	_done(m)
	return true


func test_unreadable_stage_goes_back_with_reason() -> bool:
	var m := _main()
	m.start_stage(1, 99)
	ok(m.screen is AreaSelect, "区域選択へ戻る")
	ok(m.screen.error.begins_with(S.STAGE_ERROR), "理由を出す: " + m.screen.error)
	_done(m)
	return true


func test_pause_manual_focus_out_and_pad_out() -> bool:
	var m := _main()
	m.start_stage(1, 1)
	m.stage_view.pause_requested.emit()
	ok(m.top() is Pause, "一時停止の画面")
	eq(m.stage_view.process_mode, Node.PROCESS_MODE_DISABLED, "面は止まる")
	ok(m.stage_view.visible, "面は見せたまま")
	ok(m.top().first.has_focus(), "続けるが選ばれている")
	m.top().chose.emit("resume", null)
	ok(m.stack.is_empty() and m.stage_view.process_mode == Node.PROCESS_MODE_INHERIT, "続ける")
	# 本物の窓と同じく propagate_notification の中で届ける(その間は add_child が失敗する)。開くのは後(call_deferred)
	m.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(m.stack.all(func(n: Node) -> bool: return n.is_inside_tree()), "知らせの中で、木に入らない一時停止を積まない(固まる)")
	m.open_pause(S.PAUSE_FOCUS)  # 後で呼ばれる分。窓なしのテストはフレームを回さないので手で(smoke はフレームを回して見る)
	ok(m.top() is Pause and m.top().reason == S.PAUSE_FOCUS and m.top().is_inside_tree(), "窓から離れると止まる")
	m._on_joy(0, false)
	eq(m.stack.size(), 1, "止まっている時に重ねない")
	m.top().chose.emit("resume", null)
	m._on_joy(0, false)
	ok(m.top() is Pause and m.top().reason == S.PAUSE_PAD, "パッドが抜けると止まる")
	m.top().chose.emit("retry", null)
	ok(m.screen is StageView and m.stack.is_empty() and m.stage_view.world.tick == 0, "最初からやり直す")
	m.show_title()
	m.open_pause(S.PAUSE_FOCUS)
	ok(m.stack.is_empty(), "面の外では止めない")
	_done(m)
	return true


## 左寄せのボタン(キーの割り当て・区域選択の面)の字が、選んだ印の枠に掛からない(960x540 の窓で「左」の左が切れていた)。
func test_button_text_has_side_padding() -> bool:
	for state: String in ["normal", "focus", "hover"]:
		var sb := Kit.theme().get_stylebox(state, "Button")
		ok(sb != null and sb.content_margin_left >= 10.0 and sb.content_margin_right >= 10.0, "ボタンの字の左右の隙間 " + state)
	return true


## タイトルの下の版と開発の状況が、project の版と README の一番上の「開発の状況」と同じ(0.5.1 まで Phase 4 のまま残っていた)。
func test_title_version_and_status_match_readme() -> bool:
	var m := _main()
	var line := ""
	for c: Node in m.screen.get_children():
		if c is Label and (c as Label).text.begins_with("版 "):
			line = (c as Label).text
	eq(line, S.version(str(ProjectSettings.get_setting("application/config/version"))), "タイトルの版の行")
	ok(line.contains(str(ProjectSettings.get_setting("application/config/version"))), "project の版: " + line)
	ok(FileAccess.get_file_as_string("res://README.md").contains("開発の状況: " + S.DEV_STATUS), "README の開発の状況と同じ: " + S.DEV_STATUS)
	_done(m)
	return true


## パッドの B(もどる・転がる)で一時停止から続けても転がらない。離してから押せば転がる。
func test_resume_with_held_button_does_not_act() -> bool:
	var m := _main()
	m.start_stage(1, 1)
	for i in 240:  # 床に着くまで
		m.stage_view._process(1.0 / 60.0)
	m.open_pause("")
	Input.action_press("roll")
	m.top().chose.emit("resume", null)
	for i in 4:
		m.stage_view._process(1.0 / 60.0)
	eq(m.stage_view.world.player.roll_left, 0, "押されたままの B では転がらない")
	Input.action_release("roll")
	m.stage_view._process(1.0 / 60.0)
	Input.action_press("roll")
	m.stage_view._process(1.0 / 60.0)
	ok(m.stage_view.world.player.roll_left > 0, "離してから押せば転がる")
	Input.action_release("roll")
	_done(m)
	return true


func test_settings_apply_now_and_save() -> bool:
	var m := _main()
	m.start_stage(1, 1)
	m.open_pause("")
	m.top().chose.emit("settings", null)
	var s: Node = m.top()
	ok(s is Settings, "一時停止から設定")
	ok(s.sfx.has_focus(), "音量が選ばれている")
	s.shake.pressed.emit()
	eq(m.save.settings()["shake"], "half", "揺れ: 普通 → 半分")
	eq(m.stage_view.fx.shake_scale, 0.5, "面の揺れにすぐ効く")
	s.shake.pressed.emit()
	eq(m.stage_view.fx.shake_scale, 0.0, "なし")
	s.flash.button_pressed = false
	eq(m.stage_view.fx.flash_on, false, "白い光を切るとすぐ効く")
	s.offset.value = 3
	eq(m.stage_view.world.offset, 3, "判定のずれがすぐ効く")
	var sfx_bus := AudioServer.get_bus_index("Sfx")
	var bgm_bus := AudioServer.get_bus_index("Bgm")
	ok(sfx_bus > 0 and bgm_bus > 0 and sfx_bus != bgm_bus, "効果音と曲は別の母線")
	s.sfx.value = 0.0
	ok(AudioServer.is_bus_mute(sfx_bus) and not AudioServer.is_bus_mute(bgm_bus), "効果音の音量 0 で効果音だけ消える")
	s.sfx.value = 0.5
	ok(not AudioServer.is_bus_mute(sfx_bus) and absf(AudioServer.get_bus_volume_db(sfx_bus) - linear_to_db(0.5)) < 0.01, "効果音の音量 0.5")
	s.bgm.value = 0.0
	ok(AudioServer.is_bus_mute(bgm_bus) and not AudioServer.is_bus_mute(sfx_bus), "曲の音量 0 で曲だけ消える")
	s.bgm.value = 0.3
	ok(not AudioServer.is_bus_mute(bgm_bus) and absf(AudioServer.get_bus_volume_db(bgm_bus) - linear_to_db(0.3)) < 0.01, "曲の音量 0.3")
	ok(absf(AudioServer.get_bus_volume_db(0)) < 0.01 and not AudioServer.is_bus_mute(0), "Master は触らない")
	var disk: Dictionary = Save.parse(FileAccess.get_file_as_string(PATH))
	eq(disk["settings"], {"sfx": 0.5, "bgm": 0.3, "shake": "off", "flash": false}, "保存された")
	eq(int(disk["offset_ticks"]), 3, "ずれが保存された")
	s.chose.emit("back", null)
	ok(m.top() is Pause and m.top().visible and m.top().first.has_focus(), "設定から一時停止へ戻る")
	m.save.set_setting("sfx", B.DEFAULT_SFX)
	m.save.set_setting("bgm", B.DEFAULT_BGM)
	m.apply_settings()
	_done(m)
	return true


func test_settings_screen_fits() -> bool:
	# 効果音・曲の 2 行の音量を足しても、設定の画面の項目は 1280×720 に収まり、下の文とボタンに重ならない
	var m := _main()
	m.open_settings()
	var s: Node = m.top()
	var grid: GridContainer = null
	var box: VBoxContainer = null
	var note_y := 0.0
	for c: Node in s.get_children():
		if c is GridContainer:
			grid = c
		elif c is VBoxContainer:
			box = c
		elif c is Label and (c as Label).text == S.SET_OFFSET_NOTE:
			note_y = (c as Label).position.y
	ok(grid != null and box != null and note_y > 0.0, "項目・ボタン・ずれの説明がある")
	var g := grid.get_combined_minimum_size()
	ok(grid.position.y + g.y <= note_y, "項目の下 %.0f px がずれの説明 %.0f px より上" % [grid.position.y + g.y, note_y])
	ok(grid.position.x + g.x <= 1280.0, "項目の右 %.0f px が画面の中" % (grid.position.x + g.x))
	ok(box.position.y + box.get_combined_minimum_size().y <= 720.0, "ボタンの下 %.0f px が画面の中" % (box.position.y + box.get_combined_minimum_size().y))
	_done(m)
	return true


func test_calib_approve_sets_offset() -> bool:
	var m := _main()
	m.open_settings()
	m.top().chose.emit("calib", null)
	ok(m.top() is CalibView, "設定からタイミング合わせ")
	m.top().chose.emit("back", null)
	eq(m.save.offset(), 0, "もどるだけなら変えない")
	m.top().chose.emit("calib", null)
	m.top().chose.emit("approve", 4)
	eq(m.save.offset(), 4, "承認するとずれが入る")
	ok(m.top() is Settings, "設定へ戻る")
	eq(int(m.top().offset.value), 4, "設定のつまみも 4")
	m.top().chose.emit("back", null)
	ok(m.screen is Title and m.stack.is_empty() and m.screen.first.has_focus(), "設定からタイトルへ")
	_done(m)
	return true


func test_key_rebind_applies_to_input_map() -> bool:
	var m := _main()
	m.open_settings()
	m.top().chose.emit("keys", null)
	var k: Node = m.top()
	ok(k is KeysView, "設定からキーの割り当て")
	ok(k.rows["move_left"].has_focus(), "最初の動作が選ばれている")
	k._wait("parry")
	eq(k.rows["parry"].text, S.key_row(S.ACTION_NAMES["parry"], S.KEYS_WAIT), "キーを待つ")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_L
	e.pressed = true
	k._input(e)
	eq(m.save.keymap(), {"parry": KEY_L}, "保存された")
	eq(Kit.key_name("parry"), OS.get_keycode_string(KEY_L), "InputMap のキーが替わる")
	ok(InputMap.action_get_events("parry").any(func(ev: InputEvent) -> bool: return ev is InputEventJoypadButton), "パッドはそのまま")
	k._wait("roll")
	var pad_b := InputEventJoypadButton.new()
	pad_b.button_index = JOY_BUTTON_B
	pad_b.pressed = true
	k._input(pad_b)
	ok(k.waiting == "" and Kit.key_name("roll") == OS.get_keycode_string(KEY_K), "パッドの B でもやめる")
	k._wait("jump")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	k._input(esc)
	eq(Kit.key_name("jump"), OS.get_keycode_string(KEY_SPACE), "Esc でやめると変えない")
	m.save.reset_keys()
	m.apply_keys()
	eq(Kit.key_name("parry"), OS.get_keycode_string(KEY_J), "初期に戻す")
	_done(m)
	return true


func test_pad_a_and_b_drive_menus() -> bool:
	var m := _main()
	ok(InputMap.action_get_events("ui_accept").any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A), "ui_accept にパッドの A")
	ok(InputMap.action_get_events("ui_cancel").any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_B), "ui_cancel にパッドの B")
	Kit.add_pad_menu_keys()
	eq(InputMap.action_get_events("ui_accept").filter(func(e: InputEvent) -> bool: return e is InputEventJoypadButton).size(), 1, "何度足しても 1 つ")
	_done(m)
	return true
