<div align="center">

<img width="100%" src="https://capsule-render.vercel.app/api?type=waving&color=0:0f0c29,50:302b63,100:24243e&height=220&section=header&text=xper5&fontSize=75&fontColor=ffffff&fontAlignY=38&animation=fadeIn&desc=Volatile%20Root%20%26%20In-Memory%20kexec%20for%20the%20Xperia%205%20III&descAlignY=58&descSize=18&descColor=b9b3ff"/>

<br>

<a href="#quick-start">
<img src="https://readme-typing-svg.demolab.com/?font=Fira+Code&weight=600&size=20&duration=2800&pause=900&color=00E676&center=true&vCenter=true&width=700&lines=No+unlocked+bootloader.;No+fastboot+flashing.;Zero+stock+partition+changes.;Root+%2B+kexec+%E2%80%94+entirely+in+RAM." alt="Typing SVG"/>
</a>

<br><br>

[![Build & Publish Rolling Release](https://img.shields.io/github/actions/workflow/status/Afaqraza12/xper5/release.yml?style=for-the-badge&label=rolling%20release&logo=githubactions&logoColor=white&color=00E676)](https://github.com/Afaqraza12/xper5/actions/workflows/release.yml)
[![Device](https://img.shields.io/badge/Xperia%205%20III-SOG05%20%2F%20pdx214-7C4DFF?style=for-the-badge&logo=sony&logoColor=white)](#target-device)
[![SoC](https://img.shields.io/badge/Snapdragon%20888-SM8350-FF5252?style=for-the-badge&logo=qualcomm&logoColor=white)](#target-device)
[![Android](https://img.shields.io/badge/Android%2013-5.4.210--qgki-00E676?style=for-the-badge&logo=android&logoColor=white)](#target-device)
[![License](https://img.shields.io/badge/License-GPLv2-40C4FF?style=for-the-badge&logo=gnu&logoColor=white)](LICENSE)

<p>
  <a href="#quick-start"><img alt="Quick Start" src="https://img.shields.io/badge/-Quick%20Start-1a1a2e?style=flat-square"></a>
  <a href="#how-it-works"><img alt="Architecture" src="https://img.shields.io/badge/-Architecture-1a1a2e?style=flat-square"></a>
  <a href="#booting-a-custom-kernel-kexec"><img alt="Custom Kernel" src="https://img.shields.io/badge/-Custom%20Kernel-1a1a2e?style=flat-square"></a>
  <a href="#booting-lineageos-200-experimental"><img alt="LineageOS 20" src="https://img.shields.io/badge/-LineageOS%2020-1a1a2e?style=flat-square"></a>
  <a href="#hardware-status"><img alt="Hardware Matrix" src="https://img.shields.io/badge/-Hardware%20Matrix-1a1a2e?style=flat-square"></a>
  <a href="#credits"><img alt="Credits" src="https://img.shields.io/badge/-Credits-1a1a2e?style=flat-square"></a>
</p>

</div>

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:7C4DFF,100:00E676&height=3"/>

<br>

<table width="100%" border="0">
<tr>
<td width="50%" valign="top">

### 🛡️&nbsp; Stock&nbsp;+&nbsp;KernelSU‑Next
Full `uid=0` root, LSPosed, Zygisk‑Next, and a 1‑Click Shizuku APK — on the **untouched Stock kernel**.

> **Best for:** daily driving. 100% of hardware works.

</td>
<td width="50%" valign="top">

### 🚀&nbsp; In‑Memory&nbsp;`kexec`&nbsp;(`5.4.229`)
Live EL1 handover to a custom Linux kernel, a BusyBox USB shell, or an isolated LineageOS 20.0.

> **Best for:** kernel hacking & guest OS R&D.

</td>
</tr>
</table>

Carrier Sony phones like the KDDI **`SOG05`** ship with `Bootloader unlock allowed: No`, locking down `boot`, `dtbo`, `vbmeta`, and `super`. `xper5` turns that limitation around — entirely in memory.

> [!TIP]
> **100% non‑destructive.** Stock partitions are never modified. Holding **Power + Vol Up (~10s)** always cold‑reboots cleanly back into untouched Stock Android.

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:7C4DFF,100:00E676&height=3"/>

## 🎯 Target Device

| Component | Details |
| :-- | :-- |
| **Model** | Sony Xperia 5 III (`SOG05` / `pdx214` / `SM8350` Snapdragon 888) |
| **Stock Firmware** | KDDI `61.2.D.0.153` — Android 13 (`5.4.210-qgki-g55a0c74ba38a`) |
| **Guest Kernel (`kexec`)** | `5.4.229-xperia-kexec` (warm‑kexec patched, `LTO=n`, `CFI=n`) |
| **Hypervisor** | Qualcomm Gunyah (EL2) — `kexec` runs at EL1 with live Stage‑2 memory carving |

> [!WARNING]
> **Safety first**
> - Back up `ta`, `modemst1`, `modemst2`, `persist`, `fsc`, and `fsg` (read‑only) to your PC before experimenting.
> - Keep **battery ≥ 50%** and **device temp < 42 °C** before running `kexec -e` — enforced automatically by `boot_kexec.sh`.

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:7C4DFF,100:00E676&height=3"/>

## 🧠 How It Works

```mermaid
flowchart TB
    A["📱 Stock Android 13 Boot\n5.4.210-qgki · Locked Bootloader"] --> B{"Choose Root Method"}
    B -->|"On-Device, no PC"| C["SOG05 Root APK + Shizuku"]
    B -->|"PC USB ADB"| D["bash root.sh"]
    C --> E["🔓 GhostLock Temp Root\nKASLR Leak + Symbol Rebase"]
    D --> E
    E --> F["🛡️ KernelSU-Next LKM Loaded\nDaily-Driver Root Active"]
    F -->|"Optional kexec handover"| G["⚙️ deploy.sh + kexec_dtb_patch\nCarves Gunyah Stage-2 Holes"]
    G --> H["🚀 kexec -e → 5.4.229-xperia-kexec"]
    H --> I["💻 BusyBox Root Shell\nUSB Serial + NCM Ethernet"]
    H --> J["🤖 LineageOS 20.0 GSI\nInternal UFS or USB-NBD"]

    classDef stock fill:#1b2e1b,stroke:#00E676,color:#e8f5e9,stroke-width:2px
    classDef kexec fill:#2e1b2e,stroke:#7C4DFF,color:#f3e8fd,stroke-width:2px
    classDef guest fill:#17213a,stroke:#40C4FF,color:#e3f6ec,stroke-width:2px
    classDef neutral fill:#20232a,stroke:#888,color:#eee

    class A,B,C,D neutral
    class E,F stock
    class G,H kexec
    class I,J guest
```

<details>
<summary><b>🔬 Technical highlights — click to expand</b></summary>
<br>

1. **Dynamic KASLR Symbol Rebasing** (`kspatch` / `resolve_symbols.py`) — leaks the live kernel `text_base` via hardware perf counters and patches 34 unexported symbols (`do_mount`, `selinux_state`, `task_work_add`, etc.) from `SHN_UNDEF` to `SHN_ABS` before `insmod`.
2. **Live Gunyah Stage‑2 Carving** (`kexec_dtb_patch`) — snapshots `/proc/kexec_secure_pages`, carves 2 MB‑aligned hypervisor‑locked holes out of `/memory`, disables `qcom,ion-heap@14`, and puts Stock display DMA to sleep before `kexec -e`.
3. **Zero‑Write UFS Isolation** (`f2fs_pin_check` + `dm_setup`) — reads the ephemeral `dm-default-key` wrapped key from `/proc/kexec_dm_key` into a RAM‑only `tmpfs` overlay, mounts F2FS‑pinned images inside `/data/kexec_gsi/`, and locks physical `/dev/sd*` partitions read‑only (`BLKROSET=1`).
4. **PureSoft KeyMint RAM Patch** — patches `libkm_compat.so` in RAM so KeyMint falls back to software KeyMint without touching TrustZone/QSEE.

</details>

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:7C4DFF,100:00E676&height=3"/>

## ⚡ Quick Start

Everything is driven by **4 root scripts** — binaries are fetched automatically from [GitHub Releases (`latest`)](../../releases/latest).

| Step | Command | Purpose |
| :-: | :-- | :-- |
| **1** | `bash root.sh` | Obtain temp root & load **KernelSU‑Next** over USB ADB |
| **2** | `bash deploy.sh` | Push `kexec` LKMs, tools, DTB, & `Image.xperia` to `/data/kexec/` |
| **3** | `bash boot.sh --shell --stage-only` | Dry‑run DTB carving & RAM staging check (no reboot) |
| **4** | `bash boot.sh --shell` | Execute `kexec -e` → **5.4.229** kernel + BusyBox USB shell |

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:7C4DFF,100:00E676&height=3"/>

## 🛡️ Root on Stock Android 13

<details open>
<summary><b>Option A — On‑Device 1‑Click APK</b> <i>(no PC needed after setup)</i></summary>
<br>

1. Install **[Shizuku](https://shizuku.rikka.app/)**, **[ReSukiSU](https://github.com/resukisu/resukisu/releases)**, and `app-arm64-v8a-release.apk` from [GitHub Releases](../../releases/latest).
2. Start Shizuku via **Wireless Debugging**.
3. Open **SOG05 Root**, grant Shizuku permission, and tap **One‑click root**.

</details>

<details>
<summary><b>Option B — PC over USB ADB</b></summary>
<br>

```bash
bash root.sh
```

*If the probabilistic exploit misses or triggers a reboot, wait ~30s after Stock Android finishes booting and run `bash root.sh` again.*

</details>

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:7C4DFF,100:00E676&height=3"/>

## 🚀 Booting a Custom Kernel (`kexec`)

```bash
# Deploy release binaries & 5.4.229 Image.xperia (pass --kernel /path/to/Image for your own build)
bash deploy.sh

# Dry-run stage in RAM (verifies DTB holes and SEC_MD5 without rebooting)
bash boot.sh --shell --stage-only

# Boot into BusyBox shell over USB Serial (/dev/ttyACM* / COMx) + NCM Ethernet (192.168.7.2)
bash boot.sh --shell

# Optional: 22s diagnostic boot (auto-resets to Stock with /sys/fs/pstore/console-ramoops-0)
bash boot.sh --shell --diag
```

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:7C4DFF,100:00E676&height=3"/>

## 🤖 Booting LineageOS 20.0 *(Experimental)*

<details>
<summary><b>Option A — Untethered Internal UFS Boot</b> <code>--ufs</code> <i>(no PC needed after setup)</i></summary>
<br>

1. Grab a **LineageOS 20.0 `arm64_bvN`** GSI (`system.img`, raw ext4) and generate virtual `userdata.img` + `metadata.img` (+ `persist.img`):
   ```bash
   bash kexec/launcher/prep_gsi_tools.sh /path/to/gsi
   ```
   *(Optional `system_ext.img` and `product.img` are also detected and mounted automatically if present.)*

2. Push & F2FS‑pin images into `/data/kexec_gsi/` — requires **≥ 10 GiB** free on `/data`:
   ```bash
   bash deploy.sh --gsi-dir /path/to/gsi --stage-ufs
   ```

3. Boot hands‑free from PC, or directly from Termux on the phone:
   ```bash
   bash boot.sh --ufs
   # Or untethered in Termux:
   su -c '/data/kexec/boot_kexec.sh --ufs --boot'
   ```
   *(Add `--hold` to pause in the USB debug shell before `switch_root`.)*

</details>

<details>
<summary><b>Option B — PC USB‑NBD Streaming</b> <code>--android</code></summary>
<br>

```bash
# 1. Start NBD server on PC
python3 kexec/host/nbd_server.py --dir /path/to/gsi

# 2. Optional live /dev/kmsg capture
python3 kexec/host/kmsg_receiver.py

# 3. Boot guest Android, then run `touch /dev/.kexec_go` on telnet 192.168.7.2:2323
bash boot.sh --android
```

</details>

<details>
<summary><b>🛠️ Rebuilding components from source</b> <i>(Linux / WSL2)</i></summary>
<br>

```bash
bash build.sh                           # Rebuild kexec LKMs, tools & both initrds
bash build.sh --with-kernel             # Also compile 5.4.229 guest kernel (Image.xperia)

# Individual component builders:
bash kexec/mod/build.sh
bash kexec/launcher/build_dtb_patch.sh
bash kexec/launcher/build_initrd_android.sh
bash kexec/launcher/build_initrd_shell.sh
bash kexec/kernel/build.sh
```

</details>

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:7C4DFF,100:00E676&height=3"/>

## 📊 Hardware Status

| Subsystem | Stock + KernelSU | `kexec` LineageOS 20.0 | Notes |
| :-- | :-: | :-: | :-- |
| 120 Hz OLED Display (`1080×2520`) | ✅ | ✅ | `modeId=2` persists across boots |
| Touchscreen (`sec_ts`) | ✅ | ✅ | ~98 ms wake (`gpi.c` teardown patch) |
| Wi‑Fi (`wlan0`) | ✅ | ✅ | Connects normally |
| USB MTP & ADB | ✅ | ✅ | Native `ffs.mtp` + `ffs.adb` in `--ufs` |
| Vibration & Notification LED | ✅ | ✅ | Working |
| Camera | ✅ | ❌ | CDSP & Camera HAL masked on warm kexec |
| Modem / Calls / Cellular Data | ✅ | ❌ | `smp2p` warm‑kexec `stop_ack` + EFS blocked by Gunyah |
| Audio (Speaker / Mic / 3.5 mm) | ✅ | ❌ | Blocked on ADSP pass‑#1 SMP2P handshake |
| Battery Gauge / Readings | ✅ | ❌ | Blocked on ADSP `pmic_glink` SMP2P race |
| Fingerprint / HW Keystore | ✅ | ❌ | QSEE masked; PureSoft KeyMint RAM patch active |
| Bluetooth / NFC / GPS / Sensors / SD | ✅ | ❓ | Untested in guest Android |

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:7C4DFF,100:00E676&height=3"/>

## 📁 Project Layout

```text
xper5/
├── root.sh                     # [1] Temp root + KernelSU-Next loader over ADB
├── build.sh                    # [2] Rebuild kexec LKMs, tools, initrds & guest kernel
├── deploy.sh                   # [3] Deploy /data/kexec/ (+ optional --gsi-dir F2FS pinning)
├── boot.sh                     # [4] Stage or boot guest kernel / OS via kexec -e
│
├── kexec/
│   ├── mod/                    # ARM64 kexec LKM (j4nn-kexec-mod) & loader
│   ├── kernel/                 # Guest 5.4 warm-kexec patch, config helper & builder
│   ├── launcher/                # boot_kexec.sh, C helpers (src/), initrds & builders
│   └── host/                   # PC helpers: nbd_server.py, kmsg_receiver.py, telnet_exec.py
├── root/
│   ├── exploit/                 # GhostLock exploit C sources & deploy_sog05.sh
│   ├── apk/                     # Standalone 1-Click Shizuku Root Android app
│   ├── kspatch/                 # On-device ARM64 ELF symbol rebaser
│   └── ksu/                     # KernelSU loader, patcher & symbol resolver
├── device/sog05-5.4.210/       # Stock DTB, kallsyms.gz, kernel_config, kheaders, Module.symvers
└── legacy/                     # Original v1 kexec, GhostBoot/GhostDisplay, & DSU scripts
```

<img width="100%" src="https://capsule-render.vercel.app/api?type=rect&color=0:7C4DFF,100:00E676&height=3"/>

## 📱 SO-53B (NTT docomo) — verified

The docomo variant `SO-53B` (pdx214, kernel `5.4.210-qgki-g90a273aa1b9a`, firmware `61.2.C.0.212`) runs this pipeline with the **same offsets as SOG05** — no separate target is needed. Struct offsets were re-derived from the docomo firmware image and match upstream exactly (`init_task 0x2bb0ac0`, `init_cred 0x2bbd1f0`, `root_task_group 0x2e0f760`, `selinux_state 0x2dfc000`, `sysctl_bootid 0x2ea0431`, `KIMAGE_TEXT_BASE 0xffffffc010000000`).

Full field notes and scripts: **[`docomo/README.md`](docomo/README.md)**

Two requirements that are easy to miss:

- The KernelSU-Next manager needs **uapi ≥ 6** (the LKM reports `v4.1.0 (34678-6)`). Public releases top out at uapi 5 (`v3.4.2 (33355-5)`) and 4 (`ReSukiSU v4.2.0-rc3`), both of which refuse to work. Use a main-branch CI build, e.g. `KernelSU_Next_v3.4.2-402-g4db69eac_33757-release.apk` (`33757-6`).
- `sulogd` must be alive. Without it, unprivileged apps that exec `su` are silently aliased to `sh`, so root detection fails with no error and no prompt.

Windows helper: `docomo/restore_root.ps1` (exploit → dump kallsyms → re-patch the LKM → insmod → set manager → start sulogd).

Prebuilt APKs are attached to the **[`so53b-v1` release](https://github.com/KearChen/xper5-so53b-docomo-root/releases/tag/so53b-v1)**: the KernelSU-Next manager that matches uapi 6 (`33757-6`, required), and the upstream 1-Click Shizuku root APK (`com.sog05.root`). Note that the 1-Click APK hardcodes ReSukiSU / SukiSU Ultra as its manager, so its manager step must be overridden with `ksud debug set-manager com.rifsxd.ksunext`.

## 🙏 Credits

This project stands on the shoulders of incredible open‑source work:

- **[Ultra119](https://github.com/Ultra119/xper5)** — the huge `kexec-debug` overhaul that turned `xper5` into a working, boots‑to‑desktop ARM64 `kexec` platform: Gunyah Stage‑2 memory hole carving (`kexec_dtb_patch` & `/proc/kexec_secure_pages`), Gunyah WDT / `VBAR_EL1` / PMIC warm‑reset handover, `5.4.229` warm‑kexec guest kernel patches, PureSoft KeyMint RAM patch, untethered HWKM `dm-default-key` + FIEMAP (`f2fs_pin_check` / `dm_setup`) internal‑UFS boot, USB‑NBD streaming, unified 4‑script workflow, and the rolling CI release pipeline.
- **[Afaqraza12](https://github.com/Afaqraza12/xper5)** — original `xper5` creator: GhostLock temporary root pipeline, KernelSU‑Next LKM loader & symbol resolution (`kspatch` / `resolve_symbols.py`), 1‑Click Shizuku root APK, GhostBoot/DSU scripts, and initial Xperia 5 III `kexec` bundle.
- **[j4nn](https://github.com/j4nn/kexec-mod) & Fabian Mastenbroek** — `kexec_mod` / ARM64 `kexec` loadable kernel module and `redir.so`.
- **[Skyler1n](https://github.com/Skyler1n/android_kernel_sony_sm8350)** — Sony Xperia SM8350 Android 13 kernel tree base.
- **[KernelSU‑Next](https://github.com/KernelSU-Next/KernelSU-Next)** & **[ReSukiSU](https://github.com/resukisu/resukisu)** — kernel‑level root framework and Android superuser manager.
- **[Andy Yan (`AndyCGYan`)](https://github.com/AndyCGYan)** — LineageOS 20.0 `arm64_bvN` GSI builds.

<br>

<div align="center">

**Released under [GNU GPL v2.0](LICENSE)**
*Built for the locked‑bootloader Sony Xperia 5 III community*

⭐ **If `xper5` got your device booting, consider starring the repo!**

<img width="100%" src="https://capsule-render.vercel.app/api?type=waving&color=0:24243e,50:302b63,100:0f0c29&height=100&section=footer"/>

</div>
