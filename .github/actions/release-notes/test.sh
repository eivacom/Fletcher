#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
# previous.sh, the choice of the tag a Release's change list starts from, exercised without
# a release. Run by ci.action-lint. Each case: the version, the other tags' versions, and the
# version wanted (empty for none).
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
failed=0

expect() {
  local version=$1 tags=$2 want=$3 got
  got=$(printf '%b' "$tags" | bash "$HERE/previous.sh" "$version" 2>&1) || got="error: $got"
  if [ "$got" != "$want" ]; then
    echo "::error::previous.sh $version: expected [$want], got [$got]"
    failed=1
  else
    echo "ok: $version -> [${got}]"
  fi
}

expect 0.6.0-alpha '0.1.0-alpha\n0.5.0-alpha\n0.6.0-alpha'                0.5.0-alpha
expect 0.7.0-alpha '0.6.0-alpha\n0.6.0-0.preview.1\n0.7.0-alpha'          0.6.0-alpha
expect 0.6.0-alpha '0.6.0-0.preview.1\n0.6.0-alpha'                       0.6.0-0.preview.1
expect 0.5.3-alpha '0.5.2-alpha\n0.6.0-alpha\n0.5.3-alpha'                0.5.2-alpha
expect 0.10.0-alpha '0.9.0-alpha\n0.2.0-alpha'                            0.9.0-alpha
expect 1.0.0       '1.0.0-rc.1\n0.9.0-alpha'                              1.0.0-rc.1
expect 1.0.0-rc.1  '1.0.0\n0.9.0-alpha'                                   0.9.0-alpha
expect 0.6.0-alpha.10 '0.6.0-alpha.2\n0.6.0-alpha.11'                     0.6.0-alpha.2
expect 0.6.0-alpha '0.6.0-alpha'                                          ''
expect 0.6.0-alpha ''                                                     ''
expect 0.6.0-alpha 'not-a-version\n0.5.0-alpha\r'                         0.5.0-alpha

exit $failed
