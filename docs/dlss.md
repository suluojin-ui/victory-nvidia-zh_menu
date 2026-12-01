# DLSS 与 DLSS 帧生成（NVIDIA Streamline）

两个开关，默认都关：

- `VICTORY_DLSS=1`：由 DLSS 超分执行游戏原本的 FidelityFX 超分（它的 `ffxDispatch`），输入同样的颜色、深度、运动矢量、曝光和 reactive mask，输出到同一个目标，位置在游戏命令列表的同一个地方。
- `VICTORY_FRAMEGEN=1`：在我们的 present 上做 DLSS 帧生成（2 倍），用 present 之前最后一次提交的超分所用的深度和运动矢量。

本仓库里没有任何 NVIDIA 发布的文件。运行库在运行时从你指定的文件夹加载；一旦缺东西（文件夹、签名、这张卡上的某个特性、设备交接），日志会说明缺什么，游戏自带的超分和我们的普通 present 照旧运行。

## 配置

1. 从 <https://github.com/NVIDIA-RTX/Streamline/releases> 下载 NVIDIA 的 Streamline SDK 发布包（NVIDIA RTX SDK 许可），解压到仓库之外。测过的是 `streamline-sdk-v2.14.16.zip`，解压到 `C:\dev\sdk\streamline-sdk-v2.14.16`。加载的东西都在它的 `bin\x64` 里：
   - `sl.interposer.dll`（由我们加载，会校验其 Authenticode 签名），
   - `sl.common.dll`、`sl.dlss.dll`、`sl.dlss_g.dll`、`sl.reflex.dll`、`sl.pcl.dll`（Streamline 的插件；会校验它们的 NVIDIA 签名），
   - `nvngx_dlss.dll`（DLSS 超分，310.x）、`nvngx_dlssg.dll`（DLSS 帧生成）。
   更新的 `nvngx_dlss.dll`（来自 DLSS SDK，<https://github.com/NVIDIA/DLSS> 的 `lib\Windows_x86_64\rel`）可以替换该文件夹里的那个。
2. `VICTORY_STREAMLINE_DIR=<那个 bin\x64 文件夹>`；默认是 `C:\dev\sdk\streamline-sdk-v2.14.16\bin\x64`。
3. 不启动游戏先验机（几秒）：
   - `victory upscaler-check`：Streamline 能否加载，以及这张卡支持什么。
   - `victory upscaler-check --device`：创建宿主设备并交给 Streamline，列出 DLSS 针对该输出各模式的渲染尺寸，并用替身贴图跑三次 DLSS。
   - `victory upscaler-check --present`：在 `--device` 基础上，在我们自己的窗口里跑三秒 present，帧生成用替身的深度、运动矢量，以及不带界面的替身颜色；它会报告帧生成显示了少帧、有多少 present 带着那个颜色标记。有设备时，检查最后会关掉帧生成、释放交换链并调用 `slShutdown`（`VICTORY_CHECK_TEARDOWN=0` 则不这样做；那样进程在退出时会快速失败，代码 0xC0000409，有些 shell 显示为 9）。
   - `VICTORY_STREAMLINE_PRESENT=1` 配 `--present`：只跑 DLSS，120 次超分，每次之后经 Streamline 对我们交换链的代理做一次 present（之后不应出现 "presentCommon() was not observed"）。

需要 Windows 10 2004 或更新、GeForce RTX 显卡（帧生成要 RTX 40 及以后）、硬件加速 GPU 计划已开启（帧生成必需）。

## 着色器预编译后黑屏

预编译之后或更新之后的第一次启动可能要几分钟。如果画面黑了三分钟以上，逐条试下面这些检查。

1. 在 NVIDIA App 里打开 **图形 → 程序设置**，选中或添加 `victory.exe`，把它的 **DLSS 覆盖** 选项设为 **关** 或 **使用 3D 应用程序设置**，然后重新启动。
2. 如果仍然黑屏，在 `victory.exe` 所在文件夹打开 PowerShell，用关掉 DLSS 的方式跑一次，看画面是否回来。

   ```powershell
   .\victory.exe play --dlss off
   ```

