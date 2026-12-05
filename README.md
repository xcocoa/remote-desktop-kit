# WireGuard + RDP 远程控制部署手册

一套经过实战验证的方案：用一台公网 VPS 做中转，让手机/平板/任意电脑远程控制一台 Windows 机器。绕开对称 NAT / CGNAT，不依赖厂商中继。

## 方案导航

| 需求 | 推荐方案 | 文档 |
|---|---|---|
| 远程办公、配置电脑、轻量操作 | WireGuard + RDP / Windows App | 本文档 |
| 手机玩电脑游戏、低延迟串流 | WireGuard + Sunshine + Moonlight | [`moonlight-kit/README.md`](moonlight-kit/README.md) |
| 只接管某一个模拟器实例（挂机、多开、脚本自动化） | WireGuard + ws-scrcpy | [`scrcpy-kit/README.md`](scrcpy-kit/README.md) |
| VPS 地域选在国外 / 需要合规代理 | 海外 VPS 地域选择、WireGuard 中转、白名单代理 | [`overseas-vps-proxy.md`](overseas-vps-proxy.md) |

> RDP 是办公协议，不适合实时游戏。
> 要玩桌面游戏请直接用 `moonlight-kit/`，不要拿 RDP 硬扛。
> 只需要控制模拟器某个实例（不抓整个桌面、省带宽）用 `scrcpy-kit/`。

---

## 一、这套方案解决什么问题

| 场景 | 直连 / 厂商中继的问题 | 本方案 |
|---|---|---|
| 两端都在 NAT 后 | 对称 NAT 无法打洞，直连失败 | 两端主动出站连 VPS，不需要入站 |
| 厂商远控很卡 | 流量绕机房，TCP:443 中继 | 走自己的 VPS，延迟可控 |
| 控制端是手机蜂窝 | CGNAT，完全没有公网 IP | 手机只需能上网即可 |
| 没有 IPv6 | IPv6 直连不可用 | 纯 IPv4，不依赖 IPv6 |

## 二、何时该用这套方案（决策树）

```
要远程控制一台 Windows？
├─ 两端都有公网 IP 或锥形 NAT → 可以先试 Tailscale（更省事）
└─ 有一端是对称 NAT / CGNAT / 手机蜂窝 / 没公网 IP
   └─ 用本方案（VPS + WireGuard + RDP）

被控端是 Windows 家庭版？
├─ 是 → 没有 RDP 服务端，改用 VNC，或升级到专业版
└─ 否（专业版/企业版）→ 用 RDP，体验最好

只要接管一个模拟器实例、不想编码整个桌面？
└─ 用 scrcpy-kit/（HTTPS 网页 + ADB 注入，2-3Mbps 够用）
```

## 三、所需材料

1. **一台 VPS**：腾讯云轻量 / 阿里云 / Vultr 均可，Ubuntu 22.04，有公网 IP
2. **被控 Windows**：专业版或企业版（有 RDP），设置一个登录密码
3. **控制端设备**：安装 WireGuard 客户端 + RDP 客户端

## 四、部署步骤（标准流程）

### 步骤 1：准备 VPS

- 开通 Ubuntu 22.04（**不要选 Windows 或宝塔镜像**）
- 云控制台防火墙放行：`TCP 22`（SSH）、`UDP 51820`（WireGuard）
- 记下公网 IP，例如 `1.2.3.4`
- SSH 登录：`ssh root@1.2.3.4`

注：腾讯云 Ubuntu 默认用户可能是 `ubuntu` 而非 `root`。若 `ssh root@` 被拒，试 `ssh ubuntu@` 后 `sudo -i`。

### 步骤 2：一键部署服务端

把 `server-setup.sh` 传到 VPS 并执行：

```bash
# 本机 PowerShell
scp server-setup.sh root@1.2.3.4:/root/
ssh root@1.2.3.4 "bash /root/server-setup.sh 1.2.3.4 2"
```

参数：第一个是 VPS 公网 IP，第二个是初始客户端数量。

脚本会自动：安装 WireGuard、生成服务端密钥、创建 `10.8.0.1/24` 网段、生成 N 个客户端配置、开启 IP 转发、启动服务。最后打印每个客户端的完整配置。

### 步骤 3：被控端 Windows

1. 安装 WireGuard 客户端（Microsoft Store 搜 "WireGuard"）
2. 把 `client1.conf`（对应 `10.8.0.2`）保存为本地文件
3. WireGuard → 导入隧道 → 从文件 → 选该文件 → 激活
4. 启用 RDP（管理员 PowerShell）：
   ```powershell
   Set-ItemProperty -Path 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -Value 0
   Enable-NetFirewallRule -DisplayGroup '远程桌面'
   Set-Service TermService -StartupType Automatic
   Start-Service TermService
   ```
5. 确认账户有密码（RDP **不允许空密码**）
6. 修复 DNS 优先级（防止普通上网/模拟器断网）：
   ```powershell
   Set-DnsClientServerAddress -InterfaceAlias "WireGuard 隧道名" -ServerAddresses "223.5.5.5"
   Set-NetIPInterface -InterfaceAlias "WireGuard 隧道名" -InterfaceMetric 250
   ```
   隧道名即导入配置的文件名（不含 .conf）。

