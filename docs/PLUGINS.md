# 固件插件清单

本文档说明本项目两个平台（ZWRT、RTL9617C）固件包含的插件、内核模块与系统组件，以及各自的作用。

- 生成依据：`Config/*.txt`、`Scripts/Packages.sh`、`Scripts/Settings.sh`、`Scripts/Handles.sh`、`.github/workflows/WRT-CORE.yml`
- 配置变动后请同步更新本文档
- **权威清单**以 Release 说明中的「插件列表」为准（由 `WRT-CORE.yml` 从固件 manifest 自动提取）
- IPQ60XX/IPQ807X、Airoha(PONWRT) 等已归档平台的插件说明见 `archive/ipq-ponwrt` 分支里的同名文档

## 一、插件是如何进固件的（三层机制）

| 层 | 位置 | 作用范围 |
|---|---|---|
| 1 | `Config/GENERAL-ZWRT.txt` / `Config/GENERAL-RTL9617C.txt` | 平台通用插件，由 `WRT_GENERAL_FILE` 指定，追加到机型配置之后（`WRT-CORE.yml` 的 Custom Settings 步骤） |
| 2 | `Config/<机型>.txt` | 机型专属（设备列表、profile 选择） |
| 2.5 | `Config/HONK.txt` | 仅 RTL9617C 追加：`honk` + 内核 `DEBUG_INFO_BTF` / `BPF_EVENTS` / `XDP_SOCKETS` / `DWARVES` |
| 3 | `Scripts/Settings.sh` | 全局固定默认 IP（`192.168.6.1`）与主题（`maofan`，含 `luci-app-maofan`/`maofan-data`/`maofan-stun` 及 uci-defaults），追加 `luci`、简体中文语言包，并写入 conntrack 调优与 ZWRT 的 PCDN 调优、禁用 `zte-iptv-msd` 自启 |

> **关键点**：`Scripts/Packages.sh` 中的 `UPDATE_PACKAGE` 只是把第三方仓库克隆到 `./package`，
> **不等于编译进固件**。OpenWrt 只编译被 `CONFIG_PACKAGE_xxx=y` 选中的包及其依赖。
> 因此被克隆的插件默认**不进固件**，是否编译由对应平台 config 的 `CONFIG_PACKAGE_xxx=y` 决定，
> 也可在手动编译时通过 `PACKAGE` 参数启用。

配置合并规则（`WRT-CORE.yml`）：

- 所有配置 → `Config/<配置名>.txt` + `Config/<WRT_GENERAL_FILE>.txt`（该输入必填，无默认值）
  - `ZWRT-*` → `GENERAL-ZWRT`
  - `RTL9617C-*` → `GENERAL-RTL9617C` + `HONK.txt`

## 二、ZWRT（ZTE ZX279132/ZX279133，G7615 与 HX5-FM1Pro）

来源：`Config/GENERAL-ZWRT.txt` + 机型配置 `Config/ZWRT-ZX279132.txt`（G7615）、`Config/ZWRT-ZX279132-HX5-FM1Pro.txt`（HX5-FM1Pro）。两个机型并行编译，最终合并为一个 Release 发布（标签前缀 `ZWRT-ZX279132-fxfall-master-`，固件文件名前缀 `zte-zx279132-`）。上游 `master` 将 ZX279132 与 ZX279133 拆分为独立子目标，两个机型均使用 `zx279132` 子目标。

### 代理

| 插件 | 作用 |
|---|---|
| `luci-app-prism` | 源码树自带（`package/fxfall/luci-app-prism`），对接 mihomo-zte / sing-box-zte，支持 BTTL SEC 硬件加解密与 `kmod-npu-tun` 零拷贝直通。`honk` / `luci-app-honk` / `flowproxy` / `dae` 在本平台全部显式关闭 |

### IPTV 与组播（方案 2）

| 插件 | 作用 |
|---|---|
| `luci-app-zte-iptv` + `luci-i18n-zte-iptv-zh-cn` | ZWRT 自建 IPTV 专网管理页面：VLAN/DHCP option 60/121、IPoE/桥接模式、网络接口与防火墙规则自动化 |
| `zte-iptv-omcproxy` | ZWRT 自建纯 fw4 组播代理（IGMPv2/v3、MLDv2、quickleave、snooping guard） |
| `rtp2httpd` + `luci-app-rtp2httpd` + `luci-i18n-rtp2httpd-zh-cn` | 单播转 HTTP 服务：RTP/UDP/RTSP/FCC → HTTP、内置浏览器 `/player` 与状态页；替代 `zte-iptv-msd` 运行 |
| `zte-iptv-msd` | 仅作为 `luci-app-zte-iptv` 的编译依赖编入，默认由 `/etc/uci-defaults/98-zte-iptv-msd-off` 禁用并取消开机自启，避免与 rtp2httpd 重复订阅组播 |
| `zte-iptv-epg-shanghai` | 可选扩展：上海电信 EPG 播放列表与自托管网页播放器；仅在启用 `zte-iptv-msd` 时生效，不改变当前 `rtp2httpd` 方案 |

