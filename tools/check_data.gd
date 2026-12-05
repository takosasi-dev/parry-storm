# 面と撃ち方の検査(§2・§9.4・§9.8・AC-2): data/ の全部の面と撃ち方を stage_store・pattern_store の検査に通し、面ごとに 1 行出す。
# 全部通れば CHECK_OK、1 つでも落ちれば終了コード 1。区域ごとに普通の面 5 とボス面 1 が揃っているかも見る(揃っていない区域は「まだ無い」と出すだけ)。
# 実行: python tools/gd.py run res://tools/check_data.gd
extends SceneTree

const B := preload("res://core/balance.gd")
const StageStore := preload("res://core/stage_store.gd")
const Patterns := preload("res://core/pattern_store.gd")


func _initialize() -> void:
	var bad := 0
	for f: String in DirAccess.get_files_at(Patterns.DIR):
		if f.ends_with(".json"):
			var got := Patterns.load_pattern(f.get_basename())
			if not got["ok"]:
				bad += 1
				print("NG  撃ち方 %s: %s" % [f, got["errors"]])
	for area in range(1, B.AREAS + 1):
		var have := 0
		for n in range(1, B.BOSS_STAGE + 1):
			if not FileAccess.file_exists(StageStore.DIR.path_join("%d/%d.json" % [area, n])):
				continue
			have += 1
			var got := StageStore.load_stage(area, n)
			if got["ok"]:
				var s: Dictionary = got["stage"]
				var enemies := 0
				for sec: Dictionary in s["sections"]:
					enemies += sec["enemies"].size()
				print("OK  %s(%s)区画 %d・敵 %d・幅 %d" % [s["id"], s["kind"], s["sections"].size(), enemies, int(s["width"])])
			else:
				bad += 1
				print("NG  面 %d-%d: %s" % [area, n, got["errors"]])
		if have == 0:
			print("--  区域 %d: まだ無い" % area)
		elif have != B.BOSS_STAGE:
			bad += 1
			print("NG  区域 %d: 面が %d(普通 %d + ボス 1 のはず)" % [area, have, B.STAGES_PER_AREA])
	if bad == 0:
		print("CHECK_OK")
	quit(1 if bad > 0 else 0)
