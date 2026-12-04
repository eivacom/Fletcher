#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 The Fletcher Authors
#
# Prints the section of a component's CHANGELOG.md for one version, without its heading.
#   extract.sh <CHANGELOG.md> <version>
# A section starts at a level-2 heading naming the version (`## 0.7.0-alpha`, also
# `## [0.7.0-alpha] - 2027-01-15` or `## 0.7.0-alpha (2027-01-15)`) and ends at the next
# level-2 heading. Fails when the file has no such section or the section is empty, so a
# release tag without written notes stops its CD before anything is built.
set -euo pipefail

changelog=$1
version=$2

[ -f "$changelog" ] || { echo "extract.sh: $changelog does not exist" >&2; exit 1; }

section=$(awk -v want="$version" '
  /^## / {
    if (found) exit
    name = substr($0, 4)
    if (substr(name, 1, 1) == "[") name = substr(name, 2)
    # The version ends at "]", " " or "(" (portable across awk implementations).
    for (i = 1; i <= length(name); i++) {
      c = substr(name, i, 1)
      if (c == "]" || c == " " || c == "(") { name = substr(name, 1, i - 1); break }
    }
    if (name == want) { found = 1; next }
  }
  found { print }
  END { if (!found) exit 3 }
' "$changelog") || {
  echo "extract.sh: $changelog has no section for $version (a heading \`## $version\`)" >&2
  exit 1
}

# Trim the blank lines around the section (a line of only spaces or tabs is blank); refuse one
# with no text, by the same test release-notes applies, so nothing it would refuse after the
# build gets past this check before it.
section=$(printf '%s\n' "$section" | sed -e '/[^[:space:]]/,$!d' | tac | sed -e '/[^[:space:]]/,$!d' | tac)
if [ -z "${section//[[:space:]]/}" ]; then
  echo "extract.sh: $changelog's section for $version is empty" >&2
  exit 1
fi
printf '%s\n' "$section"
