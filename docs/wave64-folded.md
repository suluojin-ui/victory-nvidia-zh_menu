# 32 lane 宿主上跑 Wave64 程序：每个宿主 lane 承担两个主机 lane

状态：2026-11-27 实现（`crates/victory-shader/src/fold.rs`），默认开启（`VICTORY_WAVE_FOLDED=0` 关闭）。实现细节见文末。

## 为什么

主机的 GPU 大多数计算程序以 64 lane 的 wave 运行。NVIDIA 的 GPU 只有 32 lane 的 wave（D3D12 的 `WaveSize(64)` 会被拒绝）。现有翻译器（决策 0003，`structure.rs` + `emit/lower.rs`）把程序建模成「一个 lane 在执行」：lane 掩码变成逐 lane 布尔值，wave 级测试变成逐 lane 分支。于是在 32 lane 宿主上，64 lane 程序被降级成下列某一种形式（`emit/mod.rs`）：

- 精确（exact），当它的跨 lane 代码不需要超过 32 个 lane 时；
- 「局部 wave」（APPROXIMATE）：每个 32 lane 的半区各当一个 wave，于是横跨 64 lane 的 ballot、计数或 first-lane 读取都变成 32 lane 上的；
- 拒绝（"no wave32 lowering for this wave64 program"）：程序根本不跑。

在开场过场上实测（RTX 5070 Ti，2026-11-27），阴影程序：

| 程序 | 形式 |
|---|---|
| `CS_GenerateShadowMasks`（bc76c37f） | APPROXIMATE（角色阴影呈块状） |
| `CS_GenerateShadowMasks_HairOnly`、`_Raytraced` | APPROXIMATE |
| `CS_TraceShadowRays_Fullres`、`_ScreenSpaceOnlyFullRes` | APPROXIMATE |
| `CS_ShadowRenderTiledCascades*PPPC/CB`、`TiledMisc*PPPC` | APPROXIMATE |
| `CS_GenerateShadowMasks_SampleHairScreenSpace`（2889c213、888af37a） | 拒绝 |

精确形式失败的原因（`VICTORY_WAVE_WHY=1`）：超过 32 lane 的分组共享 LDS、同一 lane 分支区内既有 LDS 读又有写、lane 掩码被当作数据使用、`v_mbcnt`、`v_readlane`、整 wave 的计数或求和被当作数据、first lane 的编号被当作数据。

## 思路

原生代码本来就已经是 32 lane 宿主能精确执行的形式：每个分支都是标量的（在 SCC、VCC 或 EXEC 为零时 `s_cbranch_*`），所以波内控制流是一致的；分歧体现在 EXEC，一个 64 位掩码。保留它：

- 32 lane 宿主 wave 的宿主 lane `t` 执行主机 lane `t` 和 `t + 32`。每个 VGPR 值是一对 `(a, b)`；SGPR、SCC、M0 是统一标量。
- EXEC、VCC 以及所有 lane 掩码保持 64 位，以两个 32 位字持有，在宿主 wave 内是统一的（每个字就是宿主 wave 的一次 ballot）。
- 一条向量指令同时算两个 lane；lane `a` 在 EXEC 的 bit `t` 为 0 时保留旧值，lane `b` 在 bit `t + 32` 为 0 时保留旧值（IR 本来就把旧值作为每次 VGPR 写的操作数）。
- 分支就是原生那些标量分支，在宿主上统一：CFG 保持原生形状（必须可归约，与现在一样）；不做逐 lane 结构化。

跨 lane 操作于是都精确：

| 主机 | 宿主（lane t，a/b 一对） |
|---|---|
| `v_cmp` 产生掩码 | `lo = WaveActiveBallot(cond_a).x`、`hi = WaveActiveBallot(cond_b).x`（应用 EXEC） |
| `v_readlane v, k` | `k < 32 ? WaveReadLaneAt(v_a, k) : WaveReadLaneAt(v_b, k - 32)` |
| `v_readfirstlane` | EXEC 的第一个置位，然后同上 |
| `v_mbcnt_lo/hi` | a 用 `countbits(mask & ((1 << t) - 1))`；b 再加 `countbits(lo)` |
| `s_bcnt1`、`s_ff1`、`s_and_saveexec`… | 对两个字的标量算术 |
| 32 之内的 DPP / permlane | 各半区照旧；跨半区：交换 a/b |
| `ds_*`（LDS） | 不变：地址按主机 lane 计；64 个主机 lane 的分组就是一个 32 lane 宿主 wave，所以 `s_barrier` 仍是分组屏障 |

线程 id：宿主线程 `t` 的主机 lane `t` 有 `id = group_base + wave * 64 + t`，它的配对是 `+ 32`。dispatch 每组线程数为主机的一半（组大小是 64 的倍数时 x 方向 `numthreads` 减半，否则重映射形状）。

