# KotaKu Lapor — Design System & UI/UX Specification (`../../Users/USER/Downloads/design.md`)

Panduan desain antarmuka untuk aplikasi Flutter **KotaKu Lapor (4 Aktor: Warga, Operator, Petugas, Admin)** menggunakan **Material 3**. Dokumen ini dirancang agar tampilan tetap ringkas, nyaman dilihat dalam waktu lama, mudah dipahami lintas usia, konsisten antar-halaman, dan siap diterapkan langsung pada implementasi Flutter maupun pembuatan *screen* di Google Stitch.

---

## 1. Arah Visual & Aturan Anti-Slop

Desain mengikuti pendekatan **civic-utility modern**: bersih, padat informasi namun tetap lega, mengutamakan keterbacaan di luar ruangan (cahaya matahari) maupun malam hari.

**Prinsip Utama:**
- **Fungsionalitas di atas dekorasi:** Setiap elemen di layar harus memiliki fungsi langsung (membaca status, memfilter, melapor, menugaskan, atau memverifikasi).
- **Keterhubungan alur yang jelas:** Pengguna selalu tahu sedang berada di peran apa, status laporan saat ini apa, dan tombol aksi berikutnya apa.
- **Kenyamanan mata:** Menghindari putih murni menyilaukan (`#FFFFFF`) sebagai latar utama halaman; menggunakan kanvas abu-abu dingin lembut (`#F7F9FB`) dengan kartu putih bersih (`#FFFFFF`) dan garis tepi tipis (`1 px`) alih-alih bayangan tebal.

**Aturan Ketat Anti-Slop (Wajib Diterapkan di Semua Layar):**
- **Tanpa teks basa-basi / *filler*:** Dilarang menulis slogan motivasional (*"Bersama bangun kota impian!"*, *"Halo pahlawan kota!"*, *"Selamat datang kembali!"*). Gunakan label lugas berbasis aksi (*"Laporan Sekitar"*, *"Buat Laporan"*, *"Antrean Verifikasi"*).
- **Tanpa emoji:** Dilarang menggunakan emoji pada judul, tombol, chip, status, atau pesan error. Gunakan ikon vektor **Material Symbols Rounded** (`outlined` untuk nonaktif, `filled` untuk aktif).
- **Tanpa efek visual berlebihan:** Dilarang memakai gradasi latar warna-warni, *glassmorphism*, *neon glow*, atau bayangan kartu berat.
- **Tanpa kartu metrik hiasan (*vanity KPI*):** Hanya tampilkan angka yang benar-benar dibutuhkan untuk mengambil keputusan (misalnya jumlah tugas menunggu verifikasi atau jumlah laporan aktif).
- **Tanpa ilustrasi kosong raksasa:** *Empty state* cukup memakai satu ikon tipis `40 dp`, satu baris penjelasan lugas, dan satu tombol aksi jika relevan.

---

## 2. Design Tokens (Light & Dark Mode)

Palet utama menggunakan **Calm Civic Teal (`#0F6E6E`)** yang ramah di mata, membedakan aplikasi layanan kota dari warna merah/biru generik, serta memiliki kontras teks minimal **WCAG AA (≥ 4.5:1)** dan **AAA (≥ 7:1)** untuk teks utama.

