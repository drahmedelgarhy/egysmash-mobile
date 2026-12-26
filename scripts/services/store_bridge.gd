extends Node
## Cross-platform Mobile Store Billing & Ads Bridge for EGYSMASH Mobile (Godot 4.8).
## Supports: "google_play", "app_store", "huawei_hms", and "offline_dev".
##
## IMPORTANT: Real-money IAP and Ads are intentionally disabled by default
## (`BILLING_ENABLED = false`, `ADS_ENABLED = false`) until store SDK plugins,
## signing keys, and merchant/app IDs are configured for release.
## This bridge NEVER fakes real-money purchases.

signal store_initialized(store_id: String, billing_ready: bool, ads_ready: bool)
signal purchase_succeeded(product_id: String, transaction_token: String, store_id: String)
signal purchase_failed(product_id: String, reason: String)
signal purchases_restored(restored_product_ids: Array[String])
signal rewarded_ad_completed(placement: String)
signal rewarded_ad_failed(placement: String, reason: String)
signal interstitial_ad_closed(placement: String)

const STORE_GOOGLE_PLAY := "google_play"
const STORE_APP_STORE := "app_store"
const STORE_HUAWEI_HMS := "huawei_hms"
const STORE_OFFLINE_DEV := "offline_dev"

## Flip these flags only after integrating the native store plugin(s) and
## configuring live product IDs + merchant/ad unit credentials.
const BILLING_ENABLED := false
const ADS_ENABLED := false

## Canonical SKU catalog shared across Google Play Console, App Store Connect,
## and Huawei AppGallery Connect.
const PRODUCT_CATALOG := {
	"gems_pouch_80": {
		"type": "consumable",
		"gems": 80,
		"usd_ref": 0.99,
		"title_en": "Pouch of 80 Gems",
		"title_ar": "كيس ٨٠ جوهرة",
	},
	"gems_chest_500": {
		"type": "consumable",
		"gems": 500,
		"usd_ref": 4.99,
		"title_en": "Chest of 500 Gems",
		"title_ar": "صندوق ٥٠٠ جوهرة",
	},
	"gems_vault_1200": {
		"type": "consumable",
		"gems": 1200,
		"usd_ref": 9.99,
		"title_en": "Pharaoh Vault (1,200 Gems)",
		"title_ar": "خزنة الفرعون (١٢٠٠ جوهرة)",
	},
	"season_pass_horus": {
		"type": "non_consumable",
		"entitlement": "season_1_premium",
		"usd_ref": 4.99,
		"title_en": "Eye of Horus Season Pass",
		"title_ar": "تذكرة موسم عين حورس",
	},
	"remove_ads_pack": {
		"type": "non_consumable",
		"entitlement": "no_ads",
		"usd_ref": 2.99,
		"title_en": "Royal Seal (Remove Ads)",
		"title_ar": "الختم الملكي (إزالة الإعلانات)",
	},
}

var _active_store: String = STORE_OFFLINE_DEV
var _native_billing: Object = null
var _native_ads: Object = null
var _initialized: bool = false


func _ready() -> void:
	initialize_store()


func initialize_store() -> void:
	_active_store = detect_store_target()
	_native_billing = _resolve_native_billing_singleton(_active_store)
	_native_ads = _resolve_native_ads_singleton(_active_store)
	_initialized = true
	store_initialized.emit(_active_store, is_billing_available(), is_ads_available())


func detect_store_target() -> String:
	if OS.has_feature("huawei_hms"):
		return STORE_HUAWEI_HMS
	if OS.has_feature("google_play"):
		return STORE_GOOGLE_PLAY
	if OS.has_feature("app_store"):
		return STORE_APP_STORE

	var os_name := OS.get_name()
	if os_name == "iOS":
		return STORE_APP_STORE
	if os_name == "Android":
		if Engine.has_singleton("HuaweiHMS") or Engine.has_singleton("HMSInAppPurchases"):
			return STORE_HUAWEI_HMS
		return STORE_GOOGLE_PLAY
	return STORE_OFFLINE_DEV


func get_active_store() -> String:
	if not _initialized:
		_active_store = detect_store_target()
	return _active_store


func is_billing_available() -> bool:
	return BILLING_ENABLED and _active_store != STORE_OFFLINE_DEV and _native_billing != null


func is_ads_available() -> bool:
	return ADS_ENABLED and _active_store != STORE_OFFLINE_DEV and _native_ads != null


func get_catalog() -> Dictionary:
	return PRODUCT_CATALOG.duplicate(true)


func has_product(product_id: String) -> bool:
	return PRODUCT_CATALOG.has(product_id)


