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
        1) _push_grid toxin_max 0.55 0.60 0.65 0.70 0.75 ;;
        2) _push_grid toxin_max 0.50 0.58 0.62 0.68 0.78 ;;
        3) _push_grid toxin_max 0.80 0.82 0.85 0.88 0.90 ;;
        4) _push_grid age_heavy 0.55 0.60 0.65 0.70 0.75 ;;
        5) _push_grid toxin_max 0.45 0.52 0.72; _push_grid age_heavy 0.80 0.85 ;;
        *) for f in 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92; do
             raw+=("toxin_max $f"); done ;;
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
    # C 重启：专攻 toxin_max 细网格（A 已证明可过 corr+Model2）
    laneC|C)
      case "$wave" in
        1) _push_grid toxin_max 0.53 0.54 0.56 0.57 0.59 ;;
        2) _push_grid toxin_max 0.61 0.63 0.64 0.66 0.67 ;;
        3) _push_grid toxin_max 0.69 0.71 0.73 0.74 0.76 ;;
        4) _push_grid toxin_heavy 0.53 0.54 0.56 0.57 0.59 ;;
        5) _push_grid toxin_heavy 0.61 0.63 0.64 0.66 0.67 ;;
        6) _push_grid toxin_max 0.47 0.49 0.51; _push_grid toxin_heavy 0.69 0.71 ;;
        7) _push_grid balanced 0.55 0.60 0.65 0.70 0.75 ;;
        8) _push_grid toxin_mid 0.55 0.60 0.65 0.70 0.75 ;;
        *) for f in 0.47 0.49 0.51 0.53 0.54 0.56 0.57 0.59 0.61 0.63 0.64 0.66 0.67 0.69 0.71 0.73 0.74 0.76 0.79 0.81 0.83 0.87; do
             raw+=("toxin_max $f"); done ;;
      esac
      ;;
    # D 重启：toxin_heavy + toxin_max 交叉 + balanced
    laneD|D)
      case "$wave" in
        1) _push_grid toxin_heavy 0.53 0.54 0.56 0.57 0.59 ;;
        2) _push_grid toxin_max 0.53 0.54 0.56 0.57 0.59 ;;
        3) _push_grid toxin_heavy 0.61 0.63 0.64 0.66 0.67 ;;
        4) _push_grid toxin_max 0.61 0.63 0.64 0.66 0.67 ;;
        5) _push_grid balanced 0.50 0.55 0.58 0.62 0.68 ;;
        6) _push_grid toxin_mid 0.50 0.55 0.58 0.62 0.68 ;;
        7) _push_grid age_heavy 0.52 0.54 0.56 0.58 0.62 ;;
        8) _push_grid sex_toxin 0.53 0.55 0.57 0.59 0.61 ;;
        *) for f in 0.47 0.49 0.51 0.53 0.54 0.56 0.57 0.59 0.61 0.63 0.64 0.66 0.67 0.69 0.71 0.73 0.74 0.76 0.79 0.81; do
             raw+=("toxin_heavy $f"); done ;;
      esac
      ;;
    # E：全权重 × 近 0.55 密集（新路）
    laneE|E)
      case "$wave" in
        1) _push_grid toxin_max 0.545 0.555 0.565 0.575 0.585 ;;
        2) _push_grid toxin_heavy 0.545 0.555 0.565 0.575 0.585 ;;
        3) _push_grid balanced 0.545 0.555 0.565 0.575 0.585 ;;
        4) _push_grid toxin_mid 0.545 0.555 0.565 0.575 0.585 ;;
        5) _push_grid toxin_max 0.605 0.615 0.625 0.635 0.645 ;;
        6) _push_grid toxin_heavy 0.605 0.615 0.625 0.635 0.645 ;;
        7) _push_grid age_heavy 0.55 0.57 0.59 0.61 0.63 ;;
        8) _push_grid sex_toxin 0.54 0.56 0.58 0.60 0.62 ;;
        *) for f in 0.505 0.515 0.525 0.535 0.545 0.555 0.565 0.575 0.585 0.595 0.605 0.615 0.625 0.655 0.675 0.695; do
             raw+=("toxin_max $f"); done ;;
      esac
      ;;
    # F：互补奇数 frac + 多权重
    laneF|F)
      case "$wave" in
        1) _push_grid toxin_max 0.505 0.515 0.525 0.535 0.548 ;;
        2) _push_grid toxin_heavy 0.505 0.515 0.525 0.535 0.548 ;;
        3) _push_grid toxin_max 0.655 0.665 0.675 0.685 0.695 ;;
        4) _push_grid toxin_heavy 0.655 0.665 0.675 0.685 0.695 ;;
        5) _push_grid balanced 0.52 0.54 0.56 0.58 0.62 ;;
        6) _push_grid toxin_mid 0.52 0.54 0.56 0.58 0.62 ;;
        7) _push_grid sex_heavy 0.55 0.58 0.60 0.65 0.70 ;;
        8) _push_grid age_toxin 0.55 0.58 0.60 0.65 0.70 ;;
        *) for f in 0.505 0.515 0.525 0.535 0.548 0.558 0.568 0.578 0.588 0.598 0.608 0.618 0.628 0.638 0.648 0.658; do
             raw+=("toxin_heavy $f"); done ;;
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
