#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
# Prints the npm dist-tag a version is published under.
#   resolve.sh <version> <the package's current latest, or empty if unknown>
#
# A release version (1.2.3) goes to `latest`. A pre-release goes to its suffix's first part
# (0.6.0-beta.2 -> beta), except `-alpha`, the line Fletcher releases while it has no stable
# version: an alpha goes to `latest` instead, while `latest` is itself a pre-release and an older
# MAJOR.MINOR.PATCH, so a plain `npm install` gets the newest release. `npm publish` sets one
# dist-tag, so `alpha` then stays where it was (remove it once). It never replaces a
# stable `latest`, nor a newer one (a patch of an older line keeps `alpha`). When the current
# `latest` is unknown the alpha keeps `alpha`, and a maintainer can move `latest` by hand.
set -euo pipefail

version=$1
current=${2:-}

if [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo latest
  exit 0
fi
if ! [[ "$version" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)-([0-9A-Za-z-]+)(\..*)?$ ]]; then
  echo "resolve.sh: '$version' is not MAJOR.MINOR.PATCH[-PRERELEASE]" >&2
  exit 1
fi
new=("${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}")
pre=${BASH_REMATCH[4]}

if [ "$pre" = alpha ] && [[ "$current" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)-.+$ ]]; then
  old=("${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}")
  for i in 0 1 2; do
    if (( 10#${new[i]} > 10#${old[i]} )); then echo latest; exit 0; fi
    if (( 10#${new[i]} < 10#${old[i]} )); then break; fi
  done
fi
echo "$pre"
