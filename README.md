# RuangScan Mobile: MVVM di Flutter

RuangScan adalah aplikasi untuk mengukur ruangan dan membuat denahnya. Aplikasi mobile ini dipakai petugas lapangan untuk mengukur ruangan (manual dinding per dinding, atau LiDAR), memotret tiap dinding, lalu mengunggah hasilnya. Denah kemudian dirapikan lewat web app. Proyek ini adalah implementasi proposal AFL 1 mata kuliah Mobile Application Development (Universitas Ciputra Online).

Repository ini dikumpulkan untuk AFL 2: implementasi pola arsitektur MVVM (Model-View-ViewModel) dengan package `provider`.

| | |
|---|---|
| Mahasiswa | Moch Mirza Ilham Tontowi (0706012424026) |
| Framework | Flutter 3.47 (Dart 3.13), `provider` 6.1 |
| Test | 86 test lulus (unit, ViewModel, widget); 3 test render gambar hanya jalan dengan `RENDER=1` |

<p>
  <img src="test/screens/out/m04_beranda.png" width="200" alt="Beranda">
  <img src="test/screens/out/m07_ruangan.png" width="200" alt="Daftar ruangan">
  <img src="test/screens/out/e03_denah.png" width="200" alt="Denah">
  <img src="test/screens/out/m11_pratinjau.png" width="200" alt="Pratinjau 3D">
</p>

## 1. Pola MVVM dan komponennya

MVVM memisahkan aplikasi menjadi tiga lapisan dengan arah ketergantungan satu arah: View mengenal ViewModel, ViewModel mengenal Model, dan Model tidak mengenal keduanya.

```mermaid
flowchart LR
  V["View<br/>widget Flutter<br/>(lib/views)"] -- "aksi: context.read()" --> VM["ViewModel<br/>ChangeNotifier<br/>(lib/viewmodels)"]
  VM -- "notifyListeners() → Consumer build ulang" --> V
  VM -- "CRUD" --> R["Repository<br/>(lib/repositories)"]
  R --> E["Entity<br/>(lib/models)"]
  R --> S[("Penyimpanan<br/>JSON lokal / Firebase Auth")]
```

**Model** berisi data dan aturan bisnis yang tidak bergantung pada UI. Di RuangScan, Model terdiri atas dua bagian:

- Entity di `lib/models/`: `Workspace`, `Membership`, `Property`, `Room`, `Opening`, `WallSpec`, `Pillar`, `FloorArea`, ditambah logika denah (`PlanDraft`, `ShapeFactory`, `PerimeterWalk`) dan validasi angka ukur (`units.dart`). Semua file ini murni Dart, tanpa import widget Flutter.
- Repository di `lib/repositories/`: satu interface per entity, masing-masing dengan operasi CRUD, plus implementasi lokalnya.

**ViewModel** (`lib/viewmodels/`) menyimpan state yang dibutuhkan layar dan menyediakan aksi yang bisa dipanggil layar. Setiap ViewModel adalah turunan `ChangeNotifier` dan memanggil `notifyListeners()` setelah state berubah. ViewModel tidak pernah mengimpor widget.

**View** (`lib/views/`) hanya berisi widget. View membaca state lewat `Consumer<...>` dari package `provider`, sehingga widget di dalam `builder` dibangun ulang saat ViewModel berubah. Untuk aksi di dalam callback (misalnya tombol), View memakai `context.read<...>()` agar tidak ikut berlangganan perubahan.

Contoh alur menambah ruangan:

1. Pengguna mengetuk "Ukur ruangan baru" di `RoomsScreen` (View).
2. View memanggil `context.read<RoomViewModel>().addRoom(propertyId, nama)`.
3. `RoomViewModel` meneruskan ke `RoomRepository.add(...)`, menyimpan ruangan baru di state-nya, lalu memanggil `notifyListeners()`.
4. `Consumer<RoomViewModel>` di `RoomsScreen` dan di beranda (jumlah ruangan per properti) dibangun ulang dan menampilkan ruangan baru.

## 2. Struktur folder

```
lib/
  main.dart              inisialisasi Firebase, MultiProvider, RootGate
  models/                Model: entity + logika denah (murni Dart)
  repositories/          Model: interface + implementasi CRUD per entity
  services/              layanan device: kamera, unggah, cara ukur, impor LiDAR
  viewmodels/            ViewModel (ChangeNotifier) + composition root
  views/                 View: layar per fitur
    auth/ home/ measure/ onboarding/ preview/ profile/ rooms/ upload/
    widgets/             komponen bersama (denah 2D, model 3D, tombol, field)
    theme/               token desain (warna, tipografi)
test/
  models/                unit test logika denah dan angka
  repositories/          unit test pesan error Firebase Auth
  services/              unit test adapter LiDAR
  viewmodels/            test ViewModel + CRUD
  widget/                widget test alur layar
  screens/               render layar ke PNG (folder out/)
```

