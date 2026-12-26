'use strict';

import * as mysql from 'mysql';

return {
    wrtsql: {
        execute: {
            args: {
                db_type: '',
                host: '',
                port: 3306,
                username: '',
                password: '',
                sql: ''
            },

            call: function(request) {
                let args = request.args;
                let conn = null;

                if (args.db_type != 'mysql')
                    return {
                        ok: false,
                        error: 'Unsupported database type'
                    };

                if (!args.host || !args.username || !args.sql)
                    return {
                        ok: false,
                        error: 'Missing required parameters'
                    };
                try {
                    conn = mysql.connect(
                        args.host,
                        args.port,
                        args.username,
                        args.password,
                        '',
                        5000
                    );

                    let result = mysql.query(conn, args.sql);
                    let response;

                    if (result.type == 'resultset') {
                        response = {
                            ok: true,
                            columns: result.columns,
                            rows: result.rows,
                            affected_rows: result.affected_rows
                        };
                    }
                    else {
                        response = {
                            ok: true,
                            columns: [],
                            rows: [],
                            affected_rows: result.affected_rows,
                            insert_id: result.insert_id
                        };
                    }

                    mysql.close(conn);
                    conn = null;

                    return response;
                }
                catch (e) {
                    if (conn)
                        mysql.close(conn);

                    return {
                        ok: false,
                        error: '' + e
                    };
                }
            }
        }
    }
};