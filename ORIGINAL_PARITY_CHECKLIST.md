# FC《超级马里奥兄弟》原版对照清单（32/32 全关 + 二周目 + 双人 + 手柄显示 + 实时 2A03 APU）

更新日期：2026-12-24

状态说明：

- `ROM 已核对`：位置、类型、速度表或数值来自本地 ROM/SMBDIS，而非手工猜测。
- `6/6 零容差已验收`：在固定输入整关回放上通过文件完整性、逐像素零容差画面、状态、事件、有序 APU 写入、音频六项门禁。
- `行为已实现`：完整玩法链路可运行，并有自动化回归覆盖。
- `近似 / 未实现边界`：明确区分当前复刻与真实 NES 硬件/完整功能集的剩余边界。

## 一、全 32 关（1-1～8-4）一周目整关验收

- **6/6 零容差已验收（32/32）**：World 1～8 全部 32 个关卡（`1-1` 至 `8-4`）均已通过 `python tools/parity/level_acceptance.py --fail-on-pending` 正式整关验收（**32 complete, 0 pending, 32 total**），详见 [`docs/FULL_32_ACCEPTANCE.md`](docs/FULL_32_ACCEPTANCE.md) 与 [`docs/LEVEL_ACCEPTANCE.md`](docs/LEVEL_ACCEPTANCE.md)。
- **ROM 已核对 — 场景与分支**：完整覆盖地上、地下、水下（`2-2`/`7-2`/`8-4`）、树冠/蘑菇/天平桥（`1-3`/`3-3`/`4-3`/`5-3`/`6-3`/`7-3`）、夜间/雪地、城堡及迷宫回环（`4-4`/`7-4`/`8-4`）、地下金币房、藤蔓/云端天空奖励区、双跳关区（`1-2 -> 2/3/4`、`4-2 -> 5/6/7/8`）及 `8-4` 碧琪公主最终结局。
- **ROM 已核对 — 玩家、方块与道具**：NTSC `60.0988Hz` 固定帧步进，原版整数走/跑/滑步/跳跃/游泳速度表；小/大/火力马里奥碰撞盒、碎砖、顶块翻敌、问号块/隐藏 1UP/多金币砖/星星砖/藤蔓砖、火球（同屏两发及 6 帧爆炸）、中途检查点（含 World 8 原版无中途点规则）、旗杆五档计分、时间换分与 1/3/6 尾数烟花。
- **ROM 已核对 — 敌人与机关全集**：栗宝宝、绿/红乌龟及龟壳复活/连杀（第 11 级 1UP）、食人花、红/绿飞龟、灰/红游泳与飞鱼、鱿鱼、防火钢盔龟（Buzzy Beetle）、拉基图与刺猬、炮台与炮弹比尔、铁锤兄弟、熔岩火球（Podoboo）、长短旋转火棒、升降/水平/天平/掉落平台、弹簧以及喷火/投锤库巴（`6-4`～`8-4`）。
- **行为已实现 — 连续通关回放**：涵盖经典跳关路线（`1-1 -> 1-2 -> 4-1 -> 4-2 -> 8-1 -> 8-2 -> 8-3 -> 8-4 -> 碧琪公主`，22,862 帧 0 死亡）以及 World 1～8 逐大关连续游玩回放（作为端到端补充证据，不替代逐关 6/6 严格门禁）。

## 二、卡带主循环（Cartridge Loop）、原版二周目、双人与输入显示

