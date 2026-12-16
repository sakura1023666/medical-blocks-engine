#!/usr/bin/env bash
# sync_from_home.sh — wx04-check-result 宿主环境维护脚本(母本/插件更新后跑)
# 动作:① 重提取母本+8件 learned+模版 ② 重打 vendor zip ③ 重写 SNAPSHOT.md
# 前提:宿主机 ~/Project/Report/Clinical/ 全套在位;本脚本只在宿主环境运行。
set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REFS="${SKILL_DIR}/references"
PROJ=/home/ps/Project/Report/Clinical
MOTHER="${PROJ}/Project_files/Aiya-临床报告-第二版.md"
TEMPLATE="${PROJ}/Project_files/项目信息--中期模版.md"
LEARNED="${PROJ}/references/_learned"
NS_DIR="${HOME}/.claude/skills/nature-skills"
LEARNED_FILES=(
  "04_审校闭环_318-SAE实战标准.md" "05_项目套路_预后研究.md"
  "08_套路_ML预测模型项目.md" "09_套路_生信报告第一版.md"
  "10_方法配方_交叉滞后面板网络分析_CLPNA.md" "11_套路_专科疾病问答机器人_问答对.md"
  "12_方法配方_two-stage_Transformer_纵向逐日预测.md" "15_公开数据库伦理与数据引用对照表.md"
)

fail() { echo "[FAIL] $*" >&2; exit 1; }

# ── 0. 宿主环境判据:活母本在位才允许跑 ──────────────────────────
[[ -f "$MOTHER" ]] || fail "活母本不在位(${MOTHER})——本脚本只能在宿主环境运行"
[[ -d "$NS_DIR" ]] || fail "nature-skills 未安装(${NS_DIR})"

# ── 1. 重提取快照(逐字覆盖)────────────────────────────────────
cp "$MOTHER" "${REFS}/Aiya-临床报告-第二版.md" || fail "母本快照复制失败"
cp "$TEMPLATE" "${REFS}/项目信息--中期模版.md" || fail "模版复制失败"
for f in "${LEARNED_FILES[@]}"; do
  [[ -f "${LEARNED}/${f}" ]] || fail "learned 缺件:${f}"
  cp "${LEARNED}/${f}" "${REFS}/learned/${f}"
done
echo "[OK] 母本+模版+8件 learned 已逐字重提取"

# ── 2. 重打 vendor zip(commit 号入文件名,删旧)─────────────────
# ★commit 只信 install marker(update-codex-skills.sh 写入=同步到的版本);
#   禁用 git rev-parse:安装目录非 git 库,-C 会向上搜到外层用户仓库拿到无关 HEAD(39929f0 教训)
MARKER="${NS_DIR}/skills/.nature-skills-install.txt"
COMMIT="$(grep -oP '(?<=^# commit=).*' "$MARKER" 2>/dev/null || echo unknown)"
[[ "$COMMIT" != "unknown" ]] || fail "marker 缺 commit 行(${MARKER}),无法命名 vendor zip"
NEWZIP="${SKILL_DIR}/vendor/nature-skills-bundle-${COMMIT}.zip"
rm -f "${SKILL_DIR}"/vendor/nature-skills-bundle-*.zip
( cd "$(dirname "$NS_DIR")" && zip -qr "$NEWZIP" "$(basename "$NS_DIR")" ) || fail "vendor zip 打包失败"
unzip -t "$NEWZIP" >/dev/null || fail "vendor zip 完整性校验失败"
echo "[OK] vendor zip 重打:nature-skills-bundle-${COMMIT:0:7}…zip($(du -h "$NEWZIP" | cut -f1))"

# ── 3. 行段锚点重验 + md5 收集 ──────────────────────────────────
SNAP="${REFS}/Aiya-临床报告-第二版.md"
L_HEAD="$(grep -n '^> \*\*第二版变更记录' "$SNAP" | head -1 | cut -d: -f1)"
L_SUM="$(grep -n '^## 简要流程速览' "$SNAP" | head -1 | cut -d: -f1)"
L_S1="$(grep -n '^## 第 1 步' "$SNAP" | head -1 | cut -d: -f1)"
L_S2="$(grep -n '^## 第 2 步' "$SNAP" | head -1 | cut -d: -f1)"
L_S2B="$(grep -n '^## 第 2B 步' "$SNAP" | head -1 | cut -d: -f1)"
L_S3="$(grep -n '^## 第 3 步' "$SNAP" | head -1 | cut -d: -f1)"
NLINES="$(wc -l < "$SNAP")"
for v in "$L_HEAD" "$L_SUM" "$L_S1" "$L_S2" "$L_S2B" "$L_S3"; do
  [[ -n "$v" ]] || fail "母本行段锚点缺失(结构可能已变,须人工核对)"
