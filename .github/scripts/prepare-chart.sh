#!/usr/bin/env bash
set -euo pipefail

# Work against a local copy. Only the release job pushes it.
if git show-ref --verify --quiet refs/remotes/origin/gh-pages; then
  git worktree add --detach gh-pages origin/gh-pages
else
  git worktree add --orphan -b gh-pages gh-pages
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
helm package helm --destination "$tmp"
packages=("$tmp"/*.tgz)
package=${packages[0]##*/}
if [[ -f "gh-pages/$package" ]]; then
  # Helm archives include timestamps. Compare the files inside them.
  mkdir "$tmp/current" "$tmp/published"
  tar -xmzf "$tmp/$package" -C "$tmp/current"
  tar -xmzf "gh-pages/$package" -C "$tmp/published"
  if ! diff -qr "$tmp/current" "$tmp/published"; then
    echo "::error file=helm/Chart.yaml::$package already exists with different contents. Bump the chart version."
    exit 1
  fi
  echo "$package is already published with the same contents."
  exit 0
fi

mv "$tmp/$package" gh-pages/
url="https://${GITHUB_REPOSITORY_OWNER}.github.io/${GITHUB_REPOSITORY#*/}"
if [[ -f gh-pages/index.yaml ]]; then
  helm repo index gh-pages --url "$url" --merge gh-pages/index.yaml
else
  helm repo index gh-pages --url "$url"
fi