### 网络、组网与 ZTE 自研功能

| 插件 | 作用 |
|---|---|
| `luci-app-lumen` | 纯 C 轻量边缘网关（源自 fxfall/ZWRT）：DDNS（22 家服务商 + Callback）、RFC 8555 ACME v2 证书自动续期、OpenSSL SNI/HTTP/HTTPS/WebSocket 反向代理（IP/CIDR 黑白名单）、LAN IPv4 → 公网 IPv6 端口中继（epoll + splice 零拷贝 TCP 与有状态 UDP）、fw4 nftables DNAT/DNAT66（保持 flowtable 卸载） |
| `luci-proto-wireguard` + `wireguard-tools` + `rpcd-mod-wireguard` | WireGuard 协议支持与工具；`kmod-wireguard` 是 `kmod-zte-fnoffload` 的 NPU 转发硬依赖，因此完整保留 |
| `luci-app-zte-pon` | ZX279133 平台专属：PON 状态、光功率 DDM、OMCI 等 |
| `luci-app-zte-sqm` + `sqm-npu-policy` | NPU 硬件 SQM：PCDN 高上传告警、按 MAC/应用限速或阻断 |
| `luci-app-zte-audit` + `zte-audit` | ZWRT 自研 NPU 协同 L7 行为审计 |
| `luci-app-fwupdate` + `fwupdate` | ZWRT 自研固件更新检测 |
| `mcfast` | ZWRT 自研 eBPF 组播快速转发 |
| `luci-app-zte-ops` + `zte-ops` + 中文包 | ZWRT 自研只读诊断工具：NPU 加速路径诊断、客户端流量台账、脱敏诊断包；无守护进程、不改配置 |
| `luci-app-zte-oc` + 中文包 | ZX279132/ZX279133 NPU/CCI/NPPT 与 1600 MHz CPU OPP 调频（默认 `enabled='0'` 不修改频率；手动开启带 20 秒确认回滚与崩溃循环保护） |
| `luci-app-zte-ip6-mtu` + `zte-ip6-mtu` + 中文包 | IPv6 路径 MTU 手动探测/调整（`status`/`probe`/`apply`，支持 PPPoE 8 字节开销）；默认无探测目标、不自动运行，LuCI 测量确认后才写入 WAN 接口 MTU 并重连，需先在页面或 `/etc/config/zte_ip6_mtu` 配置目标地址 |

### Mesh 组网（ZMesh）

| 插件 | 作用 |
|---|---|
| `luci-app-zmesh` + `zmeshd` + `zmeshd-ir` + `zmesh-ctl` | ZWRT 原 `zte-meshd`/`luci-app-zte-mesh` 更名而来；`CONFIG_ZMESH_BUILD_FULL=y` 全量内置 7 个协议模块（EasyMesh / TP-Link TPDS / ZTE OEM / ZML2 / ZMesh-Ext / OWRT ubus / AiMesh） |
| `zmesh-backhaul` | 可选 802.11s 无线回程辅助脚本；默认 `backhaul_policy='wired'` 不启用，仅在 LuCI 选择无线回程时生效 |
| `prplmesh` + `prplmesh-helper` | 由机型 profile 的 `ZTE_WIFI_MESH_PACKAGES` 带入，配置中显式固定；注意 `95-prplmesh-auto-adopt` 默认自动运行，可能与 ZMesh 主控竞争，必要时手动禁用 |

> `zte-loopd`（LAN 环路检测）在 `master` 中依赖限定为 `@TARGET_zte_zx279133`，G7615/HX5-FM1Pro 使用的 `zx279132` 子目标无法选入，已不在配置中。

> ZWRT 已移除全部内网穿透/异地组网包：`luci-app-zerotier`、`luci-app-natmapt`/`natmapt-notify-script-telegram`、`stuntman-client` 均不再编译，`Scripts/Packages.sh` 中对应拉取条目也已删除。

### 存储与管理

