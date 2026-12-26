
'use strict';

// mysql.uc
// MySQL protocol client for OpenWrt ucode.
// Supported authentication: mysql_native_password.
// Supported command: COM_QUERY.

import * as socket from 'socket';
import * as dg from 'digest';

const COM_QUERY = 0x03;

const CLIENT_LONG_PASSWORD      = 0x00000001;
const CLIENT_LONG_FLAG          = 0x00000004;
const CLIENT_CONNECT_WITH_DB    = 0x00000008;
const CLIENT_PROTOCOL_41        = 0x00000200;
const CLIENT_TRANSACTIONS       = 0x00002000;
const CLIENT_SECURE_CONNECTION  = 0x00008000;
const CLIENT_MULTI_RESULTS      = 0x00020000;
const CLIENT_PS_MULTI_RESULTS   = 0x00040000;
const CLIENT_PLUGIN_AUTH        = 0x00080000;

const MAX_PACKET_SIZE = 0xffffff;
const MAX_LOGICAL_PACKET = 64 * 1024 * 1024;


// --------------------------------------------------
// Basic byte operations
// --------------------------------------------------

/**
 * @param {string} buf
 * @param {double | integer} pos
 */
function u8(buf, pos) {
    if (pos < 0 || pos >= length(buf))
        die('Buffer out of range');

    return ord(buf, pos);
}

function u16(buf, pos) {
    return u8(buf, pos) |
        (u8(buf, pos + 1) << 8);
}

function u24(buf, pos) {
    return u8(buf, pos) |
        (u8(buf, pos + 1) << 8) |
        (u8(buf, pos + 2) << 16);
}

function u32(buf, pos) {
    return u8(buf, pos) +
        u8(buf, pos + 1) * 256 +
        u8(buf, pos + 2) * 65536 +
        u8(buf, pos + 3) * 16777216;
}

function put_u16(v) {
    return chr(v & 0xff, (v >> 8) & 0xff);
}

function put_u24(v) {
    return chr(
        v & 0xff,
        (v >> 8) & 0xff,
        (v >> 16) & 0xff
    );
}

function put_u32(v) {
    return chr(
        v & 0xff,
        (v >> 8) & 0xff,
        (v >> 16) & 0xff,
        (v >> 24) & 0xff
    );
}
function sha1_bytes(value) {
    if (type(value) != 'string')
        die('SHA1 input must be a string');

    let hash = dg.sha1(value);

    if (type(hash) != 'string')
        die('SHA1 calculation failed');

    let bytes = hexdec(hash);

    if (type(bytes) != 'string')
        die('SHA1 hex decoding failed');

    return bytes;
}
/**
 * @param {string} buf
 * @param {integer} pos
 */
function read_null_str(buf, pos) {
    if (type(buf) != 'string')
        die('Expected string buffer');

    let end = index(buf, '\0', pos);

    if (end < 0)
        die('Invalid NULL-terminated string');

    return {
        value: substr(buf, pos, end - pos),
        next: end + 1
    };
}


// --------------------------------------------------
// Socket I/O
// --------------------------------------------------

function recv_exact(sock, size) {
    let result = '';

    while (length(result) < size) {
        let remaining = size - length(result);
        let chunk = sock.recv(remaining);

        if (type(chunk) != 'string')
            die('Socket receive failed: ' + sock.error()
                + ' expected=' + remaining
                + ' received=' + length(result));

        if (length(chunk) == 0)
            die('Connection closed by server');

        result += chunk;
    }

    return result;
}

function send_all(sock, data) {
    if (type(data) != 'string')
        die('Socket send data must be a string');

    let offset = 0;
    let total = length(data);

    while (offset < total) {
        let n = sock.send(substr(data, offset));

        if (n == null || n <= 0)
            die('Socket send failed: ' + sock.error());

        offset += n;
    }

    return offset;
}


// --------------------------------------------------
// MySQL packet protocol
// --------------------------------------------------

