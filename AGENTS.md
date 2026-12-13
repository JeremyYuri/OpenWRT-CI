# 项目规则

## 修改代码前先同步远端

- 动手修改任何文件前，先 `git fetch origin` 并确认本地与 `origin/main` 一致；落后则 `git pull --rebase`，有冲突先解决再改。
- 提交推送前再次 fetch 确认远端没有新提交；推送被拒（fetch first）时先 rebase 整合远端变更再推，禁止 `--force`。
- 本仓库每周一有定时构建（北京时间 5:21，UTC 周日 21:21），任何推送都会影响下一轮编译，推送前确认改动意图明确、提交信息写清原因。

## 环境备注

- 本机 `/etc/ssh` 配置属主异常（`nobody:nogroup`，因根分区只读镜像打包时 uid 映射丢失；根分区 ro，`chown` 无法修复，勿尝试），直接 push/fetch 会报 `Bad owner or permissions on /etc/ssh/ssh_config.d/20-systemd-ssh-proxy.conf`；统一使用 `GIT_SSH_COMMAND='ssh -F ~/.ssh/config' git fetch/push ...` 绕过系统级 ssh 配置。

## 项目决策（勿随上游漂移）

- 每周编译仅保留：QCA-ALL（IPQ60XX、IPQ807X，`VIKINGYFY/immortalwrt` `owrt`）、LIBWRT-ALL（IPQ60XX、IPQ807X，`LiBwrt/LibWrt` `25.12-nss`，NSS 加速版）、PONWRT-ALL（AIROHA AN7581/AN7583，`zhoufla/ponwrt` `master`）、ZWRT-ALL（ZTE ZX279133，`fxfall/ZWRT` `next`，即 ZWRT Next v3.0 测试分支，未来取代 `master`）与 RTL9617C-ALL（友华 PT1570-R10 4GE，`crysister/rtl9617c-immortalwrt` `master`）；其余平台（IPQ53XX、IPQ95XX、MediaTek、Rockchip、X86）不编。
- LIBWRT-ALL 与 QCA-ALL 是**同平台双源码**：插件集共用 `Config/GENERAL.txt`，平台差异只放在 `Config/LIBWRT.txt`（`WRT_EXTRA_CONFIG` 追加），不要复制整份通用配置。
- `QCA-ALL` 的 `IPQ60XX-*`（`VIKINGYFY/immortalwrt` `owrt`）通过 `WRT_EXTRA_CONFIG: IPQ60XX-HONK` 覆盖为 `honk` + 内核内置 BTF，并由 `Scripts/Settings.sh` 将 JDCloud `KERNEL_SIZE` 扩至 `12288k`（12M）；刷机前设备需具备 12M GPT 分区表。`ZWRT-ALL` 同样使用 `honk` + 内置 BTF；`IPQ807X` / `LIBWRT-ALL` 维持 `homeproxy`，RTL9617C 使用 `honk`，`PONWRT-ALL` 维持 `nikki`。RTL9617C（`RTL9617C-PT1570R10-4GE`）必须保持单机型单 profile（勿开 `TARGET_MULTI_PROFILE`），否则 `wpad-mbedtls`、`kmod-rtw89-*`、`kmod-rtl9617c-wfo` 会保持 `=m` 不打进 rootfs。
- LibWrt 没有 `fullconenat-sonic`，全锥 NAT 改用其自带的 firewall4 fullcone 补丁（`kmod-nft-fullcone` + `defaults.fullcone`），不要尝试把 VIKINGYFY 的包塞进 LibWrt。
- AIROHA 平台固件统一由 PONWRT-ALL 用 zhoufla/ponwrt 源码发布，不采用上游 VIKINGYFY 源码的 AIROHA 构建（`AIROHA-ALL.yml`），避免同源重复编译。
- 默认主题使用上游同款 vantage：`luci-theme-vantage` + `luci-app-vantage`（网络仪表盘）；`Settings.sh` 的主题配套应用行保留（`luci-app-vantage-config` 不存在，defconfig 自动忽略），ZWRT 保留 `luci-theme-bootstrap` 兜底。
- Release 页「源码/分支/提交」必须展示实际 clone 编译的源码（WRT-CORE 从真实 clone 取值，勿改回硬编码）。
- `Auto-Clean` 保留最近 1 个 Release（`releases_keep_latest: 1`），构建失败时仍有上一版可用；`Cache-Clean` 为每月 1 日（UTC 20:00）清理缓存，不要改回每周，否则每次周构建都会是冷编译。
- 停编平台的 `Config/*.txt` 保留，供 WRT-TEST 手动校验，不删除。
- 同步上游 VIKINGYFY/OpenWRT-CI 时按需 cherry-pick / 手动合并，不整仓 merge，避免带回已删除的工作流与不需要的平台。
