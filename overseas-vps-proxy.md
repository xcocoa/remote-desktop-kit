# 海外 VPS 地域与代理配置注意事项

> 本文只讨论**合法、授权**场景：远程桌面 / WireGuard 中继、企业跨境网络、公司或个人明确授权访问的开发资源。
>
> 如果目的是绕过国内网络管控、未授权访问境外网站，本文不提供相关配置方案。  
> 本文不构成法律意见；实际使用请遵守所在地法律法规、单位安全策略和云服务商条款。

---

## 1. 结论先行

如果你只是想让手机 / 电脑远程控制家里的 Windows，或者用 Moonlight 串流玩游戏：

```text
海外 VPS 不是好选择
```

原因是链路会变成：

```text
手机 / 控制端 → 跨境链路 → 海外 VPS → 跨境链路 → 家里 Windows
```

相比中国大陆地域中转，跨境链路的延迟和抖动会明显增加。  
腾讯云官方文档也提示：从中国内地跨境访问海外地域可能受到运营商网络线路影响，出现较大延迟和丢包；北美地域如需从国内运维，官方建议用中国香港地域跳板机中转。

### 推荐优先级

| 目标 | 推荐地域 |
|---|---|
| 远程桌面 / Moonlight 实时串流 | 中国大陆地域优先，其次中国香港地域 |
| 仅管理海外机器 | 中国香港地域跳板机 |
| 面向海外用户的业务 | 选择离用户最近的海外地域 |
| 单人低延迟远控 | 不要选美国 / 欧洲地域 |

---

## 2. 地域选择建议

| 地域 | 适合远控 | 说明 |
|---|---:|---|
| 中国大陆地域 | 高 | 当前广州 VPS 实测延迟低、抖动小，最适合 Moonlight |
| 中国香港地域 | 中高 | 延迟通常可接受，但仍需实测跨境链路 |
| 新加坡 / 东京 / 首尔 | 中 | 可用但延迟明显增加，不建议实时游戏 |
| 美国 / 欧洲 | 低 | 跨境往返延迟高，抖动大，不适合实时串流 |

注意：腾讯云轻量 / CVM 的“公网峰值带宽”不等于低延迟。  
对实时远控来说，**延迟和抖动比峰值带宽更重要**。

---

## 3. 场景 A：海外 VPS 只做 WireGuard 中转

这种场景下**不需要额外配置 HTTP / SOCKS 代理**。  
WireGuard 本身就是 UDP 隧道，改 `Endpoint` 即可。

### 3.1 客户端配置

Windows / iPhone / 其他设备上的 WireGuard 配置：

```ini
[Interface]
Address = 10.8.0.x/32
PrivateKey = 你的客户端私钥
DNS = 223.5.5.5

[Peer]
PublicKey = 服务端公钥
Endpoint = 海外VPS公网IP:51820
AllowedIPs = 10.8.0.0/24
PersistentKeepalive = 25
```

关键原则：

```text
AllowedIPs = 10.8.0.0/24
```

不要改成：

```text
AllowedIPs = 0.0.0.0/0
```

原因：

- `10.8.0.0/24` 是 split tunnel，只有访问 WireGuard 内网时走 VPS；
- `0.0.0.0/0` 会让所有流量都经过海外 VPS，相当于全局代理，延迟、流量和合规风险都会上升。

### 3.2 Windows 侧 DNS 和指标

继续沿用当前方案：

```powershell
Set-DnsClientServerAddress -InterfaceAlias "WireGuard 隧道名" -ServerAddresses "223.5.5.5"
Set-NetIPInterface -InterfaceAlias "WireGuard 隧道名" -InterfaceMetric 250
```

避免 WireGuard 适配器抢占普通上网路由。

### 3.3 云防火墙 / 安全组

只放行必要端口：

| 端口 | 协议 | 来源 | 用途 |
|---:|---|---|---|
| 22 | TCP | 你的管理 IP /32 | SSH 管理 |
| 51820 | UDP | 0.0.0.0/0 或你的客户端 IP | WireGuard |
| ICMP | - | 可选 | ping 排障 |

不要放行：

```text
1080 / 3128 / 7890 / 8080 代理端口
3389 公网 RDP
Sunshine 47984-48010 公网端口
```

### 3.4 验收命令

VPS 上：

