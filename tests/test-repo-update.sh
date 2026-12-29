#!/usr/bin/env bash
# Exercise the real resolver, bundle origin and signatures without SDKs or Flathub.
set -euo pipefail
cd "$(dirname "$0")/.."
source ./config.sh
tmp=$(mktemp -d)
cleanup() {
    if [[ -n ${server:-} ]]; then
        kill "$server" 2>/dev/null || true
        wait "$server" || true
    fi
    gpgconf --homedir "$tmp/keys" --kill gpg-agent || true
    rm -r -- "$tmp"
}
trap cleanup EXIT
unset DBUS_SESSION_BUS_ADDRESS DISPLAY WAYLAND_DISPLAY
export HOME="$tmp/home" GNUPGHOME="$tmp/keys" XDG_RUNTIME_DIR="$tmp/run"
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
export FLATPAK_USER_DIR="$tmp/user" FLATPAK_SYSTEM_DIR="$tmp/system" FLATPAK_CONFIG_DIR="$tmp/etc"
export LC_ALL=C no_proxy=127.0.0.1 NO_PROXY=127.0.0.1
mkdir -m 700 "$FLATPAK_SYSTEM_DIR" "$HOME" "$GNUPGHOME" "$XDG_RUNTIME_DIR"
mkdir -p "$tmp/web/project"
ostree init --repo="$FLATPAK_SYSTEM_DIR/repo" --mode=bare-user-only

# Serve only the files that would be public. Let the OS choose the port.
python3 - "$tmp/web" "$tmp/port" 2>"$tmp/http.log" <<'PY' &
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os, sys
from pathlib import Path

os.chdir(sys.argv[1])
with ThreadingHTTPServer(("127.0.0.1", 0), SimpleHTTPRequestHandler) as server:
    Path(sys.argv[2]).write_text(str(server.server_port))
    server.serve_forever()
PY
server=$!
for _ in {1..100}; do [[ ! -s $tmp/port ]] || break; sleep .05; done
url="http://127.0.0.1:$(cat "$tmp/port")/project/"
ref=runtime/$id/$arch/$branch

key() {
    gpg --batch --passphrase '' --quick-gen-key "$1" rsa2048 sign 1d
    gpg --batch --with-colons --list-secret-keys "$1" | awk -F: '$1 == "fpr" {print $10; exit}'
}
FLATPAK_GPG_KEY=$(key 'Test publisher <test@example.invalid>')
export FLATPAK_GPG_KEY

# Model the separate GNOME dependency using an empty, signed test runtime.
mkdir -p "$tmp/runtime/files" "$tmp/ext/files"
printf '[Runtime]\nname=%s\n' "$gnome_platform" >"$tmp/runtime/metadata"
flatpak build-export --runtime --files=files --gpg-sign="$FLATPAK_GPG_KEY" \
    "$tmp/deps" "$tmp/runtime" "$gnome"
gpg --export "$FLATPAK_GPG_KEY" >"$tmp/pub.gpg"
cat >"$tmp/web/project/deps.flatpakrepo" <<REPO
[Flatpak Repo]
Title=Test dependencies
Url=file://$tmp/deps
GPGKey=$(base64 -w0 "$tmp/pub.gpg")
REPO
cat >"$tmp/ext/metadata" <<EOF
[Runtime]
name=$id

[ExtensionOf]
ref=app/$app/$arch/$branch
runtime=$gnome_platform_ref

[Extra Data]
NoRuntime=false
EOF

