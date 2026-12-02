#!/usr/bin/env bash
set -euo pipefail

xboard_repo_dir="$(cd "$(dirname "$0")/.." && pwd)"
xboard_codegen_dir="$(mktemp -d "${TMPDIR:-/tmp}/xboard-l10n.XXXXXX")"
trap 'rm -rf "$xboard_codegen_dir"' EXIT

mkdir -p "$xboard_codegen_dir/arb" "$xboard_codegen_dir/generated"
cp "$xboard_repo_dir"/lib/xboard/l10n/arb/*.arb "$xboard_codegen_dir/arb/"
cat > "$xboard_codegen_dir/pubspec.yaml" <<'EOF'
name: xboard_l10n_codegen
environment:
  sdk: ^3.0.0
flutter:
  generate: true
EOF

(
  cd "$xboard_codegen_dir"
  flutter gen-l10n \
    --arb-dir=arb \
    --template-arb-file=xboard_en.arb \
    --output-dir=generated \
    --output-class=XBoardLocalizations \
    --output-localization-file=xboard_localizations.dart
)

rm -f "$xboard_repo_dir"/lib/xboard/l10n/generated/*.dart
cp "$xboard_codegen_dir"/generated/*.dart "$xboard_repo_dir/lib/xboard/l10n/generated/"
dart format "$xboard_repo_dir/lib/xboard/l10n/generated"
