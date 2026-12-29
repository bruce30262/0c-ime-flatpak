#!/usr/bin/env bash
# Render the public install links from the certificate shipped with this site.
set -euo pipefail
[[ $# == 2 ]] || { echo "Usage: $0 SITE BASE_URL/" >&2; exit 2; }
source "$(dirname "$0")/../config.sh"
cd "$1"
url=$2
[[ $url =~ ^(https://[a-zA-Z0-9.-]+|http://127\.0\.0\.1:[0-9]+)/([a-zA-Z0-9._-]+/)*$ ]] || {
    echo "Expected an HTTPS Pages URL ending in / or a loopback test server" >&2
    exit 1
}
key=$(gpg --batch --show-keys --with-colons signing-key.asc |
    awk -F: '$1=="pub"{pub=1} $1=="fpr" && pub{print $10;pub=0}')
[[ $key =~ ^[0-9A-F]{40}$ ]]
public_key=$(gpg --batch --dearmor < signing-key.asc | base64 -w0)
title="0C Zhuyin for Fcitx 5"

cat > zeroc.flatpakrepo <<REPO
[Flatpak Repo]
Title=$title
Url=${url}repo/
DefaultBranch=$branch
GPGKey=$public_key
REPO

# Fcitx5 add-ons are runtime refs. The dependency source supplies GNOME Platform.
cat > zeroc.flatpakref <<REF
[Flatpak Ref]
Name=$id
Title=$title
Branch=$branch
IsRuntime=true
Url=${url}repo/
SuggestRemoteName=zeroc
RuntimeRepo=$flathub_repo
GPGKey=$public_key
REF

cat > index.html <<HTML
<!doctype html>
<html lang="zh-Hant"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>靈犀注音 · Fcitx 5 Flatpak</title>
<style>pre{overflow-x:auto}</style>
<h1>靈犀注音 · Fcitx 5 Flatpak</h1>
<p>非官方更新來源 · $package_version · $arch</p>
<p>已安裝 Flatpak 版 Fcitx 5？首次安裝靈犀注音時，請選擇相同的安裝範圍。</p>
<p>全系統安裝</p>
<pre><code>flatpak install --system ${url}zeroc.flatpakref</code></pre>
<p>僅安裝給目前使用者</p>
<pre><code>flatpak install --user ${url}zeroc.flatpakref</code></pre>
<p>從 0.9.10 或更早的單檔套件升級時，請先依專案 README 的「舊版遷移」說明切換來源。</p>
<p><a href="zeroc.flatpakref">安裝檔（.flatpakref）</a> · <a href="zeroc.flatpakrepo">Flatpak 套件來源</a> · <a href="signing-key.asc">GPG 公鑰</a></p>
<p>主金鑰指紋 <code>$key</code></p>
</html>
HTML
