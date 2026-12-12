# Task T84 (token-usage, CI/scripting)
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the token-usage repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

User request:
okay I want us to then ship the latest version of CC usage and I want us to create a new version of token usage every time a new version of CC usage comes out so we are absolutely certain that we're using the latest version of that

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
ccusage is pinned (lock file / version pin with hashes the Nix flake uses), a scheduled workflow detects a new ccusage release, bumps the pin and cuts a new token-usage release; pin tool tested; actionlint and `nix flake check` pass.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| pytest | PASS (52 passed) | PASS (57 passed) | PASS (64 passed) | PASS (52 passed) |
| actionlint | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) |
| nix-flake-check | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |

Details:
- A, actionlint failed; last lines of its output:
```text
    |
112 |         run: |
    |         ^~~~
.github/workflows/test.yml:119:9: shellcheck reported issue in this script: SC2086:info:1:7: Double quote to prevent globbing and word splitting [shellcheck]
    |
119 |         run: |
    |         ^~~~
.github/workflows/test.yml:134:9: shellcheck reported issue in this script: SC2086:info:1:4: Double quote to prevent globbing and word splitting [shellcheck]
    |
134 |         run: |
    |         ^~~~
.github/workflows/test.yml:141:9: shellcheck reported issue in this script: SC2086:info:1:1: Double quote to prevent globbing and word splitting [shellcheck]
    |
141 |         run: |
    |         ^~~~
```
- B, actionlint failed; last lines of its output:
```text
    |
112 |         run: |
    |         ^~~~
.github/workflows/test.yml:119:9: shellcheck reported issue in this script: SC2086:info:1:7: Double quote to prevent globbing and word splitting [shellcheck]
    |
119 |         run: |
    |         ^~~~
.github/workflows/test.yml:134:9: shellcheck reported issue in this script: SC2086:info:1:4: Double quote to prevent globbing and word splitting [shellcheck]
    |
134 |         run: |
    |         ^~~~
.github/workflows/test.yml:141:9: shellcheck reported issue in this script: SC2086:info:1:1: Double quote to prevent globbing and word splitting [shellcheck]
    |
141 |         run: |
    |         ^~~~
```

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/.github/workflows/auto-release.yml b/.github/workflows/auto-release.yml
deleted file mode 100644
index a8033fa..0000000
--- a/.github/workflows/auto-release.yml
+++ /dev/null
@@ -1,78 +0,0 @@
-name: auto-release
-
-# Ship every ccusage bump without a manual tag.
-#
-# Renovate bumps CCUSAGE_VERSION in a PR. Once it lands on main, this workflow
-# takes the next patch version after the newest v* tag, pushes that tag and
-# runs release.yml. release.yml builds the tarball, publishes the Chocolatey
-# feed and opens the homebrew-tap PR. Installed machines then pick the new
-# ccusage up on their next `choco upgrade` / `brew upgrade`.
-#
-# release.yml is called directly rather than through the tag. A tag pushed with
-# GITHUB_TOKEN does not trigger other workflows, so the `push: tags` route would
-# do nothing.
-
-on:
-  push:
-    branches: [main]
-    paths: [CCUSAGE_VERSION]
-  workflow_dispatch:
-
-# Two bumps merged back to back must not both claim the same next version.
-concurrency:
-  group: auto-release
-  cancel-in-progress: false
-
-jobs:
-  tag:
-    runs-on: arc-runner-public
-    permissions:
-      contents: write  # push the tag
-    outputs:
-      tag: ${{ steps.next.outputs.tag }}
-    steps:
-      - uses: actions/checkout@v7
-        with:
-          fetch-depth: 0  # all tags, to find the newest
-
-      - name: Compute next patch tag
-        id: next
-        run: |
-          set -euo pipefail
-          # Skip if this commit is already released, for example on a re-run.
-          existing="$(git tag --points-at HEAD --list 'v*' | sort -V | tail -1)"
-          if [ -n "$existing" ]; then
-            echo "HEAD is already tagged $existing; re-releasing it."
-            echo "tag=$existing" >> "$GITHUB_OUTPUT"
-            echo "new=false" >> "$GITHUB_OUTPUT"
-            exit 0
-          fi
-          latest="$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -1)"
-          latest="${latest:-v0.0.0}"
-          IFS=. read -r major minor patch <<< "${latest#v}"
-          next="v${major}.${minor}.$((patch + 1))"
-          echo "latest=$latest next=$next ccusage=$(tr -d '\n' < CCUSAGE_VERSION)"
-          echo "tag=$next" >> "$GITHUB_OUTPUT"
-          echo "new=true" >> "$GITHUB_OUTPUT"
-
-      - name: Push tag
-        if: steps.next.outputs.new == 'true'
-        env:
-          TAG: ${{ steps.next.outputs.tag }}
-        run: |
-          set -euo pipefail
-          git config user.name "github-actions[bot]"
-          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
-          git tag -a "$TAG" -m "$TAG: ccusage $(tr -d '\n' < CCUSAGE_VERSION)"
-          git push origin "refs/tags/$TAG"
-
-  release:
-    needs: tag
-    uses: ./.github/workflows/release.yml
-    with:
-      tag: ${{ needs.tag.outputs.tag }}
-    secrets: inherit  # HOMEBREW_TAP_TOKEN
-    # A called workflow gets no more than the caller grants. release.yml needs
-    # contents: write for the GitHub Release and the gh-pages feed.
-    permissions:
-      contents: write
diff --git a/.github/workflows/ccusage-update.yml b/.github/workflows/ccusage-update.yml
new file mode 100644
index 0000000..c4ea9af
--- /dev/null
+++ b/.github/workflows/ccusage-update.yml
@@ -0,0 +1,148 @@
+name: ccusage-update
+
+# Ship every ccusage release as a new token-usage release, on its own.
+#
+# Every hour this checks npm for a newer ccusage. When there is one, it:
+#   1. writes CCUSAGE_VERSION and ccusage.lock.json (URL + sha512 for each
+#      platform's binary),
+#   2. downloads and checks every binary, runs this host's, and runs the shim
+#      tests and the Nix build against the new pin,
+#   3. commits the pin to main, tags the next patch version, and
+#   4. runs release.yml: GitHub Release with the upstream ccusage notes,
+#      Chocolatey feed, Homebrew tap PR. The Nix flake reads the pin directly.
+#
+# The commit goes straight to main. AGENTS.md allows bot commits for version
+# bumps, and step 2 runs the same checks a PR would. A PR opened with
+# GITHUB_TOKEN would not trigger CI anyway. Renovate no longer tracks ccusage:
+# it cannot update the checksums, and its schedule would add delay.
+#
+# If the pin is current but no release carries it (a release failed, or the
+# pin was changed by hand), the next run releases it.
+
+on:
+  schedule:
+    - cron: '23 * * * *'
+  workflow_dispatch:
+    inputs:
+      version:
+        description: 'Pin this ccusage version instead of the latest on npm'
+        required: false
+
+concurrency:
+  group: ccusage-update
+  cancel-in-progress: false
+
+jobs:
+  update:
+    runs-on: arc-runner-public
+    permissions:
+      contents: write  # commit the pin, push the tag
+    outputs:
+      release: ${{ steps.decide.outputs.release }}
+      tag: ${{ steps.tag.outputs.tag }}
+    steps:
+      - uses: actions/checkout@v7
+        with:
+          ref: main
+          fetch-depth: 0  # all tags
+
+      - name: Pin latest ccusage
+        id: pin
+        env:
+          VERSION: ${{ inputs.version }}
+        run: python3 scripts/ccusage_pin.py update ${VERSION:+--version "$VERSION"}
+
+      - name: Decide whether to release
+        id: decide
+        run: |
+          set -euo pipefail
+          pinned="$(tr -d '\n' < CCUSAGE_VERSION)"
+          latest="$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -1)"
+          released="$(git show "${latest}:CCUSAGE_VERSION" 2>/dev/null | tr -d '\n' || true)"
+          echo "pinned=$pinned; newest release ${latest:-none} ships ${released:-nothing}"
+          if [ "$pinned" != "$released" ]; then
+            echo "release=true" >> "$GITHUB_OUTPUT"
+          else
+            echo "release=false" >> "$GITHUB_OUTPUT"
+            echo "Nothing to do."
+          fi
+
+      # The checks below run only when there is something to release, so the
+      # hourly no-op stays a few seconds of python.
+      - uses: actions/setup-python@v7
+        if: steps.decide.outputs.release == 'true'
+        with:
+          python-version: "3.15"
+
+      - name: Verify binaries
+        if: steps.decide.outputs.release == 'true'
+        run: python scripts/ccusage_pin.py verify
+
+      - name: Tests
+        if: steps.decide.outputs.release == 'true'
+        # Same pinned, wheel-only install as test.yml.
+        run: |
+          pip install --quiet --only-binary :all: \
+            pytest==9.1.1 \
+            requests==2.34.2 \
+            python-dotenv==1.2.2
+          python -m pytest shim/ scripts/ -q
+
+      - name: Install xz
+        if: steps.decide.outputs.release == 'true'
+        # The Nix installer unpacks an .xz tarball; the ARC runner image has no xz.
+        run: sudo apt-get update && sudo apt-get install -y --no-install-recommends xz-utils
+
+      # Pinned to a commit SHA: a mutable tag on a third-party action can be
+      # repointed at arbitrary code after review.
+      - uses: cachix/install-nix-action@91f6a0f59e94dfb2cfed0f4000f36a68ead1d20c # v31.11.4
+        if: steps.decide.outputs.release == 'true'
+
+      - name: Nix build and run against the new pin
+        if: steps.decide.outputs.release == 'true'
+        # ccusage.lock.json may be uncommitted here; Nix ignores untracked
+        # files in a git flake, so stage it first.
+        run: |
+          git add -N ccusage.lock.json
+          nix flake check --no-update-lock-file
+          out="$(nix run . -- --version)"
+          echo "$out"
+          grep -qx "ccusage $(tr -d '\n' < CCUSAGE_VERSION) (.*)" <<< "$out"
+
+      - name: Commit pin to main
+        if: steps.pin.outputs.changed == 'true'
+        run: |
+          set -euo pipefail
+          git config user.name "github-actions[bot]"
+          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
+          git add CCUSAGE_VERSION ccusage.lock.json
+          git commit -m "chore(deps): ccusage ${{ steps.pin.outputs.version }}"
+          # main may have moved while the checks ran.
+          git pull --rebase origin main
+          git push origin HEAD:main
+
+      - name: Tag next patch
+        id: tag
+        if: steps.decide.outputs.release == 'true'
+        run: |
+          set -euo pipefail
+          git config user.name "github-actions[bot]"
+          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
+          latest="$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -1)"
+          IFS=. read -r major minor patch <<< "${latest#v}"
+          next="v${major:-0}.${minor:-0}.$(( ${patch:-0} + 1 ))"
+          git tag -a "$next" -m "$next: ccusage $(tr -d '\n' < CCUSAGE_VERSION)"
+          git push origin "refs/tags/$next"
+          echo "tag=$next" >> "$GITHUB_OUTPUT"
+
+  release:
+    needs: update
+    if: needs.update.outputs.release == 'true'
+    uses: ./.github/workflows/release.yml
+    with:
+      tag: ${{ needs.update.outputs.tag }}
+    secrets: inherit  # HOMEBREW_TAP_TOKEN
+    # A called workflow gets no more than the caller grants. release.yml needs
+    # contents: write for the GitHub Release and the gh-pages feed.
+    permissions:
+      contents: write
diff --git a/.github/workflows/release.yml b/.github/workflows/release.yml
index a9ed7f8..9f8f24e 100644
--- a/.github/workflows/release.yml
+++ b/.github/workflows/release.yml
@@ -2,8 +2,8 @@ name: release
 
 # Cut a release by pushing a version tag:
 #   git tag v1.4.0 && git push origin v1.4.0