```yaml
color_tokens:
  light:
    background: "#F7F9FB"        # Kanvas halaman utama (nyaman di mata)
    surface: "#FFFFFF"           # Kartu, bottom sheet, app bar
    surface_subtle: "#EEF2F6"    # Input field, chip nonaktif, latar tabel
    border: "#D8E0E8"            # Garis pemisah 1px antar-komponen
    text_primary: "#0F172A"      # Kontras 16.4:1 terhadap surface
    text_secondary: "#475569"    # Kontras 7.1:1 terhadap surface
    text_muted: "#64748B"        # Metadata waktu & label sekunder (≥ 4.6:1)
    primary: "#0F6E6E"           # Aksi utama, tab aktif, FAB (kontras 5.9:1 dengan putih)
    primary_hover: "#0B5555"
    primary_soft: "#E6F4F4"      # Latar chip aktif & highlight lembut
    on_primary: "#FFFFFF"
    danger: "#B91C1C"            # Hapus, suspend, error validasi
    danger_soft: "#FEE2E2"

  dark:
    background: "#0F1419"        # Slate gelap rendah silau (bukan hitam pekat #000000)
    surface: "#171E26"           # Kartu & bottom bar
    surface_subtle: "#222C37"    # Input field & chip nonaktif
    border: "#2E3A47"
    text_primary: "#F1F5F9"
    text_secondary: "#CBD5E1"
    text_muted: "#94A3B8"
    primary: "#2DD4BF"           # Teal lembut dengan kontras tinggi di mode gelap
    primary_soft: "#133638"
    on_primary: "#062424"
    danger: "#F87171"
    danger_soft: "#3B181A"

status_tokens:
  public_report_status:
    dilaporkan:
      bg_light: "#E0F2FE"
      text_light: "#075985"
      icon: "campaign"
    diproses:
      bg_light: "#FEF3C7"
      text_light: "#92400E"
      icon: "engineering"
    selesai:
      bg_light: "#DCFCE7"
      text_light: "#166534"
      icon: "check_circle"
    tidak_dapat_diselesaikan:
      bg_light: "#F1F5F9"
      text_light: "#334155"
      icon: "block"
    dihapus_admin:
      bg_light: "#FEE2E2"
      text_light: "#991B1B"
      icon: "delete_outline"

  internal_assignment_status:
    menunggu_diterima:   { bg: "#F1F5F9", text: "#334155" }
    diterima:            { bg: "#E0F2FE", text: "#075985" }
    dalam_pengerjaan:    { bg: "#FEF3C7", text: "#92400E" }
    menunggu_verifikasi: { bg: "#EDE9FE", text: "#5B21B6" }
    perlu_revisi:        { bg: "#FEE2E2", text: "#991B1B" }
    terverifikasi:       { bg: "#DCFCE7", text: "#166534" }

typography:
  font_primary: "Plus Jakarta Sans"   # Fallback: Inter / Roboto
  font_mono: "JetBrains Mono"         # Khusus koordinat GPS, ID laporan, angka tabel
  scale:
    page_title:    { size: 20, weight: 600, line_height: 1.3 }
    section_title: { size: 16, weight: 600, line_height: 1.35 }
    card_title:    { size: 15, weight: 600, line_height: 1.35 }
    body:          { size: 14, weight: 400, line_height: 1.5 }
    label:         { size: 13, weight: 500, line_height: 1.3 }
    caption:       { size: 12, weight: 400, line_height: 1.35 } # Batas minimum global: 12sp

layout:
  grid_unit: 4
  screen_padding_x: 16
  section_gap: 20
  card_padding: 12
  card_gap: 10
  radius_card: 12
  radius_button: 10
  radius_chip: 8
  radius_input: 10
  min_touch_target: 48
```

---

## 3. Standar Aksesibilitas & Anti-Overflow

