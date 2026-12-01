# RuangScan mobile (Flutter)

Aplikasi HP untuk mengambil data ruangan: ukur manual (atau LiDAR), foto tiap dinding, lalu unggah. Edit denah dilakukan di web app.

Status 24 Nov 2026: semua alur Must jalan dengan **data lokal** (belum tersambung ke Firebase). 30 test lulus.

## Menjalankan

1. Buka DeviceHub (simulator), lalu dari folder ini: `flutter run`
2. Akun demo: `demo@ruangscan.id` / `ruangscan123` (Petugas di SMA Averos, Admin di MTs Sains Algebra, punya workspace Pribadi "Rumah saya").
3. Test: `flutter test`. Render semua layar ke PNG untuk dicek: `RENDER=1 flutter test test/screens --update-goldens` (hasil di `test/screens/out/`, hapus setelah dicek).

Simulator tidak punya kamera, jadi foto otomatis dipilih dari galeri.

## Layar yang sudah jadi

| Hi-fi | Layar | File |
|---|---|---|
| S01 | Pengenalan (sekali saat pertama buka) | `features/onboarding/` |
| M01–M03 | Masuk, Daftar, Jenis akun | `features/auth/` |
| M04, M05, M06 | Beranda Organisasi, Beranda Pribadi, Pilih workspace | `features/home/home_shell.dart` |
| M07 | Daftar ruangan (cari + 3 filter) | `features/rooms/` |
| M08 | Pilih cara ukur (manual / LiDAR) | `features/measure/method_screen.dart` |
| M10a–M10e | Bentuk, ukuran, keliling dinding, pintu dan jendela, tinggi dan foto | `features/measure/measure_flow.dart` |
| M11 | Pratinjau 3D (bisa diputar) + ringkasan | `features/preview/`, `widgets/room_3d.dart` |
| M12 | Antrean unggah | `features/upload/` |
| — | Profil (keluar, mode offline uji) | `features/profile/` |
| S02–S04, S06–S11, S13 | Kosong, offline, izin kamera, validasi angka, keluar = draf, toast, gagal memuat, kuota gratis | tersebar di layar terkait |

Belum: S05 skeleton (data lokal langsung tampil, jadi tidak perlu), S12 akses dicabut (butuh server), M09 layar pindai LiDAR (butuh kode Swift + iPhone ber-LiDAR).

## Arsitektur

```
lib/
  core/       model data, geometri denah, angka (murni Dart, tanpa Flutter UI)
  data/       penyimpanan lokal, repository, foto, unggah, cara ukur, impor RoomPlan
  app/        AppState: satu sumber kebenaran untuk seluruh layar
  features/   layar per fitur
  widgets/    komponen bersama (chip status, denah 2D, model 3D, tombol, field ukur)
  theme/      token desain dari hi-fi (warna semen + hijau, IBM Plex)
```

Format denah sama dengan web editor (`docs/spek-editor-web.md`): titik sudut dalam mm searah jarum jam, dinding i = sudut i ke i+1 (D1, D2, ...), bukaan = dinding + jarak dari sudut awal + lebar.

## Design pattern (bahan AFL 2)

1. **Repository** (`data/repositories.dart`): layar hanya mengenal `WorkspaceRepository` dan `RoomRepository`. Versi lokal sekarang (`Local...`), versi Firestore nanti; layar tidak berubah.
2. **Strategy** (`data/measure_methods.dart`): `ManualMethod` dan `LidarMethod` punya kontrak yang sama (`isAvailable`). Juga `PhotoService` dan `Uploader` (versi asli vs versi test).
3. **Factory** (`core/geometry.dart`, `ShapeFactory`): bentuk + beberapa angka diubah jadi titik sudut (persegi, L, U).
4. **Observer** (`app/app_state.dart`): `AppState` adalah `ChangeNotifier`; layar mendengarkan lewat `AppScope` (InheritedNotifier) dan menggambar ulang saat data berubah.
5. **Adapter** (`data/roomplan_import.dart`): mengubah format CapturedRoom Apple (matriks 4×4, meter) ke format denah kita (mm, searah jarum jam).

## Yang masih sementara (diganti saat Firebase siap)

| Sekarang | Nanti |
|---|---|
| `FakeAuthRepository` (akun di memori, hilang saat app ditutup; sesi tetap tersimpan) | Firebase Auth |
| `LocalDb` (satu file JSON di HP) | Firestore (+ cache offline bawaan) |
| `FakeUploader` (cek foto ada, lalu pura-pura mengirim) | Firebase Storage + Firestore |
| Mode offline lewat sakelar di Profil | Deteksi sinyal sungguhan |
| LiDAR: data contoh `assets/samples/roomplan_kelas.json` | Kode Swift RoomPlan lewat MethodChannel `ruangscan/roomplan` |

## Keputusan kecil yang diambil saat membangun

- Bentuk U butuh 5 ukuran (hi-fi menulis 6): kedua kaki dianggap sama panjang.
- Owner/Admin boleh menambah properti dari HP selama web app belum ada.
- Foto diperkecil di HP (maks 1600 px, kualitas 70) sebelum disimpan.
- Unggah butuh tinggi plafon + 1 foto per dinding; tanpa itu tombolnya jadi "Lengkapi".
- Tidak memakai Riverpod/Drift dari proposal AFL 1: state cukup dengan `ChangeNotifier` bawaan Flutter, penyimpanan cukup file JSON. Lebih sedikit dependensi. Bisa dijelaskan di laporan sebagai keputusan desain.
