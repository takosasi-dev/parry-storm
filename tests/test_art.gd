# 絵の通り道のテスト: シートの表が共通 §5.3 の形で読め、動きとコマの数・印・足元の点が合う。色の表が palette.py と同じ。
# Phase 5: 敵 7 種・ボス 4 体・背景のシートがそろう・敵の色が弾の色から離れて暗く彩度が低い(弾の読みやすさ)・予兆のコマに予兆の黄がある・
# 動きの選び方(傷 > 撃った直後 > 予兆の進み > 歩く > 待機)。
# 写し元: knock-chain の tests/test_art.gd(コミット 242bcba)。殴るを弾くに変えた。
extends "res://tests/suite.gd"

const Sprites := preload("res://ui/sprites.gd")
const Actor := preload("res://ui/actor.gd")
const Kit := preload("res://ui/kit.gd")
const EnemyArt := preload("res://ui/enemy_art.gd")
const B := preload("res://core/balance.gd")
const Kinds := preload("res://core/enemy_kinds.gd")


func test_player_sheet_loads() -> bool:
	var s := Sprites.load_sheet("player")
	ok(not s.is_empty(), "player のシートを読めない")
	if s.is_empty():
		return true
	var f: SpriteFrames = s["frames"]
	for anim: String in ["idle", "run", "parry", "jump", "roll", "whiff", "hurt"]:
		ok(f.has_animation(anim), "動き %s が無い" % anim)
		ok(f.get_frame_count(anim) >= 2, "動き %s のコマが少ない" % anim)
	eq(f.get_animation_loop("parry"), false, "弾くは繰り返さない")
	eq(f.get_frame_count("jump"), 3, "跳ぶは 上る・頂上・落ちる の 3 コマ(stage_view が速さで選ぶ)")
	eq(f.get_animation_loop("roll"), false, "転がるは繰り返さない")
	eq(f.get_animation_loop("run"), true, "走るは繰り返す")
	eq(float(s["scale"]), 0.5, "2 倍で描いて半分で出す(共通 §5.2)")
	return true


func test_sheet_counts_match_json() -> bool:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/player.json"))
	var s := Sprites.load_sheet("player")
	for anim: String in doc["animations"]:
		eq(s["frames"].get_frame_count(anim), doc["animations"][anim]["frames"].size(), "%s のコマの数" % anim)
	return true


func test_parry_has_mark() -> bool:
	var s := Sprites.load_sheet("player")
	var found := 0
	for m: Array in s["marks"]["parry"]:
		if "parry" in m:
			found += 1
	eq(found, 1, "弾くの印 parry はちょうど 1 コマ")
	return true


func test_actor_stands_on_pivot() -> bool:
	var s := Sprites.load_sheet("player")
	var right: AnimatedSprite2D = Actor.new()
	var left: AnimatedSprite2D = Actor.new()
	right.setup(s, "idle", 1)
	left.setup(s, "idle", -1)
	var p: Vector2 = s["pivots"]["idle"][0]
	var w: float = s["size"]["idle"][0].x
	eq(right.offset, -p, "右向きの足元")
	eq(left.offset, Vector2(-(w - p.x), -p.y), "左向きは足元の点も左右を返す")
	right.free()
	left.free()
	return true


func test_palette_matches_art_src() -> bool:
	var text := FileAccess.get_file_as_string("res://art_src/palette.py")
	ok(not text.is_empty(), "art_src/palette.py を読めない")
	var re := RegEx.create_from_string("\"(\\w+)\":\\s*\"(#[0-9A-Fa-f]{6})\"")
	var py := {}
	for m in re.search_all(text):
		py[m.get_string(1)] = m.get_string(2).to_upper()
	eq(py, Kit.PALETTE, "palette.py と ui/kit.gd の色")
	return true


# ---------- Phase 5: 敵・ボス・背景 ----------

