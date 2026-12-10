#
# coremark-firstrun - 首次启动跑一次 CoreMark
#
# 纯 files 包，无编译产物。配合 feeds/packages/utils/coremark 使用：
# 分数写入 /etc/bench.log，LuCI 首页「型号」行会自动追加 CpuMark 分数。
#
include $(TOPDIR)/rules.mk

PKG_NAME:=coremark-firstrun
PKG_VERSION:=1.0
PKG_RELEASE:=1
PKG_MAINTAINER:=zhoufla
PKG_LICENSE:=MIT

PKGARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/coremark-firstrun
  SECTION:=utils
  CATEGORY:=Utilities
  TITLE:=Run CoreMark once on first boot
  DEPENDS:=+coremark
endef

define Package/coremark-firstrun/description
 Run CoreMark once on first boot and store the score in /etc/bench.log,
 so LuCI shows "CpuMark : N Scores" next to the device model.
endef

define Build/Compile
endef

define Package/coremark-firstrun/install
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./files/etc/uci-defaults/zz-coremark-firstrun \
		$(1)/etc/uci-defaults/zz-coremark-firstrun
endef

$(eval $(call BuildPackage,coremark-firstrun))
