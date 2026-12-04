# Changelog: Fletcher gateway

What changes for users of the Fletcher gateway (the Conan package `fletcher-gateway` and the Release archives), by release, newest first. A release tag (`gateway-v<version>`) needs a section here headed by its version, such as `## 0.7.0-alpha`: the release workflow puts that section into the GitHub Release, and stops before building anything if it is missing. Changes waiting for the next release go under `## Unreleased`; the pull request that bumps the version renames that heading.

## Unreleased

## 0.6.0-alpha (2026-12-03)

### Changes to check before upgrading from 0.5.x

- **`create_topic` takes the schema as `schemaIpc`.** A publisher can now announce the schema as its Arrow IPC bytes in base64 (`schemaIpc`) as well as the JSON `schema` descriptor. Only `schemaIpc` is full fidelity, and it wins when both are sent. The JSON form keeps top-level scalar fields only and drops nullability and field numbers. A topic announced that way is declared differently from the same generated schema published by a native C++ or C# publisher, and the second of the two declarations is refused as a schema conflict. `@eiva/fletcher-gateway-client` 0.6 with code from `protoc-gen-fletcher` 0.6 sends `schemaIpc`, and so does the C# gateway client. The JSON form stays for existing clients. (D-BIND-112)
- **A failed `subscribe` leaves nothing behind.** When the gateway cannot build the reply to a `subscribe`, it releases the subscription before sending the error, so a client told "error" never holds a live subscription it has no id for. (D-BIND-123)
- **Platform requirements are now stated.** Linux: glibc 2.38 and the GCC 13 C++ runtime or newer (for example Ubuntu 24.04, Debian 13, RHEL 10). Windows: the Visual C++ 2015-2022 redistributable (x64), 14.40 or newer. (D-BIND-172)
- **Four licence files in each archive:** `LICENSE`, `COPYING`, `LICENSE-EXCEPTION` and `THIRD-PARTY-LICENSES.txt`. Keep them with the binary if you redistribute the gateway.
