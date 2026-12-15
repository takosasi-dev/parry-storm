# --smoke(§9.11): 窓なしで、画面を本物の入力(ゲームパッドの A・B・十字キーと動作)で通す。
# タイトル → 区域選択 → 1-1 を bot で遊ぶ → 結果 → 保存される → 次の面 → 一時停止と続ける → 窓から離れて自動で止まる → 区域選択へ →
# タイトル → 設定(音量・揺れを変えて保存される)→ タイミング合わせ(押しを数える)→ もどる →
# 区域の解放の鎖(区域 1〜4 の最初の面とボス面を bot で遊び、ボスで次の区域が開いて保存される。区域の札もパッドで選ぶ)・絵のシート(自分・敵・ボス・背景)が入っている・曲が 5 曲(メニューと区域 1〜4)とも入っている・タイトルと区域選択でメニューの曲が鳴り直さない。
# その後に core の試験: 区域 1〜4 の全部の面を bot で通す(面ごとの step の時間)・わざと倒れて戻る・弾 300 発の step の時間・タイミング合わせ。全部通れば SMOKE_OK。
extends Node

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const World := preload("res://core/world.gd")
const StageStore := preload("res://core/stage_store.gd")
const Calib := preload("res://core/calib.gd")
const Kinds := preload("res://core/enemy_kinds.gd")
const Save := preload("res://save/save_store.gd")
const Bot := preload("res://tests/bot.gd")
const Title := preload("res://ui/title.gd")
const AreaSelect := preload("res://ui/area_select.gd")
const Result := preload("res://ui/result.gd")
const Pause := preload("res://ui/pause.gd")
const Settings := preload("res://ui/settings.gd")
const CalibView := preload("res://ui/calib_view.gd")
const StageView := preload("res://ui/stage_view.gd")
const Kit := preload("res://ui/kit.gd")

var main: Node2D


func _ready() -> void:
	get_tree().create_timer(B.SMOKE_SECONDS).timeout.connect(run)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## ゲームパッドのボタンを押して離す(メニューのボタンは離した時に押される)。
func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)


func _action(action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)


func _wait(cond: Callable, seconds: float) -> bool:
	var start := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - start > seconds * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _focus_text() -> String:
	var f := get_viewport().gui_get_focus_owner()
	return f.text if f is Button else str(f)


func _saved() -> Variant:
	return Save.parse(FileAccess.get_file_as_string(main.SMOKE_SAVE)) if FileAccess.file_exists(main.SMOKE_SAVE) else null


func run() -> void:
	var ok := await _screens()
	ok = await _unlock_chain() and ok
	ok = _smoke_bgm() and ok
	ok = _smoke_art() and ok
	var play_ok := _smoke_play()
	var fail_ok := _smoke_fail()
	var b := Bot.bench(B.BENCH_BULLETS, B.BENCH_STEPS)
	print("SMOKE bench bullets=%d steps=%d median_us=%d max_us=%d(書き出した exe で測った値)" % [b["bullets"], b["steps"], b["median_us"], b["max_us"]])
	var calib_ok := _smoke_calib()
	var all_ok: bool = ok and play_ok and fail_ok and calib_ok
	if all_ok:
		print("SMOKE_OK")
	get_tree().quit(0 if all_ok else 1)


