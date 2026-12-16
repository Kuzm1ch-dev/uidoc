#!/usr/bin/env bash
# Local / CI entrypoint (same steps as GitHub Actions).
set -euo pipefail
cd "$(dirname "$0")/.."
goose version
goose check uidoc.goose
goose test/uidoc_test.goose
echo "CI OK"
