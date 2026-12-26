extends Node
## Complete Bilingual Arabic (RTL) & English (LTR) Localization for EGYSMASH Mobile.

signal language_changed(lang: String)

const STRINGS := {
	"ar": {
		# Navigation (Exact 5 approved destinations)
		"nav_rewards": "المكافآت",
		"nav_tournaments": "البطولات",
		"nav_home": "الرئيسية",
		"nav_kingdom": "مملكتي",
		"nav_collection": "مجموعتي",
		# Home & Global
		"play_level": "العب الدور %d",
		"hearts_full": "كامل",
		"refill_hearts": "تعبئة القلوب (250 ذهب)",
		"no_hearts_msg": "نفدت القلوب! أعد التعبئة أو انتظر التجدد.",
		"settings": "الإعدادات",
		"sound_on": "الصوت: يعمل",
		"sound_off": "الصوت: مكتوم",
		"back_home": "الرئيسية",
		"close": "إغلاق",
		"lang_btn": "EN",
		# Smash Arena
		"level": "الدور %d",
		"targets": "الأهداف: %d",
		"balls": "الكرات: %d",
		"aim_hint": "اضغط أو اسحب للتصويب وإطلاق الكرة",
		"well_done": "أحسنت!",
		"out_of_balls": "نفدت الكرات!",
		"next_level": "الدور التالي",
		"retry": "إعادة المحاولة",
		"restart": "إعادة",
		"gold_reward": "+%d ذهب",
		"gems_reward": "+%d جوهرة",
		"xp_reward": "+%d XP",
		"diff_normal": "عادي",
		"diff_hard": "صعب",
		"diff_super_hard": "صعب جداً",
		# Kingdom World 3D
		"kingdom_title": "مملكة إيجي سماش",
		"city_build": "البناء",
		"city_explore": "استكشاف",
		"city_rotate": "تدوير 45°",
		"city_confirm": "تأكيد",
		"city_cancel": "إلغاء",
		"city_move": "نقل",
		"city_upgrade": "ترقية",
		"city_back": "عودة للمملكة",
		"city_valid_spot": "موقع مناسب للبناء",
		"city_invalid_spot": "موقع غير صالح أو مزدحم",
		"city_time_day": "نهار",
		"city_time_sunset": "غروب",
		"city_time_night": "ليل",
		"city_cam_drag": "اسحب لتدوير الكاميرا • انقر مبنى للمعاينة",
		"bldRoyalPalace": "القصر الملكي",
		"bldGoldMine": "منجم الذهب",
		"bldGemTemple": "معبد الجواهر",
		"bldCannonWorkshop": "ورشة المدفع",
		"bldHeroAcademy": "أكاديمية الأبطال",
		"bldNileVilla": "فيلا النيل السكنية",
		"bldRoyalManor": "قصر النبلاء",
		"bldGrandBazaar": "السوق الملكي الكبير",
		"bldFestivalPavilion": "جناح الاحتفالات",
		"bldMarketStall": "كشك البازار",
		"bldLotusGarden": "حديقة اللوتس",
		"bldPalmOasis": "واحة النخيل",
		"bldSandstoneArch": "قوس الحجر الرملي",
		"bldGoldenObelisk": "المسلة الذهبية",
		"bldCrystalFountain": "نافورة الكريستال",
		"bldSphinxMonument": "تمثال أبو الهول",
		"bldSandstoneRoad": "طريق الحجر الذهبي",
		"bldRoyalCarpetRoad": "الممر الملكي الأزرق",
		# Rewards / Missions / Season
		"missions_title": "المهام والمكافآت",
		"season_title": "الموسم 1 — عين حورس",
		"claim": "استلام",
		"claimed": "تم الاستلام",
		"locked": "مغلق",
		# Tournaments / Wheel
		"tournaments_title": "البطولات والعجلة الذهبية",
		"wheel_title": "عجلة الحظ الذهبية",
		"spin_free": "تدوير مجاني يومي",
		"spun_today": "عد غداً للتدوير المجاني",
		"leaderboard_offline": "ترتيب الأبطال (محلي — بدون اتصال)",
		# Collection / Workshop
		"collection_title": "مجموعتي وورشة المدفع",
		"tab_cannon": "ترقية المدفع",
		"tab_balls": "الكرات",
		"tab_skins": "الأسد الفرعوني",
		"stat_power": "قوة الإطلاق",
		"stat_sight": "دقة التصويب",
		"stat_charge": "سرعة الشحن",
		"equip": "تجهيز",
		"equipped": "مُجهّز",
		"buy": "شراء",
	},
	"en": {
		"nav_rewards": "Rewards",
		"nav_tournaments": "Tournaments",
		"nav_home": "Home",
		"nav_kingdom": "Kingdom",
		"nav_collection": "Collection",
		"play_level": "PLAY LEVEL %d",
		"hearts_full": "FULL",
		"refill_hearts": "Refill Hearts (250 Gold)",
		"no_hearts_msg": "Out of hearts! Refill or wait for regen.",
		"settings": "Settings",
		"sound_on": "Sound: ON",
		"sound_off": "Sound: MUTED",
		"back_home": "Home",
		"close": "Close",
		"lang_btn": "عربي",
		"level": "LEVEL %d",
		"targets": "Targets: %d",
		"balls": "Balls: %d",
		"aim_hint": "Tap or drag anywhere to aim & fire",
		"well_done": "WELL DONE!",
		"out_of_balls": "OUT OF BALLS!",
		"next_level": "NEXT LEVEL",
		"retry": "TRY AGAIN",
		"restart": "Restart",
		"gold_reward": "+%d Gold",
		"gems_reward": "+%d Gems",
		"xp_reward": "+%d XP",
		"diff_normal": "Normal",
		"diff_hard": "Hard",
		"diff_super_hard": "Super Hard",
		"kingdom_title": "EGYSMASH Kingdom",
		"city_build": "Build",
		"city_explore": "Explore",
		"city_rotate": "Rotate 45°",
		"city_confirm": "Confirm",
		"city_cancel": "Cancel",
		"city_move": "Move",
		"city_upgrade": "Upgrade",
		"city_back": "Back to City",
		"city_valid_spot": "Valid Build Spot",
		"city_invalid_spot": "Blocked or Invalid Spot",
		"city_time_day": "Day",
		"city_time_sunset": "Sunset",
		"city_time_night": "Night",
		"city_cam_drag": "Drag to orbit • Tap building to inspect",
		"bldRoyalPalace": "Royal Palace",
		"bldGoldMine": "Gold Mine",
		"bldGemTemple": "Gem Temple",
		"bldCannonWorkshop": "Cannon Workshop",
		"bldHeroAcademy": "Hero Academy",
		"bldNileVilla": "Nile Villa",
		"bldRoyalManor": "Royal Manor",
		"bldGrandBazaar": "Grand Bazaar",
		"bldFestivalPavilion": "Festival Pavilion",
		"bldMarketStall": "Market Stall",
		"bldLotusGarden": "Lotus Garden",
		"bldPalmOasis": "Palm Oasis",
		"bldSandstoneArch": "Sandstone Arch",
		"bldGoldenObelisk": "Golden Obelisk",
		"bldCrystalFountain": "Crystal Fountain",
		"bldSphinxMonument": "Sphinx Monument",
		"bldSandstoneRoad": "Golden Stone Road",
		"bldRoyalCarpetRoad": "Royal Blue Walkway",
		"missions_title": "Missions & Rewards",
		"season_title": "Season 1 — Eye of Horus",
		"claim": "Claim",
		"claimed": "Claimed",
		"locked": "Locked",
		"tournaments_title": "Tournaments & Golden Wheel",
		"wheel_title": "Golden Streak Wheel",
		"spin_free": "Daily Free Spin",
		"spun_today": "Come back tomorrow",
		"leaderboard_offline": "Champions Board (Offline Local)",
		"collection_title": "Collection & Cannon Workshop",
		"tab_cannon": "Cannon Upgrades",
		"tab_balls": "Balls",
		"tab_skins": "Pharaoh Lion",
		"stat_power": "Launch Power",
		"stat_sight": "Aim Sight",
		"stat_charge": "Fire Rate",
		"equip": "Equip",
		"equipped": "Equipped",
		"buy": "Buy",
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
