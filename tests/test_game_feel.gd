extends SceneTree
## Headless Game Feel, Accessibility & SettingsStore Verification Suite for SHIFTWARD (Godot 4.7.2).
## Zero mocks: exercises live JuiceController, OverclockCutIn, CardWidget, BoardDiorama,
## MainGame, AudioManager, and SettingsStore with real-time wall-clock checks.

const DataRegistryScript = preload("res://src/autoloads/data_registry.gd")
const MAIN_GAME_SCENE_PATH: String = "res://src/view/main_game.tscn"
const TEMP_SETTINGS_PATH: String = "user://_qa_feel_settings.json"

var passed: int = 0
var failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("[PASS] ", msg)
	else:
		failed += 1
		printerr("[FAIL] ", msg)


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _wait_real_ms(target_ms: float) -> void:
	var start_usec := Time.get_ticks_usec()
	var target_usec := int(target_ms * 1000.0)
	await process_frame
	while Time.get_ticks_usec() - start_usec < target_usec:
		await process_frame


func _cleanup_temp_files() -> void:
	BinderStore.remove_save_files(TEMP_SETTINGS_PATH)


func _safe_remove_and_free(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var p := node.get_parent()
	if p != null:
		p.remove_child(node)
	node.free()


func _has_juice_meta(node: Object) -> bool:
	for mk in node.get_meta_list():
		if String(mk).begins_with("_juice_"):
			return true
	return false


func _initialize() -> void:
	print("=== SHIFTWARD GAME FEEL & ACCESSIBILITY AUDIT ===")
	Engine.time_scale = 1.0
	_cleanup_temp_files()

	var audio_node: Node = root.get_node_or_null("AudioManager")
	var data: Dictionary = DataRegistryScript.load_bundle_static()
	var main_game_scene: PackedScene = load(MAIN_GAME_SCENE_PATH) as PackedScene
	_assert(main_game_scene != null, "Setup: Loaded res://src/view/main_game.tscn after autoloads ready")

	await _test_section_1_hit_stops()
	await _test_section_2_cutin_freeze()
	await _test_section_3_realtime_trauma_at_zero_scale()
	await _test_section_4_squash_stretch_zero_drift(data)
	await _test_section_5_mid_effect_exit(main_game_scene)
	await _test_section_6_accessibility_and_wcag_flash(audio_node)
	await _test_section_7_picking_invariance_and_slab_timing(data, main_game_scene)
	_test_section_8_settings_store()
	await _test_section_9_pass2_coalesce_and_hit_flash(data)
	await _test_section_10_pass5_prewarm_and_cutin_nudge(main_game_scene)

	# Always restore global engine state and temp user:// artifacts before exit
	Engine.time_scale = 1.0
	if audio_node != null:
		audio_node.set_muted(false)
	_cleanup_temp_files()

	if failed == 0:
		print("=== GAME FEEL & ACCESSIBILITY AUDIT: PASS (%d passed, 0 failed) ===" % passed)
		quit(0)
	else:
		print("=== GAME FEEL & ACCESSIBILITY AUDIT: FAIL (%d passed, %d failed) ===" % [passed, failed])
		quit(1)


func _test_section_1_hit_stops() -> void:
	print("-- Section 1: Overlapping Hit-Stops & Single-Owner Engine.time_scale --")
	var juice := JuiceController.new()
	juice.manual_clock = false
	root.add_child(juice)
	await _wait_frames(2)

	# Case 1A: Baseline 1.0, overlapping 60ms then 80ms fired ~30ms apart
	Engine.time_scale = 1.0
	var t0 := Time.get_ticks_usec()
	juice.trigger_hit_stop(0.06, 0.05)
	_assert(Engine.time_scale <= 0.051 and juice.is_hit_stopped(), "1A: Hit #1 drops Engine.time_scale <= 0.051 and marks hit-stopped")

	await _wait_real_ms(30.0)
	var t_h2 := Time.get_ticks_usec()
	juice.trigger_hit_stop(0.08, 0.05)
	_assert(Engine.time_scale <= 0.051 and juice.is_hit_stopped(), "1A: Overlapping hit #2 keeps Engine.time_scale <= 0.051")

	# Wait until past hit #1's 60ms deadline (~75ms from t0), still inside hit #2's ~110ms deadline
	while Time.get_ticks_usec() - t0 < 75_000:
		await process_frame
	_assert(juice.is_hit_stopped() and Engine.time_scale <= 0.051, "1A: Past hit #1 deadline (75ms), hit #2 still holds freeze without premature restore")

	# Wait past hit #2's 80ms deadline (~105ms after t_h2)
	while Time.get_ticks_usec() - t_h2 < 105_000:
		await process_frame
	await _wait_frames(1)
	_assert(not juice.is_hit_stopped() and is_equal_approx(Engine.time_scale, 1.0), "1A: After hit #2 expires, Engine.time_scale restores cleanly to 1.0")

	# Case 1B: Pre-hit slow-mo baseline 0.5; second hit asks for 0.25 -> must NEVER accelerate above 0.05
	Engine.time_scale = 0.5
	juice.trigger_hit_stop(0.05, 0.05)
	_assert(Engine.time_scale <= 0.051 and juice.is_hit_stopped(), "1B: Hit #1 from 0.5x baseline clamps Engine.time_scale <= 0.051")
	var max_scale_during_stop := Engine.time_scale
	var t_1b := Time.get_ticks_usec()
	var fired_second := false
	var t_1b_h2 := 0
	while not fired_second:
		await process_frame
		var now_1b := Time.get_ticks_usec()
		if now_1b - t_1b < 45_000:
			max_scale_during_stop = maxf(max_scale_during_stop, Engine.time_scale)
		if now_1b - t_1b >= 25_000:
			fired_second = true
			t_1b_h2 = now_1b
			juice.trigger_hit_stop(0.06, 0.25)
			max_scale_during_stop = maxf(max_scale_during_stop, Engine.time_scale)

	while Time.get_ticks_usec() - t_1b_h2 < 35_000:
		await process_frame
		max_scale_during_stop = maxf(max_scale_during_stop, Engine.time_scale)
	_assert(max_scale_during_stop <= 0.051, "1B: Overlapping 0.25 hit-stop never accelerates time_scale above 0.05 (max=%.4f)" % max_scale_during_stop)

	while Time.get_ticks_usec() - t_1b_h2 < 85_000:
		await process_frame
	await _wait_frames(1)
	_assert(not juice.is_hit_stopped() and is_equal_approx(Engine.time_scale, 0.5), "1B: Restores exact pre-hit slow-mo baseline 0.5 (got %.4f)" % Engine.time_scale)
	Engine.time_scale = 1.0

	# Case 1C: skip_if_active = true re-entry guard does not extend active deadline
	var t_1c := Time.get_ticks_usec()
	juice.trigger_hit_stop(0.05, 0.05)
	await _wait_real_ms(22.0)
	juice.trigger_hit_stop(0.14, 0.05, true)
	while Time.get_ticks_usec() - t_1c < 90_000:
		await process_frame
	await _wait_frames(1)
	_assert(not juice.is_hit_stopped() and is_equal_approx(Engine.time_scale, 1.0), "1C: skip_if_active=true prevents extending 0.05s hit-stop to 0.14s (restored by 90ms)")

	_safe_remove_and_free(juice)
	Engine.time_scale = 1.0


func _test_section_2_cutin_freeze() -> void:
	print("-- Section 2: OverclockCutIn Real-Time Freeze Coordination --")
	Engine.time_scale = 1.0
	var juice := JuiceController.new()
	juice.manual_clock = false
	root.add_child(juice)

	var cutin := OverclockCutIn.new()
	cutin.size = Vector2(1280, 720)
	root.add_child(cutin)
	await _wait_frames(2)

	var t_start := Time.get_ticks_usec()
	cutin.trigger_cutin({
		"legend_id": "L06",
		"tag": "AETHER",
		"finish_tier": 3,
		"multiplier": 3.0,
		"ult_id": "OVERCLOCK",
		"name": "L06",
	})
	juice.begin_cutin_freeze(OverclockCutIn.TOTAL_DURATION, JuiceController.DEFAULT_CUTIN_SLOW)
	juice.feedback(JuiceController.FeedbackTier.LARGE, Vector2(640, 360), Color.GOLD, { "skip_if_active": true })

	_assert(is_equal_approx(Engine.time_scale, JuiceController.DEFAULT_CUTIN_SLOW), "2: Cut-in freeze sets Engine.time_scale to DEFAULT_CUTIN_SLOW (0.08)")
	_assert(cutin.visible, "2: OverclockCutIn becomes visible on trigger")

	while Time.get_ticks_usec() - t_start < 160_000:
		await process_frame
	_assert(cutin._age >= 0.08 and cutin.visible and is_equal_approx(Engine.time_scale, JuiceController.DEFAULT_CUTIN_SLOW), "2: OverclockCutIn advances in real time (age=%.3fs) while Engine.time_scale stays 0.08" % cutin._age)

	while Time.get_ticks_usec() - t_start < 530_000:
		await process_frame
	await _wait_frames(2)
	_assert(not cutin.visible, "2: OverclockCutIn auto-hides after ~0.53s real time")
	_assert(not juice.is_hit_stopped() and is_equal_approx(Engine.time_scale, 1.0), "2: Cut-in freeze restores Engine.time_scale cleanly to 1.0")

	_safe_remove_and_free(cutin)
	_safe_remove_and_free(juice)
	Engine.time_scale = 1.0


func _test_section_3_realtime_trauma_at_zero_scale() -> void:
	print("-- Section 3: Real-Time Trauma Decay at Engine.time_scale == 0.0 --")
	var juice := JuiceController.new()
	juice.manual_clock = false
	juice.shake_strength = 1.0
	juice.shake_enabled = true
	juice.reduce_camera_motion = false
	root.add_child(juice)
	await _wait_frames(2)

	Engine.time_scale = 0.0
	var t_start := Time.get_ticks_usec()
	juice.add_trauma(1.0)

	while Time.get_ticks_usec() - t_start < 100_000:
		await process_frame
	_assert(juice.trauma < 1.0 and juice.trauma > 0.0, "3: Trauma decays in real time at time_scale=0.0 (trauma=%.3f)" % juice.trauma)
	_assert(juice.shake_offset != Vector2.ZERO and juice.shake_roll != 0.0, "3: Shake offset (%s) and roll (%.4f) active mid-decay at time_scale=0.0" % [str(juice.shake_offset), juice.shake_roll])

	var full_wait_usec := int(((1.0 / JuiceController.TRAUMA_DECAY_RATE) + 0.16) * 1_000_000.0)
	while Time.get_ticks_usec() - t_start < full_wait_usec:
		await process_frame
	await _wait_frames(2)
	_assert(juice.trauma == 0.0 and juice.shake_offset == Vector2.ZERO and juice.shake_roll == 0.0, "3: Trauma, offset, and roll snap to exact zero even while time_scale==0.0")

	Engine.time_scale = 1.0
	_safe_remove_and_free(juice)


func _test_section_4_squash_stretch_zero_drift(data: Dictionary) -> void:
	print("-- Section 4: Overlapping Squash/Stretch Zero-Drift Pops --")
	var juice := JuiceController.new()
	juice.manual_clock = false
	root.add_child(juice)

	var vis := Node2D.new()
	var rest_scale := Vector2(1.15, 0.95)
	vis.scale = rest_scale
	root.add_child(vis)
	await _wait_frames(2)

	for _i in range(5):
		juice.pop_visual_scale(vis, Vector2(1.25, 0.80), 0.14, true)
		if _i == 0:
			_assert(not vis.scale.is_equal_approx(rest_scale), "4: First pop_visual_scale() immediately shifts Node2D away from rest scale")
		await _wait_real_ms(20.0)

	await _wait_real_ms(240.0)
	await _wait_frames(2)
	_assert(vis.scale.is_equal_approx(rest_scale), "4: 5 overlapping pops return Node2D to exact non-uniform rest scale %s (got %s)" % [str(rest_scale), str(vis.scale)])
	_assert(not _has_juice_meta(vis), "4: All _juice_* meta keys cleaned up after pop completion")

	# CardWidget select pop & reject jiggle settle + _exit_tree() snap
	var card := CardWidget.new()
	root.add_child(card)
	await _wait_frames(2)
	card.trigger_select_pop()
	card.play_reject_jiggle()
	await _wait_real_ms(25.0)
	_assert(card.get_pop_scale_mult() > 1.01 and absf(card.reject_jiggle_x) > 0.5, "4: CardWidget select pop (%.3f) AND reject jiggle (%.2fpx) animate together" % [card.get_pop_scale_mult(), card.reject_jiggle_x])
	await _wait_real_ms(290.0)
	await _wait_frames(2)
	_assert(is_equal_approx(card.get_pop_scale_mult(), 1.0) and is_equal_approx(card.reject_jiggle_x, 0.0), "4: CardWidget pop scale (%.3f) & reject_jiggle_x (%.3f) settle cleanly to rest" % [card.get_pop_scale_mult(), card.reject_jiggle_x])

	# Verify _exit_tree() snaps mid-animation CardWidget cleanly
	card.trigger_select_pop()
	card.play_reject_jiggle()
	await _wait_real_ms(25.0)
	var mid_pop := card.get_pop_scale_mult()
	var mid_jig := card.reject_jiggle_x
	_assert(mid_pop > 1.01 and absf(mid_jig) > 0.5, "4: CardWidget mid-pop (%.3f) AND mid-jiggle (%.2fpx) active before exit" % [mid_pop, mid_jig])
	root.remove_child(card)
	_assert(is_equal_approx(card.get_pop_scale_mult(), 1.0) and is_equal_approx(card.reject_jiggle_x, 0.0), "4: CardWidget _exit_tree() snaps mid-pop & mid-jiggle cleanly back to rest")
	card.free()

	# BoardDiorama [HIGH] & [PATH] notify_tower_drop + notify_enemy_hit return to exact Vector2.ONE
	var sim := SimEngine.new()
	sim.init_with_data(data, 4242)
	sim.deck.energy = 10
	var high_tid: int = sim.board.tower_ids[Board6x6.to_idx(2, 4)]
	var path_cell := Board6x6.to_idx(1, 4)
	var l01_uid := -1
	for c in sim.deck.hand:
		if String(c["id"]) == "L01":
			l01_uid = int(c["uid"])
			break
	var dep_res := sim.play_card_build_or_cast(l01_uid, path_cell)
	_assert(bool(dep_res["ok"]), "4: Setup deploys [PATH] Vanguard L01 at (1,4)")
	var path_tid: int = sim.board.tower_ids[path_cell]
	sim._spawn_enemy("crawler")
	var enemy_id: int = int(sim.enemies.back()["id"])

	var diorama := BoardDiorama.new()
	diorama.sim = sim
	root.add_child(diorama)
	await _wait_frames(2)

	diorama.notify_tower_drop(high_tid, "HIGH")
	diorama.notify_tower_drop(path_tid, "PATH")
	diorama.notify_enemy_hit(enemy_id, Vector2(1.0, 0.0), true)

	var high_key := "legend_%d" % high_tid
	var path_key := "legend_%d" % path_tid
	var enemy_key := "enemy_%d" % enemy_id
	var high_deviated := false
	var path_deviated := false
	var enemy_deviated := false

	for _step in range(22):
		diorama.tick_visuals(0.02)
		var hn := diorama._voxel_nodes.get(high_key) as Node2D
		var pn := diorama._voxel_nodes.get(path_key) as Node2D
		var en := diorama._voxel_nodes.get(enemy_key) as Node2D
		if hn != null and not hn.scale.is_equal_approx(Vector2.ONE):
			high_deviated = true
		if pn != null and not pn.scale.is_equal_approx(Vector2.ONE):
			path_deviated = true
		if en != null and not en.scale.is_equal_approx(Vector2.ONE):
			enemy_deviated = true

	var hn_end := diorama._voxel_nodes.get(high_key) as Node2D
	var pn_end := diorama._voxel_nodes.get(path_key) as Node2D
	var en_end := diorama._voxel_nodes.get(enemy_key) as Node2D
	_assert(high_deviated and path_deviated and enemy_deviated, "4: BoardDiorama [HIGH], [PATH] drops & enemy hit all visibly squash/stretch mid-anim")
	_assert(diorama._tower_drop_anims.is_empty() and diorama._enemy_hit_pops.is_empty(), "4: BoardDiorama drop & enemy hit animation maps clear after 0.44s")
	_assert(
		hn_end != null and hn_end.scale.is_equal_approx(Vector2.ONE)
		and pn_end != null and pn_end.scale.is_equal_approx(Vector2.ONE)
		and en_end != null and en_end.scale.is_equal_approx(Vector2.ONE),
		"4: BoardDiorama [HIGH], [PATH], and enemy voxel nodes settle to exact Vector2.ONE"
	)

	_safe_remove_and_free(diorama)
	_safe_remove_and_free(vis)
	_safe_remove_and_free(juice)


func _test_section_5_mid_effect_exit(main_game_scene: PackedScene) -> void:
	print("-- Section 5: Mid-Effect Scene Exit Restores All State --")
	if main_game_scene == null:
		_assert(false, "5: main_game_scene is null")
		return
	Engine.time_scale = 1.0
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var ui := main_game_scene.instantiate()
	vp.add_child(ui)
	await _wait_frames(3)

	var vis := Node2D.new()
	var rest_scale := Vector2(1.2, 0.85)
	vis.scale = rest_scale
	ui.add_child(vis)

	var j_ref: JuiceController = ui.juice
	var cutin_ref: OverclockCutIn = ui.cutin_banner
	var wd_ref: TextureRect = ui._world_display
	var ov_ref: Node2D = ui._screen_overlay

	j_ref.shake_enabled = true
	j_ref.shake_strength = 1.0
	j_ref.reduce_camera_motion = false
	cutin_ref.trigger_cutin({
		"legend_id": "L02",
		"tag": "VOLT",
		"finish_tier": 3,
		"multiplier": 3.0,
		"ult_id": "OVERCLOCK",
		"name": "L02",
	})
	j_ref.begin_cutin_freeze(OverclockCutIn.TOTAL_DURATION, JuiceController.DEFAULT_CUTIN_SLOW)
	j_ref.add_trauma(1.0)
	j_ref.feedback(JuiceController.FeedbackTier.LARGE, Vector2(640, 360), Color.GOLD, { "skip_if_active": true })
	j_ref.pop_visual_scale(vis, Vector2(1.3, 0.72), 0.35, true)
	await _wait_frames(2)

	_assert(
		j_ref.shake_offset != Vector2.ZERO and j_ref.shake_roll != 0.0 and j_ref.zoom_offset > 0.0
		and wd_ref.position != Vector2.ZERO and wd_ref.rotation != 0.0
		and Engine.time_scale < 0.2 and cutin_ref.visible
		and not vis.scale.is_equal_approx(rest_scale),
		"5: Mid-effect peak state active (time_scale=%.3f, trauma=%.2f, off=%s, roll=%.4f, zoom=%.4f, wd_pos=%s, wd_rot=%.4f, cutin=%s, vis_scale=%s)" % [Engine.time_scale, j_ref.trauma, str(j_ref.shake_offset), j_ref.shake_roll, j_ref.zoom_offset, str(wd_ref.position), wd_ref.rotation, str(cutin_ref.visible), str(vis.scale)]
	)

	# Immediately exit tree MID-EFFECT!
	vp.remove_child(ui)
	_assert(is_equal_approx(Engine.time_scale, 1.0), "5: Immediately on MainGame exit, Engine.time_scale restored to 1.0")
	_assert(
		j_ref.trauma == 0.0 and j_ref.shake_offset == Vector2.ZERO
		and j_ref.shake_roll == 0.0 and j_ref.zoom_offset == 0.0,
		"5: Immediately on MainGame exit, JuiceController trauma/offset/roll/zoom all zeroed"
	)
	_assert(
		wd_ref.position == Vector2.ZERO and is_equal_approx(wd_ref.rotation, 0.0) and wd_ref.scale.is_equal_approx(Vector2.ONE)
		and ov_ref.position == Vector2.ZERO and is_equal_approx(ov_ref.rotation, 0.0) and ov_ref.scale.is_equal_approx(Vector2.ONE)
		and not cutin_ref.visible,
		"5: Immediately on MainGame exit, _world_display, _screen_overlay, and cutin_banner restored"
	)
	_assert(vis.scale.is_equal_approx(rest_scale) and not _has_juice_meta(vis), "5: Popped child Node2D restored to exact rest scale %s with no leftover meta" % str(rest_scale))
	ui.free()
	await _wait_frames(1)
	_safe_remove_and_free(vp)
	Engine.time_scale = 1.0


func _test_section_6_accessibility_and_wcag_flash(audio_node: Node) -> void:
	print("-- Section 6: 3 Accessibility Toggles & WCAG 2.3.1 Flash Cap --")
	var juice := JuiceController.new()
	juice.manual_clock = true
	juice.shake_enabled = true
	juice.reduce_camera_motion = false
	juice.reduce_flashing = false
	root.add_child(juice)
	await _wait_frames(1)

	# 6A: Shake strength proportional scaling & zero-suppression without resurrection
	juice.shake_strength = 1.0
	juice.add_trauma(0.8)
	juice.update_juice(0.05)
	var amp_full := juice.shake_offset.length()

	juice.reset_all()
	juice.shake_strength = 0.5
	juice.add_trauma(0.8)
	juice.update_juice(0.05)
	var amp_half := juice.shake_offset.length()
	_assert(amp_full > 0.5 and is_equal_approx(amp_half, amp_full * 0.5), "6A: shake_strength=0.5 scales shake amplitude to 50%% (full=%.3f, half=%.3f)" % [amp_full, amp_half])

	juice.shake_strength = 0.0
	_assert(juice.trauma == 0.0 and juice.shake_offset == Vector2.ZERO and juice.shake_roll == 0.0, "6A: Setting shake_strength=0.0 mid-shake zeroes trauma/offset/roll immediately")
	juice.shake_strength = 1.0
	juice.update_juice(0.05)
	_assert(juice.trauma == 0.0 and juice.shake_offset == Vector2.ZERO, "6A: Re-enabling shake_strength does NOT resurrect cleared trauma")

	juice.add_trauma(0.9)
	juice.update_juice(0.05)
	_assert(juice.shake_offset != Vector2.ZERO, "6A: Shake resumes cleanly on fresh trauma")
	juice.shake_enabled = false
	_assert(juice.trauma == 0.0 and juice.shake_offset == Vector2.ZERO and juice.shake_roll == 0.0, "6A: Setting shake_enabled=false mid-shake zeroes trauma/offset/roll immediately")
	juice.shake_enabled = true
	juice.update_juice(0.05)
	_assert(juice.trauma == 0.0 and juice.shake_offset == Vector2.ZERO, "6A: Re-enabling shake_enabled does NOT resurrect cleared trauma")

	# 6B: Reduce Camera Motion suppresses roll, zoom punch, and CardWidget idle tilt
	juice.reset_all()
	juice.shake_strength = 1.0
	juice.shake_enabled = true
	juice.reduce_camera_motion = false
	juice.add_trauma(1.0)
	juice.trigger_zoom_punch()
	juice.update_juice(0.04)
	_assert(juice.shake_roll != 0.0 and juice.zoom_offset > 0.0, "6B: Pre-toggle roll and zoom punch are active")

	juice.reduce_camera_motion = true
	_assert(juice.shake_roll == 0.0 and juice.zoom_offset == 0.0, "6B: reduce_camera_motion=true zeroes roll and zoom_offset immediately")
	juice.trigger_zoom_punch(0.04)
	juice.feedback(JuiceController.FeedbackTier.LARGE, Vector2(640, 360), Color.GOLD)
	juice.update_juice(0.02)
	_assert(juice.zoom_offset == 0.0 and juice.shake_roll == 0.0, "6B: reduce_camera_motion suppresses trigger_zoom_punch() and LARGE feedback roll/zoom")
	juice.cancel_hit_stop()
	Engine.time_scale = 1.0

	var card := CardWidget.new()
	card.card_uid = 1
	card.finish_tier = 3
	card.is_hovered = false
	card.showcase_mode = false
	card.reduce_camera_motion = false
	root.add_child(card)
	await _wait_frames(1)
	for _i in range(10):
		card._process(0.1)
	_assert(card._hover_tilt.length() > 0.01, "6B: CardWidget idle holo tilt is active before reduce_camera_motion")
	card.reduce_camera_motion = true
	for _i in range(16):
		card._process(0.1)
	_assert(card._hover_tilt.length() < 0.005, "6B: CardWidget idle _hover_tilt settles to rest under reduce_camera_motion (len=%.5f)" % card._hover_tilt.length())
	_safe_remove_and_free(card)

	# 6C: WCAG 2.3.1 hard cap: <= 3 large flashes per rolling 1.0s real-time window
	juice.reset_all()
	juice.manual_clock = false
	juice.reduce_flashing = false
	var allowed := 0
	var blocked := 0
	var t_flash := Time.get_ticks_usec()
	for _f in range(10):
		if juice.try_consume_large_flash():
			allowed += 1
		else:
			blocked += 1
	var flash_elapsed_ms := float(Time.get_ticks_usec() - t_flash) / 1000.0
	_assert(flash_elapsed_ms < 100.0 and allowed == 3 and blocked == 7 and juice.get_recent_large_flash_count() == 3, "6C: WCAG 2.3.1 caps 10 bursts to exactly 3 allowed / 7 blocked (elapsed=%.2fms)" % flash_elapsed_ms)

	await _wait_real_ms(1080.0)
	_assert(juice.try_consume_large_flash(), "6C: After >1.0s rolling window, try_consume_large_flash() allows again")

	# 6D: All 3 reduced + Audio muted -> static capped tint, visible outcomes, zero camera motion
	juice.reset_all()
	juice.manual_clock = true
	juice.shake_strength = 0.0
	juice.reduce_flashing = true
	juice.reduce_camera_motion = true
	_assert(audio_node != null, "6D: AudioManager autoload is present")
	if audio_node != null:
		audio_node.set_muted(true)
		_assert(bool(audio_node.muted), "6D: AudioManager muted flag is true")

	juice.trigger_danger_flash(0.95)
	juice.spawn_popup(Vector2(640, 360), "42 DMG", Color.WHITE)
	juice.feedback(JuiceController.FeedbackTier.LARGE, Vector2(640, 360), Color.WHITE)
	juice.update_juice(0.05)
	_assert(juice.danger_vignette > 0.0 and juice.danger_vignette <= JuiceController.REDUCED_FLASH_ALPHA_CAP, "6D: Reduced flashing keeps static capped danger tint (%.3f in (0, %.2f])" % [juice.danger_vignette, JuiceController.REDUCED_FLASH_ALPHA_CAP])
	juice.trigger_danger_flash(0.95)
	_assert(juice.danger_vignette > 0.0 and juice.danger_vignette <= JuiceController.REDUCED_FLASH_ALPHA_CAP, "6D: Repeat danger flash still respects static cap (%.3f in (0, %.2f])" % [juice.danger_vignette, JuiceController.REDUCED_FLASH_ALPHA_CAP])
	_assert(not juice._popups.is_empty(), "6D: Outcome popups remain legible with all 3 reduced & audio muted")
	_assert(
		juice.trauma == 0.0 and juice.shake_offset == Vector2.ZERO
		and juice.shake_roll == 0.0 and juice.zoom_offset == 0.0,
		"6D: Trauma/offset/roll/zoom remain exact zero after stepping under full reduction"
	)

	juice.cancel_hit_stop()
	juice.manual_clock = false
	Engine.time_scale = 1.0
	if audio_node != null:
		audio_node.set_muted(false)
	_safe_remove_and_free(juice)


func _test_section_7_picking_invariance_and_slab_timing(data: Dictionary, main_game_scene: PackedScene) -> void:
	print("-- Section 7: 6x6 Picking Invariance & Slab Shift Tactile Timing --")
	if main_game_scene == null:
		_assert(false, "7: main_game_scene is null")
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var ui := main_game_scene.instantiate()
	vp.add_child(ui)
	await _wait_frames(3)

	var rest_w: Vector2 = ui.screen_to_world(Vector2(640, 360))
	var off_pt := Vector2(420.0, 260.0)
	var rest_off_w: Vector2 = ui.screen_to_world(off_pt)
	ui.juice.shake_enabled = true
	ui.juice.shake_strength = 1.0
	ui.juice.reduce_camera_motion = false
	ui.juice.trauma = 0.0
	ui.juice.add_trauma(1.0)
	ui.juice.zoom_offset = 0.032
	await _wait_real_ms(28.0)
	await _wait_frames(2)

	_assert(
		ui._world_display.position != Vector2.ZERO and ui._world_display.rotation != 0.0 and ui._world_display.scale != Vector2.ONE,
		"7: World display visually shook/rotated/zoomed (pos=%s, rot=%.4f, scale=%s)" % [str(ui._world_display.position), ui._world_display.rotation, str(ui._world_display.scale)]
	)
	var shaken_w: Vector2 = ui.screen_to_world(Vector2(640, 360))
	var shaken_off_w: Vector2 = ui.screen_to_world(off_pt)
	_assert(shaken_w.is_equal_approx(rest_w) and shaken_off_w.is_equal_approx(rest_off_w), "7: screen_to_world() invariant at center and off-center (420, 260) under shake/roll/zoom")

	# Verify DOT enemy_damaged events never trigger knockback/jolt & crit damage popup preserves pop_back=true
	ui.board_diorama._enemy_hit_pops.clear()
	ui.sim.sim_events.append({
		"type": "enemy_damaged",
		"enemy_id": 9999,
		"damage": 12.0,
		"is_overclock": false,
		"is_crit": false,
		"is_dot": true,
		"fx": 2.5,
		"fy": 2.5,
		"tag": "PYRO",
	})
	ui._consume_sim_events()
	_assert(not ui.board_diorama._enemy_hit_pops.has(9999), "7: DOT enemy_damaged event does NOT trigger board_diorama.notify_enemy_hit()")

	ui.juice._popups.clear()
	ui.juice.spawn_damage_popup(77, Vector2(500.0, 300.0), 42, Color("#FFE28A"), true, false, Rect2(), true)
	_assert(ui.juice._popups.size() == 1 and bool(ui.juice._popups[0].get("pop_back", false)), "7: spawn_damage_popup(..., pop_back=true) preserves pop_back == true")

	_safe_remove_and_free(vp)

	# BoardDiorama slab_shift_settled single emission & wrap-around direction match
	var sim := SimEngine.new()
	sim.init_with_data(data, 7070)
	var diorama := BoardDiorama.new()
	diorama.sim = sim
	root.add_child(diorama)
	await _wait_frames(1)

	var gate_calls := [0]
	diorama.flash_gate = func() -> bool:
		gate_calls[0] = int(gate_calls[0]) + 1
		return true
	diorama.reduce_flashing = true
	_assert(not diorama._allow_large_flash() and int(gate_calls[0]) == 0, "7: BoardDiorama._allow_large_flash() short-circuits when reduce_flashing=true without consuming WCAG token")
	diorama.reduce_flashing = false
	diorama.flash_gate = Callable()

	var settled_count := [0]
	var settled_is_pivot := [true]
	diorama.slab_shift_settled.connect(func(is_piv: bool) -> void:
		settled_count[0] = int(settled_count[0]) + 1
		settled_is_pivot[0] = is_piv
	)

	# Row 4 (y=4, cell indices 24..29) right shift: 0->1 (24->25) ... 5->0 (29->24)
	var remap := { 24: 25, 25: 26, 26: 27, 27: 28, 28: 29, 29: 24 }
	diorama.notify_shift_executed(remap, false)
	var off_wrap: Vector2 = diorama._shift_anim_offsets[24]
	var off_step: Vector2 = diorama._shift_anim_offsets[25]
	_assert(off_step.length() > 1.0 and off_wrap.is_equal_approx(off_step), "7: Wrap-around cell (5->0) shift offset matches non-zero (0->1) direction (%s == %s)" % [str(off_wrap), str(off_step)])

	for _i in range(10):
		diorama.tick_visuals(0.02)
	_assert(int(settled_count[0]) == 0, "7: slab_shift_settled has not fired before 0.22s glide end")
	for _i in range(5):
		diorama.tick_visuals(0.02)
	_assert(int(settled_count[0]) == 1 and not bool(settled_is_pivot[0]) and not diorama._shift_anim_active, "7: slab_shift_settled fires ONCE after stepping 0.26s+ with is_pivot=false")

	_safe_remove_and_free(diorama)


func _test_section_8_settings_store() -> void:
	print("-- Section 8: SettingsStore Persistence & Sanitization --")
	_cleanup_temp_files()
	var s := SettingsStore.new(TEMP_SETTINGS_PATH)
	_assert(is_equal_approx(SettingsStore.DEFAULT_SHAKE_STRENGTH, 0.80), "8: DEFAULT_SHAKE_STRENGTH == 0.80")
	_assert(is_equal_approx(s.shake_strength, 0.80) and not s.reduce_flashing and not s.reduce_camera_motion, "8: Fresh SettingsStore initializes accessibility defaults")

	s.shake_strength = 0.42
	s.shake_enabled = false
	s.reduce_flashing = true
	s.reduce_camera_motion = true
	s.bgm_volume = 0.35
	s.sfx_volume = 0.72
	s.muted = true
	s.slowmo_mode = 2
	s.lang = "EN"
	_assert(s.save_to_disk(), "8: SettingsStore.save_to_disk() first save succeeds to isolated temp path")
	_assert(s.save_to_disk() and FileAccess.file_exists(TEMP_SETTINGS_PATH + ".bak"), "8: Second save creates .bak companion file for atomic backup")

	var loaded := SettingsStore.new(TEMP_SETTINGS_PATH)
	_assert(loaded.load_from_disk(), "8: SettingsStore.load_from_disk() reloads saved v2 JSON")
	_assert(
		is_equal_approx(loaded.shake_strength, 0.42) and not loaded.shake_enabled
		and loaded.reduce_flashing and loaded.reduce_camera_motion
		and is_equal_approx(loaded.bgm_volume, 0.35) and is_equal_approx(loaded.sfx_volume, 0.72)
		and loaded.muted and loaded.slowmo_mode == 2 and loaded.lang == "EN",
		"8: Round-tripped SettingsStore matches all fields accurately"
	)

	loaded.apply_dict({
		"shake_strength": NAN,
		"bgm_volume": INF,
		"sfx_volume": -INF,
		"slowmo_mode": NAN,
	})
	_assert(
		is_equal_approx(loaded.shake_strength, 0.42)
		and is_equal_approx(loaded.bgm_volume, 0.35)
		and is_equal_approx(loaded.sfx_volume, 0.72)
		and loaded.slowmo_mode == 2,
		"8: NaN/Inf inputs are safely rejected without corrupting valid values"
	)

	loaded.slowmo_mode = 0
	loaded.apply_dict({ "shake_strength": 1e30, "bgm_volume": -1e30, "slowmo_mode": 1e30 })
	_assert(
		is_equal_approx(loaded.shake_strength, 1.0)
		and is_equal_approx(loaded.bgm_volume, 0.0)
		and loaded.slowmo_mode == 2,
		"8: Extreme finite floats clamp cleanly (shake=1.0, bgm=0.0, slowmo=2)"
	)
	loaded.apply_dict({ "slowmo_mode": -1e30 })
	_assert(loaded.slowmo_mode == 0, "8: Negative extreme finite float slowmo_mode clamps to 0")

	# Corrupt JSON with no .bak must fail cleanly returning false
	_cleanup_temp_files()
	var f := FileAccess.open(TEMP_SETTINGS_PATH, FileAccess.WRITE)
	_assert(f != null, "8: Setup writes corrupt JSON file")
	if f != null:
		f.store_string("{corrupt-json!!!")
		f.close()
	var corrupt := SettingsStore.new(TEMP_SETTINGS_PATH)
	_assert(not corrupt.load_from_disk() and corrupt.last_load_error == "CORRUPT", "8: Corrupt JSON without backup returns false with last_load_error='CORRUPT' (got '%s')" % corrupt.last_load_error)
	_cleanup_temp_files()
	for ext: String in ["", ".bak", ".tmp"]:
		_assert(not FileAccess.file_exists(TEMP_SETTINGS_PATH + ext), "8: Temp settings file cleaned up: %s%s" % [TEMP_SETTINGS_PATH, ext])


func _test_section_9_pass2_coalesce_and_hit_flash(data: Dictionary) -> void:
	print("-- Section 9: Pass 2 Damage Coalescing, Sibling Separation & Readable Hit-Flash --")
	var juice := JuiceController.new()
	juice.manual_clock = true
	root.add_child(juice)
	await _wait_frames(1)

	# 9A: Rapid same-target hits within 0.22s coalesce into 1 accumulating popup with punch reset!
	juice.reset_all()
	juice.spawn_damage_popup(101, Vector2(560.0, 290.0), 30, Color("#FFB366"), false, false)
	juice.update_juice(0.08)
	juice.spawn_damage_popup(101, Vector2(562.0, 292.0), 25, Color("#FFB366"), false, false)
	juice.update_juice(0.08)
	juice.spawn_damage_popup(101, Vector2(561.0, 291.0), 45, Color("#FFE28A"), true, true)
	_assert(
		juice._popups.size() == 1
		and int(juice._popups[0].get("dmg_total", 0)) == 100
		and String(juice._popups[0].get("text", "")) == "100!"
		and is_equal_approx(float(juice._popups[0].get("punch_age", 9.0)), 0.0),
		"9A: 3 rapid hits on same enemy coalesce into 1 popup (count=%d, text='%s', total=%d)" % [juice._popups.size(), String(juice._popups[0].get("text", "")) if not juice._popups.is_empty() else "", int(juice._popups[0].get("dmg_total", 0)) if not juice._popups.is_empty() else -1]
	)

	# Hits within 28px screen radius also coalesce even with distinct enemy keys
	juice.spawn_damage_popup(102, Vector2(580.0, 295.0), 20, Color("#FFB366"), false, false)
	_assert(
		juice._popups.size() == 1 and int(juice._popups[0].get("dmg_total", 0)) == 120,
		"9A: Hit within 28px radius merges cleanly into existing popup (count=%d, total=%d)" % [juice._popups.size(), int(juice._popups[0].get("dmg_total", 0)) if not juice._popups.is_empty() else -1]
	)

	# Wait > 0.22s coalesce window -> new hit spawns separate sibling without rect overlap!
	juice.update_juice(0.25)
	juice.spawn_damage_popup(202, Vector2(598.0, 295.0), 55, Color("#FFE28A"), true, false)
	_assert(juice._popups.size() == 2, "9A: Hit after >0.22s on distinct key spawns sibling popup (count=%d)" % juice._popups.size())
	if juice._popups.size() == 2:
		var r0 := juice._estimate_popup_rect(Vector2(juice._popups[0]["pos"]), String(juice._popups[0]["text"]), float(juice._popups[0]["scale"]))
		var r1 := juice._estimate_popup_rect(Vector2(juice._popups[1]["pos"]), String(juice._popups[1]["text"]), float(juice._popups[1]["scale"]))
		_assert(not r0.intersects(r1), "9A: Sibling damage popups separate with ZERO rect overlap (r0=%s r1=%s)" % [str(r0), str(r1)])

	# 9B: Distinct nearby targets (>28px apart) spawned simultaneously separate cleanly with zero rect overlap
	juice.reset_all()
	for i in range(4):
		juice.spawn_damage_popup(300 + i, Vector2(600.0 + float(i) * 32.0, 300.0), 20 + i * 10, Color("#FFB366"), false, false)
	var overlap_hits := 0
	for i in range(juice._popups.size()):
		var ri := juice._estimate_popup_rect(Vector2(juice._popups[i]["pos"]), String(juice._popups[i]["text"]), float(juice._popups[i]["scale"]))
		for j in range(i + 1, juice._popups.size()):
			var rj := juice._estimate_popup_rect(Vector2(juice._popups[j]["pos"]), String(juice._popups[j]["text"]), float(juice._popups[j]["scale"]))
			if ri.intersects(rj):
				overlap_hits += 1
	_assert(juice._popups.size() == 4 and overlap_hits == 0, "9B: 4 nearby sibling damage popups separate with zero rect overlap (overlaps=%d)" % overlap_hits)
	_safe_remove_and_free(juice)

	# 9C: Hit-flash intensity strictly capped (<= 0.46 std, <= 0.58 crit/OC) and decays cleanly to 0.0
	var sim := SimEngine.new()
	sim.init_with_data(data, 9090)
	sim.wave_index = 5
	sim._spawn_enemy("anchor_brute")
	var boss_id := int(sim.enemies.back()["id"])
	sim._spawn_enemy("crawler")
	var crawler_id := int(sim.enemies.back()["id"])

	var dio := BoardDiorama.new()
	dio.sim = sim
	root.add_child(dio)
	await _wait_frames(1)

	dio.notify_enemy_hit(boss_id, Vector2(1.0, 0.0), true, "PYRO")
	dio.notify_enemy_hit(crawler_id, Vector2(-1.0, 0.0), false, "VOLT")
	dio.tick_visuals(0.0)
	var bn := dio._voxel_nodes.get("enemy_%d" % boss_id) as VoxelStackNode
	var cn := dio._voxel_nodes.get("enemy_%d" % crawler_id) as VoxelStackNode
	_assert(
		bn != null and cn != null
		and bn._c_flash > 0.0 and bn._c_flash <= 0.58
		and cn._c_flash > 0.0 and cn._c_flash <= 0.46
		and not bn._c_flash_col.is_equal_approx(cn._c_flash_col),
		"9C: Hit-flash capped & element-tinted (boss=%.2f<=0.58, crawler=%.2f<=0.46)" % [bn._c_flash if bn != null else -1.0, cn._c_flash if cn != null else -1.0]
	)
	for _s in range(5):
		dio.tick_visuals(0.02)
	_assert(
		bn != null and cn != null
		and is_equal_approx(bn._c_flash, 0.0) and is_equal_approx(cn._c_flash, 0.0)
		and dio._enemy_hit_flashes.is_empty(),
		"9C: Hit-flash decays cleanly to 0.0 after 0.10s (>0.07s decay)"
	)

	# 9D: Translucent death ghost alpha capped <= 0.62 & concurrent white tile bursts capped
	dio.notify_enemy_death(crawler_id, 2.0, 2.0, Color.WHITE, false)
	dio.tick_visuals(0.0)
	var gn := dio._voxel_nodes.get("death_ghost_0") as VoxelStackNode
	_assert(gn != null and gn._c_opacity > 0.0 and gn._c_opacity <= 0.62, "9D: Death ghost opacity capped <= 0.62 (got %.2f)" % (gn._c_opacity if gn != null else -1.0))

	dio._phys_particles.clear()
	dio._tile_burst_counts.clear()
	for _b in range(6):
		dio.spawn_physical_burst(Vector2(200.0, 100.0), 2.0, Color.WHITE, 4, 20.0, 20.0, 2, 0.4)
	_assert(dio._phys_particles.size() == 4 * BoardDiorama.MAX_BURSTS_PER_TILE_WINDOW, "9D: Concurrent white tile bursts capped to %d (particles=%d)" % [BoardDiorama.MAX_BURSTS_PER_TILE_WINDOW, dio._phys_particles.size()])

	# 9E: VoxelStackNode clamps rogue hit_flash > 0.58 defensively
	if bn != null:
		bn.update_state(Vector2.ZERO, 0, 0.0, 1.0, Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, 1.0)
		_assert(bn._c_flash <= 0.58, "9E: VoxelStackNode defensively clamps hit_flash 1.0 -> %.2f (<= 0.58)" % bn._c_flash)

	_safe_remove_and_free(dio)


func _test_section_10_pass5_prewarm_and_cutin_nudge(main_game_scene: PackedScene) -> void:
	print("-- Section 10: Pass 5 Startup Shader Pre-Warm & Cut-In Popup Stagger --")

	# 10A: MainGame startup shader pre-warm renders 5 tiny 2x2 ColorRects for 2 frames then cleanly queue_frees them
	var mg := main_game_scene.instantiate()
	root.add_child(mg)
	var pw_node := mg.get_node_or_null("ShaderPrewarmContainer") as Control
	var exp_pw: int = mg.PREWARM_SHADER_PATHS.size()
	var pw_valid := pw_node != null and pw_node.get_child_count() == exp_pw and pw_node.mouse_filter == Control.MOUSE_FILTER_IGNORE
	if pw_valid:
		for ch in pw_node.get_children():
			if not (ch is ColorRect):
				pw_valid = false
				break
			var cr := ch as ColorRect
			if cr.size != Vector2(2.0, 2.0) or cr.mouse_filter != Control.MOUSE_FILTER_IGNORE or cr.material == null:
				pw_valid = false
				break
	_assert(pw_valid, "10A: MainGame creates ShaderPrewarmContainer with %d tiny 2x2 MOUSE_FILTER_IGNORE ColorRects on _ready()" % exp_pw)

	await _wait_frames(4)
	_assert(
		bool(mg.call("is_shader_prewarm_done")) and mg.get_node_or_null("ShaderPrewarmContainer") == null,
		"10A: ShaderPrewarmContainer cleanly queue_frees after 2 frames with zero leaks"
	)
	_safe_remove_and_free(mg)
	await _wait_frames(1)

	# 10B: nudge_popups_clear_of_rects checks ALL exclusion rects (ribbon + portrait) & staggers sibling popups
	var juice := JuiceController.new()
	juice.manual_clock = true
	root.add_child(juice)
	await _wait_frames(1)

	# Spawn two combat damage popups at nearly identical X inside the Cut-In ribbon zone
	juice.spawn_damage_popup(901, Vector2(640.0, 220.0), 215, Color("#FFE28A"), true, true)
	juice.spawn_damage_popup(902, Vector2(656.0, 255.0), 63, Color("#FFE28A"), true, false)
	_assert(juice._popups.size() == 2, "10B: Two distinct combat damage popups spawned inside Cut-In zone (count=%d)" % juice._popups.size())

	var ribbon_rect := Rect2(0.0, 178.0, 1280.0, 126.0)
	var portrait_rect := Rect2(520.0, 128.0, 240.0, 260.0)
	var cutin_rects: Array[Rect2] = [ribbon_rect, portrait_rect]
	juice.nudge_popups_clear_of_rects(cutin_rects)

	if juice._popups.size() == 2:
		var p0 := juice._popups[0]
		var p1 := juice._popups[1]
		var r0 := juice._estimate_popup_rect(Vector2(p0["pos"]), String(p0["text"]), float(p0["scale"]) * JuiceController.DAMAGE_PUNCH_PEAK_SCALE)
		var r1 := juice._estimate_popup_rect(Vector2(p1["pos"]), String(p1["text"]), float(p1["scale"]) * JuiceController.DAMAGE_PUNCH_PEAK_SCALE)
		var clear_ex := not r0.intersects(ribbon_rect) and not r0.intersects(portrait_rect) and not r1.intersects(ribbon_rect) and not r1.intersects(portrait_rect)
		var clear_sib := not r0.intersects(r1)
		_assert(clear_ex, "10B: Both nudged popups clear BOTH Cut-In ribbon & portrait rects (r0=%s r1=%s)" % [str(r0), str(r1)])
		_assert(clear_sib, "10B: Nudged sibling popups stagger with ZERO rect overlap (r0=%s r1=%s)" % [str(r0), str(r1)])

	_safe_remove_and_free(juice)
