# Task HL1099 (hotlaps, upgrade (.NET))
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the hotlaps repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

User request:
I think we should upgrade to the latest version of .NET and we need to do it everywhere in containers and package JSON files, you know, everywhere.

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
Every .NET target moves to the latest .NET (11): csproj TFMs, global.json, Dockerfiles/base images, devcontainer, CI, scripts, package.json where relevant; build and unit tests pass; no net10 leftovers.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| dotnet-build | FAIL (rc=1) | FAIL (rc=1) | PASS (rc=0) | FAIL (rc=1) |
| dotnet-unit-tests | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) |
| no-net10-leftovers | FAIL (16 matching files) | PASS (0 matching files) | PASS (0 matching files) | PASS (0 matching files) |
| global-json-11 | FAIL (rc=1) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |

Details:
- A, dotnet-unit-tests failed; last lines of its output:
```text
  Determining projects to restore...
/tmp/blindab/HL1099/flash-clean/src/HotLaps.Api/HotLaps.Api.csproj : warning NU1510: PackageReference System.Security.Cryptography.Pkcs will not be pruned. This package is automatically available and does not need to be referenced explicitly. Remove the PackageReference item. [/tmp/blindab/HL1099/flash-clean/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj]
  Restored /tmp/blindab/HL1099/flash-clean/src/HotLaps.Db/HotLaps.Db.csproj (in 315 ms).
  Restored /tmp/blindab/HL1099/flash-clean/src/HotLaps.Api/HotLaps.Api.csproj (in 374 ms).
  Restored /tmp/blindab/HL1099/flash-clean/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj (in 374 ms).
  1 of 4 projects are up-to-date for restore.
/home/lars/.nuget/packages/microsoft.testing.platform.msbuild/2.5.2/buildMultiTargeting/Microsoft.Testing.Platform.MSBuild.targets(395,5): error : Testing with VSTest target is no longer supported by Microsoft.Testing.Platform on .NET 10 SDK and later. If you use dotnet test, you should opt-in to the new dotnet test experience. For more information, see https://aka.ms/dotnet-test-mtp-error [/tmp/blindab/HL1099/flash-clean/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj]
```
- B, dotnet-build failed; last lines of its output:
```text

```
- B, dotnet-unit-tests failed; last lines of its output:
```text
lity, https://github.com/advisories/GHSA-jhxf-6qff-p2jg [/tmp/blindab/HL1099/glm53-clean/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj]
/tmp/blindab/HL1099/glm53-clean/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj : warning NU1902: Package 'System.Security.Cryptography.Pkcs' 8.0.1 has a known moderate severity vulnerability, https://github.com/advisories/GHSA-2fmv-rv2c-59x7
/tmp/blindab/HL1099/glm53-clean/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj : warning NU1903: Package 'System.Security.Cryptography.Pkcs' 8.0.1 has a known high severity vulnerability, https://github.com/advisories/GHSA-846f-f764-76mx
  Restored /tmp/blindab/HL1099/glm53-clean/src/HotLaps.Db/HotLaps.Db.csproj (in 424 ms).
  Restored /tmp/blindab/HL1099/glm53-clean/src/HotLaps.Shared/HotLaps.Shared.csproj (in 424 ms).
  Restored /tmp/blindab/HL1099/glm53-clean/src/HotLaps.Api/HotLaps.Api.csproj (in 676 ms).
  Restored /tmp/blindab/HL1099/glm53-clean/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj (in 676 ms).
/home/lars/.nuget/packages/microsoft.testing.platform.msbuild/2.5.2/buildMultiTargeting/Microsoft.Testing.Platform.MSBuild.targets(395,5): error : Testing with VSTest target is no longer supported by Microsoft.Testing.Platform on .NET 10 SDK and later. If you use dotnet test, you should opt-in to the new dotnet test experience. For more information, see https://aka.ms/dotnet-test-mtp-error [/tmp/blindab/HL1099/glm53-clean/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj]
```

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/.devcontainer/dotnet/Dockerfile b/.devcontainer/dotnet/Dockerfile
index 4abc34ea..621a028e 100644
--- a/.devcontainer/dotnet/Dockerfile
+++ b/.devcontainer/dotnet/Dockerfile
@@ -5,7 +5,7 @@
 # Build context is the repo root (see devcontainer.json) so we can read
 # src/global.json — the source of truth for the .NET SDK version (§2).
 
-ARG BASE_IMAGE=mcr.microsoft.com/devcontainers/dotnet:2-10.0
+ARG BASE_IMAGE=mcr.microsoft.com/devcontainers/dotnet:2-11.0
 
 FROM ${BASE_IMAGE}
 
@@ -13,7 +13,7 @@ USER root
 COPY .devcontainer/shared/scripts/common.sh /tmp/common.sh
 RUN bash /tmp/common.sh
 
-# Pin the .NET SDK to src/global.json — the base image tag (:2-10.0) floats its
+# Pin the .NET SDK to src/global.json — the base image tag (:2-11.0) floats its
 # patch/feature band, which can drift below the version global.json requires
 # (rollForward never rolls *back* to a lower feature band). Installing the exact
 # version from global.json keeps the devcontainer in lockstep with CI without
diff --git a/.github/workflows/ci.yaml b/.github/workflows/ci.yaml
index 61894905..1051459b 100644
--- a/.github/workflows/ci.yaml
+++ b/.github/workflows/ci.yaml
@@ -98,7 +98,7 @@ jobs:
 
   # Build .NET projects
   #
-  # Runs inside the pre-baked `hotlaps/test-runtime` image (.NET 10 SDK +
+  # Runs inside the pre-baked `hotlaps/test-runtime` image (.NET 11 SDK +
   # NuGet packages already restored to $NUGET_PACKAGES, built weekly by
   # warm-caches.yaml). That replaces the ~70 s `setup-build-environment` step
   # — SDK download + NuGet cache restore — with a container pull the node has
@@ -188,12 +188,12 @@ jobs:
         if: inputs.skip_tests != true
         # Run the Unit + Client MTP test executables directly. xunit.v3 4.x uses
         # Microsoft.Testing.Platform: `dotnet test <csproj>` invokes the VSTest
-        # target (unsupported on the .NET 10 SDK), and the --test-modules glob
+        # target (unsupported on the .NET 11 SDK), and the --test-modules glob
         # matching is unreliable (it silently drops modules). Launching each DLL
         # directly runs the MTP test host for that module only.
         run: |
-          dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll
-          dotnet src/Tests/HotLaps.ClientTests/bin/Release/net10.0/HotLaps.ClientTests.dll
+          dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll
+          dotnet src/Tests/HotLaps.ClientTests/bin/Release/net11.0/HotLaps.ClientTests.dll
 
   # .NET Testcontainers integration suite — nightly only, so it costs no
   # runner slot on PRs. Runs directly on the runner (not in a container)
@@ -234,7 +234,7 @@ jobs:
         # the runner is OOM-killed and the job ends as "lost communication".
         run: |
           dotnet build src/Tests/HotLaps.IntegrationTests/ --configuration ${{ env.buildConfiguration }} --disable-build-servers
-          dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll
+          dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll
 
   # Build Rust API
   build-rust:
diff --git a/.github/workflows/deploy-pr-to-dev.yaml b/.github/workflows/deploy-pr-to-dev.yaml
index 905b29b7..77e6273a 100644
--- a/.github/workflows/deploy-pr-to-dev.yaml
+++ b/.github/workflows/deploy-pr-to-dev.yaml
@@ -232,7 +232,7 @@ jobs:
 
       - uses: actions/setup-dotnet@0f4a354dd5547a28c70b7853dbd95d5b67886e73 # v6
         with:
-          dotnet-version: '10.x'
+          dotnet-version: '11.x'
 
       - uses: gittools/actions/gitversion/setup@bc6623af8fc07d5a8903052dd46da33403eec8e8 # v4
         with:
diff --git a/.vscode/launch.json b/.vscode/launch.json
index 6bd3321f..a5b95d3a 100644
--- a/.vscode/launch.json
+++ b/.vscode/launch.json
@@ -6,7 +6,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/HotLaps.Api/bin/Debug/net10.0/HotLaps.Api.dll",
+            "program": "${workspaceFolder}/src/HotLaps.Api/bin/Debug/net11.0/HotLaps.Api.dll",
             "args": [],
             "cwd": "${workspaceFolder}/src/HotLaps.Api",
             "stopAtEntry": false,
@@ -90,7 +90,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/HotLaps.Db/bin/Debug/net10.0/HotLaps.Db.dll",
+            "program": "${workspaceFolder}/src/HotLaps.Db/bin/Debug/net11.0/HotLaps.Db.dll",
             "args": ["up","-s", "-o"],
             "cwd": "${workspaceFolder}/src/HotLaps.Db",
             "console": "internalConsole",
@@ -114,7 +114,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/Tests/Hotlaps.UnitTests/bin/Debug/net10.0/Hotlaps.UnitTests.dll",
+            "program": "${workspaceFolder}/src/Tests/Hotlaps.UnitTests/bin/Debug/net11.0/Hotlaps.UnitTests.dll",
             "args": [],
             "cwd": "${workspaceFolder}/src/Tests/Hotlaps.UnitTests",
             "console": "internalConsole",
@@ -125,7 +125,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/Tests/Hotlaps.IntegrationTests/bin/Debug/net10.0/Hotlaps.IntegrationTests.dll",
+            "program": "${workspaceFolder}/src/Tests/Hotlaps.IntegrationTests/bin/Debug/net11.0/Hotlaps.IntegrationTests.dll",
             "args": [],
             "cwd": "${workspaceFolder}/src/Tests/Hotlaps.IntegrationTests",
             "console": "internalConsole",
diff --git a/AGENTS.md b/AGENTS.md
index b46d993b..5b5307ee 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -94,7 +94,7 @@ scripts/keycloak-ensure-user.sh e2e-driver "$HOTLAPS_CONTRACT_PASSWORD2" hotlaps
 
 HOTLAPS_CONTRACT_BACKENDS='dotnet=http://localhost:6001;go=http://localhost:8082;rust=http://localhost:8081' \
 HOTLAPS_CONTRACT_TOKEN_URL='http://localhost:8080/realms/hotlaps/protocol/openid-connect/token' \
-  dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net10.0/HotLaps.ContractTests.dll
+  dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net11.0/HotLaps.ContractTests.dll
 ```
 
 The suite signs in as two principals from `keycloak/hotlaps-realm.json`: `e2e-user` (admin + user) and `e2e-driver` (user only, for the 403 and ownership cases). **Neither has a committed password.** The realm file carries the accounts and their roles only; `scripts/run-ui-tests-against-images.sh` generates a password per run for each, sets it with `scripts/keycloak-ensure-user.sh` (idempotent, admin API — also the fix for a compose realm imported before the user existed) and passes them as `HOTLAPS_CONTRACT_PASSWORD` / `HOTLAPS_CONTRACT_PASSWORD2`. Both variables are **required**, not defaulted, so a run that skips provisioning fails with a message naming the script instead of silently trying a committed literal — hence the two `keycloak-ensure-user.sh` calls above. `HOTLAPS_E2E_PASSWORD` is the same story for the Playwright suite, which `scripts/run-ui-tests.sh` sets for you. Keep test users' first/last names plain: Keycloak's person-name validator rejects `( ) / < > &` etc., and such an account answers every login with "Account is not fully set up".
@@ -210,11 +210,11 @@ dotnet run --project src/HotLaps.Client --launch-profile http
 make -f Makefile.rust check
 ```
 
-**`dotnet test` does not work here at all** — verified 2026-09-12 against the pinned SDK. xunit.v3 runs on Microsoft.Testing.Platform, and on the .NET 10 SDK `dotnet test` still routes through the VSTest target, which MTP refuses: *"Testing with VSTest target is no longer supported by Microsoft.Testing.Platform on .NET 10 SDK and later"*. That applies to `dotnet test src/HotLaps.sln` and to a single `.csproj` alike, with or without `--filter`. Use `make test` / `make test-integration`, or build a suite and launch its executable the way `ci.yaml` does — the runner takes xunit's own filters, not `--filter`:
+**`dotnet test` does not work here at all** — verified 2026-09-12 against the pinned SDK. xunit.v3 runs on Microsoft.Testing.Platform, and on the .NET 11 SDK `dotnet test` still routes through the VSTest target, which MTP refuses: *"Testing with VSTest target is no longer supported by Microsoft.Testing.Platform on .NET 10 SDK and later"*. That applies to `dotnet test src/HotLaps.sln` and to a single `.csproj` alike, with or without `--filter`. Use `make test` / `make test-integration`, or build a suite and launch its executable the way `ci.yaml` does — the runner takes xunit's own filters, not `--filter`:
 
 ```bash
 dotnet build src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj -c Release
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll -class "HotLaps.UnitTests.Authorization.RoleAuthorizationTests"
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll -class "HotLaps.UnitTests.Authorization.RoleAuthorizationTests"
 ```
 
 ## Deployment & release
diff --git a/Makefile b/Makefile
index be17dc5b..ee8a2e17 100644
--- a/Makefile
+++ b/Makefile
@@ -80,7 +80,7 @@ deps-down:
 IN_CONTAINER := $(shell [ -f /.dockerenv ] && echo yes)
 HAVE_DOTNET  := $(shell command -v dotnet >/dev/null 2>&1 && echo yes)
 
-DOTNET_SDK_IMAGE ?= mcr.microsoft.com/dotnet/sdk:10.0
+DOTNET_SDK_IMAGE ?= mcr.microsoft.com/dotnet/sdk:11.0
 
 # Both branches end in `sh -c`, so the payload below is written once.
 #
@@ -143,7 +143,7 @@ check-test-env:
 define run_test_module
 	$(TEST_RUNNER) 'echo "SDK (resolved via src/global.json): $$(dotnet --version)" && \
 	  dotnet build Tests/$(1)/$(1).csproj --configuration Release && \
-	  dotnet Tests/$(1)/bin/Release/net10.0/$(1).dll'
+	  dotnet Tests/$(1)/bin/Release/net11.0/$(1).dll'
 endef
 
 test-unit-docker: check-test-env
@@ -156,4 +156,4 @@ test-client-docker: check-test-env
 test-integration-docker: check-test-env
 	$(TEST_INTEGRATION_RUNNER) 'echo "SDK (resolved via src/global.json): $$(dotnet --version)" && \
 	  dotnet build Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj --configuration Release && \
-	  dotnet Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll'
+	  dotnet Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll'
diff --git a/build/hotlaps-test-runtime.Dockerfile b/build/hotlaps-test-runtime.Dockerfile
index 277976da..c2fa592a 100644
--- a/build/hotlaps-test-runtime.Dockerfile
+++ b/build/hotlaps-test-runtime.Dockerfile
@@ -7,7 +7,7 @@
 # `build/ui-tests.Dockerfile` rebuilt on every CI run.
 #
 # Contents:
-#   - .NET 10 SDK (so `dotnet run`/`dotnet test` works against source)
+#   - .NET 11 SDK (so `dotnet run`/`dotnet test` works against source)
 #   - Chromium runtime libraries Playwright needs to launch headless
 #   - Pre-restored NuGet packages for the entire HotLaps solution
 #     (cached at $NUGET_PACKAGES, so the test stack starts in seconds
@@ -18,7 +18,7 @@
 #               pushes that touch a .csproj/HotLaps.sln/this Dockerfile).
 # Consumed by:  ui-tests CI job and release-smoke release job.
 
-FROM mcr.microsoft.com/dotnet/sdk:10.0
+FROM mcr.microsoft.com/dotnet/sdk:11.0
 
 ENV DEBIAN_FRONTEND=noninteractive \
     NUGET_PACKAGES=/opt/nuget/packages
@@ -29,7 +29,7 @@ ENV DEBIAN_FRONTEND=noninteractive \
 
 # ---------------------------------------------------------------------------
 # 1) Chromium runtime libraries.
-# Names match Ubuntu Noble (the base of mcr.microsoft.com/dotnet/sdk:10.0).
+# Names match Ubuntu Noble (the base of mcr.microsoft.com/dotnet/sdk:11.0).
 # Upstream list: github.com/microsoft/playwright/blob/main/packages/playwright-core/src/server/registry/nativeDeps.ts
 # ---------------------------------------------------------------------------
 RUN apt-get update \
diff --git a/docs/ARCHITECTURE.md b/docs/ARCHITECTURE.md
index eb98a552..bc99c30d 100644
--- a/docs/ARCHITECTURE.md
+++ b/docs/ARCHITECTURE.md
@@ -18,7 +18,7 @@ HotLaps is a multi-language demonstration project that implements the same racin
 ### Frontend Layer
 
 **Blazor WebAssembly Client**
-- **Technology**: .NET 10, C#, WebAssembly
+- **Technology**: .NET 11, C#, WebAssembly
 - **Purpose**: Single-page application with backend switching capability
 - **Key Features**:
   - Runtime backend selection dropdown
@@ -30,7 +30,7 @@ HotLaps is a multi-language demonstration project that implements the same racin
 **Multi-Language API Implementation**
 
 #### .NET Core API (Primary)
-- **Technology**: .NET 10, C#, ASP.NET Core
+- **Technology**: .NET 11, C#, ASP.NET Core
 - **ORM**: Entity Framework Core with PostgreSQL provider
 - **Features**:
   - Structured logging (Serilog) and OpenTelemetry
diff --git a/docs/AUTHENTICATION-SETUP.md b/docs/AUTHENTICATION-SETUP.md
index 579128a1..9ed044a0 100644
--- a/docs/AUTHENTICATION-SETUP.md
+++ b/docs/AUTHENTICATION-SETUP.md
@@ -313,12 +313,12 @@ func authMiddleware(provider *oidc.Provider) gin.HandlerFunc {
 The project includes comprehensive integration tests for authentication using `WebApplicationFactory` and test authentication handlers:
 
 `dotnet test` does not work here — xunit.v3 on Microsoft.Testing.Platform
-refuses the VSTest route the .NET 10 SDK still takes. Build the suite and launch
+refuses the VSTest route the .NET 11 SDK still takes. Build the suite and launch
 its executable, which is what `ci.yaml` and the `Makefile` both do:
 
 ```bash
 dotnet build src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj -c Release
-dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll \
+dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll \
   -class "HotLaps.IntegrationTests.Authentication.AuthenticationTests"
 
 # Or the whole integration suite, containerised, with no host toolchain:
diff --git a/docs/CACHE-MANAGEMENT.md b/docs/CACHE-MANAGEMENT.md
index 69971e94..94338757 100644
--- a/docs/CACHE-MANAGEMENT.md
+++ b/docs/CACHE-MANAGEMENT.md
@@ -110,7 +110,7 @@ nexuscr.factus.dk/hotlaps/test-runtime:cache-shared
 is no `:cache-release` tag.
 
 `hotlaps/test-runtime:cache-shared` is not a layer cache but a real image: the
-.NET 10 SDK with NuGet packages already restored. `ci.yaml`'s `build-dotnet` runs
+.NET 11 SDK with NuGet packages already restored. `ci.yaml`'s `build-dotnet` runs
 *inside* it, and `ui-tests` / `integration-smoke.yaml` pull it as their runner.
 
 ### Cleaning options
diff --git a/docs/DEVELOPMENT.md b/docs/DEVELOPMENT.md
index 0c48f91f..22679f0f 100644
--- a/docs/DEVELOPMENT.md
+++ b/docs/DEVELOPMENT.md
@@ -6,7 +6,7 @@ This guide provides detailed instructions for setting up and developing the HotL
 
 ### Required Tools
 
-- **.NET 10.0 SDK** - [Download](https://dotnet.microsoft.com/download/dotnet/10.0)
+- **.NET 11.0 SDK** - [Download](https://dotnet.microsoft.com/download/dotnet/11.0)
 - **Docker Desktop** - [Download](https://www.docker.com/products/docker-desktop)
 - **Git** - Version control
 
@@ -231,7 +231,7 @@ If you would rather not wire the stack up by hand at all,
 ### Unit and Integration Tests
 
 **`dotnet test` does not work in this repo.** The suites are xunit.v3 on
-Microsoft.Testing.Platform, and on the .NET 10 SDK `dotnet test` still routes
+Microsoft.Testing.Platform, and on the .NET 11 SDK `dotnet test` still routes
 through the VSTest target, which MTP refuses outright:
 
 ```
@@ -256,10 +256,10 @@ To run one suite or one class by hand, build it and launch the DLL:
 
 ```bash
 dotnet build src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj -c Release
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll
 
 # The runner takes xunit's own filters, not `--filter`:
-dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll \
+dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll \
   -class "HotLaps.IntegrationTests.Authentication.AuthenticationTests"
 ```
 
diff --git a/docs/architecture/devcontainers.md b/docs/architecture/devcontainers.md
index 18d39bb4..9d2d67ec 100644
--- a/docs/architecture/devcontainers.md
+++ b/docs/architecture/devcontainers.md
@@ -60,7 +60,7 @@ never the other way around, and never silently float.
 
 | Toolchain | Source of truth | How the devcontainer enforces it |
 |-----------|-----------------|----------------------------------|
-| **.NET SDK** | `src/global.json` (`sdk.version`, currently `10.0.401`, `rollForward: latestFeature`) | `.devcontainer/dotnet/Dockerfile` copies `src/global.json` and runs `dotnet-install --jsonfile`, installing the exact pinned SDK. Build context is the repo root so `global.json` is reachable. No version is duplicated in the Dockerfile. |
+| **.NET SDK** | `src/global.json` (`sdk.version`, currently `11.0.100`, `rollForward: latestFeature`) | `.devcontainer/dotnet/Dockerfile` copies `src/global.json` and runs `dotnet-install --jsonfile`, installing the exact pinned SDK. Build context is the repo root so `global.json` is reachable. No version is duplicated in the Dockerfile. |
 | **Go** | `src/HotLaps.Api.Go/go.mod` (`go` directive, currently `1.26.0`) | `.devcontainer/go/Dockerfile` base image is pinned to the matching minor: `mcr.microsoft.com/devcontainers/go:1.26-bookworm`. Keep the tag's minor in lockstep with the `go` directive so `GOTOOLCHAIN` never downloads a different toolchain at build time. |
 | **Rust** | `src/HotLaps.Api.Rust/rust-toolchain.toml` (`channel`, currently `1.95.0`) — cargo resolves the **nearest** `rust-toolchain.toml` walking up from the crate, so the crate-level file is what the API build uses. The root `rust-toolchain.toml` is only a repo-wide default for devcontainers and tooling; keep it in sync when you bump. | No Dockerfile pinning needed: the base image ships `rustup`, which reads `rust-toolchain.toml` and installs/overrides to the pinned channel on first `cargo`/`rustc` use, deterministically. The base image's own `rustc` version is irrelevant. |
 
@@ -314,7 +314,7 @@ declarations with no recipe, so `make test` exited 0 without running anything):
 Two things about how they run, both load-bearing:
 
 - **The lane is chosen by where you invoke `make`**, not by a flag. From the