## 3. ViewModel dan layar yang memakainya

| ViewModel | Tanggung jawab | Dipakai oleh View |
|---|---|---|
| `AppViewModel` | start-up, error saat memuat, onboarding, tab beranda | `RootGate`, `OnboardingScreen`, `HomeShell`, `PreviewScreen` |
| `SessionViewModel` | masuk, daftar, Google, keluar, verifikasi email, ganti nama/password, hapus akun | layar `auth/`, `ProfileTab`, `ChangePasswordScreen`, `DeleteAccountScreen`, `VerifyBanner` |
| `WorkspaceViewModel` | workspace aktif, peran pengguna, CRUD workspace dan properti, kuota paket gratis | beranda, `RoomsScreen`, `ProfileTab`, `DeleteAccountScreen` |
| `RoomViewModel` | daftar ruangan, CRUD ruangan, hak hapus per peran | `RoomsScreen`, `MethodScreen`, `MeasureFlow`, `PreviewScreen`, beranda |
| `UploadViewModel` | antrean unggah, progres, status online/offline, coba lagi | `UploadTab`, `HomeShell` (badge), `PreviewScreen`, `ProfileTab` |

Semua ViewModel dan repository dibuat di satu tempat, `lib/viewmodels/view_models.dart` (composition root). `main.dart` hanya memanggil `ViewModels.local(...)` lalu memasang `vms.providers` ke `MultiProvider`. Test memakai composition root yang sama dengan penyimpanan di memori, sehingga test menjalankan kode yang sama dengan aplikasi.

Alur ukur (`MeasureFlow`) menyimpan isian sementara (isi text field, langkah yang sedang aktif) di `State` widget-nya sendiri, karena data itu hanya hidup selama layar terbuka. Setiap kali draf disimpan, layar memanggil `RoomViewModel.saveRoom`.

## 4. CRUD per entity

| Entity | Create | Read | Update | Delete | Di aplikasi |
|---|---|---|---|---|---|
| Workspace | `create` | `forUser` | `update` | `delete` (beserta properti dan ruangan) | Jenis akun, Buat organisasi; Profil → Workspace |
| Property | `add` | `byWorkspace` | `update` | `delete` (beserta ruangan) | Tambah properti; menu ⋮ di daftar ruangan |
| Room | `add` | `all`, `byProperty` | `save` (ukuran, foto, status, nama) | `delete` | Ukur ruangan baru, alur ukur, menu ⋮ di pratinjau |
| Akun | `signUp` | `restore`, `reload` | `updateName`, `changePassword` | `deleteAccount` | Daftar, Profil, Hapus akun |

Data workspace, properti, dan ruangan disimpan di HP (file JSON lewat `LocalDb`). Akun sudah memakai Firebase Auth. Karena ViewModel hanya mengenal interface repository, pindah ke Firestore cukup dengan menulis `FirestoreRoomRepository implements RoomRepository` dan memasangnya di composition root. ViewModel dan View tidak perlu diubah.

## 5. Design pattern lain dan alasannya

Selain MVVM, aplikasi ini memakai lima design pattern. Masing-masing menjawab masalah tertentu di RuangScan.

| Pattern | Lokasi | Masalah yang diselesaikan |
|---|---|---|
| Repository | `repositories/*_repository.dart` | Penyimpanan akan berpindah dari JSON lokal ke Firestore. Dengan interface, perpindahan itu tidak menyentuh ViewModel. Test juga bisa memakai penyimpanan di memori. |
| Observer | semua ViewModel (`ChangeNotifier`) + `Consumer` | Satu perubahan (misalnya ruangan selesai diunggah) harus terlihat di beberapa layar sekaligus: daftar ruangan, beranda, badge tab Unggah. Layar cukup berlangganan dan tidak perlu saling memberi tahu. |
| Strategy | `services/measure_methods.dart`, `PhotoService`, `Uploader` | Ada dua cara ukur (manual dan LiDAR) dengan kontrak sama. HP tanpa LiDAR otomatis hanya menawarkan cara manual. `PhotoService` dan `Uploader` punya versi asli dan versi test. |
| Factory | `models/geometry.dart` (`ShapeFactory`) | Petugas memilih bentuk (persegi, L, U) lalu mengisi beberapa angka. Factory mengubahnya menjadi titik sudut denah, sehingga layar tidak perlu tahu rumus tiap bentuk. |
| Adapter | `services/roomplan_import.dart` | Hasil pindai LiDAR Apple (RoomPlan) memakai matriks 4×4 dalam meter. Adapter mengubahnya ke format denah RuangScan (titik sudut dalam mm, searah jarum jam), sehingga sisa aplikasi hanya mengenal satu format. |

Package `provider` dipilih sesuai brief. Proposal AFL 1 menyebut Riverpod, tetapi keduanya sama-sama memakai `ChangeNotifier` sebagai ViewModel, jadi desain lapisannya tetap sama.

## 6. Dampak MVVM pada struktur kode

