# 第六大关集成记录

更新：2026-12-21。**第六大关 6-1～6-4 主线、全部奖励支线与变大路线全部完成严格整关验收。** 正式清单更新为 **19/32**（`2-2..6-4`）。

## 严格整关验收汇总

共 11 条正常入口固定控制器路线、**26,526 帧**，文件完整性、逐像素零容差画面、状态、事件、有序 APU 写入与模型音频六项门禁全部通过（三条命、零死亡、终点包含下一关 40 帧真实操控移动尾）：

| 关卡 | 必验路线 | 帧数 | 证据文件 |
|---|---|---:|---|
| 6-1 | `world-6-1-main-complete`、`world-6-1-powerup-complete` | 2,078 + 2,242 = 4,320 | `tests/fixtures/world61_evidence.json` |
| 6-2 | `world-6-2-main-complete`、`world-6-2-branch-ug1`、`world-6-2-branch-water`、`world-6-2-branch-sky`、`world-6-2-branch-ug2` | 2,562 + 2,672 + 3,068 + 3,278 + 2,804 = 14,384 | `tests/fixtures/world62_evidence.json` |
| 6-3 | `world-6-3-main-complete`、`world-6-3-powerup-complete` | 1,869 + 2,138 = 4,007 | `tests/fixtures/world63_evidence.json` |
| 6-4 | `world-6-4-main-complete`、`world-6-4-powerup-complete` | 1,847 + 1,968 = 3,815 | `tests/fixtures/world64_evidence.json` |

- 统一 `main` 合并后交叉验证：全部 11 条 World 6 路线与旧关基线 `world-5-4-main-lower`（1,827 帧）、`world-4-2-warp-6`（2,833 帧）在统一运行时下零容差画面、状态、事件全部通过（13/13，`failed_frames=0`，`max_mismatched_pixels=0`）。
- 连续游玩补充回归：`tools/parity/run_world6_campaign.py` 独立回放 `tests/parity/movies/world-6-campaign-gameplay.json`（8,210 帧，无死亡、三条命，正常入口 `6-1 -> 6-2 -> 6-3 -> 6-4 -> 7-1` 恢复操作并向右移动 `X: 40 -> 85`），证据记录于 `tests/fixtures/world6_campaign_gameplay_evidence.json`。
- 死亡复活与单元测试：`tools/regression/world6_lifecycle.nut`（四关起点/中点共 8 组死亡复活，原版中点页 `[6, 6, 6, 0]`）与全量 147 项 Python 单元测试（2 项跳过）全部通过。
- 非抢占焦点测试运行器：`tools/parity/window_guard.py` 默认在 Windows 上防止 EVEngine 窗口抢占前台焦点（可通过 `SMB_ALLOW_WINDOW_FOCUS=1` 关闭）。

## 关卡拓扑与核心机制

- **6-1**（区域 `0x2e` / `0xa95d`，中点页 6，无奖励支线）：接入完整 Lakitu/Spiny、`SecondaryHardMode=1`、`(36,3)` 超级蘑菇变大并保留至 6-2 过渡；同时将 `isWarpDestinationEntry` 收窄至 `world>=7 && world<=8` 并通过 `world-5-4-main-lower`（1,827 帧）与 `world-4-2-warp-6`（2,833 帧）向后兼容验证。
- **6-2**（区域 `0x23` / `0xa58c`，中点页 6，4 条奖励支线）：完整覆盖并经 Mesen RAM 核验全部 4 条物理可达奖励区链接——地下 1（`0xc2`/`0xad7b` p8→p2）、水下（`0x00`/`0xae08` p0→p7）、天空藤蔓（`0xb4`/`0xabd9` p0→p10）与地下 2（`0x42`/`0xad7b` p6→p11），全部返回主区并顺利通关进入 6-3。
- **6-3**（区域 `0x2d` / `0xa8f8`，中点页 6，无奖励支线）：单色调树顶空中关卡，接入 `SecondaryHardMode` 32px 窄平台、红弹簧 `$32`、Bullet Bill 狂潮、`(55,1)` 超级蘑菇变大并保留至 6-4。
- **6-4**（区域 `0x60` / `0xa1b1`，中点页 0，无迷宫循环/奖励支线）：城堡关卡，`SecondaryHardMode=1`，火棒/Podoboo、抛锤库巴、斧头断桥、侍从救援、`(30,4)` 超级蘑菇变大并保留至 7-1 入口控制尾。

## Windows 交付包

- 打包目录：`dist/super-mario-world6-20261221-win64/SuperMario.exe`（包内 `config.nut` 默认 `startWorld = 6, startLevel = 1`，禁用 `hotReload` / `startupSelfTests`；仓库根目录 `config.nut` 保持不变）。
- 完整压缩包：`dist/super-mario-world6-20261221-win64.zip`（5,710 个文件，103,338,432 字节，SHA-256 `cc5546b15d9323cf86e48f6d162ed6599876fece5fb7e23de8ddb1a19685dd85`，ZIP 完整性通过）。
- 原生音频混音 CTest（`audio_mixer`）通过，`tools/check_windows_startup.py`（通过 `WindowFocusGuard` 非抢占焦点包装）启动检查通过，交付证据记录于 `tests/fixtures/world6_delivery_evidence.json`。
- 7-1 仅验证 6-4 出口入口/操控衔接，不计作 7-1 整关验收。版本保持 0.0.7。
