# SPDX-License-Identifier: MIT
#
# Copyright (C) 2026 zhoufla

include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-3proxy
PKG_VERSION:=1.0.0
PKG_RELEASE:=5
PKG_LICENSE:=MIT
PKG_MAINTAINER:=zhoufla

PKG_BUILD_DIR:=$(BUILD_DIR)/$(PKG_NAME)-$(PKG_VERSION)

include $(INCLUDE_DIR)/package.mk

define Package/luci-app-3proxy
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=LuCI support for 3proxy
  DEPENDS:=+luci-base +rpcd +3proxy
  PKGARCH:=all
endef

define Package/luci-app-3proxy/description
  Simple LuCI frontend for 3proxy: HTTP proxy, SOCKS5 proxy, DNS proxy
  (dnspr) and TCP/UDP port mapping. Generates /var/run/luci-3proxy.cfg from
  UCI and runs the combined 3proxy binary under procd.
endef

define Package/luci-app-3proxy/conffiles
/etc/config/luci-3proxy
endef

define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
endef

define Build/Compile
endef

define Package/luci-app-3proxy/install
	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) ./root/etc/config/luci-3proxy $(1)/etc/config/luci-3proxy

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./root/etc/init.d/luci-3proxy $(1)/etc/init.d/luci-3proxy

	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./root/etc/uci-defaults/99-luci-3proxy-ucitrack $(1)/etc/uci-defaults/99-luci-3proxy-ucitrack

	$(INSTALL_DIR) $(1)/usr/share/ucitrack
	$(INSTALL_DATA) ./root/usr/share/ucitrack/luci-app-3proxy.json $(1)/usr/share/ucitrack/luci-app-3proxy.json

	$(INSTALL_DIR) $(1)/usr/share/luci/menu.d
	$(INSTALL_DATA) ./root/usr/share/luci/menu.d/luci-app-3proxy.json $(1)/usr/share/luci/menu.d/luci-app-3proxy.json

	$(INSTALL_DIR) $(1)/usr/share/rpcd/acl.d
	$(INSTALL_DATA) ./root/usr/share/rpcd/acl.d/luci-app-3proxy.json $(1)/usr/share/rpcd/acl.d/luci-app-3proxy.json

	$(INSTALL_DIR) $(1)/www/luci-static/resources/view
	$(INSTALL_DATA) ./htdocs/luci-static/resources/view/3proxy.js $(1)/www/luci-static/resources/view/3proxy.js
endef

define Package/luci-app-3proxy/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] || {
	rm -f /tmp/luci-indexcache.*
	rm -rf /tmp/luci-modulecache/
	if [ -x /etc/uci-defaults/99-luci-3proxy-ucitrack ]; then
		/etc/uci-defaults/99-luci-3proxy-ucitrack && rm -f /etc/uci-defaults/99-luci-3proxy-ucitrack
	fi
	/etc/init.d/rpcd reload >/dev/null 2>&1 || /etc/init.d/rpcd restart >/dev/null 2>&1 || true
	/etc/init.d/luci-3proxy enable >/dev/null 2>&1 || true
	/etc/init.d/luci-3proxy restart >/dev/null 2>&1 || /etc/init.d/luci-3proxy start >/dev/null 2>&1 || true
}
exit 0
endef

define Package/luci-app-3proxy/prerm
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
if [ "$${PKG_UPGRADE}" != "1" ]; then
	/etc/init.d/luci-3proxy stop >/dev/null 2>&1 || true
	/etc/init.d/luci-3proxy disable >/dev/null 2>&1 || true
fi
exit 0
endef

define Package/luci-app-3proxy/postrm
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
rm -f /var/run/luci-3proxy.cfg
rm -f /tmp/luci-indexcache.*
rm -rf /tmp/luci-modulecache/
exit 0
endef

$(eval $(call BuildPackage,luci-app-3proxy))
