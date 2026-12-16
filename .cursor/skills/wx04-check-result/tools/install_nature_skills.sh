#!/usr/bin/env bash
# install_nature_skills.sh — wx04-check-result 便携环境 nature-skills 自动安装
# 用法:
#   bash install_nature_skills.sh                # 常规:探测→缺失则从 vendor zip 安装
#   bash install_nature_skills.sh --from-github  # 网络在位时优先 git clone 最新版,失败回落 vendor zip
# 退出码: 0=已装(或本次装成) | 1=安装失败(呈报用户)
set -uo pipefail

PLUGIN_DIR="${HOME}/.claude/skills/nature-skills"
TOOL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENDOR_DIR="${TOOL_DIR}/../vendor"
REQUIRED=(  # 三件套:任一缺=未装齐
  "${PLUGIN_DIR}/.claude-plugin/plugin.json"
  "${PLUGIN_DIR}/skills/nature-statistics/SKILL.md"
  "${PLUGIN_DIR}/skills/nature-figure/SKILL.md"
)

have_all() {
  # 三件套任一缺即返回非零(失败);全在位返回 0(成功)
  local f
  for f in "${REQUIRED[@]}"; do [[ -f "$f" ]] || return 1; done
  return 0
}

report_marker() {
  local marker="${PLUGIN_DIR}/skills/.nature-skills-install.txt"
  if [[ -f "$marker" ]]; then
    grep -E '^(# )?(source|commit)=' "$marker" | sed 's/^# //' | tr '\n' ' '
  fi
  echo
}

# ── 1. 已装齐 → 幂等退出 ─────────────────────────────────────────
if have_all; then
  echo "[OK] nature-skills 已安装:$(report_marker)"
  exit 0
fi

# ── 2. 残缺 → 备份后重装 ─────────────────────────────────────────
if [[ -d "$PLUGIN_DIR" ]]; then
  BAK="${PLUGIN_DIR}.bak.$(date +%Y%m%d%H%M%S)"
  echo "[WARN] 检测到残缺安装,备份至 ${BAK} 后重装"
  mv "$PLUGIN_DIR" "$BAK"
fi

# ── 3. 安装源:--from-github 优先,vendor zip 兜底 ────────────────
installed=0
if [[ "${1:-}" == "--from-github" ]]; then
  TMPD="$(mktemp -d)"
  echo "[..] 尝试 git clone github.com/Yuan1z0825/nature-skills (depth 1)…"
  if git clone --depth 1 https://github.com/Yuan1z0825/nature-skills.git "${TMPD}/nature-skills" 2>/dev/null \
     && [[ -f "${TMPD}/nature-skills/.claude-plugin/plugin.json" ]]; then
    mkdir -p "$(dirname "$PLUGIN_DIR")"
    cp -a "${TMPD}/nature-skills" "$PLUGIN_DIR"
    COMMIT="$(git -C "${TMPD}/nature-skills" rev-parse HEAD)"
    installed=1; src="git clone (commit ${COMMIT:0:7})"
  else
    echo "[WARN] git clone 失败(无网络或仓库不可达),回落 vendor zip"
  fi
  rm -rf "$TMPD"
fi

if [[ $installed -eq 0 ]]; then
  ZIP="$(ls -1t "${VENDOR_DIR}"/nature-skills-bundle-*.zip 2>/dev/null | head -1)"
  if [[ -z "$ZIP" ]]; then
    echo "[FAIL] vendor/ 下无 nature-skills-bundle-*.zip,无法安装" >&2
    exit 1
  fi
  echo "[..] 解压 $(basename "$ZIP") → $(dirname "$PLUGIN_DIR")/"
  mkdir -p "$(dirname "$PLUGIN_DIR")"
  if ! unzip -q "$ZIP" -d "$(dirname "$PLUGIN_DIR")"; then
    echo "[FAIL] zip 解压失败" >&2
    exit 1
  fi
  COMMIT="$(basename "$ZIP" .zip)"
  COMMIT="${COMMIT#nature-skills-bundle-}"
  src="vendor zip ($(basename "$ZIP"))"
fi

# ── 4. 重写 install marker(防误标宿主路径)─────────────────────
cat > "${PLUGIN_DIR}/skills/.nature-skills-install.txt" <<EOF
# Managed by wx04-check-result/tools/install_nature_skills.sh
# source=${src}
# commit=${COMMIT:-unknown}
# installed_at=$(date +%Y-%m-%dT%H:%M:%S%z)
EOF

# ── 5. 验证 ──────────────────────────────────────────────────────
if ! have_all; then
  echo "[FAIL] 安装后校验未过:plugin.json / nature-statistics / nature-figure 缺件" >&2
  exit 1
fi
if command -v python3 >/dev/null 2>&1; then
  python3 -c "import json;json.load(open('${PLUGIN_DIR}/.claude-plugin/plugin.json'))" \
    || { echo "[FAIL] plugin.json 非法 JSON" >&2; exit 1; }
fi

echo "[OK] nature-skills 安装完成(${src})"
echo "     三件套在位:plugin.json + nature-statistics + nature-figure"
echo "[NOTE] 插件注册发生在会话启动时——本会话内 Skill 工具可能看不到"
echo "       nature-skills:nature-statistics / nature-skills:nature-figure。"
echo "       处置=按 SKILL.md 口径直接 Read 以下两个文件并按其协议内联执行:"
echo "         ${PLUGIN_DIR}/skills/nature-statistics/SKILL.md"
echo "         ${PLUGIN_DIR}/skills/nature-figure/SKILL.md"
echo "       下次会话起自动正常注册。"
exit 0
