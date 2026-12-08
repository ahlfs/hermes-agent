<p align="center">
  <img src="assets/banner.png" alt="Hermes Agent" width="100%">
</p>

# Hermes Agent - Edisi Second Brain
<p align="center">
  <a href="https://hermes-agent.nousresearch.com/">Hermes Agent</a> | <a href="https://hermes-agent.nousresearch.com/">Hermes Desktop</a>
</p>
<p align="center">
  <a href="https://github.com/ahlfs/hermes-agent"><img src="https://img.shields.io/badge/Modified%20by-Ahlfs-blueviolet?style=for-the-badge" alt="Modified by Ahlfs"></a>
  <a href="https://github.com/NousResearch/hermes-agent/blob/main/LICENSE"><img src="https://img.shields.io/badge/License-MIT-green?style=for-the-badge" alt="License: MIT"></a>
  <a href="README.md"><img src="https://img.shields.io/badge/Lang-English-lightgrey?style=for-the-badge" alt="English"></a>
  <a href="README.zh-CN.md"><img src="https://img.shields.io/badge/Lang-中文-red?style=for-the-badge" alt="中文"></a>
  <a href="README.ur-pk.md"><img src="https://img.shields.io/badge/Lang-اردو-green?style=for-the-badge" alt="اردو"></a>
  <a href="README.es.md"><img src="https://img.shields.io/badge/Lang-Español-orange?style=for-the-badge" alt="Español"></a>
</p>