如果问题还在，报告时请附上至少运行了三分钟的运行日志。日志位置和要附什么见 [README](../README.md)。

## 开关

| 变量 | 取值 | 默认 | 说明 |
|---|---|---|---|
| `VICTORY_DLSS` | `1` | 关 | 用 DLSS 替代游戏的 FidelityFX 超分 |
| `VICTORY_FRAMEGEN` | `1` | 关 | 在我们的 present 上做 DLSS 帧生成；需要 `VICTORY_THIN=1` 或 `VICTORY_ASYNC_SUBMIT=1`（提交线） |
| `VICTORY_DLSS_MODE` | `dlaa`、`quality`、`balanced`、`performance`、`ultraperformance` | `quality`（单独开帧生成时为 `dlaa`） | 场景尺寸：输出的 1、2/3、0.58、1/2、1/3；DLSS 模式跟随游戏随后传入的尺寸 |
| `VICTORY_DLSS_PRESET` | `default`、`auto`、`j`、`k`、`l`、`m`（`e`、`f` 已弃用） | `default` | DLSS 模型：每种模式一个字母，或用 `auto` 让 NVIDIA 自己的覆盖建议按模式选择（performance 用 `m`，ultra performance 用 `l`，其他用 `k`）。没有原生 FP8 的卡（RTX 20、30）上 `m`/`l` 会额外消耗张量算力，所以 `default` 仍是出厂默认 |
| `VICTORY_STREAMLINE_DIR` | 文件夹 | 见上 | `sl.interposer.dll` 等所在目录 |
| `VICTORY_STREAMLINE_LOG` | 文件夹 | 无 | Streamline 自己的详细日志写到这里 |
| `VICTORY_DLSS_JITTER` | `x,y` | `1,1` | 给 DLSS 的抖动乘数（`-1,1` 翻转 x） |
| `VICTORY_DLSS_MV` | `x,y` | `1,1` | 运动矢量比例的乘数 |
| `VICTORY_DLSS_REACTIVE` | `0` | 开 | `0`：不把游戏的 reactive mask 交给 DLSS |
| `VICTORY_FSR_PATH` | `1` | 关 | 走游戏自己的 FidelityFX 路径，按 `VICTORY_DLSS_MODE` 的比例并使用其自带 FidelityFX（不经 Streamline）：用作 DLSS 的对照；仅 Series S，且只在 `quality` 或 `dlaa` 下（见「单独帧生成」） |
| `VICTORY_FRAMEGEN_HUDLESS` | `0` | 开（当 `VICTORY_FRAMEGEN=1`） | `0`：Series X 上不复制、不标记不带界面的颜色（这样生成的帧会把界面也扭掉） |
| `VICTORY_STREAMLINE_PRESENT` | `1` | 关 | 不带帧生成的 DLSS：我们的交换链是 Streamline 对它的代理，于是 Streamline 能看到 present（不会出现 "presentCommon() was not observed"） |

## 工作原理

**游戏在哪里超分。** 游戏从 `amd_fidelityfx_loader_xbox.dll` 导入 `ffxCreateContext`、`ffxDestroyContext`、`ffxQuery` 和 `ffxDispatch`，那个 DLL 自己再加载 `amd_fidelityfx_upscaler_xbox.dll`。打开开关后，可执行文件对 loader 的导入被绑到我们的实现（`victory_hle::modules::fidelityfx::Interpose`），其余一切照旧调用游戏自己的 DLL；只截下超分类型（`0x10001`）的 `ffxDispatch`。游戏的超分上下文仍是它自己的，所以 DLSS 不接手的帧，游戏自己的超分照样运行。

