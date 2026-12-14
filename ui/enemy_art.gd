# 敵とボスのシートの絵(Phase 5。Blender の台本 art_src/enemy_*.py・boss_*.py): core の敵の値(telegraph・timer・shots・facing)と
# 画面が覚えた「傷を受けた時刻」から動き(待機・歩く・予兆・撃った・傷・倒れる)とコマを選び、体の円の中心(足元の点)に描く。
# 砲身のある種類は砲身のコマ(予兆で口が光り、撃った直後は火)を自分の方へ回して重ねる。描くだけで、当たり・状態は core が決める(INV-2)。
extends RefCounted

const B := preload("res://core/balance.gd")
const Kinds := preload("res://core/enemy_kinds.gd")
const Sprites := preload("res://ui/sprites.gd")

const KINDS := ["turret", "walker", "heavy_gun", "splitter", "orb_mage", "shielder", "sniper", "boss_1", "boss_2", "boss_3", "boss_4"]
const BODY_ANIMS := ["idle", "walk", "windup", "attack", "hurt", "down"]  # 体の動きの全部(テストと draw_check が見る)

var sheets := {}  # 種類 → シート(Sprites.load_sheet)


func _init() -> void:
	for kind: String in KINDS:
		if FileAccess.file_exists(Sprites.DIR.path_join(sheet_name(kind) + ".json")):
			var s := Sprites.load_sheet(sheet_name(kind))
			if not s.is_empty():
				sheets[kind] = s


static func sheet_name(kind: String) -> String:
	return kind if kind.begins_with("boss_") else "enemy_" + kind


func has_art(kind: String) -> bool:
	return sheets.has(kind)


func _has(kind: String, anim: String) -> bool:
	return (sheets[kind]["frames"] as SpriteFrames).has_animation(anim)


func _count(kind: String, anim: String) -> int:
	return (sheets[kind]["frames"] as SpriteFrames).get_frame_count(anim)


## 生きている敵 e の [動き, コマ]。hurt_t は傷を受けてからの進み(0〜1、受けていなければ負)。
## 傷 > 撃った直後 > 予兆(残り tick の進みでコマ) > 歩く(往復する種類) > 待機。繰り返しのコマは core の tick で数える(止めの間は止まる)。
func pick(e: Dictionary, tick: int, hurt_t: float) -> Array:
	var kind: String = e["kind"]
	if hurt_t >= 0.0 and hurt_t < 1.0 and _has(kind, "hurt"):
		return ["hurt", mini(int(hurt_t * _count(kind, "hurt")), _count(kind, "hurt") - 1)]
	# ボスは段が替わると timer が 0 に戻る。その段でまだ撃っていない間(cycle 0)は撃った絵にしない
	var shot := int(e["shots"]) > 0 and (not e.has("cycle") or int(e["cycle"]) > 0)
	if shot and int(e["timer"]) < B.ATTACK_ART_TICKS and _has(kind, "attack"):
		return ["attack", mini(int(e["timer"]) * _count(kind, "attack") / B.ATTACK_ART_TICKS, _count(kind, "attack") - 1)]
	if int(e["telegraph"]) > 0 and _has(kind, "windup"):
		var k := 1.0 - float(e["telegraph"]) / float(Kinds.telegraph_ticks(kind))
		return ["windup", clampi(int(k * _count(kind, "windup")), 0, _count(kind, "windup") - 1)]
	var anim := "walk" if B.PATROL.has(kind) and _has(kind, "walk") else "idle"
	var frames: SpriteFrames = sheets[kind]["frames"]
	var n := frames.get_frame_count(anim)
	@warning_ignore("integer_division")
	return [anim, int((tick + int(e["id"]) * 37) * frames.get_animation_speed(anim) / B.TICK_HZ) % n]


## 砲身のコマの名前(無ければ "")。予兆の間は口が光り、撃った直後は火。
func gun_anim(e: Dictionary, body_anim: String) -> String:
	var kind: String = e["kind"]
	if not _has(kind, "gun"):
		return ""
	match body_anim:
		"windup":
			return "gun_warn"
		"attack":
			return "gun_fire"
	return "gun"


## 生きている敵を描く。シートが無ければ偽(呼ぶ側が形だけの絵で描く)。c は画面の体の中心、target は自分の体の中心。
func draw(ci: CanvasItem, e: Dictionary, c: Vector2, target: Vector2, tick: int, hurt_t: float, alpha: float = 1.0) -> bool:
	var kind: String = e["kind"]
	if not sheets.has(kind):
		return false
	var pf := pick(e, tick, hurt_t)
	_blit(ci, kind, pf[0], pf[1], c, 0.0, Vector2(-1.0 if int(e["facing"]) < 0 else 1.0, 1.0), alpha)
	var g := gun_anim(e, pf[0])
	if g != "":
		var aim := target - c
		# 砲身は体の中心から自分へ向ける。左を向く時は上下を返す(砲身の上下の形をそろえる)
		_blit(ci, kind, g, 0, c, aim.angle(), Vector2(1.0, -1.0 if aim.x < 0.0 else 1.0), alpha)
	return true


## 倒れる動き(t は倒れてからの進み 0〜1)。進むほど薄くなる(生きている敵と見違えないように)。
func draw_down(ci: CanvasItem, kind: String, c: Vector2, facing: int, t: float) -> void:
	if not sheets.has(kind) or not _has(kind, "down") or t < 0.0 or t >= 1.0:
		return
	var n := _count(kind, "down")
	_blit(ci, kind, "down", mini(int(t * n), n - 1), c, 0.0, Vector2(-1.0 if facing < 0 else 1.0, 1.0), (1.0 - t) * B.DOWN_ART_ALPHA)


## 倒した瞬間の白い光で使う形(倒れる動きの 1 コマ目)。光の層(白く塗る材質)の上に描く。
func draw_silhouette(ci: CanvasItem, kind: String, c: Vector2, facing: int, alpha: float) -> bool:
	if not sheets.has(kind):
		return false
	var anim := "down" if _has(kind, "down") else "idle"
	_blit(ci, kind, anim, 0, c, 0.0, Vector2(-1.0 if facing < 0 else 1.0, 1.0), alpha)
	return true


func _blit(ci: CanvasItem, kind: String, anim: String, i: int, c: Vector2, angle: float, flip: Vector2, alpha: float) -> void:
	var s: Dictionary = sheets[kind]
	var tex := (s["frames"] as SpriteFrames).get_frame_texture(anim, i)
	var pivot: Vector2 = s["pivots"][anim][i]
	var k := float(s["scale"])
	ci.draw_set_transform(c, angle, flip * k)
	ci.draw_texture(tex, -pivot, Color(1, 1, 1, alpha))
	ci.draw_set_transform(Vector2.ZERO)
