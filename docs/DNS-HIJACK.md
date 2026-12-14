# DNS 污染导致 HTTPS 证书报错的排查与固化方案

> 2026-12-08 现场故障：Windows 客户端（Clash Mi + mihomo）经家里路由器
> 192.168.1.1 的 SOCKS5 入站访问外网，浏览器提示「您的连接不是私密连接」。
> 本文记录根因、证据、修复步骤与随后的加固改动。
>
> 注：当时的 192.168.1.1 是 IPQ（`QCA-ALL`）固件，该平台已归档到 `archive/ipq-ponwrt`；
> 排查思路与「让服务端自己解析域名就要配 DoH」的结论对现役的 honk 平台（RTL9617C）同样适用。


## 一、现象

Chrome 打开 `https://gemini.google.com/app` 弹出证书 interstitial，地址栏显示
「不安全」，提示**攻击者可能会试图从 gemini.google.com 窃取您的信息**。
同一时间 `www.google.com` 有时能开、有时不能，而国内站点一切正常——只有被 GFW
重点封锁的域名（Gemini、ChatGPT）稳定报证书错。

## 二、根因

**路由器侧 DNS 没有走加密通道，`gemini.google.com` 被投毒解析到 Facebook 边缘
IP（`198.44.185.131` / `69.63.178.13` / `2a03:2880:f10e:83:face:b00c:0:25de`），
TLS 握手拿到的是 Facebook 的证书，主机名不匹配 → 浏览器报「不是私密连接」。**

关键在于**是谁做了这次解析**：

1. 客户端把 `gemini.google.com` 这个**域名**交给 mihomo 的 socks5 出站；mihomo
   原样转发域名给服务端（`constant/metadata.go` 的 `AddrType()`：`Host` 非空即
   `AtypDomainName`），并不会在本地先解析成 IP；
2. 入站服务端（microsocks）在**路由器上**调用 `getaddrinfo` → glibc →
   `127.0.0.1:53` → dnsmasq → 运营商 DNS（`218.201.17.2` / `218.201.4.3`）；
3. 这条上游被投毒返回 Facebook IP，mihomo 全程不感知，`skip-cert-verify: true`
   又让 TLS 直接连下去，最终 Chrome 拿到的是别人的证书。

所以**客户端 DNS 再干净也没用**——真正做解析的是路由器。

### 路由器上 honk 为什么没兜住

`/etc/honk/config.dae` 里 honk 自带 DoH（`https://8.8.8.8/dns-query` → proxy、
`https://223.5.5.5/dns-query` → direct），但 routing 段有一条**明确的放行**：

```
pname(dnsmasq) && l4proto(udp) && dport(53) -> direct(must)
```

即 honk 只治理它自己数据通路里的 DNS（eBPF 拦到的 LAN 流量与它自身的代理连接），
dnsmasq → 运营商这条查询被特意直连放了出去。microsocks 走的是系统栈 glibc 解析，
完全不经过 honk，于是拿到投毒结果。

> 反面验证：`nslookup gemini.google.com 127.0.0.1` 仍然返回投毒 IP；而 honk 的
> DoH 本身是好的（`dns.google` / `cloudflare-dns.com` 都能拿到 `142.251.15x.2`），
> 只是这条链路没用上它。

## 三、证据链（复现步骤）

```sh
# 1) 路由器解析结果：投毒
nslookup gemini.google.com                 # → 198.44.185.131 / 2a03:2880:f10e:83:face:...
nslookup gemini.google.com 223.5.5.5       # → 2001:4860:...（真实 Google）

# 2) 路由器直连：证书不对
curl -vk https://gemini.google.com         # SSL: no alternative certificate subject name
                                           # matches target hostname 'gemini.google.com'
                                           # 且 HTTP/2 400 + x-fb-debug / e_fb_zone 响应头

# 3) 经入站 SOCKS 复现（就是客户端走的那条链）
curl --socks5-hostname "<user>:<pass>@127.0.0.1:53280" https://gemini.google.com
                                           # 同一句证书错误

# 4) 经 mihomo 复现（Windows 侧，socks5h 强制远程解析）
curl -x socks5h://127.0.0.1:7890 https://gemini.google.com
                                           # HTTP/1.1 400 Bad Request
                                           # Proxy-Status: http_request_error; e_fb_zone=...

# 5) 对照：强制真实 IP 走同一条链，一切正常
curl --resolve gemini.google.com:443:142.251.151.2 https://gemini.google.com
                                           # HTTP 200，ssl_verify_result=0，subject=CN=*.google.com
```

第 4、5 步的对比即结论：**链路没问题、证书链没问题，只有解析被投毒。**

补充：公司侧 DNS（`203.0.113.254`）同样被污染（`gemini.google.com` →
`69.63.178.13`，`www.google.com` → `104.244.42.197`），所以即使规则回退 `DIRECT`
也照样报错。

## 四、修复方案（按推荐顺序）

### 方案 A（推荐）：路由器 DNS 全量走 DoH

在 OpenWrt 上装 `https-dns-proxy`，让 dnsmasq 只认本机 DoH，不再向上游明文请求：

```sh
opkg update && opkg install https-dns-proxy luci-app-https-dns-proxy
uci set https-dns-proxy.@https-dns-proxy[0].resolver_url='https://dns.google/dns-query'
uci set https-dns-proxy.@https-dns-proxy[0].listen_addr='127.0.0.1'
uci set https-dns-proxy.@https-dns-proxy[0].listen_port='5053'
uci set https-dns-proxy.@https-dns-proxy[0].bootstrap_dns='223.5.5.5'
uci set dhcp.@dnsmasq[0].noresolv='1'
uci del dhcp.@dnsmasq[0].server
uci add_list dhcp.@dnsmasq[0].server='127.0.0.1#5053'
uci commit
/etc/init.d/https-dns-proxy restart && /etc/init.d/dnsmasq restart
```

