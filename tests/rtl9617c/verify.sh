#!/bin/bash
set -euo pipefail
tree=$PWD
staging_dir/hostpkg/bin/ucode -L "$PWD/feeds/rtl9617c/luci-app-rtl9617c-qos-v2/root/usr/share/ucode/rtl9617c" "$GITHUB_WORKSPACE/tests/rtl9617c/test.uc"
r=$(echo build_dir/target-*/root-rtl9617c)
test -x "$r/usr/bin/honk-core"
test -x "$r/sbin/cpuinfo"
test -x "$r/bin/coremark"
test -x "$r/etc/uci-defaults/zz-coremark-firstrun"
cmp package/openwrt-honk/honk/files/control.sh "$r/usr/share/honk/control.sh"
cmp feeds/rtl9617c/luci-app-rtl9617c-qos-v2/root/etc/init.d/rtl9617c-qos-v2 "$r/etc/init.d/rtl9617c-qos-v2"
js="$r/www/luci-static/resources/view/status/include/10_system.js"
if grep -q pt1570Status "$js"; then exit 1; fi
grep -q getCPUInfo "$js"
grep -q '#rtl9617c-qos-v2-daily' "$r/etc/init.d/rtl9617c-qos-v2"
if grep -q 'procd_open_instance daily_rates' "$r/etc/init.d/rtl9617c-qos-v2"; then exit 1; fi
for f in etc/init.d/rtl9617c-qos-v2 usr/share/ucode/rtl9617c/qos_v2_hw.uc www/luci-static/resources/view/rtl9617c-qos-v2/hosts.js; do grep -q daily_rates "$r/$f"; done
readelf -SW build_dir/target-*/linux-rtl*/linux-6*/vmlinux.unstripped | grep ' .BTF '
cd bin/targets/rtl9617c/generic
sha256sum -c sha256sums
"$tree/staging_dir/host/bin/fwtool" -i /dev/stdout *sysupgrade.itb | grep -F 'youhua,pt1570-r10-4ge'
for pkg in kmod-rtw89-8852ce kmod-rtw89-8192xbe kmod-rtl9617c-wfo kmod-rtl9617c-dpi autocore coremark coremark-firstrun honk luci-app-honk omcproxy rtl9617c-iptv-msd luci-app-rtl9617c-{pon,qos-v2,iptv-v2,pe} kmod-sched-bpf; do grep "^$pkg " *.manifest; done
if grep -E '^(luci-app-(homeproxy|cpufreq|omcproxy|msd_lite)|sing-box|msd_lite) ' *.manifest; then exit 1; fi