> **⚠️ FORK KUSTOM UNTUK LAM-CYBERLAB**
>
> Repositori ini adalah versi Hermes Agent yang telah dimodifikasi secara ekstensif oleh **Ahlfs**. Ini dirancang khusus agar kompatibel penuh sebagai mesin kecerdasan backend untuk **[LAM-Cyberlab](https://github.com/ahlfs/LAM-Cyberlab)**. Lihat bagian [Edisi Second Brain](#-edisi-second-brain-fork-kustom) di bawah ini untuk rincian tentang fitur kustom.

**Agen AI yang dapat memperbaiki diri sendiri, dibangun oleh [Nous Research](https://nousresearch.com).** Ini adalah satu-satunya agen dengan putaran pembelajaran bawaan — ia menciptakan keterampilan dari pengalaman, meningkatkannya selama penggunaan, mendorong dirinya untuk mempertahankan pengetahuan, mencari percakapan masa lalunya sendiri, dan membangun pemodelan yang mendalam tentang siapa Anda di seluruh sesi. Jalankan di VPS $5, klaster GPU, atau infrastruktur tanpa server yang hampir tidak memerlukan biaya saat diam. Ini tidak terikat pada laptop Anda — bicaralah dengannya dari Telegram saat ia bekerja di cloud VM.

Gunakan model apa pun yang Anda inginkan — [Nous Portal](https://portal.nousresearch.com), OpenRouter, OpenAI, endpoint Anda sendiri, dan [banyak lagi](https://hermes-agent.nousresearch.com/docs/integrations/providers). Ganti dengan `hermes model` — tanpa mengubah kode, tanpa keterikatan.

<table>
<tr><td><b>Antarmuka terminal sungguhan</b></td><td>TUI penuh dengan pengeditan multi-baris, penyelesaian otomatis perintah slash, riwayat percakapan, interupsi-dan-arah-ulang, serta output alat streaming.</td></tr>
<tr><td><b>Hidup di mana Anda berada</b></td><td>Telegram, Discord, Slack, WhatsApp, Signal, dan CLI — semuanya dari satu proses gateway tunggal. Transkripsi memo suara, kesinambungan percakapan lintas platform.</td></tr>
<tr><td><b>Putaran pembelajaran tertutup</b></td><td>Memori yang dikuratori agen dengan dorongan berkala. Penciptaan keterampilan otonom setelah tugas kompleks. Keterampilan meningkat secara mandiri selama penggunaan. Pencarian sesi FTS5 dengan peringkasan LLM untuk mengingat lintas sesi. Pemodelan pengguna dialektis <a href="https://github.com/plastic-labs/honcho">Honcho</a>. Kompatibel dengan standar terbuka <a href="https://agentskills.io">agentskills.io</a>.</td></tr>
<tr><td><b>Otomatisasi terjadwal</b></td><td>Penjadwal cron bawaan dengan pengiriman ke platform apa pun. Laporan harian, pencadangan malam, audit mingguan — semuanya dalam bahasa alami, berjalan tanpa pengawasan.</td></tr>
<tr><td><b>Mendelegasikan dan memparalelkan</b></td><td>Munculkan sub-agen terisolasi untuk alur kerja paralel. Tulis skrip Python yang memanggil alat melalui RPC, meruntuhkan jalur multi-langkah menjadi giliran biaya nol-konteks.</td></tr>
<tr><td><b>Berjalan di mana saja</b></td><td>Enam backend terminal — lokal, Docker, SSH, Singularity, Modal, dan Daytona. Daytona dan Modal menawarkan persistensi tanpa server — lingkungan agen Anda berhibernasi saat diam dan bangun sesuai permintaan. Jalankan di VPS $5 atau klaster GPU.</td></tr>
<tr><td><b>Siap untuk penelitian</b></td><td>Pembuatan lintasan secara batch, kompresi lintasan untuk melatih model pemanggil-alat generasi berikutnya.</td></tr>
</table>

---

## 🧠 Edisi Second Brain (Fork Kustom)

Ini adalah fork kustom dari Hermes Agent yang **dimodifikasi dan dikelola oleh Ahlfs**, menampilkan pipeline **Second Brain** otonom dan pencadangan konfigurasi GitHub otomatis.

### Fitur
1. **Pipeline Second Brain Otomatis**
   - **Transkripsi Audio**: Masukkan `.mp3` ke `01-Audio` dan Hermes secara otomatis mentranskripsinya menggunakan Whisper.
   - **Parsing Dokumen**: Mem-parsing `.pdf` dan melakukan OCR pada gambar yang dimasukkan ke `02-Documents` (atau catatan mentah di `03-Notes/Extracted-Docs`).
   - **Generasi Wiki & Pemeriksaan Integritas**: Mensintesis transkrip dan dokumen menjadi file markdown bergaya Wikipedia yang saling terhubung di `04-Wiki` dengan pembersihan self-link otomatis dan validasi tautan.
   - **Wiki Digest & Temu Kembali Pengetahuan**: Menghasilkan indeks ringkas `DIGEST.md` (~5K token) dan membekali agen dengan keterampilan `wiki-retrieval` untuk mengakses basis pengetahuan secara instan saat mengerjakan tugas.
   - **Pencadangan Git**: Secara otomatis melakukan commit dan push pengetahuan baru ke repositori GitHub pribadi.
   - **Kaskade Pembersihan Sumber Penuh**: Menghapus file sumber mentah (`.mp3`, `.pdf`, dll.) dari `01-Audio` dan `02-Documents` secara aman *hanya setelah* pengetahuan akhir berhasil dicadangkan ke GitHub, menjaga brankas Anda tetap ringan.
2. **Pencadangan Konfigurasi Otomatis**
   - Mencadangkan konfigurasi `~/.hermes` Anda, keterampilan kustom, dan memori ke repositori GitHub pribadi yang terpisah melalui tugas cron terjadwal (default: setiap 24 jam).
3. **Router Swarm Dinamis (Perutean Berbasis Niat)**
   - Secara otomatis mencegat dan merutekan pesan masuk ke sub-agen spesialis yang paling mampu (`builder`, `researcher`, `writer`).
   - Menggunakan klasifikasi kata kunci tanpa latensi untuk menyimpulkan niat pengguna, memberikan pengalaman swarm tanpa gesekan tanpa beralih profil secara manual.
4. **Integrasi Asli LAM-Cyberlab**
   - **Streaming Waktu Nyata**: Dukungan penuh untuk streaming token progresif melalui SSE/WebSockets (`stream_events.py`), menjadikannya backend kecerdasan plug-and-play tanpa hambatan untuk UI LAM-Cyberlab.
   - **Pembelajaran Putaran Tertutup**: Bersinergi tanpa cela dengan Generator Keterampilan Penyembuhan Diri asli. Saat dihadapkan pada tugas yang kompleks dari UI Cyberlab, agen dapat secara otonom menulis, menguji, dan menyimpan keterampilan `.md` barunya sendiri untuk penggunaan di masa mendatang.

## Instalasi & Pengaturan Cepat

Ikuti langkah-langkah ini untuk menginstal versi Hermes Agent yang kompatibel dengan LAM-Cyberlab.

> **🪟 PENGGUNA WINDOWS — Windows didukung native, tanpa WSL.**
> Ikuti **[Windows (native) — Langkah demi Langkah](#-windows-native--langkah-demi-langkah)**: satu perintah PowerShell memasang checkout, core Hermes, venv Second Brain, vault, dan cron job.
> Langkah **1–9 di bawah adalah jalur bash/Linux.** Di Windows, pakai bagian **Windows (native)** di bawah ini — isinya sama, tanpa bash.
> Git for Windows tetap wajib, karena pipeline `.sh` terjadwal dijalankan lewat **Git Bash** yang diprovisi installer dan dicatat di `HERMES_GIT_BASH_PATH`. Wizard bash (`setup-secondbrain.sh`) sengaja menolak jalan di sana — itu perilaku yang benar, bukan instalasi rusak.

### Prasyarat

Sebelum memulai, pastikan Anda telah menginstal hal-hal berikut di sistem Anda:

| Kebutuhan | Wajib? | Kegunaan | Cara Instal |
|---|---|---|---|
| **[Git](https://git-scm.com/downloads)** | ✅ Wajib | Clone repo, sistem backup | [Panduan Instal](https://git-scm.com/downloads) |
| **[Python 3.10+](https://www.python.org/downloads/)** | ✅ Wajib | Menjalankan skrip Second Brain | [Panduan Instal](https://www.python.org/downloads/) |
| **[curl](https://curl.se/)** | ✅ Wajib | Mengunduh installer Hermes | Sudah terinstal di kebanyakan sistem |
| **[FFmpeg](https://ffmpeg.org/download.html)** | ✅ Wajib | Transkripsi audio (Whisper) | [Panduan Instal](https://ffmpeg.org/download.html) |
| **[Tesseract OCR](https://github.com/tesseract-ocr/tesseract)** | ✅ Wajib | Ekstraksi teks gambar/PDF | [Panduan Instal](https://github.com/tesseract-ocr/tesseract#installing-tesseract) |
| **[Obsidian](https://obsidian.md/)** | ⭐ Opsional | Penampil markdown visual untuk Second Brain Anda | [Unduh](https://obsidian.md/download) |
| **Akun GitHub + Kunci SSH** | ⭐ Opsional | Pencadangan cloud otomatis | [Panduan](https://docs.github.com/en/authentication/connecting-to-github-with-ssh) |

> **Catatan:** Anda **tidak** perlu menginstal Obsidian untuk menggunakan pipeline Second Brain. "Vault" hanyalah sebuah folder berisi file `.md` di disk Anda. Editor teks apa pun (VS Code, Notepad, dll.) dapat membacanya. Obsidian direkomendasikan untuk pengalaman menjelajah terbaik dengan catatan yang saling terhubung dan tampilan graf.

### 1. Instal Dependensi OS
Pipeline Second Brain membutuhkan `ffmpeg` (untuk transkripsi audio) dan `tesseract-ocr` (untuk ekstraksi teks gambar/PDF). Jalankan perintah yang sesuai untuk sistem Anda:

**Ubuntu / Debian / WSL2 (Default):**
```bash
sudo apt update && sudo apt install -y ffmpeg tesseract-ocr
```

**macOS (via Homebrew):**
```bash
brew install ffmpeg tesseract
```

**Fedora / RHEL / AlmaLinux:**
```bash
sudo dnf install -y ffmpeg tesseract
```

**Arch Linux:**
```bash
sudo pacman -S --noconfirm ffmpeg tesseract
```

### 2. Instalasi Hermes Second Brain Edition (All-In-One)
Anda dapat memasangnya dengan satu baris perintah instan:

**Metode 1: One-Line Installer (Paling Praktis untuk VPS Baru):**
```bash
curl -fsSL https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.sh | bash
```

**Metode 2: Manual Clone & Setup:**
```bash
# 1. Clone fork kustom
git clone https://github.com/ahlfs/hermes-agent.git ~/.hermes/hermes-agent
cd ~/.hermes/hermes-agent

# 2. Jalankan wizard setup lengkap
./setup-secondbrain.sh
```

**Metode 3: Windows (native, PowerShell — tanpa WSL):**
```powershell
irm https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1 | iex
```
Hanya butuh Git for Windows. Installer memprovisi core Hermes **dari checkout fork itu sendiri**, jadi tidak perlu unduh upstream terpisah. Wizard-nya PowerShell murni; hanya pipeline `.sh` terjadwal yang berjalan lewat Git Bash.

Untuk memasang di drive lain (misalnya `D:`), atau memilih lokasi vault, `irm | iex` tidak bisa menerima parameter — unduh dulu lalu jalankan:
```powershell
New-Item -ItemType Directory -Force -Path D:\Hermes\install | Out-Null
Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1' -OutFile 'D:\Hermes\install\sb.ps1'
powershell -ExecutionPolicy Bypass -File 'D:\Hermes\install\sb.ps1' -HermesHome 'D:\Hermes' -VaultPath 'D:\Brain\vault'
```
Panduan lengkap beserta verifikasinya: **[Windows (native) — Langkah demi Langkah](#-windows-native--langkah-demi-langkah)**.

Skrip `./setup-secondbrain.sh` otomatis menangani seluruh fondasi:
- Pengecekan & auto-install paket sistem (`ffmpeg`, `tesseract-ocr`, `build-essential`)
- Pemasangan runtime `Node.js` mandiri (jika belum ada, tanpa perlu root/sudo)
- Pemasangan `uv`, Python 3.11, dependensi Core Hermes, dan symlink CLI
- Pemasangan tools web automation (`browser-use` CLI)
- Pembuatan isolated environment Second Brain (`~/.hermes/venv-second-brain`)
- Inisialisasi template memori (`MEMORY.md`, `USER.md`, `SOUL.md`) dengan auto-deteksi OS
- Inisialisasi struktur folder Obsidian Vault (`~/obsidian/memo`) & konfigurasi `.env`
- Penyiapan jadwal Cron otomatis (sinkronisasi berkala 12 jam & daily reflection)

> **Catatan (Jika sebelumnya memasang Hermes resmi via `curl ... | bash`):**
> Anda tidak perlu menghapus folder atau download ulang dari awal. Cukup ubah remote Git ke fork ini lalu jalankan setup:
> ```bash
> cd ~/.hermes/hermes-agent
> git remote set-url origin https://github.com/ahlfs/hermes-agent.git
> git fetch origin && git checkout -B main origin/main
> ./setup-secondbrain.sh
> ```

---

### 🪟 Windows (native) — Langkah demi Langkah

> Tanpa WSL. Tanpa bash untuk setup. Satu perintah PowerShell memasang checkout, core Hermes, venv Second Brain, template memori, vault, dan tiga cron job.

**Kebutuhan**

| Item | Wajib? | Catatan |
|---|---|---|
| Windows 10/11, 64-bit | ✅ | PowerShell 5.1 sudah bawaan — tidak perlu instal apa pun untuk itu |
| [Git for Windows](https://git-scm.com/download/win) | ✅ | Hermes menjalankan pipeline `.sh` terjadwal lewat Git Bash yang dibawanya |
| Internet | ✅ | Beberapa ratus MB wheel Python (faster-whisper, pypdf, OCR) |
| Python, curl, FFmpeg, Tesseract | ❌ | Tidak perlu. Python diprovisi installer lewat `uv`; FFmpeg dibawa wheel PyAV; Tesseract hanya untuk OCR gambar |

#### Langkah 1 — Instal Git for Windows (sekali saja)

```powershell
winget install --id Git.Git
```

Tutup terminal, buka **PowerShell baru**, lalu pastikan:

```powershell
git --version
```

#### Langkah 2 — Instal (lokasi default: `C:\Users\<anda>\AppData\Local\hermes`)

```powershell
irm https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1 | iex
```

Itu saja seluruh prosesnya. Butuh beberapa menit: clone-nya kecil, wheel Python-nya tidak.

#### Langkah 3 — Instal di drive lain (opsional, misalnya `D:`)

`irm | iex` tidak bisa menerima parameter, jadi unduh installer-nya dulu. Folder harus ada sebelum `-OutFile` bisa menulis ke dalamnya:

```powershell
New-Item -ItemType Directory -Force -Path D:\Hermes\install | Out-Null
Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1' -OutFile 'D:\Hermes\install\sb.ps1'
```

Pastikan yang terunduh benar-benar script, bukan halaman error — baris pertamanya harus blok komentar PowerShell, bukan `<!DOCTYPE html>`:

```powershell
Get-Content 'D:\Hermes\install\sb.ps1' -TotalCount 3
```

Lalu jalankan. `-HermesHome` memindahkan **checkout sekaligus seluruh data**; `-VaultPath` opsional:

```powershell
powershell -ExecutionPolicy Bypass -File 'D:\Hermes\install\sb.ps1' -HermesHome 'D:\Hermes' -VaultPath 'D:\Brain\vault'
```

> Gunakan disk NTFS tetap. **Jangan** exFAT/FAT32 dan **jangan** network drive — venv itu ribuan file kecil.

#### Langkah 4 — Apa yang sebenarnya dilakukan installer

Tahap-tahap ini dicetak berurutan. Tidak ada yang butuh input Anda:

1. **Clone atau update** fork ke `<HermesHome>\hermes-agent`. Kalau folder sudah berisi checkout, ia melakukan fast-forward alih-alih clone ulang.
2. **Provisi core Hermes** kalau `hermes` belum ada di PATH, memakai checkout yang baru dibuat (supaya `hermes update` tetap mengikuti fork ini).
3. **Membuat venv Second Brain** dengan layout Windows — `Scripts\python.exe`, bukan `bin/python`.
4. **Memasang `requirements-second-brain.txt`** — faster-whisper, pypdf, OCR. FFmpeg sudah di dalam wheel PyAV.
5. **Memasang template memori** (`MEMORY.md`, `USER.md`, `SOUL.md`) dan menyuntikkan environment Windows Anda ke `MEMORY.md`.
6. **Membangun vault** (`01-Audio` … `07-Daily` + `WIKI_SCHEMA.md`) dan menulis `OBSIDIAN_VAULT_DIR` ke `.env` dalam bentuk forward slash.
7. **Mendaftarkan tiga cron job**: `second-brain-sync` (tiap 12 jam), `skills-sync` (tengah malam), `daily-reflection` (00:05).

Ke mana semuanya mendarat, pada kedua mode:

| Komponen | Default (`C:`) | Dengan `-HermesHome 'D:\Hermes'` |
|---|---|---|
| Checkout | `%LOCALAPPDATA%\hermes\hermes-agent` | `D:\Hermes\hermes-agent` |
| Config, `.env`, `memories\`, `scripts\` | `%LOCALAPPDATA%\hermes` | `D:\Hermes` |
| Venv Second Brain | `%LOCALAPPDATA%\hermes\venv-second-brain\Scripts\python.exe` | `D:\Hermes\venv-second-brain\Scripts\python.exe` |
| Launcher di PATH | `%LOCALAPPDATA%\hermes\bin\hermes.exe` | `D:\Hermes\bin\hermes.exe` |
| Vault | `%USERPROFILE%\obsidian\memo` | `-VaultPath` (default tetap di `C:`) |

#### Langkah 5 — Buka terminal BARU

`HERMES_HOME` dan entri PATH `bin` ditulis pada **scope user**, jadi proses tempat Anda menginstal tidak bisa melihatnya. Tutup PowerShell, buka lagi. Kalau dilewati, semua perintah di bawah akan bilang `hermes` tidak dikenali.

#### Langkah 6 — Verifikasi

```powershell
hermes --version
echo $env:HERMES_HOME
hermes cron list
```

Harapan: string versi, Hermes home Anda (`D:\Hermes` kalau memakai `-HermesHome`), dan tiga nama job di atas. Kalau ada yang aneh:

```powershell
hermes doctor
```

#### Langkah 7 — Nyalakan gateway (cron butuh ini)

Job terjadwal hanya berbunyi saat gateway hidup. Pasang sekali sebagai task login:

```powershell
hermes gateway install
```

Jawab **Y** untuk kedua pertanyaan (nyalakan sekarang, nyalakan saat login). Kalau akun Anda butuh elevasi, dia membuka prompt UAC lalu menyelesaikan prosesnya di proses elevated yang **tersembunyi** — tidak ada output di jendela ini, jadi pastikan dengan `hermes gateway status` setelah Anda menyetujui UAC.

Jangan pakai `hermes gateway` polos: itu jalan di foreground dan mati begitu jendela ditutup.

#### Langkah 8 — Pilih model/provider

```powershell
hermes model
```

Untuk memakai **LAM Router** yang berjalan di mesin lain dalam jaringan, arahkan Hermes ke endpoint kompatibel OpenAI-nya, misalnya `http://<host-router>:9898/v1`, dengan API key router tersebut.

#### Langkah 9 — Jalankan pipeline sekali secara manual

```powershell
hermes cron list          # salin job id (misalnya second-brain-sync)
hermes cron run JOB_ID    # tempel id dari daftar di atas
```

Ini menguji Whisper, parsing dokumen, dan wiki ingest dari ujung ke ujung. Set model dulu (Langkah 8) — tahap wiki memanggilnya.

#### Langkah 10 — Opsional: backup ke GitHub

Tambahkan ke `<HermesHome>\.env`:

```ini
GITHUB_USERNAME=username_github_anda
GITHUB_REPO_SKILLS=hermes-skills
GITHUB_REPO_SECONDBRAIN=second-brain
```

Lalu jalankan sync sekali lagi supaya vault terdorong.

#### Memindahkan vault setelah terpasang

`OBSIDIAN_VAULT_DIR` ditulis sekali ke `<HermesHome>\.env`, dan setiap tahap pipeline membacanya dari sana saat dijalankan. Untuk memindahkan vault ke drive lain setelahnya, jalankan ulang wizard dengan path baru:

```powershell
powershell -ExecutionPolicy Bypass -File 'D:\Hermes\install\sb.ps1' -HermesHome 'D:\Hermes' -VaultPath 'E:\Brain\vault'
```

Wizard menimpa nilai tersimpan, menuliskannya dalam bentuk forward slash, dan menyimpan file sebelumnya sebagai `.env.backup`. Catatan Anda **tidak** dipindahkan: vault lama tetap di tempatnya, dan output memberi tahu berapa file yang masih tertinggal di sana. Salin sendiri sebelum sync berikutnya kalau ingin isinya ikut pindah. Menjalankan ulang dengan path yang sama tidak mengubah apa pun — tanpa rewrite, tanpa backup.

Mengedit `<HermesHome>\.env` secara manual juga bisa, karena script membacanya ulang setiap kali jalan. Pakai forward slash (`E:/Brain/vault`), bukan backslash: tahap bash dan Python native Windows sama-sama membuka bentuk itu.

#### Catatan khusus Windows

- **Cron hanya berbunyi saat gateway aktif.** `hermes gateway install` mendaftarkan scheduled task `Hermes_Gateway` dan menyalakannya (lihat Langkah 7); pastikan dengan `hermes gateway status`.
- **Cache tetap di `C:`** walaupun `-HermesHome` di `D:` — `uv`, npm, model Whisper, dan Chromium Playwright. Untuk memindahkannya, set **sebelum** Langkah 2/3:
  ```powershell
  [Environment]::SetEnvironmentVariable('UV_CACHE_DIR','D:\Hermes\cache\uv','User')
  [Environment]::SetEnvironmentVariable('HF_HOME','D:\Hermes\cache\hf','User')
  ```
- **Jangan uninstall Git for Windows.** Cron job adalah file `.sh` dan butuh Git Bash bawaannya.
- **Jangan pernah menjalankan script `.sh` dengan `bash` polos.** Di Windows nama itu menunjuk ke launcher WSL di `System32`, bukan Git Bash, jadi langkah 4 wizard dan Langkah 9 di bawah mengutip path Git Bash lengkap — lihat [Troubleshooting](#bash-mencetak-wsl-10---relay-error--execvpebinbash-failed).
- **Jangan rename atau pindahkan `D:\Hermes`** setelah install — `HERMES_HOME` dan entri PATH menunjuk path persis itu.
- **Uninstall:** hapus folder instalasi, hapus variabel user `HERMES_HOME`, dan hapus scheduled task `Hermes_Gateway`.
- **Antivirus menandai `uv.exe`?** Itu false positive yang sudah dikenal — lihat [Troubleshooting](#windows-defender-atau-antivirus-menandai-uvexe-sebagai-malware).
- **Model kepercayaan:** `irm | iex` mengeksekusi kode remote, persis seperti `curl | bash` di Linux. Kalau ingin membacanya dulu, pakai bentuk unduh-lalu-jalankan dari Langkah 3.

Itulah keseluruhan instalasi Windows. Bagian 3–9 di bawah adalah jalur bash/Linux dan **tidak** diperlukan di sini.

---

### 3. Inisialisasi Manual (Opsional)
Jika Anda ingin menjalankan inisialisasi environment Second Brain secara terpisah tanpa wizard all-in-one:
```bash
cd ~/.hermes/hermes-agent
bash scripts/second-brain/setup-venv.sh
```
> **✨ BARU (Plug-and-Play):** Skrip ini sekarang juga akan secara otomatis menginisialisasi memori permanen Agen Anda (`MEMORY.md` dan `USER.md`) dengan aturan *workflow* Second Brain yang sangat optimal. Anda tidak perlu lagi mengonfigurasi perilaku dasar AI secara manual!

### 4. Konfigurasi Variabel Lingkungan & Auto-Backup (Opsional)
Jika Anda ingin mengaktifkan sistem Auto-Backup (disinkronkan ke cloud/GitHub) untuk mengamankan konfigurasi dan basis pengetahuan Anda, buka file `~/.hermes/.env` Anda dan tambahkan pengaturan berikut:
```ini
# Direktori Obsidian Vault Anda (Second Brain) — Contoh path; Anda bebas menamai direktori vault Anda
OBSIDIAN_VAULT_DIR=/home/user/obsidian/memo

# GitHub Backup Settings
GITHUB_USERNAME=your_github_username
GITHUB_REPO_SKILLS=hermes-skills
GITHUB_REPO_SECONDBRAIN=second-brain
```

### 5. Siapkan Repositori & SSH GitHub (Opsional)
Agar agen dapat melakukan *push* otomatis di latar belakang:
1. Buat 2 repositori **Privat** kosong di GitHub (misalnya: `second-brain` dan `hermes-skills`).
2. Buat kunci SSH di VPS Anda: `ssh-keygen -t ed25519 -C "email_anda@example.com"`
3. Tampilkan kuncinya dengan `cat ~/.ssh/id_ed25519.pub` lalu salin dan tambahkan ke akun GitHub Anda (**Settings > SSH and GPG keys > New SSH key**).

### 6. Inisialisasi Struktur Data & Sinkronisasi Pertama
Biarkan Hermes membangun struktur folder kosong dan menginisialisasi repositori Git secara otomatis. Jalankan skrip sinkronisasi ini secara manual untuk pertama kalinya:
```bash
cd ~/.hermes/hermes-agent
bash scripts/second-brain/sync-second-brain.sh
bash scripts/second-brain/sync-skills.sh
```
*(Setelah selesai, Anda akan melihat folder `01-Audio`, `02-Documents`, dll telah siap di Vault Anda, dan custom skills Anda berhasil disinkronisasi).*

### 7. Mengotomatiskan Sinkronisasi & Refleksi Harian (Tugas Cron) (Opsional)
Agar VPS Anda secara otomatis menyinkronkan dan mencadangkan Second Brain (setiap 12 jam), Custom Skills (setiap 24 jam), serta memproses Refleksi & Jurnal Harian (setiap jam 00:05) di latar belakang, cukup jalankan skrip instalasinya:
```bash
cd ~/.hermes/hermes-agent
bash scripts/second-brain/install-cron.sh
```

### 8. Mulai Gunakan!
Muat ulang *shell* Anda dan mulai agen:
```bash
source ~/.bashrc    # muat ulang shell (atau: source ~/.zshrc)
hermes              # mulai mengobrol!
```
### 9. Mengajarkan Second Brain Anda (Mengonsumsi Pengetahuan)
Untuk memberi agen Anda pengetahuan baru (rekaman rapat, buku, makalah penelitian, dll.), cukup letakkan file mentah ke dalam direktori Vault Obsidian yang Anda tentukan (`OBSIDIAN_VAULT_DIR`):

1. **File Audio (`.mp3`, `.m4a`, `.wav`)**: Pindahkan ke dalam folder `01-Audio/`.
2. **Dokumen & Gambar (`.pdf`, `.png`, `.jpg`)**: Pindahkan ke dalam folder `02-Documents/`.

**Apa yang terjadi selanjutnya?**
- Agen secara otomatis mendeteksi file baru dan menjalankan pipeline konsumsi di latar belakang. Anda juga dapat memaksanya secara manual dengan memberi tahu agen: *"Pelajari file baru saya di vault."*
- Audio ditranskripsikan melalui Whisper; Dokumen dan Gambar diuraikan dan di-OCR.
- Informasi yang diekstraksi disintesis menjadi halaman `.md` yang saling terhubung bergaya Wikipedia di folder `04-Wiki/` Anda, serta indeks ringkas terpusat dikompilasi ke `04-Wiki/DIGEST.md`.
- **Temu Kembali Pengetahuan Agen**: Agen mengonsolidasikan fakta penting ke `MEMORY.md` dan menggunakan keterampilan `wiki-retrieval` untuk secara instan mengingat konsep wiki saat mengobrol.
- **Pembersihan Otomatis**: Setelah pengetahuan berhasil diubah menjadi halaman Wiki dan dengan aman dicadangkan ke repositori GitHub Anda, **Kaskade Pembersihan Sumber Penuh** agen akan bekerja. Ini akan secara otomatis menghapus file sumber mentah besar (`.mp3`, `.pdf`, dll.) dari folder `01-Audio` dan `02-Documents` Anda untuk menjaga server Anda tetap ringan.


---

### Troubleshooting

#### Windows Defender atau antivirus menandai `uv.exe` sebagai malware

Jika antivirus (Bitdefender, Windows Defender, dll.) mengarantina `uv.exe` dari folder `bin` Hermes (`%LOCALAPPDATA%\hermes\bin\uv.exe`, atau `<HermesHome>\bin\uv.exe` bila memakai `-HermesHome`), itu **false positive**. File tersebut adalah `uv` dari Astral — manajer paket Python berbasis Rust yang dibundel Hermes untuk mengelola environment Python-nya. Mesin antivirus berbasis ML sering menandai binary Rust tak bertanda tangan yang mengunduh dan memasang paket.

**Cara memastikan salinan Anda asli:** langkah verifikasi attestation lengkap (GitHub CLI + `gh attestation verify`) ada di [README utama versi Inggris](README.md#windows-defender-or-antivirus-flags-uvexe-as-malware).

**Cara memutihkan Hermes:**
- **Windows Defender:** jalankan PowerShell sebagai Admin → `Add-MpPreference -ExclusionPath "$env:LOCALAPPDATA\hermes\bin"`
- **Bitdefender:** tambahkan pengecualian di konsol Bitdefender (Protection > Antivirus > Settings > Manage Exceptions)
- Putihkan **folder**, bukan hash file — Hermes memperbarui `uv` setiap versi sehingga hash-nya berubah

#### `hermes` tidak dikenali tepat setelah "Second Brain setup complete"

Instalasi sukses, tetapi jendela yang menjalankannya tidak bisa memanggil perintahnya:

```
PS D:\Hermes> hermes doctor
hermes: The term 'hermes' is not recognized as a name of a cmdlet, function,
script file, or executable program.
```

PATH dan `HERMES_HOME` ditulis pada **scope user** oleh core installer yang berjalan sebagai **proses anak**. Windows tidak menyiarkan ulang perubahan environment ke shell yang sudah berjalan, jadi jendela induk tetap memakai environment lama. Ada dua jalan keluar, pilih salah satu:

```powershell
# 1) jendela baru — permanen, membaca nilai dari registry
#    (tutup jendela ini, buka PowerShell baru)

# 2) hanya untuk jendela ini — tanpa restart
$env:Path = "$env:HERMES_HOME\bin;$env:Path"
```

Kalau di jendela **baru** tetap tidak ditemukan, berarti launcher-nya tidak pernah dipasang. Cek path sebenarnya, lalu jalankan langsung:

```powershell
Test-Path D:\Hermes\bin\hermes.exe
D:\Hermes\bin\hermes.exe doctor
```

Wizard sekarang me-refresh PATH prosesnya sendiri sebelum mencetak langkah berikutnya, jadi `hermes doctor` hanya dicetak kalau perintah itu benar-benar bisa dijalankan; kalau tidak, ia menampilkan path launcher-nya. Kalau Anda melihat pesan versi lama, unduh ulang installer-nya.

#### `bash` mencetak `WSL (10 - Relay) ERROR: ... execvpe(/bin/bash) failed`

```
PS D:\Hermes> bash scripts/second-brain/sync-second-brain.sh
<3>WSL (10 - Relay) ERROR: CreateProcessCommon:818: execvpe(/bin/bash) failed: No such file or directory
```

Itu bukan Git Bash. Di Windows, `bash` pada PATH adalah `C:\Windows\System32\bash.exe` — launcher WSL, yang butuh distro Linux terpasang dan tidak bisa membuka path Windows. Git Bash ada satu folder di sebelahnya dan tidak pernah kebagian giliran, sehingga errornya terbaca seolah "installer ini butuh WSL" padahal tidak ada yang kurang.

Jalankan interpreter-nya dengan path lengkap. Wizard mencetak persis baris ini sebagai langkah 4; kalau mengetik sendiri:

```powershell
& 'C:\Program Files\Git\bin\bash.exe' 'D:/Hermes/hermes-agent/scripts/second-brain/sync-second-brain.sh'
```

Path-nya berbeda per mesin. `where.exe bash` menampilkan relay lebih dulu; `HERMES_GIT_BASH_PATH` (ditulis installer) menyimpan Git Bash yang benar-benar dipakai gateway:

```powershell
$env:HERMES_GIT_BASH_PATH
```

Ada dua hal yang membuat ini tidak terulang. Sync terjadwal tidak pernah menyentuh `bash` pada PATH: wizard mendaftarkan setiap job sebagai wrapper `.py` di `%HERMES_HOME%\scripts`, yang dijalankan scheduler dengan interpreter yang sudah menjalankan gateway. Wrapper itu memanggil `scripts/second-brain/run-pipeline.py`, yang me-resolve Git Bash seperti cara installer mencatatnya (`HERMES_GIT_BASH_PATH`, portable Git di `%LOCALAPPDATA%\hermes\git`, folder Git-for-Windows yang dikenal) dan menolak launcher WSL — jadi cron tetap jalan tanpa menambal `cron/scheduler_script.py`. Sync manual harus mengutip path lengkap yang dicetak wizard; wizard sekarang mencetak path Git Bash hasil resolve, bukan `bash` polos, dan memberi peringatan kalau ia harus melewati launcher WSL.

#### Setup terlihat macet tepat setelah `Previous config backed up to:`

```
  Previous config backed up to: D:\Hermes\backups\config\config.yaml.pre-setup.20261208-105253
  If setup changed a value you customized, restore it with:
    cp D:\Hermes\backups\... D:\Hermes\config.yaml
```

Tidak ada yang sedang diunduh dan tidak ada prompt yang menunggu jawaban. `config.yaml` sudah ditulis ke disk *sebelum* pesan itu; yang tersisa hanya ringkasan penutup, yang diawali pertanyaan "apakah ada inference provider terkonfigurasi?" — dan kalau jawabannya belum ada, pertanyaan itu jatuh ke AWS Bedrock, yang rantai kredensial boto3-nya memeriksa endpoint metadata EC2 `169.254.169.254`. Host yang membuang trafik link-local secara diam-diam (proxy kantor, firewall ketat, sebagian klien VPN) menahan setiap percobaan sampai jatah retry habis, jadi wizard duduk diam tanpa output dan tanpa error.

Tiga jalan keluar, dari yang paling murah:

```powershell
# 1. Wizard menulis AWS_EC2_METADATA_DISABLED=true ke %HERMES_HOME%\.env, yang dibaca
#    CLI, sehingga rantai kredensial langsung menjawab "tidak ada" tanpa probe.
#    Jalankan ulang wizard (atau tambahkan baris itu ke .env sendiri).
# 2. Lewati probe hanya untuk sesi ini:
$env:AWS_EC2_METADATA_DISABLED = "true"
# 3. Atau berhenti menebak dan tanya langsung ke prosesnya (pakai PID python.exe
#    dari Get-Process python):
pip install py-spy
py-spy dump --pid 17396
```

Ctrl+C aman di titik itu — config sudah tersimpan. Lalu selesaikan satu langkah yang tadi akan diperingatkan ringkasan:

```powershell
hermes model
```

`hermes doctor` memastikan hasilnya setelahnya.

#### `hermes update` menolak: `Other Hermes processes are running from this install's venv`

Di Windows, update mengganti ekstensi terkompilasi (`.pyd`) di dalam venv, sehingga gateway yang sedang jalan memegang lock-nya. Updater menjeda gateway lebih dulu; kalau masih ada proses yang memegang venv, dia menolak daripada berlomba dengan sync dan meninggalkan instalasi rusak.

```
✗ Other Hermes processes are running from this install's venv:
  PID 4176  python.exe  D:\Hermes\...  ← gateway
```

Gateway yang **elevated** (yang dijalankan lewat prompt UAC) tidak bisa dihentikan dari terminal biasa, jadi penolakan itu berulang di setiap percobaan. Hentikan dengan hak akses yang sama seperti saat ia dijalankan:

```powershell
# Di PowerShell yang dibuka sebagai Administrator:
hermes gateway stop
# Kalau belum bersih, hentikan per PID (seperti yang dicetak updater):
taskkill /F /T /PID 4176
# Pastikan tidak ada sisa dari instalasi ini (harusnya tanpa output):
Get-Process python,hermes -ErrorAction SilentlyContinue | Where-Object { $_.Path -like 'D:\Hermes\*' }
```

Lalu jalankan `hermes update` dari jendela elevated yang sama, dan setelahnya `hermes gateway restart`. Jangan pakai `--force-venv` untuk melewati ini: itu melewati guard dan bisa meninggalkan venv yang setengah terganti.

Kalau proses berakhir dengan `RuntimeError: Windows gateway relaunch after update was not verified alive`, bagian itu hanya kosmetik — penolakan sebelumnya sudah mencetak instruksinya dan tidak menyentuh instalasi. Ikuti tiga perintah di atas.

---

Silakan laporkan masalah (issues) di GitHub jika Anda menemukan bug.