- **Target Sentuh Minimum 48 × 48 dp:** Semua tombol, chip filter, ikon navigasi, tombol upvote, dan baris daftar wajib memiliki area ketuk minimal `48 dp`.
- **Informasi Tidak Hanya Mengandalkan Warna:** Setiap status laporan (`Dilaporkan`, `Diproses`, `Selesai`, `Tidak Dapat Diselesaikan`) selalu menampilkan kombinasi **warna latar + ikon + label teks** agar ramah bagi pengguna buta warna.
- **Tahan Skala Teks hingga 2.0x:** Seluruh teks panjang pada baris horizontal dibungkus `Expanded` atau `Flexible` dengan `maxLines` dan `TextOverflow.ellipsis`; grup chip kategori/filter menggunakan `Wrap` atau `SingleChildScrollView(scrollDirection: Axis.horizontal)`.
- **Struktur Anti-Overflow Wajib:** Semua halaman formulir dibungkus `SafeArea` + `SingleChildScrollView`; daftar panjang selalu menggunakan `ListView.builder`; halaman chat menggunakan `resizeToAvoidBottomInset: true`; gambar menggunakan `AspectRatio(16/9)` atau `4/3` dengan `BoxFit.cover`.
- **Dukungan Pembaca Layar (TalkBack):** Tombol berbasis ikon (tutup, kompas, lokasi saya, flag, ekspor PDF) wajib memiliki `Semantics(label: ...)` atau `tooltip` berbahasa Indonesia.

---

## 4. Arsitektur Navigasi & Keterhubungan 4 Peran

Setiap peran mendapat **bilah navigasi bawah (`NavigationBar` Material 3) yang ringkas (maksimal 4–5 tab)** di dalam satu `ShellRoute`, sehingga pengguna langsung melihat ruang kerja utamanya tanpa menu bertingkat yang membingungkan.

| Peran | Tab 1 | Tab 2 | Tab 3 | Tab 4 | Tab 5 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Warga** | Beranda (`/home`) | Peta (`/map`) | Lapor (`/report/new`) | Asisten (`/ai`) | Profil (`/profile`) |
| **Operator** | Beranda (`/home`) | Peta (`/map`) | Moderasi (`/admin/moderation`) | Profil (`/profile`) | — |
| **Petugas** | Tugas (`/officer/tasks`) | Riwayat (`/officer/history`) | Notifikasi (`/notifications`) | Profil (`/profile`) | — |
| **Admin** | Moderasi (`/admin/moderation`) | Akun (`/admin/users`) | Statistik (`/admin/stats`) | Beranda (`/home`) | Profil (`/profile`) |

**Keterhubungan Alur Utama Antar-Layar:**
1. **Alur Warga:** `HomePage` / `MapPage` → tap kartu/marker → `ReportDetailPage` (upvote, komentar, flag, PDF) · atau tap tab **Lapor** → `CreateReportPage` → kirim → otomatis diarahkan ke `ReportDetailPage`.
2. **Alur Operator:** `HomePage` / `MapPage` / `AdminModerationPage` → tap laporan → `ReportDetailPage` → tap **"Tugaskan Petugas"** → `OperatorAssignmentPage` (status publik menjadi *Diproses*) · saat bukti masuk dari notifikasi → `OperatorVerificationPage` → **Setujui** (*Selesai* / *Tidak Dapat Diselesaikan*) atau **Minta Revisi**.
3. **Alur Petugas:** `OfficerTaskListPage` → tap kartu tugas → `OfficerTaskDetailPage` (terima tugas, navigasi peta, unggah foto bukti, isi catatan, tekan **Kirim Laporan**) → otomatis pindah ke `OfficerTaskHistoryPage`.
4. **Alur Admin:** `AdminModerationPage` (tinjau flag → *Soft-Delete* `<telah dihapus admin>` / *Pin* / Abaikan) · `AdminUsersPage` (cari akun → ubah role **Warga / Operator / Petugas** atau *Suspend*) · `AdminStatsPage` (pantau grafik penyelesaian kota).

---

## 5. Komponen Bersama (Reusable UI Patterns)

