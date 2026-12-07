# Changelog: .NET packages

What changes for users of the .NET packages (`Eiva.Fletcher`, `Eiva.Fletcher.Interop`, `Eiva.Fletcher.Server`, `Eiva.Fletcher.GatewayClient` and `Eiva.Fletcher.Model`), by release, newest first. A release tag (`dotnet-v<version>`) needs a section here headed by its version, such as `## 0.7.0-alpha`: the release workflow puts that section into the GitHub Release, and stops before building anything if it is missing. Changes waiting for the next release go under `## Unreleased`; the pull request that bumps the version renames that heading.

## Unreleased

## 0.6.1-alpha

- **Release notes on nuget.org.** Each package's "Release Notes" links to the version's GitHub Release, which shows this file's section for it.

## 0.6.0-alpha (2026-12-03)

### The first release on nuget.org

The first release of the C# / .NET bindings, on nuget.org:

- [Eiva.Fletcher](https://www.nuget.org/packages/Eiva.Fletcher/0.6.0-alpha): publishers, subscribers, the codec and the Arrow tier, over a provider chosen by name (`inprocess`, `fastdds`, `xrce`)
- [Eiva.Fletcher.Interop](https://www.nuget.org/packages/Eiva.Fletcher.Interop/0.6.0-alpha): the P/Invoke surface and the native shim for `linux-x64` and `win-x64`; referenced by `Eiva.Fletcher`
- [Eiva.Fletcher.Server](https://www.nuget.org/packages/Eiva.Fletcher.Server/0.6.0-alpha): the server build of the shim, with Arrow C++ and Fletcher's batcher; add it beside `Eiva.Fletcher` when you want that build
- [Eiva.Fletcher.GatewayClient](https://www.nuget.org/packages/Eiva.Fletcher.GatewayClient/0.6.0-alpha): a managed WebSocket client for the Fletcher gateway
- [Eiva.Fletcher.Model](https://www.nuget.org/packages/Eiva.Fletcher.Model/0.6.0-alpha): the types generated C# refers to

Use them together at the same version. The C# for your messages comes from `protoc-gen-fletcher` 0.6, which [Eiva.Fletcher.Protoc](https://www.nuget.org/packages/Eiva.Fletcher.Protoc/0.6.0-alpha) brings. Every package targets .NET 8 and .NET 10; .NET 8 is out of support, so 0.6 is the last MINOR version to target it.

### If you used a preview

- **From `0.6.0-0.preview.1` on nuget.org:** no API change; move to `0.6.0-alpha`. The preview is unlisted.
- **From an earlier preview build:**
  - **A generated topic splits the proto package on its dots.** For `package nexus.topics.v1;`, service `LivePoints`, method `Snapshot`, the topic is `nexus/topics/v1/LivePoints/Snapshot`, as in C++ and TypeScript, not `nexus.topics.v1/LivePoints/Snapshot`. Regenerate with `protoc-gen-fletcher` 0.6. (D-BIND-180)
  - **New package `Eiva.Fletcher.Server`** carries the server build of the shim; the loader takes it when it is present. (D10C-4, D10C-5)
  - **`SubscriberArrow.SubscribeBatched` needs `Eiva.Fletcher.Server`.** The batching is the shim's; C#'s own batcher is gone, so without the server shim the call is refused. (D10C-7)
  - **`BatchOptions.MaxTimeout` is removed.** (D10C-9)
  - **A failed hand-over reaches the handler** in `BatchStatus.Failure`. (D10C-10)
  - **One `SubscriberArrow` refuses a per-row and a batched subscription to the same topic.** (D10C-6)

### Licence

This Release and every NuGet package carry `LICENSE-EXCEPTION`, the Fletcher Linking Exception, which takes effect with them. (D-BIND-175, D-BIND-200)
