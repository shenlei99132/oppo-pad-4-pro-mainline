# 09 恢复与救砖

## 优先级

1. 保持工程 ABL + Fastboot 可用（唯一救砖通道）。
2. 不锁定 Bootloader（设备内存在非原厂镜像时锁 BL 会直接变砖）。
3. 分区表备份（`gpt-before.bin`、`gpt-stock.bin`）与启动镜像备份离线保存。

## 从 Ubuntu 切回 Android

Ubuntu 内：

```sh
sudo erhai-switch to-android
```

若 reboot 被 inhibitor 拒绝，镜像已写好，执行：

```sh
sudo systemctl reboot -i
```

应用菜单中的 "Switch to Android" 等价。

## Ubuntu 启动失败，回到 Android

进入 Fastboot（工程 ABL 下稳定），用安装阶段的工作目录：

```sh
# 在仓库根目录执行
python3 upstream/tools/install.py --serial "$SERIAL" --work "$WORK" --phase restore-android
```

或手动刷回备份：

```sh
fastboot -s "$SERIAL" flash boot_a      "$BACKUP/boot_a.img"
fastboot -s "$SERIAL" flash init_boot_a "$BACKUP/init_boot_a.img"
fastboot -s "$SERIAL" flash vendor_boot_a "$BACKUP/vendor_boot_a.img"
fastboot -s "$SERIAL" reboot
```

Linux 分区内容不受影响，修复后可再次 `to-ubuntu`。

## 恢复原厂系统

1. 从官方 OTA/售后固件包解出 `boot/init_boot/vendor_boot/super` 等镜像。
2. 用 Fastboot 刷回对应槽位：

```sh
fastboot -s "$SERIAL" flash boot_a boot.img
fastboot -s "$SERIAL" flash init_boot_a init_boot.img
fastboot -s "$SERIAL" flash vendor_boot_a vendor_boot.img
fastboot -s "$SERIAL" erase userdata
fastboot -s "$SERIAL" erase metadata
fastboot -s "$SERIAL" reboot
```

3. 需要恢复分区表时：

```sh
fastboot -s "$SERIAL" flash partition:0 gpt-stock.bin   # 具体分区名以设备为准
```

或在可 root 的环境使用 `sgdisk --load-backup`。恢复 GPT 不会恢复已删除的数据。

## 恢复分区表（RAM 桌面）

```sh
sgdisk --load-backup=device-backup/gpt-before.bin /dev/sda
sgdisk --verify /dev/sda
partprobe /dev/sda
```

## 关于原厂 ABL

- 只有在你确认系统、切换、恢复流程全部正常，并且接受"恢复后可能无法再进入 Fastboot"的风险时，才考虑恢复原厂 `abl_a`。
- 恢复前把工程 ABL 文件另存到离线介质。
- 工程 ABL 是救砖能力来源，不是可选优化。

## EDL

- `05c6:9008` 可以进入，但本机没有可用 firehose，无法通过 EDL 写入。
- 不要指望 EDL 救砖。

## 不要做的事

| 操作 | 后果 |
|---|---|
| 重新锁定 Bootloader | 设备可能直接无法启动，且无法解锁 |
| 用其他容量/型号的 GPT 备份 | 分区错位，数据损坏 |
| 刷入 OPD2413 的启动镜像 | 无法启动或驱动异常 |
| 在 Fastboot 不稳定时重分区 | 中途断连可能留下半写 GPT |
