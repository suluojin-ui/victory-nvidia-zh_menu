# 仓库指引

## 项目概览

VIctory-NVIDIA 让一款 Xbox Series X|S 游戏的**自有 x86-64 可执行体直接在 Windows 上原生运行**：不做 CPU 模拟。游戏映像被映射进我们的进程，它的主机导入被绑到我们的实现上，它的 D3D12.X 调用变成宿主 D3D12，它的 RDNA2 着色器二进制被翻译成 PC 上的 DXIL。这个检出是上游 VIctory 的 NVIDIA fork（DLSS、DLSS 帧生成、AMD FSR 3 帧生成、本分支的光追）。

第一条铁律，高于一切：**游戏里的任何东西都不提交** —— 没有素材、没有可执行字节、没有反汇编、没有着色器转储、没有截图（`docs/asset-policy.md:3-15`）。仓库是纯文本的，由 `cargo xtask policy` 静态强制，运行时由 `victory_core::ensure_outside_repo` 强制。

## 架构与数据流

```
游戏可执行体 ─► victory-loader ──► 游戏代码原生运行（x86-64）
                 准备/映射/绑定        │ 导入
                                       ▼
                                  victory-hle ──► 宿主 Windows DLL（HostPolicy）
                                       │ D3D12.X
                                       ▼
                                  victory-gpu ──► 宿主 D3D12（+ Streamline/DLSS、FSR 3）
                                       │ 创建管线时的着色器字节
                                       ▼
                                  victory-shader ◄─► cache_dir（按内容寻址）
```

- `victory run --execute`（`apps/victory/src/run.rs:106`）：CPU 检查 → `Config::load` → `streamline::Asked::from_env` → `victory_loader::prepare`（改写 PE：清掉 `FORCE_INTEGRITY`、零掉校验和、废掉 TLS 回调和导入目录）→ `load`（用 `LoadLibraryExW` 映射）→ `bind_imports` → `write_sites::apply_asked` → 崩溃报告器 → `spawn_main`。
- **导入的解析顺序**（`docs/architecture.md` 的 "Import resolution"）：我们的 `victory-hle` 注册表优先 → 若 `HostPolicy` 允许则用宿主 DLL → 游戏自带的 DLL → 生成的桩（`--unimplemented trap` 会中断并 abort，`zero` 只记一次日志并返回 0）。
- **主机对象不是 COM 对象。** 游戏持有的「指针」是一个 Rust 结构体，其第一个字段是裸 `extern "system"` 函数指针的 `Table<N>`；`QueryInterface` 走 `object::answer`（`crates/victory-gpu/src/object.rs`）。布局是 `repr(C)`，并带 `const _: () = assert!(size_of::<T>() == N)` 检查；游戏内联代码会读的字段故意保持为零（`List::put`、`List::reserved`：「全零，这样每个内联检查都失败」）。
- **着色器在游戏创建管线时翻译**，源是它传进来的字节，不是文件（`docs/architecture.md:24-26`）。`pipeline.rs` 对容器做哈希（blake3）→ `shader_cache` → `victory_shader::emit::translate`。离线的 `victory translate`/`warm` 只是预填同一个缓存。
- 着色器阶段：`Container::parse` → `native_programs`（XDAT/XBCH/FSSM，zlib）→ `gfx10::decode` → `ir::build`（SSA）→ `structure`（去掉 EXEC：lane 掩码变成逐 lane 布尔）→ `resource::track`（描述符 → 根参数）→ `io::raise` → `emit::lower` → DXIL 容器 + 可选的 `dxil.dll` 校验。
- Present 路径（`crates/victory-gpu/src/host.rs:10219`）：`present_planes` → 交换链（FSR-3 / Streamline 代理 / 普通）→ Series-S 双平面合成 → `streamline::present_*` → 把 F3 面板和 F1 菜单画到后缓冲上。

## 关键目录

