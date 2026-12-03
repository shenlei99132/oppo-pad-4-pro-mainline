# 06 双系统切换模块

切换模块部署在 Android 的 `/data/adb/modules/erhai_switch/`，由 KernelSU（或 Magisk）加载。它不包含启动镜像，镜像存放在 Ubuntu 根分区的 `/var/lib/erhai/switch/`。

## 目录结构（Android 侧）

```
/data/adb/modules/erhai_switch/
├── module.prop
├── action.sh                     # 模块"操作"按钮
└── system/bin/
    ├── erhai-switch              # 主脚本
    └── switch-common.sh
```

Ubuntu 侧（rootfs 内）：

```
/var/lib/erhai/switch/
├── android/{boot,init_boot,vendor_boot}.img
└── ubuntu/{boot,init_boot,vendor_boot}.img
```

切换器从 Ubuntu 分区读取目标三件套，写入槽 A，回读 SHA-256 校验后重启。

## 命令行

```sh
su -c '/data/adb/modules/erhai_switch/system/bin/erhai-switch status'
su -c '/data/adb/modules/erhai_switch/system/bin/erhai-switch to-ubuntu'
su -c '/data/adb/modules/erhai_switch/system/bin/erhai-switch to-android'
```

Ubuntu 内切换回 Android：

```sh
sudo erhai-switch to-android
```

## action.sh（模块"操作"按钮）

```sh
#!/system/bin/sh
/data/adb/modules/erhai_switch/system/bin/erhai-switch to-ubuntu
```

要点：

- 进度输出必须留在 stdout，KernelSU 的动作终端才能看到；不要把全部输出重定向进日志，否则界面一片空白。
- 同时写一份日志到 `/data/local/tmp/erhai-switch-action.log` 便于排查。

## 两个必须处理的兼容问题

### 1. Magisk mksh 关闭 fd 导致 flock 失败

切换脚本用 `flock -n 9` 互斥。Magisk 的 mksh 执行外部命令时关闭 >2 的 fd，Android 的 toybox `flock` 只接受 fd 参数，于是报 `flock: EBADF`，脚本误判"另一个切换正在进行"。

处理：脚本检测到 `KSH_VERSION` 且 `/data/adb/ksu/bin/busybox` 可执行时，用 busybox ash 重新执行自身，fd 9 即可正常继承：

```sh
#!/system/bin/sh
if [ -n "$KSH_VERSION" ] && [ -x /data/adb/ksu/bin/busybox ]; then
    exec /data/adb/ksu/bin/busybox ash "$0" "$@"
fi
```

在 Magisk 环境下需要先建立 busybox 链接：

```sh
mkdir -p /data/adb/ksu/bin
ln -sf /data/adb/magisk/busybox /data/adb/ksu/bin/busybox
```

### 2. busybox 抢占 `svc` 导致"点了没反应"

KernelSU 执行 action.sh 时 PATH 以 `/data/adb/ksu/bin` 开头，脚本里的 `svc power reboot` 被解析成 busybox 的 `svc`（runsvctrl 工具），直接返回用法错误；结果镜像已刷好，但没有重启，表现为"按钮没反应"。日志里只有 `Images installed, but reboot failed`。

处理：重启统一走绝对路径，并按顺序回退：

```sh
/system/bin/svc power reboot || /system/bin/reboot
```

## 部署

电脑侧：

```sh
./tools/deploy-switcher.sh "$SERIAL" erhai-switch-v0.12.2.zip
```

或手动：

```sh
adb push erhai-switch /data/local/tmp/erhai_switch
su -c 'cp -a /data/local/tmp/erhai_switch /data/adb/modules/ && \
       chmod 0755 /data/adb/modules/erhai_switch/system/bin/erhai-switch && \
       restorecon -R /data/adb/modules/erhai_switch'
adb reboot
```

重启后验证：

```sh
su -c '/data/adb/modules/erhai_switch/system/bin/erhai-switch status'
```

## 刷新 Android 归档（重要）

安装 KernelSU 或更换启动镜像后，`/var/lib/erhai/switch/android/` 里可能还是旧的 Magisk 归档。需要重新 stash，否则切回 Android 时会把旧镜像写回去：

```sh
# Android 侧
su -c '.../erhai-switch stash-android'
```

确认三份镜像哈希与当前槽 A 一致后再做双系统往返测试。

## 切换到 Ubuntu 后重启被 GNOME 拒绝

`erhai-switch to-android` 在 Ubuntu 内执行时，镜像写入与校验成功，但 `reboot` 被 GNOME 会话 inhibitor 拒绝，脚本提示"镜像已装好，请手动重启"。

处理：

```sh
sudo systemctl reboot -i
```

镜像已校验，重启不会影响切换结果。

## 完整往返验证

1. Android：`su -c '.../erhai-switch to-ubuntu'` → 自动重启进入 Ubuntu。
2. Ubuntu 检查 `/proc/cmdline`、`findmnt /`。
3. Ubuntu：`sudo erhai-switch to-android`（或 `systemctl reboot -i`）→ 回到 Android。
4. Android：确认 root 仍是 KernelSU、模块状态正常。

## 下一步

→ [07 安装后配置](07-post-install.md)
