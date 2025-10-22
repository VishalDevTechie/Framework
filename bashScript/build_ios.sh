#!/bin/bash
set -e
set -o pipefail

# ===== CONFIGURATION =====
GIT_URL="https://hcazdevops.ril.com/EA_Tech_Services/HCServices/_git/HC_RC_AzCICDAlerts"
WORK_DIR="/opt/homebrew/Devops/ReactDevelopment"
APP_NAME="MyReactNativeApp"
SCHEME="MyReactNativeApp"
TEAM_ID="GC6Y69ATV2"
CODE_SIGN_IDENTITY="Apple Development: Jindra Thapa (NBXRJZ39)"
BUNDLE_ID="com.ril.devopsfirst"  # Matches provisioning profile's App ID

# Paths to certs/profiles (adjust if needed)
CERT_PATH="/Users/Shared/Certificates/DevOpsFirstDevProfile/DevCertificates 1.p12"
CERT_PASSWORD="ril123"
PROV_PROFILE_PATH="/Users/Shared/Certificates/DevOpsFirstDevProfile/DevOpsFirstDevProfile.mobileprovision"

# Temporary keychain
KEYCHAIN_NAME="build.keychain"
KEYCHAIN_PASSWORD="temp_build_pass"

# ===== SCRIPT START =====
echo "==================== 1. Setup Signing Environment ===================="

echo "🔐 Creating temporary keychain..."

#if security list-keychains | grep -q "$KEYCHAIN_NAME"; then

#    echo "⚠️  Keychain $KEYCHAIN_NAME already exists — removing it..."
#    security delete-keychain "$KEYCHAIN_NAME" 2>/dev/null || true
#    sleep 1
#fi
echo "🔐 Creating temporary keychain..."
echo "⚠️ Removing any existing keychain..."
security delete-keychain "$KEYCHAIN_NAME" 2>/dev/null || true
security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_NAME"

security set-keychain-settings "$KEYCHAIN_NAME"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_NAME"

echo "📥 Importing certificates..."
security import "$CERT_PATH" -k "$KEYCHAIN_NAME" -P "$CERT_PASSWORD" -T /usr/bin/codesign
security list-keychains -d user -s "$KEYCHAIN_NAME"
security set-key-partition-list -S apple-tool:,apple: -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN_NAME"

echo "📦 Importing provisioning profile..."
mkdir -p ~/Library/MobileDevice/Provisioning\ Profiles
cp "$PROV_PROFILE_PATH" ~/Library/MobileDevice/Provisioning\ Profiles/

echo "✅ Verifying installed certificates..."
security find-identity -p codesigning "$KEYCHAIN_NAME"

echo "✅ Verifying provisioning profiles..."
ls -l ~/Library/MobileDevice/Provisioning\ Profiles/

# ===== CODE CHECKOUT & CLEAN =====
echo "==================== 2. Clone & Prepare Project ===================="
rm -rf "$WORK_DIR/$APP_NAME"
git clone "$GIT_URL" "$WORK_DIR/$APP_NAME"
cd "$WORK_DIR/$APP_NAME"

echo "📦 Installing npm dependencies..."
rm -rf node_modules
npm install

echo "📦 Installing CocoaPods..."
cd ios
pod deintegrate
pod cache clean --all
rm -rf Pods Podfile.lock
pod install
cd ..

# ===== ARCHIVE =====
echo "==================== 3. Build & Archive ===================="
mkdir -p Archive
xcodebuild -workspace "ios/${APP_NAME}.xcworkspace" \
    -scheme "$SCHEME" \
    -configuration Release \
    -archivePath "Archive/${APP_NAME}.xcarchive" \
    CODE_SIGN_IDENTITY="$CODE_SIGN_IDENTITY" \
    CODE_SIGN_STYLE=Manual \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    PROVISIONING_PROFILE_SPECIFIER="$(basename "$PROV_PROFILE_PATH" .mobileprovision)" \
    PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
    -sdk iphoneos \
    -destination 'generic/platform=iOS' archive

# ===== EXPORT =====
echo "==================== 4. Export IPA ===================="
EXPORT_PLIST="exportOptions.plist"
cat > "$EXPORT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>development</string>
    <key>signingStyle</key>
    <string>manual</string>
    <key>teamID</key>
    <string>${TEAM_ID}</string>
    <key>signingCertificate</key>
    <string>${CODE_SIGN_IDENTITY}</string>
    <key>provisioningProfiles</key>
    <dict>
        <key>${BUNDLE_ID}</key>
        <string>$(basename "$PROV_PROFILE_PATH" .mobileprovision)</string>
    </dict>
    <key>stripSwiftSymbols</key>
    <true/>
    <key>thinning</key>
    <string>&lt;none&gt;</string>
</dict>
</plist>
EOF

mkdir -p ExportedIPA
xcodebuild -exportArchive \
    -archivePath "Archive/${APP_NAME}.xcarchive" \
    -exportOptionsPlist "$EXPORT_PLIST" \
    -exportPath ExportedIPA

echo "🎉 Build & export complete!"
echo "📦 IPA is here: $(pwd)/ExportedIPA"

# ===== CLEANUP =====
echo "==================== 5. Cleanup Keychain ===================="
security delete-keychain "$KEYCHAIN_NAME"
echo "🧹 Temporary keychain removed."

