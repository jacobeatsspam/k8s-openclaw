#!/usr/bin/env bash
set -euo pipefail

root=$(git rev-parse --show-toplevel)
repo=$(mktemp -d)
trap 'rm -rf "$repo"' EXIT
export GITHUB_REPOSITORY_OWNER=example GITHUB_REPOSITORY=example/test
git init -q -b main "$repo"
cd "$repo"
git config user.name test
git config user.email test@example.invalid
cp -r "$root/helm" .
git add helm
git commit -qm chart

# First publication creates the package and index on an empty Pages branch.
bash "$root/.github/scripts/prepare-chart.sh"
package=$(basename gh-pages/*.tgz)
test -f "gh-pages/$package"
grep -Fq "https://example.github.io/test/$package" gh-pages/index.yaml
git -C gh-pages add .
git -C gh-pages commit -qm publish
git update-ref refs/remotes/origin/gh-pages "$(git -C gh-pages rev-parse HEAD)"
git worktree remove gh-pages

# A retry leaves the published bytes and index alone.
bash "$root/.github/scripts/prepare-chart.sh"
test -z "$(git -C gh-pages status --porcelain)"
git worktree remove gh-pages

# A changed chart cannot reuse the published version.
echo '# Changed chart' >> helm/values.yaml
if bash "$root/.github/scripts/prepare-chart.sh" > check.log 2>&1; then
  echo 'Expected a chart version collision' >&2
  exit 1
fi
grep -Fq 'Bump the chart version' check.log
