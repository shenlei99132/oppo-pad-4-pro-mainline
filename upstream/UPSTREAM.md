# 上游代码快照

本目录是上游项目的**完整源码快照**，随本仓库一起分发，目的有两个：

1. 上游代码变更/删库不会影响本项目的可复现性；
2. 所有安装、打包与切换逻辑都在本仓库内，可直接对照阅读。

## 来源

| 项目 | 值 |
|---|---|
| 上游仓库 | [yzddmr6/onepluspad-2pro-mainline](https://github.com/yzddmr6/onepluspad-2pro-mainline) |
| 提交 | `0d1d32e870c94e5aff06f5b5b01aa5f3372ceaaf`（v0.12.2） |
| 快照日期 | 2026-12-03 |
| 许可 | GPL-2.0（见 [LICENSE](LICENSE)、[NOTICE](NOTICE)） |

## 本地修改

快照已应用本仓库的 OPD2409 适配（对应 [patches/opd2409-support.patch](../patches/opd2409-support.patch)）：

| 文件 | 修改 |
|---|---|
| `tools/prepare-dualboot.py` | 接受 `oplusboot.prjname=24924`；磁盘下限放宽到 200 GiB；取消 userdata 起始扇区硬编码，改为"userdata 必须是最后一个分区" |
| `packaging/installation.json` | 加入 OPD2409 固件指纹 |
| `tools/install.py` | 去掉 `ro.product.model == OPD2413` 检查；root 命令使用 `su`（KernelSU） |

除上述补丁外，快照与上游提交 `0d1d32e` 一致。

## 与上游同步

上游更新时按以下流程合并，避免直接在上游目录里做大改：

```sh
# 1. 取新版本
git clone https://github.com/yzddmr6/onepluspad-2pro-mainline.git /tmp/upstream-new
cd /tmp/upstream-new && git checkout <新提交>

# 2. 重新应用本仓库的补丁
git apply --3way /path/to/oppo-pad-4-pro-mainline/patches/opd2409-support.patch

# 3. 用新源码覆盖快照（保留本文件）
rsync -a --delete --exclude=.git --exclude=cache \
  /tmp/upstream-new/ /path/to/oppo-pad-4-pro-mainline/upstream/

# 4. 重新验证、提交
```

如果上游改动与补丁冲突，先在上游源码上解决冲突，再把最终差异更新到
`patches/opd2409-support.patch`，保证"上游提交 + 补丁 = 本快照"这一关系成立。

## 注意

- 本目录中的 `firmware/`、`packaging/`、`kernel/` 等来自上游公开代码，随 GPL-2.0 分发。
- 不要在此目录直接修改设备参数；本机差异集中放在 `patches/` 与本仓库根目录的 `tools/`、`artifacts/`。
- 上游的 `cache/`、`.git/` 不纳入快照。