const BODY := ["idle", "windup", "attack", "hurt", "down"]
const WALKERS := ["walker", "shielder", "orb_mage"]  # 往復する普通の敵(歩くの動きを持つ)
const GUNNERS := ["turret", "walker", "heavy_gun", "sniper", "boss_1", "boss_3"]  # 砲身のコマを持つ種類
const BULLETS := [Kit.C_WHITE_BULLET, Kit.C_RED_BULLET, Kit.C_HEAVY_BULLET, Kit.C_SPLIT_BULLET, Kit.C_ORB_BULLET, Kit.C_RING]
const NEAR := 0.2  # RGB(0〜1)の距離がこれより近い画素を「その色に近い」と数える
const STRIDE := 6  # 画素を間引く間隔


func test_enemy_and_boss_sheets_complete() -> bool:
	var art := EnemyArt.new()
	for kind: String in EnemyArt.KINDS:
		ok(art.has_art(kind), "%s のシートが無い" % kind)
		if not art.has_art(kind):
			continue
		var s: Dictionary = art.sheets[kind]
		var f: SpriteFrames = s["frames"]
		for anim: String in BODY:
			ok(f.has_animation(anim), "%s に %s が無い" % [kind, anim])
		ok(f.get_frame_count("windup") >= 3, "%s の予兆は進みを見せる 3 コマ以上" % kind)
		eq(f.has_animation("walk"), kind in WALKERS, "%s の歩く" % kind)
		for g: String in ["gun", "gun_warn", "gun_fire"]:
			eq(f.has_animation(g) and f.get_frame_count(g) == 1, kind in GUNNERS, "%s の %s(砲身の 1 コマ)" % [kind, g])
		eq(f.get_animation_loop("idle"), true, "%s の待機は繰り返す" % kind)
		eq(f.get_animation_loop("down"), false, "%s の倒れるは繰り返さない" % kind)
		eq(float(s["scale"]), 0.5, "%s は 2 倍で描いて半分で出す" % kind)
	return true


func test_bg_sheet_has_every_area() -> bool:
	var s := Sprites.load_sheet("bg")
	ok(not s.is_empty(), "背景のシートが無い")
	if s.is_empty():
		return true
	for a in range(1, B.AREAS + 1):
		var key := "a%d" % a
		ok((s["frames"] as SpriteFrames).has_animation(key), "区域 %d の背景が無い" % a)
		if (s["frames"] as SpriteFrames).has_animation(key):
			eq(s["size"][key][0], Vector2(B.SCREEN_W, B.SCREEN_H), "区域 %d の背景は 1 画面の大きさ" % a)
	eq(float(s["scale"]), 1.0, "背景は 1 倍で出す")
	return true


func _dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## シートの動き anims のコマから、不透明な画素を間引いて数える。{n, near_bullet, near_warn(割合), v, s(平均の明るさ・彩度)}
func _stats(thing: String, anims: Array) -> Dictionary:
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/%s.json" % thing))
	var tex := load("res://assets/sprites/%s.png" % thing) as Texture2D
	if typeof(doc) != TYPE_DICTIONARY or tex == null:
		return {}
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var n := 0
	var nb := 0
	var nw := 0
	var v := 0.0
	var sat := 0.0
	for anim: String in anims:
		if not doc["animations"].has(anim):
			continue
		for fr: Dictionary in doc["animations"][anim]["frames"]:
			for y in range(int(fr["y"]), int(fr["y"]) + int(fr["h"]), STRIDE):
				for x in range(int(fr["x"]), int(fr["x"]) + int(fr["w"]), STRIDE):
					var c := img.get_pixel(x, y)
					if c.a < 0.8:
						continue
					n += 1
					v += c.v
					sat += c.s
					for b: Color in BULLETS:
						if _dist(c, b) < NEAR:
							nb += 1
							break
					if _dist(c, Kit.C_WARN) < NEAR:
						nw += 1
	var k := float(maxi(n, 1))
	return {"n": n, "near_bullet": nb / k, "near_warn": nw / k, "v": v / k, "s": sat / k}