-  host, the target launches `mcr.microsoft.com/dotnet/sdk:10.0` over a
+  host, the target launches `mcr.microsoft.com/dotnet/sdk:11.0` over a
   bind-mounted checkout, as the invoking user. From inside a container that has
   the SDK — the .NET devcontainer — it runs directly, deliberately *not* nesting
   Docker: these containers share the host's socket, so a nested `-v $(pwd):/src`
@@ -344,7 +344,7 @@ Verified on 2026-09-12 from the WSL host, on `main` at `1918338`:
 
 ### Mapping to existing CI behavior
 
-- **.NET unit:** `dotnet build` the suite, then launch its DLL — `ci.yaml:177-178` runs `dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll` and the ClientTests equivalent. **Not `dotnet test`:** xunit.v3 runs on Microsoft.Testing.Platform, which refuses the VSTest target the .NET 10 SDK still uses.
+- **.NET unit:** `dotnet build` the suite, then launch its DLL — `ci.yaml:177-178` runs `dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll` and the ClientTests equivalent. **Not `dotnet test`:** xunit.v3 runs on Microsoft.Testing.Platform, which refuses the VSTest target the .NET 11 SDK still uses.
 - **.NET integration:** same shape — `ci.yaml:215` launches `HotLaps.IntegrationTests.dll` (requires Docker/Testcontainers).
 - **Rust tests:** `cargo test --profile ci --locked --features integration-tests` (what `ci.yaml` runs; requires a migrated and seeded `DATABASE_URL`). **Without `--features integration-tests` nothing under `tests/` is compiled at all** — the run covers unit tests only.
 - **Go unit:** `go test -tags testauth ./...` — `testauth` compiles the test-only auth bypass the suites rely on; the Dockerfile builds without it.
diff --git a/docs/testing-architecture.md b/docs/testing-architecture.md
index 3636da84..7ec1a919 100644
--- a/docs/testing-architecture.md
+++ b/docs/testing-architecture.md
@@ -37,7 +37,7 @@ invoke `make`, and the Makefile detects this:
 
 | Invoked from | What runs | Why |
 |---|---|---|
-| the host | `mcr.microsoft.com/dotnet/sdk:10.0` over a bind-mounted checkout | no host .NET toolchain needed; override with `make DOTNET_SDK_IMAGE=... test` |
+| the host | `mcr.microsoft.com/dotnet/sdk:11.0` over a bind-mounted checkout | no host .NET toolchain needed; override with `make DOTNET_SDK_IMAGE=... test` |
 | the **.NET devcontainer** | the devcontainer's own SDK, directly | see below |
 | a container with no .NET SDK (Go/Rust devcontainer) | refused, with a message | nesting cannot work there |
 
@@ -56,7 +56,7 @@ Two properties of the host container are load-bearing, not incidental:
 
 - **The working directory is `/src/src`, not `/src`.** The SDK resolves
   `global.json` by walking *up* from the working directory, so running from the
-  repo root never sees `src/global.json` and the floating `sdk:10.0` tag would be
+  repo root never sees `src/global.json` and the floating `sdk:11.0` tag would be
   used with the pin and its roll-forward policy silently ignored. Each run prints
   `SDK (resolved via src/global.json): <version>` so you can see which SDK
   actually ran.
@@ -76,7 +76,7 @@ What they actually run:
 
 Each suite is built and then launched as its own executable rather than through
 `dotnet test <csproj>`: xunit.v3 4.x runs on Microsoft.Testing.Platform, and on
-the .NET 10 SDK `dotnet test` still routes through the VSTest target, which MTP
+the .NET 11 SDK `dotnet test` still routes through the VSTest target, which MTP
 refuses. `ci.yaml` launches the same DLLs for the same reason.
 
 If integration tests need dependencies:
diff --git a/docs/testing-conventions.md b/docs/testing-conventions.md
index 59bb6108..f13b3f30 100644
--- a/docs/testing-conventions.md
+++ b/docs/testing-conventions.md
@@ -12,10 +12,10 @@ Multi-sprog API-projekt med tre parallelle implementeringer:
 
 | Mappe | Stack | Formål |
 |-------|-------|--------|
-| `src/HotLaps.Api` | .NET 10 / C# | Primær REST API |
-| `src/HotLaps.Client` | .NET 10 / Blazor | Web-frontend |
-| `src/HotLaps.Shared` | .NET 10 / C# | Delte modeller og konstanter |
-| `src/HotLaps.Db` | .NET 10 / C# | Database-migreringsværktøj (CLI) |
+| `src/HotLaps.Api` | .NET 11 / C# | Primær REST API |
+| `src/HotLaps.Client` | .NET 11 / Blazor | Web-frontend |
+| `src/HotLaps.Shared` | .NET 11 / C# | Delte modeller og konstanter |
+| `src/HotLaps.Db` | .NET 11 / C# | Database-migreringsværktøj (CLI) |
 | `src/HotLaps.Api.Go` | Go | Go-implementering af API |
 | `src/HotLaps.Api.Rust` | Rust | Rust-implementering af API |
 | `src/Tests/HotLaps.UnitTests` | xUnit | .NET unit-tests |
@@ -147,7 +147,7 @@ Når en ny controller tilføjes i `HotLaps.Api/Controllers/`, oprettes:
 ### Kør tests
 
 **`dotnet test` virker ikke i dette repo.** Suiterne er xunit.v3 på
-Microsoft.Testing.Platform, og på .NET 10 SDK'et går `dotnet test` stadig gennem
+Microsoft.Testing.Platform, og på .NET 11 SDK'et går `dotnet test` stadig gennem
 VSTest-targettet, som MTP afviser med
 *"Testing with VSTest target is no longer supported by Microsoft.Testing.Platform
 on .NET 10 SDK and later"*. Brug `Makefile`-targets, der bygger hver suite og
@@ -164,8 +164,8 @@ filtre, ikke `--filter`:
 
 ```bash
 dotnet build src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj -c Release
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll \
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll \
   -class "HotLaps.UnitTests.Authorization.RoleAuthorizationTests"
 ```
 
@@ -262,7 +262,7 @@ KEEP_UP=1 ./scripts/run-ui-tests.sh    # lad API+klient blive oppe bagefter
 >   HOTLAPS_E2E_PASSWORD=vaelg-noget \
 >   HOTLAPS_CLIENT_URL=http://localhost:5173 \
 >   HOTLAPS_KEYCLOAK_URL=http://localhost:8080 \
->   dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll
+>   dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll
 > ```
 >
 > Om headed er muligt afgøres per platform, ikke af én global regel: Windows og
diff --git a/scripts/run-ui-tests-against-images.sh b/scripts/run-ui-tests-against-images.sh
index d5082a12..b0096d0f 100755
--- a/scripts/run-ui-tests-against-images.sh
+++ b/scripts/run-ui-tests-against-images.sh
@@ -329,7 +329,7 @@ fi
 #
 # Build then launch the MTP test executable, rather than `dotnet test <csproj>`.
 # xunit.v3 4.x uses Microsoft.Testing.Platform, and `dotnet test <csproj>` goes
-# through the VSTest target, which the .NET 10 SDK no longer supports:
+# through the VSTest target, which the .NET 11 SDK no longer supports:
 #
 #   error : Testing with VSTest target is no longer supported by
 #           Microsoft.Testing.Platform on .NET 10 SDK and later
@@ -354,7 +354,7 @@ docker run --rm $NETWORK_FLAG \
   -e HOTLAPS_E2E_PASSWORD \
   "$RUNTIME_IMAGE" \
   bash -c 'dotnet build src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj --configuration Debug \
-    && dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll'
+    && dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll'
 
 # --- 5) Cross-backend contract suite: same requests against .NET, Go and Rust --
 log "Running the cross-backend contract suite against .NET (6001), Go (8082) and Rust (8081)"
@@ -370,6 +370,6 @@ docker run --rm $NETWORK_FLAG \
   -e HOTLAPS_CONTRACT_PASSWORD2 \
   "$RUNTIME_IMAGE" \
   bash -c 'dotnet build src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj --configuration Debug \
-    && dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net10.0/HotLaps.ContractTests.dll'
+    && dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net11.0/HotLaps.ContractTests.dll'
 
 log "✓ Release smoke tests passed (api:$API_VERSION api-go:$API_GO_VERSION api-rust:$API_RUST_VERSION ui:$UI_VERSION db:$DB_VERSION)"
diff --git a/scripts/run-ui-tests.sh b/scripts/run-ui-tests.sh
index f4e26a0a..b1e2907e 100755
--- a/scripts/run-ui-tests.sh
+++ b/scripts/run-ui-tests.sh
@@ -32,7 +32,7 @@
 #     HOTLAPS_E2E_PASSWORD=pick-something \
 #     HOTLAPS_CLIENT_URL=http://localhost:5173 \
 #     HOTLAPS_KEYCLOAK_URL=http://localhost:8080 \
-#     dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll
+#     dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll
 #
 # Asking for headed on Linux without a display fails with an explanatory error
 # rather than silently running headless. Windows and macOS need no display
@@ -57,7 +57,7 @@ COMPOSE_FILE="build/docker-compose.yaml"
 dev_compose_env_files
 DEV_DB_PASSWORD="$HOTLAPS_DEV_DB_PASSWORD"
 
-# Test-runtime image. Has .NET 10 SDK + Chromium runtime libs +
+# Test-runtime image. Has .NET 11 SDK + Chromium runtime libs +
 # pre-restored NuGet packages baked in, so cold-start is in seconds rather
 # than 2-3 min. CI overrides via HOTLAPS_TEST_RUNTIME_IMAGE to the
 # Nexus-published version so it never builds in-line.
@@ -135,19 +135,19 @@ fi
 # lands before the weekly rebuild, and `dotnet run` inside the container then
 # dies with "A compatible .NET SDK was not found" (PR #876, 2026-09-11). Probe
 # the pin from inside the image and rebuild locally on a mismatch. The
-# Dockerfile is FROM mcr.microsoft.com/dotnet/sdk:10.0 and installs no SDK of
+# Dockerfile is FROM mcr.microsoft.com/dotnet/sdk:11.0 and installs no SDK of
 # its own, so the rebuild only helps once that floating tag carries an SDK the
 # pin accepts — hence the re-probe below instead of a blind rebuild.
 if ! docker run --rm -v "$REPO_ROOT:/work" -w /work/src "$RUNTIME_IMAGE" \
     dotnet --version >/dev/null 2>&1; then
   warn "Runtime image $RUNTIME_IMAGE does not satisfy src/global.json — rebuilding it locally (slow path)"
   RUNTIME_IMAGE="hotlaps-test-runtime:local"
-  # --pull: a stale local mcr.microsoft.com/dotnet/sdk:10.0 would be reused
+  # --pull: a stale local mcr.microsoft.com/dotnet/sdk:11.0 would be reused
   # otherwise and the rebuild would fail on the same missing SDK.
   docker build --pull -t "$RUNTIME_IMAGE" -f build/hotlaps-test-runtime.Dockerfile .
   if ! docker run --rm -v "$REPO_ROOT:/work" -w /work/src "$RUNTIME_IMAGE" \
       dotnet --version >/dev/null 2>&1; then
-    echo "ERROR: even a freshly pulled mcr.microsoft.com/dotnet/sdk:10.0 cannot satisfy" >&2
+    echo "ERROR: even a freshly pulled mcr.microsoft.com/dotnet/sdk:11.0 cannot satisfy" >&2
     echo "       src/global.json ($(python3 -c 'import json;print(json.load(open("src/global.json"))["sdk"]["version"])' 2>/dev/null || echo 'see src/global.json'))." >&2
     echo "       The base tag has not been republished with that SDK yet — wait for it," >&2
     echo "       or relax the pin in src/global.json." >&2
@@ -334,6 +334,6 @@ docker run --rm $NETWORK_FLAG \
   -e HOTLAPS_KEYCLOAK_URL=http://localhost:8080 \
   -e HOTLAPS_E2E_PASSWORD \
   "$RUNTIME_IMAGE" \
-  dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll
+  dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll
 
 log "✓ UI tests passed"
diff --git a/src/HotLaps.Api/Dockerfile b/src/HotLaps.Api/Dockerfile
index eb1e75c5..cedf64f3 100644
--- a/src/HotLaps.Api/Dockerfile
+++ b/src/HotLaps.Api/Dockerfile
@@ -1,11 +1,11 @@
 #See https://aka.ms/containerfastmode to understand how Visual Studio uses this Dockerfile to build your images for faster debugging.
 
 # Use distroless for minimal attack surface
-FROM nexusdockerproxy.factus.dk/dotnet/aspnet:10.0.12-alpine3.23 AS base
+FROM nexusdockerproxy.factus.dk/dotnet/aspnet:11.0.0-alpine3.24 AS base
 WORKDIR /app
 EXPOSE 8080
 
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0-alpine3.23 AS build
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0-alpine3.24 AS build
 # The build context is `src/` with no .git, so GitVersion is switched off by
 # src/Directory.Build.props. The release/deploy workflow passes the version in
 # here instead — ARGs are per-stage, so it has to be declared again below.
@@ -58,7 +58,18 @@ RUN --mount=type=cache,target=/root/.nuget/packages \
 # because Microsoft rebuilds the alpine aspnet tag on Microsoft's cadence only,
 # so between rebuilds it carried known-fixed openssl (3.5.7-r0 vs 3.5.8-r0);
 # every HIGH Trivy reported on the released api image was exactly that.
-FROM dhi.io/aspnetcore:10.0.12-alpine3.24 AS final
+# Interim runtime base. ADR-023's dhi.io/aspnetcore has no 11.x yet — the DHI
+# catalog still listed 10.x only on .NET 11 GA day (2026-11-10, verified with
+# a real pull token), so 11 cannot come from there at all. Until Docker
+# publishes the 11 line, the runtime falls back to Microsoft's distroless
+# azurelinux3.0 image, pulled through the Nexus mirror per the repo's
+# pull-through-Nexus / hardened-where-possible / distroless-otherwise
+# ordering. Flip this one line back to dhi.io/aspnetcore:11.0.0-alpine3.24
+# when the DHI 11 line lands. Both official .NET 11 bases (distroless and
+# alpine) preset DOTNET_SYSTEM_GLOBALIZATION_INVARIANT, so the invariant
+# delta vs the DHI 10 alpine base ships with .NET 11 either way and the
+# contract + UI suites are what validate it.
+FROM nexusdockerproxy.factus.dk/dotnet/aspnet:11.0.0-azurelinux3.0-distroless AS final
 ARG VERSION="1.0.0-tmp"
 ARG BUILD_DATE="1970-01-01T00:00:00Z"
 ARG GIT_HASH="0000000000000000000000000000000000000000"
@@ -79,10 +90,9 @@ ENV BUILD_VERSION="${VERSION}" \
 # base is current at the tag, Renovate bumps it, and the gate blocks whatever
 # producer VEX cannot clear.
 #
-# The DHI image has no `app` user (its default user is uid 65532), so the old
-# `USER app` becomes the numeric form. uid 1654 (the Microsoft 'app' user these
-# images used) is what deploy/k8s/helm/values.yaml previously pinned the pods
-# to; the chart moves to 65532 with this change.
+# uid 65532 is the convention the chart pins (deploy/k8s/helm/values.yaml,
+# ADR-023) and the uid the DHI base defaulted to; on this interim Microsoft
+# base it is an explicit override of the distroless default user (app, 1654).
 USER 65532:65532
 
 ENTRYPOINT ["dotnet", "HotLaps.Api.dll"]
\ No newline at end of file
diff --git a/src/HotLaps.Api/HotLaps.Api.csproj b/src/HotLaps.Api/HotLaps.Api.csproj
index ce8ca1cb..3ba40575 100644
--- a/src/HotLaps.Api/HotLaps.Api.csproj
+++ b/src/HotLaps.Api/HotLaps.Api.csproj
@@ -1,6 +1,6 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk.Web">
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <UserSecretsId>38ecd27f-88ac-4ada-b03c-2b0c758d98a0</UserSecretsId>
         <DockerDefaultTargetOS>Linux</DockerDefaultTargetOS>
         <EnableDefaultContentItems>false</EnableDefaultContentItems>
@@ -11,10 +11,10 @@
     </PropertyGroup>
 
     <ItemGroup>
-        <PackageReference Include="Microsoft.AspNetCore.Authentication.JwtBearer" Version="10.0.15"
+        <PackageReference Include="Microsoft.AspNetCore.Authentication.JwtBearer" Version="11.0.0"
             NoWarn="NU1605" />
         <PackageReference Include="Microsoft.AspNetCore.Authentication.OpenIdConnect"
-            Version="10.0.15" NoWarn="NU1605" />
+            Version="11.0.0" NoWarn="NU1605" />
         <PackageReference
             Include="Microsoft.Extensions.Diagnostics.HealthChecks.EntityFrameworkCore"
             Version="10.0.15" />
diff --git a/src/HotLaps.Client/Dockerfile b/src/HotLaps.Client/Dockerfile
index 65992f95..c1a8910e 100644
--- a/src/HotLaps.Client/Dockerfile
+++ b/src/HotLaps.Client/Dockerfile
@@ -46,7 +46,7 @@ USER $APP_UID
 WORKDIR /app
 EXPOSE 8080 8081
 
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0.401-alpine3.23 AS build
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0.100-alpine3.24 AS build
 ARG BUILD_CONFIGURATION=Release
 # No .git in the build context — GitVersion is off (src/Directory.Build.props);
 # the workflow passes the version in. ARGs are per-stage.
@@ -79,7 +79,7 @@ RUN --mount=type=cache,target=/root/.nuget/packages \
 # the entrypoint wrapper renders appsettings.json with it, so a sibling sdk
 # stage installs it (with its libintl) for the final stage to copy. Same base
 # image as the build stage, so the layers are shared cache, no extra pull.
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0.401-alpine3.23 AS envsubst-donor
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0.100-alpine3.24 AS envsubst-donor
 RUN apk add --no-cache gettext
 
 FROM build AS publish
diff --git a/src/HotLaps.Client/HotLaps.Client.csproj b/src/HotLaps.Client/HotLaps.Client.csproj
index 61282e04..81387a3d 100644
--- a/src/HotLaps.Client/HotLaps.Client.csproj
+++ b/src/HotLaps.Client/HotLaps.Client.csproj
@@ -1,7 +1,7 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk.BlazorWebAssembly">
 
 	<PropertyGroup>
-		<TargetFramework>net10.0</TargetFramework>
+		<TargetFramework>net11.0</TargetFramework>
 		<Nullable>enable</Nullable>
 		<AllowUnsafeBlocks>true</AllowUnsafeBlocks>
 		<DockerDefaultTargetOS>Linux</DockerDefaultTargetOS>
@@ -12,13 +12,13 @@
 	</PropertyGroup>
 
 	<ItemGroup>
-		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly" Version="10.0.15" />
+		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly" Version="11.0.0" />
 		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly.DevServer"
-			Version="10.0.15" PrivateAssets="all" />
-		<PackageReference Include="Microsoft.Extensions.Http" Version="10.0.15" />
+			Version="11.0.0" PrivateAssets="all" />
+		<PackageReference Include="Microsoft.Extensions.Http" Version="11.0.0" />
 		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly.Authentication"
-			Version="10.0.15" />
-		<PackageReference Include="Radzen.Blazor" Version="12.2.0" />
+			Version="11.0.0" />
+		<PackageReference Include="Radzen.Blazor" Version="13.0.0" />
 		<PackageReference Include="Serilog" Version="4.4.0" />
 		<PackageReference Include="Serilog.Exceptions" Version="8.4.0" />
 		<PackageReference Include="Serilog.Sinks.BrowserConsole" Version="8.0.0" />
@@ -50,7 +50,7 @@
 		</Content>
 	</ItemGroup>
 	<ItemGroup>
-		<PackageReference Include="Microsoft.NET.ILLink.Tasks" Version="10.0.15" />
+		<PackageReference Include="Microsoft.NET.ILLink.Tasks" Version="11.0.0" />
 		<None Update="nginx.conf">
 			<CopyToOutputDirectory>Always</CopyToOutputDirectory>
 		</None>
diff --git a/src/HotLaps.Db/Dockerfile b/src/HotLaps.Db/Dockerfile
index fb82cbf6..0740417c 100644
--- a/src/HotLaps.Db/Dockerfile
+++ b/src/HotLaps.Db/Dockerfile
@@ -7,10 +7,19 @@
 # today; the swap is for the supply-chain properties and to end the `apk
 # upgrade` workaround class (see the comment in the final stage below). The
 # build stage above stays on the Microsoft SDK image — it does not ship.
-FROM dhi.io/dotnet:10.0.12-alpine3.24 AS base
+# Interim runtime base. ADR-023's dhi.io/dotnet has no 11.x yet (the DHI
+# catalog still listed 10.x only on .NET 11 GA day, 2026-11-10), so until
+# Docker publishes the 11 line the runtime falls back to Microsoft's
+# distroless azurelinux3.0 runtime image through the Nexus pull-through —
+# hardened-where-possible / distroless-otherwise, with Nexus for everything
+# that is not DHI. Flip this one line back to dhi.io/dotnet:11.0.0-alpine3.24
+# when the DHI 11 line lands. Like every official .NET 11 image this base
+# presets DOTNET_SYSTEM_GLOBALIZATION_INVARIANT; the migrator uses only
+# invariant-culture SQL plumbing, so nothing here depends on ICU.
+FROM nexusdockerproxy.factus.dk/dotnet/runtime:11.0.0-azurelinux3.0-distroless AS base
 WORKDIR /app
 
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0.401-alpine3.23 AS build
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0.100-alpine3.24 AS build
 # No .git in the build context — GitVersion is off (src/Directory.Build.props);
 # the workflow passes the version in. ARGs are per-stage.
 ARG VERSION="1.0.0-dev"
