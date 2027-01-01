# 项目规则

## 修改代码前先同步远端

- 动手修改任何文件前，先 `git fetch origin` 并确认本地与 `origin/main` 一致；落后则 `git pull --rebase`，有冲突先解决再改。
- 提交推送前再次 fetch 确认远端没有新提交；推送被拒（fetch first）时先 rebase 整合远端变更再推，禁止 `--force`。
- 本仓库每周一有定时构建（北京时间 5:21，UTC 周日 21:21），任何推送都会影响下一轮编译，推送前确认改动意图明确、提交信息写清原因。

## 编译前同步源码

- 每次编译前先更新代码；如果编译所用的源码仓库是上游 fork，先同步上游再编译，避免用陈旧快照。

## 环境备注

- 本机 `/etc/ssh` 配置属主异常（`nobody:nogroup`，因根分区只读镜像打包时 uid 映射丢失；根分区 ro，`chown` 无法修复，勿尝试），直接 push/fetch 会报 `Bad owner or permissions on /etc/ssh/ssh_config.d/20-systemd-ssh-proxy.conf`；统一使用 `GIT_SSH_COMMAND='ssh -F ~/.ssh/config' git fetch/push ...` 绕过系统级 ssh 配置。

## 项目决策（勿随上游漂移）

- **本仓库是独立项目，不是 `VIKINGYFY/OpenWRT-CI` 的 fork，也不再同步上游。** 不要添加 `upstream` 远程、不要整仓 merge 或 cherry-pick 上游提交；需要借鉴某个改动时手抄并按本项目两个平台重新验证。
- 每周只编译两个平台：ZWRT-ALL（ZTE ZX279132/ZX279133，`fxfall/ZWRT` `master`，原 `next` 分支已由上游移除）与 RTL9617C-ALL（友华 PT1570-R10 4GE，`crysister/rtl9617c-immortalwrt` `master`）。IPQ60XX/IPQ807X、Airoha AN7581/AN7583 以及 IPQ53XX/IPQ95XX/MediaTek/Rockchip/X86 已归档到 `archive/ipq-ponwrt` 分支，**不要在 main 上恢复这些工作流或配置**；确需恢复时按该分支 `ARCHIVE.md` 说明整组取回。
- `fxfall/ZWRT` 的 `master` 将 ZX279132 与 ZX279133 拆分为两个独立子目标：G7615 与 HX5-FM1Pro 必须使用 `CONFIG_TARGET_zte_zx279132=y`，切错会默认编成 `zte_zxslc-sr1010`。`zte-loopd` 在 `master` 中依赖限定 `@TARGET_zte_zx279133`，`zx279132` 子目标无法选入（配置中仅保留注释说明）；`kmod-xdp-sockets-diag` 在 `master` 源码树不存在，不要写进 ZWRT 配置。
- 一个平台一份通用配置，互不混用：ZWRT 用 `Config/GENERAL-ZWRT.txt`，RTL9617C 用 `Config/GENERAL-RTL9617C.txt`，由各工作流的 `WRT_GENERAL_FILE` 指定（该输入为必填，`WRT-CORE` 不再有默认值）。RTL9617C 额外追加 `Config/HONK.txt`（`honk` + 内核 `DEBUG_INFO_BTF`/`BPF_EVENTS`/`XDP_SOCKETS`）；ZWRT 用源码树自带的 `luci-app-prism` 作代理，`honk` 在 ZWRT 配置里显式关闭。
- RTL9617C（`RTL9617C-PT1570R10-4GE`）必须保持**单机型单 profile**（勿开 `TARGET_MULTI_PROFILE` / `TARGET_PER_DEVICE_ROOTFS`），否则 `wpad-mbedtls`、`kmod-rtw89-*`、`kmod-rtl9617c-wfo` 会保持 `=m` 不打进 rootfs；`Scripts/RTL9617C.sh config` 会拦截。
- **插件来源只用官方 feeds 或项目上游原版**：`Scripts/Packages.sh` 里禁止再引入个人聚合仓库（如 `VIKINGYFY/packages`），也**不要保留「克隆备用」的条目**——目前只留 vantage、honk、mini-diskmanager、diskman、lumen、natmapt/stuntman 这几条，每个条目至少被一个平台选中；脚本两个平台都会克隆，未选中平台由 config 显式关闭，克隆不等于编译。磁盘管理 ZWRT 用 4IceG 原版 `luci-app-mini-diskmanager`（整仓克隆、包在仓库子目录里，不能用 `pkg` 模式，同名目录会被 `rm -rf` 一起删掉），RTL9617C 用 sbwml 的 `luci-app-diskman`；`luci-app-upnp`、`luci-app-wol`、`luci-app-vlmcsd`、`miniupnpd`、`sing-box` 一律走 feeds 自带版本。临时插件用工作流的 `PACKAGE` 输入追加，不要为此改脚本。
- 默认主题使用 vantage：`luci-theme-vantage` + `luci-app-vantage`（网络仪表盘）；`Settings.sh` 的主题配套应用行保留（`luci-app-vantage-config` 不存在，defconfig 自动忽略），ZWRT 保留 `luci-theme-bootstrap` 兜底。
- Release 页「源码/分支/提交」必须展示实际 clone 编译的源码（WRT-CORE 从真实 clone 取值，勿改回硬编码）。
- `Auto-Clean` 保留最近 1 个 Release（`releases_keep_latest: 1`），构建失败时仍有上一版可用；`Cache-Clean` 为每月 1 日（UTC 20:00）清理缓存，不要改回每周，否则每次周构建都会是冷编译。
- `CustomPackages/` 里 `luci-app-npu`、`coremark-firstrun` 随配置启用；`luci-app-3proxy` 是**保留备用**（两个平台都不选，依赖 feeds 的 `3proxy`，需要 HTTP/SOCKS5 入站时用 `PACKAGE` 启用），不要因为「当前没编译」就删掉。
- `LICENSE` 里的上游署名（VIKINGYFY）是 MIT 要求，保留；新增文件按需写 `Copyright (C) 2026 zhoufla`。

## 隐私（公开仓库）

- 本仓库是 public：文档、配置、脚本与提交信息里禁止写入真实公网 IPv4/IPv6、自建 DDNS 域名、家庭/办公内网地址、账号密码、密钥与订阅地址；示例一律用文档保留地址段 `203.0.113.0/24`、`2001:db8::/32` 与 `example.com`。
- 本机私有信息写 `Config/PRIVATE.txt`（已在 `.gitignore` 忽略），不要提交；提交前用 `grep` 自查本次改动，历史用 `git log -p --all | grep -E '<真实值>'` 复核。
