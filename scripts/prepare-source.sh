#!/usr/bin/env bash
# Sourced by the Flatpak build from the repository root with config.sh, tmp and src set.
# Use the same timestamp for the catalog and package notices.
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(date +%s)}"

fetch() {
    local url=$1 hash=$2 path=".cache/${1##*/}"
    if [[ ! -f $path ]] || ! echo "$hash  $path" | sha256sum --check --status; then
        echo "Downloading ${url##*/}"
        curl --disable --connect-timeout 20 --max-time 600 --silent --show-error --fail --location --retry 3 --proto '=https' --proto-redir '=https' "$url" -o "$tmp/download"
        echo "$hash  $tmp/download" | sha256sum --check
        mv "$tmp/download" "$path"
    fi
    tar -xf "$path" -C "$src"
}
base=https://github.com/0c-biggo/0c-ime/releases/download/v$version
fetch "$base/0c-ime-$version.tar.xz" "$source_sha256"
fetch "$base/0c-ime-models-$version.tar.xz" "$models_sha256"
fetch "https://dl.google.com/go/go$go_version.linux-amd64.tar.gz" "$go_sha256"
mv "$src/0c-ime-$version" "$src/upstream"
(
    cd "$src/upstream"
    export XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
    export PATH="$src/go/bin:$PATH" GOTOOLCHAIN=local GOWORK=off GOENV=off GOFLAGS=-modcacherw GOMODCACHE="$tmp/gomod"
    cp go.sum "$tmp/go.sum"
    go mod vendor
    go mod verify
    cmp go.sum "$tmp/go.sum"
)
