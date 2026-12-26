'use strict';
'require view';
'require form';

return view.extend({
    handleReset: null,

    render: function () {
        var m = new form.Map('wrtsql', _('WrtSQL - Basic Configuration'),
            _('Create named database connections and manage reusable SQL statements.'));

        var conn = m.section(form.TypedSection, 'connection', _('Database Connection'));
        conn.anonymous = true;
        conn.addremove = true;

        var connectionName = conn.option(form.Value, 'name', _('Connection Profile Name'));
        connectionName.placeholder = _('For example: Main MariaDB');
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
        port.placeholder = '3306';
        port.datatype = 'port';
        port.default = '3306';
        port.rmempty = false;

        var user = conn.option(form.Value, 'username', _('Username'));
        user.placeholder = 'root';
        user.default = 'root';
        user.rmempty = false;

        var pass = conn.option(form.Value, 'password', _('Password'));
        pass.password = true;
        pass.rmempty = true;


        return m.render();
    }
});