| Komponen | Anatomi & Aturan Visual |
| :--- | :--- |
| **`ReportCard`** | Kartu putih `1 px border`, padding `12 dp`. Baris atas: badge kategori + `StatusBadge` + ikon *pin* (jika disematkan). Tengah: thumbnail `88 × 88 dp` (kiri, `radius 8 dp`) sejajar dengan judul maks 2 baris + ringkasan AI 1 baris + alamat ringkas (kanan). Bawah: jumlah dukungan, jumlah komentar, jarak (`1.2 km`), dan waktu relatif (`2 jam lalu`). |
| **`StatusBadge`** | Pil ringkas (`padding: 8×4 dp`, `radius: 8 dp`) berisi ikon `14 dp` + label status `12 sp` tebal. Konsisten di Feed, Peta, Detail, dan Laporan Saya. |
| **`OfflineBanner`** | Pita tipis `32 dp` tepat di bawah `AppBar` saat offline: latar kuning lembut (`#FEF3C7`), teks `#92400E` *"Mode offline — 2 laporan menunggu sinkron"* + tombol teks *"Sinkronkan"*. |
| **`ReportTimeline`** | Daftar vertikal linimasa dengan garis penghubung `2 px` di kiri. Setiap titik menampilkan status, waktu, nama aktor (Warga/Operator/Petugas), dan catatan singkat. |
| **`BeforeAfterSlider`** | Rasio `16:9`, garis pembagi vertikal putih `2 px` dengan pegangan bulat `36 dp` di tengah, label kecil `Sebelum` (kiri atas) dan `Sesudah` (kanan atas) pada latar scrim gelap `75%`. |
| **`SoftDeletedBlock`** | Saat konten dihapus Admin, kartu/komentar tidak hilang; foto disembunyikan dan isi teks diganti blok netral berbingkai tipis bertuliskan `<telah dihapus admin>` dalam gaya miring abu-abu. |
| **`EmptyStateView`** | Terpusat, kompak (maks tinggi `180 dp`): ikon outline `40 dp`, 1 judul ringkas (`15 sp`), 1 kalimat keterangan (`13 sp`), dan 1 tombol aksi opsional. |

---

## 6. Spesifikasi Layout per Halaman (19 Halaman)

### 6.1 Halaman Umum & Autentikasi

**1. `SplashPage` (`/splash`)**
- Latar `#F7F9FB`, logo vektor **KotaKu Lapor** (`64 dp`) + nama aplikasi (`20 sp`), indikator muat tipis di bawahnya. Tanpa teks promosi. Otomatis pindah ke `/login` atau tab utama sesuai peran.

**2. `LoginPage` & `RegisterPage` (`/login`)**
- Layout vertikal bersih dalam `SingleChildScrollView` dengan padding atas `40 dp`.
- Header ringkas: logo kecil `36 dp` + judul *"Masuk"* / *"Daftar Akun"*.
- Form kompak: field **Email**, **Kata Sandi** (dengan ikon tampil/sembunyi), dan **Nama Lengkap** (khusus daftar), tombol primer lebar penuh (`height: 48 dp`), tautan *"Lupa kata sandi?"*, dan tautan pindah Masuk/Daftar.
- Khusus mode debug: pemisah tipis + 4 chip ringkas *"Demo: Warga / Operator / Petugas / Admin"* di bagian bawah agar pengujian 4 aktor cepat.

**3. `NotificationPage` (`/notifications`)**
- `AppBar`: judul *"Notifikasi"* + tombol teks *"Tandai semua dibaca"*.
- Daftar vertikal dengan pemisah `1 px`. Item belum dibaca diberi titik teal `8 dp` di kiri dan latar `#E6F4F4` sangat tipis; berisi ikon jenis notifikasi (komentar, penugasan, revisi, verifikasi, moderasi), teks 2 baris, dan waktu. Ketuk langsung membuka `ReportDetailPage`, `OperatorVerificationPage`, atau `OfficerTaskDetailPage`.

**4. `ProfilePage` (`/profile`)**
- Bagian atas kompak (horizontal): avatar `56 dp`, nama, email, dan badge peran (*Warga / Operator / Petugas / Admin*) + tombol ikon edit profil.
- Baris statistik 3 kolom (hanya angka nyata): *Laporan*, *Dukungan*, *Poin* + baris chip lencana aktif.
- Daftar menu bersih (ListTile `52 dp`): **Laporan Saya** (khusus Warga), **Notifikasi**, **Pengaturan**, dan tombol teks **Keluar** (warna merah `#B91C1C` di bawah).