| 路径 | 用途 |
|---|---|
| `apps/victory` | `victory` 命令行：`run`、`play`、`census`、`inspect`、`translate`、`warm`、`preload`、`replay`、`get-*` |
| `crates/victory-core` | `Config`、`logging::init`、`ensure_outside_repo` |
| `crates/victory-pe` | 只读的 PE32+/COFF 导入库解析（打补丁在 loader 里） |
| `crates/victory-loader` | 准备/映射/绑定/启动游戏；TLS 重定向、线程、崩溃报告器、仅 Zen 2 的指令模拟 |
| `crates/victory-hle` | 主机 API 表面，`src/modules/` 下每个 DLL 一个模块 |
| `crates/victory-gpu` | 117K 行，主体：对象模型 + 命令路径，以及 `host*`/`streamline*`/`replay*` 运行时 |
| `crates/victory-shader` | 51K 行：GFX10 → PC DXIL 翻译器 |
| `crates/victory-formats` | 贴图布局、BCPack、XMA —— **零依赖**，平台级 |
| `crates/victory-pipeline` | `Converter` trait + 按内容寻址的 `Cache` |
| `crates/victory-game` | 唯一与具体游戏相关的 crate（构建身份、SGD5） |
| `xtask`、`.githooks` | 素材政策、git 钩子 |
| `scripts/`、`*.cmd` | PowerShell/cmd 启动器与厂商 SDK 下载脚本 |

## 开发命令

```bash
cargo clippy --workspace --all-targets --locked -- -D warnings      # CI 门 1
cargo clippy --workspace --all-targets --all-features --locked -- -D warnings   # CI 门 2
cargo test --workspace --locked                                     # CI 门 3（不需要游戏数据）

cargo build --release --locked -p victory                           # target\release\victory.exe
cargo build --locked --profile diag -p victory --features diagnostics   # target\diag\victory.exe

cargo xtask policy            # 全树跑素材政策
cargo xtask policy --staged   # pre-commit 钩子跑的就是这个
cargo xtask install-hooks     # git config core.hooksPath .githooks
```

迭代时的更窄检查：`cargo test -p victory-shader --lib`、`cargo test -p victory-gpu`、`cargo clippy -p victory-gpu --all-targets -- -D warnings`。任何地方都**没有 `cargo fmt` 门**（CI、钩子、文档里都没有），而这棵树离 rustfmt 干净还很远：`cargo fmt --all -- --check` 报 3777 处差异，从 `apps/victory/src/main.rs:73` 开始。永远不要在这里跑 `cargo fmt`，也不要重排你没另外改过的行。

跑游戏：`victory run <exe> --console series-s|series-x --execute`，或用启动器 `scripts\play-foxhound.ps1 -Exe <exe>`（`play-nvidia.ps1` 是同一脚本的旧名）和 `PLAY_FRAMEGEN.cmd`。

## 代码约定与常见模式

