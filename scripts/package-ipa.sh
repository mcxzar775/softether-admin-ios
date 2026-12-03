#!/usr/bin/env bash
set -euo pipefail

# Unsigned IPA for Sideloadly / 爱思助手 / 全能签 / AltStore.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${1:-${ROOT}/dist}"
DERIVED="${ROOT}/DerivedData"

cd "${ROOT}"

if [[ ! -f SoftEtherAdmin.xcodeproj/project.pbxproj ]]; then
  python3 generate_xcodeproj.py
fi

rm -rf "${DERIVED}"
xcodebuild \
  -project SoftEtherAdmin.xcodeproj \
  -scheme SoftEtherAdmin \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "${DERIVED}" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  build

APP="$(find "${DERIVED}/Build/Products/Release-iphoneos" -maxdepth 1 -name '*.app' | head -n 1)"
if [[ -z "${APP}" ]]; then
  echo "xcodebuild did not produce a .app" >&2
  exit 1
fi

if command -v codesign >/dev/null 2>&1; then
  codesign --remove-signature "${APP}" >/dev/null 2>&1 || true
fi

mkdir -p "${OUT_DIR}"
OUT_DIR="$(cd "${OUT_DIR}" && pwd)"
STAGE="$(mktemp -d)"
mkdir -p "${STAGE}/Payload"
cp -R "${APP}" "${STAGE}/Payload/"
IPA="${OUT_DIR}/SE-Admin-unsigned.ipa"
rm -f "${IPA}"
(
  cd "${STAGE}"
  zip -qry "${IPA}" Payload
)
rm -rf "${STAGE}"

echo "unsigned IPA: ${IPA}"
ls -lh "${IPA}"
