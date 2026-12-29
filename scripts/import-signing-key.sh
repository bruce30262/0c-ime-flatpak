#!/usr/bin/env bash
# Run in a dedicated CI step with a fresh, exported GNUPGHOME. The caller must
# stop its agent and remove the directory after signing, including on failure.
set +x
set -euo pipefail
umask 077
die() { echo "$*" >&2; exit 1; }

# Keep both secrets out of child environments, command lines and diagnostics.
export -n armor passphrase
armor=${FLATPAK_GPG_PRIVATE_KEY:-}
passphrase=${FLATPAK_GPG_PASSPHRASE:-}
unset FLATPAK_GPG_PRIVATE_KEY FLATPAK_GPG_PASSPHRASE
[[ -n $armor ]] || die "Missing Flatpak signing subkey."
[[ $passphrase != *$'\n'* && $passphrase != *$'\r'* ]] || die "Use a single-line passphrase."
[[ ${FLATPAK_GPG_KEY:-} =~ ^[[:xdigit:]]{40}$ ]] || die "Expected the full primary fingerprint."
[[ ${GNUPGHOME:-} == /* && -d $GNUPGHOME && -O $GNUPGHOME && ! -L $GNUPGHOME &&
    $(stat -c %a "$GNUPGHOME") == 700 && -z $(find "$GNUPGHOME" -mindepth 1 -print -quit) ]] ||
    die "GNUPGHOME must be a fresh private directory created with mktemp -d."

export LC_ALL=C
gpg_ci=(gpg --batch --quiet --no-tty)
cleanup_failed_import() {
    gpgconf --kill gpg-agent || true
    find "$GNUPGHOME/private-keys-v1.d" -type f -name '*.key' -delete 2>/dev/null || true
}
trap cleanup_failed_import EXIT

# A GnuPG --export-secret-subkeys export has a dummy primary key packet.
# Reject full exports before import. Check actual key availability below too.
printf '%s\n' "$armor" | "${gpg_ci[@]}" --list-packets 2>/dev/null |
    awk '/^:/ { primary = ($0 == ":secret key packet:"); count += primary }
         primary && /^[[:space:]]+gnu-dummy[, ]/ { dummy++ }
         END { exit !(count == 1 && dummy == 1) }' ||
    die "Expected a GnuPG --export-secret-subkeys export without the primary private key."

# Import the current public certificate first. A previous export of the same
# signing subkey can contain an older binding signature with an expiry date.
[[ $# == 1 && -s $1 ]] || die "Expected the current public signing certificate."
"${gpg_ci[@]}" --import "$1" || die "Public signing certificate import failed."
printf '%s\n' "$armor" | "${gpg_ci[@]}" --pinentry-mode loopback --passphrase-fd 3 \
    --import 3<<<"$passphrase" 2>/dev/null || die "Signing subkey import failed. Check the export and passphrase."
unset armor
"${gpg_ci[@]}" --with-colons --list-secret-keys |
    awk -F: -v expected="${FLATPAK_GPG_KEY^^}" '
        $1 == "sec" { primary++; check = 1; if ($15 != "#") bad = 1 }
        $1 == "fpr" && check { check = 0; if ($10 == expected) matched++ }
        $1 == "ssb" && $15 != "#" {
            if ($15 != "+" || $12 != "s" || $2 ~ /[redi]/) bad = 1
            signing++
        }
        END { exit !(primary == 1 && matched == 1 && signing == 1 && !bad) }
    ' || die "Expected one usable signing subkey of the configured primary key."

# Unlock the subkey for GPGME (Flatpak and OSTree) and verify noninteractive use.
sign=("${gpg_ci[@]}" --yes --local-user "$FLATPAK_GPG_KEY" --detach-sign -o /dev/null)
"${sign[@]}" --pinentry-mode loopback --passphrase-fd 3 3<<<"$passphrase" </dev/null 2>/dev/null ||
    die "Unable to unlock signing subkey."
unset passphrase
"${sign[@]}" --pinentry-mode error </dev/null 2>/dev/null ||
    die "The signing subkey is unavailable to the noninteractive agent."
trap - EXIT
