#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
# SemVer helpers shared by the release actions; sourced, not run. LC_ALL=C for the text order.

# Succeeds when $1 is MAJOR.MINOR.PATCH[-PRERELEASE][+BUILD].
semver_valid() {
  [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?(\+[0-9A-Za-z.-]+)?$ ]]
}

# Succeeds when version $1 has higher SemVer precedence than version $2 (semver.org, item 11):
# MAJOR.MINOR.PATCH numerically; then a release above its pre-releases; then the pre-release
# identifiers left to right, numbers numerically and below text, text in ASCII order, and a
# shorter run of equal identifiers lower. Build metadata is ignored.
semver_newer() {
  local a=${1%%+*} b=${2%%+*} i p q ap bp
  local -a x y
  IFS=. read -r -a x <<< "${a%%-*}"
  IFS=. read -r -a y <<< "${b%%-*}"
  for i in 0 1 2; do
    if (( 10#${x[i]} != 10#${y[i]} )); then (( 10#${x[i]} > 10#${y[i]} )); return; fi
  done
  ap=; bp=
  [[ "$a" == *-* ]] && ap=${a#*-}
  [[ "$b" == *-* ]] && bp=${b#*-}
  if [ -z "$ap" ] || [ -z "$bp" ]; then [ -z "$ap" ] && [ -n "$bp" ]; return; fi
  IFS=. read -r -a x <<< "$ap"
  IFS=. read -r -a y <<< "$bp"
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
