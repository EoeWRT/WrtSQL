param(
    [string]$Target = "root@10.0.0.1"
)
$ErrorActionPreference = "Stop"
$Files = @(
    @{ Local = "htdocs/luci-static/resources/view/wrtsql/config.js"; Remote = "/www/luci-static/resources/view/wrtsql/config.js" },
    @{ Local = "htdocs/luci-static/resources/view/wrtsql/query.js"; Remote = "/www/luci-static/resources/view/wrtsql/query.js" },
    @{ Local = "root/usr/share/luci/menu.d/luci-app-wrtsql.json"; Remote = "/usr/share/luci/menu.d/luci-app-wrtsql.json" },
    @{ Local = "root/usr/share/ucode/mysql.uc"; Remote = "/usr/share/ucode/mysql.uc" },
    @{ Local = "root/usr/share/rpcd/ucode/wrtsql.uc"; Remote = "/usr/share/rpcd/ucode/wrtsql.uc" },
    @{ Local = "root/usr/share/rpcd/acl.d/luci-app-wrtsql.json"; Remote = "/usr/share/rpcd/acl.d/luci-app-wrtsql.json" }
)
ssh $Target "mkdir -p /www/luci-static/resources/view/wrtsql /usr/share/luci/menu.d /usr/share/ucode /usr/share/rpcd/ucode /usr/share/rpcd/acl.d /usr/lib/lua/luci/i18n"
foreach ($File in $Files) {
    scp (Join-Path $PSScriptRoot $File.Local) ("{0}:{1}" -f $Target, $File.Remote)
    if ($LASTEXITCODE -ne 0) { throw "Upload failed: $($File.Local)" }
}
ssh $Target "test -f /etc/config/wrtsql || cp /rom/etc/config/wrtsql /etc/config/wrtsql 2>/dev/null || touch /etc/config/wrtsql; /etc/init.d/rpcd restart"
Write-Host "WrtSQL deployed successfully."

# rm -rf /tmp/luci-modulecache/*
# po2lmo .\wrtsql.po .\wrtsql.lmo && scp .\wrtsql.lmo root@10.0.0.1:/usr/lib/lua/luci/i18n/wrtsql.zh-cn.lmo && del wrtsql.lmo