# artifacts：镜像与工具

本目录包含本机（OPD2409 256 GB）验证过的启动镜像、KernelSU 物料与安装工具，便于复现。所有文件均为**本机专属**，校验值见 [SHA256SUMS](SHA256SUMS)。

> **工程版 ABL 不在本仓库内。** 它只保留在离线介质中，且不应公开分发。
>
> `persist`、`metadata`、用户数据与设备属性转储同样未上传。

## 文件清单

| 文件 | 大小 | 说明 |
|---|---|---|
| `stock/boot_a.img` | 96 MiB | 原厂 boot（不含 Magisk/KSU），用于恢复 |
| `stock/init_boot_a.img` | 8 MiB | 原厂 init_boot（KSU 修补的输入） |
| `stock/vendor_boot_a.img` | 96 MiB | 原厂 vendor_boot |
| `stock/dtbo_a.img` | 24 MiB | 原厂 DTBO |
| `stock/vbmeta_a.img` | 64 KiB | 原厂 vbmeta（slot A） |
| `ksu/init_boot-ksu.img` | 8 MiB | 用 `ksud boot-patch --kmi android15-6.6` 修补后的 init_boot |
| `ksu/KernelSU.apk` | 13 MiB | KernelSU 管理器 v3.3.1 |
| `ksu/ksud` | 7.7 MiB | KernelSU 命令行工具 v3.3.1 |
| `installer/setup-boot-auth.img` | 81 MiB | `fastboot boot` 进入 RAM 桌面的镜像 |
| `installer/prepare-dualboot.py` | 7.4 KiB | 已打 OPD2409 补丁的分区脚本 |
| `installer/SHA256SUMS.upstream` | — | 上游发布镜像的校验值 |
| `module/erhai-switch-v0.12.2.zip` | 11 KiB | 双系统切换模块（上游） |
| `gpt/erhai-gpt-backup.bin` | 5.5 KiB | 重分区前的 GPT 备份 |
| `gpt/erhai-gpt-backup.json` | 2 KiB | 分区方案摘要 |

## 未包含

| 文件 | 原因 |
|---|---|
| 工程版 `abl.img` | 救砖凭据，按约定不公开 |
| `persist.img` / `metadata.img` | 设备唯一校准/元数据 |
| 用户数据、设备属性转储 | 隐私 |

## rootfs（通过 Release 提供）

`rootfs.squashfs` 共 4.45 GB，超过 Git 单文件限制，因此按 2 GB 以内切分为三卷，放在
[Release `rootfs-v0.12.2`](https://github.com/shenlei99132/oppo-pad-4-pro-mainline/releases/tag/rootfs-v0.12.2)。

```sh
cat ubuntu-pad2pro-v0.12.2-rootfs.squashfs.part0 \
    ubuntu-pad2pro-v0.12.2-rootfs.squashfs.part1 \
    ubuntu-pad2pro-v0.12.2-rootfs.squashfs.part2 > rootfs.squashfs

sha256sum rootfs.squashfs
# 50476a50a792fd21eca27264ceb49347b67504e492703fb4577205de6e4da450
```

分卷校验值（来自上游 `SHA256SUMS`）：

| 文件 | SHA-256 |
|---|---|
| part0 | `380533c93221165a7e4a5d7758e0011db8fdb815594b298055450d137550bbf3` |
| part1 | `1ed5114d096aac2cd814f39b68ef657389f18c6098c76f47da978a543e6dd83e` |
| part2 | `58ab4ed240f0097f7698ca57acb7172b74201b55c5bdea3e3d7dd2b899726e4a` |

## 用法

```sh
# 校验
sha256sum -c artifacts/SHA256SUMS

# 恢复原厂启动（示例）
fastboot flash boot_a      artifacts/stock/boot_a.img
fastboot flash init_boot_a artifacts/stock/init_boot_a.img
fastboot flash vendor_boot_a artifacts/stock/vendor_boot_a.img
fastboot flash dtbo_a      artifacts/stock/dtbo_a.img
fastboot flash vbmeta_a    artifacts/stock/vbmeta_a.img

# 刷入 KernelSU
fastboot flash init_boot_a artifacts/ksu/init_boot-ksu.img
```

> 这些镜像与分区布局绑定本机。换设备、换容量、换固件时不要直接刷入。
