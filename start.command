#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bash build.sh
exec ./build/MacKVM "$@"
