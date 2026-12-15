# 画面の切り替え(§2): タイトル → 区域選択 → 面 → 結果、面の上の一時停止、設定(タイミング合わせ・キーの割り当て)。
# 土台の画面(screen)の上に、重ねる画面(stack: 一時停止・設定・タイミング合わせ・キー)を積む。積むと下の画面は止めて隠す(一時停止の下の面は見せる)。
# 保存(save_store)を持ち、設定をすぐ効かせる(音量・揺れ・白い光・判定のずれ・キー)。曲(audio/bgm.gd)は面と結果では区域の曲、タイトル・区域選択・タイトルから開いた設定ではメニューの曲(移っても頭から鳴り直さない)。窓から離れた・パッドが抜けた時は面を自動で止める(FR-20)。--smoke は ui/smoke.gd。
extends Node2D

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const StageStore := preload("res://core/stage_store.gd")
const Save := preload("res://save/save_store.gd")
const Sprites := preload("res://ui/sprites.gd")
const Kit := preload("res://ui/kit.gd")
const StageView := preload("res://ui/stage_view.gd")
const Title := preload("res://ui/title.gd")
const AreaSelect := preload("res://ui/area_select.gd")
const Result := preload("res://ui/result.gd")
const Pause := preload("res://ui/pause.gd")
const Settings := preload("res://ui/settings.gd")
const CalibView := preload("res://ui/calib_view.gd")
const KeysView := preload("res://ui/keys_view.gd")
const Bot := preload("res://tests/bot.gd")
const Smoke := preload("res://ui/smoke.gd")
const Bgm := preload("res://audio/bgm.gd")
const Sfx := preload("res://audio/sfx.gd")

const SMOKE_SAVE := "user://smoke_save.json"  # --smoke は手元の保存に触らない(毎回消して決まった状態から)

var save_path := Save.PATH  # テストは別の置き場を入れてから足す
var save: Save
var sheet: Dictionary = {}
var screen: Node = null  # 土台の画面
var stack: Array = []  # 重ねた画面(上が後ろ)
var stage_view: Node2D = null  # 今の面(土台が面の時だけ)
var stage_at := {}  # 今の面の {area, number}
var bot_play := false  # 真なら、次に始める面は bot が遊ぶ(--smoke)
var bgm: Node  # audio/bgm.gd


func _ready() -> void:
	Kit.add_pad_menu_keys()
	bgm = Bgm.new()
	add_child(bgm)
	sheet = Sprites.load_sheet("player")
	var smoke := "--smoke" in Array(OS.get_cmdline_user_args()) + Array(OS.get_cmdline_args())
	if smoke and FileAccess.file_exists(SMOKE_SAVE):
		DirAccess.remove_absolute(SMOKE_SAVE)
	save = Save.new(SMOKE_SAVE if smoke else save_path)
	apply_keys()
	apply_settings()
	Input.joy_connection_changed.connect(_on_joy)
	show_title()
	if smoke:
		var s := Smoke.new()
		s.main = self
		add_child(s)


# ---------- 土台の画面 ----------

func _set_screen(n: Node) -> Node:
	while not stack.is_empty():
		stack.pop_back().queue_free()
	if screen != null:
		screen.queue_free()
	screen = n
	stage_view = n if n is StageView else null
	add_child(n)
	return n


func show_title() -> void:
	var t := Title.new()
	t.note = S.SAVE_BROKEN if save.broken else ""
	t.chose.connect(_on_title)
	_set_screen(t)
	bgm.play("title")


func _on_title(what: String, _arg: Variant) -> void:
	match what:
		"area":
			show_area(1)
		"settings":
			open_settings()
		"quit":
			get_tree().quit()


func show_area(area: int, error: String = "") -> void:
	var a := AreaSelect.new()
	a.save = save
	a.area = area
	a.error = error
	a.chose.connect(func(what: String, arg: Variant) -> void:
		if what == "play":
			start_stage(arg[0], arg[1])
		else:
			show_title())
	_set_screen(a)
	bgm.play("title")


## 面を始める。読めない面(§10・INV-5)は始めず、区域選択へ戻して理由を出す。
func start_stage(area: int, number: int) -> void:
	var got := StageStore.load_stage(area, number)
	if not got["ok"]:
		show_area(area, S.STAGE_ERROR + ", ".join(got["errors"]))
		return
	var v: Node2D = StageView.new()
	v.stage = got["stage"]
	v.sheet = sheet
	v.offset = save.offset()
	if bot_play:
		v.bot = Bot.new()
	v.finished.connect(_on_stage_finished)
	v.pause_requested.connect(open_pause.bind(""))
	stage_at = {"area": area, "number": number}
	_set_screen(v)
	_apply_to_stage()
	bgm.play("area%d" % area)


