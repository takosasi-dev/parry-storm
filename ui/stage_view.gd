# 面の画面: world を経った時間ぶん step し(1 フレームの上限は MAX_STEPS_PER_FRAME)、snapshot を描くだけ。当たりは決めない(INV-2)。
# 押した瞬間は _input で掴み、そのフレームの最初の tick に渡す(短い押しを落とさない)。events から演出(fx)と音(sfx)を出す。
# 弾は自分の絵の上に形で描く(§10・Q-4・Q-6)。敵とボスは Blender のシートの絵(ui/enemy_art.gd。シートが無ければ形だけ)、奥に区域の背景(視差)。
# 被弾の止め(D-8)の暗さと囲みは fx の設定に関わらず描く(INV-6)。
# 一時停止の動作で pause_requested、面が済んで STAGE_END_SECONDS 後に finished を出す(画面の切り替えは main)。bot を差すと bot が遊ぶ(--smoke)。
extends Node2D

signal finished(info: Dictionary)  # {grade, hurts, multi, ticks}
signal pause_requested

const B := preload("res://core/balance.gd")
const S := preload("res://core/strings.gd")
const World := preload("res://core/world.gd")
const Kinds := preload("res://core/enemy_kinds.gd")
const Actor := preload("res://ui/actor.gd")
const Kit := preload("res://ui/kit.gd")
const Fx := preload("res://ui/fx.gd")
const Sfx := preload("res://audio/sfx.gd")
const EnemyArt := preload("res://ui/enemy_art.gd")
const Sprites := preload("res://ui/sprites.gd")
const FLASH_SHADER := preload("res://ui/flash.gdshader")  # 白く塗る材質(倒した敵の白い光)

var stage: Dictionary = {}
var sheet: Dictionary = {}
var offset := 0
var world: World
var fx := Fx.new()
var art := EnemyArt.new()
var bg_sheet: Dictionary = {}  # 区域ごとの奥の背景(art_src/bg.py)。無ければ地の色だけ
var hurt_at := {}  # 敵の id → 傷を受けた時刻(ms)。傷の動きを選ぶ
var downs: Array = []  # 倒れる動き {kind, pos, facing, at}(世界の座標)
var sfx: Node
var bot: RefCounted = null  # tests/bot.gd。差すと入力の代わりに bot が決め、1 フレームに SMOKE_STEPS_PER_FRAME 回す
var steps_done := 0  # 回した step の数(テストと --smoke が読む)
var clear_info := {}  # 面が済んだ時の {grade, hurts, multi, ticks}
var _end_left := 0.0
var _held_block := {}
var frame_shake := Vector2.ZERO  # このフレームの揺れ(テストが読む)
var draw_count := 0  # _draw と _draw_top が呼ばれた回数(tools/draw_check.gd が読む)
var draw_top_count := 0
var mark_drawn := 0  # 被弾の止めの囲みを描いた回数(tools/draw_check.gd が読む)
var _acc := 0.0
var _edge := {"jump": false, "parry": false, "roll": false}
var _actor: AnimatedSprite2D
var _top: Node2D
var _flash: Node2D  # 倒した敵を白く塗る層(白く塗る材質。光を切ると何も描かない)
var _end: Label
var _last_anim := ""


func _ready() -> void:
	sfx = Sfx.new()
	add_child(sfx)
	if ResourceLoader.exists(Sprites.DIR.path_join("bg.png")):
		bg_sheet = Sprites.load_sheet("bg")
	_flash = Node2D.new()  # 敵の上・自分の絵の下
	var mat := ShaderMaterial.new()
	mat.shader = FLASH_SHADER
	_flash.material = mat
	add_child(_flash)
	_flash.draw.connect(_draw_flash)
	if not sheet.is_empty():
		_actor = Actor.new()
		add_child(_actor)
		_actor.setup(sheet, "idle", 1)
	_top = Node2D.new()  # 自分の絵の上に描く物(弾・輪・まとめの数・被弾の止め)
	add_child(_top)
	_top.draw.connect(_draw_top)
	var keys := {}
	for a: String in S.ACTION_NAMES:
		keys[a] = Kit.key_name(a)
	Kit.label(self, S.hint(keys), Vector2(0, 690), 15, Kit.C_DIM)
	if offset != 0:
		Kit.label(self, S.offset_note(offset), Vector2(20, 40), 18, Kit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 400.0)
	_end = Kit.label(self, "", Vector2(0, 300), 30)
	restart()


