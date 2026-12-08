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
			_('支持单 IP 或 CIDR（如 192.168.10.0/24、127.0.0.1）。认证方式为「仅 IP 白名单」的服务及端口映射 / DNS 代理使用此列表；留空则拒绝所有 IP 白名单访问。'));
		o.datatype = 'ipaddr';
		o.placeholder = '192.168.10.0/24';

		o = s.option(form.Value, 'maxconn', _('最大连接数'),
			_('单个服务的最大并发连接数，留空使用 3proxy 默认值。'));
		o.datatype = 'and(uinteger,min(1))';
		o.placeholder = '512';

		/*
		 * Auth users
		 */
		s = m.section(form.GridSection, 'user', _('认证用户'),
			_('供认证方式为「用户认证」或「自动」的 HTTP / SOCKS5 服务使用（HTTP Basic / SOCKS5 用户名认证）。端口映射与 DNS 代理不支持用户名认证，仅受来源 IP 白名单约束；未配置任何用户时，选择「用户认证」的服务不会启动。'));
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

		o = s.option(form.ListValue, 'auth', _('认证方式'),
			_('自动：配置了认证用户时要求用户名密码，否则按来源 IP 白名单放行；用户认证：强制用户名密码（无用户时不启动）；仅 IP 白名单：始终按来源 IP 白名单放行。'));
		o.value('auto', _('自动'));
		o.value('user', _('用户认证'));
		o.value('none', _('仅 IP 白名单'));
		o.default = 'auto';
		o.depends('type', 'http');
		o.depends('type', 'socks');
		o.rmempty = false;

		o = s.option(form.Value, 'listen_addr', _('监听地址'),
			_('留空监听所有接口。'));
		o.datatype = 'ipaddr';
		o.value('', _('所有接口'));
		o.value('0.0.0.0', _('0.0.0.0（IPv4）'));
		o.value('::', _('::（IPv6）'));

		o = s.option(form.Value, 'listen_port', _('监听端口'),
			_('HTTP 代理默认 3128，SOCKS5 默认 1080，DNS 默认 53。'));
		o.datatype = 'and(port,min(1))';
		o.rmempty = false;
		o.placeholder = '3128';

		o = s.option(form.Value, 'dest_addr', _('目标地址'));
		o.datatype = 'or(ipaddr, hostname)';
		o.depends('type', 'tcp');
		o.depends('type', 'udp');
		o.rmempty = false;

		o = s.option(form.Value, 'dest_port', _('目标端口'));
		o.datatype = 'and(port,min(1))';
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

		o = s.option(form.Value, 'extra_args', _('附加启动参数'),
			_('追加到该服务命令行的 3proxy 参数，如 -46（双栈出站优先 IPv6）、-n -a。多个参数用空格分隔。'));
		o.placeholder = '-46';
		o.validate = function(section_id, value) {
			if (/[\r\n#;'"`]/.test(value || ''))
				return _('参数不能包含换行、引号、分号或 # 等特殊字符');
			return true;
		};

		return m.render();
	}
});
