'use strict';
'require view';
'require poll';
'require rpc';

var callStatus = rpc.declare({
	object: 'luci.npu',
	method: 'status',
	expect: { '': {} }
});

function pct(used, total) {
	if (!total)
		return 0;

	var v = used * 100 / total;

	return v > 100 ? 100 : Math.round(v * 10) / 10;
}

function fmt(n) {
	if (n == null)
		return '?';

	return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
}

function bar(used, total) {
	var p = pct(used, total);

	return E('div', { 'class': 'cbi-progressbar', 'title': p + '%' }, [
		E('div', { 'style': 'width:' + p + '%' })
	]);
}

function cell(text, attrs) {
	return E('td', Object.assign({ 'class': 'td', 'style': 'padding:10px 8px' }, attrs || {}), [ text ]);
}

function tierRow(label, used, total, note) {
	return E('tr', { 'class': 'tr' }, [
		E('td', { 'class': 'td left', 'style': 'padding:10px 8px' }, [
			E('div', { 'style': 'font-weight:500' }, [ label ]),
			E('div', { 'style': 'font-size:11px;opacity:.6;line-height:1.5' }, [ note || '' ])
		]),
		cell(fmt(used) + ' / ' + fmt(total), { 'style': 'text-align:right;white-space:nowrap;padding:10px 8px' }),
		cell(pct(used, total) + '%', { 'style': 'text-align:right;white-space:nowrap;padding:10px 8px' }),
		cell(bar(used, total), { 'style': 'width:30%;padding:10px 8px' })
	]);
}

function build(s) {
	var rows = [
		tierRow('multi 表项（IKEY）', s.ikey.used, s.ikey.total,
			'普通 IPv4 NAT 流优先走这里，每条占 1 个 IKEY + 1 个 ZCAM 槽'),
		tierRow('full 表项（ZCAM）', s.full_zcam, s.full_zcam_limit,
			'IKEY 用尽、或 PPPoE 下行等强制场景'),
		tierRow('DDR bulk（SE 哈希）', s.ddr.used, s.ddr.total,
			'CRC32 定桶、一桶一槽，冲突时靠 ZCAM 候选兜底'),
		tierRow('ZCAM 总槽', s.zcam_used, s.zcam_total,
			'4 × 5 × 256，与 LAN 侧 MAC 表共用'),
		tierRow('统计组（stat）', s.stat.used, s.stat.total,
			'端点组计数，不是连接数上限'),
		tierRow('老化表（age）', s.age.used, s.age.total,
			'硬件 age 位，判断流是否还活跃')
	];

	var table = E('table', { 'class': 'table' }, [
		E('tr', { 'class': 'tr table-titles' }, [
			E('th', { 'class': 'th left' }, [ '资源层' ]),
			E('th', { 'class': 'th', 'style': 'text-align:right' }, [ '已用 / 上限' ]),
			E('th', { 'class': 'th', 'style': 'text-align:right' }, [ '占用' ]),
			E('th', { 'class': 'th' }, [ '' ])
		])
	]);

	for (var i = 0; i < rows.length; i++)
		table.appendChild(rows[i]);

	var facts = [
		[ '加速中（submitted）', fmt(s.submitted) + ' 条' ],
		[ '其中 IPv4-in-IPv6', fmt(s.tun4in6) + ' 条' ],
		[ '被拒（refused）', fmt(s.refused) + ' 条' ],
		[ '已退休（retired）', fmt(s.retired) + ' 条' ],
		[ '状态不确定（uncertain）', fmt(s.uncertain) + ' 条' ],
		[ 'conntrack 会话', fmt(s.conntrack) + ' / ' + fmt(s.conntrack_max) ]
	];

	var ftable = E('table', { 'class': 'table' });
	for (var j = 0; j < facts.length; j++)
		ftable.appendChild(E('tr', { 'class': 'tr' }, [
			E('td', { 'class': 'td left', 'style': 'padding:8px' }, [ facts[j][0] ]),
			E('td', { 'class': 'td', 'style': 'text-align:right;padding:8px;white-space:nowrap' }, [ facts[j][1] ])
		]));

	return E('div', {}, [
		E('h3', {}, [ 'NPU 硬件加速流表' ]),
		E('p', { 'style': 'opacity:.7;font-size:12px;margin:0 0 8px' }, [
			'数据来自 fnoffload debugfs，每 5 秒刷新。IKEY 只是第一级，装不下时驱动会把流提升为 full 表项并溢出到 DDR，所以加速总数可以超过 4096。'
		]),
		table,
		E('h3', { 'style': 'margin-top:20px' }, [ '会话与异常' ]),
		ftable,
		E('p', { 'style': 'opacity:.6;font-size:11px;line-height:1.6;margin-top:12px' }, [
			'「被拒」是装表失败的总数，最常见原因是存储不足（IKEY / ZCAM / DDR 桶冲突）与驱动不支持的规则；',
			'失败的流不会丢包，只是继续走软件转发。「状态不确定」出现在删除硬件条目失败后，驱动会隔离该流。'
		])
	]);
}

return view.extend({
	load: function() {
		return callStatus();
	},

	render: function(s) {
		var body = E('div', { 'class': 'cbi-map' }, [
			E('h2', {}, [ 'NPU 加速' ])
		]);

		function draw(st) {
			if (!st || st.ok !== true) {
				body.replaceChildren(
					E('h2', {}, [ 'NPU 加速' ]),
					E('div', { 'class': 'alert-message warning' }, [
						'未检测到 fnoffload 接口：驱动未加载，或 debugfs 未挂载。'
					])
				);
				return;
			}

			body.replaceChildren(E('h2', {}, [ 'NPU 加速' ]), build(st));
		}

		draw(s);

		poll.add(function() {
			return callStatus().then(draw);
		}, 5);

		return body;
	},

	handleSaveApply: null,
	handleSave: null,
	handleReset: null
});
