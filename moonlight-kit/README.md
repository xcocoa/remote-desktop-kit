# Moonlight + Sunshine 实时游戏串流工具包

把一台 Windows 游戏电脑串流到手机/平板，用于实时玩游戏。  
本工具包是仓库根目录 `WireGuard + RDP` 方案的进阶补充：

- 根目录方案：RDP / Windows App，适合远程办公、配置电脑、轻量操作。
- 本目录方案：Sunshine + Moonlight，适合手机玩电脑游戏、看动态画面、低延迟串流。

本工具包来自一套已实测跑通的部署：AMD RX 6750 XT + Ryzen 5 7500F + Sunshine AMF 硬件编码 + Moonlight iOS。

---

## 0. 最重要的原则

**能用局域网就别走 VPS。**

手机和电脑在同一个 WiFi 时，如果仍开 WireGuard 并连 `10.8.0.2`，流量会绕到公网 VPS 再回来：

```text
手机 → 公网 → VPS → 公网 → 家里路由器 → 电脑
```

结果就是：本来 2-5ms 的局域网被拉成 50ms+，Moonlight 报 `slow connection`，画面冻结、鼠标有反应但屏幕不更新。  
这不是 Moonlight 的 bug，也不是 packetsize / 分辨率优先问题，而是**路径绕远**。

### 两种使用场景

| 场景 | 手机 WireGuard | Moonlight 地址 | 推荐码率 | 预期延迟 |
|---|---|---|---:|---:|
| 在家 / 同一 WiFi | **关闭** | `192.168.1.2` | 8-15 Mbps | 2-5ms |
| 外出 / 蜂窝网络 | **打开** | `10.8.0.2` | **2 Mbps / 30fps** | 50-100ms |
| 外出但 VPS 已升级到 10Mbps 固定带宽 | 打开 | `10.8.0.2` | 5-7 Mbps | 50-100ms |

> 如果你当前 VPS 只有 **3Mbps**，外出码率必须压到约 **2Mbps**。视频流经 VPS 中转，码率超过 VPS 带宽会直接堵死链路。

---

## 1. 前置条件

本工具包假设你已经完成仓库根目录的 WireGuard 部署：

- VPS：`10.8.0.1`
- Windows 被控端：`10.8.0.2`
- iPhone / 控制端：`10.8.0.3`、`10.8.0.4` 等
- VPS 已放行 UDP `51820`
- Windows 已安装 WireGuard 并能连上 VPS

如果只是家里局域网串流，不外出，也可以不用 WireGuard，但仍建议按根目录方案配置好基础网络。

### 硬件要求

- Windows 游戏电脑
- 建议有硬件编码器：
  - NVIDIA NVENC
  - AMD AMF / VCN
  - Intel Quick Sync
- 手机安装 Moonlight：
  - iOS：App Store 搜 `Moonlight Game Streaming`
  - Android：Google Play 搜 `Moonlight`

---

## 2. 文件清单

| 文件 | 用途 |
|---|---|
| `README.md` | 本指南 |
| `download-sunshine.ps1` | 下载官方 Sunshine MSI 并校验 SHA256 |
| `firewall-rules.ps1` | 放行 Sunshine，仅允许 WireGuard 网段访问 |
| `remove-open-rules.ps1` | 删除 MSI 自动创建的 `Any` 公网规则 |
| `fix-profile.ps1` | 修复防火墙规则 Profile 不匹配问题 |
| `allow-lan.ps1` | 放行局域网访问，用于同 WiFi 直连 |
| `move-to-session1.ps1` | 临时修复锁屏 / Session 2 黑屏问题 |
| `check-status.ps1` | 一键查看 Sunshine 进程、会话、防火墙、网卡和日志尾部 |
| `sunshine.conf` | Sunshine 手工配置示例；实际以 Web UI 为准 |

> 本工具包**不包含安装包二进制、私钥、密码、二维码或 WireGuard 配置文件**。  
> 安装包由 `download-sunshine.ps1` 下载并校验。

---

## 3. 安装 Sunshine

### 3.1 下载安装包

在 PowerShell 中进入本目录：

```powershell
cd .\moonlight-kit
powershell -ExecutionPolicy Bypass -File .\download-sunshine.ps1
```

脚本会下载：

```text
Sunshine v2026.914.233613
Sunshine-AMD64-installer.msi
```