func _on_stage_finished(info: Dictionary) -> void:
	var st: Dictionary = stage_view.stage
	var rec: Dictionary = save.record_stage(st["id"], info["grade"], int(info["ticks"]), st["kind"] == "boss", stage_at["area"])
	var r := Result.new()
	r.info = info.duplicate()
	r.info.merge({"id": st["id"], "area": stage_at["area"], "number": stage_at["number"], "rec": rec})
	r.chose.connect(func(what: String, arg: Variant) -> void:
		if what == "play":
			start_stage(arg[0], arg[1])
		else:
			show_area(int(arg)))
	_set_screen(r)


# ---------- 重ねる画面 ----------

func top() -> Node:
	return screen if stack.is_empty() else stack.back()


## n を上に積む。下の画面は止める。hide_below が偽なら下を見せたまま(一時停止の下の面)。
func push(n: Node, hide_below: bool = true) -> Node:
	var below := top()
	below.process_mode = Node.PROCESS_MODE_DISABLED
	if hide_below:
		below.visible = false
	stack.append(n)
	add_child(n)
	return n


## 一番上を外し、下の画面を動かして選ぶ所を戻す。
func pop() -> void:
	stack.pop_back().queue_free()
	var below := top()
	below.process_mode = Node.PROCESS_MODE_INHERIT
	below.visible = true
	if below == stage_view:
		stage_view.block_held()
	if below.has_method("focus_first"):
		below.focus_first()


## 面を一時停止する(FR-20)。reason は自動で止めた理由(手で止めた時は空)。面の外・面が済んだ後・もう止まっている時は何もしない。
func open_pause(reason: String) -> void:
	if stage_view == null or not stack.is_empty() or not stage_view.clear_info.is_empty():
		return
	var p := Pause.new()
	p.reason = reason
	p.chose.connect(_on_pause)
	push(p, false)


func _on_pause(what: String, _arg: Variant) -> void:
	match what:
		"resume":
			pop()
		"retry":
			start_stage(stage_at["area"], stage_at["number"])
		"settings":
			open_settings()
		"area":
			show_area(stage_at["area"])


func open_settings() -> void:
	var s := Settings.new()
	s.save = save
	s.changed.connect(apply_settings)
	s.chose.connect(_on_settings)
	push(s)


func _on_settings(what: String, _arg: Variant) -> void:
	match what:
		"calib":
			open_calib()
		"keys":
			open_keys()
		"back":
			pop()


func open_calib() -> void:
	var c: Node2D = CalibView.new()
	c.sheet = sheet
	c.current_offset = save.offset()
	c.chose.connect(func(what: String, arg: Variant) -> void:
		if what == "approve" and arg != null:  # 依頼者が承認した時だけ設定に入れる(FR-18)
			save.set_offset(int(arg))
			apply_settings()
		pop()
		if top().has_method("refresh"):
			top().refresh())
	push(c)


func open_keys() -> void:
	var k := KeysView.new()
	k.save = save
	k.changed.connect(apply_keys)
	k.chose.connect(func(_what: String, _arg: Variant) -> void: pop())
	push(k)


# ---------- 設定を効かせる ----------

## 音量(効果音は母線 Sfx、曲は母線 Bgm)と、面があれば揺れ・白い光・判定のずれ。設定を変えるたびに呼ぶ。
func apply_settings() -> void:
	for pair: Array in [[Sfx.BUS, "sfx"], [Bgm.BUS, "bgm"]]:
		var i := Bgm.bus(pair[0])
		var v := float(save.settings()[pair[1]])
		AudioServer.set_bus_mute(i, v <= 0.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))
	_apply_to_stage()


func _apply_to_stage() -> void:
	if stage_view == null:
		return
	var st: Dictionary = save.settings()
	stage_view.fx.shake_scale = float(B.SHAKE_LEVELS[st["shake"]])
	stage_view.fx.flash_on = bool(st["flash"])
	stage_view.offset = save.offset()
	stage_view.world.offset = save.offset()  # 残り tick の計算にだけ使う(INV-3)


## キーボードの割り当てを保存の物にする。project.godot の初期に戻してから、変えた動作のキーだけ差し替える(パッドはそのまま)。
func apply_keys() -> void:
	InputMap.load_from_project_settings()
	Kit.add_pad_menu_keys()
	var km: Dictionary = save.keymap()
	for action: String in km:
		for e: InputEvent in InputMap.action_get_events(action):
			if e is InputEventKey:
				InputMap.action_erase_event(action, e)
		var k := InputEventKey.new()
		k.physical_keycode = int(km[action])
		InputMap.action_add_event(action, k)


# ---------- 自動で止める(FR-20) ----------

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# 本物の窓では propagate_notification の中で届き、その間は add_child が失敗する(一時停止が木に入らず固まった)。後で開く
		open_pause.call_deferred(S.PAUSE_FOCUS)


func _on_joy(_device: int, connected: bool) -> void:
	if not connected:
		open_pause(S.PAUSE_PAD)
