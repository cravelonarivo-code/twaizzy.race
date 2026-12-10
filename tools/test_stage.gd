extends SceneTree
# Test : génère toutes les spéciales et mesure le temps.
func _init():
	for rally in RallyData.RALLIES:
		for st in rally["stages"]:
			var t0 := Time.get_ticks_msec()
			var b := StageBuilder.new()
			b.build(st, rally["difficulty"])
			var t1 := Time.get_ticks_msec()
			var w := StageWorld.new()
			root.add_child(w)
			w.build(b, rally["id"], st["weather"] == "rain", 1)
			var t2 := Time.get_ticks_msec()
			var turns := 0
			for n in b.notes:
				if n["kind"] == "turn": turns += 1
			print("%s len=%.0f samples=%d notes=%d turns=%d bumps=%d ref=%.1fs  build=%dms world=%dms nodes=%d" % [st["name"], b.length, b.count, b.notes.size(), turns, b.bumps.size(), b.reference_time(b.SPAWN_S, b.finish_s), t1-t0, t2-t1, w.get_child_count()])
			w.free()
	quit()