**Series X 本身不走 FidelityFX。** 运行日志显示：超分 DLL 在每次 Series S 运行中都被加载，而在 Series X（原生或 1440p）运行中从不加载。`title+0x7e9421` 处的渲染器选择只在主机是 Series S（`title+0x75140` 检测设备类型是否为 6，即 Lockhart）且某个能力位被置上时才选渲染器 7（FidelityFX 路径）；Series X 走渲染器 6，即游戏自己的时域 pass。所以在 DLSS 或帧生成可用时，程序会给映像打补丁（`native_1440p::prepare_upscaler`，源自 DexNom 的 `prepare_fsr_4k`）：一律用渲染器 7，并把 `title+0x28ef69a` 处 FidelityFX 路径的渲染尺寸代码改成记下 `VICTORY_DLSS_MODE` 对应的 FidelityFX 质量模式，走它的缩放分支，比例就是该模式的比例。游戏在那里自己算渲染尺寸（比例乘输出尺寸，截断），不会去问 `ffxQuery`，所以查询答案改不了它。时域场景比例（`title+0x28f1e7e`）被设成同一比例，与原生 Series X 映像的配对方式一致（各 2/3）。每条被打补丁的指令都先与原始字节比对（测试 `patches_the_upscaler_path` 用零售 exe 做这件事）。映像缓存：`images\native-1440p-upscaler-<模式>-sdr`（当 `VICTORY_NATIVE_1440P=1`），否则 `images\upscaler-<模式>`。

**在 dispatch 处。** 在游戏的线程上先检查该 dispatch 的贴图（宿主副本、着色器可读或可写的状态）；然后把一个步骤放进游戏的列表（`crate::list::external`）：立即执行，或在 `VICTORY_THIN=1` 时写进列表的流，在翻译它的地方按顺序执行。该步骤按计算着色器的方式准备输入（别名视图、游戏写入贴图的上传、深度孪生），把每个都移到游戏交给 FidelityFX 时的状态，用这些贴图作为该状态下的局部 tag 把 `slEvaluateFeature` 记入宿主列表（Streamline 自己会移到它需要的状态再移回来），在宿主侧把输出标记为已写，并在游戏下一次绘制前重新设好它的绘制状态。视口 1，帧序号用超分的编号。

从 dispatch 取到的常量：抖动、运动矢量比例（FidelityFX 相对渲染尺寸的比例）、近、远、垂直视野、reset；从上下文标志取到：HDR、反向深度、自动曝光（无曝光贴图）、显示分辨率运动矢量、抖动过的运动矢量。游戏不传相机矩阵：投影由视野、渲染宽高比和深度范围构成；相机运动体现在运动矢量里，所以 clip-to-previous-clip 矩阵是单位阵，相机位于原点。DLSS 超分不读这些矩阵；帧生成可能会。

**帧生成。** 使用 Streamline 的手动挂钩模式：全局不钩任何 D3D12 或 DXGI。宿主设备被交出（`slSetD3DDevice`）；直接队列经 Streamline 的设备代理创建（它背后的原生队列执行一切）；我们的交换链经其工厂代理创建于队列代理之上。记录了超分的列表会被记住；它被提交时，其深度和运动矢量成为最新的。之后每次 present（在提交线的线程上，`VICTORY_THIN=1`）都会拿到一个帧令牌（用游戏的帧号）、延迟标记（模拟、渲染提交、present）、常量，以及按提交留下的状态给出的深度与运动矢量 tag（视口 0），并打开帧生成；没有新超分的 present（菜单、加载）会关掉它并清除 tag。请求帧生成期间 Reflex 低延迟是开的（它需要），而在帧生成「就绪但关闭」时是关的：它的节奏控制会把提交线程在 present 里送进睡眠，显卡在后面闲着（首个开船任务，RTX 4080，4K + DLSS Performance，帧生成就绪但关闭：Reflex 开 25.0 帧，关 26.8 帧，各三次）；不调用 `slReflexSleep`。Series S 上界面是第二个平面，场景平面就是不带界面的颜色，界面平面则是它的颜色和 alpha（预乘，与我们合成器的混合方式一致）。

