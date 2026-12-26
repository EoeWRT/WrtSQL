include $(TOPDIR)/rules.mk

PO = po
LUCI_TITLE:=LuCI WrtSQL Database Manager
LUCI_DEPENDS:=+luci-base +rpcd-mod-ucode +ucode-mod-fs +mariadb-client
LUCI_PKGARCH:=all

include $(INCLUDE_DIR)/package.mk
include $(INCLUDE_DIR)/luci.mk

# Install with: make package/luci-app-wrtsql/compile
