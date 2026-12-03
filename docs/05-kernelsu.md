# 05 Android 侧 root：KernelSU

本机 Android root 使用 **KernelSU v3.3.1（LKM 模式）**，通过修补 `init_boot` 注入，不改动 `boot` 内核。

## 为什么修补 init_boot

- 设备内核为 `6.6.89-Gold_bug`，KMI = `android15-6.6`。
- `init_boot` 只有 8 MiB，**不含内核**，因此 `ksud boot-patch` 必须显式指定 `--kmi`，不能靠自动识别。
- `boot` 保持原厂，出问题时只需回刷 `init_boot`。

## 物料

| 文件 | 说明 |
|---|---|
| `ksud` | KernelSU 命令行工具 v3.3.1 |
| `KernelSU.apk` | 管理应用 |
| 原厂 `init_boot.img` | 从本机备份取得，绝不能使用 Magisk 修补版 |
| `init_boot-ksu.img` | 修补产物 |

## 修补

```sh
chmod +x ksud

./ksud boot-patch \
  -b /path/to/stock-init_boot.img \
  --kmi android15-6.6 \
  -o /path/to/out \
  --out-name init_boot-ksu.img
```

注意参数形式：`-o` 是**目录**，文件名由 `--out-name` 给出。输出大小应与原镜像一致（8,388,608 字节），并包含 KernelSU 标记。

校验：

```sh
ls -l out/init_boot-ksu.img
sha256sum out/init_boot-ksu.img
strings out/init_boot-ksu.img | grep -i kernelsu | head
```

## 刷入

```sh
adb -s "$SERIAL" reboot bootloader
fastboot -s "$SERIAL" flash init_boot_a out/init_boot-ksu.img
fastboot -s "$SERIAL" reboot
```

首启后安装管理器：

```sh
adb -s "$SERIAL" install KernelSU.apk
```

打开 KernelSU：

- 状态应显示 **已工作 / LKM**，内核版本 `6.6.89-Gold_bug`。
- 若显示"未安装"或版本不匹配，先确认 KMI 是否为 `android15-6.6`，再检查是否误刷到 `init_boot_b`。

## 授权与验证

两种方式：

1. **ADB Root**：KernelSU 设置里打开 "ADB Root"，之后 `adb shell` 直接是 root。
2. **按应用授权**：KernelSU → 超级用户 → 给 Shell / 终端应用授权。

验证：

```sh
adb shell su -c id
# uid=0(root) gid=0(root) ...
```

## 注意

- `/data/adb/ksu/bin/busybox` 是 KernelSU 自带的 busybox；切换模块会用到它（见 06）。
- 不要使用旧备份中的 Magisk 修补 `init_boot`，否则 KernelSU 管理器会显示未安装。
- 若要临时移除 root：`fastboot flash init_boot_a <原厂 init_boot.img>`，不影响数据。

## 下一步

→ [06 双系统切换](06-dual-boot-switch.md)