**Series X 上不带界面的颜色。** 那里游戏把界面放在自己的目标里（3840x2160、RGBA8、自带深度），自己叠加到画面上：一个三角形，顶点着色器 `0602c2384acbb3b2`、像素着色器 `a78d088fa55aa495`（混合 one、1 - 源 alpha：界面目标是预乘的），是画进它要 present 的那张贴图的最后一个绘制，位置在场景合成进该贴图之后。2026-11-26 的每份帧清单里，它都每帧出现一次（原生 3840x2160 输出），而 1440p + DLSS 的运行从第 3 帧起就绑定同一条管线。开帧生成时（`crate::streamline::before_target_draw`，由 `draw::State::draw` 调用）：在这个绘制之前，如果它唯一的渲染目标是游戏此前 present 过的贴图，就把该目标复制进我们的一张贴图（两张轮流用；尺寸和格式同后台缓冲，永远是复制目标），并在那个位置记录进游戏的列表。一个列表只做一次复制。列表提交时这次复制被记下，而该贴图的 present 会把自上次 present 以来提交的第一份复制标记为 `kBufferTypeHUDLessColor`。其他画进「将被 present 的贴图」的管线，日志里会各记一次：在合成之前画进去的界面元素会出现在复制里，合成之后的则像以前一样被扭。界面目标不会被标记为界面的颜色和 alpha：在 1440p 输出下它的尺寸不是后台缓冲的尺寸。

**相机的平面。** 游戏先给远平面（近 10000、远 0.15、反向深度），FidelityFX 两种顺序都接受。帧生成的常量按顺序拿到它们（近 0.15、远 10000），并据此构造投影；DLSS 超分的与以前一样。

**窗口与全屏。** 宿主创建的任何交换链都不接系统的 Alt+Enter（`DXGI_MWA_NO_ALT_ENTER`）：Streamline 要求在这种切换期间关掉帧生成，而 FidelityFX 的帧插值交换链在独占全屏下会挂住。Alt+Enter 切换无边框全屏；不使用独占全屏。交换链保持自己的尺寸，由系统缩放到窗口。当 present 的尺寸或格式变化时，先关掉帧生成再重建交换链缓冲，然后在带超分的下一次 present 时重新打开。

**单独帧生成**（只开 `VICTORY_FRAMEGEN=1`、不开 `VICTORY_DLSS=1`）把超分留给游戏自己的 FidelityFX，而它只为 Series S 的尺寸做的（输入 1280x720 或 1920x1080，输出 1920x1080）；其他尺寸下它的超分不会被创建，游戏在第一次超分时除以零。所以在没有 DLSS 的情况下（无论是主动要求还是这张卡不支持），程序在 Series X 上省掉 FidelityFX 路径——那里帧生成拿不到超分，就一直是关的；在 Series S 上则把场景保持在 1280x720，除非模式是 `dlaa`（启动时有一行 `upscaling` 会说明是哪种）。`VICTORY_FSR_PATH=1` 同理。Series X 上请两个开关一起用。

## 日志行

启动时：`Streamline: DLSS Super Resolution is supported on this GPU`（表示满足要求）、`Streamline loaded (manual hooking, no downloads)`、带 `through the title's FidelityFX path` 的 `display` 行。设备阶段：`Streamline: DLSS Super Resolution loaded streamline=… ngx=…`（以及帧生成、Reflex）、`the direct queue was made through the device proxy`、`our swap chain is Streamline's proxy`。游戏阶段：`FidelityFX: the title's import goes through ours`、`FidelityFX: the title made its upscaler`（标志、尺寸）、`FidelityFX: the title's first upscale dispatch`（每个字段）、`DLSS: upscaling recorded in place of the title's FidelityFX`（渲染尺寸与输出尺寸、DLSS 模式、最优尺寸、格式；变化时会再记一次）。每秒一行：`DLSS per frame: … upscalings by DLSS, … failed, … left to the title's FidelityFX` 和 `DLSS Frame Generation: … presents with it on, … off, … frames shown by it (status …)`。Streamline 警告显存超出预算（`warning: out of VRAM`，39）期间，前一行末尾会加 `… of them with the card's memory past its budget`：这些超分照样被记录。`FidelityFX: the title's own upscaling runs: <原因>` 会为每个原因各记一次。