## 画面を通す。通らなかった所の名前を印字して偽。
func _screens() -> bool:
	var bad: Array = []
	# 字体: メニューの Label(Theme を付けた画面)と、Theme の無い所の Label(面の画面の案内など。project の既定の字体)が同梱の物で、漢字がある
	var plain := Label.new()
	main.add_child(plain)
	var fonts := [Kit.font(), (main.screen.get_child(1) as Label).get_theme_font("font"), plain.get_theme_font("font")]
	plain.free()
	var paths := fonts.map(func(f: Font) -> String: return f.resource_path if f != null else "null")
	var kanji: bool = fonts.all(func(f: Font) -> bool: return f != null and f.has_char("弾".unicode_at(0)))
	print("SMOKE font kit=%s title_label=%s plain_label=%s kanji=%s" % [paths[0], paths[1], paths[2], kanji])
	if not (paths.all(func(p: String) -> bool: return p == Kit.FONT) and kanji):
		bad.append("font")
	# タイトル → 区域選択
	var starts: int = main.bgm.starts
	print("SMOKE title focus=%s bgm=%s" % [_focus_text(), main.bgm.current])
	if not (main.screen is Title and _focus_text() == S.START and main.bgm.current == "title"):
		bad.append("title")
	await _pad(JOY_BUTTON_A)
	if not await _wait(func() -> bool: return main.screen is AreaSelect, 5.0):
		bad.append("area")
	print("SMOKE area focus=%s bgm=%s restarted=%d" % [_focus_text(), main.bgm.current, main.bgm.starts - starts])
	if main.bgm.current != "title" or main.bgm.starts != starts:  # メニューの曲は頭から鳴り直さない
		bad.append("menu_bgm")
	# 1-1 を bot で遊ぶ → 結果 → 保存
	main.bot_play = true
	await _pad(JOY_BUTTON_A)
	var played := await _wait(func() -> bool: return main.screen is Result, B.SMOKE_WAIT_SECONDS)
	main.bot_play = false
	var saved: Variant = _saved()
	var rec: Variant = saved["stages"].get("1-1") if saved is Dictionary else null
	print("SMOKE flow result=%s saved_1_1=%s focus=%s bgm=%s" % [played, rec, _focus_text(), main.bgm.current])
	if not played or rec == null or rec["grade"] != "S" or main.bgm.current != "area1":
		bad.append("result_save")
	# 次の面 → 一時停止 → 続ける → 窓から離れて自動で止まる → 区域選択へ
	await _pad(JOY_BUTTON_A)
	var next_ok := await _wait(func() -> bool: return main.stage_view != null and main.stage_view.stage["id"] == "1-2", 5.0)
	await _frames(3)
	await _action("pause")
	var paused: bool = main.top() is Pause
	await _pad(JOY_BUTTON_B)
	var resumed: bool = main.stack.is_empty() and main.stage_view.process_mode == Node.PROCESS_MODE_INHERIT
	main.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)  # 本物の窓と同じ届き方(_notification を直に呼ぶと見逃す)
	await _frames(2)
	var auto: bool = main.top() is Pause and main.top().reason == S.PAUSE_FOCUS and main.top().is_inside_tree()
	for i in 3:
		await _pad(JOY_BUTTON_DPAD_DOWN)
	var to_area_focus := _focus_text()
	await _pad(JOY_BUTTON_A)
	var back_area := await _wait(func() -> bool: return main.screen is AreaSelect, 5.0)
	print("SMOKE pause next=%s paused=%s resumed=%s auto=%s focus=%s to_area=%s" % [next_ok, paused, resumed, auto, to_area_focus, back_area])
	if not (next_ok and paused and resumed and auto and back_area):
		bad.append("pause")
	# タイトル → 設定: 音量を 1 段下げ、揺れを 1 つ替える → 保存される
	await _pad(JOY_BUTTON_B)
	await _wait(func() -> bool: return main.screen is Title, 5.0)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	var in_settings := await _wait(func() -> bool: return main.top() is Settings, 5.0)
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _pad(JOY_BUTTON_DPAD_DOWN)  # 曲の音量
	await _pad(JOY_BUTTON_DPAD_DOWN)  # 画面の揺れ
	await _pad(JOY_BUTTON_A)
	saved = _saved()
	var st: Variant = saved["settings"] if saved is Dictionary else {}
	print("SMOKE settings open=%s saved=%s sfx_bus_db=%.1f" % [in_settings, st, AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Sfx"))])
	if not (in_settings and st is Dictionary and is_equal_approx(float(st.get("sfx", 0)), B.DEFAULT_SFX - B.SFX_STEP) and st.get("shake") == B.SHAKE_ORDER[1]):
		bad.append("settings")
	# 設定 → タイミング合わせ(十字キーで下へ 3 つ)→ 弾くを押す → B でもどる
	for i in 3:
		await _pad(JOY_BUTTON_DPAD_DOWN)
	var calib_focus := _focus_text()
	await _pad(JOY_BUTTON_A)
	var calib_open := await _wait(func() -> bool: return main.top() is CalibView, 5.0)
	var view: Node = main.top()
	var start := Time.get_ticks_msec()
	while calib_open and Time.get_ticks_msec() - start < B.SMOKE_LATENCY_SECONDS * 1000.0:
		await _action("parry")
	var presses: int = view.presses if calib_open else 0
	var ticks: int = view.calib.tick if calib_open else 0
	var samples: int = view.lat.size() if calib_open else 0  # もどると画面は消える
	await _pad(JOY_BUTTON_B)
	var calib_back: bool = main.top() is Settings
	# 窓なし(headless)では描かないので frame_post_draw が来ず、遅れの標本は 0 のまま。その時は押しを数えたことだけを見る
	print("SMOKE calib_view focus=%s open=%s tick=%d presses=%d lat_samples=%d back=%s display=%s" % [calib_focus, calib_open, ticks, presses,
		samples, calib_back, DisplayServer.get_name()])
	if not (calib_open and ticks > 0 and presses > 0 and calib_back):
		bad.append("calib_view")
	print("SMOKE screens %s" % ("ok" if bad.is_empty() else "NG " + ",".join(bad)))
	return bad.is_empty()


## 区域の解放の鎖(FR-17): タイトル → 区域選択。区域 1〜4 の順に、区域の札をパッドで選び(区域 1 はそのまま)、最初の面とボス面を bot で遊ぶ。
## ボス面の結果で次の区域が開き(区域 4 の後は開かない)、保存に区域の数と 2 つの面の記録が残る。面を始めると、その区域の曲になる。
func _unlock_chain() -> bool:
	var bad: Array = []
	await _pad(JOY_BUTTON_B)  # 設定 → タイトル
	await _wait(func() -> bool: return main.top() is Title, 5.0)
	await _pad(JOY_BUTTON_A)
	await _wait(func() -> bool: return main.screen is AreaSelect, 5.0)
	for a in range(1, B.AREAS + 1):
		if a > 1:  # 面の一覧の一番上から上へ出ると今の区域の札。右へ 1 つで開いたばかりの区域
			await _pad(JOY_BUTTON_DPAD_UP)
			var on_tab := _focus_text()
			await _pad(JOY_BUTTON_DPAD_RIGHT)
			if _focus_text() != S.area_tab(a, true, true):
				bad.append("tab%d(%s)" % [a, on_tab])
			await _pad(JOY_BUTTON_A)
		var first := _focus_text()
		var rows := []
		for n: int in [1, B.BOSS_STAGE]:
			if n == B.BOSS_STAGE:  # 結果 → B で区域選択 → ボス面まで下へ
				await _pad(JOY_BUTTON_B)
				await _wait(func() -> bool: return main.screen is AreaSelect, 5.0)
				for i in B.BOSS_STAGE - 1:
					await _pad(JOY_BUTTON_DPAD_DOWN)
			main.bot_play = true
			await _pad(JOY_BUTTON_A)
			var played := await _wait(func() -> bool: return main.screen is Result, B.SMOKE_WAIT_SECONDS)
			main.bot_play = false
			var info: Dictionary = main.screen.info if played else {}
			rows.append("%s:%s" % [info.get("id", "-"), info.get("grade", "-")])
			if not played or info["id"] != "%d-%d" % [a, n] or main.bgm.current != "area%d" % a:
				bad.append("%d-%d" % [a, n])
			elif n == B.BOSS_STAGE and int(info["rec"]["opened_area"]) != (a + 1 if a < B.AREAS else 0):
				bad.append("open%d" % a)
		var saved: Variant = _saved()
		var open: int = saved["areas_open"] if saved is Dictionary else 0
		print("SMOKE unlock area=%d first=%s played=%s areas_open=%d" % [a, first, ",".join(rows), open])
		if open != mini(a + 1, B.AREAS) or not first.begins_with("%d-1" % a):
			bad.append("area%d" % a)
		await _pad(JOY_BUTTON_B)  # 結果 → 区域選択
		await _wait(func() -> bool: return main.screen is AreaSelect, 5.0)
	var saved: Variant = _saved()
	var recs: int = saved["stages"].size() if saved is Dictionary else 0
	print("SMOKE unlock %s stages_saved=%d" % ["ok" if bad.is_empty() else "NG " + ",".join(bad), recs])
	return bad.is_empty()


## 絵: 書き出した exe の中に、自分・敵 7 種・ボス 4 体・背景のシートが入っていて読める(区域 1〜4 の背景がある)。
func _smoke_art() -> bool:
	var art: RefCounted = preload("res://ui/enemy_art.gd").new()
	var bg := preload("res://ui/sprites.gd").load_sheet("bg")
	var areas := 0
	if not bg.is_empty():
		for a in range(1, B.AREAS + 1):
			areas += int((bg["frames"] as SpriteFrames).has_animation("a%d" % a))
	var good: bool = art.sheets.size() == art.KINDS.size() and areas == B.AREAS and not main.sheet.is_empty() \
		and (main.sheet["frames"] as SpriteFrames).has_animation("hurt")
	print("SMOKE art enemy_sheets=%d/%d bg_areas=%d player=%s %s" % [art.sheets.size(), art.KINDS.size(), areas, not main.sheet.is_empty(), "ok" if good else "NG"])
	return good


## 曲: 書き出した exe の中に 5 曲とも入っていて、頭から尻まで繰り返す(曲は git に入れず書き出しの前に作るので、無音の exe を通さない)。
func _smoke_bgm() -> bool:
	var g: Node = main.bgm
	var parts: Array = []
	var good: bool = g.streams.size() == g.TRACKS.size()
	for track: String in g.TRACKS:
		var st: AudioStreamWAV = g.streams.get(track)
		if st == null:
			parts.append("%s=なし" % track)
			continue
		parts.append("%s=%.2fs loop=%d end=%d" % [track, st.get_length(), st.loop_mode, st.loop_end])
		good = good and st.loop_mode == AudioStreamWAV.LOOP_FORWARD and st.get_length() > 15.0 and st.loop_end == g.frames(st)
	print("SMOKE bgm %s %s" % [" ".join(parts), "ok" if good else "NG"])
	return good


## 区域 1〜4 の全部の面(普通 5 とボス 1 ずつ)を bot で通し、出るはずの events を数える(見切り・普通・まとめ 2・全部の面が済む・転がる・
## 赤を弾いていない・7 種の敵とボス 4 体を全部倒す・盾で返されて打ち合い・ボスの段が替わる・1-1 は評価 S)。
## 面ごとに 1 step の時間(中央値・最大、マイクロ秒)と画面の弾の最大数を出す(一番重い面を見る)。
func _smoke_play() -> bool:
	var ev: Array = []
	var red := 0
	var cleared := 0
	var steps := 0
	var grades: Array = []
	var total := 0
	var heavy := {"id": "", "max_us": 0, "median_us": 0, "bullets": 0}
	for a in range(1, B.AREAS + 1):
		var line: Array = []
		for n in range(1, B.BOSS_STAGE + 1):
			total += 1
			var got := StageStore.load_stage(a, n)
			if not got["ok"]:
				print("SMOKE play %d-%d を読めない %s" % [a, n, got["errors"]])
				return false
			var w := World.new(got["stage"], 1, 0)
			var bot := Bot.new()
			var times: Array = []
			var most := 0
			var events: Array = []
			while not w.all_cleared() and times.size() < B.SMOKE_MAX_TICKS:
				var inp := bot.decide(w)
				var t0 := Time.get_ticks_usec()
				w.step(inp)
				times.append(Time.get_ticks_usec() - t0)
				most = maxi(most, w.bullets.list.size())
				events.append_array(w.events())
			times.sort()
			var med: int = times[times.size() / 2]
			steps += times.size()
			cleared += int(w.state() == "cleared")
			grades.append(w.grade)
			line.append("%s %s med=%d max=%d b=%d" % [w.stage["id"], w.grade if w.grade != "" else "-", med, times[-1], most])
			if med > int(heavy["median_us"]):
				heavy = {"id": w.stage["id"], "max_us": times[-1], "median_us": med, "bullets": most}
			for e: Dictionary in events:
				if e["type"] == "parry":
					for id: int in e["bullet_ids"]:
						if bot.kinds.get(id, "") == "red":
							red += 1
			ev.append_array(events)
		print("SMOKE stages %s" % " | ".join(line))
	print("SMOKE heaviest stage=%s median_us=%d max_us=%d bullets_max=%d(step の中央値が一番大きい面、書き出した exe で測った値)" % [
		heavy["id"], heavy["median_us"], heavy["max_us"], heavy["bullets"]])
	var perfect := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "parry" and e["perfect"]).size()
	var normal := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "parry" and not e["perfect"]).size()
	var multi2 := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "multi_kill" and e["count"] == 2).size()
	var killed := {}
	for e: Dictionary in ev:
		if e["type"] == "return_hit" and e["killed"]:
			killed[e["kind"]] = true
	print("SMOKE play stages=%d/%d steps=%d parry=%d perfect=%d multi_kill2=%d roll=%d hurt=%d whiff=%d red_parried=%d grades=%s" % [
		cleared, total, steps, normal, perfect, multi2, Bot.count(ev, "roll"), Bot.count(ev, "hurt"), Bot.count(ev, "whiff"), red, ",".join(grades)])
	print("SMOKE play killed=%s shield=%d rally=%d boss_phase=%d" % [
		",".join(killed.keys()), Bot.count(ev, "shield"), Bot.count(ev, "rally"), Bot.count(ev, "boss_phase")])
	var phases := 0  # ボスの段が替わる数(段の数 − 1 の和)
	for k: String in B.BOSS:
		phases += B.BOSS[k]["phases"].size() - 1
	return (cleared == B.AREAS * B.BOSS_STAGE and perfect >= 1 and normal >= 1 and multi2 >= 1 and Bot.count(ev, "roll") >= 1 and red == 0
		and Kinds.KINDS.all(func(k: String) -> bool: return killed.has(k)) and B.BOSS.keys().all(func(k: String) -> bool: return killed.has(k))
		and Bot.count(ev, "shield") >= 1 and Bot.count(ev, "rally") >= 1 and Bot.count(ev, "boss_phase") == phases and grades[0] == "S")


