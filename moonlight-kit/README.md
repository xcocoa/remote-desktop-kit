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
| `restore-mumu-windows.ps1` | 串流结束后恢复全部 MuMu 窗口的全局钩子脚本 |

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

---

## 13. 单实例接管（替代 ws-scrcpy 网页端）

网页端（Safari + `https://10.8.0.2:8443/`）每次要选设备、`proxy over adb`、播放器、码率，还要信任自签证书且 Safari 切后台会挂起 WebSocket。改为在 Moonlight 里点一个应用磁贴直接进入某个 MuMu 实例。

### 原理

Sunshine 没有窗口级捕获（`capture=ddx` 用 DXGI Desktop Duplication、`capture=wgc` 用 `CreateForMonitor`，都是整块显示器），`apps.json` 的 `output` 是 stdout 而不是显示器，`output_name` 是全局设置。所以"只传一个模拟器"靠两件事配合：

1. `sunshine.conf` 把唯一的 `\\.\DISPLAY1` 在串流期间降到 `1280x720`（刷新率不变），断开后自动恢复；
2. `apps.json` 每条磁贴用 `mumu-cli.exe control -v <实例索引>` 把目标实例显示并铺满整块屏，同时隐藏其它实例。

外出仍是 `2000 Kbps / 30fps / H.264`（3Mbps VPS），与 ws-scrcpy 的 2-3Mbps 相当；Moonlight 还可选 HEVC 与硬件解码。

### 配置

`C:\Program Files\Sunshine\config\sunshine.conf`（Web UI 是真相源；直接改文件需要管理员权限并重启 Sunshine）：

```ini
capture = ddx
encoder = amdvce
amd_usage = ultralowlatency
amd_rc = vbr_latency
output_name = {912c1281-9c30-5596-8b92-8e7509248dc7}
dd_configuration_option = ensure_only_display
dd_resolution_option = manual
dd_manual_resolution = 1280x720
dd_refresh_rate_option = disabled
dd_config_revert_on_disconnect = enabled
dd_config_revert_delay = 2000
max_bitrate = 3000
max_stream_resolution = 1280x720

# Restore every MuMu window after the stream ends (covers all instances).
global_prep_cmd = [{"do":"","undo":"powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"C:\\Program Files\\Sunshine\\config\\restore-mumu-windows.ps1\""}]
```

`output_name` 必须填 `dxgi-info.exe` 或 `sunshine.log` 里的 `device_id`（GUID），不是 `\\.\DISPLAY1`。`capture=ddx` 是因为 WGC 与 Sunshine 服务模式不兼容。`dd_config_revert_delay` 设为 2000（2 秒），断开后很快恢复 2560x1440，配合下面的全局钩子恢复窗口。若短暂断线重连出现分辨率抖动，调回 5000 并把钩子脚本延时改成 7。

`dd_resolution_option=manual` 不需要 Moonlight 开 "Optimize game settings"（`auto` 才需要）。`dd_refresh_rate_option` 是**独立**开关：默认 `auto` 会把物理屏刷新率改成客户端请求的 FPS，而这台显示器只列出 `1280x720@60Hz`（`WmiMonitorListedSupportedSourceModes` 查不到 30Hz），所以设 `disabled` 保持 60Hz，靠 Moonlight 的 30fps 控制帧率即可；只写 `dd_manual_refresh_rate` 而不设 `dd_refresh_rate_option=manual` 是无效的。

`C:\Program Files\Sunshine\config\apps.json` 里每个实例一条，形状相同、只换 `-v <n>`：

```json
{
  "name": "MuMu 0",
  "detached": [
    "\"D:\\mumu\\MuMu Player 12\\nx_main\\mumu-cli.exe\" control -v 0 launch",
    "\"D:\\mumu\\MuMu Player 12\\nx_main\\mumu-cli.exe\" control -v 3 hide_window"
  ],
  "prep-cmd": [
    { "do": "\"D:\\mumu\\MuMu Player 12\\nx_main\\mumu-cli.exe\" control -v 0 show_window",
      "undo": "\"D:\\mumu\\MuMu Player 12\\nx_main\\mumu-cli.exe\" control -v 3 show_window" },
    { "do": "\"D:\\mumu\\MuMu Player 12\\nx_main\\mumu-cli.exe\" control -v 0 layout_window -px 0 -py 0 -sw 1280 -sh 720",
      "undo": "" }
  ],
  "wait-all": true,
  "auto-detach": true,
  "exit-timeout": 5,
  "image-path": "desktop.png"
}
```