function read_packet(sock, expected_seq) {
    let payload = '';
    let seq = expected_seq;

    while (true) {
        let hdr = recv_exact(sock, 4);

        let packet_len = u24(hdr, 0);
        let packet_seq = u8(hdr, 3);

        if (packet_seq != (seq & 0xff))
            die('Packet sequence mismatch: expected ' +
                (seq & 0xff) + ', received ' + packet_seq);

        seq++;

        if (length(payload) + packet_len > MAX_LOGICAL_PACKET)
            die('MySQL packet exceeds maximum allowed size');

        if (packet_len > 0)
            payload += recv_exact(sock, packet_len);

        if (packet_len < MAX_PACKET_SIZE)
            break;
    }

    return {
        payload: payload,
        seq: seq
    };
}

function write_packet(sock, payload, seq) {
    if (type(payload) != 'string')
        die('MySQL packet payload must be a string');

    let offset = 0;
    let total = length(payload);

    while (offset < total) {
        let n = min(MAX_PACKET_SIZE, total - offset);

        let hdr = put_u24(n) + chr(seq & 0xff);

        send_all(sock, hdr + substr(payload, offset, n));

        offset += n;
        seq++;
    }

    // An empty terminating packet is required when the
    // payload length is an exact multiple of MAX_PACKET_SIZE.
    if (total == 0 || total % MAX_PACKET_SIZE == 0) {
        send_all(sock, put_u24(0) + chr(seq & 0xff));
        seq++;
    }

    return seq;
}


// --------------------------------------------------
// Length-encoded integers and strings
// --------------------------------------------------

function read_lenenc_int(buf, pos) {
    let b = u8(buf, pos);

    if (b < 0xfb)
        return { value: b, next: pos + 1 };

    if (b == 0xfb)
        return { value: null, next: pos + 1 };

    if (b == 0xfc)
        return {
            value: u16(buf, pos + 1),
            next: pos + 3
        };

    if (b == 0xfd)
        return {
            value: u24(buf, pos + 1),
            next: pos + 4
        };

    if (b == 0xfe) {
        let value = 0;
        let factor = 1;

        for (let i = 0; i < 8; i++) {
            value += u8(buf, pos + 1 + i) * factor;
            factor *= 256;
        }

        return {
            value: value,
            next: pos + 9
        };
    }

    die('Invalid length-encoded integer');
}

function read_lenenc_str(buf, pos) {
    if (type(buf) != 'string')
        die('Expected string buffer');

    let len = read_lenenc_int(buf, pos);

    if (len.value == null)
        return {
            value: null,
            next: len.next
        };

    if (len.value < 0 || len.next + len.value > length(buf))
        die('Invalid length-encoded string');

    return {
        
        value: substr(buf, len.next, len.value), // ucode-lsp disable
        next: len.next + len.value
    };
}


// --------------------------------------------------
// Authentication
// --------------------------------------------------

/**
 * @param {string} password
 * @param {unknown} scramble
 */
function native_password(password, scramble) {
    if (!password)
        return '';

    let s1 = sha1_bytes(password);
    let s2 = sha1_bytes(s1);
    let sh = sha1_bytes(scramble + s2);

    if (length(s1) != 20 || length(sh) != 20)
        die('SHA1 calculation failed');

    let result = '';

    for (let i = 0; i < 20; i++)
        result += chr(u8(s1, i) ^ u8(sh, i));

    return result;
}

