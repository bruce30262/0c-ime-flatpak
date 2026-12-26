#!/usr/bin/env bash
# Sourced by the Flatpak build from the repository root with config.sh, tmp and src set.
# Share one timestamp across AppStream and the upstream man pages.
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(date +%s)}"

fetch() {
    local url=$1 hash=$2 path=".cache/${1##*/}"
    if [[ ! -f $path ]] || ! echo "$hash  $path" | sha256sum --check --status; then
        curl --disable --silent --show-error --fail --location --retry 3 --proto '=https' --proto-redir '=https' "$url" -o "$tmp/download"
        echo "$hash  $tmp/download" | sha256sum --check
        mv "$tmp/download" "$path"
    fi
    tar -xf "$path" -C "$src"
}
base=https://github.com/0c-biggo/0c-ime/releases/download/v$version
fetch "$base/0c-ime-$version.tar.xz" 65a5dd5632d6e9b18c6b41c1b951c20d822ef7ca5b46c73877230abed5e447a4
fetch "$base/0c-ime-models-$version.tar.xz" 3d3725450ea56b8e35f6ea3df220cd39da9d957a9e8925da9d874f4288f27018
fetch https://dl.google.com/go/go1.26.12.linux-amd64.tar.gz 625e6b3f7170876645a980a9c5813c1bba8b3182ba2d06f002b8dcbb599b9f1f
fetch "https://s3.biggo.com/0c-releases/releases/$upstream_version/$gui_archive.tar.gz" bc656199acf69449b02f4f99b7ad63c19a6dd63a41cb1026d1c266365d4b2e77
mv "$src/0c-ime-$version" "$src/upstream"
(
    cd "$src/upstream"
    export PATH="$src/go/bin:$PATH" GOTOOLCHAIN=local GOWORK=off GOENV=off GOFLAGS=-modcacherw GOMODCACHE="$tmp/gomod"
    cp go.sum "$tmp/go.sum"
    go mod vendor
    go mod verify
    cmp go.sum "$tmp/go.sum"
)
