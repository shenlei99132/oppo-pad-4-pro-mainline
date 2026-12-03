#!/system/bin/sh
# 在 Android root shell 中执行：部署切换模块到 /data/adb/modules/erhai_switch。
# 由 deploy-switcher.sh 推送 zip 与 action 脚本后调用。
set -e

MOD=/data/adb/modules/erhai_switch
ZIP=/data/local/tmp/erhai-switch.zip
ACTION=/data/local/tmp/action.sh

unzip -l "$ZIP" >/dev/null 2>&1 || {
    echo "missing or invalid $ZIP" >&2
    exit 1
}

rm -rf "$MOD"
mkdir -p "$MOD"
cd "$MOD"
unzip -o "$ZIP" >/dev/null

chmod 0755 system/bin/erhai-switch system/bin/switch-common.sh 2>/dev/null || true

cp "$ACTION" "$MOD/action.sh"
chown 0:0 "$MOD/action.sh"
chmod 0755 "$MOD/action.sh"

# KernelSU 自带 busybox，无需从 Magisk 借；Magisk 环境下手动建立链接即可。
if [ ! -x /data/adb/ksu/bin/busybox ] && [ -x /data/adb/magisk/busybox ]; then
    mkdir -p /data/adb/ksu/bin
    ln -sf /data/adb/magisk/busybox /data/adb/ksu/bin/busybox
fi

restorecon -R "$MOD" 2>/dev/null || chcon -R u:object_r:magisk_file:s0 "$MOD" 2>/dev/null || true

ls -l "$MOD" "$MOD/system/bin"
echo "OK"