**5. `SettingsPage` (`/settings`)**
- Dikelompokkan dalam 3 subjudul tipis (*Tampilan*, *Sensor & Data*, *Tentang*):
  - Pilihan Tema (`Sistem / Terang / Gelap`) dengan `SegmentedButton`.
  - Pilihan Bahasa (`Indonesia / English`).
  - Sakelar (`SwitchListTile`) **Guncang HP untuk Lapor Cepat** (default: nonaktif).
  - Aksi **Hapus Cache & Riwayat Chat** (dengan dialog konfirmasi).
  - Baris **Informasi Aplikasi & Atribusi OpenStreetMap**.

---

### 6.2 Halaman Warga

**6. `HomePage` — Feed Forum (`/home`)**
- `AppBar`: judul *"KotaKu Lapor"* (kiri), ikon **Notifikasi** dengan badge angka (kanan).
- Baris pencarian kompak (`height: 44 dp`, placeholder *"Cari laporan atau jalan..."*) + tombol ikon **Urutkan** (*Terbaru / Terdekat / Dukungan Terbanyak*).
- Baris chip filter horizontal: *Semua*, *Jalan*, *Sampah*, *Banjir*, *Lampu*, *Fasilitas*, *Pohon* + filter dropdown status.
- Jika ada laporan disematkan (*pinned*) oleh Admin, tampil paling atas dengan label tipis *"Disematkan"* (`border` teal tipis).
- Daftar `ReportCard` dengan *pull-to-refresh* dan *infinite scroll*.

**7. `MapPage` — Peta Situasi (`/map`)**
- Peta OpenStreetMap penuh (`Expanded`).
- Overlay atas (mengambang rapi, padding `12 dp`): kolom cari alamat Nominatim + baris chip filter kategori/status transparan tipis.
- Tombol pil tengah atas (muncul saat peta digeser jauh): **"Cari di area ini"**.
- Kontrol kanan bawah: tombol lingkaran **Reset Utara / Kompas** dan **Lokasi Saya** (`48 × 48 dp`).
- Ketuk marker memunculkan `DraggableScrollableSheet` kompak: thumbnail, judul, `StatusBadge`, alamat, dan tombol **"Lihat Detail"** (Warga/Admin) atau **"Tugaskan"** (Operator).

**8. `CreateReportPage` (`/report/new`)**
- `AppBar`: tombol batal (menyimpan draft otomatis jika ada isian) + judul *"Buat Laporan"*.
- Urutan form linear yang efisien:
  1. **Foto Bukti:** Area ambil foto `16:9` (tombol **Kamera** & **Galeri**). Setelah foto terpilih, muncul tombol sekunder **"Analisis dengan AI"** (1 klik mengisi kategori, urgensi, dan draf deskripsi).
  2. **Lokasi:** Mini map interaktif `160 dp` dengan pin tengah yang bisa digeser + teks alamat hasil geocoding + indikator akurasi GPS & arah kompas.
  3. **Detail Laporan:** Chip pilihan **Kategori**, slider/pilihan **Tingkat Keparahan (1–5)**, input **Judul**, input **Deskripsi** (dilengkapi ikon mikrofon *voice input*), dan sakelar **Kirim sebagai Anonim**.
  4. Jika terdeteksi laporan serupa < 100 m, tampilkan banner peringatan ringkas dengan tautan *"Lihat laporan serupa"*.
- Tombol primer tetap di bawah (*sticky bottom bar*): **"Kirim Laporan"**.

