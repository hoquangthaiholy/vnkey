#!/bin/bash
# Một lượt đo trên cửa sổ WebKit: run.sh <nhãn> <kind> [tham số cho bản thử, ví dụ -paceDelete 5]
# Cần S (thư mục tạm có page.html, VNKeyBench.app, VNKeyTest.app). Tắt VNKey đang dùng trong lúc đo rồi mở lại.
set -u
S=${S:?}; label=$1 kind=$2; shift 2
root=$(cd "$(dirname "$0")/../.." && pwd)
idle() { ioreg -c IOHIDSystem -d 4 -r | awk '/"HIDIdleTime"/{print int($NF/1e9); exit}'; }
for _ in $(seq 40); do [ "$(idle)" -ge "${IDLE:-5}" ] && break; sleep 2; done
[ "$(idle)" -ge "${IDLE:-5}" ] || { echo "máy đang được dùng: chưa đo"; exit 3; }
restore() { pkill -f "$S/VNKeyTest.app" ; pkill -f "$S/VNKeyBench.app"; sleep 0.4; pgrep -f "$root/build/VNKey.app/Contents/MacOS/VNKey" >/dev/null || open -g "$root/build/VNKey.app"; open -b com.anthropic.claudefordesktop; }
trap restore EXIT
pkill -f "$root/build/VNKey.app/Contents/MacOS/VNKey"; sleep 0.5
open -n -g "$S/VNKeyTest.app" --args -learnUsage NO -clipboardEnabled NO -settingsSync NO "$@"; sleep 1.5
rm -f "$S/$label".{keys,page}.json
open -n "$S/VNKeyBench.app" --args "$S/page.html" "$kind" "$S/$label.page.json"; sleep 2
open -n -g "$S/VNKeyTest.app" --args --latency "$S/$label.keys.json" --target local.vnkey.bench --rounds "${ROUNDS:-1}"
for _ in $(seq $((130 * ${ROUNDS:-1}))); do [ -s "$S/$label.keys.json" ] && break; sleep 0.5; done
pkill -TERM -f "$S/VNKeyBench.app"; sleep 0.7
echo "== $label ($kind) $*"
python3 "$root/Audit/latency/analyze.py" "$S/$label.keys.json" "$S/$label.page.json"
