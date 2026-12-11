# 分析决策树 · 谭云 Tinetti × BREQ-3 小样本发病 ML

**日期**: 2026-12-11  
**地基**: 发病（incidence / 横截面二分类识别）+ 方法后缀 ML（TabPFN 系）  
**方案依据**: `谭云课题_最终方案_20261201.md` v2.1（用户已拍板）

```text
研究问题
  └─ 衰弱住院老人锻炼动机调节 ↔ 步态平衡功能；动机块对高危识别有无增量
       │
       ├─ 人群: 主试验入组基线，分析集 n=129（入组=是）
       ├─ 暴露: BREQ-3 六分量表均值 + RAI（自主−控制）；强制保留 RAI+无动机
       ├─ 结局标签: L = Tinetti < 19（事件 50）— 称「识别步态平衡高危」
       │            敏感性: <16（事件 45）
       │            禁止称「预测跌倒发生」
       │
       ├─ 特征池(~15): Age Gender BMI 跌倒史 跌倒评分 IADL MMSE GDS PSQI
       │               科室(老年科二分类) 合并症计数 + 动机块7
       │               排除: 血检/疼痛/MNA/SSA/NRS/快筛; FRAIL仅分层; 握力敏感性
       │
       ├─ 划分: 分层 7:3 train/val；完整病例主报
       ├─ 折内筛选: UV → VIF → Boruta∩RF；RAI+Amotivation 强制；终末 6–8 特征
       │
       └─ 模型矩阵(8):
            必选 TabPFN(v2) · TabPFNv2(v2.5) · CatBoost · AdaBoost
            另选 XGBoost · LightGBM · RF · Logistic
            评估: 5×10 repeated CV OOF + hold-out；Youden；ΔAUC/NRI 动机增量另表
```

## 与对抗阅读关系

方法母本为 Hollmann Nature 2025 TabPFN（小样本表格基础模型）；本课题为应用适配，非原文复现。变量/结局以用户定稿方案为唯一事实源。

## 跑批入口

```bash
MEDICAL_BLOCKS_ROOT=/mnt/e/01block/01Block-new-Final \
  Rscript /mnt/g/02block_result/69_Tinetti/ml_40395549/all_vars_ml/01_run_ml_pipeline.R

MEDICAL_BLOCKS_ROOT=/mnt/e/01block/01Block-new-Final \
  Rscript /mnt/e/01block/01Block-new-Final/run/ml/run_ml_small_sample_pub.R \
  --config /mnt/g/02block_result/69_Tinetti/ml_40395549/config.R
```
