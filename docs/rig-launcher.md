# 主力机启动器（`Play-MyRig.cmd`、`scripts\play-rig.ps1`）

它是 `victory.exe play` 外面的一层包装：先看这台电脑的情况，再按算出来的设置启动游戏。它不改兼容层，也不改游戏文件：它只是挑选项和 `--set` 开关、检查上次为什么失败，并在运行期间盯着游戏进程。

```powershell
.\Play-MyRig.cmd                                    # 双击：先检查，再开玩
.\scripts\play-rig.ps1 -Exe 'D:\MyDump\game_scarlett_master.exe'   # 只需一次，路径会被记住
.\scripts\play-rig.ps1 -Check                       # 只做检查、显示设置和命令
.\scripts\play-rig.ps1 -Summary                     # 最近一次运行的日志：帧率、卡顿、内存、崩溃
```

它是在这台电脑上、为这台电脑写出来的：

| | |
|---|---|
| CPU | Intel Core i5-13600K：6 个快核（12 线程）+ 8 个慢核 |
| 显卡 | GeForce RTX 4080 16 GB，驱动 621.40 |
| 内存 | 32 GB DDR5（跑在 4800 MT/s；条子标称 5600） |
| 系统 | Windows 10 22H2（构建 19045），`victory.exe` 旁的 D3D12 Agility 运行时 1.614 |
| 磁盘 | 游戏副本在 NVMe 上 |
| 显示 | 2560x1440 @ 240 Hz，硬件加速 GPU 计划已开 |

它每次启动都从电脑读取信息再决定，所以在别的机器上也能挑出合理的设置；但下面列出的实测依据来自这一台。

## 这台电脑上两次运行暴露的问题

两次都用单独的 `victory.exe`（Series X、原生 1440p、DLSS Quality、不开帧生成）。

1. **提交内存不够用了。** 六秒后兼容层就警告宿主内存压力，只剩 3.9 GB 可提交（Windows 的提交上限 = 内存 + 页面文件：这里是 47.8 GB，固定 16 GB 页面文件，而已经有约 20 GB 被其他程序占着）。两分钟后，89 条 `no shared buffer ... 0x8007000E` 警告以 `a host command list did not close` 收尾，运行结束。这就是 [windows-memory.md](windows-memory.md) 里说的那种失败。
2. **进世界后卡在每秒 2–3 帧**约 30 秒，显卡占用只有 9 % 左右。驱动在第一次构建这个世界的管线（日志里的管线库：结束时共 662 条）。着色器预加载可以提前把它们建好。

## 它怎么处理

| 在这台电脑上做什么 | 为什么 |
|---|---|
| 如果有 `victory.exe` 还在跑就先不启动，并提议结束它 | F1 菜单里的 SAVE AND RESTART 可能留下一个没有窗口的进程，一直占着内存 |
| 检查可用提交量：希望有约 32 GB，不够就列出谁占得最多 | 上面那次崩溃 |
| 可用 32 GB 以下时 `VICTORY_PIPELINE_WORKERS=4`，26 GB 以下时 `2`（兼容层自己这里选的是 8） | windows-memory.md 里那些 32 GB 的报告都是在建管线时耗尽的；fxceless #777 限制的也是这些工作线程。预加载之后游玩中要建的管线就很少了 |
| 建议把页面文件调到让提交上限达到 内存 + 32 GB（这里即 32,768 MB 或「系统托管」） | 这一步只能你自己做：sysdm.cpl，然后重启 |
| 每个 `victory.exe` 与显卡驱动组合预加载一次着色器（`play --preload`），先问你 | 上面那段 2–3 帧的卡顿；这两者一变，管线就不一样 |
| DLSS 帧生成 2 倍 | RTX 40 且开了 GPU 计划；兼容层渲染接近 30 帧，流畅度就靠它 |
| `VICTORY_TEXTURE_ROOM_PERCENT=84` | 启动器默认的 80 会给帧生成留显卡预算的 1/5，那是按 12 GB 卡定的；它实际只需约 2 GB，所以 16 GB 卡留 2.4 GB 就够，剩下的给贴图 |
| Series X、原生 1440p、DLSS Quality、不锁帧 | 显示器是 2560x1440 @ 240 Hz |
| 游戏日志显示开始出帧 15 秒后把窗口改成无边框全屏，F1 重启后再来一次（窗口出现后 3 秒做，有一次启动卡在 DirectStorage 初始化；`-NoFullscreen` 则不动窗口） | 兼容层把窗口塞在屏幕内（这里是 2488x1400），会把 2560x1440 的画面缩下去；全屏才能逐像素显示。帧生成也需要窗口有焦点 |
| 每次运行后写一份摘要，并在 `%LOCALAPPDATA%\victory\rig-runs.csv` 记一行 | 这样改设置可以测量，而不是靠猜 |

这些设置以选项和 `--set` 开关的形式交给 `victory.exe play`，所以 F1 菜单里的 SAVE AND RESTART 会保留它们。F1 保存过的值仍然优先，跟每次启动时一样。

它还会提示那些只有你能改的事：BIOS 里 XMP/EXPO 没开（这个兼容层受 CPU 限制，内存速度有影响）、省电电源计划、游戏装在机械盘或 SATA 盘上。

## 快核与慢核（`-Cores pcores`）

