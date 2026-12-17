#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 Hsin-Hsien Lee
#
# host-preflight.sh — can this Linux host run the Kahlali Android container?
#
#   host-preflight.sh [--json]
#
# Strictly read-only: loads no module, writes no file, changes no setting. It reads
# /proc, /sys, the kernel config, `modprobe -n` (dry run) and the container runtime's
# `version`/`info`, and runs two harmless probes (memfd_create with a seal; reading
# /proc/pressure). Kernel config alone is not trusted: what the running kernel actually
# offers (/proc/filesystems, /proc/misc, /proc/pressure, cgroup.controllers) decides.
#
# Verdict and exit code:
#   0  READY            every required and recommended item is there
#   1  READY, REDUCED   required items there; some recommended item missing (the
#                       image's default switches cover it, the listed features are lost)
#   2  NOT READY        a required item is missing
#   64 usage error
# Items marked UNVERIFIED are not tested on this kind of host; they do not change
# the verdict but are listed.
#
# --json prints one JSON object instead (for the hub / support): verdict, exit_code, host
# facts (incl. page_size and native_lib_align_required), the image that fits, and every
# check with level/status/detail/fix/loss. status "notice" = reminder, no effect on verdict.
#
# Required:    arch arm64 or x86_64 (x86_64: trial), kernel >= 5.4, binder + binderfs, /proc/config.gz
#              (or the image's fallback, androidboot.cel.kconfig=auto),
#              cgroup v2 with memory controller, memfd (with F_SEAL_FUTURE_WRITE),
#              DMA-BUF system heap, page size the image supports, no known-bad
#              binder (Ubuntu 6.8/6.11 uninitialized lsm context), namespaces, eBPF
#              (+ cgroup programs), policy routing for IPv4 and IPv6, netlink XFRM and
#              NETFILTER (netd exits without them), a container runtime, disk space
# Recommended: PSI, iptables for netd (legacy xtables + xt_quota2 + xt_bpf), ashmem,
#              SELinux, FUSE, RAM, socket destroy, tc eBPF, IPsec, AF_KEY, BPF JIT,
#              seccomp, cgroup controllers, Docker bridge network, overlayfs
# Optional:    /dev/dri render nodes, /dev/kgsl*, FastRPC, UVC cameras, /dev/net/tun,
#              /dev/uinput, /dev/uhid (listed only: not supported in the container), /dev/udmabuf, user namespaces
# Kernel config fragment for people who build their own kernel:
#   kernel/kahlali-container.cfg
# Requirements and what each one costs: docs/running.md.

JSON=0
case "${1:-}" in
    "") ;;
    --json) JSON=1 ;;
    -h|--help) sed -n '2,39p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "usage: $0 [--json]" >&2; exit 64 ;;
esac

export LC_ALL=C
PATH=$PATH:/sbin:/usr/sbin

# ---------------------------------------------------------------- host facts
ARCH=$(uname -m)
KREL=$(uname -r)
KMAJ=$(echo "$KREL" | sed -n 's/^\([0-9]*\)\..*/\1/p')
KMIN=$(echo "$KREL" | sed -n 's/^[0-9]*\.\([0-9]*\).*/\1/p')
KSUB=$(echo "$KREL" | sed -n 's/^[0-9]*\.[0-9]*\.\([0-9]*\).*/\1/p')
: "${KMAJ:=0}" "${KMIN:=0}" "${KSUB:=0}"
KVER=$((KMAJ * 65536 + KMIN * 256 + (KSUB > 255 ? 255 : KSUB)))
kv() { echo $(($1 * 65536 + $2 * 256 + $3)); }

OS_ID=unknown OS_LIKE= OS_NAME=unknown OS_VER=
if [ -r /etc/os-release ]; then
    OS_ID=$(. /etc/os-release; echo "${ID:-unknown}")
    OS_VER=$(. /etc/os-release; echo "${VERSION_ID:-}")
    OS_LIKE=$(. /etc/os-release; echo "${ID_LIKE:-}")
    OS_NAME=$(. /etc/os-release; echo "${PRETTY_NAME:-$ID}")
fi
MODEL=
[ -r /proc/device-tree/model ] && MODEL=$(tr -d '\0' < /proc/device-tree/model)
# distro family picks the fix text
case "$OS_ID $OS_LIKE" in
    *ubuntu*) FAM=ubuntu ;;
    *debian*) FAM=debian ;;
    *fedora*|*rhel*|*centos*) FAM=fedora ;;
    *) FAM=generic ;;
esac
# Raspberry Pi: the board's firmware reads the kernel command line from /boot/firmware/cmdline.txt
# (Raspberry Pi OS, and Ubuntu for Raspberry Pi); GRUB is not involved. Decided on evidence, not the
# distro name: the device-tree model says Raspberry Pi AND that file is there. Raspberry Pi OS calls
# itself "debian" in os-release, so without this its users were told to edit GRUB.
case "$MODEL" in
    *rubikpi*|*"RUBIK Pi"*) FAM=generic ;;
    "Raspberry Pi"*)
        if [ -f /boot/firmware/cmdline.txt ]; then
            case "$FAM" in ubuntu) FAM=raspberrypi-ubuntu ;; *) FAM=raspberrypi ;; esac
        fi ;;
esac
# The board, for fix text that names it: "the official RUBIK Pi 3 Ubuntu kernel does not have
# it either" is what we checked on that board; on any other host the same line names a board it is not.
ON_RUBIK=0
case "$MODEL" in *rubikpi*|*"RUBIK Pi"*) ON_RUBIK=1 ;; esac
if [ "$ON_RUBIK" = 1 ]; then
    NOT_IN_DISTRO="no distro fix (the official RUBIK Pi 3 Ubuntu kernel does not have it either)"
else
    NOT_IN_DISTRO="no package adds it to a kernel built from mainline"
fi

PAGESIZE=$(getconf PAGESIZE 2>/dev/null || echo 0)
MEM_MB=$(awk '/^MemTotal:/{print int($2/1024)}' /proc/meminfo 2>/dev/null)
: "${MEM_MB:=0}"
MODPROBE=$(command -v modprobe 2>/dev/null)

# Kernel config: /proc/config.gz (what the running kernel says) > /boot/config-<release>.
KCFG= KCFG_SRC=none
if [ -r /proc/config.gz ]; then
    KCFG=$( (zcat /proc/config.gz || gzip -dc /proc/config.gz) 2>/dev/null) && KCFG_SRC=/proc/config.gz
fi
if [ -z "$KCFG" ]; then
    for f in "/boot/config-$KREL" "/lib/modules/$KREL/config" "/lib/modules/$KREL/build/.config"; do
        [ -r "$f" ] && { KCFG=$(cat "$f"); KCFG_SRC=$f; break; }
    done
