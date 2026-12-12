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

#修改argon主题字体和颜色
FIX "theme-argon" "$PACKAGE_PATH/luci-theme-argon" sed -i \
	"s/primary '.*'/primary '#31a1a1'/g; s/'0.2'/'0.5'/g; s/'none'/'bing'/g; s/'600'/'normal'/g" \
	"$PACKAGE_PATH/luci-theme-argon/luci-app-argon-config/root/etc/config/argon"

#修改aurora菜单式样
FIX "theme-aurora" "$PACKAGE_PATH/luci-app-aurora-config" find \
	"$PACKAGE_PATH/luci-app-aurora-config/root/usr/share/aurora/" -type f -name '*.template' -exec sed -i \
	"s/nav_type '.*'/nav_type 'dropdown'/g; s/struct_radius_base '.*'/struct_radius_base '0.125rem'/g" {} +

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

#预置 nikki 的 GeoIP/GeoSite 软链到 v2ray-geodata，避免冷启动直连 GitHub 拉取超时
NIKKI_MAKEFILE="$PACKAGE_PATH/OpenWrt-nikki/nikki/Makefile"
if [ -f "$NIKKI_MAKEFILE" ] && ! grep -q 'GeoIP.dat' "$NIKKI_MAKEFILE"; then
	FIX "nikki-geodata" "$NIKKI_MAKEFILE" sh -c '
		awk '"'"'{ print } /\$\(INSTALL_DIR\) \$\(1\)\/etc\/nikki\/run\/providers\/proxy/ { print "\t$(LN) /usr/share/v2ray/geoip.dat $(1)/etc/nikki/run/GeoIP.dat"; print "\t$(LN) /usr/share/v2ray/geosite.dat $(1)/etc/nikki/run/GeoSite.dat" }'"'"' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
	' _ "$NIKKI_MAKEFILE"
fi
#修复 ZWRT flow_offload_work_handler 在 FLOW_CLS_DESTROY 后 0 延迟重调度 gc_work 导致的 PCDN 单核空转
ZTE_PATCH_DIR="./target/linux/zte/patches-7.3"
ZTE_GC_PATCH="${GITHUB_WORKSPACE:-}/Patches/zte/999-netfilter-flowtable-no-gc-storm.patch"
if [[ "${WRT_CONFIG^^}" == ZWRT-* ]] && [ -d "$ZTE_PATCH_DIR" ] && [ -f "$ZTE_GC_PATCH" ]; then
	if grep -q 'if (kick_gc && !nf_flowtable_closing(flowtable))' "$ZTE_PATCH_DIR"/317-netfilter-flowtable-sqm-learn.patch 2>/dev/null; then
		FIX "zte-flowtable-no-gc-storm" "$ZTE_PATCH_DIR" cp -f "$ZTE_GC_PATCH" "$ZTE_PATCH_DIR/"
	else
		rm -f "$ZTE_PATCH_DIR/999-netfilter-flowtable-no-gc-storm.patch"
		echo "zte-flowtable-no-gc-storm: upstream already fixed, skipped!"
	fi
fi

#在 fnoffload DIAG_SUMMARY 中直接输出 O(1) 位图统计的 zcam=%u/%u，避免 LuCI 轮询时全表遍历 zx279133-flows-*
ZTE_ZCAM_PATCH="${GITHUB_WORKSPACE:-}/Patches/zte/998-net-zx279133-diag-summary-zcam.patch"
if [[ "${WRT_CONFIG^^}" == ZWRT-* ]] && [ -d "$ZTE_PATCH_DIR" ] && [ -f "$ZTE_ZCAM_PATCH" ]; then
	if ! grep -q 'full_zcam=%u zcam=%u/%u' "$ZTE_PATCH_DIR"/320-net-zx279133-npu-interfaces.patch 2>/dev/null; then
		FIX "zte-diag-summary-zcam" "$ZTE_PATCH_DIR" cp -f "$ZTE_ZCAM_PATCH" "$ZTE_PATCH_DIR/"
	else
		rm -f "$ZTE_PATCH_DIR/998-net-zx279133-diag-summary-zcam.patch"
		echo "zte-diag-summary-zcam: upstream already fixed, skipped!"
	fi
fi
