# Xperia 5 III SO-53B（NTT docomo / pdx214）实测记录

本目录记录在 **SO-53B（NTT docomo 版，pdx214，SM8350）** 上跑通本仓库临时 root + KernelSU-Next LKM 方案的实测数据、脚本与踩坑。

上游针对的是 **SOG05**（KDDI 版，`5.4.210-qgki-g55a0c74ba38a`）。docomo 版的内核是 `5.4.210-qgki-g90a273aa1b9a`，**编译指纹不同，但数据结构布局一致**——这一点已经用固件符号表验证过，不需要按“另一个机型”重做偏移。

## 实测环境

| 项 | 值 |
|---|---|
| 机型 | SO-53B（NTT docomo，pdx214，SM8350 Snapdragon 888） |
| Android | 13 |
| 固件 | 61.2.C.0.212 |
| 内核 | `5.4.210-qgki-g90a273aa1b9a` |
| Bootloader | `ro.boot.flash.locked=1`，verifiedboot green，`sys.oem_unlock_allowed=1` |
| 构建 | user / release-keys，SELinux Enforcing |

## 关键结论：不需要另一套偏移

从 `boot_X-FLASH-ALL-F969.sin` 里提取内核镜像（`ANDROID!` 头在 `0xE00`，kernel 实际从 `0x1E00` 开始，kernel_size=47692288），用 `kallsyms_finder` 解析出 192945 个符号，静态 `_text=0xffffffc010080000`。核对结果与上游 SOG05 target 完全一致：

| 符号 | 偏移 |
|---|---|
| `init_task` | `0x2bb0ac0` |
| `init_cred` | `0x2bbd1f0` |
| `root_task_group` | `0x2e0f760` |
| `selinux_state` | `0x2dfc000` |
| `sysctl_bootid` | `0x2ea0431` |
| `KIMAGE_TEXT_BASE` | `0xffffffc010000000` |

所以 docomo 版**直接用上游 payload 和偏移**即可，不要按“差 0x80000”之类去改。

## 完整流程（每次开机都要重来）

内存型 root，重启即失效，而且**每个 boot 的 KASLR 都不同**，所以模块必须按当次启动的符号重新重定位。

```bash
# 1) 打临时 root（exploit 有概率失败，失败会 panic 重启，重跑即可）
adb push prebuilt/exploit_static /data/local/tmp/gl && adb shell chmod 755 /data/local/tmp/gl
adb shell "nohup /data/local/tmp/gl > /data/local/tmp/gl.log 2>&1 &"
adb shell "/data/local/tmp/su -c id"     # 等到返回 uid=0

# 2) 关掉 kptr_restrict，导出本次 live 符号
adb shell "/data/local/tmp/su -c 'echo 0 > /proc/sys/kernel/kptr_restrict'"
adb shell "/data/local/tmp/su -c 'cat /proc/kallsyms'" > live.kallsyms

# 3) 按本次 KASLR 重新重定位 kernelsu.ko
python3 docomo/patch_ko2.py prebuilt/kernelsu.ko live.kallsyms kernelsu.runtime.ko
adb push kernelsu.runtime.ko /data/local/tmp/kernelsu.ko

# 4) 加载
adb shell "/data/local/tmp/su -c 'insmod /data/local/tmp/kernelsu.ko'"

# 5) 指定管理器（包名会换算成 UID），然后拉起 sulogd
adb shell "/data/local/tmp/su -c '/data/adb/ksud debug set-manager com.rifsxd.ksunext'"
adb shell "/data/local/tmp/su -c 'rm -f /data/adb/ksu/sulogd.lock; setsid /data/adb/ksud debug sulogd </dev/null >/data/local/tmp/sulogd.log 2>&1 &'"
```

Windows 下可直接用 `docomo/restore_root.ps1`，它把上面 1–5 串起来，并额外补了 set-manager、拉起 sulogd、以及模块的 `post-fs-data` / `services` 阶段。脚本会自适应路径，放在仓库 `docomo/` 下或项目根目录都能直接跑。

## 踩过的坑（按顺序）

### 1. 模块 vermagic 不匹配不能硬改

`kernelsu.ko` 的 vermagic 是 `5.4.210-qgki-g55a0c74ba38a`，本机是 `g90a273aa1b9a`。原地等长替换后直接 `insmod` 会 panic——因为还缺符号重定位。

### 2. 只处理 `SHN_UNDEF` 不够