| 插件 | 作用 |
|---|---|
| `luci-app-mini-diskmanager` | 磁盘管理：分区、格式化、挂载（4IceG 上游原版，整仓克隆后由 OpenWrt 扫描到仓库子目录；不能用 `pkg` 模式，同名目录会被删） |
| `automount` + `ntfs3-mount` + `fuse3-utils` | USB 存储自动挂载、NTFS3 与 FUSE 支持 |
| `luci-app-autoreboot` / `luci-app-cpufreq` / `luci-app-uhttpd` / `luci-app-package-manager` | 定时重启、调频、uhttpd 参数、软件包管理 |
| `luci-app-vlmcsd` + `luci-i18n-vlmcsd-zh-cn` + `vlmcsd` | KMS 激活服务（vlmcsd）的 LuCI 界面与主程序，来自 feeds |
| `hostupdater` | 第三方 hosts 订阅源管理（GxxkX/hostupdater）：多源定时抓取、去重合并 `/etc/hosts`，带 LuCI 页面 |
| `luci-app-npu` | 源码树缺失时由 `CustomPackages/` 补入：状态 → NPU 加速页（NPU 与流表统计） |

### 界面、跑分与明确的关闭项

| 项 | 内容 |
|---|---|
| 界面 | `luci-theme-maofan` + `luci-app-maofan` + `maofan-data` + `maofan-stun`（源码来自 `huladabang/luci-theme-maofan`），保留 `luci-theme-bootstrap` 兜底；`design`、`aerowrt`、`argon`、`vantage` 关闭 |
| 跑分 | `coremark`（O3 + 四线程）+ `coremark-firstrun`（首次启动跑一次，结果显示在首页「型号」后） |
| 关闭 | `luci-app-honk`/`honk`、`luci-app-flowproxy`、`dae`、`luci-app-attendedsysupgrade`、`luci-app-wol`、`luci-app-msd_lite`/`msd_lite`、`luci-app-samba4`/`kmod-fs-ksmbd`；已移除 `zerotier`、`natmapt`、`stuntman`、`vantage` 主题与仪表盘 |
| 参数 | `CCACHE=y`、`DEVEL=y`、`TARGET_ROOTFS_INITRAMFS=y`、`TARGET_ROOTFS_INITRAMFS_SEPARATE=y`（同时产出 `squashfs-sysupgrade.bin` 与 `initramfs.itb`） |

### 内核模块

| 类别 | 包 |
|---|---|
| 透明代理 / 卸载 | `kmod-nf-tproxy`、`kmod-nft-tproxy`、`kmod-nf-socket`、`kmod-nft-socket`、`kmod-nfnetlink-queue`、`kmod-nft-queue`、`kmod-nft-fullcone` |
| 诊断 | `kmod-inet-diag`、`kmod-netlink-diag`（`kmod-xdp-sockets-diag` 在 `master` 源码树中不存在，已从配置移除） |
| 队列与调度 | `kmod-sched-core`、`kmod-sched-cake`、`kmod-sched-bpf`、`kmod-tcp-bbr` |
| 虚拟接口 | `kmod-dummy`、`kmod-veth`、`kmod-macvlan` |
| WireGuard 依赖 | `kmod-wireguard`、`kmod-udptunnel4`、`kmod-udptunnel6`、`kmod-crypto-chacha20poly1305`（由 `kmod-wireguard`/`kmod-zte-fnoffload` 依赖带入） |
| USB / 文件系统 | `kmod-usb3`、`kmod-usb-xhci-hcd`、`kmod-usb-storage-extras`、`kmod-usb-ledtrig-usbport`、`kmod-fs-exfat`/`ext4`/`ntfs3`/`vfat`、`kmod-fuse` |

### 系统组件

`default-settings(-chn)`、`bash`、`conntrack`、`coreutils-base64/nohup/stat/timeout`、`curl`、`wget-ssl`、`dnsmasq-full`、`e2fsprogs`、`ethtool-full`、`fdisk`、`lsblk`、`parted`、`mount-utils`、`ip-full`、`ip-bridge`、`iperf3`、`iputils-arping`、`tcpdump`、`sqlite3-cli`、`unzip`、`v2ray-geoip`/`v2ray-geosite`、`yq`、`shellsync`、`luci-compat`、`luci-lib-uqr`、`luci-lua-runtime`、`ucode-mod-lua`/`math`

## 三、RTL9617C（Realtek RTL9617C / 友华 PT1570-R10 4GE）

来源：`Config/GENERAL-RTL9617C.txt` + `Config/HONK.txt`。

### 平台专属（PON / PE / QoS / IPTV）

