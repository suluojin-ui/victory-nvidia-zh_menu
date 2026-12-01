# Windows 内存排障

如果菜单能进、游戏却在第一次加载场景时退出，请到任务管理器 **性能 > 内存** 里看 Windows 的 **已提交** 计数。它显示当前系统提交量和上限。物理内存可能还剩不少，而提交量已经接近上限。Windows 的页面文件会抬高这个上限。参见[微软的页面文件指引](https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/how-to-determine-the-appropriate-page-file-size-for-64-bit-versions-of-windows)。

## 确认故障

在事件查看器里查看 **Windows 日志 > 系统**，找退出时间附近的 **Resource-Exhaustion-Detector，事件 2004**。在 VIctory 日志里找 `memory allocation of` 或 `left to commit`。带 `0xc0000409` 的应用程序错误需要结合上下文：分配失败和系统事件可以共同指向一次 Rust 的 out-of-memory 中止。显卡压力方面，看 **性能 > GPU** 下的 **专用 GPU 内存** 和 **共享 GPU 内存**，并与程序日志对照。

如果提交量接近上限而分页被禁用，打开 `sysdm.cpl` → **高级 > 性能 设置 > 高级 > 虚拟内存 > 更改**，勾选 **自动管理所有驱动器的分页文件大小**，重启 Windows，然后确认文件已生效：

```powershell
Get-CimInstance Win32_PageFileUsage | Select-Object Name, AllocatedBaseSize
```

重启后再跑一次同样的加载。把第一次和第二次的提交量与 GPU 内存读数都留着，好核对效果。

## 8 GB 显卡的起步配置

先用 Series S 档、关掉帧生成，把首次测试压到最小。下面的命令使用游戏自带的超分，并限制 30 帧。注意看启动日志里的 `console` 和 `switches` 行，因为 F1 保存过的偏好会覆盖启动器选项。

```powershell
.\target\release\victory.exe play 'D:\Games\MyDump\game_scarlett_master.exe' --series-s --dlss off --no-framegen-ready --fps 30
```

4 GB 或更小的卡上，还要设 `VICTORY_CARD_ROOM_FOR_TARGETS_MB=768`：默认的 3,072 MiB 在 Series S 上永远不会被释放，而那里 targets 一直低于 1.5 GiB（见下文 *4 GB 显卡*）。

## 32 GB 内存 + RTX 3060 Ti 8 GB 的复现

Windows 11、NVIDIA 驱动 617.14，上面的 Series S 配置能进菜单，但在加载第一个场景时退出。Windows 在退出前记录了事件 2004。系统提交上限为 32,686 MiB，没有启用的页面文件。用两个管线工作线程重试，系统提交达到 32,647 MiB，而物理内存仍有 7,620 MiB 可用。它随后报告的失败是一次 2,228,240 字节的分配。关掉 `VICTORY_THIN` 并设 `VICTORY_JOIN_PARTS=1` 也照样撞到提交上限后退出。原始退出前最后一次进程内报告显示，本地 GPU 内存约用了 1,380 MiB，预算为 7,256 MiB。

启用自动分页并重启后，Windows 报告有一个 2,048 MiB 的活动页面文件，系统提交上限为 34,734 MiB。用两个管线工作线程，同一构建越过了之前的崩溃点，带着音频和字幕进入了开场过场。采样到的最高提交为 30,716 MiB，余量 4,018 MiB。重启同时也降低了后台提交量，所以这次运行测的是重启与分页的合并效果。

在观察到的过场里，3D 画面仍然是黑的。日志报告有 1,200 多个管线在排队，贴图队列因显存预算被卡住。某次采样中，为将来的渲染目标预留了 1,815 MiB，而驱动报告本地 4,923 MiB 预算里已用约 4,844 MiB。这次运行在关闭窗口时结束。该结果验证了已越过分配失败，过场里的渲染仍待测试。

### 关于不可见画面的后续

同一个检查点，两个管线工作线程、关掉帧生成，在开场过场里得到如下结果：

