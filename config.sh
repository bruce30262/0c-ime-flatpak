# Single source for build scripts, generated launchers, patches and tests.
app=org.fcitx.Fcitx5
branch=stable
extension=ZeroC
id=$app.Addon.$extension
addon_dir=addons
prefix=/app/$addon_dir/$extension
runtime_dir=/app/$app

arch=x86_64
kde=6.11
gnome=51
sdk_ref=org.kde.Sdk/$arch/$kde
platform_ref=org.kde.Platform/$arch/$kde
gnome_ref=org.gnome.Sdk/$arch/$gnome
gnome_platform=org.gnome.Platform
gnome_platform_ref=$gnome_platform/$arch/$gnome
rust_ref=org.freedesktop.Sdk.Extension.rust-stable/$arch/26.08

# Refresh the upstream pins with python3 scripts/update-version.py <version>
version=0.9.10
# Flatpak revision, reset to 1 for each new upstream release.
pkgrel=1
source_sha256=95abbad244d7c5171875bc7072357538247d92e32ef4da1319122fa7556b0c98
models_sha256=9824fb6f5ae7ef42b77328405f4406c0c913d6b83d38a86d8e3f4b705e171a68
go_version=1.26.12
go_sha256=625e6b3f7170876645a980a9c5813c1bba8b3182ba2d06f002b8dcbb599b9f1f
upstream_version=${version%-*}
package_version=$version-r$pkgrel
bundle=fcitx5-0c-ime_${package_version}_$arch.flatpak
