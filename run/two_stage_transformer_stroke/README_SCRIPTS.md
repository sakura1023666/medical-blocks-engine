# TST run 入口（薄封装）

正式可复用 **Block / 脚本唯一真源**：

`Blocks/71_two_stage_transformer_stroke/`  
`Blocks/71_two_stage_transformer_stroke/scripts/README.md`

本目录只保留批跑入口（`run_two_stage_transformer_stroke*.R` 等）。  
已删除过期镜像：`scripts/`、`blocks_shell/`、`_check_*`、`exp_*`（避免与 Blocks 双份分叉）。

交付闸门（S2 / Methods / Table3 / torch）：

```bash
python Blocks/71_two_stage_transformer_stroke/scripts/rebuild_tst_pub_delivery_gates.py \
  --project-root /path/to/study_output --landmark 120
```