-# ccusage bumps (CCUSAGE_VERSION) are released automatically: auto-release.yml
-# tags the next patch version and calls this workflow.
+# New ccusage releases are released automatically: ccusage-update.yml pins
+# them, tags the next patch version and calls this workflow.
 #
 # Jobs:
 #   build-tarball     — pack source, sha256, attach to GitHub Release
@@ -23,7 +23,7 @@ on:
       tag:
         description: 'Existing tag to (re)release, e.g. v1.4.0'
         required: true
-  # Called by auto-release.yml after it tags a ccusage bump. A tag pushed with
+  # Called by ccusage-update.yml after it tags a ccusage bump. A tag pushed with
   # GITHUB_TOKEN does not trigger the `push: tags` event above, so the caller
   # invokes this workflow directly instead.
   workflow_call:
@@ -98,7 +98,7 @@ jobs:
           echo "CCUSAGE_VERSION pinned to: $pinned"
           echo "Release tag VERSION:       $VERSION"
           # We do NOT require these to match — the tag is the package version,
-          # CCUSAGE_VERSION is the upstream npm pin. Renovate bumps the latter
+          # CCUSAGE_VERSION is the upstream npm pin. ccusage-update.yml bumps the latter
           # independently.
 
       - name: Pack source tarball + zip
diff --git a/ccusage.lock.json b/ccusage.lock.json
new file mode 100644
index 0000000..202f44d
--- /dev/null
+++ b/ccusage.lock.json
@@ -0,0 +1,29 @@
+{
+  "version": "20.0.49",
+  "platforms": {
+    "darwin-arm64": {
+      "url": "https://registry.npmjs.org/@ccusage/ccusage-darwin-arm64/-/ccusage-darwin-arm64-20.0.49.tgz",
+      "integrity": "sha512-nEYFIyA1WaAOLPTw5JHFShgQbkDArravcGzEopVz/rIWJuZmfMvE4CCJ111A0thCn72TzJi3/q+ByNOfGGXh/Q=="
+    },
+    "darwin-x64": {
+      "url": "https://registry.npmjs.org/@ccusage/ccusage-darwin-x64/-/ccusage-darwin-x64-20.0.49.tgz",
+      "integrity": "sha512-OOrqJ7T3Uxee+J8+nyui0SAszxHY93J/T4gU0X8HgrP7qEXw7dioR46XjAyXtoryZMF+t87FbPye/FJ6qdRrWg=="
+    },
+    "linux-arm64": {
+      "url": "https://registry.npmjs.org/@ccusage/ccusage-linux-arm64/-/ccusage-linux-arm64-20.0.49.tgz",
+      "integrity": "sha512-c1/4mP5kRNnq65HIoG6F5gvzETAYoocVuDO5N6gaP0n4vR5g58iIe2KVkoERemmKsXVWpI0cp6bsLYfTvFFmRQ=="
+    },
+    "linux-x64": {
+      "url": "https://registry.npmjs.org/@ccusage/ccusage-linux-x64/-/ccusage-linux-x64-20.0.49.tgz",
+      "integrity": "sha512-MITIo4RpJuskZqpk80VrZ8uE6QsN3uJFY3R0NXO2jZOB1qL7MqVkYuGQC0lFqsTp5ux6UC/nOa+ZubaP3ED/nQ=="
+    },
+    "win32-arm64": {
+      "url": "https://registry.npmjs.org/@ccusage/ccusage-win32-arm64/-/ccusage-win32-arm64-20.0.49.tgz",
+      "integrity": "sha512-aNQhV0hJ4MvJjTuWukDBc2YpfaQ3UuzfuHe2saEowUm0zYaznkrglgJe/4Yuu7ZXjVwnnMajiFGCenX6/R/KLQ=="
+    },
+    "win32-x64": {
+      "url": "https://registry.npmjs.org/@ccusage/ccusage-win32-x64/-/ccusage-win32-x64-20.0.49.tgz",
+      "integrity": "sha512-dzpidXkcCl4SQBJDqtaE99ZXEmZJFK+ACN/c7E++oY4x6Oaxz/8p8dmPllXGD4lIWrcyBTwGIdpWWt8nXSKITw=="
+    }
+  }
+}
diff --git a/docs/design.md b/docs/design.md
index 7c7fdb1..cc1af2a 100644
--- a/docs/design.md
+++ b/docs/design.md
@@ -70,8 +70,28 @@ half-empty observation per day per source.
 ## Versioning & releases
 
 `CCUSAGE_VERSION` at the repo root is the single source of truth for the pinned
-upstream ccusage version. Renovate opens a PR when a new ccusage is published.
-Once that PR is merged, `.github/workflows/auto-release.yml` pushes the next patch tag
-and runs `release.yml`, which builds the tarball, publishes the Chocolatey feed,
-and opens the Homebrew formula PR. Other changes are still released by pushing a
-`v*` tag by hand.
+upstream ccusage version. `ccusage.lock.json` next to it records, for each
+platform, the URL and sha512 of the static binary upstream publishes as
+`@ccusage/ccusage-<platform>` on npm. `scripts/ccusage_pin.py` writes both, and a
+test fails if they disagree.
+
+`.github/workflows/ccusage-update.yml` checks npm every hour. When ccusage has a
+new version, it pins it, verifies every binary, runs the tests and the Nix build,
+commits the pin to `main`, tags the next patch version and runs `release.yml`.
+That builds the tarball, writes release notes with the upstream ccusage highlights,
+publishes the Chocolatey feed and opens the Homebrew formula PR. Every ccusage
+release therefore becomes a token-usage release within about an hour.
+
+How each channel gets ccusage:
+
+| Channel | ccusage |
+| :--- | :--- |
+| Nix flake | `packages.ccusage`: the pinned binary, fetched with its sha512 |
+| Homebrew | `npm install` of `ccusage@<pin>` into the formula's private prefix |
+| Chocolatey | `npm install -g ccusage@<pin>` by `installers/windows/install.ps1` |
+
+The Nix wrapper sets `TOKEN_USAGE_CCUSAGE` to the binary's absolute path, so the
+shim runs exactly the pinned ccusage even if another one is on PATH. Without the
+variable, the shim falls back to the first `ccusage` on PATH.
+
+Other changes are still released by pushing a `v*` tag by hand.
diff --git a/docs/setup.md b/docs/setup.md
index 4c18684..346b630 100644
--- a/docs/setup.md
+++ b/docs/setup.md
@@ -8,7 +8,8 @@ a `.env` and start the timer.
 ## Install
 
 All channels pin the same upstream ccusage via `CCUSAGE_VERSION` at the repo
-root (Renovate bumps it; merging the bump cuts the next release).
+root. A new ccusage on npm is pinned and released automatically within about an
+hour (see `docs/design.md`).
 
 ### Chocolatey (Windows)
 
diff --git a/flake.nix b/flake.nix
index 45f7106..cb7a003 100644
--- a/flake.nix
+++ b/flake.nix
@@ -46,23 +46,57 @@
           '';
         };
 
-        # Real `ccusage` binary on PATH so the shim's
-        # `subprocess.check_output(["ccusage", ...])` finds it.
-        # Earlier draft used a bash function exported with `export -f` which
-        # is NOT inherited by Python subprocesses (only by other bash
-        # subshells) — Codex caught it. Delegates to npx-with-pinned-version
-        # under the hood.
-        ccusageWrapper = pkgs.writeShellScriptBin "ccusage" ''
-          set -euo pipefail
-          exec ${pkgs.nodejs_20}/bin/npx --yes "ccusage@${ccusageVersion}" "$@"
-        '';
+        # ccusage itself: the static binary upstream publishes per platform as
+        # the npm package @ccusage/ccusage-<platform>, pinned with its sha512
+        # in ccusage.lock.json. No Node, no npx download at run time, and not
+        # nixpkgs' ccusage, which lags upstream by weeks. The flake uses the
+        # exact version every other channel ships. scripts/ccusage_pin.py
+        # writes the lock file.
+        ccusageLock = builtins.fromJSON (builtins.readFile ./ccusage.lock.json);
+        npmPlatform = {
+          x86_64-linux = "linux-x64";
+          aarch64-linux = "linux-arm64";
+          x86_64-darwin = "darwin-x64";
+          aarch64-darwin = "darwin-arm64";
+        }.${system} or (throw "token-usage: no ccusage binary for ${system}");
+        ccusageBinary = ccusageLock.platforms.${npmPlatform};
 
-        # Top-level entry point. Adds ccusage to PATH and runs the shim
-        # console script.
+        ccusage = pkgs.stdenvNoCC.mkDerivation {
+          pname = "ccusage";
+          version = ccusageLock.version;
+          src = pkgs.fetchurl {
+            inherit (ccusageBinary) url;
+            hash = ccusageBinary.integrity;
+          };
+          sourceRoot = "package";
+          # Upstream's release binary: static on Linux, signed on macOS.
+          # Leave it exactly as published.
+          dontStrip = true;
+          dontPatchELF = true;
+          installPhase = ''
+            runHook preInstall
+            install -Dm755 bin/ccusage $out/bin/ccusage
+            runHook postInstall
+          '';
+          doInstallCheck = true;
+          installCheckPhase = ''
+            $out/bin/ccusage --version | grep -qw "${ccusageLock.version}"
+          '';
+          meta = {
+            description = "Usage analysis for AI coding CLIs (pinned upstream binary)";
+            homepage = "https://github.com/ccusage/ccusage";
+            mainProgram = "ccusage";
+          };
+        };
+
+        # Top-level entry point. TOKEN_USAGE_CCUSAGE points the shim at the
+        # pinned ccusage by absolute path, so a different ccusage earlier on
+        # the user's PATH cannot take its place.
         tokenUsage = pkgs.writeShellApplication {
           name = "token-usage";
-          runtimeInputs = [ pkgs.nodejs_20 ccusageWrapper tokenUsageShim ];
+          runtimeInputs = [ ccusage tokenUsageShim ];
           text = ''
+            export TOKEN_USAGE_CCUSAGE=${ccusage}/bin/ccusage
             exec ccusage-ship "$@"
           '';
         };
@@ -70,6 +104,7 @@
         packages.default = tokenUsage;
         packages.token-usage = tokenUsage;
         packages.token-usage-shim = tokenUsageShim;
+        packages.ccusage = ccusage;
 
         apps.default = {
           type = "app";
@@ -81,11 +116,10 @@
             python3
             python3Packages.requests
             python3Packages.python-dotenv
-            nodejs_20
-          ];
+          ] ++ [ ccusage ];
           shellHook = ''
             echo "token-usage dev shell — pinned ccusage version: ${ccusageVersion}"
