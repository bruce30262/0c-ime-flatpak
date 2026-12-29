#!/usr/bin/env bash
# Verify the CI signing step with disposable keys and a real OSTree client.
set +x
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
unset FLATPAK_GPG_PRIVATE_KEY FLATPAK_GPG_KEY FLATPAK_GPG_PASSPHRASE
unset DBUS_SESSION_BUS_ADDRESS DISPLAY WAYLAND_DISPLAY
tmp=$(mktemp -d)
export HOME="$tmp" XDG_RUNTIME_DIR="$tmp/run" LC_ALL=C
cleanup() {
    for dir in "$tmp"/keys-*; do
        gpgconf --homedir "$dir" --kill gpg-agent || true
    done
    rm -r -- "$tmp"
}
trap cleanup EXIT
mkdir "$tmp/run" "$tmp/empty"

fixture() {
    gpg --batch --quiet --pinentry-mode loopback --passphrase-fd 3 "$@" 3<<<"$pass"
}
import_key() {
    GNUPGHOME=$(mktemp -d "$tmp/keys-XXXXXXXX")
    FLATPAK_GPG_KEY="$1" FLATPAK_GPG_PRIVATE_KEY="$2" FLATPAK_GPG_PASSPHRASE="$3" \
        scripts/import-signing-key.sh "$tmp/current.asc"
}
reject() {
    if import_key "$@" >"$tmp/error" 2>&1; then
        echo "Invalid signing credentials accepted" >&2
        exit 1
    fi
    [[ -z $(find "$GNUPGHOME" -name '*.key' -print -quit) ]]
}

for mode in plain encrypted; do
    pass=''
    if [[ $mode == encrypted ]]; then pass='disposable test passphrase'; fi
    export GNUPGHOME="$tmp/keys-$mode"
    mkdir "$GNUPGHOME"
    fixture --quick-gen-key 'Test signer <ci@example.invalid>' ed25519 cert 0
    primary=$(fixture --with-colons --list-keys | awk -F: '$1 == "fpr" {print $10}')
    fixture --quick-add-key "$primary" ed25519 sign 1d
    sub=$(fixture --armor --export-secret-subkeys "$primary")
    full=$(fixture --armor --export-secret-keys "$primary")

    # Exercise an existing CI secret after a change to its public expiry.
    if [[ $mode == encrypted ]]; then
        sleep 1  # The new binding signature needs a later timestamp.
        fixture --quick-set-expire "$primary" 0 '*'
    fi
    fixture --armor --export "$primary" > "$tmp/current.asc"
    fixture --export "$primary" > "$tmp/public.gpg"

    reject "$primary" "$full" "$pass"
    reject "$(printf '%040d' 0)" "$sub" "$pass"
    if [[ -n $pass ]]; then reject "$primary" "$sub" wrong; fi
    import_key "$primary" "$sub" "$pass"

    # The client and release workflow require the exact published certificate.
    gpg --batch --export "$primary" | cmp "$tmp/public.gpg" -
    if [[ $mode == encrypted ]]; then
        gpg --batch --with-colons --list-secret-keys |
            awk -F: '$1 == "ssb" && $7 == "" { found++ } END { exit !(found == 1) }'
    fi

    repo="$tmp/repo-$mode"
    ostree init --repo="$repo" --mode=archive-z2
    ostree commit --repo="$repo" -b stable -s test "$tmp/empty" >/dev/null
    ostree gpg-sign --repo="$repo" stable "$primary"
    ostree summary --repo="$repo" --update --gpg-sign="$primary"

    # Only the public key is available to the verifying client.
    GNUPGHOME=$(mktemp -d "$tmp/keys-XXXXXXXX")
    client="$tmp/client-$mode"
    ostree init --repo="$client" --mode=bare-user-only
    ostree remote add --repo="$client" --gpg-import="$tmp/public.gpg" \
        --set=gpg-verify=true --set=gpg-verify-summary=true publisher "file://$repo"
    ostree pull --repo="$client" --untrusted publisher stable
    echo "PASS $mode signing subkey, rejection checks, commit and summary verification"
done