func get_status_summary() -> Dictionary:
	return {
		"store": get_active_store(),
		"billing_enabled_flag": BILLING_ENABLED,
		"ads_enabled_flag": ADS_ENABLED,
		"billing_ready": is_billing_available(),
		"ads_ready": is_ads_available(),
		"native_billing_found": _native_billing != null,
		"native_ads_found": _native_ads != null,
	}


func purchase_product(product_id: String) -> Dictionary:
	if not PRODUCT_CATALOG.has(product_id):
		var invalid_reason := "unknown_product"
		purchase_failed.emit(product_id, invalid_reason)
		return {"ok": false, "reason": invalid_reason, "store": get_active_store()}

	if not BILLING_ENABLED:
		var disabled_reason := "billing_disabled_until_store_keys_configured"
		purchase_failed.emit(product_id, disabled_reason)
		return {"ok": false, "reason": disabled_reason, "store": get_active_store()}

	if _active_store == STORE_OFFLINE_DEV or _native_billing == null:
		var missing_reason := "native_billing_sdk_unavailable"
		purchase_failed.emit(product_id, missing_reason)
		return {"ok": false, "reason": missing_reason, "store": get_active_store()}

	# Native dispatch hooks when BILLING_ENABLED == true and store SDK plugin is installed:
	# - Google Play: GodotGooglePlayBilling.purchase(product_id)
	# - App Store:   InAppStore.purchase({"product_id": product_id})
	# - Huawei HMS:  HMSInAppPurchases.purchase(product_id, product_type)
	return {"ok": false, "reason": "native_dispatch_requires_plugin_wiring", "store": get_active_store()}


func restore_purchases() -> Dictionary:
	if not BILLING_ENABLED:
		return {"ok": false, "reason": "billing_disabled_until_store_keys_configured", "restored": []}
	if _active_store == STORE_OFFLINE_DEV or _native_billing == null:
		return {"ok": false, "reason": "native_billing_sdk_unavailable", "restored": []}
	var restored: Array[String] = []
	purchases_restored.emit(restored)
	return {"ok": true, "restored": restored, "store": get_active_store()}


func show_rewarded_ad(placement: String) -> Dictionary:
	if not ADS_ENABLED:
		var disabled_reason := "ads_disabled_until_sdk_keys_configured"
		rewarded_ad_failed.emit(placement, disabled_reason)
		return {"ok": false, "reason": disabled_reason, "store": get_active_store()}

	if _active_store == STORE_OFFLINE_DEV or _native_ads == null:
		var missing_reason := "native_ads_sdk_unavailable"
		rewarded_ad_failed.emit(placement, missing_reason)
		return {"ok": false, "reason": missing_reason, "store": get_active_store()}

	return {"ok": false, "reason": "native_dispatch_requires_plugin_wiring", "store": get_active_store()}


func show_interstitial_ad(placement: String) -> Dictionary:
	if not ADS_ENABLED:
		return {"ok": false, "reason": "ads_disabled_until_sdk_keys_configured", "store": get_active_store()}
	if _active_store == STORE_OFFLINE_DEV or _native_ads == null:
		return {"ok": false, "reason": "native_ads_sdk_unavailable", "store": get_active_store()}
	interstitial_ad_closed.emit(placement)
	return {"ok": false, "reason": "native_dispatch_requires_plugin_wiring", "store": get_active_store()}


func _resolve_native_billing_singleton(store_id: String) -> Object:
	match store_id:
		STORE_GOOGLE_PLAY:
			if Engine.has_singleton("GodotGooglePlayBilling"):
				return Engine.get_singleton("GodotGooglePlayBilling")
		STORE_APP_STORE:
			if Engine.has_singleton("InAppStore"):
				return Engine.get_singleton("InAppStore")
		STORE_HUAWEI_HMS:
			if Engine.has_singleton("HMSInAppPurchases"):
				return Engine.get_singleton("HMSInAppPurchases")
			if Engine.has_singleton("HuaweiHMS"):
				return Engine.get_singleton("HuaweiHMS")
	return null


func _resolve_native_ads_singleton(store_id: String) -> Object:
	match store_id:
		STORE_GOOGLE_PLAY, STORE_APP_STORE:
			if Engine.has_singleton("PoingAdMob"):
				return Engine.get_singleton("PoingAdMob")
			if Engine.has_singleton("AdMob"):
				return Engine.get_singleton("AdMob")
		STORE_HUAWEI_HMS:
			if Engine.has_singleton("HMSAds"):
				return Engine.get_singleton("HMSAds")
	return null
