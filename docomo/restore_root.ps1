# Xperia 5 III (SO-53B docomo) 临时 Root + KernelSU-Next 一键恢复
# 内存型 root：重启必然失效，每次开机跑一遍即可；不会改分区，断电重启也不会变砖。
#
# 用法：手机解锁屏幕、连 USB、允许 USB 调试后，右键本文件 -> 使用 PowerShell 运行
#
# 流程：exploit 提权 -> 导出本次 KASLR 符号 -> 重定位 LKM -> insmod
#       -> 指定管理器 -> 拉起 sulogd -> 触发模块 post-fs-data / services

$ErrorActionPreference = "Stop"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path

# 自适应路径：本脚本既可能在 docomo/ 下（仓库布局），也可能在项目根目录
function Resolve-Dir($candidates) {
    foreach ($c in $candidates) {
        $p = Join-Path $Here $c
        if (Test-Path $p) { return $p }
    }
    return $null
}
$Pre = Resolve-Dir @("..\prebuilt", "prebuilt", "src\xper5\prebuilt")
if (-not $Pre) { Write-Host "[-] 找不到 prebuilt 目录（需要 exploit_static 与 kernelsu.ko）"; exit 1 }

$Patch = Resolve-Dir @("patch_ko2.py", "..\firmware\patch_ko2.py", "src\firmware\patch_ko2.py")
if (-not $Patch) { Write-Host "[-] 找不到 patch_ko2.py"; exit 1 }
if (-not (Test-Path $Patch)) { Write-Host "[-] patch_ko2.py 路径异常: $Patch"; exit 1 }

$Manager = "com.rifsxd.ksunext"
$Tmp = Join-Path $env:TEMP "xper5"
New-Item -ItemType Directory -Force -Path $Tmp | Out-Null

function Say($m) { Write-Host $m }

# ---------------------------------------------------------------- 1. 环境检查
Say "=== 1/7 检查设备 ==="
adb start-server | Out-Null
$devs = adb devices | Select-String "\sdevice$"
if (-not $devs) { Say "[-] 没有设备。检查 USB 线与 USB 调试授权"; exit 1 }
$sn = ($devs[0].ToString() -split "\s+")[0]
Say "[+] 设备 $sn"

if ((adb shell "getprop sys.boot_completed").Trim() -ne "1") { Say "[-] 系统尚未启动完成，稍后再试"; exit 1 }

$lock = (adb shell "dumpsys window" | Select-String "mDreamingLockscreen=true").Count
if ($lock -gt 0) { Say "[-] 屏幕锁着。请先解锁（CE 未解密时第三方 App 和 root 请求都不可用）"; exit 1 }

# 普通 shell 进不去 /data/adb（700 root），前置只检查 tmp 里的 ksud 备份；
# 真正落盘到 /data/adb/ksud 的动作放在提权之后用 su 执行（见第 2 步后）。
$ksudBak = (adb shell "ls /data/local/tmp/ksud 2>/dev/null").Trim()
if (-not $ksudBak) { Say "[-] 找不到 ksud：/data/adb/ksud 与 /data/local/tmp/ksud 都没有。请先在 KernelSU-Next 管理器完成一次部署，或把 ksud 放到 /data/local/tmp/ksud"; exit 1 }

# ---------------------------------------------------------------- 2. 提权
Say "=== 2/7 推送并执行 exploit ==="
adb push (Join-Path $Pre "exploit_static") /data/local/tmp/gl | Out-Null
adb shell "chmod 755 /data/local/tmp/gl" | Out-Null
adb shell "pkill -f /data/local/tmp/gl" 2>$null | Out-Null
adb shell "nohup /data/local/tmp/gl > /data/local/tmp/gl.log 2>&1 &" | Out-Null

$ok = $false
for ($i = 1; $i -le 24; $i++) {
    Start-Sleep -Seconds 10
    $r = adb shell "/data/local/tmp/su -c id" 2>&1
    if ($r -match "uid=0") { $ok = $true; break }
    if ($i -eq 12) { Say "[*] 已等待 2 分钟，继续（exploit 失败会自行重启）" }
}
if (-not $ok) { Say "[-] 本次未打穿，重跑本脚本"; exit 1 }
Say "[+] 临时 root 就绪"

# ---------------------------------------------------------------- 2.5 就位 ksud
# 持久分区若被清，/data/adb/ksud 可能缺失；从 /data/local/tmp/ksud 备份放回并赋权。
Say "=== 2.5/7 就位 ksud ==="
adb shell "/data/local/tmp/su -c 'mkdir -p /data/adb/ksu; [ -f /data/adb/ksud ] || cp /data/local/tmp/ksud /data/adb/ksud; chmod 755 /data/adb/ksud'" | Out-Null
if (-not (adb shell "/data/local/tmp/su -c 'test -x /data/adb/ksud && echo ok'").Trim()) {
    Say "[-] /data/adb/ksud 未能就位（备份 /data/local/tmp/ksud 是否还在？）"; exit 1
}
Say "[+] ksud 就位"

