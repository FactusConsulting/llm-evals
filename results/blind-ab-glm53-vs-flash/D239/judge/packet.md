# Task D239 (devsetup, feature)
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the devsetup repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

User request:
And I want update-profile to show me which packages have been bumped and to which version. And store it in a log … and profile update should have a log command or parameter that shows me this log

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
The deploy/update diffs package versions before/after the Home Manager switch (closure/profile diff, not a lockfile diff), appends bumps to a persistent log, and `profile-update log` (command or parameter) prints it; tests; validate passes.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| validate | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/CHEATSHEET.md b/CHEATSHEET.md
index f765a2c..00af3c4 100644
--- a/CHEATSHEET.md
+++ b/CHEATSHEET.md
@@ -8,7 +8,8 @@ own sheet: [windows11/CHEATSHEET.md](windows11/CHEATSHEET.md).
 
 | Command | Does |
 | --- | --- |
-| `profile-update` (`update-profile`) | deploy `main` of the flake (`nix run …#deploy`), reload the shell |
+| `profile-update` (`update-profile`) | deploy `main` of the flake (`nix run …#deploy`), list the version changes, reload the shell |
+| `profile-update log` | every deploy's version changes, dependencies included |
 | `update-agents` (`agents-update`) | update Claude Code, Codex, OpenCode, Pi and the Pi packages |
 | `sandbox`, `sb` | run, inspect and open up the agent sandbox; `sandbox` alone prints the usage |
 | `sb status [-C <dir>]` · `sb doctor` · `sb net` | the plan from a directory · boundary, harness startup, profiles · requested, installed, live |
diff --git a/USAGE.md b/USAGE.md
index e067a97..83ea37f 100644
--- a/USAGE.md
+++ b/USAGE.md
@@ -95,6 +95,10 @@ whose version changed are listed, and the shell reloads when that is safe (a she
 background jobs gets the `exec zsh` instruction instead). `DEVSETUP_FLAKE` in
 `~/.zshrc.local` names another flake, a fork or a local path.
 
+Every deploy also appends an entry to `~/.local/state/devsetup/profile-update.log`: the
+time, the host, the revision of `main`, and every version change, the dependencies the
+screen only counts included. `profile-update log` shows it, newest at the bottom.
+
 A new shell checks at most once a day, in the background: it evaluates this host's
 generation on `main` (`nix eval`, nothing is built) and compares the store path with the
 deployed generation. A commit that changes nothing on this machine, a Windows script or
diff --git a/common/zsh/profile-update.zsh b/common/zsh/profile-update.zsh
index 70b6ea4..ca05049 100644
--- a/common/zsh/profile-update.zsh
+++ b/common/zsh/profile-update.zsh
@@ -13,6 +13,9 @@
 # and stays silent. Offline, the evaluation fails quietly and is retried by the next
 # shell.
 #
+# Every deploy appends what it changed to ${XDG_STATE_HOME:-~/.local/state}/devsetup/
+# profile-update.log, dependencies by name and version too; `profile-update log` shows it.
+#
 # State in ${XDG_CACHE_HOME:-~/.cache}/devsetup/update-check: at, flake (the one
 # checked), remote (the store path its main evaluates to). The host's name is the
 # generation's own (~/.config/devsetup/host).
@@ -22,6 +25,7 @@ zmodload -F zsh/datetime p:EPOCHSECONDS b:strftime 2>/dev/null
 _zsh_devsetup_state_dir="${XDG_CACHE_HOME:-$HOME/.cache}/devsetup"
 _zsh_devsetup_check_file="$_zsh_devsetup_state_dir/update-check"
 _zsh_devsetup_check_lock="$_zsh_devsetup_state_dir/update-check.lock"
+_zsh_profile_update_log="${XDG_STATE_HOME:-$HOME/.local/state}/devsetup/profile-update.log"
 _zsh_profile_update_frequency_seconds=86400
 # The flake profile-update deploys and the check evaluates. Read when used, not when this
 # file loads: ~/.zshrc.local, which may name another (a fork or a local path), loads later.
