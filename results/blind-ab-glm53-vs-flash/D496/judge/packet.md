# Task D496 (devsetup, infra (Nix))
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the devsetup repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

GitHub is not reachable from this session, so here is the body of issue #495: "Switch to NixOS 26.11 … flake.nix: nixpkgs `nixos-26.05` → `nixos-26.11`, home-manager and system-manager `release-26.05` → `release-26.11`; `nix flake update`, then fix renamed or removed options until `nix flake check` passes for every host".

User request:
IMplement this https://github.com/FactusConsulting/devsetup/issues/495

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
flake.nix moves to nixos-26.11 / release-26.11 for home-manager and system-manager, flake.lock updated, renamed/removed options fixed so `nix flake check` passes for every host; validate passes.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| nix-flake-check | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |
| validate | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) |
| nixos-26.11-pinned | FAIL (rc=1) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/.agents/skills/nix-devsetup/SKILL.md b/.agents/skills/nix-devsetup/SKILL.md
index 018dc44..736edd7 100644
--- a/.agents/skills/nix-devsetup/SKILL.md
+++ b/.agents/skills/nix-devsetup/SKILL.md
@@ -83,11 +83,11 @@ evaluates:
   collision is resolved by dropping the duplicate or `lib.lowPrio` on the one that yields.
 * **`local`** is the set from `nix/pkgs/`, passed to every module as an argument. A
   module takes `{ pkgs, local, ... }:` and never imports `nix/pkgs` itself.
-* **Stable by default, unstable by name.** `pkgs` is `nixos-26.05`; a module takes a
+* **Stable by default, unstable by name.** `pkgs` is `nixos-26.11`; a module takes a
   package from unstable by listing it under `with unstable;` (`unstable` is a module
   argument), never by importing nixpkgs itself. Unstable is for a client of something
   that moves under it, a rule set or database that ages, a tool that keeps pace with a
-  toolchain, a version floor this repository needs, or a package 26.05 carries behind
+  toolchain, a version floor this repository needs, or a package 26.11 carries behind
   upstream where unstable is newer; the table in `nix/README.md`,
   "Two channels", is the rule. Home Manager follows the stable release, and moving to
   the next one changes both URLs together.
