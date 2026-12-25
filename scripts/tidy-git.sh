#!/usr/bin/env bash
# 合併、推完 main 之後的 git 收尾。可以從任何 worktree 執行。
#
#   scripts/tidy-git.sh           # 只列出會做什麼（仍會 fetch）
#   scripts/tidy-git.sh --apply   # 動手
#
# 只做快轉、清掉資料夾已不在的 worktree 登記、刪已併入的 worktree-agent-* 分支；
# 不 stash、reset、restore，不刪 worktree、檔案、遠端分支。
set -euo pipefail

case "${1-}" in
  '') apply= ;;
  --apply) apply=1 ;;
  *) echo "usage: scripts/tidy-git.sh [--apply]" >&2; exit 2 ;;
esac
[ -n "$apply" ] || echo "試跑，不會改動。加 --apply 才動手。"

git fetch --prune --quiet

# The first entry of `worktree list` is the main checkout.
list="$(git worktree list --porcelain)"
main="$(sed -n '1s/^worktree //p' <<<"$list")"

for ref in refs/remotes/origin/main refs/heads/main; do
  if ! git show-ref --verify --quiet "$ref"; then
    echo "找不到 ${ref#refs/*/}（要有 origin/main 和本機 main），什麼都沒做。" >&2
    exit 1
  fi
done

echo "== 主 checkout：$main"
skip=
if [ "$(git -C "$main" symbolic-ref --quiet --short HEAD || true)" != main ]; then
  skip="不在 main"
elif [ -n "$(git -C "$main" status --porcelain --untracked-files=no)" ]; then
  skip="已追蹤的檔有改動"
elif ! git -C "$main" merge-base --is-ancestor main origin/main; then
  skip="main 有 origin/main 沒有的 commit，不能快轉"
fi
behind="$(git -C "$main" rev-list --count main..origin/main)"
if [ -n "$skip" ]; then
  echo "跳過快轉（落後 $behind 個 commit）：$skip"
elif [ "$behind" = 0 ]; then
  echo "已是最新"
elif [ -z "$apply" ]; then
  echo "會快轉 $behind 個 commit"
elif git -C "$main" merge --ff-only --no-overwrite-ignore --quiet origin/main; then
  echo "已快轉 $behind 個 commit"
else
  echo "跳過快轉：git 拒絕（原因在上面）"
fi

echo "== 資料夾已不在的 worktree 登記"
if [ -n "$apply" ]; then
  git worktree prune --verbose
else
  git worktree prune --dry-run --verbose
fi

# Branches some worktree holds; a prunable entry no longer counts.
used="$(git worktree list --porcelain | awk '
  /^worktree / { b = "" }
  /^branch / { b = substr($2, 12) }
  /^prunable/ { b = "" }
  /^$/ { if (b != "") print b; b = "" }
  END { if (b != "") print b }')"

echo "== 已併入 origin/main 的本機分支"
others=
while read -r branch; do
  case "$branch" in
    main | '') ;;
    worktree-agent-*)
      if grep -qxF -- "$branch" <<<"$used"; then
        echo "保留（worktree 使用中）：$branch"
      elif [ -z "$apply" ]; then
        echo "會刪除：$branch"
      else
        # -D: merged into origin/main was checked above, while -d would
        # compare with whatever this worktree has checked out.
        git -C "$main" branch -D "$branch" || echo "刪不掉：$branch"
      fi
      ;;
    *) others="$others  $branch"$'\n' ;;
  esac
done <<<"$(git for-each-ref --merged=origin/main --format='%(refname:short)' refs/heads)"
if [ -n "$others" ]; then
  echo "其他已併入的分支（只列出，不刪）："
  printf '%s' "$others"
fi

echo "== 主 checkout 沒追蹤的檔（不刪）"
git -C "$main" -c core.quotePath=false ls-files --others --exclude-standard | sed 's/^/  /'

echo "== 各 worktree 的髒檔數（不清）"
sed -n 's/^worktree //p' <<<"$list" | while read -r tree; do
  [ -d "$tree" ] || continue
  dirty="$(git -C "$tree" status --porcelain | wc -l | tr -d ' ')"
  echo "  $dirty 個  $tree"
done