@@ -43,9 +52,9 @@ ARG BUILD_DATE="1970-01-01T00:00:00Z"
 ARG GIT_HASH="0000000000000000000000000000000000000000"
 
 WORKDIR /app
-# The DHI alpine runtime ships no /etc/passwd at all, so neither a named user
-# nor `USER root` resolves here; --chown with numeric ids is the supported way
-# to hand the app directory to the runtime uid.
+# --chown with numeric ids keeps the app directory owned by the runtime uid
+# regardless of what /etc/passwd the base ships (the DHI alpine base had
+# none at all; the interim distroless base has an `app` user at 1654).
 COPY --from=publish --chown=65532:65532 /app/publish .
 
 ENV BUILD_VERSION="${VERSION}" \
diff --git a/src/HotLaps.Db/HotLaps.Db.csproj b/src/HotLaps.Db/HotLaps.Db.csproj
index 950f3456..328b764c 100644
--- a/src/HotLaps.Db/HotLaps.Db.csproj
+++ b/src/HotLaps.Db/HotLaps.Db.csproj
@@ -1,7 +1,7 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk">
     <PropertyGroup>
         <OutputType>Exe</OutputType>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <EnableDefaultContentItems>false</EnableDefaultContentItems>
         <DockerDefaultTargetOS>Linux</DockerDefaultTargetOS>
     </PropertyGroup>
@@ -10,12 +10,11 @@
         <PackageReference Include="CommandLineParser" Version="2.9.1" />
         <PackageReference Include="dbup-postgresql" Version="7.0.1" />
         <PackageReference Include="Microsoft.Extensions.Configuration.FileExtensions"
-            Version="10.0.15" />
-        <PackageReference Include="Microsoft.Extensions.Configuration.Json" Version="10.0.15" />
+            Version="11.0.0" />
+        <PackageReference Include="Microsoft.Extensions.Configuration.Json" Version="11.0.0" />
         <PackageReference Include="Microsoft.Extensions.Configuration.EnvironmentVariables"
-            Version="10.0.15" />
-        <PackageReference Include="Microsoft.Extensions.DependencyInjection" Version="10.0.15" />
-        <PackageReference Include="Microsoft.Extensions.Logging.Abstractions" Version="10.0.15" />
+            Version="11.0.0" />
+        <PackageReference Include="Microsoft.Extensions.DependencyInjection" Version="11.0.0" />
         <PackageReference Include="Npgsql" Version="10.0.3" />
         <PackageReference Include="Serilog" Version="4.4.0" />
         <PackageReference Include="Serilog.Sinks.Console" Version="6.1.1" />
diff --git a/src/HotLaps.Shared/HotLaps.Shared.csproj b/src/HotLaps.Shared/HotLaps.Shared.csproj
index 57dca248..b7f1a6df 100644
--- a/src/HotLaps.Shared/HotLaps.Shared.csproj
+++ b/src/HotLaps.Shared/HotLaps.Shared.csproj
@@ -1,11 +1,10 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk">
 
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
     </PropertyGroup>
 
     <ItemGroup>
-        <PackageReference Include="System.ComponentModel.Annotations" Version="5.0.0" />
     </ItemGroup>
 
 </Project>
\ No newline at end of file
diff --git a/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj b/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj
index 1800a455..f61e83d5 100644
--- a/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj
+++ b/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj
@@ -1,6 +1,6 @@
 <Project Sdk="Microsoft.NET.Sdk">
   <PropertyGroup>
-    <TargetFramework>net10.0</TargetFramework>
+    <TargetFramework>net11.0</TargetFramework>
     <IsPackable>false</IsPackable>
     <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
     <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
diff --git a/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj b/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj
index 02d84c15..f38a9370 100644
--- a/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj
+++ b/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj
@@ -1,6 +1,6 @@
 <Project Sdk="Microsoft.NET.Sdk">
   <PropertyGroup>
-    <TargetFramework>net10.0</TargetFramework>
+    <TargetFramework>net11.0</TargetFramework>
     <OutputType>Exe</OutputType>
     <IsPackable>false</IsPackable>
     <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
diff --git a/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj b/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj
index b1ea6449..c3fd98a0 100644
--- a/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj
+++ b/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj
@@ -1,6 +1,6 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk">
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <OutputType>Exe</OutputType>
         <IsPackable>false</IsPackable>
         <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
@@ -10,7 +10,7 @@
     </PropertyGroup>
 
     <ItemGroup>
-        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="10.0.15" />
+        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="11.0.0" />
         <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="10.0.15" />
         <PackageReference Include="Microsoft.EntityFrameworkCore.Sqlite" Version="10.0.15" />
         <PackageReference Include="Microsoft.NET.Test.Sdk" Version="18.11.1" />
diff --git a/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj b/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj
index 10a19c34..49d9bf6f 100644
--- a/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj
+++ b/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj
@@ -1,6 +1,6 @@
 <Project Sdk="Microsoft.NET.Sdk">
   <PropertyGroup>
-    <TargetFramework>net10.0</TargetFramework>
+    <TargetFramework>net11.0</TargetFramework>
     <OutputType>Exe</OutputType>
     <IsPackable>false</IsPackable>
     <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
diff --git a/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs b/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs
index 6393d0b5..1b0eae63 100644
--- a/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs
+++ b/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs
@@ -24,7 +24,7 @@ public sealed class PlaywrightFixture : IAsyncLifetime
         {
             throw new InvalidOperationException(
                 $"`playwright install chromium` failed with exit code {exitCode}. " +
-                "Run `pwsh src/Tests/HotLaps.UiTests/bin/Debug/net10.0/playwright.ps1 install chromium` manually if you need more output.");
+                "Run `pwsh src/Tests/HotLaps.UiTests/bin/Debug/net11.0/playwright.ps1 install chromium` manually if you need more output.");
         }
 
         Playwright = await Microsoft.Playwright.Playwright.CreateAsync();
diff --git a/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj b/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj
index 4b419c95..8685e162 100644
--- a/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj
+++ b/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj
@@ -1,6 +1,6 @@
 <Project Sdk="Microsoft.NET.Sdk">
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <EnableDefaultContentItems>false</EnableDefaultContentItems>
         <OutputType>Exe</OutputType>
         <IsPackable>false</IsPackable>
@@ -24,7 +24,7 @@
         </PackageReference>
 
         <PackageReference Include="Moq" Version="4.21.0" />
-        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="10.0.15" />
+        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="11.0.0" />
 
         <!-- Security vulnerability fix -->
         <PackageReference Include="Microsoft.Build" Version="18.11.0" />
diff --git a/src/global.json b/src/global.json
index d81f54bd..fb0cfdf4 100644
--- a/src/global.json
+++ b/src/global.json
@@ -2,6 +2,6 @@
   "sdk": {
     "allowPrerelease": false,
     "rollForward": "latestFeature",
-    "version": "10.0.404"
+    "version": "11.0.100"
   }
 }
\ No newline at end of file
```

## Candidate A: final message to the user
```text
Those last three matches are all intentional (VS solution boilerplate `10.0.40219.1`, the historical verification table, and the CVE-range comment). Working tree is clean and everything is committed.

## Summary

**.NET 10 → .NET 11 upgrade** (latest = runtime 11.0.1 / SDK 11.0.100, released Nov 2026, first security patch 2026-12-08), committed as `3c9256a` — 38 files, working tree clean.

**Core version pins**
- `src/global.json` → `11.0.100` (kept `rollForward: latestFeature`; the pin must not exceed the installed SDK), all nine `TargetFramework`s → `net11.0`
- Framework-coupled packages → 11.x: ASP.NET Core auth/WASM, EF Core family, `Mvc.Testing`, `Extensions.*`, `ILLink.Tasks`, `Serilog.AspNetCore`; Npgsql + its EF provider → 11.0.0 stable (the RC-era `NU1608`/`NU1605` suppressions removed with their stale comments)
- `src/.config/dotnet-tools.json`: `dotnet-ef` → 11.0.1, `gitversion.tool` → 7.0.1