`resolve_symbols.py` 那套只覆盖未定义符号，但 ko 里还有 34 个编译期硬编码的 `SHN_ABS` 地址（`do_mount`、`selinux_state`、`init_cred` 一类，基址 `0xffffffed12000000`）。这些也必须一起换成运行时地址，否则加载后一用就崩。`patch_ko2.py` 把 `SHN_UNDEF` 和已有 `SHN_ABS` 两类都改写，本次解析 202 个、缺失 0。

### 3. 模块不能 rmmod

`rmmod kernelsu` 会立刻 panic 重启。要停只能整机重启。

### 4. 不要改 ko 里的管理器包名字符串

把 `com.originsu.manager` 改成别的包名，签名校验失败，`insmod` 直接崩。正确入口是 `ksu_debug_manager_appid` 参数或 `ksud debug set-manager`。

### 5. 不能复用上一次 boot 的 ko

KASLR 每次都变，旧的 patched ko 绑的是旧 slide，直接 `insmod` 必崩。**每次重启都必须重新 dump kallsyms 再 patch。**

### 6. 锁屏状态下第三方 App 全部“不存在”

未解锁时 FBE 的 CE 存储没解密，`am start` 对任何第三方 App 都返回 `Error type 3 / does not exist`，`cmd package query-activities` 只能看到 4 个 direct-boot-aware 的系统组件。**解锁屏幕之后一切正常**，这是排查“App 起不来”的第一优先级。

### 7. 管理器 uapi 版本必须 ≥ 内核 uapi

本机内核模块是 `v4.1.0 (34678-6)`，uapi 6。公开 release 里：

- ReSukiSU `v4.2.0-rc3` → `(35171/4)`，uapi 4，**不够**
- KernelSU-Next `v3.4.2` → `(33355-5)`，uapi 5，**还差一个**

两者装上都会报“管理器版本过低 / 无法正常工作”，表现为管理器不监听 root 请求。解决办法是取 KernelSU-Next 的 **CI 构建**（main 分支，2026-12-03 02:38 的 artifact）：

```
KernelSU_Next_v3.4.2-402-g4db69eac_33757-release.apk   # (33757-6)，uapi 6，匹配
```

换上之后警告消失，界面恢复正常。

### 8. `sulogd` 没跑，App 的 root 请求会被静默降级

KernelSU-Next 3.4 之后，App 发起 su 要靠 `sulogd` 转发给管理器。内存型 root 没有开机服务，这个 daemon 不会自动起。缺失时的表现很迷惑：dmesg 能看到 `sys_execve su found`，但 App 执行 `su -c id` 得到的是**普通 uid**——内核走了 “su→sh” 兼容路径，静默把 su 伪装成 sh。

修法：

```bash
rm -f /data/adb/ksu/sulogd.lock      # 残留锁会让新进程直接退出
setsid /data/adb/ksud debug sulogd </dev/null >/data/local/tmp/sulogd.log 2>&1 &
```

确认 `ps -A | grep sulog` 能看到 `exe sulogd`。

### 9. 授权仍要落到 allowlist

`sulogd` 起来之后，App 的请求才会出现在管理器的“超级用户”页。在 KernelSU-Next 里手动允许一次（App UID 会持久到内核 allowlist，但重启后随模块一起丢）。

## 其它已验证不可行的路径

- `su -c "pm enable ..."` 会报 `Can't find service: package`：exploit 拿到的 su 进程没有 binder 环境，只有文件系统权限。
- `com.originsu.manager` 这个上游管理器签名对应的 APK 找不到公开来源。
- 原厂内核 `CONFIG_KEXEC is not set`，所以 kexec 分支在未解锁 BL 的前提下无法启动（kexec 需要先刷自定义内核）。

## 关于持久化

在 `ro.boot.flash.locked=1` 且 AVB enforcing 的前提下，**没有真正的持久化**：boot 分区写不进去，`/data` 里放守护进程也需要先有 root，形成死循环。能做的只有“每次开机跑一遍”，或者解锁 BL（会清数据、销毁 TA 里的 DRM key，相机降质，且 docomo IMEI 未必能在 Sony 解锁页拿到码）。

## 文件

- `patch_ko2.py` — 把 ko 的 `SHN_UNDEF` + 硬编码 `SHN_ABS` 全部改写成当次运行时地址
- `symoff.py` — 从 kallsyms 打印本机关键符号偏移，用于核对
- `restore_root.ps1` — Windows 一键恢复（exploit → dump kallsyms → patch → insmod → set-manager → sulogd）
