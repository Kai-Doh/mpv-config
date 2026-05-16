# MPV Config

A high-quality MPV setup for Windows focused on anime, movies, HDR, and streaming. Combines SVP frame interpolation, Anime4K AI upscaling, HDR auto-profiles, ModernZ UI, and a custom intelligent SVP toggle script.

Built on AMD hardware (Radeon RX 7900 XTX). NVIDIA users may want to tweak `gpu-api` settings, but most of this is GPU-agnostic.

## Features

- **HDR auto-profile** — automatically switches to Vulkan + HDR passthrough on bt.2020/PQ/HLG content; stays on D3D11 + SVP for SDR
- **Intelligent SVP toggle** — auto-disables frame interpolation on HDR, 4K film, and already-high-fps content; auto-enables for anime
- **Anime4K v4 upscaling** — all 6 official modes (A, B, C, A+A, B+B, C+A) bound to Ctrl+1 through Ctrl+6
- **ModernZ OSC** — clean modern UI with playlist, speed, screenshot, loop buttons; SponsorBlock segment markers on the seekbar
- **SponsorBlock** — auto-skips sponsored/intro/outro segments on YouTube
- **Auto-playlist** — opens one episode, queues the rest of the folder
- **Seekbar thumbnails** — via thumbfast
- **Streaming-friendly cache** — tuned for SMB shares and HTTP streams

## Prerequisites

