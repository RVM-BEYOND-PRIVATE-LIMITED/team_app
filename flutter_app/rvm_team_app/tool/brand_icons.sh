#!/usr/bin/env bash
# Makes the Team RVM app's icons from the rvm logo (team_app #156, build plan
# step 13): the Android launcher icons (legacy, round, adaptive foreground
# and monochrome), the notification icons and the iOS app icon set.
#
#   cd flutter_app/rvm_team_app
#   tool/brand_icons.sh
#
# 1. tool/brand_icons_test.dart draws each icon with core_ui RvmLogo into
#    build/brand_icons/ (a flutter test: only Flutter draws the logo).
# 2. tool/brand_icons_finish.py (Pillow) writes them as WebP or PNG into
#    android/ and ios/.
#
# test/brand_icons_issue156_test.dart then checks the committed files. Look
# at the icons before committing them.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter test tool/brand_icons_test.dart
python3 tool/brand_icons_finish.py