func restart() -> void:
	world = World.new(stage, 1, offset)
	_end.visible = false
	_acc = 0.0
	clear_info = {}
	hurt_at = {}
	downs = []


func _input(event: InputEvent) -> void:
	for k: String in _edge:
		if event.is_action_pressed(k) and not event.is_echo():
			_edge[k] = true
	if event.is_action_pressed("pause") and not event.is_echo() and clear_info.is_empty():
		get_viewport().set_input_as_handled()  # 同じ押しで一時停止の画面が閉じないように
		pause_requested.emit()


## 今押している状態(§9.1)。first なら、このフレームに押して離した物も押していることにする。
func held_input(first: bool) -> Dictionary:
	var inp := {
		"move_x": int(Input.is_action_pressed("move_right")) - int(Input.is_action_pressed("move_left")),
		"move_y": int(Input.is_action_pressed("aim_down")) - int(Input.is_action_pressed("aim_up")),
	}
	for k: String in _edge:
		var down := Input.is_action_pressed(k)
		if _held_block.has(k):  # 一時停止から戻った時に押されたままのボタンは、一度離すまで渡さない
			if down:
				down = false
			else:
				_held_block.erase(k)
		inp[k] = down or (first and _edge[k])
	return inp


## 一時停止から戻る時に main が呼ぶ。今押されている跳ぶ・弾く・転がるを、離すまで押していないことにする
## (パッドの B は「もどる」と「転がる」の両方なので、B で続けると転がってしまうため)。
func block_held() -> void:
	_held_block = {}
	for k: String in _edge:
		_edge[k] = false
		if Input.is_action_pressed(k):
			_held_block[k] = true


func _process(delta: float) -> void:
	_acc += delta * B.TICK_HZ
	var n := int(_acc)
	_acc -= n
	n = mini(n, B.MAX_STEPS_PER_FRAME)
	if bot != null:
		n = B.SMOKE_STEPS_PER_FRAME
	var now := Time.get_ticks_msec()
	for i in n:
		if world.all_cleared():
			break
		world.step(bot.decide(world) if bot != null else held_input(i == 0))
		steps_done += 1
		for e: Dictionary in world.events():
			if e["type"] == "respawn":
				e["pos"] = world.player.center()
				hurt_at = {}
			elif e["type"] == "return_hit":
				_on_hit(e, now)
			fx.on_event(e, now)
			_sound(e)
			if e["type"] == "stage_clear":
				_end.text = S.stage_clear(e["grade"])
				clear_info = {"grade": e["grade"], "hurts": e["hurts"], "multi": e["multi"], "ticks": e["ticks"]}
				_end_left = B.STAGE_END_SECONDS
	if n > 0:
		for k: String in _edge:
			_edge[k] = false
	if not clear_info.is_empty() and _end_left > 0.0:
		_end_left -= delta
		if _end_left <= 0.0:
			finished.emit(clear_info)
	fx.update(now)
	frame_shake = fx.shake_offset(now)
	_end.visible = world.all_cleared()
	_place_actor(now)
	downs = downs.filter(func(d: Dictionary) -> bool: return now - int(d["at"]) < B.DOWN_ART_MS)
	queue_redraw()
	_flash.queue_redraw()
	_top.queue_redraw()


