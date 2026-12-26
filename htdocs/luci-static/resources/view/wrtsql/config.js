'use strict';
'require view';
'require form';

return view.extend({
    render: function() {
        var m = new form.Map('wrtsql', 'WrtSQL - Basic Configuration',
            'Create named database connections and manage reusable SQL statements.');

        var conn = m.section(form.TypedSection, 'connection', 'Database Connection');
        conn.anonymous = true;
        conn.addremove = true;

        var originalHandleAdd = conn.handleAdd;
        conn.handleAdd = function(ev, name) {
            if (!confirm(_('Are you sure you want to add a new connection?')))
                return;

            return originalHandleAdd.call(this, ev, name);
        };
        var connectionName = conn.option(form.Value, 'name', 'Connection Profile Name');
        connectionName.placeholder = 'For example: Main MariaDB';
        connectionName.description = 'A label used to identify this connection in SQL Execution.';
        connectionName.rmempty = false;

        var type = conn.option(form.ListValue, 'db_type', 'Database Type');
        type.value('mysql', 'MySQL / MariaDB');
        type.default = 'mysql';

        var host = conn.option(form.Value, 'host', 'IP Address / Host');
        host.placeholder = '10.0.0.3';
        host.datatype = 'host';
        host.rmempty = false;

        var port = conn.option(form.Value, 'port', 'Port');
        port.placeholder = '3306';
        port.datatype = 'port';
        port.default = '3306';
        port.rmempty = false;

        var user = conn.option(form.Value, 'username', 'ID / Username');
        user.placeholder = 'database user';
        user.rmempty = false;

        var pass = conn.option(form.Value, 'password', 'Password');
        pass.password = true;
        pass.rmempty = true;


        return m.render();
    }
});