## 代价

每个宿主 lane 承担两个主机 lane：ALU 与寄存器用量约为精确 64 lane 运行的两倍，用掉一个宿主 wave 而不是两个。内存流量相同。对上面这些程序（在主机上各需几毫秒）来说可以接受；APPROXIMATE 形式更便宜，但是错的。

## 计划

1. 在 `lower.rs` 旁边新建后端 `emit/folded.rs`，只用于那些 `emit/mod.rs` 本来会降级为 APPROXIMATE 或被拒绝的计算程序（先 `VICTORY_WAVE_FOLDED=1`，之后对这类程序默认启用）。
2. 复用 `lower.rs` 的逐指令值语义（VALU/SALU 算术、内存、图像），对每个 lane 用该 lane 的操作数调用一次；替换它的结构化和掩码处理。
3. GPU 测试照 `emit/wave64_tests.rs` 的方式：运行折叠后的 DXIL，与 `bvh.rs` 风格参考比 ballot、readlane、mbcnt、LDS 交换、带分歧出口的循环。
4. 然后是上面那些阴影程序；与主机开场过场的画面比对（会话记录里有直播参考）。

## 实现（2026-11-27）

在考虑过的两条路（在 IR 之前重写，或在 `lower.rs` 旁边再做一套降级）里选了前者：`fold.rs` 把主机的 wave64 机器码转成 wave32 程序，之后和任何 wave32 程序一样经过 `spill::build`、`structure`、`resource::track`、`io::raise` 和 `lower`（`emit/mod.rs` 的 `folded`，对一个卡住的 wave64 计算程序优先尝试；着色器缓存以开关为键）。

- 主机 lane t + 32 的 VGPR v 是 v + N（N 是程序的 VGPR 数）；后面再跟两个临时量。机器字只表达 VGPR 0–255，所以上份副本保留主机的编号，并通过逐指令的 VGPR 基址（`gfx10::Instruction::vgpr_base`，一张放在折叠代码末尾的表）指认它们的孪生体；IR 里 VGPR 可到 512。`v_add_f64` 和 `v_mul_f64` 也已降级（体积光程序对 double 的 wave 求和）。
- 主机的 EXEC 放在一对备用 SGPR E 里（先放陷阱临时量）。一串向量指令写两遍：`s_mov exec_lo, E.lo` 时低份副本写在低寄存器上；`s_mov exec_lo, E.hi` 时写在孪生体上。遇到「其副本会打乱主机顺序」的指令就结束这一串（一个副本写、另一个副本读的标量寄存器，内存写，EXEC 写）。与待处理串无关的标量指令提前执行。
- lane 掩码操作数：低份副本用这一对的低 dword，高份用高 dword。隐式 VCC（VOPC 目标、VOP2 进位或选择器）变成高份副本里指名 `vcc_hi` 的 VOP3 形式；DPP 和 SDWA 形式（以及 `v_div_fmas`）在各自的一串周围交换 VCC 的两个 dword。
- 64 位按位标量操作拆成 dword（SCC 在活跃处重建），好让 wave32 IR 把每个 dword 当作它就是的掩码；`*_saveexec_b64` / `*_wrexec_b64`、`s_bcnt1_i32_b64`、`s_ff1_i32_b64` 都在 dword 上展开。
- `s_cbranch_execz/execnz/vccz/vccnz` 同时测两个字（写成 `s_or_b32 exec_lo`，或在 SCC 活跃处写成两个分支）。
- 串之间在 SCC 空闲时把 EXEC 还原为 E.lo | E.hi，标量代码写过 E 之后再与它相与：语义上什么都不做（标量代码从不读 EXEC），但结构化过程于是把每个掩码看成由「在写它之处执行的那些 lane」持有（否则会出现「持有别处 lane 的 lane 掩码被当作数据读取」）。
- `v_readlane`/`v_writelane`（常量或计算出的 lane）、`v_readfirstlane`、`v_mbcnt_lo/hi` 按上表处理。未覆盖（程序留给其他形式）：`ds_permute`/`ds_bpermute`、`ds_append/consume`、GDS、把加载进 LDS 的缓冲、scratch、`v_movrel*`、调用与间接跳转。
- 线程 id：宿主分组是一维的，`ceil(线程数 / 64) * 32` 个线程；prologue 把两个半区的主机 id 算进 v0..v2 及其孪生体（都用 2 的幂）。最后一个不完整的主机 wave 通过比较扁平 id 得到 E。
- `s_getpc_b64` 的地址仍读主机代码（追加在重写后的程序之后）；不再可达的分支变成编译器的远跳转（`s_getpc`/`s_add`/`s_setpc`，解码器会跟进）。
- 逐 lane 条件大到无法结构化（"lane conditions too large"）的程序，其 EXEC 分支按 wave 级处理（`structure_wide`）——一个宿主 wave 对应一个主机 wave 时，这是精确的。
- 有 LDS 访问或分组屏障的程序，其所有基于 lane 掩码的分支都按 wave 级处理（`emit/mod.rs` 的 `wave_wide_branches`）。在主机上那些分支就是整 wave 的：全部 64 个 lane 在任何读取之前写入 LDS，整个分组都到达每个屏障。若按 lane 处理，NVIDIA 可能在不同时刻执行一个 wave 的分歧路径（它们之间交换的 LDS 会竞争），而逐 lane 区域里的屏障只保留自己的栅栏。没有这一条，开场过场的灯会变暗、场景部分缺失；只放宽屏障周围的分支不够。
- `VICTORY_WAVE_FOLDED_ONLY=<文本>,...`（调试）只折叠包含所列文本之一的容器（比如程序名 `CS_ShadowRender`）。

