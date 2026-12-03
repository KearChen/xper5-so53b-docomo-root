import sys, re

path = r"C:\Users\Administrator\Doubao\chats\2026-12-03\new-chat\src\firmware\docomo-5.4.210.kallsyms"
BASE = 0xFFFFFFC010000000

syms = {}
order = []
with open(path, "r", errors="ignore") as f:
    for line in f:
        parts = line.rstrip("\n").split(" ")
        if len(parts) < 3:
            continue
        addr = int(parts[0], 16)
        typ = parts[1]
        name = " ".join(parts[2:])
        syms[name] = addr
        order.append((addr, typ, name))

names = ["_text", "_head", "init_task", "init_cred", "init_nsproxy",
         "root_task_group", "selinux_state", "selinux_enforcing",
         "selinux_enabled", "kallsyms_relative_base", "kallsyms_offsets",
         "kallsyms_names", "kallsyms_num_syms", "kallsyms_token_table",
         "sysctl_bootid", "random_table", "proc_do_uts_string",
         "do_mount", "task_work_add", "rt_mutex_adjust_pi",
         "cred_jar", "prepare_kernel_cred", "commit_creds"]

for n in names:
    a = syms.get(n)
    if a is None:
        print(f"{n:24s} NOT_FOUND")
    else:
        print(f"{n:24s} {a:016x}  off=0x{a - BASE:x}")

print("\n--- selinux / sysctl 相关符号 ---")
for addr, typ, name in order:
    if re.search(r"selinux|sysctl_bootid|random_table", name):
        print(f"{name:32s} {addr:016x} off=0x{addr - BASE:x}")