### 步骤 4：控制端设备

| 设备 | WireGuard 客户端 | RDP 客户端 |
|---|---|---|
| iPhone / iPad | App Store: WireGuard | App Store: Windows App |
| Android | Play: WireGuard | Play: Microsoft Remote Desktop |
| Mac | App Store: WireGuard | App Store: Microsoft Remote Desktop |
| Windows | Store: WireGuard | 系统自带 mstsc |

1. 装 WireGuard，用 `make-qr.html` 把客户端配置转成二维码，扫码导入（或手动导入配置文件）
2. 打开隧道
3. RDP 客户端添加电脑，地址填被控端的 WireGuard IP：**`10.8.0.2`**
4. **网关（Gateway）必须留空**（填了会报 `0x300005F`）
5. 用户名填 Windows 账户名，密码填 Windows 登录密码
6. 连上后保存凭据，以后一键直连

### 步骤 5：添加更多设备

```bash
ssh root@1.2.3.4 "bash /root/add-client.sh 1.2.3.4"
```

脚本热加载配置，**不中断现有连接**，自动分配下一个 IP（`10.8.0.4`、`10.8.0.5`…），并打印新配置和二维码。

### 步骤 6：验收清单

在 VPS 上：

```bash
wg show
```

每个 peer 下面必须出现：
```
latest handshake: xx seconds ago
transfer: xxx received, xxx sent
```

在被控 Windows 上：

```powershell
ping 10.8.0.1              # 通，延迟 ≈ 公网延迟
Get-NetTCPConnection -LocalPort 3389 -State Established
# LocalAddress = 10.8.0.2, RemoteAddress = 10.8.0.x
```

在控制端：RDP 能看到桌面、鼠标键盘跟手。

---

## 五、备份与迁移（VPS 到期/换机器）

**必须做**：VPS 到期释放后密钥和配置永久丢失。

备份：
```bash
ssh root@1.2.3.4 "bash /root/backup.sh" > wg-backup.txt
```
输出含全部私钥，**妥善保管，不要外传**。

新 VPS 恢复：
```bash
# 1. 新 VPS 装 Ubuntu 22.04，放行 TCP 22 + UDP 51820
# 2. 把 wg-backup.txt 内容放到新 VPS 的 /root/wg-backup.txt
# 3. 执行
bash /root/restore.sh <新VPS公网IP>
```

脚本会恢复密钥、重建服务，并把所有客户端配置的 Endpoint 改成新 IP。之后需要在每台设备上**重新导入配置**（因为 Endpoint 变了）。密钥没变，公钥不用换。

**长期建议**：开自动续费；或用域名 + DDNS 代替 IP，这样换 VPS 只需改 DNS，设备端不用动。

---

## 六、踩过的坑（实战记录）

| 现象 | 原因 | 解决 |
|---|---|---|
| SSH timeout | 云防火墙没放行 TCP 22，或镜像是 Windows 没 sshd | 放行 22；确认 Ubuntu 镜像 |
| `ssh root@` 被拒 | 腾讯云 Ubuntu 默认用户是 `ubuntu` | `ssh ubuntu@` 后 `sudo -i` |
| `wg show` 无 handshake | UDP 51820 没放行 | 云防火墙加 UDP 51820 |
| RDP 报 `0x300005F` | Windows App 里填了网关 | 网关留空 |
| "请提供完全限定名称" | 电脑名栏格式错 | 只填纯 IP `10.8.0.2`，不带端口 |
| RDP 拒绝连接 | 账户无密码 | 给 Windows 账户设密码（不要用空密码） |
| 连上后模拟器/普通上网断 | WireGuard 适配器指标太低 + DNS 1.1.1.1 | 指标改 250，DNS 改 223.5.5.5 |
| IP 换后设备连不上 | 客户端配置里 Endpoint 还是旧 IP | 改 Endpoint 或走域名 DDNS |

## 七、安全建议

- WireGuard 用公钥认证，VPS 只看到加密流量，安全性高
- RDP 端口 3389 **不要暴露到公网**，只在 WireGuard 内网监听
- 每个设备独立密钥，丢失某台可在 VPS 删除对应 peer：
  ```bash
  wg set wg0 peer <公钥> remove
  ```
- 备份文件含全部私钥，按敏感信息保管
- 建议给 Windows 账户设强密码，RDP 保持 NLA 开启

---

## 八、文件清单

| 文件 | 用途 |
|---|---|
| `server-setup.sh` | VPS 一键部署服务端 + 生成客户端配置 |
| `add-client.sh` | 热添加新客户端（不中断） |
| `backup.sh` | 打包全部密钥/配置为 base64 |
| `restore.sh` | 新 VPS 恢复 + 自动改 Endpoint |
| `make-qr.html` | 本地把配置转二维码（不上传数据） |
| `moonlight-kit/` | Sunshine + Moonlight 实时游戏串流工具包 |
| `scrcpy-kit/` | ws-scrcpy 单实例远控工具包（模拟器挂机 / 接管） |
| `overseas-vps-proxy.md` | 海外 VPS 地域选择、WireGuard 中转与合规代理注意事项 |