- **模块文档解释*为什么*，并带证据。** 238 个受跟踪的 `.rs` 文件里有 231 个以一篇 `//!` 文章开头，引测量运行、日期、硬件、issue 号和上游提交（`(VIctory upstream 0b35b7f)`、`(From fxceless/victory-fork c36971b2.)`）。保持这种口吻；`shortcut:` 标签（树内 170 处）标记有意的简化。散文里拼写偏英式（`colour` 186 次对 `color` 132 次，后者多在 `Target::Color` 这类 API 标识符里）。
- **按层报错。** 二进制和管线用 `anyhow::Result` 配 `.with_context(|| format!("reading {}", path.display()))`；叶子 crate 定义 `thiserror` 枚举（`PeError`、`PolicyError`、`ShaderError::{NotDxbc, Malformed, Isa, Unsupported}`）；面向游戏的 HLE 与 GPU 代码返回 **`HRESULT` `i32`**（`S_OK`、`E_NOTIMPL`），其余情况 `tracing::warn!` 并降级。致命的显卡丢失走 `host::fail` → `tracing::error!` → `abort()` 或交给 `on_failure` 的钩子。不要在游戏线程上 `unwrap()`；中毒的互斥量用 `.unwrap_or_else(|e| e.into_inner())` 恢复（`victory-gpu` 里 620 处）。
- **日志**只用 `tracing`（`info!`/`warn!`/`debug!` 配结构化字段，如 `hr = format_args!("{:#010x}", hr)`）；游戏本身的输出进 `target: "title"`。`victory_core::logging::init` 读 `VICTORY_LOG`，回退到 `RUST_LOG`；除非开了 `diagnostics` feature，级别封顶在 INFO（`crates/victory-core/src/logging.rs:16-28`）。
- **环境变量开关就是配置系统。** 存在 482 个不同的 `VICTORY_*` 名字（`grep -rhoE 'VICTORY_[A-Z0-9_]+' crates apps --include='*.rs' | sort -u | wc -l`），光 `victory-gpu` 里就有 389 个；没有中心注册表，只有 F1 菜单里精选的 `ITEMS`（`crates/victory-gpu/src/host/menu.rs`）和 `docs/dlss.md` 里的表。要用既有的辅助函数读，绝不随手写：`toggled!("VICTORY_X")` = 除非值正好是 `"0"` 否则开；`asked_for!("VICTORY_X")` = 只在 `"1"` 时开（`crates/victory-gpu/src/switch.rs:5-69`）。值缓存在 `OnceLock` 里、**只读一次**，所以除了 `VICTORY_AB` 和两个 `live: true` 的菜单项，旋钮没法在运行中途改变。
- **任何地方都不用异步运行时。** 用 `std::thread::Builder` 带名字的线程（`victory-relay`、`victory-window`、`victory-heap-sync`、`victory-pipelines-{i}`、`victory-list-{i}`）、`Mutex`/`Condvar`/`mpsc`/`OnceLock`/原子量。异步形状的主机 API 建在线程之上：`xasync::pending_with` 起一个线程并完成它开始的那次 `XOVERLAPPED` 调用。
- **不做依赖注入**：crate 之间直接调用（`crates/victory-hle/src/modules/d3d12x.rs` 里 `use victory_gpu::device;` 然后调 `device::create`），进程级状态放在 `static` 的 `OnceLock`/`Mutex`/`RwLock` 里（`DEVICE`、`RETIRED`、`SHADER_HEAPS`）。
- **unsafe 无处不在且有文档**：约 2461 个 `unsafe` 块配 2444 条 `// SAFETY:` 注释。`unsafe_op_in_unsafe_fn` 和 `unused_must_use` 全工作区 **deny**；`undocumented_unsafe_blocks` 被允许，因为如 `Cargo.toml` 所记，本 fork 较新的 GPU 代码里还有十一个块缺注释——不要加第十二个。
- **命名**：crate 用 `victory-*`，文件用单词 snake_case（`descriptor.rs`、`copystat.rs`）；有子模块的模块要么 `foo.rs` + `foo/`（`host`、`pipeline`、`streamline`），要么 `foo/mod.rs`（`replay`、`emit`、`gfx10`、`hle` 的 `modules`）——跟着你所在目录的规矩；Win32 形状的函数用 `extern "system"`，CRT 的用 `extern "C"`（`__p___argc`）；常量 `SCREAMING_CASE`；测试函数写成 snake_case 句子、不带 `test_` 前缀（`loads_binds_and_calls_probe`、`rejects_paths_inside_this_repo`）。
- **新增一个主机导入**（`crates/victory-hle/src/modules/mod.rs:3-5`）：写一个 `pub extern "system" fn`，名字与导入完全一致，然后在那个模块 `module()` 函数的 `exports` 里用 `hle_export!(Name)` 列出它；`HleModule::serves` 匹配 DLL 名，尾部 `*` 作前缀（API set），序号解析为 `"#42"`。新模块还需要它的 `pub mod` 行和 `all()` 里的一个位置。`victory census` 列出还缺什么；什么都不注册正是让某个导入落到宿主、游戏自带 DLL 或桩上的原因。

## 重要文件

| 文件 | 为什么重要 |
|---|---|
| `docs/architecture.md` | 权威的 99 行总览；任何跨 crate 改动前先读它 |
| `docs/asset-policy.md`、`xtask/src/policy.rs` | 仓库里允许存在什么——政策源码才是权威 |
| `apps/victory/src/main.rs` | clap 的 `Command` 枚举（`:198`）；doc 注释就是 `--help` 文本 |
| `crates/victory-core/src/config.rs` | `Config::load`：环境变量 > `victory.toml`（`VICTORY_CONFIG`）> 默认值 |
| `crates/victory-gpu/src/switch.rs` | `toggled!`/`asked_for!`，读开关唯一正确的办法 |
| `crates/victory-gpu/src/host.rs` | 唯一的宿主设备、队列、窗口、提交与 present 路径 |
| `crates/victory-shader/src/emit/mod.rs` | `translate`、`emit`、`translation_fingerprint` |
| `victory.example.toml` | 复制成 `victory.toml`（被 git 忽略）；每个路径都必须在仓库之外 |
| `.github/workflows/ci.yml` | 「绿」的完整定义 |

## 运行时/工具偏好

