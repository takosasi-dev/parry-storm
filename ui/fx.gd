# 手応えの演出(仮、共通 §4): world の events を受けて、画面の揺れ・倒した敵を白く塗る光・弾いた所の輪・まとめの数・打ち合いの段・やり直しの表示を持つ。
# 時間は画面の時計(ms)。ヒットストップ(止め)は core が持つ。揺れは shake_scale(0・0.5・1)、光は flash_on で切れる。
# 判定はしない(INV-2)。描くのは stage_view。
extends RefCounted

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")

var shake_scale := 1.0
var flash_on := true
var sparks: Array = []  # {pos, at, perfect}
var flashes: Array = []  # {pos, kind, facing, at}
var popups: Array = []  # {pos, text, at, bullet}
var _shake_at := -100000
var _shake_amp := 0.0


func on_event(e: Dictionary, now: int) -> void:
	match e["type"]:
		"parry":
			_shake(B.SHAKE_PERFECT if e["perfect"] else B.SHAKE_PARRY, now)
			sparks.append({"pos": e["pos"], "at": now, "perfect": e["perfect"]})
		"return_hit":
			if e["killed"]:
				_shake(B.SHAKE_KILL, now)
				flashes.append({"pos": e["pos"], "kind": e["kind"], "facing": e.get("facing", -1), "at": now})
		"multi_kill":  # 同じ弾の表示は新しい数で置き換える(大きく出すのは 1 か所)
			popups = popups.filter(func(p: Dictionary) -> bool: return p["bullet"] != e["bullet"])
			popups.append({"pos": e["pos"], "text": S.multi(e["count"]), "at": now, "bullet": e["bullet"]})
		"hurt":
			_shake(B.SHAKE_HURT, now)
		"shield":  # 盾で返された所に小さな輪
			sparks.append({"pos": e["pos"], "at": now, "perfect": false})
		"rally":  # 打ち合いの段(同じ弾の表示は新しい段で置き換える)
			popups = popups.filter(func(p: Dictionary) -> bool: return p["bullet"] != e["bullet"])
			popups.append({"pos": e["pos"], "text": S.rally(e["level"]), "at": now, "bullet": e["bullet"]})
		"respawn":  # どこからやり直すか(pos は stage_view が自分の位置を入れる)
			popups.append({"pos": e["pos"], "text": S.respawn(e["index"]), "at": now, "bullet": -1})


func _shake(amp: float, now: int) -> void:
	var left := _shake_amp * (1.0 - clampf(float(now - _shake_at) / B.SHAKE_MS, 0.0, 1.0))
	_shake_amp = maxf(left, amp)
	_shake_at = now


## 画面のずれ。shake_scale が 0 なら必ず 0(カメラが動かない)。
func shake_offset(now: int) -> Vector2:
	var t := float(now - _shake_at) / B.SHAKE_MS
	if shake_scale <= 0.0 or t < 0.0 or t >= 1.0:
		return Vector2.ZERO
	var a := _shake_amp * shake_scale * (1.0 - t) * (1.0 - t)
	return Vector2(sin(now * 0.37), cos(now * 0.53)) * a


## 白く塗る濃さ(0〜1)。flash_on が偽なら必ず 0(重ねない)。
func flash_alpha(f: Dictionary, now: int) -> float:
	var t := float(now - int(f["at"])) / B.FLASH_MS
	if not flash_on or t < 0.0 or t >= 1.0:
		return 0.0
	return 1.0 - t


func update(now: int) -> void:
	sparks = sparks.filter(func(s: Dictionary) -> bool: return now - int(s["at"]) < B.SPARK_MS)
	flashes = flashes.filter(func(f: Dictionary) -> bool: return now - int(f["at"]) < B.FLASH_MS)
	popups = popups.filter(func(p: Dictionary) -> bool: return now - int(p["at"]) < B.POPUP_MS)
