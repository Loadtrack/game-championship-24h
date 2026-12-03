#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$(realpath "$0")")/.."
project_dir=$(pwd -P)
if [[ ! -d .git || "$(git rev-parse --show-toplevel)" != "$project_dir" ]]; then
    echo "Expected the championship Git repository." >&2
    exit 1
fi

exec 9>.git/championship-sync.lock
flock -n 9 || exit 0

if [[ "$(git branch --show-current)" != main ]]; then
    echo "Auto-sync waits for branch main."
    exit 0
fi
for operation in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do
    if [[ -e "$(git rev-parse --git-path "$operation")" ]]; then
        echo "Auto-sync waits for the current Git operation to finish."
        exit 0
    fi
done

export TZ=Asia/Omsk GIT_TERMINAL_PROMPT=0 GH_PROMPT_DISABLED=1
git add --all -- .
mapfile -d '' -t changed < <(git diff --cached --name-only -z)
if (( ${#changed[@]} > 0 )); then
    first_path=${changed[0]}
    first_path=${first_path//$'\n'/ }
    subject="Автоснимок — ${first_path:0:90}"
    if (( ${#changed[@]} > 1 )); then
        subject+=" и ещё $((${#changed[@]} - 1))"
    fi
    git commit -m "$subject"
fi

head=$(git rev-parse HEAD)
if [[ "$head" == "$(git rev-parse --quiet --verify refs/remotes/origin/main)" ]]; then
    exit 0
fi

repository=Loadtrack/game-championship-24h
push_url=$(git remote get-url --push --all origin)
if [[ "$push_url" != "https://github.com/$repository.git" ]]; then
    echo "Unexpected championship GitHub remote." >&2
    exit 1
fi
if [[ "$(gh api "repos/$repository" --jq .private)" != true ]]; then
    echo "The championship GitHub repository must be private." >&2
    exit 1
fi

git -c credential.helper= -c "credential.helper=!/usr/bin/gh auth git-credential" \
    push --set-upstream origin HEAD:refs/heads/main
