# Linux 与 Proton（实验性）

2026-11-27 在一台 Linux 电脑上首次运行的记录。本项目仍是面向 Windows 写的。这些运行时间很短，**不**说明游戏在 Proton 下稳定或可玩。

## 测试环境

| | |
|---|---|
| 系统 | CachyOS，内核 7.3.6 |
| 显卡与驱动 | GeForce RTX 5080，NVIDIA 620.73.04 |
| 构建 | 提交 `29d8dbf`，在 Linux 上用 `cargo-xwin` 交叉编译 |
| 启动器 | `umu-launcher` |
| 设置 | Series X 档、关 DLSS、帧生成未置就绪 |

## 在 Linux 上编译

锁定的工具链目标是 MSVC。装好 `clang`、`lld` 和 [cargo-xwin](https://github.com/rust-cross/cargo-xwin) 后：

```sh
cargo install --locked cargo-xwin
cargo xwin build --release --locked -p victory --target x86_64-pc-windows-msvc
```

`cargo-xwin` 会下载微软的 C 运行时和 Windows SDK，它们受微软许可条款约束。

产物随后位于 `target/x86_64-pc-windows-msvc/release/victory.exe`。

## 运行

用你自己的游戏副本。把三条路径改成你的：

```sh
env GAMEID=umu-default \
    WINEPREFIX="$HOME/Games/victory-prefix" \
    PROTONPATH="$HOME/.local/share/Steam/steamapps/common/Proton - Experimental" \
    umu-run /path/to/victory.exe \
    play /path/to/dump/game_scarlett_master.exe --dlss off --no-framegen-ready
```

日志在 prefix 内的 `drive_c/users/steamuser/AppData/Local/victory/logs`。

### 在 systemd 用户服务运行期间记录内存

服务活动期间，在它 cgroup 之外的另一个终端运行采样器。把单元名换成你试验时用的。

```sh
unit=example-trial.service
group=$(systemctl --user show --property=ControlGroup --value "$unit")
test -n "$group" && python3 scripts/linux_cgroup_sample.py "/sys/fs/cgroup$group" --seconds 90 > host.csv
```

采样器每秒刷一行 CSV：宿主可用内存、宿主与服务的内存压力、服务内存、swap、任务数和控制器事件。它直接从 procfs 和 cgroup v2 读取，不依赖 Wine 和显卡工具。缺失的控制器值留空字段，并在 `errors` 里给出原因。目录描述符会在服务被移除的过程中钉住最初的实例。UTC 与单调时间戳便于与同一次开机下的 journal 对照。

## proton-cachyos 下的着色器编译器崩溃

| Proton | vkd3d-proton | 发生了什么 |
|---|---|---|
| `proton-cachyos` 11.0-20261015 (slr) | 3.1.0 | 两次运行都在一分钟左右或更短内崩溃 |
| Proton Experimental 11.0-20261123b | 3.2.0 | 把下面两个着色器都建出来并继续 |

用 `proton-cachyos` 时，Proton 日志（`PROTON_LOG=1`）显示 NVIDIA 着色器编译器（`libnvidia-gpucomp`）内部出现非法指令：

```text
err:vulkan:vkCreateComputePipelines Exception 0xc000001d in Unix call.
```

每次运行中，都有一个翻译后的计算着色器在兼容层日志里后面没有 `host pipeline` 行，所以它很可能是触发点（驱动不会点名）：

1. 第一次运行：`4e296b1885c37b29`；
2. 第二次运行，把它加进 `VICTORY_LEAVE_OUT` 之后：`8bb272e763f76148`。

换到 Proton Experimental 后就没再出现，而且两个着色器都没有被排除。两套环境的差异不止 vkd3d-proton 版本，所以究竟是哪一处差异起作用并不清楚。

Experimental 那次运行持续了两分钟多一点，日志里约 670 条宿主管线。在第 90 秒左右检查时，Proton 日志里没有这类错误。运行以 `title suspended; ending the title` 结束。

如果你必须留在另一个 Proton 上，可以跳过着色器，代价是它绘制或计算的东西没了。保留启动器本来就排除的两个：

```sh
--set VICTORY_LEAVE_OUT=02384a60fda6f2d0,731a39171b568298,<hash>
```

这样只越过了第一个着色器，随后卡在第二个。

## 还看到的现象

- 兼容层日志里出现 `no host pipeline library: pipelines are not kept`，Proton Experimental 下也有。
- `--preload` 跑过一次。Proton 日志显示 `vkd3d-proton` 打不开它缓存的写入文件（`Failed to open stream archive write file exclusively`），大概是多个进程同时在编译。Proton 下预加载能保住多少尚未测量。
- 一次短运行里完整的 `PROTON_LOG=1` 日志就到了约 290 MB。`PROTON_LOG='-seh,-unwind'` 能让它小得多。
- 在 Wine 内部读 Linux 数据的代码要注意：`Z:\proc\self` 指向 wineserver，而不是读它的那个进程（经 Z: 盘打开的文件由 wineserver 查找）。进程自己的条目是 `/proc/<它的 Linux pid>`。
- 采样型性能分析器（`VICTORY_PROFILE`）在 Wine 下几分钟内就把游戏弄停：它会挂起游戏的线程去读栈。`perf record -p <pid>` 从内核采样，不暂停任何东西。

## 两次运行之间的已编译管线

在 `umu-run` 下没有任何东西设置 NVIDIA 的着色器磁盘缓存（Steam 会为它自己的游戏设置），而 vkd3d-proton 的缓存只保留 SPIR-V，于是每次运行都要重新编译所有管线：游玩三分钟时，NVIDIA 的编译器（`libnvidia-gpucomp`）占 CPU 采样的 46 %（`perf`），其中 17 % 在游戏自己的线程上。给驱动一个自己的文件夹和它能接受的容量：

```sh
export __GL_SHADER_DISK_CACHE=1
export __GL_SHADER_DISK_CACHE_PATH="$HOME/.cache/victory/nvidia"
export __GL_SHADER_DISK_CACHE_SIZE=4294967295   # 小于 4 GiB
export __GL_SHADER_DISK_CACHE_SKIP_CLEANUP=1
export VKD3D_SHADER_CACHE_PATH="$HOME/.cache/victory/vkd3d"   # 一个可写文件夹
```

设成 16 GiB（`17179869184`，2^34）时缓存没有被写入，像是被按 32 位读成了 0。有了缓存之后，第二次运行在第 90 秒还有 237 条管线在建，而第一次在两分钟时有 508 条，并且早一分钟就没有在建的了（RTX 3080 Ti，驱动 620.73.04）。

## 窗口不是无边框时画面是糊的

不开 `VICTORY_FULLSCREEN=1` 时，游戏的窗口被塞进工作区（在 1440p 屏幕上看 2560x1440 画面时是 2488x1400），交换链拉伸进去，于是每一帧都被重采样。`VICTORY_FULLSCREEN=1` 让它在屏幕尺寸上无边框，画面逐像素显示。

## Wine 自带的 HLSL 编译器

Wine 内置的 `d3dcompiler_47` 会拒绝 victory 运行时编译的若干辅助着色器，而且它接受 `[RootSignature(...)]` 却不把它写进代码，于是 vkd3d-proton 的 `CreateRootSignature` 以 `E_FAIL` 失败（没有 `RTS0` 部分）。那些从代码里读根签名的辅助功能因此关闭：深度平面的 pass、保持显卡唤醒、scatter、上传检查、瓦片外观。为它们准备的 DXC 回退在单独的 pull request 里。也不要用 winetricks 装 `d3dcompiler_47`：对这些着色器来说它太老了。

## DLSS 超分（不启动游戏也能验证）

`Get-NVIDIA-DLSS.cmd` 和内置下载都调用 Windows PowerShell，而 Proton prefix 里没有。`scripts/get-nvidia-dlss.sh` 在 Linux 上做同样的事（curl 和 python3）：从 NVIDIA 的 GitHub 取 Streamline 发布包，把那八个文件和 NVIDIA 的许可放到 `victory.exe` 查找的位置，即 prefix 里的 `%LOCALAPPDATA%\victory\nvidia-sdk\Streamline\bin\x64`。文件就位后启动器不会再去下载。

```sh
scripts/get-nvidia-dlss.sh "$HOME/Games/victory-prefix"
```

2026-11-28 用 `victory upscaler-check --device` 验证过，它在替身贴图上跑 DLSS，不需要游戏文件：

| | |
|---|---|
| 系统 | CachyOS，内核 7.3.5 |
| 显卡与驱动 | GeForce RTX 3080，NVIDIA 620.73.04 |
| 构建 | 提交 `63b902f`，在 Linux 上用 `cargo-xwin` 交叉编译 |
| Proton | Proton Experimental 11.0-20261123b、`umu-launcher`、`PROTON_ENABLE_NVAPI=1` |

- `sl.interposer.dll` 过了签名校验（Wine 下的 `WinVerifyTrust`），Streamline 也校验了它各插件的签名。
- `DLSS Super Resolution loaded streamline=2.14.16 ngx=310.9.16`，随后 `DLSS ran three times on stand-in textures; the device is fine` 和 `Streamline shut down: ok (0)`。
- 帧生成被报告为不支持，与 RTX 30 卡上的情况一致。
- Streamline 的日志显示 Proton 下内存预算为 0.00 GB。
- Streamline 仍会启动驱动的 `nvngx_update.exe`（NVIDIA 的模型更新器），尽管没有加载任何下载来的插件。

在 `umu-run` 下，检查自己的输出到不了终端；
`umu-run cmd /c "C:\victory.exe upscaler-check --device > C:\check.txt 2>&1"` 可以把它们写进文件。`VICTORY_STREAMLINE_DIR` 用 Windows 路径，例如 `C:\users\steamuser\AppData\Local\victory\nvidia-sdk\Streamline\bin\x64`。

### RTX 30 卡上的 MFG Unlocker

`scripts/get-mfg-unlocker.sh` 把 [MFG Unlocker](https://github.com/dashdogy/MFG-Unlocker) v1.7.2 取到 prefix 的 `%LOCALAPPDATA%\victory\mfg-unlocker`，校验用的 SHA-256 与 `get-mfg-unlocker.ps1` 相同。`upscaler-check` 不像 `play` 那样加载模组，所以检查时把它作为 `winmm.dll` 放在 `victory.exe` 旁，并设 `WINEDLLOVERRIDES='winmm=n,b'`（环境同上，2026-11-28）：

- Streamline 于是报告支持帧生成，加载它、打开它，并把 Reflex 低延迟打开。
- 却没有生成任何帧：`upscaler-check --device --present` 报告 `180 presents, 180 with it on, 180 frames shown by it`，每次 present 时 Streamline 都记 `[sl.dlss_g] NGX create feature failed 0xbad00002`。模组自己的状态一直停在 `route=pending`。`Rtx30FlipMetering=0` 时也一样。

所以在这套环境里，MFG Unlocker 并不能给出帧生成；RTX 20 和 30 卡上正确的路是 FSR 3 帧生成。为什么 Proton 下 NGX 拒绝该特性，没有查明。

## 未测试

游戏内的 DLSS、帧生成（DLSS 或 FSR 3）、HDR、其他显卡与驱动、RTX 20 卡上或游戏内的 MFG Unlocker，以及长时间游玩。DLSS 是否需要 `PROTON_ENABLE_NVAPI=1` 也未试。

## RTX 4090 上的长时间运行（2026-11-28）

第二台电脑，两天里玩了几个小时，其中以无头方式测量的运行有 9 到 16 分钟。哪些有用、哪些没用、哪些还没解决。

| | |
|---|---|
| 系统 | Arch，内核 7.3.6-zen，i9-14900KF，62 GB |
| 显卡与驱动 | GeForce RTX 4090，NVIDIA 620.73.04 |
| Proton | Proton Experimental 11（`proton runinprefix`，不经 Steam），跑在 `gamescope` 3.17 里 |
| 设置 | Series X 档，DLSS quality（1706x960 到 2560x1440），DLSS 帧生成 2 倍 |

### 头、贴图和光照缺失：vkd3d-proton 3.2.0

用 Proton Experimental 自带的 vkd3d-proton（3.2.0）时，有七个计算着色器始终没变成管线。stderr 里有 `thread 'victory-pipelines-N' has overflowed its stack`（在 dxil-spirv 里），线程随后空转不占 CPU，兼容层日志停在 `(7 being made)`。游戏里人没有头，许多表面没有贴图，光照也是错的。这些着色器是：

`17829ac71aab4e8d`、`32ed072b9f845048`、`559d9f0184e15fe3`、`a1b20bc47e3c9597`、`afeea48bbb9913ad`、`e8c962358d862e3f`、`fdd56d97a806bcca`

把线程栈加到 64 MB 没用。vkd3d-proton master（`71cae091b`，以及它 CI 构建里的 `d3d12.dll` 和 `d3d12core.dll`）把它们全建出来了，约 1930 条管线，画面正确。这两个文件放在 `victory.exe` 旁：配 Proton 的 `d3d12=n` 覆盖，会优先搜索程序自己的文件夹。

### 显卡挂死：Xid 13、Xid 109，然后是游戏的看门狗

运行在 2 到 14 分钟后结束：内核日志里有 `Xid 13`（MMU 故障）或 `Xid 109`（CTX SWITCH TIMEOUT），30 秒后游戏自己在 `+0x23cf683` 崩溃（它对显卡停止响应的看门狗，#628）。`VKD3D_CONFIG=breadcrumbs` 和 `descriptor_heap_robustness` 各有几次管用、几次不管用。

```sh
VKD3D_DISABLE_EXTENSIONS=VK_NV_raw_access_chains
```

在这里把它们止住了。Marvisak/VIctory#542 发现，开着这个扩展时 NVIDIA 和 vkd3d-proton 会绕回一个 32 位缓冲偏移，读到缓冲区之外 4 GiB 处（那里 9 次运行全部如此）。自那以后：两次 16 分钟、六次 9 到 10 分钟，外加若干小时游玩，没有再出现一次 Xid 13 或 109。帧率上的代价在这里测不出来，因为游戏受 CPU 侧限制。

仍未解决：序章之后的追车过场（`int_chase`）里，从某个存档出发的几乎每次运行都会在 25 到 30 秒左右撞上 `Xid 31`（`MMU Fault: ENGINE GRAPHICS ... GPCCLIENT_GCC faulted @ 0x5_8d249000`，几乎总是这个地址）；画面停住，30 秒后游戏的看门狗在 `+0x23cf683` 结束它。帧生成开或关、有或没有显存预算、`VK_NV_raw_access_chains` 开或关，都出现过。（本记录早先的版本把运行末尾的 `Xid 31` 当作进程被拆除所致；那些其实就是这个故障。）

`VKD3D_CONFIG=no_descriptor_heap` 把它止住了：从那个存档穿过该过场 4 次全通过，而不设时几乎每次都故障。vkd3d-proton master 自 2026-10-22 起默认使用 `VK_EXT_descriptor_heap`；vkd3d-proton#3197 在 RTX 4090 上记录了同样的 `GPCCLIENT_GCC` 故障（其中一个地址相同，`0x6_01492000`）。这里帧率没有可测的下降。

### Wine server：内存视图放在树里

原版 Wine server 在每次 map/unmap 时都要遍历该进程全部视图的链表才能找到一个内存视图（Wine bug 60868，上游在 `3217449b1f` 修了，但 Proton Experimental 11.0-20261112 里没有）。游戏会维持几万个视图。用 Proton 自己的 Wine 提交加上 BrayanOfficiel/VIctory-linux 的 `wineserver-view-tree.patch` 编译的 server（各两次运行，同存档，追车过场）：19.1 和 19.3 帧，对照 13.7 和 15.3；每帧准备时间 30 ms，对照 54 到 88；低于 8 帧的帧 0 行，对照 5 和 12 行。

在知道这些之前，`VICTORY_VRAM_BUDGET_MB=12000` 能让运行更持久。NVIDIA 的 Linux 驱动不像 Windows 那样把内存挪到系统内存，所以在 Linux 上把预算设得比显卡可用量高，比在 Windows 上更糟。把扩展关掉后，24 GB 卡上设 19000 也撑住了。

### 只有窗口变化才出新帧（嵌套 gamescope）

在嵌套的 `gamescope`（SDL 后端，跑在 Hyprland 上）里，只有工作区切换时才显示新帧。改成经 gamescope 的 WSI 层 present 就解决了：

```sh
ENABLE_GAMESCOPE_WSI=1 VK_LOADER_LAYERS_ENABLE=VK_LAYER_FROG_gamescope_wsi_x86_64
```

### 不要改的东西

- `VICTORY_SCREEN_WAIT_MS=0`：全屏 pass 会在管线还没建好时就发出去；画面变成深褐色，光照消失。
- `VICTORY_FAULT_UNLOCKED=1` 配 `VICTORY_GUARD_HOT=50`：之所以试，是因为慢帧主要来自写监视和守卫（见下）；游玩中游戏一分钟内死了两次，都是往受保护的页写。
- #168 的那组贴图开关（`VICTORY_TEXTURE_CATCHUP` 和三个 `*_MS`）：试它们的那次运行在一分钟后崩溃。

### 预热后的重启

新构建第一次启动后，兼容层会重启游戏一次。这个重启是一条 PowerShell 命令（`Start-Sleep 3; & victory.exe play ...`）；这里它从来没把游戏再启动起来（很可能是 Wine 的 `powershell.exe`，未核实），于是对玩家来说游戏就是结束了。`--set VICTORY_WARMUP_RESTART=0` 让它不重启直接启动；此后的帧率与重启后一样。

### 帧率

序章、读档后那 10 分钟，无头模式下 25 到 28 帧（1080p 窗口，1440p 输出）；1440p 游玩中约 20 帧，DLSS 帧生成让显示的帧数翻倍。显卡大部分时间是闲的。慢场景（室外、追车）里单帧要 100 到 400 ms：按兼容层自己的分解，几乎全耗在提交线程上——它向写监视和守卫询问游戏写了什么（`GetWriteWatch`、`VirtualQuery`、`VirtualProtect` 以及缺页全都经过 Wine 的模拟和同一把锁）。同一存档的四次运行里有一次没能恢复，掉到 0.2 帧好几分钟，看起来像挂死。`VICTORY_CARD_AWAKE=0` 和 `VICTORY_WIDE_THREADS=4` 在一个没出这问题的会话里是开着的；只有一个会话，不能证明有用。

另外：#207 的占位修复在这里把帧率从 18.6 提到 20.5；DLSS 超分和帧生成在 Proton 下能用（日志里 Streamline 的 `setDynamicMFGParams failed` 错误没有造成可见影响）；#937 的 PlayStation 按键提示在 Wine 下能构建并应用（2.5 秒）。

## 16 GiB 内存的 RTX 4060 笔记本上跑 Wine

Wine 相关改动把物理页文件作为后备这件事做成了可选。用较新的 Wine 时，用 `VICTORY_FILE_BACKED_PAGES=1` 打开。它使用所配置缓存目录下的 `physical-pages` 子目录。想换位置，就在 `victory.toml` 的 `[paths].physical_pages_dir` 指向检出目录之外的绝对目录。请选真实磁盘文件系统而不是 tmpfs；为几 GiB 被触碰的页留足磁盘余量。文件创建或段映射失败会报成分配失败，不会悄悄退回内存重试。关闭时 Windows 和普通 Wine 的页面文件后备不受影响。

文件后备的段永远没有资格被原生 GPU 导入。它们的视图走宿主副本，即使开了 `VICTORY_PORT_CONSTANTS` 也一样。单靠原生堆创建成功在 Wine/NVIDIA 上不构成一致性保证。最后持有该后备文件的页令牌、别名或保留的 DirectStorage 窗口决定它的生命周期；普通的最终释放会删除它。杀掉整个 Wine 进程树可能留下 delete-on-close 文件。不要删除属于活动进程的后备文件。

两处编译器修正避免了加大工作线程栈：来自 [#1103](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/1103) 的迭代式有序决策图求值，以及来自[上游 #2309](https://github.com/Marvisak/VIctory/pull/2309) 的单锁存 DXIL 循环规范化。后备策略沿用[上游 #2519](https://github.com/Marvisak/VIctory/pull/2519)，并按本 fork 的段窗口与原生导入路径做了调整。这些改动不改变 wave 语义、不新增着色器排除，也不关闭游戏的看门狗。

在 Wine 11 / NVIDIA 590.48.1 / RTX 4060 笔记本上做的定点检查：

- 配置与文件段别名/令牌/窗口生命周期的回归测试通过。
- 循环着色器检查在物理适配器上校验全部 384 个输出字。
- 原始计算着色器 `fdd56d97a806bcca` 在正常工作线程栈大小下通过校验并创建了原生管线，在原版 vkd3d 上也一样。基线能生成并通过 SDK 校验，但在创建原生管线时栈溢出。这次回放不声称发生了任何原始程序的 GPU dispatch。
- 生产用的 scatter 更新和一个 128 KiB 的文件后备别名夹具在原版 vkd3d-proton `2576c0b4adfae4a` 上通过。后者检查三轮「提交时 CPU→GPU 刷新、GPU 复制/回写、之后的 CPU 别名写入」；它不涉及游戏的着色器 dispatch 或自动回收。
- 文件导入门会拒绝不合格和过期的段代次。

要跑那个可选的硬件文件复制回归，把 `VICTORY_TEST_PAGE_DIR` 设成 Windows 测试进程可见的可写磁盘目录，然后运行
`cargo test -p victory-gpu --lib file_backed_aliases_preserve_gpu_copies_and_later_cpu_writes -- --ignored --nocapture --test-threads=1`。
该测试需要真实的 D3D12 设备，不会悄悄跳过。这些定点结果本身不足以说明世界加载完成、光照正确、可操控或帧率持续。

一次带守卫的原版 vkd3d 游戏检查显示出了选账号界面，一次实测确认推进到了加载画面。第一次加载试验在 87 秒时停在该实验设定的 10 GiB 可用磁盘下限，不是撞到内存上限。

清理掉过期的生成产物后，加载试验在 `nvidia-smi` 超出守卫的两秒期限时停止。最后几次成功的采样仍有约 6.6 GiB 可用内存和 4.0 GiB 全局 GPU 占用。Wine 作用域停止后遥测恢复；所查询的内核区间里没有 GPU 故障或复位。这并不说明发生了 GPU 执行挂死，也不代表可玩。外部资源守卫必须保持开启。

[fork #1199](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/1199) 和[上游 #542](https://github.com/Marvisak/VIctory/pull/542) 里描述的 `VKD3D_DISABLE_EXTENSIONS=VK_NV_raw_access_chains` 变通，在这里通过了针对原版 vkd3d 的定点 GPU 复制/scatter 检查，但没能阻止加载期遥测停止。它并不能证明修好了这台笔记本剩下的卡顿。

### 渲染观察与剩余的性能瓶颈

2026-11-28，用户在这台 RTX 4060 笔记本 / 16 GiB 的 Wine 主机上，用上述改动、本 fork 既有的游玩默认值、文件后备页、关闭原生导入、原版 vkd3d `2576c0b4adfae4a` 和 raw-access-chain 变通，观察到了看起来正确的渲染画面。本 fork 关闭的 BVH builder、环境光估算和两处既有着色器排除依然存在：视觉上说得过去的画面不等于渲染完全正确。这不是能指出「决定性补丁」的受控对比。

同一次运行的 cgroup 达到了 9,216 MiB 的内存上限，出现 114 次 `max` 事件，没有 OOM 或 OOM kill。约 200 秒时，I/O 压力报告 `full avg10=39.27`；采样到游戏与 DirectStorage 线程在 `folio_wait_bit_common` 和 `balance_dirty_pages` 里等待。这些观察指向明显的分页/回写停顿，而不单是 GPU 执行时间或特定 inode 的问题。采样到的 GPU 占用峰值为 5,903 MiB，可用内存最低 2,349.6 MiB。不要靠提高内存上限来掩盖这个压力。

诊断监视器在其内核日志查询超过三秒后停止了那次运行；在那次观察中游戏没有报告崩溃。确切的内核区间里没有 GPU 故障/复位或 OOM 特征。一次对 `/proc/PID/syscall` 的诊断读取被拒绝并产生了审计消息，该读取已从本地观察器中移除。定时截图错过了用户看到的那个场景。可操控性、持续帧率、长时间稳定性和经过配对验证的性能提升仍未证实。

---

**QQ 交流群：913918345**