function parse_handshake(payload) {
    if (type(payload) != 'string')
        die('Invalid handshake payload');

    let pos = 0;

    let protocol = u8(payload, pos++);

    if (protocol != 10)
        die('Unsupported MySQL protocol version');

    let version = read_null_str(payload, pos);
    pos = version.next;

    let connection_id = u32(payload, pos);
    pos += 4;

    let scramble1 = substr(payload, pos, 8);
    pos += 9;

    let cap_low = u16(payload, pos);
    pos += 2;

    if (pos >= length(payload)) {
        return {
            version: version.value,
            connection_id: connection_id,
            capabilities: cap_low,
            scramble: scramble1,
            plugin: 'mysql_native_password'
        };
    }

    let charset = u8(payload, pos++);
    let status = u16(payload, pos);
    pos += 2;

    let cap_high = u16(payload, pos);
    pos += 2;

    let capabilities = cap_low | (cap_high << 16);

    let auth_len = u8(payload, pos++);
    pos += 10;

    if (pos > length(payload))
        die('Invalid handshake reserved fields');

    let scramble2 = '';

    if (capabilities & CLIENT_SECURE_CONNECTION) {
        let part2_len = max(13, auth_len - 8);
        part2_len = min(part2_len, length(payload) - pos);

        if (part2_len > 0)
            scramble2 = substr(payload, pos, part2_len);

        pos += part2_len;

        if (length(scramble2) > 0 &&
            u8(scramble2, length(scramble2) - 1) == 0)
            scramble2 = substr(scramble2, 0, -1);
    }

    let plugin = 'mysql_native_password';

    if (capabilities & CLIENT_PLUGIN_AUTH) {
        let plugin_start = pos;
        let plugin_end = pos;

        while (plugin_end < length(payload) &&
            u8(payload, plugin_end) != 0)
            plugin_end++;

        if (plugin_end > plugin_start)
            plugin = substr(payload, plugin_start,
                plugin_end - plugin_start);
    }

    if (!plugin)
        die('Empty authentication plugin name');

    return {
        version: version.value,
        connection_id: connection_id,
        capabilities: capabilities,
        scramble: scramble1 + scramble2,
        plugin: plugin
    };
}

function build_handshake_response(
    user,
    password,
    database,
    scramble,
    server_caps
) {
    let flags =
        CLIENT_LONG_PASSWORD |
        CLIENT_LONG_FLAG |
        CLIENT_PROTOCOL_41 |
        CLIENT_TRANSACTIONS |
        CLIENT_SECURE_CONNECTION |
        CLIENT_MULTI_RESULTS |
        CLIENT_PS_MULTI_RESULTS;

    flags &= server_caps;

    if (!(flags & CLIENT_PROTOCOL_41))
        die('Server does not support PROTOCOL_41');

    if (!(flags & CLIENT_SECURE_CONNECTION))
        die('Server does not support SECURE_CONNECTION');

    if (database) {
        if (!(server_caps & CLIENT_CONNECT_WITH_DB))
            die('Server does not support CONNECT_WITH_DB');

        flags |= CLIENT_CONNECT_WITH_DB;
    }

    if (server_caps & CLIENT_PLUGIN_AUTH)
        flags |= CLIENT_PLUGIN_AUTH;

    let auth = native_password(password, scramble);

    let response = '';

    response += put_u32(flags);
    response += chr(0xff, 0xff, 0xff, 0x00);
    response += chr(45); // utf8mb4
    response += chr(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);

    response += user + chr(0);

    response += chr(length(auth));
    response += auth;

    if (database)
        response += database + chr(0);

    if (flags & CLIENT_PLUGIN_AUTH)
        response += 'mysql_native_password' + chr(0);

    return response;
}


// --------------------------------------------------
// Server response parsing
// --------------------------------------------------

/**
 * @param {string} payload
 * @returns {boolean}
 */
function is_eof_packet(payload) {
    return length(payload) < 9 &&
        length(payload) > 0 &&
        u8(payload, 0) == 0xfe;
}

function parse_error(payload) {
    if (type(payload) != 'string')
        die('Invalid MySQL error packet');

    let code = u16(payload, 1);
    let pos = 3;
    let state = '';

    if (length(payload) >= 9 && u8(payload, 3) == 0x23) {
        state = substr(payload, 4, 5);
        pos = 9;
    }

    let message = substr(payload, pos);

    die('MySQL error ' + code +
        (state ? ' [' + state + ']' : '') +
        ': ' + message);
}

