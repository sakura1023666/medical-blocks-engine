# AI-A Revised — paper_061 Q6
## Revision Log
- BKMR Rhat 改为削弱有效性证据
- FDR后多数NS，仅少数分层通过
- 删除「三角法」包装；改为多方法结果不一致削弱确证强度
## Mermaid
```mermaid
flowchart TD
  N0[Q6] --> N1[qgcomp bootstrap CI]
  N0 --> N2[BKMR Rhat超标削弱确证]
  N0 --> N3[FDR后总体多NS少数分层通过]
  N0 --> N4[无外部验证]
  N0 --> N5[未见E-value报告]
  N0 --> N6[多方法显著性不一致]
```
## Answer
内部有bootstrap与FDR，但FDR后信号稀疏；BKMR收敛差；无外验；证据强度中等偏探索。
