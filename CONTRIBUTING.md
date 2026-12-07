# Contributing to Fletcher

Thank you for your interest in contributing. Fletcher is an LGPL-3.0-or-later project and welcomes contributions from the community.

## Before you start

- Open an issue first for non-trivial changes so the approach can be discussed before you invest time coding.
- For small fixes (typos, obvious bugs) a PR without a prior issue is fine.

## Development environment

Fletcher's build toolchain lives entirely inside the devcontainer at `.devcontainer/`. All component READMEs assume you are working inside it.

**VS Code** — open the repo root and select *Reopen in Container*. CMake, Conan, GCC 13, Node and the formatters are preinstalled in the image.

**Manual Docker** — build the image once and mount the repo:

```bash
docker build -t fletcher-build .devcontainer
docker run --rm -it -v $(pwd):/workspace -w /workspace fletcher-build bash
```

Conan profiles live in [`.conan-profiles/`](.conan-profiles/) and are referenced by relative path (`-pr:a=../.conan-profiles/<profile>`), so no profile-install step is needed. Then follow the individual component `README.md` for build and test commands.

## Repository layout

Each top-level directory is an independent component with its own version, CI workflow, and release cycle. A change that touches more than one component should be split into separate PRs unless the components must be updated atomically.

| Directory | Artifact |
|---|---|
| `core/` | `fletcher-core` (Conan, header-only) |
| `pubsub/` | `fletcher-pubsub` (Conan, static lib) |
| `arrow-bridge/` | `fletcher-arrow-bridge` (Conan, static lib) |
| `pubsub-arrow/` | `fletcher-pubsub-arrow` (Conan, static lib) |
| `fastdds-pubsub-provider/` | `fletcher-fastdds-pubsub-provider` (Conan, static lib) |
| `xrcedds-pubsub-provider/` | `fletcher-xrcedds-pubsub-provider` (Conan, static lib) |
| `protoc/` | `fletcher-protoc` (Conan, application), `@eiva/protoc-gen-fletcher` (npm), `Eiva.Fletcher.Protoc` (NuGet) |
| `gateway/` | `gateway` (standalone executable) |
| `gateway-client-ts/` | `@eiva/fletcher-gateway-client` (npm) |
| `c-abi/` | `fletcher-c-abi` (shared library, shipped inside `Eiva.Fletcher.Interop`) |
| `dotnet/` | `Eiva.Fletcher`, `Eiva.Fletcher.Interop`, `Eiva.Fletcher.Model`, `Eiva.Fletcher.GatewayClient` (NuGet) |

## Coding conventions

### License headers

