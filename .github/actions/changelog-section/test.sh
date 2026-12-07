#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
# extract.sh, the release-notes check every CD makes only on a tag, exercised without one.
# Run by ci.action-lint. Each case: a version, and the section wanted or "fail".
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
failed=0

cat > "$WORK/CHANGELOG.md" <<'MD'
# Changelog

## Unreleased

- Next thing.

## [0.7.0-alpha] - 2027-01-15

### Changes to check before upgrading from 0.6.x

- First change.

- Second change.


## 0.6.1-alpha (2026-12-20)
- A fix.
## 0.6.0-alpha
## 0.5.0-alpha

- Old.
MD
# Sections whose blank lines hold spaces or tabs: one with no text at all, one with text.
printf '## 0.4.0-alpha\n   \n\t\n\n## 0.3.0-alpha\n \t\n  - Indented.\n   \n' >> "$WORK/CHANGELOG.md"

expect() {
  local version=$1 want=$2 got
  if got=$(bash "$HERE/extract.sh" "$WORK/CHANGELOG.md" "$version" 2> "$WORK/err"); then :; else got=fail; fi
  if [ "$got" != "$want" ]; then
    echo "::error::extract.sh $version: expected [$want], got [$got] $(cat "$WORK/err")"
    failed=1
  else
    echo "ok: $version -> $(printf '%s' "$got" | head -1)"
  fi
}

expect 0.7.0-alpha "$(printf '### Changes to check before upgrading from 0.6.x\n\n- First change.\n\n- Second change.')"
expect 0.6.1-alpha '- A fix.'
expect 0.5.0-alpha '- Old.'
expect Unreleased  '- Next thing.'
expect 0.6.0-alpha fail
expect 0.8.0-alpha fail
expect 0.7.0       fail
expect 0.7.0-alph  fail
expect 0.4.0-alpha fail
expect 0.3.0-alpha '  - Indented.'

if bash "$HERE/extract.sh" "$WORK/missing.md" 0.7.0-alpha > /dev/null 2>&1; then
  echo "::error::extract.sh: a missing CHANGELOG.md must fail"; failed=1
else
  echo "ok: missing file -> fail"
fi

exit $failed
