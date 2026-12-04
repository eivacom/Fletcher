#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
# Prints the npm dist-tag a version is published under.
#   resolve.sh <version> <the package's current latest, or empty if unknown>
#
# A release version (1.2.3) goes to `latest`. A pre-release goes to its suffix's first part
# (0.6.0-beta.2 -> beta), except `-alpha`, the line Fletcher releases while it has no stable
# version: an alpha goes to `latest` instead, while `latest` is itself a pre-release of lower
# SemVer precedence (0.6.0-alpha.1 is above 0.6.0-alpha), so a plain `npm install` gets the
# newest release. `npm publish` sets one dist-tag, so `alpha` then stays where it was (remove
# it once). It never replaces a stable `latest`, nor a newer or equal one (a patch of an older
# line keeps `alpha`). When the current `latest` is unknown the alpha keeps `alpha`, and a
# maintainer can move `latest` by hand. The publishing jobs queue per package, so the `latest`
# read here is still current when the version is published.
set -euo pipefail
export LC_ALL=C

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
pre=${BASH_REMATCH[4]}

# Succeeds when pre-release version $1 has higher SemVer precedence than pre-release version $2
# (semver.org, item 11): MAJOR.MINOR.PATCH numerically, then the pre-release identifiers left
# to right, numbers numerically and below text, text in ASCII order, and a shorter run of equal
# identifiers lower.
newer() {
  local a=${1%%+*} b=${2%%+*} i p q
  local -a x y
  IFS=. read -r -a x <<< "${a%%-*}"
  IFS=. read -r -a y <<< "${b%%-*}"
  for i in 0 1 2; do
    if (( 10#${x[i]} != 10#${y[i]} )); then (( 10#${x[i]} > 10#${y[i]} )); return; fi
  done
  IFS=. read -r -a x <<< "${a#*-}"
  IFS=. read -r -a y <<< "${b#*-}"
  for (( i = 0; i < ${#x[@]} && i < ${#y[@]}; i++ )); do
    p=${x[i]} q=${y[i]}
    [ "$p" = "$q" ] && continue
    if [[ $p =~ ^[0-9]+$ && $q =~ ^[0-9]+$ ]]; then (( 10#$p > 10#$q )); return; fi
    if [[ $p =~ ^[0-9]+$ ]]; then return 1; fi
    if [[ $q =~ ^[0-9]+$ ]]; then return 0; fi
    [[ $p > $q ]]; return
  done
  (( ${#x[@]} > ${#y[@]} ))
}

if [ "$pre" = alpha ] && [[ "$current" =~ ^[0-9]+\.[0-9]+\.[0-9]+-.+$ ]] && newer "$version" "$current"; then
  echo latest
else
  echo "$pre"
fi
