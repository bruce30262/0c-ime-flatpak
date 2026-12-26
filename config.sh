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
version=0.9.8-1
upstream_version=${version%-*}
bundle=fcitx5-0c-ime_${version}_$arch.flatpak

# Source paths embedded in GNOME's x86_64 WebKitGTK binaries.
gnome_lib=lib/x86_64-linux-gnu
webkit_helpers=libexec/webkit2gtk-4.1
webkit_injected=$gnome_lib/webkit2gtk-4.1/injected-bundle
