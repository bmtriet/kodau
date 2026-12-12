#!/usr/bin/env bash
# Builds the two macOS bundles, without changing the user's active input method.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/version.sh
stage="$PWD/build/installer"
out="$PWD/build/packages"
root="$stage/root"
name="koDau-$KODAU_VERSION-beta.$KODAU_BUILD-universal"
mode="${1:-beta}"
case "$mode" in
    beta) identity="-" ;;
    release)
        : "${KODAU_APP_ID:?Set a Developer ID Application identity}"
        : "${KODAU_PKG_ID:?Set a Developer ID Installer identity}"
        : "${KODAU_NOTARY_PROFILE:?Set a notarytool Keychain profile}"
        [[ "$KODAU_APP_ID" == "Developer ID Application: "* && "$KODAU_PKG_ID" == "Developer ID Installer: "* ]] || exit 2
        identity="$KODAU_APP_ID"
        name="koDau-$KODAU_VERSION-$KODAU_BUILD-universal" ;;
    *) echo 'Usage: package.sh beta|release' >&2; exit 2 ;;
esac
for arch in arm64 x86_64; do
    swift build -c release --triple "$arch-apple-macosx14.0" -Xswiftc -DKODAU_DISTRIBUTION --scratch-path ".build/universal-$arch"
done
if [[ -e "$stage" ]]; then mv "$stage" "$(mktemp -d "$PWD/build/previous.XXXXXXXX")/installer"; fi
mkdir -p "$stage/universal" "$stage/resources" "$out"
for bin in Kodau KodauIM; do
    lipo -create ".build/universal-arm64/release/$bin" ".build/universal-x86_64/release/$bin" -output "$stage/universal/$bin"
    strip -S "$stage/universal/$bin"
    lipo "$stage/universal/$bin" -verify_arch arm64 x86_64
    if LC_ALL=C grep -aFq "$PWD/" "$stage/universal/$bin"; then
        echo "Unexpected local path in $bin" >&2; exit 1
    fi
done
scripts/build_app.sh --stage-only
scripts/install_im.sh --stage-only
app="$root/Applications/Kodau.app"
ime="$root/Library/Input Methods/KodauIM.app"
cat > "$stage/audio.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>com.apple.security.device.audio-input</key><true/></dict></plist>
PLIST
sign=(--force --options runtime --sign "$identity")
if [[ "$mode" == release ]]; then sign+=(--timestamp); fi
codesign "${sign[@]}" --entitlements "$stage/audio.plist" "$app"
codesign "${sign[@]}" "$ime"
for item in "$app" "$ime"; do
    codesign --verify --strict --all-architectures --verbose=2 "$item"
    plutil -lint "$item/Contents/Info.plist"
done
if plutil -extract KodauDashboardAppPath raw "$ime/Contents/Info.plist" >/dev/null 2>&1; then exit 1; fi
# Don't let Installer relocate the payload into ~/Library or an old developer build.
pkgbuild --analyze --root "$root" "$stage/components.plist"
for i in 0 1; do
    plutil -replace "$i.BundleIsRelocatable" -bool NO "$stage/components.plist"
    plutil -replace "$i.BundleOverwriteAction" -string upgrade "$stage/components.plist"
done
pkgbuild --root "$root" --component-plist "$stage/components.plist" --identifier com.kodau.pkg.mac \
    --version "$KODAU_VERSION.$KODAU_BUILD" --install-location / --ownership recommended "$stage/core.pkg"
cat > "$stage/distribution.xml" <<XML
<installer-gui-script minSpecVersion="2">
<title>koDau $KODAU_VERSION</title>
<welcome file="welcome.html" mime-type="text/html"/>
<conclusion file="finish.html" mime-type="text/html"/>
<options customize="never" require-scripts="false" hostArchitectures="arm64,x86_64"/>
<domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>
<volume-check><allowed-os-versions><os-version min="14.0"/></allowed-os-versions></volume-check>
<choices-outline><line choice="kodau"/></choices-outline>
<choice id="kodau" visible="false" title="koDau"><pkg-ref id="com.kodau.pkg.mac"/></choice>
<pkg-ref id="com.kodau.pkg.mac" version="$KODAU_VERSION.$KODAU_BUILD" onConclusion="RequireLogout">core.pkg</pkg-ref>
</installer-gui-script>
XML
cat > "$stage/resources/welcome.html" <<HTML
<!doctype html><html lang="vi"><meta charset="UTF-8"><style>body{font:15px/1.45 -apple-system} h1{color:#8769ee}</style>
<h1>koDau $KODAU_VERSION · $mode</h1>
<p>Bộ gõ tiếng Việt cho macOS 14 trở lên, hỗ trợ Apple Silicon và Intel.</p>
<p>Trình cài đặt thêm Kodau vào Ứng dụng và KodauIM vào thư mục bộ gõ của tất cả người dùng. Cần quyền quản trị viên.</p>
<p>Hãy lưu công việc và thoát Kodau. Bạn sẽ cần đăng xuất sau khi cài.</p>
<p>Nếu đã cài bằng make install cho tài khoản cá nhân, hãy dùng một phương thức cài duy nhất để tránh trùng nguồn nhập.</p></html>
HTML
cat > "$stage/resources/finish.html" <<'HTML'
<!doctype html><html lang="vi"><meta charset="UTF-8"><style>body{font:15px/1.55 -apple-system} h2{color:#8769ee}</style>
<h2>Bật bộ gõ sau khi đăng nhập lại</h2>
<ol><li>Mở Cài đặt hệ thống → Bàn phím → Nguồn nhập → Sửa.</li>
<li>Bấm dấu cộng, chọn Tiếng Việt rồi thêm Kodau.</li>
<li>Chọn Kodau trên thanh menu. Mở Kodau trong Ứng dụng để gõ thử và thiết lập giọng nói.</li></ol>
<p>Chọn “Dùng 100% Offline trước” nếu muốn gõ mà chưa kết nối AI. Chép lời cần mạng và khóa API riêng.</p></html>
HTML
productbuild --distribution "$stage/distribution.xml" --resources "$stage/resources" --package-path "$stage" "$stage/product.pkg"
if [[ "$mode" == release ]]; then
    productsign --timestamp --sign "$KODAU_PKG_ID" "$stage/product.pkg" "$stage/signed.pkg"
    xcrun notarytool submit "$stage/signed.pkg" --keychain-profile "$KODAU_NOTARY_PROFILE" --wait
    xcrun stapler staple "$stage/signed.pkg"
    xcrun stapler validate "$stage/signed.pkg"
    spctl --assess --type install "$stage/signed.pkg"
    cp "$stage/signed.pkg" "$out/$name.pkg"
else
    cp "$stage/product.pkg" "$out/$name.pkg"
    echo "Testing only. This beta is not signed with Developer ID or notarized."
fi
cd "$out"
shasum -a 256 "$name.pkg" | tee "$name.pkg.sha256"
