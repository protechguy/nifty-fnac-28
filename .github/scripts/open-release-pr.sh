#!/usr/bin/env bash
# Commits what tools/Import-Release.ps1 added, pushes it to $BRANCH and opens a
# pull request against the branch this workflow ran on.
#
# Usage: open-release-pr.sh <folder with body.md and result.json>
# Outputs: pushed (the branch), url (the pull request, empty if refused)
set -euo pipefail

out=$1
base=$GITHUB_REF_NAME
title=$(jq -r .Title "$out/result.json")
draft=$(jq -r .Draft "$out/result.json")

gh auth setup-git

# If the branch exists, an earlier run pushed it but couldn't open the pull
# request. Someone may have added to it since, so never push over it.
if [ -z "$(git ls-remote --heads "$GITHUB_SERVER_URL/$GITHUB_REPOSITORY" "$BRANCH")" ]; then
  git switch --create "$BRANCH"
  git add --all
  git -c user.name='github-actions[bot]' \
      -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
      commit --quiet --message "$title"
  git push "$GITHUB_SERVER_URL/$GITHUB_REPOSITORY" "HEAD:refs/heads/$BRANCH"
fi
echo "pushed=$BRANCH" >> "$GITHUB_OUTPUT"

# An older prepared pull request that this one contains.
older=$(gh pr list --repo "$GITHUB_REPOSITORY" --state open --base "$base" --json number,headRefName,isCrossRepository \
          --jq ".[] | select((.isCrossRepository | not) and (.headRefName | startswith(\"fnirsi/\")) and .headRefName != \"$BRANCH\") | \"- #\\(.number)\"")
if [ -n "$older" ]; then
  printf '\n## Replaces\n\nThis starts again from `%s` and includes the changes in:\n\n%s\n' "$base" "$older" >> "$out/body.md"
fi

args=(--repo "$GITHUB_REPOSITORY" --base "$base" --head "$BRANCH" --title "$title" --body-file "$out/body.md")
if [ "$draft" = "true" ]; then args+=(--draft); fi
url=$(gh pr create "${args[@]}")
echo "url=$url" >> "$GITHUB_OUTPUT"
echo "Opened $url" >> "$GITHUB_STEP_SUMMARY"

# GitHub doesn't start pull_request workflows for pull requests made with the
# workflow token, so start the checksum check directly.
gh workflow run checksums.yml --repo "$GITHUB_REPOSITORY" --ref "$BRANCH" ||
  echo "::warning::Couldn't start the Checksums workflow on $BRANCH."

# Assigning the owner makes GitHub notify them, even if they don't watch this
# repository.
gh api --silent --method POST "repos/$GITHUB_REPOSITORY/issues/${url##*/}/assignees" -f "assignees[]=$GITHUB_REPOSITORY_OWNER" ||
  echo "::warning::Couldn't assign $url to $GITHUB_REPOSITORY_OWNER."
