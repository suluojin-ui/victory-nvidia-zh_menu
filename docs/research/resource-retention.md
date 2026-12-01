# D3D12 资源生命周期与 Linux 内存回收

`resource_retention` 示例会提交生成的缓冲复制，并在回读时校验每一个字。它不需要渲染器、窗口或游戏文件。每个进程执行四次 32 MiB 的波次，并在八次栅栏之后校验 128 MiB。每次栅栏等待有三秒超时。该示例分别记录分配、上传、命令录制、提交与 signal、栅栏完成、回读校验的耗时。

## 运行资源生命周期对照

用工作区的 Windows 工具链构建。在 Linux 上，用 `cargo xwin build` 走同样的 MSVC 目标。

```sh
cargo build --locked --release -p victory-gpu --example resource_retention
```

每种模式都启动新进程。用 `--small` 可以把 64 KiB 的默认缓冲与默认 4 MiB 缓冲做对比。各模式的上传、复制与校验工作量相同。

| 模式 | 默认缓冲的生命周期 | 请求的默认缓冲字节峰值 |
| --- | --- | ---: |
| `release` | 每波创建并释放一组 | 32 MiB |
| `reuse` | 其栅栏完成之后复用一组 | 32 MiB |
| `hold` | 每组一直保留到最后一波 | 128 MiB |

所有模式还会各自保留一个 32 MiB 的上传缓冲和一个 32 MiB 的回读缓冲，直到所有波次结束。探针会在这些时点记录请求的存活字节数：设备初始化时、每次校验回读之后、波次之间、缓冲释放之后、空闲一秒之后、以及丢弃设备之后。本地与非本地 DXGI 用量取自探针创建设备所用的同一适配器。DXGI 查询失败时打印 `NA`。

## 观察 Linux cgroup 与 NVIDIA 客户端

使用隔离的 Wine 或 Proton prefix、一个有界的专用 cgroup v2 服务，以及从 `nvidia-smi` 取得的 NVIDIA 适配器 UUID。该示例取第一个能创建 D3D12 feature level 12.0 设备的非软件适配器。把打印出来的适配器和各客户端 ID 与预期的 GPU 核对。私有 prefix 能把无关的 Wine 进程排除在测量之外。

```sh
python3 scripts/sample_resource_retention.py \
    /path/to/wine /path/to/resource_retention.exe release GPU-UUID phases.jsonl
```

观察器用探针的 `--sync` 握手在采样期间把应用状态定住，同时按 Linux PID 和 cgroup 成员关系采样 NVIDIA 客户端。每次运行给一个新的输出文件名。若子进程或驱动调用挂住，用服务的监管器终止整个进程组。

把请求的存活字节数与同一阶段的 DXGI 及逐客户端驱动读数对比。逐客户端显存包含运行时和设备的分配，其单位和记账方式可能与 DXGI 不同。cgroup 计费包含 Wine 和观察器进程、文件缓存和内核内存，它可以与两个设备计数器都独立变动。释放资源、设备在位时空闲、丢弃设备、退出，是四个不同的检查点。

## 对比 cgroup 软限制

传 `--cache-file` 可以在同一份 D3D12 负载上增加一次固定的 224 MiB 干净、磁盘后备的文件读取。每个新服务用一个新文件，并在服务读取之前让它的页处于冷态。已经进缓存的文件可能被计到别处。观察器在第一波之前读 96 MiB，并在每波旁边安排一次 32 MiB 读取。它记录每次读取的开始与结束，以及波次前后的 cgroup 计数快照。服务限制由调用方设定。

在同一次对比内，保持模式、缓冲大小、回读校验、驱动、文件读取调度、硬限制和 swap 策略不变。处理组要带水位标记，对照组要留有足够余量容纳这份有界缓存。确认处理组在已完成的波次期间存在重叠的文件读取、正的直接回收计数器和 `memory.high` 事件。注意波次边界，因为缓存读取可能在校验之后才结束。重复时反转处理顺序。保留控制台日志和原始遥测，并把未生效或不完整的运行单独记录。

用应用自己的时间线比较耗时在哪里变化。Linux 观察器的单调时间戳框住每一波的启动和其计时行的到达。第一个区间还包含创建那对固定的传输缓冲。进程内计时给出各子阶段的时长。cgroup 计数器覆盖服务内所有任务，所以要定位是哪个线程在回收，需要逐任务追踪。用 PSI 总量测停顿时间，用 `memory.events` 计数事件。硬限制、swap 和 OOM 计数器要分别检查。[Linux cgroup v2 内存接口](https://docs.kernel.org/admin-guide/cgroup-v2.html#memory-interface-files) · [DXGI 显存记账](https://learn.microsoft.com/windows/win32/api/dxgi1_4/nf-dxgi1_4-idxgiadapter3-queryvideomemoryinfo)

---

**QQ 交流群：913918345**
