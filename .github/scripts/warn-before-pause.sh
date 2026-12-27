#!/usr/bin/env bash
# GitHub turns off scheduled workflows in a public repository after 60 days
# without activity. This opens an issue for the owner once the default branch has
# been quiet for WARN_DAYS, so the daily check doesn't stop unnoticed.
#
# Needs: GH_TOKEN
set -euo pipefail

repo=$GITHUB_REPOSITORY
warn_days=${WARN_DAYS:-45}
title='The daily FNIRSI check is about to be paused'

last=$(gh api "repos/$repo/commits?per_page=1" --jq '.[0].commit.committer.date')
last_s=$(date -d "$last" +%s)
quiet=$(( ($(date +%s) - last_s) / 86400 ))
echo "The last commit was $quiet days ago."
if [ "$quiet" -lt "$warn_days" ]; then exit 0; fi

# One warning per quiet spell, even if it has been closed. It expires, because
# enabling a paused workflow again makes no commit.
since=$(date -u -d "@$(($(date +%s) - warn_days * 86400))" +%Y-%m-%dT%H:%M:%SZ)
if [[ $last > $since ]]; then since=$last; fi
warned=$(gh issue list --repo "$repo" --state all --limit 200 --json number,title,author,createdAt \
           --jq "map(select(.title == \"$title\" and .author.is_bot and .createdAt > \"$since\"))[0].number // empty")
if [ -n "$warned" ]; then echo "Issue #$warned already says so."; exit 0; fi

if [ "$quiet" -lt 60 ]; then
  stops="around **$(date -u -d "@$((last_s + 60 * 86400))" +%Y-%m-%d)**"
else
  stops='at any time'
fi
url=$(gh issue create --repo "$repo" --title "$title" --body-file - <<BODY
Nothing has been committed here for $quiet days. GitHub turns off scheduled workflows in public repositories after 60 days without activity, so the [Watch FNIRSI workflow]($GITHUB_SERVER_URL/$repo/actions/workflows/watch-fnirsi.yml) could stop $stops. New FNIRSI releases would then go unnoticed.

- **Before then:** merge any change into the default branch, such as a waiting Dependabot update.
- **If it has already stopped:** open the workflow's page, linked above, and click **Enable workflow**.

You can close this issue once that's done.
BODY
)
gh api --silent --method POST "repos/$repo/issues/${url##*/}/assignees" -f "assignees[]=$GITHUB_REPOSITORY_OWNER"
echo "Opened $url"
