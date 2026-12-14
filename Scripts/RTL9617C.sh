#!/usr/bin/env bash
set -euo pipefail
ci=${GITHUB_WORKSPACE:?}
q=feeds/rtl9617c/luci-app-rtl9617c-qos-v2
h=package/openwrt-honk
apply_patch() {
 local dir=$1 patch="$ci/Patches/rtl9617c/$2.patch"
 test -s "$patch"
 git -C "$dir" rev-parse HEAD
 if git -C "$dir" apply --reverse --check "$patch" 2>/dev/null; then
  echo "$2 already applied"
 else
  git -C "$dir" apply "$patch"
  echo "$2 applied"
 fi
}
case "$1" in
 patch)
  apply_patch "$q" qos-schedule
  apply_patch "$h" honk-builtin
  sh -n "$q/root/etc/init.d/rtl9617c-qos-v2"
  sh -n "$h/honk/files/control.sh"
  ;;
 config)
  for symbol in TARGET_rtl9617c_generic_DEVICE_youhua_pt1570_r10_4ge KERNEL_DEBUG_INFO_BTF KERNEL_BPF_EVENTS KERNEL_XDP_SOCKETS PACKAGE_autocore PACKAGE_coremark PACKAGE_coremark-firstrun PACKAGE_honk PACKAGE_luci-app-honk PACKAGE_omcproxy PACKAGE_rtl9617c-iptv-msd PACKAGE_luci-app-rtl9617c-qos-v2_WITH_DPI PACKAGE_luci-app-rtl9617c-iptv-v2_WITH_OMCPROXY; do
   grep -qx "CONFIG_$symbol=y" .config || { echo "Missing $symbol"; exit 1; }
  done
  if grep -Eq '^CONFIG_(TARGET_MULTI_PROFILE|PACKAGE_(luci-app-(homeproxy|cpufreq|omcproxy|msd_lite|wolultra|diskmanager)|sing-box|msd_lite|stuntman-client))=y' .config; then
   echo "Unexpected profile or package"; exit 1
  fi
  ;;
 verify)
  bash "$ci/tests/rtl9617c/verify.sh"
  ;;
 *) exit 2 ;;
esac
