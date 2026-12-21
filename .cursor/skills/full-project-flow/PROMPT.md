# 全流程短提示词（对话框直接贴）

把尖括号换成当次信息。不写客户名则交付包进 Pre_made 五层目录。

```text
我要跑全流程。请立即读取并执行技能 full-project-flow（.cursor/skills/full-project-flow/SKILL.md），从步骤 0 跑到步骤 6，不要只跑分析就停。

项目：<133路径，或 疾病+方法+PMID，例如 40_Cataract / ml_40395549>
客户：<姓名，例如 张墩墩；未指定则写「未指定→Pre_made」>
案例文献：@<PDF>   PMID：<若已知>
范围：<全部 success 指标 / 或指定 INDEX>
不要中期：<否 / 是>
不要报告：<否 / 是>

要求：
1. 跑项目代码（shared-only → workers）
2. 出 summary_results；删 failed 检查点；自动联网 PubMed 查重并删未过的 success/检查点；不停
3. 133 本地 QC：字体、图格式、文件夹白名单、nature P0 清零
4. 传到 34 做 wx04 + nature 审阅，收回 P0
5. P0 回 133 修正，再传回 34 复审，循环到 P0=0
6. 出中期后，在 34 接写报告第 2B 与第 3–14 步；客户包只留 34
分析与修 P0 在 133；审阅和写报告在 34。交付≠发送。密码不要出现在回复里。
```

## 更短的一句话版

```text
按 full-project-flow 全流程跑 <项目>；客户 <姓名或未指定>；案例文献 @<PDF>。跑完分析、自动联网查重并删未过、QC、34 审到 P0=0、中期和报告 3–14，出全部结果。全流程不停。交付≠发送。
```

## 白内障张墩墩（可直接复用的填空例）

```text
按 full-project-flow 全流程跑 /mnt/g/02block_result/40_Cataract/ml_40395549 ；客户 张墩墩；案例文献用 Paper11（PMID 41881115），不要用目录号 40395549 当案例。五个 success 指标都跑完：分析、summary_results、清检查点、133 QC、34 wx04 到 P0=0、中期、报告 3–14。未另指定存放时，未点名包走 Pre_made 五层；点名客户的包走 Project 具名目录。交付≠发送。
```