- **行为已实现 — 启动标题与待机演示**：交互模式默认进入原版标题画面（`1 PLAYER GAME` / `2 PLAYER GAME`、`TOP` 最高分）；空闲等待后自动播放 World 1-1 待机演示（Attract Demo），按 `Enter` 或手柄 `Start` 立即开始游戏。
- **行为已实现 — 暂停（`Enter` / 手柄 `Start`）**：游玩中按 `Enter` 或手柄 `Start` 冻结模拟与计时器、暂停背景音乐并触发原版 `$00FA` 实时 2A03 APU 四音节 Square 2 暂停提示音（离线 WAV 模式下自动回退至 `assets/audio/pause.wav`），再次按下恢复。
- **行为已实现 — `A + Start` 续关**：Game Over 返回标题画面后，按住跳跃键（`Z`/`Space`/手柄 `A`）并按 `Enter`/手柄 `Start` 可从到达大关的第 1 小关（`X-1`）重新以 3 条命续关。
- **ROM 已核对 — `2 PLAYER GAME` 双人（Mario & Luigi）轮流模式**：标题画面按 `Tab` / `Right Shift` / 手柄 `Back`（Select）切换 `1P`/`2P` 光标（`assets/title/overlay-base.png` + `cursor.png`，1P `overlay.png` 逐字节不变）；采用 ROM PRG `$85dc` Luigi 调色板（`0x30/0x27/0x19`）与 528 张 8×8 OAM 单元复用原版管后/城堡后遮挡，PRG `$87ed` `LUIGI` HUD 与续命过渡页、8 座城堡 `"THANK YOU LUIGI!"` 文本；维护 Mario/Luigi 独立进度、中途检查点、生命、分数、金币与二周目状态，覆盖全 32 关全部运行时（地上/地下/水下/树冠/桥梁/城堡）的死亡切换与单人/双人 Game Over 流程（`tools/regression/two_player.nut` + `tests/parity/test_two_player.py`）。
- **行为已实现 — 双后端游戏手柄与像素完美整数倍率/无边框全屏**：支持动态 XInput（0..3）与惰性 SDL `Pad` 双后端输入（含 2P 双手柄自动路由与单柄/键盘回退）；支持 `F6`～`F9` / `Alt+1..4` 切换 `1×`～`4×` 整数倍率窗口及 `F11` / `Alt+Enter` 无边框全屏与纯黑黑边；所有窗口操作无抢焦点，`parityIsEnabled()` 时强制锁定 `3×` 与 `(0, 0)` 偏移（CTest `audio_mixer` + `tools/regression/gamepad_display.nut` + `tests/parity/test_gamepad_display.py`）。
- **ROM 已核对 — 二周目（`PrimaryHardMode = 1`）**：通关 `8-4` 救出碧琪公主后解锁 `HardWorldFlag`（标题按 B 键选关 `1`～`8`）与原版二周目规则（全 32 关严格由 `isPrimaryHardMode(g)` 隔离，一周目恒为 `false`）：
  1. 栗宝宝（单个与编队）替换为防火钢盔龟（Buzzy Beetle），可在地上/地下/树冠等全部关卡安全加载渲染并免疫火球；
  2. 地面敌人行走速度提升至原版 1.5 倍（`12/16` px/frame），水下/空中敌人（鱿鱼、飞鱼、游鱼、刺猬）启用困难模式速度与刷怪上限；
  3. 移动平台/升降梯（`1-2`/`1-3`/`3-3`/`4-2`/`4-3`/`5-2` 水下等）在碰撞宽度与渲染宽度上同步缩窄为 32 像素；
  4. `SecondaryHardMode`（`$06cc`）在 World 1～5 提前开启（激活 `1-3` 炮弹比尔狂潮、`1-4`～`4-4` 额外城堡火棒/熔岩火球及 `4-1`/`5-1`/`5-2` 困难模式拉基图/炮台/铁锤兄弟）。
  - 自动化回归：`tools/regression/second_quest.nut` + `tests/parity/test_second_quest.py` 遍历全部 32 关验证零报错。

## 三、图像、声音与检测边界

- **6/6 零容差已验收 — 画面与 OAM**：全部 32 关固定输入回放均以零像素容差通过；支持原生 8×8 OAM 精灵单元、调色板轮换及关键扫描线遮挡。
- **逐帧已核对 — 检测侧 APU / PCM**：检测模型按帧追踪 `$4000-$4017` APU 写入流；在参考 CPU 周期日程载体下，7 条默认套件录像的全部 4,260 帧寄存器写入与采样级 PCM 严格一致。
- **行为已实现 — 实时 C++ 2A03 APU 四声道合成器与硬件声道抢占（默认 `audioBackend = "apu"`）**：独立原生插件 `native/bin/mario_audio.dll` 实时驱动 Square 1 / Square 2 / Triangle / Noise 四声道 2A03 合成器，完整复现原版 2A03 非线性 DAC 混音曲线、`$4011` DMC 电平压缩、`$00FA` 四步暂停提示音及 Square 1 / Square 2 / Noise 硬件声道抢占；数据源自 1,773 字节紧凑数值表头文件 `native/audio/SmbAudioTables.h`（零 ROM 打包，溯源见 `assets/audio/apu-tables-manifest.json`）；交互中按 `F10` 可实时切换 `apu <-> wav`，`tools/check_apu_audio.py --all` 验证 `synth=apu-2a03`、`underruns=0`、`clipped_samples=0`，`tools/check_native_audio.py` 继续验证离线 WAV 回退 `sample_exact=true`。

## 四、诚实的剩余边界（非目标）

当前版本是“原版数据驱动的独立玩法复刻”，不是 NES 模拟器（ROM、6502/PPU 模拟器内核与模拟器存档均不进入运行程序或发布包）。全部 `1.0.0` 规划功能（含实时 2A03 APU 硬件音频合成与声道抢占）均已完成；以下硬件底层边界明确列为非目标：

1. **CPU 周期级硬件时序（非目标）**：不以嵌入 6502/PPU 周期模拟为目标；未对任意探索路径模拟硬件级属性表延迟或所有扫描线 8 精灵硬件闪烁边界。
