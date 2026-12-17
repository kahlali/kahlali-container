#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 Hsin-Hsien Lee
# kahlali-bootstrap-pw.sh — put a one-time admin password for the web console in place (see docs/running.md, "Password reset").
#
# You type the password at the terminal (read -s, not echoed). This tool does not generate, print or log it,
# and never puts it on a command line. The container (CelShell) applies it to admin and deletes the file;
# the next sign-in as admin must set a new password.
#
# Usage:
#   Container host (run it on the host that runs the container; the directory must be bind-mounted at the
#   container's /cel/bootstrap and be writable, see docs/running.md):
#     sudo bash kahlali-bootstrap-pw.sh --dir /var/lib/kahlali/<container>/bootstrap
#   Device over adb (needs an adb key that can run adb root, and a userdebug or eng image):
#     bash kahlali-bootstrap-pw.sh --adb [-s <serial>]
#   Messages are in English, or in Traditional Chinese when LC_ALL / LC_MESSAGES / LANG starts with zh;
#   --lang en|zh chooses explicitly.
#
# File rules (otherwise the container refuses the file; the reason is in GET /api/v1/setup/state, bootstrap.last,
# and in the activity log): owned by root, mode 0600, its directory writable (the bind mount must not be :ro),
# one line, 8 to 128 characters, no leading or trailing blank, not a factory default.
set -euo pipefail

usage() { awk 'NR > 3 && /^#/ { sub(/^# ?/, ""); print; next } NR > 3 { exit }' "$0"; exit 2; }

# Language: --lang wins; else the first of LC_ALL, LC_MESSAGES, LANG that is set (POSIX order).
LANG_UI=""
pick_lang() {
  local l="${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}"
  case "$l" in zh*) LANG_UI=zh ;; *) LANG_UI=en ;; esac
}
# m "<English>" "<中文>": the message in the chosen language
m() { if [ "$LANG_UI" = zh ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }

MODE="" DIR="" SERIAL=()
pick_lang
while [ $# -gt 0 ]; do
  case "$1" in
    --dir) MODE=dir; DIR="${2:?--dir needs a directory}"; shift 2 ;;
    --adb) MODE=adb; shift ;;
    -s) SERIAL=(-s "${2:?-s needs a serial}"); shift 2 ;;
    --lang) case "${2:-}" in en|zh) LANG_UI="$2" ;; *) echo "--lang: en or zh" >&2; exit 2 ;; esac; shift 2 ;;
    -h|--help) usage ;;
    *) echo "$(m "unknown option: $1" "不認得的參數：$1")" >&2; usage ;;
  esac
done
[ -n "$MODE" ] || usage
[ -t 0 ] || { echo "$(m "run it in an interactive terminal (the password is read with read -s)" "要在互動終端機上執行（密碼用 read -s 輸入）")" >&2; exit 2; }

PW="" PW2=""
cleanup() { PW=""; PW2=""; }
trap cleanup EXIT
IFS= read -r -s -p "$(m "New one-time admin password (8-128 characters, not shown): " "新的一次性 admin 密碼（8～128 字元，不回顯）: ")" PW; echo
IFS= read -r -s -p "$(m "Type it again: " "再輸入一次: ")" PW2; echo
[ "$PW" = "$PW2" ] || { echo "$(m "The two entries differ; nothing written." "兩次輸入不一致，未寫入")" >&2; exit 1; }
PW2=""
n=${#PW}
if [ "$n" -lt 8 ] || [ "$n" -gt 128 ]; then echo "$(m "It must be 8 to 128 characters; nothing written." "長度要 8～128 字元，未寫入")" >&2; exit 1; fi
case "$PW" in " "*|*" ") echo "$(m "No blank at the start or end; nothing written." "前後不能有空白，未寫入")" >&2; exit 1 ;; esac
case "$PW" in celadmin123|admin|engineer|hw|user) echo "$(m "A factory default is not allowed; nothing written." "不能用出廠預設值，未寫入")" >&2; exit 1 ;; esac
if printf '%s' "$PW" | LC_ALL=C grep -q '[[:cntrl:]]'; then echo "$(m "No control characters; nothing written." "不能有控制字元，未寫入")" >&2; exit 1; fi

if [ "$MODE" = dir ]; then
  SUDO=(); [ "$(id -u)" = 0 ] || SUDO=(sudo)
  # directory: root 0700 (celshelld in the container runs as root and deletes the file, so the bind mount is writable)
  ${SUDO[@]+"${SUDO[@]}"} install -d -o root -g root -m 0700 "$DIR"
  # printf is a shell builtin: the password never shows up in ps or a command line. Write .tmp, then rename,
  # so celshelld never reads a half-written file.
  printf '%s\n' "$PW" | ${SUDO[@]+"${SUDO[@]}"} sh -c 'umask 077; f="$1/admin_pw"; cat > "$f.tmp" && chown root:root "$f.tmp" && chmod 0600 "$f.tmp" && mv -f "$f.tmp" "$f"' sh "$DIR"
  m "Written to $DIR/admin_pw (root, 0600). The container applies it within about 5 seconds and deletes the file; then sign in as admin and set a new password when asked." \
    "已寫入 $DIR/admin_pw（root 0600）。容器的 CelShell 約 5 秒內會套用並刪檔；之後以 admin 登入、依提示改密碼。"; echo
  m "Check: sudo ls -l $DIR (the file is gone = applied), or after signing in, bootstrap.last in GET /api/v1/setup/state." \
    "確認：sudo ls -l $DIR（檔案消失＝已套用）；或登入後看 GET /api/v1/setup/state 的 bootstrap.last。"; echo
else
  command -v adb >/dev/null || { echo "$(m "adb not found" "找不到 adb")" >&2; exit 2; }
  uid=$(adb ${SERIAL[@]+"${SERIAL[@]}"} shell id -u 2>/dev/null | tr -d '\r')
  [ "$uid" = 0 ] || { echo "$(m "adb shell is not root (run adb root first). A user build has no adb root: for a container, run this tool on its host with --dir instead; for a device, use its site password or the console on its own screen" "adb shell 不是 root（先 adb root）。user build 沒有 adb root：容器請改在它的主機上用 --dir 執行本工具；實機請改用站點密碼或本機螢幕主控台")" >&2; exit 1; }
  out=$(printf '%s\n' "$PW" | adb ${SERIAL[@]+"${SERIAL[@]}"} shell 'umask 077; d=/data/misc/cel/bootstrap; mkdir -p $d && chmod 0700 $d && cat > $d/admin_pw.tmp && chown root:root $d/admin_pw.tmp && chmod 0600 $d/admin_pw.tmp && mv -f $d/admin_pw.tmp $d/admin_pw && restorecon -R $d 2>/dev/null; [ -f $d/admin_pw ] && echo WROTE' | tr -d '\r')
  [ "$out" = WROTE ] || { echo "$(m "writing failed ($out)" "寫入失敗（$out）")" >&2; exit 1; }
  m "Written to /data/misc/cel/bootstrap/admin_pw on the device. It is applied within about 5 seconds and the file deleted; then sign in as admin and set a new password when asked." \
    "已寫入裝置 /data/misc/cel/bootstrap/admin_pw。CelShell 約 5 秒內會套用並刪檔；之後以 admin 登入、依提示改密碼。"; echo
  m "Check: adb shell ls /data/misc/cel/bootstrap (no admin_pw = applied)." \
    "確認：adb shell ls /data/misc/cel/bootstrap（沒有 admin_pw＝已套用）。"; echo
fi
PW=""
