#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf build
mkdir -p build
xcodebuild \
  -project Bypass3.xcodeproj \
  -scheme Bypass3 \
  -configuration Release \
  -sdk iphoneos \
  -arch arm64e \
  -derivedDataPath build/DerivedData \
  -archivePath build/Bypass3.xcarchive \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  archive 2>&1 | tee build/xcodebuild.log

APP_PATH="build/Bypass3.xcarchive/Products/Applications/Bypass3.app"
rm -rf build/Payload
mkdir -p build/Payload
cp -R "$APP_PATH" build/Payload/Bypass3.app

codesign --force --sign - build/Payload/Bypass3.app/Frameworks/libxpf.dylib
codesign --force --sign - build/Payload/Bypass3.app/Frameworks/libgrabkernel2.dylib

ldid -SConfig/bypass3.entitlements build/Payload/Bypass3.app/Bypass3

cd build
zip -qry Bypass3.ipa Payload
rm -rf Payload
echo "IPA: build/Bypass3.ipa"
ls -lh Bypass3.ipa
