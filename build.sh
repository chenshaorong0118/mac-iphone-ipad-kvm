#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
xcrun clang -Wall -Wextra -Werror -O2 -c Serial.c -o build/Serial.o
xcrun swiftc -swift-version 5 -import-objc-header Serial.h Core.swift Surface.swift main.swift build/Serial.o -o build/MacKVM
