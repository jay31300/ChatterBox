#!/usr/bin/env bash
# Builds and tests the Linux-safe targets in the official Swift image.
# Usage: scripts/linux-test.sh [swift test arguments]   Set CB_SLOT to run several at once.
set -euo pipefail
cd "$(dirname "$0")/.."
slot="${CB_SLOT:-main}"
docker image inspect chatterbox-swift >/dev/null 2>&1 || docker build -q -t chatterbox-swift - <<'D'
FROM swift:6.2
RUN apt-get update -qq && apt-get install -y -qq libsqlite3-dev >/dev/null
D
docker run --rm -e CB_EVAL_DIR -v "$PWD:/src" -v "chatterbox-build-$slot:/build" -w /src chatterbox-swift \
  swift test --scratch-path /build "$@"