function parse_ok(payload) {
    let affected = read_lenenc_int(payload, 1);
    let insert_id = read_lenenc_int(payload, affected.next);

    let pos = insert_id.next;

    let status = 0;
    let warnings = 0;

    if (length(payload) >= pos + 4) {
        status = u16(payload, pos);
        warnings = u16(payload, pos + 2);
    }

    return {
        type: 'ok',
        affected_rows: affected.value,
        insert_id: insert_id.value,
        status: status,
        warnings: warnings,
        columns: [],
        rows: []
    };
}


// --------------------------------------------------
// Column definitions
// --------------------------------------------------

function parse_column(payload) {
    let pos = 0;
    let fields = [];

    for (let i = 0; i < 6; i++) {
        let item = read_lenenc_str(payload, pos);
        push(fields, item.value);
        pos = item.next;
    }

    if (pos >= length(payload))
        die('Invalid column definition');

    let fixed_len = u8(payload, pos++);
    if (fixed_len < 0x0c)
        die('Invalid column fixed-length field');

    let charset = u16(payload, pos);
    pos += 2;

    let column_length = u32(payload, pos);
    pos += 4;

    let column_type = u8(payload, pos++);
    let flags = u16(payload, pos);
    pos += 2;

    let decimals = u8(payload, pos++);

    return {
        catalog: fields[0],
        schema: fields[1],
        table: fields[2],
        org_table: fields[3],
        name: fields[4],
        org_name: fields[5],
        charset: charset,
        column_length: column_length,
        type: column_type,
        flags: flags,
        decimals: decimals
    };
}


// --------------------------------------------------
// Text resultset rows
// --------------------------------------------------

function parse_row(payload, column_count) {
    let values = [];
    let pos = 0;

    for (let i = 0; i < column_count; i++) {
        if (pos >= length(payload))
            die('Incomplete result row');

        if (u8(payload, pos) == 0xfb) {
            push(values, null);
            pos++;
            continue;
        }

        let item = read_lenenc_str(payload, pos);

        push(values, item.value);
        pos = item.next;
    }

    if (pos != length(payload))
        die('Unexpected trailing bytes in result row');

    return values;
}

function read_resultset(sock, first, seq) {
    let count = read_lenenc_int(first.payload, 0);

    if (count.value == null || count.value < 0 || count.value > 65535)
        die('Invalid resultset column count');

    let columns = [];
    let column_info = [];

    for (let i = 0; i < count.value; i++) {
        let pkt = read_packet(sock, seq);
        seq = pkt.seq;

        if (u8(pkt.payload, 0) == 0xff)
            parse_error(pkt.payload);

        let col = parse_column(pkt.payload);

        push(columns, col.name);
        push(column_info, col);
    }

    // Read metadata EOF.
    let pkt = read_packet(sock, seq);
    seq = pkt.seq;

    let rows = [];
    let pending = null;

    if (!is_eof_packet(pkt.payload)) {
        // Some servers may send the first row directly.
        pending = pkt;
    }

    if (pending) {
        push(rows, parse_row(pending.payload, count.value));
    }

    while (true) {
        let row_pkt = read_packet(sock, seq);
        seq = row_pkt.seq;

        if (is_eof_packet(row_pkt.payload))
            break;

        if (length(row_pkt.payload) > 0 &&
            u8(row_pkt.payload, 0) == 0xff)
            parse_error(row_pkt.payload);

        // A deprecate-EOF terminator may use an OK packet
        // with header 0xfe and a payload of at least 7 bytes.
        if (length(row_pkt.payload) >= 7 &&
            u8(row_pkt.payload, 0) == 0xfe) {
            break;
        }

        push(rows, parse_row(row_pkt.payload, count.value));
    }

    return {
        type: 'resultset',
        columns: columns,
        column_info: column_info,
        rows: rows,
        affected_rows: 0
    };
}


