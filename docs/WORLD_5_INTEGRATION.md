# 第五大关集成记录

更新：2026-12-21。**第五大关 5-1～5-4 主线、奖励支线、变大路线与城堡上下层路线全部完成严格整关验收。** 正式清单更新为 **15/32**（`2-2..5-4`）。

## 严格整关验收汇总

共 9 条正常入口固定控制器路线、**19,332 帧**，文件完整性、逐像素零容差画面、状态、事件、有序 APU 写入与模型音频六项门禁全部通过（三条命、零死亡、终点包含下一关 40 帧真实操控移动尾）：

| 关卡 | 必验路线 | 帧数 | 证据文件 |
|---|---|---:|---|
| 5-1 | `world-5-1-main-complete`、`world-5-1-branch-underground` | 2,247 + 1,485 = 3,732 | `tests/fixtures/world51_evidence.json` |
| 5-2 | `world-5-2-main-complete`、`world-5-2-branch-water`、`world-5-2-branch-sky` | 2,162 + 2,983 + 3,214 = 8,359 | `tests/fixtures/world52_evidence.json` |
| 5-3 | `world-5-3-main-complete`、`world-5-3-powerup-complete` | 1,744 + 1,843 = 3,587 | `tests/fixtures/world53_evidence.json` |
| 5-4 | `world-5-4-main-lower`、`world-5-4-main-upper` | 1,827 + 1,827 = 3,654 | `tests/fixtures/world54_evidence.json` |

- 统一 `main` 合并后交叉验证：全部 9 条 World 5 路线与旧关基线 `world-4-1-main-complete` 在统一运行时下零容差画面、状态、事件全部通过。
- 连续游玩补充回归：`tools/parity/run_world5_campaign.py` 独立回放 `tests/parity/movies/world-5-campaign-gameplay.json`（7,895 帧，无死亡、三条命，正常入口 `5-1 -> 5-2 -> 5-3 -> 5-4 -> 6-1` 恢复操作并向右移动），证据记录于 `tests/fixtures/world5_campaign_gameplay_evidence.json`。
- 死亡复活与组件回归：`tools/regression/world5_lifecycle.nut`（四关起点/中点共 8 组死亡复活）与 `tools/parity/world52_components.nut` 均通过。
- 非抢占焦点测试运行器：`tools/parity/window_guard.py` 默认在 Windows 上通过隐藏桌面（`CreateDesktopW`）及 `WindowFocusGuard`（`SW_SHOWNOACTIVATE` + `WS_EX_NOACTIVATE` + `HWND_BOTTOM`，不最小化窗口）防止 EVEngine 窗口在音画测试与启动检查期间抢占前台焦点（可通过 `SMB_ALLOW_WINDOW_FOCUS=1` 关闭）。

## Windows 交付包

- 打包目录：`dist/super-mario-world5-20261221-win64/SuperMario.exe`（包内 `config.nut` 默认 `startWorld = 5, startLevel = 1`，禁用 `hotReload` / `startupSelfTests`；仓库根目录 `config.nut` 保持不变）。
- 完整压缩包：`dist/super-mario-world5-20261221-win64.zip`（5,313 个文件，103,157,903 字节，ZIP 完整性通过）。
- 原生音频混音 CTest（`audio_mixer`）通过，`tools/check_windows_startup.py`（通过 `WindowFocusGuard` 非抢占焦点包装）启动检查通过，交付证据记录于 `tests/fixtures/world5_delivery_evidence.json`。
- 6-1 仅验证 5-4 出口入口/操控衔接，不计作 6-1 整关验收。版本保持 0.0.7。

## 5-1 地形、分支与历史问题记录

原版主区域0x2a、对象流0xa83b、敌人流0x9f7c。地形采齐214列，旗杆第199列、城堡第203列；中点页6。唯一奖励链接为敌人流偏移26、第158列选择地下0x42入口页8，实际下管位于第156列第7行；地下回链选择主区0x2a第10页。地下入口窗口16列已采齐。采集证据在local-parity/world51-map-20261215及world51-branches-map-20261215，地图采集使用离线悬空角色，仅用于解析地形。

5-1原先只有48列入口实现，现已接完整地图、旗杆/城堡和地下往返。正在验证普通敌人、跳龟、入管/返回、复活、跨关及全部严格门禁。

## 后续完成条件

逐关六门验收、全部分支拓扑审计、共享代码旧关回归、第五大关连续游玩、死亡复活和跨关残留检查。全部通过后更新正式清单，提交推送main，打包默认5-1的新版exe及完整ZIP；本次没有版本升级或新release请求。

## 集成与问题定位

5-2、5-3、5-4基础运行时与入口已合入开发中的main，未推送或宣布验收。tools/regression/world5_lifecycle.nut验证四关起点/中点共8种死亡复活场景：小马里奥、生命扣除、音乐恢复、分数金币保留及原版中点页均通过；只是组件回归。

5-1主线第一候选在项目通关、原版370帧死亡。完整RAM定位为食人花碰撞，双方植物位置一致，但原版使用背景吸附前的玩家碰撞框；项目使用管顶吸附后的坐标而漏判。修复后双方均370帧死亡，原失败候选不作为验收证据，重新搜索安全路线。炮台子系统由额外gpt-6-astra代理并行开发，不将该次死亡误记为炮弹问题。