fi
# kcfg NAME -> y | m | n | ? (no config available) | the value for strings/ints
kcfg() {
    [ -n "$KCFG" ] || { echo "?"; return; }
    v=$(printf '%s\n' "$KCFG" | sed -n "s/^CONFIG_$1=//p" | head -n 1)
    [ -n "$v" ] && echo "$v" || echo n
}
# mod_avail NAME: built in, loaded, or loadable (modprobe dry run)
mod_avail() {
    [ -d "/sys/module/$1" ] && return 0
    [ -n "$MODPROBE" ] && "$MODPROBE" -n -q "$1" 2>/dev/null && return 0
    grep -q "/$1\.ko" "/lib/modules/$KREL/modules.builtin" 2>/dev/null
}
mod_loaded() { [ -d "/sys/module/$1" ]; }
# mod_file NAME: modules.dep lists NAME.ko (also without a working `modprobe -n`)
mod_file() { grep -q "/$(echo "$1" | sed 's/[-_]/[-_]/g')\.ko" "/lib/modules/$KREL/modules.dep" 2>/dev/null; }
# netlink_proto N: the running kernel has netlink protocol N now (its own socket is in the list).
# Opening a socket instead would auto-load the module, and this script loads nothing.
netlink_proto() { awk -v p="$1" 'NR > 1 && $2 == p {f = 1} END {exit !f}' /proc/net/netlink 2>/dev/null; }
# kfeat SYMBOL MODULE ("-": not a module) -> on | module | nofile | off | unknown
#   module: built as a module, not loaded now (the kernel loads it on first use)
#   nofile: config says =m, but this kernel's module tree does not have the file
kfeat() {
    kf=$(kcfg "$1")
    [ "$kf" = y ] && { echo on; return; }
    if [ "$2" != - ]; then
        mod_loaded "$2" && { echo on; return; }
        grep -q "/$2\.ko" "/lib/modules/$KREL/modules.builtin" 2>/dev/null && { echo on; return; }
        { mod_avail "$2" || mod_file "$2"; } && { echo module; return; }
    fi
    case "$kf" in
        m) if [ "$2" != - ] && [ -r "/lib/modules/$KREL/modules.dep" ]; then echo nofile; else echo module; fi ;;
        n) echo off ;;
        *) echo unknown ;;
    esac
}
# kfeats "SYMBOL:MODULE ..." -> K_OFF K_NOFILE K_MOD K_UNK (space-separated lists)
kfeats() {
    K_OFF= K_NOFILE= K_MOD= K_UNK=
    for kp in $1; do
        case "$(kfeat "${kp%%:*}" "${kp#*:}")" in
            off) K_OFF="${K_OFF:+$K_OFF }CONFIG_${kp%%:*}" ;;
            nofile) K_NOFILE="${K_NOFILE:+$K_NOFILE }${kp#*:}" ;;
            module) K_MOD="${K_MOD:+$K_MOD }${kp#*:}" ;;
            unknown) K_UNK="${K_UNK:+$K_UNK }CONFIG_${kp%%:*}" ;;
        esac
    done
}
# kfix CONFIG_LINES: the next step for a kernel without these options
kfix() {
    fix "" \
        "boot the kernel Ubuntu ships for this machine (the 6.8 kernels of Ubuntu 24.04 have this), or with your own kernel:
" "" ""
    printf 'add to your kernel config (all options Kahlali wants: kernel/kahlali-container.cfg), then make olddefconfig, rebuild, install, reboot:\n%s' "$1"
}
# kfix_files: the next step when the module files are not installed (K_NOFILE)
kfix_files() {
    fix "" \
        "sudo apt install linux-modules-extra-\$(uname -r)
" "" "install the module package of the running kernel ($KREL); "
    printf 'missing module files: %s (or build them in: CONFIG_...=y)' "$K_NOFILE"
}
# kunk_fix: how to find out when the kernel config cannot be read
kunk_fix() { printf 'check in the config this kernel was built with: %s must be =y or =m' "$1"; }

# ---------------------------------------------------------------- recording
FAIL=0 LOSS=0 UNVER=0 NOTICE=0
JCHECKS= LOSSES= SECTION=
jesc() {
    printf '%s' "$1" | tr '\t' ' ' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' |
        awk 'BEGIN{ORS=""} NR>1{print "\\n"} {print}'
}
section() { SECTION=$1; [ $JSON = 1 ] || printf '\n%s\n' "$2"; }
# rec ID STATUS DETAIL [FIX] [LOSS]
#   STATUS: ok | missing | unverified | present | absent | info | notice
#   (notice: a reminder that never changes the verdict, e.g. 16K pages)
rec() {
    id=$1 st=$2 det=$3 fix=${4:-} loss=${5:-}
    case "$st" in
        missing)
            case "$SECTION" in
                required|runtime) FAIL=1 ;;
                recommended) LOSS=1; [ -n "$loss" ] && LOSSES="${LOSSES:+$LOSSES; }$loss" ;;
            esac ;;
        unverified) UNVER=1 ;;
        notice) NOTICE=1 ;;
    esac
    if [ $JSON = 0 ]; then
        case "$st:$SECTION" in
            ok:*) tag="ok" ;;
            missing:recommended) tag="LOSS" ;;
            missing:*) tag="MISSING" ;;
            unverified:*) tag="UNVERIFIED" ;;
            notice:*) tag="NOTICE" ;;
            present:*) tag="yes" ;;
            absent:*) tag="no" ;;
            *) tag="info" ;;
        esac
        printf '  %-10s %s\n' "$tag" "$det"
        [ -n "$loss" ] && [ "$st" = missing ] && printf '  %-10s loses: %s\n' "" "$loss"
        [ -n "$fix" ] && printf '%s\n' "$fix" | sed 's/^/             fix: /;2,$s/^             fix: /                  /'
    fi
    JCHECKS="${JCHECKS:+$JCHECKS,}{\"id\":\"$id\",\"level\":\"$SECTION\",\"status\":\"$st\",\"detail\":\"$(jesc "$det")\",\"fix\":\"$(jesc "$fix")\",\"loss\":\"$(jesc "$loss")\"}"
}
# per-distro fix text: pick FAM's line, else the generic one
fix() {  # fix <raspberrypi> <ubuntu> <debian> <generic>   ("-" = use generic; Ubuntu on a Raspberry Pi takes the ubuntu line)
    case "$FAM" in
        raspberrypi) t=$1 ;; ubuntu|raspberrypi-ubuntu) t=$2 ;; debian) t=$3 ;; *) t=- ;;
    esac
    [ "$t" = - ] && t=$4
    printf '%s' "$t"
}
# kcheck ID WHAT "SYMBOL:MODULE ..." CONFIG_LINES CONSEQUENCE LOSS — one kernel-option check
kcheck() {
    kfeats "$3"
    if [ -n "$K_OFF$K_NOFILE" ]; then
        if [ -n "$K_OFF" ]; then kt=$(kfix "$4"); kd="not in this kernel: $K_OFF${K_NOFILE:+; no module file: $K_NOFILE}"
        else kt=$(kfix_files); kd="built as a module, but the file is not installed: $K_NOFILE"; fi
        rec "$1" missing "$2 $kd${5:+: $5}" "$kt" "${6:-}"
    elif [ -n "$K_UNK" ]; then
        rec "$1" unverified "$2 cannot tell (no kernel config to read)${5:+; without it: $5}" "$(kunk_fix "$K_UNK")"
    else
        rec "$1" ok "$2 available${K_MOD:+ (module, loaded on first use: $K_MOD)}"
    fi
}
cmdline_fix() {  # how to add a kernel command-line parameter on this host
    case "$FAM" in
        raspberrypi|raspberrypi-ubuntu)
            printf '%s' "add '$1' to the end of the single line in /boot/firmware/cmdline.txt (sudo; keep it one line), reboot"
            return ;;
    esac
    fix - \
        "add '$1' to GRUB_CMDLINE_LINUX_DEFAULT in /etc/default/grub, sudo update-grub, reboot" \
        "add '$1' to GRUB_CMDLINE_LINUX_DEFAULT in /etc/default/grub, sudo update-grub, reboot" \
        "add '$1' to the kernel command line (bootloader config), reboot"
}

