# 03 双系统分区

## 原理

Ubuntu 使用两个独立 GPT 分区：

- `linux_rootfs`：ext4，挂载到 `/`，60 GiB。
- `linux_data`：ext4，挂载到 `/home`（本机把整个 home 放在这里），约 129.5 GiB。

Android 的 `userdata` 保留 32 GiB，位于磁盘前部；两个 Linux 分区占用磁盘尾部。`super`、`boot` 等原厂分区全部不动。

关键点：Ubuntu 用 **PARTLABEL** 定位分区，而不是写死 `sda16/sda17`：

- 内核 cmdline：`erhai.root=PARTLABEL=linux_rootfs`
- `/etc/fstab`：`PARTLABEL=linux_rootfs / ext4 ...`、`PARTLABEL=linux_data /home ext4 ...`

因此只要分区名不变，重新分区/调整大小不会导致无法启动。

## 本机最终布局

4096 字节/扇区，磁盘 235.4 GiB：

| 分区 | 名称 | 起始 | 结束 | 大小 | 说明 |
|---|---|---|---|---|---|
| sda14 | super | — | — | 12.5 GiB | 原厂，不动 |
| sda15 | userdata | 3,643,624 | 12,032,231 | 32.00 GiB | Android /data |
| sda16 | linux_rootfs | 12,034,048 | 27,762,687 | 60 GiB | Ubuntu / |
| sda17 | linux_data | 27,762,688 | 61,716,474 | 129.52 GiB | Ubuntu /home |

分区之间保留了标准对齐间隙（约 1 MiB），不要压缩成紧贴边界。

## 进入 RAM 桌面

分区必须在 RAM 桌面里做（正常 Android 无法卸载 userdata）：

```sh
fastboot -s "$SERIAL" boot artifacts/installer/setup-boot-auth.img
```

RAM 镜像会：

1. 通过 USB NCM 建网，主机侧接口 MAC 为 `02:00:00:77:00:01`，接口名通常为 `enx020000770001`。
2. 从 HTTP 下载根系统：`http://<主机IP>:8088/rootfs.squashfs`（本机 4.4 GB，千兆约 110 秒）。
3. 启动到临时 GNOME 桌面，SSH 监听 `192.168.77.2:22`。

主机侧配置：

```sh
# 找到 NCM 接口
ip -br link | grep enx
ip address replace 192.168.77.10/24 dev enx020000770001

# 提供 rootfs 与后续备份文件
python3 -m http.server 8088 --bind 0.0.0.0 --directory /path/to/release
ssh -i ~/.ssh/id_ed25519 -o StrictHostKeyChecking=no root@192.168.77.2
```

> RAM 桌面 cmdline 带 `erhai.session=1800`，约 28–30 分钟自动重启，重启后内存中的改动与已写入的分区状态需重新确认。分区、恢复这类重操作要一次做完。

## 重建分区（把 userdata 扩到占满磁盘后再切分）

如果需要改变 Android 容量（例如从 100 GiB 改为 32 GiB），先让 userdata 占满磁盘尾部，再用脚本切出 Linux 分区：

```sh
# RAM 桌面内，root
sgdisk --delete=16 /dev/sda
sgdisk --delete=17 /dev/sda
# 删除后 userdata 重建为占满剩余空间（保留原 GUID/type/attrs）
sgdisk --delete=15 /dev/sda
sgdisk --new=15:<原起始扇区>:0 /dev/sda
sgdisk --typecode=15:<原type> /dev/sda
sgdisk --partition-guid=15:<原PARTUUID> /dev/sda
```

然后用上游脚本切分（脚本会自动保留 Android 末尾空间）。脚本来源是本仓库的
`upstream/tools/prepare-dualboot.py`（已打 OPD2409 补丁），RAM 镜像通常把它放在 `/run/`：

```sh
python3 /run/prepare-dualboot.py --android-gib 32          # 只打印方案
python3 /run/prepare-dualboot.py --android-gib 32 --erase-android
```

- 不带参数/不带 `--android-gib`：dry-run，打印新 GPT 方案。
- 运行前会把当前 GPT 备份到 `/run/erhai-gpt-backup.bin` 与 `.json`，**先把这两个文件拷到电脑**：

```sh
# 电脑执行
ssh root@192.168.77.2 cat /run/erhai-gpt-backup.bin  > device-backup/gpt-before.bin
ssh root@192.168.77.2 cat /run/erhai-gpt-backup.json > device-backup/gpt-before.json
```

- `--erase-android` 会擦除 userdata 前 1 MiB 的元数据（等同清空 Android 数据），必须显式确认。

写入后校验：

```sh
sgdisk --verify /dev/sda
sgdisk --print /dev/sda
```

## 格式化 Linux 分区

GPT 修改后内核需要重新读取分区表（`partprobe` 或重启），再格式化：

```sh
partprobe /dev/sda || true
mkfs.ext4 -L linux_rootfs -F /dev/sda16
mkfs.ext4 -L linux_data  -F /dev/sda17
```

- `-L` 写入 LABEL，与 fstab/cmdline 的 PARTLABEL 互为兜底。
- 不要给 Linux 分区设置与原厂分区冲突的 type；上游脚本会写入 Linux filesystem 类型（`8300`）。

## 检查清单

```sh
sgdisk --print /dev/sda
blkid /dev/sda16 /dev/sda17
# 期望：PARTLABEL="linux_rootfs" / "linux_data"，LABEL 同名
```

| 检查项 | 期望 |
|---|---|
| GPT 校验 | `sgdisk --verify` 无错误 |
| userdata 大小 | 32 GiB，位于磁盘前部 |
| Linux 分区 | 位于尾部，互不重叠 |
| 分区名 | `linux_rootfs`、`linux_data` |
| GUID | userdata 保留原 PARTUUID |

## 回滚

分区写入中断或方案错误：

```sh
sgdisk --load-backup=device-backup/gpt-before.bin /dev/sda
sgdisk --verify /dev/sda
```

恢复 GPT 只恢复分区结构，**不能恢复已擦除的数据**。

## 下一步

→ [04 安装 Ubuntu](04-ubuntu-install.md)
