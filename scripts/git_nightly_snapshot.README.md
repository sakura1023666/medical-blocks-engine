# Nightly git snapshot (`git_nightly_snapshot.sh`)

每天 **01:00（Asia/Shanghai）** 自动把引擎工作区可跟踪改动提交到 GitHub 私有仓的 `nightly` 分支，并打当日 tag `nightly-YYYY-MM-DD`。

`main` **不**在这里更新；周一收口见 `git_weekly_main_absorb.README.md`。

## 行为

- **本地无任何可跟踪改动** → 日志写 `skip: no local changes`，退出 0（不 fetch / 不 commit / 不 push）
- 有可跟踪改动 → 用当前工作区树直接挂到 `nightly`（`write-tree` / `commit-tree`，**不切分支、不 stash**）+ `push` + 移动当日 tag
- **不** push `main`，**不** 自动开 PR；跑完后工作区文件保持原样
- 发现真实密钥类路径（`.env` / `engine.env` / `id_rsa` / `credentials.json` / 私有 `.pem` 等）→ 拒绝提交
- 忽略虚拟环境与公共 CA 包（`.venv*/`、`venv/`、`site-packages`、`certifi/cacert.pem`），不再误拦

## Cron

```cron
TZ=Asia/Shanghai
0 1 * * * /mnt/e/01block/01Block-new-Final/scripts/git_nightly_snapshot.sh >> /mnt/e/01block/01Block-new-Final/logs/git_nightly/cron.log 2>&1
0 9 * * 1 /mnt/e/01block/01Block-new-Final/scripts/git_weekly_main_absorb.sh >> /mnt/e/01block/01Block-new-Final/logs/git_main_weekly/cron.log 2>&1
```

日志目录：`logs/git_nightly/`（已被 `.gitignore` 忽略）。

## WSL 保活

本机 cron 服务：`service cron status`（应 Active）。  
crontab 已挂：`0 1 * * * …/scripts/git_nightly_snapshot.sh`（`TZ=Asia/Shanghai`）。

Windows「任务计划程序」建议加一条 **用户登录时**，程序填：

`E:\01block\01Block-new-Final\scripts\wsl_start_cron.bat`

（内容为 `wsl -u root -- service cron start`。）

笔记本睡眠导致漏跑可接受：开机后等下一个 01:00。

## 手工试跑

```bash
bash /mnt/e/01block/01Block-new-Final/scripts/git_nightly_snapshot.sh
tail -n 50 /mnt/e/01block/01Block-new-Final/logs/git_nightly/$(date +%F).log
```

## 停用

```bash
crontab -l | grep -v git_nightly_snapshot | crontab -
```

## 认证

脚本依赖本机已配置的 `git`/`gh` 凭据（`gh auth login` 或 `credential.helper`）。换机后需重新登录。