| 插件 | 作用 |
|---|---|
| `luci-app-rtl9617c-pon` | PON 状态与配置（feed `rtl9617c`） |
| `luci-app-rtl9617c-pe` | 平台工程/调试入口 |
| `luci-app-rtl9617c-qos-v2` + `..._WITH_DPI` | QoS v2，带 DPI 识别；`Patches/rtl9617c/qos-schedule.patch` 在其上扩展分时限速 |
| `luci-app-rtl9617c-iptv-v2` + `..._WITH_OMCPROXY` + `rtl9617c-iptv-msd` + `msd_lite` | IPTV 组播转单播（omcproxy + rtl9617c-iptv-msd；`msd_lite` 由上游 iptv-v2 硬依赖带出） |

### 代理与网络

| 插件 | 作用 |
|---|---|
| `honk` + `luci-app-honk` | eBPF 透明代理；`Config/HONK.txt` 开启内核 BTF/BPF/XDP，`Patches/rtl9617c/honk-builtin.patch` 适配精简的内置模块清单 |
| `luci-app-homeproxy=n`、`sing-box=n` | 显式关闭，避免被 feeds 的 luci 集合依赖重新引入 |
| `luci-app-upnp` | UPnP IGD 端口映射（官方 feeds 版本，`miniupnpd` 同样使用 feeds 原版） |
| `luci-app-natmapt` + `natmapt-notify-script-telegram` | 内网穿透与 Telegram 端口通知（在 LuCI「网络 → natmap → Notify Scripts」勾选 EnNotify 并选 `Telegram`，Tokens 填 `TOKEN=<机器人token>` 与 `CHAT_ID=<会话ID>`） |
| `luci-app-wol` | 网络唤醒（官方 feeds 版本） |
| `luci-app-lumen` / `luci-app-zerotier` / `luci-proto-wireguard` + `wireguard-tools` | DDNS+反代网关、异地组网、WireGuard |
| `luci-app-uhttpd` / `luci-app-autoreboot` | Web 服务器参数、定时重启 |

### 存储、内核与工具

| 类别 | 内容 |
|---|---|
| 存储 | `luci-app-diskman`（sbwml）、`automount`、`parted`、`fdisk`、`lsblk`、`e2fsprogs`、`mount-utils`、`kmod-usb3`、`kmod-usb-xhci-hcd`、`kmod-usb-storage-extras`、`kmod-fs-ntfs`、`kmod-usb-ledtrig-usbport` |
| 内核 | `kmod-nft-tproxy`、`kmod-nft-socket`、`kmod-inet-diag`、`kmod-netlink-diag`、`kmod-tun`、`kmod-tcp-bbr`、`kmod-sched-core`、`kmod-sched-cake`、`kmod-crypto-aead`/`chacha20poly1305`/`manager`/`null`、`rpcd-mod-wireguard` |
| 工具 | `bash`、`coreutils-timeout`/`nohup`、`curl`、`jq`、`yq`、`htop`、`iperf3`、`smartmontools`、`usbutils`、`pciutils`、`ethtool`、`ucode-mod-math`、`luci-app-vlmcsd` + `luci-i18n-vlmcsd-zh-cn`（KMS 激活） |
| 跑分 | `autocore`、`coremark`（四线程）、`coremark-firstrun` |
| 关闭 | `luci-app-attendedsysupgrade`、`luci-app-samba4`/`kmod-fs-ksmbd`、`kmod-sound-core`、`kmod-usb-audio`、`luci-app-cpufreq`、`luci-app-omcproxy`（改用 `omcproxy` 本体）、`luci-app-msd_lite`（后端 `msd_lite` 随 IPTV v2 依赖启用）、`stuntman-client` |

发布前由 `Scripts/RTL9617C.sh verify` + `tests/rtl9617c/verify.sh` 校验：AutoCore、BTF、Wi-Fi/WFO/DPI 模块、插件清单、分时限速规则、`sha256sums` 与 ITB 设备名。

## 四、Packages.sh 的克隆范围

`Scripts/Packages.sh` 只保留两个平台需要的上游条目，**克隆只是放入 `./package`，是否编译由对应平台 config 的 `CONFIG_PACKAGE_xxx=y` 决定**，没有任何「克隆备用」的条目：

| 条目 | 仓库 | 提供的包 | 使用平台 |
|---|---|---|---|
| maofan | `huladabang/luci-theme-maofan` | `luci-theme-maofan`、`luci-app-maofan`、`maofan-data`、`maofan-stun` | 两个（ZWRT 默认启用） |
| honk | `kenzok8/openwrt-honk` | `honk`、`luci-app-honk` | RTL9617C |
| luci-app-mini-diskmanager | `4IceG/luci-app-mini-diskmanager` | `luci-app-mini-diskmanager` | ZWRT |
| diskman | `sbwml/luci-app-diskman` | `luci-app-diskman` | RTL9617C |
| luci-app-lumen | `fxfall/ZWRT`（`pkg` 模式） | `luci-app-lumen` | 两个（源码树自带时跳过） |
| hostupdater | `GxxkX/hostupdater` | `hostupdater` | ZWRT |

