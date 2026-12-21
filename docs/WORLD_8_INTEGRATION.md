# 第八大关集成记录

更新：2026-12-21。**第八大关 8-1～8-4 主线、地下奖励支线、变大路线、水下子区域、错管/回环恢复路线及碧琪公主最终通关结局全部完成严格整关验收。** 正式清单更新为 **27/32**（`2-2..8-4`），仅余 `1-1..2-1` 五关待补齐严格整关证据。

## 严格整关验收汇总

共 9 条正常入口固定控制器路线、**28,701 帧**，文件完整性、逐像素零容差画面、状态、事件、有序 APU 写入与模型音频六项门禁全部通过（三条命、零死亡；8-1～8-3 终点包含下一关 40 帧真实操控移动尾，8-4 终点覆盖完整碧琪公主最终结局 `OperMode=2/task=4` 且 `WorldEndTimer=0` 尾段）：

| 关卡 | 必验路线 | 帧数 | 证据文件 |
|---|---|---:|---|
| 8-1 | `world-8-1-main-complete`、`world-8-1-branch-underground` | 3,191 + 3,592 = 6,783 | `tests/fixtures/world81_evidence.json` |
| 8-2 | `world-8-2-main-complete`、`world-8-2-branch-underground` | 2,288 + 2,647 = 4,935 | `tests/fixtures/world82_evidence.json` |
| 8-3 | `world-8-3-main-complete`、`world-8-3-powerup-complete` | 2,225 + 2,389 = 4,614 | `tests/fixtures/world83_evidence.json` |
| 8-4 | `world-8-4-main-complete`、`world-8-4-wrong-pipe-recover`、`world-8-4-loopback-recover` | 3,885 + 4,278 + 4,206 = 12,369 | `tests/fixtures/world84_evidence.json` |

- 统一 `main` 合并后交叉验证：全部 9 条 World 8 路线与旧关基线 `world-7-4-correct-clear`（2,288 帧）、`world-4-2-warp-8`（2,912 帧）、`world-7-1-main-complete`（2,450 帧）在统一运行时下零容差画面、状态、事件全部通过（12/12，`failed_frames=0`，`missing_frames=0`，`max_mismatched_pixels=0`，证据位于 `local-parity/world8-unified-check/summary.json`）。
- 连续游玩补充回归：`tools/parity/run_world8_campaign.py` 独立回放 `tests/parity/movies/world-8-campaign-gameplay.json`（11,458 帧，无死亡、三条命，正常入口 `8-1 -> 8-2 -> 8-3 -> 8-4 -> 0x02 水下房间 -> 最终库巴 -> 碧琪公主最终结局`，`OperMode=2/task=4` 且 `WorldEndTimer=0` 尾段 60 帧），证据记录于 `tests/fixtures/world8_campaign_gameplay_evidence.json`。
- 死亡复活与单元测试：`tools/regression/world8_lifecycle.nut`（四关起点、越过第 6 页与第 10 页共 12 组死亡复活，验证 World 8 原版无中途检查点规则 `[0, 0, 0, 0]`）与全量 151 项 Python 单元测试（2 项跳过）全部通过。
- 非抢占焦点测试运行器：`tools/parity/window_guard.py` 默认在 Windows 上防止 EVEngine 窗口抢占前台焦点（可通过 `SMB_ALLOW_WINDOW_FOCUS=1` 关闭）。

## 关卡拓扑与核心机制

- **8-1**（区域 `0x30` / `0xaa01`，时限 300，无中点页，1 条奖励支线）：376 列超长马拉松关卡（`scripts/core.nut` 升级 `TILE_STRIDE <- 416`），含钢盔龟（Buzzy Beetle）、板栗、绿龟、跳跃红/绿飞龟及第 104 列管道进入地下奖励房（`0x42` / `0xad7b` 第 2 页→主区第 7 页 `x=1848`），通关衔接 8-2 真实控制尾；同时正式退役 `isWarpDestinationEntry`（返回 `false`）并在 `scripts/level_data.nut` 将 8-1 升级为 `startWorld81(g)`，保持 `world-7-4-correct-clear` 与 `world-4-2-warp-8` 零回归。
- **8-2**（区域 `0x32` / `0xab07`，时限 400，无中点页，1 条奖励支线）：Lakitu 与刺猬、弹簧板大跳、`SecondaryHardMode=1` Bullet Bill 大炮阵列、钢盔龟、飞龟及第 156 列管道进入地下奖励房（`0x42` / `0xad7b` 第 8 页→主区第 10 页 `x=2616`），通关衔接 8-3 真实控制尾。
- **8-3**（区域 `0x21` / `0xa4d0`，时限 300，无中点页，无奖励支线）：四组 `SecondaryHardMode=1` Hammer Bros. 城堡前哨、Bullet Bill 大炮、大城堡（`castleColumn=221`）与 `(66,3)` 超级蘑菇变大并保留至 8-4 城堡控制尾；对齐 ROM `Misc_BoundingBox` 锤子碰撞、`MiscObjectsCore` 变大定格顺序、共享分数 OAM 槽与 8×8 道具/锤子 OAM 单元复用，并保持 `world-7-1-main-complete` 零回归。
- **8-4**（区域 `0x65` / `0xa3fc` + 水下子区 `0x02` / `0xaec2`，时限 400，无中点页，`endpoint_kind: "final-ending"`）：最终管道迷宫城堡，接入四条正确管道（`c81->p7`、隐藏金币砖 `c150` + 高管 `c152->p12`、`c228->0x02` 水下鱿鱼火棒区、水下侧管 `c68->p16`）、四条错管回第 1 页与三处 `$f0` 四页 `ExecGameLoopback` 回环门、飞鱼、锤子兄弟、岩浆泡泡、最终抛锤喷火库巴、斧头断桥、离线 Mesen 采集的 `assets/audio/victory.wav` 胜利音乐、五段碧琪公主通关台词（VRAM `[12, 15, 16, 17, 18]`）及 `WorldEndTimer==0` 后按 B 键解锁 `HardWorldFlag`/`PrimaryHardMode` 二周目困难模式；三条必验路线覆盖主线正确通关、错管回第 1 页恢复及双 `$f0` 回环恢复。

## Windows 交付包

- 打包目录：`dist/super-mario-world8-20261221-win64/SuperMario.exe`（包内 `config.nut` 默认 `startWorld = 8, startLevel = 1`，禁用 `hotReload` / `startupSelfTests`；仓库根目录 `config.nut` 保持不变）。
- 完整压缩包：`dist/super-mario-world8-20261221-win64.zip`（6,835 个文件，106,665,486 字节，SHA-256 `b42862d10f7c2d3b6eee42aafaa4977063f388fe46d322aee54faabc6870d80b`，ZIP 完整性通过且不含 ROM/模拟器）。
- 原生音频混音 CTest（`audio_mixer`）通过，`tools/check_windows_startup.py`（通过 `WindowFocusGuard` 非抢占焦点包装）启动检查通过，交付证据记录于 `tests/fixtures/world8_delivery_evidence.json`。
- 版本保持 0.0.7。