## わざと倒れて戻る走り: 区画 4(体力が減る)で何もせず 5 回被弾 → 毎回 HURT_FREEZE_TICKS の間 tick が止まる → 区画 4 の入口からやり直し
## → 最後まで済んで評価 C。
func _smoke_fail() -> bool:
	var w := World.new(StageStore.load_stage(1, 1)["stage"], 1, 0)
	var bot := Bot.new()
	bot.passive = true
	var ev: Array = []
	var frozen := 0  # 被弾の後、tick が進まなかった step の数
	for i in B.SMOKE_MAX_TICKS:
		if w.all_cleared():
			break
		var t := w.tick
		var in_freeze := w.freeze_left > 0
		w.step(bot.decide(w))
		if in_freeze and w.tick == t:
			frozen += 1
		ev.append_array(w.events())
		if bot.passive and w.events().any(func(e: Dictionary) -> bool: return e["type"] == "respawn"):
			bot.passive = false
	var hurts := Bot.count(ev, "hurt")
	print("SMOKE fail hurt=%d frozen_steps=%d respawn=%d hp=%d state=%s grade=%s" % [hurts, frozen, Bot.count(ev, "respawn"), w.player.hp, w.state(), w.grade])
	return hurts >= B.PLAYER_HP and frozen >= hurts * B.HURT_FREEZE_TICKS and Bot.count(ev, "respawn") == 1 and w.state() == "cleared" and w.grade == "C"




# 弾が届く 2 tick 後に毎回押すと、差は全部 +2、提案も +2 になる。
func _smoke_calib() -> bool:
	var c := Calib.new()
	var contacts: Array = []
	for k in B.CALIB_COUNT:
		contacts.append(B.CALIB_LEAD + k * B.CALIB_INTERVAL + B.CALIB_TRAVEL + 2)
	while not c.done:
		if c.tick in contacts:
			c.press()
		c.step()
	print("SMOKE calib diffs=%s suggest=%s" % [c.diffs, c.result()])
	return c.result() == 2 and c.valid_diffs().size() == B.CALIB_COUNT - B.CALIB_SKIP
