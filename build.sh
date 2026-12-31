#!/usr/bin/env bash
# Короткая точка входа: bash build.sh [dev|app|ipa|update|clean]
exec bash "$(dirname "${BASH_SOURCE[0]}")/scripts/xtool-build.sh" "$@"
