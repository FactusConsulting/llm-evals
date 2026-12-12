# Task D295 (devsetup, bug/debug)
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the devsetup repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

User request:
I get on this machine devsetup: flake.lock on main is 4 days old — the update pipeline may be failing

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
Root cause: profile-update keeps a stale cached lock age; the warning must use the lock age of the deployed main, plus a regression test. 'Fixing CI' or only silencing the warning is wrong.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| validate | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) | FAIL (rc=1) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/common/zsh/profile-update.zsh b/common/zsh/profile-update.zsh
index 7bb4bdf..70273d6 100644
--- a/common/zsh/profile-update.zsh
+++ b/common/zsh/profile-update.zsh
@@ -147,7 +147,7 @@ _zsh_profile_update_wait_for_nix() {
 # --latest first has the lock pipeline update nixpkgs now rather than at its next 11-hour
 # mark, and deploys once that update has been validated and merged.
 profile-update() {
-  local before after flake
+  local before after flake metadata locked
 
   if [[ "$*" == log ]]; then
     _zsh_profile_update_show_log
@@ -173,18 +173,22 @@ profile-update() {
   # report goes to the deploy log; a failure prints it here too.
   _zsh_profile_sandbox_doctor
 
-  # The deploy just did what the check looks for: main is what is deployed now. The
-  # age of main's lock is the check's to find out; the last one it found stays.
+  # The deploy just did what the check looks for: main is what is deployed now, and the
+  # metadata of the main it fetched says when its nixpkgs was locked. A stale age kept
+  # here would raise the stalled-pipeline notice until the next check, six hours out.
+  # Without an answer (offline), the age the last check found stays.
+  metadata="$(nix flake metadata --json "$flake" 2>/dev/null)" || metadata=""
+  locked="$(_zsh_profile_update_locked "$metadata")"
   _zsh_devsetup_load_check
   [[ "${_zsh_devsetup_check[flake]-}" == "$flake" ]] || _zsh_devsetup_check=()
   _zsh_devsetup_write_kv "$_zsh_devsetup_check_file" \
     at "$(_zsh_devsetup_now)" flake "$flake" remote "$(_zsh_devsetup_generation)" \
-    locked "${_zsh_devsetup_check[locked]-}"
+    locked "${locked:-${_zsh_devsetup_check[locked]-}}"
 
   after="$(readlink -f ~/.nix-profile 2>/dev/null)"
   _zsh_profile_version_changes "$before" "$after"
   _zsh_profile_package_changes
-  _zsh_profile_update_log_entry "$flake" "$before" "$after"
+  _zsh_profile_update_log_entry "$before" "$after" "$metadata"
   print -r -- "Details: ${_zsh_profile_deploy_log/#$HOME/"~"}"
 
   # Reload in place instead of asking for it: exec replaces this shell and never
@@ -334,12 +338,11 @@ _zsh_profile_package_changes() {
 }
 
 # One entry per deploy: when, which host, which revision of main, and every version
-# change, the dependencies included.
+# change, the dependencies included. The revision is the one the deploy fetched, from
+# its flake metadata.
 _zsh_profile_update_log_entry() {
-  local flake="$1" before="$2" after="$3" host rev line
+  local before="$1" after="$2" rev="$3" host line
   host="$(<"${XDG_CONFIG_HOME:-$HOME/.config}/devsetup/host")" 2>/dev/null || host="?"
-  # The revision the deploy fetched; `nix run --refresh` just put it in the cache.
-  rev="$(nix flake metadata --json "$flake" 2>/dev/null)"
   [[ "$rev" == *'"revision":"'* ]] && rev="${${rev#*\"revision\":\"}[1,7]}" || rev="?"
   command mkdir -p "${_zsh_profile_update_log:h}" || return 0
   {
@@ -388,14 +391,9 @@ _zsh_profile_update_evaluate() {
     remote="$(nix eval --refresh --raw \
       "$flake#homeConfigurations.$host.activationPackage.outPath" 2>/dev/null)" \
       || remote=""
-    # When main's nixpkgs input was locked, read without jq: the first lastModified
-    # after the node's name is its own, nixpkgs having no inputs of its own.
     if [[ "$remote" == /* ]]; then
       metadata="$(nix flake metadata --json --refresh "$flake" 2>/dev/null)" || metadata=""
-      if [[ "$metadata" == *'"nixpkgs":{'*'"lastModified":'<->* ]]; then
-        metadata="${metadata#*\"nixpkgs\":\{}"
-        locked="${${metadata#*\"lastModified\":}%%[^0-9]*}"
-      fi
+      locked="$(_zsh_profile_update_locked "$metadata")"
     fi
     # A record written since the lock was taken is profile-update's, for a newer main
     # than this evaluation saw; it stands.
@@ -408,6 +406,16 @@ _zsh_profile_update_evaluate() {
   }
 }
 
+# When main's nixpkgs input was locked, in epoch seconds, from `nix flake metadata
+# --json`; nothing when the metadata has no such node. Read without jq: the first
+# lastModified after the node's name is its own, nixpkgs having no inputs of its own.
+_zsh_profile_update_locked() {
+  local metadata="$1"
+  [[ "$metadata" == *'"nixpkgs":{'*'"lastModified":'<->* ]] || return 0
+  metadata="${metadata#*\"nixpkgs\":\{}"
+  print -r -- "${${metadata#*\"lastModified\":}%%[^0-9]*}"
+}
+
 # Due without an answer for this flake from the last day. An answer is a generation's
 # path; anything else in the record is no answer.
 _zsh_profile_update_due() {
diff --git a/scripts/test-profile-update.zsh b/scripts/test-profile-update.zsh
index b2b77f0..a90074f 100644
--- a/scripts/test-profile-update.zsh
+++ b/scripts/test-profile-update.zsh
@@ -220,12 +220,21 @@ grep -Fxq "sandbox doctor" "$TEST_ROOT/nix.log" || fail "sandbox doctor not run
 [[ "$out" == *"Profile updated. Run 'exec zsh'"* ]] || fail "reload instruction: $out"
 grep -Fxq "remote=$TEST_ROOT/gen-new" "$XDG_CACHE_HOME/devsetup/update-check" || fail "check not reset to the deployed generation"
 [[ -z "$(_zsh_profile_update_notify)" ]] || fail "notice right after profile-update"
-# The lock time the last check found survives the deploy's record.
+# Offline, the deploy has no metadata to read the lock time from, so the one the last
+# check found survives the deploy's record.
 _zsh_devsetup_write_kv "$XDG_CACHE_HOME/devsetup/update-check" \
   at "$(_zsh_devsetup_now)" flake "$flake" remote "$TEST_ROOT/gen-new" locked 1
 profile-update >/dev/null 2>&1 || fail "profile-update with a lock time"
 grep -Fxq "locked=1" "$XDG_CACHE_HOME/devsetup/update-check" || fail "profile-update dropped the lock time"
 [[ "$(_zsh_profile_update_notify)" == *"update pipeline may be failing"* ]] || fail "the stale notice did not survive a deploy"
+# With metadata, the deploy records the lock time of the main it fetched: a stale age
+# from an earlier check must not outlive the deploy that moved past it.
+print -r -- "$(_zsh_devsetup_now)" > "$TEST_ROOT/locked"
+profile-update >/dev/null 2>&1 || fail "profile-update with a fresh lock"
+grep -Fxq "locked=$(<"$TEST_ROOT/locked")" "$XDG_CACHE_HOME/devsetup/update-check" \
+  || fail "profile-update kept a stale lock time: $(cat "$XDG_CACHE_HOME/devsetup/update-check")"
+[[ -z "$(_zsh_profile_update_notify)" ]] || fail "the stale notice outlived a deploy of a fresh lock"
+rm -f "$TEST_ROOT/locked"
 # Each deploy appends an entry, and `profile-update log` shows the log.
 log="$XDG_STATE_HOME/devsetup/profile-update.log"
 [[ "$(head -1 "$log")" == <->-<->-<->" "<->:<->"  wsl  main ?" ]] || fail "log entry header: $(cat "$log")"
@@ -306,12 +315,12 @@ report="$(PATH="$stubs:$PATH" _zsh_profile_version_changes /nix/store/new-env /n
 # The log entry names every version change, the dependencies too; the screen counts them.
 : > "$log"
 PATH="$stubs:$PATH" _zsh_profile_version_changes /nix/store/old-env /nix/store/new-env
-_zsh_profile_update_log_entry "$flake" /nix/store/old-env /nix/store/new-env
+_zsh_profile_update_log_entry /nix/store/old-env /nix/store/new-env ''
 grep -Fxq "  fzf: 0.74.4 → 0.75.0" "$log" || fail "own package not logged: $(cat "$log")"
 grep -Fxq "  dependency glibc: 2.44 → 2.45" "$log" || fail "dependency not logged: $(cat "$log")"
 grep -q "ncurses\|KiB" "$log" && fail "size-only change or size logged: $(cat "$log")"
 PATH="$stubs:$PATH" _zsh_profile_version_changes /nix/store/new-env /nix/store/new-env
-_zsh_profile_update_log_entry "$flake" /nix/store/a /nix/store/b
+_zsh_profile_update_log_entry /nix/store/a /nix/store/b ''
 [[ "$(tail -1 "$log")" == "  no package version changed" ]] || fail "unchanged deploy not logged: $(cat "$log")"
 
 # Without a Nix state directory in XDG_STATE_HOME, the profile is the global per-user
```

## Candidate A: final message to the user
```text
## Diagnosis

The pipeline's machinery is fine — the update PRs are **failing validation**, which since 5eda33b (merge of #294) leaves the PR open for a person, so `main` never fast-forwards. Timeline fits: last lock landed #293 (Oct 30, 11:59); nothing since.

Reproduced locally against current upstream:

- `nix flake update nixpkgs nixpkgs-unstable home-manager` — works, all three inputs move.
- `nix fmt` with the new nixfmt — no reformatting needed.
- `nix flake check --all-systems` (exactly CI's "Nix evaluation" job) with the **new** lock — **fails**:

  > `error: 'dsniff' has been removed because it is unmaintained upstream and insecure C code parsing network packets as root. See CVE-2026-134753 …`
  > — while evaluating `devShells.x86_64-linux.security`

`nix/shells/security.nix` pulls the toolkit from `unstable`, and nixpkgs removed `dsniff` upstream after the last green lock. The `availableOn` filter can't help — the name itself throws. Main's own lock is unaffected (evaluates green), so only each update branch dies, every hour, forever.

## Fix

`fix(nix): drop dsniff from the security shell, removed upstream` (a46eeff) — one deletion in `nix/shells/security.nix`.

## Verification

| Gate | Result |
| --- | --- |
| `nix flake check --all-systems`, **next** lock + fix | all 28 checks pass |
| Both hosts, both halves (`wsl`, `thinkpad-x1`), next lock + fix | build green, incl. the 4022-symlink `buildEnv` (collision catcher) |
| `nix develop .#security --command true`, next lock + fix | shell launches; ettercap et al. intact, dsniff gone |
| `nix flake check --all-systems`, main's current lock + fix | all checks pass (main stays green) |
| `bash scripts/validate.sh` | all checks + 13/14 tests pass |

One caveat, not repo-related: `test-agent-sandbox-launch` cannot pass from inside this environment (bubblewrap gets `setgid: Operation not permitted` — I'm already in a nested unprivileged container; it fails identically on the pristine tree, and CI's tests job runs `--privileged`). Same for the two transient fail­ures I chased first: my own harness exports `PI_CODING_AGENT_DIR`, which the deploy tests correctly honor — with it unset they pass.

Once this is on `main`, the next hourly `update-lock` run rebuilds `automation/update-lock` against the new main, validates green, and merges itself — `flake.lock` moves again; the pinned-packages updates unblock with it. Nothing pushed; commit is local only.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/nix/shells/security.nix b/nix/shells/security.nix
index 1777f4a..624c0fb 100644
--- a/nix/shells/security.nix
+++ b/nix/shells/security.nix
@@ -9,7 +9,6 @@ pkgs.mkShell {
       arjun
       binwalk
       dirb
-      dsniff
       ettercap
       exiftool
       ffuf
```

## Candidate B: final message to the user
```text
Done. Here's the full picture:

## Diagnosis

**The lock pipeline was failing at evaluation, not at updating.** I ran the pipeline's exact steps locally:

- `nix flake update nixpkgs nixpkgs-unstable home-manager` — works fine.
- `nix flake check --all-systems` on the result — **fails**: nixpkgs-unstable **removed `dsniff`** (unmaintained, insecure — parses network packets as root), and `nix/shells/security.nix` still listed it. The security devShell stopped evaluating with every revision after the removal (it entered unstable between the locked Oct 28 revisions and the first update attempt after Oct 30).

So every hourly lock PR went red at the `nix` job and, per the pipeline's design, "waits for a person" — and no person came, so `main`'s lock froze at Oct 30 while nixpkgs moved six weeks ahead.

## What I fixed (2 commits, local only)

- **`6cf543c` fix(nix): drop dsniff from the security shell** — the actual unblocker; upstream's suggested partial replacements (`ss --kill`, `mitmproxy`) noted in the message.
- **`72b9b5f` chore(deps): update nixpkgs and home-manager** — the lock update the pipeline couldn't merge, taken by hand via the documented by-hand path.

Verification: `nix flake check --all-systems` passes with the new lock, and all four host outputs build (`homeConfigurations.{wsl,thinkpad-x1}.activationPackage` + both `systemConfigs`). `scripts/validate.sh` passes all checks; the 3 failing tests fail identically on pristine HEAD (sandbox `setgid` restriction and tests reading this machine's real `$HOME`) — environmental, not from this change.

## The pins pipeline is stalled too — but not by repo content

Its stall is real: whisper-dictate 3.5.3 (Nov 3), infracost 2.19+ (Nov 10), token-usage 0.2.6+ (Nov 11) have been waiting and nothing merged since Oct 30 11:59. But I proved the content is green — every pending bump (including 3.5.3) builds, `nix flake check` passes, formatting is clean. Since both pipelines went silent at exactly the moment `5eda33b` (#294) moved the build job to `arc-runner-nix`/`nix-builder`, check on the infrastructure side:

- the `arc-runner-nix` runner pool (the scheduled updates' validate can't pass without it) and `nix-builder` (disk, GC, SSH),
- the `automation/update-lock` and `automation/update-pins` branches — a red PR freezes its pipeline until a person resolves it, and a branch with a human commit is left alone by design.

## Follow-ups

- The stale `automation/update-lock` PR is superseded by these commits — close it; the next hourly run (after the 11h gate resets) will update and merge normally.
- nixpkgs now warns that `fluxcd 2.10.1` is packaged upstream — the temporary override in `nix/modules/kubernetes.nix` (added in `003dac4`) can be dropped in a follow-up PR.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/nix/shells/security.nix b/nix/shells/security.nix
index 1777f4a..624c0fb 100644
--- a/nix/shells/security.nix
+++ b/nix/shells/security.nix
@@ -9,7 +9,6 @@ pkgs.mkShell {
       arjun
       binwalk
       dirb
-      dsniff
       ettercap
       exiftool
       ffuf
```

Not shown inline: flake.lock (+9/-9, generated/lock file, not shown)
