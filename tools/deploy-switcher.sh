#!/bin/bash
# 在电脑上执行：把切换模块和一键脚本部署到已 root 的 Android。
#
# 用法：
#   ./deploy-switcher.sh <SERIAL> <erhai-switch-vX.Y.Z.zip>
#
# 前提：adb 可用、USB 调试已开、KernelSU 已授权 Shell（或已开启 ADB Root）。
set -euo pipefail

serial=${1:?usage: $0 <serial> <erhai-switch.zip>}
zip=${2:?usage: $0 <serial> <erhai-switch.zip>}
here=$(cd "$(dirname "$0")" && pwd)

[ -f "$zip" ] || { echo "no such zip: $zip" >&2; exit 1; }

adb -s "$serial" push "$zip" /data/local/tmp/erhai-switch.zip >/dev/null
adb -s "$serial" push "$here/ksu-action.sh" /data/local/tmp/action.sh >/dev/null
adb -s "$serial" push "$here/device-setup.sh" /data/local/tmp/device-setup.sh >/dev/null

adb -s "$serial" shell 'su -c "sh /data/local/tmp/device-setup.sh"'
