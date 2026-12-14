extends SceneTree
## Bot balance runs: godot --headless --script tests/sim_run.gd -- days=120 seeds=8 skill=1

func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var days := int(args.get("days", "120"))
	var seeds := int(args.get("seeds", "8"))
	var skill := int(args.get("skill", "1"))
	for s in seeds:
		var w := World.new(1000 + s)
		w.new_game()
		var won_day := -1
		var dex_days := {}
		while w.day <= days:
			Bot.act(w, skill)
			w.tick(1.0)
			if w.won and won_day < 0:
				won_day = w.day
			for n in [8, 12, 16]:
				if w.dex.size() >= n and not dex_days.has(n):
					dex_days[n] = w.day
		print("seed %d: coins %d pens %d owned %d bred %d sparkles %d sold %d orders %d fled %d dex %d (8@%s 12@%s 16@%s) legend@%d ups %s" % [
			s, w.coins, w.pens.size(), w.owned().size(), w.stats.bred, w.stats.sparkles, w.stats.sold, w.stats.orders, w.stats.fled,
			w.dex.size(), dex_days.get(8, "-"), dex_days.get(12, "-"), dex_days.get(16, "-"), won_day, str(w.ups.values())])
	quit()
