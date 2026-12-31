#!/bin/bash
# Builds the generated code of the mail and chat submodules.
# With GENERATED_CACHE set to a file, the code is kept there, and taken from it
# when it exists: CI names the file after everything the code is built from.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cache=${GENERATED_CACHE:-}

if [ -f "$cache" ]; then
  tar -xf "$cache" -C "$root"
  for dir in mail chat .; do (cd "$root/$dir" && flutter pub get >/dev/null); done
  exit
fi

# Mail's own l10n generator does not compile against the analyzer the combined
# app resolves, so it runs from tool/l10n with the analyzer it supports.
(cd "$root/tool/l10n" && dart pub get >/dev/null)
generator=$(ls -d "${PUB_CACHE:-$HOME/.pub-cache}"/git/intl_generator-c6d4474*)
run="dart --packages=$root/tool/l10n/.dart_tool/package_config.json"
l10n() { # <package dir> <arb dir> <localizations file>
  (cd "$1"
    $run "$generator/bin/extract_to_arb.dart" --output-dir="./$2" "$3"
    $run "$generator/bin/generate_from_arb.dart" --output-dir="$2" --no-use-deferred-loading "$3" "$2"/intl*.arb)
}

(cd "$root/mail" && flutter pub get >/dev/null && dart run build_runner build --workspace)
l10n "$root/mail" lib/l10n lib/main/localizations/app_localizations.dart
l10n "$root/mail/scribe" lib/scribe/ai/l10n lib/scribe/ai/localizations/scribe_localizations.dart
# Extraction restamps the checked-in message files; keep only real changes.
for arb in lib/l10n/intl_messages.arb scribe/lib/scribe/ai/l10n/intl_messages.arb; do
  if git -C "$root/mail" diff --quiet -I'"@@last_modified"' -- "$arb"; then
    git -C "$root/mail" checkout -q -- "$arb"
  fi
done
(cd "$root/chat" && flutter pub get >/dev/null && dart run build_runner build)
(cd "$root" && flutter pub get >/dev/null)

if [ -n "$cache" ]; then
  # All the generated code is ignored by git.
  for dir in mail chat; do
    git -C "$root/$dir" ls-files --others --ignored --exclude-standard -- '*.dart' | sed "s#^#$dir/#"
  done | grep -vE '(^|/)(build|\.dart_tool)/' | tar -cf "$cache" -C "$root" -T -
fi
