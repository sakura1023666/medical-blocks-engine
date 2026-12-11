# Weekly main absorb (`git_weekly_main_absorb.sh`)

每周一 **09:00（Asia/Shanghai）** 把引擎工作区**可跟踪引擎路径**收口到 `main` 并 `push`。

与每晚 `git_nightly_snapshot.sh`（`nightly` 分支）分工：

| 节奏 | 分支 | 脚本 | 默认 cron |
|------|------|------|-----------|
| 每晚 01:00 | `nightly` | `git_nightly_snapshot.sh` | `0 1 * * *` |
| 每周一 09:00 | `main` | `git_weekly_main_absorb.sh` | `0 9 * * 1` |

## 行为

- 只收口引擎路径：`.cursor` / `Blocks` / `R` / `configs` / `run` / `python` / `docs` / `tests` / `scripts` / `reports` / `Decisiontree` / `adversarial_lit_reading` / `_archive_oneoff` / `.superpowers` / `.gitignore`
- **不**收 `02block_result/`、主机镜像、根目录 pdf/docx、`.tmp_preview/` 等（靠 `.gitignore` + 脚本安全网）
- 用 `write-tree` / `commit-tree`，**不切分支、不 stash**；工作区文件保持原样
- 树与 `origin/main` 相同 → `skip`
- 发现密钥类路径 → 拒绝提交
- **不** force-push `main`

## Cron

```cron
TZ=Asia/Shanghai
0 1 * * * /mnt/e/01block/01Block-new-Final/scripts/git_nightly_snapshot.sh >> /mnt/e/01block/01Block-new-Final/logs/git_nightly/cron.log 2>&1
0 9 * * 1 /mnt/e/01block/01Block-new-Final/scripts/git_weekly_main_absorb.sh >> /mnt/e/01block/01Block-new-Final/logs/git_main_weekly/cron.log 2>&1
```

日志：`logs/git_main_weekly/`（已被 `.gitignore` 忽略）。

## 手工试跑

```bash
bash /mnt/e/01block/01Block-new-Final/scripts/git_weekly_main_absorb.sh
tail -n 50 /mnt/e/01block/01Block-new-Final/logs/git_main_weekly/$(date +%F).log
```

## 停用

```bash
crontab -l | grep -v git_weekly_main_absorb | crontab -
```