并校验 SHA256：

```text
1d7fed8beecd5889dc7ff14cf9f42d6d38f37c3066c13c6c2a5f4e91847e0ccf
```

如果校验失败，脚本会删除下载文件并报错，不要安装。

### 3.2 安装

双击下载好的 MSI，一路默认安装。  
安装完后打开：

```text
https://localhost:47990
```

首次进入会要求设置 **用户名 + 密码**。  
自签名证书提示选择：高级 → 继续访问。

---

## 4. 配置编码器

在 Sunshine Web UI：

```text
Configuration → Encoder
```

AMD 显卡推荐：

| 项 | 值 |
|---|---|
| Encoder | `amdvce` |
| AMD Usage | `ultralowlatency` |
| AMD Rate Control | `vbr_latency` |

NVIDIA / Intel 显卡保持默认或选择对应硬件编码器即可。

> 实测中 `av1_amf` 报错是 RX 6750 XT 不支持 AV1，属于正常现象。  
> 只要日志里能看到 `h264_amf` / `hevc_amf` 可用即可。

`sunshine.conf` 是手工配置示例，但新版 Sunshine 以 Web UI 内部状态为准。  
**优先用 Web UI 改配置**，不要盲目覆盖配置文件。

---

## 5. 防火墙配置

以**管理员身份**打开 PowerShell，进入本目录：

```powershell
cd .\moonlight-kit
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

按顺序执行：

```powershell
.\remove-open-rules.ps1
.\firewall-rules.ps1
.\fix-profile.ps1
.\allow-lan.ps1
```

### 每个脚本的作用

1. `remove-open-rules.ps1`  
   删除 MSI 自动创建的名为 `Sunshine`、来源为 `Any` 的公网规则。  
   **每次安装或升级 Sunshine 后都要重跑。**

2. `firewall-rules.ps1`  
   按 `sunshine.exe` 程序放行 TCP + UDP，只允许 WireGuard 网段：

   ```text
   10.8.0.0/24
   ```

3. `fix-profile.ps1`  
   把规则 Profile 改为 `Any`。  
   WireGuard 虚拟网卡在 Windows 里常被识别为 `Public`，如果规则只勾选 `Private`，Moonlight 会连不上。

4. `allow-lan.ps1`  
   放行局域网访问，用于同 WiFi 直连。默认网段：

   ```text
   192.168.1.0/24
   ```

   如果你的路由器不是这个网段，改成实际网段：

   ```powershell
   .\allow-lan.ps1 -LanSubnet '192.168.50.0/24'
   ```

### 安全检查

执行后运行：

```powershell
Get-NetFirewallRule -DisplayName 'Sunshine*' | ForEach-Object {
    $addr = $_ | Get-NetFirewallAddressFilter
    [PSCustomObject]@{
        Name = $_.DisplayName
        Remote = $addr.RemoteAddress -join ','
        Enabled = $_.Enabled
    }
} | Format-Table -AutoSize
```

预期至少有：

```text
Sunshine TCP (WireGuard)   10.8.0.0/24
Sunshine UDP (WireGuard)   10.8.0.0/24
Sunshine TCP (LAN)         192.168.1.0/24
Sunshine UDP (LAN)         192.168.1.0/24
```

不应存在：

```text
RemoteAddress = Any
```

---

## 6. Moonlight 配对

1. 手机安装 Moonlight。
2. 手动添加主机。
3. 第一次连接时，Moonlight 显示 PIN。
4. 在电脑浏览器打开：

   ```text
   https://localhost:47990
   ```

5. 进入 PIN 页面，输入手机显示的 PIN。
6. 起设备名，完成配对。

配对是按设备证书做的。  
**后续改 IP 不需要重新配对。**

---

## 7. Moonlight 参数推荐

### 在家 / 同一 WiFi

```text
IP：192.168.1.2
WireGuard：关闭
Resolution：1080p
Frame Rate：60fps
Bitrate：8000-15000 Kbps
Video Codec：H.264 或 HEVC
```

### 外出 / 3Mbps VPS

```text
IP：10.8.0.2
WireGuard：开启
Resolution：1080p
Frame Rate：30fps
Bitrate：2000 Kbps
Video Codec：H.264
```

如果仍提示 `slow connection`：

```text
2000 Kbps → 1500 Kbps → 1000 Kbps
```

### 外出 / VPS 已升级到 10Mbps 固定带宽

```text
IP：10.8.0.2
WireGuard：开启
Resolution：1080p
Frame Rate：30fps
Bitrate：5000-7000 Kbps
Video Codec：H.264 或 HEVC
```

---

## 8.  Moonlight 单入口限制

Moonlight 按主机 UUID 去重。  
同一台电脑的两个 IP：

```text
192.168.1.2
10.8.0.2
```

**不能在同一个 Moonlight App 中作为两个独立主机长期共存。**

现象：

- 手动添加第二个 IP，会覆盖第一个；
- 自动发现也只显示一个；
- 这是 Moonlight iOS 的设计限制，不是配置错误。

推荐方式：

```text
只保留一个主机记录，按场景编辑 IP。
在家改成 192.168.1.2，关 WireGuard。
外出改成 10.8.0.2，开 WireGuard。
```

备选方式：

```text
安装两个不同的 Moonlight 客户端，例如 App Store 版 + TestFlight 版，
每个 App 保存一个 IP。
```

TestFlight 是否可装取决于当时名额，不作为主方案。

---

## 9. 验收清单

### 本机检查

运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\check-status.ps1
```

