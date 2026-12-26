#!/usr/bin/env bash
# Invoked by test-bundle.sh under a private D-Bus and Xvfb session.
set -euo pipefail
source ./config.sh
: "${DISPLAY:?}" "${DBUS_SESSION_BUS_ADDRESS:?}"
dir=$(mktemp -d)
cleanup() {
    if [[ -n ${pid:-} ]]; then
        kill "$pid" 2>/dev/null || true
        wait "$pid" || true
    fi
    rm -r -- "$dir"
}
trap cleanup EXIT
mkdir -p "$dir"/{config/fcitx5,cache,data,home} "$dir/run$runtime_dir"
chmod 700 "$dir/run"
cat > "$dir/config/fcitx5/profile" <<'PROFILE'
[Groups/0]
Name=Default
Default Layout=us
DefaultIM=zuin

[Groups/0/Items/0]
Name=keyboard-us

[Groups/0/Items/1]
Name=zuin

[GroupOrder]
0=Default
PROFILE
inside=(flatpak run --sandbox --unshare=network --socket=x11 --socket=session-bus
    --filesystem="$dir" --command=env "$app//$branch"
    HOME="$dir/home" XDG_CONFIG_HOME="$dir/config" XDG_DATA_HOME="$dir/data"
    XDG_CACHE_HOME="$dir/cache" XDG_RUNTIME_DIR="$dir/run")
zeroc() { "${inside[@]}" "$prefix/bin/0c-update" "$@"; }
"${inside[@]}" /app/bin/fcitx5 -D >"$dir/fcitx.log" 2>&1 &
pid=$!
for attempt in {1..60}; do
    if ! kill -0 "$pid"; then tail -30 "$dir/fcitx.log"; exit 1; fi
    if grep -q 'Loaded addon 0c' "$dir/fcitx.log"; then break; fi
    sleep .25
done
"${GTK_PYTHON:-python3}" -B tests/test-gtk.py fresh || { tail -30 "$dir/fcitx.log"; exit 1; }
zeroc profile copy 0c --name Test -apply
for mode in neural statistical; do
    punct=off
    if [[ $mode == neural ]]; then punct=on; fi
    zeroc set selection "$mode" punctuation "$punct" mixed-input on toggle-key right -apply
    "${GTK_PYTHON:-python3}" -B tests/test-gtk.py extended
    zeroc status --json | python3 -c '
import json,sys
r=json.load(sys.stdin)["runtime"]
assert r["state"]=="running"
for model in ("selection","punctuation"):
    if sys.argv[1]=="neural":
        assert r[model+"_state"]=="ready" and r[model+"_source"]=="bundled"
    else:
        assert r[model+"_state"]=="disabled_by_setting"
print("PASS model state",sys.argv[1])
' "$mode"
done
