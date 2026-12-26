extends Node
## Procedural 16-bit PCM Audio SFX Engine for EGYSMASH Mobile (Godot 4.8).
## Synthesizes crisp offline sound effects at startup with zero external audio assets
## and plays them through a polyphonic pool of 8 AudioStreamPlayer voices.

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 8

const SFX_COOLDOWN_MS := {
	"glass_shatter": 65,
	"wood_hit": 55,
	"stone_hit": 60,
	"metal_clang": 70,
	"tnt_blast": 95,
	"object_fall": 80,
	"ball_whoosh": 70,
	"coin_ding": 50,
	"ui_click": 35,
}

var _generators: Dictionary = {}
var _streams: Dictionary = {}
var _warm_queue: Array[String] = []
var _last_play_ms: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _initialized: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_ensure_initialized()


func _process(_delta: float) -> void:
	while not _warm_queue.is_empty():
		var next_name: String = _warm_queue.pop_front()
		if not _streams.has(next_name):
			_synthesize_clip(next_name)
			break
	if _warm_queue.is_empty():
		set_process(false)


func _exit_tree() -> void:
	set_process(false)
	for player: AudioStreamPlayer in _pool:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	_pool.clear()
	_streams.clear()
	_generators.clear()
	_warm_queue.clear()
	_last_play_ms.clear()
	_initialized = false


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_rng.seed = 0xE675A541
	_register_generators()
	_build_pool()
	# Synthesize only ui_click immediately to keep _ready() < 2ms.
	_synthesize_clip("ui_click")
	_warm_queue.clear()
	for key: Variant in _generators.keys():
		var clip_name: String = str(key)
		if clip_name != "ui_click":
			_warm_queue.append(clip_name)
	set_process(not _warm_queue.is_empty())


func _build_pool() -> void:
	for _i: int in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_pool.append(player)


func _register_generators() -> void:
	_generators = {
		"cannon_fire": Callable(self, "_synth_cannon_fire"),
		"glass_shatter": Callable(self, "_synth_glass_shatter"),
		"wood_hit": Callable(self, "_synth_wood_hit"),
		"stone_hit": Callable(self, "_synth_stone_hit"),
		"metal_clang": Callable(self, "_synth_metal_clang"),
		"tnt_blast": Callable(self, "_synth_tnt_blast"),
		"object_fall": Callable(self, "_synth_object_fall"),
		"ball_whoosh": Callable(self, "_synth_ball_whoosh"),
		"coin_ding": Callable(self, "_synth_coin_ding"),
		"ui_click": Callable(self, "_synth_ui_click"),
		"victory_fanfare": Callable(self, "_synth_victory_fanfare"),
		"defeat_tone": Callable(self, "_synth_defeat_tone"),
	}


func _synthesize_clip(sfx_name: String) -> AudioStreamWAV:
	if _streams.has(sfx_name):
		return _streams[sfx_name] as AudioStreamWAV
	if not _generators.has(sfx_name):
		return null
	var gen: Callable = _generators[sfx_name] as Callable
	if not gen.is_valid():
		return null
	var wav: AudioStreamWAV = gen.call() as AudioStreamWAV
	if wav != null:
		_streams[sfx_name] = wav
	return wav


func warm_all() -> void:
	_ensure_initialized()
	for key: Variant in _generators.keys():
		var clip_name: String = str(key)
		if not _streams.has(clip_name):
			_synthesize_clip(clip_name)
	_warm_queue.clear()
	set_process(false)


func get_registered_sounds() -> PackedStringArray:
	_ensure_initialized()
	var names := PackedStringArray()
	for key: Variant in _generators.keys():
		names.append(str(key))
	return names


func get_stream(sfx_name: String) -> AudioStreamWAV:
	_ensure_initialized()
	var raw: Variant = _streams.get(sfx_name, null)
	if raw is AudioStreamWAV:
		return raw as AudioStreamWAV
	if _generators.has(sfx_name):
		return _synthesize_clip(sfx_name)
	return null


func get_pool_size() -> int:
	_ensure_initialized()
	return _pool.size()