主题（argon/aurora/fluent/footstrap/kucat/shadcn）、openclash、mosdns、qbittorrent、openlist2、quickfile、sirpdboy 与 LianXia233 系列、easytier、qmodem、tailscale 等条目**已删除**，随归档分支一起消失；需要时用下一节的 `PACKAGE` 参数临时追加 feeds 里已有的包。

`CustomPackages/` 另外保留了一个**不默认编译**的本地包：`luci-app-3proxy`（3proxy 的 LuCI 界面，`DEPENDS:=+luci-base +rpcd +3proxy`，`3proxy` / `stunnel` 都在 feeds 里）。当前两个平台都没选它，需要 HTTP 代理 / SOCKS5 over TLS 入站时，用 `PACKAGE` 输入 `CONFIG_PACKAGE_luci-app-3proxy=y` 和 `CONFIG_PACKAGE_3proxy=y` 即可，不必改脚本。

> 本项目不再克隆 `VIKINGYFY/packages`：`miniupnpd`、`sing-box`、`luci-app-homeproxy`、`luci-app-upnp`、`luci-app-wol` 一律使用官方 feeds 原版；磁盘管理各用平台对应的上游仓库（ZWRT 用 4IceG 的 `luci-app-mini-diskmanager`，RTL9617C 用 sbwml 的 `luci-app-diskman`）。

## 五、如何临时增减插件

手动触发工作流（`workflow_dispatch`）时，在 **PACKAGE** 输入框填写
（多个用 `\n` 分隔，`Settings.sh` 会追加进 `.config`；包必须已在源码树或 feeds 中）：

```
CONFIG_PACKAGE_luci-app-sqm=y
CONFIG_PACKAGE_luci-app-ddns=y
```

或新建 `Config/PRIVATE.txt`（`Settings.sh` 自动合并，当前不存在），
用于本地长期私有配置，不必写入平台通用配置。

## 六、当前会运行的编译任务

`Auto-Clean` 每周一北京时间 5:21（UTC 周日 21:21）运行，清理旧 Release 后，
通过 `workflow_run` 依次触发以下工作流：

| 工作流 | 平台配置 | 源码 |
|---|---|---|
| ZWRT-ALL | ZWRT-ZX279132（G7615）、ZWRT-ZX279132-HX5-FM1Pro（HX5-FM1Pro），共用 `GENERAL-ZWRT`，合并发布为一个 Release | `fxfall/ZWRT` 分支 `master` |
| RTL9617C-ALL | RTL9617C-PT1570R10-4GE | `crysister/rtl9617c-immortalwrt` 分支 `master` |

`Auto-Clean` 只保留最近 1 个 Release（`releases_keep_latest: 1`），被删版本对应的
Tag 一并删除；由于现在每周只编译一次，保留上一版可避免当周编译失败时整周无固件可用。

`Cache-Clean` 每月 1 日 UTC 20:00（北京时间 2 日 4 点）清理全部构建缓存，频率低于周构建，
使周编译能复用上次的 ccache；配合 `WRT-CORE` 的 `cache-rollover` 分代清理控制缓存体积。

两个平台工作流提供 `TEST` 输入，用于发版前只生成 `.config`、不编译固件。

所有配置共用默认参数：

| 参数 | 值 |
|---|---|
| 登录地址 | 全局 `192.168.6.1`（`Scripts/Settings.sh` 顶部 `WRT_IP` 固定，覆盖工作流输入） |
| 主机名 | ZWRT-ALL 为 `ZWRT`；RTL9617C-ALL 为 `PT1570-R10` |
| 主题 | 全局 `maofan`（`Scripts/Settings.sh` 顶部 `WRT_THEME` 固定，覆盖工作流输入；ZWRT 同时保留 `luci-theme-bootstrap` 兜底） |
| 无线（ZWRT） | SSID `ZWRT`，密码 `12345678`（G7615 当前 DTS 禁用 Wi-Fi，HX5-FM1Pro 支持 Wi-Fi） |
| 编译产物 | ZWRT 同时产出 G7615 与 HX5-FM1Pro 的 `squashfs-sysupgrade.bin` + `initramfs.itb`，合并为一个 Release（共 10 个文件）；RTL9617C 产出 `squashfs-sysupgrade.itb` + `initramfs-recovery.itb` |
