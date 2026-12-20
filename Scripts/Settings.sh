#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

# 默认 LAN IP 固定为 192.168.6.1（覆盖工作流 WRT_IP）
WRT_IP="192.168.6.1"
# 默认主题固定为 maofan（覆盖工作流 WRT_THEME）
WRT_THEME="maofan"

#移除luci-app-attendedsysupgrade
find ./feeds/luci/collections/ -type f -name "Makefile" -exec sed -i "/attendedsysupgrade/d" {} +
#修改默认主题
find ./feeds/luci/collections/ -type f -name "Makefile" -exec sed -i "s/luci-theme-bootstrap/luci-theme-$WRT_THEME/g" {} +
#修改immortalwrt.lan关联IP
find ./feeds/luci/modules/luci-mod-system/ -type f -name "flash.js" -exec sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" {} +
#添加编译日期标识
find ./feeds/luci/modules/luci-mod-status/ -type f -name "10_system.js" -exec sed -i "s/(\(luciversion || ''\))/(\1) + (' \/ $WRT_MARK-$WRT_DATE')/g" {} +

#修改默认WIFI账号密码
WIFI_UC="./package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc"
ROUTER_TOOL="./package/emortal/luci-app-router-tool/root/etc/config/router-tool"
for file in "$ROUTER_TOOL" "$WIFI_UC"; do
	[ -f "$file" ] && sed -i "s/ssid '.*'/ssid '$WRT_SSID'/g; s/key '.*'/key '$WRT_WORD'/g" "$file"
done

CFG_FILE="./package/base-files/files/bin/config_generate"
#修改默认IP地址
sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" $CFG_FILE
#修改默认主机名
sed -i "s/hostname='.*'/hostname='$WRT_NAME'/g" $CFG_FILE

#配置文件修改
echo "CONFIG_PACKAGE_luci=y" >> ./.config
echo "CONFIG_LUCI_LANG_zh_Hans=y" >> ./.config
echo "CONFIG_PACKAGE_luci-theme-$WRT_THEME=y" >> ./.config
#主题配套应用（vantage 有 luci-app-vantage 仪表盘；luci-app-vantage-config 不存在时 defconfig 自动忽略）
echo "CONFIG_PACKAGE_luci-app-$WRT_THEME=y" >> ./.config
echo "CONFIG_PACKAGE_luci-app-$WRT_THEME-config=y" >> ./.config

# MaoFan 主题套件：数据后端与 STUN 探测组件 + 首次启动默认启用该主题
if [ "$WRT_THEME" = "maofan" ]; then
	echo "CONFIG_PACKAGE_maofan-data=y" >> ./.config
	echo "CONFIG_PACKAGE_maofan-stun=y" >> ./.config
	mkdir -p ./files/etc/uci-defaults
	cat <<'MAOFAN_THEME_EOF' > ./files/etc/uci-defaults/99-luci-theme-maofan
#!/bin/sh
uci -q set luci.main.mediaurlbase='/luci-static/maofan'
uci commit luci
exit 0
MAOFAN_THEME_EOF
	chmod 0755 ./files/etc/uci-defaults/99-luci-theme-maofan
fi

#引入私有扩展配置
if [ -f "$GITHUB_WORKSPACE/Config/PRIVATE.txt" ]; then
	echo "Applying private configurations from PRIVATE.txt..."
	cat $GITHUB_WORKSPACE/Config/PRIVATE.txt >> ./.config
fi

#手动调整的插件
if [ -n "$WRT_PACKAGE" ]; then
	echo -e "$WRT_PACKAGE" >> ./.config
fi

#通用 conntrack 超时调优（参考爱快连接设置，对所有编译机型生效）
#使用 99-zz- 前缀保证晚于各平台自带 11-/12-/99-pcdn-* sysctl 配置生效
mkdir -p ./files/etc/sysctl.d
cat <<'SYSCTL_EOF' > ./files/etc/sysctl.d/99-zz-ikuai-conntrack.conf
# iKuai-style conntrack timeouts (all targets)
net.netfilter.nf_conntrack_tcp_timeout_syn_sent=5
net.netfilter.nf_conntrack_tcp_timeout_syn_recv=5
net.netfilter.nf_conntrack_tcp_timeout_established=1800
net.netfilter.nf_conntrack_tcp_timeout_fin_wait=10
net.netfilter.nf_conntrack_tcp_timeout_close_wait=10
net.netfilter.nf_conntrack_tcp_timeout_last_ack=10
net.netfilter.nf_conntrack_tcp_timeout_time_wait=10
net.netfilter.nf_conntrack_tcp_timeout_close=5
net.netfilter.nf_conntrack_udp_timeout=10
net.netfilter.nf_conntrack_udp_timeout_stream=60
SYSCTL_EOF

#ZWRT（ZX279133）PCDN 硬件卸载专项调优（与 99-zz-ikuai-conntrack.conf 零键重叠）
if [[ "${WRT_CONFIG^^}" == ZWRT-* ]]; then
	cat <<'ZWRT_SYSCTL_EOF' > ./files/etc/sysctl.d/99-zz-zwrt-pcdn.conf
# ZWRT (ZX279133) PCDN hardware offload tuning
# 注意: nf_flowtable_udp_timeout 必须 <= nf_conntrack_udp_timeout_stream (60)
net.netfilter.nf_conntrack_acct=0
net.netfilter.nf_flowtable_udp_timeout=30
ZWRT_SYSCTL_EOF

	# IPTV 方案2：保留 zte-iptv-omcproxy，单播转 HTTP 由 rtp2httpd 负责；默认禁用 zte-iptv-msd（luci-app-zte-iptv 依赖仍需编入）
	mkdir -p ./files/etc/uci-defaults
	cat <<'IPTV_MSD_OFF_EOF' > ./files/etc/uci-defaults/98-zte-iptv-msd-off
#!/bin/sh
# 方案2：禁用 zte-iptv-msd 单播服务，由 rtp2httpd 接管（保留 omcproxy 与 luci-app-zte-iptv 专网配置）
uci -q set zte_msd.main.enabled='0'
uci -q commit zte_msd
[ -x /etc/init.d/zte-iptv-msd ] && /etc/init.d/zte-iptv-msd disable >/dev/null 2>&1
exit 0
IPTV_MSD_OFF_EOF
	chmod 0755 ./files/etc/uci-defaults/98-zte-iptv-msd-off
fi