- **Rust，钉住版本。** `rust-toolchain.toml` 钉 `1.98.1`，target `x86_64-pc-windows-msvc`，组件 rustfmt + clippy；`rust-version = 1.88` 是声明的 MSRV。工作区 `resolver = "3"`、`edition = "2024"` —— 2024 语法在用（`#[unsafe(no_mangle)]`、`unsafe extern`、let-chain）。
- **实践中只支持 Windows。** 别处编译不会失败（没有 `compile_error!`），但 `cfg(not(windows))` 的路径都是桩，CI 只跑 `windows-latest`。绝不要凭 CI 绿就说支持 Linux；`docs/linux-proton.md` 讲用 `cargo xwin` 加 Proton 交叉构建。
- **只用 Cargo；到处 `--locked`。** 任何依赖变动都要提交 `Cargo.lock`。注意锁文件被哈希进 `VICTORY_TRANSLATOR`（`crates/victory-gpu/build.rs:24-28`），所以把它翻来翻去会作废每个用户的着色器缓存。
- **`cargo xtask` 是仓库工具**（`.cargo/config.toml` 把它别名成 `run --quiet --package xtask --`）。
- **厂商 SDK 从不入库。** `Get-NVIDIA-DLSS.cmd`（Streamline、`nvngx_dlss.dll`、`sl.interposer.dll` → `nvidia-sdk\`）、`Get-AMD-FSR.cmd`（FidelityFX → `amd-sdk\`）和 `victory get-d3d12`（Agility SDK → exe 旁边的 `D3D12\`）在运行时获取。构建不需要它们。
- **行尾**：`*.ps1` 和 `*.cmd` 是 CRLF，其余 LF（`.gitattributes`）。

## 测试与质量

- 用内置框架的普通 `cargo test`：**1233 个 `#[test]` 函数**，没有 tokio、criterion、proptest 或快照工具；多数是代码旁的内联 `#[cfg(test)] mod tests`，另有十个同级的 `*_tests.rs` 在 `crates/victory-shader/src/emit/` 里，以 `#[cfg(all(test, windows))] mod valu_tests;` 引入。
- 集成测试：`crates/victory-loader/tests/{load_probe,title_dlls}.rs`、`crates/victory-hle/tests/no_dll_planting.rs`、`crates/victory-gpu/tests/replay{,_big}.rs`、`apps/victory/tests/census.rs`。`load_probe` 通过 shell 调用 `$CARGO`、用它自己的 `--target-dir` 来构建 `tests/fixtures/hle-probe`（一个独立 crate，`cdylib`，不在工作区里），因为外层 cargo 占着主 target 目录的锁。
- **测试套件必须能在裸机上通过**：没有游戏数据、没有显卡、没有 fixture。需要真实文件的测试从环境变量取路径，未设时提前返回；需要适配器的测试在 `host()` 为 `None` 时提前返回，WARP 的在 `WarpHarness::new()` 为 `None` 时提前返回。绝不新增需要游戏的测试，绝不提交参考数据：golden 风格的测试把它的 `(len, hash)` 对钉在源码里（`crates/victory-shader/src/emit/bitcode.rs:1248-1257`）。
- `#[ignore]` 意味着「需要一台整机」，原因就是操作说明：`#[ignore = "benchmark"]`、`#[ignore = "a measurement, not a check"]`、`#[ignore = "wants VICTORY_RELAY=2 VICTORY_RELAY_COPY=1 and a process of its own"]`。这样跑：`cargo test --release -p <crate> <name> -- --ignored --nocapture`。唯一的 `[[bench]]` 目标是 `cargo bench -p victory-shader`（`guard_runs`、`harness = false`，CI 不跑）。
- **覆盖率陷阱**：`cargo test --workspace` 从不编译 `crates/victory-gpu/tests/replay*.rs` —— 它们是 `#![cfg(all(windows, feature = "diagnostics"))]`，而 CI 只在 `--all-features` 的 clippy 步骤里对它们做类型检查。动 replay 时用 `cargo test -p victory-gpu --features diagnostics`。
- 提交前，假定 `cargo xtask policy --staged` 会跑：新的 `.bin`、`.png`、`.log` 或任何超过 640 KiB 的文件都会被拒，任何长串十六进制/base64 也一样。允许的扩展名在 `xtask/src/policy.rs:17-19`；树里唯一的例外是 `crates/victory-formats/src/bcpack-tables.bin`，而 `docs/asset-policy.md` 说这类东西别的都不接受。落进历史的违规需要重写历史，不是补一个提交。

---

**QQ 交流群：913918345**
