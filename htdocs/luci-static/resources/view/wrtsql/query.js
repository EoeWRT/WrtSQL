'use strict';
'require view';
'require rpc';
'require uci';

var callExecute = rpc.declare({
    object: 'wrtsql',
    method: 'execute',
    params: [ 'db_type', 'host', 'port', 'username', 'password', 'sql' ],
    expect: { '': {} }
});

return view.extend({
    handleSaveApply: null,
    handleSave: null,
    handleReset: null,
    
    load: function() {
        return uci.load('wrtsql');
    },

    render: function() {
        var connections = uci.sections('wrtsql', 'connection') || [];
        var connectionSelect = E('select', { 'class': 'cbi-input-select' });
        connections.forEach(function(connection, index) {
            var id = connection['.name'];
            var host = connection.host || '';
            var port = connection.port || '3306';
            var username = connection.username || '';
            var label = connection.name || (host ? host + ':' + port : 'Connection ' + (index + 1));
            if (username)
                label += ' (' + username + ')';
            connectionSelect.appendChild(E('option', { 'value': id }, label));
        });
        if (!connections.length)
            connectionSelect.appendChild(E('option', { 'value': '' }, 'No connection configured'));

        var editor = E('textarea', {
            'class': 'cbi-input-textarea', 'rows': '9', 'spellcheck': 'false',
            'style': 'width:100%;font-family:monospace;box-sizing:border-box',
            'placeholder': 'SELECT VERSION();\nSELECT 1;',
            'value': 'SELECT 1;'
        });
        var status = E('div', { 'style': 'margin:10px 0;color:#888' }, 'Ready');
        var result = E('div', { 'style': 'overflow:auto' }, E('p', { 'class': 'notice' }, 'Query results will appear here.'));
        var fill = E('button', { 'class': 'cbi-button' }, 'Fill');
        var run = E('button', { 'class': 'cbi-button cbi-button-action' }, 'Run SQL');
        var clear = E('button', { 'class': 'cbi-button' }, 'Clear');

        function showResult(reply) {
            while (result.firstChild)
                result.removeChild(result.firstChild);

            if (reply && reply.result && typeof reply.result === 'object')
                reply = reply.result;

            if (!reply || reply.ok !== true) {
                result.appendChild(E('pre', { 'style': 'white-space:pre-wrap;color:#d9534f' },
                    reply && reply.error ? reply.error : 'RPC returned no result. Check rpcd logs and verify the backend installation.'));
                return;
            }

            var meta = 'Elapsed: ' + (reply.elapsed_ms || 0) + ' ms';
            if (reply.affected_rows !== undefined)
                meta += ' | Affected rows: ' + reply.affected_rows;
            result.appendChild(E('p', { 'style': 'color:#888' }, meta));

            var cols = reply.columns || [];
            var rows = reply.rows || [];
            if (!cols.length) {
                result.appendChild(E('p', {}, 'Statement completed.'));
                return;
            }

            var table = E('table', { 'class': 'table' });
            var thead = E('tr');
            cols.forEach(function(c) { thead.appendChild(E('th', {}, String(c))); });
            table.appendChild(E('thead', {}, thead));
            var tbody = E('tbody');
            rows.forEach(function(row) {
                var tr = E('tr');
                row.forEach(function(value) {
                    tr.appendChild(E('td', {}, value === null ? E('em', {}, 'NULL') : String(value)));
                });
                tbody.appendChild(tr);
            });
            table.appendChild(tbody);
            result.appendChild(table);
        }

        fill.addEventListener('click', function () {
            editor.value = 'SELECT 1;';
            status.textContent = 'Cleared';
        })

        run.addEventListener('click', function () {
            var statement = editor.value.trim();

            if (!statement) {
                status.textContent = 'Enter an SQL statement first.';
                return;
            }

            var connectionId = connectionSelect.value;

            if (!connectionId) {
                status.textContent = 'Configure a database connection first.';
                return;
            }

            var dbType = uci.get('wrtsql', connectionId, 'db_type') || 'mysql';
            var host = uci.get('wrtsql', connectionId, 'host') || '';
            var port = Number(uci.get('wrtsql', connectionId, 'port') || 3306);
            var username = uci.get('wrtsql', connectionId, 'username') || '';
            var password = uci.get('wrtsql', connectionId, 'password') || '';

            console.group('[WrtSQL] Execute');
            console.log('Host:', host);
            console.log('Port:', port);
            console.log('Database type:', dbType);
            console.log('Username:', username);
            console.log('SQL:', statement);

            if (!host.trim() || !username.trim() ||
                !Number.isInteger(port) || port < 1 || port > 65535) {
                console.error('Invalid connection configuration');
                console.groupEnd();
                status.textContent = 'Invalid connection configuration.';
                return;
            }

            run.disabled = true;
            status.textContent = 'Executing...';

            var startTime = performance.now();

            callExecute(dbType, host.trim(), port, username.trim(), password, statement)
                .then(function (reply) {
                    console.log('RPC raw response:', reply);

                    if (reply && reply.result && typeof reply.result === 'object')
                        reply = reply.result;

                    if (reply && reply.ok === false)
                        console.error('Backend error:', reply.error);

                    showResult(reply);

                    console.log('Elapsed:', (performance.now() - startTime).toFixed(2), 'ms');
                    console.groupEnd();

                    status.textContent = reply && reply.ok ? 'Completed' : 'Execution failed';
                })
                .catch(function (err) {
                    console.error('RPC exception:', err);
                    console.error('Error details:', err && err.stack ? err.stack : String(err));

                    showResult({
                        ok: false,
                        error: String(err)
                    });

                    console.groupEnd();
                    status.textContent = 'Backend error';
                })
                .finally(function () {
                    run.disabled = false;
                });
        });
        clear.addEventListener('click', function() {
            editor.value = '';
            while (result.firstChild) result.removeChild(result.firstChild);
            status.textContent = 'Cleared';
        });

        return E('div', { 'class': 'cbi-section' }, [
            E('h2', {}, 'WrtSQL - SQL Execution'),
            E('p', { 'style': 'color:#888' }, 'Select a saved database connection, enter SQL, then click Run SQL.'),
            E('div', { 'style': 'display:flex;gap:8px;align-items:center;margin:12px 0;flex-wrap:wrap' }, [
                connectionSelect, fill, run, clear
            ]),
            E('label', { 'style': 'display:block;font-weight:bold;margin:8px 0' }, 'SQL'),
            editor,
            status,
            E('h3', {}, 'Result'),
            result
        ]);
    }
});
