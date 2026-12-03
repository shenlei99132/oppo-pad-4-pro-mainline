#!/bin/sh
# KernelSU 模块「操作」按钮：切换到 Ubuntu 并重启。
#
# 关键点：
# 1. 进度同时输出到动作终端（KSU 界面）与日志，否则界面一片空白。
# 2. 重启必须走绝对路径 /system/bin/svc，避免被 KSU 的 busybox svc（runsvctrl）截获。
# 3. 失败时回退 /system/bin/reboot。
LOG=/data/local/tmp/erhai-switch-action.log
exec > >(tee -a "$LOG") 2>&1

echo "[action] switch to ubuntu"
/data/adb/modules/erhai_switch/system/bin/erhai-switch to-ubuntu
rc=$?
echo "[action] erhai-switch exit=$rc"
if [ "$rc" -eq 0 ]; then
    echo "[action] rebooting"
    /system/bin/svc power reboot || /system/bin/reboot
else
    echo "[action] failed, see $LOG"
fi
exit "$rc"
