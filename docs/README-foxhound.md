# foxhound（中文）

[VIctory](https://github.com/Marvisak/VIctory) 的一个 fork。VIctory 是一个兼容层，用**你自己**提供的文件在 Windows 上原生运行某款 Xbox Series 游戏。foxhound 针对 **NVIDIA RTX** 显卡调优：用 DLSS 超分和 DLSS 帧生成替换游戏自带的超分，Series X 档以原生 2560x1440 输出，场景切换时的卡顿更少。

> **本仓库不含任何游戏文件、代码或素材。** 你需要自己合法获得的游戏副本。foxhound 与游戏开发商、发行商以及 NVIDIA 均无关联，也未获其背书。详见 [docs/asset-policy.md](docs/asset-policy.md)。

## 当前状态

在一台电脑上实测：Windows 11、Ryzen 7 7800X3D、32 GB 内存、**RTX 4070 SUPER 12 GB**、NVMe SSD；游戏为 Xbox Series 版 **v1.0.2.1**，Series X 档，2560x1440 输出，DLSS Quality。帧时间是兼容层自己的计数，除特别说明外均为开场场景。

| | 帧时间 |
|---|---|
| 开场游玩 | 34–37 ms（27–30 帧）；由我们每帧的 CPU 工作量决定 |
| 开场过场 | 中位数 36–38 ms，95 分位 49–58 ms，没有一帧超过 100 ms |
| 开阔水面（第一次开船） | 约 47 ms（21 帧）；这里由显卡决定 |
| 开 `-FrameGen` | 游戏渲染的每一帧显示两次（presented 2x） |
| 内存 | 显存约 8 GB；32 GB 内存够用，64 GB 更舒服 |

已知的问题：

- **没有光追。** 游戏在自己的计算着色器里追踪间接光、反射和灯光阴影。这些是关的（`VICTORY_BVH_BUILDER=1` 可以打开：目前约 3 帧，画面也是坏的）。间接光和不透明表面的反射用估算值代替：房间是亮的，但反射是糊的，过场里还可能透出天空的亮色。
- **省掉的 pass：** 热浪/内散射 pass（它会把像素抹成块，水面上也是）和 decal 堆的碎片整理（每帧 5.6 ms 显卡时间）。`VICTORY_LEAVE_OUT` 里能查到名字。
- **卡顿：** 过场里游戏流式加载时，偶尔有单帧 70–190 ms。
- **帧率：** 游戏本身跑 30 帧。`-Fps 60` 允许每 1/60 秒起一帧，但兼容层每帧自身就要约 33 ms，所以仍在 30 附近。60 帧是目标。
- **每个新构建第一次运行都会卡顿**，因为驱动在编译管线（见下文 *预热*）。

## 环境要求

- Windows 10 或 11（x64）、支持 AVX2 的 CPU、32 GB 以上内存、SSD。
- 一块 NVIDIA GeForce RTX 显卡和较新的驱动（帧生成需要 RTX 40 及以后，且开启硬件加速 GPU 计划）。任何支持 Shader Model 6.6 和 mesh shader 的 Direct3D 12 显卡都能不带 DLSS 跑这一层。
- **你自己的**游戏 Xbox Series 版 v1.0.2.1 副本（含 `game_scarlett_master.exe` 的目录）。其他构建也可能启动，但那些映像补丁（1440p 输出、FidelityFX 路径、帧率）会逐字节校验它们改动的位置，遇到不一致的构建就不动。
- [Rust](https://rustup.rs)（工具链在 `rust-toolchain.toml` 里锁定，rustup 会自动拉取），以及带「使用 C++ 的桌面开发」的 **Visual Studio Build Tools**（MSVC 和 Windows SDK）。
- DLSS 需要 NVIDIA 的 **Streamline SDK**（见下）。由你自己下载；本仓库里没有任何 NVIDIA 的东西。

## 编译

```powershell
git clone https://github.com/readmet3xt-lab/foxhound
cd foxhound
cargo build --release --locked -p victory
```

诊断构建（帧时间线、抓帧、GPU 计时）是可选的：
`cargo build --locked --profile diag -p victory --features diagnostics`。

## 配置

1. **指向你的副本。** 把 `victory.example.toml` 复制成 `victory.toml`（已 git 忽略），把 `game_dir` 设成你的游戏副本目录。文件务必放在本仓库**之外**，否则工具会拒绝运行。

   ```toml
   [paths]
   game_dir = 'D:\Games\MyDump'
   ```

2. **DLSS（可选，RTX 上推荐）。** 从 <https://github.com/NVIDIA-RTX/Streamline/releases> 下载 Streamline SDK 发布包（测过的是 `streamline-sdk-v2.14.16.zip`；它遵循 NVIDIA 的 RTX SDK 许可，由你自己接受），解压到仓库**之外**，然后让 foxhound 指向它的 `bin\x64` 目录：

   ```powershell
   [Environment]::SetEnvironmentVariable('VICTORY_STREAMLINE_DIR', 'D:\sdk\streamline-sdk-v2.14.16\bin\x64', 'User')
   ```

   可以不启动游戏先验证：`target\release\victory.exe upscaler-check --device`（帧生成加 `--present`）。详情见 [docs/dlss.md](docs/dlss.md)。没有 Streamline 时，启动器就不带 DLSS 运行。

3. **提前翻译着色器**（几分钟，foxhound 每出一个新构建做一次）：

   ```powershell
   $env:VICTORY_HOST_WAVE = '32'   # NVIDIA 是 32 lane 的 wave；AMD 上不要设
   target\release\victory.exe shaders
   ```

## 运行

```powershell
.\scripts\play-foxhound.ps1 -Exe 'D:\Games\MyDump\game_scarlett_master.exe'
```

| 选项 | 说明 |
|---|---|
| *（无）* | Series X 档、2560x1440、DLSS Quality（若已配好 Streamline）、所有修复开启 |
| `-Dlss off` / `dlaa` / `balanced` / `performance` | 用游戏自带超分，或换一种 DLSS 模式 |
| `-FrameGen` | DLSS 帧生成（多用约 1.4 GB 显存） |
| `-SeriesS` | Series S 档：内部 1280x720，更快更糊 |
| `-Res 1080to1440` / `4k` | 场景 1080p 由游戏放大 / 原始 3840x2160 输出 |
| `-Build diag` | 诊断构建 |
| `-More @{VICTORY_X='1'}` | 追加或覆盖任意开关 |

全屏：先启动游戏，再在另一个窗口运行 `.\scripts\fullscreen.ps1`（无边框，尺寸为游戏所在显示器的尺寸）。

日志在 `%LOCALAPPDATA%\victory\logs`，存档在 `%LOCALAPPDATA%\victory\data`。关闭游戏窗口即退出。

### 预热（每个构建或每个驱动一次）

构建的第一次运行会在游玩过程中编译管线，因而卡顿。运行会把游戏创建的每条管线记下来（`VICTORY_PIPELINE_BOOK=1`，启动器已设）；之后一次性提前建好：

```powershell
$env:VICTORY_HOST_WAVE = '32'
target\release\victory.exe warm
```

NVIDIA 驱动把编译好的管线**按程序路径**缓存：从另一个文件夹跑同一个构建会从冷启动开始。

## 值得了解的开关

每个 `VICTORY_...` 开关在代码读取它的地方都有注释说明。启动器的完整集合在 `scripts/play-foxhound.ps1`；下面是 foxhound 新增或改动过的：

| 开关 | 启动器 | 说明 |
|---|---|---|
| `VICTORY_DLSS`、`VICTORY_DLSS_MODE` | `quality` | 通过游戏的 FidelityFX 派发走 DLSS 超分 |
| `VICTORY_FRAMEGEN` | 关（`-FrameGen`） | DLSS 帧生成，HUD 之前的画面带标记 |
| `VICTORY_NATIVE_1440P` | 开 | Series X 渲染并输出 2560x1440（映像已打补丁） |
| `VICTORY_SOFT_VIEWS` | `copies` | 游戏平铺堆的页映射不走 Windows view：场景切换不冻住 |
| `VICTORY_WC_NO_BACK`、`_MIN_KB` | `1`、`1024` | 写入大的 write-combined 副本的着色器数据不回拷 |
| `VICTORY_GPU_RO_SKIP`、`_CHECK` | 开（`0` 关）、关 | 从着色器 UAV 写声明里减去 GPU 只读（`PAGE_GRAPHICS_*`）子区间；`_CHECK=1` 保留完整区间，并在 GPU 比较到其中有写入时告警 |
| `VICTORY_AMBIENT`、`VICTORY_AMBIENT_SPECULAR` | `0.8`、`1` | 间接光与反射的估算值（无光追） |
| `VICTORY_EARLY_DEPTH` | 开 | 像素程序保留主机的 early depth 测试 |
| `VICTORY_PRELUDE_UPLOADS`、`VICTORY_SHOW_NEW_LATER`、`VICTORY_TABLED_REREAD` | 开 | 贴图上传顺序与槽位变化（闪烁、设备丢失） |
| `VICTORY_SYNC_IN_PLACE`、`VICTORY_SPANS_QUICK`、`VICTORY_HEAP_SYNC_AT_SUBMIT` | 开 | 更省的描述符堆记账 |
| `VICTORY_PORT_CONSTANTS` | 关 | 原地读取游戏的常量堆：省 CPU，但 12 GB 卡上显卡随后会等（整体更慢） |
| `VICTORY_SPARE_SCALE` | 关 | `--set VICTORY_SPARE_SCALE=1`：占用低于 85 % 且无内存压力时，把空贴图块限制在 DXGI 预算的 1/32，以整 64 MiB 块计，并为成熟 target 和八个 staging 块留底（最多 64）；`0` 保持旧上限 |
| `VICTORY_FRAME_INTERVAL_MS` | 关 | 实验性：把游戏自带的 30 帧设置改成更高的速率 |
| `VICTORY_BVH_BUILDER` | 关 | 游戏的光追（慢、画面坏） |

## 工作原理与测量结果

- [docs/architecture.md](docs/architecture.md)：这一层由哪些部分组成。
- [docs/findings.md](docs/findings.md)：支撑各项选择的测量数据。
- [docs/dlss.md](docs/dlss.md)：DLSS 与帧生成。
- [docs/fork-ray-tracing.md](docs/fork-ray-tracing.md)：游戏的光追与光照估算。
- [docs/replay.md](docs/replay.md)：录一帧并回放。
- [docs/asset-policy.md](docs/asset-policy.md)：本仓库可以放什么、不可以放什么。

## 参与

欢迎 issue 和 pull request。绝对不要附上或提交游戏里的任何东西：文件、dump、着色器转储或提取的数据。描述故障要技术化。`cargo xtask policy`（也是 `.githooks/` 里的 pre-commit 钩子）会检查素材政策。

## 致谢

这是一棵别人工作的树，上面加了更多；历史都保留着，从别处取来的提交会写明提交和作者。

- **[VIctory](https://github.com/Marvisak/VIctory)**，作者 Marvisak 及贡献者：加载器、运行时服务、Direct3D 12 后端和着色器重编译器。
- **[fxceless/victory-fork](https://github.com/fxceless/victory-fork)** 以及它的 pull request 所属的各位。
- **[avatarmanz/VIctory-7900XTX](https://github.com/avatarmanz/VIctory-7900XTX)**：提交线、写守卫、中继，以及本 fork 起步时依赖的大量性能工作。
- **[codec-d/cool_fox](https://github.com/codec-d/cool_fox)**：本 fork 的取基来源。
- **[DexNom/VIctory](https://github.com/DexNom/VIctory)**：原生 1440p 输出、Series X 上的 FidelityFX 路径、光追修复。
- **[Belobug/VIctory-Belobug-AMD](https://github.com/Belobug/VIctory-Belobug-AMD)**：光照估算、渲染器移植（常量堆原地读、堆记录）、贴图上传顺序、帧率开关；移植来的提交都标明了来源。
- **[FQY55kai/ZJOU-VICTORY](https://github.com/FQY55kai/ZJOU-VICTORY)**、**[myokex/victory-amd](https://github.com/myokex/victory-amd)**（以及 Spexivus、joroyt 和 tightfall）、Joshua Odom、**Geckomacabre** 和 **cxy0072019-sketch**。
- 读过 **[XCL](https://github.com/ivall/xcl)**（GPL-2.0-only），了解同一款游戏在另一个兼容层下的表现；这里没有它的代码。
- NVIDIA Streamline、DLSS 和 Reflex 属于 NVIDIA；运行时从你提供的文件夹加载。
- 本 fork 相当一部分代码是用 [Claude Code](https://claude.com/claude-code) 写的。

## 许可

GPL-3.0-or-later，与 VIctory 一致。见 [LICENSE](../LICENSE)；唯一不在覆盖范围内的文件在 [docs/asset-policy.md](docs/asset-policy.md) 中命名。

---

**QQ 交流群：913918345**