Every tracked source file must carry these two lines within its first ten lines, using the right comment prefix for the language (`//` for C/C++/C#/TypeScript/Protobuf, `#` for Python/CMake/YAML/Dockerfile):

```
// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) <year> The Fletcher Authors
//
```

MSBuild and solution files (`.csproj`, `.props`, `.targets`, `.slnx`) are XML and carry the two lines in one comment, before the root element:

```xml
<!-- SPDX-License-Identifier: LGPL-3.0-or-later
     Copyright (C) <year> The Fletcher Authors
-->
```

Use a `.slnx` solution, not a `.sln`: the old format cannot hold a comment. The `license-headers` CI job checks every tracked file on each PR and will block merge if the headers are missing. Files that genuinely cannot carry a header (binary formats, strict-JSON files like `package.json`) must be added to the denylist in `.github/workflows/ci.license-headers.yml`.

### C++ style

- All first-party code lives under `namespace fletcher { ... }`.
- Public headers go under `include/fletcher/<component_snake>/` and are consumed as `#include <fletcher/<component_snake>/<header>.hpp>`.
- CMake targets follow the `<conan-name>::<conan-name>` pattern (e.g. `fletcher-core::fletcher-core`).
- Public-API functions whose return value is always meaningful to use are marked `[[nodiscard]]` (encode/decode results, subscription IDs, schema copies, serialized buffers, query results). Silently discarding such a return is a bug.

### Naming

| Ecosystem | Pattern | Example |
|---|---|---|
| Conan package | `fletcher-<component>` | `fletcher-core` |
| npm package | `@eiva/fletcher-<component>`, `@eiva/protoc-gen-fletcher` | `@eiva/fletcher-gateway-client` |
| NuGet package | `Eiva.Fletcher` or `Eiva.Fletcher.<Part>`; the C# namespace is the package's name | `Eiva.Fletcher.GatewayClient` |
| Generated C# namespace | `Fletcher.Gen.<Package>`, one PascalCase part per proto package part | `Fletcher.Gen.Myapp` |
| CMake target | `<conan-name>::<conan-name>` | `fletcher-core::fletcher-core` |

## Submitting a pull request

1. Fork the repository and create a branch off `main`.
2. Make your changes. Keep each PR focused on a single component.
3. Ensure all new source files carry the license header (the CI check will catch missing ones).
4. Update the relevant component `README.md` if you are changing the public API or build instructions.
5. If the change is one the component's users will notice, add a line under `## Unreleased` in its `CHANGELOG.md`, saying what to check before upgrading.
6. Open a PR against `main`. Fill in the PR template checklist.

CI runs automatically on every PR. All checks must pass before a maintainer will review.

### What a PR must pass

A PR merges only when the `pr_gate` check is green, someone other than its last pusher has approved it (a new push dismisses earlier approvals), and every review thread is resolved; it is then squash-merged. `pr_gate` is the one required check. It is the last job of `ci.pr` and fails if any job below failed. A job whose paths a PR does not touch is skipped, and a skipped job counts as a pass.

| Job in `ci.pr` | Runs when | Checks |
|---|---|---|
| Component builds and tests | that component's folder (or its workflow) changed | it builds and its tests pass, on Linux and Windows |
| Integration lanes | a component they use changed | the cross-component and cross-language suites |
| `package-consumer` | the .NET, gateway or generator packages changed | the packages install and work as a consumer gets them |
| `format-check-cpp` | a `.cpp`, `.hpp`, `.h`, `.c` or `.cc` file, or `.clang-format`, changed | `clang-format-18 --dry-run --Werror` |
| `format-check-cs` | anything under `dotnet/` or `integration-tests/**/dotnet/` changed | `dotnet format --verify-no-changes --severity warn` |
| `format-check-ts` | a `.ts`, `.tsx`, `.js`, `.mjs`, `.cjs` or `.json` file, or the Prettier config, changed | `prettier@3.3.3 --check` |
| `license-headers` | every PR | every tracked file carries the two-line header |
| `action-lint` | anything under `.github/` changed | the workflows pass actionlint 1.7.12, and the tests of `.github/actions/` pass |

Two checks run but do not block a merge: `ci.check-caller-tier-mapping` (when the CallerTier suites change) and Copilot's review. Read both anyway.

### Before you push

The devcontainer has the pinned tools, so these run as CI runs them:

- **Format what you changed.** C and C++: `clang-format -i <files>` (clang-format 18). C#: `dotnet format Fletcher.slnx --severity warn` in `dotnet/`, and `dotnet format <project>.csproj` for a changed integration suite. TypeScript, JavaScript and JSON: `npx prettier@3.3.3 --write '**/*.{ts,tsx,js,mjs,cjs,json}' --ignore-path .prettierignore`, or format on save in VS Code.
- **Give every new file the licence header** (see [License headers](#license-headers)). A file that cannot carry one goes on the denylist in `.github/workflows/ci.license-headers.yml`, in the same PR.
- **Changed a workflow or an action?** Run actionlint (`docker run --rm -v "$PWD:/repo" -w /repo rhysd/actionlint:1.7.12 -ignore 'unexpected key .queue. for .concurrency.'`), and the `test.sh` of any action you changed under `.github/actions/`.
- **Changed something users will notice?** Add a line under `## Unreleased` in the component's `CHANGELOG.md` (step 5 above). No check enforces it on a PR, but a release whose version has no section there stops before building.
- **Don't commit build output or caches.** `license-headers` refuses any tracked file without a header, a stray binary included.

## Commit messages

Use a short imperative subject line (≤ 72 characters). Reference an issue number when relevant (`Closes #N`). No strict format is enforced beyond that.

## Releases

Releases are cut by maintainers by pushing a component-prefixed git tag (`<component>-v<version>`). Contributors do not need to tag — bump the version in `conanfile.py` (`package.json` for `gateway-client-ts`, `Directory.Build.props` for `dotnet/`) in your PR, rename `## Unreleased` in the component's `CHANGELOG.md` to the new version, and a maintainer will tag after merge. The release fails before building if the tag's version has no section there.

## License

By submitting a contribution you agree that your work will be distributed under the [LGPL-3.0-or-later](LICENSE) license and that you are entitled to make it available under those terms. Add your name or organisation to [`AUTHORS`](AUTHORS) in your first PR if you would like to be listed.

A contribution to `dotnet/src/`, `protoc/` or `protoc/include/fletcher/options.proto` is also made under the Fletcher Linking Exception in [`LICENSE-EXCEPTION`](LICENSE-EXCEPTION) and under any later version of it that EIVA A/S publishes, so that the exception covers your contribution as it covers the rest of those parts. The exception, approved by EIVA A/S legal counsel, permits conveying an application built with Fletcher's unmodified .NET assemblies under its author's own terms (LGPL sections 4(d) and 4(e) aside, 4(a) to 4(c) kept), and puts the code generated from `options.proto` and the generator's output under the consumer's own terms; native libraries, the C++ libraries and `@eiva/fletcher-gateway-client` stay under the LGPL alone (see the README's licence section). It takes effect for a Release as its own section 9 says. A code sample you add to the Markdown documentation is also made under [MIT-0](https://spdx.org/licenses/MIT-0.html) (see the README's licence section).