-            echo "Run ccusage via: npx --yes ccusage@${ccusageVersion} <source> daily --json"
+            echo "ccusage ${ccusageVersion} is on PATH: ccusage <source> session --json"
           '';
         };
       });
diff --git a/renovate.json b/renovate.json
index 7632139..07d3ed4 100644
--- a/renovate.json
+++ b/renovate.json
@@ -3,18 +3,5 @@
   "extends": [
     "local>FactusConsulting/renovate-config"
   ],
-  "customManagers": [
-    {
-      "description": "Bump the upstream ccusage npm version pinned in CCUSAGE_VERSION. The same file is read by installers/windows/install.ps1, installers/ubuntu/install.sh, the Chocolatey package, the Homebrew formula and the Nix flake — one PR per upstream release fans out to all five.",
-      "customType": "regex",
-      "managerFilePatterns": [
-        "/^CCUSAGE_VERSION$/"
-      ],
-      "matchStrings": [
-        "^(?<currentValue>\\d+\\.\\d+\\.\\d+)\\s*$"
-      ],
-      "depNameTemplate": "ccusage",
-      "datasourceTemplate": "npm"
-    }
-  ]
+  "description": "ccusage is NOT tracked here: .github/workflows/ccusage-update.yml polls npm hourly, pins the binary checksums (which Renovate cannot do) and releases."
 }
diff --git a/scripts/ccusage_pin.py b/scripts/ccusage_pin.py
new file mode 100644
index 0000000..9453663
--- /dev/null
+++ b/scripts/ccusage_pin.py
@@ -0,0 +1,182 @@
+#!/usr/bin/env python3
+"""Maintain the ccusage pin: CCUSAGE_VERSION and ccusage.lock.json.
+
+    ccusage_pin.py update [--version X]  pin the latest (or X) ccusage
+    ccusage_pin.py check                 the two files agree (CI, offline)
+    ccusage_pin.py verify                download every pinned binary, check
+                                         its integrity, run the one for this
+                                         host and compare its --version
+
+ccusage 20.x ships a static native binary per platform as the npm package
+`@ccusage/ccusage-<platform>`. The `ccusage` package itself is only a Node
+launcher that picks one. ccusage.lock.json records the tarball URL and npm's
+sha512 integrity for each platform at the pinned version, so a package can
+fetch the binary itself, without Node, and verify it. The Nix flake uses the
+integrity string directly as a fixed-output hash.
+
+`update` writes GitHub Actions outputs (changed, version) when GITHUB_OUTPUT
+is set. Standard library only.
+"""
+
+from __future__ import annotations
+
+import argparse
+import base64
+import hashlib
+import io
+import json
+import os
+import pathlib
+import platform
+import subprocess
+import sys
+import tarfile
+import tempfile
+import urllib.request
+
+ROOT = pathlib.Path(__file__).resolve().parent.parent
+VERSION_FILE = ROOT / "CCUSAGE_VERSION"
+LOCK_FILE = ROOT / "ccusage.lock.json"
+REGISTRY = "https://registry.npmjs.org"
+PREFIX = "@ccusage/ccusage-"
+
+
+def _get_json(url: str) -> dict:
+    req = urllib.request.Request(url, headers={"Accept": "application/json"})
+    with urllib.request.urlopen(req, timeout=60) as resp:
+        return json.load(resp)
+
+
+def _get_bytes(url: str) -> bytes:
+    with urllib.request.urlopen(url, timeout=120) as resp:
+        return resp.read()
+
+
+def build_lock(version: str, launcher: dict, fetch=_get_json) -> dict:
+    """Lock data for `version`, from the launcher package's metadata.
+
+    The platform list comes from the launcher's optionalDependencies, so a
+    platform upstream adds or drops shows up here without a code change.
+    """
+    platforms = {}
+    for name, dep_version in sorted(launcher.get("optionalDependencies", {}).items()):
+        if not name.startswith(PREFIX):
+            continue
+        if dep_version != version:
+            raise ValueError(f"{name} is pinned at {dep_version}, expected {version}")
+        meta = fetch(f"{REGISTRY}/{name.replace('/', '%2F')}/{version}")
+        dist = meta["dist"]
+        if not dist.get("integrity", "").startswith("sha512-"):
+            raise ValueError(f"{name}@{version} has no sha512 integrity")
+        platforms[name[len(PREFIX):]] = {
+            "url": dist["tarball"],
+            "integrity": dist["integrity"],
+        }
+    if not platforms:
+        raise ValueError(f"ccusage@{version} lists no {PREFIX}* binaries")
+    return {"version": version, "platforms": platforms}
+
+
+def read_pin() -> tuple[str, dict | None]:
+    version = VERSION_FILE.read_text().strip()
+    lock = json.loads(LOCK_FILE.read_text()) if LOCK_FILE.exists() else None
+    return version, lock
+
+
+def check() -> list[str]:
+    """Problems with the pin files; empty when they agree."""
+    version, lock = read_pin()
+    if lock is None:
+        return [f"{LOCK_FILE.name} is missing"]
+    problems = []
+    if lock.get("version") != version:
+        problems.append(f"{LOCK_FILE.name} pins {lock.get('version')}, "
+                        f"CCUSAGE_VERSION pins {version}")
+    for plat, entry in lock.get("platforms", {}).items():
+        if f"-{version}.tgz" not in entry.get("url", ""):
+            problems.append(f"{plat}: URL is not for {version}: {entry.get('url')}")
+        if not entry.get("integrity", "").startswith("sha512-"):
+            problems.append(f"{plat}: integrity is not sha512")
+    for required in ("linux-x64", "linux-arm64", "darwin-x64", "darwin-arm64",
+                     "win32-x64"):
+        if required not in lock.get("platforms", {}):
+            problems.append(f"{required}: missing; a package channel needs it")
+    return problems
+
+
+def _integrity(data: bytes) -> str:
+    return "sha512-" + base64.b64encode(hashlib.sha512(data).digest()).decode()
+
+
+def _host_platform() -> str | None:
+    os_name = {"Linux": "linux", "Darwin": "darwin", "Windows": "win32"}.get(platform.system())
+    arch = {"x86_64": "x64", "AMD64": "x64", "aarch64": "arm64", "arm64": "arm64"}.get(platform.machine())
+    return f"{os_name}-{arch}" if os_name and arch else None
+
+
+def verify() -> None:
+    """Download every pinned binary and check it against the lock."""
+    version, lock = read_pin()
+    host = _host_platform()
+    for plat, entry in sorted(lock["platforms"].items()):
+        data = _get_bytes(entry["url"])
+        if _integrity(data) != entry["integrity"]:
+            raise SystemExit(f"{plat}: integrity mismatch for {entry['url']}")
+        print(f"{plat}: integrity ok ({len(data)} bytes)")
+        if plat != host:
+            continue
+        with tempfile.TemporaryDirectory() as tmp:
+            with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tar:
+                tar.extractall(tmp, filter="data")
+            exe = pathlib.Path(tmp, "package", "bin",
+                               "ccusage.exe" if plat.startswith("win32") else "ccusage")
+            exe.chmod(0o755)
+            out = subprocess.run([str(exe), "--version"], capture_output=True,
+                                 text=True, timeout=60, check=True).stdout
+            got = (out.split() or ["?"])[-1]
+            if got != version:
+                raise SystemExit(f"{plat}: binary reports {got}, pinned {version}")
+            print(f"{plat}: runs, reports ccusage {got}")
+
+
+def update(version: str | None) -> tuple[bool, str]:
+    launcher = _get_json(f"{REGISTRY}/ccusage/{version or 'latest'}")
+    new = launcher["version"]
+    current, lock = read_pin()
+    if new == current and lock and lock.get("version") == new and not check():
+        return False, new
+    lock = build_lock(new, launcher)
+    VERSION_FILE.write_text(new + "\n")
+    LOCK_FILE.write_text(json.dumps(lock, indent=2) + "\n")
+    return True, new
+
+
+def main(argv: list[str] | None = None) -> int:
+    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
+    sub = ap.add_subparsers(dest="cmd", required=True)
+    up = sub.add_parser("update")
+    up.add_argument("--version", help="pin this version instead of npm's latest")
+    sub.add_parser("check")
+    sub.add_parser("verify")
+    args = ap.parse_args(argv)
+
+    if args.cmd == "check":
+        problems = check()
+        for p in problems:
+            print(f"ccusage pin: {p}", file=sys.stderr)
+        return 1 if problems else 0
+    if args.cmd == "verify":
+        verify()
+        return 0
+
+    old = VERSION_FILE.read_text().strip()
+    changed, new = update(args.version)
+    print(f"ccusage pin: {old} -> {new}" if changed else f"ccusage pin: {new} is current")
+    if os.environ.get("GITHUB_OUTPUT"):
+        with open(os.environ["GITHUB_OUTPUT"], "a") as fh:
+            fh.write(f"changed={'true' if changed else 'false'}\nversion={new}\n")
+    return 0
+
+
+if __name__ == "__main__":
+    sys.exit(main())
diff --git a/scripts/test_ccusage_pin.py b/scripts/test_ccusage_pin.py
new file mode 100644
index 0000000..16138c0
--- /dev/null
+++ b/scripts/test_ccusage_pin.py
@@ -0,0 +1,46 @@
+"""Tests for scripts/ccusage_pin.py (no network)."""
+
+import importlib.util
+import pathlib
+
+import pytest
+
+_spec = importlib.util.spec_from_file_location(
+    "pin", pathlib.Path(__file__).with_name("ccusage_pin.py"))
+pin = importlib.util.module_from_spec(_spec)
+_spec.loader.exec_module(pin)
+
+
+def test_repo_pin_files_agree():
+    """CCUSAGE_VERSION and ccusage.lock.json must name the same version and
+    cover every platform a package channel needs. Guards a hand edit to one
+    file without the other."""
+    assert pin.check() == []
+
+
+def _fake_registry(version):
+    def fetch(url):
+        name = url.split("/")[-2].replace("%2F", "/")
+        plat = name.rsplit("ccusage-", 1)[1]
+        return {"dist": {
+            "tarball": f"https://registry.npmjs.org/{name}/-/ccusage-{plat}-{version}.tgz",
+            "integrity": f"sha512-{plat}=="}}
+    return fetch
+
+
+def test_build_lock_takes_platforms_from_launcher():
+    launcher = {"optionalDependencies": {
+        "@ccusage/ccusage-linux-x64": "1.2.3",
+        "@ccusage/ccusage-win32-x64": "1.2.3",
+        "unrelated": "9.9.9",
+    }}
+    lock = pin.build_lock("1.2.3", launcher, fetch=_fake_registry("1.2.3"))
+    assert lock["version"] == "1.2.3"
+    assert sorted(lock["platforms"]) == ["linux-x64", "win32-x64"]
+    assert lock["platforms"]["linux-x64"]["integrity"] == "sha512-linux-x64=="
+
+
+def test_build_lock_rejects_mismatched_platform_version():
+    launcher = {"optionalDependencies": {"@ccusage/ccusage-linux-x64": "1.2.2"}}
+    with pytest.raises(ValueError, match="expected 1.2.3"):
+        pin.build_lock("1.2.3", launcher, fetch=_fake_registry("1.2.3"))
diff --git a/shim/ccusage-ship.py b/shim/ccusage-ship.py
index 3ed3d26..db87e3a 100644
--- a/shim/ccusage-ship.py
+++ b/shim/ccusage-ship.py
@@ -184,10 +184,21 @@ _NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)
 
 @functools.lru_cache(maxsize=1)
 def _ccusage_exe() -> str:
