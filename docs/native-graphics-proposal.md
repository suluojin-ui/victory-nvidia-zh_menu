# 原生图形选项设计提案

VIctory-NVIDIA 的 F1 菜单已经给了玩家在游戏运行时改画面和诊断选项的入口。如果再做一个原生 Graphics 行，玩家就能用游戏自带的键盘与手柄导航，从第二条路走到常用设置。

| | F1 设置 | 原生 Graphics 原型 |
|---|---|---|
| 打开位置 | VIctory 叠在游戏上的浮层 | 游戏自己的 设置 → 图形 页 |
| 控制内容 | DLSS、帧生成、输出尺寸、帧率上限、光照与诊断 | 两行 VIctory 自有选项（超分、帧生成），放在恢复出来的原版图形行旁边 |
| 生效方式 | 部分选项立即生效，其他保存后重启生效 | 超分选项保存后下次启动生效。帧生成目前只保存选择 |

该原型的原生导航、自定义选项名和持久化已在上游测试构建中实机验证。选项查找的清理正在本地测试。NVIDIA 分支有自己的设置和渲染器，所以它的原生控件仍需接入并实机跑一次。

## 第一步接入

1. 在原生 Graphics 页加一行可选的 Frame Generation。
2. 两个控件都复用 F1 菜单已有的设置与生效路径：Streamline 就绪时立即生效，否则保持相同的重启行为。
3. 验证改其中任一控件时另一个同步更新、选择能跨重启保留、两种输入方式都可用。

第一步接入只涉及一个 VIctory 自有设置。恢复出来的原版行不在这项测试范围内。

## Rust 示例

原生设置模块对每一行使用一个无字段枚举和一份 `Choice` 实现。该行的标签、选项顺序、默认值和配置值都来自这个类型。下面这个例子给 `Config` 加上提案中的 `dlss_frame_generation` 字段，沿用现有 `GraphicsUpscaler` 与 `FrameGeneration` 枚举的同一套写法。

```rust
use crate::settings::{Choice, ConfigKey, Opt, Text};

#[derive(Debug, Default, Clone, Copy, PartialEq, Eq, serde::Deserialize)]
#[serde(rename_all = "snake_case")]
#[repr(u32)]
pub enum DlssFrameGeneration {
    #[default]
    Off = 0,
    X2 = 2,
    X3 = 3,
    X4 = 4,
    X5 = 5,
    X6 = 6,
}

impl Choice for DlssFrameGeneration {
    const CONFIG: ConfigKey = ConfigKey {
        section: "graphics",
        key: "dlss_frame_generation",
    };
    const NAME: Text = Text::own("victory_dlss_fg", "DLSS Frame Generation");
    const HELP: Text = Text::own("victory_dlss_fg_help", "Choose a frame multiplier.");
    const OPTIONS: &'static [Opt<Self>] = &[
        Opt { value: Self::Off, label: Text::own("victory_dlss_fg_off", "Off"), toml: "off" },
        Opt { value: Self::X2, label: Text::own("victory_dlss_fg_x2", "2×"), toml: "x2" },
        Opt { value: Self::X3, label: Text::own("victory_dlss_fg_x3", "3×"), toml: "x3" },
        Opt { value: Self::X4, label: Text::own("victory_dlss_fg_x4", "4×"), toml: "x4" },
        Opt { value: Self::X5, label: Text::own("victory_dlss_fg_x5", "5×"), toml: "x5" },
        Opt { value: Self::X6, label: Text::own("victory_dlss_fg_x6", "6×"), toml: "x6" },
    ];

    fn from_config(config: &crate::Config) -> Self {
        config.dlss_frame_generation
    }
}
```

在原生 Graphics 区块里注册 `ListSetting::of::<DlssFrameGeneration>()`。对本分支来说，从 F1 保存的值载入这个强类型字段，并把该行的提交接到 `victory-gpu` 里一个共用的 F1 setter 上。这个 setter 需要把数值写进 `victory-settings.txt`，同时更新 F1 显示的值。这样两个菜单读到的就是同一个选择。

```rust
use std::io;
use victory_core::{config::DlssFrameGeneration, settings::Choice};

fn commit_dlss_frame_generation(
    row_index: usize,
    save_f1_choice: impl FnOnce(&str, u32) -> io::Result<()>,
) -> io::Result<()> {
    let choice = DlssFrameGeneration::from_index(row_index)
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "invalid multiplier"))?;
    let multiplier = choice as u32;
    save_f1_choice("VICTORY_MENU_FRAMEGEN", multiplier)?;

    if crate::streamline::framegen_live() {
        crate::streamline::set_framegen(multiplier);
    }
    Ok(())
}
```

启动器已经在用 `VICTORY_STREAMLINE_DIR` 定位 NVIDIA SDK 的 DLL，包括 `sl.interposer.dll`、`sl.dlss_g.dll` 和 `nvngx_dlssg.dll`。本提案沿用这套配置和现有的 Streamline 倍率上限。有实时代理时，选择在下一次 present 时生效；否则启动器下次启动时读取它。[NVIDIA 分支的 DLL 配置](https://github.com/trustno1-coder/VIctory-NVIDIA/blob/main/docs/dlss.md#setup)

[F1 菜单实现](../crates/victory-gpu/src/host/menu.rs) ·
[上游原型](https://github.com/Marvisak/VIctory/pull/2863) ·
[原生 Graphics 设计讨论](https://github.com/Marvisak/VIctory/issues/2862)

---

**QQ 交流群：913918345**
