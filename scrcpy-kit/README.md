# ws-scrcpy 单实例远控工具包

只投屏并控制**一个安卓模拟器实例**（MuMu / 任意 Android 模拟器或真机），不抓整个 Windows 桌面。用于挂机脚本的日常监控，以及偶尔用异地手机接管某个账号实时操作。

与根目录 `WireGuard + RDP` 方案共用同一条隧道：VPS 仍是唯一中继，两端都不需要公网 IP、不需要 IPv6、不需要打洞成功。

## 与其他方案的分工

| 场景 | 通道 | 带宽 |
|---|---|---|
| 看脚本状态 / 启停脚本 / 改配置 | 根目录 WireGuard + RDP（Windows App） | 极低 |
| 接管某一个模拟器实例 | **本工具包** | 2-3 Mbps |
| 高画质实时玩桌面游戏 / 看全桌面 | `moonlight-kit/` | 5-15 Mbps |

| | ws-scrcpy | RDP | Sunshine + Moonlight |
|---|---|---|---|
| 编码对象 | 单个实例，模拟器内 MediaCodec 硬编 H.264 | Windows 图形指令 + 位图缓存 | 整个桌面，GPU 硬编 H.264/HEVC/AV1 |
| 输入注入 | ADB 注入目标实例 | Windows 会话 | Moonlight → Sunshine → Windows 会话 |
| iOS 端 | Safari 网页 | Windows App | Moonlight iOS |
| 多实例 | 按 `udid` 切换 | 全部窗口 | 全部窗口一起编码 |
| 能操作 Windows | 不能 | 能 | 能 |
| 桌面会话依赖 | 不依赖，可锁屏 | 需专业版 + 密码 + NLA | 必须 Session 1、不能锁屏 |

**代价**：只有 H.264 且由浏览器解码，没有 HEVC/AV1 和原生 App 的输入映射成熟度；只能控模拟器，改脚本配置要另开 RDP。

## 架构

```
MuMu 实例 ←adb→ PC 上的 ws-scrcpy (Node.js) ←HTTPS/WSS over WireGuard→ iPhone Safari
                                                    ↑
                                             经 VPS 中转
```

## 前置条件

1. 已按根目录完成 WireGuard 部署：被控端 `10.8.0.2`，`AllowedIPs = 10.8.0.0/24`，`PersistentKeepalive = 25`
2. Windows 上有 Node.js（推荐 18/20/22 LTS）、git、openssl（Git for Windows 自带 `usr\bin\openssl.exe`）
3. 模拟器的 `adb.exe` 可用，且已开启 ADB 调试
4. iPhone Safari 需支持 WebCodecs（较新的 iOS）；HTTPS 是硬要求

## 一、部署

### 步骤 1：获取源码并构建

```powershell
# 若 git 走代理失败，可直接下载 master.zip 解压
git clone --depth 1 https://github.com/NetrisTV/ws-scrcpy.git D:\ws-scrcpy
cd D:\ws-scrcpy
Copy-Item ..\scrcpy-kit\build.config.override.json .
npm install --ignore-scripts --no-audit --no-fund
npm run dist:prod
```

`--ignore-scripts` 是必需的：`node-pty` 是硬依赖，它的 install 脚本在没有 Python / VS 生成工具链的机器上、以及 Node 24 下会报 `spawn EINVAL`。关掉 `INCLUDE_ADB_SHELL` 后不需要它的原生二进制。

`build.config.override.json` 三个开关的含义：

| 开关 | 值 | 原因 |
|---|---|---|
| `SCRCPY_LISTENS_ON_ALL_INTERFACES` | `false` | 强制走 `adb forward` 代理；模拟器只监听内部接口，且更安全 |
| `INCLUDE_ADB_SHELL` | `false` | 避开 `node-pty` 原生编译 |
| `USE_QVH_SERVER` | `false` | 不需要 iOS 真机投屏 |

