#!/usr/bin/env bash
set -euo pipefail
result="${1:-}"
if [[ "$result" != success ]]; then
  echo "::error::Android game test groups did not all succeed: ${result:-missing}" >&2
  exit 1
fi
release_result="${2:-}"
if [[ "$release_result" != success ]]; then
  echo "::error::Android release checks did not succeed: ${release_result:-missing}" >&2
  exit 1
fi