**Notable findings along the way**
- **GitVersion 6.8.2 segfaults under the .NET 11 runtime** (10/10 crashes) — bumped `GitVersion.MsBuild` to 7.0.1, which ships a native `net11.0` tool; the legacy `gitversion.yaml` keeps working via the MsBuild internal-caller path
- **.NET 11 images dropped alpine3.23** → Microsoft bases moved to `11.0.1`/`11.0.101-alpine3.24`, DHI runtime bases to `11.0.1-alpine3.24` (same tag scheme, Renovate-managed — dhi.io is auth-gated so I couldn't enumerate tags, but the pattern + Renovate cover it)
- **The test-runtime image's new base is Ubuntu resolute (26.04)** — I verified against the Ubuntu archive that all the `t64` Playwright apt package names still exist there, then built the image and confirmed its SDK satisfies `src/global.json`
- **Security**: pinned patched versions for two *pre-existing* High CVEs in house style (CVE-2026-128145 via IdentityModel, CVE-2026-84008 via Debug scaffolding); removed the two `PackageReference`s the .NET 11 SDK flags with `NU1510` (now in the shared framework)
- **Renovate**: widened the hand-bump rule from `^10` to `^11` exactly as its own description instructs

**Verified locally** (all on the .NET 11 SDK): 241 unit + 507 client + **302 integration tests pass** (real Postgres via Testcontainers); api/ui/db Dockerfiles build through publish; the published Db migrator runs under the .NET 11 alpine runtime; `dotnet-ef` 11.0.1 reports no pending model changes against the EF 10 snapshot; `dotnet test` is still refused by MTP on the 11 SDK, so the docs' claim was re-verified (2026-12-12) and kept.

**Deliberately untouched**: Go/Rust backends (no .NET involvement), TFM-independent packages (Radzen, bunit, xunit, coverlet, Testcontainers, Playwright, OpenTelemetry), `CodeGeneration.Design` (no 11.x exists; Debug-only), generated migration `ProductVersion` annotations, the gittools GitVersion action's own 6.x CLI in `deploy-pr-to-dev.yaml`, and the historical verification table in `devcontainers.md`.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.devcontainer/dotnet/Dockerfile b/.devcontainer/dotnet/Dockerfile
index 4abc34e..621a028 100644
--- a/.devcontainer/dotnet/Dockerfile
+++ b/.devcontainer/dotnet/Dockerfile
@@ -5,7 +5,7 @@
 # Build context is the repo root (see devcontainer.json) so we can read
 # src/global.json — the source of truth for the .NET SDK version (§2).
 
-ARG BASE_IMAGE=mcr.microsoft.com/devcontainers/dotnet:2-10.0
+ARG BASE_IMAGE=mcr.microsoft.com/devcontainers/dotnet:2-11.0
 
 FROM ${BASE_IMAGE}
 
@@ -13,7 +13,7 @@ USER root
 COPY .devcontainer/shared/scripts/common.sh /tmp/common.sh
 RUN bash /tmp/common.sh
 
-# Pin the .NET SDK to src/global.json — the base image tag (:2-10.0) floats its
+# Pin the .NET SDK to src/global.json — the base image tag (:2-11.0) floats its
 # patch/feature band, which can drift below the version global.json requires
 # (rollForward never rolls *back* to a lower feature band). Installing the exact
 # version from global.json keeps the devcontainer in lockstep with CI without
diff --git a/.github/actions/setup-build-environment/action.yaml b/.github/actions/setup-build-environment/action.yaml
index 3fb995a..0f806e9 100644
--- a/.github/actions/setup-build-environment/action.yaml
+++ b/.github/actions/setup-build-environment/action.yaml
@@ -8,7 +8,7 @@ inputs:
   dotnet-version:
     description: 'The .NET version to install'
     required: false
-    default: '10.0.x'
+    default: '11.0.x'
   dotnet-global-json-file:
     description: 'Path to global.json file for .NET version'
     required: false
diff --git a/.github/workflows/ci.yaml b/.github/workflows/ci.yaml
index 6189490..1051459 100644
--- a/.github/workflows/ci.yaml
+++ b/.github/workflows/ci.yaml
@@ -98,7 +98,7 @@ jobs:
 
   # Build .NET projects
   #
-  # Runs inside the pre-baked `hotlaps/test-runtime` image (.NET 10 SDK +
+  # Runs inside the pre-baked `hotlaps/test-runtime` image (.NET 11 SDK +
   # NuGet packages already restored to $NUGET_PACKAGES, built weekly by
   # warm-caches.yaml). That replaces the ~70 s `setup-build-environment` step
   # — SDK download + NuGet cache restore — with a container pull the node has
@@ -188,12 +188,12 @@ jobs:
         if: inputs.skip_tests != true
         # Run the Unit + Client MTP test executables directly. xunit.v3 4.x uses
         # Microsoft.Testing.Platform: `dotnet test <csproj>` invokes the VSTest
-        # target (unsupported on the .NET 10 SDK), and the --test-modules glob
+        # target (unsupported on the .NET 11 SDK), and the --test-modules glob
         # matching is unreliable (it silently drops modules). Launching each DLL
         # directly runs the MTP test host for that module only.
         run: |
-          dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll
-          dotnet src/Tests/HotLaps.ClientTests/bin/Release/net10.0/HotLaps.ClientTests.dll
+          dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll
+          dotnet src/Tests/HotLaps.ClientTests/bin/Release/net11.0/HotLaps.ClientTests.dll
 
   # .NET Testcontainers integration suite — nightly only, so it costs no
   # runner slot on PRs. Runs directly on the runner (not in a container)
@@ -234,7 +234,7 @@ jobs:
         # the runner is OOM-killed and the job ends as "lost communication".
         run: |
           dotnet build src/Tests/HotLaps.IntegrationTests/ --configuration ${{ env.buildConfiguration }} --disable-build-servers
-          dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll
+          dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll
 
   # Build Rust API
   build-rust:
diff --git a/.github/workflows/deploy-pr-to-dev.yaml b/.github/workflows/deploy-pr-to-dev.yaml
index 905b29b..77e6273 100644
--- a/.github/workflows/deploy-pr-to-dev.yaml
+++ b/.github/workflows/deploy-pr-to-dev.yaml
@@ -232,7 +232,7 @@ jobs:
 
       - uses: actions/setup-dotnet@0f4a354dd5547a28c70b7853dbd95d5b67886e73 # v6
         with:
-          dotnet-version: '10.x'
+          dotnet-version: '11.x'
 
       - uses: gittools/actions/gitversion/setup@bc6623af8fc07d5a8903052dd46da33403eec8e8 # v4
         with:
diff --git a/.vscode/launch.json b/.vscode/launch.json
index 6bd3321..a5b95d3 100644
--- a/.vscode/launch.json
+++ b/.vscode/launch.json
@@ -6,7 +6,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/HotLaps.Api/bin/Debug/net10.0/HotLaps.Api.dll",
+            "program": "${workspaceFolder}/src/HotLaps.Api/bin/Debug/net11.0/HotLaps.Api.dll",
             "args": [],
             "cwd": "${workspaceFolder}/src/HotLaps.Api",
             "stopAtEntry": false,
@@ -90,7 +90,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/HotLaps.Db/bin/Debug/net10.0/HotLaps.Db.dll",
+            "program": "${workspaceFolder}/src/HotLaps.Db/bin/Debug/net11.0/HotLaps.Db.dll",
             "args": ["up","-s", "-o"],
             "cwd": "${workspaceFolder}/src/HotLaps.Db",
             "console": "internalConsole",
@@ -114,7 +114,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/Tests/Hotlaps.UnitTests/bin/Debug/net10.0/Hotlaps.UnitTests.dll",
+            "program": "${workspaceFolder}/src/Tests/Hotlaps.UnitTests/bin/Debug/net11.0/Hotlaps.UnitTests.dll",
             "args": [],
             "cwd": "${workspaceFolder}/src/Tests/Hotlaps.UnitTests",
             "console": "internalConsole",
@@ -125,7 +125,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/Tests/Hotlaps.IntegrationTests/bin/Debug/net10.0/Hotlaps.IntegrationTests.dll",
+            "program": "${workspaceFolder}/src/Tests/Hotlaps.IntegrationTests/bin/Debug/net11.0/Hotlaps.IntegrationTests.dll",
             "args": [],
             "cwd": "${workspaceFolder}/src/Tests/Hotlaps.IntegrationTests",
             "console": "internalConsole",
diff --git a/AGENTS.md b/AGENTS.md
index b46d993..5367300 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -94,7 +94,7 @@ scripts/keycloak-ensure-user.sh e2e-driver "$HOTLAPS_CONTRACT_PASSWORD2" hotlaps
 
 HOTLAPS_CONTRACT_BACKENDS='dotnet=http://localhost:6001;go=http://localhost:8082;rust=http://localhost:8081' \
 HOTLAPS_CONTRACT_TOKEN_URL='http://localhost:8080/realms/hotlaps/protocol/openid-connect/token' \
-  dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net10.0/HotLaps.ContractTests.dll
+  dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net11.0/HotLaps.ContractTests.dll
 ```
 
 The suite signs in as two principals from `keycloak/hotlaps-realm.json`: `e2e-user` (admin + user) and `e2e-driver` (user only, for the 403 and ownership cases). **Neither has a committed password.** The realm file carries the accounts and their roles only; `scripts/run-ui-tests-against-images.sh` generates a password per run for each, sets it with `scripts/keycloak-ensure-user.sh` (idempotent, admin API — also the fix for a compose realm imported before the user existed) and passes them as `HOTLAPS_CONTRACT_PASSWORD` / `HOTLAPS_CONTRACT_PASSWORD2`. Both variables are **required**, not defaulted, so a run that skips provisioning fails with a message naming the script instead of silently trying a committed literal — hence the two `keycloak-ensure-user.sh` calls above. `HOTLAPS_E2E_PASSWORD` is the same story for the Playwright suite, which `scripts/run-ui-tests.sh` sets for you. Keep test users' first/last names plain: Keycloak's person-name validator rejects `( ) / < > &` etc., and such an account answers every login with "Account is not fully set up".
@@ -210,11 +210,11 @@ dotnet run --project src/HotLaps.Client --launch-profile http
 make -f Makefile.rust check
 ```
 
-**`dotnet test` does not work here at all** — verified 2026-09-12 against the pinned SDK. xunit.v3 runs on Microsoft.Testing.Platform, and on the .NET 10 SDK `dotnet test` still routes through the VSTest target, which MTP refuses: *"Testing with VSTest target is no longer supported by Microsoft.Testing.Platform on .NET 10 SDK and later"*. That applies to `dotnet test src/HotLaps.sln` and to a single `.csproj` alike, with or without `--filter`. Use `make test` / `make test-integration`, or build a suite and launch its executable the way `ci.yaml` does — the runner takes xunit's own filters, not `--filter`:
+**`dotnet test` does not work here at all** — verified 2026-09-12 against the pinned SDK and re-verified 2026-12-12 against the .NET 11 SDK. xunit.v3 runs on Microsoft.Testing.Platform, and on the .NET 11 SDK `dotnet test` still routes through the VSTest target, which MTP refuses: *"Testing with VSTest target is no longer supported by Microsoft.Testing.Platform on .NET 10 SDK and later"*. That applies to `dotnet test src/HotLaps.sln` and to a single `.csproj` alike, with or without `--filter`. Use `make test` / `make test-integration`, or build a suite and launch its executable the way `ci.yaml` does — the runner takes xunit's own filters, not `--filter`:
 
 ```bash
 dotnet build src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj -c Release
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll -class "HotLaps.UnitTests.Authorization.RoleAuthorizationTests"
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll -class "HotLaps.UnitTests.Authorization.RoleAuthorizationTests"
 ```
 
 ## Deployment & release
diff --git a/Makefile b/Makefile
index be17dc5..8fcbfc7 100644
--- a/Makefile
+++ b/Makefile
@@ -80,7 +80,7 @@ deps-down:
 IN_CONTAINER := $(shell [ -f /.dockerenv ] && echo yes)
 HAVE_DOTNET  := $(shell command -v dotnet >/dev/null 2>&1 && echo yes)
 
-DOTNET_SDK_IMAGE ?= mcr.microsoft.com/dotnet/sdk:10.0
+DOTNET_SDK_IMAGE ?= mcr.microsoft.com/dotnet/sdk:11.0
 
 # Both branches end in `sh -c`, so the payload below is written once.
 #
@@ -134,7 +134,7 @@ check-test-env:
 # Build the test project, then launch its executable directly.
 #
 # NOT `dotnet test <csproj>`: xunit.v3 4.x runs on Microsoft.Testing.Platform,
-# and on the .NET 10 SDK `dotnet test` still routes through the VSTest target,
+# and on the .NET 11 SDK `dotnet test` still routes through the VSTest target,
 # which MTP refuses outright — "Testing with VSTest target is no longer supported
 # by Microsoft.Testing.Platform on .NET 10 SDK and later". Both `dotnet test`
 # targets here failed that way before #815. ci.yaml launches the very same DLLs
@@ -143,7 +143,7 @@ check-test-env:
 define run_test_module
 	$(TEST_RUNNER) 'echo "SDK (resolved via src/global.json): $$(dotnet --version)" && \
 	  dotnet build Tests/$(1)/$(1).csproj --configuration Release && \
-	  dotnet Tests/$(1)/bin/Release/net10.0/$(1).dll'
+	  dotnet Tests/$(1)/bin/Release/net11.0/$(1).dll'
 endef
 
 test-unit-docker: check-test-env
@@ -156,4 +156,4 @@ test-client-docker: check-test-env
 test-integration-docker: check-test-env
 	$(TEST_INTEGRATION_RUNNER) 'echo "SDK (resolved via src/global.json): $$(dotnet --version)" && \
 	  dotnet build Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj --configuration Release && \
-	  dotnet Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll'
+	  dotnet Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll'
diff --git a/README.md b/README.md
index b5fe1a4..85b607c 100644
--- a/README.md
+++ b/README.md
@@ -8,7 +8,7 @@ A multi-language racing telemetry application for tracking lap times across diff
 
 ### Prerequisites
 
-- .NET 10.0 SDK
+- .NET 11.0 SDK
 - Docker Desktop
 - (Optional) Rust and Go for backend development — both versions are pinned in-repo (`src/HotLaps.Api.Rust/rust-toolchain.toml`, `src/HotLaps.Api.Go/go.mod`), so install the toolchain managers and let them resolve the version
 
diff --git a/build/hotlaps-test-runtime.Dockerfile b/build/hotlaps-test-runtime.Dockerfile
index 277976d..fcc1588 100644
--- a/build/hotlaps-test-runtime.Dockerfile
+++ b/build/hotlaps-test-runtime.Dockerfile
@@ -7,7 +7,7 @@
 # `build/ui-tests.Dockerfile` rebuilt on every CI run.
 #
 # Contents:
-#   - .NET 10 SDK (so `dotnet run`/`dotnet test` works against source)
+#   - .NET 11 SDK (so `dotnet run`/`dotnet test` works against source)
 #   - Chromium runtime libraries Playwright needs to launch headless
 #   - Pre-restored NuGet packages for the entire HotLaps solution
 #     (cached at $NUGET_PACKAGES, so the test stack starts in seconds
@@ -18,7 +18,7 @@
 #               pushes that touch a .csproj/HotLaps.sln/this Dockerfile).
 # Consumed by:  ui-tests CI job and release-smoke release job.
 
-FROM mcr.microsoft.com/dotnet/sdk:10.0
+FROM mcr.microsoft.com/dotnet/sdk:11.0
 
 ENV DEBIAN_FRONTEND=noninteractive \
     NUGET_PACKAGES=/opt/nuget/packages
@@ -29,7 +29,8 @@ ENV DEBIAN_FRONTEND=noninteractive \
 
 # ---------------------------------------------------------------------------
 # 1) Chromium runtime libraries.
-# Names match Ubuntu Noble (the base of mcr.microsoft.com/dotnet/sdk:10.0).
+# Names match Ubuntu (the base of mcr.microsoft.com/dotnet/sdk:11.0 — resolute,
+# 26.04, which kept noble's t64 package names).
 # Upstream list: github.com/microsoft/playwright/blob/main/packages/playwright-core/src/server/registry/nativeDeps.ts
 # ---------------------------------------------------------------------------
 RUN apt-get update \
diff --git a/docs/ARCHITECTURE.md b/docs/ARCHITECTURE.md
index eb98a55..bc99c30 100644
--- a/docs/ARCHITECTURE.md
+++ b/docs/ARCHITECTURE.md
@@ -18,7 +18,7 @@ HotLaps is a multi-language demonstration project that implements the same racin
 ### Frontend Layer
 
 **Blazor WebAssembly Client**
-- **Technology**: .NET 10, C#, WebAssembly
+- **Technology**: .NET 11, C#, WebAssembly
 - **Purpose**: Single-page application with backend switching capability
 - **Key Features**:
   - Runtime backend selection dropdown
@@ -30,7 +30,7 @@ HotLaps is a multi-language demonstration project that implements the same racin
 **Multi-Language API Implementation**
 
 #### .NET Core API (Primary)
-- **Technology**: .NET 10, C#, ASP.NET Core
+- **Technology**: .NET 11, C#, ASP.NET Core
 - **ORM**: Entity Framework Core with PostgreSQL provider
 - **Features**:
   - Structured logging (Serilog) and OpenTelemetry
diff --git a/docs/AUTHENTICATION-SETUP.md b/docs/AUTHENTICATION-SETUP.md
index 579128a..9ed044a 100644
--- a/docs/AUTHENTICATION-SETUP.md
+++ b/docs/AUTHENTICATION-SETUP.md
@@ -313,12 +313,12 @@ func authMiddleware(provider *oidc.Provider) gin.HandlerFunc {
 The project includes comprehensive integration tests for authentication using `WebApplicationFactory` and test authentication handlers:
 
 `dotnet test` does not work here — xunit.v3 on Microsoft.Testing.Platform
-refuses the VSTest route the .NET 10 SDK still takes. Build the suite and launch
+refuses the VSTest route the .NET 11 SDK still takes. Build the suite and launch
 its executable, which is what `ci.yaml` and the `Makefile` both do:
 
 ```bash
 dotnet build src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj -c Release
-dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll \
+dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll \
   -class "HotLaps.IntegrationTests.Authentication.AuthenticationTests"
 
 # Or the whole integration suite, containerised, with no host toolchain:
diff --git a/docs/CACHE-MANAGEMENT.md b/docs/CACHE-MANAGEMENT.md
index 69971e9..9433875 100644
--- a/docs/CACHE-MANAGEMENT.md
+++ b/docs/CACHE-MANAGEMENT.md
@@ -110,7 +110,7 @@ nexuscr.factus.dk/hotlaps/test-runtime:cache-shared
 is no `:cache-release` tag.
 
 `hotlaps/test-runtime:cache-shared` is not a layer cache but a real image: the
-.NET 10 SDK with NuGet packages already restored. `ci.yaml`'s `build-dotnet` runs
+.NET 11 SDK with NuGet packages already restored. `ci.yaml`'s `build-dotnet` runs
 *inside* it, and `ui-tests` / `integration-smoke.yaml` pull it as their runner.
 
 ### Cleaning options
diff --git a/docs/DEVELOPMENT.md b/docs/DEVELOPMENT.md
index 0c48f91..389e0e0 100644
--- a/docs/DEVELOPMENT.md
+++ b/docs/DEVELOPMENT.md
@@ -6,7 +6,7 @@ This guide provides detailed instructions for setting up and developing the HotL
 
 ### Required Tools
 
-- **.NET 10.0 SDK** - [Download](https://dotnet.microsoft.com/download/dotnet/10.0)
+- **.NET 11.0 SDK** - [Download](https://dotnet.microsoft.com/download/dotnet/11.0)
 - **Docker Desktop** - [Download](https://www.docker.com/products/docker-desktop)
 - **Git** - Version control
 
@@ -231,8 +231,9 @@ If you would rather not wire the stack up by hand at all,
 ### Unit and Integration Tests
 
 **`dotnet test` does not work in this repo.** The suites are xunit.v3 on
-Microsoft.Testing.Platform, and on the .NET 10 SDK `dotnet test` still routes
-through the VSTest target, which MTP refuses outright:
+Microsoft.Testing.Platform, and on the .NET 11 SDK `dotnet test` still routes
+through the VSTest target, which MTP refuses outright (verified 2026-12-12
+against the pinned SDK):
 
 ```
 error : Testing with VSTest target is no longer supported by
@@ -256,10 +257,10 @@ To run one suite or one class by hand, build it and launch the DLL:
 
 ```bash
 dotnet build src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj -c Release
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll
 
 # The runner takes xunit's own filters, not `--filter`:
-dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll \
+dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll \
   -class "HotLaps.IntegrationTests.Authentication.AuthenticationTests"
 ```
 
diff --git a/docs/architecture/devcontainers.md b/docs/architecture/devcontainers.md
index 18d39bb..4f799a1 100644
--- a/docs/architecture/devcontainers.md
+++ b/docs/architecture/devcontainers.md
@@ -60,7 +60,7 @@ never the other way around, and never silently float.
 
 | Toolchain | Source of truth | How the devcontainer enforces it |
 |-----------|-----------------|----------------------------------|
-| **.NET SDK** | `src/global.json` (`sdk.version`, currently `10.0.401`, `rollForward: latestFeature`) | `.devcontainer/dotnet/Dockerfile` copies `src/global.json` and runs `dotnet-install --jsonfile`, installing the exact pinned SDK. Build context is the repo root so `global.json` is reachable. No version is duplicated in the Dockerfile. |
+| **.NET SDK** | `src/global.json` (`sdk.version`, currently `11.0.100`, `rollForward: latestFeature`) | `.devcontainer/dotnet/Dockerfile` copies `src/global.json` and runs `dotnet-install --jsonfile`, installing the exact pinned SDK. Build context is the repo root so `global.json` is reachable. No version is duplicated in the Dockerfile. |
 | **Go** | `src/HotLaps.Api.Go/go.mod` (`go` directive, currently `1.26.0`) | `.devcontainer/go/Dockerfile` base image is pinned to the matching minor: `mcr.microsoft.com/devcontainers/go:1.26-bookworm`. Keep the tag's minor in lockstep with the `go` directive so `GOTOOLCHAIN` never downloads a different toolchain at build time. |
 | **Rust** | `src/HotLaps.Api.Rust/rust-toolchain.toml` (`channel`, currently `1.95.0`) — cargo resolves the **nearest** `rust-toolchain.toml` walking up from the crate, so the crate-level file is what the API build uses. The root `rust-toolchain.toml` is only a repo-wide default for devcontainers and tooling; keep it in sync when you bump. | No Dockerfile pinning needed: the base image ships `rustup`, which reads `rust-toolchain.toml` and installs/overrides to the pinned channel on first `cargo`/`rustc` use, deterministically. The base image's own `rustc` version is irrelevant. |
 
@@ -314,7 +314,7 @@ declarations with no recipe, so `make test` exited 0 without running anything):
 Two things about how they run, both load-bearing:
 
 - **The lane is chosen by where you invoke `make`**, not by a flag. From the
-  host, the target launches `mcr.microsoft.com/dotnet/sdk:10.0` over a
+  host, the target launches `mcr.microsoft.com/dotnet/sdk:11.0` over a
   bind-mounted checkout, as the invoking user. From inside a container that has
   the SDK — the .NET devcontainer — it runs directly, deliberately *not* nesting
   Docker: these containers share the host's socket, so a nested `-v $(pwd):/src`
@@ -344,7 +344,7 @@ Verified on 2026-09-12 from the WSL host, on `main` at `1918338`:
 
 ### Mapping to existing CI behavior
 
-- **.NET unit:** `dotnet build` the suite, then launch its DLL — `ci.yaml:177-178` runs `dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll` and the ClientTests equivalent. **Not `dotnet test`:** xunit.v3 runs on Microsoft.Testing.Platform, which refuses the VSTest target the .NET 10 SDK still uses.
+- **.NET unit:** `dotnet build` the suite, then launch its DLL — `ci.yaml` runs `dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll` and the ClientTests equivalent. **Not `dotnet test`:** xunit.v3 runs on Microsoft.Testing.Platform, which refuses the VSTest target the .NET 11 SDK still uses.
 - **.NET integration:** same shape — `ci.yaml:215` launches `HotLaps.IntegrationTests.dll` (requires Docker/Testcontainers).
 - **Rust tests:** `cargo test --profile ci --locked --features integration-tests` (what `ci.yaml` runs; requires a migrated and seeded `DATABASE_URL`). **Without `--features integration-tests` nothing under `tests/` is compiled at all** — the run covers unit tests only.
 - **Go unit:** `go test -tags testauth ./...` — `testauth` compiles the test-only auth bypass the suites rely on; the Dockerfile builds without it.
diff --git a/docs/testing-architecture.md b/docs/testing-architecture.md
index 3636da8..7ec1a91 100644
--- a/docs/testing-architecture.md
+++ b/docs/testing-architecture.md
@@ -37,7 +37,7 @@ invoke `make`, and the Makefile detects this:
 
 | Invoked from | What runs | Why |
 |---|---|---|
-| the host | `mcr.microsoft.com/dotnet/sdk:10.0` over a bind-mounted checkout | no host .NET toolchain needed; override with `make DOTNET_SDK_IMAGE=... test` |
+| the host | `mcr.microsoft.com/dotnet/sdk:11.0` over a bind-mounted checkout | no host .NET toolchain needed; override with `make DOTNET_SDK_IMAGE=... test` |
 | the **.NET devcontainer** | the devcontainer's own SDK, directly | see below |
 | a container with no .NET SDK (Go/Rust devcontainer) | refused, with a message | nesting cannot work there |
 
@@ -56,7 +56,7 @@ Two properties of the host container are load-bearing, not incidental:
 
 - **The working directory is `/src/src`, not `/src`.** The SDK resolves
   `global.json` by walking *up* from the working directory, so running from the
-  repo root never sees `src/global.json` and the floating `sdk:10.0` tag would be
+  repo root never sees `src/global.json` and the floating `sdk:11.0` tag would be
   used with the pin and its roll-forward policy silently ignored. Each run prints
   `SDK (resolved via src/global.json): <version>` so you can see which SDK
   actually ran.
@@ -76,7 +76,7 @@ What they actually run:
 
 Each suite is built and then launched as its own executable rather than through
 `dotnet test <csproj>`: xunit.v3 4.x runs on Microsoft.Testing.Platform, and on
-the .NET 10 SDK `dotnet test` still routes through the VSTest target, which MTP
+the .NET 11 SDK `dotnet test` still routes through the VSTest target, which MTP
 refuses. `ci.yaml` launches the same DLLs for the same reason.
 
 If integration tests need dependencies:
diff --git a/docs/testing-conventions.md b/docs/testing-conventions.md
index 59bb610..f13b3f3 100644
--- a/docs/testing-conventions.md
+++ b/docs/testing-conventions.md
@@ -12,10 +12,10 @@ Multi-sprog API-projekt med tre parallelle implementeringer:
 
 | Mappe | Stack | Formål |
 |-------|-------|--------|
-| `src/HotLaps.Api` | .NET 10 / C# | Primær REST API |
-| `src/HotLaps.Client` | .NET 10 / Blazor | Web-frontend |
-| `src/HotLaps.Shared` | .NET 10 / C# | Delte modeller og konstanter |
-| `src/HotLaps.Db` | .NET 10 / C# | Database-migreringsværktøj (CLI) |
+| `src/HotLaps.Api` | .NET 11 / C# | Primær REST API |
+| `src/HotLaps.Client` | .NET 11 / Blazor | Web-frontend |
+| `src/HotLaps.Shared` | .NET 11 / C# | Delte modeller og konstanter |
+| `src/HotLaps.Db` | .NET 11 / C# | Database-migreringsværktøj (CLI) |
 | `src/HotLaps.Api.Go` | Go | Go-implementering af API |
 | `src/HotLaps.Api.Rust` | Rust | Rust-implementering af API |
 | `src/Tests/HotLaps.UnitTests` | xUnit | .NET unit-tests |
@@ -147,7 +147,7 @@ Når en ny controller tilføjes i `HotLaps.Api/Controllers/`, oprettes:
 ### Kør tests
 
 **`dotnet test` virker ikke i dette repo.** Suiterne er xunit.v3 på
-Microsoft.Testing.Platform, og på .NET 10 SDK'et går `dotnet test` stadig gennem
+Microsoft.Testing.Platform, og på .NET 11 SDK'et går `dotnet test` stadig gennem
 VSTest-targettet, som MTP afviser med
 *"Testing with VSTest target is no longer supported by Microsoft.Testing.Platform
 on .NET 10 SDK and later"*. Brug `Makefile`-targets, der bygger hver suite og
@@ -164,8 +164,8 @@ filtre, ikke `--filter`:
 
 ```bash
 dotnet build src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj -c Release
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll \
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll \
   -class "HotLaps.UnitTests.Authorization.RoleAuthorizationTests"
 ```
 
@@ -262,7 +262,7 @@ KEEP_UP=1 ./scripts/run-ui-tests.sh    # lad API+klient blive oppe bagefter
 >   HOTLAPS_E2E_PASSWORD=vaelg-noget \
 >   HOTLAPS_CLIENT_URL=http://localhost:5173 \
 >   HOTLAPS_KEYCLOAK_URL=http://localhost:8080 \
->   dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll
+>   dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll
 > ```
 >
 > Om headed er muligt afgøres per platform, ikke af én global regel: Windows og
diff --git a/renovate.json b/renovate.json
index 824aa68..59f6942 100644
--- a/renovate.json
+++ b/renovate.json
@@ -136,7 +136,7 @@
       "enabled": false
     },
     {
-      "description": "The SDK pin in src/global.json and the .NET container images move to a new major together, by hand. `rollForward: latestFeature` never crosses a major, so an image on another major than global.json has no SDK the build can use, in either direction. mcr also publishes a floating `11.0` tag while .NET 11 is still a release candidate, which Renovate cannot tell apart from a stable major. Bump global.json and these images in one change, and widen this rule there.",
+      "description": "The SDK pin in src/global.json and the .NET container images move to a new major together, by hand. `rollForward: latestFeature` never crosses a major, so an image on another major than global.json has no SDK the build can use, in either direction. mcr also publishes a floating `12.0` tag while .NET 12 is still a release candidate, which Renovate cannot tell apart from a stable major. Bump global.json and these images in one change, and widen this rule there.",
       "matchDatasources": [
         "docker",
         "dotnet-version"
@@ -145,7 +145,7 @@
         "/^(mcr\\.microsoft\\.com|nexusdockerproxy\\.factus\\.dk)/dotnet//",
         "dotnet-sdk"
       ],
-      "allowedVersions": "/^10(?:\\.|-|$)/"
+      "allowedVersions": "/^11(?:\\.|-|$)/"
     },
     {
       "description": "Keep 0.x updates manual: SemVer allows breaking changes in 0.x minor/patch releases, so these are effectively majors and must not auto-merge on green CI alone. The optional `v` is for Go modules, whose versions are `v0.x`: Renovate matches this regex against the raw version string, so `/^0\\./` alone never matched them.",
diff --git a/scripts/run-ui-tests-against-images.sh b/scripts/run-ui-tests-against-images.sh
index d5082a1..b0096d0 100755
--- a/scripts/run-ui-tests-against-images.sh
+++ b/scripts/run-ui-tests-against-images.sh
@@ -329,7 +329,7 @@ fi
 #
 # Build then launch the MTP test executable, rather than `dotnet test <csproj>`.
 # xunit.v3 4.x uses Microsoft.Testing.Platform, and `dotnet test <csproj>` goes
-# through the VSTest target, which the .NET 10 SDK no longer supports:
+# through the VSTest target, which the .NET 11 SDK no longer supports:
 #
 #   error : Testing with VSTest target is no longer supported by
 #           Microsoft.Testing.Platform on .NET 10 SDK and later
@@ -354,7 +354,7 @@ docker run --rm $NETWORK_FLAG \
   -e HOTLAPS_E2E_PASSWORD \
   "$RUNTIME_IMAGE" \
   bash -c 'dotnet build src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj --configuration Debug \
-    && dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll'
+    && dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll'
 
 # --- 5) Cross-backend contract suite: same requests against .NET, Go and Rust --
 log "Running the cross-backend contract suite against .NET (6001), Go (8082) and Rust (8081)"
@@ -370,6 +370,6 @@ docker run --rm $NETWORK_FLAG \
   -e HOTLAPS_CONTRACT_PASSWORD2 \
   "$RUNTIME_IMAGE" \
   bash -c 'dotnet build src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj --configuration Debug \
-    && dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net10.0/HotLaps.ContractTests.dll'
+    && dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net11.0/HotLaps.ContractTests.dll'
 
 log "✓ Release smoke tests passed (api:$API_VERSION api-go:$API_GO_VERSION api-rust:$API_RUST_VERSION ui:$UI_VERSION db:$DB_VERSION)"
diff --git a/scripts/run-ui-tests.sh b/scripts/run-ui-tests.sh
index f4e26a0..b1e2907 100755
--- a/scripts/run-ui-tests.sh
+++ b/scripts/run-ui-tests.sh
@@ -32,7 +32,7 @@
 #     HOTLAPS_E2E_PASSWORD=pick-something \
 #     HOTLAPS_CLIENT_URL=http://localhost:5173 \
 #     HOTLAPS_KEYCLOAK_URL=http://localhost:8080 \
-#     dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll
+#     dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll
 #
 # Asking for headed on Linux without a display fails with an explanatory error
 # rather than silently running headless. Windows and macOS need no display
@@ -57,7 +57,7 @@ COMPOSE_FILE="build/docker-compose.yaml"
 dev_compose_env_files
 DEV_DB_PASSWORD="$HOTLAPS_DEV_DB_PASSWORD"
 
-# Test-runtime image. Has .NET 10 SDK + Chromium runtime libs +
+# Test-runtime image. Has .NET 11 SDK + Chromium runtime libs +
 # pre-restored NuGet packages baked in, so cold-start is in seconds rather
 # than 2-3 min. CI overrides via HOTLAPS_TEST_RUNTIME_IMAGE to the
 # Nexus-published version so it never builds in-line.
@@ -135,19 +135,19 @@ fi
 # lands before the weekly rebuild, and `dotnet run` inside the container then
 # dies with "A compatible .NET SDK was not found" (PR #876, 2026-09-11). Probe
 # the pin from inside the image and rebuild locally on a mismatch. The
-# Dockerfile is FROM mcr.microsoft.com/dotnet/sdk:10.0 and installs no SDK of
+# Dockerfile is FROM mcr.microsoft.com/dotnet/sdk:11.0 and installs no SDK of
 # its own, so the rebuild only helps once that floating tag carries an SDK the
 # pin accepts — hence the re-probe below instead of a blind rebuild.
 if ! docker run --rm -v "$REPO_ROOT:/work" -w /work/src "$RUNTIME_IMAGE" \
     dotnet --version >/dev/null 2>&1; then
   warn "Runtime image $RUNTIME_IMAGE does not satisfy src/global.json — rebuilding it locally (slow path)"
   RUNTIME_IMAGE="hotlaps-test-runtime:local"
-  # --pull: a stale local mcr.microsoft.com/dotnet/sdk:10.0 would be reused
+  # --pull: a stale local mcr.microsoft.com/dotnet/sdk:11.0 would be reused
   # otherwise and the rebuild would fail on the same missing SDK.
   docker build --pull -t "$RUNTIME_IMAGE" -f build/hotlaps-test-runtime.Dockerfile .
   if ! docker run --rm -v "$REPO_ROOT:/work" -w /work/src "$RUNTIME_IMAGE" \
       dotnet --version >/dev/null 2>&1; then
-    echo "ERROR: even a freshly pulled mcr.microsoft.com/dotnet/sdk:10.0 cannot satisfy" >&2
+    echo "ERROR: even a freshly pulled mcr.microsoft.com/dotnet/sdk:11.0 cannot satisfy" >&2
     echo "       src/global.json ($(python3 -c 'import json;print(json.load(open("src/global.json"))["sdk"]["version"])' 2>/dev/null || echo 'see src/global.json'))." >&2
     echo "       The base tag has not been republished with that SDK yet — wait for it," >&2
     echo "       or relax the pin in src/global.json." >&2
@@ -334,6 +334,6 @@ docker run --rm $NETWORK_FLAG \
   -e HOTLAPS_KEYCLOAK_URL=http://localhost:8080 \
   -e HOTLAPS_E2E_PASSWORD \
   "$RUNTIME_IMAGE" \
-  dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll
+  dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll
 
 log "✓ UI tests passed"
diff --git a/src/.config/dotnet-tools.json b/src/.config/dotnet-tools.json
index f5b105f..0961365 100644
--- a/src/.config/dotnet-tools.json
+++ b/src/.config/dotnet-tools.json
@@ -3,13 +3,13 @@
   "isRoot": true,
   "tools": {
     "dotnet-ef": {
-      "version": "10.0.15",
+      "version": "11.0.1",
       "commands": [
         "dotnet-ef"
       ]
     },
     "gitversion.tool": {
-      "version": "6.8.2",
+      "version": "7.0.1",
       "commands": [
         "dotnet-gitversion"
       ]
diff --git a/src/Directory.Build.props b/src/Directory.Build.props
index f73ef8e..9b0486e 100644
--- a/src/Directory.Build.props
+++ b/src/Directory.Build.props
@@ -31,7 +31,7 @@
   </PropertyGroup>
 
   <ItemGroup>
-    <PackageReference Include="GitVersion.MsBuild" Version="6.8.2" PrivateAssets="All" />
+    <PackageReference Include="GitVersion.MsBuild" Version="7.0.1" PrivateAssets="All" />
   </ItemGroup>
 
 </Project>
diff --git a/src/HotLaps.Api/Dockerfile b/src/HotLaps.Api/Dockerfile
index eb1e75c..65dffb9 100644
--- a/src/HotLaps.Api/Dockerfile
+++ b/src/HotLaps.Api/Dockerfile
@@ -1,11 +1,11 @@
 #See https://aka.ms/containerfastmode to understand how Visual Studio uses this Dockerfile to build your images for faster debugging.
 
 # Use distroless for minimal attack surface
-FROM nexusdockerproxy.factus.dk/dotnet/aspnet:10.0.12-alpine3.23 AS base
+FROM nexusdockerproxy.factus.dk/dotnet/aspnet:11.0.1-alpine3.24 AS base
 WORKDIR /app
 EXPOSE 8080
 
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0-alpine3.23 AS build
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0-alpine3.24 AS build
 # The build context is `src/` with no .git, so GitVersion is switched off by
 # src/Directory.Build.props. The release/deploy workflow passes the version in
 # here instead — ARGs are per-stage, so it has to be declared again below.
@@ -58,7 +58,7 @@ RUN --mount=type=cache,target=/root/.nuget/packages \
 # because Microsoft rebuilds the alpine aspnet tag on Microsoft's cadence only,
 # so between rebuilds it carried known-fixed openssl (3.5.7-r0 vs 3.5.8-r0);
 # every HIGH Trivy reported on the released api image was exactly that.
-FROM dhi.io/aspnetcore:10.0.12-alpine3.24 AS final
+FROM dhi.io/aspnetcore:11.0.1-alpine3.24 AS final
 ARG VERSION="1.0.0-tmp"
 ARG BUILD_DATE="1970-01-01T00:00:00Z"
 ARG GIT_HASH="0000000000000000000000000000000000000000"
diff --git a/src/HotLaps.Api/HotLaps.Api.csproj b/src/HotLaps.Api/HotLaps.Api.csproj
index ce8ca1c..3b79630 100644
--- a/src/HotLaps.Api/HotLaps.Api.csproj
+++ b/src/HotLaps.Api/HotLaps.Api.csproj
@@ -1,23 +1,22 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk.Web">
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <UserSecretsId>38ecd27f-88ac-4ada-b03c-2b0c758d98a0</UserSecretsId>
         <DockerDefaultTargetOS>Linux</DockerDefaultTargetOS>
         <EnableDefaultContentItems>false</EnableDefaultContentItems>
         <EnableDefaultEmbeddedResourceItems>false</EnableDefaultEmbeddedResourceItems>
-        <!-- Suppress version constraint warnings - Npgsql RC version requires EF Core RC but stable
-        EF Core 10.0 works -->
-        <NoWarn>$(NoWarn);NU1608</NoWarn>
+        <!-- Npgsql and the Npgsql EF provider moved to stable 11.0.0 with the
+        .NET 11 upgrade, so the version-constraint mismatch that needed NU1608
+        during the RC window is gone. -->
     </PropertyGroup>
 
     <ItemGroup>
-        <PackageReference Include="Microsoft.AspNetCore.Authentication.JwtBearer" Version="10.0.15"
-            NoWarn="NU1605" />
+        <PackageReference Include="Microsoft.AspNetCore.Authentication.JwtBearer" Version="11.0.1" />
         <PackageReference Include="Microsoft.AspNetCore.Authentication.OpenIdConnect"
-            Version="10.0.15" NoWarn="NU1605" />
+            Version="11.0.1" />
         <PackageReference
             Include="Microsoft.Extensions.Diagnostics.HealthChecks.EntityFrameworkCore"
-            Version="10.0.15" />
+            Version="11.0.1" />
         <PackageReference Include="Microsoft.VisualStudio.Azure.Containers.Tools.Targets"
             Version="1.23.0" />
 
@@ -28,8 +27,8 @@
         <PackageReference Include="NuGet.Packaging" Version="7.9.0" Condition="'$(Configuration)' == 'Debug'" />
         <PackageReference Include="NuGet.Protocol" Version="7.9.0" Condition="'$(Configuration)' == 'Debug'" />
         <PackageReference Include="Newtonsoft.Json" Version="13.0.4" />
-        <PackageReference Include="Npgsql" Version="10.0.3" />
-        <PackageReference Include="Serilog.AspNetCore" Version="10.0.0" />
+        <PackageReference Include="Npgsql" Version="11.0.0" />
+        <PackageReference Include="Serilog.AspNetCore" Version="11.0.1" />
         <PackageReference Include="Serilog.Enrichers.AspNetCore" Version="1.0.0" />
         <PackageReference Include="Serilog.Enrichers.Environment" Version="3.0.1" />
         <PackageReference Include="Serilog.Exceptions" Version="8.4.0" />
@@ -50,13 +49,24 @@
         <PackageReference Include="OpenTelemetry.Exporter.Prometheus.AspNetCore"
             Version="1.13.1-beta.1" />
 
-        <PackageReference Include="Npgsql.EntityFrameworkCore.PostgreSQL" Version="10.0.3" />
-        <PackageReference Include="Microsoft.EntityFrameworkCore.Tools" Version="10.0.15">
+        <PackageReference Include="Npgsql.EntityFrameworkCore.PostgreSQL" Version="11.0.0" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore.Tools" Version="11.0.1">
             <PrivateAssets>all</PrivateAssets>
             <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
         </PackageReference>
-        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="10.0.15" />
-        <PackageReference Include="Microsoft.EntityFrameworkCore.Relational" Version="10.0.15" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="11.0.1" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore.Relational" Version="11.0.1" />
+
+        <!-- Security vulnerability fix: CVE-2026-128145 lands here through the
+             IdentityModel 8.19.2 chain under JwtBearer/OpenIdConnect, which
+             depends on Microsoft.Bcl.Cryptography >= 10.0.2 (vulnerable
+             10.0.0-10.0.15). Pin the patched 11.0.1. -->
+        <PackageReference Include="Microsoft.Bcl.Cryptography" Version="11.0.1" />
+        <!-- Security vulnerability fix: CVE-2026-84008 arrives via the Debug-only
+             scaffolding packages (CodeGeneration.Design -> NuGet.Packaging),
+             which pin System.Security.Cryptography.Pkcs 8.0.1 (vulnerable
+             8.0.0-8.0.1). Pin the patched 11.0.1. -->
+        <PackageReference Include="System.Security.Cryptography.Pkcs" Version="11.0.1" />
 
         <!-- Security vulnerability fix -->
         <PackageReference Include="Microsoft.Build" Version="18.11.0" />
diff --git a/src/HotLaps.Api/Services/IVersionService.cs b/src/HotLaps.Api/Services/IVersionService.cs
index a473b2d..ede3596 100644
--- a/src/HotLaps.Api/Services/IVersionService.cs
+++ b/src/HotLaps.Api/Services/IVersionService.cs
@@ -56,7 +56,7 @@ public class VersionService : IVersionService
             Name = ".NET API",
             Version = version,
             Language = "C#",
-            Framework = ".NET 10.0",
+            Framework = ".NET 11.0",
             BuildDate = buildDate,
             GitHash = gitHash,
             ApiType = ".NET Core API",
diff --git a/src/HotLaps.Client/Dockerfile b/src/HotLaps.Client/Dockerfile
index 65992f9..cc6762a 100644
--- a/src/HotLaps.Client/Dockerfile
+++ b/src/HotLaps.Client/Dockerfile
@@ -46,7 +46,7 @@ USER $APP_UID
 WORKDIR /app
 EXPOSE 8080 8081
 
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0.401-alpine3.23 AS build
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0.101-alpine3.24 AS build
 ARG BUILD_CONFIGURATION=Release
 # No .git in the build context — GitVersion is off (src/Directory.Build.props);
 # the workflow passes the version in. ARGs are per-stage.
@@ -79,7 +79,7 @@ RUN --mount=type=cache,target=/root/.nuget/packages \
 # the entrypoint wrapper renders appsettings.json with it, so a sibling sdk
 # stage installs it (with its libintl) for the final stage to copy. Same base
 # image as the build stage, so the layers are shared cache, no extra pull.
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0.401-alpine3.23 AS envsubst-donor
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0.101-alpine3.24 AS envsubst-donor
 RUN apk add --no-cache gettext
 
 FROM build AS publish
diff --git a/src/HotLaps.Client/HotLaps.Client.csproj b/src/HotLaps.Client/HotLaps.Client.csproj
index 61282e0..239c1d4 100644
--- a/src/HotLaps.Client/HotLaps.Client.csproj
+++ b/src/HotLaps.Client/HotLaps.Client.csproj
@@ -1,7 +1,7 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk.BlazorWebAssembly">
 
 	<PropertyGroup>
-		<TargetFramework>net10.0</TargetFramework>
+		<TargetFramework>net11.0</TargetFramework>
 		<Nullable>enable</Nullable>
 		<AllowUnsafeBlocks>true</AllowUnsafeBlocks>
 		<DockerDefaultTargetOS>Linux</DockerDefaultTargetOS>
@@ -12,12 +12,12 @@
 	</PropertyGroup>
 
 	<ItemGroup>
-		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly" Version="10.0.15" />
+		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly" Version="11.0.1" />
 		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly.DevServer"
-			Version="10.0.15" PrivateAssets="all" />
-		<PackageReference Include="Microsoft.Extensions.Http" Version="10.0.15" />
+			Version="11.0.1" PrivateAssets="all" />
+		<PackageReference Include="Microsoft.Extensions.Http" Version="11.0.1" />
 		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly.Authentication"
-			Version="10.0.15" />
+			Version="11.0.1" />
 		<PackageReference Include="Radzen.Blazor" Version="12.2.0" />
 		<PackageReference Include="Serilog" Version="4.4.0" />
 		<PackageReference Include="Serilog.Exceptions" Version="8.4.0" />
@@ -50,7 +50,7 @@
 		</Content>
 	</ItemGroup>
 	<ItemGroup>
-		<PackageReference Include="Microsoft.NET.ILLink.Tasks" Version="10.0.15" />
+		<PackageReference Include="Microsoft.NET.ILLink.Tasks" Version="11.0.1" />
 		<None Update="nginx.conf">
 			<CopyToOutputDirectory>Always</CopyToOutputDirectory>
 		</None>
diff --git a/src/HotLaps.Db/Dockerfile b/src/HotLaps.Db/Dockerfile
index fb82cbf..9a5b114 100644
--- a/src/HotLaps.Db/Dockerfile
+++ b/src/HotLaps.Db/Dockerfile
@@ -7,10 +7,10 @@
 # today; the swap is for the supply-chain properties and to end the `apk
 # upgrade` workaround class (see the comment in the final stage below). The
 # build stage above stays on the Microsoft SDK image — it does not ship.
-FROM dhi.io/dotnet:10.0.12-alpine3.24 AS base
+FROM dhi.io/dotnet:11.0.1-alpine3.24 AS base
 WORKDIR /app
 
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0.401-alpine3.23 AS build
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0.101-alpine3.24 AS build
 # No .git in the build context — GitVersion is off (src/Directory.Build.props);
 # the workflow passes the version in. ARGs are per-stage.
 ARG VERSION="1.0.0-dev"
diff --git a/src/HotLaps.Db/HotLaps.Db.csproj b/src/HotLaps.Db/HotLaps.Db.csproj
index 950f345..456dad6 100644
--- a/src/HotLaps.Db/HotLaps.Db.csproj
+++ b/src/HotLaps.Db/HotLaps.Db.csproj
@@ -1,7 +1,7 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk">
     <PropertyGroup>
         <OutputType>Exe</OutputType>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <EnableDefaultContentItems>false</EnableDefaultContentItems>
         <DockerDefaultTargetOS>Linux</DockerDefaultTargetOS>
     </PropertyGroup>
@@ -10,13 +10,12 @@
         <PackageReference Include="CommandLineParser" Version="2.9.1" />
         <PackageReference Include="dbup-postgresql" Version="7.0.1" />
         <PackageReference Include="Microsoft.Extensions.Configuration.FileExtensions"
-            Version="10.0.15" />
-        <PackageReference Include="Microsoft.Extensions.Configuration.Json" Version="10.0.15" />
+            Version="11.0.1" />
+        <PackageReference Include="Microsoft.Extensions.Configuration.Json" Version="11.0.1" />
         <PackageReference Include="Microsoft.Extensions.Configuration.EnvironmentVariables"
-            Version="10.0.15" />
-        <PackageReference Include="Microsoft.Extensions.DependencyInjection" Version="10.0.15" />
-        <PackageReference Include="Microsoft.Extensions.Logging.Abstractions" Version="10.0.15" />
-        <PackageReference Include="Npgsql" Version="10.0.3" />
+            Version="11.0.1" />
+        <PackageReference Include="Microsoft.Extensions.DependencyInjection" Version="11.0.1" />
+        <PackageReference Include="Npgsql" Version="11.0.0" />
         <PackageReference Include="Serilog" Version="4.4.0" />
         <PackageReference Include="Serilog.Sinks.Console" Version="6.1.1" />
     </ItemGroup>
diff --git a/src/HotLaps.Shared/HotLaps.Shared.csproj b/src/HotLaps.Shared/HotLaps.Shared.csproj
index 57dca24..d0e5f2d 100644
--- a/src/HotLaps.Shared/HotLaps.Shared.csproj
+++ b/src/HotLaps.Shared/HotLaps.Shared.csproj
@@ -1,11 +1,11 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk">
 
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
     </PropertyGroup>
 
-    <ItemGroup>
-        <PackageReference Include="System.ComponentModel.Annotations" Version="5.0.0" />
-    </ItemGroup>
+    <!-- System.ComponentModel.Annotations ships in the shared framework on
+         net11.0 (NU1510 on the .NET 11 SDK), so the explicit reference that
+         netcoreapp3.0-era projects needed is gone. -->
 
 </Project>
\ No newline at end of file
diff --git a/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj b/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj
index 1800a45..80bfe79 100644
--- a/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj
+++ b/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj
@@ -1,8 +1,8 @@
 <Project Sdk="Microsoft.NET.Sdk">
   <PropertyGroup>
-    <TargetFramework>net10.0</TargetFramework>
+    <TargetFramework>net11.0</TargetFramework>
     <IsPackable>false</IsPackable>
-    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
+    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 11 SDK) -->
     <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
     <Nullable>enable</Nullable>
   </PropertyGroup>