帧生成：每次切换记 `DLSS Frame Generation switched frame=… on=… code=…`；`DLSS Frame Generation: first frame with depth and motion vectors tagged`（尺寸、两张贴图的状态、近、远、抖动、运动矢量比例、`interface_plane`、`interface_free_copy`）；`video memory as the system counts it, right before the first present with frame generation on` 以及 `… 240 presents with frame generation on later`；`DLSS Frame Generation status changed`（非 0 即故障）；`DLSS Frame Generation: a present failed hresult=…`。Series X：`DLSS Frame Generation: the colour without the interface is copied in front of the title's interface composite (first time)`（尺寸、格式、管线）、`DLSS Frame Generation: this pipeline draws into the texture the title presents`（每条管线一次），以及每十行帧率输出 `DLSS Frame Generation, colour without the interface, last ten lines: … copies in front of the title's interface composite, … presents tagged with one, … presents with frame generation on had none; … interface composite draws into a presented texture (… after a copy in their list), … draws of other pipelines into one`。

## 游戏里第一次带帧生成的运行

开关：`VICTORY_DLSS=1 VICTORY_DLSS_MODE=quality VICTORY_FRAMEGEN=1 VICTORY_THIN=1 VICTORY_NATIVE_1440P=1`，Series X（启动器里是 `-FrameGen`）。之前先跑一次：`victory upscaler-check --present`（下条第 1 项）。

