# Changelog: fletcher-xrcedds-pubsub-provider

What changes for users of `fletcher-xrcedds-pubsub-provider`, by release, newest first. A release tag (`xrcedds-pubsub-provider-v<version>`) needs a section here headed by its version, such as `## 0.7.0-alpha`: the release workflow puts that section into the GitHub Release, and stops before building anything if it is missing. Changes waiting for the next release go under `## Unreleased`; the pull request that bumps the version renames that heading.

## Unreleased

- **A `run_tests=True` build has the same package ID as the default.** gtest is now a `test_requires`, so it no longer enters the package ID or the package's dependencies, and binaries built with the tests on, as the release workflow builds them, match what consumers ask for.

## 0.6.0-alpha (2026-12-03)

### Changes to check before upgrading from 0.5.x

- **No API change.**
- **Requires `fletcher-pubsub` and `fletcher-core` 0.6.0-alpha**, as every Fletcher package moves to 0.6 together.
- **New `fPIC` option** on Linux, `True` by default, so the static library can be linked into a shared library such as the C ABI shim. Windows has no such option, and its package IDs are unchanged.
- **Licence files in the package.** The Conan package carries Fletcher's `LICENSE`, `COPYING` and `LICENSE-EXCEPTION` under `licenses/`. `LICENSE-EXCEPTION`, the Fletcher Linking Exception, takes effect with this release. The licence texts of Micro-CDR and the Micro XRCE-DDS Client (Apache-2.0), which the build fetches and compiles in, are under `licenses/vendored/`. (D-BIND-175, D-BIND-201)