确认：

- `sunshine.exe` 正在运行；
- Sunshine 的 `SessionId` 是你当前正在使用的桌面会话；
- 防火墙规则来源不是 `Any`；
- WireGuard 网卡 metric 不是过低值，建议 250；
- 日志尾部没有持续抓屏失败。

### Moonlight 检查

- [ ] 能连上并显示桌面
- [ ] 手机操作电脑有反应
- [ ] 画面持续更新，不冻结
- [ ] 连续 10 分钟不提示 `slow connection`
- [ ] 在家场景连 `192.168.1.2`
- [ ] 外出场景连 `10.8.0.2`
- [ ] Sunshine Web UI 中编码器正常工作

---

## 10. 常见问题

| 现象 | 常见原因 | 处理 |
|---|---|---|
| `Unable to connect` | 防火墙 Profile 不匹配 | 运行 `fix-profile.ps1` |
| `add host manually could not connect to host` | Sunshine 没运行 / 防火墙没放行 / IP 错 | 运行 `check-status.ps1`，确认 IP 和规则 |
| 连上后黑屏 | Sunshine 在 Session 2 或桌面锁屏 | 解锁桌面，必要时运行 `move-to-session1.ps1` |
| 手机能操作，画面不更新 | 同 WiFi 却走 VPS，或码率过高 | 同 WiFi 用 `192.168.1.2` 并关 WireGuard；外出降到 2Mbps |
| `slow connection` | VPS 带宽不足 | 3Mbps VPS 固定 2Mbps / 30fps |
| 看到虚拟手柄 | Moonlight 输入叠加层 | 从顶部下滑呼出菜单隐藏，不是故障 |
| 画面噪点 / 马赛克 | 码率偏低或无线信号差 | 5GHz WiFi 优先；逐步调整码率 |
| 升级 Sunshine 后公网暴露 | MSI 重建 `Any` 规则 | 重新运行 `remove-open-rules.ps1` |
| `WSASendMsg() failed: 10022` | 常见于连接初始化；低码率可恢复则主要看带宽 | 降码率验证；不要只看这一条就下结论 |

---

## 11. 安全建议

- Sunshine Web UI 必须设置密码。
- 防火墙规则不要改成 `RemoteAddress = Any`。
- VPS 安全组只放行 SSH 和 UDP 51820，不要把 Sunshine 端口暴露到公网。
- Sunshine 端口只在 Windows 本机防火墙中放行给：
  - `10.8.0.0/24`
  - `192.168.1.0/24`
- 每个设备使用独立 WireGuard 密钥。
- 不要把 WireGuard 二维码、私钥、密码提交到 Git。

---

## 12. 已知限制

- 3Mbps VPS 是外出串流硬瓶颈，2Mbps / 30fps 是现实可用档位。
- 外出经 VPS 中转，端到端延迟通常 50-100ms，不适合竞技 FPS。
- 同一 WiFi 下请务必走局域网直连，不要绕 VPS。
- Moonlight 单 App 不能同时保留两个入口。
- Sunshine 升级或重装后，必须重新检查防火墙规则。