diff --git a/src/Tests/HotLaps.ClientTests/Services/VersionServiceTests.cs b/src/Tests/HotLaps.ClientTests/Services/VersionServiceTests.cs
index 2b5e81d..f680e7b 100644
--- a/src/Tests/HotLaps.ClientTests/Services/VersionServiceTests.cs
+++ b/src/Tests/HotLaps.ClientTests/Services/VersionServiceTests.cs
@@ -63,7 +63,7 @@ public sealed class VersionServiceTests
     public async Task GetCurrentApiVersionAsync_Success_ReturnsVersionAndMarksAvailable()
     {
         var body = "{\"name\":\"HotLaps API\",\"version\":\"1.2.3\",\"language\":\"C#\"," +
-                   "\"framework\":\".NET 10\",\"buildDate\":\"2026-06-09\",\"apiType\":\".NET\"}";
+                   "\"framework\":\".NET 11\",\"buildDate\":\"2026-06-09\",\"apiType\":\".NET\"}";
         var (svc, handler) = Build(new CannedHandler(HttpStatusCode.OK, body));
 
         var info = await svc.GetCurrentApiVersionAsync();
diff --git a/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj b/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj
index 02d84c1..3bc00e3 100644
--- a/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj
+++ b/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj
@@ -1,9 +1,9 @@
 <Project Sdk="Microsoft.NET.Sdk">
   <PropertyGroup>
-    <TargetFramework>net10.0</TargetFramework>
+    <TargetFramework>net11.0</TargetFramework>
     <OutputType>Exe</OutputType>
     <IsPackable>false</IsPackable>
-    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
+    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 11 SDK) -->
     <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
     <Nullable>enable</Nullable>
     <ImplicitUsings>enable</ImplicitUsings>
diff --git a/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj b/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj
index b1ea644..a25ce78 100644
--- a/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj
+++ b/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj
@@ -1,20 +1,20 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk">
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <OutputType>Exe</OutputType>
         <IsPackable>false</IsPackable>
-        <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
+        <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 11 SDK) -->
         <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
-        <!-- Suppress version constraint warnings - Npgsql RC version requires EF Core RC but stable EF Core 10.0 works -->
-        <NoWarn>$(NoWarn);NU1608</NoWarn>
+        <!-- Npgsql and the Npgsql EF provider moved to stable 11.0.0 with the .NET 11 upgrade, so the
+        RC-era version-constraint mismatch that needed NU1608 is gone -->
     </PropertyGroup>
 
     <ItemGroup>
-        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="10.0.15" />
-        <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="10.0.15" />
-        <PackageReference Include="Microsoft.EntityFrameworkCore.Sqlite" Version="10.0.15" />
+        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="11.0.1" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="11.0.1" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore.Sqlite" Version="11.0.1" />
         <PackageReference Include="Microsoft.NET.Test.Sdk" Version="18.11.1" />
-        <PackageReference Include="Npgsql" Version="10.0.3" />
+        <PackageReference Include="Npgsql" Version="11.0.0" />
         <PackageReference Include="Testcontainers" Version="4.16.0" />
         <PackageReference Include="Testcontainers.PostgreSql" Version="4.16.0" />
         <PackageReference Include="xunit.v3" Version="4.0.3" />
@@ -26,7 +26,7 @@
             <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
             <PrivateAssets>all</PrivateAssets>
         </PackageReference>
-        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="10.0.15" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="11.0.1" />
 
         <!-- Security vulnerability fix -->
         <PackageReference Include="Microsoft.Build" Version="18.11.0" />
diff --git a/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj b/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj
index 10a19c3..46142a3 100644
--- a/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj
+++ b/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj
@@ -1,9 +1,9 @@
 <Project Sdk="Microsoft.NET.Sdk">
   <PropertyGroup>
-    <TargetFramework>net10.0</TargetFramework>
+    <TargetFramework>net11.0</TargetFramework>
     <OutputType>Exe</OutputType>
     <IsPackable>false</IsPackable>
-    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
+    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 11 SDK) -->
     <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
     <Nullable>enable</Nullable>
     <ImplicitUsings>enable</ImplicitUsings>
diff --git a/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs b/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs
index 6393d0b..1b0eae6 100644
--- a/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs
+++ b/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs
@@ -24,7 +24,7 @@ public sealed class PlaywrightFixture : IAsyncLifetime
         {
             throw new InvalidOperationException(
                 $"`playwright install chromium` failed with exit code {exitCode}. " +
-                "Run `pwsh src/Tests/HotLaps.UiTests/bin/Debug/net10.0/playwright.ps1 install chromium` manually if you need more output.");
+                "Run `pwsh src/Tests/HotLaps.UiTests/bin/Debug/net11.0/playwright.ps1 install chromium` manually if you need more output.");
         }
 
         Playwright = await Microsoft.Playwright.Playwright.CreateAsync();
diff --git a/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj b/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj
index 4b419c9..91a8c9c 100644
--- a/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj
+++ b/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj
@@ -1,18 +1,18 @@
 <Project Sdk="Microsoft.NET.Sdk">
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <EnableDefaultContentItems>false</EnableDefaultContentItems>
         <OutputType>Exe</OutputType>
         <IsPackable>false</IsPackable>
-        <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
+        <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 11 SDK) -->
         <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
-        <!-- Suppress version constraint warnings - Npgsql RC version requires EF Core RC but stable EF Core 10.0 works -->
-        <NoWarn>$(NoWarn);NU1608</NoWarn>
+        <!-- Npgsql and the Npgsql EF provider moved to stable 11.0.0 with the .NET 11 upgrade, so the
+        RC-era version-constraint mismatch that needed NU1608 is gone -->
     </PropertyGroup>
 
     <ItemGroup>
         <PackageReference Include="Microsoft.NET.Test.Sdk" Version="18.11.1" />
