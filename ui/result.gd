# 結果の画面(§2・FR-16・FR-17): 評価・被弾・まとめ・時間、これまでの最高か「最高を更新」、ボスを倒して開いた区域。
# 次の面・もう一度・区域選択へ。保存は main が済ませてから、その戻り(rec)を渡す。
extends Control

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const Kit := preload("res://ui/kit.gd")

signal chose(what: String, arg: Variant)

## {id, area, number, grade, hurts, multi, ticks, rec: {prev, new_best, opened_area}}
var info: Dictionary = {}
var first: Button


func _ready() -> void:
	Kit.fill(self)
	Kit.label(self, S.result_title(info["id"]), Vector2(0, 70), 36)
	Kit.label(self, info["grade"], Vector2(0, 130), 120, Kit.C_WARN)
	var time := S.time_text(int(info["ticks"]), B.TICK_HZ)
	Kit.label(self, S.result_line(info["hurts"], info["multi"], time), Vector2(0, 310), 26)
	var rec: Dictionary = info["rec"]
	var prev: Variant = rec["prev"]
	if rec["new_best"]:
		Kit.label(self, S.NEW_BEST, Vector2(0, 360), 24, Kit.C_RING)
	elif prev is Dictionary:
		Kit.label(self, S.result_prev(S.best_text(prev["grade"], S.time_text(int(prev["best_ticks"]), B.TICK_HZ))), Vector2(0, 360), 22, Kit.C_DIM)
	if int(rec["opened_area"]) > 0:
		Kit.label(self, S.area_opened(rec["opened_area"]), Vector2(0, 400), 26, Kit.C_WARN)
	var box := Kit.menu(self, Vector2(490, 460), 300)
	if int(info["number"]) < B.BOSS_STAGE:
		first = Kit.button(box, S.NEXT, func() -> void: chose.emit("play", [info["area"], int(info["number"]) + 1]))
	var retry := Kit.button(box, S.RETRY, func() -> void: chose.emit("play", [info["area"], info["number"]]))
	Kit.button(box, S.TO_AREA, func() -> void: chose.emit("area", info["area"]))
	if first == null:
		first = retry
	focus_first()


func focus_first() -> void:
	first.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		chose.emit("area", info["area"])
