# xper5 — Temporary root + KernelSU-Next for the Sony Xperia 5 III

Memory-resident (`in-RAM`) root pipeline for the **locked-bootloader Sony Xperia 5 III** (`pdx214`, Snapdragon 888 / SM8350, Android 13). It gains `uid=0` through the GhostLock kernel exploit, loads a **KernelSU-Next** LKM into the live kernel, crowns the superuser manager, and keeps `sulogd` resident.

> [!NOTE]
> **Volatile root by design.** Nothing is written to `boot`, `dtbo`, `vbmeta`, or `super`. Every reboot drops root; the whole pipeline must be re-run on each boot because KASLR changes every start. Holding **Power + Vol Up (~10 s)** always cold-boots back into untouched stock Android.

## Supported devices

| Variant | Model | Firmware | Kernel | Status |
| :-- | :-- | :-- | :-- | :-- |
| KDDI | `SOG05` / pdx214 | `61.2.D.0.153` | `5.4.210-qgki-g55a0c74ba38a` | Upstream target |
| NTT docomo | `SO-53B` / pdx214 | `61.2.C.0.212` | `5.4.210-qgki-g90a273aa1b9a` | Verified — same offsets as SOG05 |

The two carriers share the same struct layout, so the SOG05 payload and offsets work for the docomo variant without a separate target.

## Prerequisites

- Android **debugging (ADB)** enabled on the phone, connected over USB.
- Device **unlocked** on the lock screen before running anything (FBE CE storage is encrypted while locked; third-party apps appear "not found" otherwise).
- A matching KernelSU-Next manager APK. The LKM reports `v4.1.0 (34678-6)`, **uapi 6**; a public release manager at uapi 4/5 will refuse to work. Use a main-branch CI build (e.g. `KernelSU_Next_..._33757-6`).
- Back up `ta`, `modemst1/2`, `persist`, `fsc`, `fsg` (read-only) to your PC before experimenting.

## How it works

```mermaid
flowchart TB
    A["Stock Android 13<br/>5.4.210 · Locked bootloader"] --> B["GhostLock exploit<br/>temporary uid=0"]
    B --> C["Leak live KASLR text_base<br/>via hardware perf counter"]
    C --> D["kspatch / resolve_symbols<br/>rebase ko symbols to live addresses"]
    D --> E["insmod kernelsu.ko<br/>KernelSU-Next LKM"]
    E --> F["Crown manager<br/>com.rifsxd.ksunext"]
    F --> G["ksud post-fs-data / services<br/>boot-completed + sulogd resident"]
```

1. **GhostLock exploit** — escalates to `uid=0` in a shell over ADB. The exploit is probabilistic; a miss usually triggers a kernel panic/reboot. Wait for the system to finish booting and run it again.
2. **KASLR leak** — `DIAG_LEAK_ONLY=1` dumps the live kernel `text_base` so the module can be re-based to this boot's slide.
3. **Symbol rebasing** — `kspatch` / `resolve_symbols.py` convert unresolved (`SHN_UNDEF`) and hard-coded (`SHN_ABS`) symbols in `kernelsu.ko` to live runtime addresses before `insmod`.
4. **Load & grant** — the module is inserted, the manager app is crowned through `ksu_debug_manager_appid`, and `sulogd` is started so app `su` requests reach the manager.

## Quick start

Prebuilt payloads are published as release assets (`kernelsu.ko`, `exploit_static`, `app-arm64-v8a-release.apk`, bundled in `xper5-prebuilts.zip`).

### Option A — Windows PC (recommended, verified)

The PowerShell helper chains exploit → dump live kallsyms → re-patch the LKM → `insmod` → crown manager → start `sulogd`, including the module `post-fs-data` / `services` stages.

```powershell
# Run from the docomo/ folder (or repo root); it adapts paths automatically
pwsh ./docomo/restore_root.ps1
```

### Option B — Linux / WSL PC over ADB

```bash
bash root.sh
```

If the temporary root is not active, the loader first runs `root/exploit/deploy_sog05.sh`, leaks the KASLR base, re-resolves symbols, then loads the module.

### Option C — On-device 1-click APK (experimental)

The Shizuku-based app bundles `libgl.so` (exploit), `libkspatch.so` (rebaser), and `kernelsu.ko` into one release APK:

