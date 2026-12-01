# VIctory on NVIDIA · 简体中文汉化版

> **交流群：QQ 913918345** ｜ 汉化与分发包发布、问题反馈、配置交流都在这里。
> 代码基座：[readmet3xt-lab/foxhound](https://github.com/readmet3xt-lab/foxhound)（2026-11-26 起） ｜ 仓库 fork 自 [trustno1-coder/VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA)，已不再跟随其主线

> **遇到问题要反馈？** 请把出问题那次运行的**两份日志都**附上。没有日志我们只能猜。
> 把 `%LOCALAPPDATA%` 粘贴到文件资源管理器地址栏即可进入下面这些默认路径。如果设了
> `VICTORY_HOME`，日志就在那里的 `logs` 下。`victory.exe config` 会显示崩溃日志实际使用的 `data_dir`。
>
> 1. **运行日志**，在 `%LOCALAPPDATA%\victory\logs\`：最新的
>    `victory-nvidia-play-<日期>-<时间>-<编号>.log`（由 `victory.exe` 产生）或
>    `victory-nvidia-<日期>-<时间>.log`（由脚本启动器产生）。窗口启动时会在 `Log: ...` 那一行显示它的路径。
> 2. **崩溃日志**：`%LOCALAPPDATA%\VIctory\data\7952987A\crashes.log`；如果那次运行产生了单独文件，
>    还有 `%LOCALAPPDATA%\VIctory\data\7952987A\temp\` 里最新的
>    `victory-<日期>-<时间>-<编号>.crash.log`。
>
> 另外请说明用的是哪张显卡、Windows 版本（10 还是 11）、哪个版本。
>
> 很多报错在 [docs/troubleshooting.md](docs/troubleshooting.md) 里已经有答案，先翻那里。

## 帧生成：你的显卡支持哪一种

| 你的显卡 | 帧生成方式 | 限制 |
| --- | --- | --- |
| GeForce RTX 40、RTX 50 | **DLSS 帧生成** | RTX 40 最高 2 倍；超过 2 倍（最多 6 倍）需要 RTX 50 |
| GeForce RTX 20、RTX 30 | **AMD FSR 3 帧生成**，或通过 [MFG Unlocker](https://github.com/dashdogy/MFG-Unlocker) 模组开 **DLSS 多帧生成（MFG）**（F1 → MFG UNLOCKER，见[下文](#mfg-unlocker)） | FSR 3：**最多 2 倍**。MFG Unlocker 是第三方模组，NVIDIA 和本分支都没做、也不提供支持；NVIDIA 官方的 DLSS 帧生成只给 RTX 40 及以后。这两种卡上 DLSS 超分照常可用，所以 Series X 档没问题 |
| 其他显卡（无 DLSS） | **都没有** | FSR 3 帧生成在两个档位下都要求开着 DLSS 超分 |

- **每次启动，游戏会在画面顶部（前 30 秒）和命令行窗口里告诉你**这块卡能跑哪一种；跑不了的话，也会说明原因。
- **F1 菜单 → FRAME GEN TYPE（帧生成类型）**：AUTO（显卡支持就用 DLSS，否则用 FSR 3）、DLSS、FSR 3（RTX 40/50 也可以强选它）。FRAME GENERATION 这一项负责开关。
- FSR 3 在两个档位下都要求开着 DLSS 超分（Series S 档除了 1280x720 之外也一样；DLSS 关掉时，启动提示会说明关掉了什么）。
- FSR 3 需要 AMD 的 FidelityFX 运行库（`amd_fidelityfx_loader_dx12.dll` 和 `amd_fidelityfx_framegeneration_dx12.dll`，约 30 MB）。它们是 AMD 的文件，不属于本程序。显卡不支持 DLSS 帧生成（或在 F1 里选了 FSR 3）时，`victory.exe` 首次启动会问一次要不要从 AMD 自己的 GitHub（FidelityFX SDK）下载；`victory.exe get-fsr` 可以事后手动下，脚本启动器对应 `Get-AMD-FSR.cmd`。每个文件都会和本分支测试时用的那份比对，并且只有 AMD 签名有效才会加载。把文件放进 `victory.exe` 旁边的 `fidelityfx` 目录，或者设 `VICTORY_FIDELITYFX_DIR`，同样有效。

## 快速开始：怎么跑起来

**最省事的方式：一个文件，什么都不用编译**

1. 从[本仓库 release](https://github.com/suluojin-ui/victory-zh/releases/latest) 下载 `victory.exe`（没有可用包时，用上游 [VIctory-NVIDIA 的发布页](https://github.com/trustno1-coder/VIctory-NVIDIA/releases/latest)，把 `victory.exe` 换成汉化版即可，其余文件通用）。
2. 把它放进**你自己的** Xbox Series 版 v1.0.2.1 游戏副本目录，和 `game_scarlett_master.exe` 放在一起。
3. 双击运行。Windows 可能提示发布者未知（文件没签名）：点「更多信息」，再点「仍要运行」。

按键提示完全跟随 F1 设置，不做自动识别：默认显示 Xbox 手柄键位；CONTROLS 设为 KEYBOARD，或者开着 MOUSE AND KEYBOARD 时显示键盘按键。带动画的「按住」提示保留原始图标。自定义键鼠绑定文件不会替换手柄图标。

- 首次启动会问一次要不要从 NVIDIA 的 GitHub 下载 DLSS 和帧生成文件（约 70 MB）。那些是 NVIDIA 的文件，不属于本程序；选「否」游戏照样能跑，用游戏自带的超分，没有帧生成。
- 设置、存档、缓存、日志以及 NVIDIA 和 AMD 的文件都放在 `%LOCALAPPDATA%\victory` 下。唯一例外是 Windows 10：它自带的 Direct3D 12 只支持到 Shader Model 6.5，而游戏翻译后的着色器需要 6.6。没有 6.6 游戏会黑屏，几秒内退出。所以 Win10 首次启动会提示获取微软较新的 Direct3D 12 运行时（D3D12 Agility SDK，`D3D12Core.dll`，从 nuget.org 下，约 22 MB），放进 `victory.exe` 旁边的 `D3D12` 目录。`victory.exe get-d3d12` 可以手动做，`Get-D3D12.cmd` 用于自己编译的版本（放到 `target\release\D3D12`），`scripts\play-foxhound.ps1`（以及 `play-nvidia.ps1`、`PLAY_FRAMEGEN.cmd`）在目录缺失且没有设备支持 SM 6.6 时会自动跑它。文件会校验微软签名和测试过的 SHA-256。Windows 11 继续用系统自带的运行时。如果已经有 `D3D12` 目录（比如来自整合包或其他教程，1.618、1.620 版），则按其 `D3D12Core.dll` 的版本使用；v2026.11.27.6 之前那个版本必须是 1.614，否则 Windows 会以 `0x887E0003` 拒绝 Direct3D 12（.4 和 .5 里的修复没有生效）。
- 想换盘：在 PowerShell 里设 `$env:VICTORY_HOME = 'E:\VIctory Data'`，然后在同一个窗口跑 `.\victory.exe config` 检查缓存和存档目录。要长期生效就执行 `setx VICTORY_HOME "E:\VIctory Data"`，再从开始菜单开一个新终端。路径要用绝对路径，且不能在仓库目录里。VIctory 会自动建缺失的目录。已有文件留在原位。想继续用旧存档，就在游戏关闭时把 `data` 目录拷过去，或者把 `VICTORY_DATA_DIR` 指向旧目录。
- `VICTORY_CACHE_DIR` 和 `VICTORY_DATA_DIR` 分别覆盖 `victory.toml` 里 `[paths]` 对应的项。这两项优先级高于 `VICTORY_HOME` 下的 `cache`、`data` 默认值。Pareto 启动器用 `cache-pareto`，除非设了 `VICTORY_CACHE_DIR`。显卡驱动和第三方 SDK 各自管理自己的内部缓存，互不相干。
- 需要 Windows 10 或 11、32 GB 以上内存、SSD，以及装了较新驱动的 NVIDIA GeForce RTX 显卡。本仓库和 release 里**不含任何游戏文件**。
- **每个新版本首次启动都要先编译全部着色器。** 新的 `victory.exe` 开着 DLSS 帧生成时，首次启动大约只有 14 帧，之后恢复正常。所以首次启动会在游戏出第一帧之前把所有着色器翻译并编译完，命令行里会说明进度，然后按正常帧率游玩。这要花点时间，但同一版本不会再来一次（标记留在 `%LOCALAPPDATA%\victory\warmed`）。旧行为（先玩十秒再重启游戏）仍然保留：`--set VICTORY_WARMUP_RESTART=10`。
- <a id="mfg-unlocker"></a>**RTX 20 / 30 显卡：可以通过 [MFG Unlocker](https://github.com/dashdogy/MFG-Unlocker) 模组开 DLSS 多帧生成（MFG）。** 本分支支持加载它，但模组是别人写的：既不是 NVIDIA 做的（NVIDIA 的 DLSS 帧生成只给 RTX 40 及以后），也不是本分支做的，我们也没在 RTX 20/30 上实测过。它是一个选项，默认关闭：**F1 → MFG UNLOCKER → ON**，然后重启。打开后，下次启动会自动从模组自己的 GitHub release 下载（v1.7.2，约 5 MB，会和作者公布的 SHA-256 校验）到 `%LOCALAPPDATA%\victory\mfg-unlocker`，之后每次启动都加载。不会改名或复制任何东西。脚本启动器（`scripts\play-foxhound.ps1`，以及通过它的 Steam）也会加载；以前只有 `victory play` 会，所以从脚本启动时只有开关、没有模组。它解锁的是 DLSS 帧生成，所以**必须开着 DLSS，并且 FRAME GENERATION 设为 2X 或更高**；帧生成关着、或者选了 FSR 3 时，模组会被跳过而不是白加载，启动提示会说明。生成的帧只出现在游戏本体画面里，且窗口要有焦点——标题画面和加载时不出现。启动提示会显示 `FRAME GEN: DLSS, UNLOCKED BY A MOD`。RTX 20/30 首次启动也会问一次（默认选否，除非你输入 y）。`victory.exe get-mfg` 手动下载。模组会在 `victory.exe` 旁边写自己的 `RTXMFG-...` 日志和设置，按 Backspace 打开它的菜单。启动提示显示「UNLOCKED BY A MOD」，日志里也会记录已加载。如果游戏崩溃或帧生成失败，在 F1 里关掉它（或者在 `%LOCALAPPDATA%\victory\victory-settings.txt` 加一行 `VICTORY_MFG_UNLOCKER=`）。这些卡上完全受支持的方式是 FSR 3 帧生成（2 倍）。把模组的 `winmm.dll` 版本放在 `victory.exe` 旁边也仍然可用。
- RTX 20/30 还可以跑 [DLSS Enabler](https://www.nexusmods.com/site/mods/757)（同样不是我们的；在 RTX 2080 上用脚本启动器试过）：按 Streamline 的计数能出 2 到 6 倍帧。配置要四步，而且有已知缺陷，见 [docs/dlss.md](docs/dlss.md#rtx-20-and-30-cards-dlss-enabler-a-mod-not-ours)。

**一台电脑有多张显卡时怎么选卡**

如果 VIctory 选的卡不是你想要的，在 `victory.exe` 所在目录打开 PowerShell，设好 `VICTORY_ADAPTER` 后从同一个窗口启动。

```powershell
$env:VICTORY_ADAPTER = 'RTX 5070 Ti'
.\victory.exe
```

把 `RTX 5070 Ti` 换成你显卡名字里有辨识度的一段。VIctory 会用第一张名字包含该文本的硬件适配器，不区分大小写。没有匹配项时用默认选择。运行日志里 `host device on the card` 那一行的 `adapter` 字段会显示它最终选了哪张卡。

**游戏内操作**

F1 里 **CONTROLS** 可选 Auto、Keyboard、Gamepad、DualSense (Native)，改完保存并重启生效。Auto 保持混合输入行为。Keyboard 使用键盘模拟手柄。鼠标捕获在 Auto 和 Keyboard 下是独立设置。Gamepad 接受 XInput，XInput 不可用时使用原生 Sony HID。DualSense (Native) 通过 USB 或蓝牙直读原版 DualSense 和 DualSense Edge，即使挂着虚拟 XInput 手柄也照读。

- **F1** 打开设置菜单（方向键选择与修改，回车确认）：DLSS、帧生成、帧率上限、`VEHICLE AUTO-CENTER`（载具自动回中）等等。
- 想在 F1 里用手柄操作，启动前设 `VICTORY_MENU_PAD=menu`。用键盘或你在输入软件里映射到 F1 的备用按键打开 F1。0 号槽的物理手柄上，十字键上下选行，左右改值，A（Cross）确认，B（Circle）返回。选 **STATS PANEL (F3)** 可以切换 F3。
- 想用 L3+R3 开关 F1，设 `VICTORY_MENU_PAD=1`，两个摇杆在 250 ms 内先后按下（按下时两者要有重叠），松开两个后才重新待命。游戏用到这个手柄时，两次按下会按原始样本照常传给游戏，所以这个快捷键也可能触发游戏内绑定。如果游戏占用了这个组合，改用 `menu` 配一个专门的 F1 键。
- 手柄导航默认关闭。只在 F1 打开、有焦点、且没有挂起的手柄切换时，才接受新的导航按键。被吃掉的按键会一直压住直到松开或失焦。后台时整个手柄照常透传。其他手柄槽位、摇杆和扳机也照常透传。
- 在键鼠模式下，菜单仍可读取 0 号槽的 XInput 手柄，同时游戏继续接收键鼠输入。在 **Key Bindings** 里用 A 选中一行，然后按下要绑定的键盘键或鼠标键。B 取消待定绑定或返回设置。
- **F3** 显示状态面板（帧率、帧生成、绘制调用数、GPU 与内存数据）。
- **手柄**：Xbox（XInput）手柄、PlayStation 4/5 手柄、通用 HID 手柄（DirectInput），比如那些标着「PC Controller」「USB Gamepad」的杂牌 USB 手柄（用 DragonRise「PC Controller」，0079:0126 测过）。接了 Xbox 手柄时会优先读它。通用手柄没有震动。按键按 PlayStation 的相似布局（罗技和任天堂手柄用各家惯用编号，这里没测）。飞行摇杆或方向盘也会被当成手柄读；如果它自己会带动视角，就把通用手柄关掉（见下）。如果你的手柄识别不对，在命令行跑 `victory.exe pads`，然后逐个按键，它会显示每个键发出的编号。然后把一行 `VICTORY_PAD_BUTTONS=` 加到 `%LOCALAPPDATA%\victory\victory-settings.txt`，按 A,B,X,Y,LB,RB,LT,RT,View,Menu,LS,RS 的顺序填编号（A 是最下面那个键）。默认是 `VICTORY_PAD_BUTTONS=3,2,4,1,5,6,7,8,9,10,11,12`。`VICTORY_GENERIC_PADS=0` 关掉通用手柄（`VICTORY_DUALSENSE=0` 只关 PlayStation 手柄）。
- **F8** 实时切换载具镜头自动回中的旁路（默认已旁路；`VICTORY_VEHICLE_AUTO_CENTER=1` 或 **F1 > VEHICLE AUTO-CENTER** 可重新启用）。
- **F9** 手动切换鼠标光标捕获；**`[`** / **`]`** 把鼠标灵敏度降/升 15%。
- **原生 1:1 鼠标瞄准与键盘操作**（默认 `VICTORY_NATIVE_MOUSE=1`；设为 `=0` 则回退到 `VICTORY_MOUSE_CAPTURE`）：
  - **视角与菜单**：原始鼠标位移按 1:1 驱动视角弧度，带原生 ADS/倍镜缩放；在暂停菜单、地图、商店/弹窗界面和 **F1** 浮层上自动释放并恢复光标（点回画面即可重新锁定，且不会误开火）。
  - **步行 / 飞行器**：`WASD` 移动/俯仰，`左键` = RT（开火），`右键` = LT（瞄准），`中键` / `H` / `Ctrl` = R3，`Shift` / `F` = L3，`空格` / `回车` = A，`R` / `退格` = B，`X` / `Y`，`Q` = LB，`E` = RB，`Esc` = Menu，`Tab` = View，方向键 = 十字键（没接手柄时，`IJKL` 和 `Z`/`C` 也能驱动替身右摇杆和扳机）。
  - **轮盘（`Q`）**：移动鼠标选择扇区；滚轮通过 `RT` / `LT` 切换子项（`VICTORY_WHEEL_SCROLL_INVERT=1` 反转滚轮方向）。
  - **驾驶（非飞行载具）**：`W` = RT（油门），`S` = LT（刹车/倒车），`A`/`D` 转向，`左Shift`/`左Ctrl` 前后俯仰（摩托/船），`空格` = A，`E` = RB（手刹），`F` = L3（喇叭），`中键` = R3（回头看），轮盘关闭时 `右键` = LB / `左键` = RB。
  - **可调环境变量**：`VICTORY_MOUSE_SENS`（默认 `0.0015`）、`VICTORY_MOUSE_INVERT_Y=1`、`VICTORY_WHEEL_SENS`（默认 `0.008`）、`VICTORY_WHEEL_SCROLL_INVERT=1`、`VICTORY_VEHICLE_AUTO_CENTER=1`、`VICTORY_NATIVE_MOUSE=0`。关掉原生瞄准后，原有的 **F1 > MOUSE AND KEYBOARD** 模式会使用 `bindings.ini` 里的自定义键位和灵敏度。

**自己编译**

先装 [Rust](https://rustup.rs) 和带「使用 C++ 的桌面开发」的 [Visual Studio Build Tools](https://visualstudio.microsoft.com/visual-cpp-build-tools/)，然后在 PowerShell 里：

```powershell
git clone https://github.com/suluojin-ui/victory-zh
cd victory-zh
.\Get-NVIDIA-DLSS.cmd
powershell -ExecutionPolicy Bypass -File scripts\play-nvidia.ps1 -Exe 'D:\Games\MyDump\game_scarlett_master.exe'
```

最后一行换成**你自己的** `game_scarlett_master.exe` 路径。首次启动会编译这一层，要几分钟。

**通过 Steam 启动（为了手柄支持）**

Steam 的「添加非 Steam 游戏」浏览框只列 `.exe`，所以 `play-foxhound.ps1` 选不进去；而且从 Steam 外部启动的游戏拿不到 Steam 覆盖层和 Steam Input，而 Stadia 手柄恰恰需要这个（蓝牙下它是通用 HID 手柄而非 XInput，正是 Steam Input 把它转成游戏能读的虚拟 Xbox 手柄）。

`scripts\play-foxhound.exe` 就是这个脚本编译成的、Steam 能接受的可执行文件：它会启动 Windows PowerShell 并带上旁边的 `play-foxhound.ps1`，参数原样转发，所以启动选项就是脚本自己的选项。

1. 先编译一次（本仓库反正也需要 Rust）：

   ```powershell
   scripts\build-steam-launcher.cmd
   ```

2. Steam → **游戏 → 添加非 Steam 游戏 → 浏览**，选第 1 步生成的 `scripts\play-foxhound.exe`，然后点**添加所选程序**。想改名就右键属性里改。

3. 右键它 → **属性 → 启动选项**，把**你自己的** `game_scarlett_master.exe` 路径填进去，别加别的：

   ```
   "D:\Games\MyDump\game_scarlett_master.exe"
   ```

   第一个参数如果不是开关，会被当作游戏路径并自动加上 `-Exe`；脚本的选项同样可用，比如
   `"D:\Games\MyDump\game_scarlett_master.exe" -FrameGen -Dlss balanced`。
   或者把这些写进 `scripts\play-args.txt`（一行一个参数，`#` 开头是注释），启动选项留空。

   脚本通过 `-More` 接收的开关在这里也能用，写成 `NAME=VALUE`（命令行写不了哈希表）：多个用逗号分隔、放在同一个参数里 ——
   `-More VICTORY_GAMEPAD_LOG=1,VICTORY_AMBIENT=0.8`。`NAME=` 表示取消该开关。

4. 手柄：Steam → **设置 → 控制器**，打开**为 Xbox/PlayStation 控制器启用 Steam Input** 和**通用手柄配置支持**（Stadia 手柄属于通用手柄，所以第二项才是让 Steam Input 接管它的关键）。从 Steam 启动游戏，在它的控制器设置里选一个手柄模板。

   必须从 Steam 启动才行：Steam Input 只对 Steam 自己启动的游戏生效。先配对手柄（Stadia：按住 **Stadia** + **Y** 直到灯闪；Windows 设置 → 蓝牙），并在 设置 → 控制器 里确认 Steam 能列出它。

   如果游戏里没反应，先带 `... -More VICTORY_GAMEPAD_LOG=1` 启动一次：日志（`%LOCALAPPDATA%\victory\logs`，命令行 `Log:` 行指出的那个文件）会按手柄槽位说明哪条 XInput 路径响应了、手柄发了什么，或者根本没手柄响应。

   **F1 里的 MOUSE AND KEYBOARD（`VICTORY_MNK=1`）会整体关掉手柄读取** —— 由鼠标键盘代替手柄，此时 Stadia 手柄和 Steam Input 的虚拟手柄都不会被读取。要用手柄就在 F1 里把 MOUSE AND KEYBOARD 关掉（启动时命令行 `mouse/keyboard on: ...` 那行会说明它是否开启）。

- 整条链都是 Steam 启动的（它的 PowerShell、脚本、`victory.exe`、游戏本体），所以 Steam 认为游戏在运行，覆盖层和 Steam Input 会一直挂到游戏窗口关闭。
- F1 菜单保存的设置仍在脚本存放的位置（本目录下的 `victory-settings.txt`），因为跑的是同一个脚本。
- **改用 release 下载版：** 如果 `victory.exe` 就在游戏副本目录里，把*那个*加进 Steam，启动选项留空 —— 无参数启动时它会运行旁边的游戏本体。不过它的开关是内置启动器自己的，F1 设置会存到 `%LOCALAPPDATA%\victory\victory-settings.txt`。

选项、完整要求与细节见[怎么运行](#怎么运行)。

本分支是 [VIctory](https://github.com/Marvisak/VIctory) 的 fork —— 一个兼容层，用**你自己提供**的文件在 Windows 上原生运行 Xbox Series 游戏，针对 **NVIDIA RTX** 显卡调优。

> **本仓库不含任何游戏文件、代码或素材。** 你需要自己合法获得游戏副本。本项目与游戏开发商、发行商以及 NVIDIA 均无关联，也未获其背书。详见
> [docs/asset-policy.md](docs/asset-policy.md)。

## 站在许多项目的肩膀上，每一个都实际跑过

本仓库不是从单一来源长出来的，今天的基础是一场长期对比的终点，而不是工作的起点。
我们在同一台 NVIDIA 电脑上编译、运行并测量了许多项目：Leonida、
[Marvisak 的 VIctory](https://github.com/Marvisak/VIctory)、
[fxceless 的 fork](https://github.com/fxceless/victory-fork)、
[7900 XTX 分支](https://github.com/avatarmanz/VIctory-7900XTX)、
[Belobug 的](https://github.com/Belobug/VIctory-Belobug-AMD)、
[DexNom 的](https://github.com/DexNom/VIctory)、
[CGBJ 的 cool_fox](https://github.com/codec-d/cool_fox)、Kelvaroq 的、Neptune、
xcl（同一款游戏的另一个兼容层），以及后来的
[foxhound](https://github.com/readmet3xt-lab/foxhound)。每一个我们都找出它在 RTX 卡上卡住的原因，修掉或绕过，测出结果，再把经验带到下一个。发到这里的每个 pull request 都在合并前用同一张卡编译并运行过。没有哪个项目能独自走到今天，而「挑出跑得最好的基础」只是这项工作众多成果中的一个。

### 本分支带来了什么

不是一处修复，而是一长串：数天的工作，很多是通宵，横跨上述每一个代码库，在同一台 RTX 电脑上做了 300 多次实测运行，每个故障都追到根因才进下一个构建。涉及渲染、速度、画面，以及最基本的「能不能玩」：

**渲染修复**

- **NVIDIA 上不再丢绘制调用。** NVIDIA 把视图堆的上限压得比游戏请求的低，每帧有几千个绘制调用被丢弃，画面几乎不刷新，角色瞬移。描述符槽池重构到几乎不再丢。
- **Series S 的菜单、加载画面和字幕**（此前全黑，界面平面叠在游戏画面上），以及**会动的脸**（它们的网络数据按整数传递）：移植自 fxceless 的 pull request 1189 和 927，并在这张卡上调通。
- **开场视频不再闪**：之前帧序是乱的。
- **黑斑消失**：着色器里一个错误数值被模糊和超分扩散成脸上和空中的斑块，现在在写入处就拦住了。
- **房间发白、发雾的原因查清并压住**：游戏的实时光追在结构构建器关闭的状态下运行，所有光线都打空。哪些 pass 可以在不让画面布满彩虹噪点的前提下省掉，是逐个 pass 试出来的。
- **光线追踪结构构建器在 NVIDIA 上跑起来**（基于 CGBJ 的渲染器）：因此被丢弃的绘制调用从每帧几千降到 1。
- **游戏后段的白屏与黑洞**通过实战抓帧继续追查：同样是那个缺失的结构导致每帧几千个绘制调用被丢弃。

**速度**

- **内存比较搬到显卡上**：以当时的基础算，从 11 帧提升到约 22 帧。
- **设置靠实测而不是猜**：同一个场景，一次只改一个开关，反复跑。
- **基础版本本身靠测量选定**：同样的房间从 15–17 帧提升到 26–30 帧，而且分辨率更高。
- **30 帧是游戏自带的帧间隔**，不是本层的限制：找到并解除了。

**画面与帧**

- **用 DLSS 替代游戏自带的超分**，模型和模式可选。
- **DLSS 帧生成，每渲染一帧最多显示六帧**，游玩中可切换和修改、无需重启 —— 前提是启动时已开启，或用 `-FrameGenReady` 预先就绪（foxhound 是 2 倍，启动时设定）。按 Streamline 自己的计数，确实显示 2、4、6 帧。
- **12 GB 满显存下帧生成不出帧的原因**查明并修复：现在会为它预留显存空间。
- **画面左上角的帧率**：每秒渲染帧数，开帧生成时还显示每秒显示帧数（`FPS: 28.4  FG: 170.4`）。

**可玩性**

- **F1 设置菜单**（所有构建都有）：DLSS、帧生成、帧率上限、主机档位、画面尺寸、光照估算和主要速度开关，保存到 `victory-settings.txt`，下次启动生效（「SAVE AND RESTART NOW」会立刻重启，「SAVE AND CLOSE GAME」保存并关闭游戏；标着 LIVE 的项立即生效）。
- **F3 状态面板**（所有构建都有）：帧率与帧时间、开帧生成时的显示帧数、绘制调用数、GPU 和提交线程忙闲、拷贝量、内存与显存。菜单里也能开关。
- **开阔水面不再有黑块。** 游戏的两个水面光照程序在 32 lane 的卡上只能以某种形式运行，会把整片海面瓦片留黑（船周围、岸边、桥下），还每帧多吃约 15 ms 显卡时间。这些卡上直接跳过：第一次开船时没有黑块、30 帧而不是 25 帧（RTX 5070），代价是水更暗更蓝。菜单里的 WATER LIGHT（`VICTORY_WATER_LIGHT=1`）会把它们重新打开。`--set VICTORY_WATER_VOLUME_PORTALS=1` 单独启用 volume-portals compute 着色器在 32 lane 主机上的实验性降级。显式设置的 `VICTORY_WAVE_WIDE` 优先级更高。
- **拿着手柄时屏幕不会自动熄灭。** 游戏的手柄输入走 GameInput 合成手柄，系统的活动计时器不认它，于是 Windows 按显示超时把画面关掉。现在整个运行期间都会持有显示与睡眠请求（`VICTORY_KEEP_AWAKE=0` 则不干预电源计划）。
- **一条命令开玩**：启动器首次会自动编译这一层，并应用菜单保存的设置。
- **`Get-NVIDIA-DLSS.cmd`**：只取实际加载的那 8 个 NVIDIA 文件（约 70 MB），从 NVIDIA 263 MB 的发布包里单独拉出来，不用下全套。NVIDIA 的许可不允许仓库携带这些文件，所以只能从 NVIDIA 取。

**实测，而不是想当然**

- 发到这里的每个 pull request 都逐行读过，凡是动到游戏的，都在合并前用这张卡编译运行过：目前十个。

这些成果今天的归属：本树中属于本分支自己的代码是 F1 菜单、所有构建里的状态面板、水面光照开关、2 到 6 倍帧生成及其热切换与显存处理、解除的帧率上限、帧率显示行、启动器和 NVIDIA 文件获取器。描述符槽、显卡上的比较、界面平面和面部网络由 foxhound 这条线以它自己的形式承载。黑斑清洗、选卡器和光追构建器路径在本仓库历史里，等这条基础需要时再拿过来。

### 2026-11-26 起的基础：foxhound

2026-11-26，本分支切换到
[readmet3xt-lab/foxhound](https://github.com/readmet3xt-lab/foxhound)
（`02fc18a`，GPL-3.0-or-later）。在同一台电脑上，它以更高的分辨率跑同样的房间，帧率接近本分支原来的两倍，所以它的代码树成了本分支的代码树，历史保留，本分支自己的增补叠在上面。foxhound 是什么、怎么来的，见它自己的 README（保留为
[docs/README-foxhound.md](docs/README-foxhound.md)）；它的测量数据在
[docs/findings.md](docs/findings.md)。

foxhound 带来的是：

- 原生 2560x1440 的 Series X 档；
- 通过 NVIDIA Streamline 的 DLSS 超分和 DLSS 帧生成，游戏运行时才加载（编译时不需要任何 NVIDIA 文件）；
- 用间接光和反射的估算值替代游戏的光追，场景切换时的卡顿更少。

本分支在其之上的增补见上文[本分支带来了什么](#本分支带来了什么)。

## 当前状态

在一台电脑上实测：Windows 11、Ryzen 7 9800X3D、64 GB 内存、**GeForce RTX 5070 12 GB**；游戏为 Xbox Series 版 v1.0.2.1，Series X 档，2560x1440 输出，DLSS 质量。帧率是本层自己的计数，场景为开场房间。

| | |
|---|---|
| 开场房间 | 多数 26–30 帧渲染（每帧 33–38 ms） |
| 帧生成 | 在此之上 2 到 6 倍：按 Streamline 自己的计数，每渲染一帧确实显示 2、4、6 帧 |
| 设备丢失、崩溃 | 实测运行中没有 |
| 换到这个基础之前（Series S，720p 经 DLSS 到 1080p） | 同样房间 15–17 帧 |

foxhound 自己在 RTX 4070 SUPER 上的测量数据在它的 README 里。

已知的问题：

- **没有光追。** 游戏自带的光追是关的（`VICTORY_BVH_BUILDER=1` 或菜单里的 RAY TRACING 可以打开：在这个基础上很慢，画面也是坏的）。间接光和反射由估算值代替。
- **帧生成需要显存空间。** 本层会把显存按预算填满纹理；启动时就开帧生成的话，启动器会预留五分之一预算（仅「就绪」状态时略少），所以后期还会有一些纹理加载。在 12 GB 满显存的卡上从菜单中途打开，仍可能提示显存超预算；此时照常运行，但可能不均匀。
- **只有在游戏窗口获得焦点时才生成帧**，切换后大约要等一秒才出帧。
- **每个新构建的首次运行都会卡顿**，因为驱动在编译管线（foxhound 的 README 里「预热」一节说明了如何提前编译）。
- 「SAVE AND RESTART NOW」可能把旧游戏进程留在后台且没有窗口；重启电脑后才会消失。
- foxhound 列出的已知问题（热浪 pass 被省掉、过场卡顿）在这里同样适用。

## 怎么运行

需要 Windows 10 或 11（x64）、支持 AVX2 的 CPU、32 GB 以上内存、SSD、装了较新驱动的 NVIDIA GeForce RTX 显卡（帧生成要 RTX 40 及以后，且开启硬件加速 GPU 计划；超过 2 倍需要 RTX 50）、[Rust](https://rustup.rs)（工具链已锁定版本）、带「使用 C++ 的桌面开发」的 Visual Studio Build Tools，以及**你自己的** Xbox Series 版 v1.0.2.1 游戏副本（含 `game_scarlett_master.exe` 的目录）。

翻译后的着色器需要支持 Shader Model 6.6 且能直接索引描述符堆的 D3D12 运行时和显卡驱动。世界中有部分区域用 mesh shader 绘制，也需要 GPU 支持（`D3D12_OPTIONS7`）。GeForce RTX 20 及以后支持该特性；GeForce GTX 10 系即使装了 Agility SDK 也不支持。

```powershell
git clone https://github.com/suluojin-ui/victory-zh
cd victory-zh
copy victory.example.toml victory.toml      # 然后把 game_dir 设成你的游戏副本目录（不能在本目录内）
.\Get-NVIDIA-DLSS.cmd                        # 只需一次：NVIDIA 的 DLSS 和帧生成文件，约 70 MB
.\Get-D3D12.cmd                              # 只需一次，仅 Windows 10：微软较新的 Direct3D 12 运行时，约 22 MB
scripts\play-nvidia.ps1 -Exe 'D:\Games\MyDump\game_scarlett_master.exe'
```

首次启动会编译这一层（几分钟）。`Get-NVIDIA-DLSS.cmd` 从
[NVIDIA-RTX/Streamline](https://github.com/NVIDIA-RTX/Streamline) 取文件到
`nvidia-sdk\`（已 git 忽略）。它们是 NVIDIA 的文件，遵循 NVIDIA 的许可（许可文本一并保存在旁边）；本仓库不携带、也无权携带。不运行那个文件就不会下载任何东西；如果你已有 Streamline SDK，用 `VICTORY_STREAMLINE_DIR` 指向别的目录。

`scripts\play-nvidia.ps1` 就是 `scripts\play-foxhound.ps1`，只是用了本分支一直以来的名字。它的选项：

| 选项 | 作用 |
|---|---|
| *（无）* | Series X 档，2560x1440，DLSS 质量，不限制帧率，帧生成已就绪但关闭 |
| `-FrameGen`、`-FrameGenX 4` | 启动即开帧生成，每渲染一帧显示 2 到 6 帧 |
| `-Dlss off` / `dlaa` / `balanced` / `performance` | 用游戏自带超分，或换一种 DLSS 模式 |
| `-Fps 60` | 帧率上限（30 是游戏自带的） |
| `-SeriesS` | Series S 档：内部 1280x720，更快更糊 |
| `-Res 1080to1440` / `4k` | 场景 1080p 由游戏放大 / 原始 3840x2160 输出 |
| `-FrameGenReady` | 帧生成置为就绪但不开启，这样 F1 菜单能在游玩中开关（会损失帧率：就绪时帧要走 Streamline 的交换链；不启用的话，F1 里的改动要下次启动才生效） |
| `-FgType auto` / `dlss` / `fsr` | 选哪种帧生成（见本页开头）；FSR 3 的 DLL 从 `VICTORY_FIDELITYFX_DIR` 取，否则用此处的 `amd-sdk\FidelityFX\bin` |
| `-Preload` | 游戏启动前把所有着色器和此前运行过的管线编译好（每个构建或驱动一次，做完会记住），在游戏自己的启动画面上叠一个进度窗口：当前步骤、进度、剩余时间，以及 Skip（或 Esc）立刻进游戏 |
| `-Splash <文件或 URL>` / `-NoPreloadWindow` | 给预编译窗口换一张背景图（URL 会先下载一次到 `%LOCALAPPDATA%\victory\splash`）/ 预编译进度只显示在命令行 |
| `-Build diag` | 诊断构建（更慢；F3 面板里多出抓帧、时间线、录制时间） |
| `-More @{VICTORY_X='1'}`、`-More VICTORY_X=1` | 追加或覆盖任意开关（后一种写法用于写不了哈希表的地方：Steam 启动选项、`play-args.txt`） |

脚本从 `VICTORY_HOME`（若已设置）下的 `victory-settings.txt` 读取 F1 设置，默认读仓库目录下的那份。把这个文件改名就能恢复脚本默认值。要全屏，先启动游戏，再在另一个窗口运行
`.\scripts\fullscreen.ps1`。Alt+Enter 切换无边框全屏；不使用独占全屏。启动器启动时会打印日志路径。运行 `victory.exe config` 可查看当前存档目录。

`Play-MyRig.cmd`（`scripts\play-rig.ps1`）是 `victory.exe play` 的包装器：先检查电脑（提交空间、残留的游戏进程、快慢核、显存），再据此挑设置。它的 `-Summary` 能把一次运行的日志转成帧率、卡顿和内存数据，方便对比不同设置。见 [docs/rig-launcher.md](docs/rig-launcher.md)。

如果菜单能进、但加载场景就退出游戏，请看
[Windows 内存排障指南](docs/windows-memory.md)。它讲的是 32 GB 内存或 8 GB 显存的机器上怎么检查内存。

## 工作原理与测量结果

- [docs/README-foxhound.md](docs/README-foxhound.md)：foxhound 自己的 README（手动配置、预热、它的开关）。
- [docs/troubleshooting.md](docs/troubleshooting.md)：常见报错及处理办法。
- [docs/architecture.md](docs/architecture.md)：这一层由哪些部分组成。
- [docs/findings.md](docs/findings.md)：支撑各项选择的测量数据。
- [docs/dlss.md](docs/dlss.md)：DLSS 与帧生成。
- [docs/linux-proton.md](docs/linux-proton.md)：在 Linux 上编译以及在 Proton 下的初次运行（实验性）。
- [docs/fork-ray-tracing.md](docs/fork-ray-tracing.md)：游戏的光追与光照估算。
- [docs/asset-policy.md](docs/asset-policy.md)：本仓库可以放什么、不可以放什么。
- [docs/crash-addresses.md](docs/crash-addresses.md)：最常见的几处停止，按 `crashes.log` 里的地址列出，以及各自已知的情况。

## 致谢

这是一棵别人工作的树，上面加了一点点，历史都保留着。

- **[foxhound](https://github.com/readmet3xt-lab/foxhound)**，作者 readmet3xt-lab：2026-11-26 起本分支的基础，并由此承接：
- **[VIctory](https://github.com/Marvisak/VIctory)**，作者 Marvisak 及贡献者：加载器、运行时服务、Direct3D 12 后端和着色器重编译器。
- **[fxceless/victory-fork](https://github.com/fxceless/victory-fork)**、
  **[avatarmanz/VIctory-7900XTX](https://github.com/avatarmanz/VIctory-7900XTX)**、
  **[codec-d/cool_fox](https://github.com/codec-d/cool_fox)**、
  **[DexNom/VIctory](https://github.com/DexNom/VIctory)**、
  **[Belobug/VIctory-Belobug-AMD](https://github.com/Belobug/VIctory-Belobug-AMD)**
  以及 foxhound 的 README 里列出的其他项目。
- 在切换到新基础之前向本分支提交 pull request 的所有人；那些工作都在历史里，位于当时名为 `main` 的分支上。
- 用自己的存档测试存档共享（F1 > EXPORT SAVE / IMPORT SAVE）的
  [DueTonight](https://github.com/DueTonight) 和
  [mikan123pro](https://github.com/mikan123pro)，见
  [discussion #520](https://github.com/trustno1-coder/VIctory-NVIDIA/discussions/520)。
- NVIDIA Streamline、DLSS 和 Reflex 属于 NVIDIA；运行时由你提供的目录加载。
- 本分支相当一部分代码是用 [Claude Code](https://claude.com/claude-code) 写的。

## 许可

GPL-3.0-or-later，与 VIctory、foxhound 一致。见 [LICENSE](LICENSE)；唯一不在其覆盖范围内的文件在 [docs/asset-policy.md](docs/asset-policy.md) 中有说明。

---

**QQ 交流群：913918345** ｜ 汉化：suluojin-ui ｜ 基座：[readmet3xt-lab/foxhound](https://github.com/readmet3xt-lab/foxhound) ｜ fork 自 [trustno1-coder/VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA)