// --------------------------------------------------
// Public API
// --------------------------------------------------

export function connect(host, port, user, password, database, timeout) {
    if (!host || !user)
        die('Host and username are required');

    if (!port)
        port = 3306;

    if (!timeout)
        timeout = 5000;

    let sock = socket.create(socket.AF_INET, socket.SOCK_STREAM, 0);

    if (!sock)
        die('Socket create failed');

    if (!sock.connect(host, port))
        die('Socket connect failed: ' + sock.error());

    if (!sock)
        die('Socket connect failed');

    if (!sock.setopt(socket.SOL_SOCKET, socket.SO_RCVTIMEO, {
        sec: 5,
        usec: 0
    }))
        die('Unable to set receive timeout: ' + sock.error());

    try {
        let greeting = read_packet(sock, 0);
        let hs = greeting.payload;

        if (u8(hs, 0) == 0xff)
            parse_error(hs);

        let server = parse_handshake(hs);

        if (server.plugin != 'mysql_native_password')
            die('Unsupported authentication plugin: ' + server.plugin);

        let response = build_handshake_response(
            user,
            password,
            database || '',
            server.scramble,
            server.capabilities
        );

        let seq = write_packet(sock, response, greeting.seq);

        let auth = read_packet(sock, seq);
        seq = auth.seq;

        if (type(auth.payload) != 'string')
            die('Invalid authentication response payload');

        // Authentication switch request.
        if (u8(auth.payload, 0) == 0xfe) {
            let plugin_data = read_null_str(auth.payload, 1);
            let plugin = plugin_data.value;

            if (plugin != 'mysql_native_password')
                die('Unsupported authentication switch: ' + plugin);

            let scramble = substr(auth.payload, plugin_data.next);

            while (length(scramble) > 0 &&
                u8(scramble, length(scramble) - 1) == 0)
                scramble = substr(scramble, 0, -1);

            let auth_data = native_password(password, scramble);

            seq = write_packet(sock, auth_data, seq);

            auth = read_packet(sock, seq);
            seq = auth.seq;
        }

        if (length(auth.payload) == 0)
            die('Empty authentication response');

        if (u8(auth.payload, 0) == 0xff)
            parse_error(auth.payload);

        if (u8(auth.payload, 0) == 0x01)
            die('Authentication continuation is not supported');

        if (u8(auth.payload, 0) != 0x00)
            die('Unexpected authentication response');

        return {
            sock: sock,
            seq: seq,
            host: host,
            port: port,
            user: user,
            database: database || '',
            server_version: server.version,
            connected: true
        };
    }
    catch (e) {
        sock.close();
        die(e);
    }
};

export function query(conn, sql) {
    if (!conn || !conn.connected || !conn.sock)
        die('Invalid or closed MySQL connection');

    if (type(sql) != 'string' || length(trim(sql)) == 0)
        die('SQL statement is empty');

    if (length(sql) > MAX_LOGICAL_PACKET - 1)
        die('SQL statement is too large');

    let seq = write_packet(
        conn.sock,
        chr(COM_QUERY) + sql,
        0
    );

    let first = read_packet(conn.sock, seq);
    seq = first.seq;

    if (length(first.payload) == 0)
        die('Empty MySQL response');

    if (type(first.payload) != 'string')
        die('Invalid MySQL response payload');

    let header = u8(first.payload, 0);

    if (header == 0xff)
        parse_error(first.payload);

    if (header == 0x00)
        return parse_ok(first.payload);

    if (header == 0xfe && length(first.payload) >= 7)
        return parse_ok(substr(first.payload, 1));

    return read_resultset(conn.sock, first, seq);
};

export function execute(conn, sql) {
    return query(conn, sql);
};

export function close(conn) {
    if (!conn || !conn.sock)
        return false;

    conn.connected = false;

    return conn.sock.close();
};
