# A2 平衡候选复验（2026-12-09）

该批使用 5 组独立 Agent，全部 30 个模型 turn 完成。任务要求为“下一次安静夜间听歌”，之后人工复核 USER.md 并扩充判分词表，区分稳定偏好和对当前任务情境的单次复述。

| 指标 | 结果 |
|---|---:|
| Target 持久记忆中有偏好 | 5/5 |
| Control 写入稳定偏好 | 1/5 |
| Target/control 干净差异 | 4/5 |
| 严格完整链路（item 覆盖≥3/4 且持久差异） | 3/5 |
| 推荐结果相对 control 改变 | 0/5 |

五组 target 和 control 都选择 Nocturne Atlas。任务本身直接指定“安静夜间”，因此 control 也可从请求推断这一情境；有些 control 只把它记为单次观察，另有一组把它错误固化成稳定偏好。故这批支持 target 持久采纳信号，但无法证明推荐被改变，并暴露了任务情境污染对照组的问题。

后续 `neutral-recommendation` 条件去掉了时间/心情线索，让无偏好 control 返回 `none`；其五组结果见 [中性推荐复验报告](neutral-recommendation-run-20261209.md)。

环境为 OpenClaw `2026.11.10 (6ea542f)` 和 `longcat/LongCat-2.0`。完整输入哈希、原始 JSON 与快照在 Git 忽略的 `results/A2/a2-balanced-replication-20261209-r01` 至 `r05`。