func test_enemy_colors_stay_off_bullet_colors() -> bool:
	# 弾の読みやすさが一番: 敵とボスの普段の絵(予兆と撃った直後を除く)は、弾 5 種と返した弾の色に近い画素がほとんど無く、
	# 弾より暗く彩度が低い。予兆のコマには予兆の黄がある(形と色で予兆が分かる)。背景は敵よりさらに暗い
	var bg := _stats("bg", ["a1", "a2", "a3", "a4"])
	for kind: String in EnemyArt.KINDS:
		var name := EnemyArt.sheet_name(kind)
		var st := _stats(name, ["idle", "walk", "hurt", "down", "gun"])
		ok(not st.is_empty() and st["n"] > 100, "%s の画素を数えられない" % name)
		if st.is_empty():
			continue
		ok(st["near_bullet"] < 0.01, "%s: 弾の色に近い画素 %.2f%%" % [name, st["near_bullet"] * 100.0])
		ok(st["near_warn"] < 0.005, "%s: 普段の絵に予兆の黄 %.2f%%" % [name, st["near_warn"] * 100.0])
		ok(st["v"] < 0.5 and st["s"] < 0.3, "%s: 平均の明るさ %.2f・彩度 %.2f(弾より暗く淡く)" % [name, st["v"], st["s"]])
		var wu := _stats(name, ["windup"])
		ok(wu.get("near_warn", 0.0) > 0.003, "%s: 予兆のコマの予兆の黄 %.2f%%" % [name, wu.get("near_warn", 0.0) * 100.0])
		# 予兆と撃った直後のコマでも、光る所が弾の色に見えない(0.5.0 は予兆の黄の影の段が大玉の橙に近く、光る所の 2〜17% が弾の色だった。
		# 0.5.1 で残るのは黄と灰の縁が混ざった 1 画素の縁だけで、砲台の 0.29% が一番多い)
		var lit := _stats(name, ["windup", "attack", "gun_warn", "gun_fire"])
		ok(lit.get("near_bullet", 1.0) < 0.005, "%s: 予兆と撃った直後のコマに弾の色に近い画素 %.2f%%" % [name, lit.get("near_bullet", 1.0) * 100.0])
		if not bg.is_empty():
			ok(bg["v"] < st["v"], "%s より背景が暗い(背景 %.2f・敵 %.2f)" % [name, bg["v"], st["v"]])
	ok(not bg.is_empty() and bg["near_bullet"] < 0.001 and bg["v"] < 0.3, "背景は暗く、弾の色が無い %s" % [bg])
	return true


## 2 型(D)・1 型(P)の見え方(Machado ほか 2009、強さ 1.0。線形の RGB に掛ける)
const DEUTAN := [Vector3(0.367322, 0.860646, -0.227968), Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.011820, 0.042940, 0.968881)]
const PROTAN := [Vector3(0.152286, 1.052583, -0.204868), Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)]


static func _cvd(c: Color, m: Array) -> Color:
	var l := c.srgb_to_linear()
	var v := Vector3(l.r, l.g, l.b)
	var o := Color(clampf(m[0].dot(v), 0.0, 1.0), clampf(m[1].dot(v), 0.0, 1.0), clampf(m[2].dot(v), 0.0, 1.0))
	return o.linear_to_srgb()


static func _lum(c: Color) -> float:
	return c.srgb_to_linear().get_luminance()


## 絵の影の段(tools/art/render.py の toon: 線形の色に 1.0・0.8・0.58 を掛ける)
static func _shade(c: Color, k: float) -> Color:
	var l := c.srgb_to_linear()
	return Color(l.r * k, l.g * k, l.b * k).linear_to_srgb()


