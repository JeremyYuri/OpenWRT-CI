# OpenWRT-CI

自用云编译项目，每周一北京时间 5:21 自动编译并发布 Release。**只保留以下两个平台**：

- **ZTE ZX279132/ZX279133**（[ZWRT-ALL](.github/workflows/ZWRT-ALL.yml)）：[fxfall/ZWRT](https://github.com/fxfall/ZWRT) `master`（ZWRT Next v3.0，Linux 7.3，四分区 ZFP 微码 + NPU flowtable + BTTL SEC 硬件加速 + 内核 BTF）。一次编译 **G7615 与 HX5-FM1Pro 两个机型**，合并为一个 Release 发布
- **Realtek RTL9617C**（[RTL9617C-ALL](.github/workflows/RTL9617C-ALL.yml)）：[crysister/rtl9617c-immortalwrt](https://github.com/crysister/rtl9617c-immortalwrt) `master`（友华 PT1570-R10 4GE，Linux 6.18，APK，PON/PE/QoS-v2/IPTV-v2）

项目最初从 [VIKINGYFY/OpenWRT-CI](https://github.com/VIKINGYFY/OpenWRT-CI) 起步（MIT，署名保留在 `LICENSE`），现已独立维护：**与上游不再保持 fork 关系，也不再同步上游**，工作流与脚本按本项目两个平台的需要自行裁剪。

## 已归档的平台

IPQ60XX/IPQ807X（`QCA-ALL`、`LIBWRT-ALL`）、Airoha AN7581/AN7583（`PONWRT-ALL`）以及早已停编的 IPQ53XX/IPQ95XX/MediaTek/Rockchip/X86，全部冻结在 **`archive/ipq-ponwrt`** 分支，不再编译、不再接收改动。

该分支保留了这些平台的完整工作流、`Config/*.txt`、`DTS/`、`Files/`（qualcommax PCDN）、`CustomPackages/luci-app-3proxy`、`Scripts/Patch.sh`，以及 `WRT-CORE.yml` 中被移除的 `WRT_EXTRA_CONFIG` / `Custom Files` 分支。恢复方法见分支内 `ARCHIVE.md`。

# 机型说明

| 工作流 | 平台 | 机型 | 产物 |
|---|---|---|---|
| ZWRT-ALL | ZTE ZX279132/ZX279133 | ZTE ZXHN G7615（`zte_g7615`）、ZTE ZXHN HX5-FM1Pro（`zte_hx5_fm1pro`） | 每机型 `squashfs-sysupgrade.bin` + `initramfs.itb`，两机型合并为一个 Release（共 10 个文件：2 份 `Config`、`manifest`、`rootfs`、`sysupgrade`、`initramfs`） |
| RTL9617C-ALL | Realtek RTL9617C | 友华 PT1570-R10 4GE（`youhua_pt1570_r10_4ge`） | `squashfs-sysupgrade.itb` + `initramfs-recovery.itb` |

- ZWRT 固件文件名中的 `zx279132` 是上游 target 子目标名（`master` 分支将 ZX279132 与 ZX279133 拆为独立子目标）；G7615 与 HX5-FM1Pro 均使用 `zx279132` 子目标，CI 的配置名、作业名与 Release 标签统一使用 `ZX279132`。
- 仅编译 G7615 与 HX5-FM1Pro；D840N、F7005MV3 的编译作业已移除（对应配置文件仅作存档保留）。
- HX5-FM1Pro 首次刷机请遵循上游文档，不要直接用原厂网页升级；G7615 可在 ZWRT 上正常 sysupgrade。
- RTL9617C 必须保持**单机型单 profile**（勿开 `TARGET_MULTI_PROFILE`），否则 `wpad-mbedtls`、`kmod-rtw89-*`、`kmod-rtl9617c-wfo` 会保持 `=m` 不打进 rootfs。构建后由 `Scripts/RTL9617C.sh` 校验并产出 `rtl9617c-verification.txt` 随固件发布，细节见 [docs/RTL9617C.md](docs/RTL9617C.md)。

两个平台的配置都按「机型配置 + 平台通用配置」拆分维护，通用文件由 `WRT_GENERAL_FILE` 指定：

| 平台 | 机型配置 | 通用配置 | 额外追加 |
|---|---|---|---|
| ZWRT | `Config/ZWRT-ZX279132.txt`（G7615）、`Config/ZWRT-ZX279132-HX5-FM1Pro.txt`（HX5-FM1Pro） | `Config/GENERAL-ZWRT.txt` | — |
| RTL9617C | `Config/RTL9617C-PT1570R10-4GE.txt` | `Config/GENERAL-RTL9617C.txt` | `Config/HONK.txt`（honk + 内核 BTF/BPF/XDP） |

# 插件说明

固件内的核心插件（完整清单及内核组件见 [docs/PLUGINS.md](docs/PLUGINS.md)）：

| 分类 | 插件 |
|---|---|
| 代理 | ZWRT：`luci-app-prism`（源码树自带，对接 mihomo-zte / sing-box-zte，BTTL SEC 硬件加解密）；RTL9617C：`honk` + `luci-app-honk` |
| IPTV / 组播 | ZWRT（方案 2）：`luci-app-zte-iptv`（专网/VLAN/桥接配置）+ `zte-iptv-omcproxy`（fw4 组播代理）+ `rtp2httpd`（含 `luci-app-rtp2httpd`、中文包，负责单播转 HTTP 与浏览器播放），`zte-iptv-msd` 仅作为 `luci-app-zte-iptv` 依赖编入、默认禁用，另含 `zte-iptv-epg-shanghai`（上海电信 EPG 可选扩展，仅启用 `zte-iptv-msd` 时生效）；RTL9617C：`luci-app-rtl9617c-iptv-v2` + `rtl9617c-iptv-msd` + `omcproxy` + `msd_lite` |
| ZTE 自研 / 优化 | `luci-app-zte-audit` + `zte-audit`（NPU L7 行为审计）、`luci-app-fwupdate` + `fwupdate`（固件更新检测）、`mcfast`（eBPF 组播快速转发）、`luci-app-lumen`（纯 C 轻量 DDNS/证书/反代）、`luci-app-zte-pon`（PON 状态/光功率/OMCI）、`luci-app-zte-sqm` + `sqm-npu-policy`（NPU 硬件 SQM / PCDN 高上传告警）、`luci-app-npu`（NPU 状态页）、`luci-app-zte-ops` + `zte-ops`（只读诊断 / 客户端流量台账 / 脱敏诊断包）、`luci-app-zte-oc`（NPU/CCI/NPPT 调频，默认关闭）、`luci-app-zte-ip6-mtu` + `zte-ip6-mtu`（IPv6 路径 MTU 手动探测，需先配探测目标） |
| Mesh 组网 | `luci-app-zmesh` + `zmeshd` + `zmeshd-ir` + `zmesh-ctl` + `zmesh-backhaul`（原 `zte-meshd`/`luci-app-zte-mesh` 更名；`prplmesh`/`prplmesh-helper` 由机型 profile 带入，全量内置 7 个协议模块；802.11s 无线回程默认不启用） |
| 网络 | ZWRT：`luci-proto-wireguard` + `wireguard-tools` + `rpcd-mod-wireguard`（`kmod-zte-fnoffload` 的 NPU 转发依赖 `kmod-wireguard`，保留完整支持）；RTL9617C：`luci-app-upnp`、`luci-app-wol`、`luci-app-zerotier`、`luci-proto-wireguard` |
| 内网穿透 | 仅 RTL9617C 保留 `luci-app-natmapt` + `natmapt-notify-script-telegram`；ZWRT 已移除全部穿透/异地组网包（ZeroTier、NATMap、STUN 等） |
| 存储 / 共享 | ZWRT：`luci-app-mini-diskmanager`（4IceG 上游原版）；RTL9617C：`luci-app-diskman`（sbwml）+ `automount` |
| 设备维护 | `luci-app-autoreboot`、`luci-app-cpufreq`（ZWRT）、`luci-app-uhttpd`、`luci-app-package-manager`（ZWRT）、`luci-app-vlmcsd` + `vlmcsd`（KMS 激活）、`hostupdater`（多源 hosts 订阅管理，GxxkX 上游） |
| 界面 | ZWRT：`luci-theme-maofan` + `luci-app-maofan` + `maofan-data` + `maofan-stun`，保留 `luci-theme-bootstrap` 兜底，关闭 `design`、`aerowrt`、`argon`、`vantage`；简体中文语言包 |
| 跑分 | `coremark`（O3 + 四线程）+ `coremark-firstrun`（首次启动跑一次，结果进首页「型号」） |

- 插件来源：源码树自带、官方 feeds（`immortalwrt/luci`、`immortalwrt/packages` 等），以及 `Scripts/Packages.sh` 拉取的第三方仓库（maofan 主题套件、`hostupdater`、`honk`、`mini-diskmanager`、`diskman`、`lumen`）。不再保留「克隆备用」的聚合仓库；临时加插件用工作流的 `PACKAGE` 参数。
- ZWRT 明确关闭：`luci-app-honk`/`honk`、`luci-app-flowproxy`、`dae`、`luci-app-zerotier`、`luci-app-natmapt`/`natmapt`、`stuntman-client`、`luci-app-msd_lite`/`msd_lite`、`luci-theme-design/aerowrt/argon/vantage`、`luci-app-vantage`、`luci-app-attendedsysupgrade`、`luci-app-wol`、`luci-app-samba4`/`kmod-fs-ksmbd`。
- 通用关闭：`samba4`（含 `kmod-fs-ksmbd`）、`attendedsysupgrade`（`Settings.sh` 还会从 feeds 的 luci collections 里删掉该项）、`homeproxy` / `sing-box`。
- ZWRT 的 `zte-iptv-msd` 开机自启由 `Scripts/Settings.sh` 写入的 `/etc/uci-defaults/98-zte-iptv-msd-off` 关闭，单播转发统一由 `rtp2httpd` 承担。
- `master` 将 ZX279132 与 ZX279133 拆为独立子目标后，`zte-loopd` 的 Makefile 将依赖限定为 `@TARGET_zte_zx279133`，G7615/HX5-FM1Pro 所在的 `zx279132` 子目标无法选入，配置中已移除（保留注释说明）；`kmod-xdp-sockets-diag` 在 `master` 源码树中亦不存在，已从 ZWRT 通用配置清理。当前固件约 391 个包。

# 目录说明

| 目录 | 内容 |
|---|---|
| `.github/workflows` | CI 工作流（`WRT-CORE` 为公用编译核心；两个平台工作流提供 `TEST` 配置校验，ZWRT 另含合并发布作业） |
| `Scripts` | 插件拉取、设置、修补脚本 |
| `Patches` | 构建时自动应用的补丁：`rtl9617c/`（QoS 分时限速、honk 内置模块） |
| `CustomPackages` | 源码树缺失时自动补入的本地软件包：`luci-app-npu`、`coremark-firstrun`、`luci-app-3proxy`（备用，两个平台都不选） |
| `Config` | 两个平台的 .config 配置（ZWRT 含两份机型配置 + `GENERAL-ZWRT.txt`） |
| `docs` | 插件清单、RTL9617C 维护说明 |
| `tests` | RTL9617C 固件产物校验（`verify.sh` + `test.uc`） |

# 默认参数

| 参数 | ZWRT-ALL | RTL9617C-ALL |
|---|---|---|
| 登录地址 | `192.168.6.1` | `192.168.6.1` |
| 主机名 | `ZWRT` | `PT1570-R10` |
| 主题 | `maofan` | `maofan` |
| 无线 SSID / 密码 | `ZWRT` / `12345678`（G7615 当前 DTS 禁用 Wi-Fi，HX5-FM1Pro 支持 Wi-Fi） | — |
| 管理员密码 | 无（首次登录自行设置） | 无（首次登录自行设置） |

> `Scripts/Settings.sh` 顶部全局固定了 `WRT_IP=192.168.6.1` 与 `WRT_THEME=maofan`，对所有平台生效，会覆盖工作流里对应的输入值。

[PT1570-R10 4GE 维护说明](docs/RTL9617C.md)