## 返した弾が当たった: 倒れたら倒れる動きを、倒れなければ傷の動きを覚える。白い光(fx)の向きも入れる。
func _on_hit(e: Dictionary, now: int) -> void:
	var facing := -1
	for en: Dictionary in world.enemies:
		if en["id"] == e["enemy"]:
			facing = int(en["facing"])
	e["facing"] = facing
	if e["killed"]:
		downs.append({"kind": e["kind"], "pos": e["pos"], "facing": facing, "at": now})
		hurt_at.erase(e["enemy"])
	else:
		hurt_at[e["enemy"]] = now


## events の音(Phase 5 で音の無かった出来事に足した: 倒れない当たり・盾・打ち合い・ボスの段・やり直し・面が済んだ)。
## よく続けて鳴る音(弾く・倒した・当たった)は鳴らすたびに音程を少し揺らす。見切り・まとめ・打ち合いの段は音程で情報を出すので揺らさない。
func _sound(e: Dictionary) -> void:
	match e["type"]:
		"parry":
			if e["perfect"]:
				sfx.play("perfect")
			else:
				sfx.play("parry", 0, true)
		"whiff":
			sfx.play("whiff")
		"roll":
			sfx.play("roll")
		"hurt":
			sfx.play("hurt")
		"return_hit":
			sfx.play("kill" if e["killed"] else "hit", 0, true)
		"multi_kill":
			sfx.play("multi", 2 * (int(e["count"]) - 2))  # 数が増えるほど音程を上げる
		"shield":
			sfx.play("shield")
		"rally":
			sfx.play("rally", 2 * (int(e["level"]) - 2))  # 段が上がるほど音程を上げる(FR-10)
		"boss_phase":
			sfx.play("boss_phase")
		"respawn":
			sfx.play("respawn")
		"section_clear":
			sfx.play("clear")
		"stage_clear":
			sfx.play("stage_clear")


## 世界の座標 → 画面の座標。
func to_screen(p: Vector2) -> Vector2:
	return p - Vector2(world.camera_x, 0.0) + frame_shake


func _place_actor(now: int) -> void:
	if _actor == null:
		return
	var p := world.player
	_actor.position = to_screen(p.pos)
	_actor.flip_h = p.facing < 0
	var core_anim := p.anim()
	var want := "idle"
	match core_anim:
		"roll":
			want = "roll"
		"jump", "fall":
			want = "jump"
		"run":
			want = "run"
		"whiff":
			want = "whiff"
	if not _actor.sprite_frames.has_animation(want):
		want = "idle"
	var started := core_anim == "parry" and _last_anim != "parry"
	_last_anim = core_anim
	if world.freeze_left > 0:  # 被弾の止めの間は、のけぞった 1 コマで絵も止める
		if _actor.sprite_frames.has_animation("hurt") and not world.hurt_mark.is_empty() and _actor.animation != "hurt":
			_actor.animation = "hurt"
			_actor.frame = mini(1, _actor.sprite_frames.get_frame_count("hurt") - 1)
		_actor.pause()
	elif want == "whiff" and _actor.animation == "whiff":
		pass  # 空振りの動きは 1 回だけ(硬直の間に繰り返さない)
	elif started:
		_play("parry")
	elif _actor.animation == "parry" and _actor.is_playing() and want in ["idle", "run"]:
		pass  # 構え(100 ms)より絵の動きが長いので、走る・待機の間は最後まで見せる
	elif want == "jump":  # 上る・頂上・落ちるの 3 コマを速さで選ぶ
		_actor.animation = "jump"
		_actor.pause()
		_actor.frame = 0 if p.vel.y < -200.0 else (1 if p.vel.y < 200.0 else 2)
	elif _actor.animation != want or not _actor.is_playing():
		_play(want)
	@warning_ignore("integer_division")
	var blink := p.invuln > 0 and world.freeze_left == 0 and (now / B.BLINK_MS) % 2 == 0
	_actor.modulate = Color(1, 1, 1, B.BLINK_ALPHA if blink else 1.0)
	if p.whiff_left > 0:
		_actor.modulate = Color(0.6, 0.6, 0.65, _actor.modulate.a)