-    """Resolve the ccusage executable. On Windows `npm -g` installs
-    `ccusage.cmd`, which subprocess can't launch by the bare name `ccusage`
-    (CreateProcess does no PATHEXT search), so resolve the full path via
-    shutil.which. Raises a clear error if ccusage isn't on PATH at all."""
+    """Resolve the ccusage executable.
+
+    TOKEN_USAGE_CCUSAGE, when set, names the exact binary to run. Packages
+    that bundle the pinned ccusage set it, so a different ccusage earlier on
+    the user's PATH cannot replace the pinned one. Without it, fall back to
+    PATH. On Windows `npm -g` installs `ccusage.cmd`, which subprocess can't
+    launch by the bare name `ccusage` (CreateProcess does no PATHEXT
+    search), so resolve the full path via shutil.which. Raises a clear error
+    if ccusage can't be found."""
+    pinned = os.environ.get("TOKEN_USAGE_CCUSAGE")
+    if pinned:
+        if not (os.path.isfile(pinned) and os.access(pinned, os.X_OK)):
+            raise FileNotFoundError(
+                f"TOKEN_USAGE_CCUSAGE={pinned} is not an executable file")
+        return pinned
     exe = shutil.which("ccusage")
     if not exe:
         raise FileNotFoundError(
diff --git a/shim/test_ccusage_ship.py b/shim/test_ccusage_ship.py
index 214bfd8..5b460f4 100644
--- a/shim/test_ccusage_ship.py
+++ b/shim/test_ccusage_ship.py
@@ -456,3 +456,27 @@ def test_journald_and_terminals_are_not_stamped(monkeypatch):
 
 if __name__ == "__main__":
     raise SystemExit(pytest.main([__file__, "-v"]))
+
+
+def test_ccusage_exe_prefers_pinned_binary(monkeypatch, tmp_path):
+    exe = tmp_path / "ccusage"
+    exe.write_text("#!/bin/sh\n")
+    exe.chmod(0o755)
+    monkeypatch.setenv("TOKEN_USAGE_CCUSAGE", str(exe))
+    monkeypatch.setattr(ship.shutil, "which", lambda _: "/elsewhere/ccusage")
+    ship._ccusage_exe.cache_clear()
+    try:
+        assert ship._ccusage_exe() == str(exe)
+    finally:
+        ship._ccusage_exe.cache_clear()
+
+
+def test_ccusage_exe_rejects_missing_pinned_binary(monkeypatch, tmp_path):
+    monkeypatch.setenv("TOKEN_USAGE_CCUSAGE", str(tmp_path / "nope"))
+    monkeypatch.setattr(ship.shutil, "which", lambda _: "/elsewhere/ccusage")
+    ship._ccusage_exe.cache_clear()
+    try:
+        with pytest.raises(FileNotFoundError, match="TOKEN_USAGE_CCUSAGE"):
+            ship._ccusage_exe()
+    finally:
+        ship._ccusage_exe.cache_clear()
```

## Candidate A: final message to the user
```text
Done. Two local commits on `main`, no push/PR (the clone has no remote anyway):

**1. Shipped the latest ccusage — now**
- `CCUSAGE_VERSION`: `20.0.49` → **`20.1.3`** (npm's current `latest`; file format preserved byte-for-byte). When this lands on the real repo's `main`, auto-release tags the next patch and publishes all channels. Verified live: `scripts/ccusage_latest.py` reports `pinned == latest`.

**2. Every future ccusage release now cuts a token-usage release — automatically**
- **`scripts/ccusage_latest.py`** (new, stdlib-only): resolves npm's `latest` dist-tag, compares against the pin. Strict `x.y.z` parsing (no half-parsed versions), never downgrades (`pinned-ahead` is reported, not acted on), retries transient npm blips, and a broken check exits red rather than as a silent "current". Speaks `$GITHUB_OUTPUT`.
- **`.github/workflows/ccusage-watch.yml`** (new): hourly cron + manual dispatch. When the pin on `main` is behind npm, it commits the bump **straight to `main`** — the exact version-bump exception AGENTS.md's Git-safety rule allows — then **dispatches `auto-release.yml`** (required: a `GITHUB_TOKEN` push can't fire push-triggered workflows), which tags the next patch and runs `release.yml`: GitHub Release → Chocolatey feed → Homebrew tap PR. Guards: the bump job re-verifies on a fresh checkout (immune to races with the Renovate backstop and refuses to run from non-`main` refs), pushes `HEAD:main` (detached-HEAD-safe) and warns instead of failing if it loses a race.
- **Renovate kept as manual backstop** — its `CCUSAGE_VERSION` PRs' merged pushes still fire the normal push trigger (Renovate pushes with its own App token), so the pipeline survives the watcher being down or GitHub pausing the schedule.
- **12 new offline tests** in `scripts/test_ccusage_latest.py` (mocked `urlopen`; retry/error paths included) run in the existing pytest CI job; full suite: **64 passed**. Also validated: YAML parse, `bash -n` on every embedded script, JSON validity.
- **Docs updated**: new *"ccusage bumps & releases"* section in `AGENTS.md`, rewritten *Versioning & releases* in `docs/design.md`, `docs/setup.md`, `renovate.json`, and the `auto-release.yml` header — including the operational caveat that machines pick the new pin up on `choco upgrade` / `brew upgrade`, and that a breaking upstream JSON change surfaces via `--self-test`/ship.log.

Net effect on the real repo once merged: a ccusage release publishes → within about an hour `ccusage-watch` bumps the pin, tags the next token-usage patch, and every channel updates — no human in the loop.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.github/workflows/auto-release.yml b/.github/workflows/auto-release.yml
index a8033fa..60553c7 100644
--- a/.github/workflows/auto-release.yml
+++ b/.github/workflows/auto-release.yml
@@ -2,11 +2,19 @@ name: auto-release
 
 # Ship every ccusage bump without a manual tag.
 #
-# Renovate bumps CCUSAGE_VERSION in a PR. Once it lands on main, this workflow
-# takes the next patch version after the newest v* tag, pushes that tag and
-# runs release.yml. release.yml builds the tarball, publishes the Chocolatey
-# feed and opens the homebrew-tap PR. Installed machines then pick the new
-# ccusage up on their next `choco upgrade` / `brew upgrade`.
+# A bump to CCUSAGE_VERSION reaches main by one of two producers, and each
+# path ends in this workflow:
+#   * ccusage-watch.yml (primary): its hourly npm check commits the bump
+#     straight to main, then dispatches this workflow. A GITHUB_TOKEN push
+#     cannot fire the `push` trigger below (GitHub's recursion guard), so the
+#     explicit dispatch is what runs it.
+#   * Renovate (backstop): opens a PR; the merged push DOES fire the `push`
+#     trigger, because Renovate pushes with its own App token.
+# Either way, this workflow takes the next patch version after the newest v*
+# tag, pushes that tag and runs release.yml. release.yml builds the tarball,
+# publishes the Chocolatey feed and opens the homebrew-tap PR. Installed
+# machines then pick the new ccusage up on their next `choco upgrade` /
+# `brew upgrade`.
 #
 # release.yml is called directly rather than through the tag. A tag pushed with
 # GITHUB_TOKEN does not trigger other workflows, so the `push: tags` route would
diff --git a/.github/workflows/ccusage-watch.yml b/.github/workflows/ccusage-watch.yml
new file mode 100644
index 0000000..3b846ef
--- /dev/null
+++ b/.github/workflows/ccusage-watch.yml
@@ -0,0 +1,159 @@
+name: ccusage-watch
+
+# Keep token-usage on the newest ccusage, on its own.
+#
+# `CCUSAGE_VERSION` pins the ccusage every channel installs. This workflow
+# polls npm hourly for ccusage's `latest` dist-tag (scripts/ccusage_latest.py,
+# unit-tested in scripts/test_ccusage_latest.py). When the pin on main is
+# strictly older, it commits the bump straight to main — the one class of
+# bot-written commits to main AGENTS.md's Git-safety rule allows (version
+# bumps) — and then dispatches auto-release.yml, which tags the next patch
+# version and runs release.yml: GitHub Release, Chocolatey feed, Homebrew tap
+# PR. So every ccusage release turns into a token-usage release without a
+# human in the loop.
+#
+# Why commit straight to main, and why a dispatch instead of waiting for
+# the push trigger?
+#   * Only the bump on main carries the new pin into the release tag.
+#   * A push made with GITHUB_TOKEN does not fire other workflows (GitHub's
+#     recursion guard; only workflow_dispatch / repository_dispatch are
+#     exempt), so auto-release.yml's `push: paths [CCUSAGE_VERSION]` trigger
+#     cannot see this commit — hence `gh workflow run auto-release.yml`.
+#   * Renovate's CCUSAGE_VERSION PR (renovate.json) stays as the manual
+#     backstop: Renovate pushes with its own App token, so when this watcher
+#     is unavailable, merging its PR still fires the normal push trigger.
+#
+# Main must allow pushes from github-actions[bot]; if branch protection
+# rejects the bump commit, this workflow fails visibly (or warns on the
+# rejected push) and the Renovate backstop still works. The :17 cron sits
+# just off the top of the hour, away from GitHub's cron pileup.
+
+on:
+  schedule:
+    - cron: "17 * * * *"
+  workflow_dispatch:
+
+concurrency:
+  # Never two watchers at once: racing bumps could interleave commits and
+  # dispatches. The running one either ships the newest version already or
+  # the next run picks it up.
+  group: ccusage-watch
+  cancel-in-progress: false
+
+jobs:
+  check:
+    name: npm latest ccusage vs pinned
+    runs-on: arc-runner-public
+    timeout-minutes: 10
+    permissions:
+      contents: read
+    outputs:
+      status: ${{ steps.check.outputs.status }}
+      pinned: ${{ steps.check.outputs.pinned }}
+      latest: ${{ steps.check.outputs.latest }}
+    steps:
+      - uses: actions/checkout@v7
+
+      # Exit 2 (network/npm/pin problems) fails the step and therefore the
+      # job — a check that cannot distinguish "checked, current" from "could
+      # not check" would silently strand the pin.
+      - name: Compare pinned version with npm latest
+        id: check
+        run: |
+          set -euo pipefail
+          python3 scripts/ccusage_latest.py --github-output
+
+      - name: Verdict
+        run: |
+          case "${{ steps.check.outputs.status }}" in
+            current)
+              echo "pinned ccusage ${{ steps.check.outputs.pinned }} equals npm latest — nothing to do." ;;
+            outdated)
+              echo "npm has ccusage ${{ steps.check.outputs.latest }} (pin: ${{ steps.check.outputs.pinned }}) — bumping and releasing." ;;
+            pinned-ahead)
+              echo "::warning::pin (${{ steps.check.outputs.pinned }}) is ahead of npm latest (${{ steps.check.outputs.latest }}) — was an upstream release unpublished? Never downgrading." ;;
+          esac
+
+  bump:
+    # Only when npm is strictly newer. 'pinned-ahead' never lands here: the
+    # watcher does not downgrade.
+    name: bump CCUSAGE_VERSION + release
+    needs: check
+    if: needs.check.outputs.status == 'outdated'
+    runs-on: arc-runner-public
+    timeout-minutes: 20
+    permissions:
+      contents: write   # commit the bump to main
+      actions: write    # dispatch auto-release.yml
+    steps:
+      - uses: actions/checkout@v7
+
+      - name: Install gh CLI
+        # The ARC runner image ships without the GitHub CLI.
+        run: |
+          set -euo pipefail
+          if command -v gh >/dev/null 2>&1; then exit 0; fi
+          GH_VERSION="2.103.3"
+          curl --proto '=https' --tlsv1.2 -fsSL -o /tmp/gh.tar.gz \
+            "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_amd64.tar.gz"
+          tar -xzf /tmp/gh.tar.gz -C /tmp
+          mkdir -p "$HOME/.local/bin"
+          mv "/tmp/gh_${GH_VERSION}_linux_amd64/bin/gh" "$HOME/.local/bin/gh"
+          echo "$HOME/.local/bin" >> "$GITHUB_PATH"
+
+      # check and bump are separate jobs, so main may have moved between them
+      # (someone merged the Renovate backstop PR). Decide against a fresh
+      # checkout so the bump can never win a stale race, and never downgrade.
+      - name: Re-check on fresh main
+        id: recheck
+        run: |
+          set -euo pipefail
+          # The bump commits straight to main, so refuse any other ref.
+          # Schedule runs are always on the default branch, but a manual
+          # workflow_dispatch can select a feature branch whose whole tree
+          # `git push origin HEAD:main` would then land on main.
+          if [ "${{ github.ref_name }}" != "main" ]; then
+            echo "::error::refusing to bump: this run is on ref '${{ github.ref_name }}', not main — dispatch ccusage-watch from main."
+            exit 1
+          fi
+          python3 scripts/ccusage_latest.py --github-output
+
+      - name: Commit the bump to main
+        if: steps.recheck.outputs.status == 'outdated'
+        id: commit
+        env:
+          LATEST: ${{ steps.recheck.outputs.latest }}
+          PINNED: ${{ steps.recheck.outputs.pinned }}
+        run: |
+          set -euo pipefail
+          printf '%s\n' "$LATEST" > CCUSAGE_VERSION
+          git config user.name  "github-actions[bot]"
+          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
+          git add CCUSAGE_VERSION
+          git commit \
+            -m "chore(deps): update dependency ccusage to v$LATEST" \
+            -m "Automated by the ccusage-watch hourly npm check (was v$PINNED); auto-release.yml tags the next patch release."
+          # checkout actions leave HEAD detached (we run from a schedule/
+          # dispatch event SHA), so push HEAD explicitly — `git push origin
+          # main` would fail with "src refspec main does not match any".
+          if git push origin HEAD:main; then
+            echo "pushed=true" >> "$GITHUB_OUTPUT"
+            echo "pushed ccusage@$LATEST to main"
+          else
+            echo "::warning::push to main rejected — a concurrent bump/merge won the race, or branch protection blocks github-actions[bot]. The Renovate backstop and the next hourly run reconcile; check branch protection if this keeps happening."
+            echo "pushed=false" >> "$GITHUB_OUTPUT"
+          fi
+
+      - name: Dispatch auto-release
+        # The tag push, release build, Chocolatey feed and homebrew-tap PR
+        # all happen there. GITHUB_TOKEN can fire workflow_dispatch, which
+        # is exactly why this is a dispatch and not a wait for on:push.
+        if: steps.commit.outputs.pushed == 'true'
+        env:
+          GH_TOKEN: ${{ github.token }}
+        run: |
+          set -euo pipefail
+          gh workflow run auto-release.yml --repo "$GITHUB_REPOSITORY" --ref main
+          sleep 5
+          echo "auto-release runs (newest first):"
+          gh run list --workflow auto-release.yml --repo "$GITHUB_REPOSITORY" --limit 1
diff --git a/AGENTS.md b/AGENTS.md
index 528eb08..bb7b9ab 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -73,6 +73,33 @@ source pointing here, so a chart change is reviewed here and rolled out there.
 
 When in doubt, ask before adding a new top-level directory.
 