1. Install [Shizuku](https://shizuku.rikka.app/) and the built `app-arm64-v8a-release.apk` from the latest release.
2. Start Shizuku via wireless debugging.
3. Open **SOG05 Root**, grant Shizuku permission, and tap one-click root.

> [!NOTE]
> The on-device one-click route is kept as an alternative. On the SO-53B the PC PowerShell route was the one verified end-to-end; treat the APK path as experimental.

## Manager and `sulogd` notes

- **uapi match:** the manager version must be ≥ the LKM uapi. Mismatch shows "manager version too low" and the manager will not listen to root requests.
- **`sulogd` must be alive.** Without it, an app executing `su` is silently aliased to `sh` — `dmesg` shows `sys_execve su found`, but `su -c id` returns a plain UID with no prompt and no error. After starting it, confirm `ps -A | grep sulog` shows `exe sulogd`.
- Authorized apps land in the kernel allowlist, but that grant is lost on reboot along with the module.

## Project layout

```text
xper5/
├── root.sh                     # PC bash entrypoint -> root/ksu/load_ksu.sh
├── root/
│   ├── exploit/                # GhostLock exploit C sources, Makefile, deploy/post-exploit scripts
│   ├── apk/                    # Shizuku one-click root Android app
│   ├── kspatch/                # On-device ARM64 ELF symbol rebaser
│   └── ksu/                    # KernelSU loader, ko patcher, symbol resolver
├── device/sog05-5.4.210/       # Kernel baseline: kallsyms.gz, kernel_config, Module.symvers, kheaders, dtb
├── docomo/                     # SO-53B field notes, patch_ko2.py, restore_root.ps1, symoff.py
└── .github/workflows/          # Rolling release CI (root-ksu / root-exploit / root-apk -> publish)
```

## Building from source

The rolling CI builds all three payloads and publishes them to the `latest` release:

- `root-ksu` — compiles `kernelsu.ko` against the SM8350 tree + KernelSU-Next, resolves symbols, strips debug info.
- `root-exploit` — builds `exploit_static` with the Android NDK.
- `root-apk` — builds `kspatch`, bundles payloads into the release APK.

To rebuild a component locally you need the Android NDK, aarch64 cross-toolchain, Python 3, and (for the module) Clang 11 / kernel headers from `device/sog05-5.4.210/`. See the workflow file for the exact build commands.

## Known limitations & dead ends

- **No persistent root.** With the bootloader locked and AVB enforcing, the `boot` partition cannot be written, and a `/data` daemon still needs root first — a dead loop. The only options are re-running each boot or unlocking the bootloader (wipes data, destroys TA DRM keys, degrades camera quality, and the docomo IMEI may not be eligible for an unlock code).
- **Do not `rmmod kernelsu`** — it panics the kernel immediately. To stop, reboot the device.
- **Do not edit the manager package-name string inside the `.ko`** — signature validation fails and `insmod` crashes. The correct entry point is `ksu_debug_manager_appid` or `ksud debug set-manager <pkg>`.
- **Do not reuse a patched `.ko` from a previous boot** — KASLR slides each boot; an old patched module was bound to the old slide and will crash on `insmod`. Re-dump kallsyms and re-patch every time.
- The exploit's `su` process has no binder environment: `pm` / `am` are unavailable even with file-system rights.
- The stock kernel has `CONFIG_KEXEC is not set`, so a kexec handover cannot run on a locked bootloader without first flashing a custom kernel.

## Field notes

Full SO-53B measurements, offset verification, and a numbered list of pitfalls are in [`docomo/README.md`](docomo/README.md).

## Credits

- **[Risuntsy/ghostlock_5.4_xperia](https://github.com/Risuntsy/ghostlock_5.4_xperia)** — GhostLock temporary-root exploit for the 5.4 Xperia kernel.
- **[Afaqraza12/xper5](https://github.com/Afaqraza12/xper5)** — upstream one-click root pipeline, `kspatch` / symbol resolver, and Shizuku root app this repo was forked from.
- **[Skyler1n/android_kernel_sony_sm8350](https://github.com/Skyler1n/android_kernel_sony_sm8350)** — Sony SM8350 Android 13 kernel tree base.
- **[KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next)** — kernel-level root framework and superuser manager.

## License

Released under the **Apache License 2.0** — see [LICENSE](LICENSE).
