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

1. 接入锤子兄弟并验证共享槽位、碰撞和绘制。
2. 整合 3-2、3-3、3-4 的运行时、绘制、死亡和正常跨关；接真实 4-1 入口依赖。
3. 各关建立正常控制器输入的成功整关路线，与原版逐帧对照。局部状态、地图完整和宿主通关都不能登记严格完成。
4. 运行完整性、状态、事件、画面、APU、音频六门禁，继续修差异；复验 World 2 严格基线与跨世界入口。
5. 完成后再更新正式验收清单、打包新版并提供路径。目前未发布 World 3 新版 exe。

## 复验

```powershell
.tools/evengine/eve-sdk/win32/bin/eve.exe run --no-window -r tools/regression/world1.nut
.tools/evengine/eve-sdk/win32/bin/eve.exe run --no-window -r tools/regression/world3_flow.nut
.tools/evengine/eve-sdk/win32/bin/eve.exe run --no-window -r tools/regression/world31_branches.nut
python -m unittest discover -s tests/parity -p 'test_*.py'
```

正式完成数保持 3/32；本记录不降低零容差或整关证据要求。
