# Changelog: fletcher-core

What changes for users of `fletcher-core`, by release, newest first. A release tag (`core-v<version>`) needs a section here headed by its version, such as `## 0.7.0-alpha`: the release workflow puts that section into the GitHub Release, and stops before building anything if it is missing. Changes waiting for the next release go under `## Unreleased`; the pull request that bumps the version renames that heading.

## Unreleased

## 0.6.0-alpha (2026-12-03)

### Changes to check before upgrading from 0.5.x

- **No API change.** The version moves to 0.6 with every other Fletcher package (the shared `MAJOR.MINOR` rule).
- **Licence files in the package.** The Conan package carries Fletcher's `LICENSE`, `COPYING` and `LICENSE-EXCEPTION` under `licenses/`. `LICENSE-EXCEPTION`, the Fletcher Linking Exception, takes effect with this release. (D-BIND-175, D-BIND-201)
