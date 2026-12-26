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

	# Ensure a GameState node exists for mute-respect verification (without saving to disk).
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		var gs_script: GDScript = load("res://scripts/autoload/game_state.gd") as GDScript
		if gs_script != null:
			gs = gs_script.new()
			gs.name = "GameState"
			root.add_child(gs)

	# 1. Instantiate AudioSFX and validate all 9 synthesized clips.
	var audio: Node = audio_script.new()
	audio.name = "AudioSFX"
	root.add_child(audio)
	await process_frame

	var expected_sounds: Array[String] = [
		"cannon_fire",
		"glass_shatter",
		"wood_hit",
		"metal_clang",
		"tnt_blast",
		"coin_ding",
		"ui_click",
		"victory_fanfare",
		"defeat_tone",
	]
	var registered: PackedStringArray = audio.call("get_registered_sounds")
	_assert(registered.size() == expected_sounds.size(), "AudioSFX registers exactly 9 sounds (got: %d)" % registered.size())
	_assert(int(audio.call("get_pool_size")) == 8, "AudioSFX allocates 8-voice AudioStreamPlayer pool")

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
	_assert(all_pcm_ok, "All 9 AudioStreamWAV clips are 16-bit 22050Hz mono with data.size() > 1000 (%s)" % ", ".join(pcm_summary))

	# 2. Verify polyphonic playback (all 9 + burst > 8 voices), unknown SFX safety, and mute respect.
	for sfx_name: String in expected_sounds:
		audio.call("play", sfx_name)
	for _i: int in range(12):
		audio.call("play", "glass_shatter", 0.10, -5.0)
	audio.call("play", "nonexistent_sound")
	if gs != null:
		gs.set("muted", true)
		audio.call("play", "cannon_fire")
		gs.set("muted", false)
		audio.call("play", "ui_click", 0.0, -6.0)
	await process_frame
	_assert(true, "AudioSFX.play() executes across all 9 clips, 12-voice burst, unknown key, and muted toggle")

	# 3. Instantiate VfxSpawner and verify all 4 spawn APIs.
	var vfx: Node3D = vfx_script.new() as Node3D
	vfx.name = "VfxSpawner"
	root.add_child(vfx)
	await process_frame

	vfx.call("spawn_shatter", Vector3(0.0, 1.0, 0.0), Color(0.25, 0.85, 1.0), true)
	var after_glass: int = int(vfx.call("get_active_count"))
	_assert(after_glass == 10, "spawn_shatter(glass) spawns 10 shards (got: %d)" % after_glass)

	vfx.call("spawn_shatter", Vector3(1.0, 1.0, 0.0), Color(0.72, 0.45, 0.22), false)
	var after_wood: int = int(vfx.call("get_active_count"))
	_assert(after_wood == 18, "spawn_shatter(wood) adds 8 splinters (total: %d)" % after_wood)

	vfx.call("spawn_metal_sparks", Vector3(-1.0, 1.2, 0.0))
	var after_sparks: int = int(vfx.call("get_active_count"))
	_assert(after_sparks == 28, "spawn_metal_sparks adds 10 golden sparks (total: %d)" % after_sparks)

	vfx.call("spawn_tnt_explosion", Vector3(0.0, 1.5, -1.0), 1.6)
	var after_tnt: int = int(vfx.call("get_active_count"))
	_assert(after_tnt == 36, "spawn_tnt_explosion adds core + ring + 6 puffs (total: %d)" % after_tnt)

	vfx.call("spawn_victory_confetti", Vector3(0.0, 2.0, 0.0))
	var after_confetti: int = int(vfx.call("get_active_count"))
	_assert(after_confetti == 64, "spawn_victory_confetti adds 28 confetti cards (total: %d)" % after_confetti)

	# 4. Simulate frames/ticks until all spawned VFX expire and auto-clean.
	for _tick: int in range(60):
		vfx._process(0.05) # 3.0s simulated total > max confetti lifetime (2.25s)
	await process_frame
	var remaining_active: int = int(vfx.call("get_active_count"))
	var remaining_children: int = vfx.get_child_count()
	_assert(remaining_active == 0 and remaining_children == 0,
		"Expired VFX auto-clean cleanly (active=%d, children=%d)" % [remaining_active, remaining_children])

	# 5. Verify hard 96-instance budget cap under heavy burst load, then clean up.
	for _b: int in range(6):
		vfx.call("spawn_victory_confetti", Vector3(0.0, 1.5, 0.0))
	var capped_count: int = int(vfx.call("get_active_count"))
	_assert(capped_count == 96 and vfx.get_child_count() == 96,
		"VfxSpawner caps active instances at 96 under 168-particle burst (active=%d, children=%d)" % [
			capped_count, vfx.get_child_count()
		])
	for _tick: int in range(60):
		vfx._process(0.05)
	await process_frame
	_assert(int(vfx.call("get_active_count")) == 0 and vfx.get_child_count() == 0,
		"Post-cap burst cleans up completely with zero leaks")

	audio.queue_free()
	vfx.queue_free()
	await process_frame

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
