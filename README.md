# WrtSQL

WrtSQL is a standalone LuCI application for OpenWrt. It is independent of UPlus.

## First release scope

- **Basic Configuration**: named database connection profiles with host/IP, port, username (ID), password, and a UCI-backed saved SQL list.
- **SQL Execution**: select a saved connection, enter SQL, run it, and view tabular results.
- MySQL/MariaDB execution uses the MariaDB command-line client and its supported wire protocol/authentication.

## Important implementation status

The rpcd backend invokes the installed `mariadb` or `mysql` client using argument arrays, temporary SQL input, and a mode-0600 temporary credentials file. It returns query column names, rows, elapsed time, and client errors to LuCI. PostgreSQL is not supported.

## Install on OpenWrt

Install dependencies:

```sh
opkg update
opkg install luci-base rpcd-mod-ucode ucode-mod-fs mariadb-client
```

Copy the extracted `luci-app-wrtsql` directory to the router and run:

```sh
sh install.sh
```

Then open **LuCI -> Services -> WrtSQL**.

Default deploy target in `deploy.ps1` is `root@10.0.0.1`; override with `-Target`.

## Configuration

UCI file: `/etc/config/wrtsql`

Connection profiles and saved SQL statements are stored in repeatable UCI sections. The password is stored in UCI; restrict access to `/etc/config/wrtsql` and use a database account with least privilege.

## Notes

- This package has not been tested on a physical router in this build environment.
- PostgreSQL is not supported.
- The SQL page uses the selected connection profile saved in UCI.
- The router needs the `mariadb-client` package; `deploy.ps1` attempts to install it when neither `mariadb` nor `mysql` is present.