[ $JSON = 1 ] || {
    echo "Kahlali container host preflight"
    echo "  host:   ${MODEL:+$MODEL, }$OS_NAME, Linux $KREL $ARCH, ${MEM_MB} MB RAM, page $PAGESIZE"
    echo "  kernel config read from: $KCFG_SRC (checked against what the running kernel shows)"
    [ "$(id -u)" = 0 ] || echo "  (not root: run with sudo for the full picture — docker info, some /sys files)"
}

# ---------------------------------------------------------------- required
section required "Required (NOT READY without these)"

# arch + page size -> image
IMAGE=none
case "$ARCH" in
    aarch64|arm64)
        case "$PAGESIZE" in
            4096|16384) IMAGE="kahlali arm64 (one image for 4K and 16K pages: ELF files are 16K-aligned)"
                        rec arch ok "arch $ARCH, page size $PAGESIZE -> image: $IMAGE" ;;
            *) rec arch missing "arch $ARCH but page size $PAGESIZE: the arm64 image supports 4K and 16K pages only" \
                   "$(fix "use the 4K or 16K kernel: kernel=kernel8.img (4K) or kernel_2712.img (16K) in /boot/firmware/config.txt" - - "boot a 4K- or 16K-page kernel")" ;;
        esac ;;
    x86_64|amd64)
        IMAGE="kahlali x86_64 (trial / development only: no ARM translation, apps with arm64-only native code do not run)"
        if [ "$PAGESIZE" = 4096 ]; then
            rec arch ok "arch $ARCH, page size 4096 -> image: $IMAGE"
        else
            rec arch missing "arch $ARCH, page size $PAGESIZE (x86_64 Android expects 4K)"
        fi ;;
    *)  rec arch missing "arch $ARCH: images exist for arm64 and x86_64 only; 32-bit kernels are refused by Android 16 (netbpfload)" ;;
esac

# page size -> what apps must ship. A reminder, never a failure:
# on a 16 KB-page kernel bionic refuses 4 KB-aligned .so ("program alignment (4096) cannot be
# smaller than system page size (16384)"), and Android 16's page size compat mode does not
# cover preinstalled apps (only installed, non-system ones, and only with the 16kb app-compat flag).
LIBALIGN=4096
case "$PAGESIZE" in
    16384) LIBALIGN=16384
           rec page_size notice "page size 16384 (16K): apps should ship 16 KB-aligned native libraries (arm64 .so with PT_LOAD p_align >= 16384); for an installed app that is not, Android shows a warning and tries a page size compatibility mode, which may not work (preinstalled apps get no such mode)" \
               "check an APK or image: tools/check_16k_align.py <apk|dir|system.img>; Android Gradle Plugin 8.5.1+ / NDK r28+ align by default" ;;
    4096)  rec page_size ok "page size 4096: 4 KB- and 16 KB-aligned app libraries both load" ;;
esac

# kernel version. Floor 5.4 from source: A16 netbpfload "Android 25Q2 requires kernel 5.4"
# (fails boot below); binderfs needs 5.0, F_SEAL_FUTURE_WRITE (memfd) 5.1.
# Tested: 6.6 (RUBIK Pi 3). netbpfload only *logs* for non-LTS kernels.
case "$KMAJ.$KMIN" in
    4.4|4.9|4.14|4.19|5.4|5.10|5.15|6.1|6.6|6.12) LTS=1 ;; *) LTS=0 ;;
esac
if [ "$KVER" -lt "$(kv 5 4 0)" ]; then
    rec kernel missing "kernel $KREL is below 5.4 (Android 16's netbpfload refuses to start: 'Android 25Q2 requires kernel 5.4')" \
        "$(fix "sudo apt update && sudo apt full-upgrade (current Raspberry Pi OS kernels are 6.x)" "use a newer Ubuntu kernel (sudo apt install linux-generic-hwe-\$(. /etc/os-release; echo \$VERSION_ID))" "use a newer Debian kernel (backports)" "use kernel 5.4 or newer")"
else
    tl=$([ $LTS = 1 ] && echo "LTS" || echo "not an Android LTS branch: netbpfload logs 'only supports LTS kernels', boots anyway")
    case "$KMAJ.$KMIN" in
        6.6|6.8|6.18) rec kernel ok "kernel $KREL ($tl; tested branch)" ;;
        *) rec kernel unverified "kernel $KREL ($tl): >= 5.4 is the floor from source; tested on RUBIK Pi 3" ;;
    esac
fi

# binder + binderfs (the container mounts its own binderfs and creates its devices)
if grep -qw binder /proc/filesystems 2>/dev/null; then
    how=$(grep -q '^binder_linux ' /proc/modules 2>/dev/null && echo "binder_linux module" || echo "built in")
    rec binder ok "binder + binderfs ($how)"
elif mod_avail binder_linux; then
    # the image loads the host's own module when given the module tree (androidboot.cel.binder_module=auto):
    # nothing to do on the host but that mount
    rec binder ok "binder: the binder_linux module is there but not loaded; the image loads it at start when run with -v /lib/modules:/cel/host-modules:ro (androidboot.cel.binder_module=auto)" \
        "or load it on the host yourself: sudo modprobe binder_linux
persist: echo binder_linux | sudo tee /etc/modules-load.d/kahlali-binder.conf"
else
    b=$(kcfg ANDROID_BINDER_IPC) bf=$(kcfg ANDROID_BINDERFS)
    if [ "$b" = "?" ]; then why="no binderfs in /proc/filesystems, no binder_linux module (kernel config not readable to say more)"
    elif [ "$b" = y ] && [ "$bf" != y ]; then why="binder is built in but binderfs is not (CONFIG_ANDROID_BINDERFS=$bf)"
    else why="kernel has no binder (CONFIG_ANDROID_BINDER_IPC=$b, CONFIG_ANDROID_BINDERFS=$bf)"; fi
    rec binder missing "binder: $why" \
        "$(fix "update to the current Raspberry Pi OS kernel (6.12 and newer have CONFIG_ANDROID_BINDER_IPC=y and BINDERFS=y): sudo apt update && sudo apt full-upgrade, reboot" \
               "sudo apt install linux-modules-extra-\$(uname -r) && sudo modprobe binder_linux
persist: echo binder_linux | sudo tee /etc/modules-load.d/kahlali-binder.conf" \
               "Debian kernels: check 'modprobe -n -v binder_linux'; if absent, build a kernel with kernel/kahlali-container.cfg" \
               "build the kernel with CONFIG_ANDROID_BINDER_IPC=y (or m) and CONFIG_ANDROID_BINDERFS=y (kernel/kahlali-container.cfg)")"
fi

