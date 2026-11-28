# SHIZAI MANAGER

Aplikasi Android (Flutter) offline untuk database referensi kebutuhan material produksi (BOM).
SQLite lokal (sqflite), Material 3, tema Navy Blue.

## Build APK

Prasyarat: Flutter stable (>= 3.27), Android SDK, JDK 17.

```bash
cd shizai_manager
chmod +x build_apk.sh
./build_apk.sh
```

Hasil: `build/app/outputs/flutter-apk/app-release.apk` — salin ke HP dan instal
(aktifkan "Install dari sumber tidak dikenal").

Langkah manual (setara):

```bash
flutter create --platforms=android --org com.shizai --project-name shizai_manager .
rm -f test/widget_test.dart
# ubah android:label di android/app/src/main/AndroidManifest.xml menjadi "SHIZAI MANAGER"
flutter pub get
flutter run                    # uji di HP/emulator
flutter build apk --release
```

Catatan: `flutter create .` hanya menambah folder `android/`; file `lib/` dan `pubspec.yaml` tidak ditimpa.
APK memakai debug key (cukup untuk pemakaian internal). Untuk rilis ke Play Store, siapkan keystore sendiri.

## Struktur

- `lib/db.dart` — skema SQLite (products, materials, product_materials, categories), CRUD, pencarian, export/import
- `lib/backup.dart` — simpan/bagikan/baca file JSON
- `lib/pages/` — Home, Produk, Form Produk, Item Material, Detail, Cari Shizai, Pengaturan, Master Shizai

## Backup

Pengaturan → Export ke JSON / Bagikan backup / Import dari JSON.
Import selalu meminta konfirmasi; pilih **Gabungkan** (data lama aman) atau **Ganti semua** (konfirmasi ganda).
Foto produk tidak ikut di JSON.