done
M_MD5="$(md5sum "$SNAP" | cut -d' ' -f1)"
T_MD5="$(md5sum "${REFS}/项目信息--中期模版.md" | cut -d' ' -f1)"

# ── 4. 重写 SNAPSHOT.md ─────────────────────────────────────────
{
  echo "# SNAPSHOT:wx04-check-result 捆绑快照登记"
  echo ""
  echo "> 本目录=《Aiya-临床报告-第二版》第 1–2 步协议的全部依赖捆绑件,**便携模式的唯一权威来源**。"
  echo "> 宿主环境(存在 \`~/Project/Report/Clinical/\` 全套)一律以活母本/活 \`_learned\` 为权威,本目录仅作同步镜像。"
  echo "> 刷新方式:宿主环境跑 \`tools/sync_from_home.sh\`(逐字重提取并更新本文件)。本文件由脚本自动生成,勿手改。"
  echo ""
  echo "- **提取日期**:$(date +%Y-%m-%d)(sync_from_home.sh)"
  echo "- **提取环境**:宿主机(\`~/Project/Report/Clinical/\` 全套在位)"
  echo "- **提取方式**:cp 逐字复制,无任何改写;md5 登记如下,便携模式校验以 md5 为准"
  echo ""
  echo "## 1. 母本快照 \`Aiya-临床报告-第二版.md\`"
  echo ""
  echo "- 来源:\`${MOTHER}\`"
  echo "- md5:\`${M_MD5}\`｜${NLINES} 行"
  echo "- 提取时行段锚点(母本为活文档,行号以本快照为准,宿主模式以活母本为准):"
  echo "  - 头部变更记录(R1–R12…):L${L_HEAD}"
  echo "  - 简要流程速览表:L${L_SUM}"
  echo "  - **第 1 步节:L${L_S1}–$((L_S2-2))**(wx04 执行段)"
  echo "  - **第 2 步节:L${L_S2}–$((L_S2B-2))**(wx04 执行段)"
  echo "  - 第 2B 步节:L${L_S2B} 起(边界上下文,**禁执行**)"
  echo "  - 第 3 步节:L${L_S3} 起(边界上下文,**禁执行**)"
  echo ""
  echo "## 2. \`_learned\` 副本 \`learned/\`(8 件,逐字)"
  echo ""
  echo "| 文件 | md5 |"
  echo "|---|---|"
  for f in "${LEARNED_FILES[@]}"; do
    echo "| ${f} | \`$(md5sum "${REFS}/learned/${f}" | cut -d' ' -f1)\` |"
  done
  echo ""
  echo "> 未捆绑 06/07:06 经母本 R10 降级读物、无同源义务;wx04 只执行第 1–2 步,操作细节已在 SKILL.md 内嵌。"
  echo ""
  echo "## 3. 模板 \`项目信息--中期模版.md\`"
  echo ""
  echo "- 来源:\`${TEMPLATE}\`｜md5:\`${T_MD5}\`"
  echo ""
  echo "## 4. 插件 vendor \`../vendor/nature-skills-bundle-<commit>.zip\`"
  echo ""
  echo "- 现行件:\`nature-skills-bundle-${COMMIT}.zip\`"
  echo "- 来源:\`${NS_DIR}/\`(完整 bundle,含 \`.claude-plugin/plugin.json\`)"
  echo "- 上游:github.com/Yuan1z0825/nature-skills(MIT)｜commit=\`${COMMIT:0:7}\`"
  echo "- wx04 需要的子技能:nature-statistics、nature-figure(及其公共层 nature-shared)"
} > "${REFS}/SNAPSHOT.md"
echo "[OK] SNAPSHOT.md 已重写"

# ── 5. SKILL.md 内嵌提示词同步提醒(不自动改写)───────────────────
cat <<EOF

[REMIND] 若本次母本第 1 步节(L${L_S1}–$((L_S2-2)))或第 2 步节(L${L_S2}–$((L_S2B-2)))相对上次有变更:
  ① SKILL.md 内嵌两块提示词为逐字抄录副本,须人工过目同步(本脚本不自动改写);
  ② SKILL.md 内两处行号标注与"抄录日期"须更新;
  ③ 技能 修改记录_changelog.md 须追加条目(宿主三动作+第四动作=本次 sync)。
EOF
exit 0