func _play(anim: String) -> void:
	_actor.speed_scale = 1.0
	if anim == "roll":  # 転がりの動き全体を ROLL_TICKS に合わせる
		var frames := _actor.sprite_frames.get_frame_count("roll")
		_actor.speed_scale = frames / _actor.sprite_frames.get_animation_speed("roll") / (float(B.ROLL_TICKS) / B.TICK_HZ)
	_actor.stop()
	_actor.play(anim)


## 先へ進む壁の帯(画面の座標)。壁の手前側に描く(カメラは壁の x までしか映さないので、奥側だと画面に入らない)。無ければ空。
func gate_screen_rect() -> Rect2:
	var g: Variant = world.gate_x()
	if g == null:
		return Rect2()
	return Rect2(to_screen(Vector2(float(g) - B.GATE_W, 0.0)), Vector2(B.GATE_W, B.SCREEN_H))


## 被弾の止めで囲む輪 {center, radius}(画面の座標)。止めの間だけ。fx の揺れ・光の設定を見ない(INV-6)。
func hurt_ring() -> Dictionary:
	if world.freeze_left <= 0 or world.hurt_mark.is_empty():
		return {}
	return {"center": world.hurt_mark["pos"] - Vector2(world.camera_x, 0.0), "radius": float(world.hurt_mark["radius"]) + B.HURT_MARK_PAD}


## 区域の名前(背景のシートの動きの名前 a1〜a4)。
func area_key() -> String:
	return "a" + str(stage.get("id", "1-1")).split("-")[0]


## 奥の背景: 区域の 1 枚を、カメラの BG_PARALLAX 倍の速さで横に流して並べる(揺らさない)。シートが無ければ地の色だけ。
func _draw_bg() -> void:
	draw_rect(Rect2(0, 0, B.SCREEN_W, B.SCREEN_H), Kit.C_BG)
	if bg_sheet.is_empty() or not (bg_sheet["frames"] as SpriteFrames).has_animation(area_key()):
		return
	var tex := (bg_sheet["frames"] as SpriteFrames).get_frame_texture(area_key(), 0)
	var w := tex.get_width() * float(bg_sheet["scale"])
	var x := -fposmod(world.camera_x * B.BG_PARALLAX, w)
	while x < B.SCREEN_W:
		draw_texture_rect(tex, Rect2(x, 0.0, w, B.SCREEN_H), false)
		x += w


