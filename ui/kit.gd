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
}

const C_TEXT := Color("E8EDF2")
const C_DIM := Color("8B95A5")
const C_FLOOR := Color(1, 1, 1, 0.25)
const C_WHITE_BULLET := Color("F4F6F8")  # 白い弾(D-6: 丸)
const C_RING := Color("1FA99A")  # 弾く輪・自分の色
const C_FLASH := Color("FFFFFF")
const C_PANEL := Color("2A323C")
const C_RED_BULLET := Color("E5484D")  # 赤い弾(D-6: とげ)。弾けない
const C_ENEMY := Color("A7AEBB")  # 形だけの敵(Phase 1)
const C_ENEMY_DARK := Color("5B6474")
const C_GATE := Color(0.95, 0.7, 0.24, 0.55)  # 先へ進む壁(D-10)
const C_SOLID := Color("3A4350")
const C_BG := Color("161C21")


static func color(key: String) -> Color:
	return Color(PALETTE[key])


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
