# Changelog: protoc-gen-fletcher

What changes for users of `protoc-gen-fletcher` (the Conan package `fletcher-protoc`, the npm package `@eiva/protoc-gen-fletcher` and the NuGet package `Eiva.Fletcher.Protoc`), by release, newest first. A release tag (`protoc-v<version>`) needs a section here headed by its version, such as `## 0.7.0-alpha`: the release workflow puts that section into the GitHub Release, and stops before building anything if it is missing. Changes waiting for the next release go under `## Unreleased`; the pull request that bumps the version renames that heading.

## Unreleased

- **The Conan package has the plugin when built with Ninja on Windows.** A single-config build on Windows (for example `tools.cmake.cmaketoolchain:generator=Ninja`) packaged no `fletcher-protoc.exe`, so consumers got no `fletcher-protoc::plugin` target. `bin/fletcher-protoc.exe` is now packaged whatever the generator.

## 0.6.1-alpha

- **Release notes with the packages.** `Eiva.Fletcher.Protoc`'s "Release Notes" on nuget.org links to the version's GitHub Release, and `@eiva/protoc-gen-fletcher` carries this file as `CHANGELOG.md`.

## 0.6.0-alpha (2026-12-03)

### Changes to check before upgrading from 0.5.x

- **A generated topic splits the proto package on its dots.** For `package nexus.topics.v1;` with service `LivePoints` and method `Snapshot`, the topic is `nexus/topics/v1/LivePoints/Snapshot` in every generator: C++, C# and TypeScript. In 0.5.x, C++ kept the package as one segment (`nexus.topics.v1/LivePoints/Snapshot`). C++ applications generated from a dotted package with 0.5.x and with 0.6.0-alpha do not see each other, so rebuild them together. A file with no package is unchanged. (D-BIND-180)
- **TypeScript: fewer topic constants.** No topic constant is emitted for a method whose input is a flatten wrapper or a recursive message. Code that imports one no longer compiles; no C++ or C# code used that topic. (D-BIND-182)
- **TypeScript: move with the gateway client.** A generated `.fletcher.ts` file with a pub/sub method now holds a publisher and a subscriber that need `@eiva/fletcher-gateway-client` 0.6. Upgrade the plugin and the client together. (D-BIND-188)
- **New: C# output and a NuGet package.** The plugin generates the C# that the `Eiva.Fletcher` packages consume. `Eiva.Fletcher.Protoc` on nuget.org carries the plugin for linux-x64 and win-x64 and `fletcher/options.proto`, and gives an MSBuild project their paths (`FletcherProtocPlugin`, `FletcherProtoInclude`). You still write the protoc call and bring protoc.
- **Licence:** this Release carries `LICENSE-EXCEPTION`, which takes effect with it. (D-BIND-175)
