# 01Block 双向同步报告 (2026-12-05)

- A: `/mnt/e/01block/01Block`
- B: `/mnt/e/01block/01Block-new-Final`
- dry_run: False

## 结果
- A→B files added: 55 (skipped existing 2480)
- B→A files added: 94 (skipped existing 2518)
- pipeline keys A→B: 0
- pipeline keys B→A: 6
- map symlinks created A/B: 0/0
- glide links created A/B: 0/0
- register_block ids A/B: 0/0
- ids only A: []
- ids only B: []

原则：只增不删、不覆盖同路径已有文件。