# Ubuntu 6.8 / 6.11 binder: Ubuntu's LSM-stacking patch leaves `struct lsmcontext lsmctx`
# in binder_transaction() uninitialized (upstream and Ubuntu 6.14 have `= { }`: "Binder:
# Initialize lsm_context structure", LSM list 2024-12). With stack garbage there, replies go
# out as BR_TRANSACTION_SEC_CTX with target 0 and the caller segfaults in BBinder::transact.
# CONFIG_INIT_STACK_ALL_ZERO=y (Ubuntu generic) zeroes the variable and hides it;
# INIT_STACK_NONE flavours (linux-raspi) hit it. The image cannot work around it.
# ubuntu_binder_verdict KREL PROC_VERSION ALL_ZERO -> "na" | "ok" | "missing" | "unverified"
#   ALL_ZERO: CONFIG_INIT_STACK_ALL_ZERO value from kcfg (y | n | ? = no config)
# preflight-test:begin ubuntu_binder_verdict
ubuntu_binder_verdict() {
    ub=0
    case "$1" in
        6.8.0-*|6.11.0-*) ub=1 ;;
        6.8|6.8.*|6.11|6.11.*) case "$2" in *[Uu]buntu*) ub=1 ;; esac ;;
    esac
    [ $ub = 1 ] || { echo na; return; }
    case "$3" in
        y) echo ok ;;
        "?") echo unverified ;;
        *) echo missing ;;
    esac
}
# preflight-test:end ubuntu_binder_verdict
# ubuntu_binder_fix KREL VERSION_ID -> the steps to get off the affected kernel, by kernel flavour.
#   generic (incl. HWE, same -generic suffix) on 24.04: the 24.04 HWE kernel. Checked 2026-11-19:
#     noble-updates linux-generic-hwe-24.04 = 7.0.0-43.43~24.04.1 (launchpad.net/ubuntu/noble/+package/
#     linux-generic-hwe-24.04; `apt-cache policy` on .3/.5 agrees), and Ubuntu's kernel annotations
#     (resolute debian.master/config/annotations, the 7.0 series) set CONFIG_INIT_STACK_ALL_ZERO=y on every arch.
#   generic on another release: no package name (not checked), just "6.14 or newer".
#   linux-raspi: Raspberry Pi OS (its kernels have ALL_ZERO=y and the memory cgroup/PSI need the cmdline).
# preflight-test:begin ubuntu_binder_fix
ubuntu_binder_fix() {
    case "$1" in
        *-raspi) printf '%s\n' "Raspberry Pi: install Raspberry Pi OS (64-bit) instead of Ubuntu" \
            "then add  cgroup_enable=memory psi=1  to the end of the single line in /boot/firmware/cmdline.txt and reboot" \
            "then run this check again" ;;
        *-generic|*-generic-64k)
            if [ "$2" = 24.04 ]; then
                printf '%s\n' "sudo apt update && sudo apt install linux-generic-hwe-24.04 && sudo reboot" \
                    "(the Ubuntu 24.04 HWE kernel is newer than 6.14 and built with CONFIG_INIT_STACK_ALL_ZERO=y)" \
                    "after the reboot: uname -r must not start with 6.8 or 6.11; then run this check again"
            else
                printf '%s\n' "upgrade to a kernel 6.14 or newer, then reboot and run this check again"
            fi ;;
        *) printf '%s\n' "use a kernel 6.14 or newer, or one built with CONFIG_INIT_STACK_ALL_ZERO=y; then reboot and run this check again" ;;
    esac
}
# preflight-test:end ubuntu_binder_fix
PROCVER=$(cat /proc/version 2>/dev/null)
case "$(ubuntu_binder_verdict "$KREL" "$PROCVER" "$(kcfg INIT_STACK_ALL_ZERO)")" in
    na) rec ubuntu_binder ok "binder lsm-context bug: not an Ubuntu 6.8/6.11 kernel" ;;
    ok) rec ubuntu_binder ok "Ubuntu 6.8/6.11 binder bug (uninitialized lsm context): present in this kernel's source but masked by CONFIG_INIT_STACK_ALL_ZERO=y" ;;
    unverified) rec ubuntu_binder unverified "Ubuntu 6.8/6.11 kernel, but no kernel config to read (checked /proc/config.gz, /boot/config-$KREL): cannot tell whether its binder bug (uninitialized lsm context) is masked; it is when CONFIG_INIT_STACK_ALL_ZERO=y" \
        "check: grep INIT_STACK /boot/config-\$(uname -r); while the container runs, WARNINGs at drivers/android/binder.c in dmesg mean the bug is hit" ;;
    *) rec ubuntu_binder missing "Ubuntu 6.8/6.11 binder bug (uninitialized lsm context): on this kernel Android processes crash at random (CONFIG_INIT_STACK_ALL_ZERO=$(kcfg INIT_STACK_ALL_ZERO))" \
        "$(ubuntu_binder_fix "$KREL" "$OS_VER")" ;;
esac

# /proc/config.gz: system_server aborts without it (Debug.isVmapStack: CHECK "Kernel configs
# could not be fetched"); Android reads only this path. Images with the fallback (C-19:
# androidboot.cel.kconfig=auto, in the default CMD) boot without it: cel_container_init
# puts the host's config (mounted at /cel/host-kconfig) or a minimal one where
# libcel_kconfig sends zygote's opens of /proc/config.gz.
if [ -r /proc/config.gz ]; then
    rec config_gz ok "/proc/config.gz"
else
    if [ -r "/boot/config-$KREL" ]; then
        how="for exact values give it the host's config: docker run ... --mount type=bind,src=/boot/config-$KREL,dst=/cel/host-kconfig,readonly ...; without it a minimal one is generated"
    else
        how="no /boot/config-$KREL to mount: the container generates a minimal config"
    fi
    mod_avail configs && how="$how
or give the host one: sudo modprobe configs (persist: echo configs | sudo tee /etc/modules-load.d/cel-configs.conf)"
    rec config_gz ok "no /proc/config.gz (kernel without CONFIG_IKCONFIG_PROC): covered by the image's fallback androidboot.cel.kconfig=auto" \
        "$how"
fi

# cgroup v2 + memory controller
if [ -f /sys/fs/cgroup/cgroup.controllers ]; then
    if grep -qw memory /sys/fs/cgroup/cgroup.controllers; then
        rec cgroup ok "cgroup v2 with memory controller"
    else
        cg_note=
        case "$FAM" in raspberrypi*) cg_note=" (the Raspberry Pi firmware itself adds cgroup_disable=memory before it)" ;; esac
        rec cgroup missing "cgroup v2 memory controller is off$(grep -qw 'cgroup_disable=memory' /proc/cmdline && echo ' (cmdline has cgroup_disable=memory)')" \
            "$(cmdline_fix cgroup_enable=memory)$cg_note"
    fi
else
    rec cgroup missing "cgroup v2 (unified hierarchy): host is on cgroup v1/hybrid" "$(cmdline_fix systemd.unified_cgroup_hierarchy=1)"
fi

# memfd with F_SEAL_FUTURE_WRITE: what libcutils' memfd path (ashmem_memfd) needs
if command -v python3 >/dev/null 2>&1; then
    if python3 -c 'import os,fcntl
fd=os.memfd_create("kahlali-preflight",os.MFD_ALLOW_SEALING)
fcntl.fcntl(fd,1033,0x10)' 2>/dev/null; then   # F_ADD_SEALS, F_SEAL_FUTURE_WRITE
        rec memfd ok "memfd with F_SEAL_FUTURE_WRITE (probed)"
    else
        rec memfd missing "memfd_create / F_SEAL_FUTURE_WRITE failed (probed; needs kernel 5.1+, CONFIG_MEMFD_CREATE)" \
            "build the kernel with CONFIG_MEMFD_CREATE=y (needs CONFIG_TMPFS/SHMEM), kernel 5.1 or newer"
    fi
else
    mc=$(kcfg MEMFD_CREATE)
    if [ "$KVER" -ge "$(kv 5 1 0)" ] && [ "$mc" != n ]; then
        rec memfd ok "memfd (kernel >= 5.1, CONFIG_MEMFD_CREATE=$mc; not probed: no python3)"
    else
        rec memfd missing "memfd (kernel $KREL, CONFIG_MEMFD_CREATE=$mc)" "kernel 5.1+ with CONFIG_MEMFD_CREATE=y"
    fi
