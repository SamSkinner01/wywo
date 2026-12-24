#!/bin/zsh
# Builds the developer documentation with Swift-DocC: the guides in docs/dev/Guides.docc, and the API reference
# for Core and for the app (App/ and Shared/) from their doc comments. Writes a static site to build/docs/site.
#
#   scripts/build-docs.sh            build the site
#   scripts/build-docs.sh --serve    build it, then serve it at http://localhost:8000/documentation/
#
# Set DOCS_BASE_PATH to host the site under a path, such as DOCS_BASE_PATH=wywo for example.com/wywo/.
# Warnings are errors, so a broken link fails the build. See "Write documentation" in the guides.
set -euo pipefail
cd "$(dirname "$0")/.."

out=build/docs
derived=$out/derived-data
mkdir -p $out

echo "== Compiling and extracting symbol graphs"
if ! xcodebuild docbuild -project WYWO.xcodeproj -scheme WYWO -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath $derived CODE_SIGNING_ALLOWED=NO DOCC_SKIP_SYNTHESIZED_MEMBERS=YES \
    >$out/xcodebuild.log 2>&1; then
  grep -E "error:" $out/xcodebuild.log | sort -u || tail -40 $out/xcodebuild.log
  echo "xcodebuild failed. Full log: $out/xcodebuild.log"
  exit 1
fi

# xcodebuild has already run DocC once per target, but without cross-module links. These are its symbol graphs.
symbol_graphs() {
  local dir
  dir=$(find $derived/Build/Intermediates.noindex -type d -name symbol-graph -path "*/$1/*" | head -1)
  if [[ -z $dir ]]; then
    echo "No symbol graph for $1 in $derived. Has Xcode moved its build folders?" >&2
    exit 1
  fi
  echo $dir
}
core_graphs=$(symbol_graphs Core-t.build)
app_graphs=$(symbol_graphs App.build)

docc=(xcrun docc convert --enable-experimental-external-link-support --warnings-as-errors)

echo "== Core"
rm -rf build/docs/Core.doccarchive
$docc Core/Sources/Core/Core.docc --additional-symbol-graph-dir $core_graphs \
  --fallback-display-name Core --fallback-bundle-identifier Core \
  --output-dir $out/Core.doccarchive

echo "== WYWO (the app and Shared)"
rm -rf build/docs/WYWO.doccarchive
$docc App/WYWO.docc --additional-symbol-graph-dir $app_graphs \
  --fallback-display-name WYWO --fallback-bundle-identifier WYWO --fallback-default-module-kind Application \
  --dependency $out/Core.doccarchive \
  --output-dir $out/WYWO.doccarchive

echo "== Guides"
rm -rf build/docs/Guides.doccarchive
$docc docs/dev/Guides.docc \
  --fallback-display-name Guides --fallback-bundle-identifier Guides \
  --dependency $out/Core.doccarchive --dependency $out/WYWO.doccarchive \
  --output-dir $out/Guides.doccarchive

echo "== Merging"
rm -rf build/docs/site
xcrun docc merge $out/Guides.doccarchive $out/WYWO.doccarchive $out/Core.doccarchive \
  --synthesized-landing-page-name "While You Were Out" \
  --synthesized-landing-page-kind "Developer documentation" \
  --synthesized-landing-page-topics-style list \
  --output-path $out/site
if [[ -n ${DOCS_BASE_PATH:-} ]]; then
  xcrun docc process-archive transform-for-static-hosting $out/site --hosting-base-path "$DOCS_BASE_PATH"
fi

echo "Built $out/site."
if [[ ${1:-} == --serve ]]; then
  echo "Serving at http://localhost:8000/documentation/ (Ctrl-C to stop)"
  python3 -m http.server 8000 --bind 127.0.0.1 --directory $out/site
fi