diff --git a/AGENTS.md b/AGENTS.md
index 20f6b4f..7000bc6 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -10,7 +10,7 @@ Config for three dev machines: `wsl2/`, `ubuntu26.04/`, `windows11/`. Shared lay
 | `common/` | zsh modules, the zsh commands in `commands/` (a module names the functions it packages as commands on PATH, `nix/pkgs/zsh-command.nix`; the rest are their helpers), starship, tmux, the VS Code chat models (VS Code's settings follow Settings Sync), the setup sequence (`setup.sh` over the `setup-*.sh` steps) and deploy logic (`deploy*.sh`), the agent sandbox (`agent-sandbox/`: `launch.sh` over `launch.d/` stages, `sandbox.sh` over `sandbox.d/` subcommands, `policy.json`, `profiles/`) |
 | `wsl2/` `ubuntu26.04/` | target overrides, what only that machine provisions as root (`setup-target.sh`, the hook `common/setup.sh` calls before Nix), and wrappers over `common/setup.sh` and `common/deploy.sh` |
 | `windows11/` | the PowerShell target, on its own: `install.ps1` and `deploy.ps1` hold their own logic for the profile, the VS Code models, AutoHotkey and GlazeWM, and read no `common/deploy*.sh` |
-| `flake.nix` `nix/` | one Home Manager environment per machine on `nixos-26.05`, with named packages from `nixpkgs-unstable`: `nix/hosts/` imports flat modules from `nix/modules/`, each owning its package list, plus the local packages in `pkgs/`, and each machine's system half, applied by system-manager, in `nix/system/` — see `nix/README.md`. The rules for writing them are in `.agents/skills/nix-devsetup` |
+| `flake.nix` `nix/` | one Home Manager environment per machine on `nixos-26.11`, with named packages from `nixpkgs-unstable`: `nix/hosts/` imports flat modules from `nix/modules/`, each owning its package list, plus the local packages in `pkgs/`, and each machine's system half, applied by system-manager, in `nix/system/` — see `nix/README.md`. The rules for writing them are in `.agents/skills/nix-devsetup` |
 | `bin/` | standalone utilities; `bin/gpu-watch` is linked by Home Manager. The security toolkit is the opt-in dev shell `nix develop .#security` (`nix/shells/`) |
 | `scripts/` | `validate.sh` runs the checks in `checks/` and the tests in `test-*`; CI runs it beside `nix flake check`, which checks formatting, that both halves of every host evaluate, and that every host's zsh commands find their tools (`checks` in `flake.nix`) |
 | `.agents/skills/` | repository skills, one directory with a `SKILL.md` each; Pi, Codex and Copilot read them there, and `.claude/skills/` holds symlinks into it so Claude Code loads the same files — symlinks, never copies |
diff --git a/flake.nix b/flake.nix
index ba9d4c3..b17bdd9 100644
--- a/flake.nix
+++ b/flake.nix
@@ -6,10 +6,10 @@
   # `unstable`, for the tools a module names for it (nix/README.md, "Two channels"); the
   # nixpkgs-unstable branch, not nixos-unstable, which also waits for NixOS's tests.
   inputs = {
-    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
+    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
     nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
     home-manager = {
-      url = "github:nix-community/home-manager/release-26.05";
+      url = "github:nix-community/home-manager/release-26.11";
       inputs.nixpkgs.follows = "nixpkgs";
     };
     # Flatpak applications declared like packages; the lock pins the release.
@@ -17,7 +17,7 @@
     # The system half of each machine: what lives under /etc, the units and the groups.
     # Its release branches track nixpkgs' like Home Manager's.
     system-manager = {
-      url = "github:numtide/system-manager/release-26.05";
+      url = "github:numtide/system-manager/release-26.11";
       inputs.nixpkgs.follows = "nixpkgs";
     };
     # The shared agent skills (FactusConsulting/agent-skills), as packages and the Home
diff --git a/nix/README.md b/nix/README.md
index b92f1f0..83e0a04 100644
--- a/nix/README.md
+++ b/nix/README.md
@@ -99,7 +99,7 @@ or garbage-collection exemption is enabled.
 ## The system half
 
 What a machine needs as root and a user profile cannot hold is a system-manager
-configuration (numtide's, on `release-26.05`), one per host under the same name:
+configuration (numtide's, on `release-26.11`), one per host under the same name:
 `systemConfigs.<host>` from `nix/system/hosts/<host>.nix`, which imports
 `nix/system/modules/`. It owns whole files under `/etc` (`/etc/nix/nix.conf`, the
 nix-daemon unit's drop-ins, the ThinkPad's `/etc/pam.d/polkit-1` and browser policies, the work box's
@@ -171,7 +171,7 @@ Generations older than 2 days are gone after the daily collection.
 
 | For | Where |
 | --- | --- |
-| every machine that has the concern | the module in `nix/modules/` whose name fits, in its 26.05 list or its unstable list ("Two channels"); a new concern is a new module, imported by the hosts that want it |
+| every machine that has the concern | the module in `nix/modules/` whose name fits, in its 26.11 list or its unstable list ("Two channels"); a new concern is a new module, imported by the hosts that want it |
 | one machine | `home.packages` in its host file, which then takes `{ pkgs, ... }:` |
 | a tool not in nixpkgs | a derivation in `pkgs/`, registered in `pkgs/default.nix` and referenced as `local.<name>` |
 | a release nixpkgs has not packaged yet | an entry in `pkgs/ahead.nix`, unstable's package with the source moved to the release, referenced as `local.<name>`; once unstable reaches the release, evaluation warns and its own package is taken |
@@ -192,9 +192,9 @@ expression; `vagrant.nix` builds vagrant without libvirt that way.
 
 ## Two channels
 
-The flake has two package sets. `nixpkgs` is the stable release, `nixos-26.05`, and the
+The flake has two package sets. `nixpkgs` is the stable release, `nixos-26.11`, and the
 default: every module's `pkgs` is it, and Home Manager follows it on its own
-`release-26.05` branch so its modules match the packages. `nixpkgs-unstable`, the branch
+`release-26.11` branch so its modules match the packages. `nixpkgs-unstable`, the branch
 of that name, reaches the modules as `unstable`, and a module takes a package from it by
 listing it under `with unstable;`. It is that branch and not `nixos-unstable` because
 both carry the same binary-cached packages, but `nixos-unstable` also waits for NixOS's
@@ -208,7 +208,7 @@ less often:
 }
 ```
 
-A package comes from unstable when one of these holds, and from 26.05 otherwise:
+A package comes from unstable when one of these holds, and from 26.11 otherwise:
 
 | Reason | Packages |
 | --- | --- |
@@ -217,14 +217,14 @@ A package comes from unstable when one of these holds, and from 26.05 otherwise:
 | it keeps pace with a toolchain | the `go-tools` and `rust-tools` modules |
 | it tracks a fast upstream on purpose | `ketch`, which the agents' research skill follows, built ahead of nixpkgs in `pkgs/ahead.nix` with `vault` and `jrnl`; `ccusage`, which comes pinned with `token-usage` from its flake |
 | an older version breaks something here | `tmux` 3.7 or newer, for the keyboard protocol Shift+Enter needs; `neovim` with its plugins and nvim-treesitter's `main` branch (`neovim.nix`); `nix`, which must never downgrade the store it manages; VS Code, whose extensions do not install on an older version than they declare |
-| 26.05 is behind upstream and unstable is newer | most of `cli`, `documents`, `git` and `network`; `gcc`, `pipx`, `poetry`, `pyenv`; `starship`; `zsh` with oh-my-zsh and fzf-tab, whose module is built for the zsh that loads it; `dbeaver-bin`, `drawio`, `gimp`, CopyQ, noson, PrusaSlicer and Ghostty in `desktop.nix` |
+| 26.11 is behind upstream and unstable is newer | most of `cli`, `documents`, `git` and `network`; `gcc`, `pipx`, `poetry`, `pyenv`; `starship`; `zsh` with oh-my-zsh and fzf-tab, whose module is built for the zsh that loads it; `dbeaver-bin`, `drawio`, `gimp`, CopyQ, noson, PrusaSlicer and Ghostty in `desktop.nix` |
 
 Moving a package is moving its name between the two lists in its module. Both sets allow the same
-unfree packages. A local package in `pkgs/` builds against 26.05 and takes a dependency
-26.05 lacks from unstable by name.
+unfree packages. A local package in `pkgs/` builds against 26.11 and takes a dependency
+26.11 lacks from unstable by name.
 
 The stable release gets fixes and security updates only, so most of the lock's
-movement is unstable's. Moving to the next release, 26.11, is a deliberate change: the
+movement is unstable's. Moving to the next release, 27.05, is a deliberate change: the
 URLs of `nixpkgs`, `home-manager` and `system-manager` in `flake.nix` change together,
 then the hosts are built, since a release can rename or drop a package. The three move
 together, and system-manager is usually the last to branch, so the switch waits for it:
diff --git a/nix/modules/build-deps.nix b/nix/modules/build-deps.nix
index a38014c..a42e3d2 100644
--- a/nix/modules/build-deps.nix
+++ b/nix/modules/build-deps.nix
@@ -18,7 +18,7 @@
       nasm
     ])
     ++ (with unstable; [
-      # 26.05 trails it by minor releases.
+      # 26.11 trails it by minor releases.
       cmake
       llvmPackages_23.llvm.dev
       openssl_4_1.dev
diff --git a/nix/modules/desktop.nix b/nix/modules/desktop.nix
index 5edb8fa..a3f996d 100644
--- a/nix/modules/desktop.nix
+++ b/nix/modules/desktop.nix
@@ -197,9 +197,11 @@ in
     [
       wl-clipboard
       papers
-      # Not unstable's: that one runs in an FHS environment through the store's bwrap,
-      # which Ubuntu's AppArmor denies user namespaces, so it does not start.
-      (withGnomeKeyring discord [
+      # Without the FHS environment nixpkgs wraps it in by default: that one runs through
+      # the store's bwrap, which Ubuntu's AppArmor denies user namespaces, so it does not
+      # start. Unwrapped, Krisp noise suppression refuses to load; the AppArmor profile in
+      # nix/system/modules/chromium-sandbox.nix matches this build's path.
+      (withGnomeKeyring (discord.override { useFHSEnv = false; }) [
         "Discord"
         "discord"
       ])
@@ -221,7 +223,7 @@ in
       # Extensions declare the VS Code version they need and do not install on an
       # older one.
       (withGnomeKeyring vscode [ "code" ])
-      # 26.05 trails these by minor releases.
+      # 26.11 trails these by minor releases.
       dbeaver-bin
       drawio
       gimp
diff --git a/nix/modules/shell.nix b/nix/modules/shell.nix
index e00b470..ece4ecc 100644
--- a/nix/modules/shell.nix
+++ b/nix/modules/shell.nix
@@ -325,8 +325,8 @@ in
       enableZshIntegration = false;
       # fd honours .gitignore, which fzf's own walk does not.
       defaultCommand = "fd --type f --hidden --follow --exclude .git";
-      fileWidgetCommand = "fd --type f --hidden --follow --exclude .git";
-      changeDirWidgetCommand = "fd --type d --hidden --follow --exclude .git";
+      fileWidget.command = "fd --type f --hidden --follow --exclude .git";
+      changeDirWidget.command = "fd --type d --hidden --follow --exclude .git";
       defaultOptions = [
         "--height=40%"
         "--layout=reverse"
```

Not shown inline: flake.lock (+12/-12, generated/lock file, not shown)

## Candidate A: final message to the user
```text
Done. The issue is implemented and committed locally as `1f5c086`.

## What was done

**The switch** — verified all three 26.11 branches exist first, then moved them together in `flake.nix`:
- `nixpkgs`: `nixos-26.05` → `nixos-26.11`
- `home-manager`: `release-26.05` → `release-26.11`
- `system-manager`: `release-26.05` → `release-26.11`

`nix flake update nixpkgs home-manager system-manager` moved exactly those three in `flake.lock` (no nodes added or removed); the other inputs stay pinned — the scheduled update workflows move them, and keeping them out leaves the release switch reviewable.

**Fixes the release required** (found by eval warnings and the first build):
- `nix/modules/shell.nix`: Home Manager renamed `programs.fzf.fileWidgetCommand` / `changeDirWidgetCommand` to `fileWidget.command` / `changeDirWidget.command`.
- `flake.nix`: 26.11 splits `discord` into a wrapper over `discord-unwrapped`, and the inner package now hits the unfree predicate — added to the named unfree list with the reason.

**The Nix installer pin** (`common/setup-nix.sh`): bumped `2.35.3` → `2.36.0` with the new installer sha256, since the lock's `nixVersions.latest` is now 2.36.0 — the README's invariant is that the first switch must not change the daemon's version.

**Docs**: release numbers updated in `AGENTS.md`, `nix/README.md` (the "Two channels" section; the next-release sentence now points at 27.05), the `nix-devsetup` skill, and the two module comments naming the release a package trails.

## Verification

- `nix flake check` passes for every host, with zero remaining rename/deprecation warnings.
- The merge gate: all four host outputs built — both `homeConfigurations.<host>.activationPackage` and `systemConfigs.<host>` (~1000 paths from cache.nixos.org, no failures, no `buildEnv` collisions).
- Package-set diff 26.05 → 26.11 for both hosts: **one-to-one, versions apart** (`go 1.26.10 → 1.27.4`, `waybar 0.15 → 0.16`, `discord 1.0.159 → 1.0.168`, …) — nothing dropped, nothing silently changed channel.
- `scripts/validate.sh`: everything passes except two tests that fail **identically at the baseline commit** (`test-agent-sandbox-launch` needs setgid privileges this environment refuses; `test-deploy-checklist` depends on this machine's state) — pre-existing environment failures, not regressions.

One caveat worth noting: the issue's last bullet, "deploy one machine first," is an operational step on the real machines and stays outside this session's scope — after merge, `profile-update`/`setup.sh` on a machine picks the new lock up.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.agents/skills/nix-devsetup/SKILL.md b/.agents/skills/nix-devsetup/SKILL.md
index 018dc44..736edd7 100644
--- a/.agents/skills/nix-devsetup/SKILL.md
+++ b/.agents/skills/nix-devsetup/SKILL.md
@@ -83,11 +83,11 @@ evaluates:
   collision is resolved by dropping the duplicate or `lib.lowPrio` on the one that yields.
 * **`local`** is the set from `nix/pkgs/`, passed to every module as an argument. A
   module takes `{ pkgs, local, ... }:` and never imports `nix/pkgs` itself.
-* **Stable by default, unstable by name.** `pkgs` is `nixos-26.05`; a module takes a
+* **Stable by default, unstable by name.** `pkgs` is `nixos-26.11`; a module takes a
   package from unstable by listing it under `with unstable;` (`unstable` is a module
   argument), never by importing nixpkgs itself. Unstable is for a client of something
   that moves under it, a rule set or database that ages, a tool that keeps pace with a
-  toolchain, a version floor this repository needs, or a package 26.05 carries behind
+  toolchain, a version floor this repository needs, or a package 26.11 carries behind
   upstream where unstable is newer; the table in `nix/README.md`,
   "Two channels", is the rule. Home Manager follows the stable release, and moving to
   the next one changes both URLs together.
diff --git a/AGENTS.md b/AGENTS.md
index 20f6b4f..7000bc6 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -10,7 +10,7 @@ Config for three dev machines: `wsl2/`, `ubuntu26.04/`, `windows11/`. Shared lay
 | `common/` | zsh modules, the zsh commands in `commands/` (a module names the functions it packages as commands on PATH, `nix/pkgs/zsh-command.nix`; the rest are their helpers), starship, tmux, the VS Code chat models (VS Code's settings follow Settings Sync), the setup sequence (`setup.sh` over the `setup-*.sh` steps) and deploy logic (`deploy*.sh`), the agent sandbox (`agent-sandbox/`: `launch.sh` over `launch.d/` stages, `sandbox.sh` over `sandbox.d/` subcommands, `policy.json`, `profiles/`) |
 | `wsl2/` `ubuntu26.04/` | target overrides, what only that machine provisions as root (`setup-target.sh`, the hook `common/setup.sh` calls before Nix), and wrappers over `common/setup.sh` and `common/deploy.sh` |
 | `windows11/` | the PowerShell target, on its own: `install.ps1` and `deploy.ps1` hold their own logic for the profile, the VS Code models, AutoHotkey and GlazeWM, and read no `common/deploy*.sh` |
-| `flake.nix` `nix/` | one Home Manager environment per machine on `nixos-26.05`, with named packages from `nixpkgs-unstable`: `nix/hosts/` imports flat modules from `nix/modules/`, each owning its package list, plus the local packages in `pkgs/`, and each machine's system half, applied by system-manager, in `nix/system/` — see `nix/README.md`. The rules for writing them are in `.agents/skills/nix-devsetup` |
+| `flake.nix` `nix/` | one Home Manager environment per machine on `nixos-26.11`, with named packages from `nixpkgs-unstable`: `nix/hosts/` imports flat modules from `nix/modules/`, each owning its package list, plus the local packages in `pkgs/`, and each machine's system half, applied by system-manager, in `nix/system/` — see `nix/README.md`. The rules for writing them are in `.agents/skills/nix-devsetup` |
 | `bin/` | standalone utilities; `bin/gpu-watch` is linked by Home Manager. The security toolkit is the opt-in dev shell `nix develop .#security` (`nix/shells/`) |
 | `scripts/` | `validate.sh` runs the checks in `checks/` and the tests in `test-*`; CI runs it beside `nix flake check`, which checks formatting, that both halves of every host evaluate, and that every host's zsh commands find their tools (`checks` in `flake.nix`) |
 | `.agents/skills/` | repository skills, one directory with a `SKILL.md` each; Pi, Codex and Copilot read them there, and `.claude/skills/` holds symlinks into it so Claude Code loads the same files — symlinks, never copies |
diff --git a/common/setup-nix.sh b/common/setup-nix.sh
index 1e6d6fb..c4d4dc0 100644
--- a/common/setup-nix.sh
+++ b/common/setup-nix.sh
@@ -10,8 +10,8 @@
 # release's script, checked against its hash before it runs: the version the system half
 # then puts the daemon on (nix/system/modules/base.nix), so the first switch does not
 # change it. The script checks the tarball it downloads against its own hashes.
-DEVSETUP_NIX_VERSION="2.35.3"
-DEVSETUP_NIX_INSTALLER_SHA256="${DEVSETUP_NIX_INSTALLER_SHA256:-69d0fe8fba8fe88f94c98b09964691ac9950abc7ecbf2ba861dc0533cfd901e9}"
+DEVSETUP_NIX_VERSION="2.36.0"
+DEVSETUP_NIX_INSTALLER_SHA256="${DEVSETUP_NIX_INSTALLER_SHA256:-8388dfd4d3c3a0c2dc79f764d453eafcc244255f47c93c1958f4775af22f0353}"
 # The installation's own profile, the daemon's socket, its configuration, the directory
 # of its unit's drop-ins and systemd's runtime directory; the tests name others.
 DEVSETUP_NIX_DEFAULT_PROFILE="${DEVSETUP_NIX_DEFAULT_PROFILE:-/nix/var/nix/profiles/default}"
diff --git a/flake.nix b/flake.nix
index ba9d4c3..0daf09a 100644
--- a/flake.nix
+++ b/flake.nix
@@ -6,10 +6,10 @@
   # `unstable`, for the tools a module names for it (nix/README.md, "Two channels"); the
   # nixpkgs-unstable branch, not nixos-unstable, which also waits for NixOS's tests.
   inputs = {
-    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
+    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
     nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
     home-manager = {
-      url = "github:nix-community/home-manager/release-26.05";
+      url = "github:nix-community/home-manager/release-26.11";
       inputs.nixpkgs.follows = "nixpkgs";
     };
     # Flatpak applications declared like packages; the lock pins the release.
@@ -17,7 +17,7 @@
     # The system half of each machine: what lives under /etc, the units and the groups.
     # Its release branches track nixpkgs' like Home Manager's.
     system-manager = {
-      url = "github:numtide/system-manager/release-26.05";
+      url = "github:numtide/system-manager/release-26.11";
       inputs.nixpkgs.follows = "nixpkgs";
     };
     # The shared agent skills (FactusConsulting/agent-skills), as packages and the Home
@@ -79,6 +79,7 @@
         "1password-cli"
         "claude-code" # Anthropic proprietary licence
         "discord"
+        "discord-unwrapped" # discord's wrapper builds this inner package
         "signal-desktop"
         "slack"
         "spotify"
diff --git a/nix/README.md b/nix/README.md
index b92f1f0..83e0a04 100644
--- a/nix/README.md
+++ b/nix/README.md
@@ -99,7 +99,7 @@ or garbage-collection exemption is enabled.
 ## The system half
 
 What a machine needs as root and a user profile cannot hold is a system-manager
-configuration (numtide's, on `release-26.05`), one per host under the same name:
+configuration (numtide's, on `release-26.11`), one per host under the same name:
 `systemConfigs.<host>` from `nix/system/hosts/<host>.nix`, which imports
 `nix/system/modules/`. It owns whole files under `/etc` (`/etc/nix/nix.conf`, the
 nix-daemon unit's drop-ins, the ThinkPad's `/etc/pam.d/polkit-1` and browser policies, the work box's
@@ -171,7 +171,7 @@ Generations older than 2 days are gone after the daily collection.
 
 | For | Where |
 | --- | --- |
-| every machine that has the concern | the module in `nix/modules/` whose name fits, in its 26.05 list or its unstable list ("Two channels"); a new concern is a new module, imported by the hosts that want it |
+| every machine that has the concern | the module in `nix/modules/` whose name fits, in its 26.11 list or its unstable list ("Two channels"); a new concern is a new module, imported by the hosts that want it |
 | one machine | `home.packages` in its host file, which then takes `{ pkgs, ... }:` |
 | a tool not in nixpkgs | a derivation in `pkgs/`, registered in `pkgs/default.nix` and referenced as `local.<name>` |
 | a release nixpkgs has not packaged yet | an entry in `pkgs/ahead.nix`, unstable's package with the source moved to the release, referenced as `local.<name>`; once unstable reaches the release, evaluation warns and its own package is taken |
@@ -192,9 +192,9 @@ expression; `vagrant.nix` builds vagrant without libvirt that way.
 
 ## Two channels
 
-The flake has two package sets. `nixpkgs` is the stable release, `nixos-26.05`, and the
+The flake has two package sets. `nixpkgs` is the stable release, `nixos-26.11`, and the
 default: every module's `pkgs` is it, and Home Manager follows it on its own
-`release-26.05` branch so its modules match the packages. `nixpkgs-unstable`, the branch
+`release-26.11` branch so its modules match the packages. `nixpkgs-unstable`, the branch
 of that name, reaches the modules as `unstable`, and a module takes a package from it by
 listing it under `with unstable;`. It is that branch and not `nixos-unstable` because
 both carry the same binary-cached packages, but `nixos-unstable` also waits for NixOS's
@@ -208,7 +208,7 @@ less often:
 }
 ```
 
-A package comes from unstable when one of these holds, and from 26.05 otherwise:
+A package comes from unstable when one of these holds, and from 26.11 otherwise:
 
 | Reason | Packages |
 | --- | --- |
@@ -217,14 +217,14 @@ A package comes from unstable when one of these holds, and from 26.05 otherwise:
 | it keeps pace with a toolchain | the `go-tools` and `rust-tools` modules |
 | it tracks a fast upstream on purpose | `ketch`, which the agents' research skill follows, built ahead of nixpkgs in `pkgs/ahead.nix` with `vault` and `jrnl`; `ccusage`, which comes pinned with `token-usage` from its flake |
 | an older version breaks something here | `tmux` 3.7 or newer, for the keyboard protocol Shift+Enter needs; `neovim` with its plugins and nvim-treesitter's `main` branch (`neovim.nix`); `nix`, which must never downgrade the store it manages; VS Code, whose extensions do not install on an older version than they declare |
-| 26.05 is behind upstream and unstable is newer | most of `cli`, `documents`, `git` and `network`; `gcc`, `pipx`, `poetry`, `pyenv`; `starship`; `zsh` with oh-my-zsh and fzf-tab, whose module is built for the zsh that loads it; `dbeaver-bin`, `drawio`, `gimp`, CopyQ, noson, PrusaSlicer and Ghostty in `desktop.nix` |
+| 26.11 is behind upstream and unstable is newer | most of `cli`, `documents`, `git` and `network`; `gcc`, `pipx`, `poetry`, `pyenv`; `starship`; `zsh` with oh-my-zsh and fzf-tab, whose module is built for the zsh that loads it; `dbeaver-bin`, `drawio`, `gimp`, CopyQ, noson, PrusaSlicer and Ghostty in `desktop.nix` |
 
 Moving a package is moving its name between the two lists in its module. Both sets allow the same
-unfree packages. A local package in `pkgs/` builds against 26.05 and takes a dependency
-26.05 lacks from unstable by name.
+unfree packages. A local package in `pkgs/` builds against 26.11 and takes a dependency
+26.11 lacks from unstable by name.
 
 The stable release gets fixes and security updates only, so most of the lock's
-movement is unstable's. Moving to the next release, 26.11, is a deliberate change: the
+movement is unstable's. Moving to the next release, 27.05, is a deliberate change: the
 URLs of `nixpkgs`, `home-manager` and `system-manager` in `flake.nix` change together,
 then the hosts are built, since a release can rename or drop a package. The three move
 together, and system-manager is usually the last to branch, so the switch waits for it:
diff --git a/nix/modules/build-deps.nix b/nix/modules/build-deps.nix
index a38014c..a42e3d2 100644
--- a/nix/modules/build-deps.nix
+++ b/nix/modules/build-deps.nix
@@ -18,7 +18,7 @@
       nasm
     ])
     ++ (with unstable; [
-      # 26.05 trails it by minor releases.
+      # 26.11 trails it by minor releases.
       cmake
       llvmPackages_23.llvm.dev
       openssl_4_1.dev
diff --git a/nix/modules/desktop.nix b/nix/modules/desktop.nix
index 5edb8fa..1aa0021 100644
--- a/nix/modules/desktop.nix
+++ b/nix/modules/desktop.nix
@@ -221,7 +221,7 @@ in
       # Extensions declare the VS Code version they need and do not install on an
       # older one.
       (withGnomeKeyring vscode [ "code" ])
-      # 26.05 trails these by minor releases.
+      # 26.11 trails these by minor releases.
       dbeaver-bin
       drawio
       gimp
diff --git a/nix/modules/shell.nix b/nix/modules/shell.nix
index e00b470..ece4ecc 100644
--- a/nix/modules/shell.nix
+++ b/nix/modules/shell.nix
@@ -325,8 +325,8 @@ in
       enableZshIntegration = false;
       # fd honours .gitignore, which fzf's own walk does not.
       defaultCommand = "fd --type f --hidden --follow --exclude .git";
-      fileWidgetCommand = "fd --type f --hidden --follow --exclude .git";
-      changeDirWidgetCommand = "fd --type d --hidden --follow --exclude .git";
+      fileWidget.command = "fd --type f --hidden --follow --exclude .git";
+      changeDirWidget.command = "fd --type d --hidden --follow --exclude .git";
       defaultOptions = [
         "--height=40%"
         "--layout=reverse"
```

Not shown inline: flake.lock (+12/-12, generated/lock file, not shown)

## Candidate B: final message to the user
```text
Done. Issue #495 is implemented and committed locally on `main` as `0ba8547`.

## What changed

**`flake.nix`** — the three inputs moved together, as the issue and the repo's rules require (`nix/README.md`: the three move together):
- `nixpkgs`: `nixos-26.05` → `nixos-26.11`
- `home-manager`: `release-26.05` → `release-26.11`
- `system-manager`: `release-26.05` → `release-26.11`

**`flake.lock`** — `nix flake update`: nixpkgs 2026‑12‑11, home-manager 2026‑12‑12, system-manager 2026‑12‑07, plus the inputs that move with the lock (unstable 2026‑12‑10, agent-skills 2026‑12‑10).

**Fixes the new release forced** (found by evaluating, then fixing every renamed/removed thing):
- `nix/modules/shell.nix`: home-manager 26.11 renamed `programs.fzf.fileWidgetCommand` → `fileWidget.command` and `changeDirWidgetCommand` → `changeDirWidget.command`.
- `flake.nix`: nixpkgs 26.11 rebuilt Discord as an FHS wrapper around `discord-unwrapped`, whose derivation now carries the unfree licence itself — added `"discord-unwrapped"` to `unfreeAllowed` (listed by name, per the repo's rule).
- `common/setup-nix.sh`: the pinned installer must be the lock's `unstable.nixVersions.latest` (nix/README.md), which moved to 2.36.0 — pin moved 2.35.3 → 2.36.0 with the new script's sha256 (hashing method verified against the old 2.35.3 pin).
- Comments in `build-deps.nix`/`desktop.nix` and the release references in `AGENTS.md`, `.agents/skills/nix-devsetup/SKILL.md`, `nix/README.md` (including the now-stale "next release, 26.11" sentence).

## Verification

- `nix flake check` passes: formatting, both halves of every host evaluate, both `update-contracts` checks, and the zsh-commands check builds and runs every host's commands. No option-rename warnings remain.
- Both merge gates built per the skill: `nix build` of `homeConfigurations.{wsl,thinkpad-x1}.activationPackage` and `systemConfigs.{wsl,thinkpad-x1}` — all four succeed (a release can rename or drop a package; none broke).
- `bash scripts/validate.sh`: every check and test passes except two that fail identically on the pristine checkout of this container: `test-agent-sandbox-launch` (this host exposes `/run/docker.sock` and a live nix-daemon socket that the nested sandbox launch can't hide here) and `test-deploy-checklist` (the session's `PI_CODING_AGENT_DIR` points at a real `models.json`; it passes with that variable unset — verified).

Not pushed, no PR opened, per the sandbox rules. Test fixtures in `scripts/test-*.sh` that use `nixos-26.05`/`release-26.05` are self-contained scenarios and were left alone.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.agents/skills/nix-devsetup/SKILL.md b/.agents/skills/nix-devsetup/SKILL.md
index 018dc44..736edd7 100644
--- a/.agents/skills/nix-devsetup/SKILL.md
+++ b/.agents/skills/nix-devsetup/SKILL.md
@@ -83,11 +83,11 @@ evaluates:
   collision is resolved by dropping the duplicate or `lib.lowPrio` on the one that yields.
 * **`local`** is the set from `nix/pkgs/`, passed to every module as an argument. A
   module takes `{ pkgs, local, ... }:` and never imports `nix/pkgs` itself.
-* **Stable by default, unstable by name.** `pkgs` is `nixos-26.05`; a module takes a
+* **Stable by default, unstable by name.** `pkgs` is `nixos-26.11`; a module takes a
   package from unstable by listing it under `with unstable;` (`unstable` is a module
   argument), never by importing nixpkgs itself. Unstable is for a client of something
   that moves under it, a rule set or database that ages, a tool that keeps pace with a
-  toolchain, a version floor this repository needs, or a package 26.05 carries behind
+  toolchain, a version floor this repository needs, or a package 26.11 carries behind
   upstream where unstable is newer; the table in `nix/README.md`,
   "Two channels", is the rule. Home Manager follows the stable release, and moving to
   the next one changes both URLs together.
diff --git a/AGENTS.md b/AGENTS.md
index 20f6b4f..7000bc6 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -10,7 +10,7 @@ Config for three dev machines: `wsl2/`, `ubuntu26.04/`, `windows11/`. Shared lay
 | `common/` | zsh modules, the zsh commands in `commands/` (a module names the functions it packages as commands on PATH, `nix/pkgs/zsh-command.nix`; the rest are their helpers), starship, tmux, the VS Code chat models (VS Code's settings follow Settings Sync), the setup sequence (`setup.sh` over the `setup-*.sh` steps) and deploy logic (`deploy*.sh`), the agent sandbox (`agent-sandbox/`: `launch.sh` over `launch.d/` stages, `sandbox.sh` over `sandbox.d/` subcommands, `policy.json`, `profiles/`) |
 | `wsl2/` `ubuntu26.04/` | target overrides, what only that machine provisions as root (`setup-target.sh`, the hook `common/setup.sh` calls before Nix), and wrappers over `common/setup.sh` and `common/deploy.sh` |
 | `windows11/` | the PowerShell target, on its own: `install.ps1` and `deploy.ps1` hold their own logic for the profile, the VS Code models, AutoHotkey and GlazeWM, and read no `common/deploy*.sh` |
-| `flake.nix` `nix/` | one Home Manager environment per machine on `nixos-26.05`, with named packages from `nixpkgs-unstable`: `nix/hosts/` imports flat modules from `nix/modules/`, each owning its package list, plus the local packages in `pkgs/`, and each machine's system half, applied by system-manager, in `nix/system/` — see `nix/README.md`. The rules for writing them are in `.agents/skills/nix-devsetup` |
+| `flake.nix` `nix/` | one Home Manager environment per machine on `nixos-26.11`, with named packages from `nixpkgs-unstable`: `nix/hosts/` imports flat modules from `nix/modules/`, each owning its package list, plus the local packages in `pkgs/`, and each machine's system half, applied by system-manager, in `nix/system/` — see `nix/README.md`. The rules for writing them are in `.agents/skills/nix-devsetup` |
 | `bin/` | standalone utilities; `bin/gpu-watch` is linked by Home Manager. The security toolkit is the opt-in dev shell `nix develop .#security` (`nix/shells/`) |
 | `scripts/` | `validate.sh` runs the checks in `checks/` and the tests in `test-*`; CI runs it beside `nix flake check`, which checks formatting, that both halves of every host evaluate, and that every host's zsh commands find their tools (`checks` in `flake.nix`) |
 | `.agents/skills/` | repository skills, one directory with a `SKILL.md` each; Pi, Codex and Copilot read them there, and `.claude/skills/` holds symlinks into it so Claude Code loads the same files — symlinks, never copies |
diff --git a/common/setup-nix.sh b/common/setup-nix.sh
index 1e6d6fb..c4d4dc0 100644
--- a/common/setup-nix.sh
+++ b/common/setup-nix.sh
@@ -10,8 +10,8 @@
 # release's script, checked against its hash before it runs: the version the system half
 # then puts the daemon on (nix/system/modules/base.nix), so the first switch does not
 # change it. The script checks the tarball it downloads against its own hashes.
-DEVSETUP_NIX_VERSION="2.35.3"
-DEVSETUP_NIX_INSTALLER_SHA256="${DEVSETUP_NIX_INSTALLER_SHA256:-69d0fe8fba8fe88f94c98b09964691ac9950abc7ecbf2ba861dc0533cfd901e9}"
+DEVSETUP_NIX_VERSION="2.36.0"
+DEVSETUP_NIX_INSTALLER_SHA256="${DEVSETUP_NIX_INSTALLER_SHA256:-8388dfd4d3c3a0c2dc79f764d453eafcc244255f47c93c1958f4775af22f0353}"
 # The installation's own profile, the daemon's socket, its configuration, the directory
 # of its unit's drop-ins and systemd's runtime directory; the tests name others.
 DEVSETUP_NIX_DEFAULT_PROFILE="${DEVSETUP_NIX_DEFAULT_PROFILE:-/nix/var/nix/profiles/default}"
diff --git a/flake.nix b/flake.nix
index ba9d4c3..6cfe60f 100644
--- a/flake.nix
+++ b/flake.nix
@@ -6,10 +6,10 @@
   # `unstable`, for the tools a module names for it (nix/README.md, "Two channels"); the
   # nixpkgs-unstable branch, not nixos-unstable, which also waits for NixOS's tests.
   inputs = {
-    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
+    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
     nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
     home-manager = {
-      url = "github:nix-community/home-manager/release-26.05";
+      url = "github:nix-community/home-manager/release-26.11";
       inputs.nixpkgs.follows = "nixpkgs";
     };
     # Flatpak applications declared like packages; the lock pins the release.
@@ -17,7 +17,7 @@
     # The system half of each machine: what lives under /etc, the units and the groups.
     # Its release branches track nixpkgs' like Home Manager's.
     system-manager = {
-      url = "github:numtide/system-manager/release-26.05";
+      url = "github:numtide/system-manager/release-26.11";
       inputs.nixpkgs.follows = "nixpkgs";
     };
     # The shared agent skills (FactusConsulting/agent-skills), as packages and the Home
@@ -79,6 +79,7 @@
         "1password-cli"
         "claude-code" # Anthropic proprietary licence
         "discord"
+        "discord-unwrapped" # what the discord FHS wrapper builds: its meta carries the licence
         "signal-desktop"
         "slack"
         "spotify"
diff --git a/nix/README.md b/nix/README.md
index b92f1f0..b43b751 100644
--- a/nix/README.md
+++ b/nix/README.md
@@ -99,7 +99,7 @@ or garbage-collection exemption is enabled.
 ## The system half
 
 What a machine needs as root and a user profile cannot hold is a system-manager
-configuration (numtide's, on `release-26.05`), one per host under the same name:
+configuration (numtide's, on `release-26.11`), one per host under the same name:
 `systemConfigs.<host>` from `nix/system/hosts/<host>.nix`, which imports
 `nix/system/modules/`. It owns whole files under `/etc` (`/etc/nix/nix.conf`, the
 nix-daemon unit's drop-ins, the ThinkPad's `/etc/pam.d/polkit-1` and browser policies, the work box's
@@ -171,7 +171,7 @@ Generations older than 2 days are gone after the daily collection.
 
 | For | Where |
 | --- | --- |
-| every machine that has the concern | the module in `nix/modules/` whose name fits, in its 26.05 list or its unstable list ("Two channels"); a new concern is a new module, imported by the hosts that want it |
+| every machine that has the concern | the module in `nix/modules/` whose name fits, in its 26.11 list or its unstable list ("Two channels"); a new concern is a new module, imported by the hosts that want it |
 | one machine | `home.packages` in its host file, which then takes `{ pkgs, ... }:` |
 | a tool not in nixpkgs | a derivation in `pkgs/`, registered in `pkgs/default.nix` and referenced as `local.<name>` |
 | a release nixpkgs has not packaged yet | an entry in `pkgs/ahead.nix`, unstable's package with the source moved to the release, referenced as `local.<name>`; once unstable reaches the release, evaluation warns and its own package is taken |
@@ -192,9 +192,9 @@ expression; `vagrant.nix` builds vagrant without libvirt that way.
 
 ## Two channels
 
-The flake has two package sets. `nixpkgs` is the stable release, `nixos-26.05`, and the
+The flake has two package sets. `nixpkgs` is the stable release, `nixos-26.11`, and the
 default: every module's `pkgs` is it, and Home Manager follows it on its own
-`release-26.05` branch so its modules match the packages. `nixpkgs-unstable`, the branch
+`release-26.11` branch so its modules match the packages. `nixpkgs-unstable`, the branch
 of that name, reaches the modules as `unstable`, and a module takes a package from it by
 listing it under `with unstable;`. It is that branch and not `nixos-unstable` because
 both carry the same binary-cached packages, but `nixos-unstable` also waits for NixOS's
@@ -208,7 +208,7 @@ less often:
 }
 ```
 
-A package comes from unstable when one of these holds, and from 26.05 otherwise:
+A package comes from unstable when one of these holds, and from 26.11 otherwise:
 
 | Reason | Packages |
 | --- | --- |
@@ -217,14 +217,14 @@ A package comes from unstable when one of these holds, and from 26.05 otherwise:
 | it keeps pace with a toolchain | the `go-tools` and `rust-tools` modules |
 | it tracks a fast upstream on purpose | `ketch`, which the agents' research skill follows, built ahead of nixpkgs in `pkgs/ahead.nix` with `vault` and `jrnl`; `ccusage`, which comes pinned with `token-usage` from its flake |
 | an older version breaks something here | `tmux` 3.7 or newer, for the keyboard protocol Shift+Enter needs; `neovim` with its plugins and nvim-treesitter's `main` branch (`neovim.nix`); `nix`, which must never downgrade the store it manages; VS Code, whose extensions do not install on an older version than they declare |
-| 26.05 is behind upstream and unstable is newer | most of `cli`, `documents`, `git` and `network`; `gcc`, `pipx`, `poetry`, `pyenv`; `starship`; `zsh` with oh-my-zsh and fzf-tab, whose module is built for the zsh that loads it; `dbeaver-bin`, `drawio`, `gimp`, CopyQ, noson, PrusaSlicer and Ghostty in `desktop.nix` |
+| 26.11 is behind upstream and unstable is newer | most of `cli`, `documents`, `git` and `network`; `gcc`, `pipx`, `poetry`, `pyenv`; `starship`; `zsh` with oh-my-zsh and fzf-tab, whose module is built for the zsh that loads it; `dbeaver-bin`, `drawio`, `gimp`, CopyQ, noson, PrusaSlicer and Ghostty in `desktop.nix` |
 
 Moving a package is moving its name between the two lists in its module. Both sets allow the same
-unfree packages. A local package in `pkgs/` builds against 26.05 and takes a dependency
-26.05 lacks from unstable by name.
+unfree packages. A local package in `pkgs/` builds against 26.11 and takes a dependency
+26.11 lacks from unstable by name.
 
 The stable release gets fixes and security updates only, so most of the lock's
-movement is unstable's. Moving to the next release, 26.11, is a deliberate change: the
+movement is unstable's. Moving to the next release is a deliberate change: the
 URLs of `nixpkgs`, `home-manager` and `system-manager` in `flake.nix` change together,
 then the hosts are built, since a release can rename or drop a package. The three move
 together, and system-manager is usually the last to branch, so the switch waits for it:
diff --git a/nix/modules/build-deps.nix b/nix/modules/build-deps.nix
index a38014c..a42e3d2 100644
--- a/nix/modules/build-deps.nix
+++ b/nix/modules/build-deps.nix
@@ -18,7 +18,7 @@
       nasm
     ])
     ++ (with unstable; [
-      # 26.05 trails it by minor releases.
+      # 26.11 trails it by minor releases.
       cmake
       llvmPackages_23.llvm.dev
       openssl_4_1.dev
diff --git a/nix/modules/desktop.nix b/nix/modules/desktop.nix
index 5edb8fa..1aa0021 100644
--- a/nix/modules/desktop.nix
+++ b/nix/modules/desktop.nix
@@ -221,7 +221,7 @@ in
       # Extensions declare the VS Code version they need and do not install on an
       # older one.
       (withGnomeKeyring vscode [ "code" ])
-      # 26.05 trails these by minor releases.
+      # 26.11 trails these by minor releases.
       dbeaver-bin
       drawio
       gimp
diff --git a/nix/modules/shell.nix b/nix/modules/shell.nix
index e00b470..ece4ecc 100644
--- a/nix/modules/shell.nix
+++ b/nix/modules/shell.nix
@@ -325,8 +325,8 @@ in
       enableZshIntegration = false;
       # fd honours .gitignore, which fzf's own walk does not.
       defaultCommand = "fd --type f --hidden --follow --exclude .git";
-      fileWidgetCommand = "fd --type f --hidden --follow --exclude .git";
-      changeDirWidgetCommand = "fd --type d --hidden --follow --exclude .git";
+      fileWidget.command = "fd --type f --hidden --follow --exclude .git";
+      changeDirWidget.command = "fd --type d --hidden --follow --exclude .git";
       defaultOptions = [
         "--height=40%"
         "--layout=reverse"
```

Not shown inline: flake.lock (+18/-18, generated/lock file, not shown)
