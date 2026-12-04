#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
# resolve.sh, the dist-tag choice cd.gateway-client and cd.protoc make only on a tag,
# exercised without one. Run by ci.action-lint. Each case: version, current latest, tag wanted.
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
failed=0

expect() {
  local version=$1 current=$2 want=$3 got
  got=$(bash "$HERE/resolve.sh" "$version" "$current" 2>&1) || got="error: $got"
  if [ "$got" != "$want" ]; then
    echo "::error::resolve.sh $version (latest '$current'): expected $want, got $got"
    failed=1
  else
    echo "ok: $version (latest '$current') -> $got"
  fi
}

expect 1.0.0         ''            latest
expect 1.0.0         0.6.0-alpha   latest
expect 0.6.0-alpha   0.1.3-alpha   latest
expect 0.7.0-alpha   0.6.0-alpha   latest
expect 0.6.1-alpha   0.6.0-alpha   latest
expect 0.10.0-alpha  0.9.0-alpha   latest
expect 0.6.0-alpha.1 0.5.2-alpha   latest
expect 0.5.3-alpha   0.6.0-alpha   alpha
expect 0.6.0-alpha   0.6.0-alpha   alpha
expect 0.6.0-alpha.1 0.6.0-alpha   latest
expect 0.6.0-alpha.10 0.6.0-alpha.2 latest
expect 0.6.0-alpha.2 0.6.0-alpha.10 alpha
expect 0.6.0-alpha   0.6.0-alpha.1 alpha
expect 0.6.0-alpha.1 0.6.0-alpha.1 alpha
expect 0.6.0-alpha.1 0.6.0-alpha.beta alpha
expect 0.6.0-alpha.beta 0.6.0-alpha.1 latest
expect 0.6.0-alpha   0.6.0-0.preview.1 latest
expect 0.6.0-alpha   0.6.0-beta    alpha
expect 0.6.0-alpha   0.6.0-rc.1    alpha
expect 0.7.0-alpha   0.6.0         alpha
expect 0.7.0-alpha   ''            alpha
expect 0.7.0-beta    0.6.0-alpha   beta
expect 0.7.0-rc.1    0.6.0-alpha   rc
expect not-a-version ''            'error: resolve.sh: '"'"'not-a-version'"'"' is not MAJOR.MINOR.PATCH[-PRERELEASE]'

exit $failed
