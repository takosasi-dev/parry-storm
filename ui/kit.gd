# 画面の色の表。art_src/palette.py の PALETTE と同じ値を持つ(共通 §5.2。tests/test_art.gd が食い違いを見る)。
# 画面だけで使う色(背景・文字・弾)は PALETTE の外に置く。
# 写し元: knock-chain の ui/kit.gd(コミット 242bcba)。
extends RefCounted

const PALETTE := {
	"skin": "#F2C29B",
	"hair": "#2B2F45",
	"coat": "#1FA99A",
	"pants": "#33415C",
	"bracer": "#E9E2CF",
	"scarf": "#F2B33D",
	"shoe": "#262A36",
	"line": "#141820",
	"eye": "#141820",
	"warn": "#FFDF00",
	"e_steel": "#69727F",
	"e_dark": "#434A55",
	"e_trim": "#858C97",
	"e_lens": "#262B33",
	"e_olive": "#6A705F",
	"e_bronze": "#6E645A",
	"e_violet": "#66627A",
	"e_mauve": "#6F5E66",
	"e_slate": "#5D6570",
	"e_shield": "#A9B0BB",
	"e_khaki": "#61635A",
	"b1": "#5B6575",
	"b2": "#686E7A",
	"b2_wing": "#4B525F",
	"b3": "#786D5D",
	"b3_dark": "#564C3F",
	"b4": "#5C5A6E",
	"b4_arm": "#45465A",
	"bg1_sky": "#1C232C",
	"bg1_far": "#222A33",
	"bg1_near": "#272F37",
	"bg2_sky": "#1B2225",
	"bg2_far": "#232C2E",
	"bg2_mist": "#2C3537",
	"bg3_sky": "#2A2520",
	"bg3_far": "#332C25",
	"bg3_near": "#3A3229",
	"bg4_sky": "#1C1A26",
	"bg4_far": "#25222F",
	"bg4_near": "#2C2838",
}

const C_TEXT := Color("E8EDF2")
const C_DIM := Color("8B95A5")
const C_FLOOR := Color(1, 1, 1, 0.25)
const C_WHITE_BULLET := Color("F4F6F8")  # 白い弾(D-6: 丸)
const C_RING := Color("1FA99A")  # 弾く輪・自分の色
const C_FLASH := Color("FFFFFF")
const C_PANEL := Color("2A323C")
const C_RED_BULLET := Color("E5484D")  # 赤い弾(D-6: とげ)。弾けない
const C_HEAVY_BULLET := Color("8E7CF0")  # 重い弾(D-6: 二重の輪)
const C_SPLIT_BULLET := Color("7CD992")  # 分かれる弾(D-6: 三つ葉)
const C_ORB_BULLET := Color("F0A35E")  # 大玉(D-6: 大きい丸に縞)
const C_WARN := Color("FFDF00")  # 撃つ前の予兆・sniper の照準の線・注意の字・打ち合いの点と弾の段の輪。弾 6 色から離す(0.5.1、tests/test_art.gd)
const C_SHIELD := Color("D9DEE6")  # 盾
const C_MARK := Color("FFE066")  # 被弾の止めで当たった弾を囲む輪(D-8)
const C_HP := Color("E5484D")  # 体力
const C_ENEMY := Color("A7AEBB")  # 形だけの敵(シートが無い時)
const C_ENEMY_DARK := Color("5B6474")
const C_GATE := Color(0.95, 0.7, 0.24, 0.55)  # 先へ進む壁(D-10)
const C_SOLID := Color("3A4350")
# 床と足場の上の縁の色(区域ごと。背景より明るく、敵・弾より暗い)
const C_SOLID_TOP := {"a1": Color("56616E"), "a2": Color("55625F"), "a3": Color("6B5F4E"), "a4": Color("5A5470")}
const C_BG := Color("161C21")


const FONT := "res://assets/fonts/NotoSansJP-Subset.ttf"  # 同梱の字体(tools/subset_font.py で strings.gd の字に絞る)
static var _font: Font = null


## 画面の字体。project.godot の gui/theme/custom_font と同じ物(_draw で字を描く時に使う)。
static func font() -> Font:
	if _font == null:
		_font = load(FONT) if ResourceLoader.exists(FONT) else ThemeDB.fallback_font
	return _font


static func color(key: String) -> Color:
	return Color(PALETTE[key])


static var _theme: Theme = null


const BUTTON_PAD := 12.0  # ボタンの字と枠の間(左寄せの字が選んだ印の枠に掛かっていた。960x540 の窓で「左」の左が切れた、0.5.2)


## 画面(メニュー)の Theme: 同梱の字体と、読める大きさの既定の字の大きさ。ボタンの字の左右に BUTTON_PAD の隙間。
static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_theme.default_font = font()
		_theme.default_font_size = 26
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			var sb := ThemeDB.get_default_theme().get_stylebox(state, "Button").duplicate() as StyleBox
			sb.content_margin_left = BUTTON_PAD
			sb.content_margin_right = BUTTON_PAD
			_theme.set_stylebox(state, "Button", sb)
			# CheckButton は Button の型を継ぐので、そのままだと上の枠を拾って見た目が変わる。既定の物のままにする
			_theme.set_stylebox(state, "CheckButton", ThemeDB.get_default_theme().get_stylebox(state, "CheckButton"))
	return _theme


## メニューの画面の土台: 1280×720 を覆う Control に Theme を付ける。bg が透明でなければ塗る。
static func fill(c: Control, bg: Color = C_BG) -> void:
	c.position = Vector2.ZERO
	c.size = Vector2(1280, 720)
	c.theme = theme()
	if bg.a > 0.0:
		var r := ColorRect.new()
		r.color = bg
		r.size = c.size
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(r)


## 縦に並べるボタンの箱。pos は左上、width は幅。
static func menu(parent: Node, pos: Vector2, width: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.position = pos
	box.size = Vector2(width, 0)
	box.add_theme_constant_override("separation", 12)
	parent.add_child(box)
	return box


static func button(parent: Node, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


## ゲームパッドでメニューを押せるようにする: ui_accept に A、ui_cancel に B を足す(Godot 4.7 の既定には無い)。何度呼んでも 1 つずつ。
static func add_pad_menu_keys() -> void:
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var has := InputMap.action_get_events(pair[0]).any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton and e.button_index == pair[1])
		if not has:
			var e := InputEventJoypadButton.new()
			e.button_index = pair[1]
			InputMap.action_add_event(pair[0], e)


## 動作の今のキーボードのキーの名前(無ければ "-")。
static func key_name(action: String) -> String:
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			return OS.get_keycode_string((e as InputEventKey).physical_keycode)
	return "-"


## 横幅 1280 の中で揃える文字。align は HORIZONTAL_ALIGNMENT_*。
static func label(parent: Node, text: String, pos: Vector2, font_size: int, col: Color = C_TEXT,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, width: float = 1280.0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(width, font_size * 1.5)
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l
