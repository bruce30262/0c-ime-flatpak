#!/usr/bin/env bash
# Sign just the tested extension. The input commit and its payload must not change.
set -euo pipefail
[[ $# == 3 ]] || { echo "Usage: $0 SOURCE_REPO EMPTY_SITE BASE_URL/" >&2; exit 2; }
source "$(dirname "$0")/../config.sh"
source_repo=$(realpath "$1")
site=$(realpath -m "$2")
url=$3
key=${FLATPAK_GPG_KEY:?Set the primary key fingerprint}
: "${GNUPGHOME:?Use a dedicated signing keyring}"
[[ $key =~ ^[A-F0-9]{40}$ ]]
[[ $url =~ ^(https://[a-zA-Z0-9.-]+|http://127\.0\.0\.1:[0-9]+)/([a-zA-Z0-9._-]+/)*$ ]] || {
    echo "Expected an HTTPS Pages URL ending in / or a loopback test server" >&2
    exit 1
}
mkdir -p "$site"
[[ -z $(find "$site" -mindepth 1 -print -quit) ]] || { echo "Output directory must be empty" >&2; exit 1; }
ref=runtime/$id/$arch/$branch
commit=$(ostree --repo="$source_repo" rev-parse "$ref")
[[ $(ostree --repo="$source_repo" refs | grep -Ev "^appstream2?/$arch$") == "$ref" ]]
tmp=$(mktemp -d)
trap 'rm -r -- "$tmp"' EXIT
gpg --batch --export "$key" > "$tmp/key.gpg"
test -s "$tmp/key.gpg"
gpg --batch --armor --export "$key" > "$site/signing-key.asc"

cd "$site"
ostree --repo=repo init --mode=archive
ostree --repo=repo pull-local --untrusted "$source_repo" "$ref"
[[ $(ostree --repo=repo rev-parse "$ref") == "$commit" ]]
ostree --repo=repo gpg-sign "$commit" "$key"
flatpak build-update-repo --gpg-sign="$key" --title="0C Zhuyin for Fcitx 5" repo
ostree --repo=repo fsck

# Check both summary and commit signatures from a new client keyring.
ostree --repo="$tmp/client" init --mode=archive
ostree --repo="$tmp/client" remote add --set=gpg-verify=true --set=gpg-verify-summary=true \
    --gpg-import="$tmp/key.gpg" zeroc "file://$site/repo"
ostree --repo="$tmp/client" pull --untrusted zeroc "$ref"
[[ $(ostree --repo="$tmp/client" rev-parse "zeroc:$ref") == "$commit" ]]

cat > zeroc.flatpakrepo <<REPO
[Flatpak Repo]
Title=0C Zhuyin for Fcitx 5
Url=${url}repo/
DefaultBranch=$branch
GPGKey=$(base64 -w0 "$tmp/key.gpg")
REPO
cat > index.html <<HTML
<!doctype html>
<html lang="zh-Hant"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>靈犀注音 · Fcitx 5 Flatpak</title>
<h1>靈犀注音 · Fcitx 5 Flatpak</h1>
<p>非官方更新來源 · $package_version · $arch</p>
<p><a href="zeroc.flatpakrepo">Flatpak 套件來源</a> · <a href="signing-key.asc">GPG 公鑰</a></p>
<p>主金鑰指紋 <code>$key</code></p>
</html>
HTML
# These two files go to GitHub Releases only. Never upload the entire working directory.
flatpak build-bundle --runtime --arch="$arch" --repo-url="${url}repo/" \
    --gpg-keys="$tmp/key.gpg" repo "$bundle" "$id" "$branch"
sha256sum "$bundle" > SHA256SUMS
