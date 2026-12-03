# 01 硬件、软件与资源准备

## 设备确认

开工前在 Android 上确认型号与项目号，避免刷错固件：

```sh
getprop ro.product.model          # OPD2409
getprop ro.build.fingerprint      # OPPO/OPD2409/...:user/release-keys
getprop ro.boot.prjname           # 24924
getprop ro.boot.slot_suffix       # _a
```

`prjname` 必须是 `24924`。若不同（例如 OPD2413 为 `24926`），不要使用本仓库的参数。

## 电脑环境

本文使用 Debian 13 作为操作主机（root）。Windows 主机也可以，但涉及 4096 字节扇区、GPT 和大文件传输时，Linux 工具链更可靠。

```sh
apt update
apt install -y android-tools-adb android-tools-fastboot gdisk python3 \
               docker.io qemu-user-static binfmt-support rsync curl
```

- `adb` / `fastboot`：与设备通信。
- `sgdisk`（gdisk 包）：查看/修改 GPT。
- Docker + binfmt：上游部分工具依赖 ARM64 容器（构建镜像时需要）。
- `python3`：运行 `prepare-dualboot.py`、`install.py`。

验证：

```sh
adb version
fastboot --version
sgdisk --version
```

## 上游源码与镜像

本仓库已内置上游源码快照（`upstream/`，提交 `0d1d32e`，已应用 OPD2409 补丁），**无需克隆上游**即可复现：

```sh
# 在仓库根目录
python3 upstream/tools/install.py --help
```

> 所有后续命令中的 `upstream/tools/...` 都指本仓库自带的快照路径（相对于仓库根目录），不要再用外部 clone。

快照来源、修改内容与同步方法见 [upstream/UPSTREAM.md](../upstream/UPSTREAM.md)。

如果需要对照原始上游或跟进新版本：

```sh
git clone https://github.com/yzddmr6/onepluspad-2pro-mainline.git
cd onepluspad-2pro-mainline
git checkout 0d1d32e
git apply /path/to/patches/opd2409-support.patch
```

补丁内容（`patches/opd2409-support.patch`）：

| 文件 | 修改 |
|---|---|
| 文件（`upstream/` 内） | 修改 |
|---|---|
| `tools/prepare-dualboot.py` | 接受 `prjname=24924`；磁盘下限从 450 GiB 放宽到 200 GiB；取消 userdata 起始扇区硬编码，改为"userdata 必须是最后一个分区" |
| `packaging/installation.json` | 加入 OPD2409 固件指纹 |
| `tools/install.py` | 取消 `ro.product.model == OPD2413` 检查；root 命令使用 `su`（KernelSU） |

需要准备的镜像：

- `setup-boot-auth.img`：`fastboot boot` 进入 RAM 桌面的镜像（本仓库 `artifacts/installer/`）。
- `rootfs.squashfs`：Ubuntu 根系统（本机约 4.4 GB，见 `artifacts/README.md` 的 Release 分卷）。
- 释放镜像：内核 `6.6.89-Gold_bug`，KMI `android15-6.6`。

> 上游发布的是 OPD2413 适配版；OPD2409 必须使用打好补丁后重新生成的安装脚本与镜像。镜像本体（kernel/rootfs）在 OPD2409 上可复用，但启动参数、分区号、设备树需要按本机调整。

## 术语

| 术语 | 含义 |
|---|---|
| slot A | 当前活动槽，本机所有刷写操作针对 `_a` 分区 |
| 三件套 | `boot`、`init_boot`、`vendor_boot`，切换系统时整组替换 |
| RAM 桌面 | 通过 `fastboot boot` 临时启动的 Ubuntu 环境，只存在于内存 |
| `linux_rootfs` / `linux_data` | Ubuntu 的根分区与用户数据分区（GPT 分区名） |
| LKM | KernelSU 的可加载内核模块模式（boot 镜像中注入） |
| KMI | Kernel Module Interface，KernelSU 用来匹配内核模块的标识 |

## 下一步

→ [02 Bootloader 与备份](02-bootloader-and-backup.md)
