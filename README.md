<div align="center">

# 🎮 Linux Gaming Stutter Fix

**Games turn into a slideshow ~30–40 minutes after launch, and only restarting the game helps.**
What it looked like, how I diagnosed it, and what fixed it for me (Fedora KDE + AMD APU).

![Fedora](https://img.shields.io/badge/Fedora-45-51A2DA?logo=fedora&logoColor=white)
![KDE Plasma](https://img.shields.io/badge/KDE%20Plasma-6.8%20(Wayland)-1D99F3?logo=kde&logoColor=white)
![AMD](https://img.shields.io/badge/AMD-Ryzen%205%205600H%20%2B%20Vega%207-ED1C24?logo=amd&logoColor=white)
![Status](https://img.shields.io/badge/status-workaround%20found%20(still%20testing)-yellow)

🇷🇺 [Читать на русском](README.ru.md)

</div>

---

> [!TIP]
> **TL;DR:** if your Steam games stutter after ~30–40 minutes on Linux and you run **Steam as a Flatpak**, try the **native Steam** package instead. For me this removed the problem completely (155+ minute session, no stutter).

## 🔍 Symptoms

- Starts **~30–40 minutes after the game process launches** (not after a match or level). In CS2 it was ~30 minutes every time.
- The FPS counter looks fine, but frame times **alternate between ~11 ms and ~68 ms** (seen with `DXVK_HUD=fps,frametimes,gpuload`).
- The game's own GPU load drops roughly by half (e.g. 80–95 % → 20–65 %) while the system GPU load stays high.
- Not temperature (CPU Tctl ≤ ~68 °C, GPU edge ≤ ~62 °C), not clocks (SCLK 1800 MHz), not RAM or swap.
- The whole desktop may feel choppy while the cursor stays smooth. Restarting `plasmashell` fixes the desktop, **not the game**.
- Only **restarting the game** fixes it, for the next ~30–40 minutes.
- Seen in Dark Souls III (Proton Experimental and 11.0), CS2 (native, no Proton), Far Cry 5 and REPO. All launched from the **Flatpak** Steam.

## 💻 Test machine

| | |
|---|---|
| OS | Fedora 45, kernel 7.3.8 |
| Desktop | KDE Plasma 6.8, Wayland |
| CPU / GPU | Ryzen 5 5600H, integrated Radeon Vega 7 (512 MB UMA) |
| Mesa | 26.2.8 |
| Display | 1080p, 240 Hz external monitor |

## ✅ The fix: native Steam instead of Flatpak Steam

> [!IMPORTANT]
> This is what worked for me on one machine. I do not know *why* the Flatpak sandbox causes it. See [Status](#-status).

1. Enable RPM Fusion and install Steam:
   ```bash
   sudo dnf install \
     https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
     https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
   sudo dnf install steam
   ```
2. Move your games: add the old library folder in **Steam → Settings → Storage**, or copy it:
   ```bash
   # example only, adapt paths; never run both Steams on the same library at once
   rsync -a ~/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/ ~/.local/share/Steam/steamapps/
   ```
3. Back up anything you care about, **then** remove the Flatpak version:
   ```bash
   flatpak uninstall --delete-data com.valvesoftware.Steam
   ```

## ❌ What did NOT help

| Tried | Result |
|---|---|
| Swap off, `vm.swappiness`, zram tuning | no change |
| GPU power level `high`, `ppfeaturemask`, `gttsize` | no change |
| `tsc=reliable`, TSC/HPET clocksource | no change (stutter with both) |
| Tearing allowed, window size / mode changes | no change |
| Restarting `plasmashell` | fixes the desktop only |
| gamescope, `gamemoderun`, Proton Experimental → 11.0 | no change |
| Stopping a CPU-heavy proxy core (xray) | less stutter, **not the cause** |

Not tested properly: an older kernel (the one I booted was the same version).

## 🛠️ Diagnostics

[`diag.sh`](diag.sh) logs system and per-process state every few seconds and takes a detailed snapshot on demand.

```bash
sudo nice -n 10 bash diag.sh        # start right after the game launches
# press Enter the moment the stutter starts, Ctrl+C to stop
```

Output goes to `~/diag/<date>/`:

- `fast.log`: game CPU / GPU share, run-queue wait, KWin GPU share, VRAM / GTT, clocks, pressure, top CPU consumers
- `heavy.log`: per-thread CPU, thread wait states, who uses the GPU, fences, sensors, kernel and journal lines
- `info.txt`: kernel, versions, swap, game environment (`LD_PRELOAD`, DXVK, Proton variables)

## 📌 Status

- [x] Dark Souls III on native Steam: 155+ min, no stutter
- [ ] CS2 on native Steam: 40+ min
- [ ] Reproduced on a second machine
- [ ] Root cause inside the Flatpak sandbox identified

## 🤝 Contributing

Seen the same thing? Open an issue with your distro, desktop, GPU, how you install Steam and (ideally) a `fast.log` from around the moment it starts.

## ⚠️ Disclaimer

One machine, one user, no warranty. Commands that remove data are marked; read them before running.