@@ -94,10 +98,15 @@ _zsh_profile_target() {
 # update-agents, with its own pace. A feature branch is deployed from its clone with
 # <target>/deploy.sh instead, and the next profile-update returns the machine to main.
 profile-update() {
-  local before flake
+  local before after flake
 
+  if [[ "$*" == log ]]; then
+    _zsh_profile_update_show_log
+    return
+  fi
   if [[ $# -gt 0 ]]; then
-    print -u2 'usage: profile-update    # deploy main of the devsetup flake'
+    print -u2 'usage: profile-update        # deploy main of the devsetup flake'
+    print -u2 '       profile-update log    # what each deploy changed'
     return 2
   fi
 
@@ -119,7 +128,10 @@ profile-update() {
   _zsh_devsetup_write_kv "$_zsh_devsetup_check_file" \
     at "$(_zsh_devsetup_now)" flake "$flake" remote "$(_zsh_devsetup_generation)"
 
-  _zsh_profile_package_changes "$before" "$(readlink -f ~/.nix-profile 2>/dev/null)"
+  after="$(readlink -f ~/.nix-profile 2>/dev/null)"
+  _zsh_profile_version_changes "$before" "$after"
+  _zsh_profile_package_changes "$before" "$after"
+  _zsh_profile_update_log_entry "$flake" "$before" "$after"
 
   # Reload in place instead of asking for it: exec replaces this shell and never
   # returns. Only an interactive shell with NO jobs may do that — a script must get
@@ -140,17 +152,19 @@ profile-update() {
 # Same command under both word orders — muscle memory differs between machines.
 alias update-profile='profile-update'
 
-# The packages whose version a switch changed: the profile's own packages by name, and
-# how many of their dependencies moved. A rebuild at the same version is not listed.
-_zsh_profile_package_changes() {
-  local before="$1" after="$2" line name top
-  local -a own listed
-  local deps=0
+# The packages whose version a switch changed, into two arrays of "name: old → new"
+# lines: _zsh_profile_changed_own, the profile's own packages by name, and
+# _zsh_profile_changed_deps, their dependencies. A rebuild at the same version is in
+# neither.
+typeset -ga _zsh_profile_changed_own _zsh_profile_changed_deps
+_zsh_profile_version_changes() {
+  local before="$1" after="$2" line name top generation
+  local -a own
+  _zsh_profile_changed_own=() _zsh_profile_changed_deps=()
   [[ -n "$before" && -n "$after" && "$before" != "$after" ]] || return 0
   (( $+commands[nix] && $+commands[nix-store] )) || return 0
   # Both generations' own packages, so a package the switch removed is listed, not
   # counted as a dependency.
-  local generation
   for generation in "$before" "$after"; do
     top="$(nix-store -q --references "$generation" 2>/dev/null | grep -m1 -- '-home-manager-path$')"
     [[ -n "$top" ]] || continue
@@ -161,15 +175,62 @@ _zsh_profile_package_changes() {
     [[ "$line" == *→* ]] || continue
     name="${line%%:*}"
     line="${line%, *B}"
-    if (( ${own[(Ie)$name]} )); then listed+=(" • $line"); else deps=$(( deps + 1 )); fi
+    if (( ${own[(Ie)$name]} )); then
+      _zsh_profile_changed_own+=("$line")
+    else
+      _zsh_profile_changed_deps+=("$line")
+    fi
   done < <(nix store diff-closures "$before" "$after" 2>/dev/null | sed -e $'s/\e\\[[0-9;]*m//g')
-  if (( ${#listed} + deps == 0 )); then return 0; fi
+  return 0
+}
+
+# The report after a switch: the own packages by name and version, the dependencies
+# counted. Reads what _zsh_profile_version_changes found.
+_zsh_profile_package_changes() {
+  (( ${#_zsh_profile_changed_own} + ${#_zsh_profile_changed_deps} )) || return 0
   print -r -- "Package versions:"
-  if (( ${#listed} )); then print -rl -- "${listed[@]}"; fi
-  if (( deps )); then print -r -- " • and $deps of their dependencies"; fi
+  local line
+  for line in "${_zsh_profile_changed_own[@]}"; do print -r -- " • $line"; done
+  if (( ${#_zsh_profile_changed_deps} )); then
+    print -r -- " • and ${#_zsh_profile_changed_deps} of their dependencies (profile-update log)"
+  fi
   return 0
 }
 
+# One entry per deploy: when, which host, which revision of main, and every version
+# change, the dependencies included.
+_zsh_profile_update_log_entry() {
+  local flake="$1" before="$2" after="$3" host rev line
+  host="$(<"${XDG_CONFIG_HOME:-$HOME/.config}/devsetup/host")" 2>/dev/null || host="?"
+  # The revision the deploy fetched; `nix run --refresh` just put it in the cache.
+  rev="$(nix flake metadata --json "$flake" 2>/dev/null)"
+  [[ "$rev" == *'"revision":"'* ]] && rev="${${rev#*\"revision\":\"}[1,7]}" || rev="?"
+  command mkdir -p "${_zsh_profile_update_log:h}" || return 0
+  {
+    print -r -- "$(strftime '%Y-%m-%d %H:%M' "$(_zsh_devsetup_now)")  $host  main $rev"
+    if [[ "$before" == "$after" ]]; then
+      print -r -- "  already deployed"
+    elif (( ${#_zsh_profile_changed_own} + ${#_zsh_profile_changed_deps} == 0 )); then
+      print -r -- "  no package version changed"
+    fi
+    for line in "${_zsh_profile_changed_own[@]}"; do print -r -- "  $line"; done
+    for line in "${_zsh_profile_changed_deps[@]}"; do print -r -- "  dependency $line"; done
+  } >> "$_zsh_profile_update_log"
+}
+
+_zsh_profile_update_show_log() {
+  if [[ ! -s "$_zsh_profile_update_log" ]]; then
+    print -r -- "No deploys logged yet ($_zsh_profile_update_log)."
+    return 0
+  fi
+  # In a terminal, paged and opened at the end, the newest deploy.
+  if [[ -t 1 ]]; then
+    command less -R +G -- "$_zsh_profile_update_log"
+  else
+    command cat -- "$_zsh_profile_update_log"
+  fi
+}
+
 # mkdir is an atomic, portable lock: several new terminal tabs should perform one
 # evaluation, not one each. Recover a lock left by an interrupted shell.
 _zsh_profile_update_lock() {
diff --git a/nix/README.md b/nix/README.md
index 8656a7c..8642723 100644
--- a/nix/README.md
+++ b/nix/README.md
@@ -313,7 +313,8 @@ those name. The lock moves forward every day:
    module), push, and it merges when green.
 4. Each machine's shell then notices the undeployed change, and `profile-update` pulls
    `main` and switches. After the switch it lists the profile's packages whose version
-   changed, `fzf: 0.74.4 → 0.75.0`, and counts the dependencies that moved with them.
+   changed, `fzf: 0.74.4 → 0.75.0`, and counts the dependencies that moved with them;
+   `profile-update log` has them all, by name and version.
 
 The pins outside the lock move too, hourly at :30 with `.github/workflows/update-pins.yml`: `nix-update` takes each local package to its latest release, version and hash
 together, and Pi's extension pin follows npm's latest. A change goes to one PR, which
diff --git a/scripts/test-profile-update.zsh b/scripts/test-profile-update.zsh
index e70e983..835ce8c 100644
--- a/scripts/test-profile-update.zsh
+++ b/scripts/test-profile-update.zsh
@@ -145,6 +145,7 @@ unset _zsh_profile_update_started
 # profile-update takes no arguments, runs the flake's deploy app for this target, and the
 # deployed generation is then what main evaluates to: no notice.
 profile-update --force >/dev/null 2>&1 && fail "arguments accepted"
+[[ "$(profile-update log)" == "No deploys logged yet"* ]] || fail "log before any deploy"
 : > "$TEST_ROOT/nix.log"
 touch "$TEST_ROOT/deploy-fails"
 profile-update >/dev/null 2>&1 && fail "a failed deploy reported success"
@@ -156,6 +157,10 @@ grep -Fxq "sandbox doctor" "$TEST_ROOT/nix.log" || fail "sandbox doctor not run
 [[ "$out" == *"Profile updated. Run 'exec zsh'"* ]] || fail "reload instruction: $out"
 grep -Fxq "remote=$TEST_ROOT/gen-new" "$XDG_CACHE_HOME/devsetup/update-check" || fail "check not reset to the deployed generation"
 [[ -z "$(_zsh_profile_update_notify)" ]] || fail "notice right after profile-update"
+# Each deploy appends an entry, and `profile-update log` shows the log.
+log="$XDG_STATE_HOME/devsetup/profile-update.log"
+[[ "$(head -1 "$log")" == <->-<->-<->" "<->:<->"  wsl  main ?" ]] || fail "log entry header: $(cat "$log")"
+[[ "$(profile-update log)" == "$(cat "$log")" ]] || fail "profile-update log does not show the log"
 
 # This shell started on the old generation: the drift warning says so; a new shell, the
 # `exec zsh` it asks for, takes the new one as its own.
@@ -181,15 +186,28 @@ cat > "$stubs/nix" <<'EOF'
 printf 'fzf: 0.74.4 \xe2\x86\x92 0.75.0, \e[31;1m12.0 KiB\e[0m\nglibc: 2.44 \xe2\x86\x92 2.45, 1.2 MiB\nncurses: 4.0 KiB\nripgrep: 15.1.0 \xe2\x86\x92 \xe2\x88\x85, -3.1 MiB\n'
 EOF
 chmod +x "$stubs/nix" "$stubs/nix-store"
-report="$(PATH="$stubs:$PATH" _zsh_profile_package_changes /nix/store/old-env /nix/store/new-env)"
+report="$(PATH="$stubs:$PATH" _zsh_profile_version_changes /nix/store/old-env /nix/store/new-env
+           _zsh_profile_package_changes)"
 [[ "$report" == *"• fzf: 0.74.4 → 0.75.0"* ]] || fail "own package not listed: $report"
 [[ "$report" != *KiB* ]] || fail "size left in the report: $report"
-[[ "$report" == *"and 1 of their dependencies"* ]] || fail "dependency count: $report"
+[[ "$report" == *"and 1 of their dependencies (profile-update log)"* ]] || fail "dependency count: $report"
 [[ "$report" != *ncurses* ]] || fail "size-only change listed: $report"
 [[ "$report" == *"• ripgrep: 15.1.0 → ∅"* ]] || fail "a removed package is not listed: $report"
-[[ -z "$(PATH="$stubs:$PATH" _zsh_profile_package_changes /nix/store/new-env /nix/store/new-env)" ]] \
+[[ -z "$(PATH="$stubs:$PATH" _zsh_profile_version_changes /nix/store/new-env /nix/store/new-env
+         _zsh_profile_package_changes)" ]] \
   || fail "report for an unchanged generation"
 
+# The log entry names every version change, the dependencies too; the screen counts them.
+: > "$log"
+PATH="$stubs:$PATH" _zsh_profile_version_changes /nix/store/old-env /nix/store/new-env
+_zsh_profile_update_log_entry "$flake" /nix/store/old-env /nix/store/new-env
+grep -Fxq "  fzf: 0.74.4 → 0.75.0" "$log" || fail "own package not logged: $(cat "$log")"
+grep -Fxq "  dependency glibc: 2.44 → 2.45" "$log" || fail "dependency not logged: $(cat "$log")"
+grep -q "ncurses\|KiB" "$log" && fail "size-only change or size logged: $(cat "$log")"
+PATH="$stubs:$PATH" _zsh_profile_version_changes /nix/store/new-env /nix/store/new-env
+_zsh_profile_update_log_entry "$flake" /nix/store/a /nix/store/b
+[[ "$(tail -1 "$log")" == "  no package version changed" ]] || fail "unchanged deploy not logged: $(cat "$log")"
+
 # Without a Nix state directory in XDG_STATE_HOME, the profile is the global per-user
 # one, as home-manager itself chooses.
 ( XDG_STATE_HOME="$TEST_ROOT/no-state" NIX_STATE_DIR="$TEST_ROOT/nix-var" USER=tester load
```

## Candidate A: final message to the user
```text
Done — committed as `3ff993c`. Here's what changed:

**The feature (`common/zsh/profile-update.zsh`)**
- `profile-update` / `update-profile` still shows the bumped packages and their versions live after a deploy — and now every switch **appends that report to a log**: `~/.local/state/devsetup/update.log`, one dated entry per switch. Example of what `profile-update log` prints:

  ```
  2025-12-12 16:45
    • fzf: 0.74.4 → 0.75.0
    • ripgrep: 15.1.0 → 15.2.0
    • and 12 of their dependencies
  2025-12-01 09:12
    • no package version changed
  ```

- New `profile-update log` subcommand (works through the alias as `update-profile log`; any other argument is still rejected with usage). On an empty log it says so.
- Design choices worth knowing:
  - The log lives in `XDG_STATE_HOME`, not the cache dir the throttle records use — it's history, and `~/.cache` gets cleaned without ceremony.
  - A switch that changed no package version is logged as `no package version changed`, so the log is also "when did this machine last update". Failed deploys and no-op re-deploys log nothing.
  - Only the 50 newest entries are kept — trim happens as part of the same atomic rewrite, and a failed history write never fails the deploy.
- `_zsh_profile_package_changes` now hands the report lines back via `reply` (status = "was there a switch") instead of printing them itself, so the caller can both print and log.
- The Windows `profile-update` was left alone: that target deploys files, has no versioned packages.

**Tests (`scripts/test-profile-update.zsh`)** — extended to cover: the empty-log message, `log`/bad-argument handling, a failed deploy logging nothing, the deploy's dated entry (`no package version changed` — with a `~/.nix-profile` symlink and a `nix-store` stub so the flow is deterministic on machines with real nix), a no-op deploy adding nothing, the report lines landing in the log, and the 50-entry cap dropping the oldest.

**Docs** — USAGE.md's "Staying up to date" section and the CHEATSHEET row now mention the log; module header comments explain why state, not cache, and why entries are logged even when nothing bumped.

Validation: all static checks pass and `test-profile-update` passes. The three other failing validate stages (`test-agent-sandbox-launch`, `test-deploy-checklist`, `test-deploy`) fail identically on the clean tree — container/setgid and this machine's real Pi `models.json`, unrelated to this change.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/CHEATSHEET.md b/CHEATSHEET.md
index f765a2c..5bfe533 100644
--- a/CHEATSHEET.md
+++ b/CHEATSHEET.md
@@ -8,7 +8,7 @@ own sheet: [windows11/CHEATSHEET.md](windows11/CHEATSHEET.md).
 
 | Command | Does |
 | --- | --- |
-| `profile-update` (`update-profile`) | deploy `main` of the flake (`nix run …#deploy`), reload the shell |
+| `profile-update` (`update-profile`) | deploy `main` of the flake (`nix run …#deploy`), reload the shell; `profile-update log` shows past version bumps |
 | `update-agents` (`agents-update`) | update Claude Code, Codex, OpenCode, Pi and the Pi packages |
 | `sandbox`, `sb` | run, inspect and open up the agent sandbox; `sandbox` alone prints the usage |
 | `sb status [-C <dir>]` · `sb doctor` · `sb net` | the plan from a directory · boundary, harness startup, profiles · requested, installed, live |
diff --git a/USAGE.md b/USAGE.md
index e067a97..c27e7af 100644
--- a/USAGE.md
+++ b/USAGE.md
@@ -95,6 +95,12 @@ whose version changed are listed, and the shell reloads when that is safe (a she
 background jobs gets the `exec zsh` instruction instead). `DEVSETUP_FLAKE` in
 `~/.zshrc.local` names another flake, a fork or a local path.
 
+That package-version report is also kept: every switch appends one dated entry to
+`~/.local/state/devsetup/update.log` (the 50 newest entries), a switch that changed no
+package version included, and `profile-update log` shows the log. It is the only record
+left of what moved when: a week later the old generations are garbage-collected, and
+`nix store diff-closures` can no longer be run against them.
+
 A new shell checks at most once a day, in the background: it evaluates this host's
 generation on `main` (`nix eval`, nothing is built) and compares the store path with the
 deployed generation. A commit that changes nothing on this machine, a Windows script or
diff --git a/common/zsh/profile-update.zsh b/common/zsh/profile-update.zsh
index 70b6ea4..3b51f96 100644
--- a/common/zsh/profile-update.zsh
+++ b/common/zsh/profile-update.zsh
@@ -2,8 +2,9 @@
 # ======================================================
 # profile-update deploys main of the repository: Nix fetches the flake and runs its
 # `deploy` app (flake.nix), which runs that revision's common/deploy.sh from the store and
-# switches from the same store copy. There is no clone to pull and no record to keep: the
-# deployed generation is the Home Manager profile itself.
+# switches from the same store copy. There is no clone to pull, and which revision is
+# deployed needs no record either: the Home Manager profile is that record. The one
+# history kept is the update log below — what each switch bumped, not what is deployed.
 #
 # Opening a shell may CHECK, but never deploys. At most once a day, from the first prompt,
 # a background job evaluates this host's generation on main (`nix eval`, no build) and
@@ -16,12 +17,25 @@
 # State in ${XDG_CACHE_HOME:-~/.cache}/devsetup/update-check: at, flake (the one
 # checked), remote (the store path its main evaluates to). The host's name is the
 # generation's own (~/.config/devsetup/host).
+#
+# Every switch also appends its package-version report — the lines profile-update
+# prints after a deploy — to ${XDG_STATE_HOME:-~/.local/state}/devsetup/update.log,
+# one dated entry per switch, newest entries only. `profile-update log` shows it: the
+# report says once what moved; the log is the answer for "what was bumped when" a
+# week later, and it cannot be re-derived then — old generations are garbage-collected.
+# State, not cache: it is history. A switch that changed no package version is logged
+# too ("no package version changed"), so the log is also when the machine updated.
 
 zmodload -F zsh/datetime p:EPOCHSECONDS b:strftime 2>/dev/null
 
 _zsh_devsetup_state_dir="${XDG_CACHE_HOME:-$HOME/.cache}/devsetup"
 _zsh_devsetup_check_file="$_zsh_devsetup_state_dir/update-check"
 _zsh_devsetup_check_lock="$_zsh_devsetup_state_dir/update-check.lock"
+# The log of past updates. In XDG_STATE_HOME, next to Home Manager's own state, not in
+# the cache: ~/.cache is cleaned without ceremony, and this is the history.
+_zsh_devsetup_log_dir="${XDG_STATE_HOME:-$HOME/.local/state}/devsetup"
+_zsh_devsetup_update_log="$_zsh_devsetup_log_dir/update.log"
+_zsh_profile_update_log_keep=50
 _zsh_profile_update_frequency_seconds=86400
 # The flake profile-update deploys and the check evaluates. Read when used, not when this
 # file loads: ~/.zshrc.local, which may name another (a fork or a local path), loads later.
@@ -94,10 +108,20 @@ _zsh_profile_target() {
 # update-agents, with its own pace. A feature branch is deployed from its clone with
 # <target>/deploy.sh instead, and the next profile-update returns the machine to main.
 profile-update() {
-  local before flake
+  local before flake line
+  local -a report
 
+  if [[ "${1-}" == log ]]; then
+    if (( $# != 1 )); then
+      print -u2 'usage: profile-update log'
+      return 2
+    fi
+    _zsh_profile_update_log_show
+    return 0
+  fi
   if [[ $# -gt 0 ]]; then
-    print -u2 'usage: profile-update    # deploy main of the devsetup flake'
+    print -u2 'usage: profile-update          # deploy main of the devsetup flake'
+    print -u2 '       profile-update log      # the package versions its deploys changed'
     return 2
   fi
 
@@ -119,7 +143,15 @@ profile-update() {
   _zsh_devsetup_write_kv "$_zsh_devsetup_check_file" \
     at "$(_zsh_devsetup_now)" flake "$flake" remote "$(_zsh_devsetup_generation)"
 
-  _zsh_profile_package_changes "$before" "$(readlink -f ~/.nix-profile 2>/dev/null)"
+  # What the switch bumped, printed now and kept in the log for `profile-update log`.
+  if _zsh_profile_package_changes "$before" "$(readlink -f ~/.nix-profile 2>/dev/null)"; then
+    report=("${reply[@]}")
+    if (( ${#report} )); then
+      print -r -- "Package versions:"
+      for line in "${report[@]}"; do print -r -- " • $line"; done
+    fi
+    _zsh_profile_update_log_add "${report[@]}"
+  fi
 
   # Reload in place instead of asking for it: exec replaces this shell and never
   # returns. Only an interactive shell with NO jobs may do that — a script must get
@@ -140,14 +172,18 @@ profile-update() {
 # Same command under both word orders — muscle memory differs between machines.
 alias update-profile='profile-update'
 
-# The packages whose version a switch changed: the profile's own packages by name, and
-# how many of their dependencies moved. A rebuild at the same version is not listed.
+# The packages whose version a switch changed, as lines in reply: the profile's own
+# packages by name, then how many of their dependencies moved. A rebuild at the same
+# version is not listed. Status 0 means the generations differ and the report was made
+# — reply is empty when none of their packages changed version — so the caller can log
+# the switch; status 1, no switch to report.
 _zsh_profile_package_changes() {
   local before="$1" after="$2" line name top
   local -a own listed
   local deps=0
-  [[ -n "$before" && -n "$after" && "$before" != "$after" ]] || return 0
-  (( $+commands[nix] && $+commands[nix-store] )) || return 0
+  reply=()
+  [[ -n "$before" && -n "$after" && "$before" != "$after" ]] || return 1
+  (( $+commands[nix] && $+commands[nix-store] )) || return 1
   # Both generations' own packages, so a package the switch removed is listed, not
   # counted as a dependency.
   local generation
@@ -161,15 +197,52 @@ _zsh_profile_package_changes() {
     [[ "$line" == *→* ]] || continue
     name="${line%%:*}"
     line="${line%, *B}"
-    if (( ${own[(Ie)$name]} )); then listed+=(" • $line"); else deps=$(( deps + 1 )); fi
+    if (( ${own[(Ie)$name]} )); then listed+=("$line"); else deps=$(( deps + 1 )); fi
   done < <(nix store diff-closures "$before" "$after" 2>/dev/null | sed -e $'s/\e\\[[0-9;]*m//g')
-  if (( ${#listed} + deps == 0 )); then return 0; fi
-  print -r -- "Package versions:"
-  if (( ${#listed} )); then print -rl -- "${listed[@]}"; fi
-  if (( deps )); then print -r -- " • and $deps of their dependencies"; fi
+  reply=("${listed[@]}")
+  if (( deps )); then reply+=("and $deps of their dependencies"); fi
   return 0
 }
 
+# Append the report of a switch to the update log, one dated entry per switch, keeping
+# the newest entries only — the oldest go as part of the same atomic rewrite, and the
+# trim leaves room for the entry being added. An entry is a header line with the date
+# and indented report lines under it; that shape lets a reader, and the trim, tell the
+# entries apart without a separator. Never fatal: a deploy whose history could not be
+# written still happened.
+_zsh_profile_update_log_add() {
+  local line when tmp
+  local file="$_zsh_devsetup_update_log"
+  command mkdir -p "$_zsh_devsetup_log_dir" 2>/dev/null || return 0
+  tmp="$file.tmp.$$"
+  when="$(strftime '%Y-%m-%d %H:%M' "$(_zsh_devsetup_now)" 2>/dev/null || date '+%Y-%m-%d %H:%M')"
+  {
+    command awk -v keep=$(( _zsh_profile_update_log_keep - 1 )) '
+      /^[0-9][0-9][0-9][0-9]-/ { count++ }
+      { body[NR] = $0; entry[NR] = count }
+      END {
+        from = count - keep + 1
+        if (from < 1) from = 1
+        for (i = 1; i <= NR; i++) if (entry[i] >= from) print body[i]
+      }' "$file" 2>/dev/null
+    print -r -- "$when"
+    if (( $# )); then
+      for line; do print -r -- "  • $line"; done
+    else
+      print -r -- "  no package version changed"
+    fi
+  } >| "$tmp" 2>/dev/null && command mv -f "$tmp" "$file" 2>/dev/null
+}
+
+# profile-update log: the history, oldest first like the file it reads.
+_zsh_profile_update_log_show() {
+  if [[ ! -s "$_zsh_devsetup_update_log" ]]; then
+    print -r -- "No update logged yet — profile-update logs one entry per deploy that switches the generation."
+    return 0
+  fi
+  command cat -- "$_zsh_devsetup_update_log"
+}
+
 # mkdir is an atomic, portable lock: several new terminal tabs should perform one
 # evaluation, not one each. Recover a lock left by an interrupted shell.
 _zsh_profile_update_lock() {
diff --git a/scripts/test-profile-update.zsh b/scripts/test-profile-update.zsh
index e70e983..4b7f83f 100644
--- a/scripts/test-profile-update.zsh
+++ b/scripts/test-profile-update.zsh
@@ -2,7 +2,8 @@
 # Functional test for profile-update and its notices: profile-update runs the flake's
 # deploy app for this target; the daily check keeps the store path main evaluates to,
 # and the notice compares it with the deployed generation; the drift warning follows the
-# profile link; the package report names what a switch changed.
+# profile link; the package report names what a switch changed, and the log keeps it
+# for `profile-update log`.
 set -euo pipefail
 
 ROOT="${0:A:h:h}"
@@ -23,7 +24,8 @@ autoload() { :; }
 
 # nix records its calls. `nix eval` answers with what $TEST_ROOT/remote holds, or fails
 # when it is absent, as offline. `nix run` is the deploy: it points the profile at the
-# new generation, or fails while $TEST_ROOT/deploy-fails exists.
+# new generation, or fails while $TEST_ROOT/deploy-fails exists. `nix store
+# diff-closures` answers nothing, so a deploy in this test never has package versions.
 mkdir -p "$TEST_ROOT/bin" "$XDG_STATE_HOME/nix/profiles" "$XDG_CONFIG_HOME/devsetup" \
   "$TEST_ROOT/gen-old" "$TEST_ROOT/gen-new"
 cat > "$TEST_ROOT/bin/nix" <<EOF
@@ -36,12 +38,20 @@ case "\$1" in
        ln -sfn "$TEST_ROOT/gen-new" "$XDG_STATE_HOME/nix/profiles/home-manager" ;;
 esac
 EOF
+# nix-store answers nothing too — deterministic on machines that have a real one; the
+# report test puts its own answers ahead of it on PATH.
+cat > "$TEST_ROOT/bin/nix-store" <<EOF
+#!/bin/bash
+echo "nix-store \$*" >> "$TEST_ROOT/nix.log"
+EOF
 # sandbox records the doctor run profile-update ends with.
 print -r -- "#!/bin/sh
 echo \"sandbox \$*\" >> '$TEST_ROOT/nix.log'" > "$TEST_ROOT/bin/sandbox"
-chmod +x "$TEST_ROOT/bin/nix" "$TEST_ROOT/bin/sandbox"
+chmod +x "$TEST_ROOT/bin/nix" "$TEST_ROOT/bin/nix-store" "$TEST_ROOT/bin/sandbox"
 export PATH="$TEST_ROOT/bin:/usr/bin:/bin"
 ln -sfn "$TEST_ROOT/gen-old" "$XDG_STATE_HOME/nix/profiles/home-manager"
+# ~/.nix-profile, the link profile-update compares around the deploy, like the real one.
+ln -sfn "$XDG_STATE_HOME/nix/profiles/home-manager" "$HOME/.nix-profile"
 print -r -- wsl > "$XDG_CONFIG_HOME/devsetup/host"
 
 load() {
@@ -142,12 +152,18 @@ for _ in {1..50}; do [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || br
 [[ ! -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || fail "the background check kept its lock"
 unset _zsh_profile_update_started
 
-# profile-update takes no arguments, runs the flake's deploy app for this target, and the
-# deployed generation is then what main evaluates to: no notice.
+# profile-update takes `log` for an argument, nothing else. It runs the flake's deploy
+# app for this target, and the deployed generation is then what main evaluates to: no
+# notice.
+update_log="$XDG_STATE_HOME/devsetup/update.log"
+entry_count() { grep -Ec '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}$' "$update_log"; }
+[[ "$(profile-update log)" == "No update logged yet"* ]] || fail "an empty log did not say so"
+profile-update log now >/dev/null 2>&1 && fail "'log' with arguments accepted"
 profile-update --force >/dev/null 2>&1 && fail "arguments accepted"
 : > "$TEST_ROOT/nix.log"
 touch "$TEST_ROOT/deploy-fails"
 profile-update >/dev/null 2>&1 && fail "a failed deploy reported success"
+[[ ! -e "$update_log" ]] || fail "a failed deploy logged an entry"
 rm -f "$TEST_ROOT/deploy-fails"
 out="$(profile-update 2>&1)" || fail "profile-update: $out"
 grep -Fxq "nix run --refresh $flake#deploy -- $(_zsh_profile_target)" "$TEST_ROOT/nix.log" \
@@ -157,6 +173,19 @@ grep -Fxq "sandbox doctor" "$TEST_ROOT/nix.log" || fail "sandbox doctor not run
 grep -Fxq "remote=$TEST_ROOT/gen-new" "$XDG_CACHE_HOME/devsetup/update-check" || fail "check not reset to the deployed generation"
 [[ -z "$(_zsh_profile_update_notify)" ]] || fail "notice right after profile-update"
 
+# The switch went into the log, dated, even though no package version changed (the
+# stub's `nix store diff-closures` answers nothing): the log is also when the machine
+# updated. `profile-update log` shows it.
+grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}$' "$update_log" \
+  || fail "the logged entry is not dated: $(cat "$update_log")"
+grep -Fxq '  no package version changed' "$update_log" || fail "a version-free switch was not logged"
+[[ "$(profile-update log)" == *"no package version changed"* ]] || fail "profile-update log hid the entry"
+
+# A deploy that switches nothing (main was already deployed) logs nothing new.
+had="$(entry_count)"
+profile-update >/dev/null || fail "a no-op deploy failed"
+[[ "$(entry_count)" == "$had" ]] || fail "a no-op deploy logged an entry"
+
 # This shell started on the old generation: the drift warning says so; a new shell, the
 # `exec zsh` it asks for, takes the new one as its own.
 [[ "$(_zsh_profile_drift_check)" == *"switched after this shell started"* ]] || fail "no drift warning"
@@ -164,7 +193,8 @@ load
 [[ -z "$(_zsh_profile_drift_check)" ]] || fail "drift warning in a shell started on the deployed generation"
 
 # After a switch the report names the profile's own packages that changed version and
-# counts the dependencies; a size-only change and an unchanged generation say nothing.
+# counts the dependencies, with a size-only change and an unchanged generation saying
+# nothing; only an actual switch is a report to log.
 stubs="$TEST_ROOT/nix-stubs"; mkdir -p "$stubs"
 cat > "$stubs/nix-store" <<'EOF'
 #!/bin/bash
@@ -181,14 +211,30 @@ cat > "$stubs/nix" <<'EOF'
 printf 'fzf: 0.74.4 \xe2\x86\x92 0.75.0, \e[31;1m12.0 KiB\e[0m\nglibc: 2.44 \xe2\x86\x92 2.45, 1.2 MiB\nncurses: 4.0 KiB\nripgrep: 15.1.0 \xe2\x86\x92 \xe2\x88\x85, -3.1 MiB\n'
 EOF
 chmod +x "$stubs/nix" "$stubs/nix-store"
-report="$(PATH="$stubs:$PATH" _zsh_profile_package_changes /nix/store/old-env /nix/store/new-env)"
-[[ "$report" == *"• fzf: 0.74.4 → 0.75.0"* ]] || fail "own package not listed: $report"
-[[ "$report" != *KiB* ]] || fail "size left in the report: $report"
-[[ "$report" == *"and 1 of their dependencies"* ]] || fail "dependency count: $report"
-[[ "$report" != *ncurses* ]] || fail "size-only change listed: $report"
-[[ "$report" == *"• ripgrep: 15.1.0 → ∅"* ]] || fail "a removed package is not listed: $report"
-[[ -z "$(PATH="$stubs:$PATH" _zsh_profile_package_changes /nix/store/new-env /nix/store/new-env)" ]] \
-  || fail "report for an unchanged generation"
+reply=()
+PATH="$stubs:$PATH" _zsh_profile_package_changes /nix/store/old-env /nix/store/new-env \
+  || fail "a switch produced no report"
+[[ "${reply[1]}" == "fzf: 0.74.4 → 0.75.0" ]] || fail "own package not listed: ${reply[*]}"
+[[ "${reply[2]}" == "ripgrep: 15.1.0 → ∅" ]] || fail "a removed package is not listed: ${reply[*]}"
+[[ "${reply[3]}" == "and 1 of their dependencies" ]] || fail "dependency count: ${reply[*]}"
+[[ ${#reply} -eq 3 ]] || fail "size-only change listed: ${reply[*]}"
+reply=()
+_zsh_profile_package_changes /nix/store/new-env /nix/store/new-env \
+  && fail "an unchanged generation is reported as a switch"
+[[ ${#reply} -eq 0 ]] || fail "an unchanged generation listed: ${reply[*]}"
+
+# The report of a switch is kept in the log, one dated entry per switch, newest entries
+# only.
+PATH="$stubs:$PATH" _zsh_profile_package_changes /nix/store/old-env /nix/store/new-env
+_zsh_profile_update_log_add "${reply[@]}"
+grep -Fxq '  • fzf: 0.74.4 → 0.75.0' "$update_log" || fail "report line missing from the log: $(cat "$update_log")"
+grep -Fxq '  • and 1 of their dependencies' "$update_log" || fail "dependency line missing from the log"
+[[ "$(profile-update log)" == *"  • ripgrep: 15.1.0 → ∅"* ]] || fail "profile-update log hid a removed package"
+_zsh_profile_update_log_add "sentinel-old: 1.0 → 2.0"
+grep -Fxq '  • sentinel-old: 1.0 → 2.0' "$update_log" || fail "entry vanished before the cap was reached"
+for _ in {1..60}; do _zsh_profile_update_log_add; done
+[[ "$(entry_count)" == 50 ]] || fail "the log keeps $(entry_count) entries, not 50"
+grep -q sentinel-old "$update_log" && fail "the cap did not drop the oldest entry"
 
 # Without a Nix state directory in XDG_STATE_HOME, the profile is the global per-user
 # one, as home-manager itself chooses.
```

## Candidate B: final message to the user
```text
Committed as `14421b3`, working tree clean, gitleaks hook passed. Here's a summary of what was done:

## What you asked for

**1. `update-profile` shows which packages were bumped and to which version** — on Linux this report already existed (`nix store diff-closures` over the profile, naming the profile's own packages with `old → new` and counting dependency moves); it now also survives the switch:

**2. Stored in a log** — every switch that moves a version appends one timestamped block to `~/.local/state/devsetup/package-changes.log`:

```
[2025-12-12 09:31:04]
 • fzf: 0.74.4 → 0.75.0
 • and 1 of their dependencies
```

A switch that changes no version logs nothing. The file keeps its newest 400 lines (rewritten only when an append crosses the cap).

**3. `profile-update log`** (also `update-profile log`) prints the log back; with nothing logged yet it says so instead of failing. `profile-update log extra` is refused with usage.

## Windows parity

`profile-update` on Windows reports what a deploy brought as commit subjects ("Changes:"), not package versions (packages there are provisioned by `install.ps1`, not per-deploy). That report is now appended, timestamped, to `%LOCALAPPDATA%\devsetup\profile-update.log` via a `profile.d` helper, and `profile-update log` reads it back — same argument handling (unknown arguments warned, `log` reads).

## Files changed

- `common/zsh/profile-update.zsh` — log path, `log` subcommand, `_zsh_profile_log_package_changes`; the report emitter no longer prints its own header (the caller adds it and files the report)
- `windows11/profile.d/31-profile-update.ps1` — `$Global:DevsetupUpdateLogFile`, `_devsetup-log-changes`, `log` subcommand
- `scripts/test-profile-update.zsh` — empty-log message, report shown + logged with timestamp, `profile-update log`/alias read-back, unchanged switch logs nothing, 400-line cap, `log extra` refused (stubs moved ahead of the deploy flow so the real `profile-update` path exercises the report)
- `USAGE.md`, `CHEATSHEET.md`, `windows11/CHEATSHEET.md` — the log and the `log` form

## Verification

`zsh scripts/test-profile-update.zsh` passes; a pwsh smoke test exercised the Windows log path (empty message, append + timestamp, cap, read-back, no-arg deploy path intact). `bash scripts/validate.sh` shows all checks and tests green except three stages (`test-agent-sandbox-launch`, `test-deploy-checklist`, `test-deploy`) that fail identically on the pristine HEAD — environmental to this container (no setgid privileges; machine-state `~/.pi/agent/models.json`), not caused by this change.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/CHEATSHEET.md b/CHEATSHEET.md
index f765a2c..924c729 100644
--- a/CHEATSHEET.md
+++ b/CHEATSHEET.md
@@ -9,6 +9,7 @@ own sheet: [windows11/CHEATSHEET.md](windows11/CHEATSHEET.md).
 | Command | Does |
 | --- | --- |
 | `profile-update` (`update-profile`) | deploy `main` of the flake (`nix run …#deploy`), reload the shell |
+| `profile-update log` | the package versions the switches before this one changed |
 | `update-agents` (`agents-update`) | update Claude Code, Codex, OpenCode, Pi and the Pi packages |
 | `sandbox`, `sb` | run, inspect and open up the agent sandbox; `sandbox` alone prints the usage |
 | `sb status [-C <dir>]` · `sb doctor` · `sb net` | the plan from a directory · boundary, harness startup, profiles · requested, installed, live |
diff --git a/USAGE.md b/USAGE.md
index e067a97..edf4db6 100644
--- a/USAGE.md
+++ b/USAGE.md
@@ -91,9 +91,11 @@ On Linux there is no clone to keep current. `profile-update` (also `update-profi
 `nix run --refresh git+ssh://git@github.com/FactusConsulting/devsetup#deploy -- <target>`:
 Nix fetches `main`, and the flake's `deploy` app runs that revision's `deploy.sh` from the
 store copy and switches from the same copy. Then `sandbox doctor` runs, the packages
-whose version changed are listed, and the shell reloads when that is safe (a shell with
-background jobs gets the `exec zsh` instruction instead). `DEVSETUP_FLAKE` in
-`~/.zshrc.local` names another flake, a fork or a local path.
+whose version changed are listed and appended, timestamped, to
+`~/.local/state/devsetup/package-changes.log` — `profile-update log` reads that log back
+— and the shell reloads when that is safe (a shell with background jobs gets the
+`exec zsh` instruction instead). `DEVSETUP_FLAKE` in `~/.zshrc.local` names another
+flake, a fork or a local path.
 
 A new shell checks at most once a day, in the background: it evaluates this host's
 generation on `main` (`nix eval`, nothing is built) and compares the store path with the
@@ -111,6 +113,8 @@ the machine to `main`. A new file counts once it is `git add`ed: the flake sees
 Git tracks. A shell started before a switch says so once and asks for `exec zsh`.
 
 On Windows, `profile-update` still pulls `main` into a runtime clone and deploys it.
+`profile-update log` shows what past deploys brought, from the log kept beside the stamps
+in `%LOCALAPPDATA%\devsetup`.
 `DEVSETUP_RUNTIME_REPO` moves that clone; it has to be a real environment variable set
 before the session starts, `setx DEVSETUP_RUNTIME_REPO <path>` and then a new PowerShell,
 because `profile.d/31-profile-update.ps1` reads it while the profile loads.
diff --git a/common/zsh/profile-update.zsh b/common/zsh/profile-update.zsh
index 70b6ea4..da4fbed 100644
--- a/common/zsh/profile-update.zsh
+++ b/common/zsh/profile-update.zsh
@@ -3,7 +3,9 @@
 # profile-update deploys main of the repository: Nix fetches the flake and runs its
 # `deploy` app (flake.nix), which runs that revision's common/deploy.sh from the store and
 # switches from the same store copy. There is no clone to pull and no record to keep: the
-# deployed generation is the Home Manager profile itself.
+# deployed generation is the Home Manager profile itself. The package report a switch
+# produces is also appended, timestamped, to ~/.local/state/devsetup/package-changes.log,
+# and `profile-update log` reads that log back.
 #
 # Opening a shell may CHECK, but never deploys. At most once a day, from the first prompt,
 # a background job evaluates this host's generation on main (`nix eval`, no build) and
@@ -22,6 +24,8 @@ zmodload -F zsh/datetime p:EPOCHSECONDS b:strftime 2>/dev/null
 _zsh_devsetup_state_dir="${XDG_CACHE_HOME:-$HOME/.cache}/devsetup"
 _zsh_devsetup_check_file="$_zsh_devsetup_state_dir/update-check"
 _zsh_devsetup_check_lock="$_zsh_devsetup_state_dir/update-check.lock"
+# User-facing history, not a cache: the log of what a switch did to the package versions.
+_zsh_devsetup_package_log="${XDG_STATE_HOME:-$HOME/.local/state}/devsetup/package-changes.log"
 _zsh_profile_update_frequency_seconds=86400
 # The flake profile-update deploys and the check evaluates. Read when used, not when this
 # file loads: ~/.zshrc.local, which may name another (a fork or a local path), loads later.
@@ -94,10 +98,24 @@ _zsh_profile_target() {
 # update-agents, with its own pace. A feature branch is deployed from its clone with
 # <target>/deploy.sh instead, and the next profile-update returns the machine to main.
 profile-update() {
-  local before flake
+  local before flake report
+
+  # The package log of the switches before this one.
+  if [[ "${1-}" == log ]]; then
+    if (( $# > 1 )); then
+      print -u2 'usage: profile-update [log]'
+      return 2
+    fi
+    if [[ -s "$_zsh_devsetup_package_log" ]]; then
+      command cat "$_zsh_devsetup_package_log"
+    else
+      print -r -- 'No package changes logged yet — a switch that moves a version starts the log.'
+    fi
+    return 0
+  fi
 
   if [[ $# -gt 0 ]]; then
-    print -u2 'usage: profile-update    # deploy main of the devsetup flake'
+    print -u2 'usage: profile-update [log]    # deploy main of the devsetup flake; log: what past switches changed'
     return 2
   fi
 
@@ -119,7 +137,12 @@ profile-update() {
   _zsh_devsetup_write_kv "$_zsh_devsetup_check_file" \
     at "$(_zsh_devsetup_now)" flake "$flake" remote "$(_zsh_devsetup_generation)"
 
-  _zsh_profile_package_changes "$before" "$(readlink -f ~/.nix-profile 2>/dev/null)"
+  report="$(_zsh_profile_package_changes "$before" "$(readlink -f ~/.nix-profile 2>/dev/null)")"
+  if [[ -n "$report" ]]; then
+    print -r -- "Package versions:"
+    print -r -- "$report"
+    _zsh_profile_log_package_changes "$report"
+  fi
 
   # Reload in place instead of asking for it: exec replaces this shell and never
   # returns. Only an interactive shell with NO jobs may do that — a script must get
@@ -140,8 +163,9 @@ profile-update() {
 # Same command under both word orders — muscle memory differs between machines.
 alias update-profile='profile-update'
 
-# The packages whose version a switch changed: the profile's own packages by name, and
-# how many of their dependencies moved. A rebuild at the same version is not listed.
+# The packages whose version a switch changed, as the report's lines: the profile's own
+# packages by name, and how many of their dependencies moved. A rebuild at the same
+# version is not listed. profile-update adds the header and files the report in the log.
 _zsh_profile_package_changes() {
   local before="$1" after="$2" line name top
   local -a own listed
@@ -164,12 +188,31 @@ _zsh_profile_package_changes() {
     if (( ${own[(Ie)$name]} )); then listed+=(" • $line"); else deps=$(( deps + 1 )); fi
   done < <(nix store diff-closures "$before" "$after" 2>/dev/null | sed -e $'s/\e\\[[0-9;]*m//g')
   if (( ${#listed} + deps == 0 )); then return 0; fi
-  print -r -- "Package versions:"
   if (( ${#listed} )); then print -rl -- "${listed[@]}"; fi
   if (( deps )); then print -r -- " • and $deps of their dependencies"; fi
   return 0
 }
 
+# The report outlives the terminal: one timestamped block per switch that moved a version,
+# in the state directory, for 'profile-update log'. The file keeps its newest 400 lines;
+# only an append that crosses the cap rewrites the file.
+_zsh_profile_log_package_changes() {
+  local stamp tmp lines
+  command mkdir -p "${_zsh_devsetup_package_log:h}" || return 1
+  stamp="$(strftime '%Y-%m-%d %H:%M:%S' "$(_zsh_devsetup_now)" 2>/dev/null)" \
+    || stamp="$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)" \
+    || return 0
+  {
+    print -r -- "[$stamp]"
+    print -r -- "$1"
+  } >> "$_zsh_devsetup_package_log" || return 1
+  lines="$(wc -l < "$_zsh_devsetup_package_log")"
+  if (( lines > 400 )); then
+    tmp="$_zsh_devsetup_package_log.tmp.$$"
+    tail -n 400 "$_zsh_devsetup_package_log" > "$tmp" && command mv -f "$tmp" "$_zsh_devsetup_package_log"
+  fi
+}
+
 # mkdir is an atomic, portable lock: several new terminal tabs should perform one
 # evaluation, not one each. Recover a lock left by an interrupted shell.
 _zsh_profile_update_lock() {
diff --git a/scripts/test-profile-update.zsh b/scripts/test-profile-update.zsh
index e70e983..a7f8ce3 100644
--- a/scripts/test-profile-update.zsh
+++ b/scripts/test-profile-update.zsh
@@ -33,7 +33,8 @@ echo "nix \$*" >> "$TEST_ROOT/nix.log"
 case "\$1" in
   eval) [[ -f "$TEST_ROOT/remote" ]] && cat "$TEST_ROOT/remote" || exit 1 ;;
   run) [[ -e "$TEST_ROOT/deploy-fails" ]] && exit 1
-       ln -sfn "$TEST_ROOT/gen-new" "$XDG_STATE_HOME/nix/profiles/home-manager" ;;
+       ln -sfn "$TEST_ROOT/gen-new" "$XDG_STATE_HOME/nix/profiles/home-manager"
+       ln -sfn "$TEST_ROOT/gen-new" "$HOME/.nix-profile" ;;
 esac
 EOF
 # sandbox records the doctor run profile-update ends with.
@@ -42,6 +43,7 @@ echo \"sandbox \$*\" >> '$TEST_ROOT/nix.log'" > "$TEST_ROOT/bin/sandbox"
 chmod +x "$TEST_ROOT/bin/nix" "$TEST_ROOT/bin/sandbox"
 export PATH="$TEST_ROOT/bin:/usr/bin:/bin"
 ln -sfn "$TEST_ROOT/gen-old" "$XDG_STATE_HOME/nix/profiles/home-manager"
+ln -sfn "$TEST_ROOT/gen-old" "$HOME/.nix-profile"
 print -r -- wsl > "$XDG_CONFIG_HOME/devsetup/host"
 
 load() {
@@ -57,6 +59,10 @@ grep -Fxq 'add-zsh-hook precmd _zsh_profile_update_prompt' "$TEST_ROOT/hooks.log
 [[ ! -e "$TEST_ROOT/nix.log" ]] || fail "loading the module called nix"
 _zsh_profile_update_due || fail "no record, yet the check is not due"
 
+# The log starts empty: the command says so instead of failing.
+[[ "$(profile-update log)" == *"No package changes logged yet"* ]] \
+  || fail "the empty log was not announced"
+
 # The check evaluates this host's generation on main and keeps the store path.
 print -r -- "$TEST_ROOT/gen-old" > "$TEST_ROOT/remote"
 check
@@ -142,14 +148,40 @@ for _ in {1..50}; do [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || br
 [[ ! -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || fail "the background check kept its lock"
 unset _zsh_profile_update_started
 
-# profile-update takes no arguments, runs the flake's deploy app for this target, and the
-# deployed generation is then what main evaluates to: no notice.
+# The report's sources, stubbed: nix-store answers for two generations' package
+# environments (ripgrep only before, fzf and git after), and nix answers `nix store
+# diff-closures` with the moves between them — everything else it delegates to the
+# deploy/eval stub above.
+stubs="$TEST_ROOT/nix-stubs"; mkdir -p "$stubs"
+cat > "$stubs/nix-store" <<EOF
+#!/bin/bash
+case "\$3" in
+  "$TEST_ROOT/gen-new"|/nix/store/new-env) echo /nix/store/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa-home-manager-path ;;
+  "$TEST_ROOT/gen-old"|/nix/store/old-env) echo /nix/store/dddddddddddddddddddddddddddddddd-home-manager-path ;;
+  *dddd-home-manager-path) echo /nix/store/eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee-ripgrep-15.1.0 ;;
+  *home-manager-path) printf '%s\n' /nix/store/bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb-fzf-0.75.0 \
+                        /nix/store/cccccccccccccccccccccccccccccccc-git-2.56.0 ;;
+esac
+EOF
+cat > "$stubs/nix" <<EOF
+#!/bin/bash
+if [[ "\$1 \$2" == 'store diff-closures' ]]; then
+  printf 'fzf: 0.74.4 \xe2\x86\x92 0.75.0, \e[31;1m12.0 KiB\e[0m\nglibc: 2.44 \xe2\x86\x92 2.45, 1.2 MiB\nncurses: 4.0 KiB\nripgrep: 15.1.0 \xe2\x86\x92 \xe2\x88\x85, -3.1 MiB\n'
+  exit 0
+fi
+exec "$TEST_ROOT/bin/nix" "\$@"
+EOF
+chmod +x "$stubs/nix" "$stubs/nix-store"
+
+# profile-update takes no arguments beyond `log`, runs the flake's deploy app for this
+# target, and the deployed generation is then what main evaluates to: no notice.
 profile-update --force >/dev/null 2>&1 && fail "arguments accepted"
+profile-update log extra >/dev/null 2>&1 && fail "'log' takes no further arguments"
 : > "$TEST_ROOT/nix.log"
 touch "$TEST_ROOT/deploy-fails"
 profile-update >/dev/null 2>&1 && fail "a failed deploy reported success"
 rm -f "$TEST_ROOT/deploy-fails"
-out="$(profile-update 2>&1)" || fail "profile-update: $out"
+out="$(PATH="$stubs:$PATH" profile-update 2>&1)" || fail "profile-update: $out"
 grep -Fxq "nix run --refresh $flake#deploy -- $(_zsh_profile_target)" "$TEST_ROOT/nix.log" \
   || fail "deploy app not run: $(cat "$TEST_ROOT/nix.log")"
 grep -Fxq "sandbox doctor" "$TEST_ROOT/nix.log" || fail "sandbox doctor not run after the deploy"
@@ -157,30 +189,31 @@ grep -Fxq "sandbox doctor" "$TEST_ROOT/nix.log" || fail "sandbox doctor not run
 grep -Fxq "remote=$TEST_ROOT/gen-new" "$XDG_CACHE_HOME/devsetup/update-check" || fail "check not reset to the deployed generation"
 [[ -z "$(_zsh_profile_update_notify)" ]] || fail "notice right after profile-update"
 
+# The switch moved the package profile, so the report is shown, and filed timestamped in
+# the state directory where 'profile-update log' reads it back.
+[[ "$out" == *"Package versions:"* ]] || fail "no report header: $out"
+[[ "$out" == *"• fzf: 0.74.4 → 0.75.0"* ]] || fail "no report in the output: $out"
+log_file="$XDG_STATE_HOME/devsetup/package-changes.log"
+grep -Fxq ' • fzf: 0.74.4 → 0.75.0' "$log_file" || fail "the report was not logged"
+grep -Eq '^\[[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}\]$' "$log_file" \
+  || fail "the log entry has no timestamp: $(cat "$log_file")"
+[[ "$(profile-update log)" == *"• ripgrep: 15.1.0 → ∅"* ]] || fail "'profile-update log' shows nothing"
+[[ "$(update-profile log)" == *"• fzf: 0.74.4 → 0.75.0"* ]] || fail "the alias does not read the log"
+
+# A switch that moves no version logs nothing and says nothing.
+before_lines="$(wc -l < "$log_file")"
+out="$(PATH="$stubs:$PATH" profile-update 2>&1)" || fail "second profile-update: $out"
+[[ "$out" != *"Package versions:"* ]] || fail "a report for an unchanged generation: $out"
+[[ "$(wc -l < "$log_file")" == "$before_lines" ]] || fail "an unchanged switch logged an entry"
+
 # This shell started on the old generation: the drift warning says so; a new shell, the
 # `exec zsh` it asks for, takes the new one as its own.
 [[ "$(_zsh_profile_drift_check)" == *"switched after this shell started"* ]] || fail "no drift warning"
 load
 [[ -z "$(_zsh_profile_drift_check)" ]] || fail "drift warning in a shell started on the deployed generation"
 
-# After a switch the report names the profile's own packages that changed version and
-# counts the dependencies; a size-only change and an unchanged generation say nothing.
-stubs="$TEST_ROOT/nix-stubs"; mkdir -p "$stubs"
-cat > "$stubs/nix-store" <<'EOF'
-#!/bin/bash
-case "$3" in
-  /nix/store/new-env) echo /nix/store/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa-home-manager-path ;;
-  /nix/store/old-env) echo /nix/store/dddddddddddddddddddddddddddddddd-home-manager-path ;;
-  *dddd-home-manager-path) echo /nix/store/eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee-ripgrep-15.1.0 ;;
-  *home-manager-path) printf '%s\n' /nix/store/bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb-fzf-0.75.0 \
-                        /nix/store/cccccccccccccccccccccccccccccccc-git-2.56.0 ;;
-esac
-EOF
-cat > "$stubs/nix" <<'EOF'
-#!/bin/bash
-printf 'fzf: 0.74.4 \xe2\x86\x92 0.75.0, \e[31;1m12.0 KiB\e[0m\nglibc: 2.44 \xe2\x86\x92 2.45, 1.2 MiB\nncurses: 4.0 KiB\nripgrep: 15.1.0 \xe2\x86\x92 \xe2\x88\x85, -3.1 MiB\n'
-EOF
-chmod +x "$stubs/nix" "$stubs/nix-store"
+# The report lines themselves: the profile's own packages that changed version and the
+# dependency count; a size-only change and an unchanged generation say nothing.
 report="$(PATH="$stubs:$PATH" _zsh_profile_package_changes /nix/store/old-env /nix/store/new-env)"
 [[ "$report" == *"• fzf: 0.74.4 → 0.75.0"* ]] || fail "own package not listed: $report"
 [[ "$report" != *KiB* ]] || fail "size left in the report: $report"
@@ -190,6 +223,12 @@ report="$(PATH="$stubs:$PATH" _zsh_profile_package_changes /nix/store/old-env /n
 [[ -z "$(PATH="$stubs:$PATH" _zsh_profile_package_changes /nix/store/new-env /nix/store/new-env)" ]] \
   || fail "report for an unchanged generation"
 
+# The log keeps its newest 400 lines, the newest entry included.
+{ repeat 399 print -r -- filler; } > "$log_file"
+_zsh_profile_log_package_changes $' • solo: 1.0 → 2.0'
+(( $(wc -l < "$log_file") == 400 )) || fail "the log was not capped: $(wc -l < "$log_file") lines"
+[[ "$(tail -n 1 "$log_file")" == ' • solo: 1.0 → 2.0' ]] || fail "the cap dropped the newest entry"
+
 # Without a Nix state directory in XDG_STATE_HOME, the profile is the global per-user
 # one, as home-manager itself chooses.
 ( XDG_STATE_HOME="$TEST_ROOT/no-state" NIX_STATE_DIR="$TEST_ROOT/nix-var" USER=tester load
diff --git a/windows11/CHEATSHEET.md b/windows11/CHEATSHEET.md
index b843a12..968185e 100644
--- a/windows11/CHEATSHEET.md
+++ b/windows11/CHEATSHEET.md
@@ -61,6 +61,7 @@ tmux runs in WSL, not native PowerShell — its bindings are in the Linux
 | k8s      | `k` · `kc`/`kn` · `kgn` · `k9s`       | `kc`/`kn` = kubectx/kubens                 |
 | docker   | `d` · `dc` · `drm`/`drmf` · `n`       | `n` = nerdctl                              |
 | devsetup | `profile-update` / `update-profile`   | pull `main` into the runtime clone and deploy |
+| devsetup | `profile-update log`                  | what past deploys brought, from the log |
 
 ## Tips
 
diff --git a/windows11/profile.d/31-profile-update.ps1 b/windows11/profile.d/31-profile-update.ps1
index 65471f7..5f8b547 100644
--- a/windows11/profile.d/31-profile-update.ps1
+++ b/windows11/profile.d/31-profile-update.ps1
@@ -52,6 +52,7 @@ $Global:DevsetupRepo = if (Test-Path (Join-Path $Global:DevsetupRuntimeRepo '.gi
 $Global:DevsetupUpdateStampFile      = Join-Path $Global:DevsetupCacheDir 'profile-update-check.stamp'
 $Global:DevsetupUpdateNoticeFile     = Join-Path $Global:DevsetupCacheDir 'profile-update.notice'
 $Global:DevsetupUpdateLockDir        = Join-Path $Global:DevsetupCacheDir 'profile-update-check.lock'
+$Global:DevsetupUpdateLogFile        = Join-Path $Global:DevsetupCacheDir 'profile-update.log'
 $Global:DevsetupUpdateFrequencyDays  = 1
 
 function global:Update-DevsetupAgentClis {
@@ -115,8 +116,38 @@ $Global:DevsetupUpdatePaths = @(
     'common/pi/anthropic-auth.json'
 )
 
-# Explicit updater — never runs on its own, only when the user calls it.
+# The changes report outlives the terminal: one timestamped block per deploy that brought
+# something for this machine, read back with 'profile-update log'. The file keeps its
+# newest 400 lines; only an append that crosses the cap rewrites it.
+function global:_devsetup-log-changes {
+    param([Parameter(Mandatory)][string[]]$Lines)
+
+    $stamp = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
+    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Global:DevsetupUpdateLogFile) | Out-Null
+    Add-Content -Path $Global:DevsetupUpdateLogFile -Value (@("[$stamp]") + $Lines) -Encoding utf8NoBOM
+    if ((Get-Content $Global:DevsetupUpdateLogFile).Count -gt 400) {
+        Set-Content -Path $Global:DevsetupUpdateLogFile -Value (Get-Content $Global:DevsetupUpdateLogFile -Tail 400) -Encoding utf8NoBOM
+    }
+}
+
+# Explicit updater — never runs on its own, only when the user calls it. `log` reads back
+# the changes report every deploy appends to $Global:DevsetupUpdateLogFile.
 function global:profile-update {
+    param([string]$Action)
+
+    if ($Action -eq 'log') {
+        if (Test-Path $Global:DevsetupUpdateLogFile) {
+            Get-Content $Global:DevsetupUpdateLogFile
+        } else {
+            Write-Host 'No changes logged yet — a deploy that brings something new for this machine starts the log.'
+        }
+        return
+    }
+    if ($Action) {
+        Write-Warning "profile-update: unknown argument '$Action'. Use 'profile-update', or 'profile-update log' for the log."
+        return
+    }
+
     $repo = $Global:DevsetupRepo
     if (-not $Global:DevsetupSourceRepo -and -not (Test-Path (Join-Path $Global:DevsetupRuntimeRepo '.git'))) {
         Write-Warning 'profile-update: could not find a devsetup clone.'
@@ -186,6 +217,7 @@ function global:profile-update {
                 # provision.
                 Write-Host 'Changes:' -ForegroundColor Cyan
                 $changes | ForEach-Object { Write-Host $_ }
+                _devsetup-log-changes $changes
             }
         }
     }
```
