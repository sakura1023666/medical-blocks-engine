# @checkpoints @checkpoints11 这两个是不是都是没有用的东西，如果只是临时文件就删掉

- composer_id: `bc774f8d-d79d-4539-8a0f-2eeeee46d06c`
- time: 2026-11-18 14:38
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/bc774f8d-d79d-4539-8a0f-2eeeee46d06c/bc774f8d-d79d-4539-8a0f-2eeeee46d06c.jsonl`

---

## 用户

@checkpoints @checkpoints11 这两个是不是都是没有用的东西，如果只是临时文件就删掉

## 助手

先确认 `checkpoints` 和 `checkpoints11` 是什么、是否只是临时产物，再决定能不能删。
[tool_call: GetDynamicTools]
[tool_call: Glob]
[tool_call: Shell]

## 助手

两个目录都显示 0 大小，接着看里面有没有内容、以及代码/gitignore 是否还在引用它们。
[tool_call: Shell]
[tool_call: Grep]

## 助手

根目录这两处已被 gitignore，且看起来像误落的缓存；再核对内容与是否仍有代码引用。
[tool_call: Shell]

## 助手

发现 `config11.R` 还指向 `checkpoints11`，接着确认这个 config 是否仍在用、以及正式结果是否另有 checkpoint。
[tool_call: Read]
[tool_call: Shell]

## 助手

确认：二者都是引擎根目录下的临时续跑缓存（已 gitignore），不是正式课题交付；`checkpoints11` 还是旧 psoriasis `config11.R` 误指到根目录写出的残留。正在删除。
[tool_call: Shell]

## 助手

是的，都是临时续跑缓存，已删掉。

| 目录 | 性质 |
|------|------|
| `checkpoints/` | 根目录误跑留下的 harmonization 小缓存（Gate A 列、preferred mediator） |
| `checkpoints11/` | 旧 `configs/psoriasis/config11.R` 把 `checkpoint$dir` 写成 `"checkpoints11"`，在引擎根写出的残留（里面还混进过 NPC 协变量） |

两者都在 `.gitignore` 的 `checkpoints*/` 里，不是正式课题交付；课题真正的 checkpoint 在各自 `02block_result/.../checkpoints` 下，没动。

## 用户

@tmp @tmp_absi_rerun @tmp_fig3_edu_merge @tmp_sar_crcv_qc @tests 这些也是，如果有可以复用的部分就融合到@Blocks 这个里面对应的方法里面，如果没有就酌情处理

## 助手

先盘点这几个目录各自是什么、有没有可回写进 `Blocks/` 的逻辑，再决定融合还是删。
[tool_call: CallDynamicTool]
[tool_call: Shell]

## 助手

[tool_call: Shell]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[tool_call: Read]
[tool_call: Read]
[tool_call: Shell]

## 助手

[tool_call: Grep]
[tool_call: Shell]

## 助手

结论：可复用逻辑已在引擎/`run/pub`；这四个 `tmp*` 是一次性残留。`tests/` 是正式回归套件，会保留。正在把少量脚本归档后删除临时目录。
[tool_call: Shell]
[tool_call: CallDynamicTool]

## 助手

处理结果：

| 路径 | 判定 | 动作 |
|------|------|------|
| `tests/` | **正式回归套件**（git 跟踪，约 84 个 `test_*.R`） | **保留**，不是临时文件 |
| `tmp_fig3_edu_merge/` | 空目录壳 | 已删 |
| `tmp_absi_rerun/` | 只调引擎 `ckm_stroke_fig2_abc` + 预览图/日志 | 已删；`redraw_fig2_absi.R` 薄归档 |
| `tmp_sar_crcv_qc/` | 课题草稿 QC + 硬编码路径筛对脚本 | 已删；脚本进 `_archive_oneoff/sar_crcv_2026-10/` |
| `tmp/`（116MB） | HRS/肺炎/肺炎等一次性 hotfix、图、日志 | 已删；少量 R 进 `_archive_oneoff/tmp_cleanup_2026-11/` |

**没有往 Blocks 合新逻辑**：可复用部分本来就在引擎里了——ABSI per-0.1、发表位数、复合指标导出分别在 `R/cum_egdr_kmeans_pub.R`、`R/utils.R`、`run/pub/export_index_definitions_md.R`。