func _draw() -> void:
	draw_count += 1
	_draw_bg()
	var cam := Vector2(-world.camera_x, 0.0) + frame_shake
	var top_col: Color = Kit.C_SOLID_TOP.get(area_key(), Kit.C_SOLID)
	for r: Rect2 in world._solids:
		draw_rect(Rect2(r.position + cam, r.size), Kit.C_SOLID)
		draw_rect(Rect2(r.position + cam, Vector2(r.size.x, B.SOLID_LIP)), top_col)  # 上の縁(足場の上が読める)
	if world.gate_x() != null:
		draw_rect(gate_screen_rect(), Kit.C_GATE)
	var target := world.player.center() + cam
	var now := Time.get_ticks_msec()
	for d: Dictionary in downs:  # 倒れる動き(生きている敵より下・薄く)
		art.draw_down(self, d["kind"], d["pos"] + cam, int(d["facing"]), float(now - int(d["at"])) / B.DOWN_ART_MS)
	for e: Dictionary in world.enemies:
		if e["hp"] > 0:
			# 予兆の輪と照準の線は絵の後に重ねる(絵が当たりの円より大きい種類でも隠れない)
			if e.has("phase"):
				_draw_boss(e, e["pos"] + cam, target, now)
				_draw_telegraph(e, e["pos"] + cam, target)
				continue
			if not art.draw(self, e, e["pos"] + cam, target, world.tick, _hurt_t(e, now)):
				_draw_enemy(self, e["kind"], e["pos"] + cam, float(e["radius"]), int(e["facing"]), target, Kit.C_ENEMY)
			_draw_telegraph(e, e["pos"] + cam, target)
			if B.ENEMY_HP[e["kind"]] > 1:  # 体力 2 の敵は残りを灰色の四角で(0.5.1 までの白い丸は白い弾に似ていた、窓で見た)
				for i in int(e["hp"]):
					var c: Vector2 = e["pos"] + cam + Vector2(-8.0 + 16.0 * i, -float(e["radius"]) - 14.0)
					draw_rect(Rect2(c - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Kit.C_DIM)
	# 体力と区画
	for i in B.PLAYER_HP:
		var c := Vector2(28.0 + 26.0 * i, 24.0)
		if i < world.player.hp:
			draw_circle(c, 9.0, Kit.C_HP)
		draw_arc(c, 9.0, 0.0, TAU, 20, Kit.C_TEXT, 2.0)
	var sec_text := S.section(mini(world.cleared, world.sections.size() - 1), world.sections.size())
	draw_string(Kit.font(), Vector2(B.SCREEN_W - 220.0, 32.0), sec_text, HORIZONTAL_ALIGNMENT_RIGHT, 200.0, 18, Kit.C_DIM)


## 傷を受けてからの進み(0〜1)。受けていなければ −1。
func _hurt_t(e: Dictionary, now: int) -> float:
	if not hurt_at.has(e["id"]):
		return -1.0
	return float(now - int(hurt_at[e["id"]])) / B.HURT_ART_MS


## 倒した敵を白く塗る 1 コマ(_flash の層は白く塗る材質。光を切ると fx.flash_alpha が 0 で何も描かない)。
func _draw_flash() -> void:
	var cam := Vector2(-world.camera_x, 0.0) + frame_shake
	var now := Time.get_ticks_msec()
	for f: Dictionary in fx.flashes:
		var a := fx.flash_alpha(f, now)
		if a > 0.0 and not art.draw_silhouette(_flash, f["kind"], f["pos"] + cam, int(f.get("facing", -1)), a):
			_draw_enemy(_flash, f["kind"], f["pos"] + cam, B.ENEMY_RADIUS[f["kind"]], -1, f["pos"] + cam, Color(Kit.C_FLASH, a))


## ボス(Q-5 の案)。シートの絵(art_src/boss_*.py)があれば絵、無ければ形。形はどれも円い胴と自分を追う目。嵐の番人は 4 つの砲口、霧の渡り鳥は羽ばたく翼、
## 砂の城塞は床まで届く砦と 2 本の砲身、嵐の目は回る 3 本の腕。打ち合いで返す段の間は外に盾の輪を回し、
## 輪の外の点の数で「何段の弾から通るか」を見せる。上に名前と体力の帯(この 2 つは絵があっても形で重ねる)。
func _draw_boss(e: Dictionary, c: Vector2, target: Vector2, now: int) -> void:
	var r := float(e["radius"])
	var t := float(world.tick)
	if not art.draw(self, e, c, target, world.tick, _hurt_t(e, now)):
		_draw_boss_shape(e, c, target)
	var need := int(Kinds.phase_of(e)["rally_below"])
	if need > 1:
		var spin := t * 0.02
		for k in 3:
			draw_arc(c, r + 14.0, spin + TAU * k / 3.0, spin + TAU * k / 3.0 + TAU / 5.0, 16, Kit.C_SHIELD, 6.0)
		for i in need:
			draw_circle(c + Vector2(-8.0 * (need - 1) + 16.0 * i, r + 30.0), 5.0, Kit.C_WARN)
	var bar := Rect2(B.SCREEN_W / 2.0 - 300.0, 52.0, 600.0, 12.0)
	draw_string(Kit.font(), Vector2(bar.position.x, bar.position.y - 8.0), S.BOSS_NAMES[e["kind"]], HORIZONTAL_ALIGNMENT_LEFT, 300.0, 18, Kit.C_TEXT)
	if need > 1:
		draw_string(Kit.font(), Vector2(bar.position.x + 300.0, bar.position.y - 8.0), S.boss_rally(need), HORIZONTAL_ALIGNMENT_RIGHT, 300.0, 16, Kit.C_WARN)
	draw_rect(bar, Kit.C_PANEL)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(e["hp"]) / float(B.ENEMY_HP[e["kind"]]), bar.size.y)), Kit.C_HP)
	draw_rect(bar, Kit.C_TEXT, false, 2.0)


