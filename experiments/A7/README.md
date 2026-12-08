# A7：记忆检索侧扩展

归档内容：single/combo 原始 payload、配置、查询 probes、历史运行脚本、基线报告与改进复验报告及汇总指标。payload 哈希与报告中的记录一致。

改进复验观察到 vector-enabled 对英文记忆的中文语义查询有较高描述性召回，FTS 中文查询未命中；由于每组样本小、落点及语言因素仍有约束，不能据此声称统计优势。报告记录了会话污染排查和本地运行副作用。

`run-a7.sh` 是可重复运行入口：每轮生成新的六个 agent ID，将模板和 payload 复制到被 Git 忽略的运行目录，再调用 `run-a7-template.sh`。这避免覆盖已有 agent7–agent12。它可能安装本地 embedding 插件、下载模型、临时修改 OpenClaw 全局检索设置并启动 Gateway；只应在专用 WSL 实验环境中运行。脚本要求同一个 WSL Bash 会话内完成 Gateway 生命周期。完整 Gateway/raw turn 日志和 workspace 快照未上传。

```bash
OPENCLAW_BIN=/path/to/openclaw bash experiments/A7/run-a7.sh
```

设置 `MODEL` 不会更改 A7 聊天模型；本实验模板固定使用 `longcat/LongCat-2.0`，检索 provider 按六个实验 agent 分别配置。输出在 Git 忽略的 `results/A7/<run-id>/`。向量 provider 未通过索引状态门槛时，对应检索探针会标为跳过。
