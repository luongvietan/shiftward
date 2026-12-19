# Godot 4.7.2 Stable headless steady-state frame-time benchmark for SHIFTWARD.
# Run: godot --headless --fixed-fps 60 --path . --script res://tools/frame_stats.gd -- res://src/view/main_game.tscn 600 16.67
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path := args[0] if not args.is_empty() else "res://src/view/main_game.tscn"
	var frames := args[1].to_int() if args.size() > 1 else 600
	var budget_ms := args[2].to_float() if args.size() > 2 else 16.67
	if (args.size() > 3 or (args.size() > 1 and not args[1].is_valid_int())
			or (args.size() > 2 and not args[2].is_valid_float())
			or frames < 1 or not is_finite(budget_ms) or budget_ms <= 0.0):
		printerr("Expected a scene, a positive sample count and a positive frame budget in ms.")
		quit(2)
		return

	OS.low_processor_usage_mode_sleep_usec = 0
	await process_frame
	if not ResourceLoader.exists(scene_path, "PackedScene") or change_scene_to_file(scene_path) != OK:
		printerr("Could not load benchmark scene: ", scene_path)
		quit(2)
		return
	await scene_changed

	# Enter active live gameplay & trigger an Overclocked combat wave so we benchmark hot combat loops!
	var main := current_scene
	if main != null and main.has_method("enter_gameplay_from_title"):
		main.enter_gameplay_from_title()
		await process_frame
		if main.get("sim") != null:
			var sim_ref: SimEngine = main.sim
			# Deploy L03 at (3,4), slide Row 4 LEFT to trigger Faultline Overclock, and start Wave 1 combat!
			for c in sim_ref.deck.hand:
				if String(c["id"]) == "L03":
					sim_ref.play_card_build_or_cast(int(c["uid"]), Board6x6.to_idx(3, 4))
					break
			sim_ref.start_wave_combat()

	for _w in 60:  # Warm up shaders, caches, and initial spawns outside steady-state window
		await process_frame

	var ms := PackedFloat64Array()
	ms.resize(frames)
	var last := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		ms[i] = float(now - last) / 1000.0
		last = now
		# Keep live combat active across the full 600-frame steady-state window
		if main != null and main.get("sim") != null:
			var s: SimEngine = main.sim
			if s.phase == SimEngine.Phase.DRAFT_REWARD:
				main._on_draft_chosen("SKIP_HEAL")
			elif s.phase == SimEngine.Phase.RELIC_REWARD and not s.current_relic_offers.is_empty():
				main._on_relic_chosen(s.current_relic_offers[0])
			elif s.phase == SimEngine.Phase.WAVE_PREP:
				main._on_start_wave_pressed()

	ms.sort()
	var total := 0.0
	for value in ms:
		total += value
	var p50 := ms[ceili(frames * 0.50) - 1]
	var p95 := ms[ceili(frames * 0.95) - 1]
	var p99 := ms[ceili(frames * 0.99) - 1]
	var max_ms := ms[frames - 1]
	var over := frames - ms.bsearch(budget_ms, false)
	print("FRAME_STATS frames=%d avg=%.3f p50=%.3f p95=%.3f p99=%.3f max=%.3f ms (over_budget=%d/%d)"
			% [frames, total / float(frames), p50, p95, p99, max_ms, over, frames])
	quit(1 if p95 > budget_ms else 0)
