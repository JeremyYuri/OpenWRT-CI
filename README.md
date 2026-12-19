# OpenWRT-CI

自用云编译项目，每周一北京时间 5:21 自动编译并发布 Release。**只保留以下两个平台**：

- **ZTE ZX279133**（[ZWRT-ALL](.github/workflows/ZWRT-ALL.yml)）：[fxfall/ZWRT](https://github.com/fxfall/ZWRT) `next`（ZWRT Next v3.0 测试分支，未来取代 `master`；Linux 7.3，四分区 ZFP 微码 + NPU flowtable + BTTL SEC 硬件加速 + 内核 BTF）
- **Realtek RTL9617C**（[RTL9617C-ALL](.github/workflows/RTL9617C-ALL.yml)）：[crysister/rtl9617c-immortalwrt](https://github.com/crysister/rtl9617c-immortalwrt) `master`（友华 PT1570-R10 4GE，Linux 6.18，APK，PON/PE/QoS-v2/IPTV-v2）

项目最初从 [VIKINGYFY/OpenWRT-CI](https://github.com/VIKINGYFY/OpenWRT-CI) 起步（MIT，署名保留在 `LICENSE`），现已独立维护：**与上游不再保持 fork 关系，也不再同步上游**，工作流与脚本按本项目两个平台的需要自行裁剪。

## 已归档的平台

IPQ60XX/IPQ807X（`QCA-ALL`、`LIBWRT-ALL`）、Airoha AN7581/AN7583（`PONWRT-ALL`）以及早已停编的 IPQ53XX/IPQ95XX/MediaTek/Rockchip/X86，全部冻结在 **`archive/ipq-ponwrt`** 分支，不再编译、不再接收改动。

该分支保留了这些平台的完整工作流、`Config/*.txt`、`DTS/`、`Files/`（qualcommax PCDN）、`CustomPackages/luci-app-3proxy`、`Scripts/Patch.sh`，以及 `WRT-CORE.yml` 中被移除的 `WRT_EXTRA_CONFIG` / `Custom Files` 分支。恢复方法见分支内 `ARCHIVE.md`。

# 机型说明

| 工作流 | 平台 | 机型 | 产物 |
|---|---|---|---|
| ZWRT-ALL | ZTE ZX279133 | STAR SG350H（`star_sg350h`，10G PON 光猫） | `squashfs-sysupgrade.bin` + `initramfs.itb` |
| RTL9617C-ALL | Realtek RTL9617C | 友华 PT1570-R10 4GE（`youhua_pt1570_r10_4ge`） | `squashfs-sysupgrade.itb` + `initramfs-recovery.itb` |

RTL9617C 必须保持**单机型单 profile**（勿开 `TARGET_MULTI_PROFILE`），否则 `wpad-mbedtls`、`kmod-rtw89-*`、`kmod-rtl9617c-wfo` 会保持 `=m` 不打进 rootfs。构建后由 `Scripts/RTL9617C.sh` 校验并产出 `rtl9617c-verification.txt` 随固件发布，细节见 [docs/RTL9617C.md](docs/RTL9617C.md)。

两个平台的配置都按「机型配置 + 平台通用配置」拆分维护，通用文件由 `WRT_GENERAL_FILE` 指定：

| 平台 | 机型配置 | 通用配置 | 额外追加 |
|---|---|---|---|
| ZWRT | `Config/ZWRT-ZX279132.txt` | `Config/GENERAL-ZWRT.txt` | — |
| RTL9617C | `Config/RTL9617C-PT1570R10-4GE.txt` | `Config/GENERAL-RTL9617C.txt` | `Config/HONK.txt`（honk + 内核 BTF/BPF/XDP） |

# 插件说明

固件内的核心插件（完整清单及内核组件见 [docs/PLUGINS.md](docs/PLUGINS.md)）：

| 分类 | 插件 |
|---|---|
| 代理 | ZWRT：`luci-app-prism`（源码树自带，对接 mihomo-zte / sing-box-zte，BTTL SEC 硬件加解密）；RTL9617C：`honk` + `luci-app-honk` |
| 内网穿透 | `luci-app-natmapt`（zhoufla fork）+ `natmapt-notify-script-telegram`（端口变更 Telegram 通知）+ `stuntman-client` |
| 网络 | `luci-app-lumen`（DDNS/证书/反代/端口中继）、`luci-app-upnp`（RTL9617C）、`luci-app-wol`（RTL9617C）、`luci-app-zerotier`、`luci-proto-wireguard` |
| 存储 / 共享 | ZWRT：`luci-app-mini-diskmanager`（4IceG 上游原版）；RTL9617C：`luci-app-diskman`（sbwml）+ `automount` |
| 设备维护 | `luci-app-autoreboot`、`luci-app-cpufreq`（ZWRT）、`luci-app-uhttpd`、`luci-app-vlmcsd`（KMS 激活）、`luci-app-npu`（ZWRT，状态 → NPU 加速） |
| 界面 | `luci-theme-vantage` + `luci-app-vantage`（网络仪表盘）、简体中文语言包 |
| 跑分 | `coremark` + `coremark-firstrun`（首次启动跑一次，结果进首页「型号」） |

- 所有插件都来自源码树自带或官方 feeds（`immortalwrt/luci`、`immortalwrt/packages`、各自的平台 feed）。`Scripts/Packages.sh` 只保留两个平台需要的上游条目（每次构建克隆到 `./package`：vantage 主题、honk、mini-diskmanager、diskman、natmapt/stuntman、lumen），不再保留「克隆备用」的聚合仓库；临时加插件用工作流的 `PACKAGE` 参数。
- 明确不编译：`samba4`（含 `kmod-fs-ksmbd`）、`attendedsysupgrade`（`Settings.sh` 还会从 feeds 的 luci collections 里删掉该项）、`homeproxy` / `sing-box`、`luci-app-msd_lite`（RTL9617C 的 IPTV v2 会硬依赖带出 `msd_lite` 本体，但不启用其 LuCI 界面）。

# 目录说明

| 目录 | 内容 |
|---|---|
| `.github/workflows` | CI 工作流（`WRT-CORE` 为公用编译核心；两个平台工作流提供 `TEST` 配置校验） |
| `Scripts` | 插件拉取、设置、修补脚本 |
| `Patches` | 构建时自动应用的补丁：`rtl9617c/`（QoS 分时限速、honk 内置模块） |
| `CustomPackages` | 源码树缺失时自动补入的本地软件包：`luci-app-npu`、`coremark-firstrun`、`luci-app-3proxy`（备用，两个平台都不选） |
| `Config` | 两个平台的 .config 配置 |
| `docs` | 插件清单、RTL9617C 维护说明 |
| `tests` | RTL9617C 固件产物校验（`verify.sh` + `test.uc`） |

# 默认参数

| 参数 | ZWRT-ALL | RTL9617C-ALL |
|---|---|---|
| 登录地址 | `192.168.1.1` | `192.168.1.1` |
| 主机名 | `ZWRT` | `PT1570-R10` |
| 主题 | vantage | vantage |
| 管理员密码 | 无（首次登录自行设置） | 无（首次登录自行设置） |

[PT1570-R10 4GE 维护说明](docs/RTL9617C.md)