| 配置 | 观察到的结果 |
| --- | --- |
| 原 Series S 路径，预热 1,561 条已记录管线后 | 画面全黑，有字幕 |
| DLSS Balanced，使用自己的缓存 | 画面全黑，有字幕，尽管 DLSS 派发全部成功 |
| #68 的内部超分，默认 3,072 MiB 目标预留 | 画面全黑，有字幕 |
| 内部超分，1,536 MiB 目标预留 | 即使未用的目标预留降到零，画面仍全黑 |
| 内部超分，1,536 MiB 目标预留，`VICTORY_THIN=0`、`VICTORY_JOIN_PARTS=1` | 3D 街道场景可见，有暗区，贴图队列仍在等空间 |
| DLSS Balanced，1,536 MiB 目标预留，`VICTORY_THIN=0`、`VICTORY_JOIN_PARTS=1` | 黑屏重现。DLSS 派发仍持续成功 |

使用较小预留的内部超分那几次运行，用的是同一构建和同一存档，缓存也在两次运行之间预热过。同步录制有可能是能出可见画面的原因；这次测试没能把它与缓存历史区分开。可见的那次运行，Windows 提交峰值约 32 GiB。贴图队列仍报告压力，后续游玩的画面仍未经证实。

## 4 GB 显卡上

在笔记本 RTX 3050（4 GB 本地显存）、24 GB 内存、Windows 11、NVIDIA 驱动 621.24、独显直连、使用已发布的构建上测得：Series S 档、DLSS Performance、关帧生成、关光追，除下面两项外没有改动任何设置。

这里 targets 占用 1,170 到 1,418 MB，而发布版的判断条件是 `targets >= most / 2`。在 3,072 MiB 默认值下，一半是 1,536 MiB，所以这个判断永远不成立，预留一直卡在 2,624 MB 贴图预算中的 1,654 到 1,902 MB。设 `VICTORY_CARD_ROOM_FOR_TARGETS_MB=768` 和 `VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS=8000` 之后，等 targets 稳定下来它读到 0 MB，额度就转给贴图了。

但这在这张卡上并没有把队列清空。大约 19,500 个槽位两种情况都在等，「in use」比 DXGI 预算高出约 500 MB（3,516 MB 对 3,015 MB，余 143 MB），5,060 个绘制调用下这帧在 GPU 上耗时 272 ms，约合每秒 2.3 帧。运行后期，被阳光照到的表面亮成一片白，与[报告 #609](https://github.com/trustno1-coder/VIctory-NVIDIA/issues/609) 里 8 GB 那次的情形一致。两次运行看的是不同场景，所以画面不能当预留的 A/B 对照；房间日志行可以。

过场黑屏有两种成因值得分开。还有 935 条宿主管线在建时，日志报告每帧有 400 到 1,685 个绘制调用因为没有管线而被丢弃，画面黑着但有字幕；等排队降到 0、大约五分钟之后，几何体就画出来了。这种会自己好。贴图队列没有空间时，几何体会以无贴图状态画出，这就需要把预留释放掉。

## 相关工作

- fxceless 在 32 GB 内存 + 16 GB 显卡的场景切换中报告过类似的分配中止。有一个尚未合并的提案会在提交余量下降时限制管线工作线程、暂停投机性预热。
  [报告 #771](https://github.com/fxceless/victory-fork/issues/771)、
  [提案 #777](https://github.com/fxceless/victory-fork/pull/777)
- VIctory-NVIDIA 上一份 16 GB 内存机器的报告发现共享 GPU 内存存在压力。作者对部分缓冲使用了 CPU 映射的显存。相关启动器工作后来改为可选，且早于当前 foxhound 基础。
  [报告 #6](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/6)、
  [后续 #8](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/8)
- DexNom 在另一张 8 GB 显卡上报告了进入世界后可复现的游戏断点。比对失败特征有助于把它与 Windows 提交耗尽区分开。
  [报告 #104](https://github.com/DexNom/VIctory/pull/104)
- VIctory-NVIDIA 上有两个尚未合并的提案分别处理 Series S 超分和预留给未来渲染目标的显存。两者都可以脱离 Windows 分页单独评估。
  [超分 #68](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/68)、
  [渲染目标预留 #76](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/76)
- 另一位测试者在别的显卡上看到了角色几何体缺失，关掉 `THIN` 和 `JOIN_PARTS` 后又出现。
  [录制模式 #66](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/66)

---

**QQ 交流群：913918345**
