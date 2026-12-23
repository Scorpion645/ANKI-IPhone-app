#!/bin/bash
set -eu
cd "$(dirname "$0")"
command -v xcodegen >/dev/null || { echo 'Install XcodeGen first, then run this file again.'; exit 1; }
xcodegen generate --spec project.yml
open AnkiSync.xcodeproj