## ボスの形だけの絵(シートが無い時)。
func _draw_boss_shape(e: Dictionary, c: Vector2, target: Vector2) -> void:
	var r := float(e["radius"])
	var aim := (target - c).normalized()
	var t := float(world.tick)
	match e["kind"]:
		"boss_2":
			for s: float in [-1.0, 1.0]:
				var flap := sin(t * 0.08) * r * 0.4
				draw_colored_polygon(PackedVector2Array([c + Vector2(s * r * 0.4, -r * 0.3), c + Vector2(s * r * 2.3, -r * 0.7 + flap),
					c + Vector2(s * r * 0.6, r * 0.5)]), Kit.C_ENEMY_DARK)
			draw_line(c, c + aim * r * 1.3, Kit.C_ENEMY_DARK, r * 0.3)
		"boss_3":
			draw_rect(Rect2(c.x - r * 1.25, c.y - r * 0.4, r * 2.5, r * 1.4 + 60.0), Kit.C_ENEMY_DARK)
			for k: float in [-0.22, 0.22]:
				draw_line(c, c + aim.rotated(k) * r * 1.6, Kit.C_ENEMY_DARK, r * 0.34)
		"boss_4":
			for i in 3:
				var a := t * 0.03 + TAU * i / 3.0
				draw_arc(c, r * 1.45, a, a + 1.7, 20, Kit.C_ENEMY_DARK, r * 0.28)
		_:
			for i in 4:
				var d := aim.rotated(TAU * i / 4.0 + PI / 4.0)
				draw_line(c, c + d * r * 1.35, Kit.C_ENEMY_DARK, r * 0.32)
	draw_circle(c, r, Kit.C_ENEMY)
	draw_arc(c, r, 0.0, TAU, 48, Kit.C_ENEMY_DARK, 4.0)
	draw_circle(c, r * 0.42, Kit.C_ENEMY_DARK)
	draw_circle(c + aim * r * 0.16, r * 0.2, Kit.C_WARN)  # 目は自分を追う


## 撃つ前の予兆(§9.6・§9.10)。sniper は自分へ伸びる照準の線、他は敵を囲んで縮む輪。どちらも撃つ時刻が近いほど濃い。
func _draw_telegraph(e: Dictionary, c: Vector2, target: Vector2) -> void:
	var t := int(e["telegraph"])
	if t <= 0:
		return
	var total := float(Kinds.telegraph_ticks(e["kind"]))
	var k := 1.0 - t / total  # 0 → 1(撃つ直前)
	if e["kind"] == "sniper":
		var dir := (target - c).normalized()
		draw_line(c, c + dir * B.SCREEN_W * 1.5, Color(Kit.C_WARN, 0.25 + 0.6 * k), 1.0 + 2.0 * k)
	else:
		draw_arc(c, float(e["radius"]) + 6.0 + 20.0 * (1.0 - k), 0.0, TAU, 32, Color(Kit.C_WARN, 0.2 + 0.6 * k), 2.0)


