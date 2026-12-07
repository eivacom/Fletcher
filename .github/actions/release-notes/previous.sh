#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
# Prints the version a release is compared with: the highest of the component's other tagged
# versions (read from stdin, one per line) below the given version by SemVer precedence, or
# nothing for a component's first release. Lines that are not versions are ignored.
#   printf '0.5.0-alpha\n0.6.0-alpha\n' | previous.sh 0.6.0-alpha   ->   0.5.0-alpha
set -euo pipefail
export LC_ALL=C
# shellcheck source=../lib/semver.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/semver.sh"

version=$1
best=
while IFS= read -r candidate || [ -n "$candidate" ]; do
  candidate=${candidate%$'\r'}
  semver_valid "$candidate" || continue
  semver_newer "$version" "$candidate" || continue
  if [ -z "$best" ] || semver_newer "$candidate" "$best"; then best=$candidate; fi
done
[ -z "$best" ] || echo "$best"
