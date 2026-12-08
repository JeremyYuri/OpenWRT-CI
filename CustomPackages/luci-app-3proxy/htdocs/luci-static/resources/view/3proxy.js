'use strict';
'require form';
'require view';

return view.extend({
	render() {
		let m, s, o;

		m = new form.Map('luci-3proxy', _('3proxy 代理服务'),
			_('基于 3proxy 的轻量代理服务：HTTP 代理、SOCKS5、DNS 代理与 TCP/UDP 端口映射。配置保存后自动重启生效。'));

		/*
		 * Global settings
		 */
		s = m.section(form.NamedSection, 'config', '3proxy', _('全局设置'));
		s.addremove = false;

		o = s.option(form.Flag, 'enabled', _('启用 3proxy'),
			_('关闭时停止所有代理服务。'));
		o.default = o.disabled;
		o.rmempty = false;

		o = s.option(form.DynamicList, 'nserver', _('上游 DNS 服务器'),
			_('用于解析目标域名以及 DNS 代理（dnspr）的上游。dnspr 必须至少配置一个上游 DNS。'));
		o.datatype = 'ipaddr';
		o.placeholder = '223.5.5.5';

		o = s.option(form.DynamicList, 'allow_ip', _('来源 IP 白名单'),
			_('CIDR 列表（如 192.168.10.0/24）。配置了认证用户时：用户规则用于代理类服务，白名单用于端口映射类服务；未配置用户时白名单对全部服务生效。留空则不限制来源（端口映射仍默认不放行外网）。'));
		o.datatype = 'cidr';
		o.placeholder = '192.168.10.0/24';

		/*
		 * Auth users
		 */
		s = m.section(form.GridSection, 'user', _('认证用户'),
			_('配置后，HTTP/SOCKS/DNS 代理类服务均需用户名密码认证（HTTP Basic / SOCKS5 用户名认证）。端口映射类服务不支持用户名认证，仅受来源白名单约束。'));
		s.addremove = true;
		s.sortable = true;
		s.rowcolors = true;
		s.anonymous = true;

		o = s.option(form.Value, 'username', _('用户名'));
		o.rmempty = false;
		o.validate = function(section_id, value) {
			if (/[:,\s]/.test(value || ''))
				return _('用户名不能包含空格、冒号或逗号');
			return true;
		};

		o = s.option(form.Value, 'password', _('密码'),
			_('以 CL（明文）形式写入 3proxy 配置，请勿与其他重要账户共用密码。'));
		o.password = true;
		o.rmempty = false;
		o.validate = function(section_id, value) {
			if (/[:,\s]/.test(value || ''))
				return _('密码不能包含空格、冒号或逗号');
			return true;
		};

		/*
		 * Service instances
		 */
		s = m.section(form.GridSection, 'service', _('服务实例'));
		s.addremove = true;
		s.sortable = true;
		s.rowcolors = true;
		s.nodescriptions = true;
		s.modaltitle = _('添加服务实例');

		o = s.option(form.Flag, 'enabled', _('启用'));
		o.default = o.enabled;
		o.editable = true;
		o.rmempty = false;

		o = s.option(form.ListValue, 'type', _('类型'));
		o.value('http', _('HTTP 代理'));
		o.value('socks', _('SOCKS5 代理'));
		o.value('dns', _('DNS 代理 (dnspr)'));
		o.value('tcp', _('TCP 端口映射'));
		o.value('udp', _('UDP 端口映射'));
		o.default = 'http';
		o.rmempty = false;

		o = s.option(form.Value, 'listen_addr', _('监听地址'),
			_('留空监听所有接口。'));
		o.datatype = 'ipaddr';
		o.value('', _('所有接口'));
		o.value('0.0.0.0', _('0.0.0.0（IPv4）'));
		o.value('::', _('::（IPv6）'));

		o = s.option(form.Value, 'listen_port', _('监听端口'),
			_('HTTP 代理默认 3128，SOCKS5 默认 1080，DNS 默认 53。'));
		o.datatype = 'port';
		o.rmempty = false;
		o.placeholder = '3128';

		o = s.option(form.Value, 'dest_addr', _('目标地址'));
		o.datatype = 'or(ipaddr, hostname)';
		o.depends('type', 'tcp');
		o.depends('type', 'udp');
		o.rmempty = false;

		o = s.option(form.Value, 'dest_port', _('目标端口'));
		o.datatype = 'port';
		o.depends('type', 'tcp');
		o.depends('type', 'udp');
		o.rmempty = false;

		o = s.option(form.Flag, 'singlepacket', _('单包模式'),
			_('仅 UDP 端口映射：每个数据包独立建立映射，适合 DNS 转发，不适合流媒体或游戏。'));
		o.depends('type', 'udp');
		o.default = o.disabled;

		o = s.option(form.Flag, 'firewall', _('放行外网'),
			_('在防火墙中放行来自 WAN 的访问（默认仅内网可达）。'));
		o.editable = true;

		return m.render();
	}
});
