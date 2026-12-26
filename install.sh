#!/bin/sh
set -e
BASE="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
install -d /www/luci-static/resources/view/wrtsql
install -d /usr/share/luci/menu.d
install -d /usr/share/rpcd/ucode
install -d /usr/share/rpcd/acl.d
install -m 0644 "$BASE/htdocs/luci-static/resources/view/wrtsql/config.js" /www/luci-static/resources/view/wrtsql/config.js
install -m 0644 "$BASE/htdocs/luci-static/resources/view/wrtsql/query.js" /www/luci-static/resources/view/wrtsql/query.js
install -m 0644 "$BASE/root/usr/share/luci/menu.d/luci-app-wrtsql.json" /usr/share/luci/menu.d/luci-app-wrtsql.json
install -m 0644 "$BASE/root/usr/share/rpcd/ucode/wrtsql.uc" /usr/share/rpcd/ucode/wrtsql.uc
install -m 0644 "$BASE/root/usr/share/rpcd/acl.d/luci-app-wrtsql.json" /usr/share/rpcd/acl.d/luci-app-wrtsql.json
if [ ! -f /etc/config/wrtsql ]; then
    install -m 0600 "$BASE/root/etc/config/wrtsql" /etc/config/wrtsql
fi
/etc/init.d/rpcd restart
/etc/init.d/uhttpd restart
printf '%s\n' 'WrtSQL files installed. MariaDB/MySQL execution uses the mariadb-client package.'
