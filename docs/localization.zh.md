# 汉化说明：F1 设置菜单中文化

本分支是 [`trustno1-coder/Victory-NVIDIA`](https://github.com/trustno1-coder/Victory-NVIDIA) 的
汉化分支，只做一件事：把游戏里按 **F1** 弹出的设置菜单（含全部提示语）从英文改为中文。
渲染、模拟、帧生成、内存管理等逻辑一行未动。

- 基线提交：`e1f2eb6`（2026-11-29，"Update README.md"），即当前 `origin/main`；
  汉化最初基于 `63b902f`，之后依次 rebase 到 `9ce3cf9`、`9300875`、`e1f2eb6`，
  上游新增的**鼠标 / 键盘控制**与**键位设置页**一并汉化（键位设置在 `f678275` 里被挪进了设置项）
- 与 `origin/main` 的差异：只有下面 7 个文件，全部围绕菜单文字与字模（外加 README 的一句横幅）
- 编译状态：`cargo check --workspace --release` 通过；
  `cargo test -p victory-gpu host::menu` 8 passed / 0 failed

---

## 1. 为什么不能直接把字符串换成中文

菜单的文字不是字体渲染出来的，是 `crates/victory-gpu/src/host/font.rs` 里手写的
**5×7 点阵**：`glyph(u8)` 只覆盖 ASCII `0x20`–`0x5F` 加少量符号，每个字符 7 行、每行 5 位。
未知字符一律返回一个实心方框。

所以如果只改文案，屏幕上会全是方块。必须先有中文字模。

## 2. 改了什么

| 文件 | 变化 | 内容 |
| --- | --- | --- |
| `crates/victory-gpu/src/host/cjk_table.rs` | 新增 294 行（43 KB） | 286 个字符的 16×16 点阵，`cjk(c: char) -> Option<[u16; 16]>` |
| `crates/victory-gpu/src/host/font.rs` | +24 行 | `include!("cjk_table.rs")`；新增 `glyph16(c: char) -> [u16; 16]`：中文查表，其余把 5×7 放大 2 倍居中。原 `glyph(u8)` 保留（`shown_name` 还在用） |
| `crates/victory-gpu/src/host/menu.rs` | 网格 6×9 → 16×16、`COLUMNS` 60 → 30、`lit()` 按 `char` 取列、全部菜单项与提示语改中文、断言改中文口径；键位页的 21 个绑定名、`BINDS_*`、`ABOUT_BINDS` 一并汉化 |
| `tools/gen_cjk.ps1` | 新增 | 字模生成脚本，从 `menu.rs` 里提取非 ASCII 字符，用 SimHei 渲染成 16×16 点阵 |
| `docs/localization.zh.md` | 新增 | 本文件 |
| `README.md` | +14 行 | 顶部横幅：标注汉化分支、提示升级驱动 |

相对 `origin/main` 的总量（`63b902f..origin/main` 被吸收后）：

```
 crates/victory-gpu/src/host/font.rs |  24 ++++
 crates/victory-gpu/src/host/menu.rs | 约 420 行改动（含上游键位页）
 + crates/victory-gpu/src/host/cjk_table.rs (新增 290 行)
 + tools/gen_cjk.ps1, docs/localization.zh.md
```

## 3. 字模是怎么生成的

`tools/gen_cjk.ps1`（Windows，需要 SimHei 与 .NET `System.Drawing`）：

1. 从 `menu.rs` 用 `[^\x00-\x7F]` 取出所有非 ASCII 字符（当前 286 个），去重排序。
2. 每个字符用 SimHei 46 px、`TextRenderingHint.AntiAlias`、居中画到 64×64 位图上。
3. 取墨迹包围盒（暗阈值 `R < 140`）。
4. **固定比例缩放** `scale = 15/44`，缩到 15 格以内，再居中放到 16×16；只有比 15 格还宽的
   字符才退回 `15/max(w,h)` 自适应。
5. 输出 `'\u{XXXX}' => [0x...., … 16 个 u16]`。

第 4 步的"固定比例"是关键。第一版按每个字自己的 bbox 做归一化，结果逗号、冒号、
句号这种只有一个点的标点被放大成大黑块；改成固定比例后标点恢复正常。

重新生成（改了 `menu.rs` 的文案之后必须跑一次，字符集会变）：

```powershell
powershell -ExecutionPolicy Bypass -File tools\gen_cjk.ps1
```

脚本是幂等的：对同一份 `menu.rs` 重复运行，输出字节完全一致
（本仓库的 `cjk_table.rs` 就是脚本产物，43,147 字节）。

## 4. 菜单布局参数

| 参数 | 原来 | 现在 | 原因 |
| --- | --- | --- | --- |
| `GLYPH` | `(5, 7)` | `(16, 16)` | 中文点阵是 16×16 |
| `CELL` | `(6, 9)` | `(16, 16)` | 单元格跟着字模走 |
| `COLUMNS` | 60 | 30 | 30×16 = 480 px，`scale = height/540`，1080p 下正好 960 px 宽 |
| `IMPORT_NAME` | 56 | 30 | 同上 |
| 行格式 | `{:<27}` | `{:<10}` | 每行 10 个全角字符宽 |
| mark | `" LIVE"` / `" *LIVE"` | `" 即时"` / `" *即时"` | — |

`lit()` 里两处按字节取列改成按字符：`l.as_bytes().get(col)` → `l.chars().nth(col)`，
`glyph(...)` → `glyph16(...)`。

## 5. 覆盖范围

- 37 条设置项（`ITEMS`）：最上面是“什么限制帧率 F2”，下面依次是 DLSS（含超高性能）、
  帧生成（关 / 2X–6X 最多）、帧生成类型（自动 / DLSS / FSR3 老卡）、MFG 解锁 RTX20/30、
  帧率上限、顶部帧率、统计面板 F3、全屏无边框、鼠标捕获、鼠标与键盘、键位设置（回车打开）、
  英文键盘、主机型号（X / S 更快）、X 与 S 的画面尺寸（S 多 360P 最快）、DLSS 模型、
  光照估计、中性探针光、反射估计、雾上限、光追、水面光照、人脸重定位与热浪、早期深度、
  跳过大会拷、软视图防卡顿、贴图不等待、中继速度三角、缓冲步数、放置后常量、间接批处理、
  缓冲比对 KB、常量堆就地、薄列表、合并分块、异步提交免薄列
- 7 条动作（`ACTIONS`）：保存并重启、保存下次生效、预编译着色器重启、恢复默认设置、
  导出存档到 SAVES、导入存档从 SAVES、关闭（键位设置已上移成设置项，不再是动作）
- 6 组关于页（`ABOUT`）、5 条 `PICK_*`、2 条 `CONFIRM_*`、标题与帮助行
- **键位设置页**（鼠标与键盘下面一行，上游 `f4608f0` 新增、`f678275` 移位）：标题、帮助行、返回行、"请先打开鼠标与键盘并重启"、
  3 条说明，以及 21 个绑定行的显示名（前进 / 后退 / RT 射击油门 / LT 瞄准刹车 / 左摇杆按下 /
  鼠标灵敏度 …）全部中文。写进 `bindings.ini` 的键名（`MoveUp`、`RT`、`Sensitivity`）**保持英文**，
  否则文件读不回来
- 全部运行时提示（`self.note`）：保存结果、重启失败、预热完成但标记写不进、
  存档导出/导入的成功与失败原因等，共 18 条

为了避免超宽行，几条长提示做了压缩，例如
`即GAME_SCARLETT_MASTER.EXE所在目录，按回车`（33 字）→ `即游戏EXE目录，回车选择`。

## 6. 与官方库合并时注意

上游改动最常撞车的是这三个文件：`host/menu.rs`、`host/font.rs`、`host/descriptor.rs`。
`menu.rs` 的冲突几乎必然发生（每个新增设置项都会加一行 `Item`），处理方式：

1. 以上游版本为底，逐个把新增的 `Item { var, live, ... }` 加回去；
2. 把新增项的英文文案翻成中文，并保证同一行不超过 `COLUMNS`（30 个全角字符）；
3. 重跑 `tools/gen_cjk.ps1` 补字模（新增汉字会自动进表）；
4. 改 `menu.rs` 里按英文文案写的测试断言；
5. `cargo test --release --locked -p victory-gpu host::menu`。

`cjk_table.rs` 是生成物，冲突时直接丢弃自己的版本、重新生成即可。

## 7. 已知限制

- 16×16 在 1080p 下按 `scale=2` 画成 32 px，密笔字（置、薄、键）边缘会有轻微粘连。
  要更清楚只能把 `CELL` 提到 24×24 并把 `COLUMNS` 降到 20，画面会更挤，需要重新生成字模。
- 字模只覆盖 `menu.rs` 里出现过的 286 个字符。新增文案如果带了新汉字，不跑脚本就会显示成方框。
- 只汉化了 F1 菜单。游戏自身的界面、victory 的控制台输出（日志）仍是英文。

## 8. 帧数：先升级 NVIDIA 驱动

菜单只是外壳，帧数上限由这一支的渲染路径和显卡驱动共同决定。**升级到最新的 NVIDIA
驱动会获得更好的帧数体验**，原因是：

- Streamline / DLSS-G 的运行时在驱动侧有专门的呈现与调度路径，新驱动对
  `sl.dlss_g`、`sl.reflex` 的调用链有持续优化；旧驱动上帧生成可能整个不加载。
- 驱动的 shader 编译后端每版都在改，同一批 pipeline 在新驱动上编译更快、
  生成的机器码更好（预热耗时和运行帧数都会变）。
- 帧生成依赖硬件加速 GPU 调度（HAGS），新驱动对它的处理更稳，掉帧与卡顿更少。

代价是：**换驱动等于换 pipeline 指纹，之前的预热缓存不再被认**，要按新驱动重做一轮
`victory.exe preload`。这一步躲不掉，但做一次之后收益是持续的。

建议顺序：先把驱动升到最新 → 再做一轮预热 → 之后再比较帧数。反过来做，等于白预热。
