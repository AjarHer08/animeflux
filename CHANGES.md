# Changelog

## 1.3.3

- MangaDex: bila koneksi ke api.mangadex.org gagal/timeout (sering karena DNS diblokir ISP), aplikasi otomatis mencoba lagi lewat DNS-over-HTTPS Cloudflare; bila tetap gagal, pesan menjelaskan cara memakai DNS pribadi/VPN.

## 1.3.2

- Terjemahan komik lebih andal: gambar webtoon tinggi dipotong sebelum OCR, banyak balon dikirim sekaligus per permintaan, ulang otomatis saat dibatasi, dan halaman yang sudah di-scroll jauh tidak diproses.
- MeioNovels: situs memblokir pembacaan otomatis (daftar chapter dimuat JS "untuk mencegah penyalinan otomatis", robots.txt melarang /baca/ dan /jelajahi). Aplikasi tidak lagi mencoba menembusnya; tersedia tombol "Baca di browser".

## 1.3.1

- Novel MeioNovels: daftar chapter yang dimuat lewat JavaScript kini terbaca (WebView tersembunyi + pola `/baca/arsip/`).
- Termasuk semua fitur 1.3.0 (terjemahan balon komik dan novel).

## 1.3.0

- **Terjemahan balon teks komik**: ikon terjemah di bar atas pembaca. OCR membaca tiap balon (Latin, Jepang, Korea, Mandarin) lalu teks terjemahan menimpa balon aslinya.
- **Terjemahan novel**: ikon terjemah di pembaca novel (ketuk lagi untuk teks asli).
- Pengaturan > Terjemahan: mesin online (Google Translate) atau di perangkat (ML Kit, offline setelah model terunduh), bahasa tujuan, dan bahasa teks di gambar.
- Catatan: build iOS belum disesuaikan untuk paket ML Kit.

## 1.2.0

- **MangaDex** ditambahkan sebagai sumber komik (API resmi): jelajah, cari, filter genre/status/tipe, detail, dan baca. Bahasa chapter bisa dipilih di Pengaturan (Indonesia, Inggris, raw).
- **Novel** (sumber MeioNovels): pilihan **Komik | Novel** di tab Komik, dengan jenis, urutan, status, genre, dan pencarian. Favorit dan Riwayat punya segmen Novel.
- **Pembaca novel dengan latar kustom**: tema siap pakai, warna sendiri (RGB), atau gambar dari galeri + redaman; ukuran huruf, jarak, margin, font; posisi baca tersimpan.
- Chapter novel berkoin/terkunci hanya ditandai, tidak dilewati.
- Parser MeioNovels berbasis pola URL karena HTML situs belum bisa dipastikan; kirim contoh halaman bila ada yang tidak terbaca.
- Terjemahan (balon teks komik + novel) menyusul di tahap berikutnya.

## 1.1.17

- Filter jumlah chapter diubah jadi **minimal chapter**: Semua, 20+, 50+, 100+ (komik dengan chapter sedikit tersaring keluar, yang banyak tetap tampil).

## 1.1.16

- **Favorit & Riwayat kini benar-benar mendukung komik**: pilihan Anime | Komik di kedua tab. Bookmark komik tampil di Favorit → Komik; chapter yang dibaca tercatat di Riwayat → Komik (cover, chapter terakhir, halaman, waktu) dan bisa dilanjutkan dari sana.
- Riwayat tonton anime: episode kini tercatat begitu dibuka (sebelumnya hanya tercatat bila pemutar sudah melaporkan durasi, jadi mirror WebView / keluar sebelum ±10 detik tidak masuk riwayat).
- Favorit anime langsung ter-refresh setelah bookmark.
- Tab Komik: header (judul, pencarian, sumber, kategori, filter, mode) ikut ter-scroll, hilang saat menggulir ke bawah dan muncul lagi saat ke atas.
- Filter baru **Jumlah chapter**: 1–20, 21–50, 51–100, 100+.
- Catatan: perubahan di 1.1.14 dan 1.1.15 hanya berupa nomor versi; isinya baru masuk di 1.1.16.

## 1.1.14

- Favorit & Riwayat kini mendukung komik (pilihan Anime | Komik).
- Perbaikan: daftar Favorit anime langsung ter-refresh setelah bookmark.

