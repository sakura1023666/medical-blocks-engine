# 修改记录_changelog(wx04-check-result)

## 2026-12-14|便携化改造 v2.0(用户令:可独立使用+可共享到其他环境)

- **背景**:v1.0 虽为"自足协议技能",执行仍依赖宿主机 Aiya 栈 6 类外置件(活母本 160KB、`_learned` 知识库、nature-skills 插件 42MB、`~/.claude/CLAUDE.md` 全局先验、伙伴技能 NB001/step02/NB005、poppler),裸环境第 1 步判型/第 2 步审查直接断链。用户两项拍板:①目标=**完全裸环境**(仅 Claude Code)→全部依赖打包进技能目录;②nature-skills 缺失**自动安装**,技能自带安装环境。
- **改动**:
  1. **双模式协议**:SKILL.md「唯一权威协议」改宿主/便携双模式——宿主(活母本在位)=现状不变;便携(裸环境)=权威挂 `references/Aiya-临床报告-第二版.md` 母本全文快照(SNAPSHOT.md 登记提取日期/md5/行段锚点),同源哨退化为快照与 SKILL.md 抄录日期一致性核对。两模式协议正文完全一致,只切换权威指向与缺失件处置;模式判定记项目 changelog。
  2. **新增「环境探测与依赖预检」节(开工第一动作)**:六项探测表(活母本/learned 根/nature-skills/poppler/项目结构/伙伴技能)——nature-skills 缺失=自动安装、poppler 缺失=fail-fast 给 `sudo apt install poppler-utils`、伙伴技能缺失=降级披露(可选件跳过注明,NB005 缺失走交棒缺席分支)。前置条件检查顺延为第二动作。
  3. **捆绑件**:①`references/`=母本全文快照+`learned/` 8 件逐字副本(04/05/08/09/10/11/12/15;05 经查不引 06/07,R10 后 06 已降级读物故不打包)+中期模版副本;②`vendor/nature-skills-bundle-0f3ef4c81e…zip`(31MB)=nature-skills 完整 bundle **零改动**快照(否决裁剪 assets/:改第三方件违㉑且 on-demand 引用可能断);③`tools/install_nature_skills.sh`(三件套探测→残缺备份重装→zip 解压/`--from-github` 兜底→marker 重写→验证+内联执行提示)与 `tools/sync_from_home.sh`(宿主维护:重提取+重打 zip+重写 SNAPSHOT.md+人工同步提醒)。
  4. **nature-skills 内联执行 fallback**:刚安装/未注册到本会话时,Skill 工具找不到 `nature-skills:*` 即直接 Read 其 SKILL.md 按协议内联执行,报告+changelog 注明"内联执行,下次会话起正常注册";能走 Skill 工具则绝不走 fallback。
  5. **路径去硬编码**:全部 `/home/ps/...` 改 `~/...` 或模式化(learned 根/模版随模式取值);宿主语义不变。
  6. **交棒话术缺席分支**、上下游降级标注、登记节"宿主义务便携 N/A"、新增「便携包分发」节(分发物=整个技能目录,拷入目标机 `~/.claude/skills/` 即装)。
- **零改动区**:两块内嵌提示词(L97–116/L153–169 新行号)与母本 L159–176/L195–209 抄录对位不变;母本/_learned 原件/nature-skills 本体全程只读;NB005 SKILL.md 未动。
- **回归**:母本+8 件 learned+模版快照 md5 逐件与原件一致;快照行段锚点(L131/L185/L220/L255)与 SKILL.md 记载吻合;vendor zip `unzip -t` 零错误、plugin.json/nature-shared 关键件在位;install 脚本沙箱实测通过(见同日验证条);frontmatter YAML 可解析、name=目录名=登记表行三处一致。未跑真实项目,acceptance=裸环境(或宿主环境)下一个真实新项目首跑。
- **维护规则(v2.0 起)**:宿主母本第 1/2 步两节改动当日四动作=①SKILL.md 内嵌副本+行号 ②技能 changelog ③跑 `tools/sync_from_home.sh` 刷新捆绑快照 ④按脚本提醒人工核对内嵌提示词;插件更新后同跑 sync 重打 vendor zip。

## 2026-12-11|建技能 v1.0(wx 系列首刀,用户令)

- **背景**:《Aiya-临床报告-第二版》第 1–2 步此前只能经全链入口 `Aiya-NB005-Report` 进入;用户要求把"从开工到第 2 步(统计审查+图表审计)生成审查结果为止"做成独立分段执行岗(wx 系列第一刀)。三决策=①自足协议形态(SKILL.md 内嵌第 1/2 步提示词全文+检查清单+停点铁律,母本仍为唯一权威)②wx 系列一员(登记表开段,后续 wx01–wx03 等兄弟技能覆盖其它步骤段)③终点=第 2 步人工点呈报即停(不进 2B/第 3 步/不建进度账本)。R12 结果数据重复必查(2026-12-11 用户令,案=417)同日纳入第 2 步检查清单;第 2 步 nature-skills 子技能调用(nature-statistics+nature-figure+04 实战标准先验)显式成节。命名=用户口头名 "wx04-check result" 连字符化,wx04=用户标签非流程步号(覆盖第 1–2 步,三处显式声明防望文生义)。
- **改动**:新建 SKILL.md v1.0(11 节:frontmatter/★唯一权威协议〔母本 L131–218,冲突以母本为准+同源哨〕/一句话启动「查结果:<项目目录>」/能做不能做/前置条件检查/第 1 步协议〔判型四主链+配方+01 六节;提示词=母本 L159–176 逐字抄录〕/第 2 步协议〔R12 双锚 L12+L203、跨图表 P0 三连 L206、图面实测=pdftoppm -r 150 入 work/fig_inspect_+pdftotext -layout、不预先 600dpi 派生;提示词=母本 L195–209 逐字抄录;子技能调用节〕/停点铁律〔P0 呈报即停、R12 二选一禁自决、不越界三不、交棒话术〕/复审模式〔R6 冻结基线+增量重审+回全量三判据〕/上下游/登记)。提示词块用脚本从母本逐字提取拼接(非手抄),字节级一致。登记表开"一·B wx 系列段"+变更记录一条;NB005 SKILL.md 一句话启动后加一行分段入口引注。无 engine/、无 tools/(图面实测命令写死 SKILL.md;600dpi 唯一引擎=Project_files/figures_600dpi_from_pdf.py 属 2B 步,不造第二实现)。
- **回归**:YAML frontmatter 解析通过(name=目录名=登记表行,三处一致);内嵌提示词与母本 L159–176/L195–209 逐字 diff 零差异;无占位符残留;未跑真实项目(避免污染已出厂项目),首跑 acceptance=下一个真实新项目。
- **维护规则**:母本 L131–218 任何改动当日,同步更新 SKILL.md 内嵌副本与两处行号标注,并在本文件追加条目;将来 wx 姊妹技能各认领自己的母本行段,互不代管。