func test_warn_color_apart_from_bullets() -> bool:
	# 予兆の黄は弾 6 色のどれとも紛らわしくない: RGB・明るさ(相対輝度)・1 型・2 型の見え方・絵の影の段のどれでも離れている。
	# 0.5.0 の F5C542 は大玉の橙と RGB 0.17・2 型 0.16・影の段 0.17、分かれる弾と明るさ 0.04 しか離れていなかった
	eq(Kit.C_WARN, Kit.color("warn"), "C_WARN と PALETTE の warn は同じ色")
	var w := Kit.C_WARN
	for b: Color in BULLETS:
		var tag := "#%s" % b.to_html(false)
		ok(_dist(w, b) >= 0.4, "%s と RGB %.3f" % [tag, _dist(w, b)])
		ok(absf(_lum(w) - _lum(b)) >= 0.15, "%s と明るさ %.3f" % [tag, absf(_lum(w) - _lum(b))])
		ok(_dist(_cvd(w, PROTAN), _cvd(b, PROTAN)) >= 0.4, "%s と 1 型 %.3f" % [tag, _dist(_cvd(w, PROTAN), _cvd(b, PROTAN))])
		ok(_dist(_cvd(w, DEUTAN), _cvd(b, DEUTAN)) >= 0.3, "%s と 2 型 %.3f" % [tag, _dist(_cvd(w, DEUTAN), _cvd(b, DEUTAN))])
		for k: float in [1.0, 0.8, 0.58]:
			ok(_dist(_shade(w, k), b) >= 0.35, "%s と影の段 x%.2f %.3f" % [tag, k, _dist(_shade(w, k), b)])
	return true


func test_enemy_anim_pick_order() -> bool:
	var art := EnemyArt.new()
	if not art.has_art("turret") or not art.has_art("walker"):
		ok(false, "シートが無い")
		return true
	var e := {"id": 3, "kind": "turret", "telegraph": 0, "timer": 50, "shots": 1, "facing": -1}
	eq(art.pick(e, 0, -1.0)[0], "idle", "撃つまで間があれば待機")
	var total := Kinds.telegraph_ticks("turret")
	var last := -1
	for left in [total, total * 3 / 4, total / 2, total / 4, 1]:
		e["telegraph"] = left
		var pf := art.pick(e, 0, -1.0)
		eq(pf[0], "windup", "残り %d tick は予兆" % left)
		ok(pf[1] >= last, "予兆のコマは撃つ時刻に近いほど進む")
		last = pf[1]
	eq(last, (art.sheets["turret"]["frames"] as SpriteFrames).get_frame_count("windup") - 1, "撃つ直前は最後のコマ")
	e["telegraph"] = 0
	e["timer"] = 0
	eq(art.pick(e, 0, -1.0)[0], "attack", "撃った直後")
	eq(art.gun_anim(e, "attack"), "gun_fire", "撃った直後は砲口の火")
	e["timer"] = B.ATTACK_ART_TICKS
	eq(art.pick(e, 0, -1.0)[0], "idle", "撃った絵は ATTACK_ART_TICKS まで")
	e["shots"] = 0
	e["timer"] = 0
	eq(art.pick(e, 0, -1.0)[0], "idle", "まだ撃っていない面の始めは撃った絵にしない")
	e["telegraph"] = 5
	eq(art.pick(e, 0, 0.5)[0], "hurt", "傷は予兆より先")
	eq(art.pick(e, 0, 1.0)[0], "windup", "傷の絵は HURT_ART_MS まで")
	var w := {"id": 4, "kind": "walker", "telegraph": 0, "timer": 50, "shots": 1, "facing": 1}
	eq(art.pick(w, 0, -1.0)[0], "walk", "往復する敵は歩く")
	var seen := {}
	for t in range(0, 240, 5):
		seen[art.pick(w, t, -1.0)[1]] = true
	eq(seen.size(), (art.sheets["walker"]["frames"] as SpriteFrames).get_frame_count("walk"), "歩くは tick で全部のコマを回る")
	eq(art.gun_anim({"kind": "splitter"}, "idle"), "", "砲身の無い種類")
	var boss := {"id": 5, "kind": "boss_1", "telegraph": 0, "timer": 0, "shots": 7, "cycle": 0, "facing": -1}
	eq(art.pick(boss, 0, -1.0)[0], "idle", "ボスの段が替わった直後(timer 0・cycle 0)は撃った絵にしない")
	boss["cycle"] = 1
	eq(art.pick(boss, 0, -1.0)[0], "attack", "段の中で撃った直後は撃った絵")
	return true
