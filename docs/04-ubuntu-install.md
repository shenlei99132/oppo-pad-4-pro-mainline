# 04 安装 Ubuntu

有两条路径，任选其一：

- **A. 上游 `install.py` 自动安装**：适合首次安装、分区已就绪、Android 可 root 的情况。
- **B. RAM 桌面手动还原（HTTP + tar）**：适合重新分区后恢复已有系统、或 `install.py` 不适用的情况。本机 32 GiB 方案使用此路径。

## 路径 A：install.py

前提：Android 能正常启动、USB 调试已开、root 已授权 Shell。本仓库的 `upstream/tools/install.py` 使用 `su`（KernelSU）；如果改用 Magisk，把该文件的 `'su'` 换成 `'/debug_ramdisk/su'`。

```sh
# 在仓库根目录执行
export SERIAL=<序列号>
export WORK=$PWD/out/install-device

python3 upstream/tools/install.py --serial "$SERIAL" --work "$WORK" --phase check-device
python3 upstream/tools/install.py --serial "$SERIAL" --work "$WORK" --phase backup
python3 upstream/tools/install.py --serial "$SERIAL" --work "$WORK" --phase prepare \
  --rootfs /path/to/rootfs.squashfs
python3 upstream/tools/install.py --serial "$SERIAL" --work "$WORK" --phase install --erase-linux
```

阶段说明：

| 阶段 | 作用 |
|---|---|
| `check-device` | 校验型号、固件指纹、分区布局、剩余空间 |
| `backup` | 保存 Android 三件套与关键分区（不含 Linux 用户文件） |
| `prepare` | 把 squashfs 写入 `linux_rootfs`，生成 Ubuntu 三件套 |
| `install` | 写入三件套、回读校验、切换并重启 |

- `--erase-linux` 表示确认删除两个 Linux 分区，必须显式加。
- 安装器完成后会返回 Android，再调用切换器写入 Ubuntu 三件套并重启。

## 路径 B：RAM 桌面手动还原

适用于已重分区、需要把备份的 rootfs 重新铺回新分区的情况。

### 1. 启动 RAM 桌面并喂 rootfs

主机：

```sh
# 主机（仓库根目录）：先把 Release 的三卷合并成 out/rootfs/rootfs.squashfs
mkdir -p out/rootfs && cd out/rootfs
cat ubuntu-pad2pro-v0.12.2-rootfs.squashfs.part0 \
    ubuntu-pad2pro-v0.12.2-rootfs.squashfs.part1 \
    ubuntu-pad2pro-v0.12.2-rootfs.squashfs.part2 > rootfs.squashfs
cd ../..
python3 -m http.server 8088 --bind 0.0.0.0 --directory out/rootfs
```

设备：

```sh
fastboot -s "$SERIAL" boot artifacts/installer/setup-boot-auth.img
```

RAM 桌面启动后，主机配置 NCM 并 SSH：

```sh
ip address replace 192.168.77.10/24 dev enx020000770001
ssh -i ~/.ssh/id_ed25519 root@192.168.77.2
```

### 2. 挂载新分区

```sh
mkdir -p /mnt/rootfs /mnt/data
mount /dev/sda16 /mnt/rootfs
mount /dev/sda17 /mnt/data
```

确认 `mkfs` 已完成（见 03）。

### 3. 传输并还原 rootfs

**不要用 SSH 流式 tar**：实测只有约 11 MB/s，4.4 GB 会超时。改用 HTTP + 本地解包（约 40 MB/s）：

```sh
# 主机：提供备份文件
python3 -m http.server 8089 --bind 0.0.0.0 --directory /path/to/backup
```

```sh
# 平板 RAM 桌面
busybox wget -q -O - http://192.168.77.10:8089/rootfs.tar | \
  tar --xattrs --acls --numeric-owner -xf - -C /mnt/rootfs
```

> 诊断信息一律写 `>&2`，否则会污染 tar 流导致解包失败。

还原 `/home` 到 `linux_data`（如果 home 单独打包）：

```sh
busybox wget -q -O - http://192.168.77.10:8089/home.tar | \
  tar --xattrs --acls --numeric-owner -xf - -C /mnt/data
```

### 4. 修复 fstab 与挂载点

```sh
grep -E 'linux_rootfs|linux_data' /mnt/rootfs/etc/fstab
# PARTLABEL=linux_rootfs /      ext4 defaults,noatime 0 1
# PARTLABEL=linux_data  /home  ext4 defaults,noatime 0 2
```

本机 `/home` 独立分区，因此 rootfs 里的 `/home` 目录内容应清空或与 data 分区一致；不要同时保留两份。

### 5. 还原 Android 启动镜像并回到 Android

手动路径下，Ubuntu 的三件套还没写入槽 A，而 RAM 镜像本身不常驻。完成后：

```sh
fastboot -s "$SERIAL" flash boot      /path/to/stock-boot.img
fastboot -s "$SERIAL" flash init_boot /path/to/stock-init_boot.img
fastboot -s "$SERIAL" erase userdata
fastboot -s "$SERIAL" erase metadata
fastboot -s "$SERIAL" reboot
```

- 这两份必须来自本机备份（不是 Magisk/KSU 修补版）。
- 擦除 userdata/metadata 后 Android 会走首次开机向导；之后在 Android 侧安装 root（见 05），再由切换模块负责进入 Ubuntu。

### 6. 首次进入 Ubuntu

在 Android 完成 root 与切换模块部署后（05、06），执行：

```sh
su -c '/data/adb/modules/erhai_switch/system/bin/erhai-switch to-ubuntu'
```

首次启动检查见 [07](07-post-install.md)。

## 已知限制

- `install.py` 的备份不包含 Linux 用户文件。
- 手动路径不生成新的三件套；三件套来自备份或上游镜像，必须与本机内核/设备树匹配。
- 传输大文件前先确认 `linux_rootfs` 空间足够（`df -h /mnt/rootfs`）。

## 下一步

→ [05 KernelSU](05-kernelsu.md)
