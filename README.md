<p align="center">
  <img src="assets/banner.png" alt="Hermes Agent" width="100%">
</p>

# Hermes Agent - Second Brain Edition
<p align="center">
  <a href="https://hermes-agent.nousresearch.com/">Hermes Agent</a> | <a href="https://hermes-agent.nousresearch.com/">Hermes Desktop</a>
</p>
<p align="center">
  <a href="https://github.com/ahlfs/hermes-agent"><img src="https://img.shields.io/badge/Modified%20by-Ahlfs-blueviolet?style=for-the-badge" alt="Modified by Ahlfs"></a>
  <a href="https://github.com/NousResearch/hermes-agent/blob/main/LICENSE"><img src="https://img.shields.io/badge/License-MIT-green?style=for-the-badge" alt="License: MIT"></a>
  <a href="README.md"><img src="https://img.shields.io/badge/Lang-English-lightgrey?style=for-the-badge" alt="English"></a>
  <a href="README.id.md"><img src="https://img.shields.io/badge/Lang-Indonesia-blue?style=for-the-badge" alt="Indonesia"></a>
  <a href="README.zh-CN.md"><img src="https://img.shields.io/badge/Lang-中文-red?style=for-the-badge" alt="中文"></a>
  <a href="README.ur-pk.md"><img src="https://img.shields.io/badge/Lang-اردو-green?style=for-the-badge" alt="اردو"></a>
  <a href="README.es.md"><img src="https://img.shields.io/badge/Lang-Español-orange?style=for-the-badge" alt="Español"></a>
</p>