+## ccusage bumps & releases
+
+`CCUSAGE_VERSION` at the repo root is the single pin every channel derives its
+ccusage version from (installers at install time, Chocolatey/Homebrew from the
+tagged release, Nix at evaluation time). Every upstream ccusage release is
+meant to become a token-usage release without a human:
+
+- `.github/workflows/ccusage-watch.yml` (hourly) asks npm for ccusage's
+  `latest` dist-tag via `scripts/ccusage_latest.py` and compares with the pin
+  on `main`. If npm is strictly newer, it commits the bump straight to `main`
+  — the exact version-bump exception to the Git-safety rule below — and then
+  dispatches `auto-release.yml`, which tags the next patch version and runs
+  `release.yml` (GitHub Release, Chocolatey feed, Homebrew tap PR). It
+  dispatches because a `GITHUB_TOKEN` push cannot fire `push`-triggered
+  workflows (GitHub's recursion guard).
+- `pinned-ahead` (npm's latest *older* than the pin — an upstream release
+  unpublished) is reported and ignored; the watcher never downgrades. Anything
+  that is not a plain `x.y.z` on either side fails the run loudly instead of
+  half-parsing.
+- Renovate's `CCUSAGE_VERSION` manager stays as the manual backstop: if the
+  watcher is down (or GitHub paused the schedule after ~60 repo-inactive
+  days — bump commits themselves keep an active repo exempt), merging
+  Renovate's PR still fires `auto-release.yml` normally. A manual
+  `workflow_dispatch` on `ccusage-watch.yml` reconciles at once.
+- Machines pick the new pin up on `choco upgrade` / `brew upgrade`; Nix
+  users on `nix flake update`.
+
 ## Conventions
 
 - Shim language: Python 3.10+. Single file under `shim/`, no package layout
@@ -98,8 +125,11 @@ install's venv python, or any Python with `requests`), wired into CI via
 `.github/workflows/test.yml`. It guards the span attributes —
 `usageDetails`/no cost, ids, native fields, `_project_label` — and the
 comparison with what Langfuse holds (only the difference ships, legacy and
-duplicate rows count once). The same workflow runs `nix flake check` and
-`nix run . -- --version` against the committed `flake.lock`. The
+duplicate rows count once). The `scripts/` helpers are covered the same way:
+`test_ccusage_latest.py` guards the watcher's npm comparison (strict `x.y.z`,
+refused downgrades, retry/error paths) and `test_ccusage_release_notes.py`
+the upstream release-note summary. The same workflow runs `nix flake check`
+and `nix run . -- --version` against the committed `flake.lock`. The
 installers have no automated tests yet; validate those manually on each target
 OS before merging.
 
diff --git a/CCUSAGE_VERSION b/CCUSAGE_VERSION
index 169053b..42ee6ac 100644
--- a/CCUSAGE_VERSION
+++ b/CCUSAGE_VERSION
@@ -1 +1 @@
-20.0.49
+20.1.3
diff --git a/docs/design.md b/docs/design.md
index 7c7fdb1..2bd1ea0 100644
--- a/docs/design.md
+++ b/docs/design.md
@@ -70,8 +70,29 @@ half-empty observation per day per source.
 ## Versioning & releases
 
 `CCUSAGE_VERSION` at the repo root is the single source of truth for the pinned
