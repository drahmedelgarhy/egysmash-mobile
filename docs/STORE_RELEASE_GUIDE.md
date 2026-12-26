# EGYSMASH Mobile — Store Release Guide (EN / AR)
# دليل النشر على متاجر التطبيقات — إيجي سماش موبايل

**Engine:** Godot `4.8-stable` (`Mobile` renderer + `Jolt Physics`)  
**Export Presets:** `export_presets.cfg`  
**Billing / Ads Abstraction:** `scripts/services/store_bridge.gd` (`StoreBridge`)

---

## 1. Local Signing & Keystore Setup | إعداد التوقيع ومفاتيح الإصدار

### English
1. **Debug Keystore (already provisioned locally):**
   - Path: `/home/antigravity/.android/debug.keystore`
   - Alias: `androiddebugkey` | Store/Key Password: `android`
   - Configured in Godot editor settings (`~/.config/godot/editor_settings-4.8.tres`).
2. **Generate a Production Release Keystore (keep private, NEVER commit to Git):**
   ```bash
   keytool -genkeypair -v \
     -keystore egysmash-release.jks \
     -alias egysmash \
     -keyalg RSA -keysize 2048 -validity 10000
   ```
3. **Inspect SHA-256 Fingerprint (needed for Google Play & Huawei AppGallery):**
   ```bash
   keytool -list -v -keystore egysmash-release.jks -alias egysmash
   ```
4. **Configure Release Signing in Godot:**
   - Open **Project -> Export** -> select preset -> set `keystore/release`, `keystore/release_user`, and `keystore/release_password` (or pass via CI secrets, never hardcoded in repo).

### العربية
1. **مفتاح التطوير التجريبي (Debug Keystore — جاهز محلياً):**
   - المسار: `/home/antigravity/.android/debug.keystore`
   - الاسم المستعار (Alias): `androiddebugkey` وكلمة المرور: `android`.
2. **إنشاء مفتاح الإصدار النهائي (يُحفظ في مكان آمن ولا يُرفع على Git أبداً):**
   ```bash
   keytool -genkeypair -v \
     -keystore egysmash-release.jks \
     -alias egysmash \
     -keyalg RSA -keysize 2048 -validity 10000
   ```
3. **استخراج بصمة SHA-256 (مطلوبة لـ Google Play و Huawei AppGallery):**
   ```bash
   keytool -list -v -keystore egysmash-release.jks -alias egysmash
   ```

---

## 2. Google Play (Android AAB) | متجر جوجل بلاي

### English
- **Preset:** `Android (Google Play)` | Package: `com.egysmash.game`
- **Debug APK test:**
  ```bash
  godot --headless --path . --export-debug "Android (Google Play)" builds/android/egysmash-googleplay-debug.apk
  ```
- **Production AAB for Play Console:**
  1. Install Android Build Template (**Project -> Install Android Build Template**).
  2. In `export_presets.cfg` (`[preset.0.options]`):
     - Set `gradle_build/use_gradle_build=true`
     - Set `gradle_build/export_format=1` (AAB)
     - Verify `gradle_build/target_sdk="35"` and `architectures/arm64-v8a=true` + `architectures/armeabi-v7a=true`.
  3. Export release AAB:
     ```bash
     godot --headless --path . --export-release "Android (Google Play)" builds/android/egysmash-googleplay.aab
     ```
  4. Enable **Play App Signing** in Google Play Console and upload the `.aab` to Internal Testing first.
  5. When integrating **Google Play Billing** (`GodotGooglePlayBilling`) and **AdMob**, flip `StoreBridge.BILLING_ENABLED = true` / `ADS_ENABLED = true` only after verifying live SKUs.

### العربية
- **الإعداد:** `Android (Google Play)` | معرف الحزمة: `com.egysmash.game`
- **لبناء نسخة AAB الرسمية للرفع على Play Console:**
  1. تثبيت قالب بناء أندرويد في Godot (`Install Android Build Template`).
  2. تعديل خيارات `[preset.0.options]` في `export_presets.cfg`:
     - تفعيل `gradle_build/use_gradle_build=true`
     - تغيير `gradle_build/export_format=1` (لإخراج `.aab` بدلاً من `.apk`)
     - التأكد من `target_sdk="35"` ودعم المعماريتين `arm64-v8a` و `armeabi-v7a`.
  3. تشغيل **Play App Signing** في لوحة تحكم جوجل بلاي ورفع ملف `.aab` أولاً في مسار الاختبار الداخلي (Internal Testing).
  4. لا تفعّل `BILLING_ENABLED` أو `ADS_ENABLED` في `scripts/services/store_bridge.gd` إلا بعد ربط مكتبات الدفع والإعلانات الحقيقية.

---

## 3. Huawei AppGallery (HMS Core) | متجر هواوي AppGallery

### English
- **Preset:** `Huawei AppGallery (HMS)` | Package: `com.egysmash.game.huawei`
- **HMS Core Integration Checklist:**
  1. Create app `com.egysmash.game.huawei` in **AppGallery Connect (AGC)** and add your release certificate **SHA-256** fingerprint.
  2. Download `agconnect-services.json` from AGC and place it into `android/build/app/agconnect-services.json` (after installing Android Build Template).
  3. Add the AppGallery Connect Gradle plugin + HMS Kits in `android/build/build.gradle`:
     - `com.huawei.agconnect:agcp`
     - `com.huawei.hms:iap` (In-App Purchases)
     - `com.huawei.hms:ads-lite` (HMS Ads Kit)
  4. Wire the Godot Android plugin singleton (`HMSInAppPurchases` / `HMSAds`) and set `custom_features="huawei_hms"` (already configured on `[preset.1]`) so `StoreBridge.get_active_store()` resolves `"huawei_hms"`.
  5. Export signed APK or AAB (`gradle_build/export_format=0` or `1`) and submit via AppGallery Connect.