`USE_WEBCODECS`、`USE_BROADWAY`、`USE_H264_CONVERTER`、`USE_TINY_H264` 保持默认开启，作为 iOS Safari 的解码回退。

### 步骤 2：生成证书

```powershell
.\scrcpy-kit\gen-cert.ps1
```

会生成 `D:\ws-scrcpy\certs\cert.pem` 和 `key.pem`，含 `IP:10.8.0.2` 的 SAN。**私钥不要提交到 git。**

### 步骤 3：写运行配置

把 `config.example.yaml` 复制为 `D:\ws-scrcpy\config.yaml`，路径按实际安装位置改：

```yaml
runGoogTracker: true
runApplTracker: false
server:
  - secure: true
    port: 8443
    options:
      certPath: D:/ws-scrcpy/certs/cert.pem
      keyPath: D:/ws-scrcpy/certs/key.pem
```

`WS_SCRCPY_CONFIG` 环境变量必须指向这个文件。

### 步骤 4：防火墙

```powershell
.\scrcpy-kit\firewall-rules.ps1
```

ws-scrcpy **官方明确没有任何层级的鉴权**，而 Windows 常已有 `Node.js JavaScript Runtime` 的 `Any` 放行规则。所以显式加一条 Block 规则覆盖局域网，只允许 `10.8.0.0/24`（即经过 WireGuard 认证的 peer）访问 8443。

### 步骤 5：启动与自启

编辑 `start.cmd` 里的 `WS_ROOT`、`ADB_DIR`、`NODE_EXE` 三个变量，复制到 `D:\ws-scrcpy\start.cmd`。它会设置 PATH、`WS_SCRCPY_CONFIG`、`adb connect` 三个实例，然后启动服务。

注册登录自启：

```powershell
$a = New-ScheduledTaskAction -Execute 'D:\ws-scrcpy\start.cmd'
$t = New-ScheduledTaskTrigger -AtLogOn -User "$env:COMPUTERNAME\$env:USERNAME"
$s = New-ScheduledTaskSettingsSet -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit ([TimeSpan]::Zero)
Register-ScheduledTask -TaskName 'ws-scrcpy' -Action $a -Trigger $t -Settings $s -Force
Start-ScheduledTask -TaskName 'ws-scrcpy'
```

服务会监听 `0.0.0.0:8443`（靠防火墙收口）。**不需要 `netsh portproxy`**，服务自己完成 `adb forward`。

### 步骤 6：连接模拟器实例

MuMu 12 每个实例有独立 ADB 端口，用自带 adb 连接：

```powershell
$adb = 'D:\mumu\MuMu Player 12\nx_main\adb.exe'
& $adb connect 127.0.0.1:16384
& $adb connect 127.0.0.1:16416
& $adb connect 127.0.0.1:16480
& $adb devices
```

`emulator-5554` 一类是 adb 自动发现的同一批实例别名，网页里会重复出现，按 `127.0.0.1:xxxxx` 选即可。

## 二、iPhone 一次性准备

1. WireGuard App 激活隧道（拿到 `10.8.0.x`）
2. Safari 打开 `https://10.8.0.2:8443/ws-scrcpy-ca.crt`（把 `cert.pem` 复制成这个名字放到 `dist/public/`），允许下载描述文件
3. 「设置 → 通用 → VPN 与设备管理」安装 → 「关于本机 → 证书信任设置」开启**完全信任**
4. 不做这步的表现是"设备列表有、画面全黑"

## 三、每次连接

**电脑端**：WireGuard 隧道激活 → 确认模拟器实例在跑 → 确认计划任务 `ws-scrcpy` 为 `Running`。

**iPhone 端**：WireGuard 激活 → Safari 打开 `https://10.8.0.2:8443/`：

