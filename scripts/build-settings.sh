#!/usr/bin/env bash
# Use upstream's Tauri UI, Cargo.lock and the SDK matching the settings runtime.
set -euo pipefail
source ./config.sh
src=$1
work=$2
mkdir -p "$work" "$src/gui"
cp -R "$src/upstream/platforms/settings" "$work/settings"
cp "$src/upstream/scripts/collect_notices.py" "$work/"
sdk=(flatpak run --sandbox --filesystem="$work" --command=bash
    --env=CARGO_HOME="$work/cargo" --env=CARGO_TARGET_DIR="$work/target"
    --env=ZC_BUILD_VERSION="$upstream_version" --env=CARGO_BUILD_JOBS="${JOBS:-4}")
"${sdk[@]}" --share=network "$gnome_ref" -ec '
    export PATH=/usr/lib/sdk/rust-stable/bin:$PATH
    cd "$1/settings"
    cargo fetch --locked --target x86_64-unknown-linux-gnu
' bash "$work"
"${sdk[@]}" --unshare=network "$gnome_ref" -ec '
    export PATH=/usr/lib/sdk/rust-stable/bin:$PATH CARGO_NET_OFFLINE=true
    export CARGO_ENCODED_RUSTFLAGS="--remap-path-prefix=$1=/build"
    cd "$1/settings"
    cargo build --release --frozen --features tauri/custom-protocol
    python3 "$1/collect_notices.py" rust --workspace . --target x86_64-unknown-linux-gnu > "$1/NOTICES.txt"
' bash "$work"
install -m755 "$work/target/release/0c-settings" "$src/gui/0c-settings"
python3 scripts/complete-notices.py "$work/NOTICES.txt" > "$work/complete.txt"
install -Dm644 "$work/complete.txt" "$src/gui/licenses/0c-settings/NOTICES.txt"
install -m644 "$work/settings/Cargo.lock" "$src/gui/licenses/0c-settings/"