**The self-improving AI agent built by [Nous Research](https://nousresearch.com).** It's the only agent with a built-in learning loop — it creates skills from experience, improves them during use, nudges itself to persist knowledge, searches its own past conversations, and builds a deepening model of who you are across sessions. Run it on a $5 VPS, a GPU cluster, or serverless infrastructure that costs nearly nothing when idle. It's not tied to your laptop — talk to it from Telegram while it works on a cloud VM.

Use any model you want — [Nous Portal](https://portal.nousresearch.com), OpenRouter, OpenAI, your own endpoint, and [many others](https://hermes-agent.nousresearch.com/docs/integrations/providers). Switch with `hermes model` — no code changes, no lock-in.

<table>
<tr><td><b>A real terminal interface</b></td><td>Full TUI with multiline editing, slash-command autocomplete, conversation history, interrupt-and-redirect, and streaming tool output.</td></tr>
<tr><td><b>Lives where you do</b></td><td>Telegram, Discord, Slack, WhatsApp, Signal, and CLI — all from a single gateway process. Voice memo transcription, cross-platform conversation continuity.</td></tr>
<tr><td><b>A closed learning loop</b></td><td>Agent-curated memory with periodic nudges. Autonomous skill creation after complex tasks. Skills self-improve during use. FTS5 session search with LLM summarization for cross-session recall. <a href="https://github.com/plastic-labs/honcho">Honcho</a> dialectic user modeling. Compatible with the <a href="https://agentskills.io">agentskills.io</a> open standard.</td></tr>
<tr><td><b>Scheduled automations</b></td><td>Built-in cron scheduler with delivery to any platform. Daily reports, nightly backups, weekly audits — all in natural language, running unattended.</td></tr>
<tr><td><b>Delegates and parallelizes</b></td><td>Spawn isolated subagents for parallel workstreams. Write Python scripts that call tools via RPC, collapsing multi-step pipelines into zero-context-cost turns.</td></tr>
<tr><td><b>Runs anywhere, not just your laptop</b></td><td>Seven terminal backends — local, Docker, SSH, Singularity, Modal, Daytona, and Vercel Sandbox. Daytona and Modal offer serverless persistence — your agent's environment hibernates when idle and wakes on demand, costing nearly nothing between sessions. Run it on a $5 VPS or a GPU cluster.</td></tr>
<tr><td><b>Research-ready</b></td><td>Batch trajectory generation, trajectory compression for training the next generation of tool-calling models.</td></tr>
</table>

---

## 🧠 Second Brain Edition (Custom Fork)

This is a custom fork of Hermes Agent **modified and maintained by Ahlfs**, featuring an autonomous **Second Brain** pipeline and automated GitHub skills backups.

### Features
1. **Automated Second Brain Pipeline**
   - **Audio Transcription**: Drops an `.mp3` into `01-Audio` and Hermes automatically transcribes it using Whisper.
   - **Document Parsing**: Parses `.pdf` and performs OCR on images dropped into `02-Documents` (or from raw notes in `03-Notes/Extracted-Docs`).
   - **Wiki Generation & Integrity Linting**: Synthesizes transcripts and documents into clean, interlinked Wikipedia-style markdown files in `04-Wiki` with strict self-reference filtering and link validation.
   - **Wiki Digest & Agent Retrieval**: Generates a compact `DIGEST.md` index (~5K tokens) and equips the agent with the `wiki-retrieval` skill to instantly consult the knowledge base during technical tasks.
   - **Git Backup**: Automatically commits and pushes new knowledge to a private GitHub repository.
   - **Full Source Cleanup Cascade**: Safely deletes the raw source files (`.mp3`, `.pdf`, etc.) from `01-Audio` and `02-Documents` *only after* the final knowledge has been successfully backed up to GitHub, keeping your vault lean.
2. **Automated Skills Backup**
   - Backs up your custom skills to a separate private GitHub repo via a scheduled cron job (default: every 24h).
3. **Dynamic Swarm Router (Intent-Based Routing)**
   - Automatically intercepts and routes incoming messages to the most capable specialist sub-agent (`builder`, `researcher`, `writer`).
   - Uses zero-latency keyword classification to infer user intent, providing a frictionless swarm experience without manual profile switching.
4. **LAM-Cyberlab Native Integration**
   - **Real-time Streaming**: Full support for progressive token streaming via SSE/WebSockets (`stream_events.py`), making it a zero-friction, plug-and-play intelligence backend for the LAM-Cyberlab UI.
   - **Closed-Loop Learning**: Synergizes flawlessly with the native Self-Healing Skill Generator. When faced with complex tasks from the Cyberlab UI, the agent can autonomously write, test, and save its own new `.md` skills for future use.
5. **Dynamic OS Memory Injection**
   - Automatically detects your operating system, installed tools (Docker, PHP, Node, etc.), and `sudo` capabilities during setup.
   - Injects these hardware/OS facts directly into the Agent's permanent memory (`MEMORY.md`), completely eliminating AI hallucinations regarding your environment specifications.

## Quick Install & Setup

Follow these steps to install the LAM-Cyberlab compatible version of Hermes Agent.

> **🪟 WINDOWS USERS — Windows is supported natively, no WSL required.**
> Follow **[Windows (native) — Step by Step](#-windows-native--step-by-step-windows)**: one PowerShell command installs the checkout, the Hermes core, the Second Brain venv, the vault, and the cron jobs.
> Steps **1–9 below describe the bash/Linux path.** On Windows, use the **Windows (native)** section further down instead — it covers the same ground without bash.
> Git for Windows is required either way, because the scheduled `.sh` pipeline runs under **Git Bash**, which the installer provisions and records in `HERMES_GIT_BASH_PATH`. The bash wizard (`setup-secondbrain.sh`) is POSIX-only and refuses to run there by design — that is expected behaviour, not a broken install. Pick WSL2 only if you specifically want the vault on a Linux filesystem.

### Prerequisites

> [!WARNING]
> **Cloud VPS Notice (Root vs Non-Root User):**
> If your cloud VPS defaults to the `root` user, **create and switch to a dedicated user with `sudo` privileges** before running setup:
> ```bash
> adduser <your_username>
> usermod -aG sudo <your_username>
> su - <your_username>
> ```
> Running autonomous agents, browser tools, and package managers directly under `root` is discouraged for security and permissions isolation.

Before you begin, make sure you have the following installed on your system:

| Requirement | Required? | Purpose | Install |
|---|---|---|---|
| **[Git](https://git-scm.com/downloads)** | ✅ Required | Clone repos, backup system | [Install Guide](https://git-scm.com/downloads) |
| **[Python 3.10+](https://www.python.org/downloads/)** | ✅ Required | Run Second Brain scripts | [Install Guide](https://www.python.org/downloads/) |
| **[curl](https://curl.se/)** | ✅ Required | Download Hermes installer | Pre-installed on most systems |
| **[FFmpeg](https://ffmpeg.org/download.html)** | ✅ Required | Audio transcription (Whisper) | [Install Guide](https://ffmpeg.org/download.html) |
| **[Tesseract OCR](https://github.com/tesseract-ocr/tesseract)** | ✅ Required | Image/PDF text extraction | [Install Guide](https://github.com/tesseract-ocr/tesseract#installing-tesseract) |
| **[Obsidian](https://obsidian.md/)** | ⭐ Optional | Visual markdown viewer for your Second Brain | [Download](https://obsidian.md/download) |
| **GitHub Account + SSH Key** | ⭐ Optional | Automated cloud backup | [Guide](https://docs.github.com/en/authentication/connecting-to-github-with-ssh) |

> **Note:** You do **not** need Obsidian installed to use the Second Brain pipeline. The "Vault" is simply a folder of `.md` files on your disk. Any text editor (VS Code, Notepad, etc.) can read them. Obsidian is recommended for the best browsing experience with interlinked notes and graph view.

### 1. Install OS Dependencies
The Second Brain pipeline requires `ffmpeg` (for audio transcription) and `tesseract-ocr` (for image/document text extraction). Run the command appropriate for your system:

**Ubuntu / Debian / WSL2 (Default):**
```bash
sudo apt update && sudo apt install -y ffmpeg tesseract-ocr
```

**Windows (native, PowerShell):**
```powershell
winget install --id Git.Git
winget install --id Gyan.FFmpeg
winget install --id UB-Mannheim.TesseractOCR
```
> On Windows, FFmpeg on PATH is a convenience rather than a hard requirement: `faster-whisper` pulls in PyAV, whose wheel bundles its own FFmpeg binaries. Tesseract is only needed for image OCR.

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

### 2. Install Hermes Second Brain Edition (All-In-One)
You can install everything in one simple step:

**Method 1: One-Line Installer (Recommended for new VPS):**
```bash
curl -fsSL https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.sh | bash
```

**Method 2: Manual Clone & Setup:**
```bash
# 1. Clone custom fork
git clone https://github.com/ahlfs/hermes-agent.git ~/.hermes/hermes-agent
cd ~/.hermes/hermes-agent

# 2. Run the unified setup wizard
./setup-secondbrain.sh
```

**Method 3: Windows (native, PowerShell — no WSL):**
```powershell
# One-line installer (clones/updates the fork, provisions the core if missing, then runs the wizard)
irm https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1 | iex
```
Requires Git for Windows only. The installer bootstraps the Hermes core **from the fork checkout itself**, so no separate upstream download is needed. The wizard is pure PowerShell; only the scheduled `.sh` pipeline runs through Git Bash.

To install on another drive (e.g. `D:`), or to pick the vault location, `irm | iex` cannot pass parameters — download and run it instead:
```powershell
New-Item -ItemType Directory -Force -Path D:\Hermes\install | Out-Null
Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1' -OutFile 'D:\Hermes\install\sb.ps1'
powershell -ExecutionPolicy Bypass -File 'D:\Hermes\install\sb.ps1' -HermesHome 'D:\Hermes' -VaultPath 'D:\Brain\vault'
```
Full walkthrough, expected output, and verification: **[Windows (native) — Step by Step](#-windows-native--step-by-step-windows)**.

The `./setup-secondbrain.sh` script (Linux / macOS / WSL2) automatically provisions all foundations:
- System package check & auto-installation (`ffmpeg`, `tesseract-ocr`, `build-essential`)
- Standalone `Node.js` runtime provisioning (no root/sudo required)
- Installing `uv`, Python 3.11, and core Hermes dependencies + CLI symlinks
- Web automation provisioning (`browser-use` CLI)
- Isolated Second Brain environment (`~/.hermes/venv-second-brain`)
- Memory templates (`MEMORY.md`, `USER.md`, `SOUL.md`) with dynamic OS detection
- Structuring the Obsidian Vault (`~/obsidian/memo`) & configuring `.env`
- Setting up automatic Cron jobs (every 12h sync & midnight daily reflection)

The PowerShell wizard (`setup-secondbrain.ps1`) provisions the same Second Brain layer natively, and leaves the core install to the official installer:
- Isolated venv in the Windows layout (`%LOCALAPPDATA%\hermes\venv-second-brain\Scripts\python.exe`, or `<HermesHome>\venv-second-brain\Scripts\python.exe` when `-HermesHome` is used) + requirements
- Memory templates + Windows environment injection into `MEMORY.md`
- Obsidian vault structure (`%USERPROFILE%\obsidian\memo`, overridable with `-VaultPath`) and `OBSIDIAN_VAULT_DIR` written in forward-slash `C:/...` form so native Python and Git Bash agree
- Import smoke test (`faster_whisper`, `pypdf`, `PIL`) so a broken wheel fails at setup, not at the 12h cron
- Cron jobs registered through `hermes cron`, executed by the gateway via Git Bash

> **Note (If migrating from an existing official Hermes install):**
> You don't need to delete your folder. Simply switch the git remote to this fork and run the setup:
> ```bash
> cd ~/.hermes/hermes-agent
> git remote set-url origin https://github.com/ahlfs/hermes-agent.git
> git fetch origin && git checkout -B main origin/main
> ./setup-secondbrain.sh
> ```

---

### 🪟 Windows (native) — Step by Step (Windows)

> No WSL. No bash for setup. One PowerShell command installs the checkout, the Hermes core, the Second Brain venv, the memory templates, the vault, and the three cron jobs.

**Requirements**

| Item | Required? | Notes |
|---|---|---|
| Windows 10/11, 64-bit | ✅ | PowerShell 5.1 is built in — nothing to install for that |
| [Git for Windows](https://git-scm.com/download/win) | ✅ | Hermes runs the scheduled `.sh` pipeline through the Git Bash it ships |
| Internet | ✅ | ~a few hundred MB of Python wheels (faster-whisper, pypdf, OCR) |
| Python, curl, FFmpeg, Tesseract | ❌ | Not needed. The installer provisions Python via `uv`; PyAV bundles FFmpeg; Tesseract is only for image OCR |

#### Step 1 — Install Git for Windows (once)

```powershell
winget install --id Git.Git
```

Close the terminal, open a **new** PowerShell, then confirm:

```powershell
git --version
```

#### Step 2 — Install (default location: `C:\Users\<you>\AppData\Local\hermes`)

```powershell
irm https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1 | iex
```

That is the whole install. It takes a few minutes: the clone is small, the Python wheels are not.

#### Step 3 — Install on another drive (optional, e.g. `D:`)

`irm | iex` cannot pass parameters, so download the installer first. The folder must exist before `-OutFile` can write into it:

```powershell
New-Item -ItemType Directory -Force -Path D:\Hermes\install | Out-Null
Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1' -OutFile 'D:\Hermes\install\sb.ps1'
```

Check you downloaded the script and not an error page — the first lines must be a PowerShell comment block, not `<!DOCTYPE html>`:

```powershell
Get-Content 'D:\Hermes\install\sb.ps1' -TotalCount 3
```

Then run it. `-HermesHome` moves **both** the checkout and all data; `-VaultPath` is optional:

```powershell
powershell -ExecutionPolicy Bypass -File 'D:\Hermes\install\sb.ps1' -HermesHome 'D:\Hermes' -VaultPath 'D:\Brain\vault'
```

> Use a fixed NTFS disk. **Not** exFAT/FAT32 and **not** a network drive — a venv is thousands of small files.

#### Step 4 — What the installer actually does

It prints these stages in order. Nothing here needs your input:

1. **Clone or update** the fork into `<HermesHome>\hermes-agent`. If the folder already contains a checkout, it fast-forwards instead of cloning again.
2. **Provision the Hermes core** if `hermes` is not on your PATH yet, using the checkout it just created (so `hermes update` keeps following this fork).
3. **Create the Second Brain venv** in the Windows layout — `Scripts\python.exe`, not `bin/python`.
4. **Install `requirements-second-brain.txt`** — faster-whisper, pypdf, OCR. FFmpeg comes inside PyAV's wheel.
5. **Install memory templates** (`MEMORY.md`, `USER.md`, `SOUL.md`) and inject your detected Windows environment into `MEMORY.md`.
6. **Build the vault** (`01-Audio` … `07-Daily` + `WIKI_SCHEMA.md`) and write `OBSIDIAN_VAULT_DIR` into `.env` in forward-slash form.
7. **Register three cron jobs**: `second-brain-sync` (every 12h), `skills-sync` (midnight), `daily-reflection` (00:05).

Where things land, in both modes:

| Component | Default (`C:`) | With `-HermesHome 'D:\Hermes'` |
|---|---|---|
| Checkout | `%LOCALAPPDATA%\hermes\hermes-agent` | `D:\Hermes\hermes-agent` |
| Config, `.env`, `memories\`, `scripts\` | `%LOCALAPPDATA%\hermes` | `D:\Hermes` |
| Second Brain venv | `%LOCALAPPDATA%\hermes\venv-second-brain\Scripts\python.exe` | `D:\Hermes\venv-second-brain\Scripts\python.exe` |
| Launcher on PATH | `%LOCALAPPDATA%\hermes\bin\hermes.exe` | `D:\Hermes\bin\hermes.exe` |
| Vault | `%USERPROFILE%\obsidian\memo` | `-VaultPath` (default is still on `C:`) |

#### Step 5 — Open a NEW terminal

`HERMES_HOME` and the `bin` PATH entry are written at **user scope**, so the process you installed from cannot see them. Close PowerShell, open it again. Skip this and every command below reports `hermes` is not recognized.

#### Step 6 — Verify

```powershell
hermes --version
echo $env:HERMES_HOME
hermes cron list
```

Expected: a version string, your Hermes home (`D:\Hermes` if you used `-HermesHome`), and the three job names above. If anything looks off:

```powershell
hermes doctor
```

#### Step 7 — Start the gateway (cron needs it)

Scheduled jobs only fire while the gateway is running. Install it as a logon task once:

```powershell
hermes gateway install
```

Answer **Y** to both prompts (start now, start at login). If your account needs elevation it opens a UAC prompt and then finishes in a **hidden** elevated process — you will see no output in this window, so confirm with `hermes gateway status` after approving.

Do **not** use bare `hermes gateway`: that runs in the foreground and stops the moment you close the window.

#### Step 8 — Choose your model/provider

```powershell
hermes model
```

To use a **LAM Router** running elsewhere on your network, point Hermes at its OpenAI-compatible endpoint, e.g. `http://<router-host>:9898/v1`, with that router's API key.

#### Step 9 — Run the pipeline once, manually

```powershell
hermes cron list          # copy a job id (e.g. second-brain-sync)
hermes cron run JOB_ID    # paste the id from the list above
```

This exercises Whisper, document parsing, and wiki ingest end to end. Set the model first (Step 8) — the wiki stage calls it.

#### Step 10 — Optional: GitHub backup

Add to `<HermesHome>\.env`:

```ini
GITHUB_USERNAME=your_github_username
GITHUB_REPO_SKILLS=hermes-skills
GITHUB_REPO_SECONDBRAIN=second-brain
```

Then run the sync once more so the vault is pushed.

#### Moving the vault later

`OBSIDIAN_VAULT_DIR` is written to `<HermesHome>\.env` once, and every pipeline stage reads it from there at run time. To put the vault on another drive afterwards, re-run the wizard with the new path:

```powershell
powershell -ExecutionPolicy Bypass -File 'D:\Hermes\install\sb.ps1' -HermesHome 'D:\Hermes' -VaultPath 'E:\Brain\vault'
```

The wizard overrides the stored value, writes it in forward-slash form, and keeps the previous file as `.env.backup`. It does **not** move your notes: the old vault stays where it is, and the output tells you how many files are still sitting there. Copy them across before the next sync if you want them in the new place. Re-running with the same path changes nothing — no rewrite, no backup.

Editing `<HermesHome>\.env` by hand works too, because the scripts re-read it on every run. Keep forward slashes (`E:/Brain/vault`) rather than backslashes: the bash stages and native Windows Python both open that form.

#### Windows notes

- **Cron fires only while the gateway is running.** `hermes gateway install` registers the `Hermes_Gateway` scheduled task and starts it (see Step 7); confirm with `hermes gateway status`.
- **Caches stay on `C:`** even with `-HermesHome` on `D:` — `uv`, npm, the Whisper model, and Playwright's Chromium. To move them, set these **before** Step 2/3:
  ```powershell
  [Environment]::SetEnvironmentVariable('UV_CACHE_DIR','D:\Hermes\cache\uv','User')
  [Environment]::SetEnvironmentVariable('HF_HOME','D:\Hermes\cache\hf','User')
  ```
- **Never uninstall Git for Windows.** The cron jobs are `.sh` files and need the bundled Git Bash.
- **Never run a `.sh` script with a bare `bash`.** On Windows that name is the WSL launcher in `System32`, not Git Bash, so step 4 of the wizard and this guide quote the full Git Bash path — see [Troubleshooting](#bash-prints-wsl-10---relay-error--execvpebinbash-failed).
- **Don't rename or move `D:\Hermes`** after install — `HERMES_HOME` and the PATH entry point at that exact path.
- **Uninstall:** delete the install folder, remove the `HERMES_HOME` user variable, and delete the `Hermes_Gateway` scheduled task.
- **Antivirus flags `uv.exe`?** That's a known false positive — see [Troubleshooting](#windows-defender-or-antivirus-flags-uvexe-as-malware).
- **Trust model:** `irm | iex` executes remote code, exactly like `curl | bash` on Linux. If you want to read it first, use the download-then-run form from Step 3.

That is the complete Windows install. Sections 3–9 below are the bash/Linux path and are **not** needed here.

---

### 3. Manual Component Setup (Optional)
If you prefer running individual setup steps separately:
```bash
cd ~/.hermes/hermes-agent
bash scripts/second-brain/setup-venv.sh
```
> **✨ NEW (Plug-and-Play):** This script will now automatically initialize your Agent's persistent memory (`MEMORY.md` and `USER.md`) with highly-optimized Second Brain workflow rules **AND dynamically inject your exact system environment specs (OS, Docker, PHP, sudo status) so the AI instantly understands your machine!**


### 4. Configure Environment Variables & Auto-Backup (Optional)
If you want to enable the Auto-Backup system (synced to cloud/GitHub) to secure your custom skills and knowledge base, open your `~/.hermes/.env` file and add the following settings:
```ini
# Directory of your Obsidian Vault (Second Brain) — Example path; you can freely name your vault directory
OBSIDIAN_VAULT_DIR=/home/user/obsidian/memo

# GitHub Backup Settings
GITHUB_USERNAME=your_github_username
GITHUB_REPO_SKILLS=hermes-skills
GITHUB_REPO_SECONDBRAIN=second-brain
```

### 5. Setup GitHub Repositories & SSH Keys (Optional)
To allow the agent to automatically push backups in the background:
1. Create 2 empty **Private** repositories on GitHub (e.g., `second-brain` and `hermes-skills`).
2. Generate an SSH key on your VPS: `ssh-keygen -t ed25519 -C "your_email@example.com"`
3. Display the public key with `cat ~/.ssh/id_ed25519.pub` and add it to your GitHub account (**Settings > SSH and GPG keys > New SSH key**).

### 6. Initialize Data Structures & First Sync
Let Hermes automatically build the empty folder structures and initialize the Git repositories. Run the sync scripts manually for the first time:
```bash
cd ~/.hermes/hermes-agent
bash scripts/second-brain/sync-second-brain.sh
bash scripts/second-brain/sync-skills.sh
```
*(After this completes, you will find your `01-Audio`, `02-Documents`, etc. folders ready in the Vault, and your custom skills will be synced).*

### 7. Automating the Sync & Daily Reflection (Cron Job) (Optional)
To make your VPS automatically sync and backup your Second Brain (every 12 hours), Custom Skills (every 24 hours), and execute Daily Reflection & Journaling (daily at 00:05) in the background, simply run the installation script:
```bash
cd ~/.hermes/hermes-agent
bash scripts/second-brain/install-cron.sh
```

### 8. Start Using It!
Reload your shell and start the agent:
```bash
source ~/.bashrc    # reload shell (or: source ~/.zshrc)
hermes              # start chatting!
```
### 9. Teaching Your Second Brain (Ingesting Knowledge)
To provide your agent with new knowledge (meeting recordings, books, research papers, etc.), simply place the raw files into your designated Obsidian Vault directory (`OBSIDIAN_VAULT_DIR`):

1. **Audio Files (`.mp3`, `.m4a`, `.wav`)**: Move them into the `01-Audio/` folder.
2. **Documents & Images (`.pdf`, `.png`, `.jpg`)**: Move them into the `02-Documents/` folder.

**What happens next?**
- The agent automatically detects new files and runs the ingestion pipeline in the background. You can also force this manually by telling the agent: *"Learn from my new files in the vault."*
- Audio is transcribed via Whisper; Documents and Images are parsed and OCR-ed.
- The extracted information is synthesized into Wikipedia-style interconnected `.md` pages in your `04-Wiki/` folder, and an updated compact index is compiled into `04-Wiki/DIGEST.md`.
- **Agent Knowledge Retrieval**: The agent consolidates durable facts into `MEMORY.md` and uses the `wiki-retrieval` skill to instantly recall wiki concepts during conversations.
- **Auto-Cleanup**: Once the knowledge has been successfully converted into Wiki pages and safely backed up to your GitHub repository, the agent's **Full Source Cleanup Cascade** kicks in. It will automatically delete the large raw source files (`.mp3`, `.pdf`, etc.) from your `01-Audio` and `02-Documents` folders to keep your server lightweight.



### Troubleshooting

#### Windows Defender or antivirus flags `uv.exe` as malware

If your antivirus (Bitdefender, Windows Defender, etc.) quarantines `uv.exe` from the Hermes `bin` folder (`%LOCALAPPDATA%\hermes\bin\uv.exe`), this is a **false positive**. The file is Astral's `uv` — the Rust Python package manager Hermes bundles to manage its Python environment. ML-based antivirus engines commonly flag unsigned Rust binaries that download and install packages.

**To verify your copy is authentic:**

```powershell
# Install GitHub CLI if needed
winget install --id GitHub.cli

# Login to GitHub
gh auth login

# Run verification
$uv = "$env:LOCALAPPDATA\hermes\bin\uv.exe"
$ver = (& $uv --version).Split(' ')[1]
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$zip = "$env:TEMP\uv.zip"
Invoke-WebRequest "https://github.com/astral-sh/uv/releases/download/$ver/uv-x86_64-pc-windows-msvc.zip" -OutFile $zip -UseBasicParsing
gh attestation verify $zip --repo astral-sh/uv
Expand-Archive $zip "$env:TEMP\uv_x" -Force
(Get-FileHash "$env:TEMP\uv_x\uv.exe").Hash -eq (Get-FileHash $uv).Hash
```

If attestation says "Verification succeeded" and the last line prints `True`, you're good.

**To whitelist Hermes:**
- **Windows Defender:** Run PowerShell as Admin → `Add-MpPreference -ExclusionPath "$env:LOCALAPPDATA\hermes\bin"`
- **Bitdefender:** Add an exception in the Bitdefender console (Protection > Antivirus > Settings > Manage Exceptions)
- Whitelist the **folder**, not the file hash — Hermes updates `uv` and the hash changes every version

For more context, see the upstream Astral reports: [astral-sh/uv#13553](https://github.com/astral-sh/uv/issues/13553), [astral-sh/uv#15011](https://github.com/astral-sh/uv/issues/15011), [astral-sh/uv#10079](https://github.com/astral-sh/uv/issues/10079).

#### `git.exe : Already on 'main'` — NativeCommandError and the install stops

Windows PowerShell 5.1 turns **every line a native command writes to stderr** into an error record, and the installer runs under `$ErrorActionPreference = 'Stop'`. git reports routine success on stderr (`Already on 'main'`, `Switched to a new branch`, clone/fetch progress), so a command that had already succeeded could abort the run:

```
git.exe : Already on 'main'
At <installer path>:95 char:5
+     & $git.Source -C $target checkout $Branch 2>$null
    + CategoryInfo          : NotSpecified: (Already on 'main':String) [], RemoteException
    + FullyQualifiedErrorId : NativeCommandError
```

Nothing is actually broken: the checkout on disk is complete and valid. Fixed in the current installer — re-download it and re-run. It resumes from the existing checkout instead of cloning ~750 MB again:

```powershell
Invoke-WebRequest -Uri https://raw.githubusercontent.com/ahlfs/hermes-agent/main/install-secondbrain.ps1 -OutFile (Join-Path $env:TEMP 'sb.ps1')
powershell -ExecutionPolicy Bypass -File (Join-Path $env:TEMP 'sb.ps1') -HermesHome 'D:/Hermes'
```

#### `hermes: not recognized` right after "Second Brain setup complete"

The install succeeded, but the window that ran it cannot see the command:

```
PS D:\Hermes> hermes doctor
hermes: The term 'hermes' is not recognized as a name of a cmdlet, function,
script file, or executable program.
```

PATH and `HERMES_HOME` are written at **user scope** by the core installer, which runs as a **child process**. Windows never re-broadcasts environment changes into a shell that is already running, so the parent window keeps its old environment. Two fixes, either one works:

```powershell
# 1) a new window — permanent, picks up the registry values
#    (close this one, open a fresh PowerShell)

# 2) this window only — no restart
$env:Path = "$env:HERMES_HOME\bin;$env:Path"
```

If it still is not found in a **new** window, the launcher was never staged. Check the real path, then run it directly:

```powershell
Test-Path D:\Hermes\bin\hermes.exe
Get-ChildItem 'HKCU:\Environment' -Name Path  # confirm the PATH entry exists
D:\Hermes\bin\hermes.exe doctor
```

The wizard now refreshes its own process PATH before printing the next steps, so it only prints `hermes doctor` when that command actually resolves, and falls back to the launcher path otherwise. If you saw the old message, re-download the installer.

#### `bash` prints `WSL (10 - Relay) ERROR: ... execvpe(/bin/bash) failed`

```
PS D:\Hermes> bash scripts/second-brain/sync-second-brain.sh
<3>WSL (10 - Relay) ERROR: CreateProcessCommon:818: execvpe(/bin/bash) failed: No such file or directory
```

That is not Git Bash. On Windows, `bash` on PATH is `C:\Windows\System32\bash.exe` — the WSL launcher, which needs an installed Linux distro and cannot open Windows paths. Git Bash sits one directory over and never gets a chance, so the failure reads as "the installer needs WSL" when nothing is missing.

Run the interpreter by path. The wizard prints exactly this line as step 4; typing it yourself:

```powershell
& 'C:\Program Files\Git\bin\bash.exe' 'D:/Hermes/hermes-agent/scripts/second-brain/sync-second-brain.sh'
```

The path is machine-specific. `where.exe bash` shows the relay first; `HERMES_GIT_BASH_PATH` (written by the installer) holds the Git Bash the gateway will actually use:

```powershell
$env:HERMES_GIT_BASH_PATH
```

Two things keep this from recurring. Scheduled runs never touch `bash` from PATH: the wizard registers each job as a `.py` wrapper in `%HERMES_HOME%\scripts`, which the scheduler launches with the same interpreter already running the gateway. That wrapper delegates to `scripts/second-brain/run-pipeline.py`, which resolves Git Bash the way the installer records it (`HERMES_GIT_BASH_PATH`, the portable Git under `%LOCALAPPDATA%\hermes\git`, the known Git-for-Windows folders) and rejects the WSL stub outright — so cron keeps working without patching `cron/scheduler_script.py`. Manual runs should quote the full path the wizard prints; the wizard prints the resolved Git Bash path instead of a bare `bash`, and warns when it had to skip the WSL relay.

#### Setup looks frozen right after `Previous config backed up to:`

```
  Previous config backed up to: D:\Hermes\backups\config\config.yaml.pre-setup.20261208-105253
  If setup changed a value you customized, restore it with:
    cp D:\Hermes\backups\... D:\Hermes\config.yaml
```

Nothing is being downloaded and no prompt is waiting for you. `config.yaml` was already written to disk *before* that message; the only thing left is the completion summary, which starts by asking "is any inference provider configured?" — and when the answer is no, that question falls through to AWS Bedrock, whose boto3 credential chain probes the EC2 metadata endpoint `169.254.169.254`. A host that silently drops link-local traffic (a corporate proxy, a locked-down firewall, some VPN clients) holds each attempt until the retry budget expires, so the wizard sits there with no output and no error.

Three ways out, cheapest first:

```powershell
# 1. The wizard writes AWS_EC2_METADATA_DISABLED=true into %HERMES_HOME%\.env, which
#    the CLI loads, so the chain answers "no" immediately instead of probing. Re-run
#    the wizard (or add that line to .env yourself) and the summary appears at once.
# 2. Skip the probe for this session only:
$env:AWS_EC2_METADATA_DISABLED = "true"
# 3. Or stop guessing and ask the process what it is doing (use the python.exe PID
#    from Get-Process python):
pip install py-spy
py-spy dump --pid 17396
```

Ctrl+C is safe at that point — the config is saved. Then finish the one step the summary was about to warn you about:

```powershell
hermes model
```

`hermes doctor` confirms the result afterwards.

#### `hermes update` refuses: `Other Hermes processes are running from this install's venv`

On Windows the update replaces compiled extensions (`.pyd`) inside the venv, so a running gateway keeps them locked. The updater pauses it first; if a process still holds the venv it refuses rather than race the sync and leave a broken install.

```
✗ Other Hermes processes are running from this install's venv:
  PID 4176  python.exe  D:\Hermes\...  ← gateway
```

An *elevated* gateway (the one started through the UAC prompt) cannot be stopped from a normal terminal, so the refusal repeats on every attempt. Stop it with the same privileges it was started with:

```powershell
# In PowerShell opened as Administrator:
hermes gateway stop
# If that does not clear it, by PID (as printed by the updater):
taskkill /F /T /PID 4176
# Confirm nothing from this install is left (expect no output):
Get-Process python,hermes -ErrorAction SilentlyContinue | Where-Object { $_.Path -like 'D:\Hermes\*' }
```

Then run `hermes update` from that same elevated window, and afterwards `hermes gateway restart`. Never use `--force-venv` to get past this: it skips the guard and can leave a half-replaced venv.

If the run ends with `RuntimeError: Windows gateway relaunch after update was not verified alive`, that part is cosmetic — the refusal had already printed its instructions and left the install untouched. Follow the three commands above.

---


## Getting Started

```bash
hermes              # Interactive CLI — start a conversation
hermes model        # Choose your LLM provider and model
hermes tools        # Configure which tools are enabled
hermes config set   # Set individual config values
hermes config get   # Print individual config values
hermes gateway      # Start the messaging gateway (Telegram, Discord, etc.)
hermes setup        # Run the full setup wizard (configures everything at once)
hermes claw migrate # Migrate from OpenClaw (if coming from OpenClaw)
hermes update       # Update to the latest version
hermes doctor       # Diagnose any issues
```

📖 **[Full documentation →](https://hermes-agent.nousresearch.com/docs/)**

---

## Skip the API-key collection — Nous Portal

Hermes works with whatever provider you want — that's not changing. But if you'd rather not collect five separate API keys for the model, web search, image generation, TTS, and a cloud browser, **[Nous Portal](https://portal.nousresearch.com)** covers all of them under one subscription:

- **300+ models** — pick any of them with `/model <name>`
- **Tool Gateway** — web search (Firecrawl), image generation (FAL), text-to-speech (OpenAI), cloud browser (Browser Use), all routed through your sub. No extra accounts.

One command from a fresh install:

```bash
hermes setup --portal
```

That logs you in via OAuth, sets Nous as your provider, and turns on the Tool Gateway. Check what's wired up any time with `hermes portal info`. Full details on the [Tool Gateway docs page](https://hermes-agent.nousresearch.com/docs/user-guide/features/tool-gateway).

You can still bring your own keys per-tool whenever you want — the gateway is per-backend, not all-or-nothing.

---

## CLI vs Messaging Quick Reference

Hermes has two entry points: start the terminal UI with `hermes`, or run the gateway and talk to it from Telegram, Discord, Slack, WhatsApp, Signal, or Email. Once you're in a conversation, many slash commands are shared across both interfaces.

| Action                         | CLI                                           | Messaging platforms                                                              |
| ------------------------------ | --------------------------------------------- | -------------------------------------------------------------------------------- |
| Start chatting                 | `hermes`                                      | Run `hermes gateway setup` + `hermes gateway start`, then send the bot a message |
| Start fresh conversation       | `/new` or `/reset`                            | `/new` or `/reset`                                                               |
| Change model                   | `/model [provider:model]`                     | `/model [provider:model]`                                                        |
| Set a personality              | `/personality [name]`                         | `/personality [name]`                                                            |
| Retry or undo the last turn    | `/retry`, `/undo`                             | `/retry`, `/undo`                                                                |
| Compress context / check usage | `/compress`, `/usage`, `/insights [--days N]` | `/compress`, `/usage`, `/insights [days]`                                        |
| Browse skills                  | `/skills` or `/<skill-name>`                  | `/<skill-name>`                                                                  |
| Interrupt current work         | `Ctrl+C` or send a new message                | `/stop` or send a new message                                                    |
| Platform-specific status       | `/platforms`                                  | `/status`, `/sethome`                                                            |

For the full command lists, see the [CLI guide](https://hermes-agent.nousresearch.com/docs/user-guide/cli) and the [Messaging Gateway guide](https://hermes-agent.nousresearch.com/docs/user-guide/messaging).

---

## Documentation

All documentation lives at **[hermes-agent.nousresearch.com/docs](https://hermes-agent.nousresearch.com/docs/)**:

| Section                                                                                             | What's Covered                                             |
| --------------------------------------------------------------------------------------------------- | ---------------------------------------------------------- |
| [Quickstart](https://hermes-agent.nousresearch.com/docs/getting-started/quickstart)                 | Install → setup → first conversation in 2 minutes          |
| [CLI Usage](https://hermes-agent.nousresearch.com/docs/user-guide/cli)                              | Commands, keybindings, personalities, sessions             |
| [Configuration](https://hermes-agent.nousresearch.com/docs/user-guide/configuration)                | Config file, providers, models, all options                |
| [Messaging Gateway](https://hermes-agent.nousresearch.com/docs/user-guide/messaging)                | Telegram, Discord, Slack, WhatsApp, Signal, Home Assistant |
| [Security](https://hermes-agent.nousresearch.com/docs/user-guide/security)                          | Command approval, DM pairing, container isolation          |
| [Tools & Toolsets](https://hermes-agent.nousresearch.com/docs/user-guide/features/tools)            | 40+ tools, toolset system, terminal backends               |
| [Skills System](https://hermes-agent.nousresearch.com/docs/user-guide/features/skills)              | Procedural memory, Skills Hub, creating skills             |
| [Memory](https://hermes-agent.nousresearch.com/docs/user-guide/features/memory)                     | Persistent memory, user profiles, best practices           |
| [MCP Integration](https://hermes-agent.nousresearch.com/docs/user-guide/features/mcp)               | Connect any MCP server for extended capabilities           |
| [Cron Scheduling](https://hermes-agent.nousresearch.com/docs/user-guide/features/cron)              | Scheduled tasks with platform delivery                     |
| [Context Files](https://hermes-agent.nousresearch.com/docs/user-guide/features/context-files)       | Project context that shapes every conversation             |
| [Architecture](https://hermes-agent.nousresearch.com/docs/developer-guide/architecture)             | Project structure, agent loop, key classes                 |
| [Contributing](https://hermes-agent.nousresearch.com/docs/developer-guide/contributing)             | Development setup, PR process, code style                  |
| [CLI Reference](https://hermes-agent.nousresearch.com/docs/reference/cli-commands)                  | All commands and flags                                     |
| [Environment Variables](https://hermes-agent.nousresearch.com/docs/reference/environment-variables) | Complete env var reference                                 |

---

## Migrating from OpenClaw

If you're coming from OpenClaw, Hermes can automatically import your settings, memories, skills, and API keys.

**During first-time setup:** The setup wizard (`hermes setup`) automatically detects `~/.openclaw` and offers to migrate before configuration begins.

**Anytime after install:**

```bash
hermes claw migrate              # Interactive migration (full preset)
hermes claw migrate --dry-run    # Preview what would be migrated
hermes claw migrate --preset user-data   # Migrate without secrets
hermes claw migrate --overwrite  # Overwrite existing conflicts
```

What gets imported:

- **SOUL.md** — persona file
- **Memories** — MEMORY.md and USER.md entries
- **Skills** — user-created skills → `~/.hermes/skills/openclaw-imports/`
- **Command allowlist** — approval patterns
- **Messaging settings** — platform configs, allowed users, working directory
- **API keys** — allowlisted secrets (Telegram, OpenRouter, OpenAI, Anthropic, ElevenLabs)
- **TTS assets** — workspace audio files
- **Workspace instructions** — AGENTS.md (with `--workspace-target`)

See `hermes claw migrate --help` for all options, or use the `openclaw-migration` skill for an interactive agent-guided migration with dry-run previews.

---

## Contributing

We welcome contributions! See the [Contributing Guide](https://hermes-agent.nousresearch.com/docs/developer-guide/contributing) for development setup, code style, and PR process.

Quick start for contributors — use the standard installer, then work from the
full git checkout it creates at `$HERMES_HOME/hermes-agent` (usually
`~/.hermes/hermes-agent`). This matches the layout used by `hermes update`, the
managed venv, lazy dependencies, gateway, and docs tooling.

```bash
curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash
cd "${HERMES_HOME:-$HOME/.hermes}/hermes-agent"
uv pip install -e ".[all,dev]"
scripts/run_tests.sh
```

Manual clone fallback (for throwaway clones/CI where you intentionally do not
want the managed install layout):

Create the venv outside the cloned source tree — a venv inside the directory
the agent operates from can be wiped by a relative-path command the agent runs
against its own checkout, destroying the running runtime mid-session.

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
uv venv ~/.hermes/venvs/hermes-dev --python 3.11
source ~/.hermes/venvs/hermes-dev/bin/activate
uv pip install -e ".[all,dev]"
scripts/run_tests.sh
```

---

## Community

- 💬 [Discord](https://discord.gg/NousResearch)
- 📚 [Skills Hub](https://agentskills.io)
- 🐛 [Issues](https://github.com/NousResearch/hermes-agent/issues)
- 🔌 [computer-use-linux](https://github.com/avifenesh/computer-use-linux) — Linux desktop-control MCP server for Hermes and other MCP hosts, with AT-SPI accessibility trees, Wayland/X11 input, screenshots, and compositor window targeting.
- 🔌 [HermesClaw](https://github.com/AaronWong1999/hermesclaw) — Community WeChat bridge: Run Hermes Agent and OpenClaw on the same WeChat account.

---

## License

MIT — see [LICENSE](LICENSE).

Built by [Nous Research](https://nousresearch.com).
