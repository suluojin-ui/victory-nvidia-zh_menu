# 排障

这里是 issue 里问得最多的问题和当初给出的答案。开新 issue 之前，先更新到[最新 release](https://github.com/trustno1-coder/VIctory-NVIDIA/releases/latest)，再在下面找你的报错。很多在旧版本上报告的崩溃早就修了。

## 报问题之前

请把出问题那次运行的**两份日志都**附上。没有日志我们只能猜。把 `%LOCALAPPDATA%` 粘到文件资源管理器地址栏就能进去。

- **运行日志**，在 `%LOCALAPPDATA%\victory\logs\`：最新的 `victory-nvidia-play-<日期>-<时间>-<编号>.log`。窗口启动时会在 `Log: ...` 那行显示它的路径。
- **崩溃日志**：`%LOCALAPPDATA%\VIctory\data\7952987A\crashes.log`，以及 `%LOCALAPPDATA%\VIctory\data\7952987A\temp\` 下最新的 `victory-<日期>-<时间>-<编号>.crash.log`（如果那次运行产生了的话）。

另外请说明：

- 用的是哪个 release（自己编译的话说提交号）；
- 显卡、驱动版本、内存、Windows 版本（10 还是 11，具体构建号）；
- 什么时候发生的：刚启动、菜单、加载中，还是游玩中（具体位置）。

**直接附日志文件本身**，只截最后几行的图不算。绝对不要附游戏目录里的任何东西。

如果你的崩溃已经有人报过（同样的报错，或 `crashes.log` 里同样的 `+0x...` 地址），把日志补到那个 issue，别开新的。

## 启动即崩

### `0x887E0003`，"The D3D12 SDK version configuration of the host exe is invalid"

日志里常见配着 `D3D12SerializeVersionedRootSignature`。Windows 拒绝启动 Direct3D 12，因为 `victory.exe` 请求的微软 Direct3D 12 运行时版本不存在。

- **更新到 v2026.11.27.6 或更高。** 更早的 release 总是请求 1.614（.4 和 .5 里的修复没生效）。从 .6 起，exe 请求实际存在的那个版本：旁边 `D3D12` 文件夹里的，或者 Windows 自带的。
- 来自整合包或别家教程的 `D3D12` 文件夹（1.618、1.620）配 .6 及以后没问题。

### Windows 10 上崩在 `+0xb5a5f8`

Windows 10 自带的 Direct3D 12 只支持到 Shader Model 6.5，会拒绝游戏的部分着色器，而那些需要 6.6。`victory.exe` 使用微软较新的运行时（D3D12 Agility SDK，即 `D3D12Core.dll`，从 nuget.org 下载约 22 MB），放在它旁边的 `D3D12` 文件夹里。

- 用 v2026.11.27.6 或更高版本时，Windows 10 上首次启动会提示下载。
- 手动下载：在 `victory.exe` 所在文件夹打开命令提示符（在该文件夹的资源管理器地址栏输入 `cmd`），执行 `victory.exe get-d3d12`。

Windows 11 用自带运行时，什么都不需要。

### 加载画面刚过就报 "Failed to allocate upload buffer"

完整一行是 `D3D12 XDXR Error: Failed to allocate upload buffer`。在 v2026.11.27.4 中已修：exe 现在一启动就预留游戏光追需要的内存区间。请更新到最新 release。

### GTX 10 系或 GTX 16 系显卡

日志里会出现 `mesh shader support mesh=false`，或者某个 bindless 计算着色器被 `E_INVALIDARG` 拒绝。这些卡跑不了这个游戏：它使用 mesh shader 和 bindless 资源，而这些卡没有。改设置也没用。需要 RTX 20 系或更新的显卡。

### AMD 和 Intel Arc 显卡

本分支只在 NVIDIA 显卡上构建和测试过。在 AMD 和 Intel 显卡上，NVIDIA 卡不崩的地方它可能崩，而且常常崩在显卡驱动里。带日志的报告仍然欢迎。

### 首次启动大约 20 秒后游戏自己关了

这是故意的。每个新版本第一次启动会跑约 20 秒做预热，画面顶部会说明，然后自动重启游戏。如果它关掉后没回来，手动再启动一次 `victory.exe`：第二次会直接进去。

### 微软 Defender 把 `victory.exe` 报成木马

误报：`victory.exe` 没签名，又会在内存里加载并修改游戏的 exe，看起来就像恶意软件干的事。想确认你这份是正式发布的，可以对一下 release 页面上公布的 SHA-256：

```
certutil -hashfile victory.exe SHA256
```

也可以自己从源码编译（见 [README](../README.md)）。

## 操作

### 游戏对鼠标没反应

按 **F1**，把 **MOUSE CAPTURE** 设成 **ON**，保存。之后游戏就能拿到鼠标。

### 手柄不工作

游戏读的是 Xbox 风格（XInput）手柄。PlayStation 或其他手柄需要经 Steam Input 或 DS4Windows 转成一个。如果 Xbox 手柄也不行，带运行日志开 issue。

### 卡在选账号那里

按键盘 **回车**（或 Xbox 手柄的 **A**）。它会选离线本地用户，游戏继续。

## DLSS 与帧生成

### 帧生成打不开

- **RTX 40 或 50：** DLSS 帧生成需要 Windows 的**硬件加速 GPU 计划**。此时日志会说 `DLSS Frame Generation is not supported here: OS hardware scheduling disabled`。到 设置 > 系统 > 显示 > 显卡 > 更改默认图形设置 里打开，然后重启电脑。
- **RTX 20 或 30：** NVIDIA 没在这些卡上提供 DLSS 帧生成，所以改用 AMD FSR 3 帧生成（最多 2 倍）。它需要 AMD 的 FidelityFX 文件：跑 `victory.exe get-fsr`。
- 只有在游戏窗口有焦点时才生成帧，而且切换后大约要等一秒才出帧。

### 问我要不要下载 NVIDIA 或 AMD 文件时我按了 N

`victory.exe` 会记住这个回答，不再问。要补文件：

- 在 `victory.exe` 所在文件夹打开命令提示符，跑 `victory.exe get-dlss`（NVIDIA 的 DLSS 与帧生成文件）或 `victory.exe get-fsr`（AMD 的 FSR 3 文件）；
- 或者删掉 `%LOCALAPPDATA%\victory\nvidia-sdk\` 或 `%LOCALAPPDATA%\victory\amd-fidelityfx\` 里的 `declined` 文件，重新启动会再问一次。

### `NGX evaluate feature failed 0xbad00005`

如果这行每帧都在刷，说明 DLSS 拒绝了它的输入。更新 NVIDIA 驱动并试最新 release。在 issue 里说明关掉 DLSS（F1 菜单）后问题是否还在。

## 画面与速度

### "1440p output error"

1440p 设置会给游戏打补丁以输出 1440p。它只对 v1.0.2.1 未修改的零售版 `game_scarlett_master.exe` 有效。复制文件不会改动它，但有些整合包带的是改过的 exe。请用你自己游戏副本里的原始 exe。

### 8 GB 显卡上出现黑块、卡顿或低分辨率贴图

日志会显示贴图超出显卡预算。试试 Series S 档（F1 → **CONSOLE** → **SERIES S (FASTER)**）加 DLSS。如果没有 NVIDIA 的文件（见上面的 `victory.exe get-dlss`），游戏会以全分辨率渲染，不做超分。

### 头几次加载时人脸或物体缺失

这些是还没编译的着色器。等着色器缓存有了它们就会出现。想提前编好，在 F1 菜单里选 **PRELOAD SHADERS**（会重启游戏）。

### 光照不对、荧光绿或颜色错误、HUD 大小不对

这些是已知问题，渲染正是目前在处理的重点。目前没有设置能修。留意 release 说明。

### 游玩过程中内存持续增长、帧率下降

在 v2026.11.27.4 中已修（PR #58）。请更新到最新 release。

### C 盘满了

在命令提示符里一次性把 `VICTORY_HOME` 指向别的文件夹：

```
setx VICTORY_HOME D:\victory
```

然后在新窗口启动 `victory.exe`。设置、存档、缓存、日志和下载都会进那个文件夹，而不是 `%LOCALAPPDATA%\victory`。想保留现有内容，先把那个文件夹的内容搬过去。

## 日志里属正常的行

- `HTTP connection blocked destination=submit.backtrace.io:443`：游戏的崩溃上报器是被故意断网的。它不是崩溃原因。
- `first-chance` 异常：游戏可能捕获并恢复。日志最后几行才说明真正让这次运行中断的是什么。
- 预加载时列出的几百个翻译器还处理不了的着色器：预加载仍会完成，游戏在缺少它们的情况下照样跑。
- `slot=0x1c8` 的 "pipeline creation method not implemented"：运行正常的场次里也会出现。

## 不支持

- **Linux**（Wine 或 Proton）：不支持，本分支目前也没有计划。
- **GTX 10 与 16 系显卡**：见上文。

---

**QQ 交流群：913918345**
