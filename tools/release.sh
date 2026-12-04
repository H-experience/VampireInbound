#!/usr/bin/env bash
# Usage: tools/release.sh 0.10.0
#
# Turns "## [Unreleased]" in CHANGES.md into "## [0.10.0] - <today>", commits that and tags it v0.10.0.
# Pushing the tag (git push --follow-tags) makes the release.

set -o errexit
set -o nounset
set -o pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${root}"

fail() {
    echo "$*" >&2
    exit 1
}

version="${1:-}"
echo "${version}" | grep -Eqx '[0-9]+\.[0-9]+\.[0-9]+' || fail "usage: tools/release.sh MAJOR.MINOR.PATCH"

test "$(git branch --show-current)" = main || fail "not on main"
test -z "$(git status --porcelain)" || fail "the working tree has uncommitted changes"
git fetch --quiet --tags origin
test -z "$(git tag --list "v${version}")" || fail "v${version} exists already"

last="$(git tag --list 'v*' --sort=-v:refname | head -n 1)"
if test -n "${last}"; then
    newest="$(printf '%s\n%s\n' "${last#v}" "${version}" | sort -V | tail -n 1)"
    test "${newest}" = "${version}" || fail "${version} is not newer than ${last}"
fi

# The workflow publishes the section between this heading and the next one.
unreleased="$(awk '/^## \[/ { on = $0 == "## [Unreleased]"; next } on' CHANGES.md)"
echo "${unreleased}" | grep -q '[^[:space:]]' || fail "CHANGES.md has nothing under ## [Unreleased]"

sed -i "s/^## \[Unreleased\]\$/## [Unreleased]\n\n## [${version}] - $(date +%F)/" CHANGES.md
git commit --quiet --message "chore: release ${version}" CHANGES.md
# Annotated, because git push --follow-tags leaves lightweight tags behind.
git tag --annotate "v${version}" --message "Vampire Inbound ${version}"

echo "Tagged v${version}. Release it with: git push --follow-tags" >&2