publish() {
    local site="$tmp/$1" keys
    echo "$1" >"$tmp/ext/files/revision"
    scripts/export-extension.sh "$tmp/source" "$tmp/ext"
    keys=$(ostree --repo="$tmp/source" show --list-metadata-keys "$ref")
    if grep -Fxq xa.extra-data-sources <<<"$keys"; then
        echo "Unexpected extra download metadata" >&2
        exit 1
    fi
    bash scripts/build-repository.sh "$tmp/source" "$site" "$url"
    (cd "$site" && sha256sum -c SHA256SUMS && test -s "$bundle")
    gpg --batch --dearmor <"$site/signing-key.asc" | cmp - "$tmp/pub.gpg"
    grep -Fq "flatpak install --system ${url}zeroc.flatpakref" "$site/index.html"
    grep -Fq "flatpak install --user ${url}zeroc.flatpakref" "$site/index.html"
    grep -Fxq "RuntimeRepo=$flathub_repo" "$site/zeroc.flatpakref"
    grep -Fxq 'SuggestRemoteName=zeroc' "$site/zeroc.flatpakref"
    sed -n 's/^GPGKey=//p' "$site/zeroc.flatpakref" | base64 -d | cmp - "$tmp/pub.gpg"
    # Allow Flatpak to resolve RuntimeRepo without contacting Flathub.
    sed "s|^RuntimeRepo=.*|RuntimeRepo=${url}deps.flatpakrepo|" \
        "$site/zeroc.flatpakref" >"$tmp/web/project/zeroc.flatpakref"
    for file in repo zeroc.flatpakrepo signing-key.asc; do
        ln -sfn "$site/$file" "$tmp/web/project/$file"
    done
}
client() {
    export FLATPAK_USER_DIR="$tmp/$1" XDG_CACHE_HOME="$tmp/cache-$1"
}
check_install() {
    local origin repo="$FLATPAK_USER_DIR/repo"
    origin=$(flatpak info --user --show-origin "$id")
    [[ $(ostree --repo="$repo" config get "remote \"$origin\".url") == "${url}repo/" ]]
    for option in gpg-verify gpg-verify-summary; do
        [[ $(ostree --repo="$repo" config get "remote \"$origin\".$option") == true ]]
    done
    [[ $(flatpak info --user --show-commit "$id") == "$(ostree --repo="$tmp/$1/repo" rev-parse "$ref")" ]]
    grep -Fxq "$1" "$(flatpak info --user --show-location "$id")/files/revision"
    flatpak info --user "$gnome_platform_ref" >/dev/null
}

# Keep the legacy bundle's original metadata for migration tests.
echo legacy >"$tmp/ext/files/revision"
flatpak build-export --runtime --files=files "$tmp/source" "$tmp/ext" "$branch"
flatpak build-bundle --runtime "$tmp/source" "$tmp/legacy.flatpak" "$id" "$branch"
publish first
first_commit=$(ostree --repo="$tmp/first/repo" rev-parse "$ref")
bash tests/test-signed-bundle.sh "$tmp/first" "$first_commit" "$url" "$tmp/first/signing-key.asc"
bash tests/test-system-helper.sh "$tmp" "$url" first
clients=(flatpakref remote bundle migrated)
for name in "${clients[@]}"; do
    client "$name"
    flatpak remote-add --user --gpg-import="$tmp/pub.gpg" deps "file://$tmp/deps"
    case "$name" in
        flatpakref) flatpak install --user --noninteractive "${url}zeroc.flatpakref" ;;
        bundle) flatpak install --user --noninteractive "$tmp/first/$bundle" ;;
        remote|migrated)
            opts=()
            if [[ $name == migrated ]]; then
                flatpak install --user --noninteractive --bundle "$tmp/legacy.flatpak"
                opts=(--reinstall)
            fi
            flatpak remote-add --user zeroc "${url}zeroc.flatpakrepo"
            flatpak install --user --noninteractive "${opts[@]}" zeroc "$id"
            [[ $(flatpak info --user --show-origin "$id") == zeroc ]]
            ;;
    esac
    check_install first
    echo "PASS $name signed origin"
done

publish second
bash tests/test-system-helper.sh "$tmp" "$url" second
for name in "${clients[@]}"; do
    client "$name"
    updates=$(flatpak remote-ls --user --updates --columns=ref)
    grep -Fxq "$ref" <<<"$updates"
    flatpak update --user --noninteractive
    check_install second
    echo "PASS $name update"
done

# A trusted summary alone must not authorize a commit signed by another key.
other=$(key 'Other publisher <other@example.invalid>')
repo="$tmp/second/repo"
flatpak build-commit-from --force --gpg-sign="$other" --src-ref="$ref" "$repo" "$ref"
flatpak build-update-repo --gpg-sign="$FLATPAK_GPG_KEY" "$repo"
for name in "${clients[@]}"; do
    client "$name"
    before=$(flatpak info --user --show-commit "$id")
    if flatpak update --user --noninteractive "$ref" >"$tmp/result" 2>&1; then
        echo "Unexpected update success for $name" >&2
        exit 1
    fi
    grep -Eiq 'gpg|signature|public key' "$tmp/result" || { cat "$tmp/result" >&2; exit 1; }
    [[ $(flatpak info --user --show-commit "$id") == "$before" ]]
    echo "PASS $name rejected untrusted commit"
done