fi

# DMA-BUF system heap: the container's gralloc allocates every graphics buffer from it
if [ -c /dev/dma_heap/system ]; then
    rec dma_heap ok "DMA-BUF system heap (/dev/dma_heap/system): graphics buffers"
else
    rec dma_heap missing "no /dev/dma_heap/system (CONFIG_DMABUF_HEAPS_SYSTEM=$(kcfg DMABUF_HEAPS_SYSTEM)): gralloc cannot allocate, nothing draws" \
        "build the kernel with CONFIG_DMABUF_HEAPS=y and CONFIG_DMABUF_HEAPS_SYSTEM=y (mainline 5.6+)"
fi

# The rest of the required section: what Android 16 needs to bring up netd, read from its source.
# A host where the container runs has all of it: netd exits (and takes zygote with it, over and
# over: "onrestart restart zygote" in netd.rc) or netbpfload fails the boot without them.

# namespaces: the container itself, and the mount namespaces of zygote
ns=
for n in uts ipc pid net; do [ -e "/proc/self/ns/$n" ] || ns="${ns:+$ns }$n"; done
if [ -z "$ns" ]; then rec namespaces ok "namespaces (uts, ipc, pid, net)"
else
    rec namespaces missing "kernel has no namespace support for: $ns (docker/LXC cannot start the container)" \
        "$(kfix "CONFIG_NAMESPACES=y
CONFIG_UTS_NS=y
CONFIG_IPC_NS=y
CONFIG_PID_NS=y
CONFIG_NET_NS=y")"
fi

# eBPF: netbpfload stops the boot when one networking program does not load
if [ -e /proc/sys/kernel/unprivileged_bpf_disabled ]; then rec bpf ok "eBPF system call"
else
    kcheck bpf "eBPF system call:" "BPF_SYSCALL:-" "CONFIG_BPF_SYSCALL=y" "netbpfload fails and the container does not boot"
fi
# ... and netd attaches programs to the cgroup root; a failed attach = netd exits
kcheck cgroup_bpf "eBPF programs on cgroups:" "CGROUP_BPF:-" "CONFIG_CGROUPS=y
CONFIG_CGROUP_BPF=y" "netd exits at start and restarts zygote in a loop"

# policy routing: netd keeps one routing table per network, picked by ip rules. RouteController::Init
# adds its rules for IPv4 *and* IPv6; the first one refused = netd exits ("Failed to initialize
# RouteController"). Older Android versions only lost the default route.
# rule_probe 4|6 -> yes | no | unknown: lists the rules (RTM_GETRULE), adds none
rule_probe() {
    command -v ip >/dev/null 2>&1 || { echo unknown; return; }
    rp=$(ip "-$1" rule list 2>&1)
    if printf '%s\n' "$rp" | grep -q '^[0-9][0-9]*:.*from '; then echo yes
    elif printf '%s\n' "$rp" | grep -qi 'not supported'; then echo no
    else echo unknown; fi
}
# rule_check ID WHAT PROBE SYMBOL CONFIG_LINES
rule_check() {
    rc_cfg=$(kcfg "$4")
    rc_no="$2 netd exits at start and restarts zygote in a loop, so there is no network and no finished boot (CONFIG_$4"
    case "$3:$rc_cfg" in
        yes:*) rec "$1" ok "$2 works (probed: ip rule)" ;;
        no:y) rec "$1" unverified "$2 CONFIG_$4=y, but the running kernel answers 'not supported' to 'ip rule list'" ;;
        no:*) rec "$1" missing "$rc_no: the running kernel answers 'not supported')" "$(kfix "$5")" ;;
        unknown:y) rec "$1" ok "$2 CONFIG_$4=y (not probed: no usable ip command)" ;;
        unknown:n) rec "$1" missing "$rc_no=n)" "$(kfix "$5")" ;;
        *) rec "$1" unverified "$2 cannot tell (no usable ip command, no kernel config to read)" "$(kunk_fix "CONFIG_$4")" ;;
    esac
}
rule_check policy_routing "policy routing, IPv4:" "$(rule_probe 4)" IP_MULTIPLE_TABLES "CONFIG_IP_ADVANCED_ROUTER=y
CONFIG_IP_MULTIPLE_TABLES=y"
r6=$(rule_probe 6)
if [ "$r6" != yes ] && { [ "$(cat /sys/module/ipv6/parameters/disable 2>/dev/null)" = 1 ] || grep -qw 'ipv6.disable=1' /proc/cmdline 2>/dev/null; }; then
    rec policy_routing_v6 missing "policy routing, IPv6: IPv6 is switched off at boot (ipv6.disable=1): netd cannot add its IPv6 rules, exits at start and restarts zygote in a loop" \
        "remove ipv6.disable=1 from the kernel command line (GRUB: /etc/default/grub, then sudo update-grub) and from /etc/modprobe.d, reboot
to run without IPv6 addresses use the sysctl instead (it keeps the rules working): net.ipv6.conf.all.disable_ipv6=1"
elif [ "$r6" != yes ] && [ "$(kcfg IPV6_MULTIPLE_TABLES)" = y ] && [ "$(kfeat IPV6 ipv6)" = module ]; then
    rec policy_routing_v6 ok "policy routing, IPv6: CONFIG_IPV6_MULTIPLE_TABLES=y (module, loaded on first use: ipv6)"
else
    rule_check policy_routing_v6 "policy routing, IPv6:" "$r6" IPV6_MULTIPLE_TABLES "CONFIG_IPV6=y
CONFIG_IPV6_MULTIPLE_TABLES=y"
fi

# netd opens these two netlink protocols at start and exits when it cannot (XfrmController::Init:
# exit 3; NFLogListener: exit 1), with or without androidboot.cel.netd_no_iptables=1.
if netlink_proto 6; then rec xfrm ok "netlink XFRM (xfrm_user)"
else
    kcheck xfrm "netlink XFRM:" "XFRM_USER:xfrm_user" "CONFIG_XFRM_USER=y" "netd exits at start and restarts zygote in a loop"
fi
if netlink_proto 12; then rec nfnetlink ok "netlink NETFILTER (nfnetlink)"
else
    kcheck nfnetlink "netlink NETFILTER:" "NETFILTER_NETLINK:nfnetlink" "CONFIG_NETFILTER=y
CONFIG_NETFILTER_NETLINK_LOG=y" "netd exits at start and restarts zygote in a loop"
fi

# ---------------------------------------------------------------- runtime + resources
section runtime "Container runtime and resources"
RT= ROOTDIR=
if command -v docker >/dev/null 2>&1; then
    sv=$(docker version -f '{{.Server.Version}}' 2>/dev/null)
    if [ -n "$sv" ]; then
        cg=$(docker info -f '{{.CgroupVersion}}' 2>/dev/null)
        ROOTDIR=$(docker info -f '{{.DockerRootDir}}' 2>/dev/null)
        rec docker ok "docker $sv (cgroup v${cg:-?}, data in ${ROOTDIR:-?})"
        RT=docker
    else
        rec docker unverified "docker $(docker version -f '{{.Client.Version}}' 2>/dev/null) client, but the daemon did not answer (not root / not in the docker group / daemon down?)"
        RT=docker; ROOTDIR=/var/lib/docker
    fi