1. 设备列表选一个 `127.0.0.1:xxxxx` 实例
2. 接口下拉**必须选 `proxy over adb`**
3. 播放器优先 WebCodecs，不行换 Mse / TinyH264 软解
4. 设置面板里有 `Bitrate`（0.5-8 Mbps）和 `maxFps`：3Mbps VPS 先设 **2 Mbps / 30fps**，卡顿就降到 1.5 或 1 Mbps
5. 点视频开始，触摸即注入该实例；切账号只需回到列表换一条 `udid`

Safari 切后台会挂起 WebSocket，回前台需重连，实时操作期间别切后台。

## 四、验收清单

```powershell
.\scrcpy-kit\check-status.ps1
```

确认：WireGuard 有 handshake 与 keepalive、计划任务 Running、8443 在监听、防火墙只放行 WireGuard 网段、`adb devices` 有实例、`https://10.8.0.2:8443/` 返回 200。

进一步验证视频链路（`scrcpy_initial...` 初始包说明推包、启动、adb 代理全通）：

```javascript
const WS = require('ws');
const w = new WS('wss://10.8.0.2:8443/?action=proxy-adb&remote=tcp%3A8886&udid=127.0.0.1%3A16384&path=/',
                 { rejectUnauthorized: false });
w.on('message', d => console.log(d.toString('hex').slice(0, 80)));
setTimeout(() => { w.close(); process.exit(0); }, 6000);
```

设备列表 WebSocket：`wss://10.8.0.2:8443/?action=goog-device-list`。

## 五、踩过的坑

| 现象 | 原因 | 解决 |
|---|---|---|
| `npm install` 报 `spawn EINVAL` | `node-pty` install 脚本，缺工具链 / Node 过新 | `npm install --ignore-scripts` + `INCLUDE_ADB_SHELL=false` |
| 页面能开、画面全黑 | 用了 HTTP，或自签证书没信任 | 必须 HTTPS + iOS 完全信任；SAN 需含 WireGuard IP |
| 设备列表空 | `adb connect` 掉了或 adb 不在 PATH | `start.cmd` 已自动重连；检查 `adb devices` |
| 选接口后连不上 / 黑屏 | 没选 `proxy over adb` | 模拟器 `wlan0` 是内部地址 `10.0.2.15` |
| 设备条目重复 | adb 自动发现 `emulator-XXXX` 别名 | 只选 `127.0.0.1:xxxxx` |
| 画面噪点、卡 | 码率超过 VPS 带宽 | 降 Bitrate / maxFps；别和 Sunshine 同时跑满 |
| 手机能操作、画面不更新 | Safari 后台挂起 WebSocket | 回前台重连 |
| 连上后模拟器/普通上网断 | WireGuard 指标过低 + DNS | 按根目录方案设 metric 250、DNS `223.5.5.5` |
| 服务重启后实例消失 | 模拟器未启动 | 服务随登录自启，但模拟器要先起来 |

## 六、安全建议

- ws-scrcpy 无内置鉴权，边界是 **WireGuard peer 认证 + 防火墙**；以后若 WireGuard 里加入不信任的 peer，要补一层令牌反代
- `certs/key.pem`、WireGuard 私钥、二维码都不要提交到 git
- 证书有效期由 `gen-cert.ps1 -Days` 决定，到期需重签并在 iPhone 上重新信任
- 保持 `AllowedIPs = 10.8.0.0/24` 分流，模拟器游戏流量走本地宽带，避免多开 + 异地 IP 触发风控
- 8443 只监听 WireGuard 网段，不要映射到公网或 VPS 端口

## 七、文件清单

| 文件 | 用途 |
|---|---|
| `README.md` | 本文档 |
| `build.config.override.json` | 构建开关模板，复制到项目根目录 |
| `config.example.yaml` | HTTPS 运行配置模板 |
| `gen-cert.ps1` | 生成带 IP SAN 的自签证书 |
| `firewall-rules.ps1` | 只放行 WireGuard 网段、阻断局域网 |
| `start.cmd` | 启动器（设置 PATH、adb connect、启动服务） |
| `check-status.ps1` | 一键验收隧道、任务、端口、防火墙、ADB、HTTPS |