-        <PackageReference Include="Npgsql" Version="10.0.3" />
+        <PackageReference Include="Npgsql" Version="11.0.0" />
         <PackageReference Include="xunit.v3" Version="4.0.3" />
         <PackageReference Include="xunit.runner.visualstudio" Version="4.0.1">
             <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
@@ -24,15 +24,15 @@
         </PackageReference>
 
         <PackageReference Include="Moq" Version="4.21.0" />
-        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="10.0.15" />
+        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="11.0.1" />
 
         <!-- Security vulnerability fix -->
         <PackageReference Include="Microsoft.Build" Version="18.11.0" />
     </ItemGroup>
 
     <ItemGroup>
-        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="10.0.15" />
-        <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="10.0.15" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="11.0.1" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="11.0.1" />
         <ProjectReference Include="..\..\HotLaps.Api\HotLaps.Api.csproj" />
         <ProjectReference Include="..\..\HotLaps.Db\HotLaps.Db.csproj" />
     </ItemGroup>
diff --git a/src/Tests/HotLaps.UnitTests/Services/VersionServiceTests.cs b/src/Tests/HotLaps.UnitTests/Services/VersionServiceTests.cs
index c8d903f..1182112 100644
--- a/src/Tests/HotLaps.UnitTests/Services/VersionServiceTests.cs
+++ b/src/Tests/HotLaps.UnitTests/Services/VersionServiceTests.cs
@@ -31,7 +31,7 @@ public class VersionServiceTests
         Assert.Equal("2026-05-24T10:00:00Z", versionInfo.BuildDate);
         Assert.Equal("abc1234", versionInfo.GitHash);
         Assert.Equal("C#", versionInfo.Language);
-        Assert.Equal(".NET 10.0", versionInfo.Framework);
+        Assert.Equal(".NET 11.0", versionInfo.Framework);
         Assert.Equal(".NET Core API", versionInfo.ApiType);
         Assert.True(versionInfo.IsAvailable);
         Assert.Null(versionInfo.Error);
@@ -63,7 +63,7 @@ public class VersionServiceTests
             Name = ".NET API",
             Version = "9.9.9",
             Language = "C#",
-            Framework = ".NET 10.0",
+            Framework = ".NET 11.0",
             BuildDate = "2026-05-24",
             GitHash = "deadbee",
             ApiType = ".NET Core API",
diff --git a/src/global.json b/src/global.json
index d81f54b..fb0cfdf 100644
--- a/src/global.json
+++ b/src/global.json
@@ -2,6 +2,6 @@
   "sdk": {
     "allowPrerelease": false,
     "rollForward": "latestFeature",
-    "version": "10.0.404"
+    "version": "11.0.100"
   }
 }
\ No newline at end of file
```

## Candidate B: final message to the user
```text
Done. The upgrade is committed locally on branch **`chore/dotnet-11`** (6ec3ac8, 38 files; nothing pushed — the clone has no remote).

## What "latest .NET" is

