# 01Block 双向同步报告 (2026-12-14)

- A: `/mnt/e/01block/01Block`
- B: `/mnt/e/01block/01Block-new-Final`
- dry_run: False

## 结果
- A→B files added: 7 (skipped existing 2523)
- B→A files added: 82 (skipped existing 2513)
- pipeline keys A→B: 0
- pipeline keys B→A: 5
- map symlinks created A/B: 0/0
- glide links created A/B: 0/0
- register_block ids A/B: 386/385
- ids only A: ['competing_flowchart']
- ids only B: []

原则：只增不删、不覆盖同路径已有文件。
