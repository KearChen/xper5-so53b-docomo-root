# Xperia 5 III (SO-53B docomo) 临时 Root + KernelSU 一键恢复
# 说明：本脚本用于手机重启后重新建立 root（内存型，重启必然失效）
# 用法：手机解锁、连上 USB 后，右键本文件 -> 使用 PowerShell 运行

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Pre  = Join-Path $Root "src\xper5\prebuilt"
$Tmp  = Join-Path $Root "src\device_dump"
New-Item -ItemType Directory -Force -Path $Tmp | Out-Null

function Say($m) { Write-Host $m }

Say "=== 检查设备 ==="
$dev = adb devices | Select-String "QV7887TDA6"
if (-not $dev -or $dev.ToString() -notmatch "\bdevice\b") { Say "[-] 没有检测到手机，检查 USB 和 USB 调试授权"; exit 1 }

$boot = (adb shell "getprop sys.boot_completed").Trim()
if ($boot -ne "1") { Say "[-] 系统还没启动完成，等等再试"; exit 1 }

$locked = adb shell "dumpsys window | grep -c mDreamingLockscreen=true"
if ($locked.Trim() -ne "0") { Say "[-] 手机还锁着屏，请先解锁（不解锁第三方应用都不可用）"; exit 1 }

Say "[*] 推送 exploit..."
adb push (Join-Path $Pre "exploit_static") /data/local/tmp/gl | Out-Null
adb shell "chmod 755 /data/local/tmp/gl" | Out-Null

Say "[*] 执行临时提权（成功率不是 100%，失败会重启，重跑本脚本即可）..."
adb shell "pkill -f /data/local/tmp/gl" 2>$null | Out-Null
adb shell "nohup /data/local/tmp/gl > /data/local/tmp/gl.log 2>&1 &"
$ok = $false
for ($i = 0; $i -lt 24; $i++) {
    Start-Sleep -Seconds 10
    $r = adb shell "/data/local/tmp/su -c id" 2>&1
    if ($r -match "uid=0") { Say "[+] 已获得临时 root"; $ok = $true; break }
}
if (-not $ok) { Say "[-] 这次没打穿，重跑本脚本"; exit 1 }

Say "[*] 导出本次启动的内核符号..."
adb shell "/data/local/tmp/su -c 'echo 0 > /proc/sys/kernel/kptr_restrict'" | Out-Null
adb shell "/data/local/tmp/su -c 'cat /proc/kallsyms' > /data/local/tmp/live.kallsyms" | Out-Null
adb pull /data/local/tmp/live.kallsyms (Join-Path $Tmp "live.kallsyms") | Out-Null

$text = (adb shell "/data/local/tmp/su -c 'grep -m1 \" T _text\" /proc/kallsyms'").Trim()
Say "[+] 本次 text: $text"

Say "[*] 按本次 KASLR 重定位 kernelsu.ko..."
$ko = Join-Path $Pre "kernelsu.ko"
$patched = Join-Path $Pre "kernelsu.runtime.ko"
py -3 (Join-Path $Root "src\firmware\patch_ko2.py") $ko (Join-Path $Tmp "live.kallsyms") $patched
adb push $patched /data/local/tmp/kernelsu.ko | Out-Null
adb shell "/data/local/tmp/su -c 'mkdir -p /data/adb/ksu; chmod 755 /data/adb /data/adb/ksu'" | Out-Null

Say "[*] 加载模块..."
adb shell "/data/local/tmp/su -c 'insmod /data/local/tmp/kernelsu.ko'" 2>&1 | Out-Null
Start-Sleep -Seconds 2
$mod = adb shell "cat /proc/modules | grep kernelsu"
if (-not $mod) { Say "[-] 模块没加载上，看 dmesg: adb shell dmesg | grep -i kernelsu"; exit 1 }
Say "[+] kernelsu 已加载"

Say "[*] 指定管理器..."
$uid = (adb shell "pm list packages -U | grep com.resukisu.resukisu") -replace ".*uid:", ""
if ($uid) {
    adb shell "/data/local/tmp/su -c 'echo $uid > /sys/module/kernelsu/parameters/ksu_debug_manager_appid'" | Out-Null
    Say "[+] 管理器 UID = $uid"
}

adb shell "am start -n com.resukisu.resukisu/.ui.MainActivity" 2>&1 | Out-Null
Say ""
Say "=== 完成：打开 ReSukiSU 应该显示『工作中』 ==="
Say "重启后需要重新运行本脚本；完全断电重启会回到原厂状态，不会变砖。"
