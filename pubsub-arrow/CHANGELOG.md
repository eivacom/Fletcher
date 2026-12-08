# Changelog: fletcher-pubsub-arrow

What changes for users of `fletcher-pubsub-arrow`, by release, newest first. A release tag (`pubsub-arrow-v<version>`) needs a section here headed by its version, such as `## 0.7.0-alpha`: the release workflow puts that section into the GitHub Release, and stops before building anything if it is missing. Changes waiting for the next release go under `## Unreleased`; the pull request that bumps the version renames that heading.

## Unreleased

- **A `run_tests=True` build has the same package ID as the default.** gtest is now a `test_requires`, so it no longer enters the package ID or the package's dependencies, and binaries built with the tests on, as the release workflow builds them, match what consumers ask for.

## 0.6.0-alpha (2026-12-03)

### Changes to check before upgrading from 0.5.x

These concern the batched `SubscriberArrow::Subscribe` overload. The per-row API is unchanged.

- **The timeout counts from the previous delivery.** A batch arrives when it is full or when the window's deadline passes: `timeout` after the previous delivery, but never sooner than 1 ms after the window's first row. In 0.5.x the timeout ran from when the batch started filling. Rows lost because no usable schema has arrived are now reported at the deadline, not only when you unsubscribe.
- **New: `BatchOptions::kNoTimeout`.** A batch then arrives only when it is full, and the rest arrives with reason `kClosing` when you unsubscribe.
- **Out-of-range options are refused.** `max_rows` below 1 or a negative `timeout` makes `Subscribe` throw `PubSubError(kInvalidArgument)` before anything is subscribed. A zero timeout is accepted.
- **The callback runs on a thread the subscription owns**, one batch at a time and in window order; never inside `Publish` or on the transport's delivery thread. A callback slower than the data lets finished batches queue up in memory.
- **`Unsubscribe` always ends with one `kClosing` batch.** `Unsubscribe`, or destroying the `SubscriberArrow`, delivers every finished batch and then exactly one `kClosing` batch before it returns, an empty one when nothing is pending. Nothing arrives after it. Two calls return at once instead: one made from inside the subscription's own batch callback, and one made from a thread that is delivering rows on the subscription's own transport, for example inside a per-row callback. The remaining batches, then `kClosing`, still arrive after such a call, so keep what those callbacks use until the `kClosing` batch has arrived. The header and README describe these cases and the closes that can wait on each other.
- **A null `batch` has more causes.** It now also means that no usable schema has arrived yet, or that finishing the batch failed, besides a rejected schema; `rows_dropped` counts the window's rows in every case. A non-null `batch` may have zero rows.
