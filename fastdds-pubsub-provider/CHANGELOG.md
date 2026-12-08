# Changelog: fletcher-fastdds-pubsub-provider

What changes for users of `fletcher-fastdds-pubsub-provider`, by release, newest first. A release tag (`fastdds-pubsub-provider-v<version>`) needs a section here headed by its version, such as `## 0.7.0-alpha`: the release workflow puts that section into the GitHub Release, and stops before building anything if it is missing. Changes waiting for the next release go under `## Unreleased`; the pull request that bumps the version renames that heading.

## Unreleased

- **A `run_tests=True` build has the same package ID as the default.** gtest is now a `test_requires`, so it no longer enters the package ID or the package's dependencies, and binaries built with the tests on, as the release workflow builds them, match what consumers ask for.

## 0.6.0-alpha (2026-12-03)

### Changes to check before upgrading from 0.5.x

- **Fast DDS 3.4.3** instead of 3.4.0, for the security fixes in 3.4.1 to 3.4.3. An application that requires `fast-dds` itself moves to 3.4.3 too. (D-BIND-167)
- **The `lossless` profile blocks a publisher for at most 30 s per sample.** Its `max_blocking_time` was infinite, which Fast DDS 3.4.3 refuses. A reader that stops taking samples now holds each `Publish` for up to 30 s, after which that sample is dropped and logged. (D-BIND-168)
- **An oversized row makes `Publish` throw `PubSubError(kPayloadTooLarge)` on every path.** A row plus attachments past `max_payload_bytes` was dropped with only a log line on the regular (not loaned) path, and `Publish` returned normally. (D-BIND-53)
- **A subscriber that joins late still gets the schema.** The schema channel's reader no longer uses data-sharing, whose reader could drop the one schema sample for a late joiner, leaving a subscription that never delivered. (D-BIND-165)
- **Requires `fletcher-pubsub` and `fletcher-core` 0.6.0-alpha**, as every Fletcher package moves to 0.6 together.
- **New `fPIC` option** on Linux, `True` by default, so the static library can be linked into a shared library such as the C ABI shim. Windows has no such option, and its package IDs are unchanged.
- **Licence files in the package.** The Conan package carries Fletcher's `LICENSE`, `COPYING` and `LICENSE-EXCEPTION` under `licenses/`. `LICENSE-EXCEPTION`, the Fletcher Linking Exception, takes effect with this release. The licence texts of the code Fast DDS vendors (nlohmann-json, filewatch, taocpp-pegtl, Boost) are under `licenses/vendored/`. (D-BIND-175, D-BIND-201)
