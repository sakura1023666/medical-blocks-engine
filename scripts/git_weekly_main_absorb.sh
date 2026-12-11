#!/usr/bin/env bash
# Weekly main absorb (Monday): snapshot curated engine worktree onto main + push.
# Does NOT checkout/stash; never force-pushes. Nightly stays on branch nightly.
set -euo pipefail

export TZ="${TZ:-Asia/Shanghai}"
export PATH="/root/.local/bin:/usr/local/bin:/usr/bin:/bin:${PATH:-}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="${REPO_ROOT}/logs/git_main_weekly"
mkdir -p "${LOG_DIR}"
DAY="$(date +%F)"
STAMP="$(date '+%F %H:%M')"
LOG_FILE="${LOG_DIR}/${DAY}.log"
BRANCH="main"

log() { printf '%s %s\n' "$(date '+%F %T')" "$*" | tee -a "${LOG_FILE}"; }

_secret_paths_from() {
  grep -E '(^|/)\.env($|\.)|(^|/)engine\.env$|(^|/)id_rsa($|\.)|(^|/)credentials\.json$|(^|/)secrets?\.ya?ml$|(^|/)[^/]*(private|secret|id_rsa)[^/]*\.pem$' \
    | grep -Ev '(^|/)\.venv(_[^/]*)?(/|$)|(^|/)venv(/|$)|/site-packages/|(^|/)node_modules(/|$)|/certifi/cacert\.pem$' \
    || true
}

# Engine paths only — never absorb study dumps / host mirrors / root literature blobs
_ENGINE_PATHS=(
  .gitignore
  .cursor
  Blocks
  R
  configs
  run
  python
  docs
  tests
  scripts
  reports
  Decisiontree
  adversarial_lit_reading
  _archive_oneoff
  .superpowers
)

cd "${REPO_ROOT}"

if [[ ! -d .git ]]; then
  log "ERROR: not a git repo: ${REPO_ROOT}"
  exit 1
fi

if [[ -d .git/rebase-merge || -d .git/rebase-apply || -f .git/MERGE_HEAD ]]; then
  log "ERROR: rebase/merge in progress; aborting"
  exit 1
fi

start_branch="$(git branch --show-current 2>/dev/null || true)"

if ! git remote get-url origin >/dev/null 2>&1; then
  log "ERROR: no origin remote; skip"
  exit 1
fi

if ! git fetch origin 2>>"${LOG_FILE}"; then
  log "ERROR: git fetch origin failed"
  exit 1
fi

if git show-ref --verify --quiet "refs/remotes/origin/${BRANCH}"; then
  parent="$(git rev-parse "refs/remotes/origin/${BRANCH}")"
elif git show-ref --verify --quiet "refs/heads/${BRANCH}"; then
  parent="$(git rev-parse "refs/heads/${BRANCH}")"
else
  log "ERROR: no ${BRANCH} ref"
  exit 1
fi

# Stage curated engine tree relative to origin/main tip
git reset HEAD -- >/dev/null 2>&1 || true
git read-tree "${parent}"
for p in "${_ENGINE_PATHS[@]}"; do
  if [[ -e "${p}" ]]; then
    git add -- "${p}" 2>>"${LOG_FILE}" || true
  fi
done
# Also pick up tracked deletions/modifications under those paths
git add -u -- "${_ENGINE_PATHS[@]}" 2>>"${LOG_FILE}" || true

# Safety: never leave junk staged even if gitignore regresses
junk="$(git diff --cached --name-only | grep -E '^(02block_result/|\.tmp_preview/|192\.168\.|333/|workspace/)' || true)"
if [[ -n "${junk}" ]]; then
  log "WARN: unstaging junk paths"
  while IFS= read -r f; do
    [[ -n "${f}" ]] || continue
    git reset HEAD -- "${f}" >/dev/null 2>&1 || true
  done <<< "${junk}"
fi

secret_hits="$(git diff --cached --name-only | _secret_paths_from)"
if [[ -n "${secret_hits}" ]]; then
  log "ERROR: refusing absorb; secret-like paths staged:"
  log "${secret_hits}"
  git reset HEAD -- >/dev/null 2>&1 || true
  exit 1
fi

if git diff --cached --quiet; then
  log "skip: main already matches curated engine worktree (${parent:0:7})"
  git reset HEAD -- >/dev/null 2>&1 || true
  exit 0
fi

tree="$(git write-tree)"
# If tree identical to parent tree, nothing to push
parent_tree="$(git rev-parse "${parent}^{tree}")"
if [[ "${tree}" == "${parent_tree}" ]]; then
  log "skip: tree identical to origin/${BRANCH}"
  git reset HEAD -- >/dev/null 2>&1 || true
  exit 0
fi

export GIT_AUTHOR_NAME="${GIT_AUTHOR_NAME:-01Block}"
export GIT_AUTHOR_EMAIL="${GIT_AUTHOR_EMAIL:-01block@users.noreply.github.com}"
export GIT_COMMITTER_NAME="${GIT_COMMITTER_NAME:-$GIT_AUTHOR_NAME}"
export GIT_COMMITTER_EMAIL="${GIT_COMMITTER_EMAIL:-$GIT_AUTHOR_EMAIL}"

msg="weekly: absorb engine workspace ${STAMP} (auto)"
commit="$(git commit-tree "${tree}" -p "${parent}" -m "${msg}")"
git update-ref "refs/heads/${BRANCH}" "${commit}"
git push origin "refs/heads/${BRANCH}:refs/heads/${BRANCH}" >>"${LOG_FILE}" 2>&1

git reset HEAD -- >/dev/null 2>&1 || true

if [[ -n "${start_branch}" && "${start_branch}" != "$(git branch --show-current 2>/dev/null || true)" ]]; then
  git checkout "${start_branch}" >/dev/null 2>&1 || true
fi

nfiles="$(git diff-tree --no-commit-id --name-only -r "${commit}" | wc -l | tr -d ' ')"
log "OK: pushed ${BRANCH} (${commit:0:7}) files=${nfiles}"
exit 0
