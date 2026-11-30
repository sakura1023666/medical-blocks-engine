# AI-A Revised — paper_061 Q2
based_on: A1 + B_attack
## Revision Log
- 删 N7「未设主终点优先序」绝对断言 → Uncertainty 推断
- qgcomp/BKMR 改称「联合效应估计」非降维
- 加和类别数：按原文列出的化学加和组保留；数量以 Methods 清单为准
## Mermaid
```mermaid
flowchart TD
  N0[Q2] --> N1[双连续终点并行]
  N0 --> N2[多单暴露循环]
  N0 --> N3[化学加和事后探索]
  N0 --> N4[混合物联合效应 qgcomp/BKMR]
  N0 --> N5[FDR]
  N5 --> N6[分层后FDR族原文未明确]
```
## Answer
双终点并行；单暴露+加和(事后)+混合物联合效应；FDR，分层族未界定；无PCA。
