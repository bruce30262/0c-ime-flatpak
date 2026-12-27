#!/usr/bin/env bash
# Publish only a newer stable upstream release. Use --current for the first tag.
set -euo pipefail
cd "$(dirname "$0")"
current=false
dry_run=false
for arg in "$@"; do
    case "$arg" in
        --current) current=true ;;
        --dry-run) dry_run=true ;;
        *) echo "Usage: ./release.sh [--current] [--dry-run]" >&2; exit 2 ;;
    esac
done
die() { echo "$*" >&2; exit 1; }

if $current; then
    version=$(sed -n 's/^version=//p' config.sh)
    [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9]+)?$ ]] || die "Invalid config version"
else
    version=$(python3 scripts/update-version.py --latest)
    if [[ -z $version ]]; then
        echo "No newer upstream release."
        exit 0
    fi
fi
tag=v$version
echo "Release target: $tag"
if $dry_run; then
    echo "Dry run only. No files or refs changed."
    exit 0
fi
[[ $(git branch --show-current) == main ]] || die "Switch to main first."
status=$(git status --porcelain)
[[ -z $status ]] || die "Commit or stash pending changes first."
refs=$(git ls-remote --refs origin refs/heads/main "refs/tags/$tag")
[[ $(git rev-parse HEAD) == "$(awk '$2=="refs/heads/main" {print $1}' <<<"$refs")" ]] ||
    die "Local main must match origin/main."
if git show-ref --verify --quiet "refs/tags/$tag" || grep -q 'refs/tags/' <<<"$refs"; then
    die "$tag already exists. Check its Release workflow."
fi

if ! $current; then
    python3 scripts/update-version.py "$version"
    git diff --check -- config.sh
    git commit --only -m "Update 0c-ime to $version" -- config.sh
fi
git tag "$tag" HEAD
if ! git push --atomic origin HEAD:refs/heads/main "refs/tags/$tag"; then
    echo "Check origin and retry with git push --atomic origin HEAD:refs/heads/main refs/tags/$tag" >&2
    exit 1
fi
echo "Pushed $tag. Check the Release workflow for build and publication status."
