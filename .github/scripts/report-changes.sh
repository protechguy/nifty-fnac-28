#!/usr/bin/env bash
# Opens the release issue, or updates it if it's already open, and makes sure
# the repository owner hears about it.
#
# Usage: report-changes.sh <report.md>
# Needs: GH_TOKEN, TITLE (the issue's title) and CHANGES_ID (names this exact
# set of changes, from Watch-Fnirsi.ps1)
set -euo pipefail

report=$1
repo=$GITHUB_REPOSITORY
marker="<!-- fnirsi-changes: $CHANGES_ID -->"

# GitHub only notifies people who watch the repository or take part in the
# issue. Assigning the owner covers owners who don't watch their own repository.
assign_owner() {
  gh api --silent --method POST "repos/$repo/issues/$1/assignees" -f "assignees[]=$GITHUB_REPOSITORY_OWNER"
}

# What changed, without the instructions, for the comment below.
summary=$(sed '/^### To update the archive by hand/,$d' "$report")
printf '\nClosing this issue doesn'\''t dismiss the changes. The next daily check reports them again until `main` has the new `tools/fnirsi-watch.json`, from the prepared branch or from step 3 above.\n\n%s\n' "$marker" >> "$report"

# Only an issue this workflow opened, whatever else has the same title.
number=$(gh issue list --repo "$repo" --state open --limit 200 --json number,title,author \
           --jq "map(select(.title == \"$TITLE\" and .author.is_bot))[0].number // empty")

if [ -z "$number" ]; then
  url=$(gh issue create --repo "$repo" --title "$TITLE" --body-file "$report")
  assign_owner "${url##*/}"
  echo "Opened $url"
  exit 0
fi

body=$(gh issue view "$number" --repo "$repo" --json body --jq .body)
if [[ $body != *"$marker"* ]]; then
  # Editing an issue notifies nobody, but a comment does. Comment first: if it
  # fails, the marker isn't saved and the next run tries again.
  assign_owner "$number"
  printf 'FNIRSI'\''s listings changed again. The issue above now covers everything the archive is missing.\n\n%s\n' "$summary" |
    gh issue comment "$number" --repo "$repo" --body-file -
fi
gh issue edit "$number" --repo "$repo" --body-file "$report"
echo "Updated issue #$number."
