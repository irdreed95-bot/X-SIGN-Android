# مصفوفة مطابقة Xsign iOS إلى Android

هذه المصفوفة مبنية على ملفات Swift الفعلية في فرع `main` وعلى ملفات Kotlin/Gradle في `android-preview`. حالة "غير منفذ" تعني أنه لا يجوز وصف نسخة Android الحالية بأنها مطابقة.

## التنقل الرئيسي
| التبويب الأصلي | المصدر في iOS | حالة Android الحالية |
|---|---|---|
| اليوم | `TabEnum.view(for: .today) -> AppStoreTodayView` | نموذج عرض بسيط، ليس نقل الشاشة الأصلية |
| الألعاب | `AppStoreGamesView` | فلترة بدائية حسب اسم الفئة؛ ليس نقل الشاشة |
| التطبيقات | `SourcesView`, `SourcesViewModel`, `SourceAppsView` | تحميل JSON، إضافة/حذف مصادر، تحديث، أيقونات، تفاصيل وإصدارات ولقطات شاشة أساسية؛ لا يزال ناقصاً عن دورة المصادر الأصلية |
| التوقيع | `LibraryView`, `SigningView` | مكتبة APK محلية: استيراد الملف، عرض بيانات الحزمة والإصدار والحجم، وحذف الملف. محرك توقيع IPA غير منفذ |
| بحث | `AppStoreSearchView`, `XSignSearch` | بحث نصي محلي مبسط |
| الإعدادات | `SettingsView` وفروع الإعدادات | شاشة اشتراك/معلومات محدودة |
| الشهادات | `CertificatesView` وفروع تفاصيل الشهادة | نص توضيحي فقط |

## بيانات ومصادر التطبيقات
المصادر الأصلية تشمل `AltSourceKit` و `SourcesViewModel` و `XSignCatalogIO` و `XSignRESTSource` و `XSignSourceAdapter` و `XSignDashboardSources` و `XSignCatalogueEndpoint`. لا تكفي قراءة رابط JSON واحد؛ يجب مطابقة:
- نماذج AltStore/AltSource والتحقق من بنية البيانات.
- تعدد المصادر وإضافتها وتعديلها وإزالتها وسياسة المصادر المسموحة.
- الكاش على القرص، إعادة التحقق، تحديث المصدر، حالات الخطأ، وحماية حجم الاستجابة.
- بيانات App Store الإثرائية، الصور، لقطات الشاشة، الأخبار، وتفاصيل التطبيق.
- الفرز، الترتيب، فلاتر الفئات، البحث، وسجل الإصدارات.

Android الحالي لا يحتوي هذه الطبقة المتكاملة بعد. أضيفت في Kotlin إدارة روابط المصادر المخصصة وحفظها محلياً، وتحميل أيقونات التطبيقات، وعرض معلومات الإصدار وملاحظاته ولقطات الشاشة المتاحة. لا تزال مطابقة نماذج AltSource المرنة، الكاش، سياسة المصادر، الفلاتر والفرز والأخبار غير مكتملة.

## المكتبة والتنزيل وإدارة الملفات
ملفات iOS المرجعية:
- `Feather/Views/Library/LibraryView.swift`
- `Feather/Backend/Observable/DownloadManager.swift`
- `Feather/Backend/Storage/Storage.swift` وملفات Storage extensions
- `Feather/Utilities/Handlers/AppFileHandler.swift`
- `Feather/Utilities/Handlers/ArchiveHandler.swift`

المطلوب في Android: Room أو تخزين مكافئ، مدير تنزيلات، استئناف التنزيل، التقدم والحالات، استيراد الملفات، إدارة الأرشيف، مكتبة محلية وسجل العناصر. لم تُنفذ بعد في Android الحالي.

## التوقيع والشهادات
ملفات iOS المرجعية:
- `Feather/Views/Signing/SigningView.swift` وكل شاشات Signing الفرعية.
- `Feather/Utilities/Handlers/SigningHandler.swift`
- `Feather/Utilities/Handlers/ZsignHandler.swift`
- `Feather/Utilities/CertificateReader/CertificateReader.swift`
- `Feather/Backend/Storage/Storage+Certificate.swift`
- `Feather/Views/Settings/Certificates/`

يلزم تمييز:
- واجهات إدارة/عرض ملفات الشهادات والبيانات يمكن إعادة تنفيذ أجزاء منها على Android.
- آليات توقيع IPA وتثبيت تطبيقات iOS لا تصبح وظائف Android لمجرد نقل الواجهة.
- يجب عدم وضع أزرار توحي بأن توقيع iOS أو تثبيت IPA يعمل على Android ما لم توجد آلية حقيقية متوافقة.

## الإعدادات والهوية
ملفات iOS المرجعية:
- `Feather/Views/Settings/SettingsView.swift`
- `Feather/Views/Settings/Appearance/`
- `Feather/Views/Settings/Signing Options/`
- `Feather/Views/Settings/Installation/`
- `Feather/Views/Settings/Archive & Compression/`
- `Feather/Views/Settings/About/`
- `Feather/Views/Settings/XSignPersonalSourcesView.swift`
- `Feather/Views/Settings/XSignAppUpdateView.swift`

Android الحالي يضبط الاسم والأيقونة بشكل أولي فقط، ولا يطابق بقية إعدادات التطبيق أو تجربة المظهر.

## خدمات التحكم عن بعد والأمان
في `FeatherApp.swift` وملفات `Feather/Utilities/XSign*` و `Feather/Backend/Server/XSign*` توجد إعدادات remote config، لوحة dashboard، سياسات الأمان، التحديث، المصادر، وواجهات خادم محلي. لا توجد مطابقة Android كاملة لهذه الخدمات. يجب نقل فقط الخدمات التي يملك المشروع حق استخدامها، وعدم تضمين أسرار أو مفاتيح خاصة داخل APK.

## معيار إغلاق كل بند
لكل ميزة: تحديد المصدر الأصلي، تنفيذ Kotlin/Android المقابل، ربطها بالتخزين والشبكة، إضافة اختبار، ثم اختبار واجهة على جهاز/محاكي. نجاح Gradle وحده ليس معيار مطابقة.
