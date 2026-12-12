# Task D303 (devsetup, refactor)
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the devsetup repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

Later in the same conversation the user added: "But isnt opencode installed using nix?"

User request:
I want to cut out opencode from our sandbox setup, our update agents and everywhere else where we are choosing to support open code.

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
opencode is removed from the sandbox setup, update-agents (zsh and PowerShell), agent CLI setup, completion, the Nix install, tests and docs; `scripts/validate.sh` passes; `rg -i opencode` finds nothing (the accepted change left no occurrences).

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| validate | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) |
| rg-opencode | FAIL (24 matching files) | PASS (0 matching files) | PASS (0 matching files) | PASS (0 matching files) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/AGENTS.md b/AGENTS.md
index eac0294..97ffe41 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -61,8 +61,8 @@ silently writes to a keyfile backend GNOME never reads — and `gsettings get` t
 confirms its own write. Call `/usr/bin/gsettings` by absolute path and verify with
 `dconf read`. The same class of problem is why Bubblewrap and socat come from apt and
 never from a Nix module: the sandbox and its AppArmor profile use `/usr/bin` by
-absolute path, and a profile copy would be the one every other caller finds. Codex,
-OpenCode and Pi are npm packages installed with the profile's npm into
+absolute path, and a profile copy would be the one every other caller finds. Codex
+and Pi are npm packages installed with the profile's npm into
 `~/.local/share/npm`, since the profile's own prefix is the read-only store.
 
 **Home Manager writes GNOME's settings on every switch** (`nix/modules/gnome.nix`). A
diff --git a/CHEATSHEET.md b/CHEATSHEET.md
index 900d2a1..75ffd86 100644
--- a/CHEATSHEET.md
+++ b/CHEATSHEET.md
@@ -11,7 +11,7 @@ own sheet: [windows11/CHEATSHEET.md](windows11/CHEATSHEET.md).
 | `profile-update` (`update-profile`) | deploy `main` of the flake (`nix run …#deploy`), list the version changes, reload the shell |
 | `profile-update --latest` | update nixpkgs on `main` now (CI validates and merges), then deploy |
 | `profile-update log` | every deploy's version changes, dependencies included |
-| `update-agents` (`agents-update`) | update Claude Code, omp, Codex, OpenCode, Pi and the Pi packages |
+| `update-agents` (`agents-update`) | update Claude Code, omp, Codex, Pi and the Pi packages |
 | `sandbox`, `sb` | run, inspect and open up the agent sandbox; `sandbox` alone prints the usage |
 | `sb <harness>` | the harness inside the sandbox: workspace, host network minus the LAN; the harness by name runs unsandboxed |
 | `sb status [-C <dir>]` · `sb doctor` · `sb net` | the plan from a directory · boundary, harness startup, profiles · requested, installed, live |
diff --git a/TODO.md b/TODO.md
index 13f16eb..a8b67fa 100644
--- a/TODO.md
+++ b/TODO.md
@@ -6,7 +6,7 @@ a change follows are in `.agents/skills/nix-devsetup/SKILL.md`.
 
 ## The agent CLIs from Nix
 