1. 不启动游戏：`frame generation: 180 presents, 180 with it on, 360 frames shown by it, 180 presents tagged with a colour without the interface, status 0x0`，随后 `Streamline shut down: ok (0)`，退出码 0。（显示的帧数可能少于 360，2026-11-27 有一次在电脑忙时是 291：帧生成会丢掉来得太晚的生成帧。）
2. 启动后：`Streamline loaded … dlss=true framegen=true`、`Streamline: DLSS Frame Generation loaded`、`Streamline: Reflex low latency … on=true code=0`、`the direct queue was made through the device proxy`、`our swap chain is Streamline's proxy`。若哪里出现 `frame generation stays off` 或 `not running (see above)`，说明它没跑；前一行会说明原因。
3. 在场景里打开：第一次带超分的帧记 `DLSS Frame Generation switched … on=true code=0`，随后 `first frame with depth and motion vectors tagged`，其中 `near=0.15 far=10000`、`depth_inverted=true`、`interface_free_copy=true`。
4. 生成的帧被显示：每秒 `DLSS Frame Generation: N presents with it on, 0 off, 2N frames shown by it (status 0x0)`。`frames shown` 等于 `presents` 说明一帧都没生成。我们自己的角标和帧率行只统计游戏帧；NVIDIA 的覆盖层或 PresentMon 会显示两倍。（在 `HKLM\SOFTWARE\NVIDIA Corporation\Global\NGXCore` 下建一个值为 2 的 DWORD `DLSSG_IndicatorText`，帧生成就会把状态写在画面上。）
5. 没有故障：没有 `DLSS Frame Generation status changed`、没有 `a present failed`、没有 ERROR 级别的 `streamline` 目标行、没有 `presentCommon() was not observed`。画面上泛粉是帧生成自己给出的无效状态信号。
6. 关与开：在暂停菜单、加载或视频时，游戏停止超分会记 `DLSS Frame Generation switched … on=false`，重新超分时记 `on=true`；其间每秒那行统计的是 `off` 的 present。如果暂停菜单仍在超分，帧生成会在它后面保持开启。
7. 界面：十秒那行里 `copies` 与 `presents tagged with one` 数量相当，约每次带帧生成的 present 一次，而 `had none` 在游玩中接近 0；相机转动时地图、字幕和提示保持静止且清晰。`this pipeline draws into the texture the title presents` 应只涉及一条管线，即场景合成（blend false）；其他带 `blend true` 的就是画在界面目标之外的界面元素。可以对比 `VICTORY_FRAMEGEN_HUDLESS=0`：界面在其后方移动物体的边缘处会抖。
8. 运动矢量（`VICTORY_DLSS_MV`，默认 `1,1`）：让相机缓慢匀速扫过竖直边缘（杆子、门框），看静止界面元素附近和边缘处。正确时：每一帧里边缘都保持单线。符号或比例错了：每隔一帧边缘会重影或被拉向错误方向（半速抖动），DLSS 自己也会在移动边缘后拖尾。依次试 `-1,1`（翻 x，左右转）、`1,-1`（翻 y，上下看）、再试 `2,2` 和 `0.5,0.5`（比例）：如果 `1,1` 是对的，其他每一个都会明显更差。`DLSS: upscaling recorded` 行里有 `mvec_scale`（Quality 下是 1/1706、1/960：游戏的矢量以渲染像素为单位）。
9. 抖动（`VICTORY_DLSS_JITTER`，默认 `1,1`）：站住不动，看细节（线缆、招牌上的字、远处的栏杆）。正确时：一秒内稳定成清晰平稳的画面。符号错了：一直发软、蠕动。试 `-1,1`、`1,-1`、`-1,-1`，取最清晰最稳的那个。抖动对帧生成本身没有影响。
10. 显存：看两行 `video memory … frame generation on`；`in use` 的差值就是帧生成占用的（NVIDIA 卡上 1440p 约 489 MB）。`in use` 超过显卡自身显存的预算，或内存行里共享内存涨了几百 MB，说明放不下：用更小的 DLSS 模式。出现 `DLSS: Streamline recorded an upscaling with the card's memory past its budget` 同理。
11. 设备丢失：`host GPU device removed after …`、`; device removed: …`、`DLSS Frame Generation: a present failed hresult=0x887a0005`（被移除）、`0x887a0006`（挂起）或 `0x887a0007`（复位），窗口消失、退出码 0x887a0005。设 `VICTORY_STREAMLINE_LOG=<文件夹>` 后，Streamline 自己的日志里有插件的最后遗言。

关于初始化后的合成输入、输出回读、非零失败退出码以及有界的预热/计时测量，见[确定性 SR 校验](upscaler-validation.md)（`victory upscaler-check --validate`）。现有的 `--device` 检查仍是冒烟测试。

## RTX 20 / 30 显卡：DLSS Enabler（第三方模组，不是我们的）