**9. `ReportDetailPage` (`/report/:id`)**
- `AppBar`: tombol kembali + menu titik tiga (*Bagikan*, *Ekspor PDF*, *Laporkan Konten / Flag*, serta *Edit/Hapus* jika milik sendiri dan status masih Dilaporkan).
- Media atas: foto utama `16:9` (otomatis berubah menjadi **`BeforeAfterSlider`** jika sudah ada foto bukti terverifikasi).
- Blok informasi: `StatusBadge` + chip kategori + tingkat keparahan, judul (`18 sp`), waktu, nama pelapor (atau *Warga Anonim*), ringkasan AI (1 baris beraksen garis kiri teal), dan deskripsi lengkap.
- Blok lokasi kompak: mini map statis `120 dp`, alamat, indikator arah kompas (`Timur Laut 45°`), dan tombol sekunder **"Petunjuk Arah"**.
- Baris aksi konteks peran:
  - **Warga:** Tombol **Dukung (Upvote)** dengan hitungan + jumlah komentar.
  - **Operator:** Tombol primer **"Tugaskan Petugas"** (jika *Dilaporkan*) atau **"Verifikasi Bukti"** (jika *Menunggu Verifikasi*).
  - **Admin:** Tombol sekunder **"Sematkan (Pin)"** dan tombol merah **"Hapus Laporan"**.
- Bagian **Linimasa Status** (`ReportTimeline`) diikuti daftar **Komentar** (komentar terhapus tampil sebagai `<telah dihapus admin>`) dan bar input komentar tetap di bawah.

**10. `MyReportsPage` (`/my-reports`)**
- `TabBar` 4 tab ringkas: *Dilaporkan*, *Diproses*, *Selesai*, *Draft*.
- Kartu laporan milik sendiri; item offline menampilkan label *"Menunggu sinkron"* dan tombol *"Coba Lagi"*. Pada tab Draft, ketuk langsung melanjutkan pengisian di `CreateReportPage`.

**11. `AiAssistantPage` (`/ai`)**
- `AppBar`: judul *"Asisten Kota"* + tombol ikon hapus riwayat chat.
- Saat riwayat kosong: 3 chip pertanyaan cepat (*"Cara melaporkan lampu jalan mati"*, *"Kategori masalah apa saja?"*, *"Alur penanganan laporan"*).
- Gelembung chat bersih: pengguna di kanan (latar `#0F6E6E`, teks putih), asisten di kiri (latar `#FFFFFF`, border `1 px`). Input teks tetap di bawah dengan `resizeToAvoidBottomInset: true`.

---

### 6.3 Halaman Operator

**12. `OperatorAssignmentPage` (`/operator/assign/:id`)**
- Ringkasan laporan di atas (kompak, tidak dapat diedit): thumbnail foto awal, judul, kategori, nama jalan & alamat GPS.
- Form penugasan:
  - **Pilih Petugas Aktif:** Dropdown / daftar radio petugas dengan jumlah tugas aktif masing-masing agar distribusi merata.
  - **Prioritas Penanganan:** `SegmentedButton` (*Rendah / Sedang / Tinggi*).
  - **Catatan Instruksi:** Input teks opsional untuk arahan lapangan.
- Tombol primer tetap di bawah: **"Kirim Penugasan"** (mengubah status publik menjadi *Diproses*).

**13. `OperatorVerificationPage` (`/operator/verification/:id`)**
- Perbandingan foto **`BeforeAfterSlider`** (foto awal warga vs foto bukti Petugas) atau galeri foto bukti.
- Blok ringkasan hasil kerja: nama Petugas, waktu pengiriman, catatan penanganan/alasan kendala, dan lokasi.
- Input **Catatan Verifikasi / Revisi** (wajib diisi jika memilih revisi).
- Dua tombol aksi sejajar di bawah (jelas tanpa ambigu):
  - Tombol sekunder merah-lembut: **"Minta Revisi"** (status internal menjadi *Perlu Revisi*).
  - Tombol primer teal: **"Setujui & Tutup"** (memilih status publik akhir: *Selesai* atau *Tidak Dapat Diselesaikan*).

---

### 6.4 Halaman Petugas