fi
if command -v podman >/dev/null 2>&1; then
    rec podman unverified "podman $(podman version -f '{{.Client.Version}}' 2>/dev/null): untested; the image is a plain rootfs ('podman import', rootful, --privileged) — use docker if you can"
    [ -n "$RT" ] || { RT=podman; ROOTDIR=/var/lib/containers; }
fi
if command -v lxc-start >/dev/null 2>&1; then
    rec lxc ok "LXC $(lxc-start --version 2>/dev/null) (found; the image is documented for Docker only)"
    [ -n "$RT" ] || { RT=lxc; ROOTDIR=/var/lib/lxc; }
fi
if [ -z "$RT" ]; then
    rec runtime missing "no container runtime (docker, podman or lxc)" \
        "$(fix "sudo apt install docker.io && sudo usermod -aG docker \$USER" "sudo apt install docker.io && sudo usermod -aG docker \$USER" "sudo apt install docker.io && sudo usermod -aG docker \$USER" "install Docker: https://docs.docker.com/engine/install/")"
    ROOTDIR=/var/lib/docker
fi
d=$ROOTDIR; while [ ! -e "$d" ] && [ "$d" != / ]; do d=$(dirname "$d"); done
avail=$(df -Pm "$d" 2>/dev/null | awk 'NR==2{print $4}')
if [ -n "$avail" ]; then
    if [ "$avail" -ge 4096 ]; then rec disk ok "disk: ${avail} MB free for $ROOTDIR (image 2-3 GB on disk + /data)"
    else rec disk missing "disk: only ${avail} MB free for $ROOTDIR (image 2-3 GB on disk + /data; need 4 GB)" "free space on $(df -P "$d" | awk 'NR==2{print $6}')"; fi
fi

# ---------------------------------------------------------------- recommended
section recommended "Recommended (READY, REDUCED without these)"

# PSI: lmkd needs it
if [ -r /proc/pressure/memory ] && cat /proc/pressure/memory >/dev/null 2>&1; then
    rec psi ok "PSI (/proc/pressure/memory): lmkd runs"
else
    p=$(kcfg PSI)
    if [ "$p" = n ]; then f="build the kernel with CONFIG_PSI=y"
    else
        f=$(cmdline_fix psi=1)
        case "$FAM" in raspberrypi*) f="$f (Raspberry Pi kernels are built with CONFIG_PSI_DEFAULT_DISABLED=y)" ;; esac
    fi
    rec psi missing "PSI off (CONFIG_PSI=$p)" "$f" "Android low-memory killer (lmkd keeps restarting; the kernel OOM killer acts instead)"
fi

# netd's iptables: legacy xtables + xt_quota2 (Android-only) + xt_bpf
ipt=no q2=no xb=no IPT_MISS=
{ [ -e /proc/net/ip_tables_names ] || mod_avail ip_tables; } && { [ -e /proc/net/ip6_tables_names ] || mod_avail ip6_tables; } && ipt=yes
q2cfg=$(kcfg NETFILTER_XT_MATCH_QUOTA2)
if mod_avail xt_quota2; then q2=yes; else case "$q2cfg" in y|m) q2=yes ;; esac; fi
{ mod_avail xt_bpf || [ "$(kcfg NETFILTER_XT_MATCH_BPF)" = y ]; } && xb=yes
if [ $ipt = yes ] && [ $q2 = yes ] && [ $xb = yes ]; then
    # the rest of what netd's rules use (missing any of it = iptables-restore fails = netd exits without the switch)
    kfeats "IP_NF_FILTER:iptable_filter IP6_NF_FILTER:ip6table_filter IP_NF_MANGLE:iptable_mangle IP6_NF_MANGLE:ip6table_mangle
        IP_NF_RAW:iptable_raw IP6_NF_RAW:ip6table_raw IP_NF_NAT:iptable_nat IP_NF_TARGET_MASQUERADE:ipt_MASQUERADE
        IP_NF_TARGET_REJECT:ipt_REJECT IP6_NF_TARGET_REJECT:ip6t_REJECT NETFILTER_XT_TARGET_IDLETIMER:xt_IDLETIMER
        NETFILTER_XT_TARGET_MARK:xt_mark NETFILTER_XT_TARGET_CONNMARK:xt_connmark NETFILTER_XT_TARGET_CT:xt_CT
        NETFILTER_XT_TARGET_NFLOG:xt_NFLOG NETFILTER_XT_TARGET_TCPMSS:xt_TCPMSS NETFILTER_XT_MATCH_COMMENT:xt_comment
        NETFILTER_XT_MATCH_CONNMARK:xt_connmark NETFILTER_XT_MATCH_CONNTRACK:xt_conntrack NETFILTER_XT_MATCH_HASHLIMIT:xt_hashlimit
        NETFILTER_XT_MATCH_LENGTH:xt_length NETFILTER_XT_MATCH_MARK:xt_mark NETFILTER_XT_MATCH_OWNER:xt_owner
        NETFILTER_XT_MATCH_PKTTYPE:xt_pkttype NETFILTER_XT_MATCH_POLICY:xt_policy NETFILTER_XT_MATCH_QUOTA:xt_quota
        NETFILTER_XT_MATCH_SOCKET:xt_socket NETFILTER_XT_MATCH_STATE:xt_state NETFILTER_XT_MATCH_STATISTIC:xt_statistic
        NETFILTER_XT_MATCH_STRING:xt_string NETFILTER_XT_MATCH_U32:xt_u32 NETFILTER_NETLINK_LOG:nfnetlink_log"
    IPT_MISS="$K_OFF${K_OFF:+${K_NOFILE:+ }}$K_NOFILE"
fi
if [ $ipt = yes ] && [ $q2 = yes ] && [ $xb = yes ] && [ -n "$IPT_MISS" ]; then
    rec iptables missing "iptables for netd: legacy ip(6)_tables, xt_quota2 and xt_bpf are there, but not: $IPT_MISS (keep androidboot.cel.netd_no_iptables=1)" \
        "$(kfix "the netfilter block of the RECOMMENDED section")" \
        "tethering NAT, data usage accounting/quotas, data saver"
elif [ $ipt = yes ] && [ $q2 = yes ] && [ $xb = yes ]; then
    rec iptables ok "iptables for netd (legacy ip(6)_tables, xt_quota2, xt_bpf) — full netd possible: drop androidboot.cel.netd_no_iptables=1 (untested on Docker)"
else
    rec iptables missing "iptables for netd: legacy ip(6)_tables=$ipt, xt_quota2=$q2, xt_bpf=$xb (image runs netd without iptables: androidboot.cel.netd_no_iptables=1)" \
        "xt_quota2 is not in mainline Linux (Android Common Kernel only): $NOT_IN_DISTRO; own kernel: port it from ACK and enable the netfilter block in kernel/kahlali-container.cfg.$([ "$KVER" -ge "$(kv 6 17 0)" ] && echo " Kernel 6.17+: ip_tables also needs CONFIG_NETFILTER_XTABLES_LEGACY=y (here: $(kcfg NETFILTER_XTABLES_LEGACY))")" \
        "tethering NAT, data usage accounting/quotas, data saver"
fi

# ashmem: gone from mainline since 5.18; the image uses memfd
if grep -qw ashmem /proc/misc 2>/dev/null; then
    rec ashmem ok "ashmem (/dev/ashmem) — APEX-internal libcutils work too"
else
    rec ashmem missing "no ashmem (removed from mainline Linux in 5.18; image uses memfd: androidboot.cel.ashmem_memfd=1)" \
        "$NOT_IN_DISTRO; own kernel: port ashmem from the Android Common Kernel" \
        "NNAPI shared memory, MPEG2 extractor (APEX libraries with their own static libcutils)"