验证：`nslookup gemini.google.com` 应返回 `142.251.15x.2`（真实 Google）。

注意：

- DoH 必须走加密隧道才可靠：DoH 的 TLS 握手本身携带 SNI，明文出网的 DoH 一样会被
  阻断。本机已部署 honk，DoH 连接会按分流规则进代理，没问题；裸机环境则要给 DoH
  域名单独配一条走代理的规则。
- `noresolv=1` 会让整个家庭局域网都只走 DoH，国内域名可能变慢。需要分治时用
  `smartdns` / `mosdns` 做「国内直连 + 国外 DoH」，再把 dnsmasq 指过去。

### 方案 B：换成能配置解析器的入站

microsocks 自己做解析且没有可配的 resolver，换 `gost`：

```yaml
resolver:
  name: r0
  nameservers:
    - addr: https://1.1.1.1/dns-query
      chain: direct          # 文档见 https://gost.run/concepts/resolver/
```

实测（aarch64，`gost` 3.2.2）：`gemini 200 / ssl=0`、`google 302`、`baidu 200`。
注意 gost **优于** xray / sing-box / v2ray 的地方：honk 的 routing 里有
`pname(AdGuardHome, mosdns, mihomo, sing-box, clash, frpc, xray, v2ray) -> direct(must)`，
这些程序名会被**强制直连**从而失败；`gost` 不在名单中，可以正常继承代理。

### 方案 C（最省事，临时用）：客户端切换到机场或 `gohome`

机场节点海外落地，出站解析在墙外完成，`gemini` / `openai` 立即可用。

### 方案 D（不推荐）：mihomo `hosts` 写死 IP

Google 的 IPv4 组会变，写死只能救急，且 `redir-host` 下容易命中过期缓存。

## 五、随本次问题做的加固改动

同一现场还暴露了 DNS 记录发布方式的两个长尾隐患，已一并收口。

### 1. IP4P 记录独立成一条，主机记录回归常规 A/AAAA

问题：`ss.router.example.com` 原来是一条**裸 AAAA**，内容为
`2001::1f90:cb00:7101`（natmap 的 IP4P 编码：`2001::{port}:{ipv4-hi16}:{ipv4-lo16}`，
`0x18d4`=6356 端口、`0xb7e2` / `0x6a12` = IPv4 两段）。它不指向任何 IPv6 主机，
**Cloudflare 只能把它当作「一个名字」原样存储与分发**，而权威解析全程是明文 UDP
走到 DNS 服务商，正是「解析器声明的 ASN 被复位 / 同网段发往该解析器的 udp/53 被
改写」那类投毒最容易渗进来的链路（陈立辉《如何绕过 GFW 使用各类代理协议，
包含 UDP 类代理》里的 Check ASN；守卫者《DNS 之 ASN 被 GFW 管理干扰》：
全新解析器向 8.8.8.8 / 1.1.1.1 查询时，应答被篡改，之后该解析器的权威解析
整体被污染）。

改法：**主机记录与 IP4P 记录分开成两条**，客户端读 IP4P 记录：

```yaml
# 主机记录（A 或真正的 AAAA）
- name: "ss.router.example.com"
  type: AAAA
  content: "2001:db8::1"   # 真正的 IPv6
  proxied: false

# IP4P 记录（只存端口和多段 IPv4，不混用主机名）
- name: "ip4p.ss.router.example.com"
  type: AAAA
  content: "2001::1f90:cb00:7101"
  proxied: false
```

依据是 mihomo `experimental.dialer-ip4p-convert: true` 的 debug 日志：

```
[DNS] cache hit ss.router.example.com --> [2001::1f90:cb00:7101] AAAA
[DNS] cache hit ss.router.example.com --> [] A
ip4p.go:32 Convert IP4P address ... to 203.0.113.1:6356
```

`2001::` 前缀的 AAAA 会被解成 `IPv4:port`，因此**正文里写端口没有意义**：
`2001::{port}` 一栏填的端口会被 mihomo 重新算，实际只按 IPv4 + 端口覆盖出站目标。
同一套结构复用到 `wg.router.example.com`（`2001::1f91:cb00:7101`，端口 6376）。

### 2. natmap 每条样本只发布一条 DNS 记录

`natmap-update.sh` 原来按一定间隔把所有 natmap 配置的完整记录都重新提交，
容易在 DNS 服务商侧触发二次解析与写入失败（记录越多越频繁）。现在**每条样本
只发布一条记录**，按 `comment` + `family` + `udp_mode` 组合选取，
IP4P 记录交给同一条 DDNS 流程处理，不再与主机记录互相覆盖。

## 六、现场状态（2026-12-08）

- 路由器**当前固件**里 `microsocks`(25919) 与 `stunnel`(26017) 仍在运行，
  下一次固件构建后消失；如需立即停用：
  `uci set microsocks.@microsocks[0].enabled='0' && /etc/init.d/microsocks stop`。
- 客户端当前 profile 已不再出现 `gohome-vl` SOCKS 节点（`PROXY` 只剩
  `默认 / 手动选择 / 机场前置 / gohome / AI`），`experimental.dialer-ip4p-convert: true`
  仍在，所以上面第 1 条的记录拆分对 `gohome` 生效前提成立。
- 结论复用：**凡是让路由器/服务端自己解析域名的入站，都要么给它配 DoH 解析器，
  要么把解析搬回客户端；单靠 honk 的 eBPF DNS 不管 dnsmasq 那条直放链路。**
