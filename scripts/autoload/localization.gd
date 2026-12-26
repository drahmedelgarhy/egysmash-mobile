extends Node
## Bilingual Arabic (RTL) and English (LTR) localization manager using Cairo font.

signal language_changed(lang: String)

const STRINGS := {
	"ar": {
		"level": "الدور %d",
		"targets": "الأهداف: %d",
		"balls": "الكرات: %d",
		"aim_hint": "اضغط أو اسحب للتصويب وإطلاق الكرة",
		"well_done": "أحسنت!",
		"out_of_balls": "نفدت الكرات!",
		"next_level": "الدور التالي",
		"retry": "إعادة المحاولة",
		"restart": "إعادة",
		"lang_btn": "EN",
		"gold_reward": "+%d ذهب",
		"gems_reward": "+%d جوهرة",
		"diff_normal": "عادي",
		"diff_hard": "صعب",
		"diff_super_hard": "صعب جداً",
		"phase_badge": "Godot 4.8 • JoltPhysics",
	},
	"en": {
		"level": "LEVEL %d",
		"targets": "Targets: %d",
		"balls": "Balls: %d",
		"aim_hint": "Tap or drag anywhere to aim & fire",
		"well_done": "WELL DONE!",
		"out_of_balls": "OUT OF BALLS!",
		"next_level": "NEXT LEVEL",
		"retry": "TRY AGAIN",
		"restart": "Restart",
		"lang_btn": "عربي",
		"gold_reward": "+%d Gold",
		"gems_reward": "+%d Gems",
		"diff_normal": "Normal",
		"diff_hard": "Hard",
		"diff_super_hard": "Super Hard",
		"phase_badge": "Godot 4.8 • JoltPhysics",
	},
}


func _gs() -> Node:
	return get_node_or_null("/root/GameState")


func _ready() -> void:
	var gs := _gs()
	apply_language(str(gs.get("language")) if gs != null else "ar")


func apply_language(lang: String) -> void:
	var norm := "en" if lang == "en" else "ar"
	var gs := _gs()
	if gs != null:
		gs.call("set_language", norm)
	TranslationServer.set_locale(norm)
	language_changed.emit(norm)


func is_rtl() -> bool:
	var gs := _gs()
	return (str(gs.get("language")) if gs != null else "ar") == "ar"


func tr_key(key: String) -> String:
	var gs := _gs()
	var lang := str(gs.get("language")) if gs != null else "ar"
	var table: Dictionary = STRINGS.get(lang, STRINGS["ar"])
	return str(table.get(key, key))
