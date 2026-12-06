#!/usr/bin/env bash
# Check all git remotes in parallel, then fetch the reachable ones in a single
# parallel `git fetch --multiple -j N` call. Unreachable remotes are skipped.
# Usage: git-fetch-online.sh   (TIMEOUT=seconds per check, default 10; JOBS=N, default: one per remote)
set -u

TIMEOUT="${TIMEOUT:-2}"
export GIT_TERMINAL_PROMPT=0   # never hang on a password prompt
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh} -o BatchMode=yes -o ConnectTimeout=$TIMEOUT"

git rev-parse --git-dir >/dev/null 2>&1 || { echo "Not a git repository." >&2; exit 1; }

# Probe every remote at once; each online one prints its name.
online=()
while IFS= read -r r; do online+=("$r"); done < <(
  for r in $(git remote); do
    { if timeout "$TIMEOUT" git ls-remote --heads "$r" >/dev/null 2>&1; then
        echo "$r"
      else
        echo "==> $r: offline, skipping" >&2
      fi; } &
  done
  wait
)

if [ ${#online[@]} -eq 0 ]; then
  echo "No reachable remotes." >&2
  exit 1
fi

cmd=(git fetch --prune --multiple --jobs="${JOBS:-${#online[@]}}" "${online[@]}")
echo "==> ${cmd[*]}"
"${cmd[@]}"
git pull