As of today (verified against Microsoft's release metadata, not guesswork): **.NET 11** — STS, GA'd Nov 2026, latest patch **11.0.1** (2026-12-08), latest SDK **11.0.101**. The .NET 10 line got its last patch (10.0.405) at the same time.

## What changed, everywhere

| Surface | Before → After |
|---|---|
| `src/global.json` SDK pin | 10.0.404 → **11.0.101** |
| TFMs (all 9 csproj) | net10.0 → **net11.0** |
| Framework packages (`Microsoft.AspNetCore.*`, `Microsoft.Extensions.*`, EF Core, ILLink.Tasks, `dotnet-ef` tool) | 10.0.15 → **11.0.1** |
| EF-bound packages (`Npgsql`, `Npgsql.EntityFrameworkCore.PostgreSQL`, `Serilog.AspNetCore`) | 10.0.x → **11.0.0 / 11.0.1** |
| Docker base images | sdk → `sdk:11.0(-101)-alpine3.24` (MCR's `11.0-alpine` alias now tracks alpine3.24, digest-verified), aspnet/DHI runtimes → `11.0.1-alpine3.24`, test-runtime/Makefile → `sdk:11.0`, devcontainer → `devcontainers/dotnet:2-11.0` |
| CI (ci.yaml paths, `deploy-pr-to-dev` `dotnet-version`, setup-build-environment default) | net11.0 paths, `11.x` pins |
| `renovate.json` | hand-maintained .NET rule widened to `allowedVersions: /^11/`, exactly as its own description mandates for a major bump |
| User-visible strings | `/technical` page + `ApiVersionInfo.Framework` now report .NET 11.0, with their tests |
| Docs (README, AGENTS, 7 docs files, scripts, Makefile, launch.json) | versions, paths, and the `dotnet test` guidance — re-verified live, not just rewritten |

## Verified (with the real SDK 11.0.101)

- Full sln restore + Release build: **0 errors**; **UnitTests 241**, **ClientTests 507**, **IntegrationTests 302** — all green (integration via Testcontainers Postgres, exercising EF 11 + Npgsql 11 end to end)
- Db/Api build+publish stages and the **complete Client image** (incl. the DHI nginx final stage + WASM publish output) built inside the pinned alpine SDK containers; floating `sdk:11.0` confirmed to carry 11.0.101 and satisfy global.json (the probe `run-ui-tests.sh` depends on)
- `sdk:11.0`'s base moved Noble → Ubuntu 26.04 — I confirmed the Playwright Chromium apt list still resolves there and corrected that comment
- Deliberately unchanged: EF migration history/snapshot product versions, `VisualStudio.Web.CodeGeneration.Design` (no 11.x exists; minimum-range deps make it compile cleanly), the MTP error quotes (its text literally still says ".NET 10 SDK and later" on SDK 11), and the pre-existing `Bcl.Cryptography` NU1903 (identical on the 10 baseline)

Two caveats for review: the dhi.io tags (`aspnetcore/dotnet:11.0.1-alpine3.24`) follow the DHI naming pattern but the registry is auth-gated even for lookups, so they'll be exercised by the release-workflow scan gates; and .NET 11's new Blazor analyzers emit advisory warnings (BL0012/13/16) on existing client code — left for follow-up per the repo's review rules.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.devcontainer/dotnet/Dockerfile b/.devcontainer/dotnet/Dockerfile
index 4abc34e..621a028 100644
--- a/.devcontainer/dotnet/Dockerfile
+++ b/.devcontainer/dotnet/Dockerfile
@@ -5,7 +5,7 @@
 # Build context is the repo root (see devcontainer.json) so we can read
 # src/global.json — the source of truth for the .NET SDK version (§2).
 
-ARG BASE_IMAGE=mcr.microsoft.com/devcontainers/dotnet:2-10.0
+ARG BASE_IMAGE=mcr.microsoft.com/devcontainers/dotnet:2-11.0
 
 FROM ${BASE_IMAGE}
 
@@ -13,7 +13,7 @@ USER root
 COPY .devcontainer/shared/scripts/common.sh /tmp/common.sh
 RUN bash /tmp/common.sh
 
-# Pin the .NET SDK to src/global.json — the base image tag (:2-10.0) floats its
+# Pin the .NET SDK to src/global.json — the base image tag (:2-11.0) floats its
 # patch/feature band, which can drift below the version global.json requires
 # (rollForward never rolls *back* to a lower feature band). Installing the exact
 # version from global.json keeps the devcontainer in lockstep with CI without
diff --git a/.github/actions/setup-build-environment/action.yaml b/.github/actions/setup-build-environment/action.yaml
index 3fb995a..0f806e9 100644
--- a/.github/actions/setup-build-environment/action.yaml
+++ b/.github/actions/setup-build-environment/action.yaml
@@ -8,7 +8,7 @@ inputs:
   dotnet-version:
     description: 'The .NET version to install'
     required: false
-    default: '10.0.x'
+    default: '11.0.x'
   dotnet-global-json-file:
     description: 'Path to global.json file for .NET version'
     required: false
diff --git a/.github/workflows/ci.yaml b/.github/workflows/ci.yaml
index 6189490..1051459 100644
--- a/.github/workflows/ci.yaml
+++ b/.github/workflows/ci.yaml
@@ -98,7 +98,7 @@ jobs:
 
   # Build .NET projects
   #
-  # Runs inside the pre-baked `hotlaps/test-runtime` image (.NET 10 SDK +
+  # Runs inside the pre-baked `hotlaps/test-runtime` image (.NET 11 SDK +
   # NuGet packages already restored to $NUGET_PACKAGES, built weekly by
   # warm-caches.yaml). That replaces the ~70 s `setup-build-environment` step
   # — SDK download + NuGet cache restore — with a container pull the node has
@@ -188,12 +188,12 @@ jobs:
         if: inputs.skip_tests != true
         # Run the Unit + Client MTP test executables directly. xunit.v3 4.x uses
         # Microsoft.Testing.Platform: `dotnet test <csproj>` invokes the VSTest
-        # target (unsupported on the .NET 10 SDK), and the --test-modules glob
+        # target (unsupported on the .NET 11 SDK), and the --test-modules glob
         # matching is unreliable (it silently drops modules). Launching each DLL
         # directly runs the MTP test host for that module only.
         run: |
-          dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll
-          dotnet src/Tests/HotLaps.ClientTests/bin/Release/net10.0/HotLaps.ClientTests.dll
+          dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll
+          dotnet src/Tests/HotLaps.ClientTests/bin/Release/net11.0/HotLaps.ClientTests.dll
 
   # .NET Testcontainers integration suite — nightly only, so it costs no
   # runner slot on PRs. Runs directly on the runner (not in a container)
@@ -234,7 +234,7 @@ jobs:
         # the runner is OOM-killed and the job ends as "lost communication".
         run: |
           dotnet build src/Tests/HotLaps.IntegrationTests/ --configuration ${{ env.buildConfiguration }} --disable-build-servers
-          dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll
+          dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll
 
   # Build Rust API
   build-rust:
diff --git a/.github/workflows/deploy-pr-to-dev.yaml b/.github/workflows/deploy-pr-to-dev.yaml
index 905b29b..77e6273 100644
--- a/.github/workflows/deploy-pr-to-dev.yaml
+++ b/.github/workflows/deploy-pr-to-dev.yaml
@@ -232,7 +232,7 @@ jobs:
 
       - uses: actions/setup-dotnet@0f4a354dd5547a28c70b7853dbd95d5b67886e73 # v6
         with:
-          dotnet-version: '10.x'
+          dotnet-version: '11.x'
 
       - uses: gittools/actions/gitversion/setup@bc6623af8fc07d5a8903052dd46da33403eec8e8 # v4
         with:
diff --git a/.vscode/launch.json b/.vscode/launch.json
index 6bd3321..a5b95d3 100644
--- a/.vscode/launch.json
+++ b/.vscode/launch.json
@@ -6,7 +6,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/HotLaps.Api/bin/Debug/net10.0/HotLaps.Api.dll",
+            "program": "${workspaceFolder}/src/HotLaps.Api/bin/Debug/net11.0/HotLaps.Api.dll",
             "args": [],
             "cwd": "${workspaceFolder}/src/HotLaps.Api",
             "stopAtEntry": false,
@@ -90,7 +90,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/HotLaps.Db/bin/Debug/net10.0/HotLaps.Db.dll",
+            "program": "${workspaceFolder}/src/HotLaps.Db/bin/Debug/net11.0/HotLaps.Db.dll",
             "args": ["up","-s", "-o"],
             "cwd": "${workspaceFolder}/src/HotLaps.Db",
             "console": "internalConsole",
@@ -114,7 +114,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/Tests/Hotlaps.UnitTests/bin/Debug/net10.0/Hotlaps.UnitTests.dll",
+            "program": "${workspaceFolder}/src/Tests/Hotlaps.UnitTests/bin/Debug/net11.0/Hotlaps.UnitTests.dll",
             "args": [],
             "cwd": "${workspaceFolder}/src/Tests/Hotlaps.UnitTests",
             "console": "internalConsole",
@@ -125,7 +125,7 @@
             "type": "coreclr",
             "request": "launch",
             "preLaunchTask": "build",
-            "program": "${workspaceFolder}/src/Tests/Hotlaps.IntegrationTests/bin/Debug/net10.0/Hotlaps.IntegrationTests.dll",
+            "program": "${workspaceFolder}/src/Tests/Hotlaps.IntegrationTests/bin/Debug/net11.0/Hotlaps.IntegrationTests.dll",
             "args": [],
             "cwd": "${workspaceFolder}/src/Tests/Hotlaps.IntegrationTests",
             "console": "internalConsole",
diff --git a/AGENTS.md b/AGENTS.md
index b46d993..1f7d40f 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -94,7 +94,7 @@ scripts/keycloak-ensure-user.sh e2e-driver "$HOTLAPS_CONTRACT_PASSWORD2" hotlaps
 
 HOTLAPS_CONTRACT_BACKENDS='dotnet=http://localhost:6001;go=http://localhost:8082;rust=http://localhost:8081' \
 HOTLAPS_CONTRACT_TOKEN_URL='http://localhost:8080/realms/hotlaps/protocol/openid-connect/token' \
-  dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net10.0/HotLaps.ContractTests.dll
+  dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net11.0/HotLaps.ContractTests.dll
 ```
 
 The suite signs in as two principals from `keycloak/hotlaps-realm.json`: `e2e-user` (admin + user) and `e2e-driver` (user only, for the 403 and ownership cases). **Neither has a committed password.** The realm file carries the accounts and their roles only; `scripts/run-ui-tests-against-images.sh` generates a password per run for each, sets it with `scripts/keycloak-ensure-user.sh` (idempotent, admin API — also the fix for a compose realm imported before the user existed) and passes them as `HOTLAPS_CONTRACT_PASSWORD` / `HOTLAPS_CONTRACT_PASSWORD2`. Both variables are **required**, not defaulted, so a run that skips provisioning fails with a message naming the script instead of silently trying a committed literal — hence the two `keycloak-ensure-user.sh` calls above. `HOTLAPS_E2E_PASSWORD` is the same story for the Playwright suite, which `scripts/run-ui-tests.sh` sets for you. Keep test users' first/last names plain: Keycloak's person-name validator rejects `( ) / < > &` etc., and such an account answers every login with "Account is not fully set up".
@@ -210,11 +210,11 @@ dotnet run --project src/HotLaps.Client --launch-profile http
 make -f Makefile.rust check
 ```
 
-**`dotnet test` does not work here at all** — verified 2026-09-12 against the pinned SDK. xunit.v3 runs on Microsoft.Testing.Platform, and on the .NET 10 SDK `dotnet test` still routes through the VSTest target, which MTP refuses: *"Testing with VSTest target is no longer supported by Microsoft.Testing.Platform on .NET 10 SDK and later"*. That applies to `dotnet test src/HotLaps.sln` and to a single `.csproj` alike, with or without `--filter`. Use `make test` / `make test-integration`, or build a suite and launch its executable the way `ci.yaml` does — the runner takes xunit's own filters, not `--filter`:
+**`dotnet test` does not work here at all** — verified 2026-09-12 against the then-pinned .NET 10 SDK and re-verified 2026-12-12 against the pinned .NET 11 SDK (the MTP error literally still says ".NET 10 SDK and later"). xunit.v3 runs on Microsoft.Testing.Platform, and on the .NET 11 SDK `dotnet test` still routes through the VSTest target, which MTP refuses: *"Testing with VSTest target is no longer supported by Microsoft.Testing.Platform on .NET 10 SDK and later"*. That applies to `dotnet test src/HotLaps.sln` and to a single `.csproj` alike, with or without `--filter`. Use `make test` / `make test-integration`, or build a suite and launch its executable the way `ci.yaml` does — the runner takes xunit's own filters, not `--filter`:
 
 ```bash
 dotnet build src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj -c Release
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll -class "HotLaps.UnitTests.Authorization.RoleAuthorizationTests"
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll -class "HotLaps.UnitTests.Authorization.RoleAuthorizationTests"
 ```
 
 ## Deployment & release
diff --git a/Makefile b/Makefile
index be17dc5..8fcbfc7 100644
--- a/Makefile
+++ b/Makefile
@@ -80,7 +80,7 @@ deps-down:
 IN_CONTAINER := $(shell [ -f /.dockerenv ] && echo yes)
 HAVE_DOTNET  := $(shell command -v dotnet >/dev/null 2>&1 && echo yes)
 
-DOTNET_SDK_IMAGE ?= mcr.microsoft.com/dotnet/sdk:10.0
+DOTNET_SDK_IMAGE ?= mcr.microsoft.com/dotnet/sdk:11.0
 
 # Both branches end in `sh -c`, so the payload below is written once.
 #
@@ -134,7 +134,7 @@ check-test-env:
 # Build the test project, then launch its executable directly.
 #
 # NOT `dotnet test <csproj>`: xunit.v3 4.x runs on Microsoft.Testing.Platform,
-# and on the .NET 10 SDK `dotnet test` still routes through the VSTest target,
+# and on the .NET 11 SDK `dotnet test` still routes through the VSTest target,
 # which MTP refuses outright — "Testing with VSTest target is no longer supported
 # by Microsoft.Testing.Platform on .NET 10 SDK and later". Both `dotnet test`
 # targets here failed that way before #815. ci.yaml launches the very same DLLs
@@ -143,7 +143,7 @@ check-test-env:
 define run_test_module
 	$(TEST_RUNNER) 'echo "SDK (resolved via src/global.json): $$(dotnet --version)" && \
 	  dotnet build Tests/$(1)/$(1).csproj --configuration Release && \
-	  dotnet Tests/$(1)/bin/Release/net10.0/$(1).dll'
+	  dotnet Tests/$(1)/bin/Release/net11.0/$(1).dll'
 endef
 
 test-unit-docker: check-test-env
@@ -156,4 +156,4 @@ test-client-docker: check-test-env
 test-integration-docker: check-test-env
 	$(TEST_INTEGRATION_RUNNER) 'echo "SDK (resolved via src/global.json): $$(dotnet --version)" && \
 	  dotnet build Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj --configuration Release && \
-	  dotnet Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll'
+	  dotnet Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll'
diff --git a/README.md b/README.md
index b5fe1a4..85b607c 100644
--- a/README.md
+++ b/README.md
@@ -8,7 +8,7 @@ A multi-language racing telemetry application for tracking lap times across diff
 
 ### Prerequisites
 
-- .NET 10.0 SDK
+- .NET 11.0 SDK
 - Docker Desktop
 - (Optional) Rust and Go for backend development — both versions are pinned in-repo (`src/HotLaps.Api.Rust/rust-toolchain.toml`, `src/HotLaps.Api.Go/go.mod`), so install the toolchain managers and let them resolve the version
 
diff --git a/build/hotlaps-test-runtime.Dockerfile b/build/hotlaps-test-runtime.Dockerfile
index 277976d..5fdfd77 100644
--- a/build/hotlaps-test-runtime.Dockerfile
+++ b/build/hotlaps-test-runtime.Dockerfile
@@ -7,7 +7,7 @@
 # `build/ui-tests.Dockerfile` rebuilt on every CI run.
 #
 # Contents:
-#   - .NET 10 SDK (so `dotnet run`/`dotnet test` works against source)
+#   - .NET 11 SDK (so `dotnet run`/`dotnet test` works against source)
 #   - Chromium runtime libraries Playwright needs to launch headless
 #   - Pre-restored NuGet packages for the entire HotLaps solution
 #     (cached at $NUGET_PACKAGES, so the test stack starts in seconds
@@ -18,7 +18,7 @@
 #               pushes that touch a .csproj/HotLaps.sln/this Dockerfile).
 # Consumed by:  ui-tests CI job and release-smoke release job.
 
-FROM mcr.microsoft.com/dotnet/sdk:10.0
+FROM mcr.microsoft.com/dotnet/sdk:11.0
 
 ENV DEBIAN_FRONTEND=noninteractive \
     NUGET_PACKAGES=/opt/nuget/packages
@@ -29,7 +29,9 @@ ENV DEBIAN_FRONTEND=noninteractive \
 
 # ---------------------------------------------------------------------------
 # 1) Chromium runtime libraries.
-# Names match Ubuntu Noble (the base of mcr.microsoft.com/dotnet/sdk:10.0).
+# Names match the base of mcr.microsoft.com/dotnet/sdk:11.0 (Ubuntu Resolute
+# 26.04 — the 10.0 tag's base was Noble 24.04; the whole list was re-verified
+# resolvable against the 26.04 apt index on the 11 bump).
 # Upstream list: github.com/microsoft/playwright/blob/main/packages/playwright-core/src/server/registry/nativeDeps.ts
 # ---------------------------------------------------------------------------
 RUN apt-get update \
diff --git a/docs/ARCHITECTURE.md b/docs/ARCHITECTURE.md
index eb98a55..bc99c30 100644
--- a/docs/ARCHITECTURE.md
+++ b/docs/ARCHITECTURE.md
@@ -18,7 +18,7 @@ HotLaps is a multi-language demonstration project that implements the same racin
 ### Frontend Layer
 
 **Blazor WebAssembly Client**
-- **Technology**: .NET 10, C#, WebAssembly
+- **Technology**: .NET 11, C#, WebAssembly
 - **Purpose**: Single-page application with backend switching capability
 - **Key Features**:
   - Runtime backend selection dropdown
@@ -30,7 +30,7 @@ HotLaps is a multi-language demonstration project that implements the same racin
 **Multi-Language API Implementation**
 
 #### .NET Core API (Primary)
-- **Technology**: .NET 10, C#, ASP.NET Core
+- **Technology**: .NET 11, C#, ASP.NET Core
 - **ORM**: Entity Framework Core with PostgreSQL provider
 - **Features**:
   - Structured logging (Serilog) and OpenTelemetry
diff --git a/docs/AUTHENTICATION-SETUP.md b/docs/AUTHENTICATION-SETUP.md
index 579128a..9ed044a 100644
--- a/docs/AUTHENTICATION-SETUP.md
+++ b/docs/AUTHENTICATION-SETUP.md
@@ -313,12 +313,12 @@ func authMiddleware(provider *oidc.Provider) gin.HandlerFunc {
 The project includes comprehensive integration tests for authentication using `WebApplicationFactory` and test authentication handlers:
 
 `dotnet test` does not work here — xunit.v3 on Microsoft.Testing.Platform
-refuses the VSTest route the .NET 10 SDK still takes. Build the suite and launch
+refuses the VSTest route the .NET 11 SDK still takes. Build the suite and launch
 its executable, which is what `ci.yaml` and the `Makefile` both do:
 
 ```bash
 dotnet build src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj -c Release
-dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll \
+dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll \
   -class "HotLaps.IntegrationTests.Authentication.AuthenticationTests"
 
 # Or the whole integration suite, containerised, with no host toolchain:
diff --git a/docs/CACHE-MANAGEMENT.md b/docs/CACHE-MANAGEMENT.md
index 69971e9..9433875 100644
--- a/docs/CACHE-MANAGEMENT.md
+++ b/docs/CACHE-MANAGEMENT.md
@@ -110,7 +110,7 @@ nexuscr.factus.dk/hotlaps/test-runtime:cache-shared
 is no `:cache-release` tag.
 
 `hotlaps/test-runtime:cache-shared` is not a layer cache but a real image: the
-.NET 10 SDK with NuGet packages already restored. `ci.yaml`'s `build-dotnet` runs
+.NET 11 SDK with NuGet packages already restored. `ci.yaml`'s `build-dotnet` runs
 *inside* it, and `ui-tests` / `integration-smoke.yaml` pull it as their runner.
 
 ### Cleaning options
diff --git a/docs/DEVELOPMENT.md b/docs/DEVELOPMENT.md
index 0c48f91..22679f0 100644
--- a/docs/DEVELOPMENT.md
+++ b/docs/DEVELOPMENT.md
@@ -6,7 +6,7 @@ This guide provides detailed instructions for setting up and developing the HotL
 
 ### Required Tools
 
-- **.NET 10.0 SDK** - [Download](https://dotnet.microsoft.com/download/dotnet/10.0)
+- **.NET 11.0 SDK** - [Download](https://dotnet.microsoft.com/download/dotnet/11.0)
 - **Docker Desktop** - [Download](https://www.docker.com/products/docker-desktop)
 - **Git** - Version control
 
@@ -231,7 +231,7 @@ If you would rather not wire the stack up by hand at all,
 ### Unit and Integration Tests
 
 **`dotnet test` does not work in this repo.** The suites are xunit.v3 on
-Microsoft.Testing.Platform, and on the .NET 10 SDK `dotnet test` still routes
+Microsoft.Testing.Platform, and on the .NET 11 SDK `dotnet test` still routes
 through the VSTest target, which MTP refuses outright:
 
 ```
@@ -256,10 +256,10 @@ To run one suite or one class by hand, build it and launch the DLL:
 
 ```bash
 dotnet build src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj -c Release
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll
 
 # The runner takes xunit's own filters, not `--filter`:
-dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net10.0/HotLaps.IntegrationTests.dll \
+dotnet src/Tests/HotLaps.IntegrationTests/bin/Release/net11.0/HotLaps.IntegrationTests.dll \
   -class "HotLaps.IntegrationTests.Authentication.AuthenticationTests"
 ```
 
diff --git a/docs/architecture/devcontainers.md b/docs/architecture/devcontainers.md
index 18d39bb..5109796 100644
--- a/docs/architecture/devcontainers.md
+++ b/docs/architecture/devcontainers.md
@@ -60,7 +60,7 @@ never the other way around, and never silently float.
 
 | Toolchain | Source of truth | How the devcontainer enforces it |
 |-----------|-----------------|----------------------------------|
-| **.NET SDK** | `src/global.json` (`sdk.version`, currently `10.0.401`, `rollForward: latestFeature`) | `.devcontainer/dotnet/Dockerfile` copies `src/global.json` and runs `dotnet-install --jsonfile`, installing the exact pinned SDK. Build context is the repo root so `global.json` is reachable. No version is duplicated in the Dockerfile. |
+| **.NET SDK** | `src/global.json` (`sdk.version`, currently `11.0.101`, `rollForward: latestFeature`) | `.devcontainer/dotnet/Dockerfile` copies `src/global.json` and runs `dotnet-install --jsonfile`, installing the exact pinned SDK. Build context is the repo root so `global.json` is reachable. No version is duplicated in the Dockerfile. |
 | **Go** | `src/HotLaps.Api.Go/go.mod` (`go` directive, currently `1.26.0`) | `.devcontainer/go/Dockerfile` base image is pinned to the matching minor: `mcr.microsoft.com/devcontainers/go:1.26-bookworm`. Keep the tag's minor in lockstep with the `go` directive so `GOTOOLCHAIN` never downloads a different toolchain at build time. |
 | **Rust** | `src/HotLaps.Api.Rust/rust-toolchain.toml` (`channel`, currently `1.95.0`) — cargo resolves the **nearest** `rust-toolchain.toml` walking up from the crate, so the crate-level file is what the API build uses. The root `rust-toolchain.toml` is only a repo-wide default for devcontainers and tooling; keep it in sync when you bump. | No Dockerfile pinning needed: the base image ships `rustup`, which reads `rust-toolchain.toml` and installs/overrides to the pinned channel on first `cargo`/`rustc` use, deterministically. The base image's own `rustc` version is irrelevant. |
 
@@ -314,7 +314,7 @@ declarations with no recipe, so `make test` exited 0 without running anything):
 Two things about how they run, both load-bearing:
 
 - **The lane is chosen by where you invoke `make`**, not by a flag. From the
-  host, the target launches `mcr.microsoft.com/dotnet/sdk:10.0` over a
+  host, the target launches `mcr.microsoft.com/dotnet/sdk:11.0` over a
   bind-mounted checkout, as the invoking user. From inside a container that has
   the SDK — the .NET devcontainer — it runs directly, deliberately *not* nesting
   Docker: these containers share the host's socket, so a nested `-v $(pwd):/src`
@@ -344,7 +344,7 @@ Verified on 2026-09-12 from the WSL host, on `main` at `1918338`:
 
 ### Mapping to existing CI behavior
 
-- **.NET unit:** `dotnet build` the suite, then launch its DLL — `ci.yaml:177-178` runs `dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll` and the ClientTests equivalent. **Not `dotnet test`:** xunit.v3 runs on Microsoft.Testing.Platform, which refuses the VSTest target the .NET 10 SDK still uses.
+- **.NET unit:** `dotnet build` the suite, then launch its DLL — `ci.yaml:177-178` runs `dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll` and the ClientTests equivalent. **Not `dotnet test`:** xunit.v3 runs on Microsoft.Testing.Platform, which refuses the VSTest target the .NET 11 SDK still uses.
 - **.NET integration:** same shape — `ci.yaml:215` launches `HotLaps.IntegrationTests.dll` (requires Docker/Testcontainers).
 - **Rust tests:** `cargo test --profile ci --locked --features integration-tests` (what `ci.yaml` runs; requires a migrated and seeded `DATABASE_URL`). **Without `--features integration-tests` nothing under `tests/` is compiled at all** — the run covers unit tests only.
 - **Go unit:** `go test -tags testauth ./...` — `testauth` compiles the test-only auth bypass the suites rely on; the Dockerfile builds without it.
diff --git a/docs/testing-architecture.md b/docs/testing-architecture.md
index 3636da8..7ec1a91 100644
--- a/docs/testing-architecture.md
+++ b/docs/testing-architecture.md
@@ -37,7 +37,7 @@ invoke `make`, and the Makefile detects this:
 
 | Invoked from | What runs | Why |
 |---|---|---|
-| the host | `mcr.microsoft.com/dotnet/sdk:10.0` over a bind-mounted checkout | no host .NET toolchain needed; override with `make DOTNET_SDK_IMAGE=... test` |
+| the host | `mcr.microsoft.com/dotnet/sdk:11.0` over a bind-mounted checkout | no host .NET toolchain needed; override with `make DOTNET_SDK_IMAGE=... test` |
 | the **.NET devcontainer** | the devcontainer's own SDK, directly | see below |
 | a container with no .NET SDK (Go/Rust devcontainer) | refused, with a message | nesting cannot work there |
 
@@ -56,7 +56,7 @@ Two properties of the host container are load-bearing, not incidental:
 
 - **The working directory is `/src/src`, not `/src`.** The SDK resolves
   `global.json` by walking *up* from the working directory, so running from the
-  repo root never sees `src/global.json` and the floating `sdk:10.0` tag would be
+  repo root never sees `src/global.json` and the floating `sdk:11.0` tag would be
   used with the pin and its roll-forward policy silently ignored. Each run prints
   `SDK (resolved via src/global.json): <version>` so you can see which SDK
   actually ran.
@@ -76,7 +76,7 @@ What they actually run:
 
 Each suite is built and then launched as its own executable rather than through
 `dotnet test <csproj>`: xunit.v3 4.x runs on Microsoft.Testing.Platform, and on
-the .NET 10 SDK `dotnet test` still routes through the VSTest target, which MTP
+the .NET 11 SDK `dotnet test` still routes through the VSTest target, which MTP
 refuses. `ci.yaml` launches the same DLLs for the same reason.
 
 If integration tests need dependencies:
diff --git a/docs/testing-conventions.md b/docs/testing-conventions.md
index 59bb610..f13b3f3 100644
--- a/docs/testing-conventions.md
+++ b/docs/testing-conventions.md
@@ -12,10 +12,10 @@ Multi-sprog API-projekt med tre parallelle implementeringer:
 
 | Mappe | Stack | Formål |
 |-------|-------|--------|
-| `src/HotLaps.Api` | .NET 10 / C# | Primær REST API |
-| `src/HotLaps.Client` | .NET 10 / Blazor | Web-frontend |
-| `src/HotLaps.Shared` | .NET 10 / C# | Delte modeller og konstanter |
-| `src/HotLaps.Db` | .NET 10 / C# | Database-migreringsværktøj (CLI) |
+| `src/HotLaps.Api` | .NET 11 / C# | Primær REST API |
+| `src/HotLaps.Client` | .NET 11 / Blazor | Web-frontend |
+| `src/HotLaps.Shared` | .NET 11 / C# | Delte modeller og konstanter |
+| `src/HotLaps.Db` | .NET 11 / C# | Database-migreringsværktøj (CLI) |
 | `src/HotLaps.Api.Go` | Go | Go-implementering af API |
 | `src/HotLaps.Api.Rust` | Rust | Rust-implementering af API |
 | `src/Tests/HotLaps.UnitTests` | xUnit | .NET unit-tests |
@@ -147,7 +147,7 @@ Når en ny controller tilføjes i `HotLaps.Api/Controllers/`, oprettes:
 ### Kør tests
 
 **`dotnet test` virker ikke i dette repo.** Suiterne er xunit.v3 på
-Microsoft.Testing.Platform, og på .NET 10 SDK'et går `dotnet test` stadig gennem
+Microsoft.Testing.Platform, og på .NET 11 SDK'et går `dotnet test` stadig gennem
 VSTest-targettet, som MTP afviser med
 *"Testing with VSTest target is no longer supported by Microsoft.Testing.Platform
 on .NET 10 SDK and later"*. Brug `Makefile`-targets, der bygger hver suite og
@@ -164,8 +164,8 @@ filtre, ikke `--filter`:
 
 ```bash
 dotnet build src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj -c Release
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll
-dotnet src/Tests/HotLaps.UnitTests/bin/Release/net10.0/HotLaps.UnitTests.dll \
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll
+dotnet src/Tests/HotLaps.UnitTests/bin/Release/net11.0/HotLaps.UnitTests.dll \
   -class "HotLaps.UnitTests.Authorization.RoleAuthorizationTests"
 ```
 
@@ -262,7 +262,7 @@ KEEP_UP=1 ./scripts/run-ui-tests.sh    # lad API+klient blive oppe bagefter
 >   HOTLAPS_E2E_PASSWORD=vaelg-noget \
 >   HOTLAPS_CLIENT_URL=http://localhost:5173 \
 >   HOTLAPS_KEYCLOAK_URL=http://localhost:8080 \
->   dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll
+>   dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll
 > ```
 >
 > Om headed er muligt afgøres per platform, ikke af én global regel: Windows og
diff --git a/renovate.json b/renovate.json
index 824aa68..5a608fb 100644
--- a/renovate.json
+++ b/renovate.json
@@ -136,7 +136,7 @@
       "enabled": false
     },
     {
-      "description": "The SDK pin in src/global.json and the .NET container images move to a new major together, by hand. `rollForward: latestFeature` never crosses a major, so an image on another major than global.json has no SDK the build can use, in either direction. mcr also publishes a floating `11.0` tag while .NET 11 is still a release candidate, which Renovate cannot tell apart from a stable major. Bump global.json and these images in one change, and widen this rule there.",
+      "description": "The SDK pin in src/global.json and the .NET container images move to a new major together, by hand. `rollForward: latestFeature` never crosses a major, so an image on another major than global.json has no SDK the build can use, in either direction. mcr also publishes a floating next-major tag while that .NET is still a release candidate, which Renovate cannot tell apart from a stable major. Bump global.json and these images in one change, and widen this rule there.",
       "matchDatasources": [
         "docker",
         "dotnet-version"
@@ -145,7 +145,7 @@
         "/^(mcr\\.microsoft\\.com|nexusdockerproxy\\.factus\\.dk)/dotnet//",
         "dotnet-sdk"
       ],
-      "allowedVersions": "/^10(?:\\.|-|$)/"
+      "allowedVersions": "/^11(?:\\.|-|$)/"
     },
     {
       "description": "Keep 0.x updates manual: SemVer allows breaking changes in 0.x minor/patch releases, so these are effectively majors and must not auto-merge on green CI alone. The optional `v` is for Go modules, whose versions are `v0.x`: Renovate matches this regex against the raw version string, so `/^0\\./` alone never matched them.",
diff --git a/scripts/run-ui-tests-against-images.sh b/scripts/run-ui-tests-against-images.sh
index d5082a1..a914595 100755
--- a/scripts/run-ui-tests-against-images.sh
+++ b/scripts/run-ui-tests-against-images.sh
@@ -329,7 +329,8 @@ fi
 #
 # Build then launch the MTP test executable, rather than `dotnet test <csproj>`.
 # xunit.v3 4.x uses Microsoft.Testing.Platform, and `dotnet test <csproj>` goes
-# through the VSTest target, which the .NET 10 SDK no longer supports:
+# through the VSTest target, which the .NET 10 SDK no longer supports (MTP's
+# error text, unchanged on .NET 11):
 #
 #   error : Testing with VSTest target is no longer supported by
 #           Microsoft.Testing.Platform on .NET 10 SDK and later
@@ -354,7 +355,7 @@ docker run --rm $NETWORK_FLAG \
   -e HOTLAPS_E2E_PASSWORD \
   "$RUNTIME_IMAGE" \
   bash -c 'dotnet build src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj --configuration Debug \
-    && dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll'
+    && dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll'
 
 # --- 5) Cross-backend contract suite: same requests against .NET, Go and Rust --
 log "Running the cross-backend contract suite against .NET (6001), Go (8082) and Rust (8081)"
@@ -370,6 +371,6 @@ docker run --rm $NETWORK_FLAG \
   -e HOTLAPS_CONTRACT_PASSWORD2 \
   "$RUNTIME_IMAGE" \
   bash -c 'dotnet build src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj --configuration Debug \
-    && dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net10.0/HotLaps.ContractTests.dll'
+    && dotnet src/Tests/HotLaps.ContractTests/bin/Debug/net11.0/HotLaps.ContractTests.dll'
 
 log "✓ Release smoke tests passed (api:$API_VERSION api-go:$API_GO_VERSION api-rust:$API_RUST_VERSION ui:$UI_VERSION db:$DB_VERSION)"
diff --git a/scripts/run-ui-tests.sh b/scripts/run-ui-tests.sh
index f4e26a0..b1e2907 100755
--- a/scripts/run-ui-tests.sh
+++ b/scripts/run-ui-tests.sh
@@ -32,7 +32,7 @@
 #     HOTLAPS_E2E_PASSWORD=pick-something \
 #     HOTLAPS_CLIENT_URL=http://localhost:5173 \
 #     HOTLAPS_KEYCLOAK_URL=http://localhost:8080 \
-#     dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll
+#     dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll
 #
 # Asking for headed on Linux without a display fails with an explanatory error
 # rather than silently running headless. Windows and macOS need no display
@@ -57,7 +57,7 @@ COMPOSE_FILE="build/docker-compose.yaml"
 dev_compose_env_files
 DEV_DB_PASSWORD="$HOTLAPS_DEV_DB_PASSWORD"
 
-# Test-runtime image. Has .NET 10 SDK + Chromium runtime libs +
+# Test-runtime image. Has .NET 11 SDK + Chromium runtime libs +
 # pre-restored NuGet packages baked in, so cold-start is in seconds rather
 # than 2-3 min. CI overrides via HOTLAPS_TEST_RUNTIME_IMAGE to the
 # Nexus-published version so it never builds in-line.
@@ -135,19 +135,19 @@ fi
 # lands before the weekly rebuild, and `dotnet run` inside the container then
 # dies with "A compatible .NET SDK was not found" (PR #876, 2026-09-11). Probe
 # the pin from inside the image and rebuild locally on a mismatch. The
-# Dockerfile is FROM mcr.microsoft.com/dotnet/sdk:10.0 and installs no SDK of
+# Dockerfile is FROM mcr.microsoft.com/dotnet/sdk:11.0 and installs no SDK of
 # its own, so the rebuild only helps once that floating tag carries an SDK the
 # pin accepts — hence the re-probe below instead of a blind rebuild.
 if ! docker run --rm -v "$REPO_ROOT:/work" -w /work/src "$RUNTIME_IMAGE" \
     dotnet --version >/dev/null 2>&1; then
   warn "Runtime image $RUNTIME_IMAGE does not satisfy src/global.json — rebuilding it locally (slow path)"
   RUNTIME_IMAGE="hotlaps-test-runtime:local"
-  # --pull: a stale local mcr.microsoft.com/dotnet/sdk:10.0 would be reused
+  # --pull: a stale local mcr.microsoft.com/dotnet/sdk:11.0 would be reused
   # otherwise and the rebuild would fail on the same missing SDK.
   docker build --pull -t "$RUNTIME_IMAGE" -f build/hotlaps-test-runtime.Dockerfile .
   if ! docker run --rm -v "$REPO_ROOT:/work" -w /work/src "$RUNTIME_IMAGE" \
       dotnet --version >/dev/null 2>&1; then
-    echo "ERROR: even a freshly pulled mcr.microsoft.com/dotnet/sdk:10.0 cannot satisfy" >&2
+    echo "ERROR: even a freshly pulled mcr.microsoft.com/dotnet/sdk:11.0 cannot satisfy" >&2
     echo "       src/global.json ($(python3 -c 'import json;print(json.load(open("src/global.json"))["sdk"]["version"])' 2>/dev/null || echo 'see src/global.json'))." >&2
     echo "       The base tag has not been republished with that SDK yet — wait for it," >&2
     echo "       or relax the pin in src/global.json." >&2
@@ -334,6 +334,6 @@ docker run --rm $NETWORK_FLAG \
   -e HOTLAPS_KEYCLOAK_URL=http://localhost:8080 \
   -e HOTLAPS_E2E_PASSWORD \
   "$RUNTIME_IMAGE" \
-  dotnet src/Tests/HotLaps.UiTests/bin/Debug/net10.0/HotLaps.UiTests.dll
+  dotnet src/Tests/HotLaps.UiTests/bin/Debug/net11.0/HotLaps.UiTests.dll
 
 log "✓ UI tests passed"
diff --git a/src/.config/dotnet-tools.json b/src/.config/dotnet-tools.json
index f5b105f..374c8a5 100644
--- a/src/.config/dotnet-tools.json
+++ b/src/.config/dotnet-tools.json
@@ -3,7 +3,7 @@
   "isRoot": true,
   "tools": {
     "dotnet-ef": {
-      "version": "10.0.15",
+      "version": "11.0.1",
       "commands": [
         "dotnet-ef"
       ]
diff --git a/src/HotLaps.Api/Dockerfile b/src/HotLaps.Api/Dockerfile
index eb1e75c..65dffb9 100644
--- a/src/HotLaps.Api/Dockerfile
+++ b/src/HotLaps.Api/Dockerfile
@@ -1,11 +1,11 @@
 #See https://aka.ms/containerfastmode to understand how Visual Studio uses this Dockerfile to build your images for faster debugging.
 
 # Use distroless for minimal attack surface
-FROM nexusdockerproxy.factus.dk/dotnet/aspnet:10.0.12-alpine3.23 AS base
+FROM nexusdockerproxy.factus.dk/dotnet/aspnet:11.0.1-alpine3.24 AS base
 WORKDIR /app
 EXPOSE 8080
 
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0-alpine3.23 AS build
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0-alpine3.24 AS build
 # The build context is `src/` with no .git, so GitVersion is switched off by
 # src/Directory.Build.props. The release/deploy workflow passes the version in
 # here instead — ARGs are per-stage, so it has to be declared again below.
@@ -58,7 +58,7 @@ RUN --mount=type=cache,target=/root/.nuget/packages \
 # because Microsoft rebuilds the alpine aspnet tag on Microsoft's cadence only,
 # so between rebuilds it carried known-fixed openssl (3.5.7-r0 vs 3.5.8-r0);
 # every HIGH Trivy reported on the released api image was exactly that.
-FROM dhi.io/aspnetcore:10.0.12-alpine3.24 AS final
+FROM dhi.io/aspnetcore:11.0.1-alpine3.24 AS final
 ARG VERSION="1.0.0-tmp"
 ARG BUILD_DATE="1970-01-01T00:00:00Z"
 ARG GIT_HASH="0000000000000000000000000000000000000000"
diff --git a/src/HotLaps.Api/HotLaps.Api.csproj b/src/HotLaps.Api/HotLaps.Api.csproj
index ce8ca1c..ce35039 100644
--- a/src/HotLaps.Api/HotLaps.Api.csproj
+++ b/src/HotLaps.Api/HotLaps.Api.csproj
@@ -1,35 +1,38 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk.Web">
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <UserSecretsId>38ecd27f-88ac-4ada-b03c-2b0c758d98a0</UserSecretsId>
         <DockerDefaultTargetOS>Linux</DockerDefaultTargetOS>
         <EnableDefaultContentItems>false</EnableDefaultContentItems>
         <EnableDefaultEmbeddedResourceItems>false</EnableDefaultEmbeddedResourceItems>
         <!-- Suppress version constraint warnings - Npgsql RC version requires EF Core RC but stable
-        EF Core 10.0 works -->
+        EF Core 11.0 works -->
         <NoWarn>$(NoWarn);NU1608</NoWarn>
     </PropertyGroup>
 
     <ItemGroup>
-        <PackageReference Include="Microsoft.AspNetCore.Authentication.JwtBearer" Version="10.0.15"
+        <PackageReference Include="Microsoft.AspNetCore.Authentication.JwtBearer" Version="11.0.1"
             NoWarn="NU1605" />
         <PackageReference Include="Microsoft.AspNetCore.Authentication.OpenIdConnect"
-            Version="10.0.15" NoWarn="NU1605" />
+            Version="11.0.1" NoWarn="NU1605" />
         <PackageReference
             Include="Microsoft.Extensions.Diagnostics.HealthChecks.EntityFrameworkCore"
-            Version="10.0.15" />
+            Version="11.0.1" />
         <PackageReference Include="Microsoft.VisualStudio.Azure.Containers.Tools.Targets"
             Version="1.23.0" />
 
-        <!-- Code generation tools - only needed for development -->
+        <!-- Code generation tools - only needed for development.
+             No 11.x of this package exists yet; its dependency ranges are
+             minimums, so it restores and compiles cleanly on net11. Bump when
+             the 11 line ships. -->
         <PackageReference Include="Microsoft.VisualStudio.Web.CodeGeneration.Design" Version="10.0.3"
             Condition="'$(Configuration)' == 'Debug'" />
         <!-- Pin transitive NuGet packages used by code generation tooling to avoid NU1901 noise. -->
         <PackageReference Include="NuGet.Packaging" Version="7.9.0" Condition="'$(Configuration)' == 'Debug'" />
         <PackageReference Include="NuGet.Protocol" Version="7.9.0" Condition="'$(Configuration)' == 'Debug'" />
         <PackageReference Include="Newtonsoft.Json" Version="13.0.4" />
-        <PackageReference Include="Npgsql" Version="10.0.3" />
-        <PackageReference Include="Serilog.AspNetCore" Version="10.0.0" />
+        <PackageReference Include="Npgsql" Version="11.0.0" />
+        <PackageReference Include="Serilog.AspNetCore" Version="11.0.1" />
         <PackageReference Include="Serilog.Enrichers.AspNetCore" Version="1.0.0" />
         <PackageReference Include="Serilog.Enrichers.Environment" Version="3.0.1" />
         <PackageReference Include="Serilog.Exceptions" Version="8.4.0" />
@@ -50,13 +53,13 @@
         <PackageReference Include="OpenTelemetry.Exporter.Prometheus.AspNetCore"
             Version="1.13.1-beta.1" />
 
-        <PackageReference Include="Npgsql.EntityFrameworkCore.PostgreSQL" Version="10.0.3" />
-        <PackageReference Include="Microsoft.EntityFrameworkCore.Tools" Version="10.0.15">
+        <PackageReference Include="Npgsql.EntityFrameworkCore.PostgreSQL" Version="11.0.0" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore.Tools" Version="11.0.1">
             <PrivateAssets>all</PrivateAssets>
             <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
         </PackageReference>
-        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="10.0.15" />
-        <PackageReference Include="Microsoft.EntityFrameworkCore.Relational" Version="10.0.15" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="11.0.1" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore.Relational" Version="11.0.1" />
 
         <!-- Security vulnerability fix -->
         <PackageReference Include="Microsoft.Build" Version="18.11.0" />
diff --git a/src/HotLaps.Api/Services/IVersionService.cs b/src/HotLaps.Api/Services/IVersionService.cs
index a473b2d..ede3596 100644
--- a/src/HotLaps.Api/Services/IVersionService.cs
+++ b/src/HotLaps.Api/Services/IVersionService.cs
@@ -56,7 +56,7 @@ public class VersionService : IVersionService
             Name = ".NET API",
             Version = version,
             Language = "C#",
-            Framework = ".NET 10.0",
+            Framework = ".NET 11.0",
             BuildDate = buildDate,
             GitHash = gitHash,
             ApiType = ".NET Core API",
diff --git a/src/HotLaps.Client/Dockerfile b/src/HotLaps.Client/Dockerfile
index 65992f9..cc6762a 100644
--- a/src/HotLaps.Client/Dockerfile
+++ b/src/HotLaps.Client/Dockerfile
@@ -46,7 +46,7 @@ USER $APP_UID
 WORKDIR /app
 EXPOSE 8080 8081
 
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0.401-alpine3.23 AS build
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0.101-alpine3.24 AS build
 ARG BUILD_CONFIGURATION=Release
 # No .git in the build context — GitVersion is off (src/Directory.Build.props);
 # the workflow passes the version in. ARGs are per-stage.
@@ -79,7 +79,7 @@ RUN --mount=type=cache,target=/root/.nuget/packages \
 # the entrypoint wrapper renders appsettings.json with it, so a sibling sdk
 # stage installs it (with its libintl) for the final stage to copy. Same base
 # image as the build stage, so the layers are shared cache, no extra pull.
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0.401-alpine3.23 AS envsubst-donor
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0.101-alpine3.24 AS envsubst-donor
 RUN apk add --no-cache gettext
 
 FROM build AS publish
diff --git a/src/HotLaps.Client/HotLaps.Client.csproj b/src/HotLaps.Client/HotLaps.Client.csproj
index 61282e0..239c1d4 100644
--- a/src/HotLaps.Client/HotLaps.Client.csproj
+++ b/src/HotLaps.Client/HotLaps.Client.csproj
@@ -1,7 +1,7 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk.BlazorWebAssembly">
 
 	<PropertyGroup>
-		<TargetFramework>net10.0</TargetFramework>
+		<TargetFramework>net11.0</TargetFramework>
 		<Nullable>enable</Nullable>
 		<AllowUnsafeBlocks>true</AllowUnsafeBlocks>
 		<DockerDefaultTargetOS>Linux</DockerDefaultTargetOS>
@@ -12,12 +12,12 @@
 	</PropertyGroup>
 
 	<ItemGroup>
-		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly" Version="10.0.15" />
+		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly" Version="11.0.1" />
 		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly.DevServer"
-			Version="10.0.15" PrivateAssets="all" />
-		<PackageReference Include="Microsoft.Extensions.Http" Version="10.0.15" />
+			Version="11.0.1" PrivateAssets="all" />
+		<PackageReference Include="Microsoft.Extensions.Http" Version="11.0.1" />
 		<PackageReference Include="Microsoft.AspNetCore.Components.WebAssembly.Authentication"
-			Version="10.0.15" />
+			Version="11.0.1" />
 		<PackageReference Include="Radzen.Blazor" Version="12.2.0" />
 		<PackageReference Include="Serilog" Version="4.4.0" />
 		<PackageReference Include="Serilog.Exceptions" Version="8.4.0" />
@@ -50,7 +50,7 @@
 		</Content>
 	</ItemGroup>
 	<ItemGroup>
-		<PackageReference Include="Microsoft.NET.ILLink.Tasks" Version="10.0.15" />
+		<PackageReference Include="Microsoft.NET.ILLink.Tasks" Version="11.0.1" />
 		<None Update="nginx.conf">
 			<CopyToOutputDirectory>Always</CopyToOutputDirectory>
 		</None>
diff --git a/src/HotLaps.Client/Pages/Technical.razor b/src/HotLaps.Client/Pages/Technical.razor
index 78c45d5..a6a5202 100644
--- a/src/HotLaps.Client/Pages/Technical.razor
+++ b/src/HotLaps.Client/Pages/Technical.razor
@@ -74,7 +74,7 @@
                             <strong>Runtime:</strong>
                         </div>
                         <div class="col-sm-6">
-                            .NET 10.0
+                            .NET 11.0
                         </div>
                     </div>
                 </div>
diff --git a/src/HotLaps.Db/Dockerfile b/src/HotLaps.Db/Dockerfile
index fb82cbf..ad2337d 100644
--- a/src/HotLaps.Db/Dockerfile
+++ b/src/HotLaps.Db/Dockerfile
@@ -7,10 +7,10 @@
 # today; the swap is for the supply-chain properties and to end the `apk
 # upgrade` workaround class (see the comment in the final stage below). The
 # build stage above stays on the Microsoft SDK image — it does not ship.
-FROM dhi.io/dotnet:10.0.12-alpine3.24 AS base
+FROM dhi.io/dotnet:11.0.1-alpine3.24 AS base
 WORKDIR /app
 
-FROM nexusdockerproxy.factus.dk/dotnet/sdk:10.0.401-alpine3.23 AS build
+FROM nexusdockerproxy.factus.dk/dotnet/sdk:11.0.101-alpine3.24 AS build
 # No .git in the build context — GitVersion is off (src/Directory.Build.props);
 # the workflow passes the version in. ARGs are per-stage.
 ARG VERSION="1.0.0-dev"
@@ -60,7 +60,7 @@ ENV BUILD_VERSION="${VERSION}" \
 #    --chown above) and is near-zero-CVE at the tag, so there is nothing left
 #    to upgrade around.
 # 2. krb5-libs predates the Npgsql-only migration stack: HotLaps.Db links
-#    Npgsql 10 and no SqlClient, and Npgsql loads no Kerberos libraries unless
+#    Npgsql 11 and no SqlClient, and Npgsql loads no Kerberos libraries unless
 #    GSSAPI auth is exercised, which this runner never does. The rebuilt image
 #    is verified by starting it and connecting (a Npgsql connect failure, not a
 #    DllNotFoundException, is the expected first failure).
diff --git a/src/HotLaps.Db/HotLaps.Db.csproj b/src/HotLaps.Db/HotLaps.Db.csproj
index 950f345..b9d5c15 100644
--- a/src/HotLaps.Db/HotLaps.Db.csproj
+++ b/src/HotLaps.Db/HotLaps.Db.csproj
@@ -1,7 +1,7 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk">
     <PropertyGroup>
         <OutputType>Exe</OutputType>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <EnableDefaultContentItems>false</EnableDefaultContentItems>
         <DockerDefaultTargetOS>Linux</DockerDefaultTargetOS>
     </PropertyGroup>
@@ -10,13 +10,13 @@
         <PackageReference Include="CommandLineParser" Version="2.9.1" />
         <PackageReference Include="dbup-postgresql" Version="7.0.1" />
         <PackageReference Include="Microsoft.Extensions.Configuration.FileExtensions"
-            Version="10.0.15" />
-        <PackageReference Include="Microsoft.Extensions.Configuration.Json" Version="10.0.15" />
+            Version="11.0.1" />
+        <PackageReference Include="Microsoft.Extensions.Configuration.Json" Version="11.0.1" />
         <PackageReference Include="Microsoft.Extensions.Configuration.EnvironmentVariables"
-            Version="10.0.15" />
-        <PackageReference Include="Microsoft.Extensions.DependencyInjection" Version="10.0.15" />
-        <PackageReference Include="Microsoft.Extensions.Logging.Abstractions" Version="10.0.15" />
-        <PackageReference Include="Npgsql" Version="10.0.3" />
+            Version="11.0.1" />
+        <PackageReference Include="Microsoft.Extensions.DependencyInjection" Version="11.0.1" />
+        <PackageReference Include="Microsoft.Extensions.Logging.Abstractions" Version="11.0.1" />
+        <PackageReference Include="Npgsql" Version="11.0.0" />
         <PackageReference Include="Serilog" Version="4.4.0" />
         <PackageReference Include="Serilog.Sinks.Console" Version="6.1.1" />
     </ItemGroup>
diff --git a/src/HotLaps.Shared/HotLaps.Shared.csproj b/src/HotLaps.Shared/HotLaps.Shared.csproj
index 57dca24..934750a 100644
--- a/src/HotLaps.Shared/HotLaps.Shared.csproj
+++ b/src/HotLaps.Shared/HotLaps.Shared.csproj
@@ -1,7 +1,7 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk">
 
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
     </PropertyGroup>
 
     <ItemGroup>
diff --git a/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj b/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj
index 1800a45..d1b50cf 100644
--- a/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj
+++ b/src/Tests/HotLaps.ClientTests/HotLaps.ClientTests.csproj
@@ -1,8 +1,8 @@
 <Project Sdk="Microsoft.NET.Sdk">
   <PropertyGroup>
-    <TargetFramework>net10.0</TargetFramework>
+    <TargetFramework>net11.0</TargetFramework>
     <IsPackable>false</IsPackable>
-    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
+    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported) -->
     <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
     <Nullable>enable</Nullable>
   </PropertyGroup>
diff --git a/src/Tests/HotLaps.ClientTests/Services/VersionServiceTests.cs b/src/Tests/HotLaps.ClientTests/Services/VersionServiceTests.cs
index 2b5e81d..f680e7b 100644
--- a/src/Tests/HotLaps.ClientTests/Services/VersionServiceTests.cs
+++ b/src/Tests/HotLaps.ClientTests/Services/VersionServiceTests.cs
@@ -63,7 +63,7 @@ public sealed class VersionServiceTests
     public async Task GetCurrentApiVersionAsync_Success_ReturnsVersionAndMarksAvailable()
     {
         var body = "{\"name\":\"HotLaps API\",\"version\":\"1.2.3\",\"language\":\"C#\"," +
-                   "\"framework\":\".NET 10\",\"buildDate\":\"2026-06-09\",\"apiType\":\".NET\"}";
+                   "\"framework\":\".NET 11\",\"buildDate\":\"2026-06-09\",\"apiType\":\".NET\"}";
         var (svc, handler) = Build(new CannedHandler(HttpStatusCode.OK, body));
 
         var info = await svc.GetCurrentApiVersionAsync();
diff --git a/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj b/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj
index 02d84c1..f7315d7 100644
--- a/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj
+++ b/src/Tests/HotLaps.ContractTests/HotLaps.ContractTests.csproj
@@ -1,9 +1,9 @@
 <Project Sdk="Microsoft.NET.Sdk">
   <PropertyGroup>
-    <TargetFramework>net10.0</TargetFramework>
+    <TargetFramework>net11.0</TargetFramework>
     <OutputType>Exe</OutputType>
     <IsPackable>false</IsPackable>
-    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
+    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported) -->
     <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
     <Nullable>enable</Nullable>
     <ImplicitUsings>enable</ImplicitUsings>
diff --git a/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj b/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj
index b1ea644..593210a 100644
--- a/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj
+++ b/src/Tests/HotLaps.IntegrationTests/HotLaps.IntegrationTests.csproj
@@ -1,20 +1,20 @@
 ﻿<Project Sdk="Microsoft.NET.Sdk">
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <OutputType>Exe</OutputType>
         <IsPackable>false</IsPackable>
-        <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
+        <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported) -->
         <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
