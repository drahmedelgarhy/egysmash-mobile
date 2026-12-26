# 🍏 رفع إيجي سماش على TestFlight تلقائياً — دليل الـ 3 دقائق
# EGYSMASH → TestFlight via GitHub Actions (App Store Connect API key)

الـ Workflow: [`.github/workflows/ios-testflight.yml`](../.github/workflows/ios-testflight.yml)
الإعداد في Godot: `export_presets.cfg` → `iOS (App Store)` | Bundle ID الافتراضي: **`com.egysmash.game`**

> **مش محتاج Mac، ولا Apple ID/باسورد، ولا شهادات أو Provisioning Profiles يدوي.**
> كل اللي محتاجه مفتاح **App Store Connect API** واحد + 5 أسرار (Secrets) في GitHub.
> الـ Workflow بيعمل كل حاجة على جهاز macOS سحابي: تصدير Godot → Xcode Archive → توقيع تلقائي → `.ipa` → رفع على TestFlight.

---

## ✅ الخطوات (مرة واحدة بس)

### 1) إنشاء مفتاح App Store Connect API
1. ادخل [App Store Connect](https://appstoreconnect.apple.com) → **Users and Access** → تبويب **Integrations** → **App Store Connect API** → **Team Keys**.
2. لو أول مرة: اضغط **Request Access** ووافق (لازم صاحب الحساب **Account Holder**).
3. اضغط **(+) Generate API Key**:
   - الاسم: `EGYSMASH GitHub CI`
   - الصلاحية (Access): **Admin** ✅ (موصى بيها)
4. اضغط **Download API Key** ← هينزل ملف `AuthKey_XXXXXXXXXX.p8`.
   ⚠️ **الملف بينزل مرة واحدة بس** — احفظه في مكان آمن (Password Manager). ماترفعوش على Git أبداً.
5. اكتب عندك:
   - **Key ID** (عمود Key ID، 10 حروف/أرقام) → ده `APP_STORE_CONNECT_API_KEY_ID`
   - **Issuer ID** (فوق الجدول، شكله UUID) → ده `APP_STORE_CONNECT_ISSUER_ID`

> [!IMPORTANT]
> ليه **Admin** مش **App Manager**؟ التوقيع التلقائي من السحابة (Cloud-managed Distribution Certificate) بيحتاج صلاحية مايقدرش مفتاح API بدور App Manager ياخدها — Apple بتديها تلقائياً لـ Admin بس. لو استخدمت App Manager هيظهر خطأ:
> `Cloud signing permission error` / `You haven't been given access to cloud-managed distribution certificates`.
> لو لازم تستخدم App Manager، هتضطر تتحول للتوقيع اليدوي (شهادة `.p12` + Profile) — مش مدعوم في الـ Workflow ده.

### 2) معرفة الـ Team ID
- ادخل [developer.apple.com/account](https://developer.apple.com/account) → **Membership details** → انسخ **Team ID** (10 حروف/أرقام كابيتال، زي `A1B2C3D4E5`) → ده `APPLE_TEAM_ID`.

### 3) تسجيل الـ Bundle ID وإنشاء التطبيق في App Store Connect
1. [Certificates, Identifiers & Profiles → Identifiers](https://developer.apple.com/account/resources/identifiers/list) → **(+)** → **App IDs** → **App** → Continue.
   - Description: `EGYSMASH`
   - Bundle ID: **Explicit** → `com.egysmash.game` (أو أي ID تختاره — بس لازم يطابق السر `IOS_BUNDLE_ID`).
   - Capabilities: سيبها زي ما هي (فعّل **In-App Purchase** لما تشغّل المشتريات لاحقاً) → **Register**.
2. [App Store Connect → Apps](https://appstoreconnect.apple.com/apps) → **(+) New App**:
   - Platforms: **iOS** | Name: `EGYSMASH` (أو الاسم التجاري المتاح)
   - Primary Language: **Arabic** أو **English**
   - Bundle ID: اختار `com.egysmash.game` من القائمة
   - SKU: `egysmash-ios` → **Create**.

### 4) إضافة الأسرار (Secrets) في GitHub
حوّل ملف الـ `.p8` لـ base64:

```bash
# macOS (بينسخ النتيجة للحافظة مباشرة)
base64 -i AuthKey_XXXXXXXXXX.p8 | pbcopy

# Linux
base64 -w0 AuthKey_XXXXXXXXXX.p8

# Windows (PowerShell)
[Convert]::ToBase64String([IO.File]::ReadAllBytes("AuthKey_XXXXXXXXXX.p8")) | Set-Clipboard
```

افتح: **https://github.com/drahmedelgarhy/egysmash-mobile/settings/secrets/actions** → **New repository secret** وأضف الخمسة دول (الأسماء بالظبط):

| Secret | القيمة | مثال |
|---|---|---|
| `APP_STORE_CONNECT_API_KEY_ID` | Key ID من خطوة 1 | `2X9R4HXF34` |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID من خطوة 1 | `57246542-96fe-1a63-e053-0824d011072a` |
| `APP_STORE_CONNECT_API_KEY_P8_BASE64` | ناتج أمر الـ base64 | `LS0tLS1CRUdJTi...` |
| `APPLE_TEAM_ID` | Team ID من خطوة 2 | `A1B2C3D4E5` |
| `IOS_BUNDLE_ID` | الـ Bundle ID من خطوة 3 | `com.egysmash.game` |

> `IOS_BUNDLE_ID` اختياري — لو مش موجود بيستخدم `com.egysmash.game`.
> (لو لصقت محتوى ملف `.p8` نفسه بدل الـ base64، الـ Workflow بيتعرف عليه برضه.)

أو بأمر واحد من الـ Terminal (لو عندك `gh`):

```bash
gh secret set APP_STORE_CONNECT_API_KEY_ID        -R drahmedelgarhy/egysmash-mobile -b "2X9R4HXF34"
gh secret set APP_STORE_CONNECT_ISSUER_ID         -R drahmedelgarhy/egysmash-mobile -b "57246542-...."
gh secret set APP_STORE_CONNECT_API_KEY_P8_BASE64 -R drahmedelgarhy/egysmash-mobile -b "$(base64 -i AuthKey_2X9R4HXF34.p8)"
gh secret set APPLE_TEAM_ID                       -R drahmedelgarhy/egysmash-mobile -b "A1B2C3D4E5"
gh secret set IOS_BUNDLE_ID                       -R drahmedelgarhy/egysmash-mobile -b "com.egysmash.game"
```

### 5) تشغيل الـ Workflow
- **يدوي:** GitHub → تبويب **Actions** → **iOS TestFlight (App Store Connect)** → **Run workflow**
  - `marketing_version`: رقم الإصدار الظاهر للمستخدم (مثلاً `2.0.0`) — فاضي = القيمة اللي في الـ preset.
  - `upload_to_testflight`: ✅ (لو شيلتها بيبني `.ipa` موقّع بس من غير رفع).
- **تلقائي بالـ Tag:**
  ```bash
  git tag ios-v2.0.0
  git push origin ios-v2.0.0
  ```
  ← الإصدار `2.0.0` بيتاخد من اسم الـ tag.
- رقم البناء (`CFBundleVersion`) بيزيد تلقائياً = رقم تشغيل الـ Workflow (`github.run_number`).
  لو رفعت قبل كده يدوي بأرقام أكبر، أضف **Repository variable** اسمه `IOS_BUILD_NUMBER_OFFSET` (مثلاً `100`) من
  `Settings → Secrets and variables → Actions → Variables`.
- المدة: حوالي 15–30 دقيقة. النتايج (Artifacts): مشروع Xcode، ملف `.ipa`، الـ dSYMs، وسجلات xcodebuild.

### 6) التثبيت على الآيفون
1. بعد ما الرفع ينجح، استنى **5–30 دقيقة** لحد ما App Store Connect يخلّص **Processing** (هيوصلك إيميل).
2. App Store Connect → التطبيق → **TestFlight** → **Internal Testing** → **(+)** أنشئ جروب (مثلاً `Team`) وضيف نفسك (لازم تكون User في الحساب).
3. نزّل تطبيق **[TestFlight](https://apps.apple.com/app/testflight/id899247664)** على الآيفون، وافتح دعوة الإيميل → **Accept** → **Install**. 🎉

---

## 🔍 الـ Workflow بيعمل إيه بالظبط؟

1. يشتغل على `macos-26` (Xcode 26 — Apple بتشترط iOS 26 SDK لأي رفع من 28 أبريل 2026).
2. ينزّل Godot `4.8-stable` + Export Templates (مع Cache).
3. يحقن في الـ preset وقت الـ CI بس: `app_store_team_id` و`bundle_identifier` و`short_version` و`version` (الريبو نفسه مابيتغيرش).
4. `godot --export-release "iOS (App Store)"` → مشروع Xcode، وبعدين يشيل قناة الشفافية (alpha) من الأيقونات.
5. `xcodebuild archive` بتوقيع تلقائي: `-allowProvisioningUpdates -authenticationKeyPath/-authenticationKeyID/-authenticationKeyIssuerID`.
6. `xcodebuild -exportArchive` بـ `ExportOptions.plist` (`method=app-store-connect`, `signingStyle=automatic`, `teamID`).
7. `xcrun altool --upload-app --apiKey --apiIssuer` (والمفتاح في `~/.appstoreconnect/private_keys/AuthKey_<ID>.p8`)، ولو فشل يحاول تاني بـ `exportArchive` مع `destination=upload`.
8. يمسح المفتاح من الجهاز في الآخر (`if: always()`).

**من غير Secrets:** الـ Workflow **مابيفشلش** ✅ — بيطبع `::notice::` بالأسرار الناقصة، يصدّر مشروع Xcode غير موقّع (بـ Team ID وهمي `0000000000`)، يعمل Build تجريبي من غير توقيع للتأكد إن المشروع بيتبني، ويرفع المشروع كـ Artifact.

---

## 🛠️ حل المشاكل (Troubleshooting)

| المشكلة | الحل |
|---|---|
| **Missing Compliance** / سؤال التشفير في TestFlight | Godot 4.8 بيضيف تلقائياً `ITSAppUsesNonExemptEncryption = false` في `Info.plist` (الـ Workflow بيتأكد منه ويطبع تحذير لو مش موجود). لو ظهر السؤال برضه: جاوب **None of the algorithms mentioned above** مرة واحدة في App Store Connect. لو احتجت تضيفه يدوي: في الـ preset خيار `application/additional_plist_content` حط `<key>ITSAppUsesNonExemptEncryption</key><false/>` (بس ماتكررهوش لو موجود). |
| **Bundle ID mismatch** / `No profiles for 'com.egysmash.game' were found` / `No suitable application records were found` | لازم الـ Bundle ID يكون **متسجل** في Identifiers **و** فيه **App record** في App Store Connect بنفس الـ ID بالظبط **و** يساوي السر `IOS_BUNDLE_ID` (أو `com.egysmash.game` لو السر مش موجود). |
| **أول Build مش ظاهر في TestFlight** | طبيعي — أول Processing ممكن ياخد لحد ساعة. تابع إيميل Apple؛ لو في مشكلة (أيقونة، Info.plist…) هيوصلك إيميل `ITMS-xxxxx` بالسبب. |
| `Cloud signing permission error` | المفتاح لازم يكون بدور **Admin** (خطوة 1). اعمل مفتاح جديد وحدّث السرّين `..._KEY_ID` و`..._P8_BASE64`. |
| `The bundle version must be higher than the previously uploaded version` | زوّد `IOS_BUILD_NUMBER_OFFSET` (Repository variable) بحيث `run_number + offset` يبقى أكبر من آخر Build اترفع. |
| `Invalid Pre-Release Train` / الإصدار مقفول | الإصدار ده (`CFBundleShortVersionString`) اتعمله Release أو مقفول — ارفع بإصدار أعلى (`ios-v2.0.1`). |
| `SDK version issue` / لازم Xcode أحدث | الـ Workflow بيستخدم `macos-26`. ممكن تحدد إصدار Xcode من خانة `xcode_version` (مثلاً `26.2`). |
| `ITMS-90717: Invalid App Store Icon` | تم تجهيز أيقونة مربعة `1024×1024` بدون شفافية (`assets/branding/egy_app_icon_1024.png`) وربطها بكل خانات أيقونات iOS، كما يزيل الـ Workflow أي قناة alpha تلقائياً قبل الأرشفة. |
| `Maximum number of certificates generated` | التوقيع التلقائي من CI بيعمل شهادات Apple Development باسم *Created via API*. امسح القديم منها من [Certificates](https://developer.apple.com/account/resources/certificates/list). |
| `APP_STORE_CONNECT_API_KEY_P8_BASE64 does not decode` | أعد عمل الـ base64 لملف الـ `.p8` كامل (من غير مسافات/أسطر زيادة) وحدّث السر. |
| `Godot: App Store Team ID not specified` (تصدير محلي) | ده بيحصل لو صدّرت محلياً والـ Team ID فاضي في الـ preset — حطه من **Project → Export → iOS** (ماتعملوش Commit لو مش عايز) أو استخدم الـ Workflow. |

---

## 🔐 الأمان
- ماتطلبش ولا تحفظ **Apple ID** أو **باسورد** في أي مكان — المفتاح `.p8` هو الطريقة الوحيدة المستخدمة.
- لو المفتاح اتسرّب: App Store Connect → Integrations → **Revoke** فوراً، واعمل مفتاح جديد وحدّث الأسرار.
- الأسرار بتتخفي تلقائياً في سجلات GitHub Actions، والمفتاح بيتمسح من جهاز الـ CI في نهاية كل تشغيل.