[DLSS Enabler](https://www.nexusmods.com/site/mods/757) 替显卡回答 NVIDIA 的问题：于是 Streamline 报告支持 DLSS 帧生成，帧由模组自己生成（基于 FSR 3.1），因此在 RTX 20 或 30 上，F1 菜单的 2 到 6 倍也能跑。NVIDIA 不支持这种用法。实测过：DLSS Enabler 4.9.0，RTX 2080 8 GB，驱动 621.40，Windows 11，配脚本启动器（`PLAY_FRAMEGEN.cmd`、`scripts\play-nvidia.ps1`）。

1. 把它的 `version.dll` 放到 `target\release\victory.exe` 旁并改名 `winmm.dll`：victory.exe 导入的是 `winmm.dll` 而不是 `version.dll`，所以放在那里的 `version.dll` 永远不会被加载。模组的设置和日志也写在旁边。
2. F1 → FRAME GEN TYPE → DLSS（AUTO 会连 AMD 的 FSR 3 文件一起加载进进程）。
3. 在首次启动时于 victory.exe 旁生成的 `OptiScaler.ini` 里：
   - `Dx12Upscaler=dlss` 和 `NvngxDlssPath=<仓库>\nvidia-sdk\Streamline\bin\x64\nvngx_dlss.dll`。不设这些，它找不到 NVIDIA 的 DLSS，会换上别的超分（XeSS，否则用它自己的 FSR）。
   - `DisableFlipMetering=true`。开着 NVIDIA 的 flip metering 时，电脑在开帧生成后三分钟内冻死过两次（先是 6 倍，后是 3 倍）；驱动没恢复，只能重启机器。关掉后：两次运行、2 到 6 倍，共 7.5 分钟没冻。
4. 把 `nvidia-sdk\Streamline\bin\x64\nvngx_dlssg.dll` 改名挪开。它在那里且开着 NVIDIA 的 DLSS 超分时，模组每次启动都会卡在设备交接（0xC0000409、0xC0000374）。这些卡本来也跑不了那个文件；`Get-NVIDIA-DLSS.cmd` 会把它放回去。

模组在有控制台窗口或控制台输出的进程里会保持关闭，所以启动器不带窗口地启动兼容层，并通过管道读它的输出（关闭启动器窗口不再结束游戏）。单独启动的 victory.exe（`victory.exe play`、双击）有控制台窗口，模组在那里不工作。

按 Streamline 自己的计数，每渲染一帧显示的帧数：2.00、3.00、4.00、5.00、6.00，全程状态 0。Series S、DLSS balanced、4 倍：渲染 11.4 帧，显示 45.6 帧（306 秒）。Series X 1080p 超分：5 倍和 6 倍下渲染 9 到 10 帧，显示 45 到 61 帧。

已知：进程结束时会崩（0xC0000005，在 Streamline 关闭之后）；九次启动里有一次卡在设备交接（victory.exe 里的访问违例），下一次就正常。没冻的那几次运行还带着 `VICTORY_TEXTURE_ROOM_PERCENT=65`，这一项没有与 flip metering 分开单独测。与 NVIDIA 的情况一样，只有窗口有焦点时才生成帧。

## 限制

- 运动矢量：角色轮廓内部有错误的运动块（很可能是热浪 pass `731a39171b568298`），在 DLSS 下表现为拖影，在生成的帧里表现为扭曲的形状。
- Series X 上不带界面的颜色，是在一个已知绘制（按着色器识别的界面合成，本构建的）之前的一份复制；尚未在游戏里看到它实际运行。由其他管线画进画面的界面无法区分。界面自己的颜色和 alpha 在那里没有被标记。
- 相机矩阵是我们构造的，不是游戏的（见上文）。
- "presentCommon() was not observed"（Streamline，每次运行一条，发生在开 DLSS、不开帧生成时）：那时我们的交换链不是 Streamline 的，它的 common 插件看不到 present；它退役的资源一样都不释放（DLSS 在游戏的超分被销毁时放掉的东西，会一直占着到进程结束）。`VICTORY_STREAMLINE_PRESENT=1` 让它看到 present。
- HDR 输出（16 位浮点交换链）帧生成不支持（状态 4）。
- 显存：游戏的 FidelityFX 上下文会与 DLSS 的一起存在；1440p 下帧生成还要多约 0.5 GB。
- 延迟：帧生成会压一帧；它是为 60 以上基础帧率设计的。
- 游戏里不调用 `slShutdown`；进程随游戏一起结束。若游戏经 C 运行时 exit 退出时帧生成还开着，进程可能在最后快速失败，就像检查在没 shutdown 时那样（退出码 0xC0000409）：不是之前那次运行的故障。

致谢：FidelityFX 描述布局以及 FidelityFX 路径的映像补丁来自 DexNom（DexNom/VIctory，GPL-3.0-or-later）。

---

**QQ 交流群：913918345**
