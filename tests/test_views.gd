# 遅れを測る画面とタイミング合わせの画面のテスト(窓なし): 押しを渡して、数えた値と、依頼者が読む文字が出るところまで通す。
# 窓なしでは frame_post_draw が来ないので、遅れの画面は _after_draw を手で呼ぶ。画面は手で _process を回して進める。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Sprites := preload("res://ui/sprites.gd")
const LatencyView := preload("res://ui/latency_view.gd")
const CalibView := preload("res://ui/calib_view.gd")


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _parry() -> InputEventAction:
	var e := InputEventAction.new()
	e.action = "parry"
	e.pressed = true
	return e


func test_latency_view_records_and_shows() -> bool:
	var v: Node2D = LatencyView.new()
	v.sheet = Sprites.load_sheet("player")
	_root().add_child(v)
	eq(v._stats.text, S.LAT_NONE, "押す前")
	for i in 3:
		v._input(_parry())
		v._after_draw()
		v._process(1.0 / 60.0)
	eq(v.presses, 3, "押した数")
	eq(v.lat.size(), 3, "標本の数")
	ok(v._stats.text != S.LAT_NONE and v._stats.text.contains("95%"), "中央値と 95% 値の文字: " + v._stats.text)
	ok(not v._frame.text.is_empty(), "1 フレームの時間の文字")
	v.free()
	return true


func test_calib_view_full_round() -> bool:
	var v: Node2D = CalibView.new()
	v.sheet = Sprites.load_sheet("player")
	_root().add_child(v)
	var pressed := {}
	var guard := 0
	while not v.calib.done and guard < 5000:
		for k in B.CALIB_COUNT:
			var contact: int = B.CALIB_LEAD + k * B.CALIB_INTERVAL + B.CALIB_TRAVEL
			if v.calib.tick >= contact and not pressed.has(k):
				pressed[k] = true
				v._input(_parry())
		v._process(1.0 / 60.0)
		guard += 1
	ok(v.calib.done, "最後まで進まなかった")
	eq(v.all_ms.size(), B.CALIB_COUNT - B.CALIB_SKIP, "数えた押し(慣らしを除く)")
	ok(not v._now.text.is_empty(), "今の差の文字")
	ok(not v._result.text.is_empty() and v._result.text != S.CALIB_FAILED, "提案の文字: " + v._result.text)
	ok(v._total.text.contains(S.CALIB_AGAIN), "これまでの全部の文字: " + v._total.text)
	v._input(_parry())
	ok(not v.calib.done and v.calib.tick == 0, "終わった後に押すと測り直す")
	v.free()
	return true
