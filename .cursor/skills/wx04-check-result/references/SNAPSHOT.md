# SNAPSHOT:wx04-check-result 捆绑快照登记

> 本目录=《Aiya-临床报告-第二版》第 1–2 步协议的全部依赖捆绑件,**便携模式的唯一权威来源**。
> 宿主环境(存在 `~/Project/Report/Clinical/` 全套)一律以活母本/活 `_learned` 为权威,本目录仅作同步镜像。
> 刷新方式:宿主环境跑 `tools/sync_from_home.sh`(逐字重提取并更新本文件)。本文件由脚本自动生成,勿手改。

- **提取日期**:2026-12-14(sync_from_home.sh)
- **提取环境**:宿主机(`~/Project/Report/Clinical/` 全套在位)
- **提取方式**:cp 逐字复制,无任何改写;md5 登记如下,便携模式校验以 md5 为准

## 1. 母本快照 `Aiya-临床报告-第二版.md`

- 来源:`/home/ps/Project/Report/Clinical/Project_files/Aiya-临床报告-第二版.md`
- md5:`77a207ad6db892f18a59bef72c634564`｜1018 行
- 提取时行段锚点(母本为活文档,行号以本快照为准,宿主模式以活母本为准):
  - 头部变更记录(R1–R12…):L4
  - 简要流程速览表:L14
  - **第 1 步节:L131–183**(wx04 执行段)
  - **第 2 步节:L185–218**(wx04 执行段)
  - 第 2B 步节:L220 起(边界上下文,**禁执行**)
  - 第 3 步节:L255 起(边界上下文,**禁执行**)

## 2. `_learned` 副本 `learned/`(8 件,逐字)

| 文件 | md5 |
|---|---|
| 04_审校闭环_318-SAE实战标准.md | `e2a71545bed770e4012fd487b9494510` |
| 05_项目套路_预后研究.md | `d42c84d6bf0b66ebdca1d2d09e99c40f` |
| 08_套路_ML预测模型项目.md | `9c11da29b593aeaaf373227eb439df66` |
| 09_套路_生信报告第一版.md | `f5dd68e1e259f3b5b72df653ff7d5370` |
| 10_方法配方_交叉滞后面板网络分析_CLPNA.md | `32893fb4fac7a00ea039e2e6883e01a4` |
| 11_套路_专科疾病问答机器人_问答对.md | `87f0567a6e57dab5f33ff1fc15e06b5c` |
| 12_方法配方_two-stage_Transformer_纵向逐日预测.md | `d08dde2d7cc15fb4db85c4cc86f362c1` |
| 15_公开数据库伦理与数据引用对照表.md | `768f9b3e4047cabdfd11bf4a8773ff43` |

> 未捆绑 06/07:06 经母本 R10 降级读物、无同源义务;wx04 只执行第 1–2 步,操作细节已在 SKILL.md 内嵌。

## 3. 模板 `项目信息--中期模版.md`

- 来源:`/home/ps/Project/Report/Clinical/Project_files/项目信息--中期模版.md`｜md5:`e0b1dba8a095f652fce7e27640ecf41b`

## 4. 插件 vendor `../vendor/nature-skills-bundle-<commit>.zip`

- 现行件:`nature-skills-bundle-0f3ef4c81e813a12114347567689365f09b8bd7a.zip`
- 来源:`/home/ps/.claude/skills/nature-skills/`(完整 bundle,含 `.claude-plugin/plugin.json`)
- 上游:github.com/Yuan1z0825/nature-skills(MIT)｜commit=`0f3ef4c`
- wx04 需要的子技能:nature-statistics、nature-figure(及其公共层 nature-shared)