兼容层已经把自己那些「一帧要等」的线程固定在快核上（`VICTORY_FAST_CORES`，`crates\victory-gpu\src\cores.rs`；这里日志显示 `fast=12 of=20`）。游戏自己的线程交给 Windows，而 Windows 10 没有 Thread Director 来引导它们。

`-Cores pcores` 把游戏进程的默认 CPU 集合设为快核，于是所有没自己指定亲和性的线程都优先进快核：游戏自己的线程，也包括兼容层的管线、流式加载和命令列表翻译线程。这是偏好，不是硬亲和掩码。默认关闭，因为 `cores.rs` 在列表翻译线程上测到的结论相反（同时运行的线程数比快核还多，慢核反而闲着），而且在这台电脑上还没实测过。要对比：

```powershell
.\scripts\play-rig.ps1                  # 跑同一段，然后
.\scripts\play-rig.ps1 -Cores pcores    # 同样再跑一次
Import-Csv $env:LOCALAPPDATA\victory\rig-runs.csv | Format-Table
```

或者让启动器替你交替跑并记分：

```powershell
.\scripts\play-rig.ps1 -Try cores      # 每次启动选目前跑得少的那个变体
.\scripts\play-rig.ps1 -Try room       # 贴图额度：启动器默认 80 % 对比 16 GB 卡的 84 %
.\scripts\play-rig.ps1 -Compare        # 按设置取中位数，双方各满三次后给结论
```

`-Compare` 只统计在游戏里待了一分钟以上的运行，把小于中位帧率 3 % 的差异视为噪声，还会报告游戏吃掉了多少 Windows 提交量（开始时可用量 减去 运行期间采样到的最低可用量，每 5 秒一次）。上面那两个 32 GB / 26 GB 阈值就该拿这个来校准：它们来自一次崩溃的运行。

摘要里的数字取自兼容层自己每秒一行的帧时间记录。高于每秒 125 帧的秒（菜单、加载画面）被排除在外；「低于 10 帧」计入卡顿。

## 实时监视（`scripts\watch-rig.ps1`，或 `-Watch`）

只读、低于普通优先级、每 5 秒一次：最新的运行日志、Windows 提交量、游戏进程和 `nvidia-smi`。每分钟（`-ReportEvery`）输出一行：渲染帧率（中位数与最慢的 5 %）、低于 10 帧的秒数、可用提交量、游戏内存与 CPU、显卡负载、显存、温度和功耗；着色器预加载期间则改为输出其进度。一旦发生（且每分钟不超过一两次）：提交量低于 5 GB、兼容层的内存压力与 out-of-memory 行、日志中的错误、连续 15 秒低于 10 帧、显卡到 84 度、以及卡死（游戏日志 60 秒没动，`VICTORY_LOG=warn` 时不算；或 Windows 判定其窗口 15 秒无响应）。游戏结束后输出一行总结。

## 被留下的进程

启动前，启动器会列出每个 `victory.exe` 及其身份：游戏（`play` / `run`）、着色器预加载，或它的某个管线工作线程（`warm`）。它只提议结束那些真正被遗留的：没有窗口的游戏，或父进程已消失的预加载/工作线程（窗口被关掉、预加载被杀，都会留下这种）。有窗口的游戏、父进程还在的预加载或 warm 运行，只列出、不动：那可能是别人正在做的事。

## 测试

```powershell
Invoke-Pester .\scripts\tests      # Pester 3.4（Windows 10 自带）或更新的 3.x / 4.x；约 3 分钟
```

它们把启动器和监视器作为独立进程，对专门编译的替身 `victory.exe` 运行，使用临时的 `VICTORY_HOME`：不碰游戏文件，也不读取或改动任何真实配置。覆盖范围：日志摘要（崩溃、关闭、排除菜单）、`-Compare`（结论、噪声、运行次数太少）、带逗号的 `-Set`、`-Check` 不启动任何东西、被遗留进程与进行中的工作、预加载的退出码（提前停止、正常完成）、跳过选项、运行记录文件新增列且保留旧行、以及监视器的运行结束行。未覆盖：真实游戏、窗口切换和快核偏好（见上文）。

## 选项

| 选项 | 说明 |
|---|---|
| `-Exe`、`-Victory` | 游戏的 exe 与 victory.exe；记在 `%LOCALAPPDATA%\victory\rig-launcher.json` |
| `-Check` | 只做检查、显示设置和命令，不启动 |
| `-Summary [-Log <文件>]` | 只看某次运行的摘要 |
| `-Cores layer` / `pcores` | 见上文 |
| `-Dlss`、`-Res`、`-FrameGen 0..6`、`-NoFrameGen`、`-SeriesS`、`-Fps` | 覆盖它挑的值 |
| `-Preload auto` / `yes` / `no` | 着色器预加载。auto 会问：是 / 这次跳过 / 本版本都跳过（会记住）。只有 victory.exe 的预加载进程以 0 退出才算完成；提前停止的话，下次启动会告诉你已建了多少管线并提议继续 |
| `-Try cores` / `room`、`-Compare` | A/B 测试与对比（见上文） |
| `-NoFullscreen` | 窗口保持兼容层给的样子 |
| `-Watch` | 另开一个窗口跑 `scripts\watch-rig.ps1` |
| `-Set VICTORY_X=1` | 追加或覆盖任意开关（在 cmd 里用 `-Set "VICTORY_A=1,VICTORY_B=2"`） |
| `-Yes` | 所有提问都取默认答案 |

---

**QQ 交流群：913918345**
