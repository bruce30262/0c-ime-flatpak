#!/usr/bin/env bash
# Export an unsigned staging commit before creating either bundle or signing it.
set -euo pipefail
source "$(dirname "$0")/../config.sh"
repo=${1:?expected staging repository}
build=${2:?expected build directory}
ref=runtime/$id/$arch/$branch
flatpak build-export --runtime --no-update-summary --files=files "$repo" "$build" "$branch"
store=(ostree --repo="$repo")
commit=$("${store[@]}" rev-parse "$ref")
keys=$("${store[@]}" show --list-metadata-keys "$commit")

# Flatpak uses [Extra Data] to resolve the extension's GNOME runtime. Some
# exporters also write an empty download list. The client skips that list,
# but the system helper then expects a separate <commit>.commitmeta file.
# Keep the file tree and all other metadata (including the ref bindings).
if grep -Fxq xa.extra-data-sources <<<"$keys"; then
    args=()
    while IFS= read -r key; do
        value=$("${store[@]}" show --no-byteswap --print-metadata-key="$key" "$commit")
        if [[ $key == xa.extra-data-sources ]]; then
            [[ $value == '@a(ayttays) []' ]] || { echo 'Unexpected extra downloads' >&2; exit 1; }
        else
            args+=("--add-metadata=$key=$value")
        fi
    done <<<"$keys"
    # The original bindings are in args already. Do not add a second set.
    "${store[@]}" commit --branch="$ref" --tree="ref=$commit" --parent=none \
        --no-bindings --subject="Export $id" "${args[@]}"
fi
flatpak build-update-repo --no-update-appstream "$repo"
