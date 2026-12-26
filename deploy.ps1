param(
    [string]$Target = "root@10.0.0.1"
)
$ErrorActionPreference = "Stop"
$RemoteFiles = @(
    # js here
    "/www/luci-static/resources/view/wrtsql/view.js",
    "/www/luci-static/resources/view/wrtsql/config.js",
    "/www/luci-static/resources/view/wrtsql/query.js",
    #"/www/luci-static/resources/css/mineserve-m3-tokens.css",

    # share
    "/usr/share/ucode/mysql.uc",
    "/usr/share/rpcd/ucode/wrtsql.uc",
    "/usr/share/rpcd/acl.d/luci-app-wrtsql.json",
    "/usr/share/luci/menu.d/luci-app-wrtsql.json"
)

ssh $Target "mkdir -p /www/luci-static/resources/view/wrtsql /usr/share/luci/menu.d /usr/share/ucode /usr/share/rpcd/ucode /usr/share/rpcd/acl.d /usr/lib/lua/luci/i18n"
foreach ($Dst in $RemoteFiles) {
    $Local = if ($Dst -like "/www/*") { "htdocs" + $Dst.Substring(4) } else { "root$Dst" }
    scp (Join-Path $PSScriptRoot $Local) ("{0}:{1}" -f $Target, $Dst)
    if ($LASTEXITCODE -ne 0) { throw "Upload failed: $Local" }
}

ssh $Target "test -f /etc/config/wrtsql || cp /rom/etc/config/wrtsql /etc/config/wrtsql 2>/dev/null || touch /etc/config/wrtsql; /etc/init.d/rpcd restart"
Write-Host "WrtSQL deployed successfully."

po2lmo .\po\zh-cn\wrtsql.po .\wrtsql.lmo
scp (Join-Path $PSScriptRoot "wrtsql.lmo") ("{0}:{1}" -f $Target, "/usr/lib/lua/luci/i18n/wrtsql.zh-cn.lmo")
Write-Host "WrtSQL Translation deployed successfully."
Remove-Item wrtsql.lmo

# mkdir -p /www/luci-static/resources/webfonts
# rm -rf /tmp/luci-modulecache/*
# po2lmo .\wrtsql.po .\wrtsql.lmo && scp .\wrtsql.lmo root@10.0.0.1:/usr/lib/lua/luci/i18n/wrtsql.zh-cn.lmo && del wrtsql.lmo