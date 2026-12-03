# 02 Bootloader、工程 ABL 与全量备份

## 为什么必须先解决 Fastboot

OPD2409 原厂 ABL 的 Fastboot 窗口只有约 0.5 秒，`fastboot devices` 很难稳定捕获，等于没有救砖通道。解锁 Bootloader 时使用的**工程 ABL** 会让 Fastboot 常驻。

> EDL（`05c6:9008`）虽然能进，但本机没有可用 firehose，不能作为救砖手段。工程 ABL 是本机唯一的底线。

## 步骤

### 1. 备份原厂 abl_a

需要先有 root（原厂系统用 Magisk 或临时 root）：

```sh
adb -s "$SERIAL" exec-out /debug_ramdisk/su -c 'dd if=/dev/block/by-name/abl_a' > abl_a-stock.img
sha256sum abl_a-stock.img
```

把 `abl_a-stock.img` 与校验值保存到离线介质。

### 2. 刷入工程 ABL

```sh
fastboot -s "$SERIAL" flash abl_a abl.img
fastboot -s "$SERIAL" reboot bootloader
fastboot -s "$SERIAL" devices
```

### 3. 稳定性验证

连续多次采样，确认不再出现"设备消失"：

```sh
for i in $(seq 1 30); do fastboot -s "$SERIAL" devices; sleep 1; done
```

实机结果：30/30 成功，`fastboot boot` 也可用。

> **在双系统、切换、恢复流程全部验证通过之前，不要恢复原厂 ABL。** 恢复后 Fastboot 窗口会重新变短，风险不可逆。恢复前务必保留工程 ABL 文件。

## 全量备份

Fastboot 稳定后，先备份关键分区、分区表与设备信息。

### 分区大小与 GPT

```sh
mkdir -p device-backup
sgdisk --print /dev/block/sda           # 在设备 root shell 中执行
sgdisk --backup=/data/local/tmp/gpt.bin /dev/block/sda
adb -s "$SERIAL" pull /data/local/tmp/gpt.bin device-backup/gpt-stock.bin
```

### 启动相关分区

在 Android root shell 中读取（`by-name` 链接随槽位变化，注意 `_a`）：

```sh
for p in boot_a init_boot_a vendor_boot_a dtbo_a vbmeta_a recovery_a persist metadata; do
  adb -s "$SERIAL" exec-out /debug_ramdisk/su -c "dd if=/dev/block/by-name/$p" > "device-backup/$p.img"
done
sha256sum device-backup/*.img > device-backup/SHA256SUMS
```

> `persist`、`metadata` 与校准相关，属于设备唯一数据，**绝对不要上传到公开仓库**。

### 用户数据

至少备份照片、文档等个人文件；分区操作会清空 userdata，备份无法通过恢复 GPT 找回。

## 环境变量约定

后续文档统一使用：

```sh
export SERIAL=<你的序列号>
export BACKUP=$PWD/device-backup
export WORK=$PWD/out/install-device
```

## 下一步

→ [03 分区](03-partitioning.md)