# ---------------------------------------------------------------- 3. 导出符号
Say "=== 3/7 导出本次内核符号 ==="
adb shell "/data/local/tmp/su -c 'echo 0 > /proc/sys/kernel/kptr_restrict'" | Out-Null
adb shell "/data/local/tmp/su -c 'cat /proc/kallsyms' > /data/local/tmp/live.kallsyms" | Out-Null
adb pull /data/local/tmp/live.kallsyms (Join-Path $Tmp "live.kallsyms") | Out-Null
adb shell "/data/local/tmp/su -c 'rm -f /data/local/tmp/live.kallsyms'" | Out-Null
$text = (adb shell "/data/local/tmp/su -c 'grep -m1 \" T _text\" /proc/kallsyms'").Trim()
Say "[+] $text"

# ---------------------------------------------------------------- 4. 重定位 LKM
Say "=== 4/7 按本次 KASLR 重定位 LKM ==="
$ko = Join-Path $Pre "kernelsu.ko"
$patched = Join-Path $Tmp "kernelsu.runtime.ko"
if (Test-Path $patched) { Remove-Item $patched -Force }

$py = $null
foreach ($c in @("py", "python", "python3")) {
    $cmd = Get-Command $c -ErrorAction SilentlyContinue
    if ($cmd) { $py = $cmd.Source; break }
}
if (-not $py) { Say "[-] 需要 Python 3 来重定位模块（装 python.org 版本或 Microsoft Store 版均可）"; exit 1 }
& $py $Patch $ko (Join-Path $Tmp "live.kallsyms") $patched
if (-not (Test-Path $patched)) { Say "[-] 重定位没有产出文件"; exit 1 }
adb push $patched /data/local/tmp/kernelsu.ko | Out-Null

# ---------------------------------------------------------------- 5. 加载 + 指定管理器
Say "=== 5/7 加载模块并指定管理器 ==="
adb shell "/data/local/tmp/su -c 'mkdir -p /data/adb/ksu; chmod 755 /data/adb /data/adb/ksu'" | Out-Null
adb shell "/data/local/tmp/su -c 'insmod /data/local/tmp/kernelsu.ko'" 2>&1 | Out-Null
Start-Sleep -Seconds 2

if (-not (adb shell "cat /proc/modules | grep kernelsu").Trim()) {
    Say "[-] 模块没加载上，多半是 KASLR 已经变化。排查：adb shell dmesg | grep -i kernelsu"
    exit 1
}
Say "[+] kernelsu 已加载"

$uid = ((adb shell "pm list packages -U | grep $Manager") -replace ".*uid:", "").Trim()
if (-not $uid) { Say "[-] 设备上没有管理器 $Manager（KernelSU-Next 33757 / uapi 6 那版）"; exit 1 }
adb shell "/data/local/tmp/su -c '/data/adb/ksud debug set-manager $Manager'" | Out-Null
Say "[+] 管理器 $Manager uid=$uid"

# ---------------------------------------------------------------- 6. sulogd
Say "=== 6/7 拉起 sulogd ==="
# 残留锁会让新进程直接退出，必须先清
adb shell "/data/local/tmp/su -c 'rm -f /data/adb/ksu/sulogd.lock; setsid /data/adb/ksud debug sulogd </dev/null >/data/local/tmp/sulogd.log 2>&1 &'" | Out-Null
Start-Sleep -Seconds 2
# sulogd 的进程名会被 cloak 成 exe，不能靠 ps 进程名匹配；改为扫描 cmdline 里的 sulogd 标记。
$sulog = (adb shell "/data/local/tmp/su -c 'grep -l sulogd /proc/*/cmdline 2>/dev/null'").Trim()
if ($sulog) {
    Say "[+] sulogd 在跑"
} else {
    Say "[!] sulogd 没起来，看 /data/local/tmp/sulogd.log；没有它 App 的 su 会被静默降级成 sh"
}

# ---------------------------------------------------------------- 7. 模块阶段
Say "=== 7/7 触发模块阶段 ==="
# need_recuser 是 Uperf 一类模块的崩溃保护标记：残留时 post-fs-data 会把模块写 disable。
# 上一次若只跑了 post-fs-data 没跑 services，就会留下它，这里先清干净。
adb shell "/data/local/tmp/su -c 'rm -f /data/adb/modules/*/flag/need_recuser'" | Out-Null
$disabled = (adb shell "/data/local/tmp/su -c 'ls /data/adb/modules/*/disable 2>/dev/null'").Trim()
if ($disabled) { Say "[!] 发现被禁用的模块（上次疑似崩溃循环），保持原样，需要时手动处理：$disabled" }

adb shell "/data/local/tmp/su -c '/data/adb/ksud post-fs-data'" 2>&1 | Out-Null
adb shell "/data/local/tmp/su -c '/data/adb/ksud services'" 2>&1 | Out-Null
Start-Sleep -Seconds 3

$mods = (adb shell "/data/local/tmp/su -c 'ls /data/adb/modules 2>/dev/null'") -split "`n" | Where-Object { $_.Trim() }
if ($mods) {
    Say "[+] 已触发 post-fs-data / services，模块：$(($mods | ForEach-Object { $_.Trim() }) -join ', ')"
    $up = adb shell "ps -A" | Select-String "uperf"
    if ($up) { Say "[+] uperf 进程在跑" }
} else {
    Say "[i] 设备上没有已安装模块，模块阶段空跑"
}

Say ""
Say "=== 完成 ==="
Say "打开 KernelSU-Next 应显示『工作中』。App 首次请求 root 会在『超级用户』页等你允许。"
Say "重启后 root 与模块进程都会消失，重跑本脚本即可。"
