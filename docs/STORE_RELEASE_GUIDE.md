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
- **Preset:** `iOS (App Store)` | Bundle ID: `com.egysmash.game`
- **macOS / Xcode Workflow:**
  1. Run the GitHub Actions workflow **Mobile Store Builds -> Run workflow (`export_ios_xcode: true`)** on `macos-latest`, or export locally on macOS:
     ```bash
     godot --headless --path . --export-release "iOS (App Store)" builds/ios/egysmash.xcodeproj
     ```
  2. Open `builds/ios/egysmash.xcodeproj` in **Xcode** on macOS.
  3. Under **Signing & Capabilities**:
     - Select your **Apple Developer Team**
     - Confirm Bundle Identifier is `com.egysmash.game`
     - Add **In-App Purchase** capability when StoreKit 2 (`InAppStore`) is enabled.
  4. Verify **Supported Device Orientations** = `Portrait` and Metal (`Mobile` renderer) on a physical iPhone/iPad.
  5. **Product -> Archive -> Distribute App -> App Store Connect** to upload to **TestFlight** and submit for App Review.

### العربية
- **الإعداد:** `iOS (App Store)` | معرف الحزمة (Bundle ID): `com.egysmash.game`
- **خطوات الرفع عبر Xcode و TestFlight:**
  1. شغّل GitHub Action (`Mobile Store Builds`) مع تفعيل خيار `export_ios_xcode` أو قم بالتصدير محلياً على جهاز Mac لإنتاج مشروع `builds/ios/egysmash.xcodeproj`.
  2. افتح المشروع في **Xcode** واختر حساب المطور (**Apple Developer Team**) وتأكد من تطابق `com.egysmash.game` والوضع الرأسي (**Portrait**).
  3. عند تفعيل المشتريات، أضف صلاحية **In-App Purchase** من تبويب **Signing & Capabilities**.
  4. اختر **Product -> Archive** ثم **Distribute App -> App Store Connect** لرفع النسخة إلى **TestFlight** والمراجعة.