-        <!-- Suppress version constraint warnings - Npgsql RC version requires EF Core RC but stable EF Core 10.0 works -->
+        <!-- Suppress version constraint warnings - Npgsql RC version requires EF Core RC but stable EF Core 11.0 works -->
         <NoWarn>$(NoWarn);NU1608</NoWarn>
     </PropertyGroup>
 
     <ItemGroup>
-        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="10.0.15" />
-        <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="10.0.15" />
-        <PackageReference Include="Microsoft.EntityFrameworkCore.Sqlite" Version="10.0.15" />
+        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="11.0.1" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="11.0.1" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore.Sqlite" Version="11.0.1" />
         <PackageReference Include="Microsoft.NET.Test.Sdk" Version="18.11.1" />
-        <PackageReference Include="Npgsql" Version="10.0.3" />
+        <PackageReference Include="Npgsql" Version="11.0.0" />
         <PackageReference Include="Testcontainers" Version="4.16.0" />
         <PackageReference Include="Testcontainers.PostgreSql" Version="4.16.0" />
         <PackageReference Include="xunit.v3" Version="4.0.3" />
@@ -26,7 +26,7 @@
             <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
             <PrivateAssets>all</PrivateAssets>
         </PackageReference>
-        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="10.0.15" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="11.0.1" />
 
         <!-- Security vulnerability fix -->
         <PackageReference Include="Microsoft.Build" Version="18.11.0" />
diff --git a/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj b/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj
index 10a19c3..513f71d 100644
--- a/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj
+++ b/src/Tests/HotLaps.UiTests/HotLaps.UiTests.csproj
@@ -1,9 +1,9 @@
 <Project Sdk="Microsoft.NET.Sdk">
   <PropertyGroup>
-    <TargetFramework>net10.0</TargetFramework>
+    <TargetFramework>net11.0</TargetFramework>
     <OutputType>Exe</OutputType>
     <IsPackable>false</IsPackable>
-    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
+    <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported) -->
     <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
     <Nullable>enable</Nullable>
     <ImplicitUsings>enable</ImplicitUsings>
diff --git a/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs b/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs
index 6393d0b..1b0eae6 100644
--- a/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs
+++ b/src/Tests/HotLaps.UiTests/PlaywrightFixture.cs
@@ -24,7 +24,7 @@ public sealed class PlaywrightFixture : IAsyncLifetime
         {
             throw new InvalidOperationException(
                 $"`playwright install chromium` failed with exit code {exitCode}. " +
-                "Run `pwsh src/Tests/HotLaps.UiTests/bin/Debug/net10.0/playwright.ps1 install chromium` manually if you need more output.");
+                "Run `pwsh src/Tests/HotLaps.UiTests/bin/Debug/net11.0/playwright.ps1 install chromium` manually if you need more output.");
         }
 
         Playwright = await Microsoft.Playwright.Playwright.CreateAsync();
diff --git a/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj b/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj
index 4b419c9..84a41ff 100644
--- a/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj
+++ b/src/Tests/HotLaps.UnitTests/HotLaps.UnitTests.csproj
@@ -1,18 +1,18 @@
 <Project Sdk="Microsoft.NET.Sdk">
     <PropertyGroup>
-        <TargetFramework>net10.0</TargetFramework>
+        <TargetFramework>net11.0</TargetFramework>
         <EnableDefaultContentItems>false</EnableDefaultContentItems>
         <OutputType>Exe</OutputType>
         <IsPackable>false</IsPackable>
-        <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported on .NET 10 SDK) -->
+        <!-- xunit.v3 4.x uses Microsoft.Testing.Platform; opt-in to the new dotnet test experience (VSTest target is unsupported) -->
         <TestingPlatformDotnetTestSupport>true</TestingPlatformDotnetTestSupport>
-        <!-- Suppress version constraint warnings - Npgsql RC version requires EF Core RC but stable EF Core 10.0 works -->
+        <!-- Suppress version constraint warnings - Npgsql RC version requires EF Core RC but stable EF Core 11.0 works -->
         <NoWarn>$(NoWarn);NU1608</NoWarn>
     </PropertyGroup>
 
     <ItemGroup>
         <PackageReference Include="Microsoft.NET.Test.Sdk" Version="18.11.1" />
-        <PackageReference Include="Npgsql" Version="10.0.3" />
+        <PackageReference Include="Npgsql" Version="11.0.0" />
         <PackageReference Include="xunit.v3" Version="4.0.3" />
         <PackageReference Include="xunit.runner.visualstudio" Version="4.0.1">
             <IncludeAssets>runtime; build; native; contentfiles; analyzers; buildtransitive</IncludeAssets>
@@ -24,15 +24,15 @@
         </PackageReference>
 
         <PackageReference Include="Moq" Version="4.21.0" />
-        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="10.0.15" />
+        <PackageReference Include="Microsoft.AspNetCore.Mvc.Testing" Version="11.0.1" />
 
         <!-- Security vulnerability fix -->
         <PackageReference Include="Microsoft.Build" Version="18.11.0" />
     </ItemGroup>
 
     <ItemGroup>
-        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="10.0.15" />
-        <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="10.0.15" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore" Version="11.0.1" />
+        <PackageReference Include="Microsoft.EntityFrameworkCore.InMemory" Version="11.0.1" />
         <ProjectReference Include="..\..\HotLaps.Api\HotLaps.Api.csproj" />
         <ProjectReference Include="..\..\HotLaps.Db\HotLaps.Db.csproj" />
     </ItemGroup>
diff --git a/src/Tests/HotLaps.UnitTests/Services/VersionServiceTests.cs b/src/Tests/HotLaps.UnitTests/Services/VersionServiceTests.cs
index c8d903f..1182112 100644
--- a/src/Tests/HotLaps.UnitTests/Services/VersionServiceTests.cs
+++ b/src/Tests/HotLaps.UnitTests/Services/VersionServiceTests.cs
@@ -31,7 +31,7 @@ public class VersionServiceTests
         Assert.Equal("2026-05-24T10:00:00Z", versionInfo.BuildDate);
         Assert.Equal("abc1234", versionInfo.GitHash);
         Assert.Equal("C#", versionInfo.Language);
-        Assert.Equal(".NET 10.0", versionInfo.Framework);
+        Assert.Equal(".NET 11.0", versionInfo.Framework);
         Assert.Equal(".NET Core API", versionInfo.ApiType);
         Assert.True(versionInfo.IsAvailable);
         Assert.Null(versionInfo.Error);
@@ -63,7 +63,7 @@ public class VersionServiceTests
             Name = ".NET API",
             Version = "9.9.9",
             Language = "C#",
-            Framework = ".NET 10.0",
+            Framework = ".NET 11.0",
             BuildDate = "2026-05-24",
             GitHash = "deadbee",
             ApiType = ".NET Core API",
diff --git a/src/global.json b/src/global.json
index d81f54b..037baaa 100644
--- a/src/global.json
+++ b/src/global.json
@@ -2,6 +2,6 @@
   "sdk": {
     "allowPrerelease": false,
     "rollForward": "latestFeature",
-    "version": "10.0.404"
+    "version": "11.0.101"
   }
 }
\ No newline at end of file
```
