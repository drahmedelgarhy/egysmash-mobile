extends SceneTree
## Headless verification suite for EGYSMASH AudioSFX & VfxSpawner (Godot 4.8).

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		printerr("FAIL: %s" % label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== EGYSMASH AUDIO SFX & 3D VFX TEST SUITE ===")

	var audio_script: GDScript = load("res://scripts/autoload/audio_sfx.gd") as GDScript
	var vfx_script: GDScript = load("res://scripts/arcade/vfx_spawner.gd") as GDScript
	_assert(audio_script != null and vfx_script != null, "Scripts load cleanly without errors")
	if audio_script == null or vfx_script == null:
		print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
		quit(1)
		return

	# Ensure a temporary GameState node exists for mute & quality-profile verification (no disk writes).
	var created_gs: bool = false
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script: GDScript = load("res://scripts/autoload/game_state.gd") as GDScript
		if gs_script != null:
			gs = gs_script.new()
			gs.name = "GameState"
			root.add_child(gs)
			created_gs = true

	# 1. Instantiate AudioSFX and verify lazy startup (only ui_click pre-synthesized in _ready).
	var audio: Node = audio_script.new()
	audio.name = "AudioSFX"
	root.add_child(audio)

	var expected_sounds: Array[String] = [
		"cannon_fire",
		"glass_shatter",
		"wood_hit",
		"stone_hit",
		"metal_clang",
		"tnt_blast",
		"object_fall",
		"ball_whoosh",
		"coin_ding",
		"ui_click",
		"victory_fanfare",
		"defeat_tone",
	]
	var registered: PackedStringArray = audio.call("get_registered_sounds")
	_assert(registered.size() == 12, "AudioSFX registers exactly 12 sounds (got: %d)" % registered.size())
	_assert(int(audio.call("get_pool_size")) == 8, "AudioSFX allocates 8-voice AudioStreamPlayer pool")

	var streams_at_boot: Dictionary = audio.get("_streams") as Dictionary
	var lazy_boot_ok: bool = streams_at_boot.has("ui_click") and streams_at_boot.size() < 12
	_assert(lazy_boot_ok, "AudioSFX lazy startup synthesizes ui_click first and defers remaining clips (boot_streams=%d)" % streams_at_boot.size())

	# On-demand synthesis via get_stream()
	var on_demand_stone: AudioStreamWAV = audio.call("get_stream", "stone_hit") as AudioStreamWAV
	_assert(on_demand_stone != null and on_demand_stone.data.size() > 1000,
		"AudioSFX.get_stream('stone_hit') synthesizes clip on-demand")

	# warm_all() completes remaining clips synchronously
	audio.call("warm_all")
	var streams_warmed: Dictionary = audio.get("_streams") as Dictionary
	_assert(streams_warmed.size() == 12, "AudioSFX.warm_all() ensures all 12 streams are cached (got=%d)" % streams_warmed.size())

	var all_pcm_ok: bool = true
	var pcm_summary: PackedStringArray = PackedStringArray()
	for sfx_name: String in expected_sounds:
		var wav: AudioStreamWAV = audio.call("get_stream", sfx_name) as AudioStreamWAV
		if wav == null:
			all_pcm_ok = false
			printerr("Missing stream: %s" % sfx_name)
			continue
		var data_len: int = wav.data.size()
		var peak: int = 0
		for b: int in range(0, data_len - 1, 2):
			var sample_val: int = abs(wav.data.decode_s16(b))
			if sample_val > peak:
				peak = sample_val
		var fmt_ok: bool = (
			wav.format == AudioStreamWAV.FORMAT_16_BITS
			and wav.mix_rate == 22050
			and not wav.stereo
			and data_len > 1000
			and peak > 5000
		)
		if not fmt_ok:
			all_pcm_ok = false
			printerr("Bad PCM for %s: size=%d rate=%d fmt=%d stereo=%s peak=%d" % [
				sfx_name, data_len, wav.mix_rate, wav.format, str(wav.stereo), peak
			])
		pcm_summary.append("%s=%dB" % [sfx_name, data_len])
	_assert(all_pcm_ok, "All 12 AudioStreamWAV clips are 16-bit 22050Hz mono with data.size() > 1000 (%s)" % ", ".join(pcm_summary))

	# 2. Verify aliases (ui_tap, ui_purchase), cooldown throttling, polyphonic playback, and mute respect.
	var last_ms_map: Dictionary = audio.get("_last_play_ms") as Dictionary
	last_ms_map.clear()

	var idx_before_tap: int = int(audio.get("_next_player_idx"))
	audio.call("play", "ui_tap", 0.0, -6.0)
	var idx_after_tap: int = int(audio.get("_next_player_idx"))
	var tap_throttled_idx: int = int(audio.get("_next_player_idx"))
	audio.call("play", "ui_tap", 0.0, -6.0) # within 35ms cooldown
	var idx_after_throttled_tap: int = int(audio.get("_next_player_idx"))

	audio.call("play", "ui_purchase", 0.0, -4.0)
	var idx_after_purchase: int = int(audio.get("_next_player_idx"))
	_assert(
		idx_after_tap != idx_before_tap
		and idx_after_throttled_tap == tap_throttled_idx
		and idx_after_purchase != idx_after_throttled_tap
		and last_ms_map.has("ui_click")
		and last_ms_map.has("coin_ding"),
		"AudioSFX resolves aliases (ui_tap->ui_click, ui_purchase->coin_ding) and enforces cooldown throttling"
	)

	last_ms_map.clear()
	for sfx_name: String in expected_sounds:
		audio.call("play", sfx_name)
	audio.call("play", "nonexistent_sound")
	if gs != null:
		gs.set("muted", true)
		var idx_muted_before: int = int(audio.get("_next_player_idx"))
		audio.call("play", "cannon_fire")
		var idx_muted_after: int = int(audio.get("_next_player_idx"))
		_assert(idx_muted_before == idx_muted_after, "AudioSFX respects GameState.muted == true")
		gs.set("muted", false)
	await process_frame

	# 3. Instantiate VfxSpawner (true 96-slot object pool) and verify capacity + zero runtime allocs.
	if gs != null:
		gs.set("quality_profile", "quality")
	var vfx: Node3D = vfx_script.new() as Node3D
	vfx.name = "VfxSpawner"
	root.add_child(vfx)
	await process_frame

	_assert(
		int(vfx.call("get_pool_capacity")) == 96
		and vfx.get_child_count() == 96
		and int(vfx.call("get_runtime_allocations")) == 0,
		"VfxSpawner pre-allocates 96 pooled children with 0 runtime allocations"
	)

	# 4. Verify all 4 spawn APIs under "quality" profile (1.0x multiplier) + critical VFX tracking.
	vfx.call("spawn_shatter", Vector3(0.0, 1.0, 0.0), Color(0.25, 0.85, 1.0), true)
	var after_glass: int = int(vfx.call("get_active_count"))
	_assert(after_glass == 10, "spawn_shatter(glass) activates 10 shards in quality mode (got: %d)" % after_glass)

	vfx.call("spawn_shatter", Vector3(1.0, 1.0, 0.0), Color(0.72, 0.45, 0.22), false)
	var after_wood: int = int(vfx.call("get_active_count"))
	_assert(after_wood == 18, "spawn_shatter(wood) adds 8 splinters (total: %d)" % after_wood)

	vfx.call("spawn_metal_sparks", Vector3(-1.0, 1.2, 0.0))
	var after_sparks: int = int(vfx.call("get_active_count"))
	_assert(after_sparks == 28, "spawn_metal_sparks adds 10 golden sparks (total: %d)" % after_sparks)

	vfx.call("spawn_tnt_explosion", Vector3(0.0, 1.5, -1.0), 1.6)
	var after_tnt: int = int(vfx.call("get_active_count"))
	var crit_right_after: bool = bool(vfx.call("has_active_critical_vfx"))
	_assert(after_tnt == 36 and crit_right_after,
		"spawn_tnt_explosion adds core + ring + 6 puffs (total=%d) and marks critical VFX active" % after_tnt)

	vfx.call("spawn_victory_confetti", Vector3(0.0, 2.0, 0.0))
	var after_confetti: int = int(vfx.call("get_active_count"))
	_assert(after_confetti == 64, "spawn_victory_confetti adds 28 confetti cards (total: %d)" % after_confetti)

	# Simulate until all spawned VFX expire; active drops to 0 while pool children remain 96.
	for _tick: int in range(60):
		vfx._process(0.05)
	await process_frame
	_assert(
		int(vfx.call("get_active_count")) == 0
		and not bool(vfx.call("has_active_critical_vfx"))
		and vfx.get_child_count() == 96
		and int(vfx.call("get_runtime_allocations")) == 0,
		"Expired VFX deactivate cleanly (active=0, critical=false, pooled_children=96, runtime_allocs=0)"
	)

	# Verify has_active_critical_vfx() in isolation for spawn_tnt_explosion
	vfx.call("spawn_tnt_explosion", Vector3(0.0, 1.0, 0.0), 1.6)
	var crit_isolated_on: bool = bool(vfx.call("has_active_critical_vfx"))
	for _tick: int in range(25):
		vfx._process(0.05) # 1.25s > 0.78s max TNT lifetime & 0.65s critical cap
	var crit_isolated_off: bool = not bool(vfx.call("has_active_critical_vfx"))
	_assert(crit_isolated_on and crit_isolated_off and int(vfx.call("get_active_count")) == 0,
		"has_active_critical_vfx() is true right after TNT explosion and false after expiry")

	# 5. Explicitly test all 3 VFX quality budgets: performance (48), balanced (76), quality (96).
	var budget_cases := [
		{"profile": "performance", "cap": 48},
		{"profile": "balanced", "cap": 76},
		{"profile": "quality", "cap": 96},
	]
	for bc: Dictionary in budget_cases:
		var prof: String = str(bc["profile"])
		var expected_cap: int = int(bc["cap"])
		if gs != null:
			gs.set("quality_profile", prof)
		vfx.call("clear_all")
		for _b: int in range(8):
			vfx.call("spawn_victory_confetti", Vector3(0.0, 1.5, 0.0))
		var active_cap: int = int(vfx.call("get_active_count"))
		_assert(
			active_cap == expected_cap
			and vfx.get_child_count() == 96
			and int(vfx.call("get_runtime_allocations")) == 0,
			"VfxSpawner budget '%s' caps active at %d (got=%d, pool=%d, allocs=%d)" % [
				prof, expected_cap, active_cap, vfx.get_child_count(), int(vfx.call("get_runtime_allocations"))
			]
		)
		for _tick: int in range(60):
			vfx._process(0.05)

	_assert(
		int(vfx.call("get_active_count")) == 0
		and vfx.get_child_count() == 96
		and int(vfx.call("get_runtime_allocations")) == 0,
		"Post-cap bursts deactivate cleanly with 0 runtime allocations"
	)

	# Clean up all voices and temporary nodes to achieve 0 ObjectDB leaks at exit
	var pool: Array = audio.get("_pool") as Array
	for p_var: Variant in pool:
		if p_var is AudioStreamPlayer and is_instance_valid(p_var):
			var player: AudioStreamPlayer = p_var as AudioStreamPlayer
			player.stop()
			player.stream = null
			player.queue_free()
	await create_timer(0.6).timeout
	vfx.call("clear_all")
	audio.queue_free()
	vfx.queue_free()
	if created_gs and gs != null and is_instance_valid(gs):
		gs.queue_free()
	await process_frame
	await process_frame

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
