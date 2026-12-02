# World 3 集成记录

更新：2026-12-03。开发进行中，第三大关尚未通过严格整关验收。

## 分工

主分支负责 3-1、共用运行时、跨关和集成。gpt-6-astra 子代理在独立 worktree 开发 3-2、3-3、3-4，另一个子代理实现锤子兄弟。所有图形采集通过同一个 GPU 锁串行执行。

## 已验证的基础

- 3-1 的地下奖励房间和云端地图来自同一已校验 ROM 的解析器采集；地下入口页为 4，回主图页为 4，云端回主图页为 10。
- 共用地面对象通过 `usesGroundObjectRuntime` 能力和 `groundObjectState` 状态访问器复用；关卡身份、地图、检查点与奖励入口保留在各关描述中。
- 3-1 三种能力的地下进入、金币只领取一次、侧管出口、返回页与地形/能力保留测试通过；云端自动入口释放控制和回主图测试通过。这些是定点回归，不代替整关路线。
- 新世界重开、检查点重生、下一关时间及进度保留回归通过。原有 10 组模拟回归、71 项 Python 测试通过。
- 3-1 正常入口静止 120 帧：画面逐像素零差异、选定状态通过。证据 `local-parity/world3-development-20261203/idle-{reference,actual-retry,reports}`。首次 actual 启动遇到 Vulkan VK_INCOMPLETE，失败目录保留，重试成功。

## 剩余工作

1. 3-1 新2193帧主线在原版和宿主均已成功；继续修旗杆结束、道具字段和投锤/OAM差异，并完成地下房与云区分支六门。此前1198帧碰撞差异已修复，失败路线保留。
2. 3-2 全2218帧六门禁已通过，后续保留此回归基线。
3. 3-3 全1973帧状态与画面已零差异；正在标准流水线复采参考并验证剩余四门。
4. 3-4 全1821帧六门禁已全部通过；后续共享代码修改须保留此基线。
5. 复验 World 2 严格基线与跨世界入口；仅在全部证据通过后更新正式验收清单、打包新版并提供路径。目前未发布 World 3 新版 exe。

## 复验

```powershell
.tools/evengine/eve-sdk/win32/bin/eve.exe run --no-window -r tools/regression/world1.nut
.tools/evengine/eve-sdk/win32/bin/eve.exe run --no-window -r tools/regression/world3_flow.nut
.tools/evengine/eve-sdk/win32/bin/eve.exe run --no-window -r tools/regression/world31_branches.nut
python -m unittest discover -s tests/parity -p 'test_*.py'
```

正式完成数更新为 5/32（新增 3-2、3-4）；本记录不降低零容差或整关证据要求。

## 集成游玩验证（2026-12-03）

3-2、3-3、3-4 已接统一注册、模拟、绘制、重生与跨关调度。锤子兄弟已接原始流顺序的五槽调度、共用 RNG、锤子/金币杂项槽位、碰撞和 OAM。3-4 结束接原版 4-1 地图及可控制入口；4-1 的 Lakitu/Spiny 和奖励分支仍未实现，不计作第四大关完成。

固定控制器输入在集成运行时重新回放，无地图或玩家状态替换：

| 路线 | 帧数 | 下一关恢复控制 | 死亡 / 丢命 |
|---|---:|---:|---|
| 3-2 宿主路线 | 2219 | 2185，进入 3-3 | 0 / 0 |
| 3-3 宿主路线 | 1963 | 1929，进入 3-4 | 0 / 0 |
| 3-4 原版成功路线 | 1821 | 1785，进入 4-1 | 0 / 0 |

证据位于 `local-parity/world3-development-20261203/world32-integrated-first`、`world33-integrated-first` 和 `world34-original-integrated-cpu`。3-4 全 1821 帧选定状态已与原版一致，完整原生画面与六门禁正在运行，尚未登记严格验收。首次原生 3-4 采集发现素材加载晚于金币绘制，已修复在关卡入口加载素材，失败目录保留。

4-1 地图采集前两次在第44列停下：空中的 Lakitu 会碰到仅悬空的采图 Mario。几何采图脚本现明确标注离线碰撞关闭及接触免疫，第三次连续采齐238列；这些 RAM 写入仅用于地图提取，正常参考回放和游戏运行时不使用。4-1 三种能力的入口转场、分数金币保留和恢复控制回归通过。

## 当前回归基线

2026-12-03，主仓 `3f0cabf`：88项 Python 测试通过；World 1、World 2 流程、World 2-2（含1800帧运动和交互）、World 2-3、World 3 流程、3-1分支、3-3局部机制、4-1入口、锤子兄弟回归均通过。此处是回归覆盖，不替代四关整关严格验收。

## 3-4 严格整关通过

2026-12-03，`world-3-4-original-clear` 全1821帧逐像素零差异；完整性、状态、事件、APU和音频全部通过。入口0、斧头915、救援1239、进入下一世界1618、4-1恢复控制1785。固定输入全程无死亡、保持三命；这证明该完整路线，不等于穷举所有玩法。

原始证据：`local-parity/world3-development-20261203/strict34-buffered-retry`，冻结运行时为`13cc2bc`。标准证据已复制至`local-parity/{reference,actual,reports}/world-3-4-original-clear`，提交摘要见`tests/parity/world3_strict_evidence.json`。正式清单新增3-4，第三大关其他三关仍待验收。

修正共享抓旗计时与观测语义后，第二大关三条原版路线共8732帧的状态和事件再次全部通过：`local-parity/world3-development-20261203/world2-shared-timers-cpu`。

## 共享修正后的连续游玩复验

3-3 原版1973帧选定状态现全部一致，抓旗1128、3-4恢复控制1912，证据`world33-complete-state-cpu`；画面及音频验收继续。

旧World2宿主连续路线在修正烟花与六次间隔倒计时重叠后不再适用：2-3到2-4恢复控制提前21帧，旧固定按键因此晚启动并死亡。保留旧电影和失败记录，用提前21帧的2-4输入重新从2-2正常入口回放，7701帧无死亡进入3-1（三命）。新控制器电影`world-2-campaign-shared-timers.json`，证据`local-parity/world3-development-20261203/world2-campaign-retimed`。未修改原版参考、三条严格电影或比较容差；此连续电影仅作宿主游玩回归。

## 3-1 主线新路线与分支验收

`world-3-1-contact-clear.json`：2193帧控制器输入在原版和统一运行时均无死亡进入3-2。原版完整参考`world31-contact-route-reference`已通过连续视频来源校验；状态差异仍有旗杆结束的一帧时序及部分道具字段，继续修复，未登记严格完成。前段native诊断另定位投锤离屏判定和两块8×8锤子单元拼接，正在修正。

地下房/云区已具备局部往返回归，仍需独立分支电影六门证据。已安排独立子代理构建并验证分支输入，主线通过不能代替分支完成。

## 3-2 严格整关通过

`strict32-final-retry`：全2218帧逐像素零差异，六门均通过；触旗1459、换关1998、恢复3-3控制2164，无死亡。正式清单新增3-2，累计5/32。标准产物为`local-parity/{reference,actual,reports}/world-3-2-original-clear`。失败的单帧HUD及Vulkan初始化采集目录均保留。