Sebelum refactor (commit pertama di repository ini), seluruh state ada di satu kelas `AppState` sepanjang 450 baris. Kelas itu mengurus sesi, workspace, properti, ruangan, antrean unggah, dan onboarding sekaligus, lalu dibagikan ke semua layar lewat `InheritedNotifier`. Satu interface `WorkspaceRepository` juga mengurus workspace sekaligus properti.

| Aspek | Sebelum | Sesudah |
|---|---|---|
| Kelas state | 1 kelas, 450 baris | 5 ViewModel, 76 sampai 177 baris |
| Akibat satu perubahan | setiap perubahan membangun ulang semua layar yang memakai `AppState` | hanya `Consumer` dari ViewModel yang berubah yang dibangun ulang |
| Repository | 2 interface dalam 1 file (86 baris), workspace dan properti dicampur | 5 interface, satu per entity (`workspace`, `property`, `room`, `settings`, `auth`) |
| CRUD | properti dan workspace hanya bisa dibuat dan dibaca | semua entity punya create, read, update, delete |
| Cara layar mengakses state | `AppScope.of(context)` ke satu objek besar | 15 `Consumer`/`ConsumerN` dan 31 `context.read<...>()` ke ViewModel yang spesifik |
| Folder | `core/ data/ app/ features/ widgets/ theme/` | `models/ repositories/ services/ viewmodels/ views/` |

Dampaknya paling terasa pada tiga hal:

1. Perubahan jadi lokal. Menambah fitur ubah dan hapus properti hanya menyentuh `PropertyRepository`, `WorkspaceViewModel`, dan menu di `RoomsScreen`. Kode antrean unggah dan sesi tidak tersentuh, padahal sebelumnya semuanya berada di file yang sama.
2. Test lebih terarah. Test CRUD (`test/viewmodels/crud_test.dart`) menguji ViewModel langsung tanpa membangun widget. Semua 78 test yang ada sebelum refactor tetap lulus setelah refactor, jadi perilaku aplikasi terbukti tidak berubah.
3. Ketergantungan terlihat dari konstruktor. `UploadViewModel` menerima `RoomViewModel`, `Uploader`, dan `NetworkStatus`. Siapa bergantung pada siapa bisa dibaca di composition root dan tidak tersembunyi di dalam satu kelas besar.

Riwayat commit repository ini menunjukkan perubahan langkah demi langkah: kode sebelum MVVM, pemindahan folder, pemecahan `AppState` menjadi ViewModel, lalu penambahan CRUD.

## 7. Cara menjalankan

Kebutuhan: Flutter 3.47 atau lebih baru, ditambah Xcode (iOS simulator), Android SDK (emulator Android), atau Chrome.

```bash
git clone https://github.com/mmirza01-uco/ruangscan-mvvm.git
cd ruangscan-mvvm
flutter pub get

# iOS simulator atau emulator Android yang sedang terbuka
flutter run

# atau di browser
flutter run -d chrome

# semua test
flutter test
```

Akun demo: `demo@ruangscan.id`, password `ruangscan123`. Akun ini berperan sebagai Petugas di workspace SMA Averos, Admin di MTs Sains Algebra, dan Pemilik workspace pribadi "Rumah saya". Ganti workspace lewat chip nama workspace di beranda untuk melihat perbedaan hak tiap peran. Pengguna juga bisa mendaftar akun baru di layar Daftar.

Data contoh untuk akun demo sudah terisi saat aplikasi pertama kali dibuka. Simulator tidak punya kamera, jadi foto dinding diambil dari galeri. Untuk mencoba antrean unggah tanpa sinyal, nyalakan "Mode offline (uji)" di tab Profil.

## 8. Refleksi

Sebelum tugas ini, semua state RuangScan saya taruh di satu kelas `AppState`. Cara itu terasa cepat di awal, tetapi setiap fitur baru membuat kelas tersebut makin panjang, dan saya harus membaca 450 baris untuk mengubah satu hal kecil. Memecahnya menjadi lima ViewModel memaksa saya menjawab pertanyaan yang sebelumnya saya hindari: data ini milik siapa, dan siapa yang boleh mengubahnya.

Tantangan terbesar adalah ketergantungan antar-ViewModel. Saat properti dihapus, ruangan di dalamnya juga harus hilang dari `RoomViewModel`. Kalau kedua ViewModel saling memanggil, muncul ketergantungan melingkar. Solusinya, `RoomViewModel` mendengarkan `WorkspaceViewModel` dan memuat ulang data dari repository setiap kali ada penghapusan. Tantangan lain adalah menjaga perilaku aplikasi tetap sama selama refactor, dan di sini 78 test yang sudah ada sangat membantu karena setiap langkah bisa langsung dicek.

Pelajaran utama saya: manfaat MVVM paling terasa saat perubahan berikutnya datang. Fitur ubah dan hapus properti, misalnya, cukup menyentuh tiga file.
