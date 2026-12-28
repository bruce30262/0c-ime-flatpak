#!/usr/bin/env bash
# The last numeric component belongs to this package, even for upstream X.Y.Z-N.
set -euo pipefail
cd "$(dirname "$0")"
die() { echo "$*" >&2; exit 1; }
mode=latest
dry_run=false
for arg in "$@"; do
    case "$arg" in
        --current|--rebuild)
            [[ $mode == latest ]] || die "Choose one release mode."
            mode=${arg#--} ;;
        --dry-run) dry_run=true ;;
        *) die "Usage: ./release.sh [--current | --rebuild] [--dry-run]" ;;
    esac
done

source ./config.sh
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9]+)?$ ]] || die "Invalid config version"
[[ $pkgrel =~ ^[1-9][0-9]*$ ]] || die "Invalid pkgrel"
case "$mode" in
    latest)
        version=$(python3 scripts/update-version.py --latest)
        if [[ -z $version ]]; then
            echo "No newer upstream release."
            exit 0
        fi
        pkgrel=1 ;;
    rebuild)
        pkgrel=$((pkgrel + 1))
        (( pkgrel > 1 )) || die "Invalid rebuild number" ;;
esac
tag=v$version-$pkgrel
[[ $(git branch --show-current) == main ]] || die "Switch to main first."
status=$(git status --porcelain)
[[ -z $status ]] || die "Commit or stash pending changes first."
pattern="v$version-*"
refs=$(git ls-remote --refs origin refs/heads/main "refs/tags/v$version" "refs/tags/$pattern")
[[ $(git rev-parse HEAD) == "$(awk '$2=="refs/heads/main" {print $1}' <<<"$refs")" ]] ||
    die "Local main must match origin/main."
# Plain pre-migration tags already represent revision 1. A suffixed
# upstream version can also be another release's package tag.
if [[ $pkgrel == 1 && $version != *-* ]] && grep -Fxq "refs/tags/v$version" <<<"$(cut -f2 <<<"$refs")"; then
    die "v$version already represents revision 1. Use --rebuild."
fi
if git show-ref --verify --quiet "refs/tags/$tag" || grep -Fxq "refs/tags/$tag" <<<"$(cut -f2 <<<"$refs")"; then
    die "$tag already exists. Check its Release workflow."
fi
# A higher revision can exist locally or remotely after a manual tag.
latest=$({ git tag --list "$pattern"; cut -f2 <<<"$refs"; } |
    sed 's|^refs/tags/||' | while read -r ref; do
        if [[ $ref == v"$version"-* && ${ref#"v$version-"} =~ ^[0-9]+$ ]]; then
            echo "$ref"
        fi
    done | sort -V | tail -1)
printf '%s\n' "$latest" "$tag" | sort -VC || die "Found a newer package tag: $latest"

echo "Release target: $tag"
if $dry_run; then
    echo "Dry run only. No files or refs changed."
    exit 0
fi

case "$mode" in
    latest) python3 scripts/update-version.py "$version" ;;
    rebuild) sed -i "s/^pkgrel=.*/pkgrel=$pkgrel/" config.sh ;;
esac
if [[ $mode != current ]]; then
    git diff --check -- config.sh
    git commit --only -m "Prepare Flatpak $tag" -- config.sh
fi
git tag "$tag" HEAD
if ! git push --atomic origin HEAD:refs/heads/main "refs/tags/$tag"; then
    echo "Check origin and retry with git push --atomic origin HEAD:refs/heads/main refs/tags/$tag" >&2
    exit 1
fi
echo "Pushed $tag. Check the Release workflow for build and publication status."