## 1.1.13
- Otakudesu pindah domain: `otakudesu.blog` -> `otakudesu.show`.
- Pengaturan: menu baru **Domain sumber anime** (Otakudesu, Hidoristream, Lendrive) selain Domain sumber komik, supaya pengguna bisa mengganti alamat sendiri bila situs pindah. Ada tombol Reset (kembali ke bawaan), alamat dirapikan otomatis (https://, tanpa garis miring di ujung), dan domain baru otomatis dikecualikan dari pemblokir iklan.

## 1.1.12
- Komik: akar masalah "chapter hanya sampul / tidak ada gambar" di Komikstation ditemukan: gambar halaman chapter dihosting di `img.klikcdn.com/data-manga/...`, sedangkan domain `klikcdn.com` diblokir seluruhnya oleh filter iklan (parser komik DAN aturan adblock bawaan) karena banner judi juga di sana. Kini hanya path banner (`/wp-content/uploads/`, ukuran 728x90 dsb.) yang diblokir; `/data-manga/` lolos.

## 1.1.11
- Komik / pembaca: "Tidak ada gambar yang terbaca" diperbaiki dengan cadangan terakhir yang tidak bergantung pada struktur HTML: chapter dibuka di WebView tersembunyi, digulir sampai bawah (memicu lazy-load), lalu gambar besar dipilih dari kontainer pembaca (di luar sidebar/header/footer/rekomendasi).

## 1.1.10
- Komik / pembaca: chapter yang hanya menampilkan gambar sampul (bukan halaman komik) diperbaiki. Penyebab: bila halaman chapter dimuat lewat JavaScript, parser jatuh ke "semua <img>" dan mengambil sampul seri lain di sidebar. Kini sidebar/rekomendasi/sampul/thumbnail dibuang, JSON `"images":[...]` di <script> dibaca, dan bila hasil < 3 gambar halaman diulang dari HTML hasil render WebView (tunggu 3 dtk).

## 1.1.9
- Komik / Komikstation: judul yang hanya menampilkan sampul tanpa chapter diperbaiki. Pencarian chapter kini berlapis: kontainer daftar chapter (banyak varian tema) -> tautan chapter yang memuat slug -> kelompok tautan chapter terbesar (slug halaman seri boleh beda dengan slug URL chapter) -> halaman hasil render WebView -> POST `ajax/chapters/` -> tombol chapter pertama/terbaru. Sidebar/rekomendasi tidak lagi ikut terbaca sebagai chapter.
- Komik: filter lengkap untuk Komikstation, Kiryuu, Komiku — Tipe, Status (berjalan/tamat), Genre (daftar dibaca dari situs, cadangan daftar umum) dan Urutan (terbaru/populer/A-Z/baru ditambahkan) lewat tombol Filter. Kiryuu memakai `admin-ajax advanced_search` (dengan nonce) lalu jatuh ke HTML + saring di aplikasi.
- Komik / pencarian: tidak lagi "kadang ada kadang tidak" — User-Agent tidak lagi diacak tiap request, request dicoba ulang hingga 3x (jaringan/5xx/body kosong), ada beberapa URL cadangan per situs, hasil parser generik disaring relevansinya, halaman kosong sesaat tidak mengakhiri daftar, dan pencarian otomatis 0,6 dtk setelah berhenti mengetik.
- Skrip `scripts/push-build.sh`: commit, push, jalankan GitHub Actions, tunggu, dan unduh APK dari terminal.

## 1.1.7
- Komik: thumbnail & halaman chapter kini dimuat dengan fallback berlapis (Referer + cookie/User-Agent WebView -> User-Agent saja -> proxy gambar wsrv.nl). Ikon gambar rusak bisa diketuk untuk coba lagi.
- Komik: posisi baca diingat (halaman + posisi di halaman). "Lanjut: Chapter N (hal. X)" membuka chapter tepat di posisi terakhir; posisi tetap akurat karena rasio tinggi halaman disimpan.
- Komik: fitur download untuk semua sumber (Komikstation, Kiryuu, Komiku). Ikon download di detail komik (semua / belum dibaca / pilih chapter) dan di tiap chapter. Chapter terunduh dibaca offline; kelola di Download Manager > tab Komik.

## 1.1.5
- Download: link langsung (mis. GOOGLEDRIVE) kini disiapkan lewat WebView dulu (cookie + User-Agent + Referer halaman episode) baru diunduh, karena unduh langsung sering ditolak server file. Item "Gagal" di Download Manager punya menu "Coba ulang via browser".

## 1.1.4
- Otakudesu: perbaikan error merah di detail/episode ("(dynamic) => dynamic is not a subtype of (String) => bool"): daftar episode kini bertipe Element.
- Adblock player: respons VAST/VMAP diganti VAST kosong (fetch & XHR), video iklan pendek dipercepat sampai selesai saat teks "Iklan ini akan berakhir" muncul, tombol Skip diklik otomatis.
- Akun admin lokal: masuk dengan nama `admin` + kode admin (lihat `kAdminCode` di lib/core/constants.dart). Admin otomatis berstatus VIP.

## 1.1.3
- Komik: tiap sumber (Komikstation, Kiryuu, Komiku) kini punya kategori Semua / Manga / Manhwa / Manhua untuk Terbaru & Populer.
- Komik: perbaikan error "Gagal memuat detail ... (dynamic) => dynamic is not a subtype of (String) => bool" (rantai map/where diganti loop bertipe eksplisit).

## 1.1.2
- Otakudesu: pencarian memakai struktur hasil `ul.chivsrc`; Completed memakai path `/complete-anime/`; parser ongoing/completed dan daftar episode diperbaiki.
- Login: hanya akun di dalam aplikasi. Login situs sumber (Otakudesu/Hidoristream/Lendrive) dihapus.
- Liquid glass: nav bar jadi kapsul kaca melayang dengan blur + kilau sehingga terlihat.
- Hidoristream: Ongoing/Completed memakai /anime/?status=ongoing|completed (paging ?page=N).
- Adblock di mirror/stream: pemblokiran request Android via shouldInterceptRequest (contentBlockers hanya jalan di iOS) + auto-skip tombol "Skip" iklan.

# Perubahan

## 1.1.1
- **Wallpaper kustom tidak tampil**: wallpaper galeri dibaca sebagai asset (`Image.asset`) padahal itu file di perangkat -> sekarang `Image.file`. Scaffold dibuat transparan saat wallpaper aktif dan wallpaper dipasang untuk semua halaman (lewat `MaterialApp.builder`). File disalin ke penyimpanan app supaya tidak hilang saat cache dibersihkan.

## 1.1.0
- **Scroll**: kartu di Beranda tidak lagi ikut "tergeser" sendiri saat halaman digulir (grid di dalam halaman tidak punya scroll sendiri lagi).
- **Mirror Otakudesu dobel**: iframe "Default" tidak lagi muncul bersama daftar mirror; dipakai sebagai cadangan kalau resolve AJAX gagal.
- **Hidoristream tidak terbaca**: parser kartu generik (tanpa bergantung class CSS), gambar lazy-load, fallback WebView untuk halaman JS/Cloudflare, fallback daftar episode & mirror, paginasi Ongoing/Completed.
- **Login/VIP**: login situs sumber lewat WebView (cookie disimpan & dipakai scraper), pesan jelas kalau situs meminta login/VIP, profil akun lokal.
- **Liquid glass**: efek kaca di bar navigasi & app bar, bisa dimatikan di Pengaturan > Tema.
- **Cek pembaruan** lewat GitHub Releases (otomatis maks 1x/12 jam + tombol di Pengaturan > Tentang).
- **Ongoing & Completed**: tombol di Beranda + "Lihat semua".

## Bug yang diperbaiki
- **Tombol download tidak ada**: link download di-parse tapi tidak pernah dimasukkan ke hasil, dan UI tidak punya tombol download. Sekarang `Episode.downloads` terisi, ada ikon download di tiap episode + di player.
- **Mirror error**: decode mirror Otakudesu rusak (kode `Uri.dataFromString` tak berfungsi); header `Accept-Encoding: br` membuat HTML tak terbaca (Dart tak bisa decode brotli); link file-host dianggap video langsung. Sekarang: iframe default + AJAX mirror, resolve bertingkat, fallback WebView ber-adblock.
- **Crash saat start**: `FlutterDownloader.registerCallback` dengan closure → diganti callback top-level + port.
- Download manager: provider null-safe, status/progres nyata, Scaffold + back button, folder dibuat otomatis.
- Player: listener dobel, setState setelah dispose, slider melebihi max, orientasi terkunci, overflow di landscape, ikon play/pause basi.
- Error sumber tidak lagi ditelan (daftar kosong misterius) → tampil pesan + coba lagi.
- Android: hapus `GeneratedPluginRegistrant` yang ikut ter-commit + registrasi plugin ganda, `<uses-sdk>` di manifest, service palsu, `configureondemand`.

## Fitur baru
- Tab **Komik**: Komikstation, Kiryuu, Komiku (terbaru/populer/cari/bookmark/lanjut baca, reader vertikal).
- **Pemblokir iklan** (`lib/core/adblock`), pengaturan di Pengaturan > Ekstensi.
- Fallback WebView headless untuk situs ber-Cloudflare.
- CI: APK per-ABI + universal, release otomatis untuk tag `v*`.

## Perbaikan thumbnail tab Komik
- Parser cover lebih tangguh (lazy-load, srcset, picture, background-image, noscript, abaikan placeholder).
- Widget baru ComicCover: coba ulang tanpa Referer, dan ambil cover dari halaman detail bila kosong.

## Perbaikan gagal install saat update
- Penyebab: APK release ditandatangani debug key acak per build GitHub Actions + campuran APK split/universal (versionCode beda).
- Kini: keystore tetap android/app/animeflux.jks, hanya APK universal dirilis. Naikkan angka setelah "+" di pubspec.yaml tiap rilis.
- PENTING: pemasangan pertama dengan kunci baru butuh uninstall versi lama sekali; setelah itu update normal.

## 1.1.8
- Dukungan Android TV
