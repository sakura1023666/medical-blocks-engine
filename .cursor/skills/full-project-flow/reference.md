# 全流程参考（命令与路径）

SKILL.md 逐步执行时按需查阅。冲突以工作区铁律与 p6 现行页为准。

## 分析根与引擎

| 项 | 路径 |
|----|------|
| 引擎 | `/mnt/e/01block/01Block-new-Final` |
| 结果盘 | `/mnt/g/02block_result/<疾病>/<方法>_<PMID>/` |
| Windows 盘符对照 | `\\192.168.68.133\02block_result\...` |
| 账号 | `/mnt/e/01block/01Block-new-Final/.secrets/lab_servers.env`（只 source，不打印） |

分析根解析顺序：用户 `@` 路径 → 刚跑完的 `project_root` → 按疾病/方法在 `/mnt/g/02block_result/` 唯一定位。多个候选则问一次。

## 步骤 1 常用 batch 入口

工作目录均为引擎根。先 `--shared-only`，再 `--workers auto`。

| 套路 | 入口 |
|------|------|
| ML 双库 | `Rscript run/ml/run_ml_dual_batch.R --config "<config>"` |
| 发病双库 | `Rscript run/incidence/run_incidence_dual_batch.R --config "<config>"` |
| 预后双库 | `Rscript run/survival/run_survival_dual_batch.R --config "<config>"` |
| 预后 v2 | `Rscript run/prognosis_v2/run_prognosis_v2_batch.R --config "<config>"` |
| TST | 课题 TST runner / `run/` 下对应 batch |
| cum×k-means | `Rscript run/cum_egdr_kmeans_ckm/run_cum_egdr_kmeans_ckm_batch.R` |
| 其它 | `run/<routine>/run_*_batch.R`，以该套路 README 为准 |

`--config` 指向课题 `Data/config_*.R`（或 `configs/` 里该课题实例），不要误用空模板。

新文献、尚无 config：先 `pipeline-foundation`（PDF 切块 → 对抗阅读 → 地基 → 列审阅/查新/决策树确认），再回全流程步骤 1。

## 步骤 2 finalize / prune

```bash
# 缺 summary_results 时
Rscript run/pub/finalize_delivery_root.R --dir "<success>/summary_results"

# 结构 QC 骨架（步骤 3 也要用）
Rscript run/pub/run_pub_qc_after_project.R --project "<133课题根>"
```

failed prune 由 batch 收口自动做。查重默认也自动做；若 batch 未跑到或需补跑：

```bash
Rscript run/pub/run_pubmed_novelty_auto.R --project "<133课题根>"
# 只查不删：
Rscript run/pub/run_pubmed_novelty_auto.R --project "<133课题根>" --search-only
```

- 查 `Tables/Batch_summary_*.csv` 确认 failed 名单还在（只删目录）
- 查新表：`reports/pubmed_novelty_method_latest.csv`（列 `index` + `pubmed_4d`）
- 命中 > 0 → 删该 success 与检查点；全流程继续审剩下的 success
- 联网失败不删、不停
- 关闭：`MEDICAL_BLOCKS_PRUNE_NOVELTY=0`

## 步骤 3 本地 QC 最低动作

对每个 `【success】*/summary_results`：

- Layer A：`pdf/` + `image_information/`；无根目录平铺 Figure；矢量 PDF；xlsx Times；无展示下划线
- Layer B：Fig1 n、Table1 N、主效应与图一致
- Layer D：nature-statistics / nature-figure；P0 修完
- 白名单：交付根不留 `reports/` `content.json` `code/`

专项：ML 双库走 `ml_dual_dev_ext_pub_p0_gate`；NHANES 走 `pub_nhanes_incidence_p0_gate`；预后 Cox 走 `pv2_pub_p0_gate`。

## 步骤 4–5 同步 34

登录：`source .secrets/lab_servers.env` 后用 `LAB_34_HOST` / `LAB_34_USER` / `LAB_34_PASSWORD`。本机若无 `id_ed25519_lab34`，用 sshpass。命令日志禁止回显密码。

建议 34 工作根（有客户名）：

```
/home/ps/Project/Report/Clinical/Project/<编号> <客户名> <病种>/<INDEX>/
```

