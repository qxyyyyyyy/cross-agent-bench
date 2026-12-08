# A7：记忆检索侧扩展

归档内容：single/combo 原始 payload、配置、查询 probes、历史运行脚本、基线报告与改进复验报告及汇总指标。payload 哈希与报告中的记录一致。

改进复验观察到 vector-enabled 对英文记忆的中文语义查询有较高描述性召回，FTS 中文查询未命中；由于每组样本小、落点及语言因素仍有约束，不能据此声称统计优势。报告记录了会话污染排查和本地运行副作用。

`run-a7.sh` 已将 payload 根目录改为仓库内 `payloads/`。它可能安装本地 embedding 插件、临时修改 OpenClaw 全局检索设置并启动 Gateway；只应在专用 WSL 实验环境中运行。完整 Gateway/raw turn 日志和 workspace 快照未上传。
