# Fletcher

**Arrow-native row serialization and pub/sub — from the edge to the browser.**

[![License: LGPL v3](https://img.shields.io/badge/License-LGPL_v3-blue.svg)](LICENSE)
[![npm](https://img.shields.io/npm/v/@eiva/fletcher-gateway-client?label=gateway-client)](https://www.npmjs.com/package/@eiva/fletcher-gateway-client)

Fletcher bridges two worlds: **Protocol Buffers** for message definition and **Apache Arrow** for in-memory analytics. You describe your data once in a `.proto` file; a `protoc` plugin generates typed C++, C# and TypeScript code (and Rust readers) that serializes each message into a compact, positional binary row backed by an Arrow schema. Those rows are built for data that *arrives* one row at a time — telemetry streams, event buses, sensor networks — but is *consumed* in columnar batches for analytics, storage, or forwarding.

The same encoded bytes flow unchanged from a microcontroller publishing over DDS, through a server decoding with Apache Arrow C++, to a browser rendering live data over WebSocket — with no format conversion at any hop.

Fletcher began as part of EIVA's upcoming NaviSuite 5 architecture for marine surveying and inspection operations, which adopts a fully Arrow-based data model end to end. Because every customer integrating with NaviSuite 5 needs Fletcher — and because the library is entirely self-contained and useful well beyond the survey-and-inspection domain — we have chosen to open-source it. Fletcher is an integral part of that architecture, so it is continuously maintained and supported; outside contributions are very welcome and actively encouraged.

---

## Contents

- [Why Fletcher](#why-fletcher)
- [How it works](#how-it-works)
- [Languages](#languages)
- [Quick start](#quick-start)
- [Use cases](#use-cases)
- [Repository layout](#repository-layout)
- [Documentation](#documentation)
- [Building from source](#building-from-source)
- [Consuming a released package](#consuming-a-released-package)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [Releasing](#releasing)
- [License](#license)

---

## Why Fletcher

- **Arrow-native from the start.** Every row is defined by an Arrow schema. The generated code, the wire format, and the pub/sub layer all speak Arrow types — no intermediate representations, no impedance mismatch between edge and server.
- **Edge-compatible by default.** The core publish/subscribe path depends only on [nanoarrow](https://arrow.apache.org/nanoarrow/) (~100 KB). Heavyweight Apache Arrow C++ is a separate, server-only tier. Edge binaries stay tiny (publish + subscribe in well under 75 KB of flash).
- **Code generation over boilerplate.** Your `.proto` file is the single source of truth. `protoc-gen-fletcher` emits typed C++ and C# message classes, Arrow view and accessor classes, TypeScript interfaces, and a publisher and subscriber per pub/sub method in all three — no hand-written serialization, no schema drift across languages.
- **Transport-agnostic pub/sub.** One `PubSub` interface decouples encoding from transport. Implementations ship for Fast DDS (desktop/server), Micro XRCE-DDS (MCU/embedded), and WebSocket (browser). Adding MQTT, Zenoh, or a custom transport means implementing that one interface **and registering it under a name**; callers then select it at run time through `ProviderRegistry` — no codec or generated-code changes, and no caller naming a provider type. A driver loaded at run time will arrive through the same call (see [the pub/sub interface specification](docs/pubsub-interface-spec.md) §4).
- **Zero-copy where it matters.** Publishers encode directly into the transport's buffer; subscribers decode in place. The `PositionalWriter`/`PositionalReader` pair runs without allocation on the hot path.
- **Schema transport, not self-description.** The wire format omits field numbers, type tags, and schema hashes — fields are written in schema order with a compact null bitfield. Schemas are delivered to subscribers out-of-band, so there is near-zero per-row overhead (~14 bytes for a typical 10-field row).

## How it works

Fletcher is organized into **two deployment tiers that share one wire format**:

- **Edge tier** (nanoarrow only): generated message classes, the `PubSub` interface, positional I/O, the `Driver` (fan-out / subscriptions), the DDS transport providers, and the WebSocket gateway.
- **Server tier** (adds Apache Arrow C++): the `Codec` for Arrow scalar encode/decode, the `pubsub-arrow` convenience adapter, and generated zero-copy view classes over `RecordBatch`/`Table`.

A row encoded by `PositionalWriter` on an edge device decodes byte-for-byte through `Codec` on a server, and vice versa. Each layer is independent — use the codec without pub/sub, the gateway without DDS, or the full pipeline end to end.

```mermaid
graph TD
    core["fletcher-core<br/>header-only"]
    pubsub["fletcher-pubsub<br/>static lib"]
    arrow_bridge["fletcher-arrow-bridge<br/>static lib"]
    pubsub_arrow["fletcher-pubsub-arrow<br/>static lib"]
    fastdds["fletcher-fastdds-pubsub-provider<br/>static lib"]
    xrcedds["fletcher-xrcedds-pubsub-provider<br/>static lib"]
    protoc(["fletcher-protoc<br/>plugin exe"])
    gateway(["gateway<br/>standalone exe"])
    client[("@eiva/fletcher-gateway-client<br/>npm package")]
    c_abi["fletcher-c-abi<br/>shared library (C ABI)"]
    dotnet[("Eiva.Fletcher, .Interop, .Model<br/>NuGet packages")]
    dotnet_client[("Eiva.Fletcher.GatewayClient<br/>NuGet package")]

    pubsub --> core
    arrow_bridge --> core
    pubsub_arrow --> pubsub
    pubsub_arrow --> arrow_bridge
    fastdds --> pubsub
    fastdds --> core
    xrcedds --> pubsub
    xrcedds --> core
    gateway --> pubsub
    gateway --> core
    c_abi --> pubsub
    c_abi --> fastdds
    c_abi --> xrcedds
    dotnet --> c_abi

    client -. WebSocket .-> gateway
    dotnet_client -. WebSocket .-> gateway
    protoc -. generates code for .-> client
    protoc -. generates code for .-> core
    protoc -. generates code for .-> dotnet
```

Solid edges are build-time (Conan / npm / NuGet) dependencies; dashed edges are runtime (WebSocket) or code-generation relationships. `Eiva.Fletcher.Interop` carries the C ABI shim for `linux-x64` and `win-x64`, so a .NET application links no C++ library of its own. For the full picture see the [Architecture Overview](docs/architecture-overview.md).

## Languages

Every language reads and writes the same positional rows, so a row published in one is read in any other. C++ is the reference; the others reach it through the C ABI (C#) or the WebSocket gateway (TypeScript, and C# when it has no native transport).

| Capability | C++ | C# (.NET) | TypeScript | Rust |
|---|---|---|---|---|
| Generated row classes | yes | yes (`--fletcher_opt=csharp`) | interfaces and schema descriptors (`ts`) | — |
| Encode and decode rows | yes (`core`, `arrow-bridge`) | yes (the C++ codec, through the C ABI) | yes (`@eiva/fletcher-gateway-client`) | — |
| Pub/sub over Fast DDS, Micro XRCE-DDS, in-process | yes | yes (through the C ABI, `Eiva.Fletcher`) | — | — |
| Pub/sub through the WebSocket gateway | the gateway itself | yes (`Eiva.Fletcher.GatewayClient`, no native code) | yes | — |
| Generated publisher and subscriber | yes | yes, native and gateway | yes, gateway | — |
| Batched delivery (Arrow windows) | yes (`pubsub-arrow`) | yes, both transports | yes (decoded rows) | — |
| Arrow view and `RecordBatch` accessor | yes (`accessor`) | yes (`csharp_accessor`) | — | the accessor only (`rust`) |
| Packages | Conan | NuGet | npm | generated source |

**Proven across languages.** Each publisher-to-subscriber pair below exchanges rows on CI and compares them on the receiving side, on Linux and Windows (`gateway-fastdds-ts` on Linux only); the cell names the lane that proves it.

| Publisher ↓ \ Subscriber → | C++ | C# native | C# gateway | TypeScript |
|---|---|---|---|---|
| **C++** | [pubsub-arrow-fastdds](integration-tests/pubsub-arrow-fastdds/README.md) | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) | [gateway-fastdds-ts](integration-tests/gateway-fastdds-ts/README.md) |
| **C# native** | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) |
| **C# gateway** | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) | [gateway-dotnet-end-to-end](integration-tests/gateway-dotnet-end-to-end/README.md) | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) |
| **TypeScript** | [gateway-fastdds-ts](integration-tests/gateway-fastdds-ts/README.md) | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) | [crosslang](integration-tests/gateway-dotnet-crosslang/README.md) | [gateway-end-to-end](integration-tests/gateway-end-to-end/README.md) |

"crosslang" is `gateway-dotnet-crosslang`, which runs a gateway over Fast DDS and a C++, two C# native and a TypeScript peer around the C# gateway client, and compares every field of a row that reaches every mapped type. "C# native" is `Eiva.Fletcher` over the C ABI; "C# gateway" is `Eiva.Fletcher.GatewayClient`. Rust reads `RecordBatch`es only and has no pub/sub.

## Quick start

### 1. Define a message

```protobuf
// telemetry.proto
syntax = "proto3";
package myapp;

import "google/protobuf/empty.proto";

message SensorReading {
    int32  sensor_id        = 1;
    double temperature      = 2;
    string location         = 3;
    optional double humidity = 4;   // nullable in the Arrow schema
}

service SensorFeed {
    rpc Stream(stream SensorReading) returns (google.protobuf.Empty);
}
```

### 2. Generate code

`protoc-gen-fletcher` runs as a normal protoc plugin during your CMake build. For each `.proto` it emits:

| Generated file | Depends on | Contents |
|---|---|---|
| `telemetry.fletcher.pb.h` | nanoarrow only | Arrow schema function, typed row class, publisher/subscriber |
| `telemetry.fletcher.arrow.pb.h` | Apache Arrow C++ | Immutable view class with typed getters, `ToArrowRow()` |
| `telemetry.fletcher.ts` | `@eiva/fletcher-gateway-client` | TypeScript interface, schema descriptor, topic constant, publisher/subscriber — `--fletcher_opt=ts` |
| `telemetry.fletcher.accessor.pb.h` | Apache Arrow C++ | Column-oriented `RecordBatch` accessor (C++) — opt-gated by `--fletcher_opt=accessor` |
| `telemetry.fletcher.rs` | `arrow` crate | Column-oriented `RecordBatch` accessor (Rust) — opt-gated by `--fletcher_opt=rust` |
| `telemetry.fletcher.cs`, `telemetry.fletcher.native.cs` | `Eiva.Fletcher.Model`, `Eiva.Fletcher` | C# row class, schema and topic; native publisher/subscriber — `--fletcher_opt=csharp` (`csharp_model_only` leaves the pair out) |
| `telemetry.fletcher.gateway.cs` | `Eiva.Fletcher.GatewayClient` | C# gateway publisher/subscriber — `csharp_gateway`, with `csharp` (`--fletcher_opt=csharp,csharp_model_only,csharp_gateway` for a gateway-only application) |
| `telemetry.fletcher.arrow.cs`, `telemetry.fletcher.accessor.cs` | `Apache.Arrow`, `Eiva.Fletcher.Model` | C# Arrow view and `RecordBatch` accessor — `csharp_accessor`, with `csharp` (`--fletcher_opt=csharp,csharp_accessor`) |

The accessor rows are emitted only when their `--fletcher_opt` token is passed; they are a read-side, column-oriented way to consume a whole `RecordBatch` (validate once, cast once, then typed zero-copy getters). See the [RecordBatch Accessor Specification](docs/recordbatch-accessor-spec.md) for the full contract and [`protoc/README.md`](protoc/README.md) for wiring the plugin into your build.

### 3. Encode and decode (edge tier — no Arrow C++)

```cpp
#include "telemetry.fletcher.pb.h"

// Build a row with typed, chainable setters.
fletcher_gen::myapp::SensorReading row;
row.set_sensor_id(42)
   .set_temperature(23.5)
   .set_location("Room 101")
   .set_humidity(55.3);

// Encode to a compact positional buffer.
fletcher::EncodedRow encoded = row.Encode();

// Reconstruct from raw bytes.
fletcher_gen::myapp::SensorReading restored(encoded);
```

### 4. Publish and subscribe (over DDS)

```cpp
#include <fletcher/fastdds_pubsub_provider/fast_dds_pubsub_provider.hpp>

auto provider = std::make_shared<fletcher::FastDDSPubSubProvider>();

// Publisher — creates the topic with its Arrow schema, then zero-copy encodes.
fletcher_gen::myapp::SensorFeed_StreamPublisher pub(provider);
pub.Publish(row);

// Subscriber — receives a typed message, decoded from raw bytes.
fletcher_gen::myapp::SensorFeed_StreamSubscriber sub(provider);
sub.Subscribe([](fletcher_gen::myapp::SensorReading msg, fletcher::Attachments att) {
    std::cout << "temperature = " << msg.temperature() << "\n";
});
```

Swap `FastDDSPubSubProvider` for `XrceDDSPubSubProvider` to publish from an MCU/embedded node — the generated publisher/subscriber code is identical. Either one is also selectable **by name at runtime** (`"fastdds"`, `"xrce"`, `"inprocess"`) through `ProviderRegistry`, configured by a `ProviderConfig` whose typed core is `{max_payload_bytes, domain_id}` plus a document in that protocol's own format — Fast DDS's native XML QoS profile, or `key=value` for XRCE.

### 5. Consume in the browser

Run the [`gateway`](gateway/README.md) to expose the pub/sub layer over WebSocket, then use the generated TypeScript subscriber (`--fletcher_opt=ts`) with the client:

```ts
import { FletcherClient } from '@eiva/fletcher-gateway-client';
import { SensorFeed_StreamSubscriber } from './telemetry.fletcher.js';

const client = new FletcherClient({ url: 'ws://localhost:9090' });
await client.connect();

// `row` is typed as the generated ISensorReading interface.
const subscriber = new SensorFeed_StreamSubscriber(client);
await subscriber.subscribe((row, attachments) => {
    console.log(row.temperature, row.location);
});
```

See [`gateway-client-ts/README.md`](gateway-client-ts/README.md) for the full client API, batched delivery and the generated publisher.

### 6. Consume in .NET

Reference the NuGet packages from nuget.org — `Eiva.Fletcher` for native pub/sub (it brings `Eiva.Fletcher.Interop`, the C ABI shim for `linux-x64` and `win-x64`), `Eiva.Fletcher.Model`, and `Eiva.Fletcher.Protoc`, which brings the plugin; the project runs protoc itself, with `Google.Protobuf.Tools`, in a target that runs on every build ([`dotnet/README.package.md`](dotnet/README.package.md) has the project file). With `--fletcher_opt=csharp` the generated publisher and subscriber are the C++ pair's, in C#:

```csharp
using Eiva.Fletcher;
using Fletcher.Gen.Myapp;

using PubSubProviderHandle provider = ProviderRegistry.Create(ProviderSelector.Parse("fastdds"), new ProviderConfig());

using var subscriber = new SensorFeed_StreamSubscriber(provider);
using Subscription subscription = subscriber.Subscribe((reading, attachments) =>
    Console.WriteLine($"temperature = {reading.Temperature}"));

using var publisher = new SensorFeed_StreamPublisher(provider);
publisher.Publish(new[] { new SensorReading { SensorId = 42, Temperature = 23.5, Location = "Room 101" } });
```

An application without a native transport uses `Eiva.Fletcher.GatewayClient` instead: the same rows through a gateway, with no native code (`--fletcher_opt=csharp,csharp_model_only,csharp_gateway`). See [`dotnet/README.md`](dotnet/README.md) for the packages, targets (`net8.0`, `net10.0`, NativeAOT) and platform floors.

## Use cases

- **Telemetry capture.** Sensors, devices and services stream measurements that must be serialized and transported reliably over a local network. Fletcher gives you low per-row overhead, reliable DDS delivery, and guaranteed publisher/subscriber schema agreement.
- **Edge and embedded devices.** MCUs and embedded gateways publish Arrow-typed data without linking Apache Arrow C++ — the nanoarrow tier plus XRCE-DDS fits in a tiny footprint, and an XRCE-DDS Agent bridges the data into the full DDS network where desktop/server subscribers consume it.
- **Browser visualization.** Live data reaches browser clients over WebSocket. The pure-TypeScript codec decodes the positional wire format into typed objects with no WASM requirement, and schemas are delivered automatically on subscription.
- **.NET applications.** Desktop and server applications in C# publish and subscribe on the same DDS network as the C++ nodes, through the C ABI, or reach it through the gateway with no native code; generated C# classes and Arrow accessors read the rows, one at a time or as `RecordBatch`es.

## Repository layout

Each top-level directory is an independent component with its own version, CI workflow, and release cycle. Most are Conan packages; a few are standalone executables, TypeScript libraries or NuGet packages.

| Directory | Artifact | Type |
|---|---|---|
| [`core/`](core/README.md) | `fletcher-core` (Conan) | header-only library — positional I/O, envelope, types |
| [`pubsub/`](pubsub/README.md) | `fletcher-pubsub` (Conan) | static library — `PubSubProvider` interface, `Publisher`/`Subscriber`, schema transport |
| [`arrow-bridge/`](arrow-bridge/README.md) | `fletcher-arrow-bridge` (Conan) | static library — server-side `Codec`, `BatchDecoder`, `ArrowRowView` |
| [`pubsub-arrow/`](pubsub-arrow/README.md) | `fletcher-pubsub-arrow` (Conan) | static library — Arrow C++ convenience over the nanoarrow provider |
| [`fastdds-pubsub-provider/`](fastdds-pubsub-provider/README.md) | `fletcher-fastdds-pubsub-provider` (Conan) | static library — Fast DDS transport |
| [`xrcedds-pubsub-provider/`](xrcedds-pubsub-provider/README.md) | `fletcher-xrcedds-pubsub-provider` (Conan) | static library — Micro XRCE-DDS transport |
| [`protoc/`](protoc/README.md) | `fletcher-protoc` (Conan), `@eiva/protoc-gen-fletcher` (npm), `Eiva.Fletcher.Protoc` (NuGet) | application — the `protoc-gen-fletcher` plugin |
| [`gateway/`](gateway/README.md) | `gateway` exe | standalone WebSocket server (no Conan package) |
| [`gateway-client-ts/`](gateway-client-ts/README.md) | `@eiva/fletcher-gateway-client` (npm) | TypeScript client library |
| [`c-abi/`](c-abi/README.md) | `fletcher-c-abi` (shared library, shipped inside `Eiva.Fletcher.Interop`) | the binding ABI: one pure C surface over the codec and pub/sub, for .NET and later bindings |
| [`dotnet/`](dotnet/README.md) | `Eiva.Fletcher`, `.Interop`, `.Model`, `.GatewayClient` (NuGet) | the .NET binding: native pub/sub through the C ABI, the generated-code model, the managed gateway client |

Each component's `README.md` covers how to build, test, and consume it. `gateway/` ships only an exe — consumers integrate through its WebSocket protocol, not a linkable artifact. `c-abi/` is not released on its own: its shim ships in `Eiva.Fletcher.Interop`.

## Documentation

The [`docs/`](docs/README.md) directory holds the full architecture documentation. Start with the overview and drill in as needed:

| Document | What it covers |
|---|---|
| [Architecture Overview](docs/architecture-overview.md) | Vision, design principles, two-tier architecture, components, data flow |
| [Component & Dependency Diagram](docs/component-diagram.md) | System context, component detail, dependency graph |
| [Data Flow Diagrams](docs/data-flow-diagrams.md) | Encode/decode, publish/subscribe, schema transport, browser delivery |
| [Wire Format Specification](docs/wire-format-specification.md) | Positional wire format, proto→Arrow type mapping, nullability, envelope |
| [RecordBatch Accessor Specification](docs/recordbatch-accessor-spec.md) | Column-oriented C++/Rust/C# accessors (`--fletcher_opt=accessor` / `rust` / `csharp_accessor`): validation, getters, parity |
| [Technology Decision Log](docs/technology-decisions.md) | Rationale for the key technology choices (TD-001 … TD-009) |

The proto→Arrow type mapping and the `(fletcher.flatten)` schema-flattening option are documented in [`docs/fletcher-options.md`](docs/fletcher-options.md) and the wire-format spec.

## Building from source

### Prerequisites

- **CMake** 3.20+ (the Micro XRCE-DDS provider needs it)
- **Conan** 2
- A **C++20** compiler (GCC 12+, Clang 15+, or MSVC 2022)
- **Node.js** 24+ (only for `gateway-client-ts`)
- **.NET SDK** 10 (only for `dotnet/`; the libraries target `net8.0` and `net10.0`, and `dotnet/global.json` pins the SDK band)

A ready-to-use devcontainer (CMake, Conan, GCC 13, Node, formatters) lives at [`.devcontainer/`](.devcontainer/) — see [CONTRIBUTING.md](CONTRIBUTING.md#development-environment) for "Reopen in Container" and manual-Docker instructions.

### C++ components

There is no top-level build — each component is created independently into the local Conan cache, and downstream components resolve against it. Build in dependency order:

```bash
conan create core/.                    --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release
conan create arrow-bridge/.            --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release
conan create pubsub/.                  --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release
conan create pubsub-arrow/.            --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release
conan create protoc/.                  --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release
conan create fastdds-pubsub-provider/. --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release
conan create xrcedds-pubsub-provider/. --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release
```

Each `conan create` builds and runs that component's tests. Profiles for Linux (GCC 13) and Windows (MSVC 194) live in [`.conan-profiles/`](.conan-profiles/).

### TypeScript client

```bash
cd gateway-client-ts
npm install
npm test          # vitest suite
npm run build     # tsc compilation
```

### .NET binding

The packages call the C ABI shim, so build `c-abi/` into the Conan cache first (after the C++ components above), then the .NET solution; the tests load the shim you name, and the copy-oracle tests load the test-only probe shim built beside it (`with_probe_shim`):

```bash
conan create integration-tests/copy-probe --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release
conan create c-abi/. --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release -o "&:with_probe_shim=True"
conan create c-abi/. --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release -o "&:variant=server"
(cd c-abi && conan build . --build=missing -pr:a=.conan-profiles/Linux-gcc13-x86_64-Release -o "&:variant=server" -o "&:run_tests=True" -c tools.build:skip_test=True)
cd dotnet
dotnet build Fletcher.slnx -c Release
dotnet test Fletcher.slnx -c Release -p:FletcherNativeShim=<path to libfletcher-c-abi.so or fletcher-c-abi.dll> -p:FletcherProbeShim=<path to libfletcher-c-abi-probe.so or fletcher-c-abi-probe.dll> -p:FletcherServerShim=<path to libfletcher-c-abi-server.so or fletcher-c-abi-server.dll> -p:FletcherHandoverFaultShim=<path under c-abi/build to libfletcher-c-abi-handover-fault.so or fletcher-c-abi-handover-fault.dll>
```

[`dotnet/README.md`](dotnet/README.md) has the details (the probe shim, NativeAOT, locked restores).

## Consuming a released package

Each Conan-package component attaches two archives to its GitHub Release — one per build profile:

| File | Built for |
|---|---|
| `fletcher-<component>-linux-conan-package.tgz` | Linux x86_64, GCC 13, libstdc++ (release) |
| `fletcher-<component>-windows-conan-package.tgz` | Windows x86_64, MSVC 194 (release) |

Each archive is a `conan cache save` export (recipe revision + built binary).

### Install all packages at once

The scripts below download all seven Conan packages from their GitHub Release tags and restore them into the local Conan cache in one step. **If you don't specify a version, each component is fetched at its latest release**; pass one or more `component=version` pins to override individual components — anything you don't pin still uses its latest release. Both require the [GitHub CLI](https://cli.github.com) (`gh`) and Conan 2.

**Linux / Git Bash** — [`scripts/install-conan-packages.sh`](scripts/install-conan-packages.sh):

```bash
# Each component at its latest release (platform auto-detected)
./scripts/install-conan-packages.sh

# Pin one or more components (space-separated component=version);
# any component you don't pin still uses its latest release
./scripts/install-conan-packages.sh \
  core=0.3.1-alpha pubsub=0.3.1-alpha fastdds-pubsub-provider=0.3.2-alpha
```

**Windows PowerShell** — [`scripts/install-conan-packages.ps1`](scripts/install-conan-packages.ps1):

```powershell
# Each component at its latest release
.\scripts\install-conan-packages.ps1

# Pin one or more components (hashtable entries); any component you don't pin
# still uses its latest release
.\scripts\install-conan-packages.ps1 -Pin @{
    "core"                    = "0.3.1-alpha"
    "pubsub"                  = "0.3.1-alpha"
    "fastdds-pubsub-provider" = "0.3.2-alpha"
}
```

### Install a single package manually

```bash
gh release download core-v0.3.1-alpha --repo eivacom/Fletcher \
  --pattern 'fletcher-core-linux-conan-package.tgz'
conan cache restore fletcher-core-linux-conan-package.tgz
```

```python
# In your conanfile.py:
self.requires("fletcher-core/0.6.0-alpha")
```

`conan cache restore` registers the package under the exact profile it was built with. To target a different profile, build from source with `conan create <component>` against a Fletcher checkout.

The `gateway-client-ts` package is published to npm as [`@eiva/fletcher-gateway-client`](https://www.npmjs.com/package/@eiva/fletcher-gateway-client) (`npm install @eiva/fletcher-gateway-client`), and the code generator as [`@eiva/protoc-gen-fletcher`](https://www.npmjs.com/package/@eiva/protoc-gen-fletcher); use the same `MAJOR.MINOR` of both.

### .NET packages

The .NET binding is on [nuget.org](https://www.nuget.org/packages/Eiva.Fletcher): `Eiva.Fletcher`, `Eiva.Fletcher.Interop`, `Eiva.Fletcher.Model` and `Eiva.Fletcher.GatewayClient` share one version, and the code generator `Eiva.Fletcher.Protoc` has their `MAJOR.MINOR`. Every version so far is a prerelease (`-alpha`): reference it exactly, or pass `--prerelease` to `dotnet add package`.

```bash
dotnet add package Eiva.Fletcher --prerelease
dotnet add package Eiva.Fletcher.Model --prerelease
dotnet add package Eiva.Fletcher.Protoc --prerelease
```

`Eiva.Fletcher.Protoc` brings the plugin, not protoc: the project adds `Google.Protobuf.Tools` and a target that runs protoc on every build, as [`dotnet/README.package.md`](dotnet/README.package.md) shows. The GitHub Release of each `dotnet-v` and `protoc-v` tag carries the same files.

## Roadmap

Fletcher is at an early (`0.6.x-alpha`) stage. Planned work, roughly in priority order:

- **Dynamically loadable transport plugins.** Make transport providers (Fast DDS, XRCE-DDS, …) **loadable** at runtime as plugins, so an application can pick a transport without compile-time coupling to its library. Runtime *selection* among the providers a build links in already ships — by name, through `ProviderRegistry`, with the provider configured by an opaque per-protocol document. What is still ahead is the loading itself, and with it the freedom from linking the transport's library at all.
- **Native pub/sub for Node.js.** A Node-API add-on over the C ABI (`c-abi/`, the surface the .NET binding uses), so Node services publish and subscribe over Fast DDS, Micro XRCE-DDS or in-process without a gateway, with the same generated TypeScript. Browsers cannot speak DDS (no raw UDP), so they keep reaching pub/sub through the gateway.
- **A protocol bridge service.** A standalone service that loads two transport plugins and bridges traffic between them — e.g. relay XRCE-DDS telemetry from an embedded segment onto a Fast DDS backbone, or DDS onto WebSocket — without bespoke glue code.
- **GeoArrow-compliant schemas.** Ship reference `.proto` definitions for geometry types that, via the `(fletcher.flatten)` option, generate [GeoArrow](https://geoarrow.org/)-compliant Arrow schemas out of the box.
- **Conan Center distribution.** Build and publish the Fletcher Conan packages to [Conan Center](https://conan.io/center) so consumers can depend on them without restoring release archives manually.

## Contributing

Contributions are welcome under the project's LGPL-3.0-or-later license. See [CONTRIBUTING.md](CONTRIBUTING.md) for the development environment, coding conventions (license headers, namespaces, naming, formatting), and the pull-request workflow, including [what a PR must pass](CONTRIBUTING.md#what-a-pr-must-pass) to merge and what to run before you push. Open an issue first for non-trivial changes.

## Releasing

Releases are cut by maintainers by pushing a **component-prefixed git tag** (`<component>-v<MAJOR>.<MINOR>.<PATCH>[-<pre-release>]`). The matching `cd.<component>.yml` workflow builds on Windows + Linux and, on success, creates a GitHub Release with the artifacts attached (and publishes to npm or nuget.org where the component has a package there, by Trusted Publishing from a protected environment).

| Component | Tag prefix | Version source |
|---|---|---|
| `core/` … `xrcedds-pubsub-provider/` (the 6 Conan libraries) | `<component>-v` | `<component>/conanfile.py` |
| `protoc/` (also `@eiva/protoc-gen-fletcher` on npm and `Eiva.Fletcher.Protoc` on nuget.org) | `protoc-v` | `protoc/conanfile.py` |
| `gateway/` | `gateway-v` | `gateway/VERSION` |
| `gateway-client-ts/` | `gateway-client-v` | `gateway-client-ts/package.json` |
| `dotnet/` (the five NuGet packages, with the C ABI shims) | `dotnet-v` | `dotnet/Directory.Build.props` |

For the Conan, gateway and dotnet components the tag version **must match** the version source (CI verifies and fails fast otherwise). Pre-release suffixes (`-alpha`, `-beta`, `-rc1`, …) are part of the version and, for the two npm packages, select the dist-tag. While a package has no stable version, an `-alpha` goes to `latest` instead of `alpha`, so a plain `npm install` gets the newest release; other suffixes stay on their own dist-tag.

### Release notes — each component's `CHANGELOG.md`

Every component keeps a `CHANGELOG.md` in its folder, beside its version source, with one section per released version (`## 0.7.0-alpha`), newest first. A pull request that changes what a component's users see adds a line under that file's `## Unreleased`, saying what to check before upgrading; the pull request that bumps the version renames `## Unreleased` to the new version. The release workflow reads the tag's section first and **fails before building anything if the section is missing or empty**. A fix release with nothing else to say still gets its one-line section. The GitHub Release then shows the package links, that section, and GitHub's list of the pull requests merged since the component's previous tag. On nuget.org, each package's "Release Notes" is a link to that Release; each npm package carries its component's `CHANGELOG.md`.

### Version scheme — `MAJOR.MINOR` signals compatibility

Every Fletcher component follows `MAJOR.MINOR.PATCH`, and **`MAJOR.MINOR` is a cross-component compatibility marker**: all components that share the same `MAJOR.MINOR` are designed, built, and tested to interoperate as one coherent set. Components carrying the same `MAJOR.MINOR` — regardless of their individual `PATCH` levels — are guaranteed compatible across the build graph (Conan dependencies), the wire format, and the generated-code / gateway-client contracts. The current line is **`0.6.x-alpha`**.

- **`MAJOR` / `MINOR` — moves in lockstep.** A new compatibility series is cut by bumping every component to the same new `MAJOR.MINOR` (e.g. `0.3.x` → `0.4.x`), even components with no source change, so the shared line stays unambiguous. A `MAJOR` bump signals a breaking change to a public API, the wire format, or the gateway protocol; a `MINOR` bump signals backward-compatible additions within the series. Mixing components from different `MAJOR.MINOR` lines is unsupported.
- **`PATCH` — moves independently per component.** Bug fixes and other changes that preserve compatibility within the current series advance only the affected component's `PATCH`. So `fletcher-core/0.3.2-alpha` and `fletcher-pubsub/0.3.5-alpha` are an expected, supported combination; their matching `0.3` says they belong together.

In short: **match `MAJOR.MINOR` across the packages you combine; let `PATCH` float.** The pinned `self.requires("fletcher-…/0.3.0-alpha")` lines in each `conanfile.py` record the exact set a release was validated against, while the shared `0.3` is the compatibility contract.

### Shipping a bug fix (patch bump)

A bug fix stays *within* the current compatibility series, so it touches only the affected component's `PATCH`. Crucially, **the fix is branched from the release tag being patched — not from `main`** — because `main` has usually moved on (newer patches, or work toward a future series) and you want to ship the fix on top of *exactly* what was released, with nothing else pulled in:

1. **Branch off the release tag** for the version you are patching — e.g. `git switch -c hotfix/pubsub-0.3.1 pubsub-v0.3.0-alpha`. This gives you the released tree and nothing newer.
2. **Fix and test** the change on that branch. Do not touch the `MAJOR.MINOR` of the component or anything else in the tree.
3. **Bump the `PATCH`** in that component's version source (`conanfile.py`, `gateway/VERSION`, or `package.json`) — e.g. `fletcher-pubsub/0.3.0-alpha` → `0.3.1-alpha`, and give the fix a section in that component's `CHANGELOG.md` (`## 0.3.1-alpha`). Leave the other components alone.
4. **Tag the new patch and release.** Push the tag (`pubsub-v0.3.1-alpha`); CI verifies the tag matches the version source, builds on Windows + Linux, and publishes the artifact. The release ships straight from the hotfix branch.
5. **Cherry-pick the fix back into `main`** (`git cherry-pick <fix-commit>`) so the fix is not lost in the next series. If `main` is already on a newer version, carry over only the code fix — resolve the version-source bump to whatever `main`'s component version should be (don't blindly overwrite it with `0.3.1-alpha`).

Because the `MAJOR.MINOR` is unchanged, `fletcher-pubsub/0.3.1-alpha` drops straight into any existing `0.3.x` deployment — consumers that float `PATCH` pick it up with no coordination. Only bump a dependant's pinned `self.requires(...)` if it must adopt the fix immediately; otherwise the shared `0.3` already guarantees compatibility.

### Implementing a breaking change

A breaking change — to a public API, the wire format, or the gateway protocol — requires a new `MAJOR.MINOR` series. The work does **not** have to land in one atomic commit across all nine packages; instead it is developed and shipped as **pre-release (`-alpha` / `-beta`) packages**, and the rule that *all* `MAJOR.MINOR` numbers match is relaxed **only during that development phase**:

1. **Branch** off `main` for the breaking work — e.g. `feature/0.4-typed-envelope`.
2. **Bump the leading components** to the new series as **pre-releases** as they change — e.g. `fletcher-core/0.4.0-alpha`, then `fletcher-pubsub/0.4.0-alpha` once it adopts the new core. Components that have not yet been migrated may remain on the previous series (`0.3.x`). **During development the `MAJOR.MINOR` numbers are allowed to diverge** across the tree — this is expected while the new series is being built out.
3. **Iterate** through `-alpha` → `-beta` → `-rc` pre-releases as the change stabilizes. Pre-release packages are explicitly opt-in for consumers (Conan requires `include_prerelease`; npm uses the matching dist-tag, except that `-alpha` goes to `latest` until there is a stable version), so divergence here never reaches anyone consuming official releases.
4. **Promote to an official release** only once **every** component has been migrated onto the new line and the whole set is green. At promotion the divergence must be resolved: **all components are aligned to the same `MAJOR.MINOR`** (e.g. the entire tree is on `0.4.x`), the pinned `self.requires(...)` lines are re-pinned to the new series, and the pre-release suffix is dropped (or advanced to the agreed release suffix). The lockstep-`MAJOR.MINOR` invariant is therefore enforced for **official releases only** — pre-releases are the staging ground where the new series is assembled.

The guiding rule: **official releases always have matching `MAJOR.MINOR` across the packages; pre-release (`-alpha`/`-beta`) series may diverge while a breaking change is under construction, and the divergence is closed at promotion.**

## License

Fletcher is licensed under the **GNU Lesser General Public License v3.0 or later** (LGPL-3.0-or-later). The full text is in [`LICENSE`](LICENSE), and every source file carries an `SPDX-License-Identifier: LGPL-3.0-or-later` header.

LGPL-3.0 incorporates GPL-3.0 by reference; the GPL-3.0 text is in [`COPYING`](COPYING). Copyright is held collectively by "The Fletcher Authors" listed in [`AUTHORS`](AUTHORS). The project was started by EIVA A/S in 2026 and is open to outside contributions under the same license.

Third-party code vendored under `pubsub/third_party/nanoarrow/` (nanoarrow, including the bundled flatcc sources) is distributed under its own upstream licenses and is not re-licensed by Fletcher.

**Fletcher Linking Exception.** [`LICENSE-EXCEPTION`](LICENSE-EXCEPTION) (version 1.1) is an additional permission under GPL-3.0 section 7 that EIVA A/S gives for Fletcher, approved by EIVA A/S legal counsel. It permits you to convey an application built with Fletcher's .NET assemblies (`Fletcher`, `Fletcher.Interop`, `Fletcher.Model`, `Fletcher.GatewayClient`), unmodified as a Release ships them, under terms of your choice, including when NativeAOT, ReadyToRun, single-file publishing or trimming compiles them into your executable: LGPL sections 4(d) and 4(e) do not apply to those assemblies, while 4(a) to 4(c) still do. It also lets you use, modify and convey under your own terms the code generated from `protoc/include/fletcher/options.proto` and the files `protoc-gen-fletcher` writes from your definitions, within the limits its sections 2 and 3 state. It is packed beside `LICENSE` and `COPYING` in every Fletcher package (the six NuGet packages, the two npm packages, the Conan packages and the gateway archives), as part of Fletcher's licence as a whole, and attached to the `dotnet-v*` and `protoc-v*` Releases; it takes effect for a Release that EIVA A/S publishes with it beside `LICENSE` and `COPYING` (its section 9). A modified assembly, Fletcher's C++ libraries, its native shims (and so the package `Eiva.Fletcher.Server`, which carries only a shim, although it carries the text too) and `@eiva/fletcher-gateway-client` stay under the LGPL alone. One limitation is stated: whether LGPL sections 4(b) and 4(c) can be met for single-file, mobile or embedded builds is unresolved, and the exception does not relax them. EIVA A/S's copy in this repository and its Releases is the authoritative text; a copy changed by anyone else does not alter it. The earlier public draft (v1.0) in this repository's history was never in force.

**Code samples.** The code samples in Fletcher's Markdown documentation (README files and `docs/`) are also licensed under [MIT-0](https://spdx.org/licenses/MIT-0.html) (`SPDX-License-Identifier: MIT-0`), so you may copy them into your own code without conditions. Source files in the repository keep their LGPL headers.
