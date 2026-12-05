# 面の評価(§9.9・FR-16)。S: 被弾 0 かつ まとめが s_multi 回以上。A: 被弾 ≤ 1。B: 被弾 ≤ 3。それ以外 C。
# 被弾とまとめの数え方は world.gd(hurts・multis)。同じ評価どうしを時間で比べるのは保存と一緒に Phase 3。
extends RefCounted


static func grade(hurts: int, multis: int, s_multi: int) -> String:
	if hurts == 0 and multis >= s_multi:
		return "S"
	if hurts <= 1:
		return "A"
	if hurts <= 3:
		return "B"
	return "C"
