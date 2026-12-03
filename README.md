# Ubuntu 26.04 on OPPO Pad 4 Pro (OPD2409 / erhai)

> **致谢上游作者**
>
> 本项目完全建立在上游移植成果之上：原作者 **[yzddmr6](https://github.com/yzddmr6)** 完成了 erhai（SM8750）平台的内核补丁、设备驱动、主线 Linux 移植与安装工具链：
> [onepluspad-2pro-mainline](https://github.com/yzddmr6/onepluspad-2pro-mainline) · [linux-sm8750](https://github.com/yzddmr6/linux-sm8750) · 小红书 [@yzddmr6](https://xhslink.cn/o/7ioJZ8wAado)
>
> 本仓库只新增 OPD2409 适配、KernelSU 集成与双系统切换模块。**如果这个项目帮到了你，请优先打赏上游作者**；也欢迎关注公众号「熵减矩阵」。
>
> <p align="center">
>   <img src="docs/images/sponsor-wechat.png" width="240" alt="上游作者微信赞赏码">
>   <img src="docs/images/wechat-official-account.png" width="240" alt="公众号：熵减矩阵">
> </p>
>
> <p align="center">左：微信赞赏码　右：公众号「熵减矩阵」</p>

在 **OPPO Pad 4 Pro（OPD2409，代号 erhai，SM8750P，256 GB）** 上安装 Ubuntu Desktop 26.04，与 Android 组成双系统；Android 侧使用 KernelSU 获取 root，通过模块一键切换系统。

本仓库是完整的实机移植记录：原理、分区方案、安装步骤、KernelSU 集成、双系统切换模块、已知坑与救砖流程。所有参数均来自一台真实设备并经过双系统往返验证。

上游项目：[yzddmr6/onepluspad-2pro-mainline](https://github.com/yzddmr6/onepluspad-2pro-mainline)（一加平板 2 Pro / OPD2413）。本仓库包含 OPD2409 适配补丁与从零到可用的完整流程。

> **本仓库包含本机验证过的启动镜像与 KernelSU 物料（见 [artifacts/](artifacts/README.md)），但刻意不包含：工程版 `abl.img`、`persist`/`metadata`、用户数据、设备属性转储。** 工程 ABL 是唯一的救砖凭据，只保留在离线介质中。
>
> `rootfs.squashfs`（4.45 GB）超过 GitHub 单文件 100 MiB 限制，未直接入库；已切分为三卷放在
> [Release `rootfs-v0.12.2`](https://github.com/shenlei99132/oppo-pad-4-pro-mainline/releases/tag/rootfs-v0.12.2)，合并与校验方法见 [artifacts/README.md](artifacts/README.md)。

---

## 目录

1. [设备与最终状态](#设备与最终状态)
2. [原理](#原理)
3. [风险与前提](#风险与前提)
4. [快速开始](#快速开始)
5. [文档索引](#文档索引)
6. [关键坑速查](#关键坑速查)
7. [仓库结构](#仓库结构)
8. [验证记录](#验证记录)
9. [许可](#许可)

---

## 设备与最终状态

| 项目 | 值 |
|---|---|
| 设备 | OPPO Pad 4 Pro，OPD2409 |
| 主板 / SoC | erhai / SM8750P |
| 存储 | 256 GB（235.4 GiB，4096 B 扇区） |
| 原厂系统 | ColorOS 16.0.8 C.33 |
| 固件指纹 | `OPPO/OPD2409/OP615CL1:16/AP3A.240617.008/V.48914b4-246d862-246d863:user/release-keys` |
| Bootloader 项目号 | `oplusboot.prjname=24924` |
| 活动槽 | A |
| 上游版本 | onepluspad-2pro-mainline v0.12.2 |
| Ubuntu | 26.04 LTS，GNOME 50.1（Wayland） |
| 内核 | `6.6.89-Gold_bug`（KMI `android15-6.6`） |
| Android root | KernelSU v3.3.1（LKM 模式，修补 init_boot） |

最终分区（`sgdisk --print`，4096 B 扇区）：

| 分区 | 名称 | 起始扇区 | 结束扇区 | 大小 |
|---|---|---|---|---|
| sda14 | super | — | — | 12.5 GiB（原厂） |
| sda15 | userdata | 3,643,624 | 12,032,231 | 32.00 GiB |
| sda16 | linux_rootfs | 12,034,048 | 27,762,687 | 60 GiB |
| sda17 | linux_data | 27,762,688 | 61,716,474 | 129.52 GiB |

- Ubuntu 根分区按 **PARTLABEL** 查找：内核 cmdline 为 `erhai.root=PARTLABEL=linux_rootfs`，`/etc/fstab` 同样使用 `PARTLABEL=linux_rootfs` / `PARTLABEL=linux_data`，因此重新分区不会破坏启动。
- userdata 的 PARTUUID 为 `01c52912-22c7-583b-b498-d65d39952697`，重分区时保留原 GUID/type/attrs。
- 切换器把目标系统的 `boot / init_boot / vendor_boot` 写入 **slot A**，重启后由 Bootloader 加载。

---

## 原理

上游采用"同一套硬件、切换启动三件套"的双系统方案：

- Android 与 Ubuntu 各有一套 `boot / init_boot / vendor_boot` 镜像，存放在 Ubuntu 根分区的 `/var/lib/erhai/switch/{android,ubuntu}/`。
- 切换器（`erhai-switch`）把目标系统的三件套写入当前活动槽 A，回读校验后重启。
- Android 的 userdata 缩小后保留（本机 32 GiB），Ubuntu 使用两个独立 ext4 分区（rootfs + data）。
- 切换脚本用 `flock` 互斥，写镜像前后做 SHA-256 校验，避免半写入导致无法启动。

---

## 风险与前提

- 解锁 Bootloader、刷写分区、替换启动镜像都可能导致设备变砖。请完整阅读 [docs/01](docs/01-prerequisites.md) 与 [docs/09](docs/09-recovery.md) 后再动手。
- **本移植的关键前提是设备能稳定进入 Bootloader Fastboot。** 部分 OPD2409 原厂 ABL 只开放约 0.5 秒的 Fastboot 窗口；解锁用的工程 ABL 可解决（见 docs/02）。
- 分区操作会清空 Android 用户数据。
- 不同容量、不同固件、不同分区的设备不要直接照搬。本文参数来自一台具体设备。
- EDL（`05c6:9008`）在本机可进入，但没有可用 firehose，**不能**作为救砖手段。

---

## 快速开始

> 完整细节见 `docs/`。以下为最短路径。

```sh
# 0. 电脑（Linux，本文 Debian 13）安装 platform-tools、sgdisk、python3、docker(rootful)+binfmt
# 1. 解锁 Bootloader，刷入工程 ABL，确认 fastboot 稳定（docs/02）
# 2. 全量备份分区表与启动镜像到离线介质（docs/02）
# 3. 源码与镜像都用本仓库自带的，不依赖外部仓库：
#    upstream/tools/   安装器、分区脚本（已打 OPD2409 补丁）
#    artifacts/        本机验证过的镜像与 KernelSU 物料
# 4. 进入 RAM 桌面，准备分区（本例 Android 保留 32 GiB）
fastboot -s "$SERIAL" boot artifacts/installer/setup-boot-auth.img
python3 /run/prepare-dualboot.py --android-gib 32 --erase-android

# 5. 安装 Ubuntu（二选一：install.py 或手动 HTTP+tar 还原，见 docs/04）
# 6. 刷入 KernelSU 修补后的 init_boot（docs/05）
# 7. 部署切换模块并验证往返（docs/06）
```

---

## 文档索引

| 文档 | 内容 |
|---|---|
| [docs/01-prerequisites.md](docs/01-prerequisites.md) | 硬件、软件依赖、源码与镜像准备、术语 |
| [docs/02-bootloader-and-backup.md](docs/02-bootloader-and-backup.md) | 解锁、工程 ABL、Fastboot 稳定性、全量备份、GPT 备份 |
| [docs/03-partitioning.md](docs/03-partitioning.md) | 双系统分区原理、扇区计算、`prepare-dualboot.py`、mkfs 与校验 |
| [docs/04-ubuntu-install.md](docs/04-ubuntu-install.md) | 两条安装路径：`install.py` 自动安装；RAM 桌面手动还原（HTTP + tar） |
| [docs/05-kernelsu.md](docs/05-kernelsu.md) | `ksud boot-patch` 修补 init_boot、刷入、ADB Root、LKM 校验 |
| [docs/06-dual-boot-switch.md](docs/06-dual-boot-switch.md) | 切换模块结构、`erhai-switch` 用法、action.sh、KSU/Magisk 兼容 |
| [docs/07-post-install.md](docs/07-post-install.md) | 首次启动检查、传感器重试、Wi-Fi/SSH、桌面环境备注 |
| [docs/08-troubleshooting.md](docs/08-troubleshooting.md) | 全部踩坑记录：flock、busybox、umount 返回码、scp、RAM 会话超时等 |
| [docs/09-recovery.md](docs/09-recovery.md) | 切回 Android、恢复启动镜像、恢复 GPT、关于原厂 ABL |

---

## 关键坑速查

| 现象 | 原因 | 处理 |
|---|---|---|
| Magisk/KSU 模块"操作"按钮无反应 | 动作脚本的 PATH 以 `/data/adb/ksu/bin` 开头，`svc power reboot` 被 busybox 的 `svc`（runsvctrl）截获 | 用绝对路径 `/system/bin/svc power reboot`，失败退回 `/system/bin/reboot` |
| `flock: EBADF` / 误报 "another switch is running" | Magisk mksh 关闭 >2 的 fd；toybox `flock` 只接受 fd | 脚本检测 `KSH_VERSION`，用 `/data/adb/ksu/bin/busybox ash` 重执行自身 |
| 切换后提示"镜像已装好，但重启失败" | GNOME 会话 inhibitor 拒绝 reboot | 镜像已校验，手动 `sudo systemctl reboot -i` |
| RAM 桌面 SSH 传大文件只有 ~11 MB/s 且超时 | SSH 流式 tar 带宽低 | 平板侧 `busybox wget http://... | tar -x`，实测 ~40 MB/s |
| `scp` 到 RAM 桌面失败 | RAM 镜像无 sftp-server | 用 `ssh ... cat 文件 > 本地` 或 HTTP |
| 脚本 `set -e` 中途退出 | 未挂载分区 `umount` 返回 32 | `umount ... || true` |
| RAM 桌面突然重启 | cmdline `erhai.session=1800`，约 28–30 分钟自动重启 | 单次操作控制在 25 分钟内，或分批执行 |
| 诊断输出污染 tar 流 | stderr/stdout 混用 | 所有诊断输出重定向到 `>&2` |

---

## 仓库结构

```
README.md
docs/                            完整步骤与排错
  01-prerequisites.md
  02-bootloader-and-backup.md
  03-partitioning.md
  04-ubuntu-install.md
  05-kernelsu.md
  06-dual-boot-switch.md
  07-post-install.md
  08-troubleshooting.md
  09-recovery.md
artifacts/                       本机验证过的镜像与工具（见 artifacts/README.md）
  stock/{boot_a,init_boot_a,vendor_boot_a,dtbo_a,vbmeta_a}.img
  ksu/{init_boot-ksu.img,KernelSU.apk,ksud}
  installer/{setup-boot-auth.img,prepare-dualboot.py,SHA256SUMS.upstream}
  module/erhai-switch-v0.12.2.zip
  gpt/erhai-gpt-backup.{bin,json}
  SHA256SUMS
upstream/                        上游完整源码快照 @0d1d32e + OPD2409 补丁（见 UPSTREAM.md）
patches/
  opd2409-support.patch          上游 v0.12.2 的 OPD2409 适配
tools/
  device-setup.sh                在 Android root shell 中部署切换模块
  deploy-switcher.sh             从电脑推送并部署切换模块
  ksu-action.sh                  KernelSU 模块动作脚本（to-ubuntu 并重启）
  erhai-sensors-gate-retry.conf  systemd drop-in：传感器 gate 重试
LICENSE                          GPL-2.0
```

**入库策略**：镜像与 KernelSU 物料随仓库提供（单文件均小于 100 MiB），并附 `artifacts/SHA256SUMS`；工程 ABL、设备唯一校准数据、`rootfs.squashfs` 不入库。刷写前务必核对校验值，且这些镜像仅适用于同型号同固件的设备。

---

## 验证记录

- 工程 ABL 刷入后 Fastboot 连续 30/30 次采样成功，`fastboot boot` 可用。
- 重分区后 GPT `sgdisk --verify` 通过，Android 32 GiB 正常启动。
- Ubuntu 首次启动：GNOME 50.1、触控（`NVTCapacitiveTouchScreen`/`NVTCapacitivePen`）、磁吸键盘、Wi-Fi（ath12k）、音频正常。
- KernelSU 修补 `init_boot` 后 LKM 加载成功，`adb shell su -c id` 返回 uid=0。
- 切换模块经 KSU 动作按钮与命令行双向验证：Android ↔ Ubuntu 往返均正常。
- 传感器 gate 首次启动竞态复现，加入重试后 `samples=118 gravity=118`。
- 桌面美化（可选）：adw-gtk3-dark + Papirus-Dark + Inter/JetBrains Mono + 自定义壁纸；Ubuntu Dock 底部固定预留工作区。

---

## 许可

补丁与文档基于上游 v0.12.2，遵循 **GPL-2.0**。详见 [LICENSE](LICENSE)。

---

## 致谢

- [yzddmr6/onepluspad-2pro-mainline](https://github.com/yzddmr6/onepluspad-2pro-mainline)：设备支持、安装器与切换模块的上游实现。
- 上游作者及所有为 SM8750 主线化做出贡献的开发者。
