#!/usr/bin/env bash
# 输出一波候选到 stdout（每行 "weights frac"）；已试过的从 TRIED 文件跳过
# 用法：source 后：hashimoto_wave_cands <lane*> <wave> <tried_file>
hashimoto_wave_cands() {
  local lane="$1" wave="$2" tried="${3:-/dev/null}"
  local -a raw=()
  local f

  _push_grid() {
    local wn="$1"; shift
    local x
    for x in "$@"; do raw+=("$wn $x"); done
  }

  case "$lane" in
    laneA|A)
      case "$wave" in
        # 2026-12-10：换删人法（随机/分层/去相关），不再主用 toxin_max 权重删人
        1) _push_grid decorr_as_umma 0.35 0.40 0.45 0.50 0.55 ;;
        2) _push_grid random_ctrl 0.35 0.40 0.45 0.50 0.55 ;;
        3) _push_grid strata_age_sex 0.35 0.40 0.45 0.50 0.55 ;;
        4) _push_grid decorr_as_umma 0.30 0.38 0.42 0.48 0.60 ;;
        5) _push_grid random_ctrl 0.30 0.38 0.42 0.48 0.60 ;;
        6) _push_grid strata_age_sex 0.30 0.38 0.42 0.48 0.60 ;;
        7) _push_grid decorr_as_umma 0.65 0.70 0.75 0.80 ;;
        8) _push_grid random_ctrl 0.65 0.70 0.75 0.80 ;;
        *) for f in 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.55 0.58 0.62 0.68 0.72; do
             raw+=("decorr_as_umma $f"); done ;;
      esac
      ;;
    laneB|B)
      case "$wave" in
        1) _push_grid toxin_heavy 0.65 0.70 0.75 0.80 0.85 ;;
        2) _push_grid toxin_heavy 0.55 0.58 0.60 0.62 0.68 ;;
        3) _push_grid toxin_heavy 0.72 0.78 0.82 0.88 0.90 ;;
        4) _push_grid toxin_max 0.55 0.60 0.65; _push_grid toxin_heavy 0.50 0.52 ;;
        5) _push_grid toxin_max 0.52 0.54 0.56 0.57 0.59 ;;
        6) _push_grid toxin_heavy 0.53 0.54 0.56 0.57 0.59 ;;
        *) for f in 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90; do
             raw+=("toxin_heavy $f"); done ;;
      esac
      ;;
    # C：新删人法 — decorr（压 UAS3-UMMA 相关）
    laneC|C)
      case "$wave" in
        1) _push_grid decorr_as_umma 0.35 0.40 0.45 0.50 0.55 ;;
        2) _push_grid decorr_as_umma 0.30 0.38 0.42 0.48 0.60 ;;
        3) _push_grid decorr_as_umma 0.32 0.36 0.44 0.52 0.65 ;;
        4) _push_grid random_ctrl 0.35 0.40 0.45 0.50 0.55 ;;
        5) _push_grid strata_age_sex 0.35 0.40 0.45 0.50 0.55 ;;
        6) _push_grid decorr_as_umma 0.70 0.75 0.80 0.85 ;;
        7) _push_grid random_ctrl 0.30 0.38 0.42 0.48 0.60 ;;
        8) _push_grid strata_age_sex 0.30 0.38 0.42 0.48 0.60 ;;
        *) for f in 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.55 0.58 0.62 0.68; do
             raw+=("decorr_as_umma $f"); done ;;
      esac
      ;;
    # D：新删人法 — 随机对照
    laneD|D)
      case "$wave" in
        1) _push_grid random_ctrl 0.35 0.40 0.45 0.50 0.55 ;;
        2) _push_grid random_ctrl 0.30 0.38 0.42 0.48 0.60 ;;
        3) _push_grid random_ctrl 0.32 0.36 0.44 0.52 0.65 ;;
        4) _push_grid decorr_as_umma 0.35 0.40 0.45 0.50 0.55 ;;
        5) _push_grid strata_age_sex 0.35 0.40 0.45 0.50 0.55 ;;
        6) _push_grid random_ctrl 0.70 0.75 0.80 0.85 ;;
        7) _push_grid decorr_as_umma 0.30 0.38 0.42 0.48 0.60 ;;
        8) _push_grid strata_age_sex 0.30 0.38 0.42 0.48 0.60 ;;
        *) for f in 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.55 0.58 0.62 0.68; do
             raw+=("random_ctrl $f"); done ;;
      esac
      ;;
    # E：新删人法 — 年龄×性别分层
    laneE|E)
      case "$wave" in
        1) _push_grid strata_age_sex 0.35 0.40 0.45 0.50 0.55 ;;
        2) _push_grid strata_age_sex 0.30 0.38 0.42 0.48 0.60 ;;
        3) _push_grid strata_age_sex 0.32 0.36 0.44 0.52 0.65 ;;
        4) _push_grid decorr_as_umma 0.35 0.40 0.45 0.50 0.55 ;;
        5) _push_grid random_ctrl 0.35 0.40 0.45 0.50 0.55 ;;
        6) _push_grid strata_age_sex 0.70 0.75 0.80 0.85 ;;
        7) _push_grid decorr_as_umma 0.30 0.38 0.42 0.48 0.60 ;;
        8) _push_grid random_ctrl 0.30 0.38 0.42 0.48 0.60 ;;
        *) for f in 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.55 0.58 0.62 0.68; do
             raw+=("strata_age_sex $f"); done ;;
      esac
      ;;
    # F：三种新法交叉
    laneF|F)
      case "$wave" in
        1) _push_grid decorr_as_umma 0.38 0.42 0.48 0.52 0.58 ;;
        2) _push_grid random_ctrl 0.38 0.42 0.48 0.52 0.58 ;;
        3) _push_grid strata_age_sex 0.38 0.42 0.48 0.52 0.58 ;;
        4) _push_grid decorr_as_umma 0.30 0.34 0.46 0.55 0.65 ;;
        5) _push_grid random_ctrl 0.30 0.34 0.46 0.55 0.65 ;;
        6) _push_grid strata_age_sex 0.30 0.34 0.46 0.55 0.65 ;;
        7) _push_grid decorr_as_umma 0.70 0.75 0.80 ;;
        8) _push_grid random_ctrl 0.70 0.75 0.80 ;;
        *) for f in 0.30 0.34 0.38 0.42 0.46 0.50 0.54 0.58 0.62 0.66 0.70 0.75; do
             raw+=("decorr_as_umma $f"); done ;;
      esac
      ;;
    *) echo "unknown lane $lane" >&2; return 1 ;;
  esac

  local item
  for item in "${raw[@]}"; do
    if [[ -f "$tried" ]] && grep -Fxq "$item" "$tried" 2>/dev/null; then
      continue
    fi
    printf '%s\n' "$item"
  done
}
