# Task D304 (devsetup, feature)
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the devsetup repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

User request:
I want the update profile to tell me when a deploy.shell or setup.shell or deploy ps1 or whatever needs to be run because I can't remember that on each machine.

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
profile-update prints a notice only when main changed what setup.sh / install.ps1 (deploy scripts) provision since they were last run on this machine (e.g. a fingerprint recorded by setup and compared on update), on Linux and Windows; not a reminder every time; tests; `scripts/validate.sh` passes.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| validate | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/USAGE.md b/USAGE.md
index 067dd07..96b19d3 100644
--- a/USAGE.md
+++ b/USAGE.md
@@ -10,7 +10,7 @@ Two commands per machine, and the difference matters:
 
 | | Does | When |
 | --- | --- | --- |
-| `setup.sh` / `install.ps1` | Installs packages and system settings: on Linux, switches the system half (`nix/system/`). Needs sudo. | Once, on a new machine; again when a step or the system half changes |
+| `setup.sh` / `install.ps1` | Installs packages and system settings: on Linux, switches the system half (`nix/system/`). Needs sudo. | Once, on a new machine; again when a new shell says `main` changed it |
 | `deploy.sh` / `deploy.ps1` | Puts the configuration in place: on Linux, switches the Home Manager generation. No sudo. | After every edit |
 
 Both are safe to run again, and on Linux both refuse the other machine's target: the
@@ -143,6 +143,21 @@ the shell says so, on Windows too:
 devsetup: flake.lock on main is 6 days old — the update pipeline may be failing
 ```
 
+`profile-update` never runs `setup.sh`, so the same check also asks what `main` wants of
+it: the store path `main`'s system half evaluates to, against system-manager's active
+generation, and a fingerprint of the scripts only `setup.sh` runs
+(`common/setup-fingerprint.sh`), against the one `setup.sh` recorded in
+`~/.local/state/devsetup/setup-applied` when it last finished. Either differing, or no
+active system generation at all, gives:
+
+```text
+devsetup: main changes what setup.sh provisions here (system half, setup scripts) — run bash wsl2/setup.sh in a clone of main
+```
+
+`profile-update` records what the `main` it deployed wants, so the shell it reloads into
+says so at once; only `setup.sh` marks that work done. A machine that has never run
+`setup.sh` since the record existed gets the notice once.
+
 The pipeline moves nixpkgs at most twice a day. `profile-update --latest` asks it to
 move now: it starts `update-lock.yml` forced (with `gh`), waits while CI validates both
 hosts and merges, and deploys `main` only once that run has passed. A failed run leaves
@@ -157,7 +172,9 @@ Git tracks. A shell started before a switch says so once and asks for `exec zsh`
 On Windows, `profile-update` still pulls `main` into a runtime clone and deploys it.
 `DEVSETUP_RUNTIME_REPO` moves that clone; it has to be a real environment variable set
 before the session starts, `setx DEVSETUP_RUNTIME_REPO <path>` and then a new PowerShell,
-because `profile.d/31-profile-update.ps1` reads it while the profile loads.
+because `profile.d/31-profile-update.ps1` reads it while the profile loads. `install.ps1`
+is the Windows `setup.sh`: it stamps its own Git blob when it finishes, and while `main`'s
+`install.ps1` is another, new shells say `devsetup: main changes what install.ps1 sets up`.
 
 The agent CLIs are updated separately, on Linux: `update-agents` (also `agents-update`)
 updates Claude Code, omp, Codex, Pi and the Pi packages, refreshes the sandbox
diff --git a/common/setup-fingerprint.sh b/common/setup-fingerprint.sh
new file mode 100755
index 0000000..2203d4c
--- /dev/null
+++ b/common/setup-fingerprint.sh
@@ -0,0 +1,20 @@
+#!/bin/bash
+# The fingerprint of what setup.sh provisions outside Nix for one target: one hash over
+# the scripts only setup.sh runs. setup.sh records it for its own tree when it finishes;
+# the update check computes it for main's store copy, and a difference is the
+# "run setup.sh" notice (common/zsh/profile-update.zsh). The system half is not in it:
+# that check compares system-manager's active generation with main's directly.
+#
+# Left out on purpose: deploy.sh and what it reads, which profile-update runs; the
+# agent CLIs' versions, which update-agents keeps; and the agent access material, which
+# `sandbox servers` and `sandbox kube` refresh on their own.
+#
+#   bash common/setup-fingerprint.sh <root> <wsl2|ubuntu26.04>
+set -euo pipefail
+export LC_ALL=C
+
+root="$1" target="$2"
+cd "$root"
+files=(common/setup.sh common/setup-*.sh common/apt-keys.sh "$target/setup.sh" "$target/setup-target.sh")
+[[ -f "$target/vendor-apps.sh" ]] && files+=("$target/vendor-apps.sh")
+sha256sum -- "${files[@]}" | sha256sum | cut -d' ' -f1
diff --git a/common/setup.sh b/common/setup.sh
index 17aa63f..bf4fd92 100644
--- a/common/setup.sh
+++ b/common/setup.sh
@@ -114,6 +114,16 @@ step "Deploy the configuration (common/ + $target/)"
 deploy_status=0
 bash "$ROOT/common/deploy.sh" "$target" || deploy_status=$?
 
+# What this run provisioned, for the update check's "run setup.sh" notice. Recorded with
+# warnings too: the summary below names what to repeat, and the system half's notice
+# follows system-manager's active generation rather than this record.
+setup_record="${XDG_STATE_HOME:-$HOME/.local/state}/devsetup/setup-applied"
+if fingerprint="$(bash "$ROOT/common/setup-fingerprint.sh" "$ROOT" "$target")"; then
+    mkdir -p "${setup_record%/*}" && printf 'setup=%s\n' "$fingerprint" > "$setup_record"
+else
+    warn "could not record what this run provisioned; new shells will keep asking for setup.sh"
+fi
+
 warn_summary
 rm -f -- "$DEVSETUP_WARN_LOG"
 exit "$deploy_status"
diff --git a/common/zsh/profile-update.zsh b/common/zsh/profile-update.zsh
index 70273d6..2e50a97 100644
--- a/common/zsh/profile-update.zsh
+++ b/common/zsh/profile-update.zsh
@@ -17,6 +17,13 @@
 # an automated pipeline; when main's lock is older than a few days, that pipeline is
 # likely failing, and the notice says so.
 #
+# And it asks what main wants of setup.sh, which profile-update does not run: the store
+# path main's system half evaluates to, against system-manager's active generation, and
+# the fingerprint of main's setup scripts (common/setup-fingerprint.sh), against the one
+# setup.sh recorded when it last finished. Either differing is the "run setup.sh"
+# notice. Only setup.sh writes its record; the check and profile-update write what main
+# wants, never what is applied.
+#
 # Every deploy appends what it changed to ${XDG_STATE_HOME:-~/.local/state}/devsetup/
 # profile-update.log, dependencies by name and version too; `profile-update log` shows it.
 # The screen gets one line per step, as common/log.sh prints them; what the steps print
@@ -24,7 +31,9 @@
 #
 # State in ${XDG_CACHE_HOME:-~/.cache}/devsetup/update-check: at, flake (the one
 # checked), remote (the store path its main evaluates to), locked (when main's nixpkgs
-# input was locked, in epoch seconds). The host's name is the generation's own
+# input was locked, in epoch seconds), system (main's system half) and setup (main's
+# setup fingerprint). setup.sh's own record is ${XDG_STATE_HOME:-~/.local/state}/
+# devsetup/setup-applied. The host's name is the generation's own
 # (~/.config/devsetup/host).
 
 zmodload -F zsh/datetime p:EPOCHSECONDS b:strftime 2>/dev/null
@@ -34,6 +43,9 @@ _zsh_devsetup_check_file="$_zsh_devsetup_state_dir/update-check"
 _zsh_devsetup_check_lock="$_zsh_devsetup_state_dir/update-check.lock"
 _zsh_profile_update_log="${XDG_STATE_HOME:-$HOME/.local/state}/devsetup/profile-update.log"
 _zsh_profile_deploy_log="${XDG_STATE_HOME:-$HOME/.local/state}/devsetup/deploy.log"
+_zsh_devsetup_setup_record="${XDG_STATE_HOME:-$HOME/.local/state}/devsetup/setup-applied"
+# The system half's active generation, which system-manager moves when it activates.
+_zsh_devsetup_system_profile=/nix/var/nix/profiles/system-manager-profiles/system-manager
 # Often enough to see each of the lock's twice-daily moves within hours of it.
 _zsh_profile_update_frequency_seconds=21600
 # Main's nixpkgs lock older than this many days raises the stalled-pipeline notice.
@@ -147,7 +159,7 @@ _zsh_profile_update_wait_for_nix() {
 # --latest first has the lock pipeline update nixpkgs now rather than at its next 11-hour
 # mark, and deploys once that update has been validated and merged.
 profile-update() {
-  local before after flake metadata locked
+  local before after flake metadata locked host
 
   if [[ "$*" == log ]]; then
     _zsh_profile_update_show_log
@@ -174,16 +186,22 @@ profile-update() {
   _zsh_profile_sandbox_doctor
 
   # The deploy just did what the check looks for: main is what is deployed now, and the
-  # metadata of the main it fetched says when its nixpkgs was locked. A stale age kept
-  # here would raise the stalled-pipeline notice until the next check, six hours out.
-  # Without an answer (offline), the age the last check found stays.
+  # metadata of the main it fetched says when its nixpkgs was locked and what it wants
+  # of setup.sh. A stale answer kept here would raise or hide notices until the next
+  # check, six hours out. Without an answer (offline), what the last check found stays.
   metadata="$(nix flake metadata --json "$flake" 2>/dev/null)" || metadata=""
   locked="$(_zsh_profile_update_locked "$metadata")"
   _zsh_devsetup_load_check
   [[ "${_zsh_devsetup_check[flake]-}" == "$flake" ]] || _zsh_devsetup_check=()
+  host="$(<"${XDG_CONFIG_HOME:-$HOME/.config}/devsetup/host")" 2>/dev/null || host=""
+  reply=()
+  [[ -n "$host" && -n "$metadata" ]] && _zsh_profile_update_setup_wanted "$flake" "$host"
+  local -A wanted=(system "" setup "" "${reply[@]}")
   _zsh_devsetup_write_kv "$_zsh_devsetup_check_file" \
     at "$(_zsh_devsetup_now)" flake "$flake" remote "$(_zsh_devsetup_generation)" \
-    locked "${locked:-${_zsh_devsetup_check[locked]-}}"
+    locked "${locked:-${_zsh_devsetup_check[locked]-}}" \
+    system "${wanted[system]:-${_zsh_devsetup_check[system]-}}" \
+    setup "${wanted[setup]:-${_zsh_devsetup_check[setup]-}}"
 
   after="$(readlink -f ~/.nix-profile 2>/dev/null)"
   _zsh_profile_version_changes "$before" "$after"
@@ -195,7 +213,8 @@ profile-update() {
   # returns. Only an interactive shell with NO jobs may do that — a script must get
   # its control flow back, and exec would silently orphan background or suspended
   # jobs out of the job table. $jobtexts, not $(jobs): command substitution runs in a
-  # subshell whose job table is not this shell's.
+  # subshell whose job table is not this shell's. The new shell's first prompt gives the
+  # notices, the setup.sh one among them.
   zmodload -F zsh/parameter p:jobtexts 2>/dev/null
   if [[ -o interactive ]] && (( ${#jobtexts} == 0 )); then
     print -r -- "Profile updated — reloading this shell."
@@ -205,6 +224,7 @@ profile-update() {
   # message is enough, so disarm it for this session.
   add-zsh-hook -d precmd _zsh_profile_drift_check 2>/dev/null
   print -r -- "Profile updated. Run 'exec zsh' to load it into this shell (jobs are still attached to this one)."
+  _zsh_profile_update_notify
 }
 
 # Same command under both word orders — muscle memory differs between machines.
@@ -391,15 +411,19 @@ _zsh_profile_update_evaluate() {
     remote="$(nix eval --refresh --raw \
       "$flake#homeConfigurations.$host.activationPackage.outPath" 2>/dev/null)" \
       || remote=""
+    reply=()
     if [[ "$remote" == /* ]]; then
       metadata="$(nix flake metadata --json --refresh "$flake" 2>/dev/null)" || metadata=""
       locked="$(_zsh_profile_update_locked "$metadata")"
+      _zsh_profile_update_setup_wanted "$flake" "$host"
     fi
+    local -A wanted=(system "" setup "" "${reply[@]}")
     # A record written since the lock was taken is profile-update's, for a newer main
     # than this evaluation saw; it stands.
     if [[ "$remote" == /* && ! "$_zsh_devsetup_check_file" -nt "$_zsh_devsetup_check_lock" ]]; then
       _zsh_devsetup_write_kv "$_zsh_devsetup_check_file" \
-        at "$(_zsh_devsetup_now)" flake "$flake" remote "$remote" locked "$locked"
+        at "$(_zsh_devsetup_now)" flake "$flake" remote "$remote" locked "$locked" \
+        system "${wanted[system]}" setup "${wanted[setup]}"
     fi
   } always {
     rmdir "$_zsh_devsetup_check_lock" 2>/dev/null
@@ -416,6 +440,43 @@ _zsh_profile_update_locked() {
   print -r -- "${${metadata#*\"lastModified\":}%%[^0-9]*}"
 }
 
+# What main wants of setup.sh on this host, into $reply as key value pairs: system, the
+# store path main's system half evaluates to, and setup, the fingerprint of main's setup
+# scripts by main's own common/setup-fingerprint.sh. Either is empty when it cannot be
+# had: offline, or a main from before the fingerprint. The source is prefetch's, not the
+# metadata's path: with lazy trees that path names a store object that was never written.
+_zsh_profile_update_setup_wanted() {
+  local flake="$1" host="$2" system="" setup="" src
+  system="$(nix eval --raw "$flake#systemConfigs.$host.outPath" 2>/dev/null)" || system=""
+  [[ "$system" == /* ]] || system=""
+  src="$(nix flake prefetch --json "$flake" 2>/dev/null | jq -r '.storePath // empty' 2>/dev/null)" || src=""
+  if [[ "$src" == /* && -f "$src/common/setup-fingerprint.sh" ]]; then
+    setup="$(bash "$src/common/setup-fingerprint.sh" "$src" "$(_zsh_profile_target)" 2>/dev/null)" \
+      || setup=""
+  fi
+  reply=(system "$system" setup "$setup")
+}
+
+# "Run setup.sh", when main's system half is not the active one, or main's setup scripts
+# are not the ones setup.sh last finished with. No active system generation at all is
+# a system half setup.sh has not applied: it goes on past a failed switch and still
+# records its scripts.
+_zsh_profile_update_setup_notice() {
+  local system="${_zsh_devsetup_check[system]-}" setup="${_zsh_devsetup_check[setup]-}"
+  local -a what
+  if [[ "$system" == /* ]] \
+      && { [[ ! -e "$_zsh_devsetup_system_profile" ]] || [[ "$system" != "${_zsh_devsetup_system_profile:A}" ]]; }; then
+    what+=("system half")
+  fi
+  if [[ -n "$setup" ]]; then
+    local -A applied
+    _zsh_devsetup_read_kv "$_zsh_devsetup_setup_record" && applied=("${reply[@]}")
+    [[ "${applied[setup]-}" == "$setup" ]] || what+=("setup scripts")
+  fi
+  (( ${#what} )) || return 0
+  print -P "%F{yellow}devsetup: main changes what setup.sh provisions here (${(j:, :)what})%f — run %F{cyan}bash $(_zsh_profile_target)/setup.sh%f in a clone of main"
+}
+
 # Due without an answer for this flake from the last day. An answer is a generation's
 # path; anything else in the record is no answer.
 _zsh_profile_update_due() {
@@ -433,6 +494,7 @@ _zsh_profile_update_notify() {
   if [[ "$remote" != "${_zsh_devsetup_hm_activated:A}" ]]; then
     print -P "%F{yellow}devsetup: main holds changes for this machine%f — run %F{cyan}profile-update%f"
   fi
+  _zsh_profile_update_setup_notice
   if [[ "$locked" == <-> ]]; then
     age=$(( $(_zsh_devsetup_now) - locked ))
     if (( age > _zsh_profile_update_stale_days * 86400 )); then
diff --git a/scripts/test-profile-update.zsh b/scripts/test-profile-update.zsh
index a90074f..f0af331 100644
--- a/scripts/test-profile-update.zsh
+++ b/scripts/test-profile-update.zsh
@@ -23,10 +23,12 @@ add-zsh-hook() { print -r -- "add-zsh-hook $*" >> "$TEST_ROOT/hooks.log"; }
 autoload() { :; }
 
 # nix records its calls. `nix eval` answers with what $TEST_ROOT/remote holds, or fails
-# when it is absent, as offline. `nix flake metadata` answers with a lock whose nixpkgs
-# was locked at the time $TEST_ROOT/locked holds, after another input's, or without a
-# nixpkgs node when it is absent. `nix run` is the deploy: it points the profile at the new generation, or
-# fails while $TEST_ROOT/deploy-fails exists.
+# when it is absent, as offline; for the system half, with $TEST_ROOT/system-remote. `nix
+# flake metadata` answers with a lock whose nixpkgs was locked at the time
+# $TEST_ROOT/locked holds, after another input's, or without a nixpkgs node when it is
+# absent. `nix flake prefetch` names the source $TEST_ROOT/source holds. `nix run` is the
+# deploy: it points the profile at the new generation, or fails while
+# $TEST_ROOT/deploy-fails exists.
 mkdir -p "$TEST_ROOT/bin" "$XDG_STATE_HOME/nix/profiles" "$XDG_STATE_HOME/home-manager/gcroots" \
   "$XDG_CONFIG_HOME/devsetup" \
   "$TEST_ROOT/gen-old" "$TEST_ROOT/gen-new"
@@ -35,8 +37,16 @@ cat > "$TEST_ROOT/bin/nix" <<EOF
 echo "nix \$*" >> "$TEST_ROOT/nix.log"
 [[ -n "\${STUB_SLOW-}" ]] && sleep 2
 case "\$1" in
-  eval) [[ -f "$TEST_ROOT/remote" ]] && cat "$TEST_ROOT/remote" || exit 1 ;;
-  flake) [[ -f "$TEST_ROOT/locked" ]] || { echo '{"lastModified":1,"locks":{"nodes":{"root":{}}}}'; exit 0; }
+  eval) if [[ "\$*" == *systemConfigs* ]]; then
+          [[ -f "$TEST_ROOT/system-remote" ]] && cat "$TEST_ROOT/system-remote" || exit 1
+        else
+          [[ -f "$TEST_ROOT/remote" ]] && cat "$TEST_ROOT/remote" || exit 1
+        fi ;;
+  flake) if [[ "\$2" == prefetch ]]; then
+           [[ -f "$TEST_ROOT/source" ]] || exit 1
+           printf '{"storePath":"%s"}\n' "\$(cat "$TEST_ROOT/source")"; exit 0
+         fi
+         [[ -f "$TEST_ROOT/locked" ]] || { echo '{"lastModified":1,"locks":{"nodes":{"root":{}}}}'; exit 0; }
          printf '{"lastModified":1,"locks":{"nodes":{"home-manager":{"locked":{"lastModified":2}},"nixpkgs":{"locked":{"lastModified":%s,"type":"github"}},"root":{"inputs":{"nixpkgs":"nixpkgs"}}}}}\n' "\$(cat "$TEST_ROOT/locked")" ;;
   run) [[ -e "$TEST_ROOT/deploy-fails" ]] && exit 1
        ln -sfn "$TEST_ROOT/gen-new" "$XDG_STATE_HOME/nix/profiles/home-manager"
