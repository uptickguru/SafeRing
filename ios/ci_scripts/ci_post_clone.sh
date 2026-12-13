#!/bin/sh

# SafeRing — Xcode Cloud post-clone script
# Runs after the repo is cloned, before the build starts.

set -e

echo "SafeRing: Running post-clone setup..."

# Install any dependencies (if using SPM, Xcode Cloud handles it automatically)
# If you need CocoaPods, uncomment:
# pod install

echo "SafeRing: Post-clone setup complete."

# Guardrail: shared scheme required for Xcode Cloud.
ROOT="${CI_PRIMARY_REPOSITORY_PATH:-.}"
if ! find "$ROOT" -path "*xcshareddata/xcschemes/*.xcscheme" | grep -q .; then
  echo "ERROR: no shared scheme found" >&2; exit 1
fi
echo "Shared scheme found."
