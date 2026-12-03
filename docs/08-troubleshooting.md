# 08 故障排查（实机踩坑汇总）

## 切换与 root

### 模块"操作"按钮点击无反应

- 现象：KernelSU/Magisk 模块页点操作，界面没有输出，系统也不重启。
- 原因：动作脚本的 PATH 以 `/data/adb/ksu/bin` 开头，`svc power reboot` 被 busybox 的 `svc`（runsvctrl）截获。
- 排查：`cat /data/local/tmp/erhai-switch-action.log`，常见 `Images installed, but reboot failed`。
- 修复：使用 `/system/bin/svc power reboot || /system/bin/reboot`。

### `flock: EBADF` / 误报 "another switch is running"

- 原因：Magisk mksh 关闭 >2 fd，toybox `flock` 只接受 fd。
- 修复：检测 `KSH_VERSION` 后用 `/data/adb/ksu/bin/busybox ash` 重执行自身（见 06）。

### 切回 Android 时重启被拒绝

- 现象：镜像写入并校验成功，但 `reboot` 返回失败，脚本提示手动重启。
- 原因：GNOME 会话 inhibitor（`gnome-session-service`，"user session inhibited"）。
- 修复：`sudo systemctl reboot -i`。镜像已写好，重启不会丢。

### KernelSU 管理器显示"未安装"

- 检查刷入的是否是本次修补的 `init_boot-ksu.img`，槽位是否正确（`init_boot_a`）。
- 检查 `--kmi android15-6.6` 是否显式传入（init_boot 不含内核，无法自动识别）。
- 确认没有混入 Magisk 修补版。

### 擦除数据后 adb 不可见

- 现象：`fastboot reboot` 后 USB 枚举正常（`22d9:2764`），但 `adb devices` 为空。
- 原因：擦除 userdata 后 USB 调试默认关闭。
- 处理：在平板上完成开机向导 → 连点版本号 7 次 → 开发者选项 → 打开 USB 调试 → 允许 RSA。

## 分区与存储

### `umount` 返回 32 导致脚本退出

- 未挂载时 `umount` 返回 32，配合 `set -e` 会误杀脚本。
- 处理：`umount /mnt/x 2>/dev/null || true`。

### 重分区后 Android 起不来

- 确认 `sgdisk --verify` 通过、userdata 的 PARTUUID/type/attrs 保留。
- 确认执行过 `--erase-android`，并在 Fastboot 里 `erase userdata`、`erase metadata`。
- 必要时用 `gpt-before.bin` 回滚分区表（数据无法恢复）。

## 传输与 RAM 桌面

### scp 到 RAM 桌面失败

- RAM 镜像没有 sftp-server，`scp` 报协议错误。
- 处理：`ssh ... cat 文件 > 本地`，或走 HTTP。

### SSH 流式 tar 只有 ~11 MB/s

- 4.4 GB 根系统会超过 RAM 会话时限。
- 处理：平板侧 `busybox wget -q -O - http://主机:8089/rootfs.tar | tar -xf -`，实测约 40 MB/s。

### 解包报 "This does not look like a tar archive"

- 诊断输出写到了 stdout，污染 tar 流。
- 处理：所有诊断输出改到 `>&2`。

### RAM 桌面突然重启

- cmdline 中 `erhai.session=1800`，约 28–30 分钟自动重启；重启后重新下载 rootfs 并重新配 NCM IP。
- 处理：把操作拆成 25 分钟内能完成的小步，先备份再执行破坏性操作。

### NCM 网卡名不确定

- MAC 固定为 `02:00:00:77:00:01`，接口名通常为 `enx020000770001`。
- 用 `ip -br link | grep enx` 确认后配置 `192.168.77.10/24`。

## 桌面与扩展

### 新装的 GNOME 扩展不生效

- GNOME 50 在会话启动时加载扩展，`gnome-extensions enable` 对"刚复制进目录"的扩展可能返回 does not exist。
- 处理：把 UUID 写入 `org.gnome.shell enabled-extensions`，然后注销/重新登录。

### 远程截图被拒绝

- `org.gnome.Shell.Screenshot` 对 SSH 会话返回 "Screenshot is not allowed"。
- 处理：通过 xdg-desktop-portal 发起请求并在屏幕上点"允许"，或直接在平板上截图。

### 第三方 Dock 遮挡窗口

- macOS 风格 Dock 扩展使用 `affectsStruts: false`，不会为窗口预留工作区。
- 处理：改用 Ubuntu Dock 并设置 `dock-fixed=true`；代价是没有图标放大动画。

## 其他

### `sinfo`/脚本中的 `$` 被 PowerShell 吞掉

- 在 Windows 上通过 SSH 内联执行复杂命令时，PowerShell 会展开 `$VAR`。
- 处理：本地写脚本 → `scp` 到设备 → `ssh ... bash /tmp/x.sh`，不要在命令行里拼复杂脚本。
