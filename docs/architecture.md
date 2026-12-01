# 架构

```
 用户文件（仓库之外）                     VIctory
 ───────────────────────────             ─────────────────────────────────────────
 游戏素材 ─────────────────────────────► victory-pipeline + victory-game
                                         (victory-formats, victory-shader)
                                                    │
                                                    ▼
                                         cache_dir：转换后的数据
                                                    │
 游戏可执行文件 ─► victory-loader ───────► 标题（游戏）代码（原生 x86-64）
                   准备、映射、绑定         │ 导入
                                            ▼
                                         victory-hle ── 宿主 Windows（共享 API）
                                            │ D3D12.X
                                            ▼
                                         victory-gpu ─► 宿主 D3D12
                                            │ 建管线时提交着色器
                                            ▼
                                         victory-shader ◄─► cache_dir
```

着色器是在游戏创建管线的那一刻、用它传进来的字节翻译的，不管那些字节是从哪儿加载的（可执行文件、归档包、内存）。提前从文件转换只是预热。

## 各个 crate

| Crate | 作用 |
|-------|------|
| `victory-core` | 配置、素材政策守卫、日志 |
| `victory-pe` | 只读的 PE32+ 与导入库分析 |
| `victory-loader` | 准备、映射、绑定、内联 call/entry 钩子（`callhook`），并启动游戏映像 |
| `victory-hle` | 主机 API 实现、宿主透传策略，以及原生鼠标/输入钩子（`mousehook`、`gameinput`） |
| `victory-gpu` | D3D12.X 对象、命令列表与显存 → 宿主 D3D12 |
| `victory-shader` | Xbox 着色器容器 → 宿主着色器 |
| `victory-formats` | 显卡的贴图布局（尺寸、平铺、去平铺）、BCPack、音频编解码 |
| `victory-pipeline` | 转换器 trait、按内容寻址的缓存 |
| `victory-game` | 该游戏专用的格式、构建标识与钩子 |
| `apps/victory` | 命令行前端 |
| `xtask` | 素材政策检查、git 钩子 |
| `tests/fixtures/hle-probe` | 供加载器测试用的替身「游戏」（我们自己的代码） |

除 `victory-game` 之外，其余都是平台层，可用任意 Xbox Series 游戏测试。

## 导入解析

对游戏导入的每一个 `dll!function`，按以下顺序解析：

1. 我们在 `victory-hle::modules` 里的实现（永远优先）；
2. 宿主自己的函数，前提是 `HostPolicy` 允许那个 DLL；
3. 游戏随可执行文件一起带的某个 DLL 的导出（像可执行文件那样被映射；仅当前两条都未覆盖时）；
4. 生成的存根，被调用时报告导入名（`--unimplemented trap` 会断进调试器并中止；`zero` 记一条日志后返回 0）。

对由我们实现的主机专用 DLL（例如 `xgameruntime.dll`）调用 `LoadLibrary*`，返回一个伪句柄；对它调用 `GetProcAddress` 能找到我们的函数。对游戏自带 DLL 调用 `LoadLibrary*`，返回其映射后的映像，若无人导入它则先映射。按名字解析与按导入解析一样，游戏只能拿到 `HostPolicy` 放行的宿主 DLL，对它调用 `GetProcAddress` 会返回我们的覆盖实现（与导入绑定处一致）。
`QueryApiImpl` 按 provider 和 interface id 交出我们的运行时对象（`victory-hle::modules::xgameruntime` 列出了各领域）；联机相关领域一律以离线主机身份应答。游戏存档是 `VICTORY_DATA_DIR` 下的文件。

主机的存储是一个盘符，游戏会在上面拼路径。
`victory-hle::modules::files` 绑定所有接收路径的游戏导入（kernel32 和 C/C++ 运行时），并把虚拟盘上的路径改写到它背后的宿主文件夹；持久化本地存储就是 `VICTORY_DATA_DIR` 下某个文件夹对应的一块这样的盘。其他路径原样送到宿主。

exe 的代码访问自己的静态 TLS 用 0 号槽；作为 DLL 映射时它拿到的是另一个槽，所以加载器会重定向这些访问（`victory-loader::tls`）。
`victory-loader::callhook` 用同一套 `rel32` 可达的跳板池，做经过校验的调用点重定向以及 entry/return 钩子（`victory-hle::mousehook` 用于 1:1 鼠标视角注入和载具自动回中旁路，与 `victory-hle::modules::gameinput` 和 `lifecycle` 协同）。
`victory run --execute` 会装上崩溃报告器，把故障位置写成 `module+rva` 并展开故障线程的栈（`victory-loader::crash`）。

`victory census` 不运行任何东西就能展示这套分类结果（它不映射游戏 DLL；`victory run` 不带 `--execute` 会映射）。

## 着色器

`victory_shader::ir::build` 把原生程序转成 SSA，一条机器指令对应一条 SSA 指令。然后 `victory_shader::structure` 去掉 EXEC：lane 掩码变成逐 lane 的布尔值，wave 级掩码测试变成逐 lane 分支，向量指令只在某个 lane 可能带着 EXEC 位为 0 的状态到达时才保留守卫。`victory_shader::resource` 把每个描述符和标量内存地址回溯到它来自的根参数（表、堆、根描述符或常量）。瀑布式循环从第一个 lane 读取的描述符（`v_readfirstlane_b32`），会被回溯到让每个 lane 各自取到不同值的那次逐 lane 加载或选择（掩码的 `v_cndmask_b32`，或者各分支分别赋值的 if/else：按 lane 实际走的分支路径回溯，来自结构化过程），并以非均匀堆索引一次性访问。`victory translate` 把它找到的所有着色器（容器、SGD5 文件）都跑一遍这套流程，并列出它们目前还处理不了的部分。

---

**QQ 交流群：913918345**