@@ -127,6 +137,51 @@ ln -sfn "$TEST_ROOT/gen-new" "$XDG_STATE_HOME/nix/profiles/home-manager"
   || fail "a profile without a finished activation silenced the notice"
 ln -sfn "$TEST_ROOT/gen-old" "$XDG_STATE_HOME/nix/profiles/home-manager"
 
+# What main wants of setup.sh, which profile-update does not run: main's system half
+# against system-manager's active generation, and main's setup scripts against the
+# fingerprint setup.sh recorded when it last finished.
+_zsh_devsetup_system_profile="$TEST_ROOT/system-profile"
+mkdir -p "$TEST_ROOT/sys-old" "$TEST_ROOT/sys-new"
+ln -sfn "$TEST_ROOT/sys-old" "$_zsh_devsetup_system_profile"
+src="$TEST_ROOT/main-src"
+mkdir -p "$src/common" "$src/wsl2" "$src/ubuntu26.04"
+cp "$ROOT"/common/setup*.sh "$ROOT/common/apt-keys.sh" "$src/common/"
+for t in wsl2 ubuntu26.04; do cp "$ROOT/$t"/setup*.sh "$ROOT/$t"/vendor-apps.sh(N) "$src/$t/"; done
+applied="$XDG_STATE_HOME/devsetup/setup-applied"
+setup_wants() { bash "$src/common/setup-fingerprint.sh" "$src" "$(_zsh_profile_target)"; }
+print -r -- "$src" > "$TEST_ROOT/source"
+print -r -- "$TEST_ROOT/sys-old" > "$TEST_ROOT/system-remote"
+print -r -- "$TEST_ROOT/gen-old" > "$TEST_ROOT/remote"
+check
+grep -Fxq "system=$TEST_ROOT/sys-old" "$XDG_CACHE_HOME/devsetup/update-check" || fail "main's system half not kept"
+grep -Fxq "setup=$(setup_wants)" "$XDG_CACHE_HOME/devsetup/update-check" || fail "main's setup fingerprint not kept"
+# setup.sh has never recorded a run: its scripts are due.
+[[ "$(_zsh_profile_update_notify)" == *"setup.sh provisions here (setup scripts)"*"$(_zsh_profile_target)/setup.sh"* ]] \
+  || fail "no setup notice without a recorded run: $(_zsh_profile_update_notify)"
+[[ "$(_zsh_profile_update_notify)" != *"main holds changes"* ]] || fail "the setup notice raised the deploy notice"
+mkdir -p "${applied:h}"; print -r -- "setup=$(setup_wants)" > "$applied"
+[[ -z "$(_zsh_profile_update_notify)" ]] || fail "setup notice although setup.sh ran main's scripts"
+# Main's system half moves on, then a setup script changes too.
+print -r -- "$TEST_ROOT/sys-new" > "$TEST_ROOT/system-remote"
+check
+[[ "$(_zsh_profile_update_notify)" == *"(system half)"* ]] || fail "no notice for a new system half: $(_zsh_profile_update_notify)"
+print -r -- '# changed' >> "$src/$(_zsh_profile_target)/setup-target.sh"
+check
+[[ "$(_zsh_profile_update_notify)" == *"(system half, setup scripts)"* ]] \
+  || fail "no notice for changed setup scripts: $(_zsh_profile_update_notify)"
+# No active system generation is a system half setup.sh never applied, though its
+# scripts are recorded: it goes on past a failed switch.
+print -r -- "setup=$(setup_wants)" > "$applied"
+rm "$_zsh_devsetup_system_profile"
+[[ "$(_zsh_profile_update_notify)" == *"(system half)"* ]] || fail "a missing system profile is not due: $(_zsh_profile_update_notify)"
+# setup.sh ran main: the active system half and its record are main's.
+ln -sfn "$TEST_ROOT/sys-new" "$_zsh_devsetup_system_profile"
+print -r -- "setup=$(setup_wants)" > "$applied"
+[[ -z "$(_zsh_profile_update_notify)" ]] || fail "setup notice after setup.sh ran main"
+rm "$TEST_ROOT/source" "$TEST_ROOT/system-remote"
+print -r -- "$TEST_ROOT/gen-new" > "$TEST_ROOT/remote"
+check
+
 # Offline the evaluation fails, and the last answer stays; the lock is not asked for.
 rm -f "$TEST_ROOT/remote"
 print -r -- 1 > "$TEST_ROOT/locked"