## 敵の形(シートが無い時と、白い光の層のシートが無い種類)。c は体の中心、床は c.y + 54 あたり。
func _draw_enemy(ci: CanvasItem, kind: String, c: Vector2, r: float, facing: int, target: Vector2, col: Color) -> void:
	var dark := Color(Kit.C_ENEMY_DARK, col.a)
	var aim := (target - c).normalized()
	match kind:
		"walker", "shielder":  # 脚 2 本で歩く
			ci.draw_line(c + Vector2(-r * 0.4, r * 0.5), c + Vector2(-r * 0.6, 54.0), dark, 5.0)
			ci.draw_line(c + Vector2(r * 0.4, r * 0.5), c + Vector2(r * 0.6, 54.0), dark, 5.0)
			ci.draw_line(c, c + aim * r * 1.3, col, r * 0.4)
			ci.draw_circle(c, r, col)
			ci.draw_circle(c + Vector2(facing * r * 0.45, -r * 0.2), r * 0.18, dark)  # 目で向きを見せる
			if kind == "shielder":  # 盾は向いている側
				ci.draw_line(c + Vector2(facing * r * 1.15, -r * 1.3), c + Vector2(facing * r * 1.15, r * 1.3), Color(Kit.C_SHIELD, col.a), 9.0)
		"heavy_gun":  # 低く広い台と太い砲身
			ci.draw_rect(Rect2(c.x - r, c.y, r * 2.0, 60.0), dark)
			ci.draw_line(c, c + aim * r * 1.7, col, r * 0.8)
			ci.draw_circle(c, r, col)
			ci.draw_arc(c, r * 0.6, 0.0, TAU, 24, dark, 3.0)
		"splitter":  # 宙に浮く菱形と 3 つの粒
			var pts := PackedVector2Array([c + Vector2(0, -r * 1.3), c + Vector2(r, 0), c + Vector2(0, r * 1.3), c + Vector2(-r, 0)])
			ci.draw_colored_polygon(pts, col)
			for i in 3:
				ci.draw_circle(c + Vector2.UP.rotated(TAU * i / 3.0) * r * 0.45, r * 0.2, dark)
		"orb_mage":  # 衣(三角)と頭と、手元の玉
			var robe := PackedVector2Array([c + Vector2(0, -r * 0.6), c + Vector2(r * 1.1, 60.0), c + Vector2(-r * 1.1, 60.0)])
			ci.draw_colored_polygon(robe, dark)
			ci.draw_circle(c + Vector2(0, -r * 0.6), r * 0.6, col)
			ci.draw_circle(c + aim * r * 1.2, r * 0.45, Color(Kit.C_ORB_BULLET, col.a))
		"sniper":  # 三脚と長く細い砲身
			ci.draw_line(c, c + Vector2(-r * 0.8, 54.0), dark, 4.0)
			ci.draw_line(c, c + Vector2(r * 0.8, 54.0), dark, 4.0)
			ci.draw_line(c, c + aim * r * 2.6, col, r * 0.3)
			ci.draw_circle(c, r * 0.8, col)
		_:  # turret: 床まで伸びる柱・丸い胴・自分へ向く砲身
			ci.draw_rect(Rect2(c.x - r * 0.35, c.y, r * 0.7, 54.0), dark)
			ci.draw_line(c, c + aim * r * 1.5, col, r * 0.55)
			ci.draw_circle(c, r, col)
			ci.draw_arc(c, r, 0.0, TAU, 32, dark, 3.0)