```bash
sudo wg show
```

应看到：

```text
latest handshake
transfer
```

Windows 上：

```powershell
ping 10.8.0.1 -n 50
tracert 海外VPS公网IP
```

带宽测试：

```bash
# VPS 上
iperf3 -s
```

```powershell
# Windows 上
iperf3 -c 10.8.0.1
```

验收标准：

```text
延迟稳定
丢包接近 0%
WireGuard 有持续 handshake
带宽达到 VPS 档位
```

如果基础链路已经抖动，不要继续调 Moonlight，先换地域。

---

## 4. 场景 B：合法授权的白名单代理

如果你确实需要让开发设备访问公司授权的海外开发资源，建议做成：

```text
WireGuard 内网代理
```

而不是公网开放代理。

### 4.1 网络结构

```text
Windows / iPhone
    ↓ WireGuard
10.8.0.1:3128
    ↓ 域名白名单
GitHub / npm / PyPI 等指定资源
```

### 4.2 强制要求

- 只监听 WireGuard 内网地址 `10.8.0.1:3128`；
- 云安全组不要放行 `3128` 到公网；
- 必须开启认证；
- 必须配置域名白名单；
- 保留访问日志；
- 不要设置 `0.0.0.0/0` 全局代理；
- 不要使用混淆 / 伪装流量方式绕过网络管控。

### 4.3 Squid 白名单代理示例

仅适用于 Ubuntu 上面的合法授权场景。

安装：

```bash
sudo apt update
sudo apt install -y squid apache2-utils
sudo htpasswd -c /etc/squid/passwd devuser
```

配置 `/etc/squid/squid.conf` 核心片段：

```text
auth_param basic program /usr/lib/squid/basic_ncsa_auth /etc/squid/passwd
acl authenticated proxy_auth REQUIRED

acl wg_clients src 10.8.0.0/24
acl allowed_sites dstdomain .github.com .registry.npmjs.org .pypi.org

http_access allow wg_clients authenticated allowed_sites
http_access deny all

http_port 10.8.0.1:3128
cache deny all
```

启动：

```bash
sudo systemctl restart squid
sudo systemctl enable squid
```

客户端代理地址：

```text
10.8.0.1:3128
```

用户名密码使用刚才 `htpasswd` 创建的账号。

> 这个配置的特点是：只在 WireGuard 内网可用、需要认证、只允许白名单域名。  
> 不要把它改成全流量代理，也不要把 `3128` 暴露到公网。

---

## 5. 不建议做的事

- 不建议为了省事把 WireGuard `AllowedIPs` 改成 `0.0.0.0/0`；
- 不建议把海外 VPS 做成公网开放代理；
- 不建议在安全组放行 `1080 / 3128 / 7890` 给 `0.0.0.0/0`；
- 不建议用海外 VPS 承载实时 Moonlight 串流；
- 不建议用混淆 / 伪装流量工具绕过网络管控；
- 不建议为了便宜选择美国 / 欧洲 VPS 做国内远控中转。

---

## 6. 迁移检查清单

如果你已经有一套 WireGuard 配置，换到海外 VPS 时按这个顺序检查：

- [ ] 新 VPS 地域是否合适；
- [ ] 云防火墙放行 `TCP 22` 和 `UDP 51820`；
- [ ] 安全组没有放行代理端口到公网；
- [ ] WireGuard 服务端公钥 / 客户端密钥已正确迁移；
- [ ] 客户端 `Endpoint` 已改成新 VPS 公网 IP；
- [ ] `AllowedIPs` 仍为 `10.8.0.0/24`；
- [ ] Windows DNS 为 `223.5.5.5`，InterfaceMetric 为 `250`；
- [ ] `wg show` 有 handshake；
- [ ] `ping 10.8.0.1` 稳定；
- [ ] 再测试 RDP / Moonlight。

---

## 7. 参考

- 腾讯云：国际链路时延 / 中国香港跳板机建议  
  `https://cloud.tencent.com/document/product/213/2663`
- 腾讯云：地域与网络连通性、跨境延迟说明  
  `https://cloud.tencent.com/document/product/457/50103`

相关文档：

- 根目录 `README.md`：WireGuard + RDP 远程控制方案
- `moonlight-kit/README.md`：Sunshine + Moonlight 实时游戏串流方案