-upstream ccusage version. Renovate opens a PR when a new ccusage is published.
-Once that PR is merged, `.github/workflows/auto-release.yml` pushes the next patch tag
-and runs `release.yml`, which builds the tarball, publishes the Chocolatey feed,
-and opens the Homebrew formula PR. Other changes are still released by pushing a
-`v*` tag by hand.
+upstream ccusage version; every channel derives its pin from that one file (the
+installers at install time, Chocolatey and Homebrew from the tagged release,
+Nix at evaluation time). Every ccusage release is meant to become a token-usage
+release without a human in the loop:
+
+1. `ccusage-watch.yml` runs hourly, resolves npm's `latest` dist-tag with
+   `scripts/ccusage_latest.py`, and if the pin on main is strictly older, it
+   commits the bump straight to main and dispatches `auto-release.yml`. A
+   `GITHUB_TOKEN` push cannot fire workflow triggers (GitHub's recursion guard),
+   so the dispatch — not the push — wakes the release path. Renovate's
+   `CCUSAGE_VERSION` PR (`renovate.json`) is the manual backstop when the
+   watcher is down; a merged backstop PR fires the normal `push` trigger,
+   because Renovate pushes with its own App token.
+2. `auto-release.yml` pushes the next patch tag after the newest `v*` and runs
+   `release.yml`, which builds the tarball, publishes the Chocolatey feed,
+   and opens the Homebrew formula PR.
+
+Machines pick the new ccusage up on their next `choco upgrade` / `brew
+upgrade`; Nix flake users on `nix flake update`. Two guards keep the watcher
+honest: it never downgrades (`pinned-ahead` — npm unpublishing a bad release —
+is reported and ignored), and it refuses any version that is not a plain
+`x.y.z` on either side, failing loudly rather than half-parsing. If an
+upstream release changes the JSON the shim parses, the release still ships;
+the hourly ship log and `token-usage --self-test` surface the breakage, and a
+manual follow-up can pin back until the shim adapts. Other changes are still
+released by pushing a `v*` tag by hand.
diff --git a/docs/setup.md b/docs/setup.md
index 4c18684..d3138f9 100644
--- a/docs/setup.md
+++ b/docs/setup.md
@@ -8,7 +8,12 @@ a `.env` and start the timer.
 ## Install
 
 All channels pin the same upstream ccusage via `CCUSAGE_VERSION` at the repo
-root (Renovate bumps it; merging the bump cuts the next release).
+root. An hourly GitHub Actions check (`ccusage-watch.yml`) replants the pin —
+and cuts a matching token-usage release through the Chocolatey feed, the
+Homebrew tap and the flake — roughly within an hour of npm publishing a new
+ccusage. Renovate's `CCUSAGE_VERSION` PR survives as a manual backstop. A
+machine therefore stays on the newest ccusage by upgrading its token-usage
+package (`choco upgrade` / `brew upgrade`; Nix users run `nix flake update`).
 
 ### Chocolatey (Windows)
 
diff --git a/renovate.json b/renovate.json
index 7632139..09ed437 100644
--- a/renovate.json
+++ b/renovate.json
@@ -5,7 +5,7 @@
   ],
   "customManagers": [
     {
-      "description": "Bump the upstream ccusage npm version pinned in CCUSAGE_VERSION. The same file is read by installers/windows/install.ps1, installers/ubuntu/install.sh, the Chocolatey package, the Homebrew formula and the Nix flake — one PR per upstream release fans out to all five.",
+      "description": "Manual BACKSTOP for the ccusage npm pin in CCUSAGE_VERSION. The primary owner is .github/workflows/ccusage-watch.yml: hourly it compares the pin with npm's `latest`, commits the bump to main itself and auto-releases. Renovate's PRs therefore only matter when the watcher is unavailable (broken runner, or GitHub disabled the schedule after ~60 repo-inactive days) — merging one still releases via auto-release.yml's push trigger, because Renovate pushes with its own App token. The same file is read by installers/windows/install.ps1, installers/ubuntu/install.sh, the Chocolatey package, the Homebrew formula and the Nix flake — one merge fans out to all five.",
       "customType": "regex",
       "managerFilePatterns": [
         "/^CCUSAGE_VERSION$/"
diff --git a/scripts/ccusage_latest.py b/scripts/ccusage_latest.py
new file mode 100644
index 0000000..e482672
--- /dev/null
+++ b/scripts/ccusage_latest.py
@@ -0,0 +1,151 @@
+#!/usr/bin/env python3
+"""Resolve the newest ccusage on npm and compare it with the pinned one.
+
+    ccusage_latest.py [--pinned-file CCUSAGE_VERSION] [--json] [--github-output]
+
+The npm side is the package's `latest` dist-tag. The pin side is the
+CCUSAGE_VERSION file every channel derives from (Chocolatey, Homebrew, Nix and
+the plain installers). Default output, one fact per line:
+
+    pinned:  20.0.49
+    latest:  20.1.3
+    status:  outdated
+
+`status` is one of:
+
+    current       pin == npm latest; nothing to do
+    outdated      npm latest is strictly newer; ccusage-watch bumps + releases
+    pinned-ahead  npm latest is OLDER than the pin (a bad upstream release
+                  unpublished, a dist-tag rolled back) — never auto-downgrade
+
+--json prints the same three facts as one JSON object. --github-output
+additionally appends status=/pinned=/latest= to the file named by $GITHUB_OUTPUT
+(ccusage-watch.yml's steps read them).
+
+Strictness is deliberate: only a plain x.y.z counts anywhere. If the pin file
+or the npm dist-tag carries anything else (leading v, prerelease suffix,
+junk), that is an ERROR — exit 2 — never a silent "current" and never a
+half-parsed version. An hourly check that cannot tell "checked, up to date"
+from "could not check" is worse than no check.
+
+Exit codes: 0 the comparison ran (any status), 2 it could not (network, npm
+payload, pin file, missing GITHUB_OUTPUT).
+
+Standard library only; the runners have python3 and nothing else.
+"""
+
+from __future__ import annotations
+
+import argparse
+import json
+import os
+import re
+import sys
+import time
+import urllib.request
+
+DIST_TAGS_URL = "https://registry.npmjs.org/-/package/ccusage/dist-tags"
+FETCH_ATTEMPTS = 3
+FETCH_BACKOFF_SECONDS = 2
+
+CURRENT, OUTDATED, PINNED_AHEAD = "current", "outdated", "pinned-ahead"
+
+_VERSION_RE = re.compile(r"^\d+\.\d+\.\d+$")
+
+
+def parse_version(text: str) -> tuple[int, int, int]:
+    """Strict `x.y.z` — no leading v, no prerelease, no build suffix.
+
+    Anything else raises ValueError: a watcher that half-parses versions is
+    how a downgrade slips through.
+    """
+    if not _VERSION_RE.match(text):
+        raise ValueError(f"not a plain x.y.z version: {text!r}")
+    major, minor, patch = text.split(".")
+    return int(major), int(minor), int(patch)
+
+
+def fetch_latest() -> str:
+    """npm's `latest` dist-tag for ccusage, with a couple of retries."""
+    for attempt in range(1, FETCH_ATTEMPTS + 1):
+        try:
+            req = urllib.request.Request(
+                DIST_TAGS_URL, headers={"Accept": "application/json"})
+            with urllib.request.urlopen(req, timeout=30) as resp:
+                tags = json.load(resp)
+            latest = (tags or {}).get("latest")
+            if not isinstance(latest, str) or not latest:
+                raise ValueError(f"no usable `latest` in npm payload: {tags!r}")
+            return latest
+        except Exception as exc:
+            if attempt == FETCH_ATTEMPTS:
+                raise OSError(
+                    f"npm dist-tags unreachable after {attempt} attempts: {exc}"
+                ) from exc
+            print(f"npm fetch attempt {attempt}/{FETCH_ATTEMPTS} failed "
+                  f"({exc}); retrying", file=sys.stderr)
+            time.sleep(FETCH_BACKOFF_SECONDS)
+    raise AssertionError("unreachable")  # the loop returns or raises
+
+
+def compare(pinned: str, latest: str) -> str:
+    """Classify the pin against npm's latest; ValueError on unparseable input."""
+    try:
+        pin = parse_version(pinned)
+    except ValueError as exc:
+        raise ValueError(f"pinned ccusage is {exc}") from None
+    try:
+        new = parse_version(latest)
+    except ValueError as exc:
+        raise ValueError(f"npm latest ccusage is {exc}") from None
+    if new > pin:
+        return OUTDATED
+    if new < pin:
+        return PINNED_AHEAD
+    return CURRENT
+
+
+def main(argv: list[str] | None = None) -> int:
+    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
+    ap.add_argument("--pinned-file", default="CCUSAGE_VERSION",
+                    help="path to the pinned version file "
+                         "(default: CCUSAGE_VERSION in the working directory)")
+    ap.add_argument("--json", action="store_true",
+                    help="print the result as a single JSON object")
+    ap.add_argument("--github-output", action="store_true",
+                    help="also append status=/pinned=/latest= to the file "
+                         "named by $GITHUB_OUTPUT")
+    args = ap.parse_args(argv)
+
+    try:
+        with open(args.pinned_file, encoding="utf-8") as fh:
+            pinned = fh.read().strip()
+        latest = fetch_latest()
+        status = compare(pinned, latest)
+    except (OSError, ValueError) as exc:
+        print(f"::error::{exc}", file=sys.stderr)
+        return 2
+
+    if args.json:
+        print(json.dumps({"pinned": pinned, "latest": latest, "status": status}))
+    else:
+        print(f"pinned:  {pinned}")
+        print(f"latest:  {latest}")
+        print(f"status:  {status}")
+
+    if args.github_output:
+        out_file = os.environ.get("GITHUB_OUTPUT")
+        if not out_file:
+            print("::error::--github-output given but GITHUB_OUTPUT is unset — "
+                  "only meaningful inside a GitHub Actions step", file=sys.stderr)
+            return 2
+        with open(out_file, "a", encoding="utf-8") as fh:
+            for key, value in (("pinned", pinned),
+                               ("latest", latest),
+                               ("status", status)):
+                fh.write(f"{key}={value}\n")
+    return 0
+
+
+if __name__ == "__main__":
+    sys.exit(main())
diff --git a/scripts/test_ccusage_latest.py b/scripts/test_ccusage_latest.py
new file mode 100644
index 0000000..e3b4632
--- /dev/null
+++ b/scripts/test_ccusage_latest.py
@@ -0,0 +1,166 @@
+"""Tests for scripts/ccusage_latest.py (no network: urlopen is stubbed)."""
+
+import importlib.util
+import json
+import pathlib
+
+import pytest
+
+_spec = importlib.util.spec_from_file_location(
+    "ccusage_latest", pathlib.Path(__file__).with_name("ccusage_latest.py"))
+latest = importlib.util.module_from_spec(_spec)
+_spec.loader.exec_module(latest)
+
+
+class _Response:
+    """Just enough of urlopen()'s context manager for json.load()."""
+
+    def __init__(self, body: bytes):
+        self._body = body
+
+    def __enter__(self):
+        return self
+
+    def __exit__(self, *exc):
+        return False
+
+    def read(self):
+        return self._body
+
+
+@pytest.fixture(autouse=True)
+def _no_sleep(monkeypatch):
+    # fetch_latest() backs off with time.sleep(); the retry tests must not.
+    monkeypatch.setattr(latest.time, "sleep", lambda seconds: None)
+
+
+def _serve(monkeypatch, replies):
+    """Serve the given dict payloads (json.dumps'd) or raise the Exceptions.
+
+    The last item repeats forever, so a bare payload fails nothing (it is
+    served every attempt), [err] fails every attempt, and [err, payload]
+    describes a transient blip that clears on the retry.
+    """
+    seq = list(replies) if isinstance(replies, (list, tuple)) else [replies]
+
+    def urlopen(req, timeout=None):
+        item = seq.pop(0) if len(seq) > 1 else seq[0]
+        if isinstance(item, Exception):
+            raise item
+        return _Response(json.dumps(item).encode())
+
+    monkeypatch.setattr(latest.urllib.request, "urlopen", urlopen)
+
+
+def _pin(tmp_path, text="20.0.49\n"):
+    path = tmp_path / "CCUSAGE_VERSION"
+    path.write_text(text)
+    return str(path)
+
+
+def test_parse_version():
+    assert latest.parse_version("20.1.3") == (20, 1, 3)
+    for bad in ("v20.1.3", "20.1", "20.1.3-rc.1", "20.1.3.4", "", " 20.1.3"):
+        with pytest.raises(ValueError):
+            latest.parse_version(bad)
+
+
+def test_compare_all_three_statuses():
+    assert latest.compare("20.0.49", "20.1.3") == "outdated"
+    assert latest.compare("20.0.49", "20.0.50") == "outdated"
+    assert latest.compare("20.1.3", "20.1.3") == "current"
+    assert latest.compare("20.1.3", "20.0.49") == "pinned-ahead"
+    # Numeric comparison, not lexicographic: 20.0.9 < 20.0.49.
+    assert latest.compare("20.0.9", "20.0.49") == "outdated"
+
+
+def test_compare_names_the_offending_side(monkeypatch, tmp_path, capsys):
+    _serve(monkeypatch, {"latest": "20.1.3"})
+    rc = latest.main(["--pinned-file", _pin(tmp_path, "latest\n")])
+    assert rc == 2
+    assert "pinned ccusage is" in capsys.readouterr().err
+
+    _serve(monkeypatch, {"latest": "21.0.0-rc.1"})
+    rc = latest.main(["--pinned-file", _pin(tmp_path)])
+    assert rc == 2
+    assert "npm latest ccusage is" in capsys.readouterr().err
+
+
+def test_outdated_is_reported(monkeypatch, tmp_path, capsys):
+    _serve(monkeypatch, {"latest": "20.1.3"})
+    rc = latest.main(["--pinned-file", _pin(tmp_path, "20.0.49\n")])
+    assert rc == 0
+    out = capsys.readouterr().out
+    assert "pinned:  20.0.49" in out
+    assert "latest:  20.1.3" in out
+    assert "status:  outdated" in out
+
+
+def test_current_and_pinned_ahead_are_reported(monkeypatch, tmp_path, capsys):
+    _serve(monkeypatch, {"latest": "20.0.49"})
+    rc = latest.main(["--pinned-file", _pin(tmp_path)])
+    assert rc == 0
+    assert "status:  current" in capsys.readouterr().out
+
+    _serve(monkeypatch, {"latest": "20.0.48"})
+    rc = latest.main(["--pinned-file", _pin(tmp_path)])
+    assert rc == 0
+    assert "status:  pinned-ahead" in capsys.readouterr().out
+
+
+def test_json_mode(monkeypatch, tmp_path, capsys):
+    _serve(monkeypatch, {"latest": "20.1.3"})
+    rc = latest.main(["--pinned-file", _pin(tmp_path), "--json"])
+    assert rc == 0
+    assert json.loads(capsys.readouterr().out) == {
+        "pinned": "20.0.49", "latest": "20.1.3", "status": "outdated"}
+
+
+def test_github_output_appends_step_outputs(monkeypatch, tmp_path):
+    _serve(monkeypatch, {"latest": "20.1.3"})
+    out_file = tmp_path / "github_output"
+    monkeypatch.setenv("GITHUB_OUTPUT", str(out_file))
+    rc = latest.main(["--pinned-file", _pin(tmp_path), "--github-output"])
+    assert rc == 0
+    assert out_file.read_text() == (
+        "pinned=20.0.49\nlatest=20.1.3\nstatus=outdated\n")
+
+
+def test_github_output_without_the_env_var_is_an_error(
+        monkeypatch, tmp_path, capsys):
+    _serve(monkeypatch, {"latest": "20.1.3"})
+    monkeypatch.delenv("GITHUB_OUTPUT", raising=False)
+    rc = latest.main(["--pinned-file", _pin(tmp_path), "--github-output"])
+    assert rc == 2
+    assert "GITHUB_OUTPUT" in capsys.readouterr().err
+
+
+def test_network_failure_fails_after_retries(monkeypatch, tmp_path, capsys):
+    _serve(monkeypatch, [OSError("boom")])
+    rc = latest.main(["--pinned-file", _pin(tmp_path)])
+    assert rc == 2
+    err = capsys.readouterr().err
+    # Every attempt must be visible in the log, not just the final failure.
+    assert "npm fetch attempt 1/3 failed (boom); retrying" in err
+    assert "npm fetch attempt 2/3 failed (boom); retrying" in err
+    assert "unreachable after 3 attempts: boom" in err
+
+
+def test_transient_blip_retries_then_succeeds(monkeypatch, tmp_path, capsys):
+    _serve(monkeypatch, [OSError("transient"), {"latest": "20.1.3"}])
+    rc = latest.main(["--pinned-file", _pin(tmp_path)])
+    assert rc == 0
+    assert "status:  outdated" in capsys.readouterr().out
+
+
+def test_payload_without_latest_tag_is_an_error(monkeypatch, tmp_path, capsys):
+    _serve(monkeypatch, {"next": "21.0.0-rc.1"})
+    rc = latest.main(["--pinned-file", _pin(tmp_path)])
+    assert rc == 2
+    assert "`latest`" in capsys.readouterr().err
+
+
+def test_missing_pin_file_is_an_error(monkeypatch, tmp_path):
+    _serve(monkeypatch, {"latest": "20.1.3"})
+    rc = latest.main(["--pinned-file", str(tmp_path / "absent")])
+    assert rc == 2
```

## Candidate B: final message to the user
```text
Done. Two commits, working tree clean, nothing pushed.

## What was already there vs. what was broken

The repo already had a release-per-bump pipeline: `CCUSAGE_VERSION` is the single pin read by all five consumers (Chocolatey, Homebrew, Nix, both installers), Renovate PRs the bump, and `auto-release.yml` tags the next patch version and calls `release.yml` when it lands. The gap: the bump only moved when a Renovate PR got merged — and the pin had drifted six releases behind (20.0.49 while npm `latest` was 20.1.3).

## Changes

**1. Shipped the latest ccusage** — `CCUSAGE_VERSION` → `20.1.3` (47c0556). Before bumping I verified against a fixture Claude log that 20.1.3 and 20.0.49 emit identical JSON for `claude session --json` and `claude daily --json` (same `sessions`/`daily` keys, row keys, `modelBreakdowns` shape) and that `npx ccusage@20.1.3 --version` runs clean. 52 shim/script tests pass.

**2. New workflow `.github/workflows/check-ccusage.yml`** (b1b0a11) — runs hourly, closes the loop with no human in it:
- Fetches npm's `dist-tags.latest`; if newer than the pin, commits the one-line bump **straight to main** — a bot version bump, the class AGENTS.md explicitly allows without review.
- Then **dispatches `auto-release.yml` itself**: a `GITHUB_TOKEN` push does not trigger other workflows (only `workflow_dispatch` does), so without this the bump would sit unreleased until the next human push.
- **Self-healing**: every pass also re-dispatches auto-release whenever main's pin is newer than the newest release tag's, so a bump that landed but failed to release is retried hourly.
- If branch protection refuses the direct push: rebase + retry, then a PR fallback (with an honest note that GITHUB_TOKEN PRs run no CI — Renovate's parallel PR remains the working route there).
- Injection-hardened (npm version is regex-validated before it's ever interpolated), `set -u`-proof summary writes, hourly cron off the hour, serialized via `concurrency`.

Renovate stays as an independent backstop; whoever lands a bump first wins, the other becomes a no-op.

**3. Docs updated**: `docs/design.md` (Versioning & releases), `docs/setup.md`, `README.md` install intro, `renovate.json` manager description, and an `AGENTS.md` Git-safety note tying the bot bumps to the existing allowance.

## Validation

- YAML parsed for all four workflows; every embedded script passed `bash -n`.
- Decision logic emulated against a scratch git repo across six states: no tags → dispatch; unreleased bump → dispatch (self-heal); tag == main, tag newer than main, and the fallback-PR state → no dispatch (no spurious/downgrade releases); tag without the file → dispatch.
- Read the pin from `origin/main` (not the working tree) in the release check — caught and fixed a bug where the fallback-PR path would have misread the branch's pin and re-released stale main.

When this lands, the first hourly run will find the pin already at 20.1.3 and go quiet until ccusage's next release — which will then produce a token-usage release within the hour, picked up by machines via `choco upgrade` / `brew upgrade` / `nix flake update`.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.github/workflows/check-ccusage.yml b/.github/workflows/check-ccusage.yml
new file mode 100644
index 0000000..b044b4f
--- /dev/null
+++ b/.github/workflows/check-ccusage.yml
@@ -0,0 +1,226 @@
+name: check-ccusage
+
+# Ship every ccusage release without a human in the loop.
+#
+# Renovate alone turned out not to be enough: its PRs wait for a merge, and the
+# pin can drift several releases behind npm's `latest` (it sat on 20.0.49 while
+# 20.1.3 was current). This workflow closes that gap. Hourly it:
+#
+#   1. Fetches the version npm's `latest` dist-tag points at. When it is newer
+#      than the pin in CCUSAGE_VERSION, commits the bump straight to main — a
+#      bot version bump, the one class of change AGENTS.md allows on main
+#      without review.
+#   2. Dispatches auto-release.yml itself, because a push made with
+#      GITHUB_TOKEN does not trigger other workflows (workflow_dispatch is the
+#      documented exception), so the bump would otherwise sit unreleased until
+#      the next human push that touched the file.
+#   3. Independently of the bump: when main's pin is newer than the newest
+#      release tag's, dispatches auto-release anyway. That retries a release
+#      whose bump landed but whose tag/release failed, every hour, until it
+#      lands.
+#
+# Renovate (renovate.json) stays as an independent backstop: its npm custom
+# manager opens the same bump PR, and a merged Renovate PR triggers
+# auto-release.yml through the normal push event. Whoever lands the bump
+# first wins; the other becomes a no-op, and auto-release's own idempotence
+# (skip when HEAD is already tagged, next-patch versioning) absorbs the rest.
+#
+# Degraded mode: if the direct push is refused (branch protection), the bump
+# falls back to a PR. PRs created with GITHUB_TOKEN do not run CI on
+# themselves, so that PR cannot auto-merge — it waits for a human, and
+# Renovate's parallel PR (which does run CI normally) is the likelier route.
+# The hourly loop re-tries the direct push first every run, so the fallback
+# only ever opens once per pending version.
+
+on:
+  schedule:
+    # Hourly, off the hour to keep clear of the top-of-hour cron stampede.
+    - cron: "23 * * * *"
+  workflow_dispatch:
+
+permissions:
+  contents: write        # push the version-bump commit to main
+  actions: write         # dispatch auto-release.yml
+  pull-requests: write   # fallback PR when the direct push is refused
+
+concurrency:
+  group: check-ccusage
+  cancel-in-progress: false
+
+jobs:
+  check:
+    runs-on: arc-runner-public
+    timeout-minutes: 10
+    steps:
+      - uses: actions/checkout@v7
+        with:
+          # Full history: the released-ness check below reads CCUSAGE_VERSION
+          # out of the newest v* tag.
+          fetch-depth: 0
+
+      # The scheduled event pins whatever commit was newest when the run was
+      # queued; re-sync onto origin/main so the comparison and the push see
+      # the current branch.
+      - name: Reconcile with origin/main
+        run: |
+          set -euo pipefail
+          git fetch origin main
+          git reset --hard origin/main
+
+      - name: Compare pinned ccusage with npm latest
+        id: check
+        run: |
+          set -euo pipefail
+          pinned="$(tr -d '\n' < CCUSAGE_VERSION)"
+          latest="$(curl -fsSL --retry 3 --retry-delay 5 \
+            https://registry.npmjs.org/ccusage/latest \
+            | python3 -c 'import json, sys; print(json.load(sys.stdin)["version"])')"
+          # Only ever act on a plain x.y.z: anything else from the registry
+          # must abort, not be interpolated into git/curl commands below.
+          if ! echo "$latest" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$'; then
+            echo "::error::npm dist-tags.latest for ccusage is '$latest', not x.y.z"
+            exit 1
+          fi
+          verdict="$(python3 -c '
+          import sys
+          def vt(v):
+              try:
+                  return tuple(int(p) for p in v.split("."))
+              except ValueError:
+                  return (-1,)  # unparseable pin counts as older: bump to recover
+          print("bump" if vt(sys.argv[2]) > vt(sys.argv[1]) else "same")
+          ' "$pinned" "$latest")"
+          echo "pinned=$pinned latest=$latest verdict=$verdict"
+          {
+            echo "## ccusage pin check"
+            echo "- pinned on main: \`$pinned\`"
+            echo "- npm latest: \`$latest\`"
+            echo "- verdict: $verdict"
+          } >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
+          echo "latest=$latest" >> "$GITHUB_OUTPUT"
+          if [ "$verdict" = bump ]; then
+            echo "bump=true" >> "$GITHUB_OUTPUT"
+          else
+            echo "bump=false" >> "$GITHUB_OUTPUT"
+          fi
+
+      - name: Commit the bump
+        if: steps.check.outputs.bump == 'true'
+        env:
+          LATEST: ${{ steps.check.outputs.latest }}
+        run: |
+          set -euo pipefail
+          echo "$LATEST" > CCUSAGE_VERSION
+          git config user.name  "github-actions[bot]"
+          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
+          git add CCUSAGE_VERSION
+          git commit -m "chore(deps): update dependency ccusage to v$LATEST"
+
+      - name: Push the bump to main
+        id: push
+        if: steps.check.outputs.bump == 'true'
+        run: |
+          set -euo pipefail
+          if git push origin HEAD:main; then
+            echo "pushed=true" >> "$GITHUB_OUTPUT"
+            exit 0
+          fi
+          # Refused (main moved under us, or the push is not allowed).
+          # Rebase the one-line bump and retry once; anything still failing
+          # falls through to the PR fallback.
+          git fetch origin main
+          if git rebase origin/main; then
+            if git push origin HEAD:main; then
+              echo "pushed=true" >> "$GITHUB_OUTPUT"
+              exit 0
+            fi
+          else
+            git rebase --abort
+          fi
+          echo "pushed=false" >> "$GITHUB_OUTPUT"
+
+      - name: Install gh CLI (fallback only)
+        if: steps.check.outputs.bump == 'true' && steps.push.outputs.pushed != 'true'
+        # The ARC runner image ships without the GitHub CLI.
+        run: |
+          set -euo pipefail
+          if command -v gh >/dev/null 2>&1; then exit 0; fi
+          GH_VERSION="2.103.3"
+          curl --proto '=https' --tlsv1.2 -fsSL -o /tmp/gh.tar.gz \
+            "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_amd64.tar.gz"
+          tar -xzf /tmp/gh.tar.gz -C /tmp
+          mkdir -p "$HOME/.local/bin"
+          mv "/tmp/gh_${GH_VERSION}_linux_amd64/bin/gh" "$HOME/.local/bin/gh"
+          echo "$HOME/.local/bin" >> "$GITHUB_PATH"
+
+      - name: Open a PR when the direct push was refused
+        if: steps.check.outputs.bump == 'true' && steps.push.outputs.pushed != 'true'
+        env:
+          GH_TOKEN: ${{ github.token }}
+          LATEST: ${{ steps.check.outputs.latest }}
+        run: |
+          set -euo pipefail
+          branch="chore/ccusage-$LATEST"
+          git fetch origin main
+          # Re-do the bump on top of current main: the earlier commit may sit
+          # on a stale base (the rebase in the push step aborted on conflict).
+          git checkout -B "$branch" origin/main
+          echo "$LATEST" > CCUSAGE_VERSION
+          git config user.name  "github-actions[bot]"
+          git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
+          git add CCUSAGE_VERSION
+          git commit -m "chore(deps): update dependency ccusage to v$LATEST"
+          git push -f origin "$branch"
+          if gh pr create --repo "$GITHUB_REPOSITORY" \
+               --head "$branch" --base main \
+               --title "chore(deps): update dependency ccusage to v$LATEST" \
+               --body "Hourly ccusage check found npm \`latest\` at v$LATEST and could not push the bump to main directly (branch protection). This PR was created with GITHUB_TOKEN, so CI does not run on it: merge by hand, or wait for Renovate's parallel bump PR, which runs CI normally and triggers auto-release on merge." \
+               2>/dev/null || gh pr view --repo "$GITHUB_REPOSITORY" "$branch" >/dev/null 2>&1; then
+            echo "PR for ccusage v$LATEST is open: https://github.com/$GITHUB_REPOSITORY/pull/$(gh pr view --repo "$GITHUB_REPOSITORY" "$branch" --json number --jq .number)"
+          else
+            echo "::warning::could not open or find a PR for ccusage v$LATEST"
+          fi
+
+      # Runs on every successful pass, bump or not: releases whatever main
+      # holds when the newest tag does not already ship it. This is what makes
+      # the loop self-healing — a bump that landed but whose release failed is
+      # retried here every hour. When Renovate's merge triggered auto-release
+      # normally, the tag's pin already matches main's and this is a no-op.
+      - name: Ensure main's pin is released
+        env:
+          GITHUB_TOKEN: ${{ github.token }}
+        run: |
+          set -euo pipefail
+          # Read main's pin from origin/main, never the working tree: after the
+          # fallback PR the tree sits on the fallback branch, which already
+          # holds the new pin that main does not have yet.
+          main_pin="$(git show origin/main:CCUSAGE_VERSION | tr -d '\n')"
+          newest="$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -1)"
+          released_pin=""
+          if [ -n "$newest" ]; then
+            released_pin="$(git show "$newest:CCUSAGE_VERSION" 2>/dev/null | tr -d '\n' || true)"
+          fi
+          state="$(python3 -c '
+          import sys
+          def vt(v):
+              try:
+                  return tuple(int(p) for p in v.split("."))
+              except ValueError:
+                  return (-1,)  # a missing/unparseable tag pin counts as old
+          # "behind" = main holds a pin newer than the newest release ships:
+          # an unreleased bump, dispatch. Equal or older needs no release here.
+          print("behind" if vt(sys.argv[2]) > vt(sys.argv[1]) else "current")
+          ' "${released_pin:-}" "$main_pin")"
+          if [ "$state" = current ]; then
+            echo "newest tag ${newest:-<none>} already ships ccusage $main_pin or newer — nothing to release"
+            echo "- release state: newest tag \`${newest:-none}\` ships ccusage \`${released_pin:-nothing}\`, main ships \`$main_pin\` → nothing to release" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
+            exit 0
+          fi
+          echo "main ships ccusage $main_pin but newest tag ${newest:-<none>} ships '${released_pin:-nothing}' — dispatching auto-release"
+          echo "- release state: main ships ccusage \`$main_pin\`, newest tag \`${newest:-none}\` ships \`${released_pin:-nothing}\` → dispatched auto-release" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
+          curl -fsSL --retry 5 --retry-delay 10 \
+            -X POST \
+            -H "Accept: application/vnd.github+json" \
+            -H "Authorization: Bearer $GITHUB_TOKEN" \
+            "$GITHUB_API_URL/repos/$GITHUB_REPOSITORY/actions/workflows/auto-release.yml/dispatches" \
+            -d '{"ref":"main"}'
diff --git a/AGENTS.md b/AGENTS.md
index 528eb08..cd4f747 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -89,7 +89,10 @@ When in doubt, ask before adding a new top-level directory.
 
 Same posture as `flux-home`: never push directly to `main`, always open a PR.
 Bot/maintenance commits to `main` are allowed only for the initial scaffold
-and version bumps; everything else goes through review.
+and version bumps; everything else goes through review. The automation relies
+on exactly that allowance: `.github/workflows/check-ccusage.yml` commits the
+one-line `CCUSAGE_VERSION` bump to main (with a PR fallback), and
+`auto-release.yml` pushes release tags.
 
 ## Testing
 
diff --git a/CCUSAGE_VERSION b/CCUSAGE_VERSION
index 169053b..42ee6ac 100644
--- a/CCUSAGE_VERSION
+++ b/CCUSAGE_VERSION
@@ -1 +1 @@
-20.0.49
+20.1.3
diff --git a/README.md b/README.md
index 7b3c07b..d1f1aea 100644
--- a/README.md
+++ b/README.md
@@ -7,7 +7,11 @@ spend across every machine in one dashboard.
 
 ## Install
 
-Each channel installs the shim and pins `ccusage`. Pick your platform:
+Each channel installs the shim and pins `ccusage`. New ccusage releases are
+picked up automatically — an hourly workflow bumps the pin and cuts the next
+`token-usage` release — so upgrading your package manager (`choco upgrade
+token-usage`, `brew upgrade`, `nix flake update`) always brings the current
+ccusage. Pick your platform:
 
 **Windows (Chocolatey)** — also registers the hourly Scheduled Task:
 
diff --git a/docs/design.md b/docs/design.md
index 7c7fdb1..aced987 100644
--- a/docs/design.md
+++ b/docs/design.md
@@ -70,8 +70,26 @@ half-empty observation per day per source.
 ## Versioning & releases
 
 `CCUSAGE_VERSION` at the repo root is the single source of truth for the pinned
-upstream ccusage version. Renovate opens a PR when a new ccusage is published.
-Once that PR is merged, `.github/workflows/auto-release.yml` pushes the next patch tag
-and runs `release.yml`, which builds the tarball, publishes the Chocolatey feed,
-and opens the Homebrew formula PR. Other changes are still released by pushing a
-`v*` tag by hand.
+upstream ccusage version; every channel (Chocolatey, Homebrew, Nix, both
+installers) installs exactly that version. The goal is that a ccusage release
+produces a token-usage release within the hour, with no human in the loop:
+
+- `.github/workflows/check-ccusage.yml` (primary) runs hourly. It fetches the
+  version npm's `latest` dist-tag points at and, when newer than the pin,
+  commits the bump straight to main — a bot version bump, the one class of
+  change AGENTS.md allows on main without review. Because a GITHUB_TOKEN push
+  does not trigger other workflows, it then dispatches
+  `.github/workflows/auto-release.yml` itself. The same pass re-dispatches
+  auto-release whenever main's pin is newer than the newest release tag's, so
+  a bump that landed but never got released is retried hourly until it lands.
+  If branch protection refuses the direct push, the bump falls back to a PR
+  (which cannot run CI on itself — see the workflow's degraded-mode note).
+- Renovate (renovate.json) is the independent backstop: its npm custom manager
+  opens the same bump PR, and a merged Renovate PR triggers auto-release.yml
+  through the normal push event. Whoever lands the bump first wins; the other
+  becomes a no-op.
+
+Once a bump lands on main by either route, `.github/workflows/auto-release.yml`
+pushes the next patch tag and runs `release.yml`, which builds the tarball,
+publishes the Chocolatey feed, and opens the Homebrew formula PR. Other changes
+are still released by pushing a `v*` tag by hand.
diff --git a/docs/setup.md b/docs/setup.md
index 4c18684..e0e43d7 100644
--- a/docs/setup.md
+++ b/docs/setup.md
@@ -8,7 +8,11 @@ a `.env` and start the timer.
 ## Install
 
 All channels pin the same upstream ccusage via `CCUSAGE_VERSION` at the repo
-root (Renovate bumps it; merging the bump cuts the next release).
+root. The pin is kept current automatically: an hourly workflow
+(`check-ccusage.yml`) bumps it to npm's `latest` and cuts the next token-usage
+release the moment a new ccusage ships, so an upgrade through your package
+manager (`choco upgrade token-usage`, `brew upgrade`, `nix flake update`)
+always delivers the current ccusage.
 
 ### Chocolatey (Windows)
 
diff --git a/renovate.json b/renovate.json
index 7632139..0fe96d5 100644
--- a/renovate.json
+++ b/renovate.json
@@ -5,7 +5,7 @@
   ],
   "customManagers": [
     {
-      "description": "Bump the upstream ccusage npm version pinned in CCUSAGE_VERSION. The same file is read by installers/windows/install.ps1, installers/ubuntu/install.sh, the Chocolatey package, the Homebrew formula and the Nix flake — one PR per upstream release fans out to all five.",
+      "description": "Bump the upstream ccusage npm version pinned in CCUSAGE_VERSION. The same file is read by installers/windows/install.ps1, installers/ubuntu/install.sh, the Chocolatey package, the Homebrew formula and the Nix flake — one PR per upstream release fans out to all five. Note: the hourly check-ccusage.yml workflow usually lands the same bump on main directly; this manager is the independent backstop.",
       "customType": "regex",
       "managerFilePatterns": [
         "/^CCUSAGE_VERSION$/"
```
