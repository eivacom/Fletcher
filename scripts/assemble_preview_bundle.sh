#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
# BIND-9a-1 (D-BIND-139), BIND-9b-1 (D-BIND-159): finishes the package folder the consumer test
# runs on, in a folder that already holds the artifacts the package-bundle job of
# ci.package-consumer.yml downloaded into it, and checks that nothing is missing. It was the
# round's per-push preview bundle until that was retired before PR #129 merged (D-BIND-174);
# the name stayed.
#
#   assemble_preview_bundle.sh <bundle folder> <version> <commit>
#
# Expects:
#   nuget/     the five .nupkg (and .snupkg, but the server package has none) at <version>, and
#              Eiva.Fletcher.Protoc (BIND-9b-5) at the protoc component's version
#   gateway/   gateway-linux.tar.gz, gateway-windows.zip
#   protoc/    protoc-gen-fletcher-linux-x64, protoc-gen-fletcher-windows-x64.exe,
#              LICENSE, COPYING, THIRD-PARTY-LICENSES.txt
# Adds LICENSE, COPYING and VERSION (which the consumer test reads). Run from the repository
# root.
set -euo pipefail

DIR=${1:?usage: assemble_preview_bundle.sh <dir> <version> <commit>}
VERSION=${2:?version}
COMMIT=${3:?commit}

cp LICENSE "$DIR/LICENSE"
cp COPYING "$DIR/COPYING"
printf 'version: %s\ncommit: %s\nbranch: %s\n' "$VERSION" "$COMMIT" "${BRANCH:-}" > "$DIR/VERSION"

missing=0
need() { [ -s "$DIR/$1" ] || { echo "::error::the package folder has no $1"; missing=1; }; }
for id in Eiva.Fletcher Eiva.Fletcher.Interop Eiva.Fletcher.Server Eiva.Fletcher.Model Eiva.Fletcher.GatewayClient; do
  need "nuget/$id.$VERSION.nupkg"
done
protoc_packages=$(find "$DIR/nuget" -maxdepth 1 -name 'Eiva.Fletcher.Protoc.[0-9]*.nupkg' | wc -l)
if [ "$protoc_packages" -ne 1 ]; then
  echo "::error::the package folder has $protoc_packages Eiva.Fletcher.Protoc packages, not one"; missing=1
fi
need gateway/gateway-linux.tar.gz
need gateway/gateway-windows.zip
need protoc/protoc-gen-fletcher-linux-x64
need protoc/protoc-gen-fletcher-windows-x64.exe
need protoc/LICENSE
need protoc/COPYING
need protoc/THIRD-PARTY-LICENSES.txt
need LICENSE
need COPYING
need VERSION
[ "$missing" -eq 0 ] || exit 1

echo "package folder $VERSION at $COMMIT:"
(cd "$DIR" && find . -type f | sort | sed 's/^\.\//  /')