-All four are packaged in `nixpkgs-unstable` (`claude-code`, `codex`, `opencode`,
+All three are packaged in `nixpkgs-unstable` (`claude-code`, `codex`,
 `pi-coding-agent`), so they could come from `unstable` and move with the
 `flake.lock` update; the lag is nixpkgs' update cadence, days rather than hours.
 `claude-code` is unfree and goes into `unfreeAllowed`. That removes
diff --git a/USAGE.md b/USAGE.md
index 714c4d1..067dd07 100644
--- a/USAGE.md
+++ b/USAGE.md
@@ -160,7 +160,7 @@ before the session starts, `setx DEVSETUP_RUNTIME_REPO <path>` and then a new Po
 because `profile.d/31-profile-update.ps1` reads it while the profile loads.
 
 The agent CLIs are updated separately, on Linux: `update-agents` (also `agents-update`)
-updates Claude Code, omp, Codex, OpenCode, Pi and the Pi packages, refreshes the sandbox
+updates Claude Code, omp, Codex, Pi and the Pi packages, refreshes the sandbox
 runtime, and runs `sandbox doctor`. It prints the toolchain it is about to use first —
 which `node` and `npm`, the global prefix, and the path of each CLI. New shells nudge
 after seven days; `DEVSETUP_AGENT_UPDATE_NUDGE_DAYS=0` in `~/.zshrc.local` turns that
@@ -170,8 +170,8 @@ seven days (`DEVSETUP_AGENT_UPDATE_NUDGE_DAYS=0` as an environment variable turn
 off). A `pi` function in `profile.d/33-agent-update.ps1` starts Pi like the Nix wrapper.
 On Linux ketch is a Nix package and moves with the lock, through `profile-update`.
 
-`update-agents` is the supported path. Inside the sandbox `claude update`, `codex update`,
-`opencode upgrade` and `pi update` are refused with that instruction, because the tool
+`update-agents` is the supported path. Inside the sandbox `claude update`, `codex update`
+and `pi update` are refused with that instruction, because the tool
 prefix is mounted read-only there, rather than left to fail inside npm. Run it from a
 terminal on the host: from a sandboxed session it refuses for the same reason.
 
@@ -183,7 +183,7 @@ terminal on the host: from a sandboxed session it refuses for the same reason.
 
 ## The agent CLIs
 
-On Linux, `claude`, `codex`, `omp`, `pi` and `opencode` run as they are when started by
+On Linux, `claude`, `codex`, `omp` and `pi` run as they are when started by
 name. `sandbox <harness>` (`sb <harness>`) starts one inside a Bubblewrap boundary: the
 agent sees the directory it was started in, its own state, and the tool runtimes. The
 rest of the machine, every credential store included, does not exist inside, and the
@@ -404,7 +404,7 @@ nothing else, so this is the list a reinstall has to deal with — and the one
 | `~/.config/agent-mounts/` | copies the sandbox mounts, rewritten at every setup and sync | disposable |
 | `~/.pi/agent/models.json`, `mcp.json` | Pi's providers with their keys, and its MCP servers; omp reads the same providers through `~/.omp/agent/models.yml`, a link deploy makes | back up, or start from the baseline deploy puts there and put the keys in |
 | `~/.config/ketch/` | ketch's backends, keys and tag index | back up, or set again |
-| `~/.claude` and `~/.claude.json`, `~/.codex`, `~/.omp`, `~/.pi/agent`, `~/.config/opencode` and `~/.local/share/opencode` and `~/.local/state/opencode` | harness sessions and credentials — the `state` lists in `policy.json`, which is the authority; `CLAUDE_CONFIG_DIR`, `CODEX_HOME`, `PI_CODING_AGENT_DIR` and `OPENCODE_CONFIG` move them | log in again, or back up to keep the history |
+| `~/.claude` and `~/.claude.json`, `~/.codex`, `~/.omp`, `~/.pi/agent` | harness sessions and credentials — the `state` lists in `policy.json`, which is the authority; `CLAUDE_CONFIG_DIR`, `CODEX_HOME` and `PI_CODING_AGENT_DIR` move them | log in again, or back up to keep the history |
 | `~/.config/token-usage/.env` | the Langfuse keys | back up, or fetch them again |
 | `~/.cache/devsetup/` | the update check's result and timestamps | disposable |
 
diff --git a/common/agent-sandbox/README.md b/common/agent-sandbox/README.md
index 88dda70..fa01311 100644
--- a/common/agent-sandbox/README.md
+++ b/common/agent-sandbox/README.md
@@ -1,11 +1,11 @@
 # Agent sandbox
 
-On Linux and WSL2, `sandbox <harness>` starts `claude`, `codex`, `omp`, `pi`, or `opencode`
+On Linux and WSL2, `sandbox <harness>` starts `claude`, `codex`, `omp` or `pi`
 inside a Bubblewrap boundary; started by name they run as they are. That boundary is the
 contract, and the harnesses' own sandboxes are switched off inside it. Native Windows is
 out of scope.
 
-The design is three pieces, not one: Bubblewrap around the five Linux CLI process trees,
+The design is three pieces, not one: Bubblewrap around the four Linux CLI process trees,
 nftables for the LAN filter, and — separately — VS Code's own Copilot terminal sandbox.
 
 Home Manager installs `policy.json` and `profiles/` under `~/.config/devsetup/agent-sandbox`;
@@ -27,7 +27,7 @@ that filter.
 
 ```mermaid
 flowchart LR
-    T["Your terminal"] --> SB["sandbox · sb<br/>claude · codex · omp · pi · opencode"]
+    T["Your terminal"] --> SB["sandbox · sb<br/>claude · codex · omp · pi"]
     SB --> PLAN["launch plan<br/>mounts · environment · network position<br/>computed by explain and status too"]
     PLAN --> BW["Bubblewrap<br/>the harness and every process it starts"]
     BW -. "traffic leaves under a group" .-> NFT["nftables<br/>LAN filter, kill switch"]
@@ -69,7 +69,6 @@ Not "the settings file" — the entry per harness, and why it differs:
 | `codex` | `~/.codex` | nothing. Codex's sandbox choice arrives on the command line, so its `config.toml` stays writable — and that file can name MCP server commands, so a sandboxed session can leave something a later one runs |
 | `omp` | `~/.omp` | `~/.omp/agent/extensions`, `hooks` and `tools` — code it loads — and Pi's `models.json`, which omp's `models.yml` links to: the providers and keys, and nothing else of Pi's state; `config.yml` and the plugins stay writable, as Pi's settings and packages do. A named profile (`--profile`) keeps its code under `~/.omp/profiles/`, which stays writable. `PI_CODING_AGENT_DIR` is never passed: omp reads Pi's variable as its own agent directory |
 | `pi` | `~/.pi/agent` | `~/.pi/agent/extensions` — the extension directory, not the settings file: extensions are code, settings are not |
-| `opencode` | `~/.config/opencode`, `~/.local/share/opencode`, `~/.local/state/opencode` | `~/.config/opencode/opencode.json` and `opencode.jsonc`, and whatever `OPENCODE_CONFIG` names |
 
 A `readonly` entry is only mounted when the file already exists: on a fresh machine, or
 after a harness's configuration root moves, the first session can create it and only the
@@ -83,7 +82,7 @@ extension directories that are not on the read-only list above, which Pi's `exte
 is and the others are not. The boundary limits what a session can reach, not what it can
 leave behind for the next one. devsetup never changes whether a harness asks
 before it acts — but where those settings share a file the boundary mounts read-only, as
-Claude's `settings.json` and OpenCode's `opencode.json`/`.jsonc` do, a sandboxed session
+Claude's `settings.json` does, a sandboxed session
 cannot change them either. The harness started by name, outside the sandbox, is where
 those are changed.
 
diff --git a/common/agent-sandbox/REFERENCE.md b/common/agent-sandbox/REFERENCE.md
index 1e8a5ea..70024a0 100644
--- a/common/agent-sandbox/REFERENCE.md
+++ b/common/agent-sandbox/REFERENCE.md
@@ -42,7 +42,7 @@ is not a mode: it is the harness started by name.
 "off" is the harness's `args` in `policy.json`, prepended to each sandboxed launch: Claude
 gets `--settings '{"sandbox":{"enabled":false}}'`, which outranks its user settings, and
 Codex `--sandbox danger-full-access` unless the caller passed a sandbox choice of its own.
-Pi, omp and OpenCode have no sandbox to switch off. No harness configuration file is
+Pi and omp have no sandbox to switch off. No harness configuration file is
 edited, so the harness started by name keeps its own sandbox setting.
 
 ## Launcher
@@ -143,8 +143,8 @@ with mode 700, a JSON file containing `{}`, a TOML file empty. `status` and `exp
 create nothing and list those paths instead. `protected` lists the credential stores no mount root may touch; a
 malformed entry refuses every launch. A path may start
 with `${VAR:-default}`, which takes the variable's value when it is set and the default
-otherwise; an empty result skips the entry. That is how `CLAUDE_CONFIG_DIR`, `CODEX_HOME`,
-`PI_CODING_AGENT_DIR`, and `OPENCODE_CONFIG` select the mounted state. `network.private` are the ranges the filtered groups are refused —
+otherwise; an empty result skips the entry. That is how `CLAUDE_CONFIG_DIR`, `CODEX_HOME`
+and `PI_CODING_AGENT_DIR` select the mounted state. `network.private` are the ranges the filtered groups are refused —
 the default group and a profile's own; `agent-sandbox-hostnet` is rendered with no rules
 at all, because `hostnet` asks for the host's network. `network.internal` are the hosts
 every filtered group may still reach. Both are rendered into the LAN filter, and a name in
@@ -201,7 +201,7 @@ commands and is writable; so is any plugin or extension directory the list does
 name — Pi's `extensions` and omp's `extensions`, `hooks` and `tools` are on it, the other harnesses have no such entry. The boundary limits
 what a session reaches, not what it leaves for the next one. devsetup changes no approval setting; whether a
 sandboxed session can change one depends on whether it shares a file with something on
-the read-only list, which it does for Claude and OpenCode and does not for Codex, omp and Pi.
+the read-only list, which it does for Claude and does not for Codex, omp and Pi.
 
 **Workspace masking is by file name, at launch.** `maskInWorkspace` names are bound over
 with `/dev/null` in one pass before the harness starts, so a hardlink under another name,
diff --git a/common/agent-sandbox/completion.zsh b/common/agent-sandbox/completion.zsh
index 30afb0a..dce18b8 100644
--- a/common/agent-sandbox/completion.zsh
+++ b/common/agent-sandbox/completion.zsh
@@ -5,7 +5,7 @@
 # profiles Home Manager links.
 local profiles_dir="${XDG_CONFIG_HOME:-$HOME/.config}/devsetup/agent-sandbox/profiles"
 local -a harnesses modifiers commands profiles
-harnesses=(claude codex omp pi opencode)
+harnesses=(claude codex omp pi)
 modifiers=(offline hostnet profile)
 commands=(
   'status:what each agent can reach from this directory'
@@ -45,7 +45,7 @@ while (( i < CURRENT )); do
     profile)
       if (( CURRENT == i + 1 )); then _describe 'profile' profiles; return; fi
       (( i += 2 )) ;;
-    claude|codex|omp|pi|opencode) _default; return ;;
+    claude|codex|omp|pi) _default; return ;;
     *) return ;;
   esac
 done
diff --git a/common/agent-sandbox/launch.d/00-preflight.sh b/common/agent-sandbox/launch.d/00-preflight.sh
index 4ab72a8..393d745 100644
--- a/common/agent-sandbox/launch.d/00-preflight.sh
+++ b/common/agent-sandbox/launch.d/00-preflight.sh
@@ -9,7 +9,7 @@
 # The harness comes from sandbox.sh's --harness; mode, profile and explain through the
 # environment. explain is 0 (run), 1 (text) or json.
 launch_preflight() {
-    [[ "${1:-}" == --harness && $# -ge 2 ]] || die 'expected --harness <claude|codex|omp|pi|opencode>'
+    [[ "${1:-}" == --harness && $# -ge 2 ]] || die 'expected --harness <claude|codex|omp|pi>'
     harness="$2"
     shift 2
     forward_args=("$@")
@@ -43,7 +43,7 @@ launch_preflight() {
 launch_refuse_host_maintenance() {
     local replaces_cli=0 arg
     case "$harness:${forward_args[0]:-}" in
-        claude:update|claude:install|codex:update|opencode:upgrade) replaces_cli=1 ;;
+        claude:update|claude:install|codex:update) replaces_cli=1 ;;
         omp:update)
             replaces_cli=1
             for arg in "${forward_args[@]:1}"; do
diff --git a/common/agent-sandbox/policy.json b/common/agent-sandbox/policy.json
index 267c5c1..018e458 100644
--- a/common/agent-sandbox/policy.json
+++ b/common/agent-sandbox/policy.json
@@ -156,28 +156,6 @@
       ],
       "env": [],
       "auth": "~/.omp/agent/agent.db"
-    },
-    "opencode": {
-      "binary": [
-        "~/.local/share/npm/bin/opencode"
-      ],
-      "state": [
-        "~/.config/opencode",
-        "~/.local/share/opencode",
-        "~/.local/state/opencode",
-        "${OPENCODE_CONFIG:-}"
-      ],
-      "readonly": [
-        "~/.config/opencode/opencode.json",
-        "~/.config/opencode/opencode.jsonc",
-        "${OPENCODE_CONFIG:-}"
-      ],
-      "env": [
-        "OPENCODE_CONFIG",
-        "OPENCODE_EXPERIMENTAL",
-        "OPENCODE_EXPERIMENTAL_BASH_DEFAULT_TIMEOUT_MS"
-      ],
-      "auth": "~/.local/share/opencode/auth.json"
     }
   }
 }
diff --git a/common/agent-sandbox/sandbox.sh b/common/agent-sandbox/sandbox.sh
index 1d9bdc8..1a1e340 100755
--- a/common/agent-sandbox/sandbox.sh
+++ b/common/agent-sandbox/sandbox.sh
@@ -19,7 +19,7 @@ sandbox — run an agent CLI inside the Bubblewrap boundary
 
 Run (the choice applies to this launch only; the harness by name runs unsandboxed):
   sandbox <harness> [args]                  workspace + host network minus the LAN
-                                            harness: claude | codex | omp | pi | opencode
+                                            harness: claude | codex | omp | pi
   sandbox offline <harness> [args]          same files, no network at all
   sandbox hostnet <harness> [args]          same files, unfiltered host network
   sandbox profile <name> <harness> [args]   add a profile's mounts and variables
diff --git a/common/commands/update-agents.zsh b/common/commands/update-agents.zsh
index 2d78831..fa07868 100644
--- a/common/commands/update-agents.zsh
+++ b/common/commands/update-agents.zsh
@@ -5,9 +5,8 @@
 # updates; profile-update deploys configuration only. Each CLI owns its update
 # mechanism, so its installation channel is preserved:
 #   - Claude Code via its native installer; omp via `omp update`, which replaces its
-#     prebuilt binary in place; Codex via `codex update`;
-#     OpenCode via `opencode upgrade --method npm`; Pi via `pi update --all`
-#   - the npm behind the last three is the Nix profile's, with the CLIs under
+#     prebuilt binary in place; Codex via `codex update`; Pi via `pi update --all`
+#   - the npm behind the last two is the Nix profile's, with the CLIs under
 #     ~/.local/share/npm, as setup-agent-clis.sh installs them
 #   - the Pi packages listed in common/pi/packages (pi install is idempotent)
 #   - the sandbox's apt packages via setup_agent_sandbox (Bubblewrap, socat), and a
@@ -21,11 +20,11 @@ zmodload -F zsh/datetime p:EPOCHSECONDS 2>/dev/null
 update-agents() {
   # The tooling of the deployed generation (local.agent-sandbox), in the repository's layout.
   local repo="${DEVSETUP_SHARE:?update-agents: DEVSETUP_SHARE is not set}"
-  local cli label executable line pi_bin opencode_bin npm_bin agent_bin path_front
+  local cli label executable line pi_bin npm_bin agent_bin path_front
   local failures=0
 
   if [[ $# -gt 0 ]]; then
-    print -u2 'usage: update-agents    # update Claude Code, omp, Codex, OpenCode, Pi and the Pi packages'
+    print -u2 'usage: update-agents    # update Claude Code, omp, Codex, Pi and the Pi packages'
     return 2
   fi
   # The updaters write to the tool prefix, which is read-only inside the boundary. From
@@ -61,24 +60,22 @@ update-agents() {
       claude "Claude Code" "$HOME/.local/bin/claude" \
       omp "omp" "$HOME/.local/bin/omp" \
       codex "Codex" "$agent_bin/codex" \
-      opencode "OpenCode" "$agent_bin/opencode" \
       pi "Pi" "$agent_bin/pi"; do
     printf '  %-12s %s\n' "$cli" "$( [[ -x $executable ]] && print -r -- "$executable" || print -r -- "$executable (not installed)" )"
   done
   print -r -- "━━━ End toolchain ━━━"
 
   # A repair: a CLI missing from the prefix is installed first, with the package list
-  # and --allow-scripts setup-agent-clis.sh uses, since the updaters below only update
-  # what exists.
+  # setup-agent-clis.sh uses, since the updaters below only update what exists.
   local -a missing_clis=()
-  for cli in codex opencode pi; do
+  for cli in codex pi; do
     [[ -x "$agent_bin/$cli" ]] || missing_clis+=("$cli")
   done
   if (( ${#missing_clis[@]} )); then
     print -r -- ""
     print -r -- "━━━ Installing ${(j:, :)missing_clis} with the profile's npm ━━━"
     source "$repo/common/setup-agent-clis.sh"
-    if ! "$npm_bin" install -g --allow-scripts="$DEVSETUP_AGENT_NPM_ALLOW_SCRIPTS" "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
+    if ! "$npm_bin" install -g "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
       print -u2 "update-agents: installing the agent CLIs failed; continuing."
       failures=$((failures + 1))
     fi
@@ -119,17 +116,6 @@ update-agents() {
     print -r -- "━━━ End $label updater output ━━━"
   done
 
-  opencode_bin="$agent_bin/opencode"
-  print -r -- ""
-  print -r -- "━━━ OpenCode updater output ━━━"
-  if [[ ! -x "$opencode_bin" ]]; then
-    print -u2 "update-agents: OpenCode is not installed; skipping its update."
-  elif ! "$opencode_bin" upgrade --method npm; then
-    print -u2 "update-agents: OpenCode update failed; continuing."
-    failures=$((failures + 1))
-  fi
-  print -r -- "━━━ End OpenCode updater output ━━━"
-
   pi_bin="$agent_bin/pi"
   print -r -- ""
   print -r -- "━━━ Pi updater and extension output ━━━"
diff --git a/common/setup-agent-clis.sh b/common/setup-agent-clis.sh
index 23ae016..bf80d63 100644
--- a/common/setup-agent-clis.sh
+++ b/common/setup-agent-clis.sh
@@ -4,17 +4,15 @@
 #
 # Claude Code uses Anthropic's native installer: native installs update themselves and
 # avoid a duplicate npm-managed binary. omp (oh-my-pi) is its prebuilt binary, for the
-# same reason and because its npm package runs on Bun, not Node. Codex, OpenCode and Pi
-# are npm packages, installed
+# same reason and because its npm package runs on Bun, not Node. Codex and Pi are npm
+# packages, installed
 # with the Nix profile's npm into ~/.local/share/npm, because the profile's own prefix is
 # the store and read-only. update-agents (common/commands/update-agents.zsh) follows the
 # same rule for the updates afterwards; this is the install.
 #
-# --allow-scripts is REQUIRED as of npm 11.17: postinstall is blocked by default and npm
-# only emits a warning. Only opencode-ai has a postinstall in this set; codex and pi have
-# no install scripts and stay blocked. The option applies to this command only.
-DEVSETUP_AGENT_NPM_PACKAGES=(@openai/codex opencode-ai @earendil-works/pi-coding-agent)
-DEVSETUP_AGENT_NPM_ALLOW_SCRIPTS=opencode-ai
+# Neither package has an install script, so npm's default of blocking them (npm 11.17)
+# costs nothing here.
+DEVSETUP_AGENT_NPM_PACKAGES=(@openai/codex @earendil-works/pi-coding-agent)
 DEVSETUP_AGENT_NPM_HOME_PREFIX="$HOME/.local/share/npm"
 
 # The native Claude Code. Returns 0 when a working executable is present afterwards.
@@ -59,7 +57,7 @@ setup_omp_native() {
     return 1
 }
 
-# Codex, OpenCode and Pi through the profile's npm, then the Pi packages from the
+# Codex and Pi through the profile's npm, then the Pi packages from the
 # reviewed list. Returns nonzero when anything failed; the caller decides whether that
 # stops it.
 setup_agent_clis() {
@@ -69,26 +67,26 @@ setup_agent_clis() {
     setup_claude_native || failures=$((failures + 1))
     setup_omp_native || failures=$((failures + 1))
 
-    [[ -x "$npm" ]] || { warn "the Home Manager profile has no npm — codex, opencode and pi skipped (setup_nix first)"; return 1; }
+    [[ -x "$npm" ]] || { warn "the Home Manager profile has no npm — codex and pi skipped (setup_nix first)"; return 1; }
     export npm_config_prefix="$DEVSETUP_AGENT_NPM_HOME_PREFIX"
     agent_bin="$npm_config_prefix/bin"
     mkdir -p "$agent_bin"
     ok "npm: $npm → $agent_bin"
 
-    if "$npm" install -g --allow-scripts="$DEVSETUP_AGENT_NPM_ALLOW_SCRIPTS" "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
-        ok "codex, opencode and pi installed"
+    if "$npm" install -g "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
+        ok "codex and pi installed"
     else
         warn "npm install of the agent CLIs failed"
         failures=$((failures + 1))
     fi
 
-    # A skipped postinstall leaves an install that looks successful and a binary that
-    # fails the next day, when it is used.
-    for cli in codex opencode pi; do
+    # An install can report success and still leave a binary that fails the next day,
+    # when it is used.
+    for cli in codex pi; do
         if "$agent_bin/$cli" --version >/dev/null 2>&1; then
             ok "$cli works ($("$agent_bin/$cli" --version 2>&1 | head -1))"
         else
-            warn "$cli cannot run — postinstall was probably skipped; try: npm install -g --allow-scripts=<package> <package>"
+            warn "$cli cannot run"
             failures=$((failures + 1))
         fi
     done
diff --git a/common/setup.sh b/common/setup.sh
index d040e6f..17aa63f 100644
--- a/common/setup.sh
+++ b/common/setup.sh
@@ -89,7 +89,7 @@ step "The system half: system-manager"
 setup_system "$ROOT" "$target" || warn "the system half is not switched; rerun setup.sh"
 
 # ---------------------------------------------------------------------------
-step "Agent CLIs: Claude Code, omp, Codex, OpenCode, Pi"
+step "Agent CLIs: Claude Code, omp, Codex, Pi"
 # ---------------------------------------------------------------------------
 source "$ROOT/common/setup-agent-clis.sh"
 setup_agent_clis "$ROOT" || warn "not every agent CLI is in place; see above"
diff --git a/nix/README.md b/nix/README.md
index 1ca4359..aedd385 100644
--- a/nix/README.md
+++ b/nix/README.md
@@ -57,7 +57,7 @@ differs per project belongs in that project's own flake, not here.
 - `agent-sandbox.nix` deploys the policy and profile JSON. The sandbox's groups, LAN
   filter and AppArmor profile are the system half's; `setup-agent-sandbox.sh` installs
   only its apt packages and probes Bubblewrap.
-- The npm-managed agent CLIs (Codex, OpenCode, Pi) are installed with the profile's npm
+- The npm-managed agent CLIs (Codex, Pi) are installed with the profile's npm
   into `~/.local/share/npm`, because the profile's own prefix is the store and read-only.
   The shell exports `NPM_CONFIG_PREFIX` to the same place, so a plain `npm install -g`
   works and lands on `PATH`. The profile comes ahead of `~/.local/bin` on `PATH`, so a
@@ -252,7 +252,7 @@ owns whole files, so an edit to a file the distribution owns stays a script:
 | --- | --- |
 | Claude Code | Anthropic's native installer into `~/.local/bin` |
 | omp | its prebuilt binary into `~/.local/bin`, by its own installer; the npm package runs on Bun, not Node |
-| Codex, OpenCode, Pi | the profile's npm into `~/.local/share/npm`, by `setup-agent-clis.sh` and `update-agents` |
+| Codex, Pi | the profile's npm into `~/.local/share/npm`, by `setup-agent-clis.sh` and `update-agents` |
 | `nvm` | not at all: the profile's `node` is the toolchain, and another version is a per-project flake |
 
 **Not in nixpkgs:** `vet` (safedep) and `gitops` (weaveworks).
diff --git a/nix/modules/agent-sandbox.nix b/nix/modules/agent-sandbox.nix
index 6714e2c..2eca85c 100644
--- a/nix/modules/agent-sandbox.nix
+++ b/nix/modules/agent-sandbox.nix
@@ -1,5 +1,5 @@
 # The agent sandbox: its code from the store (local.agent-sandbox) and the policy and
-# profiles it reads. It is opt-in: claude, codex, omp, pi and opencode started by name run
+# profiles it reads. It is opt-in: claude, codex, omp and pi started by name run
 # as they are, and `sandbox <harness>` (`sb`) starts one inside the boundary, with the
 # harness's own sandbox switched off per launch by the arguments policy.json names; no
 # harness configuration file is touched. Grants stay machine-local. The privileged half
diff --git a/nix/modules/shell.nix b/nix/modules/shell.nix
index 8bc55b3..c9adc77 100644
--- a/nix/modules/shell.nix
+++ b/nix/modules/shell.nix
@@ -128,10 +128,6 @@ in
       # (common/setup-agent-clis.sh), and anything installed with `npm install -g`.
       NPM_CONFIG_PREFIX = "${config.xdg.dataHome}/npm";
       PNPM_HOME = "${config.xdg.dataHome}/pnpm";
-      # OpenCode's experimental features, and a 10-minute bash tool timeout (the default
-      # is 2) so a docker build or a first gradle run fits.
-      OPENCODE_EXPERIMENTAL = "true";
-      OPENCODE_EXPERIMENTAL_BASH_DEFAULT_TIMEOUT_MS = "600000";
     };
 
     # In this order, ahead of the system's directories. The profile outranks ~/.local/bin:
diff --git a/scripts/checks/40-sandbox-policy.sh b/scripts/checks/40-sandbox-policy.sh
index 7adcd04..d0f0a9e 100644
--- a/scripts/checks/40-sandbox-policy.sh
+++ b/scripts/checks/40-sandbox-policy.sh
@@ -28,14 +28,14 @@ jq -e '
     and (.protected | type == "array" and length > 0 and all(.[]; startswith("/") or startswith("~/")))
     and (.maskInWorkspace | type == "array")
     and (.network.private | type == "array" and length > 0)
-    and (.harnesses | keys == ["claude", "codex", "omp", "opencode", "pi"])
+    and (.harnesses | keys == ["claude", "codex", "omp", "pi"])
     and all(.harnesses[];
         (.binary | type == "array" and length > 0)
         and (.state | type == "array" and length > 0)
         and (.readonly | type == "array")
         and (.env | type == "array"))
 ' "$sandbox/policy.json" >/dev/null \
-    || fail 'policy.json must describe claude, codex, omp, opencode and pi, list absolute or ~/ paths, and the private ranges.'
+    || fail 'policy.json must describe claude, codex, omp and pi, list absolute or ~/ paths, and the private ranges.'
 jq -e '.harnesses.pi.binary[0] == "~/.nix-profile/bin/pi"' "$sandbox/policy.json" >/dev/null \
     || fail 'the Pi sandbox must prefer the Nix wrapper so unmanaged extensions stay disabled.'
 # omp reads Pi's PI_CODING_AGENT_DIR as its own agent directory: passed in, it would
diff --git a/scripts/test-agent-sandbox-launch.sh b/scripts/test-agent-sandbox-launch.sh
index 8555b07..e9db3ed 100755
--- a/scripts/test-agent-sandbox-launch.sh
+++ b/scripts/test-agent-sandbox-launch.sh
@@ -211,14 +211,23 @@ rm -f "$workspace/env-hardlink.txt" "$workspace/.env.created-after" "$sibling/.e
     "$workspace/deep/1/2/3/4/5/6/7/.env" "$workspace/node_modules/pkg/.env"
 rmdir "$workspace/node_modules/pkg" "$workspace/node_modules" 2>/dev/null || true
 
-# A read-only settings file inside the workspace stays read-only.
-printf '{}\n' > "$workspace/opencode.json"
-(cd "$workspace" && OPENCODE_CONFIG="$workspace/opencode.json" DEVSETUP_AGENT_REAL_OPENCODE=/bin/bash \
-    bash "$launcher" --harness opencode -c 'set -eu; test -w .; if ( : >> opencode.json ) 2>/dev/null; then exit 10; fi')
-rm -f "$workspace/opencode.json"
-(cd "$workspace" && OPENCODE_CONFIG="$HOME/settings/opencode.jsonc" DEVSETUP_AGENT_REAL_OPENCODE=/bin/bash \
-    bash "$launcher" --harness opencode -c 'test -f "$OPENCODE_CONFIG" && test ! -d "$OPENCODE_CONFIG"')
-jq -e '. == {}' "$HOME/settings/opencode.jsonc" >/dev/null
+# A read-only settings file inside the workspace stays read-only, and a missing state
+# file is created as a file holding `{}`. Claude's sandbox arguments come first.
+claude_real="$workspace/real-claude"
+printf '#!/usr/bin/env bash\nshift 2\nexec bash "$@"\n' > "$claude_real"
+chmod +x "$claude_real"
+mkdir -p "$workspace/.claude-config"
+printf '{}\n' > "$workspace/.claude-config/settings.json"
+[[ ! -e "$HOME/.claude.json" ]]
+(cd "$workspace" && CLAUDE_CONFIG_DIR="$workspace/.claude-config" DEVSETUP_AGENT_REAL_CLAUDE="$claude_real" \
+    bash "$launcher" --harness claude -c '
+    set -eu
+    test -w . && test -w .claude-config
+    if ( : >> .claude-config/settings.json ) 2>/dev/null; then exit 10; fi
+    test -f "$HOME/.claude.json" && test ! -d "$HOME/.claude.json"
+')
+jq -e '. == {}' "$HOME/.claude.json" >/dev/null
+rm -rf "$claude_real" "$workspace/.claude-config"
 
 # Git metadata outside the workspace, as in a linked worktree, is mounted too.
 if command -v git >/dev/null 2>&1; then
@@ -498,12 +507,11 @@ mkdir -p "$HOME/.local/bin"
 fake_cli="$HOME/.local/bin/fake-cli"
 printf '#!/usr/bin/env bash\necho "fake 1.0"\n' > "$fake_cli"
 chmod +x "$fake_cli"
-mkdir -p "$HOME/.claude" "$HOME/.codex" "$HOME/.local/share/opencode"
+mkdir -p "$HOME/.claude" "$HOME/.codex"
 printf '{}\n' > "$HOME/.claude/.credentials.json"
 printf '{}\n' > "$HOME/.codex/auth.json"
-printf '{}\n' > "$HOME/.local/share/opencode/auth.json"
 DEVSETUP_AGENT_REAL_CLAUDE="$fake_cli" DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_PI="$fake_cli" DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" \
+    DEVSETUP_AGENT_REAL_PI="$fake_cli" \
     DEVSETUP_AGENT_REAL_OMP="$fake_cli" bash "$sandbox" doctor > "$TEST_ROOT/doctor.out" 2>&1
 grep -q '^ *pi  *ok  *(fake 1.0)' "$TEST_ROOT/doctor.out"
 grep -q 'WARNING: no .*/.pi/agent/auth.json' "$TEST_ROOT/doctor.out"
@@ -518,7 +526,7 @@ grep -qE '^ *kubernetes +missing: .*/\.config/agent-mounts/kube' "$TEST_ROOT/doc
 grep -qE '^ *github +ready' "$TEST_ROOT/doctor.out"
 grep -qE '^ *ssh +ready' "$TEST_ROOT/doctor.out"
 if DEVSETUP_AGENT_REAL_CLAUDE="$fake_cli" DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_PI=/bin/false DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" \
+    DEVSETUP_AGENT_REAL_PI=/bin/false \
     DEVSETUP_AGENT_REAL_OMP="$fake_cli" bash "$sandbox" doctor > "$TEST_ROOT/doctor.out" 2>&1; then
     echo 'Agent sandbox doctor test failed: a harness that does not start was not reported.' >&2
     exit 1
@@ -527,10 +535,10 @@ grep -q '^ *pi  *FAIL' "$TEST_ROOT/doctor.out"
 printf '{}\n' > "$HOME/.pi/agent/auth.json"
 printf 'SQLite format 3\n' > "$HOME/.omp/agent/agent.db"
 DEVSETUP_AGENT_REAL_CLAUDE="$fake_cli" DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_PI="$fake_cli" DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" \
+    DEVSETUP_AGENT_REAL_PI="$fake_cli" \
     DEVSETUP_AGENT_REAL_OMP="$fake_cli" bash "$sandbox" doctor > "$TEST_ROOT/doctor.out" 2>&1
 ! grep -qE 'MISSING|FAIL' "$TEST_ROOT/doctor.out"
-[[ "$(grep -c '^ *credential *present (' "$TEST_ROOT/doctor.out")" -eq 5 ]]
+[[ "$(grep -c '^ *credential *present (' "$TEST_ROOT/doctor.out")" -eq 4 ]]
 
 # A preview of any shipped profile leaves the filesystem as it found it, missing mount
 # sources included, and reports what a run would have created instead.
@@ -605,7 +613,7 @@ fails_with 'not a directory' bash "$sandbox" status -C "$HOME/no-such-dir" pi
 
 # Status summarizes every harness from the current directory without starting anything.
 status="$(cd "$workspace" && DEVSETUP_AGENT_REAL_CLAUDE=/bin/false DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" bash "$sandbox" status)"
+    bash "$sandbox" status)"
 grep -q "^Workspace:  $workspace" <<<"$status"
 grep -q '^pi$' <<<"$status"
 grep -q 'state (rw)   ~/.pi/agent' <<<"$status"
diff --git a/scripts/test-sandbox-completion.zsh b/scripts/test-sandbox-completion.zsh
index 3cdbba3..9876667 100644
--- a/scripts/test-sandbox-completion.zsh
+++ b/scripts/test-sandbox-completion.zsh
@@ -43,10 +43,10 @@ offers() { (( ${offered[(Ie)$1]} )) || fail "$2: '$1' not offered (got: ${offere
 
 # The first word: the subcommands and the harnesses.
 complete_at sandbox ''
-for word in status doctor grant claude codex omp pi opencode hostnet; do offers "$word" 'first word'; done
+for word in status doctor grant claude codex omp pi hostnet; do offers "$word" 'first word'; done
 # After modifiers: harnesses and further modifiers, hostnet among them.
 complete_at sandbox offline ''
-for word in claude omp opencode hostnet profile; do offers "$word" 'after a modifier'; done
+for word in claude omp pi hostnet profile; do offers "$word" 'after a modifier'; done
 # A profile name after `profile`, from the profiles directory.
 complete_at sandbox profile ''
 offers servers 'profile name'; offers kubernetes 'profile name'
diff --git a/scripts/test-setup-steps.sh b/scripts/test-setup-steps.sh
index 0d12e5c..986bc00 100755
--- a/scripts/test-setup-steps.sh
+++ b/scripts/test-setup-steps.sh
@@ -207,7 +207,7 @@ grep -q 'has no npm' "$TEST_ROOT/out" || fail "the missing npm is not explained:
 printf '#!/bin/bash\necho "nix-npm $* prefix=${npm_config_prefix-<unset>}" >> "$CALLS"\n[[ "$1" == ls ]] && exit 1\nexit 0\n' > "$HOME/.nix-profile/bin/npm"
 chmod +x "$HOME/.nix-profile/bin/npm"
 mkdir -p "$HOME/.local/share/npm/bin"
-for cli in codex opencode pi; do
+for cli in codex pi; do
     printf '#!/bin/bash\necho "home-npm %s $*" >> "$CALLS"\n[[ "$1" == --version ]] && echo "%s 2.0"\nexit 0\n' "$cli" "$cli" > "$HOME/.local/share/npm/bin/$cli"
     chmod +x "$HOME/.local/share/npm/bin/$cli"
 done
@@ -216,15 +216,15 @@ setup_agent_clis "$TEST_ROOT/repo" > "$TEST_ROOT/out" 2>&1 || fail "setup_agent_
 not_called 'curl -fsSL https://claude.ai/install.sh'
 not_called 'curl -fsSL https://omp.sh/install'
 grep -Fq "npm: $HOME/.nix-profile/bin/npm → $HOME/.local/share/npm/bin" "$TEST_ROOT/out" || fail "the npm in use is not reported"
-called "nix-npm install -g --allow-scripts=opencode-ai @openai/codex opencode-ai @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm"
+called "nix-npm install -g @openai/codex @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm"
 called 'home-npm pi install npm:pi-mcp-adapter'
 called 'home-npm pi install git:github.com/example/ext'
-for cli in codex opencode pi; do called "home-npm $cli --version"; done
+for cli in codex pi; do called "home-npm $cli --version"; done
 grep -Eq '^at=[0-9]+$' "$XDG_CACHE_HOME/devsetup/agents-updated" || fail "agents-updated record"
 # A CLI that cannot run is reported and fails the step.
-printf '#!/bin/bash\nexit 1\n' > "$HOME/.local/share/npm/bin/opencode"
-setup_agent_clis "$TEST_ROOT/repo" > "$TEST_ROOT/out" 2>&1 && fail "broken opencode not reported"
-grep -q 'opencode cannot run' "$TEST_ROOT/out" || fail "broken opencode message"
+printf '#!/bin/bash\nexit 1\n' > "$HOME/.local/share/npm/bin/codex"
+setup_agent_clis "$TEST_ROOT/repo" > "$TEST_ROOT/out" 2>&1 && fail "broken codex not reported"
+grep -q 'codex cannot run' "$TEST_ROOT/out" || fail "broken codex message"
 
 # ── The warning summary ─────────────────────────────────────────────────────────────
 # Without a log, warn only prints. With one, every warn is kept, a subshell's and a child
diff --git a/scripts/test-update-agents.zsh b/scripts/test-update-agents.zsh
index 183a4ce..ca408d0 100644
--- a/scripts/test-update-agents.zsh
+++ b/scripts/test-update-agents.zsh
@@ -25,7 +25,7 @@ printf '%s\n' '# maintained packages' 'npm:pi-mcp-adapter' \
 printf '#!/usr/bin/env bash\nprintf "npm %%s prefix=%%s\\n" "$*" "${npm_config_prefix-<unset>}" >> "$UPDATE_LOG"\nexit 0\n' > "$nix_bin/npm"
 printf '#!/usr/bin/env bash\necho v99\n' > "$nix_bin/node"
 
-for cli in codex opencode pi; do
+for cli in codex pi; do
   cat > "$home_npm/$cli" <<'EOF'
 #!/usr/bin/env bash
 printf '%s %s\n' "$(basename "$0")" "$*" >> "$UPDATE_LOG"
@@ -77,8 +77,8 @@ setup_agent_sandbox() {
 }
 EOF
 
-chmod +x "$TEST_ROOT/bin"/{codex,claude,omp,curl,opencode,pi} "$nix_bin"/{npm,node} \
-  "$home_npm"/{codex,opencode,pi} "$HOME/.local/bin"/{claude,omp}
+chmod +x "$TEST_ROOT/bin"/{codex,claude,omp,curl,pi} "$nix_bin"/{npm,node} \
+  "$home_npm"/{codex,pi} "$HOME/.local/bin"/{claude,omp}
 export PATH="$TEST_ROOT/bin:/usr/bin:/bin"
 
 add-zsh-hook() { :; }   # the precmd hooks never fire in a script; keep the calls harmless
@@ -103,7 +103,6 @@ for expected in \
   'codex update' \
   'claude update' \
   'omp update' \
-  'opencode upgrade --method npm' \
   'pi update --all' \
   'pi install npm:pi-mcp-adapter' \
   'pi install git:github.com/example/pi-extension' \
@@ -133,7 +132,6 @@ for section in \
   'Codex updater output' \
   'Claude Code updater output' \
   'omp updater output' \
-  'OpenCode updater output' \
   'Pi updater and extension output'; do
   grep -Fq "━━━ $section ━━━" "$TEST_ROOT/output.log" || {
     print -u2 "update-agents test failed: missing '$section' output boundary."
@@ -221,7 +219,7 @@ done
 rm "$home_npm/codex"
 : > "$UPDATE_LOG"
 update-agents > "$TEST_ROOT/output-missing.log"
-grep -Fxq "npm install -g --allow-scripts=opencode-ai @openai/codex opencode-ai @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm" "$UPDATE_LOG" || {
+grep -Fxq "npm install -g @openai/codex @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm" "$UPDATE_LOG" || {
   print -u2 "update-agents test failed: a missing CLI was not installed: $(cat "$UPDATE_LOG")"
   exit 1
 }
diff --git a/windows11/CHEATSHEET.md b/windows11/CHEATSHEET.md
index 68d2ef4..71a630d 100644
--- a/windows11/CHEATSHEET.md
+++ b/windows11/CHEATSHEET.md
@@ -67,7 +67,7 @@ tmux runs in WSL, not native PowerShell — its bindings are in the Linux
 | k8s      | `k` · `kc`/`kn` · `kgn` · `k9s`       | `kc`/`kn` = kubectx/kubens                 |
 | docker   | `d` · `dc` · `drm`/`drmf` · `n`       | `n` = nerdctl                              |
 | devsetup | `profile-update` / `update-profile`   | pull `main` into the runtime clone and deploy |
-| devsetup | `update-agents` / `agents-update`     | install or update Claude Code, omp, Codex, OpenCode, Pi and its packages, and ketch |
+| devsetup | `update-agents` / `agents-update`     | install or update Claude Code, omp, Codex, Pi and its packages, and ketch |
 
 ## Tips
 
diff --git a/windows11/install.ps1 b/windows11/install.ps1
index 9ad3093..2e21399 100644
--- a/windows11/install.ps1
+++ b/windows11/install.ps1
@@ -29,7 +29,7 @@ $winget = @(
     # --exact is case-sensitive. winget also trails the Linux side — 0.7.1 against the
     # 0.8.1 in nixpkgs.
     @{ id = 'Terrastruct.D2';          cmd = 'd2'       }   # diagram scripting language
-    @{ id = 'OpenJS.NodeJS.LTS';       cmd = 'node'     }   # npm, for Codex, OpenCode and Pi
+    @{ id = 'OpenJS.NodeJS.LTS';       cmd = 'node'     }   # npm, for Codex and Pi
     @{ id = 'glzr-io.glazewm';         cmd = 'glazewm'  }   # keyboard-driven tiling window manager
     @{ id = 'glzr-io.zebar';           cmd = 'zebar'    }   # GlazeWM workspace/status bar
 )
@@ -122,7 +122,7 @@ if (-not (Get-Command choco -ErrorAction SilentlyContinue)) {
 
 Write-Host ''
 
-# --- Agent CLIs: Claude Code and omp natively, Codex, OpenCode and Pi from npm, and ketch ---
+# --- Agent CLIs: Claude Code and omp natively, Codex and Pi from npm, and ketch ---
 # update-agents (profile.d/33-agent-update.ps1) installs what is missing and updates the
 # rest, so a re-run is the same path as the update. Pi's packages come from
 # common/pi/packages; the pinned auth extension and models.json are deploy.ps1's.
@@ -139,7 +139,7 @@ $env:Path = @(
 . $agentUpdate
 update-agents
 if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
-    Write-Host '  ! npm not found — open a new shell after Node.js installs and re-run install.ps1 (Codex, OpenCode and Pi not installed)' -ForegroundColor Yellow
+    Write-Host '  ! npm not found — open a new shell after Node.js installs and re-run install.ps1 (Codex and Pi not installed)' -ForegroundColor Yellow
 }
 
 Write-Host ''
diff --git a/windows11/profile.d/33-agent-update.ps1 b/windows11/profile.d/33-agent-update.ps1
index 4b0da0c..911070e 100644
--- a/windows11/profile.d/33-agent-update.ps1
+++ b/windows11/profile.d/33-agent-update.ps1
@@ -2,13 +2,13 @@
 # ===========================================================
 # Counterpart of nix/modules/pi.nix and common/commands/update-agents.zsh. Claude Code
 # and omp use their native installers and updaters (omp's prebuilt binary, since its npm
-# package runs on Bun); Codex, OpenCode and Pi are npm packages under
+# package runs on Bun); Codex and Pi are npm packages under
 # %APPDATA%\npm, the prefix of the Node.js that install.ps1 installs. ketch, the agents'
 # search and docs tool, is a release zip (Update-DevsetupKetch); on Linux it is the Nix
 # profile's and moves with the lock.
 
 if (-not $Global:DevsetupCacheDir) { $Global:DevsetupCacheDir = Join-Path $env:LOCALAPPDATA 'devsetup' }  # install.ps1 loads this file alone
-$Global:DevsetupAgentNpmPackages = @('@openai/codex', 'opencode-ai', '@earendil-works/pi-coding-agent')
+$Global:DevsetupAgentNpmPackages = @('@openai/codex', '@earendil-works/pi-coding-agent')
 
 # The real Pi, past this function: npm's shim is pi.cmd, an Application.
 function global:Get-DevsetupRealPi {
@@ -122,7 +122,7 @@ function global:Update-DevsetupKetch {
 
 function global:update-agents {
     if ($args.Count -gt 0) {
-        Write-Error 'usage: update-agents    # update Claude Code, omp, Codex, OpenCode, Pi, the Pi packages and ketch'
+        Write-Error 'usage: update-agents    # update Claude Code, omp, Codex, Pi, the Pi packages and ketch'
         return
     }
     $failures = 0
@@ -149,16 +149,14 @@ function global:update-agents {
         catch { Write-Warning "update-agents: omp install failed ($($_.Exception.Message)); continuing."; $failures++ }
     }
 
-    Write-Host '━━━ Codex, OpenCode and Pi ━━━' -ForegroundColor Cyan
+    Write-Host '━━━ Codex and Pi ━━━' -ForegroundColor Cyan
     if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
         Write-Warning 'update-agents: npm not found; run install.ps1 and open a new shell.'
         $failures++
     } else {
         # Installing the latest also updates, through the one channel that installed them.
         $env:npm_config_fund = 'false'; $env:npm_config_audit = 'false'
-        # opencode-ai's postinstall is blocked by default as of npm 11.17 and leaves a binary that
-        # looks installed; it is the one script this set needs (setup-agent-clis.sh does the same).
-        npm install -g --allow-scripts=opencode-ai @($Global:DevsetupAgentNpmPackages | ForEach-Object { "$_@latest" })
+        npm install -g @($Global:DevsetupAgentNpmPackages | ForEach-Object { "$_@latest" })
         if ($LASTEXITCODE -ne 0) { Write-Warning 'update-agents: npm install of the agent CLIs failed; continuing.'; $failures++ }
     }
 
```

## Candidate A: final message to the user
```text
Done. Committed as `af39b09` on `main` (local only, not pushed).

## Answering your question first: no, opencode was never installed via Nix

It came from npm — the `opencode-ai` package, installed with the Home Manager profile's npm into `~/.local/share/npm` by `common/setup-agent-clis.sh`, exactly like Codex and Pi (Claude Code and omp use native installers instead). The only Nix-side presence was the two `OPENCODE_EXPERIMENTAL*` environment variables in `nix/modules/shell.nix`, which are now gone. The `opencode` mention in `TODO.md` was only a *future* candidate — "The agent CLIs from Nix" lists `claude-code`, `codex`, `opencode`, `pi-coding-agent` as nixpkgs packages that could one day replace the npm channel; that note now says three.

## What was removed (24 files, −130/+74 lines)

**Sandbox** (`common/agent-sandbox/`): the `opencode` harness entry in `policy.json`, the harness from `sandbox.sh` usage, `00-preflight.sh`'s `--harness` validation and its `opencode:upgrade` refusal, the zsh completion, and the README/REFERENCE tables and counts (five → four process trees).

**Agent CLIs**: `common/setup-agent-clis.sh` installs Codex and Pi; since `opencode-ai` was the only package in the set with a postinstall, `--allow-scripts` went away entirely (the npm 11.17 note stays, reworded). `common/commands/update-agents.zsh` drops the OpenCode toolchain line, repair-install and updater section; `common/setup.sh` step title updated.

**Nix**: `nix/modules/shell.nix` loses the `OPENCODE_*` session variables; `nix/modules/agent-sandbox.nix` comment updated; `nix/README.md` npm-channel rows now say Codex, Pi.

**Windows**: `install.ps1` and `profile.d/33-agent-update.ps1` drop the package, its `--allow-scripts` and the usage/banner text.

**Checks and tests**: `scripts/checks/40-sandbox-policy.sh` asserts the four-harness list; the launch, update-agents, setup-steps and completion tests drop their opencode fixtures (doctor credential count 5 → 4; the broken-CLI case now exercises `codex`).

**Docs**: `AGENTS.md`, `CHEATSHEET.md`, `USAGE.md`, `windows11/CHEATSHEET.md`, `TODO.md`.

## Validation

- `bash scripts/validate.sh`: all syntax, shellcheck, repo and sandbox-policy checks pass; `test-update-agents`, `test-setup-steps`, `test-sandbox-completion`, `test-agent-sandbox-units` pass.
- Three failures (`test-agent-sandbox-launch`, `test-deploy`, `test-deploy-checklist`) are pre-existing environment limits — I verified each fails identically on the untouched base commit: this container can't `setgid` for bwrap, and the deploy tests hit local `~/.pi/agent/models.json` state.
- `nix flake check` evaluates clean, and the `formatting` and `zsh-commands` check derivations build.

A `grep -ri opencode` over the tree now returns nothing.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/AGENTS.md b/AGENTS.md
index eac0294..97ffe41 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -61,8 +61,8 @@ silently writes to a keyfile backend GNOME never reads — and `gsettings get` t
 confirms its own write. Call `/usr/bin/gsettings` by absolute path and verify with
 `dconf read`. The same class of problem is why Bubblewrap and socat come from apt and
 never from a Nix module: the sandbox and its AppArmor profile use `/usr/bin` by
-absolute path, and a profile copy would be the one every other caller finds. Codex,
-OpenCode and Pi are npm packages installed with the profile's npm into
+absolute path, and a profile copy would be the one every other caller finds. Codex
+and Pi are npm packages installed with the profile's npm into
 `~/.local/share/npm`, since the profile's own prefix is the read-only store.
 
 **Home Manager writes GNOME's settings on every switch** (`nix/modules/gnome.nix`). A
diff --git a/CHEATSHEET.md b/CHEATSHEET.md
index 900d2a1..75ffd86 100644
--- a/CHEATSHEET.md
+++ b/CHEATSHEET.md
@@ -11,7 +11,7 @@ own sheet: [windows11/CHEATSHEET.md](windows11/CHEATSHEET.md).
 | `profile-update` (`update-profile`) | deploy `main` of the flake (`nix run …#deploy`), list the version changes, reload the shell |
 | `profile-update --latest` | update nixpkgs on `main` now (CI validates and merges), then deploy |
 | `profile-update log` | every deploy's version changes, dependencies included |
-| `update-agents` (`agents-update`) | update Claude Code, omp, Codex, OpenCode, Pi and the Pi packages |
+| `update-agents` (`agents-update`) | update Claude Code, omp, Codex, Pi and the Pi packages |
 | `sandbox`, `sb` | run, inspect and open up the agent sandbox; `sandbox` alone prints the usage |
 | `sb <harness>` | the harness inside the sandbox: workspace, host network minus the LAN; the harness by name runs unsandboxed |
 | `sb status [-C <dir>]` · `sb doctor` · `sb net` | the plan from a directory · boundary, harness startup, profiles · requested, installed, live |
diff --git a/TODO.md b/TODO.md
index 13f16eb..a8b67fa 100644
--- a/TODO.md
+++ b/TODO.md
@@ -6,7 +6,7 @@ a change follows are in `.agents/skills/nix-devsetup/SKILL.md`.
 
 ## The agent CLIs from Nix
 
-All four are packaged in `nixpkgs-unstable` (`claude-code`, `codex`, `opencode`,
+All three are packaged in `nixpkgs-unstable` (`claude-code`, `codex`,
 `pi-coding-agent`), so they could come from `unstable` and move with the
 `flake.lock` update; the lag is nixpkgs' update cadence, days rather than hours.
 `claude-code` is unfree and goes into `unfreeAllowed`. That removes
diff --git a/USAGE.md b/USAGE.md
index 714c4d1..067dd07 100644
--- a/USAGE.md
+++ b/USAGE.md
@@ -160,7 +160,7 @@ before the session starts, `setx DEVSETUP_RUNTIME_REPO <path>` and then a new Po
 because `profile.d/31-profile-update.ps1` reads it while the profile loads.
 
 The agent CLIs are updated separately, on Linux: `update-agents` (also `agents-update`)
-updates Claude Code, omp, Codex, OpenCode, Pi and the Pi packages, refreshes the sandbox
+updates Claude Code, omp, Codex, Pi and the Pi packages, refreshes the sandbox
 runtime, and runs `sandbox doctor`. It prints the toolchain it is about to use first —
 which `node` and `npm`, the global prefix, and the path of each CLI. New shells nudge
 after seven days; `DEVSETUP_AGENT_UPDATE_NUDGE_DAYS=0` in `~/.zshrc.local` turns that
@@ -170,8 +170,8 @@ seven days (`DEVSETUP_AGENT_UPDATE_NUDGE_DAYS=0` as an environment variable turn
 off). A `pi` function in `profile.d/33-agent-update.ps1` starts Pi like the Nix wrapper.
 On Linux ketch is a Nix package and moves with the lock, through `profile-update`.
 
-`update-agents` is the supported path. Inside the sandbox `claude update`, `codex update`,
-`opencode upgrade` and `pi update` are refused with that instruction, because the tool
+`update-agents` is the supported path. Inside the sandbox `claude update`, `codex update`
+and `pi update` are refused with that instruction, because the tool
 prefix is mounted read-only there, rather than left to fail inside npm. Run it from a
 terminal on the host: from a sandboxed session it refuses for the same reason.
 
@@ -183,7 +183,7 @@ terminal on the host: from a sandboxed session it refuses for the same reason.
 
 ## The agent CLIs
 
-On Linux, `claude`, `codex`, `omp`, `pi` and `opencode` run as they are when started by
+On Linux, `claude`, `codex`, `omp` and `pi` run as they are when started by
 name. `sandbox <harness>` (`sb <harness>`) starts one inside a Bubblewrap boundary: the
 agent sees the directory it was started in, its own state, and the tool runtimes. The
 rest of the machine, every credential store included, does not exist inside, and the
@@ -404,7 +404,7 @@ nothing else, so this is the list a reinstall has to deal with — and the one
 | `~/.config/agent-mounts/` | copies the sandbox mounts, rewritten at every setup and sync | disposable |
 | `~/.pi/agent/models.json`, `mcp.json` | Pi's providers with their keys, and its MCP servers; omp reads the same providers through `~/.omp/agent/models.yml`, a link deploy makes | back up, or start from the baseline deploy puts there and put the keys in |
 | `~/.config/ketch/` | ketch's backends, keys and tag index | back up, or set again |
-| `~/.claude` and `~/.claude.json`, `~/.codex`, `~/.omp`, `~/.pi/agent`, `~/.config/opencode` and `~/.local/share/opencode` and `~/.local/state/opencode` | harness sessions and credentials — the `state` lists in `policy.json`, which is the authority; `CLAUDE_CONFIG_DIR`, `CODEX_HOME`, `PI_CODING_AGENT_DIR` and `OPENCODE_CONFIG` move them | log in again, or back up to keep the history |
+| `~/.claude` and `~/.claude.json`, `~/.codex`, `~/.omp`, `~/.pi/agent` | harness sessions and credentials — the `state` lists in `policy.json`, which is the authority; `CLAUDE_CONFIG_DIR`, `CODEX_HOME` and `PI_CODING_AGENT_DIR` move them | log in again, or back up to keep the history |
 | `~/.config/token-usage/.env` | the Langfuse keys | back up, or fetch them again |
 | `~/.cache/devsetup/` | the update check's result and timestamps | disposable |
 
diff --git a/common/agent-sandbox/README.md b/common/agent-sandbox/README.md
index 88dda70..477927a 100644
--- a/common/agent-sandbox/README.md
+++ b/common/agent-sandbox/README.md
@@ -1,11 +1,11 @@
 # Agent sandbox
 
-On Linux and WSL2, `sandbox <harness>` starts `claude`, `codex`, `omp`, `pi`, or `opencode`
+On Linux and WSL2, `sandbox <harness>` starts `claude`, `codex`, `omp`, or `pi`
 inside a Bubblewrap boundary; started by name they run as they are. That boundary is the
 contract, and the harnesses' own sandboxes are switched off inside it. Native Windows is
 out of scope.
 
-The design is three pieces, not one: Bubblewrap around the five Linux CLI process trees,
+The design is three pieces, not one: Bubblewrap around the four Linux CLI process trees,
 nftables for the LAN filter, and — separately — VS Code's own Copilot terminal sandbox.
 
 Home Manager installs `policy.json` and `profiles/` under `~/.config/devsetup/agent-sandbox`;
@@ -27,7 +27,7 @@ that filter.
 
 ```mermaid
 flowchart LR
-    T["Your terminal"] --> SB["sandbox · sb<br/>claude · codex · omp · pi · opencode"]
+    T["Your terminal"] --> SB["sandbox · sb<br/>claude · codex · omp · pi"]
     SB --> PLAN["launch plan<br/>mounts · environment · network position<br/>computed by explain and status too"]
     PLAN --> BW["Bubblewrap<br/>the harness and every process it starts"]
     BW -. "traffic leaves under a group" .-> NFT["nftables<br/>LAN filter, kill switch"]
@@ -69,7 +69,6 @@ Not "the settings file" — the entry per harness, and why it differs:
 | `codex` | `~/.codex` | nothing. Codex's sandbox choice arrives on the command line, so its `config.toml` stays writable — and that file can name MCP server commands, so a sandboxed session can leave something a later one runs |
 | `omp` | `~/.omp` | `~/.omp/agent/extensions`, `hooks` and `tools` — code it loads — and Pi's `models.json`, which omp's `models.yml` links to: the providers and keys, and nothing else of Pi's state; `config.yml` and the plugins stay writable, as Pi's settings and packages do. A named profile (`--profile`) keeps its code under `~/.omp/profiles/`, which stays writable. `PI_CODING_AGENT_DIR` is never passed: omp reads Pi's variable as its own agent directory |
 | `pi` | `~/.pi/agent` | `~/.pi/agent/extensions` — the extension directory, not the settings file: extensions are code, settings are not |
-| `opencode` | `~/.config/opencode`, `~/.local/share/opencode`, `~/.local/state/opencode` | `~/.config/opencode/opencode.json` and `opencode.jsonc`, and whatever `OPENCODE_CONFIG` names |
 
 A `readonly` entry is only mounted when the file already exists: on a fresh machine, or
 after a harness's configuration root moves, the first session can create it and only the
@@ -83,7 +82,7 @@ extension directories that are not on the read-only list above, which Pi's `exte
 is and the others are not. The boundary limits what a session can reach, not what it can
 leave behind for the next one. devsetup never changes whether a harness asks
 before it acts — but where those settings share a file the boundary mounts read-only, as
-Claude's `settings.json` and OpenCode's `opencode.json`/`.jsonc` do, a sandboxed session
+Claude's `settings.json` does, a sandboxed session
 cannot change them either. The harness started by name, outside the sandbox, is where
 those are changed.
 
diff --git a/common/agent-sandbox/REFERENCE.md b/common/agent-sandbox/REFERENCE.md
index 1e8a5ea..70024a0 100644
--- a/common/agent-sandbox/REFERENCE.md
+++ b/common/agent-sandbox/REFERENCE.md
@@ -42,7 +42,7 @@ is not a mode: it is the harness started by name.
 "off" is the harness's `args` in `policy.json`, prepended to each sandboxed launch: Claude
 gets `--settings '{"sandbox":{"enabled":false}}'`, which outranks its user settings, and
 Codex `--sandbox danger-full-access` unless the caller passed a sandbox choice of its own.
-Pi, omp and OpenCode have no sandbox to switch off. No harness configuration file is
+Pi and omp have no sandbox to switch off. No harness configuration file is
 edited, so the harness started by name keeps its own sandbox setting.
 
 ## Launcher
@@ -143,8 +143,8 @@ with mode 700, a JSON file containing `{}`, a TOML file empty. `status` and `exp
 create nothing and list those paths instead. `protected` lists the credential stores no mount root may touch; a
 malformed entry refuses every launch. A path may start
 with `${VAR:-default}`, which takes the variable's value when it is set and the default
-otherwise; an empty result skips the entry. That is how `CLAUDE_CONFIG_DIR`, `CODEX_HOME`,
-`PI_CODING_AGENT_DIR`, and `OPENCODE_CONFIG` select the mounted state. `network.private` are the ranges the filtered groups are refused —
+otherwise; an empty result skips the entry. That is how `CLAUDE_CONFIG_DIR`, `CODEX_HOME`
+and `PI_CODING_AGENT_DIR` select the mounted state. `network.private` are the ranges the filtered groups are refused —
 the default group and a profile's own; `agent-sandbox-hostnet` is rendered with no rules
 at all, because `hostnet` asks for the host's network. `network.internal` are the hosts
 every filtered group may still reach. Both are rendered into the LAN filter, and a name in
@@ -201,7 +201,7 @@ commands and is writable; so is any plugin or extension directory the list does
 name — Pi's `extensions` and omp's `extensions`, `hooks` and `tools` are on it, the other harnesses have no such entry. The boundary limits
 what a session reaches, not what it leaves for the next one. devsetup changes no approval setting; whether a
 sandboxed session can change one depends on whether it shares a file with something on
-the read-only list, which it does for Claude and OpenCode and does not for Codex, omp and Pi.
+the read-only list, which it does for Claude and does not for Codex, omp and Pi.
 
 **Workspace masking is by file name, at launch.** `maskInWorkspace` names are bound over
 with `/dev/null` in one pass before the harness starts, so a hardlink under another name,
diff --git a/common/agent-sandbox/completion.zsh b/common/agent-sandbox/completion.zsh
index 30afb0a..dce18b8 100644
--- a/common/agent-sandbox/completion.zsh
+++ b/common/agent-sandbox/completion.zsh
@@ -5,7 +5,7 @@
 # profiles Home Manager links.
 local profiles_dir="${XDG_CONFIG_HOME:-$HOME/.config}/devsetup/agent-sandbox/profiles"
 local -a harnesses modifiers commands profiles
-harnesses=(claude codex omp pi opencode)
+harnesses=(claude codex omp pi)
 modifiers=(offline hostnet profile)
 commands=(
   'status:what each agent can reach from this directory'
@@ -45,7 +45,7 @@ while (( i < CURRENT )); do
     profile)
       if (( CURRENT == i + 1 )); then _describe 'profile' profiles; return; fi
       (( i += 2 )) ;;
-    claude|codex|omp|pi|opencode) _default; return ;;
+    claude|codex|omp|pi) _default; return ;;
     *) return ;;
   esac
 done
diff --git a/common/agent-sandbox/launch.d/00-preflight.sh b/common/agent-sandbox/launch.d/00-preflight.sh
index 4ab72a8..393d745 100644
--- a/common/agent-sandbox/launch.d/00-preflight.sh
+++ b/common/agent-sandbox/launch.d/00-preflight.sh
@@ -9,7 +9,7 @@
 # The harness comes from sandbox.sh's --harness; mode, profile and explain through the
 # environment. explain is 0 (run), 1 (text) or json.
 launch_preflight() {
-    [[ "${1:-}" == --harness && $# -ge 2 ]] || die 'expected --harness <claude|codex|omp|pi|opencode>'
+    [[ "${1:-}" == --harness && $# -ge 2 ]] || die 'expected --harness <claude|codex|omp|pi>'
     harness="$2"
     shift 2
     forward_args=("$@")
@@ -43,7 +43,7 @@ launch_preflight() {
 launch_refuse_host_maintenance() {
     local replaces_cli=0 arg
     case "$harness:${forward_args[0]:-}" in
-        claude:update|claude:install|codex:update|opencode:upgrade) replaces_cli=1 ;;
+        claude:update|claude:install|codex:update) replaces_cli=1 ;;
         omp:update)
             replaces_cli=1
             for arg in "${forward_args[@]:1}"; do
diff --git a/common/agent-sandbox/policy.json b/common/agent-sandbox/policy.json
index 267c5c1..018e458 100644
--- a/common/agent-sandbox/policy.json
+++ b/common/agent-sandbox/policy.json
@@ -156,28 +156,6 @@
       ],
       "env": [],
       "auth": "~/.omp/agent/agent.db"
-    },
-    "opencode": {
-      "binary": [
-        "~/.local/share/npm/bin/opencode"
-      ],
-      "state": [
-        "~/.config/opencode",
-        "~/.local/share/opencode",
-        "~/.local/state/opencode",
-        "${OPENCODE_CONFIG:-}"
-      ],
-      "readonly": [
-        "~/.config/opencode/opencode.json",
-        "~/.config/opencode/opencode.jsonc",
-        "${OPENCODE_CONFIG:-}"
-      ],
-      "env": [
-        "OPENCODE_CONFIG",
-        "OPENCODE_EXPERIMENTAL",
-        "OPENCODE_EXPERIMENTAL_BASH_DEFAULT_TIMEOUT_MS"
-      ],
-      "auth": "~/.local/share/opencode/auth.json"
     }
   }
 }
diff --git a/common/agent-sandbox/sandbox.sh b/common/agent-sandbox/sandbox.sh
index 1d9bdc8..1a1e340 100755
--- a/common/agent-sandbox/sandbox.sh
+++ b/common/agent-sandbox/sandbox.sh
@@ -19,7 +19,7 @@ sandbox — run an agent CLI inside the Bubblewrap boundary
 
 Run (the choice applies to this launch only; the harness by name runs unsandboxed):
   sandbox <harness> [args]                  workspace + host network minus the LAN
-                                            harness: claude | codex | omp | pi | opencode
+                                            harness: claude | codex | omp | pi
   sandbox offline <harness> [args]          same files, no network at all
   sandbox hostnet <harness> [args]          same files, unfiltered host network
   sandbox profile <name> <harness> [args]   add a profile's mounts and variables
diff --git a/common/commands/update-agents.zsh b/common/commands/update-agents.zsh
index 2d78831..0cc8ce0 100644
--- a/common/commands/update-agents.zsh
+++ b/common/commands/update-agents.zsh
@@ -5,9 +5,8 @@
 # updates; profile-update deploys configuration only. Each CLI owns its update
 # mechanism, so its installation channel is preserved:
 #   - Claude Code via its native installer; omp via `omp update`, which replaces its
-#     prebuilt binary in place; Codex via `codex update`;
-#     OpenCode via `opencode upgrade --method npm`; Pi via `pi update --all`
-#   - the npm behind the last three is the Nix profile's, with the CLIs under
+#     prebuilt binary in place; Codex via `codex update`; Pi via `pi update --all`
+#   - the npm behind the last two is the Nix profile's, with the CLIs under
 #     ~/.local/share/npm, as setup-agent-clis.sh installs them
 #   - the Pi packages listed in common/pi/packages (pi install is idempotent)
 #   - the sandbox's apt packages via setup_agent_sandbox (Bubblewrap, socat), and a
@@ -21,11 +20,11 @@ zmodload -F zsh/datetime p:EPOCHSECONDS 2>/dev/null
 update-agents() {
   # The tooling of the deployed generation (local.agent-sandbox), in the repository's layout.
   local repo="${DEVSETUP_SHARE:?update-agents: DEVSETUP_SHARE is not set}"
-  local cli label executable line pi_bin opencode_bin npm_bin agent_bin path_front
+  local cli label executable line pi_bin npm_bin agent_bin path_front
   local failures=0
 
   if [[ $# -gt 0 ]]; then
-    print -u2 'usage: update-agents    # update Claude Code, omp, Codex, OpenCode, Pi and the Pi packages'
+    print -u2 'usage: update-agents    # update Claude Code, omp, Codex, Pi and the Pi packages'
     return 2
   fi
   # The updaters write to the tool prefix, which is read-only inside the boundary. From
@@ -61,24 +60,23 @@ update-agents() {
       claude "Claude Code" "$HOME/.local/bin/claude" \
       omp "omp" "$HOME/.local/bin/omp" \
       codex "Codex" "$agent_bin/codex" \
-      opencode "OpenCode" "$agent_bin/opencode" \
       pi "Pi" "$agent_bin/pi"; do
     printf '  %-12s %s\n' "$cli" "$( [[ -x $executable ]] && print -r -- "$executable" || print -r -- "$executable (not installed)" )"
   done
   print -r -- "━━━ End toolchain ━━━"
 
   # A repair: a CLI missing from the prefix is installed first, with the package list
-  # and --allow-scripts setup-agent-clis.sh uses, since the updaters below only update
+  # setup-agent-clis.sh uses, since the updaters below only update
   # what exists.
   local -a missing_clis=()
-  for cli in codex opencode pi; do
+  for cli in codex pi; do
     [[ -x "$agent_bin/$cli" ]] || missing_clis+=("$cli")
   done
   if (( ${#missing_clis[@]} )); then
     print -r -- ""
     print -r -- "━━━ Installing ${(j:, :)missing_clis} with the profile's npm ━━━"
     source "$repo/common/setup-agent-clis.sh"
-    if ! "$npm_bin" install -g --allow-scripts="$DEVSETUP_AGENT_NPM_ALLOW_SCRIPTS" "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
+    if ! "$npm_bin" install -g "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
       print -u2 "update-agents: installing the agent CLIs failed; continuing."
       failures=$((failures + 1))
     fi
@@ -119,17 +117,6 @@ update-agents() {
     print -r -- "━━━ End $label updater output ━━━"
   done
 
-  opencode_bin="$agent_bin/opencode"
-  print -r -- ""
-  print -r -- "━━━ OpenCode updater output ━━━"
-  if [[ ! -x "$opencode_bin" ]]; then
-    print -u2 "update-agents: OpenCode is not installed; skipping its update."
-  elif ! "$opencode_bin" upgrade --method npm; then
-    print -u2 "update-agents: OpenCode update failed; continuing."
-    failures=$((failures + 1))
-  fi
-  print -r -- "━━━ End OpenCode updater output ━━━"
-
   pi_bin="$agent_bin/pi"
   print -r -- ""
   print -r -- "━━━ Pi updater and extension output ━━━"
diff --git a/common/setup-agent-clis.sh b/common/setup-agent-clis.sh
index 23ae016..e815287 100644
--- a/common/setup-agent-clis.sh
+++ b/common/setup-agent-clis.sh
@@ -4,17 +4,15 @@
 #
 # Claude Code uses Anthropic's native installer: native installs update themselves and
 # avoid a duplicate npm-managed binary. omp (oh-my-pi) is its prebuilt binary, for the
-# same reason and because its npm package runs on Bun, not Node. Codex, OpenCode and Pi
-# are npm packages, installed
+# same reason and because its npm package runs on Bun, not Node. Codex and Pi are npm
+# packages, installed
 # with the Nix profile's npm into ~/.local/share/npm, because the profile's own prefix is
 # the store and read-only. update-agents (common/commands/update-agents.zsh) follows the
 # same rule for the updates afterwards; this is the install.
 #
-# --allow-scripts is REQUIRED as of npm 11.17: postinstall is blocked by default and npm
-# only emits a warning. Only opencode-ai has a postinstall in this set; codex and pi have
-# no install scripts and stay blocked. The option applies to this command only.
-DEVSETUP_AGENT_NPM_PACKAGES=(@openai/codex opencode-ai @earendil-works/pi-coding-agent)
-DEVSETUP_AGENT_NPM_ALLOW_SCRIPTS=opencode-ai
+# npm 11.17 blocks postinstall by default and only emits a warning. No package in this
+# set has install scripts, so they stay blocked.
+DEVSETUP_AGENT_NPM_PACKAGES=(@openai/codex @earendil-works/pi-coding-agent)
 DEVSETUP_AGENT_NPM_HOME_PREFIX="$HOME/.local/share/npm"
 
 # The native Claude Code. Returns 0 when a working executable is present afterwards.
@@ -59,7 +57,7 @@ setup_omp_native() {
     return 1
 }
 
-# Codex, OpenCode and Pi through the profile's npm, then the Pi packages from the
+# Codex and Pi through the profile's npm, then the Pi packages from the
 # reviewed list. Returns nonzero when anything failed; the caller decides whether that
 # stops it.
 setup_agent_clis() {
@@ -69,26 +67,26 @@ setup_agent_clis() {
     setup_claude_native || failures=$((failures + 1))
     setup_omp_native || failures=$((failures + 1))
 
-    [[ -x "$npm" ]] || { warn "the Home Manager profile has no npm — codex, opencode and pi skipped (setup_nix first)"; return 1; }
+    [[ -x "$npm" ]] || { warn "the Home Manager profile has no npm — codex and pi skipped (setup_nix first)"; return 1; }
     export npm_config_prefix="$DEVSETUP_AGENT_NPM_HOME_PREFIX"
     agent_bin="$npm_config_prefix/bin"
     mkdir -p "$agent_bin"
     ok "npm: $npm → $agent_bin"
 
-    if "$npm" install -g --allow-scripts="$DEVSETUP_AGENT_NPM_ALLOW_SCRIPTS" "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
-        ok "codex, opencode and pi installed"
+    if "$npm" install -g "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
+        ok "codex and pi installed"
     else
         warn "npm install of the agent CLIs failed"
         failures=$((failures + 1))
     fi
 
-    # A skipped postinstall leaves an install that looks successful and a binary that
-    # fails the next day, when it is used.
-    for cli in codex opencode pi; do
+    # An install that looks successful but whose binary cannot run fails the step now,
+    # not the next time the CLI is used.
+    for cli in codex pi; do
         if "$agent_bin/$cli" --version >/dev/null 2>&1; then
             ok "$cli works ($("$agent_bin/$cli" --version 2>&1 | head -1))"
         else
-            warn "$cli cannot run — postinstall was probably skipped; try: npm install -g --allow-scripts=<package> <package>"
+            warn "$cli cannot run — the install looks complete but the binary does not start; try: npm install -g <package>"
             failures=$((failures + 1))
         fi
     done
diff --git a/common/setup.sh b/common/setup.sh
index d040e6f..17aa63f 100644
--- a/common/setup.sh
+++ b/common/setup.sh
@@ -89,7 +89,7 @@ step "The system half: system-manager"
 setup_system "$ROOT" "$target" || warn "the system half is not switched; rerun setup.sh"
 
 # ---------------------------------------------------------------------------
-step "Agent CLIs: Claude Code, omp, Codex, OpenCode, Pi"
+step "Agent CLIs: Claude Code, omp, Codex, Pi"
 # ---------------------------------------------------------------------------
 source "$ROOT/common/setup-agent-clis.sh"
 setup_agent_clis "$ROOT" || warn "not every agent CLI is in place; see above"
diff --git a/nix/README.md b/nix/README.md
index 1ca4359..aedd385 100644
--- a/nix/README.md
+++ b/nix/README.md
@@ -57,7 +57,7 @@ differs per project belongs in that project's own flake, not here.
 - `agent-sandbox.nix` deploys the policy and profile JSON. The sandbox's groups, LAN
   filter and AppArmor profile are the system half's; `setup-agent-sandbox.sh` installs
   only its apt packages and probes Bubblewrap.
-- The npm-managed agent CLIs (Codex, OpenCode, Pi) are installed with the profile's npm
+- The npm-managed agent CLIs (Codex, Pi) are installed with the profile's npm
   into `~/.local/share/npm`, because the profile's own prefix is the store and read-only.
   The shell exports `NPM_CONFIG_PREFIX` to the same place, so a plain `npm install -g`
   works and lands on `PATH`. The profile comes ahead of `~/.local/bin` on `PATH`, so a
@@ -252,7 +252,7 @@ owns whole files, so an edit to a file the distribution owns stays a script:
 | --- | --- |
 | Claude Code | Anthropic's native installer into `~/.local/bin` |
 | omp | its prebuilt binary into `~/.local/bin`, by its own installer; the npm package runs on Bun, not Node |
-| Codex, OpenCode, Pi | the profile's npm into `~/.local/share/npm`, by `setup-agent-clis.sh` and `update-agents` |
+| Codex, Pi | the profile's npm into `~/.local/share/npm`, by `setup-agent-clis.sh` and `update-agents` |
 | `nvm` | not at all: the profile's `node` is the toolchain, and another version is a per-project flake |
 
 **Not in nixpkgs:** `vet` (safedep) and `gitops` (weaveworks).
diff --git a/nix/modules/agent-sandbox.nix b/nix/modules/agent-sandbox.nix
index 6714e2c..2eca85c 100644
--- a/nix/modules/agent-sandbox.nix
+++ b/nix/modules/agent-sandbox.nix
@@ -1,5 +1,5 @@
 # The agent sandbox: its code from the store (local.agent-sandbox) and the policy and
-# profiles it reads. It is opt-in: claude, codex, omp, pi and opencode started by name run
+# profiles it reads. It is opt-in: claude, codex, omp and pi started by name run
 # as they are, and `sandbox <harness>` (`sb`) starts one inside the boundary, with the
 # harness's own sandbox switched off per launch by the arguments policy.json names; no
 # harness configuration file is touched. Grants stay machine-local. The privileged half
diff --git a/nix/modules/shell.nix b/nix/modules/shell.nix
index 8bc55b3..c9adc77 100644
--- a/nix/modules/shell.nix
+++ b/nix/modules/shell.nix
@@ -128,10 +128,6 @@ in
       # (common/setup-agent-clis.sh), and anything installed with `npm install -g`.
       NPM_CONFIG_PREFIX = "${config.xdg.dataHome}/npm";
       PNPM_HOME = "${config.xdg.dataHome}/pnpm";
-      # OpenCode's experimental features, and a 10-minute bash tool timeout (the default
-      # is 2) so a docker build or a first gradle run fits.
-      OPENCODE_EXPERIMENTAL = "true";
-      OPENCODE_EXPERIMENTAL_BASH_DEFAULT_TIMEOUT_MS = "600000";
     };
 
     # In this order, ahead of the system's directories. The profile outranks ~/.local/bin:
diff --git a/scripts/checks/40-sandbox-policy.sh b/scripts/checks/40-sandbox-policy.sh
index 7adcd04..d0f0a9e 100644
--- a/scripts/checks/40-sandbox-policy.sh
+++ b/scripts/checks/40-sandbox-policy.sh
@@ -28,14 +28,14 @@ jq -e '
     and (.protected | type == "array" and length > 0 and all(.[]; startswith("/") or startswith("~/")))
     and (.maskInWorkspace | type == "array")
     and (.network.private | type == "array" and length > 0)
-    and (.harnesses | keys == ["claude", "codex", "omp", "opencode", "pi"])
+    and (.harnesses | keys == ["claude", "codex", "omp", "pi"])
     and all(.harnesses[];
         (.binary | type == "array" and length > 0)
         and (.state | type == "array" and length > 0)
         and (.readonly | type == "array")
         and (.env | type == "array"))
 ' "$sandbox/policy.json" >/dev/null \
-    || fail 'policy.json must describe claude, codex, omp, opencode and pi, list absolute or ~/ paths, and the private ranges.'
+    || fail 'policy.json must describe claude, codex, omp and pi, list absolute or ~/ paths, and the private ranges.'
 jq -e '.harnesses.pi.binary[0] == "~/.nix-profile/bin/pi"' "$sandbox/policy.json" >/dev/null \
     || fail 'the Pi sandbox must prefer the Nix wrapper so unmanaged extensions stay disabled.'
 # omp reads Pi's PI_CODING_AGENT_DIR as its own agent directory: passed in, it would
diff --git a/scripts/test-agent-sandbox-launch.sh b/scripts/test-agent-sandbox-launch.sh
index 8555b07..5dae208 100755
--- a/scripts/test-agent-sandbox-launch.sh
+++ b/scripts/test-agent-sandbox-launch.sh
@@ -211,15 +211,6 @@ rm -f "$workspace/env-hardlink.txt" "$workspace/.env.created-after" "$sibling/.e
     "$workspace/deep/1/2/3/4/5/6/7/.env" "$workspace/node_modules/pkg/.env"
 rmdir "$workspace/node_modules/pkg" "$workspace/node_modules" 2>/dev/null || true
 
-# A read-only settings file inside the workspace stays read-only.
-printf '{}\n' > "$workspace/opencode.json"
-(cd "$workspace" && OPENCODE_CONFIG="$workspace/opencode.json" DEVSETUP_AGENT_REAL_OPENCODE=/bin/bash \
-    bash "$launcher" --harness opencode -c 'set -eu; test -w .; if ( : >> opencode.json ) 2>/dev/null; then exit 10; fi')
-rm -f "$workspace/opencode.json"
-(cd "$workspace" && OPENCODE_CONFIG="$HOME/settings/opencode.jsonc" DEVSETUP_AGENT_REAL_OPENCODE=/bin/bash \
-    bash "$launcher" --harness opencode -c 'test -f "$OPENCODE_CONFIG" && test ! -d "$OPENCODE_CONFIG"')
-jq -e '. == {}' "$HOME/settings/opencode.jsonc" >/dev/null
-
 # Git metadata outside the workspace, as in a linked worktree, is mounted too.
 if command -v git >/dev/null 2>&1; then
     main_repo="$HOME/source/main-repo"
@@ -498,12 +489,11 @@ mkdir -p "$HOME/.local/bin"
 fake_cli="$HOME/.local/bin/fake-cli"
 printf '#!/usr/bin/env bash\necho "fake 1.0"\n' > "$fake_cli"
 chmod +x "$fake_cli"
-mkdir -p "$HOME/.claude" "$HOME/.codex" "$HOME/.local/share/opencode"
+mkdir -p "$HOME/.claude" "$HOME/.codex"
 printf '{}\n' > "$HOME/.claude/.credentials.json"
 printf '{}\n' > "$HOME/.codex/auth.json"
-printf '{}\n' > "$HOME/.local/share/opencode/auth.json"
 DEVSETUP_AGENT_REAL_CLAUDE="$fake_cli" DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_PI="$fake_cli" DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" \
+    DEVSETUP_AGENT_REAL_PI="$fake_cli" \
     DEVSETUP_AGENT_REAL_OMP="$fake_cli" bash "$sandbox" doctor > "$TEST_ROOT/doctor.out" 2>&1
 grep -q '^ *pi  *ok  *(fake 1.0)' "$TEST_ROOT/doctor.out"
 grep -q 'WARNING: no .*/.pi/agent/auth.json' "$TEST_ROOT/doctor.out"
@@ -518,7 +508,7 @@ grep -qE '^ *kubernetes +missing: .*/\.config/agent-mounts/kube' "$TEST_ROOT/doc
 grep -qE '^ *github +ready' "$TEST_ROOT/doctor.out"
 grep -qE '^ *ssh +ready' "$TEST_ROOT/doctor.out"
 if DEVSETUP_AGENT_REAL_CLAUDE="$fake_cli" DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_PI=/bin/false DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" \
+    DEVSETUP_AGENT_REAL_PI=/bin/false \
     DEVSETUP_AGENT_REAL_OMP="$fake_cli" bash "$sandbox" doctor > "$TEST_ROOT/doctor.out" 2>&1; then
     echo 'Agent sandbox doctor test failed: a harness that does not start was not reported.' >&2
     exit 1
@@ -527,10 +517,10 @@ grep -q '^ *pi  *FAIL' "$TEST_ROOT/doctor.out"
 printf '{}\n' > "$HOME/.pi/agent/auth.json"
 printf 'SQLite format 3\n' > "$HOME/.omp/agent/agent.db"
 DEVSETUP_AGENT_REAL_CLAUDE="$fake_cli" DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_PI="$fake_cli" DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" \
+    DEVSETUP_AGENT_REAL_PI="$fake_cli" \
     DEVSETUP_AGENT_REAL_OMP="$fake_cli" bash "$sandbox" doctor > "$TEST_ROOT/doctor.out" 2>&1
 ! grep -qE 'MISSING|FAIL' "$TEST_ROOT/doctor.out"
-[[ "$(grep -c '^ *credential *present (' "$TEST_ROOT/doctor.out")" -eq 5 ]]
+[[ "$(grep -c '^ *credential *present (' "$TEST_ROOT/doctor.out")" -eq 4 ]]
 
 # A preview of any shipped profile leaves the filesystem as it found it, missing mount
 # sources included, and reports what a run would have created instead.
@@ -605,7 +595,7 @@ fails_with 'not a directory' bash "$sandbox" status -C "$HOME/no-such-dir" pi
 
 # Status summarizes every harness from the current directory without starting anything.
 status="$(cd "$workspace" && DEVSETUP_AGENT_REAL_CLAUDE=/bin/false DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" bash "$sandbox" status)"
+    bash "$sandbox" status)"
 grep -q "^Workspace:  $workspace" <<<"$status"
 grep -q '^pi$' <<<"$status"
 grep -q 'state (rw)   ~/.pi/agent' <<<"$status"
diff --git a/scripts/test-sandbox-completion.zsh b/scripts/test-sandbox-completion.zsh
index 3cdbba3..316f800 100644
--- a/scripts/test-sandbox-completion.zsh
+++ b/scripts/test-sandbox-completion.zsh
@@ -43,10 +43,10 @@ offers() { (( ${offered[(Ie)$1]} )) || fail "$2: '$1' not offered (got: ${offere
 
 # The first word: the subcommands and the harnesses.
 complete_at sandbox ''
-for word in status doctor grant claude codex omp pi opencode hostnet; do offers "$word" 'first word'; done
+for word in status doctor grant claude codex omp pi hostnet; do offers "$word" 'first word'; done
 # After modifiers: harnesses and further modifiers, hostnet among them.
 complete_at sandbox offline ''
-for word in claude omp opencode hostnet profile; do offers "$word" 'after a modifier'; done
+for word in claude omp hostnet profile; do offers "$word" 'after a modifier'; done
 # A profile name after `profile`, from the profiles directory.
 complete_at sandbox profile ''
 offers servers 'profile name'; offers kubernetes 'profile name'
diff --git a/scripts/test-setup-steps.sh b/scripts/test-setup-steps.sh
index 0d12e5c..986bc00 100755
--- a/scripts/test-setup-steps.sh
+++ b/scripts/test-setup-steps.sh
@@ -207,7 +207,7 @@ grep -q 'has no npm' "$TEST_ROOT/out" || fail "the missing npm is not explained:
 printf '#!/bin/bash\necho "nix-npm $* prefix=${npm_config_prefix-<unset>}" >> "$CALLS"\n[[ "$1" == ls ]] && exit 1\nexit 0\n' > "$HOME/.nix-profile/bin/npm"
 chmod +x "$HOME/.nix-profile/bin/npm"
 mkdir -p "$HOME/.local/share/npm/bin"
-for cli in codex opencode pi; do
+for cli in codex pi; do
     printf '#!/bin/bash\necho "home-npm %s $*" >> "$CALLS"\n[[ "$1" == --version ]] && echo "%s 2.0"\nexit 0\n' "$cli" "$cli" > "$HOME/.local/share/npm/bin/$cli"
     chmod +x "$HOME/.local/share/npm/bin/$cli"
 done
@@ -216,15 +216,15 @@ setup_agent_clis "$TEST_ROOT/repo" > "$TEST_ROOT/out" 2>&1 || fail "setup_agent_
 not_called 'curl -fsSL https://claude.ai/install.sh'
 not_called 'curl -fsSL https://omp.sh/install'
 grep -Fq "npm: $HOME/.nix-profile/bin/npm → $HOME/.local/share/npm/bin" "$TEST_ROOT/out" || fail "the npm in use is not reported"
-called "nix-npm install -g --allow-scripts=opencode-ai @openai/codex opencode-ai @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm"
+called "nix-npm install -g @openai/codex @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm"
 called 'home-npm pi install npm:pi-mcp-adapter'
 called 'home-npm pi install git:github.com/example/ext'
-for cli in codex opencode pi; do called "home-npm $cli --version"; done
+for cli in codex pi; do called "home-npm $cli --version"; done
 grep -Eq '^at=[0-9]+$' "$XDG_CACHE_HOME/devsetup/agents-updated" || fail "agents-updated record"
 # A CLI that cannot run is reported and fails the step.
-printf '#!/bin/bash\nexit 1\n' > "$HOME/.local/share/npm/bin/opencode"
-setup_agent_clis "$TEST_ROOT/repo" > "$TEST_ROOT/out" 2>&1 && fail "broken opencode not reported"
-grep -q 'opencode cannot run' "$TEST_ROOT/out" || fail "broken opencode message"
+printf '#!/bin/bash\nexit 1\n' > "$HOME/.local/share/npm/bin/codex"
+setup_agent_clis "$TEST_ROOT/repo" > "$TEST_ROOT/out" 2>&1 && fail "broken codex not reported"
+grep -q 'codex cannot run' "$TEST_ROOT/out" || fail "broken codex message"
 
 # ── The warning summary ─────────────────────────────────────────────────────────────
 # Without a log, warn only prints. With one, every warn is kept, a subshell's and a child
diff --git a/scripts/test-update-agents.zsh b/scripts/test-update-agents.zsh
index 183a4ce..ca408d0 100644
--- a/scripts/test-update-agents.zsh
+++ b/scripts/test-update-agents.zsh
@@ -25,7 +25,7 @@ printf '%s\n' '# maintained packages' 'npm:pi-mcp-adapter' \
 printf '#!/usr/bin/env bash\nprintf "npm %%s prefix=%%s\\n" "$*" "${npm_config_prefix-<unset>}" >> "$UPDATE_LOG"\nexit 0\n' > "$nix_bin/npm"
 printf '#!/usr/bin/env bash\necho v99\n' > "$nix_bin/node"
 
-for cli in codex opencode pi; do
+for cli in codex pi; do
   cat > "$home_npm/$cli" <<'EOF'
 #!/usr/bin/env bash
 printf '%s %s\n' "$(basename "$0")" "$*" >> "$UPDATE_LOG"
@@ -77,8 +77,8 @@ setup_agent_sandbox() {
 }
 EOF
 
-chmod +x "$TEST_ROOT/bin"/{codex,claude,omp,curl,opencode,pi} "$nix_bin"/{npm,node} \
-  "$home_npm"/{codex,opencode,pi} "$HOME/.local/bin"/{claude,omp}
+chmod +x "$TEST_ROOT/bin"/{codex,claude,omp,curl,pi} "$nix_bin"/{npm,node} \
+  "$home_npm"/{codex,pi} "$HOME/.local/bin"/{claude,omp}
 export PATH="$TEST_ROOT/bin:/usr/bin:/bin"
 
 add-zsh-hook() { :; }   # the precmd hooks never fire in a script; keep the calls harmless
@@ -103,7 +103,6 @@ for expected in \
   'codex update' \
   'claude update' \
   'omp update' \
-  'opencode upgrade --method npm' \
   'pi update --all' \
   'pi install npm:pi-mcp-adapter' \
   'pi install git:github.com/example/pi-extension' \
@@ -133,7 +132,6 @@ for section in \
   'Codex updater output' \
   'Claude Code updater output' \
   'omp updater output' \
-  'OpenCode updater output' \
   'Pi updater and extension output'; do
   grep -Fq "━━━ $section ━━━" "$TEST_ROOT/output.log" || {
     print -u2 "update-agents test failed: missing '$section' output boundary."
@@ -221,7 +219,7 @@ done
 rm "$home_npm/codex"
 : > "$UPDATE_LOG"
 update-agents > "$TEST_ROOT/output-missing.log"
-grep -Fxq "npm install -g --allow-scripts=opencode-ai @openai/codex opencode-ai @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm" "$UPDATE_LOG" || {
+grep -Fxq "npm install -g @openai/codex @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm" "$UPDATE_LOG" || {
   print -u2 "update-agents test failed: a missing CLI was not installed: $(cat "$UPDATE_LOG")"
   exit 1
 }
diff --git a/windows11/CHEATSHEET.md b/windows11/CHEATSHEET.md
index 68d2ef4..71a630d 100644
--- a/windows11/CHEATSHEET.md
+++ b/windows11/CHEATSHEET.md
@@ -67,7 +67,7 @@ tmux runs in WSL, not native PowerShell — its bindings are in the Linux
 | k8s      | `k` · `kc`/`kn` · `kgn` · `k9s`       | `kc`/`kn` = kubectx/kubens                 |
 | docker   | `d` · `dc` · `drm`/`drmf` · `n`       | `n` = nerdctl                              |
 | devsetup | `profile-update` / `update-profile`   | pull `main` into the runtime clone and deploy |
-| devsetup | `update-agents` / `agents-update`     | install or update Claude Code, omp, Codex, OpenCode, Pi and its packages, and ketch |
+| devsetup | `update-agents` / `agents-update`     | install or update Claude Code, omp, Codex, Pi and its packages, and ketch |
 
 ## Tips
 
diff --git a/windows11/install.ps1 b/windows11/install.ps1
index 9ad3093..2e21399 100644
--- a/windows11/install.ps1
+++ b/windows11/install.ps1
@@ -29,7 +29,7 @@ $winget = @(
     # --exact is case-sensitive. winget also trails the Linux side — 0.7.1 against the
     # 0.8.1 in nixpkgs.
     @{ id = 'Terrastruct.D2';          cmd = 'd2'       }   # diagram scripting language
-    @{ id = 'OpenJS.NodeJS.LTS';       cmd = 'node'     }   # npm, for Codex, OpenCode and Pi
+    @{ id = 'OpenJS.NodeJS.LTS';       cmd = 'node'     }   # npm, for Codex and Pi
     @{ id = 'glzr-io.glazewm';         cmd = 'glazewm'  }   # keyboard-driven tiling window manager
     @{ id = 'glzr-io.zebar';           cmd = 'zebar'    }   # GlazeWM workspace/status bar
 )
@@ -122,7 +122,7 @@ if (-not (Get-Command choco -ErrorAction SilentlyContinue)) {
 
 Write-Host ''
 
-# --- Agent CLIs: Claude Code and omp natively, Codex, OpenCode and Pi from npm, and ketch ---
+# --- Agent CLIs: Claude Code and omp natively, Codex and Pi from npm, and ketch ---
 # update-agents (profile.d/33-agent-update.ps1) installs what is missing and updates the
 # rest, so a re-run is the same path as the update. Pi's packages come from
 # common/pi/packages; the pinned auth extension and models.json are deploy.ps1's.
@@ -139,7 +139,7 @@ $env:Path = @(
 . $agentUpdate
 update-agents
 if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
-    Write-Host '  ! npm not found — open a new shell after Node.js installs and re-run install.ps1 (Codex, OpenCode and Pi not installed)' -ForegroundColor Yellow
+    Write-Host '  ! npm not found — open a new shell after Node.js installs and re-run install.ps1 (Codex and Pi not installed)' -ForegroundColor Yellow
 }
 
 Write-Host ''
diff --git a/windows11/profile.d/33-agent-update.ps1 b/windows11/profile.d/33-agent-update.ps1
index 4b0da0c..911070e 100644
--- a/windows11/profile.d/33-agent-update.ps1
+++ b/windows11/profile.d/33-agent-update.ps1
@@ -2,13 +2,13 @@
 # ===========================================================
 # Counterpart of nix/modules/pi.nix and common/commands/update-agents.zsh. Claude Code
 # and omp use their native installers and updaters (omp's prebuilt binary, since its npm
-# package runs on Bun); Codex, OpenCode and Pi are npm packages under
+# package runs on Bun); Codex and Pi are npm packages under
 # %APPDATA%\npm, the prefix of the Node.js that install.ps1 installs. ketch, the agents'
 # search and docs tool, is a release zip (Update-DevsetupKetch); on Linux it is the Nix
 # profile's and moves with the lock.
 
 if (-not $Global:DevsetupCacheDir) { $Global:DevsetupCacheDir = Join-Path $env:LOCALAPPDATA 'devsetup' }  # install.ps1 loads this file alone
-$Global:DevsetupAgentNpmPackages = @('@openai/codex', 'opencode-ai', '@earendil-works/pi-coding-agent')
+$Global:DevsetupAgentNpmPackages = @('@openai/codex', '@earendil-works/pi-coding-agent')
 
 # The real Pi, past this function: npm's shim is pi.cmd, an Application.
 function global:Get-DevsetupRealPi {
@@ -122,7 +122,7 @@ function global:Update-DevsetupKetch {
 
 function global:update-agents {
     if ($args.Count -gt 0) {
-        Write-Error 'usage: update-agents    # update Claude Code, omp, Codex, OpenCode, Pi, the Pi packages and ketch'
+        Write-Error 'usage: update-agents    # update Claude Code, omp, Codex, Pi, the Pi packages and ketch'
         return
     }
     $failures = 0
@@ -149,16 +149,14 @@ function global:update-agents {
         catch { Write-Warning "update-agents: omp install failed ($($_.Exception.Message)); continuing."; $failures++ }
     }
 
-    Write-Host '━━━ Codex, OpenCode and Pi ━━━' -ForegroundColor Cyan
+    Write-Host '━━━ Codex and Pi ━━━' -ForegroundColor Cyan
     if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
         Write-Warning 'update-agents: npm not found; run install.ps1 and open a new shell.'
         $failures++
     } else {
         # Installing the latest also updates, through the one channel that installed them.
         $env:npm_config_fund = 'false'; $env:npm_config_audit = 'false'
-        # opencode-ai's postinstall is blocked by default as of npm 11.17 and leaves a binary that
-        # looks installed; it is the one script this set needs (setup-agent-clis.sh does the same).
-        npm install -g --allow-scripts=opencode-ai @($Global:DevsetupAgentNpmPackages | ForEach-Object { "$_@latest" })
+        npm install -g @($Global:DevsetupAgentNpmPackages | ForEach-Object { "$_@latest" })
         if ($LASTEXITCODE -ne 0) { Write-Warning 'update-agents: npm install of the agent CLIs failed; continuing.'; $failures++ }
     }
 
```

## Candidate B: final message to the user
```text
Done — committed as `5fd7cff` (24 files, +101/−136). And to answer the follow-up: **no, OpenCode was not installed via Nix.** It was an npm package (`opencode-ai`) installed with the Nix *profile's npm* into `~/.local/share/npm` by `setup-agent-clis.sh`, and updated by `opencode upgrade --method npm` through `update-agents` (Windows: npm under `%APPDATA%\npm`). Nix only supplied the toolchain — `NPM_CONFIG_PREFIX` in `shell.nix`, plus the `OPENCODE_EXPERIMENTAL*` session variables and the sandbox policy entry, all now removed. `nixpkgs-unstable` does package opencode, but only as a "move the agent CLIs to Nix someday" note in TODO.md, which now lists three packages, not four.

What was cut:

- **Install/update**: `opencode-ai` removed from `DEVSETUP_AGENT_NPM_PACKAGES` and the whole `--allow-scripts=opencode-ai` escape (only opencode had a postinstall, so nothing needs it anymore) in `setup-agent-clis.sh`, `update-agents.zsh`, `33-agent-update.ps1` and both installers' messaging.
- **Sandbox**: the `opencode` harness entry in `policy.json`, the completion lists, the usage strings in `sandbox.sh`/`00-preflight.sh`, and the `opencode:upgrade` host-maintenance refusal case. `40-sandbox-policy.sh` now requires exactly `claude, codex, omp, pi`.
- **Config**: `OPENCODE_EXPERIMENTAL`/`..._BASH_DEFAULT_TIMEOUT_MS` session variables removed from `shell.nix`; `OPENCODE_CONFIG` allowlist mentions gone.
- **Tests**: the two launcher tests that used opencode as their vehicle (read-only settings inside the workspace; missing `.json` state created with `{}`) now drive the same properties through the **claude** harness, so that coverage is kept; the doctor's auth-file count went 5 → 4; the broken-CLI check now uses codex.
- **Docs**: AGENTS.md, USAGE.md, CHEATSHEET.md (both), TODO.md, nix/README.md, and the sandbox README/REFERENCE, including "five CLI process trees" → four.

Verification (all in this checkout, no deploys/switches):
- `scripts/validate.sh --checks`: all 5 stages pass, including the new 4-harness policy check and the PowerShell parse check.
- `test-setup-steps`, `test-update-agents`, `test-sandbox-completion` pass; `test-agent-sandbox-launch` passes in full when the ambient `PI_CODING_AGENT_DIR` from this machine's own deployed shell is cleared (CI-like environment), covering the converted Claude fragment and the 4-harness doctor.
- `nix flake check` passes: formatting (nixfmt), both halves of every host evaluate, and every host's zsh commands still find their tools.
- The three failures a plain `validate.sh` shows on *this* machine (`test-agent-sandbox-launch`, `test-deploy(-checklist)`) fail identically at the base commit — container lacks `setgid` for `sg` and leaks this machine's real `PI_CODING_AGENT_DIR` — so they're environmental, not from this change.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/AGENTS.md b/AGENTS.md
index eac0294..97ffe41 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -61,8 +61,8 @@ silently writes to a keyfile backend GNOME never reads — and `gsettings get` t
 confirms its own write. Call `/usr/bin/gsettings` by absolute path and verify with
 `dconf read`. The same class of problem is why Bubblewrap and socat come from apt and
 never from a Nix module: the sandbox and its AppArmor profile use `/usr/bin` by
-absolute path, and a profile copy would be the one every other caller finds. Codex,
-OpenCode and Pi are npm packages installed with the profile's npm into
+absolute path, and a profile copy would be the one every other caller finds. Codex
+and Pi are npm packages installed with the profile's npm into
 `~/.local/share/npm`, since the profile's own prefix is the read-only store.
 
 **Home Manager writes GNOME's settings on every switch** (`nix/modules/gnome.nix`). A
diff --git a/CHEATSHEET.md b/CHEATSHEET.md
index 900d2a1..75ffd86 100644
--- a/CHEATSHEET.md
+++ b/CHEATSHEET.md
@@ -11,7 +11,7 @@ own sheet: [windows11/CHEATSHEET.md](windows11/CHEATSHEET.md).
 | `profile-update` (`update-profile`) | deploy `main` of the flake (`nix run …#deploy`), list the version changes, reload the shell |
 | `profile-update --latest` | update nixpkgs on `main` now (CI validates and merges), then deploy |
 | `profile-update log` | every deploy's version changes, dependencies included |
-| `update-agents` (`agents-update`) | update Claude Code, omp, Codex, OpenCode, Pi and the Pi packages |
+| `update-agents` (`agents-update`) | update Claude Code, omp, Codex, Pi and the Pi packages |
 | `sandbox`, `sb` | run, inspect and open up the agent sandbox; `sandbox` alone prints the usage |
 | `sb <harness>` | the harness inside the sandbox: workspace, host network minus the LAN; the harness by name runs unsandboxed |
 | `sb status [-C <dir>]` · `sb doctor` · `sb net` | the plan from a directory · boundary, harness startup, profiles · requested, installed, live |
diff --git a/TODO.md b/TODO.md
index 13f16eb..19feced 100644
--- a/TODO.md
+++ b/TODO.md
@@ -6,8 +6,8 @@ a change follows are in `.agents/skills/nix-devsetup/SKILL.md`.
 
 ## The agent CLIs from Nix
 
-All four are packaged in `nixpkgs-unstable` (`claude-code`, `codex`, `opencode`,
-`pi-coding-agent`), so they could come from `unstable` and move with the
+All three are packaged in `nixpkgs-unstable` (`claude-code`, `codex`, `pi-coding-agent`),
+so they could come from `unstable` and move with the
 `flake.lock` update; the lag is nixpkgs' update cadence, days rather than hours.
 `claude-code` is unfree and goes into `unfreeAllowed`. That removes
 `setup-agent-clis.sh`, the npm prefix and its `NPM_CONFIG_PREFIX`, the npm paths in
diff --git a/USAGE.md b/USAGE.md
index 714c4d1..067dd07 100644
--- a/USAGE.md
+++ b/USAGE.md
@@ -160,7 +160,7 @@ before the session starts, `setx DEVSETUP_RUNTIME_REPO <path>` and then a new Po
 because `profile.d/31-profile-update.ps1` reads it while the profile loads.
 
 The agent CLIs are updated separately, on Linux: `update-agents` (also `agents-update`)
-updates Claude Code, omp, Codex, OpenCode, Pi and the Pi packages, refreshes the sandbox
+updates Claude Code, omp, Codex, Pi and the Pi packages, refreshes the sandbox
 runtime, and runs `sandbox doctor`. It prints the toolchain it is about to use first —
 which `node` and `npm`, the global prefix, and the path of each CLI. New shells nudge
 after seven days; `DEVSETUP_AGENT_UPDATE_NUDGE_DAYS=0` in `~/.zshrc.local` turns that
@@ -170,8 +170,8 @@ seven days (`DEVSETUP_AGENT_UPDATE_NUDGE_DAYS=0` as an environment variable turn
 off). A `pi` function in `profile.d/33-agent-update.ps1` starts Pi like the Nix wrapper.
 On Linux ketch is a Nix package and moves with the lock, through `profile-update`.
 
-`update-agents` is the supported path. Inside the sandbox `claude update`, `codex update`,
-`opencode upgrade` and `pi update` are refused with that instruction, because the tool
+`update-agents` is the supported path. Inside the sandbox `claude update`, `codex update`
+and `pi update` are refused with that instruction, because the tool
 prefix is mounted read-only there, rather than left to fail inside npm. Run it from a
 terminal on the host: from a sandboxed session it refuses for the same reason.
 
@@ -183,7 +183,7 @@ terminal on the host: from a sandboxed session it refuses for the same reason.
 
 ## The agent CLIs
 
-On Linux, `claude`, `codex`, `omp`, `pi` and `opencode` run as they are when started by
+On Linux, `claude`, `codex`, `omp` and `pi` run as they are when started by
 name. `sandbox <harness>` (`sb <harness>`) starts one inside a Bubblewrap boundary: the
 agent sees the directory it was started in, its own state, and the tool runtimes. The
 rest of the machine, every credential store included, does not exist inside, and the
@@ -404,7 +404,7 @@ nothing else, so this is the list a reinstall has to deal with — and the one
 | `~/.config/agent-mounts/` | copies the sandbox mounts, rewritten at every setup and sync | disposable |
 | `~/.pi/agent/models.json`, `mcp.json` | Pi's providers with their keys, and its MCP servers; omp reads the same providers through `~/.omp/agent/models.yml`, a link deploy makes | back up, or start from the baseline deploy puts there and put the keys in |
 | `~/.config/ketch/` | ketch's backends, keys and tag index | back up, or set again |
-| `~/.claude` and `~/.claude.json`, `~/.codex`, `~/.omp`, `~/.pi/agent`, `~/.config/opencode` and `~/.local/share/opencode` and `~/.local/state/opencode` | harness sessions and credentials — the `state` lists in `policy.json`, which is the authority; `CLAUDE_CONFIG_DIR`, `CODEX_HOME`, `PI_CODING_AGENT_DIR` and `OPENCODE_CONFIG` move them | log in again, or back up to keep the history |
+| `~/.claude` and `~/.claude.json`, `~/.codex`, `~/.omp`, `~/.pi/agent` | harness sessions and credentials — the `state` lists in `policy.json`, which is the authority; `CLAUDE_CONFIG_DIR`, `CODEX_HOME` and `PI_CODING_AGENT_DIR` move them | log in again, or back up to keep the history |
 | `~/.config/token-usage/.env` | the Langfuse keys | back up, or fetch them again |
 | `~/.cache/devsetup/` | the update check's result and timestamps | disposable |
 
diff --git a/common/agent-sandbox/README.md b/common/agent-sandbox/README.md
index 88dda70..fa01311 100644
--- a/common/agent-sandbox/README.md
+++ b/common/agent-sandbox/README.md
@@ -1,11 +1,11 @@
 # Agent sandbox
 
-On Linux and WSL2, `sandbox <harness>` starts `claude`, `codex`, `omp`, `pi`, or `opencode`
+On Linux and WSL2, `sandbox <harness>` starts `claude`, `codex`, `omp` or `pi`
 inside a Bubblewrap boundary; started by name they run as they are. That boundary is the
 contract, and the harnesses' own sandboxes are switched off inside it. Native Windows is
 out of scope.
 
-The design is three pieces, not one: Bubblewrap around the five Linux CLI process trees,
+The design is three pieces, not one: Bubblewrap around the four Linux CLI process trees,
 nftables for the LAN filter, and — separately — VS Code's own Copilot terminal sandbox.
 
 Home Manager installs `policy.json` and `profiles/` under `~/.config/devsetup/agent-sandbox`;
@@ -27,7 +27,7 @@ that filter.
 
 ```mermaid
 flowchart LR
-    T["Your terminal"] --> SB["sandbox · sb<br/>claude · codex · omp · pi · opencode"]
+    T["Your terminal"] --> SB["sandbox · sb<br/>claude · codex · omp · pi"]
     SB --> PLAN["launch plan<br/>mounts · environment · network position<br/>computed by explain and status too"]
     PLAN --> BW["Bubblewrap<br/>the harness and every process it starts"]
     BW -. "traffic leaves under a group" .-> NFT["nftables<br/>LAN filter, kill switch"]
@@ -69,7 +69,6 @@ Not "the settings file" — the entry per harness, and why it differs:
 | `codex` | `~/.codex` | nothing. Codex's sandbox choice arrives on the command line, so its `config.toml` stays writable — and that file can name MCP server commands, so a sandboxed session can leave something a later one runs |
 | `omp` | `~/.omp` | `~/.omp/agent/extensions`, `hooks` and `tools` — code it loads — and Pi's `models.json`, which omp's `models.yml` links to: the providers and keys, and nothing else of Pi's state; `config.yml` and the plugins stay writable, as Pi's settings and packages do. A named profile (`--profile`) keeps its code under `~/.omp/profiles/`, which stays writable. `PI_CODING_AGENT_DIR` is never passed: omp reads Pi's variable as its own agent directory |
 | `pi` | `~/.pi/agent` | `~/.pi/agent/extensions` — the extension directory, not the settings file: extensions are code, settings are not |
-| `opencode` | `~/.config/opencode`, `~/.local/share/opencode`, `~/.local/state/opencode` | `~/.config/opencode/opencode.json` and `opencode.jsonc`, and whatever `OPENCODE_CONFIG` names |
 
 A `readonly` entry is only mounted when the file already exists: on a fresh machine, or
 after a harness's configuration root moves, the first session can create it and only the
@@ -83,7 +82,7 @@ extension directories that are not on the read-only list above, which Pi's `exte
 is and the others are not. The boundary limits what a session can reach, not what it can
 leave behind for the next one. devsetup never changes whether a harness asks
 before it acts — but where those settings share a file the boundary mounts read-only, as
-Claude's `settings.json` and OpenCode's `opencode.json`/`.jsonc` do, a sandboxed session
+Claude's `settings.json` does, a sandboxed session
 cannot change them either. The harness started by name, outside the sandbox, is where
 those are changed.
 
diff --git a/common/agent-sandbox/REFERENCE.md b/common/agent-sandbox/REFERENCE.md
index 1e8a5ea..6ab2590 100644
--- a/common/agent-sandbox/REFERENCE.md
+++ b/common/agent-sandbox/REFERENCE.md
@@ -42,7 +42,7 @@ is not a mode: it is the harness started by name.
 "off" is the harness's `args` in `policy.json`, prepended to each sandboxed launch: Claude
 gets `--settings '{"sandbox":{"enabled":false}}'`, which outranks its user settings, and
 Codex `--sandbox danger-full-access` unless the caller passed a sandbox choice of its own.
-Pi, omp and OpenCode have no sandbox to switch off. No harness configuration file is
+Pi and omp have no sandbox to switch off. No harness configuration file is
 edited, so the harness started by name keeps its own sandbox setting.
 
 ## Launcher
@@ -143,8 +143,8 @@ with mode 700, a JSON file containing `{}`, a TOML file empty. `status` and `exp
 create nothing and list those paths instead. `protected` lists the credential stores no mount root may touch; a
 malformed entry refuses every launch. A path may start
 with `${VAR:-default}`, which takes the variable's value when it is set and the default
-otherwise; an empty result skips the entry. That is how `CLAUDE_CONFIG_DIR`, `CODEX_HOME`,
-`PI_CODING_AGENT_DIR`, and `OPENCODE_CONFIG` select the mounted state. `network.private` are the ranges the filtered groups are refused —
+otherwise; an empty result skips the entry. That is how `CLAUDE_CONFIG_DIR`, `CODEX_HOME` and
+`PI_CODING_AGENT_DIR` select the mounted state. `network.private` are the ranges the filtered groups are refused —
 the default group and a profile's own; `agent-sandbox-hostnet` is rendered with no rules
 at all, because `hostnet` asks for the host's network. `network.internal` are the hosts
 every filtered group may still reach. Both are rendered into the LAN filter, and a name in
@@ -201,7 +201,7 @@ commands and is writable; so is any plugin or extension directory the list does
 name — Pi's `extensions` and omp's `extensions`, `hooks` and `tools` are on it, the other harnesses have no such entry. The boundary limits
 what a session reaches, not what it leaves for the next one. devsetup changes no approval setting; whether a
 sandboxed session can change one depends on whether it shares a file with something on
-the read-only list, which it does for Claude and OpenCode and does not for Codex, omp and Pi.
+the read-only list, which it does for Claude and does not for Codex, omp and Pi.
 
 **Workspace masking is by file name, at launch.** `maskInWorkspace` names are bound over
 with `/dev/null` in one pass before the harness starts, so a hardlink under another name,
diff --git a/common/agent-sandbox/completion.zsh b/common/agent-sandbox/completion.zsh
index 30afb0a..dce18b8 100644
--- a/common/agent-sandbox/completion.zsh
+++ b/common/agent-sandbox/completion.zsh
@@ -5,7 +5,7 @@
 # profiles Home Manager links.
 local profiles_dir="${XDG_CONFIG_HOME:-$HOME/.config}/devsetup/agent-sandbox/profiles"
 local -a harnesses modifiers commands profiles
-harnesses=(claude codex omp pi opencode)
+harnesses=(claude codex omp pi)
 modifiers=(offline hostnet profile)
 commands=(
   'status:what each agent can reach from this directory'
@@ -45,7 +45,7 @@ while (( i < CURRENT )); do
     profile)
       if (( CURRENT == i + 1 )); then _describe 'profile' profiles; return; fi
       (( i += 2 )) ;;
-    claude|codex|omp|pi|opencode) _default; return ;;
+    claude|codex|omp|pi) _default; return ;;
     *) return ;;
   esac
 done
diff --git a/common/agent-sandbox/launch.d/00-preflight.sh b/common/agent-sandbox/launch.d/00-preflight.sh
index 4ab72a8..393d745 100644
--- a/common/agent-sandbox/launch.d/00-preflight.sh
+++ b/common/agent-sandbox/launch.d/00-preflight.sh
@@ -9,7 +9,7 @@
 # The harness comes from sandbox.sh's --harness; mode, profile and explain through the
 # environment. explain is 0 (run), 1 (text) or json.
 launch_preflight() {
-    [[ "${1:-}" == --harness && $# -ge 2 ]] || die 'expected --harness <claude|codex|omp|pi|opencode>'
+    [[ "${1:-}" == --harness && $# -ge 2 ]] || die 'expected --harness <claude|codex|omp|pi>'
     harness="$2"
     shift 2
     forward_args=("$@")
@@ -43,7 +43,7 @@ launch_preflight() {
 launch_refuse_host_maintenance() {
     local replaces_cli=0 arg
     case "$harness:${forward_args[0]:-}" in
-        claude:update|claude:install|codex:update|opencode:upgrade) replaces_cli=1 ;;
+        claude:update|claude:install|codex:update) replaces_cli=1 ;;
         omp:update)
             replaces_cli=1
             for arg in "${forward_args[@]:1}"; do
diff --git a/common/agent-sandbox/policy.json b/common/agent-sandbox/policy.json
index 267c5c1..018e458 100644
--- a/common/agent-sandbox/policy.json
+++ b/common/agent-sandbox/policy.json
@@ -156,28 +156,6 @@
       ],
       "env": [],
       "auth": "~/.omp/agent/agent.db"
-    },
-    "opencode": {
-      "binary": [
-        "~/.local/share/npm/bin/opencode"
-      ],
-      "state": [
-        "~/.config/opencode",
-        "~/.local/share/opencode",
-        "~/.local/state/opencode",
-        "${OPENCODE_CONFIG:-}"
-      ],
-      "readonly": [
-        "~/.config/opencode/opencode.json",
-        "~/.config/opencode/opencode.jsonc",
-        "${OPENCODE_CONFIG:-}"
-      ],
-      "env": [
-        "OPENCODE_CONFIG",
-        "OPENCODE_EXPERIMENTAL",
-        "OPENCODE_EXPERIMENTAL_BASH_DEFAULT_TIMEOUT_MS"
-      ],
-      "auth": "~/.local/share/opencode/auth.json"
     }
   }
 }
diff --git a/common/agent-sandbox/sandbox.sh b/common/agent-sandbox/sandbox.sh
index 1d9bdc8..1a1e340 100755
--- a/common/agent-sandbox/sandbox.sh
+++ b/common/agent-sandbox/sandbox.sh
@@ -19,7 +19,7 @@ sandbox — run an agent CLI inside the Bubblewrap boundary
 
 Run (the choice applies to this launch only; the harness by name runs unsandboxed):
   sandbox <harness> [args]                  workspace + host network minus the LAN
-                                            harness: claude | codex | omp | pi | opencode
+                                            harness: claude | codex | omp | pi
   sandbox offline <harness> [args]          same files, no network at all
   sandbox hostnet <harness> [args]          same files, unfiltered host network
   sandbox profile <name> <harness> [args]   add a profile's mounts and variables
diff --git a/common/commands/update-agents.zsh b/common/commands/update-agents.zsh
index 2d78831..fa07868 100644
--- a/common/commands/update-agents.zsh
+++ b/common/commands/update-agents.zsh
@@ -5,9 +5,8 @@
 # updates; profile-update deploys configuration only. Each CLI owns its update
 # mechanism, so its installation channel is preserved:
 #   - Claude Code via its native installer; omp via `omp update`, which replaces its
-#     prebuilt binary in place; Codex via `codex update`;
-#     OpenCode via `opencode upgrade --method npm`; Pi via `pi update --all`
-#   - the npm behind the last three is the Nix profile's, with the CLIs under
+#     prebuilt binary in place; Codex via `codex update`; Pi via `pi update --all`
+#   - the npm behind the last two is the Nix profile's, with the CLIs under
 #     ~/.local/share/npm, as setup-agent-clis.sh installs them
 #   - the Pi packages listed in common/pi/packages (pi install is idempotent)
 #   - the sandbox's apt packages via setup_agent_sandbox (Bubblewrap, socat), and a
@@ -21,11 +20,11 @@ zmodload -F zsh/datetime p:EPOCHSECONDS 2>/dev/null
 update-agents() {
   # The tooling of the deployed generation (local.agent-sandbox), in the repository's layout.
   local repo="${DEVSETUP_SHARE:?update-agents: DEVSETUP_SHARE is not set}"
-  local cli label executable line pi_bin opencode_bin npm_bin agent_bin path_front
+  local cli label executable line pi_bin npm_bin agent_bin path_front
   local failures=0
 
   if [[ $# -gt 0 ]]; then
-    print -u2 'usage: update-agents    # update Claude Code, omp, Codex, OpenCode, Pi and the Pi packages'
+    print -u2 'usage: update-agents    # update Claude Code, omp, Codex, Pi and the Pi packages'
     return 2
   fi
   # The updaters write to the tool prefix, which is read-only inside the boundary. From
@@ -61,24 +60,22 @@ update-agents() {
       claude "Claude Code" "$HOME/.local/bin/claude" \
       omp "omp" "$HOME/.local/bin/omp" \
       codex "Codex" "$agent_bin/codex" \
-      opencode "OpenCode" "$agent_bin/opencode" \
       pi "Pi" "$agent_bin/pi"; do
     printf '  %-12s %s\n' "$cli" "$( [[ -x $executable ]] && print -r -- "$executable" || print -r -- "$executable (not installed)" )"
   done
   print -r -- "━━━ End toolchain ━━━"
 
   # A repair: a CLI missing from the prefix is installed first, with the package list
-  # and --allow-scripts setup-agent-clis.sh uses, since the updaters below only update
-  # what exists.
+  # setup-agent-clis.sh uses, since the updaters below only update what exists.
   local -a missing_clis=()
-  for cli in codex opencode pi; do
+  for cli in codex pi; do
     [[ -x "$agent_bin/$cli" ]] || missing_clis+=("$cli")
   done
   if (( ${#missing_clis[@]} )); then
     print -r -- ""
     print -r -- "━━━ Installing ${(j:, :)missing_clis} with the profile's npm ━━━"
     source "$repo/common/setup-agent-clis.sh"
-    if ! "$npm_bin" install -g --allow-scripts="$DEVSETUP_AGENT_NPM_ALLOW_SCRIPTS" "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
+    if ! "$npm_bin" install -g "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
       print -u2 "update-agents: installing the agent CLIs failed; continuing."
       failures=$((failures + 1))
     fi
@@ -119,17 +116,6 @@ update-agents() {
     print -r -- "━━━ End $label updater output ━━━"
   done
 
-  opencode_bin="$agent_bin/opencode"
-  print -r -- ""
-  print -r -- "━━━ OpenCode updater output ━━━"
-  if [[ ! -x "$opencode_bin" ]]; then
-    print -u2 "update-agents: OpenCode is not installed; skipping its update."
-  elif ! "$opencode_bin" upgrade --method npm; then
-    print -u2 "update-agents: OpenCode update failed; continuing."
-    failures=$((failures + 1))
-  fi
-  print -r -- "━━━ End OpenCode updater output ━━━"
-
   pi_bin="$agent_bin/pi"
   print -r -- ""
   print -r -- "━━━ Pi updater and extension output ━━━"
diff --git a/common/setup-agent-clis.sh b/common/setup-agent-clis.sh
index 23ae016..3352a16 100644
--- a/common/setup-agent-clis.sh
+++ b/common/setup-agent-clis.sh
@@ -4,17 +4,15 @@
 #
 # Claude Code uses Anthropic's native installer: native installs update themselves and
 # avoid a duplicate npm-managed binary. omp (oh-my-pi) is its prebuilt binary, for the
-# same reason and because its npm package runs on Bun, not Node. Codex, OpenCode and Pi
-# are npm packages, installed
-# with the Nix profile's npm into ~/.local/share/npm, because the profile's own prefix is
-# the store and read-only. update-agents (common/commands/update-agents.zsh) follows the
-# same rule for the updates afterwards; this is the install.
+# same reason and because its npm package runs on Bun, not Node. Codex and Pi are npm
+# packages, installed with the Nix profile's npm into ~/.local/share/npm, because the
+# profile's own prefix is the store and read-only. update-agents
+# (common/commands/update-agents.zsh) follows the same rule for the updates afterwards;
+# this is the install.
 #
-# --allow-scripts is REQUIRED as of npm 11.17: postinstall is blocked by default and npm
-# only emits a warning. Only opencode-ai has a postinstall in this set; codex and pi have
-# no install scripts and stay blocked. The option applies to this command only.
-DEVSETUP_AGENT_NPM_PACKAGES=(@openai/codex opencode-ai @earendil-works/pi-coding-agent)
-DEVSETUP_AGENT_NPM_ALLOW_SCRIPTS=opencode-ai
+# Neither package carries install scripts, so npm 11.17's default postinstall block
+# costs them nothing and no --allow-scripts is needed.
+DEVSETUP_AGENT_NPM_PACKAGES=(@openai/codex @earendil-works/pi-coding-agent)
 DEVSETUP_AGENT_NPM_HOME_PREFIX="$HOME/.local/share/npm"
 
 # The native Claude Code. Returns 0 when a working executable is present afterwards.
@@ -59,7 +57,7 @@ setup_omp_native() {
     return 1
 }
 
-# Codex, OpenCode and Pi through the profile's npm, then the Pi packages from the
+# Codex and Pi through the profile's npm, then the Pi packages from the
 # reviewed list. Returns nonzero when anything failed; the caller decides whether that
 # stops it.
 setup_agent_clis() {
@@ -69,26 +67,25 @@ setup_agent_clis() {
     setup_claude_native || failures=$((failures + 1))
     setup_omp_native || failures=$((failures + 1))
 
-    [[ -x "$npm" ]] || { warn "the Home Manager profile has no npm — codex, opencode and pi skipped (setup_nix first)"; return 1; }
+    [[ -x "$npm" ]] || { warn "the Home Manager profile has no npm — codex and pi skipped (setup_nix first)"; return 1; }
     export npm_config_prefix="$DEVSETUP_AGENT_NPM_HOME_PREFIX"
     agent_bin="$npm_config_prefix/bin"
     mkdir -p "$agent_bin"
     ok "npm: $npm → $agent_bin"
 
-    if "$npm" install -g --allow-scripts="$DEVSETUP_AGENT_NPM_ALLOW_SCRIPTS" "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
-        ok "codex, opencode and pi installed"
+    if "$npm" install -g "${DEVSETUP_AGENT_NPM_PACKAGES[@]}"; then
+        ok "codex and pi installed"
     else
         warn "npm install of the agent CLIs failed"
         failures=$((failures + 1))
     fi
 
-    # A skipped postinstall leaves an install that looks successful and a binary that
-    # fails the next day, when it is used.
-    for cli in codex opencode pi; do
+    # Proof, not absence of error: the CLI must run, not merely be on disk.
+    for cli in codex pi; do
         if "$agent_bin/$cli" --version >/dev/null 2>&1; then
             ok "$cli works ($("$agent_bin/$cli" --version 2>&1 | head -1))"
         else
-            warn "$cli cannot run — postinstall was probably skipped; try: npm install -g --allow-scripts=<package> <package>"
+            warn "$cli cannot run — the npm install produced no working binary"
             failures=$((failures + 1))
         fi
     done
diff --git a/common/setup.sh b/common/setup.sh
index d040e6f..17aa63f 100644
--- a/common/setup.sh
+++ b/common/setup.sh
@@ -89,7 +89,7 @@ step "The system half: system-manager"
 setup_system "$ROOT" "$target" || warn "the system half is not switched; rerun setup.sh"
 
 # ---------------------------------------------------------------------------
-step "Agent CLIs: Claude Code, omp, Codex, OpenCode, Pi"
+step "Agent CLIs: Claude Code, omp, Codex, Pi"
 # ---------------------------------------------------------------------------
 source "$ROOT/common/setup-agent-clis.sh"
 setup_agent_clis "$ROOT" || warn "not every agent CLI is in place; see above"
diff --git a/nix/README.md b/nix/README.md
index 1ca4359..aedd385 100644
--- a/nix/README.md
+++ b/nix/README.md
@@ -57,7 +57,7 @@ differs per project belongs in that project's own flake, not here.
 - `agent-sandbox.nix` deploys the policy and profile JSON. The sandbox's groups, LAN
   filter and AppArmor profile are the system half's; `setup-agent-sandbox.sh` installs
   only its apt packages and probes Bubblewrap.
-- The npm-managed agent CLIs (Codex, OpenCode, Pi) are installed with the profile's npm
+- The npm-managed agent CLIs (Codex, Pi) are installed with the profile's npm
   into `~/.local/share/npm`, because the profile's own prefix is the store and read-only.
   The shell exports `NPM_CONFIG_PREFIX` to the same place, so a plain `npm install -g`
   works and lands on `PATH`. The profile comes ahead of `~/.local/bin` on `PATH`, so a
@@ -252,7 +252,7 @@ owns whole files, so an edit to a file the distribution owns stays a script:
 | --- | --- |
 | Claude Code | Anthropic's native installer into `~/.local/bin` |
 | omp | its prebuilt binary into `~/.local/bin`, by its own installer; the npm package runs on Bun, not Node |
-| Codex, OpenCode, Pi | the profile's npm into `~/.local/share/npm`, by `setup-agent-clis.sh` and `update-agents` |
+| Codex, Pi | the profile's npm into `~/.local/share/npm`, by `setup-agent-clis.sh` and `update-agents` |
 | `nvm` | not at all: the profile's `node` is the toolchain, and another version is a per-project flake |
 
 **Not in nixpkgs:** `vet` (safedep) and `gitops` (weaveworks).
diff --git a/nix/modules/agent-sandbox.nix b/nix/modules/agent-sandbox.nix
index 6714e2c..6f8cfbb 100644
--- a/nix/modules/agent-sandbox.nix
+++ b/nix/modules/agent-sandbox.nix
@@ -1,6 +1,6 @@
 # The agent sandbox: its code from the store (local.agent-sandbox) and the policy and
-# profiles it reads. It is opt-in: claude, codex, omp, pi and opencode started by name run
-# as they are, and `sandbox <harness>` (`sb`) starts one inside the boundary, with the
+# profiles it reads. It is opt-in: claude, codex, omp and pi started by name run as they
+# are, and `sandbox <harness>` (`sb`) starts one inside the boundary, with the
 # harness's own sandbox switched off per launch by the arguments policy.json names; no
 # harness configuration file is touched. Grants stay machine-local. The privileged half
 # (the groups, the LAN filter, the AppArmor profile) is the system half's
diff --git a/nix/modules/shell.nix b/nix/modules/shell.nix
index 8bc55b3..c9adc77 100644
--- a/nix/modules/shell.nix
+++ b/nix/modules/shell.nix
@@ -128,10 +128,6 @@ in
       # (common/setup-agent-clis.sh), and anything installed with `npm install -g`.
       NPM_CONFIG_PREFIX = "${config.xdg.dataHome}/npm";
       PNPM_HOME = "${config.xdg.dataHome}/pnpm";
-      # OpenCode's experimental features, and a 10-minute bash tool timeout (the default
-      # is 2) so a docker build or a first gradle run fits.
-      OPENCODE_EXPERIMENTAL = "true";
-      OPENCODE_EXPERIMENTAL_BASH_DEFAULT_TIMEOUT_MS = "600000";
     };
 
     # In this order, ahead of the system's directories. The profile outranks ~/.local/bin:
diff --git a/scripts/checks/40-sandbox-policy.sh b/scripts/checks/40-sandbox-policy.sh
index 7adcd04..d0f0a9e 100644
--- a/scripts/checks/40-sandbox-policy.sh
+++ b/scripts/checks/40-sandbox-policy.sh
@@ -28,14 +28,14 @@ jq -e '
     and (.protected | type == "array" and length > 0 and all(.[]; startswith("/") or startswith("~/")))
     and (.maskInWorkspace | type == "array")
     and (.network.private | type == "array" and length > 0)
-    and (.harnesses | keys == ["claude", "codex", "omp", "opencode", "pi"])
+    and (.harnesses | keys == ["claude", "codex", "omp", "pi"])
     and all(.harnesses[];
         (.binary | type == "array" and length > 0)
         and (.state | type == "array" and length > 0)
         and (.readonly | type == "array")
         and (.env | type == "array"))
 ' "$sandbox/policy.json" >/dev/null \
-    || fail 'policy.json must describe claude, codex, omp, opencode and pi, list absolute or ~/ paths, and the private ranges.'
+    || fail 'policy.json must describe claude, codex, omp and pi, list absolute or ~/ paths, and the private ranges.'
 jq -e '.harnesses.pi.binary[0] == "~/.nix-profile/bin/pi"' "$sandbox/policy.json" >/dev/null \
     || fail 'the Pi sandbox must prefer the Nix wrapper so unmanaged extensions stay disabled.'
 # omp reads Pi's PI_CODING_AGENT_DIR as its own agent directory: passed in, it would
diff --git a/scripts/test-agent-sandbox-launch.sh b/scripts/test-agent-sandbox-launch.sh
index 8555b07..fede11f 100755
--- a/scripts/test-agent-sandbox-launch.sh
+++ b/scripts/test-agent-sandbox-launch.sh
@@ -211,14 +211,26 @@ rm -f "$workspace/env-hardlink.txt" "$workspace/.env.created-after" "$sibling/.e
     "$workspace/deep/1/2/3/4/5/6/7/.env" "$workspace/node_modules/pkg/.env"
 rmdir "$workspace/node_modules/pkg" "$workspace/node_modules" 2>/dev/null || true
 
-# A read-only settings file inside the workspace stays read-only.
-printf '{}\n' > "$workspace/opencode.json"
-(cd "$workspace" && OPENCODE_CONFIG="$workspace/opencode.json" DEVSETUP_AGENT_REAL_OPENCODE=/bin/bash \
-    bash "$launcher" --harness opencode -c 'set -eu; test -w .; if ( : >> opencode.json ) 2>/dev/null; then exit 10; fi')
-rm -f "$workspace/opencode.json"
-(cd "$workspace" && OPENCODE_CONFIG="$HOME/settings/opencode.jsonc" DEVSETUP_AGENT_REAL_OPENCODE=/bin/bash \
-    bash "$launcher" --harness opencode -c 'test -f "$OPENCODE_CONFIG" && test ! -d "$OPENCODE_CONFIG"')
-jq -e '. == {}' "$HOME/settings/opencode.jsonc" >/dev/null
+# Claude's settings.json is read-only inside the sandbox even when its configuration root
+# (and so the file) lies inside the workspace, which itself stays writable, and a missing
+# .json state file is created with {} so the next launch mounts it read-only. The runner
+# drops the two arguments policy.json prepends (Claude's native sandbox stays off) and
+# runs the probe.
+claude_runner="$workspace/claude-runner"
+printf '#!/usr/bin/env bash\nshift 2\nexec /bin/bash "$@"\n' > "$claude_runner"
+chmod +x "$claude_runner"
+mkdir -p "$workspace/claude-state"
+printf '{}\n' > "$workspace/claude-state/settings.json"
+(cd "$workspace" && CLAUDE_CONFIG_DIR="$workspace/claude-state" DEVSETUP_AGENT_REAL_CLAUDE="$claude_runner" \
+    bash "$launcher" --harness claude -c '
+    set -eu
+    test -w .
+    if ( : >> "$CLAUDE_CONFIG_DIR/settings.json" ) 2>/dev/null; then exit 10; fi
+    test -f "$HOME/.claude.json" && test ! -d "$HOME/.claude.json"
+    grep -q . "$HOME/.claude.json"
+')
+jq -e '. == {}' "$HOME/.claude.json" >/dev/null
+rm -f "$claude_runner"
 
 # Git metadata outside the workspace, as in a linked worktree, is mounted too.
 if command -v git >/dev/null 2>&1; then
@@ -498,12 +510,11 @@ mkdir -p "$HOME/.local/bin"
 fake_cli="$HOME/.local/bin/fake-cli"
 printf '#!/usr/bin/env bash\necho "fake 1.0"\n' > "$fake_cli"
 chmod +x "$fake_cli"
-mkdir -p "$HOME/.claude" "$HOME/.codex" "$HOME/.local/share/opencode"
+mkdir -p "$HOME/.claude" "$HOME/.codex"
 printf '{}\n' > "$HOME/.claude/.credentials.json"
 printf '{}\n' > "$HOME/.codex/auth.json"
-printf '{}\n' > "$HOME/.local/share/opencode/auth.json"
 DEVSETUP_AGENT_REAL_CLAUDE="$fake_cli" DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_PI="$fake_cli" DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" \
+    DEVSETUP_AGENT_REAL_PI="$fake_cli" \
     DEVSETUP_AGENT_REAL_OMP="$fake_cli" bash "$sandbox" doctor > "$TEST_ROOT/doctor.out" 2>&1
 grep -q '^ *pi  *ok  *(fake 1.0)' "$TEST_ROOT/doctor.out"
 grep -q 'WARNING: no .*/.pi/agent/auth.json' "$TEST_ROOT/doctor.out"
@@ -518,7 +529,7 @@ grep -qE '^ *kubernetes +missing: .*/\.config/agent-mounts/kube' "$TEST_ROOT/doc
 grep -qE '^ *github +ready' "$TEST_ROOT/doctor.out"
 grep -qE '^ *ssh +ready' "$TEST_ROOT/doctor.out"
 if DEVSETUP_AGENT_REAL_CLAUDE="$fake_cli" DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_PI=/bin/false DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" \
+    DEVSETUP_AGENT_REAL_PI=/bin/false \
     DEVSETUP_AGENT_REAL_OMP="$fake_cli" bash "$sandbox" doctor > "$TEST_ROOT/doctor.out" 2>&1; then
     echo 'Agent sandbox doctor test failed: a harness that does not start was not reported.' >&2
     exit 1
@@ -527,10 +538,10 @@ grep -q '^ *pi  *FAIL' "$TEST_ROOT/doctor.out"
 printf '{}\n' > "$HOME/.pi/agent/auth.json"
 printf 'SQLite format 3\n' > "$HOME/.omp/agent/agent.db"
 DEVSETUP_AGENT_REAL_CLAUDE="$fake_cli" DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_PI="$fake_cli" DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" \
+    DEVSETUP_AGENT_REAL_PI="$fake_cli" \
     DEVSETUP_AGENT_REAL_OMP="$fake_cli" bash "$sandbox" doctor > "$TEST_ROOT/doctor.out" 2>&1
 ! grep -qE 'MISSING|FAIL' "$TEST_ROOT/doctor.out"
-[[ "$(grep -c '^ *credential *present (' "$TEST_ROOT/doctor.out")" -eq 5 ]]
+[[ "$(grep -c '^ *credential *present (' "$TEST_ROOT/doctor.out")" -eq 4 ]]
 
 # A preview of any shipped profile leaves the filesystem as it found it, missing mount
 # sources included, and reports what a run would have created instead.
@@ -605,7 +616,7 @@ fails_with 'not a directory' bash "$sandbox" status -C "$HOME/no-such-dir" pi
 
 # Status summarizes every harness from the current directory without starting anything.
 status="$(cd "$workspace" && DEVSETUP_AGENT_REAL_CLAUDE=/bin/false DEVSETUP_AGENT_REAL_CODEX="$fake_cli" \
-    DEVSETUP_AGENT_REAL_OPENCODE="$fake_cli" bash "$sandbox" status)"
+    bash "$sandbox" status)"
 grep -q "^Workspace:  $workspace" <<<"$status"
 grep -q '^pi$' <<<"$status"
 grep -q 'state (rw)   ~/.pi/agent' <<<"$status"
diff --git a/scripts/test-sandbox-completion.zsh b/scripts/test-sandbox-completion.zsh
index 3cdbba3..316f800 100644
--- a/scripts/test-sandbox-completion.zsh
+++ b/scripts/test-sandbox-completion.zsh
@@ -43,10 +43,10 @@ offers() { (( ${offered[(Ie)$1]} )) || fail "$2: '$1' not offered (got: ${offere
 
 # The first word: the subcommands and the harnesses.
 complete_at sandbox ''
-for word in status doctor grant claude codex omp pi opencode hostnet; do offers "$word" 'first word'; done
+for word in status doctor grant claude codex omp pi hostnet; do offers "$word" 'first word'; done
 # After modifiers: harnesses and further modifiers, hostnet among them.
 complete_at sandbox offline ''
-for word in claude omp opencode hostnet profile; do offers "$word" 'after a modifier'; done
+for word in claude omp hostnet profile; do offers "$word" 'after a modifier'; done
 # A profile name after `profile`, from the profiles directory.
 complete_at sandbox profile ''
 offers servers 'profile name'; offers kubernetes 'profile name'
diff --git a/scripts/test-setup-steps.sh b/scripts/test-setup-steps.sh
index 0d12e5c..986bc00 100755
--- a/scripts/test-setup-steps.sh
+++ b/scripts/test-setup-steps.sh
@@ -207,7 +207,7 @@ grep -q 'has no npm' "$TEST_ROOT/out" || fail "the missing npm is not explained:
 printf '#!/bin/bash\necho "nix-npm $* prefix=${npm_config_prefix-<unset>}" >> "$CALLS"\n[[ "$1" == ls ]] && exit 1\nexit 0\n' > "$HOME/.nix-profile/bin/npm"
 chmod +x "$HOME/.nix-profile/bin/npm"
 mkdir -p "$HOME/.local/share/npm/bin"
-for cli in codex opencode pi; do
+for cli in codex pi; do
     printf '#!/bin/bash\necho "home-npm %s $*" >> "$CALLS"\n[[ "$1" == --version ]] && echo "%s 2.0"\nexit 0\n' "$cli" "$cli" > "$HOME/.local/share/npm/bin/$cli"
     chmod +x "$HOME/.local/share/npm/bin/$cli"
 done
@@ -216,15 +216,15 @@ setup_agent_clis "$TEST_ROOT/repo" > "$TEST_ROOT/out" 2>&1 || fail "setup_agent_
 not_called 'curl -fsSL https://claude.ai/install.sh'
 not_called 'curl -fsSL https://omp.sh/install'
 grep -Fq "npm: $HOME/.nix-profile/bin/npm → $HOME/.local/share/npm/bin" "$TEST_ROOT/out" || fail "the npm in use is not reported"
-called "nix-npm install -g --allow-scripts=opencode-ai @openai/codex opencode-ai @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm"
+called "nix-npm install -g @openai/codex @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm"
 called 'home-npm pi install npm:pi-mcp-adapter'
 called 'home-npm pi install git:github.com/example/ext'
-for cli in codex opencode pi; do called "home-npm $cli --version"; done
+for cli in codex pi; do called "home-npm $cli --version"; done
 grep -Eq '^at=[0-9]+$' "$XDG_CACHE_HOME/devsetup/agents-updated" || fail "agents-updated record"
 # A CLI that cannot run is reported and fails the step.
-printf '#!/bin/bash\nexit 1\n' > "$HOME/.local/share/npm/bin/opencode"
-setup_agent_clis "$TEST_ROOT/repo" > "$TEST_ROOT/out" 2>&1 && fail "broken opencode not reported"
-grep -q 'opencode cannot run' "$TEST_ROOT/out" || fail "broken opencode message"
+printf '#!/bin/bash\nexit 1\n' > "$HOME/.local/share/npm/bin/codex"
+setup_agent_clis "$TEST_ROOT/repo" > "$TEST_ROOT/out" 2>&1 && fail "broken codex not reported"
+grep -q 'codex cannot run' "$TEST_ROOT/out" || fail "broken codex message"
 
 # ── The warning summary ─────────────────────────────────────────────────────────────
 # Without a log, warn only prints. With one, every warn is kept, a subshell's and a child
diff --git a/scripts/test-update-agents.zsh b/scripts/test-update-agents.zsh
index 183a4ce..ca408d0 100644
--- a/scripts/test-update-agents.zsh
+++ b/scripts/test-update-agents.zsh
@@ -25,7 +25,7 @@ printf '%s\n' '# maintained packages' 'npm:pi-mcp-adapter' \
 printf '#!/usr/bin/env bash\nprintf "npm %%s prefix=%%s\\n" "$*" "${npm_config_prefix-<unset>}" >> "$UPDATE_LOG"\nexit 0\n' > "$nix_bin/npm"
 printf '#!/usr/bin/env bash\necho v99\n' > "$nix_bin/node"
 
-for cli in codex opencode pi; do
+for cli in codex pi; do
   cat > "$home_npm/$cli" <<'EOF'
 #!/usr/bin/env bash
 printf '%s %s\n' "$(basename "$0")" "$*" >> "$UPDATE_LOG"
@@ -77,8 +77,8 @@ setup_agent_sandbox() {
 }
 EOF
 
-chmod +x "$TEST_ROOT/bin"/{codex,claude,omp,curl,opencode,pi} "$nix_bin"/{npm,node} \
-  "$home_npm"/{codex,opencode,pi} "$HOME/.local/bin"/{claude,omp}
+chmod +x "$TEST_ROOT/bin"/{codex,claude,omp,curl,pi} "$nix_bin"/{npm,node} \
+  "$home_npm"/{codex,pi} "$HOME/.local/bin"/{claude,omp}
 export PATH="$TEST_ROOT/bin:/usr/bin:/bin"
 
 add-zsh-hook() { :; }   # the precmd hooks never fire in a script; keep the calls harmless
@@ -103,7 +103,6 @@ for expected in \
   'codex update' \
   'claude update' \
   'omp update' \
-  'opencode upgrade --method npm' \
   'pi update --all' \
   'pi install npm:pi-mcp-adapter' \
   'pi install git:github.com/example/pi-extension' \
@@ -133,7 +132,6 @@ for section in \
   'Codex updater output' \
   'Claude Code updater output' \
   'omp updater output' \
-  'OpenCode updater output' \
   'Pi updater and extension output'; do
   grep -Fq "━━━ $section ━━━" "$TEST_ROOT/output.log" || {
     print -u2 "update-agents test failed: missing '$section' output boundary."
@@ -221,7 +219,7 @@ done
 rm "$home_npm/codex"
 : > "$UPDATE_LOG"
 update-agents > "$TEST_ROOT/output-missing.log"
-grep -Fxq "npm install -g --allow-scripts=opencode-ai @openai/codex opencode-ai @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm" "$UPDATE_LOG" || {
+grep -Fxq "npm install -g @openai/codex @earendil-works/pi-coding-agent prefix=$HOME/.local/share/npm" "$UPDATE_LOG" || {
   print -u2 "update-agents test failed: a missing CLI was not installed: $(cat "$UPDATE_LOG")"
   exit 1
 }
diff --git a/windows11/CHEATSHEET.md b/windows11/CHEATSHEET.md
index 68d2ef4..71a630d 100644
--- a/windows11/CHEATSHEET.md
+++ b/windows11/CHEATSHEET.md
@@ -67,7 +67,7 @@ tmux runs in WSL, not native PowerShell — its bindings are in the Linux
 | k8s      | `k` · `kc`/`kn` · `kgn` · `k9s`       | `kc`/`kn` = kubectx/kubens                 |
 | docker   | `d` · `dc` · `drm`/`drmf` · `n`       | `n` = nerdctl                              |
 | devsetup | `profile-update` / `update-profile`   | pull `main` into the runtime clone and deploy |
-| devsetup | `update-agents` / `agents-update`     | install or update Claude Code, omp, Codex, OpenCode, Pi and its packages, and ketch |
+| devsetup | `update-agents` / `agents-update`     | install or update Claude Code, omp, Codex, Pi and its packages, and ketch |
 
 ## Tips
 
diff --git a/windows11/install.ps1 b/windows11/install.ps1
index 9ad3093..2e21399 100644
--- a/windows11/install.ps1
+++ b/windows11/install.ps1
@@ -29,7 +29,7 @@ $winget = @(
     # --exact is case-sensitive. winget also trails the Linux side — 0.7.1 against the
     # 0.8.1 in nixpkgs.
     @{ id = 'Terrastruct.D2';          cmd = 'd2'       }   # diagram scripting language
-    @{ id = 'OpenJS.NodeJS.LTS';       cmd = 'node'     }   # npm, for Codex, OpenCode and Pi
+    @{ id = 'OpenJS.NodeJS.LTS';       cmd = 'node'     }   # npm, for Codex and Pi
     @{ id = 'glzr-io.glazewm';         cmd = 'glazewm'  }   # keyboard-driven tiling window manager
     @{ id = 'glzr-io.zebar';           cmd = 'zebar'    }   # GlazeWM workspace/status bar
 )
@@ -122,7 +122,7 @@ if (-not (Get-Command choco -ErrorAction SilentlyContinue)) {
 
 Write-Host ''
 
-# --- Agent CLIs: Claude Code and omp natively, Codex, OpenCode and Pi from npm, and ketch ---
+# --- Agent CLIs: Claude Code and omp natively, Codex and Pi from npm, and ketch ---
 # update-agents (profile.d/33-agent-update.ps1) installs what is missing and updates the
 # rest, so a re-run is the same path as the update. Pi's packages come from
 # common/pi/packages; the pinned auth extension and models.json are deploy.ps1's.
@@ -139,7 +139,7 @@ $env:Path = @(
 . $agentUpdate
 update-agents
 if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
-    Write-Host '  ! npm not found — open a new shell after Node.js installs and re-run install.ps1 (Codex, OpenCode and Pi not installed)' -ForegroundColor Yellow
+    Write-Host '  ! npm not found — open a new shell after Node.js installs and re-run install.ps1 (Codex and Pi not installed)' -ForegroundColor Yellow
 }
 
 Write-Host ''
diff --git a/windows11/profile.d/33-agent-update.ps1 b/windows11/profile.d/33-agent-update.ps1
index 4b0da0c..16556c3 100644
--- a/windows11/profile.d/33-agent-update.ps1
+++ b/windows11/profile.d/33-agent-update.ps1
@@ -2,13 +2,13 @@
 # ===========================================================
 # Counterpart of nix/modules/pi.nix and common/commands/update-agents.zsh. Claude Code
 # and omp use their native installers and updaters (omp's prebuilt binary, since its npm
-# package runs on Bun); Codex, OpenCode and Pi are npm packages under
+# package runs on Bun); Codex and Pi are npm packages under
 # %APPDATA%\npm, the prefix of the Node.js that install.ps1 installs. ketch, the agents'
 # search and docs tool, is a release zip (Update-DevsetupKetch); on Linux it is the Nix
 # profile's and moves with the lock.
 
 if (-not $Global:DevsetupCacheDir) { $Global:DevsetupCacheDir = Join-Path $env:LOCALAPPDATA 'devsetup' }  # install.ps1 loads this file alone
-$Global:DevsetupAgentNpmPackages = @('@openai/codex', 'opencode-ai', '@earendil-works/pi-coding-agent')
+$Global:DevsetupAgentNpmPackages = @('@openai/codex', '@earendil-works/pi-coding-agent')
 
 # The real Pi, past this function: npm's shim is pi.cmd, an Application.
 function global:Get-DevsetupRealPi {
@@ -122,7 +122,7 @@ function global:Update-DevsetupKetch {
 
 function global:update-agents {
     if ($args.Count -gt 0) {
-        Write-Error 'usage: update-agents    # update Claude Code, omp, Codex, OpenCode, Pi, the Pi packages and ketch'
+        Write-Error 'usage: update-agents    # update Claude Code, omp, Codex, Pi, the Pi packages and ketch'
         return
     }
     $failures = 0
@@ -149,16 +149,16 @@ function global:update-agents {
         catch { Write-Warning "update-agents: omp install failed ($($_.Exception.Message)); continuing."; $failures++ }
     }
 
-    Write-Host '━━━ Codex, OpenCode and Pi ━━━' -ForegroundColor Cyan
+    Write-Host '━━━ Codex and Pi ━━━' -ForegroundColor Cyan
     if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
         Write-Warning 'update-agents: npm not found; run install.ps1 and open a new shell.'
         $failures++
     } else {
         # Installing the latest also updates, through the one channel that installed them.
         $env:npm_config_fund = 'false'; $env:npm_config_audit = 'false'
-        # opencode-ai's postinstall is blocked by default as of npm 11.17 and leaves a binary that
-        # looks installed; it is the one script this set needs (setup-agent-clis.sh does the same).
-        npm install -g --allow-scripts=opencode-ai @($Global:DevsetupAgentNpmPackages | ForEach-Object { "$_@latest" })
+        # Neither Codex nor Pi carries install scripts, so npm 11.17's default postinstall
+        # block costs nothing (setup-agent-clis.sh does the same).
+        npm install -g @($Global:DevsetupAgentNpmPackages | ForEach-Object { "$_@latest" })
         if ($LASTEXITCODE -ne 0) { Write-Warning 'update-agents: npm install of the agent CLIs failed; continuing.'; $failures++ }
     }
 
```