fi

# SELinux on the host: without it binder carries no security labels
# selinux_state LSM_LIST ENFORCE_NODE(1|0) -> active | present_off | none
#   present_off: selinux is in the LSM list but not enabled (no /sys/fs/selinux: no policy loaded,
#   or selinux=0) — RUBIK QLI 2.1 is like this; "no SELinux (LSMs: capability,selinux)" read as a contradiction.
# preflight-test:begin selinux_state
selinux_state() {
    if echo "$1" | grep -qw selinux; then
        [ "$2" = 1 ] && echo active || echo present_off
    else
        echo none
    fi
}
# preflight-test:end selinux_state
lsm=$(cat /sys/kernel/security/lsm 2>/dev/null)
[ -e /sys/fs/selinux/enforce ] && sel_node=1 || sel_node=0
sel_st=$(selinux_state "$lsm" "$sel_node")
if [ "$sel_st" = active ]; then
    rec selinux ok "SELinux active on the host (LSMs: $lsm)"
    [ "$RT" = docker ] && rec selinux_docker unverified "Docker on an SELinux host is untested; the default CMD still sets binder_nosid=1"
else
    if [ "$sel_st" = present_off ]; then sel_det="SELinux LSM present but not enabled (LSMs: $lsm)"
    else sel_det="no SELinux on the host (LSMs: ${lsm:-unknown})"; fi
    rec selinux missing "$sel_det; image runs binder without labels: androidboot.cel.binder_nosid=1" \
        "nothing to do for Kahlali — switching the host's LSM to SELinux is a host-wide change, not recommended for this" \
        "the Android SELinux sandbox (services and apps are not confined by policy)"
fi

# FUSE: /sdcard (emulated storage) is a FUSE mount by MediaProvider
if [ -e /dev/fuse ] || mod_avail fuse; then
    rec fuse ok "FUSE: /sdcard (shared storage) works"
else
    rec fuse missing "no FUSE" "$(fix "sudo modprobe fuse" "sudo modprobe fuse" "sudo modprobe fuse" "build the kernel with CONFIG_FUSE_FS=y")" \
        "shared storage /sdcard (apps that save files to Downloads/Pictures)"
fi

# Kernel options Android uses but boots without (each consequence read from the Android 16 source).
# SOCK_DESTROY: netd and system_server close the TCP sockets of a network or app that lost access
kcheck inet_diag "socket diagnostics and destroy:" "INET_DIAG:inet_diag INET_TCP_DIAG:tcp_diag INET_DIAG_DESTROY:-" "CONFIG_INET_DIAG=y
CONFIG_INET_TCP_DIAG=y
CONFIG_INET_DIAG_DESTROY=y" "" "closing open TCP connections when a network goes away or an app loses network access (they hang until they time out)"
# clsact + cls_bpf: 464XLAT and tethering offload, DSCP marks. netd and system_server log the failure and go on
kcheck tc_bpf "tc eBPF (clsact, cls_bpf):" "NET_SCH_INGRESS:sch_ingress NET_CLS_BPF:cls_bpf" "CONFIG_NET_SCHED=y
CONFIG_NET_CLS_ACT=y
CONFIG_NET_SCH_INGRESS=y
CONFIG_NET_CLS_BPF=y" "" "eBPF fast path for tethering and 464XLAT (IPv6-only networks), DSCP marking"
# act_bpf (with police, matchall): only the ingress rate limit (developer options, off by default)
kcheck net_act_bpf "tc actions (act_bpf, police, matchall):" "NET_ACT_BPF:act_bpf NET_ACT_POLICE:act_police NET_CLS_MATCHALL:cls_matchall" "CONFIG_NET_CLS_ACT=y
CONFIG_NET_ACT_BPF=y
CONFIG_NET_ACT_POLICE=y
CONFIG_NET_CLS_MATCHALL=y" "" "the network download rate limit in developer options"
# AF_KEY: the Connectivity module opens one per stats read (its close() waits for an RCU grace period)
kcheck af_key "AF_KEY sockets:" "NET_KEY:af_key" "CONFIG_NET_KEY=y" "" "network usage statistics (each read fails)"
# IPsec data path (XFRM interfaces, or VTI on kernels without them)
ipsec="INET_ESP:esp4 INET6_ESP:esp6"
case "$(kfeat XFRM_INTERFACE xfrm_interface):$(kfeat NET_IPVTI ip_vti)" in
    off:on|off:module|nofile:on|nofile:module) ;;
    *) ipsec="$ipsec XFRM_INTERFACE:xfrm_interface" ;;
esac
kcheck ipsec "IPsec (ESP, tunnel interface):" "$ipsec" "CONFIG_INET_ESP=y
CONFIG_INET6_ESP=y
CONFIG_XFRM_INTERFACE=y" "" "the built-in IKEv2/IPsec VPN"
if [ -e /proc/sys/net/core/bpf_jit_enable ]; then rec bpf_jit ok "BPF JIT"
else
    kcheck bpf_jit "BPF JIT:" "BPF_JIT:-" "CONFIG_BPF_JIT=y" "" "speed: eBPF programs on the network path are interpreted (not tested)"
fi
if [ -e /proc/sys/kernel/seccomp/actions_avail ]; then rec seccomp ok "seccomp filters"
else
    kcheck seccomp "seccomp filters:" "SECCOMP_FILTER:-" "CONFIG_SECCOMP=y
CONFIG_SECCOMP_FILTER=y" "" "the system call sandbox of apps and media services (not tested: they may fail to start)"
fi
# cgroup v2 controllers besides memory: the Android cpu/cpuset/blkio groups are cgroup v1 and unused on a v2 host
if [ -r /sys/fs/cgroup/cgroup.controllers ]; then
    cc=
    for n in cpu cpuset io pids; do grep -qw "$n" /sys/fs/cgroup/cgroup.controllers || cc="${cc:+$cc }$n"; done
    if [ -z "$cc" ]; then rec cgroup_controllers ok "cgroup v2 controllers cpu, cpuset, io, pids"
    else
        rec cgroup_controllers missing "cgroup v2 controllers not there: $cc" "$(kfix "CONFIG_CGROUP_SCHED=y
CONFIG_FAIR_GROUP_SCHED=y
CONFIG_CFS_BANDWIDTH=y
CONFIG_CPUSETS=y
CONFIG_BLK_CGROUP=y
CONFIG_CGROUP_PIDS=y")" "limits on the container (docker run --cpus, --cpuset-cpus, --pids-limit, ...)"
    fi
fi
# Docker's default network (the run command uses it: -p). No level above "recommended": macvlan needs none of it.
dn="VETH:veth NF_CONNTRACK:nf_conntrack NF_NAT:nf_nat"
[ -d /sys/class/net/docker0/bridge ] || dn="$dn BRIDGE:bridge"
kcheck docker_net "Docker bridge network (veth, bridge, NAT):" "$dn" "CONFIG_VETH=y
CONFIG_BRIDGE=y
CONFIG_NETFILTER=y
CONFIG_NF_CONNTRACK=y
CONFIG_NF_NAT=y" "" "docker run -p on the default bridge (without veth or bridge it fails at start; without NAT there is no internet in the container)"
sd=
[ "$RT" = docker ] && sd=$(docker info -f '{{.Driver}}' 2>/dev/null)
if [ -n "$sd" ] && [ "$sd" != vfs ]; then rec overlayfs ok "docker storage driver $sd"
elif grep -qw overlay /proc/filesystems 2>/dev/null && [ "$sd" != vfs ]; then rec overlayfs ok "overlayfs"
else
    kcheck overlayfs "overlayfs (image layers)${sd:+, docker storage driver $sd}:" "OVERLAY_FS:overlay" "CONFIG_OVERLAY_FS=y" "" "disk space: without overlayfs Docker copies the whole image for every container (vfs)"
