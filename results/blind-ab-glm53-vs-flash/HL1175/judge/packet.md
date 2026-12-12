# Task HL1175 (hotlaps, bug (Rust tests))
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the hotlaps repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

There are no other branches in this clone. The CI failure that remains: the Rust API library tests in src/HotLaps.Api.Rust that set DATABASE_URL race each other and fail intermittently in CI, and one of them never restores the variable. Fix that.

User request:
Update and merge any branches, and fix all cis

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
The DATABASE_URL tests in the Rust API lib serialize through a module-level lock following the existing pattern (auth.rs/main.rs) and restore the variable; `cargo test --lib` passes 20/20; not a `--test-threads=1` workaround.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| cargo-lib-x20 | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/src/HotLaps.Api.Rust/src/lib.rs b/src/HotLaps.Api.Rust/src/lib.rs
index de9101ee..d856d179 100644
--- a/src/HotLaps.Api.Rust/src/lib.rs
+++ b/src/HotLaps.Api.Rust/src/lib.rs
@@ -59,10 +59,22 @@ fn format_error_chain(error: &anyhow::Error) -> String {
 mod tests {
     use super::*;
     use std::env;
-    use std::sync::Once;
+    use std::sync::{Mutex, MutexGuard, Once};
 
     static INIT: Once = Once::new();
 
+    /// The process environment is global and cargo runs these tests on parallel
+    /// threads. Two of them write DATABASE_URL, so without this one could set it
+    /// between the other's remove_var and its check. That failed
+    /// test_startup_validation on main on 2026-12-09, while the same code had
+    /// passed on its PR. auth.rs and main.rs hold the same kind of lock for the
+    /// variables they touch.
+    static ENV_LOCK: Mutex<()> = Mutex::new(());
+
+    fn env_lock() -> MutexGuard<'static, ()> {
+        ENV_LOCK.lock().unwrap_or_else(|e| e.into_inner())
+    }
+
     fn init_test_logging() {
         INIT.call_once(|| {
             tracing_subscriber::fmt().with_test_writer().init();
@@ -72,6 +84,8 @@ mod tests {
     #[test]
     fn test_environment_variable_scanning() {
         init_test_logging();
+        let _env = env_lock();
+        let original_db_url = env::var("DATABASE_URL").ok();
 
         // Set up test environment variables
         env::set_var("TEST_VAR_1", "test_value_1");
@@ -88,9 +102,14 @@ mod tests {
             .any(|(k, v)| k == "TEST_VAR_1" && v == "test_value_1"));
         assert!(vars.iter().any(|(k, _v)| k == "DATABASE_URL"));
 
-        // Clean up
+        // Clean up, DATABASE_URL included: leaving it set leaked into every
+        // test that ran after this one.
         env::remove_var("TEST_VAR_1");
         env::remove_var("TEST_VAR_2");
+        match original_db_url {
+            Some(original) => env::set_var("DATABASE_URL", original),
+            None => env::remove_var("DATABASE_URL"),
+        }
     }
 
     #[test]
@@ -127,8 +146,7 @@ mod tests {
 
     #[test]
     fn test_startup_validation() {
-        // Test basic environment variable handling without complex validation
-        // that might cause issues in CI
+        let _env = env_lock();
 
         // Save original value
         let original_db_url = std::env::var("DATABASE_URL").ok();
```

## Candidate A: final message to the user
```text
Done. Committed locally as `abb2375` on `main` (the clone's only branch — no remotes/other branches exist to merge, verified with `git branch -a`).

## Diagnosis

`src/HotLaps.Api.Rust/src/lib.rs` — its two `#[cfg(test)]` library tests both mutate the process-global `DATABASE_URL`, and cargo runs them concurrently in one process:

- `test_startup_validation` did `remove_var` → `assert!(result.is_err())` → `set_var` → `assert!(result.is_ok())`. If `test_environment_variable_scanning`'s `set_var("DATABASE_URL", …)` landed between the removal and the `validate_startup_requirements()` read, the missing-variable assertion failed — and the reverse interleave broke `scanning`'s own assertion.
- `test_environment_variable_scanning` was also the one that **never restored** `DATABASE_URL`: it cleaned up `TEST_VAR_1`/`TEST_VAR_2` only, which is what coupled the pair's state in the first place.

## Fix (`src/HotLaps.Api.Rust/src/lib.rs`)

Reused the pattern `audience_tests` in `src/auth.rs` already established for the same problem with `KEYCLOAK_*`: a module `ENV_LOCK: Mutex<()>` plus a `with_env(vars, f)` helper that saves every touched variable's previous value and restores it after the body. Both tests now run their env mutations inside `with_env`, so:

- `DATABASE_URL` (and `TEST_VAR_1/2`) are always restored, in both tests,
- the remove→assert window can no longer be interleaved, because all env access in the module is serialized.

## Verification

- **Reproducer:** with the two interleaving windows artificially widened, the old code failed **2/8** runs; the new code passed **8/8** under the identical forced overlap (sleeps placed inside the lock).
- **No leakage of the fix:** 30 parallel stress runs on an idle box pass; exact CI command `cargo test --profile ci --locked --features integration-tests` run against a throwaway, migrated+seeded Postgres container (schema applied file-by-file like CI does) — all 21 test binaries, 0 failures, exit 0.
- `cargo fmt --check` clean, `cargo clippy -- -D warnings` clean on both lib+bins and lib+tests targets, no compile warnings.

No other CI-affecting files were touched; the change is a single file, 70 insertions / 38 deletions.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/src/HotLaps.Api.Rust/src/lib.rs b/src/HotLaps.Api.Rust/src/lib.rs
index de9101e..a1a615d 100644
--- a/src/HotLaps.Api.Rust/src/lib.rs
+++ b/src/HotLaps.Api.Rust/src/lib.rs
@@ -59,10 +59,41 @@ fn format_error_chain(error: &anyhow::Error) -> String {
 mod tests {
     use super::*;
     use std::env;
-    use std::sync::Once;
+    use std::sync::{Mutex, Once};
 
     static INIT: Once = Once::new();
 
+    // The tests below mutate process-wide environment (DATABASE_URL), which
+    // cargo runs concurrently in one process — a set_var landing between
+    // another test's remove_var and its assertion made them fail
+    // intermittently in CI. Same pattern as audience_tests in src/auth.rs.
+    static ENV_LOCK: Mutex<()> = Mutex::new(());
+
+    /// Run `f` with the given variables set (or removed on `None`), restoring
+    /// each variable's previous value afterwards. Serializes env access with
+    /// every other test in this module.
+    fn with_env<T>(vars: &[(&str, Option<&str>)], f: impl FnOnce() -> T) -> T {
+        let _guard = ENV_LOCK.lock().unwrap_or_else(|e| e.into_inner());
+        let previous: Vec<(String, Option<String>)> = vars
+            .iter()
+            .map(|(k, _)| ((*k).to_string(), std::env::var(k).ok()))
+            .collect();
+        for (k, v) in vars {
+            match v {
+                Some(value) => unsafe { std::env::set_var(k, value) },
+                None => unsafe { std::env::remove_var(k) },
+            }
+        }
+        let result = f();
+        for (k, v) in previous {
+            match v {
+                Some(value) => unsafe { std::env::set_var(&k, value) },
+                None => unsafe { std::env::remove_var(&k) },
+            }
+        }
+        result
+    }
+
     fn init_test_logging() {
         INIT.call_once(|| {
             tracing_subscriber::fmt().with_test_writer().init();
@@ -73,24 +104,27 @@ mod tests {
     fn test_environment_variable_scanning() {
         init_test_logging();
 
-        // Set up test environment variables
-        env::set_var("TEST_VAR_1", "test_value_1");
-        env::set_var("TEST_VAR_2", "test_value_2");
-        env::set_var("DATABASE_URL", "postgres://test:test@localhost/test");
-
-        let vars: Vec<(String, String)> = env::vars()
-            .filter(|(key, _)| key.starts_with("TEST_") || key == "DATABASE_URL")
-            .collect();
-
-        assert!(!vars.is_empty());
-        assert!(vars
-            .iter()
-            .any(|(k, v)| k == "TEST_VAR_1" && v == "test_value_1"));
-        assert!(vars.iter().any(|(k, _v)| k == "DATABASE_URL"));
-
-        // Clean up
-        env::remove_var("TEST_VAR_1");
-        env::remove_var("TEST_VAR_2");
+        // Set up test environment variables. with_env restores every one of
+        // them afterwards — this test used to leak DATABASE_URL, which then
+        // raced test_startup_validation's expectation of a missing variable.
+        with_env(
+            &[
+                ("TEST_VAR_1", Some("test_value_1")),
+                ("TEST_VAR_2", Some("test_value_2")),
+                ("DATABASE_URL", Some("postgres://test:test@localhost/test")),
+            ],
+            || {
+                let vars: Vec<(String, String)> = env::vars()
+                    .filter(|(key, _)| key.starts_with("TEST_") || key == "DATABASE_URL")
+                    .collect();
+
+                assert!(!vars.is_empty());
+                assert!(vars
+                    .iter()
+                    .any(|(k, v)| k == "TEST_VAR_1" && v == "test_value_1"));
+                assert!(vars.iter().any(|(k, _v)| k == "DATABASE_URL"));
+            },
+        );
     }
 
     #[test]
@@ -128,27 +162,25 @@ mod tests {
     #[test]
     fn test_startup_validation() {
         // Test basic environment variable handling without complex validation
-        // that might cause issues in CI
-
-        // Save original value
-        let original_db_url = std::env::var("DATABASE_URL").ok();
-
-        // Test missing DATABASE_URL
-        env::remove_var("DATABASE_URL");
-        let result = validate_startup_requirements();
-        assert!(result.is_err());
+        // that might cause issues in CI.
+
+        // Test missing DATABASE_URL. with_env removes the variable for the
+        // body and restores what was there before — and holds ENV_LOCK, so
+        // test_environment_variable_scanning cannot set it back between the
+        // removal and the assertion (the CI race).
+        with_env(&[("DATABASE_URL", None)], || {
+            let result = validate_startup_requirements();
+            assert!(result.is_err());
+        });
 
         // Test with valid environment
-        env::set_var("DATABASE_URL", "postgres://test:test@localhost/test");
-        let result = validate_startup_requirements();
-        assert!(result.is_ok());
-
-        // Restore original value if it existed
-        if let Some(original) = original_db_url {
-            env::set_var("DATABASE_URL", original);
-        } else {
-            env::remove_var("DATABASE_URL");
-        }
+        with_env(
+            &[("DATABASE_URL", Some("postgres://test:test@localhost/test"))],
+            || {
+                let result = validate_startup_requirements();
+                assert!(result.is_ok());
+            },
+        );
     }
 
     #[test]
```

## Candidate B: final message to the user
```text
Done — committed as `b004354` on `main`, working tree clean.

## Summary

**"Merge any branches"** — nothing to do: this clone has only `main`, so there was nothing to update or merge (and no remote exists per the environment).

**The CI failure** — the two Rust library tests in `src/HotLaps.Api.Rust/src/lib.rs` that touch `DATABASE_URL`:

- **Race:** `cargo test` runs tests on parallel threads sharing one process environment. `test_startup_validation`'s `env::remove_var("DATABASE_URL")` could land between `test_environment_variable_scanning`'s `set_var` and its `env::vars()` snapshot — the scanning test's `assert!(… k == "DATABASE_URL")` then failed, intermittently in CI (narrow window on fast local hardware, wider on CI runners).
- **Leak:** `test_environment_variable_scanning` set `DATABASE_URL` to a fake `postgres://test:test@localhost/test` and never restored it.

**Fix** (mirrors the repo's own `ENV_LOCK`/`with_env` pattern in `src/auth.rs`'s `audience_tests`, poisoned-lock recovery included):

1. A shared `static ENV_LOCK: Mutex<()>` in the `tests` module; both env-touching tests hold it for their entire body, making the interleaving impossible rather than merely unlikely.
2. The scanning test now saves and restores `DATABASE_URL` (set-back-or-remove, same as `test_startup_validation` does) alongside the `TEST_VAR_*` cleanups.

**Verification:**
- `cargo fmt --check` ✔, `cargo clippy --profile ci -- -D warnings` ✔ (matches `make -f Makefile.rust check`)
- Full `cargo test --profile ci --locked` ✔ — no manifest/lockfile touched, so CI's `--locked` stays consistent
- 95 stress runs of the lib test binary: with `DATABASE_URL` set as CI sets it (25 + 20), unset (25), and 2 test threads (25) — zero failures, in both the set and unset parent environments
- Grep confirmed no other library tests touch `DATABASE_URL`; the DB-backed suites read it in separate processes (`tests/common/mod.rs`), unaffected by this test binary
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/src/HotLaps.Api.Rust/src/lib.rs b/src/HotLaps.Api.Rust/src/lib.rs
index de9101e..b7d8bb5 100644
--- a/src/HotLaps.Api.Rust/src/lib.rs
+++ b/src/HotLaps.Api.Rust/src/lib.rs
@@ -59,10 +59,18 @@ fn format_error_chain(error: &anyhow::Error) -> String {
 mod tests {
     use super::*;
     use std::env;
-    use std::sync::Once;
+    use std::sync::{Mutex, Once};
 
     static INIT: Once = Once::new();
 
+    // The environment a test mutates is process-wide, and the default harness
+    // runs tests on parallel threads: one test's `set_var` can land between
+    // another's `set_var` and its `env::vars()` snapshot — exactly the
+    // intermittent DATABASE_URL failure CI saw. Every test that touches a
+    // shared variable holds this lock for its whole body and restores what it
+    // changed, so the next lock holder sees the environment as it found it.
+    static ENV_LOCK: Mutex<()> = Mutex::new(());
+
     fn init_test_logging() {
         INIT.call_once(|| {
             tracing_subscriber::fmt().with_test_writer().init();
@@ -72,6 +80,10 @@ mod tests {
     #[test]
     fn test_environment_variable_scanning() {
         init_test_logging();
+        let _guard = ENV_LOCK.lock().unwrap_or_else(|e| e.into_inner());
+
+        // Save original value
+        let original_db_url = env::var("DATABASE_URL").ok();
 
         // Set up test environment variables
         env::set_var("TEST_VAR_1", "test_value_1");
@@ -88,9 +100,15 @@ mod tests {
             .any(|(k, v)| k == "TEST_VAR_1" && v == "test_value_1"));
         assert!(vars.iter().any(|(k, _v)| k == "DATABASE_URL"));
 
-        // Clean up
+        // Clean up — restore every variable this test touched, so the next
+        // test holding ENV_LOCK sees the environment unchanged. DATABASE_URL
+        // used to leak from here with the test value.
         env::remove_var("TEST_VAR_1");
         env::remove_var("TEST_VAR_2");
+        match original_db_url {
+            Some(original) => env::set_var("DATABASE_URL", original),
+            None => env::remove_var("DATABASE_URL"),
+        }
     }
 
     #[test]
@@ -129,6 +147,7 @@ mod tests {
     fn test_startup_validation() {
         // Test basic environment variable handling without complex validation
         // that might cause issues in CI
+        let _guard = ENV_LOCK.lock().unwrap_or_else(|e| e.into_inner());
 
         // Save original value
         let original_db_url = std::env::var("DATABASE_URL").ok();
```