@@ -178,7 +233,7 @@ STUB_SLOW=1 _zsh_profile_update_prompt
 [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || fail "the check went to the background without its lock"
 _zsh_profile_update_prompt
 [[ ! -s "$TEST_ROOT/hooks.log" ]] || fail "the next prompt took a starting check for a finished one"
-for _ in {1..50}; do [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || break; sleep 0.1; done
+for _ in {1..150}; do [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || break; sleep 0.1; done
 [[ ! -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || fail "the background check kept its lock"
 unset _zsh_profile_update_started
 
@@ -220,6 +275,17 @@ grep -Fxq "sandbox doctor" "$TEST_ROOT/nix.log" || fail "sandbox doctor not run
 [[ "$out" == *"Profile updated. Run 'exec zsh'"* ]] || fail "reload instruction: $out"
 grep -Fxq "remote=$TEST_ROOT/gen-new" "$XDG_CACHE_HOME/devsetup/update-check" || fail "check not reset to the deployed generation"
 [[ -z "$(_zsh_profile_update_notify)" ]] || fail "notice right after profile-update"
+# profile-update records what the main it deployed wants of setup.sh, and says so, but
+# never marks setup.sh's work as done.
+print -r -- "$src" > "$TEST_ROOT/source"
+print -r -- "$TEST_ROOT/sys-next" > "$TEST_ROOT/system-remote"
+recorded="$(<"$applied")"
+out="$(profile-update 2>&1)" || fail "profile-update: $out"
+grep -Fxq "system=$TEST_ROOT/sys-next" "$XDG_CACHE_HOME/devsetup/update-check" || fail "profile-update did not keep main's system half"
+[[ "$out" == *"setup.sh provisions here (system half)"* ]] || fail "profile-update did not ask for setup.sh: $out"
+[[ "$(<"$applied")" == "$recorded" ]] || fail "profile-update wrote setup.sh's record"
+rm "$TEST_ROOT/source" "$TEST_ROOT/system-remote"
+ln -sfn "$TEST_ROOT/sys-next" "$_zsh_devsetup_system_profile"
 # Offline, the deploy has no metadata to read the lock time from, so the one the last
 # check found survives the deploy's record.
 _zsh_devsetup_write_kv "$XDG_CACHE_HOME/devsetup/update-check" \
diff --git a/scripts/test-setup-fingerprint.sh b/scripts/test-setup-fingerprint.sh
new file mode 100755
index 0000000..4d267fd
--- /dev/null
+++ b/scripts/test-setup-fingerprint.sh
@@ -0,0 +1,36 @@
+#!/usr/bin/env bash
+# Functional test for common/setup-fingerprint.sh: the fingerprint moves with the scripts
+# only setup.sh runs, for that target, and with nothing deploy runs or the other target's.
+set -euo pipefail
+
+ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
+TEST_ROOT="$(mktemp -d)"
+trap 'rm -rf -- "$TEST_ROOT"' EXIT
+fail() { echo "setup-fingerprint test failed: $*" >&2; exit 1; }
+
+tree="$TEST_ROOT/tree"
+mkdir -p "$tree/common" "$tree/wsl2" "$tree/ubuntu26.04"
+cp "$ROOT"/common/setup*.sh "$ROOT/common/apt-keys.sh" "$ROOT/common/deploy.sh" "$tree/common/"
+for t in wsl2 ubuntu26.04; do cp "$ROOT/$t"/setup*.sh "$ROOT/$t/deploy.sh" "$tree/$t/"; done
+cp "$ROOT/ubuntu26.04/vendor-apps.sh" "$tree/ubuntu26.04/"
+fp() { (cd /tmp && bash "$ROOT/common/setup-fingerprint.sh" "$tree" "$1"); }
+
+wsl="$(fp wsl2)" ubuntu="$(fp ubuntu26.04)"
+[[ "$wsl" =~ ^[0-9a-f]{64}$ ]] || fail "not a sha256: $wsl"
+[[ "$wsl" != "$ubuntu" ]] || fail "both targets have one fingerprint"
+
+# Deploy's scripts are profile-update's business, not setup.sh's.
+echo '# changed' >> "$tree/common/deploy.sh"
+echo '# changed' >> "$tree/wsl2/deploy.sh"
+[[ "$(fp wsl2)" == "$wsl" ]] || fail "a deploy script moved the setup fingerprint"
+
+# A target's own setup script moves its fingerprint and not the other's.
+echo '# changed' >> "$tree/ubuntu26.04/vendor-apps.sh"
+[[ "$(fp ubuntu26.04)" != "$ubuntu" ]] || fail "vendor-apps.sh did not move the ThinkPad's fingerprint"
+[[ "$(fp wsl2)" == "$wsl" ]] || fail "the ThinkPad's vendor-apps.sh moved the WSL fingerprint"
+
+# A shared setup step moves both, a new one included.
+echo 'true' > "$tree/common/setup-new-step.sh"
+[[ "$(fp wsl2)" != "$wsl" ]] || fail "a new common setup step did not move the fingerprint"
+
+echo "setup-fingerprint tests passed."
diff --git a/windows11/README.md b/windows11/README.md
index a8fb665..0a5b4c5 100644
--- a/windows11/README.md
+++ b/windows11/README.md
@@ -6,7 +6,7 @@ Developer setup for PowerShell 7.x on Windows 11. The Windows counterpart to the
 ## Quick Start
 
 ```powershell
-./install.ps1     # First time only — CLI tools (winget, Chocolatey), PowerShell modules, the Nerd Font, token-usage
+./install.ps1     # First time, and when new shells say main changed it — CLI tools (winget, Chocolatey), PowerShell modules, the Nerd Font, token-usage
 ./deploy.ps1      # Copy profile + profile.d/ + shared starship.toml into place
 . $PROFILE        # Reload the current session
 ```
diff --git a/windows11/install.ps1 b/windows11/install.ps1
index 2e21399..6aa4d79 100644
--- a/windows11/install.ps1
+++ b/windows11/install.ps1
@@ -1,8 +1,8 @@
 #requires -Version 7.0
 # Windows 11 PowerShell — one-time setup.
 # Installs the modern CLI tools (winget) and PowerShell modules the profile expects.
-# Run this ONCE on a fresh machine, then run ./deploy.ps1. Idempotent: anything
-# already present is skipped.
+# Run it on a fresh machine, then run ./deploy.ps1; run it again when new shells say main
+# changed it. Idempotent: anything already present is skipped.
 [CmdletBinding()]
 param()
 
@@ -180,4 +180,15 @@ foreach ($m in $modules) {
 }
 
 Write-Host ''
+# What this run set up, for the profile's "run install.ps1" notice (profile.d/
+# 31-profile-update.ps1): this script's Git blob, which main's copy matches while nothing
+# in it changed.
+$installed = git -C (Split-Path $PSScriptRoot -Parent) hash-object -- windows11/install.ps1 2>$null
+if ($LASTEXITCODE -eq 0 -and $installed) {
+    $cacheDir = Join-Path $env:LOCALAPPDATA 'devsetup'
+    New-Item -ItemType Directory -Force -Path $cacheDir | Out-Null
+    $installed | Out-File (Join-Path $cacheDir 'install-applied.stamp') -Encoding utf8NoBOM
+} else {
+    Write-Host '  ! could not record this run; new shells will keep asking for install.ps1' -ForegroundColor Yellow
+}
 Write-Host '✅ Install complete. Next: ./deploy.ps1' -ForegroundColor Green
diff --git a/windows11/profile.d/31-profile-update.ps1 b/windows11/profile.d/31-profile-update.ps1
index 3a7a78f..716d8bb 100644
--- a/windows11/profile.d/31-profile-update.ps1
+++ b/windows11/profile.d/31-profile-update.ps1
@@ -16,6 +16,10 @@
 # Both notices count only commits that touch what deploy.ps1 consumes — a wsl2- or
 # ubuntu-only change is noise on Windows.
 #
+# profile-update never runs install.ps1, so another notice asks for it: install.ps1
+# stamps the Git blob of itself when it finishes, and main's install.ps1 being another
+# blob, or no stamp at all, says to run it.
+#
 # The same check reads when the nixpkgs input in main's flake.lock was locked. An
 # automated pipeline updates the lock; when it is older than a few days, that pipeline is
 # likely failing, and a third notice says so.
@@ -60,6 +64,7 @@ $Global:DevsetupUpdateFrequencyDays  = 1
 $Global:DevsetupLockedFile           = Join-Path $Global:DevsetupCacheDir 'flake-locked.stamp'
 # Main's nixpkgs lock older than this many days raises the stalled-pipeline notice.
 $Global:DevsetupStaleLockDays        = 4
+$Global:DevsetupInstallStampFile     = Join-Path $Global:DevsetupCacheDir 'install-applied.stamp'
 
 function global:Initialize-DevsetupRuntimeRepo {
     param([string]$SourceRepo = $Global:DevsetupSourceRepo)
@@ -366,6 +371,22 @@ function global:_devsetup-show-undeployed-notice {
     Write-Host 'profile-update' -ForegroundColor Cyan
 }
 
+# main's install.ps1 against the one that last finished here. One local git call.
+function global:_devsetup-show-install-notice {
+    $Global:DevsetupInstallChecked = $true
+    $wanted = git -C $Global:DevsetupRepo rev-parse --verify --quiet 'refs/heads/main:windows11/install.ps1' 2>$null
+    if ($LASTEXITCODE -ne 0 -or -not $wanted) { return }
+    $installed = $null
+    if (Test-Path $Global:DevsetupInstallStampFile) {
+        $installed = (Get-Content $Global:DevsetupInstallStampFile -Raw -ErrorAction SilentlyContinue)
+        if ($installed) { $installed = $installed.Trim() }
+    }
+    if ($installed -eq $wanted) { return }
+    Write-Host 'devsetup: main changes what install.ps1 sets up' -ForegroundColor Yellow -NoNewline
+    Write-Host ' — run ' -NoNewline
+    Write-Host (Join-Path $Global:DevsetupRepo 'windows11\install.ps1') -ForegroundColor Cyan
+}
+
 # A reload (`. $PROFILE`) runs 30-prompt.ps1 first, and Starship replaces global:prompt
 # while the flags below still say it is wrapped: the registrations would be skipped and
 # every notice would go silently dead. A prompt that is not our wrapper resets them.
@@ -381,6 +402,7 @@ if ($Global:DevsetupRepo) {
     $Global:DevsetupNoticeChecked = $false
     $Global:DevsetupUndeployedChecked = $false
     $Global:DevsetupStaleLockChecked = $false
+    $Global:DevsetupInstallChecked = $false
 
     if (-not $Global:DevsetupUpdateHookRegistered) {
         Register-DevsetupPrecmdHook {
@@ -393,6 +415,9 @@ if ($Global:DevsetupRepo) {
             if (-not $Global:DevsetupStaleLockChecked) {
                 _devsetup-show-stale-lock-notice
             }
+            if (-not $Global:DevsetupInstallChecked) {
+                _devsetup-show-install-notice
+            }
         }
         $Global:DevsetupUpdateHookRegistered = $true
     }
```

## Candidate A: final message to the user
```text
Done. The update notices now name the command each machine actually needs, committed on `feat/notice-names-the-command` (`63431b9`).

## What was wrong

The check compared only main's **Home Manager** generation against the deployed one, so every notice said "run `profile-update`" — even when the change was one only `setup.sh` applies (a change under `nix/system/`, the sandbox's groups/LAN filter, the daemon's Nix), in which case it said nothing useful or nothing at all. On Windows, commits to `install.ps1` were counted under a `profile-update` that never provisions.

## What each machine now tells you

**Linux (`common/zsh/profile-update.zsh`)** — the six-hourly background check also evaluates `systemConfigs.<host>` on `main` and compares it with the generation system-manager roots as the applied one (`/nix/var/nix/gcroots/system-manager-current`, profile link as fallback):
- `devsetup: main holds changes for this machine's system half — run setup.sh (sudo; it deploys the profile too)` — one command, since setup ends with the deploy
- `devsetup: main holds changes for this machine — run profile-update` — unchanged, when only the profile half moved

**`common/deploy.sh`** — every deploy ends with the same comparison, so a `profile-update` that deployed the profile but left the system half behind says `system half (wsl): not applied here; run setup.sh …` immediately instead of up to six hours later.

**Windows (`windows11/profile.d/31-profile-update.ps1`, `install.ps1`)** — the path lists are split into what `deploy.ps1` consumes vs `windows11/install.ps1` itself; the notice names `profile-update`, `install.ps1 (elevated)`, or both. `install.ps1` now stamps the revision it ran (like `deploy.ps1`), so the persistent undeployed notice can also say "install.ps1 changed since this machine ran it".

## Noise check

I measured the system half's store path across the last two weeks of twice-daily lock updates: it does **not** move with them (it follows only `nix/system/`, its own package inputs, and the sandbox scripts), so the setup notice won't nag on routine lock pipelines. A failed system-manager activation registers its gcroot before activating — that case stays covered by setup's own summary, noted in a comment.

Tests: extended `scripts/test-profile-update.zsh` (system eval, all notice combinations, fallback, failed-eval semantics) and `scripts/test-deploy.sh` (the new line, keyed on a `DEVSETUP_NIX_VAR_DIR` test hook following the existing `DEVSETUP_*` pattern). Full `validate.sh` passes except `test-agent-sandbox-launch`, which fails identically on the base commit here — it needs real Bubblewrap privileges this sandbox lacks. Docs updated in `USAGE.md` and `nix/README.md`.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/USAGE.md b/USAGE.md
index 067dd07..f7d3ebb 100644
--- a/USAGE.md
+++ b/USAGE.md
@@ -89,7 +89,7 @@ flowchart LR
     GEN["The deployed generation<br/>~/.local/state/nix/profiles/home-manager"]
     ORIGIN -- "profile-update: nix run …#deploy" --> GEN
     DEV -- "./<target>/deploy.sh (testing a branch)" --> GEN
-    ORIGIN -. "nix eval every 6 h: 'main holds changes for this machine'" .-> GEN
+    ORIGIN -. "nix eval every 6 h: 'main holds changes — profile-update, or setup.sh for the system half'" .-> GEN
 ```
 
 On Linux there is no clone to keep current. `profile-update` (also `update-profile`) runs
@@ -135,6 +135,22 @@ this machine does:
 devsetup: main holds changes for this machine — run profile-update
 ```
 
+The same check covers the system half, what `setup.sh` switches and `profile-update`
+does not: it also evaluates the host's `systemConfigs` on `main` and compares that store
+path with the generation system-manager last applied. When they differ, the notice names
+the command that applies it — `setup.sh` needs sudo and ends with a deploy, so it is the
+one command to run then:
+
+```text
+devsetup: main holds changes for this machine's system half — run setup.sh (sudo; it deploys the profile too)
+```
+
+The system half's path follows only what it consumes — `nix/system/`, the sandbox's
+system side, the daemon's Nix — so a lock update that moves none of that stays silent.
+A deploy ends with the same comparison (`system half: not applied here`), so a
+`profile-update` that deployed the profile but left the system half behind says so at
+once instead of at the next check.
+
 The same check reads when `main`'s nixpkgs input was locked. The lock is updated by an
 automated pipeline, so a lock older than four days means that pipeline has stalled, and
 the shell says so, on Windows too:
@@ -157,7 +173,11 @@ Git tracks. A shell started before a switch says so once and asks for `exec zsh`
 On Windows, `profile-update` still pulls `main` into a runtime clone and deploys it.
 `DEVSETUP_RUNTIME_REPO` moves that clone; it has to be a real environment variable set
 before the session starts, `setx DEVSETUP_RUNTIME_REPO <path>` and then a new PowerShell,
-because `profile.d/31-profile-update.ps1` reads it while the profile loads.
+because `profile.d/31-profile-update.ps1` reads it while the profile loads. The
+undeployed notice separates the two scripts: what `deploy.ps1` consumes asks for
+`profile-update`, while a change to `install.ps1` itself — provisioning, which
+`profile-update` never runs — asks for `install.ps1` (elevated), against the stamp
+`install.ps1` writes for the revision it last ran.
 
 The agent CLIs are updated separately, on Linux: `update-agents` (also `agents-update`)
 updates Claude Code, omp, Codex, Pi and the Pi packages, refreshes the sandbox
diff --git a/common/deploy.sh b/common/deploy.sh
index e8162c9..6ac847d 100644
--- a/common/deploy.sh
+++ b/common/deploy.sh
@@ -82,6 +82,21 @@ while IFS= read -r line; do
     warn "Home Manager: $line"
 done < <(tail -n "+$((switch_start + 1))" "$deploy_log" | grep -i 'warning' || true)
 
+# The system half is not this deploy's: system-manager switches it, with sudo, from
+# setup.sh (nix/README.md). The tree just deployed holds one the machine has not applied
+# when its store path differs from the one system-manager roots as the current
+# generation; the profile-update check compares the same two paths, so this line and the
+# shell's notice say the same thing. Nothing to say is silent: the common case, and a
+# switch that failed after registering, whose gcroot already moved — setup's own summary
+# is the signal for that one.
+sm_applied="${DEVSETUP_NIX_VAR_DIR:-/nix/var/nix}/gcroots/system-manager-current"
+[[ -L "$sm_applied" ]] || sm_applied="${DEVSETUP_NIX_VAR_DIR:-/nix/var/nix}/profiles/system-manager-profiles/system-manager"
+sm_applied="$(readlink -f -- "$sm_applied" 2>/dev/null)" || sm_applied=""
+system_wanted="$(nix eval --raw "$ROOT#systemConfigs.$host.outPath" 2>/dev/null)" || system_wanted=""
+if [[ -n "$system_wanted" && "$system_wanted" != "$sm_applied" ]]; then
+    warn "system half ($host): not applied here; run setup.sh (needs sudo; it deploys the profile too)"
+fi
+
 # The backups this switch made, found through the files the new generation links. The
 # move changes a file's ctime, not its mtime, so ctime is what tells this deploy's backups
 # from older ones.
diff --git a/common/zsh/profile-update.zsh b/common/zsh/profile-update.zsh
index 70273d6..e93b63c 100644
--- a/common/zsh/profile-update.zsh
+++ b/common/zsh/profile-update.zsh
@@ -13,6 +13,15 @@
 # evaluates to the same path and stays silent. Offline, the evaluation fails quietly and is retried by the next
 # shell.
 #
+# The same check covers the system half, what setup.sh switches and profile-update does
+# not: it also evaluates this host's systemConfigs on main and compares that store path
+# with the generation system-manager roots as the applied one. When they differ, main
+# holds something only setup.sh applies here — a change under nix/system/, the sandbox's
+# groups and LAN filter, the daemon's Nix — and the notice names setup.sh, which switches
+# the system half and ends with the deploy, so it is the one command to run then. The
+# system path follows only what the system half consumes, so a lock update that moves
+# none of that stays silent.
+#
 # The same check reads when main's nixpkgs input was locked. The lock file is updated by
 # an automated pipeline; when main's lock is older than a few days, that pipeline is
 # likely failing, and the notice says so.
@@ -23,8 +32,9 @@
 # is deploy.log beside it, the last deploy's only.
 #
 # State in ${XDG_CACHE_HOME:-~/.cache}/devsetup/update-check: at, flake (the one
-# checked), remote (the store path its main evaluates to), locked (when main's nixpkgs
-# input was locked, in epoch seconds). The host's name is the generation's own
+# checked), remote (the store path its main evaluates to), system (the store path its
+# systemConfigs evaluates to, empty when it could not be evaluated), locked (when main's
+# nixpkgs input was locked, in epoch seconds). The host's name is the generation's own
 # (~/.config/devsetup/host).
 
 zmodload -F zsh/datetime p:EPOCHSECONDS b:strftime 2>/dev/null
@@ -101,6 +111,21 @@ _zsh_devsetup_generation() {
 # last step, so it lags the profile when an activation failed after the profile moved.
 _zsh_devsetup_hm_activated="${XDG_STATE_HOME:-$HOME/.local/state}/home-manager/gcroots/current-home"
 
+# The system half's applied generation, what system-manager last registered: it roots
+# its profile's target at the first path, and the profile link is the second look. Both
+# are system-manager's own paths; nothing there, no system half applied, and the
+# comparison reads that as main holding changes for it. DEVSETUP_NIX_VAR_DIR moves both,
+# the tests' hook over an outside state directory, as the other DEVSETUP_* paths are.
+_zsh_devsetup_nix_var="${DEVSETUP_NIX_VAR_DIR:-/nix/var/nix}"
+_zsh_devsetup_sm_current="$_zsh_devsetup_nix_var/gcroots/system-manager-current"
+_zsh_devsetup_sm_profile="$_zsh_devsetup_nix_var/profiles/system-manager-profiles/system-manager"
+
+_zsh_devsetup_system_applied() {
+  local link="$_zsh_devsetup_sm_current"
+  [[ -L "$link" ]] || link="$_zsh_devsetup_sm_profile"
+  print -r -- "${link:A}"
+}
+
 _zsh_profile_target() {
   if [[ -n "${WSL_DISTRO_NAME-}" ]] || grep -qi microsoft /proc/version 2>/dev/null; then
     print -r -- "wsl2"
@@ -147,7 +172,7 @@ _zsh_profile_update_wait_for_nix() {
 # --latest first has the lock pipeline update nixpkgs now rather than at its next 11-hour
 # mark, and deploys once that update has been validated and merged.
 profile-update() {
-  local before after flake metadata locked
+  local before after flake metadata locked host system
 
   if [[ "$*" == log ]]; then
     _zsh_profile_update_show_log
@@ -176,14 +201,22 @@ profile-update() {
   # The deploy just did what the check looks for: main is what is deployed now, and the
   # metadata of the main it fetched says when its nixpkgs was locked. A stale age kept
   # here would raise the stalled-pipeline notice until the next check, six hours out.
-  # Without an answer (offline), the age the last check found stays.
+  # The system half is what main still holds when its systemConfigs differ from the
+  # generation applied here, so its path is evaluated from the same main; a failed
+  # evaluation is no answer, and the next check asks again. Without an answer (offline),
+  # the age the last check found stays.
   metadata="$(nix flake metadata --json "$flake" 2>/dev/null)" || metadata=""
   locked="$(_zsh_profile_update_locked "$metadata")"
+  host="$(<"${XDG_CONFIG_HOME:-$HOME/.config}/devsetup/host")" 2>/dev/null || host=""
+  system=""
+  if [[ -n "$host" ]]; then
+    system="$(nix eval --raw "$flake#systemConfigs.$host.outPath" 2>/dev/null)" || system=""
+  fi
   _zsh_devsetup_load_check
   [[ "${_zsh_devsetup_check[flake]-}" == "$flake" ]] || _zsh_devsetup_check=()
   _zsh_devsetup_write_kv "$_zsh_devsetup_check_file" \
     at "$(_zsh_devsetup_now)" flake "$flake" remote "$(_zsh_devsetup_generation)" \
-    locked "${locked:-${_zsh_devsetup_check[locked]-}}"
+    system "$system" locked "${locked:-${_zsh_devsetup_check[locked]-}}"
 
   after="$(readlink -f ~/.nix-profile 2>/dev/null)"
   _zsh_profile_version_changes "$before" "$after"
@@ -383,7 +416,7 @@ _zsh_profile_update_lock() {
 
 # With the lock held, which it always releases.
 _zsh_profile_update_evaluate() {
-  local host remote flake metadata locked=""
+  local host remote system flake metadata locked=""
   {
     host="$(<"${XDG_CONFIG_HOME:-$HOME/.config}/devsetup/host")" 2>/dev/null || return 0
     [[ -n "$host" ]] || return 0
@@ -391,7 +424,9 @@ _zsh_profile_update_evaluate() {
     remote="$(nix eval --refresh --raw \
       "$flake#homeConfigurations.$host.activationPackage.outPath" 2>/dev/null)" \
       || remote=""
+    system=""
     if [[ "$remote" == /* ]]; then
+      system="$(nix eval --refresh --raw "$flake#systemConfigs.$host.outPath" 2>/dev/null)" || system=""
       metadata="$(nix flake metadata --json --refresh "$flake" 2>/dev/null)" || metadata=""
       locked="$(_zsh_profile_update_locked "$metadata")"
     fi
@@ -399,7 +434,7 @@ _zsh_profile_update_evaluate() {
     # than this evaluation saw; it stands.
     if [[ "$remote" == /* && ! "$_zsh_devsetup_check_file" -nt "$_zsh_devsetup_check_lock" ]]; then
       _zsh_devsetup_write_kv "$_zsh_devsetup_check_file" \
-        at "$(_zsh_devsetup_now)" flake "$flake" remote "$remote" locked "$locked"
+        at "$(_zsh_devsetup_now)" flake "$flake" remote "$remote" system "$system" locked "$locked"
     fi
   } always {
     rmdir "$_zsh_devsetup_check_lock" 2>/dev/null
@@ -425,12 +460,16 @@ _zsh_profile_update_due() {
   (( $(_zsh_devsetup_now) - ${_zsh_devsetup_check[at]} >= _zsh_profile_update_frequency_seconds ))
 }
 
-# The notices, from the newest answer for this flake.
+# The notices, from the newest answer for this flake. The system half first: setup.sh
+# switches it and ends with the deploy, so it is the one command when either half has
+# something — profile-update would leave the system half where it is.
 _zsh_profile_update_notify() {
   _zsh_devsetup_load_check
-  local remote="${_zsh_devsetup_check[remote]-}" locked="${_zsh_devsetup_check[locked]-}" age
+  local remote="${_zsh_devsetup_check[remote]-}" system="${_zsh_devsetup_check[system]-}" locked="${_zsh_devsetup_check[locked]-}" age
   [[ "$remote" == /* && "${_zsh_devsetup_check[flake]-}" == "$(_zsh_devsetup_flake)" ]] || return 0
-  if [[ "$remote" != "${_zsh_devsetup_hm_activated:A}" ]]; then
+  if [[ "$system" == /* && "$system" != "$(_zsh_devsetup_system_applied)" ]]; then
+    print -P "%F{yellow}devsetup: main holds changes for this machine's system half%f — run %F{cyan}setup.sh%f (sudo; it deploys the profile too)"
+  elif [[ "$remote" != "${_zsh_devsetup_hm_activated:A}" ]]; then
     print -P "%F{yellow}devsetup: main holds changes for this machine%f — run %F{cyan}profile-update%f"
   fi
   if [[ "$locked" == <-> ]]; then
diff --git a/nix/README.md b/nix/README.md
index aedd385..ece27c8 100644
--- a/nix/README.md
+++ b/nix/README.md
@@ -128,8 +128,11 @@ both halves must agree on: the user, and where the generation keeps its GPU driv
   with `nft -c`, and restarts every 15 seconds until it loads.
 - **It changes only with `setup.sh`.** Every run switches, with sudo; an unchanged
   configuration activates as a no-op. `profile-update` switches the Home Manager half
-  alone, so a change under `nix/system/` waits for the next `setup.sh` run. A switch that
-  failed is a warning in setup's summary; the steps after it still run.
+  alone, so a change under `nix/system/` waits for the next `setup.sh` run — and the
+  update check says so: it evaluates `systemConfigs.<host>` on `main` beside the Home
+  Manager generation, and its notice names `setup.sh` when the applied generation
+  differs. A switch that failed is a warning in setup's summary; the steps after it still
+  run.
 - **The engine is built locally.** `nix run .#system-manager` builds the CLI from source
   with this flake's nixpkgs, a few minutes once per system-manager revision in
   `flake.lock`. It is this flake's app because system-manager's own flake asks to trust
diff --git a/scripts/test-deploy.sh b/scripts/test-deploy.sh
index c6d310f..2a2b562 100644
--- a/scripts/test-deploy.sh
+++ b/scripts/test-deploy.sh
@@ -14,8 +14,10 @@ export XDG_CACHE_HOME="$HOME/.cache"
 export XDG_CONFIG_HOME="$HOME/.config"
 export XDG_DATA_HOME="$HOME/.local/share"
 export XDG_STATE_HOME="$HOME/.local/state"
-# The per-user profile directory deploy falls back to, kept off the machine's own.
+# The per-user profile directory deploy falls back to, kept off the machine's own, and
+# with it system-manager's paths, which the system-half line reads.
 export NIX_STATE_DIR="$TEST_ROOT/nix-var"
+export DEVSETUP_NIX_VAR_DIR="$TEST_ROOT/nix-var"
 # The kernel deploy reads to tell WSL from the Ubuntu machine; a WSL one unless a case
 # says otherwise.
 printf 'Linux version 6.6.87.2-microsoft-standard-WSL2\n' > "$TEST_ROOT/proc-wsl"
@@ -42,7 +44,10 @@ EOF
 cat > "$TEST_ROOT/hm-bin/nix" <<EOF
 #!/bin/bash
 echo "nix \$*" >> "$TEST_ROOT/hm.log"
-echo /nix/store/00000000000000000000000000000000-home-manager-generation
+case "\$*" in
+  *"systemConfigs."*) [[ -f "$TEST_ROOT/sm-wanted" ]] && cat "$TEST_ROOT/sm-wanted" || exit 1 ;;
+  *) echo /nix/store/00000000000000000000000000000000-home-manager-generation ;;
+esac
 EOF
 chmod +x "$TEST_ROOT/hm-bin/home-manager" "$TEST_ROOT/hm-bin/nix"
 export PATH="$TEST_ROOT/hm-bin:$PATH"
@@ -70,6 +75,8 @@ cmp -s "$models" "$ROOT/common/pi/models.baseline.json" || fail "models.json is
 [[ "$(stat -c %a "$models")" == 600 ]] || fail "models.json mode: $(stat -c %a "$models")"
 [[ "$(stat -c %a "$HOME/.pi/agent")" == 700 ]] || fail "the Pi directory's mode: $(stat -c %a "$HOME/.pi/agent")"
 grep -q 'models.json started from common/pi/models.baseline.json' "$TEST_ROOT/out" || fail "the start is not reported: $(cat "$TEST_ROOT/out")"
+# The system half's eval fails (the stub has no answer): no line about it, then.
+! grep -q 'system half' "$TEST_ROOT/out" || fail "a system-half line without an eval: $(cat "$TEST_ROOT/out")"
 grep -q 'Pi provider keys.*replace-me' "$TEST_ROOT/out" || fail "the placeholder key is not on the checklist: $(cat "$TEST_ROOT/out")"
 # omp reads Pi's providers through a link.
 [[ "$(readlink "$HOME/.omp/agent/models.yml")" == "$models" ]] || fail "omp's models.yml is not linked to Pi's models.json"
@@ -103,6 +110,20 @@ grep -q 'moved these files aside' "$TEST_ROOT/out" || fail "the displaced file i
 grep -Fxq '        ~/.config/tool/config.hm-backup' "$TEST_ROOT/out" || fail "the backup is not named: $(cat "$TEST_ROOT/out")"
 ! grep -q 'old.hm-backup' "$TEST_ROOT/out" || fail "an earlier backup is reported as this deploy's"
 
+# The system half is setup.sh's, and the deploy names it while the tree it ran from
+# holds one the machine has not applied. The stub's eval answer against the generation
+# system-manager roots decides; with no answer, the deploy says nothing.
+mkdir -p "$TEST_ROOT/nix-var/gcroots" "$TEST_ROOT/nix-var/profiles/system-manager-profiles" "$TEST_ROOT/gen-system"
+ln -sfn "$TEST_ROOT/gen-system" "$TEST_ROOT/nix-var/gcroots/system-manager-current"
+printf '%s\n' "$TEST_ROOT/gen-system" > "$TEST_ROOT/sm-wanted"
+bash "$ROOT/common/deploy.sh" wsl2 > "$TEST_ROOT/out" 2>&1 || fail "deploy with the system half applied: $(cat "$TEST_ROOT/out")"
+! grep -q 'system half' "$TEST_ROOT/out" || fail "a system-half line although it is applied: $(cat "$TEST_ROOT/out")"
+printf '%s\n' "$TEST_ROOT/gen-system-other" > "$TEST_ROOT/sm-wanted"
+bash "$ROOT/common/deploy.sh" wsl2 > "$TEST_ROOT/out" 2>&1 || fail "deploy with an unapplied system half: $(cat "$TEST_ROOT/out")"
+grep -q 'system half (wsl): not applied here; run setup.sh' "$TEST_ROOT/out" \
+    || fail "the unapplied system half is not named: $(cat "$TEST_ROOT/out")"
+rm -f "$TEST_ROOT/sm-wanted"
+
 bash "$ROOT/common/deploy.sh" nowhere >/dev/null 2>&1 && fail "unknown target accepted"
 bash "$ROOT/common/deploy.sh" windows11 >/dev/null 2>&1 && fail "non-Linux directory accepted as a target"
 bash "$ROOT/common/deploy.sh" common >/dev/null 2>&1 && fail "repository directory accepted as a target"
diff --git a/scripts/test-profile-update.zsh b/scripts/test-profile-update.zsh
index a90074f..1016a16 100644
--- a/scripts/test-profile-update.zsh
+++ b/scripts/test-profile-update.zsh
@@ -1,9 +1,10 @@
 #!/usr/bin/env zsh
 # Functional test for profile-update and its notices: profile-update runs the flake's
-# deploy app for this target; the check keeps the store path main evaluates to,
-# and the notice compares it with the deployed generation, and says when main's lock has
-# aged past the update pipeline's pace; the drift warning follows the
-# profile link; the package report names what a switch changed.
+# deploy app for this target; the check keeps the store paths main evaluates to, the
+# home half's and the system half's, and the notice compares them with the deployed
+# generation and the one system-manager applied, naming setup.sh for the system half,
+# and says when main's lock has aged past the update pipeline's pace; the drift warning
+# follows the profile link; the package report names what a switch changed.
 set -euo pipefail
 
 ROOT="${0:A:h:h}"
@@ -15,6 +16,9 @@ export XDG_CACHE_HOME="$HOME/.cache"
 export XDG_CONFIG_HOME="$HOME/.config"
 export XDG_DATA_HOME="$HOME/.local/share"
 export XDG_STATE_HOME="$HOME/.local/state"
+# system-manager's own paths, moved off this machine's /nix/var/nix the way the deploy
+# test moves them.
+export DEVSETUP_NIX_VAR_DIR="$TEST_ROOT/nix-var"
 unset DEVSETUP_FLAKE DEVSETUP_AGENT_SANDBOX
 
 fail() { print -u2 "profile-update test failed: $*"; exit 1; }
@@ -22,20 +26,25 @@ fail() { print -u2 "profile-update test failed: $*"; exit 1; }
 add-zsh-hook() { print -r -- "add-zsh-hook $*" >> "$TEST_ROOT/hooks.log"; }
 autoload() { :; }
 
-# nix records its calls. `nix eval` answers with what $TEST_ROOT/remote holds, or fails
-# when it is absent, as offline. `nix flake metadata` answers with a lock whose nixpkgs
+# nix records its calls. `nix eval` answers with what $TEST_ROOT/remote holds for the
+# home half and $TEST_ROOT/remote-system for the system half, or fails when the file is
+# absent, as offline. `nix flake metadata` answers with a lock whose nixpkgs
 # was locked at the time $TEST_ROOT/locked holds, after another input's, or without a
 # nixpkgs node when it is absent. `nix run` is the deploy: it points the profile at the new generation, or
 # fails while $TEST_ROOT/deploy-fails exists.
 mkdir -p "$TEST_ROOT/bin" "$XDG_STATE_HOME/nix/profiles" "$XDG_STATE_HOME/home-manager/gcroots" \
   "$XDG_CONFIG_HOME/devsetup" \
-  "$TEST_ROOT/gen-old" "$TEST_ROOT/gen-new"
+  "$TEST_ROOT/gen-old" "$TEST_ROOT/gen-new" "$TEST_ROOT/sys-old" "$TEST_ROOT/sys-new"
 cat > "$TEST_ROOT/bin/nix" <<EOF
 #!/bin/bash
 echo "nix \$*" >> "$TEST_ROOT/nix.log"
 [[ -n "\${STUB_SLOW-}" ]] && sleep 2
 case "\$1" in
-  eval) [[ -f "$TEST_ROOT/remote" ]] && cat "$TEST_ROOT/remote" || exit 1 ;;
+  eval) if [[ "\$*" == *'#systemConfigs.'* ]]; then
+            [[ -f "$TEST_ROOT/remote-system" ]] && cat "$TEST_ROOT/remote-system" || exit 1
+        else
+            [[ -f "$TEST_ROOT/remote" ]] && cat "$TEST_ROOT/remote" || exit 1
+        fi ;;
   flake) [[ -f "$TEST_ROOT/locked" ]] || { echo '{"lastModified":1,"locks":{"nodes":{"root":{}}}}'; exit 0; }
          printf '{"lastModified":1,"locks":{"nodes":{"home-manager":{"locked":{"lastModified":2}},"nixpkgs":{"locked":{"lastModified":%s,"type":"github"}},"root":{"inputs":{"nixpkgs":"nixpkgs"}}}}}\n' "\$(cat "$TEST_ROOT/locked")" ;;
   run) [[ -e "$TEST_ROOT/deploy-fails" ]] && exit 1
@@ -83,7 +92,7 @@ cp "$TEST_ROOT/record-saved" "$XDG_CACHE_HOME/devsetup/update-check"
 # A record written while a check runs (profile-update's, for a newer main) stands.
 mkdir "$XDG_CACHE_HOME/devsetup/update-check.lock"
 sleep 1.1
-_zsh_devsetup_write_kv "$XDG_CACHE_HOME/devsetup/update-check" at "$(_zsh_devsetup_now)" flake "$flake" remote "$TEST_ROOT/deployed-meanwhile"
+_zsh_devsetup_write_kv "$XDG_CACHE_HOME/devsetup/update-check" at "$(_zsh_devsetup_now)" flake "$flake" remote "$TEST_ROOT/deployed-meanwhile" system "$TEST_ROOT/sys-old"
 print -r -- "$TEST_ROOT/gen-stale" > "$TEST_ROOT/remote"
 _zsh_profile_update_evaluate
 grep -Fxq "remote=$TEST_ROOT/deployed-meanwhile" "$XDG_CACHE_HOME/devsetup/update-check" \
@@ -127,6 +136,66 @@ ln -sfn "$TEST_ROOT/gen-new" "$XDG_STATE_HOME/nix/profiles/home-manager"
   || fail "a profile without a finished activation silenced the notice"
 ln -sfn "$TEST_ROOT/gen-old" "$XDG_STATE_HOME/nix/profiles/home-manager"
 
+# The system half is part of the same check: its store path on main is kept beside the
+# home one, and when it differs from the generation system-manager applied, the notice
+# names setup.sh — which switches it, with sudo, and ends with the deploy — instead of
+# profile-update, which would leave the system half where it is.
+mkdir -p "$TEST_ROOT/nix-var/gcroots" "$TEST_ROOT/nix-var/profiles/system-manager-profiles"
+ln -sfn "$TEST_ROOT/sys-old" "$TEST_ROOT/nix-var/gcroots/system-manager-current"
+# No answer for the system half (an older record, or a fork without systemConfigs):
+# the home half's notice stands alone.
+[[ "$(_zsh_profile_update_notify)" == *"main holds changes for this machine"* ]] \
+  || fail "no home notice without a system answer: $(_zsh_profile_update_notify)"
+print -r -- "$TEST_ROOT/sys-old" > "$TEST_ROOT/remote-system"
+check
+grep -Fxq "nix eval --refresh --raw $flake#systemConfigs.wsl.outPath" "$TEST_ROOT/nix.log" \
+  || fail "the check did not evaluate the system half: $(cat "$TEST_ROOT/nix.log")"
+grep -Fxq "system=$TEST_ROOT/sys-old" "$XDG_CACHE_HOME/devsetup/update-check" || fail "system path not kept"
+# The system half matches what is applied: the home half is still the news.
+[[ "$(_zsh_profile_update_notify)" == *"main holds changes for this machine"* ]] \
+  || fail "home notice lost while the system half is applied"
+[[ "$(_zsh_profile_update_notify)" != *"system half"* ]] \
+  || fail "the setup notice although the system half is applied"
+# Main holds changes for the system half: setup.sh is the one command named, the home
+# half included or not.
+print -r -- "$TEST_ROOT/sys-new" > "$TEST_ROOT/remote-system"
+check
+[[ "$(_zsh_profile_update_notify)" == *"system half"*"setup.sh"* ]] \
+  || fail "no setup notice for the system half: $(_zsh_profile_update_notify)"
+[[ "$(_zsh_profile_update_notify)" != *"profile-update"* ]] || fail "two commands named"
+print -r -- "$TEST_ROOT/gen-old" > "$TEST_ROOT/remote"
+check
+[[ "$(_zsh_profile_update_notify)" == *"system half"*"setup.sh"* ]] \
+  || fail "no setup notice for a system half alone: $(_zsh_profile_update_notify)"
+# Both halves applied: nothing.
+print -r -- "$TEST_ROOT/sys-old" > "$TEST_ROOT/remote-system"
+check
+[[ -z "$(_zsh_profile_update_notify)" ]] || fail "notice although both halves are applied"
+# The gcroot missing, the profile link is the second look, as system-manager names both.
+rm "$TEST_ROOT/nix-var/gcroots/system-manager-current"
+ln -sfn "$TEST_ROOT/sys-old" "$TEST_ROOT/nix-var/profiles/system-manager-profiles/system-manager"
+print -r -- "$TEST_ROOT/sys-old" > "$TEST_ROOT/remote-system"
+check
+[[ -z "$(_zsh_profile_update_notify)" ]] \
+  || fail "the profile fallback did not find the applied generation: $(_zsh_profile_update_notify)"
+rm "$TEST_ROOT/nix-var/profiles/system-manager-profiles/system-manager"
+# A system evaluation that failed is no answer, not a stale one: an old path could
+# differ from the applied generation that current main equals.
+ln -sfn "$TEST_ROOT/sys-old" "$TEST_ROOT/nix-var/gcroots/system-manager-current"
+rm -f "$TEST_ROOT/remote-system"
+check
+grep -Fxq "system=" "$XDG_CACHE_HOME/devsetup/update-check" \
+  || fail "a failed system evaluation kept the old path: $(cat "$XDG_CACHE_HOME/devsetup/update-check")"
+[[ -z "$(_zsh_profile_update_notify)" ]] \
+  || fail "a notice from a failed system evaluation: $(_zsh_profile_update_notify)"
+# The offline block below compares against the record here: main's generation as the
+# last answer, the system half applied, no lock time.
+print -r -- "$TEST_ROOT/gen-new" > "$TEST_ROOT/remote"
+print -r -- "$TEST_ROOT/sys-old" > "$TEST_ROOT/remote-system"
+check
+[[ "$(_zsh_profile_update_notify)" == *"main holds changes for this machine"* ]] \
+  || fail "the restored state lost the home notice: $(_zsh_profile_update_notify)"
+
 # Offline the evaluation fails, and the last answer stays; the lock is not asked for.
 rm -f "$TEST_ROOT/remote"
 print -r -- 1 > "$TEST_ROOT/locked"
@@ -178,7 +247,7 @@ STUB_SLOW=1 _zsh_profile_update_prompt
 [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || fail "the check went to the background without its lock"
 _zsh_profile_update_prompt
 [[ ! -s "$TEST_ROOT/hooks.log" ]] || fail "the next prompt took a starting check for a finished one"
-for _ in {1..50}; do [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || break; sleep 0.1; done
+for _ in {1..150}; do [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || break; sleep 0.1; done
 [[ ! -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || fail "the background check kept its lock"
 unset _zsh_profile_update_started
 
diff --git a/windows11/install.ps1 b/windows11/install.ps1
index 2e21399..97907db 100644
--- a/windows11/install.ps1
+++ b/windows11/install.ps1
@@ -179,5 +179,16 @@ foreach ($m in $modules) {
     }
 }
 
+# Stamp for the update notices in profile.d/31-profile-update.ps1: its undeployed-changes
+# check compares this revision's install.ps1 with main's, so a machine that has not run
+# the installer since a step changed is told to. Like deploy.ps1's stamp, the mtime is
+# the drift signal and the content is the repo HEAD this run ran from; empty when git
+# cannot answer, which the notice reads as nothing to compare.
+$installedStamp = Join-Path $env:LOCALAPPDATA 'devsetup\profile-installed.stamp'
+New-Item -ItemType Directory -Force -Path (Split-Path $installedStamp) | Out-Null
+$installHeadSha = (git -C (Split-Path $PSScriptRoot -Parent) rev-parse HEAD 2>$null)
+if (-not $installHeadSha) { $installHeadSha = '' }
+$installHeadSha | Out-File $installedStamp -Encoding utf8NoBOM
+
 Write-Host ''
 Write-Host '✅ Install complete. Next: ./deploy.ps1' -ForegroundColor Green
diff --git a/windows11/profile.d/31-profile-update.ps1 b/windows11/profile.d/31-profile-update.ps1
index 3a7a78f..56cdc53 100644
--- a/windows11/profile.d/31-profile-update.ps1
+++ b/windows11/profile.d/31-profile-update.ps1
@@ -8,13 +8,17 @@
 # files); the next prompt reports how many commits are available. Offline failures
 # stay silent and are retried next shell.
 #
-# A second notice covers the other direction: the clone can be AHEAD of what was last
-# deployed (a merge made from this machine, a pull without a deploy) with origin having
-# nothing new. The deploy stamp holds the HEAD it ran from; when main has moved past it,
-# new shells say so.
+# A second notice covers the other direction: the machine can be BEHIND what main holds
+# even with origin having nothing new (a merge made from this machine, a pull without a
+# deploy). The deploy stamp holds the HEAD deploy.ps1 last ran from and the install
+# stamp the HEAD install.ps1 last ran from; when main has moved past either on the paths
+# that script consumes, new shells say so, naming the script to run.
 #
-# Both notices count only commits that touch what deploy.ps1 consumes — a wsl2- or
-# ubuntu-only change is noise on Windows.
+# Both notices count only commits that touch what this machine's scripts consume, and
+# name the script that applies them: what deploy.ps1 consumes asks for profile-update,
+# which runs it; a change to install.ps1 itself is provisioning, which profile-update
+# does not apply, so that notice names install.ps1. A Linux- or wsl2-only change is
+# noise on Windows either way.
 #
 # The same check reads when the nixpkgs input in main's flake.lock was locked. An
 # automated pipeline updates the lock; when it is older than a few days, that pipeline is
@@ -56,6 +60,7 @@ $Global:DevsetupRepo = if (Test-Path (Join-Path $Global:DevsetupRuntimeRepo '.gi
 $Global:DevsetupUpdateStampFile      = Join-Path $Global:DevsetupCacheDir 'profile-update-check.stamp'
 $Global:DevsetupUpdateNoticeFile     = Join-Path $Global:DevsetupCacheDir 'profile-update.notice'
 $Global:DevsetupUpdateLockDir        = Join-Path $Global:DevsetupCacheDir 'profile-update-check.lock'
+$Global:DevsetupInstalledStampFile   = Join-Path $Global:DevsetupCacheDir 'profile-installed.stamp'
 $Global:DevsetupUpdateFrequencyDays  = 1
 $Global:DevsetupLockedFile           = Join-Path $Global:DevsetupCacheDir 'flake-locked.stamp'
 # Main's nixpkgs lock older than this many days raises the stalled-pipeline notice.
@@ -93,15 +98,27 @@ function global:Initialize-DevsetupRuntimeRepo {
     return ($LASTEXITCODE -eq 0)
 }
 
-# The paths deploy.ps1 actually consumes — commits touching nothing here do not notify.
-$Global:DevsetupUpdatePaths = @(
-    'windows11'
+# The paths deploy.ps1 consumes — commits touching nothing here do not notify.
+$Global:DevsetupDeployPaths = @(
+    'windows11/profile.d'
+    'windows11/Microsoft.PowerShell_profile.ps1'
+    'windows11/Microsoft.VSCode_profile.ps1'
+    'windows11/glazewm'
+    'windows11/zebar'
+    'windows11/autohotkey'
+    'windows11/.wslconfig'
     'common/starship.toml'
     'common/githooks'
     'common/gitleaks.toml'
     'common/vscode-chat-models.json'
+    'common/pi/models.baseline.json'
     'common/pi/packages'
 )
+# The paths install.ps1 consumes: the provisioning steps, which profile-update (deploy.ps1)
+# never runs.
+$Global:DevsetupInstallPaths = @(
+    'windows11/install.ps1'
+)
 
 # Explicit updater — never runs on its own, only when the user calls it.
 function global:profile-update {
@@ -164,13 +181,10 @@ function global:profile-update {
     # of exactly what was deployed, before..main names the squash commit although
     # nothing changed on disk.
     if ($before) {
-        git -C $repo diff --quiet $before refs/heads/main -- $Global:DevsetupUpdatePaths 2>$null
+        git -C $repo diff --quiet $before refs/heads/main -- $Global:DevsetupDeployPaths 2>$null
         if ($LASTEXITCODE -eq 1) {
-            $changes = git -C $repo log --format=' • %s' "$before..refs/heads/main" -- $Global:DevsetupUpdatePaths 2>$null
+            $changes = git -C $repo log --format=' • %s' "$before..refs/heads/main" -- $Global:DevsetupDeployPaths 2>$null
             if ($changes) {
-                # "Changes", not "Applied": the pathspec includes windows11/install.ps1
-                # commits that affect the machine but that this command does not itself
-                # provision.
                 Write-Host 'Changes:' -ForegroundColor Cyan
                 $changes | ForEach-Object { Write-Host $_ }
             }
@@ -230,7 +244,7 @@ function global:_devsetup-start-update-check {
     }
 
     Start-Job -Name 'devsetup-profile-update-check' -ScriptBlock {
-        param($repo, $noticeFile, $stampFile, $lockDir, $paths, $lockedFile)
+        param($repo, $noticeFile, $stampFile, $lockDir, $deployPaths, $installPaths, $lockedFile)
 
         try {
             New-Item -ItemType Directory -Path $lockDir -ErrorAction Stop | Out-Null
@@ -241,10 +255,12 @@ function global:_devsetup-start-update-check {
         try {
             git -C $repo fetch --quiet origin main 2>$null
             if ($LASTEXITCODE -eq 0) {
-                $count = git -C $repo rev-list --count refs/heads/main..FETCH_HEAD -- $paths 2>$null
-                if ($count -match '^\d+$' -and [int]$count -gt 0) {
+                $deployCount = git -C $repo rev-list --count refs/heads/main..FETCH_HEAD -- $deployPaths 2>$null
+                $installCount = git -C $repo rev-list --count refs/heads/main..FETCH_HEAD -- $installPaths 2>$null
+                if (($deployCount -match '^\d+$' -and [int]$deployCount -gt 0) -or
+                    ($installCount -match '^\d+$' -and [int]$installCount -gt 0)) {
                     $sha = git -C $repo rev-parse FETCH_HEAD 2>$null
-                    "$sha $count" | Out-File $noticeFile -Encoding utf8NoBOM
+                    "$sha $deployCount $installCount" | Out-File $noticeFile -Encoding utf8NoBOM
                 } else {
                     Remove-Item $noticeFile -ErrorAction SilentlyContinue
                 }
@@ -264,7 +280,7 @@ function global:_devsetup-start-update-check {
         } finally {
             Remove-Item $lockDir -Recurse -Force -ErrorAction SilentlyContinue
         }
-    } -ArgumentList $Global:DevsetupRepo, $Global:DevsetupUpdateNoticeFile, $Global:DevsetupUpdateStampFile, $Global:DevsetupUpdateLockDir, $Global:DevsetupUpdatePaths, $Global:DevsetupLockedFile |
+    } -ArgumentList $Global:DevsetupRepo, $Global:DevsetupUpdateNoticeFile, $Global:DevsetupUpdateStampFile, $Global:DevsetupUpdateLockDir, $Global:DevsetupDeployPaths, $Global:DevsetupInstallPaths, $Global:DevsetupLockedFile |
         Out-Null
 }
 
@@ -281,9 +297,15 @@ function global:_devsetup-show-update-notice {
     $line  = Get-Content $Global:DevsetupUpdateNoticeFile -Raw -ErrorAction SilentlyContinue
     $parts = if ($line) { $line.Trim() -split ' ' } else { @() }
     $sha   = $parts[0]
-    $count = $parts[1]
 
-    $stale = (-not $sha) -or ($count -notmatch '^\d+$') -or ([int]$count -le 0)
+    # The notice file names how many commits touch what deploy.ps1 consumes and how many
+    # touch install.ps1; an older file without the second count reads as no install news.
+    $deployCount  = 0
+    $installCount = 0
+    if ($parts.Count -ge 2 -and $parts[1] -match '^\d+$') { $deployCount = [int]$parts[1] }
+    if ($parts.Count -ge 3 -and $parts[2] -match '^\d+$') { $installCount = [int]$parts[2] }
+
+    $stale = (-not $sha) -or ($deployCount -le 0 -and $installCount -le 0)
     if (-not $stale) {
         # A plain `git pull` may have updated main without going through
         # profile-update. In that case discard the cached notice instead of
@@ -297,9 +319,19 @@ function global:_devsetup-show-update-notice {
         return
     }
 
-    Write-Host "devsetup: $count update(s) available" -ForegroundColor Yellow -NoNewline
-    Write-Host ' — run ' -NoNewline
-    Write-Host 'profile-update' -ForegroundColor Cyan
+    if ($deployCount -gt 0 -and $installCount -gt 0) {
+        Write-Host "devsetup: $($deployCount + $installCount) update(s) available" -ForegroundColor Yellow -NoNewline
+        Write-Host ' — run ' -NoNewline
+        Write-Host 'install.ps1 (elevated), then profile-update' -ForegroundColor Cyan
+    } elseif ($installCount -gt 0) {
+        Write-Host "devsetup: $installCount update(s) available" -ForegroundColor Yellow -NoNewline
+        Write-Host ' — run ' -NoNewline
+        Write-Host 'install.ps1 (elevated)' -ForegroundColor Cyan
+    } else {
+        Write-Host "devsetup: $deployCount update(s) available" -ForegroundColor Yellow -NoNewline
+        Write-Host ' — run ' -NoNewline
+        Write-Host 'profile-update' -ForegroundColor Cyan
+    }
 }
 
 # Shown once per shell session, from the lock time the last check found.
@@ -342,28 +374,49 @@ function global:Register-DevsetupPrecmdHook {
     }
 }
 
-# Deployed config behind the clone. A TREE comparison against main over the scoped
-# paths, not an ancestry test: a deploy made from a feature branch that was then
-# squash-merged leaves a stamp that is no ancestor of main, and an ancestry gate would
-# suppress every later notice until the next deploy. Exit 1 means main holds something
-# this machine has not deployed; 0 means identical content; any other status (a pruned
-# or invalid object) stays quiet until a deploy re-stamps. One local git call.
+# The revision a stamp names, or nothing: no file, or content git cannot resolve.
+function global:_devsetup-stamp-revision {
+    param([string]$StampFile)
+    if (-not (Test-Path $StampFile)) { return $null }
+    $stamp = (Get-Content $StampFile -Raw -ErrorAction SilentlyContinue)
+    if ($stamp) { $stamp = $stamp.Trim() }
+    if ($stamp -match '^[0-9a-f]{40}$') { return $stamp }
+    return $null
+}
+
+# What a stamp is behind main on, over one pathset. A TREE comparison against main, not
+# an ancestry test: a deploy made from a feature branch that was then squash-merged
+# leaves a stamp that is no ancestor of main, and an ancestry gate would suppress every
+# later notice until the next run. A stamp made from a branch AHEAD of main is not
+# "undeployed" either — main holds nothing this machine lacks; once main moves on, the
+# tree diff decides. Exit 1 from diff means main holds something this machine has not
+# applied; any other status (a pruned or invalid object) stays quiet until a run
+# re-stamps. One local git call per question.
+function global:_devsetup-test-undeployed {
+    param([string]$StampFile, [string[]]$Paths)
+    $stamp = _devsetup-stamp-revision $StampFile
+    if (-not $stamp) { return $false }
+    git -C $Global:DevsetupRepo merge-base --is-ancestor refs/heads/main $stamp 2>$null
+    if ($LASTEXITCODE -eq 0) { return $false }
+    git -C $Global:DevsetupRepo diff --quiet $stamp refs/heads/main -- $Paths 2>$null
+    return ($LASTEXITCODE -eq 1)
+}
+
 function global:_devsetup-show-undeployed-notice {
     $Global:DevsetupUndeployedChecked = $true
-    $stamp = Join-Path $Global:DevsetupCacheDir 'profile-deployed.stamp'
-    if (-not (Test-Path $stamp)) { return }
-    $deployed = (Get-Content $stamp -Raw -ErrorAction SilentlyContinue)
-    if ($deployed) { $deployed = $deployed.Trim() }
-    if (-not ($deployed -match '^[0-9a-f]{40}$')) { return }
-    # A deploy made from a branch AHEAD of main is not "undeployed changes" — main
-    # holds nothing this machine lacks. Once main moves on, the tree diff decides.
-    git -C $Global:DevsetupRepo merge-base --is-ancestor refs/heads/main $deployed 2>$null
-    if ($LASTEXITCODE -eq 0) { return }
-    git -C $Global:DevsetupRepo diff --quiet $deployed refs/heads/main -- $Global:DevsetupUpdatePaths 2>$null
-    if ($LASTEXITCODE -ne 1) { return }
-    Write-Host 'devsetup: the repo has undeployed changes' -ForegroundColor Yellow -NoNewline
-    Write-Host ' — run ' -NoNewline
-    Write-Host 'profile-update' -ForegroundColor Cyan
+    $deployedStamp = Join-Path $Global:DevsetupCacheDir 'profile-deployed.stamp'
+    if (_devsetup-test-undeployed $deployedStamp $Global:DevsetupDeployPaths) {
+        Write-Host 'devsetup: the repo has undeployed changes' -ForegroundColor Yellow -NoNewline
+        Write-Host ' — run ' -NoNewline
+        Write-Host 'profile-update' -ForegroundColor Cyan
+    }
+    # install.ps1 stamps what it ran (see the end of install.ps1); a change to it on main
+    # is provisioning this machine has not applied, which profile-update never runs.
+    if (_devsetup-test-undeployed $Global:DevsetupInstalledStampFile $Global:DevsetupInstallPaths) {
+        Write-Host 'devsetup: install.ps1 changed since this machine ran it' -ForegroundColor Yellow -NoNewline
+        Write-Host ' — run ' -NoNewline
+        Write-Host 'install.ps1 (elevated)' -ForegroundColor Cyan
+    }
 }
 
 # A reload (`. $PROFILE`) runs 30-prompt.ps1 first, and Starship replaces global:prompt
```

## Candidate B: final message to the user
```text
Done — committed as `313458c`. The update machinery now names the exact command each machine needs, per half and per platform, so nothing has to be remembered on the spot.

## What each machine now says and runs

**Linux (WSL2 / Ubuntu)** — the background check now evaluates three things on `main` instead of one:

| Compared on main | Compared on the machine | When they differ |
| --- | --- | --- |
| `homeConfigurations.<host>` | the activated generation (unchanged) | `run profile-update` |
| `systemConfigs.<host>` (`nix/system/`) | system-manager's rooted generation | `run profile-setup` |
| `setupSteps.<host>` (new flake output: a digest of `setup-*.sh`, `apt-keys.sh`, `setup-target.sh`, `vendor-apps.sh`) | the record the last `setup.sh` run stamped | `run profile-setup` |

```text
devsetup: main holds changes for the machine — run profile-update
devsetup: main holds changes for the system half — run profile-setup
```

`profile-setup` (alias `setup-profile`) is `profile-update`'s sibling: `nix run <flake>#setup -- <target>`, the new flake app that runs that revision's `common/setup.sh` from the store copy — sudo and all, so a Linux machine needs no clone for setup either. `profile-update` also ends with a step line — `✓ setup: nothing to provision` or `setup: main holds changes for the system half — run profile-setup` — and refuses to run from inside the agent sandbox. A lock bump that moves what the system half references (the daemon's Nix) is caught too, which is why the two commands stay separate.

**Windows** — `install.ps1` left the deploy pathspec (deploy.ps1 never installs what it provisions) and got its own upstream count, its own stamp (`install-applied.stamp`, written at the end of `install.ps1`), and one notice:

```text
devsetup: install.ps1 holds changes this machine has not installed — run & "<repo>\windows11\install.ps1"
```

`profile-update` prints the same instruction when the range it pulled touches `install.ps1`.

## Bootstrap

Neither comparison can start before a record exists, so both deploy checklists name it once: *"setup steps record — profile-setup (once…)"* on Linux, *"install record"* on `deploy.ps1` — the same once-per-machine list as Pi's keys. The system half needs no record: system-manager already roots its generation, and a machine without one is told as loudly as a drifted one.

## Verification

`validate.sh` is green (checks + every functional test) — extended `test-profile-update.zsh` (three-answer stub, drift scenarios, the report, `profile-setup`), `test-setup-steps.sh` (the stamp), `test-deploy-checklist.sh` (the record item), and a new `30-repo.sh` invariant. Real-flake smoke tests: `setupSteps` moves only when a setup file changes, the `setup` app builds (shellcheck included), and live `nix eval` of the local flake raises all three notices correctly. The one failing stage, `test-agent-sandbox-launch`, fails identically at the pristine commit — it needs `setgid`, which this container forbids; CI runs it.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/CHEATSHEET.md b/CHEATSHEET.md
index 75ffd86..40900cb 100644
--- a/CHEATSHEET.md
+++ b/CHEATSHEET.md
@@ -9,6 +9,7 @@ own sheet: [windows11/CHEATSHEET.md](windows11/CHEATSHEET.md).
 | Command | Does |
 | --- | --- |
 | `profile-update` (`update-profile`) | deploy `main` of the flake (`nix run …#deploy`), list the version changes, reload the shell |
+| `profile-setup` (`setup-profile`) | provision `main` (`nix run …#setup`: the system half, the setup steps, sudo) — the shell notice says when |
 | `profile-update --latest` | update nixpkgs on `main` now (CI validates and merges), then deploy |
 | `profile-update log` | every deploy's version changes, dependencies included |
 | `update-agents` (`agents-update`) | update Claude Code, omp, Codex, Pi and the Pi packages |
diff --git a/USAGE.md b/USAGE.md
index 067dd07..04305db 100644
--- a/USAGE.md
+++ b/USAGE.md
@@ -10,7 +10,7 @@ Two commands per machine, and the difference matters:
 
 | | Does | When |
 | --- | --- | --- |
-| `setup.sh` / `install.ps1` | Installs packages and system settings: on Linux, switches the system half (`nix/system/`). Needs sudo. | Once, on a new machine; again when a step or the system half changes |
+| `setup.sh` / `install.ps1` | Installs packages and system settings: on Linux, switches the system half (`nix/system/`). Needs sudo. | Once, on a new machine; again when a step or the system half changes — the shell's update notice says when (`profile-setup` on Linux, `install.ps1` on Windows) |
 | `deploy.sh` / `deploy.ps1` | Puts the configuration in place: on Linux, switches the Home Manager generation. No sudo. | After every edit |
 
 Both are safe to run again, and on Linux both refuse the other machine's target: the
@@ -115,6 +115,7 @@ Deploying main of git+ssh://git@github.com/FactusConsulting/devsetup…
     ✓ packages: 2 changed, and 14 of their dependencies (profile-update log)
         fzf: 0.74.4 → 0.75.0
         git: 2.55.0 → 2.56.0
+    ✓ setup: nothing to provision
 Details: ~/.local/state/devsetup/deploy.log
 ```
 
@@ -135,6 +136,29 @@ this machine does:
 devsetup: main holds changes for this machine — run profile-update
 ```
 
+The same check also evaluates what `profile-update` cannot apply: `main`'s system half
+(`systemConfigs.<host>`, compared with the generation system-manager roots at
+`/nix/var/nix/gcroots/system-manager-current`) and its setup scripts
+(`setupSteps.<host>`, compared with the record the last `setup.sh` run wrote to
+`~/.local/state/devsetup/setup.stamp`). A commit under `nix/system/`, an apt list
+inside `setup-target.sh`, a rotated vendor key — none of it moves the Home Manager
+generation, but the machine still needs its setup, and the prompt names the command:
+
+```text
+devsetup: main holds changes for the system half — run profile-setup
+```
+
+`profile-setup` (also `setup-profile`) is `profile-update`'s sibling: it runs
+`nix run <flake>#setup -- <target>`, which runs that revision's `common/setup.sh` from
+the same store copy `profile-update` deploys from — sudo and all, so a Linux machine
+needs no clone for this either. `profile-update` ends by naming what setup still owes,
+and `profile-setup` is refused inside the agent sandbox, whose root is read-only. Setup
+steps are only comparable once a run has recorded them: the deploy checklist names the
+missing record until the first `profile-setup` run writes it. A lock update can move
+what the system half references — the daemon's Nix among it — so the same update can
+ask for `profile-update` with one hand and `profile-setup` with the other; sudo is why
+they are two commands rather than one.
+
 The same check reads when `main`'s nixpkgs input was locked. The lock is updated by an
 automated pipeline, so a lock older than four days means that pipeline has stalled, and
 the shell says so, on Windows too:
@@ -157,7 +181,23 @@ Git tracks. A shell started before a switch says so once and asks for `exec zsh`
 On Windows, `profile-update` still pulls `main` into a runtime clone and deploys it.
 `DEVSETUP_RUNTIME_REPO` moves that clone; it has to be a real environment variable set
 before the session starts, `setx DEVSETUP_RUNTIME_REPO <path>` and then a new PowerShell,
-because `profile.d/31-profile-update.ps1` reads it while the profile loads.
+because `profile.d/31-profile-update.ps1` reads it while the profile loads. Windows has
+no Nix to evaluate, so its notices count commits instead, over the paths
+`deploy.ps1` consumes — and `install.ps1` is deliberately outside that set: what it
+provisions (the winget and Chocolatey tools, the PowerShell modules, the Nerd Font)
+reaches the machine only by running it, and the notice says so:
+
+```text
+devsetup: install.ps1 holds changes this machine has not installed
+ — run & "C:\...\devsetup\windows11\install.ps1"
+```
+
+Two gaps are told apart the same way as the deploy's: origin may hold `install.ps1`
+commits the clone has not pulled — plain `profile-update` pulls them — and the clone
+itself may hold them without `install.ps1` having run, which only running it (elevated)
+clears. `install.ps1` records where it last ran
+(`%LOCALAPPDATA%\devsetup\install-applied.stamp`); until one exists the deploy's
+once-per-machine list names it, like the Linux side names its missing setup record.
 
 The agent CLIs are updated separately, on Linux: `update-agents` (also `agents-update`)
 updates Claude Code, omp, Codex, Pi and the Pi packages, refreshes the sandbox
diff --git a/common/deploy-checklist.sh b/common/deploy-checklist.sh
index c8d49e2..5ff2a10 100644
--- a/common/deploy-checklist.sh
+++ b/common/deploy-checklist.sh
@@ -39,6 +39,16 @@ deploy_checklist() {
         missing+=("Bubblewrap                 setup.sh (sandboxed launches refuse to start without it)")
     fi
 
+    # The setup half's drift can be told only from a record: setup.sh stamps the tree it
+    # ran from (common/setup-nix.sh), and the shell's update notice compares main's
+    # setup tree with it (common/zsh/profile-update.zsh). The system half needs none —
+    # system-manager roots its generation — but without this file the notice cannot say
+    # when the setup steps changed, and one profile-setup run starts it.
+    local setup_stamp="${DEVSETUP_SETUP_STAMP:-${XDG_STATE_HOME:-$HOME/.local/state}/devsetup/setup.stamp}"
+    if [[ ! -s "$setup_stamp" ]]; then
+        missing+=("setup steps record         profile-setup (once; starts the record the update notice reads)")
+    fi
+
     # The login shell is the profile's zsh. Changing it needs root, so a machine set up
     # before the profile had zsh is told the command once.
     local profile_zsh="$HOME/.nix-profile/bin/zsh"
diff --git a/common/setup-nix.sh b/common/setup-nix.sh
index 55b2624..0fcd7e1 100644
--- a/common/setup-nix.sh
+++ b/common/setup-nix.sh
@@ -1,8 +1,8 @@
 #!/bin/bash
 # Nix, the Home Manager profile, which carries every command-line tool on the Linux
 # targets, and the system half. Source this from common/setup.sh and call
-# setup_nix "$ROOT" "<target>", then setup_system "$ROOT" "<target>". deploy.sh uses it
-# to map targets to hosts.
+# setup_nix "$ROOT" "<target>", then setup_system "$ROOT" "<target>" and
+# setup_stamp "$ROOT" "<target>". deploy.sh uses it to map targets to hosts.
 #
 # The installer is the official one, multi-user with the daemon: system-manager needs
 # the daemon's store, and the daemon needs systemd as PID 1. A WSL distro has it with
@@ -21,6 +21,10 @@ DEVSETUP_NIX_DAEMON_DROPINS="${DEVSETUP_NIX_DAEMON_DROPINS:-/etc/systemd/system/
 DEVSETUP_SYSTEMD_RUN="${DEVSETUP_SYSTEMD_RUN:-/run/systemd/system}"
 # The kernel's version string; WSL's names Microsoft. The tests name another.
 DEVSETUP_PROC_VERSION="${DEVSETUP_PROC_VERSION:-/proc/version}"
+# The record of the setup tree the last run applied, which the shell's update check
+# compares with main's (common/zsh/profile-update.zsh). The tests, which stub Nix, name
+# another.
+DEVSETUP_SETUP_STAMP="${DEVSETUP_SETUP_STAMP:-${XDG_STATE_HOME:-$HOME/.local/state}/devsetup/setup.stamp}"
 
 # The host in flake.nix that a target's machine switches to, for both halves.
 devsetup_nix_host() {
@@ -138,6 +142,29 @@ nix_daemon_stale() {
     [[ "$started" =~ ^[0-9]+$ ]] && (( newest > started ))
 }
 
+# The setup record for the shell's update notice: setupSteps.<host> (flake.nix) over the
+# scripts setup runs, evaluated for the tree this run came from and written where the
+# notice compares it with main's. A machine with no record cannot be told when setup
+# must run again, so the deploy checklist names the missing file
+# (common/deploy-checklist.sh).
+#
+# Written although steps warned: the record says which tree ran, not that every step
+# succeeded — a half that failed keeps its own channel, the system half's generation
+# being system-manager's. It only records, so it never fails the run.
+setup_stamp() { # root target
+    local root="$1" host steps
+    host="$(devsetup_nix_host "$2")" || return 0
+    steps="$(nix eval --raw "$root#setupSteps.$host.outPath" 2>/dev/null)"
+    if [[ "$steps" != /* ]] || ! mkdir -p "${DEVSETUP_SETUP_STAMP%/*}" \
+       || ! printf '%s\n' "$steps" >| "${DEVSETUP_SETUP_STAMP}.tmp.$$" \
+       || ! mv -f "${DEVSETUP_SETUP_STAMP}.tmp.$$" "$DEVSETUP_SETUP_STAMP"; then
+        rm -f "${DEVSETUP_SETUP_STAMP}.tmp.$$"
+        warn "the setup record was not written; the shell cannot tell when setup must run again"
+        return 0
+    fi
+    ok "setup steps recorded for this tree"
+}
+
 # The system half (nix/system/): system-manager builds the host's systemConfigs as the
 # user and activates it with sudo. Every run switches; an unchanged configuration
 # activates as a no-op. Without the daemon the store is the user's, and root's
diff --git a/common/setup.sh b/common/setup.sh
index 17aa63f..f2fb39b 100644
--- a/common/setup.sh
+++ b/common/setup.sh
@@ -114,6 +114,11 @@ step "Deploy the configuration (common/ + $target/)"
 deploy_status=0
 bash "$ROOT/common/deploy.sh" "$target" || deploy_status=$?
 
+# The record of the tree this run came from, so the shell can tell when main holds
+# changes setup must apply again (common/zsh/profile-update.zsh). Not worth a step of
+# its own: it only writes a file, and the next shell's notice is the visible half.
+setup_stamp "$ROOT" "$target"
+
 warn_summary
 rm -f -- "$DEVSETUP_WARN_LOG"
 exit "$deploy_status"
diff --git a/common/zsh/profile-update.zsh b/common/zsh/profile-update.zsh
index 70273d6..93f6999 100644
--- a/common/zsh/profile-update.zsh
+++ b/common/zsh/profile-update.zsh
@@ -5,6 +5,17 @@
 # switches from the same store copy. There is no clone to pull and no record to keep: the
 # deployed generation is the Home Manager profile itself.
 #
+# What deploy cannot apply is watched by the same check: the system half (nix/system/),
+# which only sudo switches, and the scripts only setup.sh runs. Neither moves the Home
+# Manager path above (an apt list inside a setup script evaluates to nothing), so the
+# check keeps two more answers from main — its systemConfigs.<host>, compared with the
+# generation system-manager roots at /nix/var/nix/gcroots/system-manager-current, and
+# its setupSteps.<host>, compared with the record the last setup run stamped
+# (~/.local/state/devsetup/setup.stamp, written by common/setup.sh). A raised side
+# names one command, profile-setup, the setup counterpart of profile-update: the same
+# revision's common/setup.sh from the store copy (`nix run <flake>#setup`), which asks
+# for sudo itself.
+#
 # Opening a shell may CHECK, but never deploys. At most every six hours, from the first prompt,
 # a background job evaluates this host's generation on main (`nix eval`, no build) and
 # keeps its store path. When that path differs from the generation that last finished
@@ -23,8 +34,9 @@
 # is deploy.log beside it, the last deploy's only.
 #
 # State in ${XDG_CACHE_HOME:-~/.cache}/devsetup/update-check: at, flake (the one
-# checked), remote (the store path its main evaluates to), locked (when main's nixpkgs
-# input was locked, in epoch seconds). The host's name is the generation's own
+# checked), remote (the store path its main evaluates to), system (main's system half),
+# steps (main's setup scripts), locked (when main's nixpkgs input was locked, in epoch
+# seconds). The host's name is the generation's own
 # (~/.config/devsetup/host).
 
 zmodload -F zsh/datetime p:EPOCHSECONDS b:strftime 2>/dev/null
@@ -101,6 +113,17 @@ _zsh_devsetup_generation() {
 # last step, so it lags the profile when an activation failed after the profile moved.
 _zsh_devsetup_hm_activated="${XDG_STATE_HOME:-$HOME/.local/state}/home-manager/gcroots/current-home"
 
+# The system half's current generation, rooted by system-manager as the half it last
+# switched: a plain link to the store path, whose file it lacks only before the first
+# switch ever ran — which the comparison below says as loudly as a moved one. The
+# tests name another.
+_zsh_devsetup_system_current="${DEVSETUP_SYSTEM_CURRENT:-/nix/var/nix/gcroots/system-manager-current}"
+
+# The tree the last setup run applied, as setup.sh writes it (common/setup-nix.sh). Main's
+# setupSteps is compared with it; without one the steps side cannot be told and the
+# deploy checklist names the missing record instead.
+_zsh_devsetup_setup_stamp="${XDG_STATE_HOME:-$HOME/.local/state}/devsetup/setup.stamp"
+
 _zsh_profile_target() {
   if [[ -n "${WSL_DISTRO_NAME-}" ]] || grep -qi microsoft /proc/version 2>/dev/null; then
     print -r -- "wsl2"
@@ -147,7 +170,7 @@ _zsh_profile_update_wait_for_nix() {
 # --latest first has the lock pipeline update nixpkgs now rather than at its next 11-hour
 # mark, and deploys once that update has been validated and merged.
 profile-update() {
-  local before after flake metadata locked
+  local before after flake metadata locked host setup
 
   if [[ "$*" == log ]]; then
     _zsh_profile_update_show_log
@@ -173,6 +196,12 @@ profile-update() {
   # report goes to the deploy log; a failure prints it here too.
   _zsh_profile_sandbox_doctor
 
+  # What only setup applies, from the same fetched main: the notice's comparison, said
+  # here so the machine standing at the deploy hears it now rather than at the next
+  # prompt. The answers join the record the notice reads.
+  host="$(<"${XDG_CONFIG_HOME:-$HOME/.config}/devsetup/host")" 2>/dev/null || host=""
+  _zsh_profile_update_setup_answers "$flake" "$host"
+
   # The deploy just did what the check looks for: main is what is deployed now, and the
   # metadata of the main it fetched says when its nixpkgs was locked. A stale age kept
   # here would raise the stalled-pipeline notice until the next check, six hours out.
@@ -183,11 +212,21 @@ profile-update() {
   [[ "${_zsh_devsetup_check[flake]-}" == "$flake" ]] || _zsh_devsetup_check=()
   _zsh_devsetup_write_kv "$_zsh_devsetup_check_file" \
     at "$(_zsh_devsetup_now)" flake "$flake" remote "$(_zsh_devsetup_generation)" \
+    system "${_zsh_profile_setup_system:-}" steps "${_zsh_profile_setup_steps:-}" \
     locked "${locked:-${_zsh_devsetup_check[locked]-}}"
+  _zsh_devsetup_load_check
 
   after="$(readlink -f ~/.nix-profile 2>/dev/null)"
   _zsh_profile_version_changes "$before" "$after"
   _zsh_profile_package_changes
+  setup="$(_zsh_profile_setup_drift)"
+  if [[ -n "$setup" ]]; then
+    _zsh_profile_warn "setup: main holds changes for $setup — run profile-setup"
+  elif [[ -z "${_zsh_profile_setup_system}${_zsh_profile_setup_steps}" ]]; then
+    _zsh_profile_ok "setup: could not be evaluated on the fetched main; the next update check reports"
+  else
+    _zsh_profile_ok "setup: nothing to provision"
+  fi
   _zsh_profile_update_log_entry "$before" "$after" "$metadata"
   print -r -- "Details: ${_zsh_profile_deploy_log/#$HOME/"~"}"
 
@@ -210,6 +249,46 @@ profile-update() {
 # Same command under both word orders — muscle memory differs between machines.
 alias update-profile='profile-update'
 
+# Provision main: the system half, the setup scripts and the machine's own steps, from
+# the same store copy Nix fetches — the setup counterpart of the deploy above. It asks
+# for sudo itself (its sudo keepalive holds the one authentication for the run) and
+# ends with a deploy, so a fresh machine needs the one command. The shell's notice and
+# profile-update's report say when it is due.
+profile-setup() {
+  if [[ $# -gt 0 ]]; then
+    print -u2 'usage: profile-setup           # provision main of the devsetup flake (sudo)'
+    return 2
+  fi
+  if [[ -n "${DEVSETUP_AGENT_SANDBOX-}" ]]; then
+    print -u2 "profile-setup: this shell is inside the agent sandbox ($DEVSETUP_AGENT_SANDBOX), whose root is read-only; sudo would write nowhere. Run it from a terminal on the host."
+    return 1
+  fi
+  _zsh_profile_update_wait_for_nix
+  print -r -- "Provisioning main of $(_zsh_devsetup_flake)…"
+  nix run --refresh "$(_zsh_devsetup_flake)#setup" -- "$(_zsh_profile_target)" || return 1
+
+  # What a setup cannot leave unprobed: the switch inside replaced the sandbox. The same
+  # step line a deploy's profile-update prints; its report goes to the deploy log.
+  _zsh_profile_sandbox_doctor
+
+  # Nothing else follows: the deploy inside setup stamped the tree it ran from
+  # (common/setup-nix.sh), system-manager rooted the half it switched, and the notice's
+  # comparison reads both from the machine on the spot — no record of our own to write.
+
+  # Reload, the same way profile-update does: the deploy inside setup switched the
+  # profile this shell runs.
+  zmodload -F zsh/parameter p:jobtexts 2>/dev/null
+  if [[ -o interactive ]] && (( ${#jobtexts} == 0 )); then
+    print -r -- "Setup complete — reloading this shell."
+    exec zsh
+  fi
+  add-zsh-hook -d precmd _zsh_profile_drift_check 2>/dev/null
+  print -r -- "Setup complete. Run 'exec zsh' to load the new profile into this shell (jobs are still attached to this one)."
+}
+
+# Same command under both word orders, like profile-update.
+alias setup-profile='profile-setup'
+
 # The GitHub repository behind the flake, owner/name, or nothing for a flake elsewhere.
 _zsh_profile_update_repo() {
   local flake="$(_zsh_devsetup_flake)"
@@ -392,6 +471,9 @@ _zsh_profile_update_evaluate() {
       "$flake#homeConfigurations.$host.activationPackage.outPath" 2>/dev/null)" \
       || remote=""
     if [[ "$remote" == /* ]]; then
+      # The setup half rides the same fetch: no --refresh of its own, so all three answers
+      # describe the one revision the call above fetched.
+      _zsh_profile_update_setup_answers "$flake" "$host"
       metadata="$(nix flake metadata --json --refresh "$flake" 2>/dev/null)" || metadata=""
       locked="$(_zsh_profile_update_locked "$metadata")"
     fi
@@ -399,13 +481,48 @@ _zsh_profile_update_evaluate() {
     # than this evaluation saw; it stands.
     if [[ "$remote" == /* && ! "$_zsh_devsetup_check_file" -nt "$_zsh_devsetup_check_lock" ]]; then
       _zsh_devsetup_write_kv "$_zsh_devsetup_check_file" \
-        at "$(_zsh_devsetup_now)" flake "$flake" remote "$remote" locked "$locked"
+        at "$(_zsh_devsetup_now)" flake "$flake" remote "$remote" \
+        system "${_zsh_profile_setup_system:-}" steps "${_zsh_profile_setup_steps:-}" \
+        locked "$locked"
     fi
   } always {
     rmdir "$_zsh_devsetup_check_lock" 2>/dev/null
   }
 }
 
+# Main's setup half, into _zsh_profile_setup_system and _zsh_profile_setup_steps: the
+# store paths of its systemConfigs.<host> and setupSteps.<host> (flake.nix), or nothing
+# offline. No --refresh, because it follows a --refresh evaluation of the same flake and
+# reads the revision that one fetched.
+_zsh_profile_update_setup_answers() {
+  _zsh_profile_setup_system=""
+  _zsh_profile_setup_steps=""
+  [[ -n "$2" ]] || return 0
+  _zsh_profile_setup_system="$(nix eval --raw "$1#systemConfigs.$2.outPath" 2>/dev/null)" \
+    || _zsh_profile_setup_system=""
+  _zsh_profile_setup_steps="$(nix eval --raw "$1#setupSteps.$2.outPath" 2>/dev/null)" \
+    || _zsh_profile_setup_steps=""
+}
+
+# The sides of the setup half that moved, from the answers in the record against what
+# this machine holds: the system half's rooted generation against main's, and the tree
+# the last setup run stamped against main's. An answer yet to arrive or a stamp not yet
+# written is not drift — the deploy checklist names the missing record; prints nothing
+# when this machine is current.
+_zsh_profile_setup_drift() {
+  local -a moved=()
+  if [[ "${_zsh_devsetup_check[system]-}" == /* ]]; then
+    [[ "$(readlink -- "$_zsh_devsetup_system_current" 2>/dev/null)" \
+       == "${_zsh_devsetup_check[system]}" ]] || moved+=("the system half")
+  fi
+  if [[ "${_zsh_devsetup_check[steps]-}" == /* && -r "$_zsh_devsetup_setup_stamp" ]] \
+     && [[ "$(<"$_zsh_devsetup_setup_stamp")" != "${_zsh_devsetup_check[steps]}" ]]; then
+    moved+=("the setup steps")
+  fi
+  (( ${#moved[@]} )) && print -r -- "${(j: and :)moved}"
+  return 0
+}
+
 # When main's nixpkgs input was locked, in epoch seconds, from `nix flake metadata
 # --json`; nothing when the metadata has no such node. Read without jq: the first
 # lastModified after the node's name is its own, nixpkgs having no inputs of its own.
@@ -428,11 +545,14 @@ _zsh_profile_update_due() {
 # The notices, from the newest answer for this flake.
 _zsh_profile_update_notify() {
   _zsh_devsetup_load_check
-  local remote="${_zsh_devsetup_check[remote]-}" locked="${_zsh_devsetup_check[locked]-}" age
+  local remote="${_zsh_devsetup_check[remote]-}" locked="${_zsh_devsetup_check[locked]-}" age setup
   [[ "$remote" == /* && "${_zsh_devsetup_check[flake]-}" == "$(_zsh_devsetup_flake)" ]] || return 0
   if [[ "$remote" != "${_zsh_devsetup_hm_activated:A}" ]]; then
     print -P "%F{yellow}devsetup: main holds changes for this machine%f — run %F{cyan}profile-update%f"
   fi
+  setup="$(_zsh_profile_setup_drift)"
+  [[ -n "$setup" ]] \
+    && print -P "%F{yellow}devsetup: main holds changes for $setup%f — run %F{cyan}profile-setup%f"
   if [[ "$locked" == <-> ]]; then
     age=$(( $(_zsh_devsetup_now) - locked ))
     if (( age > _zsh_profile_update_stale_days * 86400 )); then
diff --git a/flake.nix b/flake.nix
index 60331e3..ce48b0b 100644
--- a/flake.nix
+++ b/flake.nix
@@ -44,6 +44,14 @@
       };
       systems = lib.unique (lib.attrValues hosts);
 
+      # The target directory whose setup scripts provision each host: setup.sh reads
+      # the tree by target (wsl2, ubuntu26.04), while both Nix halves and every digest
+      # below are keyed by host name.
+      targets = {
+        wsl = "wsl2";
+        thinkpad-x1 = "ubuntu26.04";
+      };
+
       # HashiCorp relicensed these four under the BUSL; the listed desktop applications
       # and the ThinkPad's 1Password CLI are proprietary or bundle unfree components. Listed by name
       # rather than a blanket allowUnfree, so every addition stays deliberate.
@@ -132,6 +140,34 @@
             user = home.home.username;
           };
         };
+
+      # The setup tree one host's target applies, as one store path: the scripts only
+      # setup.sh runs, whose content moves neither Nix half (an apt list inside them
+      # changes nothing a switch sees). The shell's update check evaluates
+      # setupSteps.<host>.outPath on main and compares it with the record the last setup
+      # run stamped (common/zsh/profile-update.zsh), so a machine is told when to run
+      # profile-setup again. A file in this list is a declaration that editing it needs
+      # another setup run on every machine of the host.
+      setupStepsFor =
+        target:
+        { runCommandLocal, ... }:
+        let
+          commands = [
+            "mkdir -p $out"
+            "ln -s ${./common/setup.sh} $out/common-setup.sh"
+            "ln -s ${./common/setup-nix.sh} $out/setup-nix.sh"
+            "ln -s ${./common/setup-docker.sh} $out/setup-docker.sh"
+            "ln -s ${./common/setup-agent-clis.sh} $out/setup-agent-clis.sh"
+            "ln -s ${./common/setup-agent-sandbox.sh} $out/setup-agent-sandbox.sh"
+            "ln -s ${./common/apt-keys.sh} $out/apt-keys.sh"
+            "ln -s ./${target}/setup.sh $out/target-setup.sh"
+            "ln -s ./${target}/setup-target.sh $out/target-setup-target.sh"
+          ]
+          ++ lib.optionals (target == "ubuntu26.04") [
+            "ln -s ${./ubuntu26.04/vendor-apps.sh} $out/ubuntu26.04-vendor-apps.sh"
+          ];
+        in
+        runCommandLocal "devsetup-setup-steps" { } (lib.concatLines commands);
     in
     {
       # The factusconsulting/tap tools, which have no nixpkgs equivalent, on their own:
@@ -151,11 +187,20 @@
       # `system-manager switch --flake <flake>#<host> --sudo`, from setup.sh.
       systemConfigs = lib.mapAttrs systemHost hosts;
 
+      # The setup tree of each host (setupStepsFor above), keyed like both Nix halves.
+      setupSteps = lib.mapAttrs (
+        name: system: setupStepsFor targets.${name} perSystem.${system}.pkgs
+      ) hosts;
+
       # `nix run <flake>#deploy -- <target>` deploys that flake to this machine: its own
       # common/deploy.sh, run from the store copy Nix fetched, switches from that same
       # copy. profile-update runs it on main of the repository; no clone is involved.
       # The home-manager is the one flake.lock pins, and the tools deploy.sh calls come
       # with it; nix is the caller's, and ketch, which the checklist asks, the profile's.
+      # `nix run <flake>#setup -- <target>` is the setup counterpart: common/setup.sh,
+      # from the same store copy, which asks for sudo itself. apt, sudo, systemctl and
+      # the other distribution tools it calls are the machine's own and come from the
+      # caller's PATH.
       apps = lib.mapAttrs (
         system:
         { pkgs, ... }:
@@ -177,6 +222,23 @@
             ]);
             text = ''exec bash ${self}/common/deploy.sh "$@"'';
           };
+          setup = pkgs.writeShellApplication {
+            name = "devsetup-setup";
+            runtimeInputs = with pkgs; [
+              bash
+              coreutils
+              curl
+              findutils
+              gawk
+              getent
+              git
+              gnugrep
+              gnupg
+              gnused
+              jq
+            ];
+            text = ''exec bash ${self}/common/setup.sh "$@"'';
+          };
         in
         {
           deploy = {
@@ -184,6 +246,11 @@
             program = "${deploy}/bin/devsetup-deploy";
             meta.description = "Deploy this flake's configuration to this machine";
           };
+          setup = {
+            type = "app";
+            program = "${setup}/bin/devsetup-setup";
+            meta.description = "Provision this flake's setup steps and system half on this machine (asks for sudo)";
+          };
           # The CLI from the system-manager input, run as this flake's app: run as its own
           # flake, it asks to trust that flake's binary cache, which is built against
           # another nixpkgs than this one's.
@@ -230,6 +297,7 @@
         // lib.concatMapAttrs (name: _: {
           "${name}-home" = evaluates "${name}-home" self.homeConfigurations.${name}.activationPackage;
           "${name}-system" = evaluates "${name}-system" self.systemConfigs.${name};
+          "${name}-setup" = evaluates "${name}-setup" self.setupSteps.${name};
         }) systemHosts
       ) perSystem;
 
diff --git a/nix/README.md b/nix/README.md
index aedd385..9aba23e 100644
--- a/nix/README.md
+++ b/nix/README.md
@@ -129,7 +129,12 @@ both halves must agree on: the user, and where the generation keeps its GPU driv
 - **It changes only with `setup.sh`.** Every run switches, with sudo; an unchanged
   configuration activates as a no-op. `profile-update` switches the Home Manager half
   alone, so a change under `nix/system/` waits for the next `setup.sh` run. A switch that
-  failed is a warning in setup's summary; the steps after it still run.
+  failed is a warning in setup's summary; the steps after it still run. The shell's
+  update check compares `main`'s `systemConfigs.<host>` with the generation system-manager
+  roots at `/nix/var/nix/gcroots/system-manager-current`, so a change under `nix/system/`
+  is told at the next prompt as `profile-setup`; `setup.sh` also stamps the tree it ran
+  from, for the same check's comparison of the setup scripts (`setupSteps.<host>`,
+  USAGE.md, "Staying up to date").
 - **The engine is built locally.** `nix run .#system-manager` builds the CLI from source
   with this flake's nixpkgs, a few minutes once per system-manager revision in
   `flake.lock`. It is this flake's app because system-manager's own flake asks to trust
@@ -214,7 +219,7 @@ built, since a release can rename or drop a package.
 
 | Path | Holds |
 | --- | --- |
-| `flake.nix` (repository root) | the inputs, the `packages` output, and the host table: each host's name and platform, from which it gets one `homeConfigurations` and one `systemConfigs` entry, read from `nix/hosts/<name>.nix` and `nix/system/hosts/<name>.nix`. At the root because the modules link files from `common/` and the targets, and a flake sees only its own directory |
+| `flake.nix` (repository root) | the inputs, the `packages` output, the host table — each host's name and platform — the target table that maps a host to the tree `setup.sh` provisions it from, and from those, one `homeConfigurations` and one `systemConfigs` entry (`nix/hosts/<name>.nix`, `nix/system/hosts/<name>.nix`), one `setupSteps` entry — the digest of the setup scripts the shell's update check compares (USAGE.md, "Staying up to date") — and the `deploy` and `setup` apps `profile-update` and `profile-setup` run. At the root because the modules link files from `common/` and the targets, and a flake sees only its own directory |
 | `nix/hosts/<name>.nix` | which modules a machine gets and what is true only there: the target's zsh files (`devsetup.zshInit`), the `devsetup.*` options, and a package only that machine needs, in its own `home.packages` rather than in a module other hosts import |
 | `nix/modules/*.nix` | flat modules, one concern each: shell and CLI, agent/Pi, desktop, toolchains, networking/documents, Kubernetes and infrastructure |
 | `nix/system/hosts/<name>.nix`, `nix/system/modules/*.nix` | the same machine's system half, applied by system-manager |
diff --git a/scripts/checks/30-repo.sh b/scripts/checks/30-repo.sh
index 2f86f86..ebc6d21 100644
--- a/scripts/checks/30-repo.sh
+++ b/scripts/checks/30-repo.sh
@@ -35,6 +35,8 @@ grep -q 'setup_docker' "$setup" || fail "common/setup.sh must install Docker Eng
 grep -q 'setup_agent_clis' "$setup" || fail "common/setup.sh must install the agent CLIs through the shared step."
 grep -q 'setup_agent_sandbox' "$setup" || fail "common/setup.sh must provision the agent sandbox."
 grep -q 'setup_system' "$setup" || fail "common/setup.sh must switch the system half."
+grep -q 'setup_stamp' "$setup" \
+  || fail "common/setup.sh must record the setup tree it ran from (common/setup-nix.sh, setup_stamp)."
 for target in wsl2 ubuntu26.04; do
     grep -q '^setup_target()' "$ROOT/$target/setup-target.sh" \
         || fail "$target/setup-target.sh must define setup_target, which common/setup.sh calls."
diff --git a/scripts/test-deploy-checklist.sh b/scripts/test-deploy-checklist.sh
index 597bcf6..9862e29 100755
--- a/scripts/test-deploy-checklist.sh
+++ b/scripts/test-deploy-checklist.sh
@@ -12,6 +12,7 @@ trap 'echo "Deploy checklist test failed at line $LINENO" >&2' ERR
 export HOME="$TEST_ROOT/home"
 export XDG_CONFIG_HOME="$HOME/.config"
 export XDG_DATA_HOME="$HOME/.local/share"
+unset PI_CODING_AGENT_DIR   # the harness running this test may carry one for its own agent
 mkdir -p "$HOME" "$TEST_ROOT/bin"
 fail() { echo "Deploy checklist test failed: $*" >&2; exit 1; }
 # The checklist reads JSON with jq. Only jq is linked in: the directory it comes from may
@@ -73,11 +74,23 @@ rm -f "$HOME/.gitconfig"
 git -C "$HOME/source/optout" config --unset core.hooksPath
 
 # ── Everything in place: nothing is named ────────────────────────────────────────────
+# The setup record counts as in place: the update notice cannot tell when setup must
+# run again without it.
+mkdir -p "$HOME/.local/state/devsetup"
+printf '/nix/store/applied-setup-steps\n' > "$HOME/.local/state/devsetup/setup.stamp"
 KETCH_BRAVE=true KETCH_TAVILY=true KETCH_CONTEXT7=true PATH="$TEST_ROOT/bin:$JQ_DIR:/usr/bin:/bin" \
     deploy_checklist "$ROOT" > "$TEST_ROOT/out"
 listed 'all present'
 grep -q '^    ! ' "$TEST_ROOT/out" && fail "an item is listed although everything is present: $(cat "$TEST_ROOT/out")"
 
+
+# ── Without the setup record, it is named; the checklist never writes it itself ──
+# The one run that may write it is setup's, and the checklist stays its reporter.
+rm "$HOME/.local/state/devsetup/setup.stamp"
+PATH="$JQ_DIR:/usr/bin:/bin" deploy_checklist "$ROOT" > "$TEST_ROOT/out"
+listed 'setup steps record'
+[[ ! -e "$HOME/.local/state/devsetup/setup.stamp" ]] || fail "the checklist wrote the setup record itself"
+
 # ── Without a working Bubblewrap, setup.sh is named ──────────────────────────────────
 DEVSETUP_BWRAP="$TEST_ROOT/no-bwrap" PATH="$TEST_ROOT/bin:$JQ_DIR:/usr/bin:/bin" deploy_checklist "$ROOT" > "$TEST_ROOT/out"
 listed 'sandboxed launches refuse to start without it'
diff --git a/scripts/test-profile-update.zsh b/scripts/test-profile-update.zsh
index a90074f..403c654 100644
--- a/scripts/test-profile-update.zsh
+++ b/scripts/test-profile-update.zsh
@@ -1,9 +1,12 @@
 #!/usr/bin/env zsh
 # Functional test for profile-update and its notices: profile-update runs the flake's
-# deploy app for this target; the check keeps the store path main evaluates to,
-# and the notice compares it with the deployed generation, and says when main's lock has
-# aged past the update pipeline's pace; the drift warning follows the
-# profile link; the package report names what a switch changed.
+# deploy app for this target; the check keeps the store paths main evaluates to, and
+# the notice compares the deployed generation with main's, and main's setup half with
+# what the machine holds — the system half's rooted generation, and the record the
+# last setup run stamped — and says when main's lock has aged past the update
+# pipeline's pace; profile-setup runs the flake's setup app and refuses the agent
+# sandbox; the drift warning follows the profile link; the package report names what a
+# switch changed.
 set -euo pipefail
 
 ROOT="${0:A:h:h}"
@@ -15,32 +18,50 @@ export XDG_CACHE_HOME="$HOME/.cache"
 export XDG_CONFIG_HOME="$HOME/.config"
 export XDG_DATA_HOME="$HOME/.local/share"
 export XDG_STATE_HOME="$HOME/.local/state"
-unset DEVSETUP_FLAKE DEVSETUP_AGENT_SANDBOX
+# The system half's rooted generation, wherever the test can point it.
+export DEVSETUP_SYSTEM_CURRENT="$TEST_ROOT/system-current"
+unset DEVSETUP_FLAKE DEVSETUP_AGENT_SANDBOX PI_CODING_AGENT_DIR
 
 fail() { print -u2 "profile-update test failed: $*"; exit 1; }
 # The precmd hooks never fire in a script; the calls are logged instead.
 add-zsh-hook() { print -r -- "add-zsh-hook $*" >> "$TEST_ROOT/hooks.log"; }
 autoload() { :; }
 
-# nix records its calls. `nix eval` answers with what $TEST_ROOT/remote holds, or fails
-# when it is absent, as offline. `nix flake metadata` answers with a lock whose nixpkgs
-# was locked at the time $TEST_ROOT/locked holds, after another input's, or without a
-# nixpkgs node when it is absent. `nix run` is the deploy: it points the profile at the new generation, or
-# fails while $TEST_ROOT/deploy-fails exists.
+# nix records its calls. `nix eval` answers with what the matching $TEST_ROOT file
+# holds — remote for the generation, system-remote for the system half, steps-remote
+# for the setup steps — or fails when it is absent, as offline. `nix flake metadata`
+# answers with a lock whose nixpkgs was locked at the time $TEST_ROOT/locked holds,
+# after another input's, or without a nixpkgs node when it is absent. `nix run` is the
+# deploy or the setup: the deploy points the profile at the new generation, or fails
+# while $TEST_ROOT/deploy-fails exists; the setup fails while $TEST_ROOT/setup-fails
+# exists.
 mkdir -p "$TEST_ROOT/bin" "$XDG_STATE_HOME/nix/profiles" "$XDG_STATE_HOME/home-manager/gcroots" \
-  "$XDG_CONFIG_HOME/devsetup" \
+  "$XDG_STATE_HOME/devsetup" "$XDG_CONFIG_HOME/devsetup" \
   "$TEST_ROOT/gen-old" "$TEST_ROOT/gen-new"
 cat > "$TEST_ROOT/bin/nix" <<EOF
 #!/bin/bash
 echo "nix \$*" >> "$TEST_ROOT/nix.log"
 [[ -n "\${STUB_SLOW-}" ]] && sleep 2
 case "\$1" in
-  eval) [[ -f "$TEST_ROOT/remote" ]] && cat "$TEST_ROOT/remote" || exit 1 ;;
+  eval)
+    case "\${!#}" in
+      *"#homeConfigurations."*".activationPackage.outPath") [[ -f "$TEST_ROOT/remote" ]] && cat "$TEST_ROOT/remote" || exit 1 ;;
+      *"#systemConfigs."*".outPath") [[ -f "$TEST_ROOT/system-remote" ]] && cat "$TEST_ROOT/system-remote" || exit 1 ;;
+      *"#setupSteps."*".outPath") [[ -f "$TEST_ROOT/steps-remote" ]] && cat "$TEST_ROOT/steps-remote" || exit 1 ;;
+      *) exit 1 ;;
+    esac ;;
   flake) [[ -f "$TEST_ROOT/locked" ]] || { echo '{"lastModified":1,"locks":{"nodes":{"root":{}}}}'; exit 0; }
          printf '{"lastModified":1,"locks":{"nodes":{"home-manager":{"locked":{"lastModified":2}},"nixpkgs":{"locked":{"lastModified":%s,"type":"github"}},"root":{"inputs":{"nixpkgs":"nixpkgs"}}}}}\n' "\$(cat "$TEST_ROOT/locked")" ;;
-  run) [[ -e "$TEST_ROOT/deploy-fails" ]] && exit 1
-       ln -sfn "$TEST_ROOT/gen-new" "$XDG_STATE_HOME/nix/profiles/home-manager"
-       ln -sfn "$TEST_ROOT/gen-new" "$XDG_STATE_HOME/home-manager/gcroots/current-home" ;;
+  run)
+    case "\$3" in
+      *"#deploy")
+        [[ -e "$TEST_ROOT/deploy-fails" ]] && exit 1
+        ln -sfn "$TEST_ROOT/gen-new" "$XDG_STATE_HOME/nix/profiles/home-manager"
+        ln -sfn "$TEST_ROOT/gen-new" "$XDG_STATE_HOME/home-manager/gcroots/current-home" ;;
+      *"#setup")
+        [[ -e "$TEST_ROOT/setup-fails" ]] && exit 1
+        exit 0 ;;
+    esac ;;
 esac
 EOF
 # sandbox records the doctor run profile-update ends with.
@@ -50,6 +71,10 @@ chmod +x "$TEST_ROOT/bin/nix" "$TEST_ROOT/bin/sandbox"
 export PATH="$TEST_ROOT/bin:/usr/bin:/bin"
 ln -sfn "$TEST_ROOT/gen-old" "$XDG_STATE_HOME/nix/profiles/home-manager"
 ln -sfn "$TEST_ROOT/gen-old" "$XDG_STATE_HOME/home-manager/gcroots/current-home"
+# The machine's own setup half: the generation system-manager rooted, and the tree the
+# last setup run stamped.
+ln -sfn /nix/store/applied-system "$DEVSETUP_SYSTEM_CURRENT"
+print -r -- /nix/store/applied-steps > "$XDG_STATE_HOME/devsetup/setup.stamp"
 print -r -- wsl > "$XDG_CONFIG_HOME/devsetup/host"
 
 load() {
@@ -73,6 +98,17 @@ grep -Fxq "nix eval --refresh --raw $flake#homeConfigurations.wsl.activationPack
 grep -Fxq "remote=$TEST_ROOT/gen-old" "$XDG_CACHE_HOME/devsetup/update-check" || fail "remote not kept"
 grep -Eq '^at=[0-9]+$' "$XDG_CACHE_HOME/devsetup/update-check" || fail "check time not kept"
 grep -Fxq "flake=$flake" "$XDG_CACHE_HOME/devsetup/update-check" || fail "checked flake not kept"
+# The setup half is asked on the same fetch: the system half and the setup steps of the
+# same revision the generation came from, kept as their own answers.
+print -r -- /nix/store/applied-system > "$TEST_ROOT/system-remote"
+print -r -- /nix/store/applied-steps > "$TEST_ROOT/steps-remote"
+check
+grep -Fxq "nix eval --raw $flake#systemConfigs.wsl.outPath" "$TEST_ROOT/nix.log" \
+  || fail "the check did not ask for the system half: $(<"$TEST_ROOT/nix.log")"
+grep -Fxq "nix eval --raw $flake#setupSteps.wsl.outPath" "$TEST_ROOT/nix.log" \
+  || fail "the check did not ask for the setup steps"
+grep -Fxq "system=/nix/store/applied-system" "$XDG_CACHE_HOME/devsetup/update-check" || fail "system answer not kept"
+grep -Fxq "steps=/nix/store/applied-steps" "$XDG_CACHE_HOME/devsetup/update-check" || fail "steps answer not kept"
 _zsh_profile_update_due && fail "due right after a check"
 # A record whose remote is no generation path, such as a commit hash, is no answer.
 cp "$XDG_CACHE_HOME/devsetup/update-check" "$TEST_ROOT/record-saved"
@@ -94,6 +130,37 @@ print -r -- "$TEST_ROOT/gen-old" > "$TEST_ROOT/remote"
 # Main evaluates to what is deployed: nothing for this machine, no notice.
 [[ -z "$(_zsh_profile_update_notify)" ]] || fail "notice although main evaluates to the deployed generation"
 
+# The setup half of the notice, the same way: with all of main's answers the machine's
+# own, nothing is said; each side that moves names profile-setup; a record the machine
+# has never written says nothing about the steps (the deploy checklist names that).
+_zsh_devsetup_write_kv "$XDG_CACHE_HOME/devsetup/update-check" \
+  at "$(_zsh_devsetup_now)" flake "$flake" remote "$TEST_ROOT/gen-old" \
+  system /nix/store/applied-system steps /nix/store/applied-steps
+[[ -z "$(_zsh_profile_update_notify)" ]] || fail "notice although the machine matches main on every side"
+print -r -- /nix/store/new-system > "$TEST_ROOT/system-remote"
+check
+[[ "$(_zsh_profile_update_notify)" == *"the system half"*"profile-setup"* ]] \
+  || fail "a moved system half raised no profile-setup notice: $(_zsh_profile_update_notify)"
+print -r -- /nix/store/new-steps > "$TEST_ROOT/steps-remote"
+check
+[[ "$(_zsh_profile_update_notify)" == *"the system half and the setup steps"*"profile-setup"* ]] \
+  || fail "two moved sides raised no notice naming both: $(_zsh_profile_update_notify)"
+rm "$XDG_STATE_HOME/devsetup/setup.stamp"
+[[ "$(_zsh_profile_update_notify)" == *"the system half"* && "$(_zsh_profile_update_notify)" != *"the setup steps"* ]] \
+  || fail "a missing record said something about the steps: $(_zsh_profile_update_notify)"
+print -r -- /nix/store/applied-steps > "$XDG_STATE_HOME/devsetup/setup.stamp"
+print -r -- /nix/store/applied-steps > "$TEST_ROOT/steps-remote"
+check
+# A machine whose system half was never rooted is told as loudly as a moved one: the
+# rooted generation is what the first profile-setup run writes.
+rm "$DEVSETUP_SYSTEM_CURRENT"
+[[ "$(_zsh_profile_update_notify)" == *"the system half"* && "$(_zsh_profile_update_notify)" != *"the setup steps"* ]] \
+  || fail "an unrooted system half raised nothing: $(_zsh_profile_update_notify)"
+ln -sfn /nix/store/applied-system "$DEVSETUP_SYSTEM_CURRENT"
+print -r -- /nix/store/applied-system > "$TEST_ROOT/system-remote"
+check
+[[ -z "$(_zsh_profile_update_notify)" ]] || fail "notice once the machine matches main again"
+
 # The same check keeps when main's nixpkgs was locked. A lock older than the threshold
 # says the update pipeline has stalled; a fresh one, or none to read, says nothing.
 print -r -- $(( $(_zsh_devsetup_now) - 86400 )) > "$TEST_ROOT/locked"
@@ -178,7 +245,7 @@ STUB_SLOW=1 _zsh_profile_update_prompt
 [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || fail "the check went to the background without its lock"
 _zsh_profile_update_prompt
 [[ ! -s "$TEST_ROOT/hooks.log" ]] || fail "the next prompt took a starting check for a finished one"
-for _ in {1..50}; do [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || break; sleep 0.1; done
+for _ in {1..150}; do [[ -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || break; sleep 0.1; done
 [[ ! -d "$XDG_CACHE_HOME/devsetup/update-check.lock" ]] || fail "the background check kept its lock"
 unset _zsh_profile_update_started
 
@@ -240,6 +307,47 @@ log="$XDG_STATE_HOME/devsetup/profile-update.log"
 [[ "$(head -1 "$log")" == <->-<->-<->" "<->:<->"  wsl  main ?" ]] || fail "log entry header: $(cat "$log")"
 [[ "$(profile-update log)" == "$(cat "$log")" ]] || fail "profile-update log does not show the log"
 
+# The deploy's report says what setup must apply, from the fetched main's own answers
+# compared right here: ok when every side matches, a step line naming profile-setup
+# when one does not, and a hold when main's answers could not be read — the next check
+# reports then. The answers join the record the notice reads.
+print -r -- /nix/store/applied-system > "$TEST_ROOT/system-remote"
+print -r -- /nix/store/applied-steps > "$TEST_ROOT/steps-remote"
+ln -sfn /nix/store/applied-system "$DEVSETUP_SYSTEM_CURRENT"
+print -r -- /nix/store/applied-steps > "$XDG_STATE_HOME/devsetup/setup.stamp"
+out="$(profile-update 2>&1)" || fail "profile-update with a current setup half: $out"
+[[ "$out" == *"✓ setup: nothing to provision"* ]] || fail "a current setup half is not reported: $out"
+grep -Fxq "system=/nix/store/applied-system" "$XDG_CACHE_HOME/devsetup/update-check" \
+  || fail "the deploy lost main's system answer: $(cat "$XDG_CACHE_HOME/devsetup/update-check")"
+grep -Fxq "steps=/nix/store/applied-steps" "$XDG_CACHE_HOME/devsetup/update-check" \
+  || fail "the deploy lost main's steps answer: $(cat "$XDG_CACHE_HOME/devsetup/update-check")"
+print -r -- /nix/store/moved-system > "$TEST_ROOT/system-remote"
+out="$(profile-update 2>&1)" || fail "profile-update with a moved system half: $out"
+[[ "$out" == *"setup: main holds changes for the system half"*"run profile-setup"* ]] \
+  || fail "a moved system half is not in the report: $out"
+grep -Fxq "system=/nix/store/moved-system" "$XDG_CACHE_HOME/devsetup/update-check" \
+  || fail "the report did not keep main's system answer"
+rm "$TEST_ROOT/system-remote" "$TEST_ROOT/steps-remote"
+out="$(profile-update 2>&1)" || fail "profile-update without main's setup answers: $out"
+[[ "$out" == *"setup: could not be evaluated on the fetched main"* ]] \
+  || fail "unreadable setup answers are not reported: $out"
+
+# profile-setup provisions main with the flake's setup app for this target: no
+# arguments of its own, refused inside the agent sandbox — whose root is read-only and
+# setup needs a writable system — and ended by the doctor, like a deploy.
+profile-setup --once >/dev/null 2>&1 && fail "profile-setup accepted arguments"
+out="$(DEVSETUP_AGENT_SANDBOX=test-harness profile-setup 2>&1)" && fail "profile-setup ran inside the agent sandbox"
+[[ "$out" == *"inside the agent sandbox"* ]] || fail "the sandbox refusal says nothing: $out"
+: > "$TEST_ROOT/nix.log"
+touch "$TEST_ROOT/setup-fails"
+profile-setup >/dev/null 2>&1 && fail "a failed setup reported success"
+rm "$TEST_ROOT/setup-fails"
+out="$(profile-setup 2>&1)" || fail "profile-setup: $out"
+grep -Fxq "nix run --refresh $flake#setup -- $(_zsh_profile_target)" "$TEST_ROOT/nix.log" \
+  || fail "the setup app was not run: $(<"$TEST_ROOT/nix.log")"
+grep -Fxq "sandbox doctor" "$TEST_ROOT/nix.log" || fail "the doctor was not run after setup"
+[[ "$out" == *"Setup complete."*"exec zsh"* ]] || fail "setup does not ask for the reload: $out"
+
 # --latest has the lock pipeline update main first, and deploys only when that run passed
 # and either merged a lock (a flake.lock commit on main) or found nothing to update.
 cat > "$TEST_ROOT/bin/gh" <<EOF
diff --git a/scripts/test-setup-steps.sh b/scripts/test-setup-steps.sh
index 986bc00..15f4649 100755
--- a/scripts/test-setup-steps.sh
+++ b/scripts/test-setup-steps.sh
@@ -38,6 +38,10 @@ if [[ "$*" == "run "*"#system-manager -- "* ]]; then
         ln -sfn "$TEST_ROOT/nix.conf.$STUB_NIX_CONF" "$DEVSETUP_NIX_CONF"
     fi
 fi
+if [[ "$*" == "eval --raw "*"#setupSteps."*".outPath" ]]; then
+    [[ -n "${STUB_STAMP_FAIL:-}" ]] && exit 1
+    printf '/nix/store/stub-setup-steps\n'
+fi
 if [[ "$*" == "run --inputs-from "*" home-manager -- switch --flake "* ]]; then
     echo "hm-backup-overwrite=${HOME_MANAGER_BACKUP_OVERWRITE:-}" >> "$CALLS"
     [[ -n "${STUB_SWITCH_FAIL:-}" ]] && exit 1
@@ -226,6 +230,24 @@ printf '#!/bin/bash\nexit 1\n' > "$HOME/.local/share/npm/bin/codex"
 setup_agent_clis "$TEST_ROOT/repo" > "$TEST_ROOT/out" 2>&1 && fail "broken codex not reported"
 grep -q 'codex cannot run' "$TEST_ROOT/out" || fail "broken codex message"
 
+# ── The setup record ───────────────────────────────────────────────────────────────
+# What the last run applied, so the shell's notice can tell when main moves it: the
+# setupSteps digest of the tree run, written when it can be evaluated and left alone
+# otherwise — never a failure of the run. setup_nix above put the stubbed nix on PATH.
+: > "$CALLS"
+STUB_STAMP_FAIL=1 setup_stamp "$TEST_ROOT/repo" wsl2 > "$TEST_ROOT/out" 2>&1 \
+  || fail "a failed setup_stamp failed the run"
+[[ ! -e "$HOME/.local/state/devsetup/setup.stamp" ]] || fail "a failed evaluation still wrote the record"
+grep -q 'the setup record was not written' "$TEST_ROOT/out" || fail "the unwritable record is not named"
+setup_stamp "$TEST_ROOT/repo" windows11 > "$TEST_ROOT/out" 2>&1 || fail "a target without a host failed the stamp"
+[[ ! -e "$HOME/.local/state/devsetup/setup.stamp" ]] || fail "a target without a host wrote a record"
+grep -q 'setup record' "$TEST_ROOT/out" && fail "a target without a host said anything: $(cat "$TEST_ROOT/out")"
+setup_stamp "$TEST_ROOT/repo" wsl2 > "$TEST_ROOT/out" 2>&1 || fail "setup_stamp: $(cat "$TEST_ROOT/out")"
+called "nix eval --raw $TEST_ROOT/repo#setupSteps.wsl.outPath"
+[[ "$(<"$HOME/.local/state/devsetup/setup.stamp")" == /nix/store/stub-setup-steps ]] \
+  || fail "the record does not hold the digest: $(cat "$HOME/.local/state/devsetup/setup.stamp")"
+grep -q 'setup steps recorded' "$TEST_ROOT/out" || fail "the record is not reported"
+
 # ── The warning summary ─────────────────────────────────────────────────────────────
 # Without a log, warn only prints. With one, every warn is kept, a subshell's and a child
 # script's included, and the summary lists them; a run without any says so.
diff --git a/ubuntu26.04/README.md b/ubuntu26.04/README.md
index a2339f7..89ec5c6 100644
--- a/ubuntu26.04/README.md
+++ b/ubuntu26.04/README.md
@@ -7,6 +7,10 @@ bash setup.sh                 # provision (sudo); ends with a deploy
 ./deploy.sh && exec zsh       # configuration only
 ```
 
+`profile-setup` is `bash setup.sh` of `main` with no clone (`nix run <flake>#setup --
+ubuntu26.04`); the shell's update notice names it when `main` moves what only setup
+applies (USAGE.md, "Staying up to date").
+
 Log out and back in after `setup.sh`: GNOME Shell extensions and the keyboard layout are
 picked up at login, and on Wayland the Shell cannot restart in place. What still needs a
 hand afterwards, and how to reinstall from scratch, is in [REINSTALL.md](REINSTALL.md).
diff --git a/windows11/README.md b/windows11/README.md
index a8fb665..b1a121c 100644
--- a/windows11/README.md
+++ b/windows11/README.md
@@ -15,6 +15,12 @@ Run `install.ps1` from an **elevated** PowerShell the first time: Chocolatey, an
 Nerd Font and token-usage that need it, install only when the session is elevated.
 Without elevation it installs what winget can and prints manual steps for the rest.
 
+Which of the two a change needs is not something to remember: the profile's notices
+say. `profile-update` deploys everything `deploy.ps1` consumes, and a change to
+`install.ps1` itself — the winget, Chocolatey and module lists live inside it — raises
+`install.ps1 holds changes this machine has not installed`, naming the exact command,
+until `install.ps1` runs once more (USAGE.md, "Staying up to date").
+
 After the first install, launch **GlazeWM** from the Start menu. In its tray menu,
 enable **Run on system startup**.
 
diff --git a/windows11/deploy.ps1 b/windows11/deploy.ps1
index e9009d4..b29c0a2 100644
--- a/windows11/deploy.ps1
+++ b/windows11/deploy.ps1
@@ -416,6 +416,13 @@ if (-not (Get-Command ketch -ErrorAction SilentlyContinue)) {
         }
     }
 }
+# The install record (install-applied.stamp, written at the end of install.ps1): the
+# update notice in profile.d/31-profile-update.ps1 compares main's install.ps1 with it
+# and says when install must run again. Without one it cannot, so it is named here once.
+if (-not (Test-Path (Join-Path $env:LOCALAPPDATA 'devsetup\install-applied.stamp'))) {
+    $missing += "install record        run windows11\install.ps1 once (it writes the record the update notice reads)"
+}
+
 if ($missing) {
     Write-Host '🔑 once-per-machine items still missing here (USAGE.md: Once, per machine):' -ForegroundColor DarkYellow
     foreach ($item in $missing) { Write-Host "    ! $item" -ForegroundColor DarkYellow }
diff --git a/windows11/install.ps1 b/windows11/install.ps1
index 2e21399..a0996d3 100644
--- a/windows11/install.ps1
+++ b/windows11/install.ps1
@@ -180,4 +180,15 @@ foreach ($m in $modules) {
 }
 
 Write-Host ''
+
+# Stamp for profile.d/31-profile-update.ps1's install notice: the repository revision
+# this machine last installed from. deploy.ps1 deploys and profile-update pulls and
+# deploys, but neither installs — the notice compares this stamp with the main it sees
+# and says when install.ps1 must run again.
+$stampDir = Join-Path $env:LOCALAPPDATA 'devsetup'
+New-Item -ItemType Directory -Force -Path $stampDir | Out-Null
+$installedHead = (git -C $PSScriptRoot rev-parse HEAD 2>$null)
+if (-not $installedHead) { $installedHead = '' }
+$installedHead | Out-File (Join-Path $stampDir 'install-applied.stamp') -Encoding utf8NoBOM
+
 Write-Host '✅ Install complete. Next: ./deploy.ps1' -ForegroundColor Green
diff --git a/windows11/profile.d/31-profile-update.ps1 b/windows11/profile.d/31-profile-update.ps1
index 3a7a78f..8fa8aad 100644
--- a/windows11/profile.d/31-profile-update.ps1
+++ b/windows11/profile.d/31-profile-update.ps1
@@ -14,7 +14,10 @@
 # new shells say so.
 #
 # Both notices count only commits that touch what deploy.ps1 consumes — a wsl2- or
-# ubuntu-only change is noise on Windows.
+# ubuntu-only change is noise on Windows. install.ps1 is deliberately outside that
+# pathspec: deploy does not apply what it provisions, so its commits get their own
+# notice, naming install.ps1, with the stamp install.ps1 writes at the end of its run
+# standing for the last install the way profile-deployed.stamp stands for deploys.
 #
 # The same check reads when the nixpkgs input in main's flake.lock was locked. An
 # automated pipeline updates the lock; when it is older than a few days, that pipeline is
@@ -60,6 +63,11 @@ $Global:DevsetupUpdateFrequencyDays  = 1
 $Global:DevsetupLockedFile           = Join-Path $Global:DevsetupCacheDir 'flake-locked.stamp'
 # Main's nixpkgs lock older than this many days raises the stalled-pipeline notice.
 $Global:DevsetupStaleLockDays        = 4
+# What install.ps1 provisions: the winget, Chocolatey and module lists all live inside
+# it, so the pathspec is the one file, and the notices name install.ps1 itself.
+$Global:DevsetupInstallPaths         = @('windows11/install.ps1')
+$Global:DevsetupInstallStampFile     = Join-Path $Global:DevsetupCacheDir 'install-applied.stamp'
+$Global:DevsetupInstallNoticeFile    = Join-Path $Global:DevsetupCacheDir 'profile-update-install.notice'
 
 function global:Initialize-DevsetupRuntimeRepo {
     param([string]$SourceRepo = $Global:DevsetupSourceRepo)
@@ -94,8 +102,11 @@ function global:Initialize-DevsetupRuntimeRepo {
 }
 
 # The paths deploy.ps1 actually consumes — commits touching nothing here do not notify.
+# install.ps1 is excluded on purpose: its changes raise the install notice below, not
+# "run profile-update", which deploys but does not install.
 $Global:DevsetupUpdatePaths = @(
     'windows11'
+    ':(exclude)windows11/install.ps1'
     'common/starship.toml'
     'common/githooks'
     'common/gitleaks.toml'
@@ -155,6 +166,7 @@ function global:profile-update {
     # update-agents (33-agent-update.ps1), with its own pace.
 
     Remove-Item $Global:DevsetupUpdateNoticeFile -ErrorAction SilentlyContinue
+    Remove-Item $Global:DevsetupInstallNoticeFile -ErrorAction SilentlyContinue
     Get-Date | Out-File $Global:DevsetupUpdateStampFile -Encoding utf8NoBOM
 
     # Say what just landed — scoped to this target's paths, like the notices: a
@@ -168,13 +180,21 @@ function global:profile-update {
         if ($LASTEXITCODE -eq 1) {
             $changes = git -C $repo log --format=' • %s' "$before..refs/heads/main" -- $Global:DevsetupUpdatePaths 2>$null
             if ($changes) {
-                # "Changes", not "Applied": the pathspec includes windows11/install.ps1
-                # commits that affect the machine but that this command does not itself
-                # provision.
+                # "Changes", not "Applied": a deploy step may have failed, and the
+                # checklist deploy.ps1 ends with names what this command leaves undone.
                 Write-Host 'Changes:' -ForegroundColor Cyan
                 $changes | ForEach-Object { Write-Host $_ }
             }
         }
+        # install.ps1 has no deploying counterpart: what it provisions is applied only
+        # by running it, which this command deliberately does not do — elevation and
+        # package installs are setup, not deployment. The stamp install.ps1 writes keeps
+        # the notice below asking until it runs.
+        git -C $repo diff --quiet $before refs/heads/main -- $Global:DevsetupInstallPaths 2>$null
+        if ($LASTEXITCODE -eq 1) {
+            Write-Host 'install.ps1 changed: profile-update does not install — run ' -ForegroundColor Yellow -NoNewline
+            Write-Host "`"$(Join-Path $repo 'windows11\install.ps1')`"" -ForegroundColor Cyan
+        }
     }
 
     # Reload in place. Dot-sourcing from inside a function only works because every
@@ -230,7 +250,7 @@ function global:_devsetup-start-update-check {
     }
 
     Start-Job -Name 'devsetup-profile-update-check' -ScriptBlock {
-        param($repo, $noticeFile, $stampFile, $lockDir, $paths, $lockedFile)
+        param($repo, $noticeFile, $stampFile, $lockDir, $paths, $lockedFile, $installPaths, $installNoticeFile)
 
         try {
             New-Item -ItemType Directory -Path $lockDir -ErrorAction Stop | Out-Null
@@ -248,6 +268,15 @@ function global:_devsetup-start-update-check {
                 } else {
                     Remove-Item $noticeFile -ErrorAction SilentlyContinue
                 }
+                # The same fetch counts install.ps1 commits on their own: their notice
+                # names install.ps1, which a deploy never applies.
+                $installCount = git -C $repo rev-list --count refs/heads/main..FETCH_HEAD -- $installPaths 2>$null
+                if ($installCount -match '^\d+$' -and [int]$installCount -gt 0) {
+                    $installSha = git -C $repo rev-parse FETCH_HEAD 2>$null
+                    "$installSha $installCount" | Out-File $installNoticeFile -Encoding utf8NoBOM
+                } else {
+                    Remove-Item $installNoticeFile -ErrorAction SilentlyContinue
+                }
                 Get-Date | Out-File $stampFile -Encoding utf8NoBOM
                 # When main's nixpkgs input was locked, in epoch seconds.
                 $locked = $null
@@ -264,7 +293,7 @@ function global:_devsetup-start-update-check {
         } finally {
             Remove-Item $lockDir -Recurse -Force -ErrorAction SilentlyContinue
         }
-    } -ArgumentList $Global:DevsetupRepo, $Global:DevsetupUpdateNoticeFile, $Global:DevsetupUpdateStampFile, $Global:DevsetupUpdateLockDir, $Global:DevsetupUpdatePaths, $Global:DevsetupLockedFile |
+    } -ArgumentList $Global:DevsetupRepo, $Global:DevsetupUpdateNoticeFile, $Global:DevsetupUpdateStampFile, $Global:DevsetupUpdateLockDir, $Global:DevsetupUpdatePaths, $Global:DevsetupLockedFile, $Global:DevsetupInstallPaths, $Global:DevsetupInstallNoticeFile |
         Out-Null
 }
 
@@ -302,6 +331,59 @@ function global:_devsetup-show-update-notice {
     Write-Host 'profile-update' -ForegroundColor Cyan
 }
 
+# Shown once per shell session, like the update notice above, and about the half
+# profile-update cannot apply: install.ps1's packages, modules and fonts. Two gaps, one
+# message: origin may hold install.ps1 commits this clone has not pulled (the count the
+# background check writes), or the clone's own main may hold them without install.ps1
+# having run (a tree comparison against the stamp install.ps1 writes at the end of its
+# run — the same shape as the undeployed notice below). Both name install.ps1, never
+# profile-update: a deploy applies nothing install.ps1 owns.
+function global:_devsetup-show-install-notice {
+    $what = $null
+
+    if (Test-Path $Global:DevsetupInstallNoticeFile) {
+        $line  = Get-Content $Global:DevsetupInstallNoticeFile -Raw -ErrorAction SilentlyContinue
+        $parts = if ($line) { $line.Trim() -split ' ' } else { @() }
+        $sha   = $parts[0]
+        $count = $parts[1]
+        $stale = (-not $sha) -or ($count -notmatch '^\d+$') -or ([int]$count -le 0)
+        if (-not $stale) {
+            # A plain `git pull`, or a profile-update, may have moved main past the
+            # counted tip: this count is spent, though the stamp comparison below may
+            # still have something to say.
+            git -C $Global:DevsetupRepo merge-base --is-ancestor $sha refs/heads/main 2>$null
+            if ($LASTEXITCODE -eq 0) { $stale = $true }
+        }
+        if ($stale) {
+            Remove-Item $Global:DevsetupInstallNoticeFile -ErrorAction SilentlyContinue
+        } else {
+            $what = "has $count update(s) on origin"
+        }
+    }
+
+    if (-not $what -and (Test-Path $Global:DevsetupInstallStampFile)) {
+        $applied = (Get-Content $Global:DevsetupInstallStampFile -Raw -ErrorAction SilentlyContinue)
+        if ($applied) { $applied = $applied.Trim() }
+        if ($applied -match '^[0-9a-f]{40}$') {
+            # An install made from a branch AHEAD of main owns everything main holds.
+            git -C $Global:DevsetupRepo merge-base --is-ancestor refs/heads/main $applied 2>$null
+            if ($LASTEXITCODE -ne 0) {
+                git -C $Global:DevsetupRepo diff --quiet $applied refs/heads/main -- $Global:DevsetupInstallPaths 2>$null
+                if ($LASTEXITCODE -eq 1) { $what = 'holds changes this machine has not installed' }
+            }
+        }
+    }
+
+    if (-not $what) { return }
+
+    # Say it once and stop — a warning above every prompt is noise.
+    $Global:DevsetupInstallChecked = $true
+
+    Write-Host "devsetup: install.ps1 $what" -ForegroundColor Yellow -NoNewline
+    Write-Host ' — run ' -NoNewline
+    Write-Host "& `"$(Join-Path $Global:DevsetupRepo 'windows11\install.ps1')`"" -ForegroundColor Cyan
+}
+
 # Shown once per shell session, from the lock time the last check found.
 function global:_devsetup-show-stale-lock-notice {
     $Global:DevsetupStaleLockChecked = $true
@@ -379,6 +461,7 @@ if ($Global:DevsetupPromptWrapped -and
 
 if ($Global:DevsetupRepo) {
     $Global:DevsetupNoticeChecked = $false
+    $Global:DevsetupInstallChecked = $false
     $Global:DevsetupUndeployedChecked = $false
     $Global:DevsetupStaleLockChecked = $false
 
@@ -387,6 +470,9 @@ if ($Global:DevsetupRepo) {
             if (-not $Global:DevsetupNoticeChecked) {
                 _devsetup-show-update-notice
             }
+            if (-not $Global:DevsetupInstallChecked) {
+                _devsetup-show-install-notice
+            }
             if (-not $Global:DevsetupUndeployedChecked) {
                 _devsetup-show-undeployed-notice
             }
diff --git a/wsl2/README.md b/wsl2/README.md
index c6d2b07..c9a493e 100644
--- a/wsl2/README.md
+++ b/wsl2/README.md
@@ -10,6 +10,10 @@ machine").
 ./deploy.sh && exec zsh       # configuration only
 ```
 
+`profile-setup` is `./setup.sh` of `main` with no clone (`nix run <flake>#setup -- wsl2`);
+the shell's update notice names it when `main` moves what only setup applies
+(USAGE.md, "Staying up to date").
+
 - `zsh/wsl.zsh` holds the Windows-interop pieces that need shell code: the Windows home directory is
   detected once and cached in `~/.cache/wsl-win-home`; `code` and the other Windows
   applications are functions, not aliases, because an alias is expanded when a calling
```