func _draw_top() -> void:
	draw_top_count += 1
	var now := Time.get_ticks_msec()
	var p := world.player
	if p.stance_left > 0:  # 弾く輪(FR-3: 薄く)
		_top.draw_arc(to_screen(p.center()), B.PARRY_RADIUS, 0.0, TAU, 48, Color(Kit.C_RING, 0.45), 3.0)
	for s: Dictionary in fx.sparks:
		var t := float(now - int(s["at"])) / B.SPARK_MS
		var r := B.PARRY_RADIUS * (0.4 + 0.8 * t)
		var col := Kit.C_FLASH if s["perfect"] else Kit.C_RING
		_top.draw_arc(to_screen(s["pos"]), r, 0.0, TAU, 40, Color(col, 1.0 - t), 6.0 if s["perfect"] else 3.0)
	for b: Dictionary in world.bullets.list:
		_draw_bullet(to_screen(b["pos"]), b)
	for pop: Dictionary in fx.popups:
		var t := float(now - int(pop["at"])) / B.POPUP_MS
		var at := to_screen(pop["pos"]) + Vector2(-200.0, -60.0 - 40.0 * t)
		var f := Kit.font()
		_top.draw_string_outline(f, at, pop["text"], HORIZONTAL_ALIGNMENT_CENTER, 400.0, 44, 8, Color(Kit.C_BG, 1.0 - t))
		_top.draw_string(f, at, pop["text"], HORIZONTAL_ALIGNMENT_CENTER, 400.0, 44, Color(Kit.C_TEXT, 1.0 - t))
	# 被弾の止め(D-8): 画面を暗くし、当たった弾をその形で描き直して囲む。揺れ・光の設定に関わらず出す(INV-6)
	var ring := hurt_ring()
	if not ring.is_empty():
		mark_drawn += 1
		_top.draw_rect(Rect2(0, 0, B.SCREEN_W, B.SCREEN_H), Color(Kit.C_BG, B.HURT_DIM))
		var m: Dictionary = world.hurt_mark
		_draw_bullet(ring["center"], {"kind": m["kind"], "radius": m["radius"], "vel": m["vel"], "owner": "enemy", "level": 1, "perfect": false})
		_top.draw_arc(ring["center"], ring["radius"], 0.0, TAU, 40, Kit.C_MARK, 4.0)
		_top.draw_arc(ring["center"], ring["radius"] + 8.0, 0.0, TAU, 40, Color(Kit.C_MARK, 0.5), 2.0)


## 弾は形で見分ける(D-6): 白 = 丸、赤 = とげ、重い = 二重の輪、分かれる = 三つ葉、大玉 = 大きい丸に縞。
## 返した弾 = 自分の色(青緑)と尾。打ち合いで段が上がった弾は、段の数だけ外に輪を重ねる(FR-10)。
func _draw_bullet(c: Vector2, b: Dictionary) -> void:
	var r: float = b["radius"]
	var line := Kit.color("line")
	if b["owner"] == "player":
		var back: Vector2 = -(b["vel"] as Vector2).normalized()
		_top.draw_line(c, c + back * r * 4.0, Color(Kit.C_RING, 0.45), r * 1.2)
		_top.draw_circle(c, r, Kit.C_RING)
		_top.draw_arc(c, r, 0.0, TAU, 24, Kit.C_FLASH if b["perfect"] else line, 2.0)
	else:
		match b["kind"]:
			"red":
				var pts := PackedVector2Array()
				for i in 16:
					pts.append(c + Vector2.RIGHT.rotated(TAU * i / 16.0) * (r * 1.35 if i % 2 == 0 else r * 0.8))
				_top.draw_colored_polygon(pts, Kit.C_RED_BULLET)
				pts.append(pts[0])
				_top.draw_polyline(pts, line, 2.0)
			"heavy":
				_top.draw_circle(c, r, Kit.C_HEAVY_BULLET)
				_top.draw_arc(c, r, 0.0, TAU, 24, line, 2.0)
				_top.draw_arc(c, r * 0.55, 0.0, TAU, 20, line, 2.0)
			"split":
				for i in 3:
					var leaf := c + Vector2.UP.rotated(TAU * i / 3.0) * r * 0.5
					_top.draw_circle(leaf, r * 0.6, Kit.C_SPLIT_BULLET)
					_top.draw_arc(leaf, r * 0.6, 0.0, TAU, 16, line, 1.5)
			"orb":
				_top.draw_circle(c, r, Kit.C_ORB_BULLET)
				for k: float in [-0.5, 0.0, 0.5]:  # 縞(円の中の弦)
					var half := r * sqrt(1.0 - k * k)
					_top.draw_line(c + Vector2(-half, k * r), c + Vector2(half, k * r), line, 2.0)
				_top.draw_arc(c, r, 0.0, TAU, 32, line, 2.0)
			_:
				_top.draw_circle(c, r, Kit.C_WHITE_BULLET)
				_top.draw_arc(c, r, 0.0, TAU, 24, line, 2.0)
	for i in int(b["level"]) - 1:
		_top.draw_arc(c, r + 5.0 + 5.0 * i, 0.0, TAU, 24, Kit.C_WARN, 2.0)