游戏内（开场过场，RTX 5070 Ti，Series S 档，2026-11-27）：角色身上楼梯状的阴影边缘消失了；采访场景里显卡的忙碌占比（两者都在 30 帧上限）折叠后 54.1 %、不折叠 54.9 %（每帧 18.0 对 18.3 ms）。

多宿主 wave 分组的线程 id（`VICTORY_THREAD_TICKET`，默认开；来自 VIctory-NVIDIA 854f57f）：NVIDIA 从 16 x 2 的瓦片填充二维分组，所以一个 wave 的第一个扁平 id 向下取整并不是它的基址；在这类分组里含主机 lane 的程序通过 LDS 计数器取自己的主机线程（`lower.rs` 的 `wave_base`）。

测试：`emit/folded_tests.rs`（EXEC 分支里的屏障、32 x 2 的 wave32 分组线程 id、ballot 与掩码算术、嵌套 `s_and_saveexec` 分支、lane 读写与计数、跨分组屏障的 LDS 交换、带分歧出口的循环、VOP2/VOP3/DPP 形式里的隐式 VCC、二维分组与不完整分组），在 RTX 5070 Ti 上运行，逐位对照主机语义。

调试：`VICTORY_WAVE_WHY=1` 打印 `WAVE64-FOLD` / `WAVE64-RETRY folded` 行；配 `VICTORY_FOLD_DUMP=<文件夹>` 会把折叠后的代码以文本写到那里。

## 胡子相关的修复（2026-11-28）

开着折叠时，船上那人的胡子和采访者的卷发会呈矩形块状，关掉折叠就完整。把 `CS_HairTileClassify`（`bfad8c6743ac5977`）排除在折叠之外（`VICTORY_WAVE_FOLDED_SKIP=CS_HairTileClassify`）后胡子就完整了：那个程序的折叠形式把头发瓦片分错了。两处缺陷，都是通用问题：

- **一份副本写了另一份副本要读的东西。** `v_cmp_eq_i32 s[0:1], s0, v0`（挑选 first lane）以及 SDWA 的 `v_cmp_ne_u32 s[0:1], v1, s0`：lane 0..31 的副本在 lane 32..63 的副本读取 s0 之前就写了它。现在这种孪生体自成一段、上份副本在前（`Twin::upper_first`）；若两份副本互相写对方要读的，则不折叠。
- **又回来的 lane。** 程序用 `v_cmpx` 和 `s_cbranch_execz` 把 lane 摘出去跳到末尾，然后再把整个 wave 打开（`s_or_saveexec_b64 s[0:1], -1`）做一次读 lane 0 的 wave 或（`v_readlane_b32 s4, v2, 0`）。按 lane 处理时，那个分支会结束它摘掉的宿主 lane；lane 0 什么都没算，或读到 0——对每个 lane 0 没有头发的瓦片都是如此。主机代码会把 EXEC 设为全部 lane（`widens_exec`）的折叠程序，其 EXEC 分支按 wave 级处理：精确，因为一个宿主 wave 就是一个主机 wave。游戏里有 91 个折叠程序属于这类。

测试：`a_compare_reading_the_sgpr_it_writes_reads_the_consoles_value`、`a_wave_or_after_lanes_left_takes_only_the_lanes_that_stayed`，以及 `the_hair_tile_classifier_ors_each_half_tile_and_picks_the_first_lane`（用程序自己的代码，把内存访问换成按线程位置生成的值，走翻译自身的折叠）。游戏内（HE2）：全部折叠后胡子完整，手臂上没有拖尾。统计：折叠程序 175 个（此前 173），翻译总数仍是 25,781。

---

**QQ 交流群：913918345**