fi

# RAM
if [ "$MEM_MB" -ge 4096 ]; then rec ram ok "RAM ${MEM_MB} MB"
elif [ "$MEM_MB" -ge 2048 ]; then rec ram ok "RAM ${MEM_MB} MB (passes the 2 GB threshold; idle use not measured yet)"
else rec ram missing "RAM ${MEM_MB} MB (< 2 GB)" "use a host with 2 GB or more" "apps killed often under memory pressure"; fi

# ---------------------------------------------------------------- optional
section optional "Optional devices (give them to the container with --device or --privileged)"
r=$(ls /dev/dri/renderD* 2>/dev/null | tr '\n' ' ')
if [ -n "$r" ]; then
    drv=
    for n in /sys/class/drm/renderD*; do [ -e "$n/device/driver" ] && drv="$drv $(basename "$(readlink -f "$n/device/driver")")"; done
    rec dri present "GPU render node: ${r% } (driver:${drv:- ?}) — host-GPU rendering is not implemented yet; image renders in software"
else rec dri absent "no /dev/dri render node (software rendering, as the image does anyway)"; fi
# Screen on HDMI / DisplayPort (C-NEW-1.1-B01): which connectors have one, and whether a desktop is using it (one screen,
# one owner: the container takes it only when no desktop holds it).
scr=
for c in /sys/class/drm/card*-*; do
    [ -r "$c/status" ] || continue
    n=${c##*/}; n=${n#card*-}
    case "$n" in Writeback-*) continue ;; esac
    [ "$(cat "$c/status" 2>/dev/null)" = connected ] && scr="$scr $n"
done
desk=
for p in /proc/[0-9]*/comm; do
    { read -r cm < "$p"; } 2>/dev/null || continue
    case "$cm" in gdm|gdm3|gdm-wayland-ses|gdm-x-session|sddm|lightdm|Xorg|Xwayland|gnome-shell|kwin_wayland|kwin_x11|weston|sway|labwc|wayfire)
        desk=$cm; break ;; esac
done
if [ -n "$scr" ]; then rec screen present "screen connected:$scr (listed only: this edition does not output to a physical screen; see the container with scrcpy)"
else rec screen absent "no screen connected to HDMI / DisplayPort (not needed: this edition does not output to a physical screen)"; fi
k=$(ls /dev/kgsl* 2>/dev/null | tr '\n' ' ')
if [ -n "$k" ]; then rec kgsl present "GPU (kgsl): ${k% } (listed only: this image does not use it and renders in software)"
else rec kgsl absent "no /dev/kgsl* (only boards with this GPU driver have it)"; fi
fr=$(ls /dev/fastrpc-* /dev/adsprpc-smd 2>/dev/null | tr '\n' ' ')
if [ -n "$fr" ]; then rec fastrpc present "DSP (FastRPC): ${fr% } (listed only: AI-chip acceleration is offered only in the native editions; apps in this community edition run AI inference on the CPU)"
else rec fastrpc absent "no FastRPC device (only boards whose chip has a built-in DSP have one)"; fi
uvc=
for v in /sys/class/video4linux/video*; do
    [ -e "$v/device/driver" ] || continue
    [ "$(basename "$(readlink -f "$v/device/driver")")" = uvcvideo ] && uvc="$uvc /dev/$(basename "$v")"
done
if [ -n "$uvc" ]; then rec uvc present "UVC cameras:$uvc (the image shows them to Android as USB cameras; hosts where this is verified: README.md, Hardware in the container)"
else rec uvc absent "no UVC camera (/dev/video* from uvcvideo)"; fi
if [ -c /dev/net/tun ]; then rec tun present "/dev/net/tun: VPN apps inside the container (userspace VPN clients)"
elif mod_avail tun; then rec tun present "tun module available (not loaded): sudo modprobe tun for VPN apps inside the container"
else rec tun absent "no /dev/net/tun (no VPN apps inside the container)"; fi

# /dev/uinput and /dev/uhid stay root 0600 inside the container (not opened up, for host security), so scrcpy --keyboard=uhid
# fails with EACCES: only report whether the host has them and say the container does not support them. scrcpy's default
# keyboard and mouse (through adb) are not affected.
if [ -c /dev/uinput ]; then rec uinput present "/dev/uinput: listed only, not supported in the container"
else rec uinput absent "no /dev/uinput (CONFIG_INPUT_UINPUT=$(kcfg INPUT_UINPUT)): not supported in the container either way"; fi
if [ -c /dev/uhid ]; then rec uhid present "/dev/uhid: listed only, not supported in the container (scrcpy --keyboard=uhid and --mouse=uhid do not work; scrcpy's default keyboard and mouse do)"
else rec uhid absent "no /dev/uhid (CONFIG_UHID=$(kcfg UHID)): not supported in the container either way"; fi
if [ -c /dev/udmabuf ]; then rec udmabuf present "/dev/udmabuf"
else rec udmabuf absent "no /dev/udmabuf (CONFIG_UDMABUF=$(kcfg UDMABUF))"; fi
if [ -e /proc/self/ns/user ]; then rec userns present "user namespaces (not used by the image)"
else rec userns absent "no user namespaces (not used by the image)"; fi

# ---------------------------------------------------------------- verdict
if [ $FAIL = 1 ]; then V=blocked VZ="不能跑" VE="NOT READY: fix the MISSING items" RC=2   # VZ: --json verdict_zh only
elif [ $LOSS = 1 ]; then V=degraded VZ="可以跑但少功能" VE="READY, REDUCED FEATURES" RC=1
else V=ok VZ="可以跑" VE="READY" RC=0; fi

if [ $JSON = 1 ]; then
    printf '{"tool":"kahlali-host-preflight","schema":1,"verdict":"%s","verdict_zh":"%s","exit_code":%d,"unverified_items":%s,' \
        "$V" "$VZ" "$RC" "$([ $UNVER = 1 ] && echo true || echo false)"
    printf '"host":{"arch":"%s","kernel":"%s","os":"%s","family":"%s","model":"%s","page_size":%s,"native_lib_align_required":%s,"mem_mb":%s,"kernel_config_source":"%s","runtime":"%s","root":%s},' \
        "$(jesc "$ARCH")" "$(jesc "$KREL")" "$(jesc "$OS_NAME")" "$FAM" "$(jesc "$MODEL")" "${PAGESIZE:-0}" "$LIBALIGN" "$MEM_MB" "$(jesc "$KCFG_SRC")" "$RT" \
        "$([ "$(id -u)" = 0 ] && echo true || echo false)"
    printf '"image":"%s","losses":"%s","checks":[%s]}\n' "$(jesc "$IMAGE")" "$(jesc "$LOSSES")" "$JCHECKS"
else
    echo
    echo "Verdict: $VE (exit $RC)"
    [ -n "$LOSSES" ] && echo "  features lost: $LOSSES"
    [ $UNVER = 1 ] && echo "  includes UNVERIFIED items: not tested on this kind of host"
    [ $NOTICE = 1 ] && echo "  includes NOTICE items (reminders, verdict unchanged): see above"
fi
exit $RC
