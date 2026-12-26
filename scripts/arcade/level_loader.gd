class_name LevelLoader
extends RefCounted
## Loads the 24 handcrafted balanced levels from res://data/levels_handcrafted.json
## (1:1 export of crown-smash-3d src/arcade/ArcadeLevels.js buildLevel1..24) and
## deterministically synthesizes levels 25+ with a faithful GDScript port of the
## reference 12-archetype generator `generateProceduralLevel(lv)` (mulberry32 PRNG,
## identical seeds => identical layouts to the web build for every level up to 1,000,000).

const LEVELS_PATH := "res://data/levels_handcrafted.json"
const MAX_LEVEL := 1000000
const EPS := 0.0015

const BIOMES := ["oasis", "lagoon", "beach", "alpine", "waterfall"]
const PALETTES := [
	["purple", "pink", "sky", "yellow"],
	["red", "orange", "yellow", "green"],
	["blue", "sky", "purple", "pink"],
	["green", "yellow", "blue", "red"],
]
const J1_SHAPES := ["classic", "wide", "round", "tall"]

const NON_TARGET_KINDS := ["anchorPillar", "fulcrum", "shield", "table", "pillar", "pedestal", "platform"]
const TARGET_KINDS := [
	"can", "coneCan", "colorBox", "colorBeam", "woodBox", "woodBeam", "waveBlock",
	"jamJar", "jarTall", "jarWide", "jarRound", "goldTarget",
]

const JAR_SPECS := {
	"classic": {"h": 0.58, "w": 0.49, "m": 1.15, "kind": "jamJar"},
	"tall": {"h": 1.12, "w": 0.42, "m": 1.45, "kind": "jarTall"},
	"wide": {"h": 0.56, "w": 0.72, "m": 1.50, "kind": "jarWide"},
	"round": {"h": 0.60, "w": 0.62, "m": 1.25, "kind": "jarRound"},
}

static var _cache: Array = []


static func _ensure_loaded() -> void:
	if not _cache.is_empty():
		return
	var file := FileAccess.open(LEVELS_PATH, FileAccess.READ)
	if file == null:
		push_error("LevelLoader: missing %s" % LEVELS_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) == TYPE_ARRAY:
		_cache = parsed


static func get_handcrafted_count() -> int:
	_ensure_loaded()
	return _cache.size()


static func get_level(level_id: int) -> Dictionary:
	_ensure_loaded()
	var lid := clampi(level_id, 1, MAX_LEVEL)
	if lid <= _cache.size():
		return (_cache[lid - 1] as Dictionary).duplicate(true)
	return generate_procedural_level(lid)


# ==================== DETERMINISTIC PRNG (mulberry32, bit-exact with JS) ====================