const SFX_ALIASES := {
	"ui_tap": "ui_click",
	"ui_tab": "ui_click",
	"ui_play": "ui_click",
	"ui_reward": "coin_ding",
	"ui_purchase": "coin_ding",
	"ui_upgrade": "coin_ding",
	"ui_wheel": "victory_fanfare",
}


func play(sfx_name: String, pitch_jitter: float = 0.08, volume_db: float = -4.0) -> void:
	_ensure_initialized()
	if _is_muted():
		return
	var resolved_name: String = str(SFX_ALIASES.get(sfx_name, sfx_name))
	if not _generators.has(resolved_name):
		return
	var cooldown_ms: int = int(SFX_COOLDOWN_MS.get(resolved_name, 0))
	var now_ms: int = Time.get_ticks_msec()
	if cooldown_ms > 0 and _last_play_ms.has(resolved_name):
		if now_ms - int(_last_play_ms[resolved_name]) < cooldown_ms:
			return
	var stream: AudioStreamWAV = get_stream(resolved_name)
	if stream == null or _pool.is_empty():
		return
	var player: AudioStreamPlayer = _acquire_player()
	if player == null:
		return
	_last_play_ms[resolved_name] = now_ms
	player.stream = stream
	if pitch_jitter > 0.0:
		player.pitch_scale = maxf(0.5, 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter))
	else:
		player.pitch_scale = 1.0
	player.volume_db = clampf(volume_db, -60.0, 6.0)
	if player.is_inside_tree():
		player.play()