白内障张墩墩曾用 `40395549 张墩墩 白内障/<INDEX>/`。用户当次指定目录（如 `46 白内障 张墩墩`）以当次为准。

rsync 内容：`Tables/` `Figures/` `Methods_statistical_analysis.md` `Methods_software_versions.txt` `项目信息.md` `Data/`。可带中期 PDF。不要把 133 `reports/`、checkpoints 当交付同步。

wx04 启动（34）：

```text
查结果:/home/ps/Project/Report/Clinical/Project/<项>/<INDEX>
```

复审门控（可在 133 对拉回的报告跑，或 34 上跑镜像脚本）：

```bash
python3 run/pub/check_step2_p0_reaudit.py --project "<34项目根>"
```

合格：存在 `第2步_R*增量复审*.md`，最新轮写明 P0=0，篇幅非 stub。

## 步骤 6 报告与落盘

2B（仅 34、P0=0 后）：

```bash
~/miniconda3/envs/cassia/bin/python \
  "/home/ps/Project/Report/Clinical/Project_files/figures_600dpi_from_pdf.py" \
  "<34项目目录>"
```

写作/第 13 步可用 34 `zy/API.md` 的 headless：`claude -p --settings zy/API.md --dangerously-skip-permissions`。第 2 步审计不得改走 Flash 文本包。

### 第 12 步路径

有客户名：

```
.../Project/<编号 客户名 病种>/<INDEX>/<客户名>老师-交付-<库名>/
```

未指定客户名（五层，一层一个目录）：

```
.../Pre_made/{疾病文件夹}/{方法}_{分析PMID}/by_index/{INDEX}/交付/
```

例：`Pre_made/40_Cataract/ml_40395549/by_index/RFM/交付/`

包内最低：资料01–07；STROBE 或 TRIPOD 在包根。资料06 文件名=案例英文全题。

出厂闸门：

```bash
python3 run/pub/check_clinical_report_p6_gate.py --project "<34项目根>"
```

已知：部分项目 `10b` 在项目根而闸门找 `交付报告/`。资料05 / 交付 `Data/` **禁止**纳排 CSV；若出现 `Flowchart_attrition*`，当场删除并不得再拷入。gate 对 10b 路径的误报记入回复，继续用第 13 步实质检查，不得因此跳过 13–14。

## 白内障对照（实跑样例，勿当所有课题默认值）

| 项 | 值 |
|----|----|
| 133 | `/mnt/g/02block_result/40_Cataract/ml_40395549/` |
| success | WWI, RFM, BRI, Conicity, ePWV |
| 客户 | 张墩墩 |
| 库 | NHANES CHARLS |
| 案例 | Paper11，PMID 41881115，DOI 10.1016/j.jad.2026.121667 |
| 资料06 文件名 | `Developing a machine learning-based predictive model for depression risk in patients with cardiovascular diseases.pdf` |
| 分析目录 PMID | 40395549 仅为历史编号，不是案例 C5 |
| 未点名四指标包 | `Pre_made/40_Cataract/ml_40395549/by_index/{RFM,BRI,Conicity,ePWV}/交付/` |
| 张墩墩 WWI（用户后令剪切） | `Project/46 白内障 张墩墩/WWI/` |

新课题的案例 PMID、客户名、34 目录以**当次用户输入**为准，禁止把上表抄到下一病。

## 文档属性

每个交付 Office/PDF 调用 `.cursor/skills/fix-doc-properties/scripts/fix_docprops.py`。自查「残留」为空。作者信息读 `author.json`；空则问用户当次姓名/单位。

## 相关技能（必须按段加载，禁止只读本参考交差）

- 写 config 前：`pipeline-foundation` `review-raw-covariate-columns` `adversarial-lit-reading`
- 步骤 3：`pub-qc-after-project` `nature-statistics` `nature-figure`
- 步骤 4–5：`wx04-check-result`
- 步骤 5b：`Aiya-NB004-midterm-report` `step05-Aiya-humanizer-zh`
- 步骤 6：`Aiya-clinical-report-v2` `aiya-report-after-midterm` `fix-doc-properties`
