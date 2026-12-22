#!/bin/bash
# Đo trong thư nháp trống của Outlook có tiêu đề "VNKey-Latency" (mở sẵn, con trỏ ở đầu thân thư). Không gửi gì: chỉ
# phát chữ thường, dấu cách và phím xoá. outlook.sh <nhãn> [tham số cho bản thử]
set -u
S=${S:?}; label=$1; shift
root=$(cd "$(dirname "$0")/../.." && pwd)
restore() { pkill -f "$S/VNKeyTest.app"; sleep 0.4; pgrep -f "$root/build/VNKey.app/Contents/MacOS/VNKey" >/dev/null || open -g "$root/build/VNKey.app"; open -b com.anthropic.claudefordesktop; }
trap restore EXIT
pkill -f "$root/build/VNKey.app/Contents/MacOS/VNKey"; sleep 0.5
open -n -g "$S/VNKeyTest.app" --args -learnUsage NO -clipboardEnabled NO -settingsSync NO "$@"; sleep 1.5
rm -f "$S/$label.keys.json"
open -b com.microsoft.Outlook; sleep 1.5
open -n -g "$S/VNKeyTest.app" --args --latency "$S/$label.keys.json" --target com.microsoft.Outlook --sample --rounds "${ROUNDS:-1}"
for _ in $(seq $((130 * ${ROUNDS:-1}))); do [ -s "$S/$label.keys.json" ] && break; sleep 0.5; done
echo "== $label (Outlook) $*"
python3 "$root/Audit/latency/analyze.py" "$S/$label.keys.json"
