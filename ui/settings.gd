# 設定の画面(FR-19・FR-21): 効果音の音量・曲の音量・画面の揺れ(普通・半分・なし)・白い光・判定のずれ(−10〜+10 tick)。
# 変えたらすぐ保存し、changed で main に知らせてすぐ効かせる。タイミング合わせ・キーの割り当ての画面へも入れる(chose)。
# 音量とずれはつまみ(選んで左右)、揺れは押すたびに替わる札、白い光は入り切り。Esc・B でもどる。
extends Control

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Kit := preload("res://ui/kit.gd")
const Calib := preload("res://core/calib.gd")

signal chose(what: String, arg: Variant)
signal changed

var save: RefCounted  # save/save_store.gd
var sfx: HSlider
var bgm: HSlider
var shake: Button
var flash: CheckButton
var offset: HSlider
var _sfx_label: Label
var _bgm_label: Label
var _offset_label: Label


func _ready() -> void:
	Kit.fill(self)
	Kit.label(self, S.SETTINGS, Vector2(0, 40), 40)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(200, 130)
	grid.add_theme_constant_override("h_separation", 32)
	grid.add_theme_constant_override("v_separation", 18)
	add_child(grid)
	var st: Dictionary = save.settings()
	sfx = _slider(grid, S.SET_SFX, 0.0, 1.0, B.SFX_STEP, float(st["sfx"]))
	_sfx_label = _value_label(grid)
	sfx.value_changed.connect(func(v: float) -> void:
		save.set_setting("sfx", snappedf(v, B.SFX_STEP))
		_refresh_labels()
		changed.emit())
	bgm = _slider(grid, S.SET_BGM, 0.0, 1.0, B.SFX_STEP, float(st["bgm"]))
	_bgm_label = _value_label(grid)
	bgm.value_changed.connect(func(v: float) -> void:
		save.set_setting("bgm", snappedf(v, B.SFX_STEP))
		_refresh_labels()
		changed.emit())
	_name(grid, S.SET_SHAKE)
	shake = Kit.button(grid, "", _next_shake)
	shake.custom_minimum_size = Vector2(240, 0)
	grid.add_child(Control.new())
	_name(grid, S.SET_FLASH)
	flash = CheckButton.new()
	flash.focus_mode = Control.FOCUS_ALL
	flash.button_pressed = bool(st["flash"])
	flash.toggled.connect(func(on: bool) -> void:
		save.set_setting("flash", on)
		_refresh_labels()
		changed.emit())
	grid.add_child(flash)
	grid.add_child(Control.new())
	offset = _slider(grid, S.SET_OFFSET, B.OFFSET_MIN, B.OFFSET_MAX, 1.0, save.offset())
	_offset_label = _value_label(grid)
	offset.value_changed.connect(func(v: float) -> void:
		save.set_offset(int(v))
		_refresh_labels()
		changed.emit())
	Kit.label(self, S.SET_OFFSET_NOTE, Vector2(0, 440), 18, Kit.C_DIM)
	var box := Kit.menu(self, Vector2(440, 490), 400)
	Kit.button(box, S.SET_CALIB, func() -> void: chose.emit("calib", null))
	Kit.button(box, S.SET_KEYS, func() -> void: chose.emit("keys", null))
	Kit.button(box, S.BACK_BUTTON, func() -> void: chose.emit("back", null))
	_refresh_labels()
	focus_first()


func _name(grid: GridContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	grid.add_child(l)


func _slider(grid: GridContainer, text: String, lo: float, hi: float, step: float, value: float) -> HSlider:
	_name(grid, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(360, 32)
	s.focus_mode = Control.FOCUS_ALL
	grid.add_child(s)
	return s


func _value_label(grid: GridContainer) -> Label:
	var l := Label.new()
	l.custom_minimum_size = Vector2(240, 0)
	grid.add_child(l)
	return l


func _next_shake() -> void:
	var now: String = save.settings()["shake"]
	save.set_setting("shake", B.SHAKE_ORDER[(B.SHAKE_ORDER.find(now) + 1) % B.SHAKE_ORDER.size()])
	_refresh_labels()
	changed.emit()


## 保存の値を画面に出し直す(タイミング合わせでずれが変わった後にも呼ぶ)。
func refresh() -> void:
	offset.set_value_no_signal(save.offset())
	_refresh_labels()


func _refresh_labels() -> void:
	var st: Dictionary = save.settings()
	_sfx_label.text = S.sfx_value(float(st["sfx"]))
	_bgm_label.text = S.sfx_value(float(st["bgm"]))
	shake.text = S.SHAKE_NAMES[st["shake"]]
	flash.text = S.ON if st["flash"] else S.OFF
	_offset_label.text = S.offset_value(save.offset(), Calib.ticks_to_ms(save.offset()))


func focus_first() -> void:
	sfx.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		chose.emit("back", null)
