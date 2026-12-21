#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build
xcrun swiftc -swift-version 5 main.swift -o build/MacKVM
python=python3
if [[ -x .venv/bin/python ]]; then python=.venv/bin/python; fi
if [[ $# == 0 ]]; then set -- --demo; fi
"$python" -u kvm.py "$@" &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" || true' EXIT
for ((i=0;i<100;i++)); do
  kill -0 "$pid" || exit 1
  if curl -fs http://127.0.0.1:18765/ >/dev/null; then
    sleep .2
    kill -0 "$pid" || exit 1
    build/MacKVM
    exit
  fi
  sleep .1
done
echo "MacKVM 启动超时" >&2
exit 1