### العربية
- **الإعداد:** `Huawei AppGallery (HMS)` | معرف الحزمة: `com.egysmash.game.huawei`
- **خطوات التجهيز لـ HMS Core:**
  1. إنشاء التطبيق بمعرف `com.egysmash.game.huawei` في **AppGallery Connect** وإضافة بصمة **SHA-256** لمفتاح التوقيع.
  2. تحميل ملف `agconnect-services.json` ووضعه داخل مجلد `android/build/app/` بعد تثبيت Android Build Template.
  3. إضافة مكتبات **HMS IAP Kit** و **HMS Ads Kit** وإضافة `agcp` في ملف `build.gradle`.
  4. الإعداد `[preset.1]` يحتوي بالفعل على `custom_features="huawei_hms"` ليتعرف `StoreBridge` تلقائياً على متجر هواوي.

---

## 4. Apple App Store (iOS / Xcode / TestFlight) | متجر أبل App Store

### English
- **Preset:** `iOS (App Store)` | Bundle ID: `com.egysmash.game` (override with the `IOS_BUNDLE_ID` secret)
- **Recommended — automated TestFlight (no Mac needed):** workflow [`.github/workflows/ios-testflight.yml`](../.github/workflows/ios-testflight.yml)
  1. One-time setup (≈3 min, full Arabic guide: [`docs/TESTFLIGHT_SETUP.md`](TESTFLIGHT_SETUP.md)): create an App Store Connect API key (**Admin** role — required for cloud-managed distribution signing), register the Bundle ID + create the app record, then add these repository secrets:
     `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY_P8_BASE64`, `APPLE_TEAM_ID`, `IOS_BUNDLE_ID` (optional).
  2. Run **Actions → iOS TestFlight (App Store Connect) → Run workflow**, or push a tag:
     ```bash
     git tag ios-v2.0.0 && git push origin ios-v2.0.0   # CFBundleShortVersionString = 2.0.0
     ```
     `CFBundleVersion` = `github.run_number` (+ optional repo variable `IOS_BUILD_NUMBER_OFFSET`).
  3. The job (macOS 26 / Xcode 26 — iOS 26 SDK is mandatory for uploads since 2026‑04‑28) exports the Godot project, archives with automatic signing via the API key (`-allowProvisioningUpdates -authenticationKey*`), exports an `.ipa` (`method=app-store-connect`) and uploads it with `xcrun altool`. Install via the **TestFlight** app after processing (5–30 min).
  4. Without secrets the job stays green: it prints a `::notice::`, runs an unsigned compile check and uploads the unsigned Xcode project artifact.
- **Manual fallback (Xcode on a Mac):**
  1. Set **Team ID** in **Project → Export → iOS (App Store)** (Godot refuses to export with an empty `application/app_store_team_id`), then:
     ```bash
     godot --headless --path . --export-release "iOS (App Store)" builds/ios/egysmash.xcodeproj
     ```
     (or download the `egysmash-ios-xcode-project-*` artifact from the workflow).
  2. Open `builds/ios/egysmash.xcodeproj` in **Xcode** → **Signing & Capabilities**: select your **Team**, keep *Automatically manage signing*, confirm Bundle ID `com.egysmash.game`; add **In-App Purchase** when StoreKit 2 (`InAppStore`) is enabled.
  3. Verify **Portrait** orientation and Metal (`Mobile` renderer) on a physical iPhone/iPad.
  4. **Product → Archive → Distribute App → App Store Connect** → TestFlight / App Review.
- `ITSAppUsesNonExemptEncryption=false` is already written to `Info.plist` by Godot 4.8 (no export-compliance prompt).

### العربية
- **الإعداد:** `iOS (App Store)` | معرف الحزمة (Bundle ID): `com.egysmash.game` (يمكن تغييره بالسر `IOS_BUNDLE_ID`)
- **الطريقة الموصى بها — رفع تلقائي على TestFlight (بدون جهاز Mac):** عبر [`.github/workflows/ios-testflight.yml`](../.github/workflows/ios-testflight.yml)
  1. إعداد لمرة واحدة (حوالي 3 دقائق — الدليل الكامل: [`docs/TESTFLIGHT_SETUP.md`](TESTFLIGHT_SETUP.md)): إنشاء مفتاح App Store Connect API بصلاحية **Admin**، تسجيل الـ Bundle ID وإنشاء التطبيق في App Store Connect، ثم إضافة الأسرار الخمسة في GitHub.
  2. تشغيل الـ Workflow من تبويب **Actions** أو بعمل tag باسم `ios-v2.0.0`.
  3. بعد انتهاء المعالجة (5–30 دقيقة) ثبّت النسخة من تطبيق **TestFlight** على الآيفون.
  4. بدون الأسرار: الـ Workflow لا يفشل، ويرفع مشروع Xcode غير موقّع كـ Artifact.
- **الطريقة اليدوية (Xcode على Mac):**
  1. ضع **Team ID** في إعداد التصدير (Godot يرفض التصدير لو الحقل فاضي) ثم صدّر المشروع `builds/ios/egysmash.xcodeproj` أو نزّله من Artifacts.
  2. افتح المشروع في **Xcode** واختر حساب المطور (**Team**) وتأكد من `com.egysmash.game` والوضع الرأسي (**Portrait**).
  3. عند تفعيل المشتريات، أضف صلاحية **In-App Purchase** من تبويب **Signing & Capabilities**.
  4. اختر **Product -> Archive** ثم **Distribute App -> App Store Connect** لرفع النسخة إلى **TestFlight** والمراجعة.