- `launch` 必须放 `detached`：`cmd` 会被 Sunshine 跟踪生命周期，控制器秒退就会结束串流。
- `prep-cmd` 任一 `do` 失败会直接中止启动，所以里面只放 `show_window` 与 `layout_window`；隐藏"另一个实例"也放 `detached`，因为 `hide_window` 对未启动的实例会返回 `-201 player not running`，放进 `do` 会让整个磁贴启动失败。`MuMu 3` 磁贴把 `detached` 第二条换成 `control -v 0 hide_window`，其余 `-v` 换成 3。
- **不要把 `hide_window` 放进 `undo`**：`undo` 在应用关闭/会话终止时执行（受 `dd_config_revert_delay` 影响，断开约 2 秒后），会让刚关掉 Moonlight 后桌面上的模拟器窗口凭空消失。
- 隐藏"另一个实例"放 `detached`，对应的 `undo` 用 `show_window` 把**另一个实例**恢复（`MuMu 3` 磁贴则 `-v 0`），这样退出串流后两个窗口都在桌面。`undo` 失败不影响启动；`show_window` 对未启动的实例返回 `-201`，无害。若窗口已被旧配置藏住，用 `mumu-cli.exe control -v <n> show_window` 找回，实例进程本身没退出。
- 实例索引查 `mumu-cli.exe info -v all`；`layout_window` 的 `-sw/-sh` 若含标题栏/工具栏导致未铺满，按实测微调或隐藏工具栏。

### 串流结束后自动恢复全部窗口

分辨率 `2560x1440 → 1280x720 → 2560x1440` 的切换会让 Windows 重排窗口。实测出现过退出串流后某个模拟器窗口没恢复：进程还在、`mumu-cli.exe info -v all` 里 `main_wnd` 也在，但 `MainWindowHandle=0`，用 `mumu-cli.exe control -v <n> show_window` 才能找回。原来的 `apps.json` 的 `undo` 只做 0↔3 互切，漏掉其它实例。

`sunshine.conf` 的 `global_prep_cmd` 是全局预备命令，`do` 留空会被跳过，`undo` 在应用终止时执行，对所有磁贴生效。把 `restore-mumu-windows.ps1` 放到 `C:\Program Files\Sunshine\config\` 并挂到 `undo`：

```powershell
param([int]$DelaySeconds = 4)

# Sunshine restores the original display mode dd_config_revert_delay (2s)
# after disconnect. Wait for that before restoring MuMu windows.
Start-Sleep -Seconds $DelaySeconds
& 'D:\mumu\MuMu Player 12\nx_main\mumu-cli.exe' control -v all show_window
```

- `-v all` 覆盖全部实例，不再依赖磁贴两两互切。
- 延时 4 秒 > `dd_config_revert_delay` 2 秒，保证在分辨率恢复**之后**才显示窗口，否则会被二次重排弄丢。
- `undo` 是同步等待的，下次启动磁贴会多等约 4 秒；且 `undo` 在应用终止时才跑，可能滞后到下次启动磁贴，断开后不会立刻恢复。
- 改完需管理员权限重启 `SunshineService` 才生效。

### 手机端

Moonlight 只保留一条主机记录（按场景改 IP），设置 `720p / 30fps / 2000 Kbps / H.264`，并**保持 "Optimize game settings" 开启**：`dd_resolution_option` 的显示自动化依赖客户端上报 `optimizeGameSettings`，关掉可能静默不切分辨率且日志无报错。开 WireGuard → Moonlight → 点 `MuMu 0` 或 `MuMu 3` 磁贴 → 全屏画面即该实例；退出流后点另一磁贴切换。Safari、8443、自签证书都不再使用。

### 代价与注意

- 串流期间物理屏被改为 1280x720（刷新率保持 60Hz），断开后自动恢复。
- 整屏抓取，任务栏/通知理论上仍可能入画；靠窗口铺满 + 隐藏其它实例基本消除，不是窗口级隔离。
- 触摸经 Moonlight → Sunshine → Windows SendInput 注入到前台窗口，不是 ADB 注入，多点触控与 MuMu 按键映射弱于 ws-scrcpy。
- 切实例要退出流重新点磁贴（几秒），不如网页端 udid 下拉即时。
- 必须 Session 1 且不能锁屏；**串流期间不要用 Windows App / RDP**（`fSingleSessionPerUser=1`，RDP 登录会接管 console 会话导致 Sunshine 黑屏）；Windows App 只用于改脚本配置。
- 不要与 ws-scrcpy 同时满码率跑（3Mbps VPS 会堵死）。ws-scrcpy 保留但不开机自启，作为兜底。
- `C:\Program Files\Sunshine\config` 只有 SYSTEM/Administrators 可写：改完配置需管理员权限重启 `SunshineService` 才生效。
