#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

FEEDS_PATH="./feeds"
PACKAGE_PATH="./package"

#修补命令统一入口：FIX <名称> <守卫目录> <命令...>
#守卫目录不存在时直接跳过，保证在 bash -e 下不中断
FIX() {
	local NAME=$1
	local GUARD=$2
	shift 2

	[ -d "$GUARD" ] || [ -f "$GUARD" ] || return 0

	echo " "
	if "$@"; then
		echo "$NAME has been fixed!"
	else
		echo "$NAME fix failed; continuing!"
	fi
}

#关闭GnuTLS的TPM2自动探测，避免引入未声明的TSS2依赖（上游 66760ee）
GNUTLS_FILE="$FEEDS_PATH/packages/libs/gnutls/Makefile"
FIX "gnutls" "$GNUTLS_FILE" sed -i '/package.mk/a CONFIGURE_ARGS += --without-tpm2' "$GNUTLS_FILE"

#修复vantage表单说明宽度限制（anothaDev/luci-theme-vantage#51）
FIX "theme-vantage" "$PACKAGE_PATH/luci-theme-vantage" sed -i \
	-e '/^\.cbi-map-descr {/,/^}/ { /max-width: 76ch;/d; }' \
	-e 's/^\(\.cbi-section-descr { \)max-width: 80ch; /\1/' \
	-e '/^\.cbi-value-description {/,/^}/ { /max-width: 70ch;/d; }' \
	"$PACKAGE_PATH/luci-theme-vantage/luci-theme-vantage/htdocs/luci-static/vantage/vantage.css"

#修改vantage进度条标签字体（anothaDev/luci-theme-vantage#52）
FIX "theme-vantage" "$PACKAGE_PATH/luci-theme-vantage" sed -i \
	-e '/^\/\* progress bars: thin track/,$ { /^\.cbi-progressbar::before {/,/^}/ { s/^[[:space:]]*font: 500 var(--fs-micro)\/1\.2 var(--mono);/\tfont: inherit; line-height: normal;/; } }' \
	"$PACKAGE_PATH/luci-theme-vantage/luci-theme-vantage/htdocs/luci-static/vantage/vantage.css"

#修改natmapt菜单位置
FIX "natmapt" "$PACKAGE_PATH/luci-app-natmapt" sed -i "s/network/services/g" \
	"$PACKAGE_PATH/luci-app-natmapt/root/usr/share/luci/menu.d/luci-app-natmap.json"

# ZCAM 占用统计（DIAG_SUMMARY 中的 zcam=%u/%u）已由上游 ZWRT next 的 737 补丁自带，
# 原 998-net-zx279133-diag-summary-zcam.patch 与 737 重复会导致 hunk 冲突，故已移除。

# 为 ZTE Linux 7.3 内核启用 NF_CONNTRACK_CHAIN_EVENTS，避免 ctnetlink 独占事件槽位导致 nft_fullcone 主动 GC 失效
ZTE_CHAIN_PATCH="${GITHUB_WORKSPACE:-$HOME/github/OpenWRT-CI}/Patches/zte/952-net-conntrack-events-support-multiple-registrant.patch"
if [ -d "./target/linux/zte/patches-7.3" ] && [ -f "$ZTE_CHAIN_PATCH" ]; then
	cp -f "$ZTE_CHAIN_PATCH" ./target/linux/zte/patches-7.3/
	ZTE_KCFG="./target/linux/zte/zx279133/config-7.3"
	if [ -f "$ZTE_KCFG" ] && ! grep -q "^CONFIG_NF_CONNTRACK_CHAIN_EVENTS=" "$ZTE_KCFG"; then
		sed -i "/^CONFIG_NF_CONNTRACK_EVENTS=y$/a CONFIG_NF_CONNTRACK_CHAIN_EVENTS=y" "$ZTE_KCFG"
	fi
	echo "zte nf_conntrack_chain_events patch applied!"
fi
