#!/usr/bin/env bash
# Vercel has no Flutter, so fetch the pinned version first.
set -e
git clone --depth 1 --branch 3.50.1 https://github.com/flutter/flutter.git /tmp/flutter
export PATH="/tmp/flutter/bin:$PATH"
git config --global --add safe.directory /tmp/flutter
flutter create . --platforms=web --project-name god_speed
flutter pub get
flutter build web --release \
  --dart-define=SUPABASE_URL="${SUPABASE_URL:-}" \
  --dart-define=SUPABASE_ANON_KEY="${SUPABASE_ANON_KEY:-}" \
  --dart-define=ASSISTANT_URL="${ASSISTANT_URL:-}"
