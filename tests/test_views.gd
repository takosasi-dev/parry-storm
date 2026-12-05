# タイミング合わせの画面のテスト(窓なし): 押しを渡して、数えた値・提案・遅れの標本と、依頼者が読む文字が出るところまで通す。
# 終わると「このずれを使う」が出て、押すと approve とずれを出す(承認した時だけ設定に入る、FR-18)。もう一度で測り直す。
# 窓なしでは frame_post_draw が来ないので、遅れは _after_draw を手で呼ぶ。画面は手で _process を回して進める。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Sprites := preload("res://ui/sprites.gd")
const CalibView := preload("res://ui/calib_view.gd")


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _parry() -> InputEventAction:
	var e := InputEventAction.new()
	e.action = "parry"
	e.pressed = true
	return e


## 弾が届く tick より late tick 後に毎回押して、最後まで回す。
func _round(v: Node2D, late: int) -> void:
	var pressed := {}
	var guard := 0
	while not v.calib.done and guard < 5000:
		for k in B.CALIB_COUNT:
			var contact: int = B.CALIB_LEAD + k * B.CALIB_INTERVAL + B.CALIB_TRAVEL + late
			if v.calib.tick >= contact and not pressed.has(k):
				pressed[k] = true
				v._input(_parry())
				v._after_draw()
		v._process(1.0 / 60.0)
		guard += 1


func test_calib_view_full_round_and_approve() -> bool:
	var v: Node2D = CalibView.new()
	v.sheet = Sprites.load_sheet("player")
	_root().add_child(v)
	ok(not v._menu.visible, "測っている間はボタンを出さない")
	_round(v, 0)
	ok(v.calib.done, "最後まで進まなかった")
	eq(v.all_ms.size(), B.CALIB_COUNT - B.CALIB_SKIP, "数えた押し(慣らしを除く)")
	eq(v.presses, B.CALIB_COUNT, "押した数")
	eq(v.lat.size(), B.CALIB_COUNT, "遅れの標本")
	ok(v._lat.text.contains("95%"), "遅れの中央値と 95% 値の文字: " + v._lat.text)
	ok(not v._now.text.is_empty(), "今の差の文字")
	ok(not v._result.text.is_empty() and v._result.text != S.CALIB_FAILED, "提案の文字: " + v._result.text)
	ok(not v._total.text.is_empty(), "これまでの全部の文字")
	ok(v._menu.visible and not v.use_button.disabled, "終わるとこのずれを使うが出る")
	var got := []
	v.chose.connect(func(what: String, arg: Variant) -> void: got.append([what, arg]))
	v.use_button.pressed.emit()
	eq(got, [["approve", v.calib.result()]], "承認するとずれを渡す")
	v.again_button.pressed.emit()
	ok(not v.calib.done and v.calib.tick == 0 and not v._menu.visible, "もう一度で測り直す")
	v.free()
	return true


func test_calib_view_no_press_cannot_approve() -> bool:
	var v: Node2D = CalibView.new()
	_root().add_child(v)
	var guard := 0
	while not v.calib.done and guard < 5000:
		v._process(1.0 / 60.0)
		guard += 1
	eq(v._result.text, S.CALIB_FAILED, "押さなければ測れなかった")
	ok(v.use_button.disabled, "使うボタンは押せない")
	v.free()
	return true
