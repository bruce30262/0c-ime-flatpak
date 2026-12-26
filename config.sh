# Single source for build scripts, generated launchers, patches and tests.
app=org.fcitx.Fcitx5
branch=stable
extension=ZeroC
id=$app.Addon.$extension
addon_dir=addons
prefix=/app/$addon_dir/$extension
runtime_dir=/app/$app
webkit_dir=$prefix/webkit

arch=x86_64
kde=6.11
gnome=50
sdk_ref=org.kde.Sdk/$arch/$kde
platform_ref=org.kde.Platform/$arch/$kde
gnome_ref=org.gnome.Sdk/$arch/$gnome
rust_ref=org.freedesktop.Sdk.Extension.rust-stable/$arch/25.08

# Refresh the upstream pins with python3 scripts/update-version.py <version>
version=0.9.8-1
source_sha256=65a5dd5632d6e9b18c6b41c1b951c20d822ef7ca5b46c73877230abed5e447a4
models_sha256=3d3725450ea56b8e35f6ea3df220cd39da9d957a9e8925da9d874f4288f27018
go_version=1.26.12
go_sha256=625e6b3f7170876645a980a9c5813c1bba8b3182ba2d06f002b8dcbb599b9f1f
upstream_version=${version%-*}
bundle=fcitx5-0c-ime_${version}_$arch.flatpak

# Source paths embedded in GNOME's x86_64 WebKitGTK binaries.
gnome_lib=lib/x86_64-linux-gnu
webkit_helpers=libexec/webkit2gtk-4.1
webkit_injected=$gnome_lib/webkit2gtk-4.1/injected-bundle
