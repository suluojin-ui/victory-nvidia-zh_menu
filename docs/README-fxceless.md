> 这是 fxceless/victory-fork 在本分支接手时的 README，保留下来是因为它描述了上游、命令和调试开关。其中关于速度与状态的描述属于那个 fork 和另一台电脑；本分支的情况见 [README](../README.md)。

# VIctory fork（开发中）

[VIctory](https://github.com/Marvisak/VIctory) 的一个开发中的 fork。VIctory 是一个兼容层，用用户自己提供的文件在 Windows 上原生运行某款 Xbox Series 游戏。本 fork 跟随上游 `main`，并加上一批修复，目标只有一个：让游戏的世界在某台特定电脑上正确、可玩地渲染出来。

**本仓库不含任何游戏文件、代码或素材。** 你需要自己的游戏副本。它与游戏的开发商、发行商均无关联，也未获其背书。

## 致谢

- **[VIctory](https://github.com/Marvisak/VIctory)**，作者 Marvisak 及贡献者，是这里一切的基础：加载器、运行时服务、Direct3D 12 后端和着色器重编译器。许可 GPL-3.0-or-later；本 fork 亦然。上游历史在承载本 fork 改动的那个提交之下完整保留。
- **[XCL](https://github.com/ivall/xcl)**，作者 ivall 及贡献者（GPL-2.0-only），被用作参考，了解同一款游戏在另一个兼容层下的表现。受其启发的修复都用 VIctory 的代码重新写过。
- 对某一内存页所有视图的守卫代码出自 **myokex**（[victory-amd](https://github.com/myokex/victory-amd)，提交 `c6dc4d8`），它改编了本仓库 Spexivus 的 pull request #115、joroyt 的修正，以及 tightfall 的 VIctory #1122 的一部分。针对内核读入游戏内存的「旁读」修复出自 **Joshua Odom**（同一 fork 家族的提交 `10ea38e`）。两者在此原样保留，只解决了一处合并冲突。
- 本 fork 的改动用 [Claude Code](https://claude.com/claude-code) 开发。

## 本 fork 的状态（2026-11-25）

**还不能玩：每秒 2.5 到 4 帧，阴影里全是黑的。**
在一台机器上测过：Windows 11、Intel i7-14700KF、NVIDIA RTX 4070 12 GB、32 GB 内存。全程使用 Series X 档。

| 阶段 | 本 fork 的状态 |
|-------|--------------------|
| 启动、菜单、开始画面 | 正常，30 帧（与上游一致） |
| 开场过场 | 从头到尾按顺序播放，有光照：标题卡、制作人卡、夜晚与黄昏镜头 |
| 存档 | 游戏自动存一个检查点并再次载入 |
| 第一个游玩场景（序章） | 能渲染：角色、贴图、天空、阳光下的外景；HUD、暂停菜单和手柄输入可用 |
| 阴影中的光照 | 缺失：游戏的光追反弹光、灯光与太阳的光追阴影还没跑起来，所以阳光没直接照到的地方是黑的 |
| 世界里的帧率 | 2–4 帧：默认每帧 420–450 ms，用较新的开关后 240–350 ms（`VICTORY_RELAY=2`，或 `VICTORY_LATE_WAIT=3 VICTORY_WIDE_BACK=1 VICTORY_CARD_BUFFERS_MIN_MB=1 VICTORY_CARD_BUFFERS_MB=1024`）；最初是每帧 3–6 秒 |
| 稳定性 | 正常运行中没有驱动挂死或设备丢失（wave64 更新引入的一次挂死已找到并修掉：它给 64 lane 程序用的屏障形式现在默认关闭，除非 `VICTORY_WAVE_WIDE=1`） |

### 最新（2026-11-25，当天更晚）

**同一晚的更新：测试机上第一个房间现在渲染正常了**（墙、贴图、人物、灯），每帧 190 到 450 ms（每秒 2 到 5 帧）：画面这块追上来了，帧率还没有。除下面这份清单之外，起作用的是：
- 游戏以裸字节复制进它堆里的描述符记录，在每次提交前被镜像（Flyander 的 pull request #305，基于上游 VIctory 86a5ed6）。这里测到：每帧约 40,000 条没有任何调用宣告过的记录；它们的宿主槽位是空的或过期的。
- 不从其缓冲区宿主副本某个元素边界开始的缓冲视图，改为拿到自己的一份字节副本，而不是被拒绝（沿用上游 86a5ed6）：每帧 3 到 6 个这样的视图。
- 为世界在第一帧产生的渲染目标和缓冲复制在显卡上留出空间：会做 98 次缓冲复制（945 MB），而之前的运行只做 1 次；处理器也不再每帧比较 550 到 710 MB 去找着色器写入（现在是 25 MB）。
- 按需加载的关卡第一次在显卡上运行（`VICTORY_LEVELS_ON_DEMAND=1`，默认仍关；含 AscilCH 的 pull request #747 里的修复）：3.1 GB 不为游戏并不持有的贴图层级分配，没有设备丢失。
- 存储写入之下的受保护块默认打开；又有 14 个着色器程序可翻译；某个程序只有在因「仅前半插值对」被拒时才用该方式重译（对每个程序都这样开时，有 8,551 个能工作的像素程序发生了变化）。
- 已知并已计数、尚未修复：某个间接计算 pass 在 x 方向请求约 77,500 个线程组，而一次 dispatch 最多跑 65,535（其余被截断）。

游戏内存与显卡上副本之间的内存同步：
- **通过物理页某个视图的写入，会被通过它其他视图取到的副本看到**（`VICTORY_VIEW_GUARD=0` 关闭此行为）。游戏会把同一个页显示在多个地址上，而此前只在其一上设了守卫。在测试机上测得：五分钟运行里有 80 万到 100 万次这样的写入，此前每一次都会让副本变陈旧。自它合入后，4 次运行里有 4 次在后续帧中房间有墙（此前 5 次里 2 次）；房间的第一个镜头在某些运行中仍会没墙。
- 内核读入游戏内存时改为旁读并复制进来，于是其间又被守卫的块不会再让这次读失败。
- 存储层写入物理页时，会在游戏映射了这些页的地方被计数（每次运行都有 1 万到 5 万个受保护的副本块压在下面），并可以在那里打开守卫：`VICTORY_PAGE_WRITES=guards`（默认关；`1`、`slots`、`all` 做得更多）。
- 失败的页目标读取会重试（`VICTORY_DSTORAGE_RETRIES=0` 表示维持原样）。

显卡内存（测试卡从世界第一帧起就是满的：整个运行占其预算的 85 到 99 %，五分钟内约 26,000 份贴图副本被放掉、3,400 份重新创建，2.8 GB 渲染目标全在使用中）：
- 按需加载层级，**默认关**（`VICTORY_LEVELS_ON_DEMAND=1`）：游戏填充的贴图只为它持有的层级占显卡内存（副本里有 2.2 到 3.0 GB 是它并不持有的层级）。它的测试跑在软件适配器上，还没在真卡上跑过。
- 被拒绝的贴图槽位会被压后几秒，好让某个 pass 能够到它们后面的槽位（`VICTORY_FULL_CARD_PASS=0` 表示维持原样）；也可以为游戏缓冲的显卡副本留空间（`VICTORY_CARD_ROOM_FOR_BUFFERS=1`，默认关）。

工具与诊断：
- `victory translate <着色器文件> --warm all --jobs N` 在运行前只用处理器把每个着色器翻译一遍（这里约 4.5 到 6.5 分钟）；着色器缓存以翻译器源码为键，所以没动翻译器的新构建一上来就是热的。
- 计数器，全部默认关或仅诊断用：`VICTORY_MERGE_RACE=1`（一份回拷即将把游戏的字节退回到更旧的值：138,000 次回拷中一次都没发现）、`VICTORY_WALLS_TRACE`、`VICTORY_CARD_ACCOUNTING`，以及贴图清扫从不放掉的副本普查。

### 本 fork 改了什么（摘要）

渲染：
- Meshlet 剔除把场景缓冲按错误的视图类型读取，于是世界几乎什么都没画出来；已修。
- 逐绘制的描述符表会用尽，之后绘制用到从未为它们创建的槽位，显卡挂死；已修。
- 游戏计算着色器打包的光被通过空副本读回（天空、probe、雾）；已为每个 mip 层级和每一层修好。
- 雾重建、阴影掩码、头发、混合形状蒙皮、火焰和若干材质程序无法翻译；已修。
- 在指定 mip 层级上的采集（带偏移与不带偏移）读到了 0 层；已修。
- 像素着色器之外对隐式层级的采样在 730 个计算程序里生成了非法 DXIL；已修。
- 矩形列表、计算写入的深度贴图所用的深度与模板孪生、贴图回读。
- 光追，进行中且默认关闭：游戏自己的结构构建程序能翻译，着色器能用裸地址读游戏内存，硬件的光线/盒与光线/三角形测试在 DXIL 里模拟（已在 GPU 上与参考实现比对），64 个追踪程序中 59 个能翻译。目前还没有任何东西被它照亮。见 [docs/fork-ray-tracing.md](fork-ray-tracing.md)。

速度与内存：
- 等待内存值、写监视查询和页查询不再每次调用都遍历页表。
- 大的游戏缓冲在显卡内存里有副本，着色器写入通过在显卡上做哈希来发现。
- 提交可以在等显卡之前先发出去（`VICTORY_LATE_WAIT`），再由一个中继线程在显卡完成时落结果（`VICTORY_RELAY`）：首次五分钟运行中，显卡在提交线程背后的空闲时间从每帧约 136 ms 降到 30 ms。
- 独立宿主副本刷新在至少四个逻辑 CPU 的系统上默认并行（`VICTORY_WIDE_REFRESH=0` 关闭；`=1` 强制开启）。这是针对此前在测试运行中每帧要花约 45–50 ms 的串行内存读取。
- 游戏内存可以作为图形堆打开，这样缓冲是就地使用而不是复制（`VICTORY_INPLACE`，仅第一阶段；一次探测在测试 GPU 上确认了这条路可行）。
- bindless 贴图队列不再上传过期视图；视图表不再无上限增长；管线库改为映射而不是读进内存。
- 一次间歇性设备丢失被追到「管线库文件在被映射期间被替换」；已修。
- 翻译后的着色器在成品模块上多跑一遍清理（死代码、常量折叠、值复用、分支事实）；包的主机指令数下降约 43 %，在测试机上每帧省约 20 ms 显卡时间（`VICTORY_SHADER_OPT=0` 关闭）。

较新的速度改动大多藏在默认关闭的环境开关后面（`VICTORY_LATE_WAIT`、`VICTORY_RELAY`、`VICTORY_WIDE_BACK`、`VICTORY_CARD_BUFFERS_MIN_MB`、`VICTORY_INPLACE`、`VICTORY_BVH_BUILDER` 等）。独立宿主副本刷新是例外：在至少四个逻辑 CPU 的系统上自动使用并行工作线程。每个开关在读取它的代码处都有注释说明。

### 已知问题

- 阴影里的一切都是黑的（见上）。
- 过场交接到游玩后，第一个游玩房间的内部有时没被绘制。
- 游玩期间约 24 GB 内存在使用中。
- 本 fork 在工作区 `Cargo.toml` 里关掉了几条风格 lint，等新代码整理完再打开。
- 这里的许多改动是这款游戏、这块 GPU 专用的，有些在代码里标了 `shortcut:`，表示它们是对主机行为的近似。

---

以下全部是上游 VIctory 自己的 README，未作改动；它的状态一节描述的是上游，不是本 fork。

---

# VIctory

用用户自己提供的文件，在 Windows 上原生运行该游戏（Xbox Series X|S）。

游戏的 x86-64 代码在我们的进程里原样运行；VIctory 提供它下面的平台，并转换游戏的数据——能提前做的提前做（着色器和管线也是，见「快速开始」），否则在首次使用时做。见 [docs/architecture.md](architecture.md)。

## 状态（2026-11-24）

**还不能玩。** 游戏能启动，以它自己的 30 帧跑菜单，加载世界并显示出来：很慢，而且有渲染缺陷。

| 阶段 | 状态 |
|-------|-------|
| 启动、首次开机的几个画面（无障碍、语言、设置、法律条款） | 正常，30 帧 |
| 带声音的开场视频 | 正常 |
| 开始画面、档案与存档 | 正常 |
| 载入世界（约 50 秒） | 正常 |
| 世界（第一个任务的序） | 能绘制并显示：街道、建筑、载具、角色、标题卡和制作名单；每帧 1–2 秒。表面没有光照，远处有一带几何缺失，某些镜头里角色是坏的 |

在一台机器上测过：Windows 11、AMD RX 6700 XT。

> **警告。** 在更早的构建里，进入世界曾把真实显卡挂死，随后 Windows 会重置显示驱动（所有显示器黑一下）。最近的运行没有发生，但不能排除；运行也可能以 GPU 故障结束（`crashes.log`）。带 `VICTORY_D3D12_WARP=1` 的诊断构建改在软件适配器上渲染（太慢，几分钟内到不了世界）。

各部分今天做到什么、还需要什么：

| 子系统 | 今天 | 还需要 |
|-----------|-------|-------|
| 加载器 | 在我们的进程里运行游戏的可执行文件及其 DLL；崩溃报告指出故障代码并记入 `crashes.log` | – |
| 运行时服务 | 一个已登录的离线用户、许可、包、任一步骤被杀都不会坏的存档、文本输入对话框 | 语音是静音的；对话框与重启未实测 |
| 网络 | 按设计离线：游戏无法访问网络 | – |
| 文件与流式加载 | 归档与流式数据可读，zlib 与 BCPack 并行解码 | 载入受写入游戏内存限制 |
| 输入 | XInput 手柄、键盘、键盘替身手柄 | 扳机震动 |
| 音频 | 菜单、视频和加载音效；XMA 语音与 Opus 流可解码 | 混响静音；Opus 结果未与游戏对照验证 |
| GPU：菜单 | 在宿主 D3D12 上做绘制、计算与呈现；只复制发生变化的游戏内存 | 发布构建里某个画面上的帧节奏会漂移 |
| GPU：世界 | 场景能绘制并呈现：mesh 管线、间接执行、着色器自行从堆里挑选的视图、按地址读游戏内存（光追结构）、计算写深度、预建或由工作线程创建并落盘的管线 | 光照（表面无光照）和部分缺失的几何；每帧 1–2 秒；未翻译着色器的绘制被丢弃；真实查询、深度范围、HDR 与缩放缺失 |
| 着色器 | 主机 GPU 代码重编译为 DXIL，可提前（`translate --cache`）或首次使用时进行，并落盘缓存。菜单：全部。世界：mesh 8,765/8,765、顶点/像素 12,550/12,592、计算 2,579/2,637 | 合并的几何阶段（195 个程序）和另外约 100 个；融合乘加跟随宿主 GPU；部分计算程序需要 64 lane wave 的 GPU |
| 贴图 | 游戏所用模式的主机平铺布局与去平铺 | 渲染目标的元数据平面 |
| Series S 模式 | 能穿过菜单到加载画面 | 世界部分同上 |

## 快速开始

要求：Windows 10/11 x64、支持 AVX2 的 CPU、支持 Shader Model 6.6 的 Direct3D 12 显卡（世界部分还需要 mesh shader）、Rust（在 `rust-toolchain.toml` 中锁定）。

装 Rust 用 rustup（`winget install --id Rustlang.Rustup -e`，或用 https://rustup.rs 上的安装器）。之后在本仓库里第一次运行 `cargo` 会拉取锁定的工具链。编译需要 MSVC C++ 生成工具：Visual Studio 或其 Build Tools，带「使用 C++ 的桌面开发」工作负载。

游戏启动时还需要几 GiB 可用的 Windows 提交量。在 **任务管理器 → 性能 → 内存** 里看 **已提交**。如果 `crashes.log` 报 Windows 错误 1455，关掉其他程序或增大 Windows 页面文件，然后重试。

```powershell
cargo xtask install-hooks                # 每次提交时检查素材政策
copy victory.example.toml victory.toml   # 然后设置你的路径（放在仓库之外）
cargo test --workspace                   # 不需要游戏数据
cargo run -p victory -- config           # 检查你的路径
```

运行游戏：

```powershell
cargo build --release -p victory
target\release\victory.exe run <游戏目录>\<游戏 exe> --execute
```

窗口标题显示帧率。存档、设置和 `crashes.log` 放在 data 文件夹（默认 `%LOCALAPPDATA%\victory\data`），派生数据放在 cache 文件夹。

启动前设 `VICTORY_WINDOW_MAX=1920x1080` 可以把游戏的顶层窗口限制在这个框内。比它小的窗口保持原尺寸，比它大的保持比例，显示器工作区仍然限制它们。这只缩放显示的图像；不改变主机渲染分辨率，也不改变交换链缓冲。不设该变量时，窗口尺寸行为不变。

输入：XInput 手柄。一个都没接时，游戏窗口有焦点期间键盘充当手柄：

| 按键 | 手柄 |
|------|-----|
| W A S D / I J K L | 左 / 右摇杆 |
| 方向键 | 十字键 |
| 回车、退格、X、Y | A、B、X、Y |
| Q / E、Z / C | 肩键、扳机 |
| F / H | 摇杆按下 |
| Esc、Tab | Menu、View |

## 命令

```
victory inspect <exe|dll> [--imports] [--exports]
victory census [paths...] [--missing] [--strict]
victory lib-exports <import.lib> [--list]
victory shader-info [paths...] [--verbose] [--disasm]
victory translate [paths...] [--validate] [--pipelines] [--list] [--jobs N]
victory run <exe> [--execute] [--unimplemented trap|zero] [--strict]
            [--console series-x|series-s] [-- <游戏参数>]
victory config
```

日志：`VICTORY_LOG=victory_loader=trace,info`（发布构建记录 info 及以上）。

### Windows 着色器测试校验器

着色器测试用 `dxil.dll` 校验 Shader Model 6.6 容器。较老的 Windows SDK 校验器能成功加载，却会以 `Unknown shader model 'ps_6_6'` 拒绝它们。遇到这种情况，改用来自[微软 DirectX Shader Compiler 发布页](https://github.com/microsoft/DirectXShaderCompiler/releases)的当前 x64 校验器，或较新的 Windows SDK。为测试会话设置它的路径：

```powershell
$env:VICTORY_DXIL = 'C:\tools\dxc\bin\x64\dxil.dll'
cargo test -p victory-shader --lib --locked -- --test-threads=1
```

不做这个覆盖时，校验器加载器会选择已安装的最新 Windows SDK 的 `bin/<版本>/x64/dxil.dll`，找不到 SDK 副本时回退到 DLL 搜索路径。这是测试/离线校验的依赖；翻译后的着色器在运行时不需要它。

## 调试

发布构建没有调试辅助。用下面的命令把调试辅助编进去

```powershell
cargo build --profile diag -p victory --features diagnostics   # target\diag\victory.exe
```

下面这些开关（`...=1`）在不设置或设为 `0` 时关闭。

| 变量 | 作用 |
|----------|--------|
| `VICTORY_LOG=<target>=debug,...` | debug 与 trace 输出 |
| `VICTORY_STACKS=20,60` | 在这些秒数时打印每个线程的栈 |
| `VICTORY_WATCH=<rva>,...` | 某处游戏 u32 变化时记一条 |
| `VICTORY_POKE=<rva>:<字节>,...` | 每秒两次写入某个游戏字节（例如某个挂死看门狗的 tick） |
| `VICTORY_KEYS=30:Enter,35:X` | 在这些秒数按键，不论有无焦点 |
| `VICTORY_KEYS_FROM=world` | `VICTORY_KEYS` 从世界第一帧（500 次以上绘制）开始计数，这样无论载入多久，路线都从同一位置起；`VICTORY_KEYS_FILE` 不受此影响 |
| `VICTORY_CRASH_SAVE=<rva>:<长度>,...` | 崩溃时把游戏内存存到缓存文件夹 |
| `VICTORY_CAPTURE=<目录>` | 保存已呈现的帧（2 的幂次，或 `VICTORY_CAPTURE_FRAMES=<列表>`） |
| `VICTORY_CAPTURE_ON_REQUEST=1` | 在捕获目录里建一个空的 `next-frame.request`，即可录制下一个即将到来的帧，包括其操作和任何已启用的目标转储 |
| `VICTORY_DUMP_TARGETS=1` | 把所选帧的渲染目标存到捕获目录 |
| `VICTORY_D3D12_DEBUG=1` | 宿主调试层 |
| `VICTORY_D3D12_GBV=1` | 与上一条合用，启用基于 GPU 的校验（错误的描述符使用会被报告，而不是故障；很慢） |
| `VICTORY_D3D12_DRED=1` | GPU 失败时给出命中的分配和飞行中的命令 |
| `VICTORY_PIPELINE_WAIT_MS=24` | 把每帧等待后台管线创建的时间从默认 500 ms 调小。管线就绪之前，某个绘制可能被省略 |
| `VICTORY_SKIP_PIPELINES=<hash>,...` | 省略管线中含所列 16 位着色器哈希的绘制和 dispatch，包括间接的 |
| `VICTORY_GPU_TIMING=1` | 与上一条合用，把一次提交的每个列表各自运行并计时；慢列表连同其最慢命令一起记录 |
| `VICTORY_D3D12_WARP=1` | 宿主设备用软件适配器（很慢；不会重置驱动） |
| `VICTORY_SHADER_LOOP_LIMIT=<n>` | 翻译后的着色器循环每个 lane 在 `n` 次迭代后停止，而不是 2^20（有独立的着色器缓存条目）；如果调低 `n` 让世界帧快很多，那就是撞上限的循环在拖慢它 |
| `VICTORY_AUDIO_CAPTURE=<file.wav>` | 录下游戏播放的声音（仅我们的进程） |
| `VICTORY_XMA_DUMP=<目录>` | 保存前 32 个 XMA 语音的上下文和输入 |

每个构建都会把崩溃和宿主 GPU 故障追加到游戏 data 文件夹里的 `crashes.log`。

## 许可

GPL-3.0-or-later。见 [LICENSE](../LICENSE)。

---

**QQ 交流群：913918345**
