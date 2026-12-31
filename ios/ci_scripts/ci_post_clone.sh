#!/bin/sh
# The welcome photographs (I48). They are licensed stock, which a public
# repository may not hold, so each build fetches them from the project's
# private storage with a key kept in the build's own settings:
# BUILD_PHOTOS_KEY, a secret environment variable in the Xcode Cloud
# workflow. Xcode Cloud runs this by its name, straight after the clone.
#
# Without the key, or without an answer, the build goes on and the app draws
# its cloths where the photographs would be. It never fails for a picture.

cd "$(dirname "$0")/.." || exit 0

if [ -z "$BUILD_PHOTOS_KEY" ]; then
  echo "warning: BUILD_PHOTOS_KEY is not set; building without the welcome photographs"
  exit 0
fi

config=Ribbon/Services/SupabaseConfig.swift
host=$(sed -n 's/.*"\(https:\/\/[a-z0-9]*\.supabase\.co\)".*/\1/p' "$config" | head -1)
anon=$(sed -n 's/.*"\(sb_publishable_[^"]*\)".*/\1/p; s/.*"\(eyJ[^"]*\)".*/\1/p' "$config" | head -1)
header=$(mktemp)
printf 'x-build-key: %s\n' "$BUILD_PHOTOS_KEY" > "$header"

mkdir -p Ribbon/Photos
for name in WelcomeBible WelcomeOne WelcomeGroup WelcomeYouth WelcomeAlone; do
  if curl -sSf --retry 3 --max-time 60 -H "apikey: $anon" -H @"$header" \
      -o "Ribbon/Photos/$name.jpg.part" "$host/storage/v1/object/authenticated/build-photos/$name.jpg"; then
    mv "Ribbon/Photos/$name.jpg.part" "Ribbon/Photos/$name.jpg"
  else
    rm -f "Ribbon/Photos/$name.jpg.part"
    echo "warning: $name did not come; the app draws a cloth in its place"
  fi
done
rm -f "$header"
exit 0
