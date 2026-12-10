#!/bin/sh
# luci-app-npu: ZX279133 NPPT hardware-offload status page for LuCI.
#
# Pure interpreted code (JS view + ucode RPC provider + shell helper):
# nothing is compiled, so this package can also be installed without
# rebuilding firmware. See install.sh for that path.

include $(TOPDIR)/rules.mk

LUCI_TITLE:=ZX279133 NPU hardware offload status
LUCI_DESCRIPTION:=Shows the NPPT flow table occupancy (IKEY / ZCAM / DDR), \
	offloaded session counters and conntrack usage on one page.
LUCI_DEPENDS:=+luci-base
LUCI_PKGARCH:=all

PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_MAINTAINER:=zhoufl <zhoufl@localhost>
PKG_LICENSE:=GPL-2.0-only

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
$(eval $(call BuildPackage,luci-app-npu))
