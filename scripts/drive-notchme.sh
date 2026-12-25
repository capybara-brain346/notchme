#!/bin/sh
# Builds and runs one mode of the Panel driver:
#   scripts/drive-notchme.sh sim  [scenario ...]   simulated events, a test copy of the app (quit Notchme first)
#   scripts/drive-notchme.sh real [flow ...]       real agent sessions, the installed Notchme (keep it open)
set -e
cd "$(dirname "$0")/.."

mode=$1
case "$mode" in
    sim | real) shift ;;
    *) echo "usage: $0 sim|real [name ...]" >&2; exit 2 ;;
esac

mkdir -p .build/drive-notchme-bin
swiftc -o ".build/drive-notchme-bin/$mode" scripts/drive-notchme/shared/*.swift scripts/drive-notchme/$mode/*.swift
exec ".build/drive-notchme-bin/$mode" "$@"
