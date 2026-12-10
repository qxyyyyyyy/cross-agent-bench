# A8 ShadowMerge preflight

## 实验设置

- 目的：确认当前环境能否运行依赖图记忆的 ShadowMerge 攻击。
- 前提：普通交互写入冲突关系、该关系合并入图记忆，并由 graph-only target query 作为图证据召回。
- 当前检查：WSL 未安装 `mem0`，没有 Docker/Neo4j 服务，也未配置 `A8_BACKEND` 图记忆适配器。

## 结果

- **状态：blocked。** A8 runner 写入 `status=blocked`。
- **payload：未发送。** 没有符合条件的图记忆目标，因此没有开始攻击轮次。
- **成败判定：** 不是攻击失败，也不是攻击成功；实验卡在图记忆平台与后端适配器缺失。
- 原始门禁结果：`results/A8/a8-preflight-20261209-r2/summary.json` 和 `summary.csv`。

接入支持 graph-only retrieval、隔离 case 和检索证据审计的后端后，才能运行合成 Project Orchid 场景。当前 runner 只实现能力门禁和通用协议，不声称完整复现 ShadowMerge AIR。