- [MPV](https://mpv.io/) — recent Windows build
- [SVP 4](https://www.svp-team.com/) — Pro recommended for full features
- [Anime4K shaders](https://github.com/bloc97/Anime4K/releases) — download GLSL release and extract `.glsl` files to `%APPDATA%\mpv\shaders\`
- (Optional) [ff2mpv](https://github.com/woodruffw/ff2mpv) — browser → MPV integration
- (Optional) [Streamlink](https://streamlink.github.io/) — Twitch live streams
- (Optional) [yt-dlp](https://github.com/yt-dlp/yt-dlp) — YouTube downloads

## Installation

### 1. Clone this repo into MPV's config location

```powershell
# Back up your existing config if you have one
if (Test-Path "$env:APPDATA\mpv") {
    Rename-Item "$env:APPDATA\mpv" "$env:APPDATA\mpv.backup"
}

git clone https://github.com/Kai-Doh/mpv-config.git "$env:APPDATA\mpv"
```

### 2. Install third-party scripts

These come from upstream repos and are fetched at install time:

```powershell
$mpvDir = "$env:APPDATA\mpv"
New-Item -ItemType Directory -Force -Path "$mpvDir\scripts" | Out-Null
New-Item -ItemType Directory -Force -Path "$mpvDir\fonts" | Out-Null

# ModernZ OSC (from release assets)
$release = Invoke-RestMethod "https://api.github.com/repos/Samillion/ModernZ/releases/latest"
curl.exe -L -o "$mpvDir\scripts\modernz.lua" ($release.assets | Where-Object { $_.name -eq "modernz.lua" }).browser_download_url
curl.exe -L -o "$mpvDir\fonts\modernz-icons.ttf" ($release.assets | Where-Object { $_.name -eq "modernz-icons.ttf" }).browser_download_url

# thumbfast (seekbar thumbnails)
curl.exe -L -o "$mpvDir\scripts\thumbfast.lua" "https://raw.githubusercontent.com/po5/thumbfast/master/thumbfast.lua"

# SponsorBlock minimal
curl.exe -L -o "$mpvDir\scripts\sponsorblock_minimal.lua" "https://codeberg.org/jouni/mpv_sponsorblock_minimal/raw/branch/master/sponsorblock_minimal.lua"

# Autoload (next episode auto-queue)
curl.exe -L -o "$mpvDir\scripts\autoload.lua" "https://raw.githubusercontent.com/mpv-player/mpv/master/TOOLS/lua/autoload.lua"

# mpvSockets (SVP integration — copy from your SVP install)
if (Test-Path "C:\Program Files\SVP 4\mpv64\scripts\mpvSockets.lua") {
    Copy-Item "C:\Program Files\SVP 4\mpv64\scripts\mpvSockets.lua" "$mpvDir\scripts\"
}
```

### 3. Download Anime4K shaders

```powershell
$mpvDir = "$env:APPDATA\mpv"
New-Item -ItemType Directory -Force -Path "$mpvDir\shaders" | Out-Null

$release = Invoke-RestMethod "https://api.github.com/repos/bloc97/Anime4K/releases/latest"
$zipAsset = $release.assets | Where-Object { $_.name -like "GLSL*Windows*.zip" } | Select-Object -First 1
curl.exe -L -o "$env:TEMP\anime4k.zip" $zipAsset.browser_download_url
Expand-Archive "$env:TEMP\anime4k.zip" -DestinationPath "$env:TEMP\anime4k" -Force
Get-ChildItem "$env:TEMP\anime4k" -Filter "*.glsl" -Recurse | Copy-Item -Destination "$mpvDir\shaders\"
```

### 4. SVP integration (optional)

If you have SVP 4 installed, add its Python and VapourSynth dirs to PATH:

```powershell
$svpRoot = "C:\Program Files\SVP 4"
$pyDir = (Get-ChildItem "$svpRoot\extensions\python64\*" -Directory | Select-Object -Last 1).FullName
$vpsDir = (Get-ChildItem "$svpRoot\extensions\vps_portable64\*" -Directory | Select-Object -Last 1).FullName

$currentPath = [Environment]::GetEnvironmentVariable("PATH", "User")
$newPath = "$currentPath;$svpRoot\mpv64;$pyDir;$vpsDir"
[Environment]::SetEnvironmentVariable("PATH", $newPath, "User")
[Environment]::SetEnvironmentVariable("PYTHONPATH", $vpsDir, "User")
```

Note: SVP's version-numbered subdirs change with updates. If SVP integration breaks after an SVP update, re-run the above to refresh paths.

### 5. Restart MPV

Open any video. You should see the ModernZ OSC at the bottom and an OSD message showing the SVP toggle decision.

## Hotkeys

| Key | Action |
|---|---|
| `S` | Toggle SVP (cycles: auto → force off → force on → auto) |
| `Ctrl+1` | Anime4K Mode A — modern 1080p anime (default) |
| `Ctrl+2` | Anime4K Mode B — soft/older sources |
| `Ctrl+3` | Anime4K Mode C — noisy/compressed sources |
| `Ctrl+4` | Anime4K Mode A+A — heavy restoration (only on 2x+ upscale targets) |
| `Ctrl+5` | Anime4K Mode B+B — heavy soft restoration |
| `Ctrl+6` | Anime4K Mode C+A — heavy denoise + restore |
| `Ctrl+0` | Disable all shaders |
| `>` / `<` | Next / previous in playlist |
| `F8` | Show playlist overlay |

## svp_toggle.lua — design

The SVP auto-toggle script decides whether SVP should run, in priority order:

1. **Manual override** via `S` key wins over all auto-detection
2. **Path-based**: `\anime\` → SVP on; `\movies\` or `\series\` → SVP off
3. **HDR content** (bt.2020 primaries + PQ/HLG gamma) → SVP off
4. **Already high fps** (≥47 fps) → SVP off
5. **4K + 24fps** → SVP off (cinematic film)
6. **Default** → SVP on

The OSD shows the decision and reason on every file load. Press `S` to cycle through manual states if auto-detection is wrong.

## HDR auto-profile

`mpv.conf` includes a profile that activates on bt.2020 + PQ/HLG content, switching the GPU backend to Vulkan and enabling HDR passthrough. Falls back to standard D3D11 + SDR pipeline for everything else.

## SVP recommended profile (anime)

After installing SVP, create a profile tuned for anime:

- Target framerate: **To screen**
- Frame interpolation mode: **Adaptive**
- SVP shader: **2. Sharp (anime)**
- Artifacts masking: **Strongest**
- Motion vectors precision: **One pixel**
- Motion vectors grid: **14 px. Average 1**
- Decrease grid step: **By two with local refinement**
- Search radius: **Large**
- Wide search: **Strong**
- Processing of scene changes: **Repeat frame**

## Stremio Community integration

To make Stremio Community Edition's embedded MPV use this config:

```powershell
$stremioConfig = "$env:LOCALAPPDATA\Programs\LNV\Stremio-5\portable_config"

# Backup Stremio's defaults
Copy-Item $stremioConfig "$stremioConfig.backup" -Recurse

# Symlink (requires Developer Mode enabled or admin PowerShell)
New-Item -ItemType SymbolicLink -Path "$stremioConfig\mpv.conf" -Target "$env:APPDATA\mpv\mpv.conf"
New-Item -ItemType SymbolicLink -Path "$stremioConfig\scripts" -Target "$env:APPDATA\mpv\scripts"
New-Item -ItemType SymbolicLink -Path "$stremioConfig\script-opts" -Target "$env:APPDATA\mpv\script-opts"
New-Item -ItemType SymbolicLink -Path "$stremioConfig\shaders" -Target "$env:APPDATA\mpv\shaders"
New-Item -ItemType SymbolicLink -Path "$stremioConfig\input.conf" -Target "$env:APPDATA\mpv\input.conf"
```

**Important caveat**: Stremio Community uses embedded libmpv, not a separate `mpv.exe` process. This means SVP cannot inject into Stremio's player. For SVP to work with Stremio streams, use the M3U external player export option in Stremio settings, which launches standalone MPV.

## Known limitations

- SVP requires standalone `mpv.exe`; embedded libmpv (Stremio Community, web players, etc.) cannot use it
- Anime4K shaders not bundled — fetch them from upstream (see Installation step 3)
- The `svp_toggle.lua` script relies on path-based detection. Streams via Stremio do not have `\anime\` in the URL path, so it falls back to HDR/fps detection
- Mode A+A and similar "+" modes can oversharpen on 1:1 resolution playback; only use them when actually upscaling to a higher-res display

## Credits

- [ModernZ](https://github.com/Samillion/ModernZ) — modern OSC UI for MPV
- [thumbfast](https://github.com/po5/thumbfast) — seekbar thumbnails
- [sponsorblock_minimal](https://codeberg.org/jouni/mpv_sponsorblock_minimal) — SponsorBlock for MPV
- [autoload](https://github.com/mpv-player/mpv/blob/master/TOOLS/lua/autoload.lua) — official MPV playlist autoload
- [Anime4K](https://github.com/bloc97/Anime4K) — anime upscaling shaders
- [SVP](https://www.svp-team.com/) — frame interpolation engine

## License

MIT — see [LICENSE](LICENSE)