func _acquire_player() -> AudioStreamPlayer:
	var count: int = _pool.size()
	for offset: int in range(count):
		var idx: int = (_next_player_idx + offset) % count
		var candidate: AudioStreamPlayer = _pool[idx]
		if is_instance_valid(candidate) and not candidate.playing:
			_next_player_idx = (idx + 1) % count
			return candidate
	var fallback: AudioStreamPlayer = _pool[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % count
	return fallback


func _is_muted() -> bool:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		var muted_val: Variant = gs.get("muted")
		if typeof(muted_val) == TYPE_BOOL and bool(muted_val):
			return true
	return false


func _samples_to_wav(samples: PackedFloat32Array, target_peak: float = 0.88) -> AudioStreamWAV:
	var count: int = samples.size()
	var peak: float = 0.0
	for i: int in range(count):
		var a: float = absf(samples[i])
		if a > peak:
			peak = a

	var gain: float = (target_peak / peak) if peak > 0.0001 else 1.0
	var fade_in: int = mini(count, int(round(float(SAMPLE_RATE) * 0.002)))
	var fade_out: int = mini(count, int(round(float(SAMPLE_RATE) * 0.006)))

	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i: int in range(count):
		var s: float = samples[i] * gain
		if i < fade_in and fade_in > 0:
			s *= float(i) / float(fade_in)
		var rem: int = count - 1 - i
		if rem < fade_out and fade_out > 0:
			s *= float(rem) / float(fade_out)
		var pcm: int = clampi(int(round(s * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = bytes
	return wav


func _synth_cannon_fire() -> AudioStreamWAV:
	# 180ms punchy low-frequency thump + short air whoosh
	var count: int = int(round(float(SAMPLE_RATE) * 0.180))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var lp_noise: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var thump_freq: float = 42.0 + 148.0 * exp(-t * 28.0)
		phase += TAU * thump_freq / float(SAMPLE_RATE)
		var thump_env: float = exp(-t * 21.0)
		var thump: float = (sin(phase) + 0.24 * sin(phase * 2.0) * exp(-t * 32.0)) * thump_env

		var white: float = _rng.randf_range(-1.0, 1.0)
		var cutoff: float = 0.06 + 0.34 * exp(-t * 16.0)
		lp_noise += (white - lp_noise) * cutoff
		var whoosh_env: float = minf(1.0, t / 0.005) * exp(-t * 24.0)
		var whoosh: float = lp_noise * whoosh_env * 0.72

		var click: float = white * exp(-t * 260.0) * 0.22
		samples[i] = tanh((thump + whoosh + click) * 1.35)
	return _samples_to_wav(samples, 0.90)


func _synth_glass_shatter() -> AudioStreamWAV:
	# 240ms crystalline multi-harmonic tinkle + sparkle noise burst
	var count: int = int(round(float(SAMPLE_RATE) * 0.240))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var freqs: PackedFloat32Array = PackedFloat32Array([2480.0, 3195.0, 4140.0, 5280.0, 6610.0, 7920.0])
	var onsets: PackedFloat32Array = PackedFloat32Array([0.000, 0.011, 0.025, 0.041, 0.064, 0.088])
	var decays: PackedFloat32Array = PackedFloat32Array([19.0, 23.0, 27.0, 31.0, 36.0, 40.0])
	var amps: PackedFloat32Array = PackedFloat32Array([0.34, 0.30, 0.27, 0.24, 0.20, 0.16])

	var prev_white: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var val: float = 0.0
		for p: int in range(freqs.size()):
			var local_t: float = t - onsets[p]
			if local_t >= 0.0:
				var f: float = freqs[p]
				var env: float = minf(1.0, local_t / 0.0015) * exp(-local_t * decays[p])
				val += sin(TAU * f * local_t) * env * amps[p]

		var white: float = _rng.randf_range(-1.0, 1.0)
		var hp_noise: float = (white - prev_white) * 0.55
		prev_white = white
		var burst_env: float = exp(-t * 25.0) + 0.38 * exp(-maxf(0.0, t - 0.045) * 42.0) * (1.0 if t >= 0.045 else 0.0)
		val += hp_noise * burst_env * 0.52
		samples[i] = tanh(val * 1.15)
	return _samples_to_wav(samples, 0.85)


func _synth_wood_hit() -> AudioStreamWAV:
	# 120ms warm woody resonant knock
	var count: int = int(round(float(SAMPLE_RATE) * 0.120))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var lp_noise: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var base_f: float = 225.0 + 78.0 * exp(-t * 70.0)
		phase += TAU * base_f / float(SAMPLE_RATE)
		var body: float = sin(phase) * exp(-t * 36.0)
		var hollow: float = sin(TAU * 498.0 * t) * exp(-t * 52.0) * 0.45
		var rim: float = sin(TAU * 830.0 * t) * exp(-t * 78.0) * 0.26

		var white: float = _rng.randf_range(-1.0, 1.0)
		lp_noise += (white - lp_noise) * 0.30
		var knock: float = lp_noise * exp(-t * 140.0) * 0.55
		samples[i] = tanh((body + hollow + rim + knock) * 1.25)
	return _samples_to_wav(samples, 0.86)


func _synth_metal_clang() -> AudioStreamWAV:
	# 220ms metallic bronze shield ring
	var count: int = int(round(float(SAMPLE_RATE) * 0.220))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var ratios: PackedFloat32Array = PackedFloat32Array([1.0, 1.585, 2.13, 2.74, 3.41, 4.19])
	var amps: PackedFloat32Array = PackedFloat32Array([0.42, 0.32, 0.24, 0.19, 0.14, 0.10])
	var decays: PackedFloat32Array = PackedFloat32Array([11.5, 14.5, 18.0, 22.0, 28.0, 35.0])
	var base_freq: float = 465.0

	var prev_white: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var val: float = 0.0
		var shimmer: float = 0.88 + 0.12 * sin(TAU * 18.0 * t)
		for p: int in range(ratios.size()):
			var f: float = base_freq * ratios[p]
			var env: float = exp(-t * decays[p])
			val += sin(TAU * f * t) * env * amps[p] * shimmer

		var white: float = _rng.randf_range(-1.0, 1.0)
		var ping_noise: float = (white - prev_white) * 0.45
		prev_white = white
		val += ping_noise * exp(-t * 170.0) * 0.42
		samples[i] = tanh(val * 1.30)
	return _samples_to_wav(samples, 0.86)


func _synth_tnt_blast() -> AudioStreamWAV:
	# 420ms deep filtered explosion boom + rumble decay
	var count: int = int(round(float(SAMPLE_RATE) * 0.420))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var sub_freq: float = 30.0 + 115.0 * exp(-t * 16.0)
		phase += TAU * sub_freq / float(SAMPLE_RATE)
		var sub: float = sin(phase) * exp(-t * 7.8) * 0.92

		var white: float = _rng.randf_range(-1.0, 1.0)
		var cutoff: float = 0.035 + 0.36 * exp(-t * 9.5)
		lp1 += (white - lp1) * cutoff
		lp2 += (lp1 - lp2) * (cutoff * 0.85)
		var crack: float = white * exp(-t * 75.0) * 0.45
		var rumble_env: float = minf(1.0, t / 0.004) * exp(-t * 6.2)
		var rumble: float = (lp1 * 0.55 + lp2 * 0.85) * rumble_env

		samples[i] = tanh((sub + rumble + crack) * 1.85)
	return _samples_to_wav(samples, 0.92)


func _synth_coin_ding() -> AudioStreamWAV:
	# 190ms dual-tone golden chime (B5 -> E6)
	var count: int = int(round(float(SAMPLE_RATE) * 0.190))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var switch_t: float = 0.062
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var val: float = 0.0
		if t < switch_t:
			var env1: float = minf(1.0, t / 0.002) * exp(-t * 16.0)
			val = (sin(TAU * 987.77 * t) + 0.24 * sin(TAU * 1975.54 * t) + 0.08 * sin(TAU * 2963.31 * t)) * env1
		else:
			var lt: float = t - switch_t
			var tail1: float = exp(-t * 24.0) * 0.28 * sin(TAU * 987.77 * t)
			var env2: float = minf(1.0, lt / 0.002) * exp(-lt * 13.5)
			var tone2: float = (sin(TAU * 1318.51 * lt) + 0.26 * sin(TAU * 2637.02 * lt) + 0.09 * sin(TAU * 3955.53 * lt)) * env2
			val = tail1 + tone2
		samples[i] = val
	return _samples_to_wav(samples, 0.82)


func _synth_ui_click() -> AudioStreamWAV:
	# 65ms crisp soft bubble pop
	var count: int = int(round(float(SAMPLE_RATE) * 0.065))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var norm_t: float = t / 0.065
		var freq: float = 380.0 + 540.0 * norm_t
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / 0.003) * exp(-t * 68.0)
		samples[i] = (sin(phase) + 0.16 * sin(phase * 2.0)) * env
	return _samples_to_wav(samples, 0.78)


func _synth_victory_fanfare() -> AudioStreamWAV:
	# 550ms bright C-major arpeggio chord (C5, E5, G5, C6)
	var count: int = int(round(float(SAMPLE_RATE) * 0.550))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var notes: PackedFloat32Array = PackedFloat32Array([523.25, 659.25, 783.99, 1046.50])
	var starts: PackedFloat32Array = PackedFloat32Array([0.000, 0.085, 0.170, 0.255])
	var weights: PackedFloat32Array = PackedFloat32Array([0.34, 0.32, 0.34, 0.42])

	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var val: float = 0.0
		for n: int in range(notes.size()):
			var lt: float = t - starts[n]
			if lt >= 0.0:
				var f: float = notes[n]
				var decay_rate: float = 4.6 if n == 3 else 5.2
				var env: float = minf(1.0, lt / 0.008) * exp(-lt * decay_rate)
				var tone: float = (
					sin(TAU * f * lt)
					+ 0.22 * sin(TAU * f * 2.0 * lt) * exp(-lt * 4.0)
					+ 0.09 * sin(TAU * f * 3.0 * lt) * exp(-lt * 7.0)
				)
				val += tone * env * weights[n]
		samples[i] = tanh(val * 1.10)
	return _samples_to_wav(samples, 0.88)


func _synth_defeat_tone() -> AudioStreamWAV:
	# 360ms gentle descending 2-note sigh (G4 -> Eb4 with soft glide)
	var count: int = int(round(float(SAMPLE_RATE) * 0.360))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var freq: float = 392.0
		if t >= 0.155:
			var glide: float = minf(1.0, (t - 0.155) / 0.045)
			var sigh_drop: float = maxf(0.0, t - 0.210) * 65.0
			freq = lerpf(392.0, 311.13, glide) - sigh_drop
		phase += TAU * maxf(180.0, freq) / float(SAMPLE_RATE)
		var env: float = minf(1.0, t / 0.014) * exp(-t * 4.6)
		if t > 0.145 and t < 0.185:
			env *= 0.88 + 0.12 * sin(PI * (t - 0.145) / 0.040)
		samples[i] = (sin(phase) + 0.14 * sin(phase * 2.0) * exp(-t * 6.0)) * env
	return _samples_to_wav(samples, 0.80)


func _synth_stone_hit() -> AudioStreamWAV:
	# 165ms heavy resonant low thud + crisp gravel crackle
	var count: int = int(round(float(SAMPLE_RATE) * 0.165))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var lp_body: float = 0.0
	var prev_white: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var base_f: float = 78.0 + 92.0 * exp(-t * 42.0)
		phase += TAU * base_f / float(SAMPLE_RATE)
		var thud: float = (sin(phase) + 0.30 * sin(phase * 2.15) * exp(-t * 40.0)) * exp(-t * 25.0)
		var slab: float = sin(TAU * 285.0 * t) * exp(-t * 48.0) * 0.28

		var white: float = _rng.randf_range(-1.0, 1.0)
		lp_body += (white - lp_body) * 0.22
		var hp_grit: float = (white - prev_white) * 0.55
		prev_white = white

		var impact_crackle: float = (lp_body * 0.58 + hp_grit * 0.42) * exp(-t * 72.0)
		var pebble1: float = hp_grit * exp(-maxf(0.0, t - 0.032) * 110.0) * (0.34 if t >= 0.032 else 0.0)
		var pebble2: float = hp_grit * exp(-maxf(0.0, t - 0.068) * 125.0) * (0.24 if t >= 0.068 else 0.0)
		samples[i] = tanh((thud + slab + impact_crackle + pebble1 + pebble2) * 1.45)
	return _samples_to_wav(samples, 0.88)


func _synth_object_fall() -> AudioStreamWAV:
	# 260ms subtle descending air-drop / splash whoosh
	var count: int = int(round(float(SAMPLE_RATE) * 0.260))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var lp_noise: float = 0.0
	var prev_lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var norm_t: float = t / 0.260
		var whistle_f: float = lerpf(420.0, 130.0, norm_t * norm_t)
		phase += TAU * whistle_f / float(SAMPLE_RATE)
		var drop_env: float = sin(PI * minf(1.0, norm_t * 1.05)) * exp(-t * 5.2)
		var whistle: float = sin(phase) * drop_env * 0.30

		var white: float = _rng.randf_range(-1.0, 1.0)
		var cutoff: float = 0.42 * (1.0 - 0.72 * norm_t)
		lp_noise += (white - lp_noise) * cutoff
		var air_band: float = lp_noise - prev_lp * 0.45
		prev_lp = lp_noise
		var whoosh: float = air_band * minf(1.0, t / 0.015) * exp(-t * 8.5) * 0.85

		var splash_t: float = t - 0.145
		var splash: float = 0.0
		if splash_t >= 0.0:
			splash = lp_noise * minf(1.0, splash_t / 0.006) * exp(-splash_t * 24.0) * 0.58
		samples[i] = tanh((whistle + whoosh + splash) * 1.25)
	return _samples_to_wav(samples, 0.82)


func _synth_ball_whoosh() -> AudioStreamWAV:
	# 210ms soft airy cannonball launch tail
	var count: int = int(round(float(SAMPLE_RATE) * 0.210))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var norm_t: float = t / 0.210
		var white: float = _rng.randf_range(-1.0, 1.0)
		var cutoff: float = 0.09 + 0.34 * sin(PI * minf(1.0, norm_t))
		lp1 += (white - lp1) * cutoff
		lp2 += (lp1 - lp2) * (cutoff * 0.55)
		var airy: float = lp1 - lp2 * 0.72
		var env: float = minf(1.0, t / 0.018) * pow(maxf(0.0, 1.0 - norm_t), 1.45)
		var core_hum: float = sin(TAU * (190.0 - 95.0 * norm_t) * t) * exp(-t * 16.0) * 0.14
		samples[i] = tanh((airy * env * 1.25) + core_hum)
	return _samples_to_wav(samples, 0.80)

