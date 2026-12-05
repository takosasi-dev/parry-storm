# 区域選択の画面(§2): 上に区域 1〜4 の札、下に選んだ区域の面(普通 5 とボス 1)と最高の評価・時間。
# 開いていない区域・面がまだ無い区域は押せない(FR-17)。開いている区域の面は全部選べる(仕様書に面の解放の決まりは無い)。
# 面を読めなかった時は、main が理由を error に入れてこの画面へ戻す(§10)。Esc・B でタイトルへ。
extends Control

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Kit := preload("res://ui/kit.gd")
const StageStore := preload("res://core/stage_store.gd")

signal chose(what: String, arg: Variant)

var save: RefCounted  # save/save_store.gd
var area := 1
var error := ""
var stage_buttons: Array = []  # 選べる面のボタン(上から 1-1…)
var area_buttons: Array = []


func _ready() -> void:
	Kit.fill(self)
	_build()


static func has_stage(a: int, n: int) -> bool:
	return FileAccess.file_exists(StageStore.DIR.path_join("%d/%d.json" % [a, n]))


func _build() -> void:
	for c: Node in get_children():
		if not c is ColorRect:
			c.queue_free()
	stage_buttons = []
	area_buttons = []
	Kit.label(self, S.AREA_TITLE, Vector2(0, 40), 36)
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(80, 120)
	tabs.add_theme_constant_override("separation", 12)
	add_child(tabs)
	for a in range(1, B.AREAS + 1):
		var open: bool = a <= save.areas_open()
		var b := Kit.button(tabs, S.area_tab(a, open, has_stage(a, 1)), _pick_area.bind(a))
		b.disabled = not open or not has_stage(a, 1)
		b.add_theme_font_size_override("font_size", 20)
		area_buttons.append(b)
	var box := Kit.menu(self, Vector2(240, 210), 800)
	for n in range(1, B.BOSS_STAGE + 1):
		if not has_stage(area, n):
			continue
		var id := "%d-%d" % [area, n]
		var best: Variant = save.best(id)
		var best_text := S.NOT_PLAYED if best == null else S.best_text(best["grade"], S.time_text(int(best["best_ticks"]), B.TICK_HZ))
		var boss_name := S.BOSS_1 if area == 1 else ""
		var b := Kit.button(box, S.stage_row(area, n, n == B.BOSS_STAGE, boss_name, best_text), func() -> void: chose.emit("play", [area, n]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		stage_buttons.append(b)
	Kit.button(box, S.BACK_BUTTON, func() -> void: chose.emit("back", null))
	if error != "":
		Kit.label(self, error, Vector2(0, 650), 18, Kit.C_HP)
	focus_first()


func _pick_area(a: int) -> void:
	area = a
	error = ""
	_build()


func focus_first() -> void:
	if not stage_buttons.is_empty():
		(stage_buttons[0] as Button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		chose.emit("back", null)
