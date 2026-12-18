# Tamer Academy

منصة تعليمية للدورات والدروس والتمارين والواجبات، مبنية باستخدام Flutter وFirebase، مع استخدام Supabase لملفات التسليم.

## تنزيل تطبيق Android

حمّل أحدث نسخة APK من صفحة الإصدارات:

[تنزيل APK مباشرة](https://github.com/Tamer7459/tamer-academy/releases/latest/download/app-release.apk)

أو افتح [صفحة جميع الإصدارات](https://github.com/Tamer7459/tamer-academy/releases).

## بناء APK من المصدر

يتطلب البناء تثبيت Flutter وAndroid SDK، وإعداد ملف Firebase Android في `android/app/google-services.json`.

```powershell
flutter pub get
flutter build apk --release
```

بعد نجاح البناء ستجد الملف هنا:

```text
build/app/outputs/flutter-apk/app-release.apk
```

## تشغيل نسخة الويب

```powershell
flutter pub get
flutter run -d chrome
```

## التقنيات

- Flutter / Dart
- Firebase Authentication وCloud Firestore
- Supabase Storage وEdge Functions
