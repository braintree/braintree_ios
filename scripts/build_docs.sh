#!/bin/bash
#
# Builds the Braintree iOS SDK DocC documentation as a single, statically hostable site.
#
# Usage: scripts/build_docs.sh <version> [output-dir]
#   version     Release version the docs are for (e.g. 7.14.0). Used in the hosting base path.
#   output-dir  Where to write the site. Defaults to ./docs-output/<version>
#
# How it works:
#   1. Copies Package.swift and Sources into a temporary SwiftPM-only directory. `xcodebuild docbuild`
#      only picks up the .docc catalogs when there is no .xcodeproj in the directory; from the repo
#      root it uses Braintree.xcodeproj, which lists sources file by file and ignores the catalogs.
#   2. Runs `xcodebuild docbuild` once per module that has a .docc catalog (one archive per module).
#   3. Merges the per-module archives into one combined archive with a synthesized landing page.
#   4. Transforms the combined archive for static hosting under the GitHub Pages path
#      /braintree_ios/<version>.
#
# Requires Xcode 16 or later (`docc merge`).

set -euo pipefail

if [ $# -lt 1 ]; then
  echo "Usage: $0 <version> [output-dir]" >&2
  exit 1
fi

VERSION="$1"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="${2:-${REPO_ROOT}/docs-output/${VERSION}}"
HOSTING_BASE_PATH="braintree_ios/${VERSION}"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

PACKAGE_DIR="${WORK_DIR}/package"
DERIVED_DATA="${WORK_DIR}/derived-data"
ARCHIVES_DIR="${WORK_DIR}/archives"
mkdir -p "${PACKAGE_DIR}" "${ARCHIVES_DIR}"

# 1. SwiftPM-only copy of the package (no .xcodeproj)
cp "${REPO_ROOT}/Package.swift" "${PACKAGE_DIR}/"
[ -f "${REPO_ROOT}/Package.resolved" ] && cp "${REPO_ROOT}/Package.resolved" "${PACKAGE_DIR}/"
cp -R "${REPO_ROOT}/Sources" "${PACKAGE_DIR}/Sources"
cp -R "${REPO_ROOT}/Frameworks" "${PACKAGE_DIR}/Frameworks"

# Modules = every Sources/<Module> directory that contains a <Module>.docc catalog
MODULES=()
for catalog in "${PACKAGE_DIR}"/Sources/*/*.docc; do
  [ -d "${catalog}" ] || continue
  MODULES+=("$(basename "$(dirname "${catalog}")")")
done

if [ ${#MODULES[@]} -eq 0 ]; then
  echo "No .docc catalogs found under Sources/" >&2
  exit 1
fi

echo "Building documentation for ${#MODULES[@]} modules: ${MODULES[*]}"

# 2. One archive per module
cd "${PACKAGE_DIR}"
for module in "${MODULES[@]}"; do
  echo "==> docbuild ${module}"
  xcodebuild docbuild \
    -scheme "${module}" \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "${DERIVED_DATA}" \
    -quiet

  archive="$(find "${DERIVED_DATA}" -type d -name "${module}.doccarchive" | head -n 1)"
  if [ -z "${archive}" ]; then
    echo "docbuild did not produce ${module}.doccarchive" >&2
    exit 1
  fi
  cp -R "${archive}" "${ARCHIVES_DIR}/"
done

# 3. Merge into a single archive
COMBINED="${WORK_DIR}/Braintree.doccarchive"
xcrun docc merge "${ARCHIVES_DIR}"/*.doccarchive \
  --synthesized-landing-page-name "Braintree iOS SDK" \
  --synthesized-landing-page-kind "SDK" \
  --output-path "${COMBINED}"

# 4. Static hosting transform
rm -rf "${OUTPUT_DIR}"
mkdir -p "$(dirname "${OUTPUT_DIR}")"
xcrun docc process-archive transform-for-static-hosting "${COMBINED}" \
  --hosting-base-path "${HOSTING_BASE_PATH}" \
  --output-path "${OUTPUT_DIR}"

# `docc process-archive transform-for-static-hosting` rewrites asset paths in the per-module pages but
# leaves the root index.html of a merged archive pointing at "/" (it would 404 on GitHub Pages under
# /braintree_ios/<version>/). Apply the same rewrite to it.
ROOT_INDEX="${OUTPUT_DIR}/index.html"
if grep -q 'baseUrl = "/"' "${ROOT_INDEX}"; then
  sed -i '' \
    -e "s|baseUrl = \"/\"|baseUrl = \"/${HOSTING_BASE_PATH}/\"|" \
    -e "s|href=\"/|href=\"/${HOSTING_BASE_PATH}/|g" \
    -e "s|src=\"/|src=\"/${HOSTING_BASE_PATH}/|g" \
    "${ROOT_INDEX}"
fi

echo "Documentation written to ${OUTPUT_DIR}"
