# 07 安装后配置与检查

## 首次启动检查

```sh
cat /proc/cmdline | tr ' ' '\n' | grep erhai
findmnt / /home
ip -4 addr show
uname -r
```

| 项目 | 期望 |
|---|---|
| 内核 | `6.6.89-Gold_bug` |
| 根分区 | `/dev/sda16` → `/`（ext4，PARTLABEL=linux_rootfs） |
| 用户分区 | `/dev/sda17` → `/home`（ext4，PARTLABEL=linux_data） |
| 触控 | `NVTCapacitiveTouchScreen` / `NVTCapacitivePen` |
| 键盘 | 磁吸键盘 + 触控板 |
| Wi-Fi | `wlp1s0`（ath12k） |
| 音频 | 声卡注册正常 |
| 桌面 | GDM + GNOME 50.1（Wayland） |

## 传感器 gate 重试

`erhai-sensors-gate.service` 可能在启动时早于传感器就绪，导致自动旋转首次失效。安装 drop-in：

```sh
sudo install -D -m 0644 tools/erhai-sensors-gate-retry.conf \
  /etc/systemd/system/erhai-sensors-gate.service.d/retry.conf
sudo systemctl daemon-reload
```

内容为每 5 秒重试，最多 12 次（2 分钟）。验证：

```sh
systemctl status erhai-sensors-gate
journalctl -u erhai-sensors-gate -b | tail
# 期望出现 samples=118 gravity=118
```

## 远程访问

- RAM 桌面的 USB NCM（`192.168.77.2`）在安装后的系统里**不保证**自动启用。
- 日常维护建议使用 Wi-Fi + SSH：

```sh
sudo apt install -y openssh-server
ip -4 addr show wlp1s0
```

- 若需要固定地址，用 NetworkManager 配置静态 IP 或 DHCP 保留。

## 桌面环境（可选）

本机为 GNOME 50.1 Wayland。可按个人喜好调整，不影响双系统：

```sh
# 深色 + 青绿强调色
gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
gsettings set org.gnome.desktop.interface accent-color 'teal'
```

注意：

- GNOME 50 对远程截图有权限限制，SSH 会话调用 `org.gnome.Shell.Screenshot` 会被拒绝，需通过屏幕上的授权弹窗。
- 新安装的 GNOME Shell 扩展需要**重新登录**后才会加载。
- 如果安装第三方 Dock（如 macOS 风格），它通常浮在窗口上层（`affectsStruts: false`），不会为窗口预留工作区；需要"窗口不被遮挡"时应使用 Ubuntu Dock 的 `dock-fixed=true`。

## 常用维护

```sh
# 查看切换器状态
sudo erhai-switch status

# 系统更新
sudo apt update && sudo apt full-upgrade

# 查看启动日志
journalctl -b -p err
```

## 下一步

→ [08 故障排查](08-troubleshooting.md)