**14. `OfficerTaskListPage` (`/officer/tasks`)**
- `AppBar`: judul *"Tugas Saya"*.
- Baris chip filter horizontal berbasis status internal: *Semua*, *Menunggu*, *Diterima*, *Dikerjakan*, *Revisi*, *Verifikasi*.
- Kartu tugas ringkas: badge prioritas + chip status internal (tugas *Perlu Revisi* diberi garis tepi merah tipis di kiri agar langsung menonjol), judul masalah, nama jalan, jarak dari lokasi petugas, dan waktu ditugaskan.

**15. `OfficerTaskDetailPage` (`/officer/tasks/:id`)**
- Jika status *Perlu Revisi*, tampilkan banner peringatan di paling atas berisi catatan revisi dari Operator.
- Blok info tugas: foto awal, judul, kategori, instruksi Operator, alamat lengkap + tombol **"Buka Navigasi"** (`url_launcher`).
- Kontrol progres bertahap (hanya 1 tombol primer aktif sesuai tahap agar tidak membingungkan):
  - Tahap 1 (*Menunggu Diterima*): tombol **"Terima Tugas"**.
  - Tahap 2 (*Diterima*): tombol **"Mulai Pengerjaan"**.
  - Tahap 3 (*Dalam Pengerjaan* / *Perlu Revisi*): bagian unggah **Foto Bukti Lapangan** (bisa lebih dari 1 foto), pilihan hasil (*Selesai Ditangani* / *Kendala di Lapangan*), input **Catatan Penanganan / Alasan**, dan tombol primer **"Kirim Laporan ke Operator"**.

**16. `OfficerTaskHistoryPage` (`/officer/history`)**
- Daftar kronologis tugas yang sudah dikirim ke Operator, menampilkan status akhir (*Menunggu Verifikasi*, *Perlu Revisi*, *Terverifikasi*), tanggal selesai, dan ringkasan catatan Operator.

---

### 6.5 Halaman Admin

**17. `AdminModerationPage` (`/admin/moderation`)**
- `TabBar` 2 tab: *Laporan Di-Flag* dan *Komentar Di-Flag*.
- Setiap item menampilkan cuplikan konten, alasan flag dari warga, jumlah pelapor, dan waktu.
- Baris tombol aksi langsung pada kartu (khusus Admin; Operator hanya melihat tab tinjau & tombol *Detail/Tugaskan*):
  - **"Abaikan Flag"** (sekunder)
  - **"Hapus Konten"** (merah — dialog konfirmasi singkat, lalu konten berubah menjadi `<telah dihapus admin>`).
  - Opsi **"Sematkan (Pin)"** tersedia pada detail laporan.

**18. `AdminUsersPage` (`/admin/users`)**
- Kolom pencarian nama/email + baris chip filter peran (*Semua*, *Warga*, *Operator*, *Petugas*, *Admin*).
- Daftar baris pengguna kompak (`height: ~68 dp`): avatar inisial, nama, email, badge peran saat ini, dan status (*Aktif / Suspended*).
- Ketuk baris membuka *bottom sheet* **Kelola Akun**:
  - Pilihan **Ubah Role** (`Warga / Operator / Petugas`) dengan tombol simpan.
  - Sakelar **Nonaktifkan Akun (Suspend)** dengan dialog konfirmasi.

**19. `AdminStatsPage` (`/admin/stats`)**
- Filter rentang waktu ringkas di atas (*7 Hari / 30 Hari / Semua*).
- Baris ringkasan 2×2 kompak (hanya metrik operasional nyata): *Total Laporan*, *Sedang Diproses*, *Selesai Terverifikasi*, dan *Rasio Penyelesaian (%)*.
- Grafik batang horizontal (`fl_chart`) **Distribusi per Kategori** (label jelas, tanpa tumpang tindih).
- Grafik donat (`fl_chart`) **Proporsi Status Publik** dengan legenda teks + angka di sampingnya.
