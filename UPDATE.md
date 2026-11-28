# Pembaruan otomatis

1. Isi `kUpdateUrl` di `lib/updater.dart` dengan alamat https file `version.json`.
2. Tambahkan izin di `android/app/src/main/AndroidManifest.xml` (di atas tag `<application`):
   ```xml
   <uses-permission android:name="android.permission.INTERNET"/>
   <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>
   ```
3. Setiap rilis: naikkan angka setelah `+` di `pubspec.yaml` (mis. `1.3.0+4`), build APK,
   unggah APK, lalu ubah `version.json` (`build` harus sama dengan angka setelah `+`).

PENTING: pembaruan hanya bisa menimpa aplikasi lama jika APK ditandatangani dengan kunci yang SAMA.
Jangan ganti komputer/hapus `%USERPROFILE%\.android\debug.keystore` tanpa mencadangkannya,
atau buat keystore sendiri.
