#!/usr/bin/env bash
# Post-merge steps for syncing with upstream. Idempotent: running it twice on a
# clean tree leaves the second run with nothing to do.
#
# The manual equivalent is in .agents/merge-upstream.md, which also covers the
# parts that cannot be scripted (branding, CI, the upstream-test value fixes).
set -euo pipefail

cd "$(dirname "$0")/.."

step() { echo "==> $1"; }

step 'merge resolution'
unmerged=$(git diff --name-only --diff-filter=U)
if [[ -n "$unmerged" ]]; then
  echo 'Resolve and stage merge conflicts before regeneration:' >&2
  echo "$unmerged" >&2
  exit 1
fi

if git rev-parse --verify --quiet MERGE_HEAD >/dev/null; then
  step 'upstream panel isolation'
  git diff --exit-code --stat MERGE_HEAD -- lib/pages lib/views lib/ui lib/widgets plugins/prism_ui
fi

step 'submodules'
git submodule update --init --recursive

step 'dependencies'
flutter pub get

step 'ToWorld brand'
dart tool/toworld_brand.dart

step 'l10n generation'
flutter gen-l10n
bash tool/generate_xboard_l10n.sh

step 'build_runner'
dart run build_runner build --delete-conflicting-outputs

step 'dart format'
git diff --name-only -z --diff-filter=ACMRT HEAD -- '*.dart' | xargs -0 dart format

step 'ToWorld icons'
dart tool/generate_toworld_icons.dart

step 'ToWorld icon guard'
flutter test \
  test/lint/toworld_icons_test.dart \
  test/tool/toworld_icons_test.dart \
  test/android_tv_launcher_icon_test.dart

step 'ToWorld brand guard'
flutter test test/lint/toworld_brand_test.dart

step 'fork invariants'
flutter test test/lint/fork_invariants_test.dart

step 'Concord upstream edits'
dart --packages=.dart_tool/package_config.json tool/check_concord_upstream_edits.dart

echo
echo 'Done. Still manual, see .agents/merge-upstream.md:'
echo '  - re-apply the text branding and the CI delta'
echo '  - fix the upstream tests that assert upstream values'
echo '  - verify the dashboard and dock extension points still render the ToWorld controls'