class Mulberry32:
	extends RefCounted
	var a: int = 0

	func _init(seed: int) -> void:
		a = seed & 0xFFFFFFFF

	static func imul(x: int, y: int) -> int:
		x &= 0xFFFFFFFF
		y &= 0xFFFFFFFF
		var lo := x * (y & 0xFFFF)
		var hi := ((x * (y >> 16)) & 0xFFFF) << 16
		return (lo + hi) & 0xFFFFFFFF

	func next() -> float:
		a = (a + 0x6d2b79f5) & 0xFFFFFFFF
		var t := imul(a ^ (a >> 15), 1 | a)
		t = ((t + imul(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF) ^ t
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0

	func pick(arr: Array) -> Variant:
		return arr[int(floor(next() * arr.size()))]


# ==================== EXACT GEOMETRY PIECE BUILDERS (ArcadeLevels.js) ====================

static func _add_color_box(list: Array, x: float, y_bot: float, z: float, color: String, size: float = 0.52, hp: int = 1) -> void:
	list.append({"kind": "colorBox", "x": x, "y": y_bot + size / 2.0 + EPS, "z": z, "w": size, "h": size, "d": size,
		"color": color, "mass": 1.75 if hp >= 2 else 1.25, "hp": hp})


static func _add_wave_block(list: Array, x: float, y_bot: float, z: float, size: float = 0.58, hp: int = 2) -> void:
	list.append({"kind": "waveBlock", "x": x, "y": y_bot + size / 2.0 + EPS, "z": z, "w": size, "h": size, "d": size,
		"color": "sky", "mass": 2.35, "hp": hp})


static func _add_wood_box(list: Array, x: float, y_bot: float, z: float, size: float = 0.54, variant: String = "w1", hp: int = -1) -> void:
	var real_hp := hp if hp > 0 else (3 if variant == "w3" else 2)
	list.append({"kind": "woodBox", "variant": variant, "x": x, "y": y_bot + size / 2.0 + EPS, "z": z,
		"w": size, "h": size, "d": size, "color": "wood", "mass": 2.4 if variant == "w3" else 1.85, "hp": real_hp})


static func _add_wood_beam(list: Array, x: float, y_bot: float, z: float, len_x: float, h_y: float, d_z: float,
		variant: String = "w1", hp: int = -1, is_seesaw: bool = false, mass: float = -1.0) -> void:
	var real_hp := hp if hp > 0 else (3 if variant == "w3" else 2)
	var m := mass if mass > 0.0 else maxf(1.8, len_x * (1.55 if variant == "w3" else 1.25))
	list.append({"kind": "woodBeam", "variant": variant, "x": x, "y": y_bot + h_y / 2.0 + EPS, "z": z,
		"w": len_x, "h": h_y, "d": d_z, "color": "wood", "mass": m, "hp": real_hp, "isSeesaw": is_seesaw})


static func _add_tnt(list: Array, x: float, y_bot: float, z: float, w: float = 0.50, h: float = 0.56, blast_radius: float = 1.58) -> void:
	list.append({"kind": "tntBarrel", "x": x, "y": y_bot + h / 2.0 + EPS, "z": z, "w": w, "h": h, "d": w,
		"color": "red", "mass": 1.4, "hp": 1, "blastRadius": blast_radius})


static func _add_gold(list: Array, x: float, y_bot: float, z: float, size: float = 0.52, hp: int = 2, bonus: int = 15) -> void:
	list.append({"kind": "goldTarget", "x": x, "y": y_bot + size / 2.0 + EPS, "z": z, "w": size, "h": size, "d": size,
		"color": "yellow", "mass": 1.65, "hp": hp, "bonusCoins": bonus})


static func _add_jar(list: Array, shape: String, x: float, y_bot: float, z: float, color: String, h: float = -1.0, w: float = -1.0) -> void:
	var sp: Dictionary = JAR_SPECS.get(shape, JAR_SPECS["classic"])
	var fh := h if h > 0.0 else float(sp["h"])
	var fw := w if w > 0.0 else float(sp["w"])
	list.append({"kind": str(sp["kind"]), "x": x, "y": y_bot + fh / 2.0 + EPS, "z": z, "w": fw, "h": fh, "d": fw,
		"color": color, "mass": float(sp["m"]), "hp": 1, "breakableGlass": true})


static func _add_anchor_pillar(list: Array, x: float, y_bot: float, z: float, w: float = 0.46, h: float = 1.90, d: float = 0.62) -> void:
	list.append({"kind": "anchorPillar", "x": x, "y": y_bot + h / 2.0, "z": z, "w": w, "h": h, "d": d,
		"isStatic": true, "color": "bronze"})


static func _add_fulcrum(list: Array, x: float, y_bot: float, z: float, w: float = 0.68, h: float = 0.56, d: float = 0.64, top_w: float = 0.22) -> void:
	list.append({"kind": "fulcrum", "x": x, "y": y_bot + h / 2.0, "z": z, "w": w, "topW": top_w, "h": h, "d": d,
		"isStatic": true, "color": "gold"})


static func classify_role(p: Dictionary) -> Dictionary:
	var kind := str(p.get("kind", ""))
	if bool(p.get("isStatic", false)) or kind in NON_TARGET_KINDS:
		return {"role": "obstacle", "isTarget": false}
	if p.get("isDecorative", false) == true or p.get("isTarget", null) == false or kind == "decorative":
		return {"role": "decorative", "isTarget": false}
	if kind == "tntBarrel":
		return {"role": "hazard", "isTarget": false}
	if kind in TARGET_KINDS or p.get("isTarget", null) == true:
		return {"role": "target", "isTarget": true}
	return {"role": "decorative", "isTarget": false}


static func compute_ball_budget(pieces: Array, difficulty: String, level_id: int) -> int:
	var effective_hp := 0
	var count := 0
	var tnt_count := 0
	for p: Dictionary in pieces:
		if bool(p.get("isStatic", false)):
			continue
		count += 1
		effective_hp += maxi(1, int(p.get("hp", 1)))
		if str(p.get("kind", "")) == "tntBarrel":
			tnt_count += 1
	var tier := mini(5, int(floor(float(level_id - 1) / 25.0)) + 1)
	var avg := 1.55 if difficulty == "super_hard" else (1.75 if difficulty == "hard" else 1.95)
	var optimal := maxi(4, int(ceil((float(effective_hp) - float(tnt_count) * 1.4) / avg)))
	var margin := 5 if difficulty == "super_hard" else (6 if difficulty == "hard" else 8)
	var floor_by_count := mini(18, maxi(10, int(ceil(float(count) * 0.45))))
	var raw := maxi(floor_by_count, optimal + margin - int(floor(float(tier) * 0.4)))
	return maxi(12, mini(36, raw))


static func finalize_level(id: int, env: String, difficulty: String, tables: Array, pieces: Array, archetype: String, shields_in: Array) -> Dictionary:
	var anchors: Array = []
	var dynamic: Array = []
	var target_count := 0
	var hazard_count := 0
	for p: Dictionary in pieces:
		if bool(p.get("isStatic", false)):
			var a := p.duplicate()
			a["id"] = "lv%d_a%d" % [id, anchors.size()]
			a["role"] = "obstacle"
			a["isTarget"] = false
			anchors.append(a)
	for p: Dictionary in pieces:
		if bool(p.get("isStatic", false)):
			continue
		var cls := classify_role(p)
		if bool(cls["isTarget"]):
			target_count += 1
		elif str(cls["role"]) == "hazard":
			hazard_count += 1
		var q := p.duplicate()
		q["id"] = "lv%d_p%d" % [id, dynamic.size()]
		q["role"] = cls["role"]
		q["isTarget"] = cls["isTarget"]
		dynamic.append(q)
	var shields: Array = []
	for s: Dictionary in shields_in:
		var sh := s.duplicate()
		sh["id"] = "lv%d_s%d" % [id, shields.size()]
		sh["role"] = "obstacle"
		sh["isTarget"] = false
		shields.append(sh)
	return {
		"id": id,
		"env": env,
		"difficulty": difficulty,
		"archetype": archetype,
		"balls": compute_ball_budget(dynamic, difficulty, id),
		"targetCount": target_count,
		"hazardCount": hazard_count,
		"obstacleCount": anchors.size() + shields.size(),
		"tutorial": false,
		"unlockItem": null,
		"progressStep": ((id - 1) % 3) + 1,
		"procedural": true,
		"tables": tables,
		"anchors": anchors,
		"shields": shields,
		"pieces": dynamic,
	}


# ==================== 12-ARCHETYPE PROCEDURAL GENERATOR (port of generateProceduralLevel) ====================

static func generate_procedural_level(lv: int) -> Dictionary:
	var rng := Mulberry32.new((lv * 2654435761) & 0xFFFFFFFF)
	var is_boss := lv % 10 == 0
	var difficulty := "super_hard" if is_boss else ("hard" if lv % 5 == 0 else "normal")
	var tier := mini(5, int(floor(float(lv - 1) / 30.0)) + 1)
	var env: String = BIOMES[(lv + int(floor(rng.next() * 2.0))) % BIOMES.size()]
	var pal: Array = PALETTES[lv % PALETTES.size()]
	var w_var := "w3" if (tier >= 2 and rng.next() > 0.45) else "w1"
	var crate_hp := 3 if difficulty == "super_hard" else (2 if difficulty == "hard" else (2 if rng.next() > 0.5 else 1))
	var cbox_hp := 2 if difficulty == "super_hard" else 1

	var archetype := 11 if is_boss else ((lv - 25) % 11)
	var pieces: Array = []
	var tables: Array = []
	var shields: Array = []
	var name := "twin_islands"

	match archetype:
		0:
			name = "twin_islands"
			var theme := "crystal" if env == "alpine" else "marble"
			tables = [
				{"x": -1.42, "y": 0.0, "z": 0.0, "w": 1.54, "d": 1.46, "model": "island", "theme": theme},
				{"x": 1.42, "y": 0.0, "z": 0.0, "w": 1.54, "d": 1.46, "model": "island", "theme": theme},
			]
			var si := 0
			for sx: float in [-1.62, 1.62]:
				_add_wood_box(pieces, sx, 0.0, 0.0, 0.52, w_var, crate_hp + 1)
				_add_jar(pieces, str(rng.pick(["wide", "round"])), sx, 0.52 + EPS, 0.0, pal[si % pal.size()], 0.54, 0.58)
				_add_jar(pieces, "tall", sx, 1.06 + EPS * 2.0, 0.0, pal[(si + 2) % pal.size()], 0.98, 0.42)
				si += 1
			_add_wood_beam(pieces, 0.0, 0.0, 0.0, 1.98, 0.28, 0.52, w_var, crate_hp + 1)
			var y_b := 0.28 + EPS
			_add_jar(pieces, "classic", -0.64, y_b, 0.0, pal[0], 0.54, 0.46)
			_add_tnt(pieces, 0.0, y_b, 0.0, 0.50, 0.54, 1.28)
			_add_jar(pieces, "classic", 0.64, y_b, 0.0, pal[1], 0.54, 0.46)
			_add_gold(pieces, 0.0, y_b + 0.54 + EPS, 0.0, 0.50, 2, 15)
		1:
			name = "seesaw_lever"
			tables = [{"x": 0.0, "y": 0.0, "z": 0.0, "w": 4.25, "d": 1.54, "model": str(rng.pick(["t4", "t1", "t2"]))}]
			_add_fulcrum(pieces, 0.0, 0.0, 0.0, 0.68, 0.56, 0.64, 0.22)
			_add_tnt(pieces, -1.20, 0.0, 0.0, 0.46, 0.48, 1.28)
			_add_tnt(pieces, 1.20, 0.0, 0.0, 0.46, 0.48, 1.28)
			var y_b := 0.56 + EPS
			_add_wood_beam(pieces, 0.0, y_b, 0.0, 3.16, 0.24, 0.54, "w3", 3, true, 3.3)
			var y2 := y_b + 0.24 + EPS
			var si := 0
			for sx: float in [-1.22, 1.22]:
				_add_wood_box(pieces, sx, y2, 0.0, 0.48, "w1", 2)
				_add_jar(pieces, "tall", sx, y2 + 0.48 + EPS, 0.0, pal[si % pal.size()], 0.98, 0.42)
				si += 1
			_add_color_box(pieces, -0.60, y2, 0.0, pal[2], 0.46, cbox_hp)
			_add_gold(pieces, 0.0, y2, 0.0, 0.48, 2, 15)
			_add_color_box(pieces, 0.60, y2, 0.0, pal[3], 0.46, cbox_hp)
		2:
			name = "three_islands"
			var y_l := -0.05 if rng.next() > 0.5 else 0.22
			var y_c := 0.56
			var y_r := 0.22 if y_l < 0.05 else -0.05
			tables = [
				{"x": -1.62, "y": y_l, "z": 0.0, "w": 1.24, "d": 1.42, "model": "island"},
				{"x": 0.0, "y": y_c, "z": 0.0, "w": 1.48, "d": 1.46, "model": "island",
					"theme": "crystal" if (env == "alpine" or env == "lagoon") else "marble"},
				{"x": 1.62, "y": y_r, "z": 0.0, "w": 1.24, "d": 1.42, "model": "island"},
			]
			for e: Array in [[-1.62, y_l, 0], [1.62, y_r, 1]]:
				var sx: float = e[0]
				var sy: float = e[1]
				var idx: int = e[2]
				_add_wood_box(pieces, sx, sy, 0.0, 0.52, w_var, crate_hp + 1)
				_add_color_box(pieces, sx, sy + 0.52 + EPS, 0.0, pal[idx % pal.size()], 0.48, cbox_hp)
				_add_jar(pieces, "tall", sx, sy + 1.00 + EPS * 2.0, 0.0, pal[(idx + 2) % pal.size()], 1.02, 0.42)
			_add_tnt(pieces, -0.34, y_c, 0.0, 0.48, 0.52, 1.20)
			_add_gold(pieces, 0.34, y_c, 0.0, 0.50, 2, 15)
			_add_wood_beam(pieces, 0.0, y_c + 0.52 + EPS, 0.0, 1.28, 0.26, 0.50, "w1", 2)
			_add_jar(pieces, "round", -0.28, y_c + 0.78 + EPS * 2.0, 0.0, pal[2], 0.52, 0.50)
			_add_jar(pieces, "round", 0.28, y_c + 0.78 + EPS * 2.0, 0.0, pal[3], 0.52, 0.50)
		3:
			name = "tnt_domino"
			tables = [{"x": 0.0, "y": 0.0, "z": 0.0, "w": 4.40, "d": 1.54, "model": str(rng.pick(["t1", "t4", "t5"]))}]
			var i := 0
			for x: float in [-1.14, 0.0, 1.14]:
				_add_tnt(pieces, x, 0.0, 0.0, 0.48, 0.56, 1.16)
				_add_jar(pieces, "tall", x, 0.56 + EPS, 0.0, pal[i % pal.size()], 1.00, 0.42)
				i += 1
			i = 0
			for x: float in [-0.57, 0.57]:
				_add_color_box(pieces, x, 0.0, 0.0, pal[(i + 1) % pal.size()], 0.50, cbox_hp + 1)
				if i == 0:
					_add_gold(pieces, x, 0.50 + EPS, 0.0, 0.48, 2, 15)
				else:
					_add_wood_box(pieces, x, 0.50 + EPS, 0.0, 0.48, w_var, crate_hp + 1)
				_add_jar(pieces, "round", x, 0.98 + EPS * 2.0, 0.0, pal[(i + 2) % pal.size()], 0.52, 0.50)
				i += 1
			var wi := 0
			for wx: float in [-1.78, 1.78]:
				_add_wave_block(pieces, wx, 0.0, 0.0, 0.54, 2)
				_add_wood_box(pieces, wx, 0.54 + EPS, 0.0, 0.50, "w3", 3)
				_add_jar(pieces, "tall", wx, 1.04 + EPS * 2.0, 0.0, pal[(wi + 2) % pal.size()], 0.98, 0.42)
				wi += 1
		4:
			name = "moving_raft"
			var is_vert := rng.next() > 0.65
			var y0 := 0.24 if is_vert else 0.06
			var mv: Dictionary
			if is_vert:
				mv = {"axis": "y", "amp": 0.36, "speed": 1.30, "phase": rng.next() * PI}
			else:
				mv = {"axis": "x", "amp": 0.78, "speed": 1.15 + tier * 0.05, "phase": rng.next() * PI}
			tables = [{"x": 0.0, "y": y0, "z": 0.0, "w": 2.74, "d": 1.48, "model": "raft", "move": mv}]
			_add_wood_box(pieces, -0.88, y0, 0.0, 0.54, "w3", crate_hp + 2)
			_add_tnt(pieces, 0.0, y0, 0.0, 0.48, 0.54, 1.12)
			_add_wood_box(pieces, 0.88, y0, 0.0, 0.54, "w3", crate_hp + 2)
			var y1 := y0 + 0.54 + EPS
			_add_wood_beam(pieces, 0.0, y1, 0.0, 2.38, 0.28, 0.50, "w1", 2)
			var y2 := y1 + 0.28 + EPS
			_add_jar(pieces, "tall", -0.84, y2, 0.0, pal[0], 1.02, 0.42)
			_add_gold(pieces, 0.0, y2, 0.0, 0.52, 2, 15)
			_add_jar(pieces, "tall", 0.84, y2, 0.0, pal[1], 1.02, 0.42)
			_add_jar(pieces, "round", 0.0, y2 + 0.52 + EPS, 0.0, pal[2], 0.52, 0.52)
		5:
			name = "shield_vault"
			tables = [{"x": 0.0, "y": 0.0, "z": 0.0, "w": 4.35, "d": 1.56, "model": str(rng.pick(["t2", "t4", "t5"]))}]
			_add_anchor_pillar(pieces, -1.78, 0.0, 0.0, 0.40, 2.10, 0.60)
			_add_anchor_pillar(pieces, 1.78, 0.0, 0.0, 0.40, 2.10, 0.60)
			_add_tnt(pieces, -1.16, 0.0, 0.0, 0.48, 0.54, 1.24)
			_add_wave_block(pieces, -0.58, 0.0, 0.0, 0.54, 2)
			_add_gold(pieces, 0.0, 0.0, 0.0, 0.52, 2, 15)
			_add_wave_block(pieces, 0.58, 0.0, 0.0, 0.54, 2)
			_add_tnt(pieces, 1.16, 0.0, 0.0, 0.48, 0.54, 1.24)
			var y1 := 0.54 + EPS
			_add_wood_beam(pieces, 0.0, y1, 0.0, 2.94, 0.30, 0.52, w_var, crate_hp + 1)
			var y2 := y1 + 0.30 + EPS
			var i := 0
			for x: float in [-1.08, -0.36, 0.36, 1.08]:
				var even := i % 2 == 0
				_add_jar(pieces, "tall" if even else "round", x, y2, 0.0, pal[i % pal.size()], 1.00 if even else 0.54, 0.42 if even else 0.52)
				i += 1
			shields.append({"x": 0.0, "y": 0.96, "z": 0.80, "w": 1.08, "h": 0.86, "d": 0.16, "axis": "x", "amp": 1.16,
				"speed": 1.45 + tier * 0.06, "phase": rng.next() * PI})
		6:
			name = "skybridge"
			tables = [{"x": 0.0, "y": 0.0, "z": 0.0, "w": 4.25, "d": 1.56, "model": str(rng.pick(["t5", "t2", "t1"]))}]
			_add_anchor_pillar(pieces, -1.48, 0.0, 0.0, 0.44, 1.12, 0.60)
			_add_anchor_pillar(pieces, 1.48, 0.0, 0.0, 0.44, 1.12, 0.60)
			_add_jar(pieces, "round", -0.68, 0.0, 0.0, pal[0], 0.56, 0.54)
			_add_tnt(pieces, 0.0, 0.0, 0.0, 0.50, 0.56, 1.24)
			_add_jar(pieces, "round", 0.68, 0.0, 0.0, pal[1], 0.56, 0.54)
			var y_br := 1.12 + EPS
			_add_wood_beam(pieces, 0.0, y_br, 0.0, 3.38, 0.28, 0.54, "w3", 3)
			var y2 := y_br + 0.28 + EPS
			var i := 0
			for x: float in [-1.06, -0.53, 0.0, 0.53, 1.06]:
				if i == 2:
					_add_gold(pieces, x, y2, 0.0, 0.50, 2, 15)
				else:
					_add_color_box(pieces, x, y2, 0.0, pal[i % pal.size()], 0.48, cbox_hp)
				i += 1
			var y3 := y2 + 0.50 + EPS
			i = 0
			for x: float in [-0.53, 0.53]:
				_add_jar(pieces, "tall", x, y3, 0.0, pal[(i + 2) % pal.size()], 0.94, 0.42)
				i += 1
		7:
			name = "staircase"
			var flip := -1.0 if rng.next() > 0.5 else 1.0
			tables = [{"x": 0.0, "y": 0.0, "z": 0.0, "w": 4.18, "d": 1.54, "model": str(rng.pick(["t1", "t4", "t5"]))}]
			var s := 0.50
			for c in range(5):
				var x := flip * (c - 2) * 0.62
				var rows := c + 1
				for r in range(rows):
					var y_bot := r * (s + EPS)
					if c == 3 and r == 0:
						_add_tnt(pieces, x, y_bot, 0.0, 0.48, s, 1.18)
					elif c == 4 and r == 4:
						_add_gold(pieces, x, y_bot, 0.0, s, 2, 15)
					elif r == 0 and c >= 2:
						_add_wood_box(pieces, x, y_bot, 0.0, s, w_var, crate_hp + 1)
					elif r == rows - 1:
						_add_jar(pieces, str(rng.pick(["round", "classic"])), x, y_bot, 0.0, pal[c % pal.size()], s, 0.48)
					else:
						_add_color_box(pieces, x, y_bot, 0.0, pal[(c + r) % pal.size()], s, cbox_hp)
		8:
			name = "hourglass"
			tables = [{"x": 0.0, "y": 0.0, "z": 0.0, "w": 4.10, "d": 1.54, "model": str(rng.pick(["t4", "t1", "t2"]))}]
			var i := 0
			for x: float in [-1.02, -0.34, 0.34, 1.02]:
				_add_wood_box(pieces, x, 0.0, 0.0, 0.52, "w3" if (i == 0 or i == 3) else "w1", crate_hp + 1)
				i += 1
			_add_wood_beam(pieces, 0.0, 0.52 + EPS, 0.0, 2.68, 0.26, 0.52, "w1", 2)
			var y_w := 0.78 + EPS * 2.0
			_add_tnt(pieces, -0.34, y_w, 0.0, 0.48, 0.58, 1.18)
			_add_jar(pieces, "classic", 0.34, y_w, 0.0, pal[0], 0.58, 0.48)
			var y_up := y_w + 0.58 + EPS
			_add_wood_beam(pieces, 0.0, y_up, 0.0, 2.94, 0.26, 0.52, w_var, crate_hp + 1)
			var y_cr := y_up + 0.26 + EPS
			i = 0
			for x: float in [-1.10, -0.55, 0.0, 0.55, 1.10]:
				if i == 2:
					_add_gold(pieces, x, y_cr, 0.0, 0.52, 2, 15)
				else:
					_add_jar(pieces, str(rng.pick(["wide", "round"])), x, y_cr, 0.0, pal[i % pal.size()], 0.54, 0.50)
				i += 1
		9:
			name = "twin_colonnade"
			tables = [{"x": 0.0, "y": 0.0, "z": 0.0, "w": 4.35, "d": 1.56, "model": str(rng.pick(["t2", "t1", "t5"]))}]
			var si := 0
			for sx: float in [-1.66, 1.66]:
				_add_wave_block(pieces, sx, 0.0, 0.0, 0.56, 2)
				_add_jar(pieces, "tall", sx, 0.56 + EPS, 0.0, pal[si % pal.size()], 1.04, 0.44)
				_add_color_box(pieces, sx, 1.60 + EPS * 2.0, 0.0, pal[(si + 2) % pal.size()], 0.50, cbox_hp + 1)
				_add_jar(pieces, "round", sx, 2.10 + EPS * 3.0, 0.0, pal[(si + 1) % pal.size()], 0.54, 0.52)
				si += 1
			_add_fulcrum(pieces, 0.0, 0.0, 0.0, 0.60, 0.52, 0.60, 0.22)
			var y_b := 0.52 + EPS
			_add_wood_beam(pieces, 0.0, y_b, 0.0, 2.14, 0.24, 0.52, "w1", 2, true, 2.5)
			var y2 := y_b + 0.24 + EPS
			_add_tnt(pieces, -0.74, y2, 0.0, 0.48, 0.54, 1.20)
			_add_gold(pieces, 0.0, y2, 0.0, 0.50, 2, 15)
			_add_tnt(pieces, 0.74, y2, 0.0, 0.48, 0.54, 1.20)
		10:
			name = "classic_tier"
			if lv % 2 == 0:
				var up_y := 0.95
				tables = [{"x": 0.0, "y": 0.0, "z": 0.0, "w": 4.2, "d": 1.6, "model": "t3",
					"shelves": [{"x": 0.0, "y": up_y, "w": 2.5, "d": 1.08, "internal": true}]}]
				var idx := 0
				for x: float in [-1.66, 1.66]:
					_add_jar(pieces, "wide", x, 0.0, 0.0, pal[idx % pal.size()], 0.54, 0.62)
					_add_jar(pieces, "tall", x, 0.54 + EPS, 0.0, pal[(idx + 2) % pal.size()], 1.02, 0.42)
					idx += 1
				_add_tnt(pieces, 0.0, 0.0, 0.0, 0.50, 0.54, 1.22)
				for i in range(4):
					_add_color_box(pieces, -0.78 + i * 0.52, up_y, 0.0, pal[i % pal.size()], 0.48, cbox_hp)
				_add_wood_beam(pieces, 0.0, up_y + 0.48 + EPS, 0.0, 2.02, 0.28, 0.52, w_var, crate_hp + 1)
				_add_gold(pieces, 0.0, up_y + 0.76 + EPS * 2.0, 0.0, 0.50, 2, 15)
			else:
				var center_y := 0.68
				tables = [{"x": 0.0, "y": 0.0, "z": 0.0, "w": 4.25, "d": 1.6, "model": "t6",
					"shelves": [{"x": 0.0, "y": center_y, "w": 1.7, "d": 1.56, "internal": true}]}]
				var si := 0
				for sx: float in [-1.44, 1.44]:
					_add_wood_box(pieces, sx, 0.0, 0.0, 0.54, w_var, crate_hp + 1)
					_add_jar(pieces, str(rng.pick(J1_SHAPES.slice(0, 3))), sx, 0.54 + EPS, 0.0, pal[si % pal.size()], 0.54, 0.60)
					_add_jar(pieces, "tall", sx, 1.08 + EPS * 2.0, 0.0, pal[(si + 1) % pal.size()], 0.96, 0.42)
					si += 1
				_add_tnt(pieces, -0.36, center_y, 0.0, 0.48, 0.54, 1.20)
				_add_gold(pieces, 0.36, center_y, 0.0, 0.50, 2, 15)
				_add_wood_beam(pieces, 0.0, center_y + 0.54 + EPS, 0.0, 1.48, 0.28, 0.52, "w1", 2)
				_add_jar(pieces, "round", 0.0, center_y + 0.82 + EPS * 2.0, 0.0, pal[2], 0.54, 0.52)
		_:
			name = "boss_fortress"
			tables = [{"x": 0.0, "y": 0.0, "z": 0.0, "w": 4.35, "d": 1.56, "model": str(rng.pick(["t4", "t2", "t5"]))}]
			_add_anchor_pillar(pieces, -1.80, 0.0, 0.0, 0.38, 2.28, 0.60)
			_add_anchor_pillar(pieces, 1.80, 0.0, 0.0, 0.38, 2.28, 0.60)
			_add_tnt(pieces, -1.24, 0.0, 0.0, 0.48, 0.54, 1.20)
			_add_wave_block(pieces, -0.62, 0.0, 0.0, 0.54, 3)
			_add_gold(pieces, 0.0, 0.0, 0.0, 0.54, 2, 20)
			_add_wave_block(pieces, 0.62, 0.0, 0.0, 0.54, 3)
			_add_tnt(pieces, 1.24, 0.0, 0.0, 0.48, 0.54, 1.20)
			var y1 := 0.54 + EPS
			_add_wood_beam(pieces, 0.0, y1, 0.0, 3.06, 0.28, 0.52, "w3", 3)
			var y2 := y1 + 0.28 + EPS
			_add_color_box(pieces, -1.04, y2, 0.0, pal[0], 0.50, 2)
			_add_jar(pieces, "tall", -0.48, y2, 0.0, pal[1], 1.02, 0.42)
			_add_tnt(pieces, 0.0, y2, 0.0, 0.48, 0.52, 1.16)
			_add_jar(pieces, "tall", 0.48, y2, 0.0, pal[2], 1.02, 0.42)
			_add_color_box(pieces, 1.04, y2, 0.0, pal[3], 0.50, 2)
			_add_gold(pieces, 0.0, y2 + 0.52 + EPS, 0.0, 0.50, 2, 20)
			shields.append({"x": -0.4, "y": 0.76, "z": 0.80, "w": 0.92, "h": 0.72, "d": 0.16, "axis": "x", "amp": 0.96, "speed": 1.52, "phase": 0.0})
			shields.append({"x": 0.4, "y": 1.62, "z": 0.84, "w": 0.92, "h": 0.70, "d": 0.16, "axis": "x", "amp": 0.96, "speed": 1.52, "phase": PI})

	return finalize_level(lv, env, difficulty, tables, pieces, name, shields)
