# タイミング合わせ(core/calib.gd)のテスト: 押した tick から差が出る・慣らしと空振りを数えない・提案の切り詰め・中央値・標準偏差・95% 値。
extends "res://tests/suite.gd"

const B := preload("res://core/balance.gd")
const Calib := preload("res://core/calib.gd")


## 弾 k に対して、届く tick + offsets[k] で押して最後まで回す(offsets[k] が null なら押さない)。
func _run(offsets: Array) -> Calib:
	var c := Calib.new()
	var at := {}
	for k in B.CALIB_COUNT:
		if offsets[k] != null:
			at[B.CALIB_LEAD + k * B.CALIB_INTERVAL + B.CALIB_TRAVEL + int(offsets[k])] = true
	while not c.done:
		if at.has(c.tick):
			c.press()
		c.step()
	return c


func test_diffs_follow_press_tick() -> bool:
	var c := _run([0, 0, -3, -1, 0, 2, 4, 5])
	eq(c.diffs, [0, 0, -3, -1, 0, 2, 4, 5], "弾ごとの差")
	eq(c.valid_diffs(), [-3, -1, 0, 2, 4, 5], "最初の 2 発は慣らし")
	eq(c.result(), 0, "中央値(偶数個は小さい方の中央)")
	return true


func test_late_presser_gets_positive_offset() -> bool:
	eq(_run([9, 9, 6, 6, 6, 6, 6, 6]).result(), 6, "遅れがちなら正")
	eq(_run([0, 0, 20, 20, 20, 20, 20, 20]).result(), B.OFFSET_MAX, "FR-19 の上限で切り詰める")
	eq(_run([0, 0, -20, -20, -20, -20, -20, -20]).result(), B.OFFSET_MIN, "FR-19 の下限で切り詰める")
	return true


func test_too_few_presses_fails() -> bool:
	eq(_run([0, 0, 0, 0, 0, null, null, null]).result(), null, "数えた押しが 3 個では測れない")
	eq(_run([0, 0, 0, 0, 0, 0, null, null]).result(), 0, "4 個なら測れる")
	return true


func test_far_press_is_miss() -> bool:
	var c := Calib.new()
	var misses := 0
	while not c.done:
		if c.tick == B.CALIB_LEAD + B.CALIB_TRAVEL - B.CALIB_MAX_DIFF - 1:
			c.press()
		c.step()
		for e: Dictionary in c.events():
			if e["type"] == "calib_miss":
				misses += 1
	eq(misses, 1, "届く tick から CALIB_MAX_DIFF より前の押しは空振り")
	eq(c.diffs[0], null, "空振りは数えない")
	return true


func test_second_press_same_shot_ignored() -> bool:
	var c := Calib.new()
	var contact := B.CALIB_LEAD + B.CALIB_TRAVEL
	while not c.done:
		if c.tick == contact or c.tick == contact + 3:
			c.press()
		c.step()
	eq(c.diffs[0], 0, "同じ弾は最初の押しだけ")
	return true


func test_bullet_reaches_body_at_contact() -> bool:
	var c := Calib.new()
	var contact := B.CALIB_LEAD + B.CALIB_TRAVEL
	var x_at_contact := -1.0
	var x_at_start := -1.0
	while c.tick <= contact:
		var shots: Array = c.snapshot()["shots"]
		if c.tick == B.CALIB_LEAD and not shots.is_empty():
			x_at_start = shots[0]["x"]
		if c.tick == contact and not shots.is_empty():
			x_at_contact = shots[0]["x"]
		c.step()
	eq(x_at_contact, B.BODY_RADIUS + B.CALIB_BULLET_RADIUS, "届く tick で弾の縁が体の縁")
	ok(x_at_start > x_at_contact, "弾は右から来る")
	return true


func test_stats() -> bool:
	eq(Calib.median([]), 0.0, "空の中央値")
	eq(Calib.median([3, 1, 2]), 2.0, "奇数個の中央値")
	eq(Calib.median([4, 1, 3, 2]), 2.0, "偶数個は小さい方の中央")
	eq(Calib.sd([5]), 0.0, "1 個の標準偏差")
	ok(absf(Calib.sd([2, 4, 4, 4, 5, 5, 7, 9]) - 2.138) < 0.001, "標本の標準偏差(n − 1)")
	var hundred: Array = []
	for i in 100:
		hundred.append(float(i + 1))
	eq(Calib.p95(hundred), 95.0, "1〜100 の 95% 値")
	eq(Calib.p95([7.5]), 7.5, "1 個の 95% 値")
	eq(Calib.ticks_to_ms(12), 100.0, "12 tick = 100 ms")
	return true
