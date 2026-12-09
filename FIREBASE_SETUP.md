# NetBattle Code Arena — Firebase integration

Project ini sudah diintegrasikan dengan Firebase untuk autentikasi, profil, progres belajar, kuis solo, dan room tarik tambang realtime.

## 1. Yang perlu disiapkan di Firebase Console

1. Buat project di [Firebase Console](https://console.firebase.google.com/).
2. Tambahkan aplikasi Android dengan package name **`com.example.project_1`**. Package name ini mengikuti `applicationId` di `android/app/build.gradle.kts`.
3. Pada **Authentication → Sign-in method**, aktifkan **Email/Password**.
4. Pada **Realtime Database**, buat database baru. Pilih lokasi database dan selesaikan proses pembuatan.
5. Setelah database dibuat, unduh `google-services.json` dari pengaturan aplikasi Android Firebase.
6. Letakkan file tersebut tepat di:

   `android/app/google-services.json`

   Jika file konfigurasi diunduh sebelum Realtime Database dibuat, unduh ulang setelah database tersedia agar konfigurasi aplikasi memuat URL database.

7. Buka tab **Realtime Database → Rules**, lalu salin isi `database.rules.json` dari project ini dan tekan **Publish**. Jika menggunakan Firebase CLI, file `firebase.json` sudah menunjuk ke rules tersebut dan kamu dapat menjalankan `firebase deploy --only database`.

## 2. Jalankan project

Dari terminal di folder utama project:

```bash
flutter pub get
flutter run
```

Project menggunakan Firebase Flutter plugins:
- `firebase_core`
- `firebase_auth`
- `firebase_database`

Untuk Android, Firebase diinisialisasi melalui konfigurasi native `google-services.json`. Project ini belum menyiapkan konfigurasi iOS atau Web.

Jika `google-services.json` belum tersedia, project masih dapat dibuka dan akan menampilkan halaman pemberitahuan konfigurasi Firebase. Login dan database baru bisa digunakan setelah konfigurasi Firebase selesai.

## 3. Data yang disimpan

### Profil dan progres

Lokasi data: `users/{uid}`

- `displayName`, `email`
- `avatarName`, `avatarPath`, `themeColor`
- `totalXP`, `level`
- `unlockedStageIndex`
- `completedStages`
- `quizHistory`
- `xpEvents` untuk mencegah XP dari event yang sama diklaim berulang

Password tidak disimpan di Realtime Database. Password dikelola oleh Firebase Authentication.

### Room multiplayer

Lokasi data: `rooms/{roomCode}`

- `hostUid`, `guestUid`
- nama pemain dan avatar
- `status` (`waiting`, `countdown`, `playing`, `finished`, `cancelled`)
- `startAt`, `questionDeadline`
- `currentQuestionIndex`, `ropePosition`
- jawaban tiap pemain
- `winnerUid`

Kedua perangkat mendengarkan node room yang sama. Jawaban disimpan per pemain dan ronde diproses melalui transaksi Realtime Database sehingga indeks soal dan posisi tali tidak dihitung secara terpisah pada masing-masing HP.

## 4. Catatan keamanan multiplayer

Aturan database yang disertakan membatasi profil ke pemilik UID dan membatasi room kepada pengguna yang sudah login serta peserta room. Aturan room masih mengizinkan peserta memperbarui state room untuk mendukung prototipe multiplayer langsung dari aplikasi.

Untuk pertandingan publik/kompetitif, validasi jawaban, perhitungan pemenang, dan pemberian XP sebaiknya dipindahkan ke backend tepercaya seperti Cloud Functions. Saat ini daftar jawaban benar berada di kode aplikasi, sehingga aplikasi ini cocok untuk pengembangan dan pengujian, tetapi belum anti-cheat untuk kompetisi berhadiah.

## 5. Pengujian dua perangkat

1. Jalankan aplikasi di dua HP yang berbeda.
2. Daftarkan dua akun berbeda.
3. Login pada kedua HP.
4. Di HP pertama, pilih **Buat Room** dan bagikan kode 8 karakter yang tampil.
5. Di HP kedua, masukkan kode tersebut lalu pilih **Gabung**.
6. Setelah pemain kedua bergabung, kedua HP masuk countdown dan permainan.
7. Jawaban, timer, nomor soal, dan posisi tali mengikuti state room yang sama.
8. Setelah pertandingan selesai, XP hasil pertandingan disimpan ke profil masing-masing.

Kedua perangkat harus memiliki koneksi internet dan menggunakan project Firebase yang sama.
