'use strict';
'require view';
'require form';

return view.extend({
    handleReset: null,

    render: function () {
        var m = new form.Map('wrtsql', _(''), _(''));

        var conn = m.section(form.TypedSection, 'connection', _('DatabaseConfig'));
        conn.anonymous = true;
        conn.addremove = true;

        var connectionName = conn.option(form.Value, 'name', _('ConnectionName'));
        connectionName.placeholder = _('Your custom name');
        connectionName.description = _('A label used to identify this connection in SQL Execution.');
        connectionName.rmempty = false;

        var type = conn.option(form.ListValue,'db_type', _('DatabaseType'));
        type.value('mysql', 'MySQL / MariaDB');
        type.default = 'mysql';

        var host = conn.option(form.Value, 'host', _('IP Address / Host'));
        host.placeholder = '10.0.0.1';
        host.datatype = 'host';
        host.rmempty = false;

        var port = conn.option(form.Value, 'port', _('Port'));
        port.datatype = 'port';
        port.default = '3306';
        port.rmempty = false;

        var user = conn.option(form.Value, 'username', _('Username'));
        user.default = 'root';
        user.rmempty = false;

        var pass = conn.option(form.Value, 'password', _('Password'));
        pass.password = true;
        pass.rmempty = true;


        return m.render();
    }
});
