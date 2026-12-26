'use strict';
'require view';
'require dom';
'require rpc';

var fa = E('link', {
    'rel': 'stylesheet',
    'href': L.resource('css/all.min.css')
});
var callSystemStats = rpc.declare({
    object: 'wrtsql',
    method: 'system_stats',
    expect: { '': {} }
});

return view.extend({
    handleSaveApply: null,
    handleSave: null,
    handleReset: null,

    render: function () {
        var style = `
            .metric-grid {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
                gap: 16px;
                margin-bottom: 28px;
            }
            .metric-card {
                background: var(--background-color-high, #161c29);
                border: 1px solid var(--border-color, #090c14);
                border-radius: 10px;
                padding: 20px;
                min-width: 0;
            }
            .metric-header {
                display: flex;
                align-items: center;
                gap: 9px;
                margin-bottom: 16px;
                color: var(--gray-color, #888);
            }
            .ms-icon {
                width: 18px;
                height: 18px;
                flex-shrink: 0;
                display: inline-block;
                vertical-align: middle;
            }

            .ms-icon--sm {
                width: 15px;
                height: 15px;
            }
            .metric-label {
                font-size: 13px;
                font-weight: 600;
            }
            .metric-value {
                display: block;
                font-size: 28px;
                font-weight: 650;
                line-height: 1.3;
                color: var(--text-color-high, #c9d7e3);
                letter-spacing: -0.5px;
            }
            .metric-progress-track {
                height: 6px;
                background: #252f43;
                border-radius: 10px;
                overflow: hidden;
                margin-top: 16px;
            }
            .metric-progress-fill {
                height: 100%;
                width: 0%;
                border-radius: 10px;
            }
            .metric-description {
                font-size: 12px;
                color: var(--gray-color, #999);
                margin-top: 10px;
            }
        `;
        function icon(name) {
            return E('i', {
                'class': 'metric-icon fas ' + name,
                'aria-hidden': 'true'
            });
        }
        function icon1(path) {
            var svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
            svg.setAttribute('class', 'ms-icon ms-icon--sm');
            svg.setAttribute('viewBox', '0 0 24 24');
            svg.setAttribute('fill', 'currentColor');
            svg.setAttribute('aria-hidden', 'true');

            var p = document.createElementNS('http://www.w3.org/2000/svg', 'path');
            p.setAttribute('d', path);
            svg.appendChild(p);

            return svg;
        }

        function card(label, value, path, description, progress) {
            var children = [
                E('div', { 'class': 'metric-header' }, [
                    icon(path),
                    E('span', { 'class': 'metric-label' }, label)
                ]),
                E('span', { 'class': 'metric-value' }, value)
            ];

            if (progress !== null) {
                children.push(E('div', { 'class': 'metric-progress-track' }, [
                    E('div', {
                        'class': 'metric-progress-fill',
                        'style': 'width:' + progress + '%;background:#23a481' // + color
                    })
                ]));
            }

            children.push(E('div', { 'class': 'metric-description' }, description));

            return E('div', { 'class': 'metric-card' }, children);
        }

        var container = E('div', { 'class': 'cbi-section' }, [
            E('div', { 'class': 'metric-grid' }, [
                card(_('CPU'), '0.0%', 'fa-microchip', _('CPU Usage'), 0),
                card(_('Memory'), '0 / 4096 MB', 'fa-memory', _('Memory Usage'), 0),
                card(_('Online Users'), '--', 'fa-user', _('Current active users'), null),
                card(_('Uptime'), '--', 'fa-clock', _('System running time'), null)
            ]),

            E('div', { 'class': 'metric-grid' }, [
                card(_('Server Disk'), '--', 'fa-hdd', _('Server storage usage'), 0),
                card(_('WS Servers'), '--', 'fa-server', _('WebSocket server instances'), null),
                card(_('Connected SQL Servers'), '--', 'fa-database', _('Active database connections'), null),
                card(_('Device Available Space'), '--', 'fa-tv', _('Available device storage'), null)
            ])
        ]);
        var metricValues = container.querySelectorAll('.metric-value');
        var metricProgress = container.querySelectorAll('.metric-progress-fill');
        function updateSystemStats() {
            callSystemStats().then(function (reply) {
                if (!reply || !reply.ok)
                    return;

                var cpu = Math.max(0, Math.min(100, Number(reply.cpu) || 0));

                metricValues[0].textContent = cpu.toFixed(1) + '%';
                metricProgress[0].style.width = cpu + '%';

                if (reply.memory) {
                    var total = Number(reply.memory.total) || 0;
                    var used = Number(reply.memory.used) || 0;
                    var memoryUsage = total > 0 ? used * 100 / total : 0;

                    metricValues[1].textContent = used + ' / ' + total + ' MB';
                    metricProgress[1].style.width = memoryUsage + '%';
                }

                metricValues[2].textContent = String(reply.usercount);
                metricValues[3].textContent = reply.uptime;
            }).catch(function (err) {
                console.error('System stats RPC failed:', err);
            });
        }

        updateSystemStats();

        var statsTimer = setInterval(updateSystemStats, 1000);

        return Promise.resolve([
            fa,
            E('style', {}, style),
            container
        ]);
    }
});