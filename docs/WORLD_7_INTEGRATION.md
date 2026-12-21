# 第七大关集成记录

更新：2026-12-21。**第七大关 7-1～7-4 主线、奖励支线、变大路线与双迷宫回环恢复路线全部完成严格整关验收。** 正式清单更新为 **23/32**（`2-2..7-4`）。

## 严格整关验收汇总

共 9 条正常入口固定控制器路线、**24,469 帧**，文件完整性、逐像素零容差画面、状态、事件、有序 APU 写入与模型音频六项门禁全部通过（三条命、零死亡、终点包含下一关 40 帧真实操控移动尾）：

| 关卡 | 必验路线 | 帧数 | 证据文件 |
|---|---|---:|---|
| 7-1 | `world-7-1-main-complete`、`world-7-1-branch-underground` | 2,450 + 2,914 = 5,364 | `tests/fixtures/world71_evidence.json` |
| 7-2 | `world-7-2-main-complete` | 3,594 | `tests/fixtures/world72_evidence.json` |
| 7-3 | `world-7-3-main-complete`、`world-7-3-powerup-complete` | 2,184 + 2,516 = 4,700 | `tests/fixtures/world73_evidence.json` |
| 7-4 | `world-7-4-correct-clear`、`world-7-4-maze1-recover`、`world-7-4-maze2-recover`、`world-7-4-repeated-loops-recover` | 2,288 + 2,708 + 2,708 + 3,107 = 10,811 | `tests/fixtures/world74_evidence.json` |

- 统一 `main` 合并后交叉验证：全部 9 条 World 7 路线与旧关基线 `world-6-4-main-complete`（1,847 帧）、`world-4-2-warp-7`（2,879 帧）、`world-2-2-strict-clear`（3,800 帧）、`world-2-3-strict-clear`（2,132 帧）在统一运行时下零容差画面、状态、事件全部通过（13/13，`failed_frames=0`，`missing_frames=0`，`max_mismatched_pixels=0`，证据位于 `local-parity/world7-unified-check/summary.json`）。
- 连续游玩补充回归：`tools/parity/run_world7_campaign.py` 独立回放 `tests/parity/movies/world-7-campaign-gameplay.json`（9,995 帧，无死亡、三条命，正常入口 `7-1 -> 7-2 -> 7-3 -> 7-4 -> 8-1` 恢复操作并向右移动 `X: 40 -> 85`），证据记录于 `tests/fixtures/world7_campaign_gameplay_evidence.json`。
- 死亡复活与单元测试：`tools/regression/world7_lifecycle.nut`（四关起点/中点共 8 组死亡复活，原版中点页 `[6, 5, 7, 0]`）与全量 149 项 Python 单元测试（2 项跳过）全部通过。
- 非抢占焦点测试运行器：`tools/parity/window_guard.py` 默认在 Windows 上防止 EVEngine 窗口抢占前台焦点（可通过 `SMB_ALLOW_WINDOW_FOCUS=1` 关闭）。

## 关卡拓扑与核心机制

- **7-1**（区域 `0x33` / `0xab80`，中点页 6，1 条奖励支线）：接入 `SecondaryHardMode=1` Bullet Bill 大炮、Hammer Bros. 与第 93 列管道进入地下奖励房（`0xad7b` 第 0 页→主区第 7 页 `x=1848`），通关衔接 7-2 管道开场与水下真实控制尾；同时将 `isWarpDestinationEntry` 收窄至仅 `8-1`（`g.world==8 && g.level==1 && !isWorld42(g)`），并通过 `world-6-4-main-complete`（1,847 帧）与 `world-4-2-warp-7`（2,879 帧）向后兼容验证。
- **7-2**（入口 `0x29` / `0xa834` → 水下 `0x01` / `0xae47` → 出口 `0x25` / `0xa690`，中点页 5，无可选奖励支线）：共享水下拓扑与 `SecondaryHardMode=1` 鱿鱼/红鱼群参数，顺利出水触旗衔接 7-3 控制尾，并保持 `world-2-2-strict-clear`（3,800 帧）零回归。
- **7-3**（区域 `0x27` / `0xa74a`，中点页 7，无奖励支线）：桥梁飞鱼关卡，`SecondaryHardMode=1` 飞鱼/绿红乌龟与 `(102,3)` 超级蘑菇变大并保留至 7-4 城堡控制尾，同时保持 `world-2-3-strict-clear`（2,132 帧）零回归。
- **7-4**（区域 `0x64` / `0xa371` CastleArea5，中点页 0，无奖励支线）：三步双迷宫城堡（Maze 1 下→中→上、Maze 2 上→中→上），接入原版 `MultiLoopPassCntr`/`MultiLoopCorrectCntr` 回环重置、下落平台 `0x29`、Podoboo `0x0c`、火棒 `0x1b`、环境火焰 `0x15`、World 7 抛锤库巴、斧头断桥、侍从救援与 8-1 入口控制尾；四条路线覆盖正确通关、Maze 1 回环恢复、Maze 2 回环恢复及连续双回环重置恢复。

## Windows 交付包

- 打包目录：`dist/super-mario-world7-20261221-win64/SuperMario.exe`（包内 `config.nut` 默认 `startWorld = 7, startLevel = 1`，禁用 `hotReload` / `startupSelfTests`；仓库根目录 `config.nut` 保持不变）。
- 完整压缩包：`dist/super-mario-world7-20261221-win64.zip`（6,162 个文件，103,537,009 字节，SHA-256 `515c3cfb90f3989925f8a9d9420056b55c397d3ee139320b0aab1fa55567c358`，ZIP 完整性通过且不含 ROM/模拟器）。
- 原生音频混音 CTest（`audio_mixer`）通过，`tools/check_windows_startup.py`（通过 `WindowFocusGuard` 非抢占焦点包装）启动检查通过，交付证据记录于 `tests/fixtures/world7_delivery_evidence.json`。
- 8-1 仅验证 7-4 出口入口/操控衔接，不计作 8-1 整关验收。版本保持 0.0.7。
