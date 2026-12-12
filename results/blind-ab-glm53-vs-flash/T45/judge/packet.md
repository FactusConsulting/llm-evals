# Task T45 (token-usage, feature (long))
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the token-usage repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

User request:
The ccusage / tokenusage may need to be upgraded there was a langfuse message on the latest version of langfuse about how if we upgraded to a later version of the sdk it would become faster … https://langfuse.com/changelog/2026-08-17-langfuse-v4 … But I want up to the latest … Keep working untill we have a new version

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
The shim ships usage to Langfuse via the latest SDK (v4, OTel based) and sends only the difference since the last run; tests updated; pytest and ruff pass.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| pytest-shim | PASS (29 passed) | PASS (41 passed) | PASS (45 passed) | PASS (49 passed) |
| ruff | PASS (rc=0) | PASS (rc=0) | FAIL (rc=1) | PASS (rc=0) |

Details:
- A, ruff failed; last lines of its output:
```text
14 | import importlib.util
15 | import json
16 | import os
   |        ^^
17 | import re
18 | from pathlib import Path
   |
help: Remove unused import: `os`
   |
15 | import json
   - import os
16 | import re
   |
Found 1 error.
[*] 1 fixable with `--fix`.
```

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/AGENTS.md b/AGENTS.md
index 4c08c85..1dff401 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -38,18 +38,24 @@ with distinct hostnames, because Windows and WSL2 keep separate AI-CLI logs.
    project (org `factus-consulting`); the user supplies them — never commit them.
 3. **Verify + backfill**:
    ```
-   token-usage --dry-run          # prints the batch, sends nothing
+   token-usage --dry-run          # prints what would be sent, sends nothing
    token-usage --since-days 300   # one-off backfill of all local history
    ```
 4. **Confirm the timer** is enabled (`TokenUsageCcusageShip` is `Ready`, or
    `brew services list` shows it started). It re-ships the rolling
-   `CCUSAGE_SINCE_DAYS` window hourly, so an offline machine backfills on
-   reconnect.
+   `CCUSAGE_SINCE_DAYS` window hourly against what Langfuse holds, so an
+   offline machine backfills on reconnect.
 
 Cost/accounting is entirely Langfuse-side — the shim only ships raw token
-counts. See `docs/cost-and-tokens.md`. Note: re-importing cannot *remove* a tag
-(Langfuse merges tags on re-ingest); changing the data model needs a deep wipe
-of Langfuse first, not just a re-import.
+counts. See `docs/cost-and-tokens.md`. Langfuse v4 never updates a stored
+record: re-sending an id adds a second row that every sum counts. The shim
+therefore ships only the difference against what Langfuse holds, and changing
+what is already stored (tags, usage keys) means `token-usage --reship`, which
+deletes and re-sends.
+
+Langfuse upgrades: run `token-usage --self-test` afterwards. The OTel attribute
+names the shim sends are Langfuse's to change, and a renamed one is dropped
+silently.
 
 ## What lives here vs. what does NOT
 
@@ -89,8 +95,10 @@ and version bumps; everything else goes through review.
 
 The shim has `pytest` coverage in `shim/test_ccusage_ship.py` (run with the
 install's venv python, or any Python with `requests`), wired into CI via
-`.github/workflows/test.yml`. It guards the Langfuse batch format —
-`usageDetails`/no-`costDetails`, ids, native fields, and `_project_label`. The
+`.github/workflows/test.yml`. It guards the span attributes —
+`usageDetails`/no cost, ids, native fields, `_project_label` — and the
+comparison with what Langfuse holds (only the difference ships, legacy and
+duplicate rows count once). The
 installers have no automated tests yet; validate those manually on each target
 OS before merging.
 
diff --git a/README.md b/README.md
index 3b2613c..16e9eac 100644
--- a/README.md
+++ b/README.md
@@ -42,8 +42,9 @@ CCUSAGE_SOURCES=claude,codex,openclaw
 Check it, then backfill history if you want:
 
 ```bash
-token-usage --dry-run            # print the batch, don't send
-token-usage --since-days 300     # one-off 300-day backfill
+token-usage --dry-run            # print what would be sent, change nothing
+token-usage --since-days 300     # one-off 300-day backfill (ships only what is missing)
+token-usage --self-test          # round-trip a canary; run after a Langfuse upgrade
 ```
 
 ## Docs
@@ -51,7 +52,7 @@ token-usage --since-days 300     # one-off 300-day backfill
 - **[Setup & scheduling](docs/setup.md)** — per-platform install, the `.env`,
   the timer, backfills, and the Windows + WSL2 two-install pattern.
 - **[Cost & tokens](docs/cost-and-tokens.md)** — how Langfuse computes cost,
-  cache-token pricing, per-source model naming, idempotency.
+  cache-token pricing, per-source model naming, why nothing is sent twice.
 - **[Design & rationale](docs/design.md)** — architecture, data model, why
   Langfuse, repo layout.
 
diff --git a/docs/cost-and-tokens.md b/docs/cost-and-tokens.md
index 293a84b..e385305 100644
--- a/docs/cost-and-tokens.md
+++ b/docs/cost-and-tokens.md
@@ -29,28 +29,55 @@ What that means for the numbers on the dashboard:
 By default the shim ships at **session** granularity. For each ccusage session
 it emits:
 
-- **one trace** — id `ccusage-<host>-<source>-sess-<sessionId>`, mapped onto
+- **one trace** — its OTel trace id is derived from the key
+  `ccusage-<host>-<source>-sess-<sessionId>`, and it is mapped onto
   Langfuse's first-class fields: `userId` = `<host>`, `sessionId` =
   `<sessionId>`, name = `ccusage:<source>`. The only tag is
   `project:<basename>` — a machine-independent label, so the same project
   unifies across machines; the full path stays in `metadata`.
-- **one generation per model** — id `<trace-id>-gen-<model>`, carrying that
-  model's token counts in Langfuse v3 **`usageDetails`**.
+- **generations per model**, carrying that model's token counts in
+  **`usageDetails`**. On Langfuse v4 user, session, trace name, tags and
+  metadata are set on every generation, not only on the trace: v4 queries
+  observations directly.
 
 `<host>` is `TOKEN_USAGE_HOSTNAME` (or `socket.gethostname()`), `<source>` is a
 ccusage source (claude, codex, …), `<model>` is the real model name. Set
 `CCUSAGE_GRANULARITY=daily` for one trace per calendar day instead
 (`ccusage-<host>-<source>-<date>`, no sessionId/project).
 
-Because the ids are **deterministic** (no timestamp), Langfuse **upserts** on
-re-send: the hourly timer re-shipping the same sessions never duplicates, it
-just refreshes the same records.
-
-> Re-tagging caveat: Langfuse is event-sourced (every event is a blob in its
-> MinIO store) and **merges** trace tags across re-ingests of the same id.
-> Re-importing therefore cannot *remove* an old tag — changing the tag scheme
-> needs a deep wipe (empty the MinIO bucket + truncate ClickHouse) first. This
-> only bites when you change the data model, never during normal imports.
+### Nothing is ever sent twice
+
+Langfuse v4 stores observations append-only. A record re-sent with the same id
+is not an update but a second row, and every sum counts both — so the v3-era
+upsert (re-sending each session's running total every hour) would double the
+numbers. Each run instead asks Langfuse what it holds for this host
+(Observations API v2), compares that with what ccusage reports now, and ships
+only the difference per session and model as one more generation in the same
+trace, dated from where the last one ended. A session used over three days is
+therefore several generations whose tokens add up to ccusage's totals.
+
+Langfuse is the only state. A wider window, a reinstall, or a second machine
+backfilling never duplicates: whatever Langfuse already holds is subtracted
+first. A per-user lock keeps two runs on one machine from shipping the same gap.
+
+What cannot be expressed as an addition — Langfuse holding more than ccusage
+reports, or data shipped with a wrong usage key or price — needs `--reship`: it
+deletes the traces of every session in the window that ccusage still has, waits
+until Langfuse confirms the deletion, and ships those sessions in full.
+Sessions no longer in the local logs are never deleted.
+
+### Traces from the pre-v4 shim
+
+Earlier versions wrote through the legacy ingestion API, under readable trace
+ids (`ccusage-…`). Langfuse's dual write copies those into the v4 tables
+incompletely (most rows lose their user, session and name), so the comparison
+ignores them. Instead, every run first moves its host's legacy traces over:
+reads them from the v3 API, ships what the v4 data does not hold yet as OTel
+generations, waits until Langfuse returns them, then deletes the legacy traces.
+This needs the v3 API, which exists only while the server runs the `dual` (or
+`legacy`) write mode — so every machine must have run this version once before
+the server is switched to `events_only`. A machine that no longer runs
+token-usage is moved with `token-usage --migrate-host <host>` from any machine.
 
 ## Cost is computed by Langfuse, not ccusage
 
@@ -72,8 +99,8 @@ Why let Langfuse price instead of forwarding ccusage's cost:
 
 Trade-off to be aware of: a price that is **missing at ingestion** yields `0`,
 and adding it later does **not** retroactively recompute stored observations —
-re-ship those days (idempotent) to apply the new price. The rolling hourly
-window self-heals recent days.
+re-ship those sessions with `token-usage --reship --since …` to apply the new
+price.
 
 ## Token caching is input-side
 
@@ -146,5 +173,6 @@ is genuinely distinct, not duplicated — provided WSL2's ccusage reads its own
 `CCUSAGE_SINCE_DAYS` controls how many days back each run ships (default 14).
 For a one-off backfill use the flag: `token-usage --since-days 300` (or
 `--since 2026-01-01`). ccusage only has whatever history is in the machine's
-local logs, so a wide window just ships everything available; missing days
-simply ship `0`. Re-running is safe (idempotent, see above).
+local logs, so a wide window just ships everything available that Langfuse
+does not hold yet. Re-running is safe: only the difference is ever shipped (see
+above).
diff --git a/docs/design.md b/docs/design.md
index 5f2428b..dc1cb41 100644
--- a/docs/design.md
+++ b/docs/design.md
@@ -7,15 +7,16 @@
 [PC B — WSL2]        ccusage daily        ┌─────────────────────────┐
 [PC C — Ubuntu]      --json --since=…     │  Langfuse               │
        │                                  │  (HelmRelease in        │
-       │  HTTPS POST                      │   flux-home repo)       │
-       │  /api/public/ingestion           │                         │
+       │  OTLP/HTTP JSON                  │   flux-home repo)       │
+       │  /api/public/otel/v1/traces      │                         │
        └──────────►  langfuse.lwa.dk ────► │  Postgres + ClickHouse  │
                      (or langfuse.factus.dk) │  + MinIO + Redis      │
                                           └─────────────────────────┘
 ```
 
-Each machine runs `ccusage` locally to read its own AI-tool session logs and
-POSTs the aggregated daily numbers to Langfuse. Nothing leaves the machine
+Each machine runs `ccusage` locally to read its own AI-tool session logs, asks
+Langfuse (Observations API v2) what it already holds for the machine, and
+sends the difference as OpenTelemetry spans. Nothing leaves the machine
 except the daily token/cost aggregates.
 
 ## Data model
@@ -29,11 +30,13 @@ per-request data). By default the shim maps each ccusage **session** to:
   session (Sessions view), `name` = `ccusage:<source>`. The only tag is the
   project (a machine-independent basename, so the same project unifies across
   machines); the full project path stays in metadata.
-- **one generation per model**, carrying token counts in Langfuse v3
-  `usageDetails` (input / output / cache-creation / cache-read).
+- **generations per model**, carrying token counts in `usageDetails`
+  (input / output / cache-creation / cache-read). Each run adds one for
+  whatever the session gained since the last.
 
 Cost is left to Langfuse to compute from those token counts × its dated model
-pricing. Ids are deterministic, so re-running upserts instead of duplicating.
+pricing. Langfuse v4 never updates a record, so nothing is re-sent: each run
+ships only what Langfuse does not hold yet.
 `CCUSAGE_GRANULARITY=daily` switches to one trace per calendar day instead. The
 full details — cache-token pricing, per-source model naming, multi-machine
 hostnames — are in [cost-and-tokens.md](cost-and-tokens.md).
@@ -57,8 +60,8 @@ half-empty observation per day per source.
 
 | Path | Purpose |
 | :--- | :--- |
-| `shim/ccusage-ship.py` | The shim. Reads `ccusage <source> daily --json` for each configured source and POSTs to Langfuse. Idempotent. |
-| `shim/test_ccusage_ship.py` | Tests guarding the Langfuse batch format (usageDetails, model naming, ids, tags). |
+| `shim/ccusage-ship.py` | The shim. Reads `ccusage <source> session --json` for each configured source and ships what Langfuse does not hold yet. |
+| `shim/test_ccusage_ship.py` | Tests guarding the span attributes (usageDetails, model naming, ids, tags) and the difference against what Langfuse holds. |
 | `shim/.env.example` | Config template. |
 | `installers/windows/install.ps1` | Clone-based Windows install (also run by the Chocolatey package): shim + Scheduled Task. |
 | `installers/ubuntu/install.sh` | Clone-based Linux/WSL2 install: shim + systemd user timer. |
diff --git a/docs/setup.md b/docs/setup.md
index d6cc32c..31f23fa 100644
--- a/docs/setup.md
+++ b/docs/setup.md
@@ -88,14 +88,16 @@ TOKEN_USAGE_HOSTNAME=my-desktop-wsl     # see "One machine, two installs" below
 Verify before scheduling:
 
 ```bash
-token-usage --dry-run                   # print the batch, don't send
+token-usage --dry-run                   # print what would be sent, change nothing
+token-usage --self-test                 # canary round trip through Langfuse
 ```
 
 ## Running & backfilling
 
-The timer ships a rolling `CCUSAGE_SINCE_DAYS` window each run (idempotent —
-re-shipping a day upserts, never duplicates). A wider window backfills gaps if
-the machine was offline; the default 14 covers a week or two of downtime.
+Each run compares a rolling `CCUSAGE_SINCE_DAYS` window with what Langfuse
+already holds and ships only the difference, so nothing is ever sent twice. A
+wider window backfills gaps if the machine was offline; the default 14 covers a
+week or two of downtime.
 
 For a one-off historical backfill:
 
@@ -105,7 +107,16 @@ token-usage --since 2026-01-01          # from an exact date
 ```
 
 ccusage only has whatever history is in the machine's local logs, so a wide
-window just ships everything available; days with no data ship nothing.
+window just ships everything available that Langfuse does not hold yet.
+
+To correct data already in Langfuse (a pricing or usage-key fix), delete and
+re-send the window's sessions:
+
+```bash
+token-usage --reship --since 2026-06-01
+```
+
+Only sessions still in the local logs are deleted and re-sent.
 
 ## One machine, two installs (Windows + WSL2)
 
diff --git a/packaging/homebrew/token-usage.rb b/packaging/homebrew/token-usage.rb
index d38c865..420343b 100644
--- a/packaging/homebrew/token-usage.rb
+++ b/packaging/homebrew/token-usage.rb
@@ -90,6 +90,7 @@ class TokenUsage < Formula
 
       Run manually / one-off backfill from anywhere:
            token-usage --dry-run                 # print, don't send
+           token-usage --self-test               # canary round trip
            token-usage --since-days 300          # backfill 300 days
            token-usage --since 2026-01-01        # backfill from an exact date
 
diff --git a/shim/.env.example b/shim/.env.example
index 99507cf..0914baf 100644
--- a/shim/.env.example
+++ b/shim/.env.example
@@ -11,9 +11,9 @@ LANGFUSE_SECRET_KEY=sk-lf-REPLACE-ME
 CCUSAGE_SOURCES=claude,codex,openclaw,pi,copilot,gemini
 
 # --- Optional ---
-# How many days back each scheduled run (re-)ships. Upserts in Langfuse, so a
-# wider window just backfills gaps without duplicating — bump it if the machine
-# is sometimes offline for a while. Default is 14.
+# How many days back each scheduled run compares with Langfuse. Only what
+# Langfuse does not hold yet is shipped, so a wider window just backfills gaps
+# — bump it if the machine is sometimes offline for a while. Default is 14.
 CCUSAGE_SINCE_DAYS=14
 
 # Trace granularity: "session" (default) groups by ccusage session, so you can
@@ -31,6 +31,6 @@ CCUSAGE_SINCE_DAYS=14
 # URL per machine so you know which one went quiet.
 # HEARTBEAT_URL=https://hc.example.com/ping/REPLACE-ME
 
-# If set to "1", print the batch instead of POSTing. Use for first-time
+# If set to "1", print what would be sent instead of sending. Use for first-time
 # validation, then unset.
 # TOKEN_USAGE_DRY_RUN=1
diff --git a/shim/ccusage-ship.py b/shim/ccusage-ship.py
index c2b0092..f8d5bfd 100644
--- a/shim/ccusage-ship.py
+++ b/shim/ccusage-ship.py
@@ -1,9 +1,25 @@
-"""Ship ccusage usage to a self-hosted Langfuse instance.
+"""Ship ccusage usage to a self-hosted Langfuse v4 instance.
 
 Reads `ccusage <source> <granularity> --json --since=<since>` for each
-configured source, then upserts one Langfuse trace per session (default) — or
-per day — and one generation observation per model. Re-runs are idempotent
-because Langfuse's ingestion API treats `id` as the stable upsert key.
+configured source and sends one Langfuse trace per session (default) — or per
+day — over OpenTelemetry (OTLP/HTTP JSON, `x-langfuse-ingestion-version: 4`).
+
+Langfuse v4 stores observations append-only: a record re-sent with the same id
+is NOT an update, it is a second row, and every sum counts both. So nothing is
+ever re-sent. Each run asks Langfuse what it already holds for this host
+(Observations API v2), compares it with what ccusage reports now, and ships
+only the difference — per session (or day) and model — as a new generation.
+A session that keeps growing gets one more generation per run in the same
+trace; the totals add up to ccusage's. Langfuse is the only state, so a wider
+window (`--since-days 300`) backfills what is missing without duplicating, on
+any machine, after any reinstall.
+
+`--reship` is for correcting data already in Langfuse (a changed usage key, a
+price that needs the token counts re-sent): it deletes the traces of every
+session in the window that ccusage still has, waits until Langfuse confirms
+they are gone, and then ships those sessions in full. Sessions ccusage no
+longer has on disk are never deleted, so history older than the local logs
+survives.
 
 Configuration comes from environment variables. They can be `export`ed by the
 shell/cron/systemd unit, or written to a `.env` that this script picks up via
@@ -15,11 +31,16 @@ The config-dir copy (1) is the durable one: it works from any cwd and survives
 a `brew upgrade`, which wipes the copy shipped next to the script.
 
 CLI flags (all optional; without them the env-var defaults apply):
-    --since-days N        (re-)ship the last N days; overrides CCUSAGE_SINCE_DAYS
-    --since YYYY-MM-DD     (re-)ship since an exact date
+    --since-days N        ship what is missing from the last N days;
+                          overrides CCUSAGE_SINCE_DAYS
+    --since YYYY-MM-DD     ship what is missing since an exact date
     --granularity G       "session" (default) or "daily"; overrides
                           CCUSAGE_GRANULARITY
-    --dry-run             print the batch instead of POSTing
+    --reship              delete and re-send the window's sessions in full
+    --dry-run             print what would be sent/deleted, change nothing
+    --self-test           send a canary trace, read it back, check every
+                          field mapped, delete it (run after a Langfuse
+                          upgrade: the OTel attribute names are Langfuse's)
 e.g. a one-off backfill from anywhere:  token-usage --since-days 300
 
 Env vars:
@@ -28,10 +49,9 @@ Env vars:
     LANGFUSE_SECRET_KEY    sk-lf-...                     (required)
     CCUSAGE_SOURCES        comma-separated list, e.g.
                            "claude,codex,openclaw,copilot,gemini" (required)
-    CCUSAGE_SINCE_DAYS     how many days of history to (re-)ship per run.
-                           Default 14 — wide enough that a machine offline for
-                           a week or two backfills the gap on its next run,
-                           without ballooning request volume (upserts dedupe).
+    CCUSAGE_SINCE_DAYS     how many days back each run compares. Default 14 —
+                           wide enough that a machine offline for a week or
+                           two backfills the gap on its next run.
     CCUSAGE_GRANULARITY    "session" (default) or "daily". Session groups one
                            trace per ccusage session (tagged with its project);
                            daily groups one trace per calendar day.
@@ -43,19 +63,18 @@ Env vars:
                            timer never fired, ccusage broke, Langfuse
                            unreachable — trips the monitor's alert. Use one
                            URL per machine; the ping never fails the run.
-    TOKEN_USAGE_DRY_RUN    if set to "1", print what would be POSTed
-                           instead of sending. Useful for first-time
-                           validation.
+    TOKEN_USAGE_DRY_RUN    if set to "1", same as --dry-run.
 
 Exit codes:
-    0  success (all source/day combinations ingested or already up to date)
-    1  configuration error (missing env vars, etc.)
+    0  success (every source is up to date in Langfuse)
+    1  configuration error (missing env vars, another run holds the lock)
     2  one or more sources failed; check the log
 """
 from __future__ import annotations
 
 import argparse
 import functools
+import hashlib
 import json
 import os
 import re
@@ -66,13 +85,32 @@ import sys
 import time
 from datetime import datetime, timedelta, timezone
 from pathlib import Path
-from typing import Any
+from typing import Any, Iterator
 
 import requests
 
+__version__ = "0.2.0"
+
 REQUIRED_ENV = ("LANGFUSE_HOST", "LANGFUSE_PUBLIC_KEY", "LANGFUSE_SECRET_KEY",
                 "CCUSAGE_SOURCES")
 
+OTLP_PATH = "/api/public/otel/v1/traces"
+OBSERVATIONS_PATH = "/api/public/v2/observations"
+TRACES_PATH = "/api/public/traces"
+# Without this header Langfuse v4 routes OTel spans through its staging
+# pipeline, which delays them by up to 15 minutes. With it they are visible in
+# seconds — which the next run's comparison depends on.
+INGESTION_HEADERS = {"x-langfuse-ingestion-version": "4"}
+
+# The four token counts compared and shipped. ccusage's names on the left.
+TOKEN_FIELDS = ("inputTokens", "outputTokens", "cacheCreationTokens",
+                "cacheReadTokens")
+
+# How long --reship waits for Langfuse's asynchronous trace deletion before it
+# gives up on a source (shipping into a trace still being deleted would let
+# the deletion take the new data with it).
+DELETE_TIMEOUT_S = 600
+
 
 def _config_dir() -> Path:
     """Durable per-user config dir for token-usage (XDG-aware)."""
@@ -81,6 +119,15 @@ def _config_dir() -> Path:
     return base / "token-usage"
 
 
+def _state_dir() -> Path:
+    """Per-user state dir: where the run lock lives."""
+    if sys.platform == "win32" and os.environ.get("LOCALAPPDATA"):
+        return Path(os.environ["LOCALAPPDATA"]) / "token-usage"
+    xdg = os.environ.get("XDG_STATE_HOME")
+    base = Path(xdg) if xdg else Path.home() / ".local" / "state"
+    return base / "token-usage"
+
+
 def _load_dotenv_best_effort() -> None:
     """Load the first `.env` found, searching (in order) the durable per-user
     config dir, then next to this script, then the current directory.
@@ -196,11 +243,8 @@ def _cache_read_key(model: str) -> str:
         wire name) and `input_cache_read`.
       * OpenAI entries price only `input_cache_read` / `input_cached_tokens`.
 
-    Sending Anthropic's name for every source therefore left cache reads
-    unpriced on the OpenAI models — and for codex sessions the cache-read
-    bucket is the overwhelming majority of the tokens, so the reported cost was
-    a small fraction of the real one. Emit exactly one key, chosen by model
-    family, so the totals stay correct (Langfuse sums usageDetails).
+    Emit exactly one key, chosen by model family, so the totals stay correct
+    (Langfuse sums usageDetails).
     """
     head = model.split("/")[-1].lower()
     if head.startswith("claude") or head.startswith("anthropic."):
@@ -210,213 +254,602 @@ def _cache_read_key(model: str) -> str:
 
 def _usage_details(model: str, bd: dict[str, Any]) -> dict[str, int]:
     """Token counts for one model's generation, keyed the way Langfuse's price
-    table for that provider expects."""
-    return {
+    table for that provider expects. Zero counts are left out: Langfuse treats
+    a missing key as zero, and a delta generation usually moves one or two."""
+    details = {
         "input": int(bd.get("inputTokens", 0)),
         "output": int(bd.get("outputTokens", 0)),
         # Anthropic charges a premium for cache writes; OpenAI does not price
-        # them at all, and ccusage reports 0 there, so this key is harmless on
-        # non-Anthropic models.
+        # them at all, and ccusage reports 0 there.
         "cache_creation_input_tokens": int(bd.get("cacheCreationTokens", 0)),
         _cache_read_key(model): int(bd.get("cacheReadTokens", 0)),
     }
+    return {k: v for k, v in details.items() if v}
+
+
+def _tokens_from_usage_details(details: dict[str, Any]) -> dict[str, int]:
+    """Inverse of _usage_details, for what Langfuse already holds. Both
+    cache-read keys count: data shipped before the per-provider key was
+    introduced carries Anthropic's name for every model."""
+    def n(key: str) -> int:
+        try:
+            return int(details.get(key) or 0)
+        except (TypeError, ValueError):
+            return 0
+    return {
+        "inputTokens": n("input"),
+        "outputTokens": n("output"),
+        "cacheCreationTokens": n("cache_creation_input_tokens"),
+        "cacheReadTokens": n("cache_read_input_tokens") + n("input_cache_read"),
+    }
+
+
+# --- ccusage rows -> units ---------------------------------------------------
 
+_ROLLOUT_TS = re.compile(r"rollout-(\d{4}-\d{2}-\d{2})T(\d{2})-(\d{2})-(\d{2})")
 
-def _build_batch(rows: list[dict[str, Any]], host: str, source: str,
-                 granularity: str = "session") -> list[dict[str, Any]]:
-    """Map ccusage rows to a Langfuse ingestion batch.
 
-    granularity is "session" (default) or "daily":
-      * session — one trace per ccusage sessionId, timestamped at the session's
-        first activity and tagged with its project, so you can see which
-        session / project drove the spend.
-      * daily — one trace per calendar day.
+def _session_start(row: dict[str, Any]) -> str | None:
+    """A session's first activity. codex reports none; its session id embeds
+    the rollout file's creation time ("…/rollout-2026-05-28T19-05-55-…"),
+    which is when the session began."""
+    if row.get("firstActivity"):
+        return row["firstActivity"]
+    m = _ROLLOUT_TS.search(str(row.get("sessionId") or row.get("sessionFile")
+                               or ""))
+    if m:
+        return f"{m.group(1)}T{m.group(2)}:{m.group(3)}:{m.group(4)}Z"
+    return row.get("lastActivity")
 
-    Either way each trace gets one generation-create event per model, carrying
-    token counts in Langfuse v3 `usageDetails` (incl. cache tokens); cost is
-    left to Langfuse to compute from its dated model pricing.
+
+def _model_breakdowns(row: dict[str, Any], source: str) -> list[dict[str, Any]]:
+    """Per-model token counts for one row.
 
     ccusage reports per-model breakdowns when `modelBreakdowns` is present
-    (claude). When it isn't, the model name still lives elsewhere: codex puts
-    it in a `models` dict (e.g. {"gpt-5.5": {...}}). We use that real model
-    name so Langfuse can price the generation; only if no model name is found
-    anywhere do we fall back to the source name.
-    """
-    events: list[dict[str, Any]] = []
-    now_iso = datetime.now(timezone.utc).isoformat()
+    (claude, pi). When it isn't, the model name still lives elsewhere: claude
+    uses `modelsUsed` (a list), codex a `models` dict keyed by model name
+    (e.g. {"gpt-5.5": {...}}). The real name is what lets Langfuse price the
+    generation; the source name is only the last resort."""
+    breakdowns = row.get("modelBreakdowns")
+    if breakdowns:
+        return breakdowns
+    models = row.get("models")
+    if isinstance(models, dict) and models:
+        return [{"modelName": name, **(counts or {})}
+                for name, counts in models.items()]
+    model_name = (row.get("modelsUsed") or [source])[0]
+    return [{"modelName": model_name,
+             **{f: row.get(f, 0) for f in TOKEN_FIELDS}}]
+
+
+def _units(rows: list[dict[str, Any]], host: str, source: str,
+           granularity: str) -> list[dict[str, Any]]:
+    """Normalize ccusage rows into units: one trace each (a session or a day),
+    with the cumulative token counts per model ccusage reports for it now."""
+    units: list[dict[str, Any]] = []
     for row in rows:
-        session_id: str | None = None
         if granularity == "daily":
             date = row.get("date")
             if not date:
                 continue
-            trace_id = f"ccusage-{host}-{source}-{date}"
-            trace_ts = start = f"{date}T00:00:00Z"
-            end = f"{date}T23:59:59Z"
+            key = ("daily", date)
+            trace_key = f"ccusage-{host}-{source}-{date}"
+            start, end = f"{date}T00:00:00Z", f"{date}T23:59:59Z"
             metadata = {"host": host, "source": source, "date": date}
-            tags: list[str] = []
-        else:  # session
+            session_id, tags = None, []
+        else:
             sid = row.get("sessionId")
-            if not sid:
+            start = _session_start(row)
+            if not sid or not start:
                 continue
-            session_id = sid
-            trace_id = f"ccusage-{host}-{source}-sess-{sid}"
-            start = row.get("firstActivity") or now_iso
+            key = ("session", sid)
+            trace_key = f"ccusage-{host}-{source}-sess-{sid}"
             end = row.get("lastActivity") or start
-            trace_ts = start
             project = row.get("projectPath")
             label = _project_label(project)
-            metadata = {"host": host, "source": source, "sessionId": sid,
-                        "project": project,
-                        "firstActivity": start, "lastActivity": end}
+            metadata = {"host": host, "source": source, "sessionId": sid}
+            if project:
+                metadata["project"] = project
+            session_id = sid
             # host -> userId, source -> trace name, so the ONLY tag is the
-            # project (a machine-independent label). Keeps the tag picker clean.
+            # project (a machine-independent label).
             tags = [f"project:{label}"] if label else []
-
-        # Map our dimensions onto Langfuse's first-class fields: host -> userId
-        # (Users view), source -> name, session -> sessionId (Sessions view).
-        trace_body: dict[str, Any] = {
-            "id": trace_id,
-            "name": f"ccusage:{source}",
-            "timestamp": trace_ts,
-            "userId": host,
-            "metadata": metadata,
-            "tags": tags,
-        }
-        if session_id:
-            trace_body["sessionId"] = session_id
-        events.append({
-            "id": f"{trace_id}-trace-{int(time.time() * 1000)}",
-            "type": "trace-create",
-            "timestamp": now_iso,
-            "body": trace_body,
+        models: dict[str, dict[str, int]] = {}
+        for bd in _model_breakdowns(row, source):
+            model = bd.get("modelName") or "unknown"
+            counts = models.setdefault(model, dict.fromkeys(TOKEN_FIELDS, 0))
+            for f in TOKEN_FIELDS:
+                counts[f] += int(bd.get(f) or 0)
+        units.append({
+            "source": source, "key": key, "trace_key": trace_key,
+            "trace_id": _hex_id(trace_key, 32),
+            "start": start, "end": end, "session_id": session_id,
+            "tags": tags, "metadata": metadata, "models": models,
         })
+    return units
 
-        breakdowns = row.get("modelBreakdowns") or []
-        if not breakdowns:
-            # Sources without modelBreakdowns (e.g. codex) still name their
-            # model elsewhere: claude uses `modelsUsed` (a list), codex uses
-            # `models` (a dict keyed by model name, e.g. {"gpt-5.5": {...}}).
-            # Prefer the real model name so Langfuse can price it (a generic
-            # "codex" label matches no model definition -> cost 0); fall back
-            # to the source name only if neither is present.
-            model_name = (
-                row.get("modelsUsed")
-                or list(row.get("models") or {})
-                or [source]
-            )[0]
-            breakdowns = [{
-                "modelName": model_name,
-                "inputTokens": row.get("inputTokens", 0),
-                "outputTokens": row.get("outputTokens", 0),
-                "cacheCreationTokens": row.get("cacheCreationTokens", 0),
-                "cacheReadTokens": row.get("cacheReadTokens", 0),
-            }]
-
-        for bd in breakdowns:
-            model = bd.get("modelName") or "unknown"
-            gen_id = f"{trace_id}-gen-{model}"
-            events.append({
-                "id": f"{gen_id}-evt-{int(time.time() * 1000)}",
-                "type": "generation-create",
-                "timestamp": now_iso,
-                "body": {
-                    "id": gen_id,
-                    "traceId": trace_id,
-                    "name": f"{source}:{model}",
-                    "model": model,
-                    "startTime": start,
-                    "endTime": end,
-                    # usageDetails (Langfuse v3) makes every token type
-                    # first-class: cache tokens count toward the totals and
-                    # show up in "Usage by type", instead of being buried in
-                    # metadata where Langfuse ignores them. Langfuse sums these
-                    # for the trace's total tokens. The cache_read bucket
-                    # dwarfs input/output, so this is the difference between
-                    # the dashboard undercounting by ~100x and being accurate.
-                    #
-                    # The cache-read key is provider-specific — see
-                    # _cache_read_key.
-                    "usageDetails": _usage_details(model, bd),
-                    # No costDetails: Langfuse computes cost itself from these
-                    # token counts x its dated model prices (historically
-                    # correct), and leaves self-hosted models with no price
-                    # definition at 0 instead of a bogus number.
-                },
+
+# --- what Langfuse already holds --------------------------------------------
+
+def _unit_key_of(obs: dict[str, Any]) -> tuple[str, str] | None:
+    md = obs.get("metadata") or {}
+    if md.get("sessionId") or obs.get("sessionId"):
+        return ("session", md.get("sessionId") or obs["sessionId"])
+    if md.get("date"):
+        return ("daily", md["date"])
+    return None
+
+
+def _source_of(obs: dict[str, Any]) -> str | None:
+    md = obs.get("metadata") or {}
+    if md.get("source"):
+        return md["source"]
+    name = obs.get("traceName") or ""
+    return name.split(":", 1)[1] if name.startswith("ccusage:") else None
+
+
+def _iter_observations(host_url: str, auth: tuple[str, str], host: str,
+                       from_start: str) -> Iterator[dict[str, Any]]:
+    """Every generation Langfuse holds for this host from `from_start` on,
+    following the v2 cursor."""
+    params: dict[str, Any] = {
+        "userId": host, "type": "GENERATION", "fromStartTime": from_start,
+        "fields": "core,basic,usage,model,metadata,trace_context",
+        "limit": 1000,
+    }
+    while True:
+        resp = _request("GET", f"{host_url}{OBSERVATIONS_PATH}", auth,
+                        params=params)
+        payload = resp.json()
+        yield from payload.get("data") or []
+        cursor = (payload.get("meta") or {}).get("cursor")
+        if not cursor:
+            return
+        params["cursor"] = cursor
+
+
+def _shipped(observations: Iterator[dict[str, Any]]) -> dict[str, Any]:
+    """Fold Langfuse's generations into what has been shipped per
+    (source, unit, model): token totals, the latest end time, and the trace ids
+    holding them.
+
+    Rows sharing an id are one observation, counted once — the data the
+    pre-v4 shim re-sent hourly under the same id shows up that way until it is
+    cleaned up, and so does a POST retried after a timeout. The newest copy
+    (the largest totals; ccusage counts only grow) wins."""
+    by_id: dict[str, dict[str, Any]] = {}
+    for obs in observations:
+        oid = obs.get("id")
+        # Legacy traces are not counted: Langfuse's dual write copies them
+        # into v4 incompletely, and _migrate_legacy moves them over whole.
+        if not oid or _is_legacy(obs.get("traceId")):
+            continue
+        prev = by_id.get(oid)
+        if prev is None or (_total(obs) >= _total(prev)):
+            by_id[oid] = obs
+    shipped: dict[tuple[str, tuple[str, str], str], dict[str, Any]] = {}
+    for obs in by_id.values():
+        source, key = _source_of(obs), _unit_key_of(obs)
+        if not source or not key:
+            continue
+        entry = shipped.setdefault(
+            (source, key, obs.get("model") or "unknown"),
+            {"tokens": dict.fromkeys(TOKEN_FIELDS, 0), "end": None,
+             "trace_ids": set()})
+        for f, v in _tokens_from_usage_details(
+                obs.get("usageDetails") or {}).items():
+            entry["tokens"][f] += v
+        end = obs.get("endTime") or obs.get("startTime")
+        if end and (entry["end"] is None or _ts(end) > _ts(entry["end"])):
+            entry["end"] = end
+        if obs.get("traceId"):
+            entry["trace_ids"].add(obs["traceId"])
+    return shipped
+
+
+def _is_legacy(trace_id: str | None) -> bool:
+    """Traces the pre-v4 shim wrote through the legacy ingestion API carry
+    their readable key as id; OTel trace ids are 32 hex digits."""
+    return bool(trace_id) and trace_id.startswith("ccusage-")
+
+
+def _total(obs: dict[str, Any]) -> int:
+    return sum(_tokens_from_usage_details(obs.get("usageDetails") or {})
+               .values())
+
+
+# --- the difference -> OTel spans --------------------------------------------
+
+def _plan(units: list[dict[str, Any]],
+          shipped: dict[tuple[str, tuple[str, str], str], dict[str, Any]],
+          ) -> tuple[list[dict[str, Any]], list[str]]:
+    """The generations to ship: per unit and model, what ccusage reports beyond
+    what Langfuse holds. Returns (spans, warnings).
+
+    A count below what was shipped (ccusage re-attributed tokens between
+    models, or a log was rewritten) cannot be taken back without deleting the
+    trace; it is reported, and that field ships nothing until ccusage catches
+    up. `--reship` is the way to correct it."""
+    spans: list[dict[str, Any]] = []
+    warnings: list[str] = []
+    for unit in units:
+        for model, now in unit["models"].items():
+            prev = shipped.get((unit["source"], unit["key"], model))
+            before = prev["tokens"] if prev else dict.fromkeys(TOKEN_FIELDS, 0)
+            delta = {f: now[f] - before[f] for f in TOKEN_FIELDS}
+            if any(v < 0 for v in delta.values()):
+                warnings.append(
+                    f"{unit['trace_key']} {model}: Langfuse holds more than "
+                    f"ccusage reports ({', '.join(f'{f} {v}' for f, v in delta.items() if v < 0)}); "
+                    "run with --reship to correct it")
+                delta = {f: max(v, 0) for f, v in delta.items()}
+            if not any(delta.values()):
+                continue
+            # The new tokens were used after what was shipped last; dating the
+            # generation from there puts its cost on the right day.
+            start = unit["start"]
+            if prev and prev["end"] and _ts(prev["end"]) > _ts(start):
+                start = prev["end"]
+            if _ts(start) > _ts(unit["end"]):
+                start = unit["end"]
+            spans.append({
+                "unit": unit, "model": model, "start": start,
+                "end": unit["end"], "usage": _usage_details(model, delta),
+                # Deterministic per target state: a POST retried after a
+                # timeout re-sends the same id, which _shipped counts once and
+                # ClickHouse eventually merges.
+                "span_id": _hex_id(
+                    f"{unit['trace_key']}|{model}|"
+                    + ",".join(str(now[f]) for f in TOKEN_FIELDS), 16),
             })
-    return events
+    return spans, warnings
 
 
-def _ship(host_url: str, pk: str, sk: str,
-          batch: list[dict[str, Any]]) -> None:
-    if not batch:
-        return
-    if os.environ.get("TOKEN_USAGE_DRY_RUN") == "1":
-        print(json.dumps({"batch": batch}, indent=2))
-        return
-    # Post in chunks so a source with many sessions stays well under Langfuse's
-    # request-size limit; each chunk is an independent ingestion request, and
-    # the deterministic ids mean a retried/overlapping chunk just upserts.
-    for i in range(0, len(batch), 100):
-        chunk = batch[i:i + 100]
-        # Retry transient network failures (the in-cluster gateway occasionally
-        # resets the connection mid-request); deterministic ids make a retried
-        # chunk a safe upsert. Give up after a few tries and let the caller mark
-        # the source failed — the next scheduled run backfills it.
-        resp = None
-        for attempt in range(4):
-            try:
-                resp = requests.post(
-                    f"{host_url}/api/public/ingestion",
-                    auth=(pk, sk),
-                    json={"batch": chunk},
-                    timeout=30,
-                )
-                break
-            except requests.RequestException:
-                if attempt == 3:
-                    raise
-                time.sleep(2 * (attempt + 1))
-        if resp.status_code >= 400:
-            sys.stderr.write(
-                f"[ccusage-ship] Langfuse rejected batch: "
-                f"HTTP {resp.status_code} {resp.text[:500]}\n")
-            resp.raise_for_status()
-        # 207 multi-status: the request succeeded but some events may have been
-        # rejected. Surface that instead of silently undercounting.
+def _hex_id(key: str, length: int) -> str:
+    return hashlib.sha256(key.encode()).hexdigest()[:length]
+
+
+def _ts(iso: str) -> datetime:
+    return datetime.fromisoformat(iso.replace("Z", "+00:00"))
+
+
+def _nanos(iso: str) -> str:
+    return str(int(_ts(iso).timestamp() * 1_000_000) * 1000)
+
+
+def _attr(key: str, value: Any) -> dict[str, Any]:
+    if isinstance(value, list):
+        return {"key": key, "value": {"arrayValue": {
+            "values": [{"stringValue": str(v)} for v in value]}}}
+    return {"key": key, "value": {"stringValue": str(value)}}
+
+
+def _otel_span(span: dict[str, Any]) -> dict[str, Any]:
+    """One OTLP/JSON span carrying a Langfuse generation.
+
+    v4 queries observations directly, so the trace-level fields (user, session,
+    name, tags, metadata) go on every span rather than on a trace record."""
+    unit, model = span["unit"], span["model"]
+    source = unit["source"]
+    attrs = [
+        _attr("langfuse.observation.type", "generation"),
+        _attr("langfuse.observation.model.name", model),
+        # No cost_details: Langfuse computes cost from these token counts and
+        # its dated model prices, and leaves self-hosted models with no price
+        # definition at 0 instead of a bogus number.
+        _attr("langfuse.observation.usage_details", json.dumps(span["usage"])),
+        _attr("langfuse.user.id", unit["metadata"]["host"]),
+        _attr("langfuse.trace.name", f"ccusage:{source}"),
+    ]
+    if unit["session_id"]:
+        attrs.append(_attr("langfuse.session.id", unit["session_id"]))
+    if unit["tags"]:
+        attrs.append(_attr("langfuse.trace.tags", unit["tags"]))
+    for k, v in unit["metadata"].items():
+        attrs.append(_attr(f"langfuse.trace.metadata.{k}", v))
+        attrs.append(_attr(f"langfuse.observation.metadata.{k}", v))
+    return {
+        "traceId": unit["trace_id"],
+        "spanId": span["span_id"],
+        "name": f"{source}:{model}",
+        "kind": 1,  # SPAN_KIND_INTERNAL
+        "startTimeUnixNano": _nanos(span["start"]),
+        "endTimeUnixNano": _nanos(span["end"]),
+        "attributes": attrs,
+    }
+
+
+def _otlp_body(spans: list[dict[str, Any]]) -> dict[str, Any]:
+    return {"resourceSpans": [{
+        "resource": {"attributes": [_attr("service.name", "token-usage")]},
+        "scopeSpans": [{
+            "scope": {"name": "token-usage", "version": __version__},
+            "spans": [_otel_span(s) for s in spans],
+        }],
+    }]}
+
+
+# --- HTTP ---------------------------------------------------------------------
+
+def _request(method: str, url: str, auth: tuple[str, str],
+             **kwargs: Any) -> requests.Response:
+    """One Langfuse API call, retrying transient network failures (the
+    in-cluster gateway occasionally resets a connection mid-request). An HTTP
+    error status is raised, not retried."""
+    for attempt in range(4):
         try:
-            errors = (resp.json() or {}).get("errors") or []
+            resp = requests.request(method, url, auth=auth, timeout=60,
+                                    **kwargs)
+            break
+        except requests.RequestException:
+            if attempt == 3:
+                raise
+            time.sleep(2 * (attempt + 1))
+    if resp.status_code >= 400:
+        sys.stderr.write(
+            f"[ccusage-ship] {method} {url.split('/api/', 1)[-1]}: "
+            f"HTTP {resp.status_code} {resp.text[:500]}\n")
+        resp.raise_for_status()
+    return resp
+
+
+def _ship(host_url: str, auth: tuple[str, str],
+          spans: list[dict[str, Any]]) -> None:
+    # Chunked so a large backfill stays well under the request-size limit.
+    for i in range(0, len(spans), 100):
+        resp = _request("POST", f"{host_url}{OTLP_PATH}", auth,
+                        json=_otlp_body(spans[i:i + 100]),
+                        headers=INGESTION_HEADERS)
+        try:
+            partial = (resp.json() or {}).get("partialSuccess") or {}
         except ValueError:
-            errors = []
-        if errors:
-            sys.stderr.write(
-                f"[ccusage-ship] {len(errors)} event(s) rejected by Langfuse: "
-                f"{json.dumps(errors[:2])[:400]}\n")
+            partial = {}
+        if int(partial.get("rejectedSpans") or 0):
+            raise requests.HTTPError(
+                f"Langfuse rejected {partial['rejectedSpans']} span(s): "
+                f"{partial.get('errorMessage', '')[:400]}")
+
+
+def _delete_traces(host_url: str, auth: tuple[str, str], trace_ids: list[str],
+                   host: str, from_start: str) -> None:
+    """Delete traces and wait until Langfuse no longer returns them. Deletion
+    is asynchronous; shipping into a trace whose deletion has not run yet
+    would let it take the new spans with it."""
+    for i in range(0, len(trace_ids), 100):
+        _request("DELETE", f"{host_url}{TRACES_PATH}", auth,
+                 json={"traceIds": trace_ids[i:i + 100]})
+    pending = set(trace_ids)
+    deadline = time.monotonic() + DELETE_TIMEOUT_S
+    while True:
+        present = {o.get("traceId") for o in
+                   _iter_observations(host_url, auth, host, from_start)}
+        pending &= present
+        if not pending:
+            return
+        if time.monotonic() > deadline:
+            raise TimeoutError(
+                f"{len(pending)} trace(s) still present after "
+                f"{DELETE_TIMEOUT_S}s; not re-shipping them")
+        time.sleep(10)
+
+
+# --- moving the pre-v4 shim's traces over -------------------------------------
+
+def _iter_legacy(host_url: str, auth: tuple[str, str], path: str,
+                 params: dict[str, Any]) -> Iterator[dict[str, Any]]:
+    """Page through a v3 list endpoint (`page`/`totalPages`)."""
+    page = 1
+    while True:
+        resp = _request("GET", f"{host_url}{path}", auth,
+                        params={**params, "page": page, "limit": 100})
+        payload = resp.json()
+        yield from payload.get("data") or []
+        if page >= int((payload.get("meta") or {}).get("totalPages") or 0):
+            return
+        page += 1
+
+
+def _legacy_units(host_url: str, auth: tuple[str, str],
+                  host: str) -> list[dict[str, Any]]:
+    """The pre-v4 shim's traces for `host`, read from Langfuse's v3 tables
+    (complete, unlike their dual-written v4 copy) and shaped as units, so
+    _plan can ship them like ccusage rows. Each carries the legacy trace id it
+    replaces. The trace key is the legacy id itself, which is the formula
+    _units uses: a session that keeps growing lands in the same trace."""
+    gens: dict[str, list[dict[str, Any]]] = {}
+    for obs in _iter_legacy(host_url, auth, "/api/public/observations",
+                            {"userId": host, "type": "GENERATION"}):
+        if _is_legacy(obs.get("traceId")):
+            gens.setdefault(obs["traceId"], []).append(obs)
+    units: list[dict[str, Any]] = []
+    for trace in _iter_legacy(host_url, auth, TRACES_PATH, {"userId": host}):
+        tid, name = trace.get("id"), trace.get("name") or ""
+        if not _is_legacy(tid) or not name.startswith("ccusage:"):
+            continue
+        source = name.split(":", 1)[1]
+        md = trace.get("metadata") or {}
+        obs_list = gens.get(tid, [])
+        start = trace.get("timestamp")
+        ends = [o.get("endTime") or o.get("startTime") for o in obs_list]
+        end = max([e for e in ends if e], key=_ts, default=start)
+        if trace.get("sessionId"):
+            key: tuple[str, str] = ("session", trace["sessionId"])
+            metadata = {"host": host, "source": source,
+                        "sessionId": trace["sessionId"]}
+            if md.get("project"):
+                metadata["project"] = md["project"]
+        else:
+            # A daily id ends in its date: ccusage-<host>-<source>-YYYY-MM-DD
+            date = md.get("date") or tid[-10:]
+            key = ("daily", date)
+            metadata = {"host": host, "source": source, "date": date}
+        models: dict[str, dict[str, int]] = {}
+        for o in obs_list:
+            counts = models.setdefault(o.get("model") or "unknown",
+                                       dict.fromkeys(TOKEN_FIELDS, 0))
+            for f, v in _tokens_from_usage_details(
+                    o.get("usageDetails") or {}).items():
+                counts[f] += v
+        if not start or not models:
+            continue
+        if _ts(end) < _ts(start):
+            end = start
+        units.append({
+            "source": source, "key": key, "trace_key": tid,
+            "trace_id": _hex_id(tid, 32), "start": start, "end": end,
+            "session_id": trace.get("sessionId"),
+            "tags": list(trace.get("tags") or []), "metadata": metadata,
+            "models": models, "legacy_trace_id": tid,
+        })
+    return units
+
+
+def _wait_visible(host_url: str, auth: tuple[str, str], host: str,
+                  from_start: str, span_ids: set[str]) -> None:
+    deadline = time.monotonic() + 300
+    while True:
+        seen = {o.get("id") for o in
+                _iter_observations(host_url, auth, host, from_start)}
+        if span_ids <= seen:
+            return
+        if time.monotonic() > deadline:
+            raise TimeoutError(f"{len(span_ids - seen)} migrated "
+                               "generation(s) not visible after 300s")
+        time.sleep(5)
+
+
+def _migrate_legacy(host_url: str, auth: tuple[str, str], host: str,
+                    dry_run: bool) -> list[dict[str, Any]]:
+    """Move this host's pre-v4 traces onto OTel: ship what the v4 data does
+    not hold yet, wait until Langfuse returns it, then delete the legacy
+    traces. Re-runnable at any point — a run cut short ships nothing twice
+    and deletes nothing that was not re-sent first. Returns the
+    generations shipped (in a dry run: the ones that would be).
+
+    Needs Langfuse's v3 read API, which exists only while the server runs
+    the `legacy` or `dual` write mode; after the cutover to `events_only`
+    there is nothing left to move."""
+    try:
+        units = _legacy_units(host_url, auth, host)
+    except requests.HTTPError as exc:
+        code = exc.response.status_code if exc.response is not None else 0
+        if code in (400, 404, 405, 410, 501):
+            return []
+        raise
+    if not units:
+        return []
+    from_start = _window_start(units, "9999-12-31")
+    # Warnings are expected and dropped: a session that grew after the
+    # pre-v4 shim's last run holds more on OTel than its legacy snapshot.
+    spans, _ = _plan(units, _shipped(
+        _iter_observations(host_url, auth, host, from_start)))
+    doomed = sorted(u["legacy_trace_id"] for u in units)
+    if dry_run:
+        print(json.dumps({"migrate_delete_legacy_traces": doomed,
+                          **_otlp_body(spans)}, indent=2))
+        sys.stderr.write(f"[ccusage-ship] migrate: would move "
+                         f"{len(doomed)} legacy trace(s), shipping "
+                         f"{len(spans)} generation(s)\n")
+        return spans
+    if spans:
+        _ship(host_url, auth, spans)
+        _wait_visible(host_url, auth, host, from_start,
+                      {s["span_id"] for s in spans})
+    for i in range(0, len(doomed), 100):
+        _request("DELETE", f"{host_url}{TRACES_PATH}", auth,
+                 json={"traceIds": doomed[i:i + 100]})
+    sys.stderr.write(f"[ccusage-ship] migrate: moved {len(doomed)} legacy "
+                     f"trace(s) to OTel, shipped {len(spans)} "
+                     "generation(s)\n")
+    return spans
+
+
+def _as_observation(span: dict[str, Any]) -> dict[str, Any]:
+    """A planned span as the Observations API would return it, so a dry run
+    can count the migration it did not perform."""
+    unit = span["unit"]
+    return {"id": span["span_id"], "traceId": unit["trace_id"],
+            "model": span["model"], "sessionId": unit["session_id"],
+            "traceName": f"ccusage:{unit['source']}",
+            "metadata": unit["metadata"], "usageDetails": span["usage"],
+            "startTime": span["start"], "endTime": span["end"]}
+
+
+# --- run ----------------------------------------------------------------------
+
+class _Lock:
+    """One run at a time per user: two overlapping runs would both see the
+    same gap and ship it twice. A lock older than two hours is from a run
+    that died, and is taken over."""
+
+    def __init__(self, path: Path) -> None:
+        self.path = path
+        self.fd: int | None = None
+
+    def acquire(self) -> bool:
+        self.path.parent.mkdir(parents=True, exist_ok=True)
+        for _ in range(2):
+            try:
+                self.fd = os.open(self.path,
+                                  os.O_CREAT | os.O_EXCL | os.O_WRONLY)
+                os.write(self.fd, str(os.getpid()).encode())
+                return True
+            except FileExistsError:
+                try:
+                    age = time.time() - self.path.stat().st_mtime
+                except FileNotFoundError:
+                    continue
+                if age < 2 * 3600:
+                    return False
+                self.path.unlink(missing_ok=True)
+        return False
+
+    def release(self) -> None:
+        if self.fd is not None:
+            os.close(self.fd)
+            self.path.unlink(missing_ok=True)
+            self.fd = None
 
 
 def _parse_args(argv: list[str]) -> argparse.Namespace:
     p = argparse.ArgumentParser(
         prog="token-usage",
         description="Ship ccusage usage (per session by default) to a "
-                    "self-hosted Langfuse instance.")
+                    "self-hosted Langfuse v4 instance. Ships only what "
+                    "Langfuse does not hold yet.")
     window = p.add_mutually_exclusive_group()
     window.add_argument(
         "--since-days", type=int, metavar="N", default=None,
-        help="(Re-)ship the last N days. Overrides CCUSAGE_SINCE_DAYS. "
+        help="Compare the last N days. Overrides CCUSAGE_SINCE_DAYS. "
              "Handy for one-off backfills, e.g. --since-days 300.")
     window.add_argument(
         "--since", metavar="YYYY-MM-DD", default=None,
-        help="(Re-)ship since this exact date. Overrides --since-days and "
+        help="Compare since this exact date. Overrides --since-days and "
              "CCUSAGE_SINCE_DAYS.")
     p.add_argument(
         "--granularity", choices=["session", "daily"], default=None,
         help="Group traces by session (default) or by day. Overrides "
              "CCUSAGE_GRANULARITY. Session shows which session/project drove "
              "the spend; daily is one trace per calendar day.")
+    p.add_argument(
+        "--reship", action="store_true",
+        help="Delete the traces of every session in the window that ccusage "
+             "still has, then ship those sessions in full. For correcting "
+             "data already in Langfuse.")
+    p.add_argument(
+        "--migrate-host", metavar="HOST", default=None,
+        help="Only move HOST's pre-v4 traces onto OTel, then exit. Every run "
+             "does this for its own host; this is for machines that no "
+             "longer run token-usage.")
+    p.add_argument(
+        "--self-test", action="store_true",
+        help="Send a canary trace under a throwaway host, read it back, "
+             "check every field Langfuse mapped, and delete it. Run after "
+             "a Langfuse upgrade.")
     p.add_argument(
         "--dry-run", action="store_true",
-        help="Print the batch instead of POSTing (same as "
-             "TOKEN_USAGE_DRY_RUN=1).")
+        help="Print what would be shipped (and deleted) and change nothing "
+             "(same as TOKEN_USAGE_DRY_RUN=1).")
     return p.parse_args(argv)
 
 
@@ -432,13 +865,141 @@ def _ping_heartbeat(url: str) -> None:
         sys.stderr.write(f"[ccusage-ship] heartbeat ping failed: {exc}\n")
 
 
+def _self_test(langfuse: str, auth: tuple[str, str], host: str) -> int:
+    """Round-trip a canary through Langfuse and compare what comes back with
+    what was sent. The OTel attribute names are Langfuse's to change; this is
+    what notices when an upgrade stops mapping one of them."""
+    canary_host = f"token-usage-selftest-{host}"
+    sid = f"selftest-{int(time.time())}"
+    started = datetime.now(timezone.utc) - timedelta(days=2)
+    row = {"sessionId": sid, "projectPath": "-home-x-source-selftest",
+           "firstActivity": started.strftime("%Y-%m-%dT%H:%M:%SZ"),
+           "lastActivity": (started + timedelta(hours=1))
+           .strftime("%Y-%m-%dT%H:%M:%SZ"),
+           "modelBreakdowns": [{"modelName": "claude-opus-4-8",
+                                "inputTokens": 11, "outputTokens": 22,
+                                "cacheCreationTokens": 33,
+                                "cacheReadTokens": 44}]}
+    units = _units([row], canary_host, "selftest", "session")
+    spans, _ = _plan(units, {})
+    trace_id = units[0]["trace_id"]
+    from_start = _window_start(units, started.date().isoformat())
+    problems: list[str] = []
+    try:
+        _ship(langfuse, auth, spans)
+        obs: list[dict[str, Any]] = []
+        deadline = time.monotonic() + 120
+        while not obs and time.monotonic() < deadline:
+            time.sleep(3)
+            obs = [o for o in _iter_observations(langfuse, auth, canary_host,
+                                                 from_start)
+                   if o.get("traceId") == trace_id]
+        if not obs:
+            problems.append("canary not visible after 120s (is the "
+                            "x-langfuse-ingestion-version header honoured?)")
+        else:
+            o = obs[0]
+            md = o.get("metadata") or {}
+            expected = {
+                "type": (o.get("type"), "GENERATION"),
+                "model": (o.get("model"), "claude-opus-4-8"),
+                "userId": (o.get("userId"), canary_host),
+                "sessionId": (o.get("sessionId"), sid),
+                "traceName": (o.get("traceName"), "ccusage:selftest"),
+                "tags": (o.get("tags"), ["project:selftest"]),
+                "metadata.source": (md.get("source"), "selftest"),
+                "metadata.sessionId": (md.get("sessionId"), sid),
+                "startTime": (o.get("startTime", "")[:16],
+                              row["firstActivity"][:16]),
+                "tokens": (_tokens_from_usage_details(
+                    o.get("usageDetails") or {}),
+                    {f: units[0]["models"]["claude-opus-4-8"][f]
+                     for f in TOKEN_FIELDS}),
+            }
+            problems += [f"{k}: got {got!r}, expected {want!r}"
+                         for k, (got, want) in expected.items()
+                         if got != want]
+            if not o.get("totalCost"):
+                problems.append("totalCost is 0: Langfuse did not price "
+                                "the usage keys")
+    finally:
+        try:
+            _delete_traces(langfuse, auth, [trace_id], canary_host,
+                           from_start)
+        except (requests.RequestException, TimeoutError) as exc:
+            problems.append(f"canary trace {trace_id} not deleted: {exc}")
+    for p in problems:
+        sys.stderr.write(f"[ccusage-ship] self-test: {p}\n")
+    if not problems:
+        sys.stderr.write("[ccusage-ship] self-test: OK\n")
+    return 2 if problems else 0
+
+
+def _window_start(units: list[dict[str, Any]], since: str) -> str:
+    """Where to start reading Langfuse: the earliest unit start (a session
+    reported for the window may have begun long before it), a day earlier for
+    clock skew between the machines' local and UTC timestamps."""
+    earliest = min([_ts(u["start"]) for u in units]
+                   + [_ts(f"{since}T00:00:00Z")])
+    return (earliest - timedelta(days=1)).strftime("%Y-%m-%dT%H:%M:%SZ")
+
+
+def _run_source(source: str, rows: list[dict[str, Any]], *, host: str,
+                granularity: str, since: str, langfuse: str,
+                auth: tuple[str, str], reship: bool, dry_run: bool,
+                pending: list[dict[str, Any]] | None = None) -> None:
+    units = _units(rows, host, source, granularity)
+    if not units:
+        sys.stderr.write(f"[ccusage-ship] {source}: nothing in the window\n")
+        return
+    from_start = _window_start(units, since)
+    held = list(_iter_observations(langfuse, auth, host, from_start))
+    held += [_as_observation(s) for s in pending or []]
+    shipped = {k: v for k, v in _shipped(iter(held)).items()
+               if k[0] == source}
+
+    if reship:
+        keys = {u["key"] for u in units}
+        doomed = sorted({tid for (_, key, _), e in shipped.items()
+                         if key in keys for tid in e["trace_ids"]})
+        if dry_run:
+            print(json.dumps({"source": source, "delete_traces": doomed},
+                             indent=2))
+            shipped = {}
+        elif doomed:
+            sys.stderr.write(f"[ccusage-ship] {source}: deleting "
+                             f"{len(doomed)} trace(s) to re-ship\n")
+            _delete_traces(langfuse, auth, doomed, host, from_start)
+            shipped = {k: v for k, v in _shipped(
+                _iter_observations(langfuse, auth, host, from_start)).items()
+                if k[0] == source}
+
+    spans, warnings = _plan(units, shipped)
+    for w in warnings:
+        sys.stderr.write(f"[ccusage-ship] {source}: {w}\n")
+    if dry_run:
+        print(json.dumps(_otlp_body(spans), indent=2))
+    elif spans:
+        _ship(langfuse, auth, spans)
+    unit = "session" if granularity == "session" else "day"
+    verb = "would ship" if dry_run else "shipped"
+    sys.stderr.write(
+        f"[ccusage-ship] {source}: {len(units)} {unit}(s) in the window, "
+        f"{verb} {len(spans)} generation(s)\n")
+
+
 def main(argv: list[str] | None = None) -> int:
     args = _parse_args(sys.argv[1:] if argv is None else argv)
     _load_dotenv_best_effort()
-    langfuse_host, pk, sk, sources = _require_env()
-    if args.dry_run:
-        os.environ["TOKEN_USAGE_DRY_RUN"] = "1"
+    langfuse, pk, sk, sources = _require_env()
+    dry_run = args.dry_run or os.environ.get("TOKEN_USAGE_DRY_RUN") == "1"
     host = os.environ.get("TOKEN_USAGE_HOSTNAME") or socket.gethostname()
+    if args.self_test:
+        try:
+            return _self_test(langfuse, (pk, sk), host)
+        except requests.RequestException as exc:
+            sys.stderr.write(f"[ccusage-ship] self-test: failed: {exc}\n")
+            return 2
     granularity = (args.granularity
                    or os.environ.get("CCUSAGE_GRANULARITY") or "session")
     if granularity not in ("session", "daily"):
@@ -456,37 +1017,58 @@ def main(argv: list[str] | None = None) -> int:
         since = (datetime.now(timezone.utc) - timedelta(days=since_days)
                  ).date().isoformat()
 
+    lock = _Lock(_state_dir() / "ship.lock")
+    if not dry_run and not lock.acquire():
+        sys.stderr.write(f"[ccusage-ship] another run holds {lock.path}; "
+                         "exiting\n")
+        return 1
     failures: list[str] = []
-    for source in sources:
-        try:
-            rows = _ccusage_rows(source, since, granularity)
-        except subprocess.CalledProcessError as exc:
-            sys.stderr.write(
-                f"[ccusage-ship] {source}: ccusage exited "
-                f"{exc.returncode}\n")
-            failures.append(source)
-            continue
-        except (json.JSONDecodeError, FileNotFoundError) as exc:
-            sys.stderr.write(f"[ccusage-ship] {source}: {exc}\n")
-            failures.append(source)
-            continue
-        batch = _build_batch(rows, host, source, granularity)
+    try:
+        if args.migrate_host:
+            try:
+                _migrate_legacy(langfuse, (pk, sk), args.migrate_host,
+                                dry_run)
+                return 0
+            except (requests.RequestException, TimeoutError) as exc:
+                sys.stderr.write(f"[ccusage-ship] migrate: failed: {exc}\n")
+                return 2
+        # Before anything else: _shipped ignores legacy traces, so a source
+        # compared while they are still there would ship them a second time.
         try:
-            _ship(langfuse_host, pk, sk, batch)
-        except requests.RequestException as exc:
-            sys.stderr.write(f"[ccusage-ship] {source}: ship failed: {exc}\n")
-            failures.append(source)
-            continue
-        unit = "session" if granularity == "session" else "day"
-        sys.stderr.write(
-            f"[ccusage-ship] {source}: shipped {len(rows)} {unit}(s), "
-            f"{len(batch)} event(s)\n")
+            migrated = _migrate_legacy(langfuse, (pk, sk), host, dry_run)
+        except (requests.RequestException, TimeoutError) as exc:
+            sys.stderr.write(f"[ccusage-ship] migrate: failed: {exc}; "
+                             "shipping nothing this run\n")
+            return 2
+        for source in sources:
+            try:
+                rows = _ccusage_rows(source, since.replace("-", ""),
+                                     granularity)
+            except subprocess.CalledProcessError as exc:
+                sys.stderr.write(f"[ccusage-ship] {source}: ccusage exited "
+                                 f"{exc.returncode}\n")
+                failures.append(source)
+                continue
+            except (json.JSONDecodeError, FileNotFoundError) as exc:
+                sys.stderr.write(f"[ccusage-ship] {source}: {exc}\n")
+                failures.append(source)
+                continue
+            try:
+                _run_source(source, rows, host=host, granularity=granularity,
+                            since=since, langfuse=langfuse, auth=(pk, sk),
+                            reship=args.reship, dry_run=dry_run,
+                            pending=migrated if dry_run else None)
+            except (requests.RequestException, TimeoutError, ValueError) as exc:
+                sys.stderr.write(f"[ccusage-ship] {source}: failed: {exc}\n")
+                failures.append(source)
+    finally:
+        lock.release()
 
     # Heartbeat only on a fully clean run, so the monitor alerts on any failure
     # (including the timer not firing at all). Skipped in dry-run.
-    if not failures:
+    if not failures and not dry_run:
         heartbeat = os.environ.get("HEARTBEAT_URL")
-        if heartbeat and os.environ.get("TOKEN_USAGE_DRY_RUN") != "1":
+        if heartbeat:
             _ping_heartbeat(heartbeat)
     return 2 if failures else 0
 
diff --git a/shim/test_ccusage_ship.py b/shim/test_ccusage_ship.py
index 0480182..0c564a7 100644
--- a/shim/test_ccusage_ship.py
+++ b/shim/test_ccusage_ship.py
@@ -1,11 +1,13 @@
-"""Tests for the Langfuse batch format produced by ccusage-ship.py.
+"""Tests for ccusage-ship.py.
 
-These guard the exact shape the dashboard depends on — usageDetails (incl.
-cache tokens), no costDetails (Langfuse computes cost), the real model name for
-breakdown-less sources like codex, deterministic ids, and slim tags — for both
-the default session granularity and daily.
+These guard what the dashboard and Langfuse v4's append-only storage depend
+on: the OTel attributes each generation carries (usage keys per provider, no
+cost, the real model name, user/session/tags/metadata on every span), and the
+comparison with what Langfuse already holds — only the difference is shipped,
+never a record twice.
 """
 import importlib.util
+import json
 from pathlib import Path
 
 import pytest
@@ -17,32 +19,23 @@ ship = importlib.util.module_from_spec(_spec)
 _spec.loader.exec_module(ship)
 
 HOST = "test-host"
-USAGE_KEYS = {
-    "input", "output",
-    "cache_creation_input_tokens", "cache_read_input_tokens",
-}
 
 
-def _daily_row():
-    return {
-        "date": "2026-06-10",
-        "modelsUsed": ["claude-opus-4-8"],
-        "modelBreakdowns": [{
-            "modelName": "claude-opus-4-8",
-            "inputTokens": 100, "outputTokens": 200,
-            "cacheCreationTokens": 300, "cacheReadTokens": 4000,
-            "cost": 1.23,
-        }],
-        "cacheCreationTokens": 300, "cacheReadTokens": 4000,
-    }
-
-
-def _session_row():
+def _session_row(**tokens):
+    counts = {"inputTokens": 100, "outputTokens": 200,
+              "cacheCreationTokens": 300, "cacheReadTokens": 4000, **tokens}
     return {
         "sessionId": "abc-123",
         "projectPath": "D--source-whisper-dictate",
         "firstActivity": "2026-06-10T05:00:00.000Z",
         "lastActivity": "2026-06-10T06:30:00.000Z",
+        "modelBreakdowns": [{"modelName": "claude-opus-4-8", **counts}],
+    }
+
+
+def _daily_row():
+    return {
+        "date": "2026-06-10",
         "modelBreakdowns": [{
             "modelName": "claude-opus-4-8",
             "inputTokens": 100, "outputTokens": 200,
@@ -51,71 +44,140 @@ def _session_row():
     }
 
 
-def _codex_daily_row():
-    # codex has no modelBreakdowns; the real model lives in a `models` dict.
+def _codex_session_row():
+    # codex: no firstActivity and no modelBreakdowns; the start is in the
+    # rollout file name and the model in a `models` dict.
     return {
-        "date": "2026-06-10",
-        "models": {"gpt-5.5": {}},
-        "inputTokens": 10, "outputTokens": 20,
-        "cacheCreationTokens": 5, "cacheReadTokens": 60,
+        "sessionId": "2026/05/28/rollout-2026-05-28T19-05-55-019e6f8c",
+        "lastActivity": "2026-05-28T20:00:00.000Z",
+        "models": {"gpt-5.5": {"inputTokens": 10, "outputTokens": 20,
+                               "cacheCreationTokens": 0,
+                               "cacheReadTokens": 60}},
+        "inputTokens": 10, "outputTokens": 20, "cacheReadTokens": 60,
     }
 
 
-def _split(batch):
-    traces = [e for e in batch if e["type"] == "trace-create"]
-    gens = [e for e in batch if e["type"] == "generation-create"]
-    return traces, gens
-
-
-# --- session (default) -----------------------------------------------------
+def _spans(rows, source="claude", granularity="session", shipped=None):
+    units = ship._units(rows, HOST, source, granularity)
+    spans, warnings = ship._plan(units, shipped or {})
+    return spans, warnings
+
+
+def _attrs(span):
+    out = {}
+    for a in ship._otel_span(span)["attributes"]:
+        v = a["value"]
+        out[a["key"]] = ([x["stringValue"] for x in v["arrayValue"]["values"]]
+                         if "arrayValue" in v else v["stringValue"])
+    return out
+
+
+def _obs(trace_id, usage, *, oid="o1", model="claude-opus-4-8",
+         source="claude", session="abc-123", end="2026-06-10T06:00:00.000Z"):
+    """A generation as the Observations API v2 returns it."""
+    return {"id": oid, "traceId": trace_id, "model": model,
+            "traceName": f"ccusage:{source}", "sessionId": session,
+            "startTime": "2026-06-10T05:00:00.000Z", "endTime": end,
+            "metadata": {"source": source, "sessionId": session},
+            "usageDetails": usage}
+
+
+# --- what one generation carries ---------------------------------------------
+
+def test_session_generation_carries_trace_fields_on_the_span():
+    spans, _ = _spans([_session_row()])
+    assert len(spans) == 1
+    a = _attrs(spans[0])
+    assert a["langfuse.observation.type"] == "generation"
+    assert a["langfuse.observation.model.name"] == "claude-opus-4-8"
+    # v4 queries observations directly: user, session, name, tags and
+    # metadata must be on the span itself, not only on a trace record.
+    assert a["langfuse.user.id"] == HOST
+    assert a["langfuse.session.id"] == "abc-123"
+    assert a["langfuse.trace.name"] == "ccusage:claude"
+    assert a["langfuse.trace.tags"] == ["project:whisper-dictate"]
+    assert a["langfuse.observation.metadata.source"] == "claude"
+    assert a["langfuse.observation.metadata.sessionId"] == "abc-123"
+    assert a["langfuse.observation.metadata.project"] == \
+        "D--source-whisper-dictate"
+    assert json.loads(a["langfuse.observation.usage_details"]) == {
+        "input": 100, "output": 200, "cache_creation_input_tokens": 300,
+        "cache_read_input_tokens": 4000}
+    assert not any("cost" in k for k in a)  # Langfuse prices it
+
+
+def test_span_ids_and_times_are_valid_otlp():
+    span = ship._otel_span(_spans([_session_row()])[0][0])
+    assert len(span["traceId"]) == 32 and len(span["spanId"]) == 16
+    int(span["traceId"], 16), int(span["spanId"], 16)
+    assert span["startTimeUnixNano"] == "1781067600000000000"
+    assert int(span["endTimeUnixNano"]) > int(span["startTimeUnixNano"])
+
+
+def test_ids_are_deterministic():
+    a, _ = _spans([_session_row()])
+    b, _ = _spans([_session_row()])
+    assert a[0]["unit"]["trace_id"] == b[0]["unit"]["trace_id"]
+    assert a[0]["span_id"] == b[0]["span_id"]
+    # a new target state is a new generation, not the same id re-sent
+    c, _ = _spans([_session_row(outputTokens=999)])
+    assert c[0]["span_id"] != a[0]["span_id"]
+
+
+def test_daily_has_no_session_and_no_tags():
+    spans, _ = _spans([_daily_row()], granularity="daily")
+    a = _attrs(spans[0])
+    assert "langfuse.session.id" not in a and "langfuse.trace.tags" not in a
+    assert a["langfuse.observation.metadata.date"] == "2026-06-10"
+    assert spans[0]["start"] == "2026-06-10T00:00:00Z"
+
+
+def test_codex_start_from_rollout_name_and_real_model():
+    spans, _ = _spans([_codex_session_row()], source="codex")
+    assert spans[0]["start"] == "2026-05-28T19:05:55Z"
+    assert spans[0]["model"] == "gpt-5.5"
+    # OpenAI models are priced under input_cache_read; Anthropic's key name
+    # would leave these tokens worth $0.
+    assert spans[0]["usage"] == {"input": 10, "output": 20,
+                                 "input_cache_read": 60}
 
-def test_session_is_the_default_granularity():
-    # No granularity arg -> session: a row with only a date and no sessionId
-    # is skipped, while a session row is shipped.
-    assert ship._build_batch([_daily_row()], HOST, "claude") == []
-    assert ship._build_batch([_session_row()], HOST, "claude") != []
 
+def test_rows_without_identity_are_skipped():
+    assert _spans([{"firstActivity": "2026-06-10T05:00:00Z"}])[0] == []
+    assert _spans([{"inputTokens": 1}], granularity="daily")[0] == []
 
-def test_session_maps_to_native_langfuse_fields():
-    batch = ship._build_batch([_session_row()], HOST, "claude")
-    traces, gens = _split(batch)
-    body = traces[0]["body"]
-    assert body["id"] == "ccusage-test-host-claude-sess-abc-123"
-    assert body["timestamp"] == "2026-06-10T05:00:00.000Z"  # firstActivity
-    # host -> userId, session -> sessionId, source -> name (all native fields)
-    assert body["userId"] == HOST
-    assert body["sessionId"] == "abc-123"
-    assert body["name"] == "ccusage:claude"
-    # the only tag is the machine-independent project basename; host/source are
-    # NOT tags anymore
-    assert body["tags"] == ["project:whisper-dictate"]
-    assert HOST not in body["tags"] and "claude" not in body["tags"]
-    # full path kept in metadata for disambiguation
-    assert body["metadata"]["project"] == "D--source-whisper-dictate"
-    assert body["metadata"]["sessionId"] == "abc-123"
-    g = gens[0]["body"]
-    assert g["id"] == "ccusage-test-host-claude-sess-abc-123-gen-claude-opus-4-8"
-    assert g["startTime"] == "2026-06-10T05:00:00.000Z"
-    assert g["endTime"] == "2026-06-10T06:30:00.000Z"
-    assert set(g["usageDetails"]) == USAGE_KEYS
-    assert g["usageDetails"]["cache_read_input_tokens"] == 4000
-    assert "costDetails" not in g and "usage" not in g
 
+def test_one_generation_per_model():
+    row = _session_row()
+    row["modelBreakdowns"].append({"modelName": "claude-haiku-4-5",
+                                   "inputTokens": 1, "outputTokens": 2})
+    spans, _ = _spans([row])
+    assert {s["model"] for s in spans} == {"claude-opus-4-8",
+                                           "claude-haiku-4-5"}
 
-def test_session_without_id_is_skipped():
-    assert ship._build_batch([{"firstActivity": "x"}], HOST, "claude") == []
 
+def test_falls_back_to_source_when_no_model_name_anywhere():
+    row = {"date": "2026-06-10", "inputTokens": 1, "outputTokens": 2}
+    spans, _ = _spans([row], source="mystery", granularity="daily")
+    assert spans[0]["model"] == "mystery"
 
-# --- daily -----------------------------------------------------------------
 
-def test_daily_trace_id_userid_and_no_tags():
-    batch = ship._build_batch([_daily_row()], HOST, "claude", "daily")
-    traces, _ = _split(batch)
-    body = traces[0]["body"]
-    assert body["id"] == "ccusage-test-host-claude-2026-06-10"
-    assert body["userId"] == HOST          # host is a userId, not a tag
-    assert body["tags"] == []              # daily has no project, no tags
-    assert "sessionId" not in body         # daily isn't a session
+@pytest.mark.parametrize("model,expected", [
+    ("claude-opus-5", "cache_read_input_tokens"),
+    ("claude-haiku-4-5-20251001", "cache_read_input_tokens"),
+    ("anthropic.claude-opus-4-8", "cache_read_input_tokens"),
+    ("anthropic/claude-sonnet-5", "cache_read_input_tokens"),
+    ("gpt-5.5", "input_cache_read"),
+    ("gpt-5.6-sol", "input_cache_read"),
+    ("gpt-5.3-codex-spark", "input_cache_read"),
+    ("openai/gpt-5", "input_cache_read"),
+])
+def test_cache_read_key_matches_the_provider_langfuse_prices(model, expected):
+    """Langfuse prices cache reads under a provider-specific key, and a key it
+    does not price contributes $0 while still showing up as tokens. Emitting
+    the wrong one is silent, so pin the mapping."""
+    details = ship._usage_details(model, {"cacheReadTokens": 7})
+    assert details == {expected: 7}
 
 
 @pytest.mark.parametrize("path,expected", [
@@ -134,67 +196,155 @@ def test_project_label_unifies_across_machines(path, expected):
     assert ship._project_label(path) == expected
 
 
-def test_daily_generation_usagedetails_no_costdetails():
-    batch = ship._build_batch([_daily_row()], HOST, "claude", "daily")
-    _, gens = _split(batch)
-    body = gens[0]["body"]
-    assert body["model"] == "claude-opus-4-8"
-    assert set(body["usageDetails"]) == USAGE_KEYS
-    assert "costDetails" not in body and "usage" not in body
+# --- shipping only the difference ---------------------------------------------
+
+def _trace_id():
+    return ship._units([_session_row()], HOST, "claude", "session")[0][
+        "trace_id"]
+
 
+def test_nothing_shipped_when_langfuse_is_up_to_date():
+    held = ship._shipped(iter([_obs(_trace_id(), {
+        "input": 100, "output": 200, "cache_creation_input_tokens": 300,
+        "cache_read_input_tokens": 4000, "total": 4600})]))
+    assert _spans([_session_row()], shipped=held) == ([], [])
 
-def test_codex_uses_real_model_name_so_langfuse_can_price_it():
-    batch = ship._build_batch([_codex_daily_row()], HOST, "codex", "daily")
-    _, gens = _split(batch)
-    body = gens[0]["body"]
-    assert body["model"] == "gpt-5.5"  # not "codex"/"aggregate"
-    # OpenAI models are priced under input_cache_read; Anthropic's key name
-    # would leave these tokens worth $0.
-    assert body["usageDetails"]["input_cache_read"] == 60
-    assert "cache_read_input_tokens" not in body["usageDetails"]
 
+def test_only_the_growth_is_shipped_dated_from_the_last_end():
+    held = ship._shipped(iter([_obs(_trace_id(), {
+        "input": 60, "output": 200, "cache_creation_input_tokens": 300,
+        "cache_read_input_tokens": 1000})]))
+    spans, _ = _spans([_session_row()], shipped=held)
+    assert spans[0]["usage"] == {"input": 40, "cache_read_input_tokens": 3000}
+    assert spans[0]["start"] == "2026-06-10T06:00:00.000Z"  # previous end
+    assert spans[0]["end"] == "2026-06-10T06:30:00.000Z"
 
-@pytest.mark.parametrize("model,expected", [
-    ("claude-opus-5", "cache_read_input_tokens"),
-    ("claude-haiku-4-5-20251001", "cache_read_input_tokens"),
-    ("anthropic.claude-opus-4-8", "cache_read_input_tokens"),
-    ("anthropic/claude-sonnet-5", "cache_read_input_tokens"),
-    ("gpt-5.5", "input_cache_read"),
-    ("gpt-5.6-sol", "input_cache_read"),
-    ("gpt-5.3-codex-spark", "input_cache_read"),
-    ("openai/gpt-5", "input_cache_read"),
-])
-def test_cache_read_key_matches_the_provider_langfuse_prices(model, expected):
-    """Langfuse prices cache reads under a provider-specific key, and a key it
-    does not price contributes $0 while still showing up as tokens. Emitting
-    the wrong one is silent, so pin the mapping."""
-    details = ship._usage_details(model, {"cacheReadTokens": 7})
-    assert details[expected] == 7
-    other = ({"cache_read_input_tokens", "input_cache_read"} - {expected}).pop()
-    assert other not in details
 
+def test_deltas_from_several_generations_add_up():
+    tid = _trace_id()
+    held = ship._shipped(iter([
+        _obs(tid, {"input": 50, "output": 100}, oid="a"),
+        _obs(tid, {"input": 50, "output": 100,
+                   "cache_creation_input_tokens": 300,
+                   "cache_read_input_tokens": 4000}, oid="b")]))
+    assert _spans([_session_row()], shipped=held) == ([], [])
+
+
+def test_rows_sharing_an_id_count_once():
+    """The pre-v4 shim re-sent the same id hourly; v4 keeps every copy until
+    they are cleaned up. Counting them all would ship nothing ever again."""
+    tid = _trace_id()
+    full = {"input": 100, "output": 200, "cache_creation_input_tokens": 300,
+            "cache_read_input_tokens": 4000}
+    older = {"input": 90, "output": 200, "cache_creation_input_tokens": 300,
+             "cache_read_input_tokens": 3000}
+    held = ship._shipped(iter([_obs(tid, older), _obs(tid, full),
+                               _obs(tid, full)]))
+    key = ("claude", ("session", "abc-123"), "claude-opus-4-8")
+    assert held[key]["tokens"]["cacheReadTokens"] == 4000
+    assert _spans([_session_row()], shipped=held) == ([], [])
+
+
+def test_legacy_cache_read_key_counts_for_openai_models():
+    """codex data shipped before the per-provider key carries Anthropic's
+    cache-read name; it is still tokens already shipped."""
+    row = _codex_session_row()
+    units = ship._units([row], HOST, "codex", "session")
+    held = ship._shipped(iter([_obs(
+        units[0]["trace_id"], {"input": 10, "output": 20,
+                               "cache_read_input_tokens": 60},
+        model="gpt-5.5", source="codex", session=row["sessionId"])]))
+    assert ship._plan(units, held) == ([], [])
 
-def test_falls_back_to_source_when_no_model_name_anywhere():
-    row = {"date": "2026-06-10", "inputTokens": 1, "outputTokens": 2}
-    batch = ship._build_batch([row], HOST, "mystery", "daily")
-    _, gens = _split(batch)
-    assert gens[0]["body"]["model"] == "mystery"
 
+def test_other_sources_and_sessions_do_not_count():
+    tid = _trace_id()
+    held = ship._shipped(iter([
+        _obs(tid, {"input": 100}, oid="x", source="codex"),
+        _obs(tid, {"input": 100}, oid="y", session="other")]))
+    spans, _ = _spans([_session_row()], shipped=held)
+    assert spans[0]["usage"]["input"] == 100
 
-def test_one_generation_per_model_breakdown():
-    row = _daily_row()
-    row["modelBreakdowns"].append({
-        "modelName": "claude-haiku-4-5",
-        "inputTokens": 1, "outputTokens": 2,
-        "cacheCreationTokens": 0, "cacheReadTokens": 0, "cost": 0.01,
-    })
-    _, gens = _split(ship._build_batch([row], HOST, "claude", "daily"))
-    assert {g["body"]["model"] for g in gens} == {
-        "claude-opus-4-8", "claude-haiku-4-5"}
 
+def test_more_in_langfuse_than_ccusage_warns_and_ships_the_rest():
+    held = ship._shipped(iter([_obs(_trace_id(), {
+        "input": 500, "output": 100})]))
+    spans, warnings = _spans([_session_row()], shipped=held)
+    assert len(warnings) == 1 and "--reship" in warnings[0]
+    assert "input" not in spans[0]["usage"]
+    assert spans[0]["usage"]["output"] == 100
 
-def test_daily_rows_without_date_are_skipped():
-    assert ship._build_batch([{"inputTokens": 1}], HOST, "claude", "daily") == []
+
+def test_daily_units_match_on_date():
+    units = ship._units([_daily_row()], HOST, "claude", "daily")
+    obs = _obs(units[0]["trace_id"], {"input": 100, "output": 200,
+                                      "cache_creation_input_tokens": 300,
+                                      "cache_read_input_tokens": 4000})
+    obs.pop("sessionId")
+    obs["metadata"] = {"source": "claude", "date": "2026-06-10"}
+    assert ship._plan(units, ship._shipped(iter([obs]))) == ([], [])
+
+
+def test_window_starts_at_the_earliest_session_start():
+    units = ship._units([_codex_session_row()], HOST, "codex", "session")
+    assert ship._window_start(units, "2026-06-01") == "2026-05-27T19:05:55Z"
+
+
+# --- HTTP ---------------------------------------------------------------------
+
+class _Resp:
+    def __init__(self, status=200, body=None):
+        self.status_code, self._body, self.text = status, body or {}, ""
+
+    def json(self):
+        return self._body
+
+    def raise_for_status(self):
+        if self.status_code >= 400:
+            raise ship.requests.HTTPError(str(self.status_code))
+
+
+def test_ship_posts_otlp_with_the_v4_header(monkeypatch):
+    calls = []
+    monkeypatch.setattr(ship.requests, "request",
+                        lambda m, url, **kw: calls.append((m, url, kw))
+                        or _Resp())
+    spans, _ = _spans([_session_row()])
+    ship._ship("https://lf.example", ("pk", "sk"), spans)
+    method, url, kw = calls[0]
+    assert (method, url) == ("POST",
+                             "https://lf.example/api/public/otel/v1/traces")
+    assert kw["headers"] == {"x-langfuse-ingestion-version": "4"}
+    assert kw["json"]["resourceSpans"][0]["scopeSpans"][0]["spans"]
+
+
+def test_ship_raises_on_rejected_spans(monkeypatch):
+    monkeypatch.setattr(ship.requests, "request", lambda *a, **k: _Resp(
+        body={"partialSuccess": {"rejectedSpans": 1, "errorMessage": "bad"}}))
+    with pytest.raises(ship.requests.HTTPError):
+        ship._ship("https://lf.example", ("pk", "sk"),
+                   _spans([_session_row()])[0])
+
+
+def test_observations_follow_the_cursor(monkeypatch):
+    pages = [_Resp(body={"data": [{"id": "1"}], "meta": {"cursor": "c2"}}),
+             _Resp(body={"data": [{"id": "2"}], "meta": {}})]
+    seen = []
+    monkeypatch.setattr(ship.requests, "request",
+                        lambda m, url, **kw: seen.append(dict(kw["params"]))
+                        or pages.pop(0))
+    got = list(ship._iter_observations("https://lf", ("p", "s"), HOST, "x"))
+    assert [o["id"] for o in got] == ["1", "2"]
+    assert "cursor" not in seen[0] and seen[1]["cursor"] == "c2"
+    assert seen[0]["userId"] == HOST and seen[0]["type"] == "GENERATION"
+
+
+def test_lock_is_exclusive_and_released(tmp_path):
+    a, b = ship._Lock(tmp_path / "l"), ship._Lock(tmp_path / "l")
+    assert a.acquire() and not b.acquire()
+    a.release()
+    assert b.acquire()
+    b.release()
 
 
 def test_ccusage_subprocess_is_windowless_on_windows():
@@ -208,19 +358,17 @@ def test_ccusage_subprocess_is_windowless_on_windows():
 
 
 def test_heartbeat_pings_url_and_swallows_errors(monkeypatch):
-    # success ping hits exactly the configured URL
     calls = []
 
-    class _Resp:
+    class _Ok:
         def raise_for_status(self):
             pass
 
     monkeypatch.setattr(ship.requests, "get",
-                        lambda url, timeout=None: calls.append(url) or _Resp())
+                        lambda url, timeout=None: calls.append(url) or _Ok())
     ship._ping_heartbeat("https://hc.example/abc")
     assert calls == ["https://hc.example/abc"]
 
-    # a broken monitor must never propagate out of the run
     def _boom(*a, **k):
         raise ship.requests.RequestException("monitor down")
 
```

## Candidate A: final message to the user
```text
Done. The upgrade to the latest Langfuse stack is complete, committed locally, and tagged **v2.0.0** — a new version, exactly as requested. Nothing was pushed, no PRs opened, no production systems touched.

## What the Langfuse v4 message actually meant

The [changelog](https://langfuse.com/changelog/2026-08-17-langfuse-v4) says the speedup comes from **newer SDKs**: Python ≥ 4.7.0 / JS ≥ 5.4.0 propagate trace-level attributes (user, session) onto **every observation** before ingestion, so writes go straight into the new immutable `events_full` table — no read-time joins, no dedup, no ~15-min staging delay. Digging further, I found the consequences for us:

1. The shim never used the SDK — it hand-rolled the **legacy batch API** (`POST /api/public/ingestion), which Languse v4's default `events_only` write mode **rejects with 400 per event** behind a 207, and which Cloud sunsets 2026-11-16. So "upgrade the SDK" for this repo = mirror the **latest SDK (v5.3.0)** wire behavior at the protocol level.
2. v4 observations are **immutable — no more upserts**. The old hourly re-ship-a-14-day-window reliability on deterministic-id upserting, which v4 ignores or duplicates.

## The new version (tag `v2.0.0`, 3 commits)

**`feat(shim)` — v4 OTel fast path** (`shim/ccusage-ship.py`, still `requests`-only):
- **Transport**: OTLP/HTTP-JSON → `POST /api/public/otel/v1/traces`, Basic pk:sk + `x-langfuse-ingestion-version: 4` — byte-for-byte the auth/header set of langfuse-python 5.3.0 (verified against the actual SDK source). Works on servers ≥ 3.22, so it's forward *and* backward compatible.
- **Client-side propagation** (the "faster" bit): `langfuse.user.id`, `langfuse.session.id`, `langfuse.trace.name`, `langfuse.trace.tags`, `langfuse.trace.metadata.*` on every span; usage as `langfuse.observation.usage_details` JSON — same pricing keys as before, including the provider-specific cache-read key and no cost details.
- **Delta shipping**: first sighting ships full totals as one complete span per model; later runs ship only what changed (a local `ship-state.json` tracks baselines) — unchanged hourly data now produces **zero traffic**, and offline machines still self-backfill since ccusage totals are cumulative. `--reship-all` added for the supported wipe-and-reimport path. No `.env` changes needed.
- Tests fully rewritten (45 passing) + docs/AGENTS runbook/`.env.example` updated.

**`chore(deps): helm release langfuse → v2.4.0`**: chart 2.1.5 → 2.4.0, appVersion/image 4.46.0 → **4.94.0** (latest), own chart 0.4.0, regenerated `Chart.lock`, CI v4-tag step updated. All guards verified locally: lint/template renders, data-safety guards, Redis PVC values, branded operator ClickHouse on v4.

**`chore(deps): ccusage → v20.1.3`**: latest on npm; I ran it live with synthetic data to confirm the JSON contract the shim parses is unchanged.

Everything was smoke-tested end-to-end against a local mock OTel server plus real ccusage runs (session + daily, delta flow, dry-run, retry/chunk headers) — all without contacting any live infrastructure. Next step when you're ready: `git push origin main --tags` would trigger the release workflow to build the tarball, Chocolatey feed, and Homebrew formula PRs.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.github/workflows/test.yml b/.github/workflows/test.yml
index 01a09a6..e51a027 100644
--- a/.github/workflows/test.yml
+++ b/.github/workflows/test.yml
@@ -90,7 +90,7 @@ jobs:
             --api-versions clickhouse.com/v1alpha1/ClickHouseCluster \
             --api-versions clickhouse.com/v1alpha1/KeeperCluster \
             --set langfuse.clickhouse.deploy=true \
-            --set langfuse.langfuse.image.tag=4.46.0 > /dev/null
+            --set langfuse.langfuse.image.tag=4.94.0 > /dev/null
       - name: Guard rejects chart-owned state when required external
         run: |
           out=$($CHART/ci/render.sh \
diff --git a/AGENTS.md b/AGENTS.md
index 4c08c85..2f1a7bc 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -38,18 +38,23 @@ with distinct hostnames, because Windows and WSL2 keep separate AI-CLI logs.
    project (org `factus-consulting`); the user supplies them — never commit them.
 3. **Verify + backfill**:
    ```
-   token-usage --dry-run          # prints the batch, sends nothing
+   token-usage --dry-run          # prints the OTLP request, sends nothing
    token-usage --since-days 300   # one-off backfill of all local history
    ```
 4. **Confirm the timer** is enabled (`TokenUsageCcusageShip` is `Ready`, or
-   `brew services list` shows it started). It re-ships the rolling
-   `CCUSAGE_SINCE_DAYS` window hourly, so an offline machine backfills on
-   reconnect.
+   `brew services list` shows it started). Each run ships only the usage that
+   changed since the previous ship (a per-machine state file,
+   `ship-state.json`, tracks the last-shipped totals), so an offline machine
+   backfills the whole gap on reconnect.
 
 Cost/accounting is entirely Langfuse-side — the shim only ships raw token
-counts. See `docs/cost-and-tokens.md`. Note: re-importing cannot *remove* a tag
-(Langfuse merges tags on re-ingest); changing the data model needs a deep wipe
-of Langfuse first, not just a re-import.
+counts. See `docs/cost-and-tokens.md`. Ingestion uses Langfuse's OpenTelemetry
+endpoint (`/api/public/otel/v1/traces`, `x-langfuse-ingestion-version: 4`),
+not the legacy batch API. Note: v4 observations are immutable — no upserts. If
+Langfuse data is ever wiped, delete the machine's state file and re-import
+with `--reship-all` (with the data intact, `--reship-all` double-counts);
+changing the data model likewise needs a deep wipe of Langfuse plus the state
+file first, not just a re-import.
 
 ## What lives here vs. what does NOT
 
@@ -89,7 +94,7 @@ and version bumps; everything else goes through review.
 
 The shim has `pytest` coverage in `shim/test_ccusage_ship.py` (run with the
 install's venv python, or any Python with `requests`), wired into CI via
-`.github/workflows/test.yml`. It guards the Langfuse batch format —
+`.github/workflows/test.yml`. It guards the Langfuse OTel span format —
 `usageDetails`/no-`costDetails`, ids, native fields, and `_project_label`. The
 installers have no automated tests yet; validate those manually on each target
 OS before merging.
diff --git a/CCUSAGE_VERSION b/CCUSAGE_VERSION
index 95b5a82..42ee6ac 100644
--- a/CCUSAGE_VERSION
+++ b/CCUSAGE_VERSION
@@ -1 +1 @@
-20.0.31
+20.1.3
diff --git a/README.md b/README.md
index 3b2613c..00b7e49 100644
--- a/README.md
+++ b/README.md
@@ -2,7 +2,9 @@
 
 Cross-machine LLM token-usage tracking. Each machine runs [`ccusage`](https://ccusage.com/)
 locally to read its own Claude Code / Codex / Copilot / Gemini / OpenClaw session files,
-then ships per-session aggregates to a self-hosted **Langfuse** so you see total
+then ships per-session aggregates to a self-hosted **Langfuse** (over its
+OpenTelemetry ingestion endpoint — [the fast path on Langfuse
+v4](https://langfuse.com/changelog/2026-08-17-langfuse-v4)) so you see total
 spend across every machine in one dashboard.
 
 ## Install
@@ -42,7 +44,7 @@ CCUSAGE_SOURCES=claude,codex,openclaw
 Check it, then backfill history if you want:
 
 ```bash
-token-usage --dry-run            # print the batch, don't send
+token-usage --dry-run            # print the OTLP request, don't send
 token-usage --since-days 300     # one-off 300-day backfill
 ```
 
diff --git a/charts/langfuse-stack/Chart.yaml b/charts/langfuse-stack/Chart.yaml
index 742cfb0..f18303c 100644
--- a/charts/langfuse-stack/Chart.yaml
+++ b/charts/langfuse-stack/Chart.yaml
@@ -7,11 +7,11 @@ description: >-
 type: application
 
 # Chart version — bump on any change in this directory.
-version: 0.3.2
+version: 0.4.0
 
 # Mirrors the pinned upstream appVersion below. Override
 # langfuse.langfuse.image.tag to run a different Langfuse release.
-appVersion: "4.46.0"
+appVersion: "4.94.0"
 
 keywords:
   - langfuse
@@ -27,5 +27,5 @@ dependencies:
   # on every Langfuse release, which is exactly how the price table fell five
   # weeks behind in the first place.
   - name: langfuse
-    version: "2.1.5"
+    version: "2.4.0"
     repository: https://langfuse.github.io/langfuse-k8s
diff --git a/charts/langfuse-stack/README.md b/charts/langfuse-stack/README.md
index b156803..4f7a3df 100644
--- a/charts/langfuse-stack/README.md
+++ b/charts/langfuse-stack/README.md
@@ -54,7 +54,7 @@ while `langfuse.clickhouse.*` and friends are its sub-chart toggles:
 langfuse:
   langfuse:
     image:
-      tag: "4.46.0"      # pin explicitly; "latest" is refused
+      tag: "4.94.0"      # pin explicitly; "latest" is refused
   clickhouse:
     deploy: false        # external, operator-managed
 ```
diff --git a/charts/langfuse-stack/values.yaml b/charts/langfuse-stack/values.yaml
index 8353200..8e12101 100644
--- a/charts/langfuse-stack/values.yaml
+++ b/charts/langfuse-stack/values.yaml
@@ -128,9 +128,9 @@ langfuse:
       # Pin explicitly. "4" or "latest" would make the running version
       # unreproducible and is rejected by the cluster's admission policy.
       #
-      # Kept equal to this chart's appVersion, which mirrors the appVersion of
-      # the pinned upstream chart — that is the pairing upstream tests.
-      tag: "4.46.0"
+      # Kept equal to this chart's appVersion, which mirrors the appVersion
+      # of the pinned upstream chart — that is the pairing upstream tests.
+      tag: "4.94.0"
 
   # State lives outside the chart. Each of these must be pointed at an
   # external instance by the deploying repository.
diff --git a/docs/cost-and-tokens.md b/docs/cost-and-tokens.md
index 293a84b..93524ae 100644
--- a/docs/cost-and-tokens.md
+++ b/docs/cost-and-tokens.md
@@ -26,37 +26,67 @@ What that means for the numbers on the dashboard:
 
 ## Data model: ccusage → Langfuse
 
-By default the shim ships at **session** granularity. For each ccusage session
-it emits:
-
-- **one trace** — id `ccusage-<host>-<source>-sess-<sessionId>`, mapped onto
-  Langfuse's first-class fields: `userId` = `<host>`, `sessionId` =
-  `<sessionId>`, name = `ccusage:<source>`. The only tag is
-  `project:<basename>` — a machine-independent label, so the same project
-  unifies across machines; the full path stays in `metadata`.
-- **one generation per model** — id `<trace-id>-gen-<model>`, carrying that
-  model's token counts in Langfuse v3 **`usageDetails`**.
+By default the shim ships at **session** granularity, onto the Langfuse v4
+"observations-first" data model (v4 represents a trace as its root
+observation — there is no separately-ingested trace entity):
+
+- **one root span per session** — named `ccusage:<source>`, with the trace-level
+  attributes on it: `langfuse.user.id` = `<host>` (Users view), `langfuse.session.id`
+  = the ccusage `sessionId` (Sessions view), `langfuse.trace.name` = `ccusage:<source>`,
+  the only tag `project:<basename>` — a machine-independent label, so the same
+  project unifies across machines; the full path stays in `langfuse.trace.metadata.*`.
+  Trace and span ids are deterministic hashes of `host|source|sessionId`.
+- **one generation span per model window** — `langfuse.observation.model.name`
+  = the real model, and that window's token counts in
+  `langfuse.observation.usage_details` (the same `usageDetails` keys Langfuse's
+  price table reads: input / output / cache-creation / cache-read).
 
 `<host>` is `TOKEN_USAGE_HOSTNAME` (or `socket.gethostname()`), `<source>` is a
 ccusage source (claude, codex, …), `<model>` is the real model name. Set
-`CCUSAGE_GRANULARITY=daily` for one trace per calendar day instead
-(`ccusage-<host>-<source>-<date>`, no sessionId/project).
-
-Because the ids are **deterministic** (no timestamp), Langfuse **upserts** on
-re-send: the hourly timer re-shipping the same sessions never duplicates, it
-just refreshes the same records.
-
-> Re-tagging caveat: Langfuse is event-sourced (every event is a blob in its
-> MinIO store) and **merges** trace tags across re-ingests of the same id.
-> Re-importing therefore cannot *remove* an old tag — changing the tag scheme
-> needs a deep wipe (empty the MinIO bucket + truncate ClickHouse) first. This
-> only bites when you change the data model, never during normal imports.
+`CCUSAGE_GRANULARITY=daily` for one trace per calendar day instead (keyed by
+`host|source|<date>`, no sessionId/project).
+
+### Windows, deltas and the state file
+
+v4 observations are **immutable**: one complete span per window, exported once —
+the server no longer upserts by id (re-ingesting an id keeps the earlier record or
+duplicates it). Instead of re-sending the rolling window every run:
+
+- the first run ships a session's **full totals** as a single generation span
+  covering `[firstActivity, lastActivity]`;
+- each later run ships only a **delta span per model** — the usage accrued since
+  the previous ship, over `[last shipped end, current end]`;
+- a session whose totals did not change ships **nothing** (the hourly run
+  collapses to a few spans for whatever actually moved).
+
+The "previous ship" benchmark lives in a local **state file**
+(`ship-state.json` next to the run log; override with `TOKEN_USAGE_STATE_FILE`):
+per session and model it stores the last-shipped cumulative totals and window
+count. Because ccusage's counts are **cumulative per session**, delta vs. that
+baseline is exactly the new window's usage — so a machine offline for a week
+backfills the whole gap on its next run, and the dashboard totals equal the sum
+of the windows, each priced at its own time.
+
+Consequences to know:
+
+- **Don't delete the state file while the Langfuse data stays.** A lost baseline
+  makes the next run re-ship the window's sessions as first-seen: spans with new
+  ids land *next to* the old ones → double-counting for anything that changed
+  since. Wiping Langfuse *and* state (deep wipe) is the supported reset;
+  re-backfill with `token-usage --since-days 300 --reship-all`.
+- The state file never shrinks (±150 bytes per session) — a year of heavy use is
+  a few MB. That is cheaper than the alternative: pruning a baseline that is
+  still referenced would silently revive the double-ship problem above.
+- A re-run of a *failed* ship recomputes the identical windows **with identical
+  span ids** (nothing was persisted), and the server keeps its earlier identical
+  records — that is the deliberate crash-safety ordering: ship, then persist.
 
 ## Cost is computed by Langfuse, not ccusage
 
-The shim sends **only token counts** (`usageDetails`) and deliberately does
-**not** send `costDetails`. Langfuse computes cost itself = Σ over each token
-type of `tokens × that type's price`, using its own model-price table.
+The shim sends **only token counts** (`langfuse.observation.usage_details`)
+and deliberately does **not** send `cost_details`. Langfuse computes cost itself
+= Σ over each token type of `tokens × that type's price`, using its own
+model-price table.
 
 Why let Langfuse price instead of forwarding ccusage's cost:
 
@@ -72,8 +102,8 @@ Why let Langfuse price instead of forwarding ccusage's cost:
 
 Trade-off to be aware of: a price that is **missing at ingestion** yields `0`,
 and adding it later does **not** retroactively recompute stored observations —
-re-ship those days (idempotent) to apply the new price. The rolling hourly
-window self-heals recent days.
+Langfuse v4 observations are immutable. Re-ship those days (`--reship-all`
+after wiping, then `--since-days N`) to apply the new price.
 
 ## Token caching is input-side
 
@@ -125,9 +155,9 @@ by source while the model is priced correctly as `gpt-5.5`.
 ## Multiple machines
 
 Each machine should set a distinct `TOKEN_USAGE_HOSTNAME` (e.g.
-`lwa002-windows`, `lwa002-wsl2`). The hostname becomes the trace's **`userId`**,
-so the **Users** view breaks spend down per machine and any panel can group by
-user. Windows (Claude Code / codex) and WSL2 keep separate logs, so their data
+`lwa002-windows`, `lwa002-wsl2`). The hostname becomes the trace's **user
+id** (set on every observation in v4), so the **Users** view breaks spend down
+per machine and any panel can group by user. Windows (Claude Code / codex) and WSL2 keep separate logs, so their data
 is genuinely distinct, not duplicated — provided WSL2's ccusage reads its own
 `~/.claude`, not the Windows logs via `/mnt/c` (check with
 `ccusage claude session --json --since <date>`).
@@ -143,8 +173,17 @@ is genuinely distinct, not duplicated — provided WSL2's ccusage reads its own
 
 ## Backfilling history
 
-`CCUSAGE_SINCE_DAYS` controls how many days back each run ships (default 14).
+`CCUSAGE_SINCE_DAYS` bounds what ccusage is asked for each run (default 14).
+Because the state file already dedupes anything shipped, a wider window's only
+cost is ccusage runtime — the data itself ships only if it is new or grew.
 For a one-off backfill use the flag: `token-usage --since-days 300` (or
 `--since 2026-01-01`). ccusage only has whatever history is in the machine's
-local logs, so a wide window just ships everything available; missing days
-simply ship `0`. Re-running is safe (idempotent, see above).
+local logs, so a wide window just ships everything available; missing days ship
+nothing. Re-running a backfill is a no-op.
+
+After a **deep wipe of the Langfuse project's data**, clear the state file (or
+point `TOKEN_USAGE_STATE_FILE` at a fresh path) and re-ship with
+`token-usage --since-days 300 --reship-all` — with a wiped server but intact
+state, every delta computes to zero and a plain backfill would re-ship nothing.
+For the same reason: never run `--reship-all` against a server that still has
+the data — that double-counts.
diff --git a/docs/design.md b/docs/design.md
index 5f2428b..50be254 100644
--- a/docs/design.md
+++ b/docs/design.md
@@ -4,38 +4,62 @@
 
 ```
 [PC A — Windows]                          [Home K8s cluster]
-[PC B — WSL2]        ccusage daily        ┌─────────────────────────┐
-[PC C — Ubuntu]      --json --since=…     │  Langfuse               │
+[PC B — WSL2]        ccusage session        ┌─────────────────────────┐
+[PC C — Ubuntu]      --json --since=…     │  Langfuse v4             │
        │                                  │  (HelmRelease in        │
        │  HTTPS POST                      │   flux-home repo)       │
-       │  /api/public/ingestion           │                         │
+       │  /api/public/otel/v1/traces     │                         │
        └──────────►  langfuse.lwa.dk ────► │  Postgres + ClickHouse  │
                      (or langfuse.factus.dk) │  + MinIO + Redis      │
                                           └─────────────────────────┘
 ```
 
 Each machine runs `ccusage` locally to read its own AI-tool session logs and
-POSTs the aggregated daily numbers to Langfuse. Nothing leaves the machine
-except the daily token/cost aggregates.
+ships the aggregates to Langfuse over the OpenTelemetry ingestion endpoint
+(OTLP/HTTP, JSON). Nothing leaves the machine except the per-model token
+aggregates.
 
 ## Data model
 
 `ccusage` produces aggregates (per-day / per-session / per-5h totals — never
-per-request data). By default the shim maps each ccusage **session** to:
+per-request data). By default the shim maps each ccusage **session** onto the
+Langfuse v4 "observations-first" data model:
 
-- **one Langfuse trace** per session — id
-  `ccusage-<host>-<source>-sess-<sessionId>`, mapped onto Langfuse's
-  first-class fields: `userId` = host (Users view), `sessionId` = the ccusage
-  session (Sessions view), `name` = `ccusage:<source>`. The only tag is the
-  project (a machine-independent basename, so the same project unifies across
-  machines); the full project path stays in metadata.
-- **one generation per model**, carrying token counts in Langfuse v3
-  `usageDetails` (input / output / cache-creation / cache-read).
+- **one trace per session** — realized as one **root span** (a trace in v4 is
+  its root observation; there is no separately-ingested trace entity). The
+  span id, trace id and all trace-level attributes are derived
+  deterministically from `host|source|sessionId`, and every span carries the
+  first-class `langfuse.session.id` = the ccusage session, so the Sessions
+  view groups the session's windows (window spans share the session id).
+- **one generation span per model window** — carrying that window's token counts
+  as `langfuse.observation.usage_details` (input / output / cache-creation /
+  cache-read), keyed the way Langfuse's price table expects.
 
 Cost is left to Langfuse to compute from those token counts × its dated model
-pricing. Ids are deterministic, so re-running upserts instead of duplicating.
-`CCUSAGE_GRANULARITY=daily` switches to one trace per calendar day instead. The
-full details — cache-token pricing, per-source model naming, multi-machine
+pricing. **Observations are immutable in v4** — one complete span per window,
+exported once — so the first run ships a session's full totals and every later
+run ships only a *delta* span per model (usage accrued since the previous ship).
+A small per-machine **state file** (`ship-state.json`, next to the run log;
+override with `TOKEN_USAGE_STATE_FILE`) remembers the last-shipped totals:
+unchanged data ships nothing at all — the hourly run collapses to a handful of
+spans for whatever actually moved. `CCUSAGE_GRANULARITY=daily` switches to one
+trace per calendar day instead.
+
+> **Why OTel?** The legacy batch API (`POST /api/public/ingestion`) is gone on
+> modern Langfuse: deployments on the v4 default write mode (`events_only`)
+> reject it entirely, and Langfuse Cloud sunsets it on 2026-11-16. The OTel
+> endpoint (`POST /api/public/otel/v1/traces`) has existed since Langfuse 3.22,
+> so the same shim speaks to both old and new servers. Two things select the
+> fast path on v4: the `x-langfuse-ingestion-version: 4` request header (write
+> straight into the new immutable `events_full` table, visible immediately
+> instead of ~15 minutes later) and client-side attribute propagation — user,
+> session, trace name, tags and metadata copied onto *every* span, which is what
+> lets v4 skip the read-time joins/deduplication behind its faster dashboards
+> ([Langfuse v4 changelog](https://langfuse.com/changelog/2026-08-17-langfuse-v4)).
+> The shim mirrors what the current Langfuse SDKs (Python ≥ 4.7.0/v5, JS/TS ≥
+> 5.4.0) put on the wire, without taking the SDK dependency.
+
+The full details — cache-token pricing, per-source model naming, multi-machine
 hostnames — are in [cost-and-tokens.md](cost-and-tokens.md).
 
 ## Why not LiteLLM or a proxy
@@ -51,14 +75,14 @@ You can — and at some point you probably should, because ccusage data is
 aggregates, not traces, and Langfuse's trace model is a mild mismatch. We still
 start with Langfuse because it gives one pane of glass for all LLM-related work
 (including future per-trace data from real apps), and the extra fit cost is one
-half-empty observation per day per source.
+small synthetic trace per session or day per source.
 
 ## Repository layout
 
 | Path | Purpose |
 | :--- | :--- |
-| `shim/ccusage-ship.py` | The shim. Reads `ccusage <source> daily --json` for each configured source and POSTs to Langfuse. Idempotent. |
-| `shim/test_ccusage_ship.py` | Tests guarding the Langfuse batch format (usageDetails, model naming, ids, tags). |
+| `shim/ccusage-ship.py` | The shim. Reads `ccusage <source> session --json` for each configured source and ships OTLP spans to Langfuse. Delta-based: unchanged data ships nothing. |
+| `shim/test_ccusage_ship.py` | Tests guarding the OTel span format (usageDetails, model naming, ids, tags, attribute propagation, delta state). |
 | `shim/.env.example` | Config template. |
 | `installers/windows/install.ps1` | Clone-based Windows install (also run by the Chocolatey package): shim + Scheduled Task. |
 | `installers/ubuntu/install.sh` | Clone-based Linux/WSL2 install: shim + systemd user timer. |
diff --git a/docs/setup.md b/docs/setup.md
index d6cc32c..3279f01 100644
--- a/docs/setup.md
+++ b/docs/setup.md
@@ -1,6 +1,6 @@
 # Setup & scheduling
 
-Each machine runs `ccusage` locally and ships daily aggregates to your
+Each machine runs `ccusage` locally and ships per-session aggregates to your
 Langfuse. Pick a package manager — each one installs the shim, pins `ccusage`,
 and (except Nix) can set up an hourly importer. Then drop your Langfuse keys in
 a `.env` and start the timer.
@@ -88,14 +88,18 @@ TOKEN_USAGE_HOSTNAME=my-desktop-wsl     # see "One machine, two installs" below
 Verify before scheduling:
 
 ```bash
-token-usage --dry-run                   # print the batch, don't send
+token-usage --dry-run                   # print the OTLP request, don't send
 ```
 
 ## Running & backfilling
 
-The timer ships a rolling `CCUSAGE_SINCE_DAYS` window each run (idempotent —
-re-shipping a day upserts, never duplicates). A wider window backfills gaps if
-the machine was offline; the default 14 covers a week or two of downtime.
+Each scheduled run asks ccusage for the rolling `CCUSAGE_SINCE_DAYS` window
+and ships only **what changed** since the last successful run: a tiny local
+state file tracks the last-shipped totals per session/model, new usage lands
+as one small delta span each, and unchanged data produces no traffic at all. A
+wider window backfills gaps if the machine was offline — ccusage's counts are
+cumulative, so the next run's delta covers the entire gap; the default 14
+covers observation gaps without bloating ccusage runtime.
 
 For a one-off historical backfill:
 
@@ -106,6 +110,20 @@ token-usage --since 2026-01-01          # from an exact date
 
 ccusage only has whatever history is in the machine's local logs, so a wide
 window just ships everything available; days with no data ship nothing.
+Re-running a backfill is a no-op.
+
+**After wiping the Langfuse project's data**, also reset the local state (delete
+`ship-state.json` — or set `TOKEN_USAGE_STATE_FILE` to a fresh path) and re-ship
+with `--reship-all`:
+
+```bash
+token-usage --since-days 300 --reship-all   # re-import from scratch
+```
+
+With intact state a plain re-backfill computes every delta to zero and ships
+nothing; with intact Langfuse data a `--reship-all` **double-counts**. The pair
+(wipe server + `--reship-all`) is the supported "import from scratch" path
+— the same one to use after changing the tag/data model.
 
 ## One machine, two installs (Windows + WSL2)
 
diff --git a/flake.nix b/flake.nix
index 45f7106..fbb0a37 100644
--- a/flake.nix
+++ b/flake.nix
@@ -1,5 +1,5 @@
 {
-  description = "token-usage — ship ccusage daily aggregates to Langfuse";
+  description = "token-usage — ship ccusage token aggregates to Langfuse";
 
   inputs = {
     nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.05";
diff --git a/installers/ubuntu/install.sh b/installers/ubuntu/install.sh
index 0f61f0a..dd1fc57 100644
--- a/installers/ubuntu/install.sh
+++ b/installers/ubuntu/install.sh
@@ -152,7 +152,7 @@ esac
 # 6. systemd user units.
 cat > "$UNIT_DIR/ccusage-ship.service" <<EOF
 [Unit]
-Description=Ship ccusage daily aggregates to Langfuse
+Description=Ship ccusage token aggregates to Langfuse
 After=network-online.target
 Wants=network-online.target
 
diff --git a/packaging/chocolatey/token-usage.nuspec b/packaging/chocolatey/token-usage.nuspec
index 4212b3f..8834dcd 100644
--- a/packaging/chocolatey/token-usage.nuspec
+++ b/packaging/chocolatey/token-usage.nuspec
@@ -14,11 +14,11 @@
     <docsUrl>https://github.com/FactusConsulting/token-usage/blob/main/README.md</docsUrl>
     <bugTrackerUrl>https://github.com/FactusConsulting/token-usage/issues</bugTrackerUrl>
     <tags>ccusage langfuse llm token-usage observability</tags>
-    <summary>Ship ccusage daily aggregates to a self-hosted Langfuse instance</summary>
+    <summary>Ship ccusage token aggregates to a self-hosted Langfuse instance</summary>
     <description>
 Cross-machine LLM token-usage tracking. Installs the token-usage shim plus a
-Scheduled Task that runs ccusage hourly and ships daily aggregates to a
-self-hosted Langfuse instance.
+Scheduled Task that runs ccusage hourly and ships per-session aggregates to
+a self-hosted Langfuse instance (via its OpenTelemetry ingestion endpoint).
 
 Install from the public Chocolatey feed hosted on this repo's GitHub Pages
 (see the README for the `choco source add` command).
diff --git a/packaging/homebrew/token-usage.rb b/packaging/homebrew/token-usage.rb
index d38c865..42a6145 100644
--- a/packaging/homebrew/token-usage.rb
+++ b/packaging/homebrew/token-usage.rb
@@ -9,7 +9,7 @@
 # Public release: the tarball is fetched anonymously from the GitHub release
 # assets — no token needed.
 class TokenUsage < Formula
-  desc "Ship ccusage daily aggregates to a self-hosted Langfuse instance"
+  desc "Ship ccusage token aggregates to a self-hosted Langfuse instance"
   homepage "https://github.com/FactusConsulting/token-usage"
   url "https://github.com/FactusConsulting/token-usage/releases/download/v__VERSION__/token-usage-__VERSION__.tar.gz"
   sha256 "__SHA256__"
diff --git a/shim/.env.example b/shim/.env.example
index 99507cf..c830fca 100644
--- a/shim/.env.example
+++ b/shim/.env.example
@@ -11,9 +11,10 @@ LANGFUSE_SECRET_KEY=sk-lf-REPLACE-ME
 CCUSAGE_SOURCES=claude,codex,openclaw,pi,copilot,gemini
 
 # --- Optional ---
-# How many days back each scheduled run (re-)ships. Upserts in Langfuse, so a
-# wider window just backfills gaps without duplicating — bump it if the machine
-# is sometimes offline for a while. Default is 14.
+# How many days of history each scheduled run considers. Shipping is
+# delta-based (only usage that changed since the last run is sent), so a
+# wider window just costs ccusage runtime while an offline machine backfills
+# its gap on the next run. Default is 14.
 CCUSAGE_SINCE_DAYS=14
 
 # Trace granularity: "session" (default) groups by ccusage session, so you can
@@ -31,6 +32,15 @@ CCUSAGE_SINCE_DAYS=14
 # URL per machine so you know which one went quiet.
 # HEARTBEAT_URL=https://hc.example.com/ping/REPLACE-ME
 
+# The delta-state file remembers the last-shipped totals per session so a run
+# ships only what changed since the last one. Default location:
+#   %LOCALAPPDATA%\token-usage\ship-state.json   (Windows)
+#   ~/.local/state/token-usage/ship-state.json  (Linux/macOS/WSL2)
+# Don't delete it while the Langfuse data lives — and after wiping the
+# Langfuse project, delete it and run `token-usage --since-days 300
+# --reship-all` to re-import from scratch.
+# TOKEN_USAGE_STATE_FILE=/custom/path/ship-state.json
+
 # If set to "1", print the batch instead of POSTing. Use for first-time
 # validation, then unset.
 # TOKEN_USAGE_DRY_RUN=1
diff --git a/shim/ccusage-ship.py b/shim/ccusage-ship.py
index c2b0092..ec1ed1d 100644
--- a/shim/ccusage-ship.py
+++ b/shim/ccusage-ship.py
@@ -1,9 +1,33 @@
 """Ship ccusage usage to a self-hosted Langfuse instance.
 
 Reads `ccusage <source> <granularity> --json --since=<since>` for each
-configured source, then upserts one Langfuse trace per session (default) — or
-per day — and one generation observation per model. Re-runs are idempotent
-because Langfuse's ingestion API treats `id` as the stable upsert key.
+configured source, then ships one Langfuse trace per session (default) — or
+per day — and one generation observation per model window.
+
+Ingestion follows the Langfuse v4 ("observations-first") model, mirroring what
+the current Langfuse SDKs (Python >= 4.7.0 / v5, JS/TS >= 5.4.0) do on the
+wire:
+
+  * Spans go to the OpenTelemetry endpoint `POST /api/public/otel/v1/traces`
+    (OTLP over HTTP, JSON encoding) instead of the legacy batch API, which v4
+    deployments running the default `events_only` write mode reject — and which
+    Cloud sunsets on 2026-11-16. Langfuse >= 3.22 accepts the OTel endpoint,
+    so the same shim works against older self-hosted v3 servers too.
+  * The request carries `x-langfuse-ingestion-version: 4`, so writes land in
+    the new immutable `events_full` table directly instead of the ~15-minute
+    staging pipeline (that header is why Langfuse tells you to upgrade the SDK
+    — this shim IS the upgrade).
+  * Trace-level attributes (user, session, trace name, tags, metadata) are
+    propagated *client-side onto every span*, which is what lets v4 skip the
+    read-time joins/deduplication behind its faster dashboards.
+  * Observations are immutable and exported once: v4 no longer upserts by id
+    (re-ingesting a span id keeps the earlier record or duplicates). So
+    instead of re-shipping a whole rolling window every run, the first run
+    ships a session's full totals and later runs ship only a *delta* span per
+    model (usage accrued since the previous ship). A small local state file
+    remembers the last-shipped totals, so an unchanged rolling window ships
+    nothing at all — the hourly timer sends a handful of spans, not days of
+    re-hashed data.
 
 Configuration comes from environment variables. They can be `export`ed by the
 shell/cron/systemd unit, or written to a `.env` that this script picks up via
@@ -15,11 +39,16 @@ The config-dir copy (1) is the durable one: it works from any cwd and survives
 a `brew upgrade`, which wipes the copy shipped next to the script.
 
 CLI flags (all optional; without them the env-var defaults apply):
-    --since-days N        (re-)ship the last N days; overrides CCUSAGE_SINCE_DAYS
-    --since YYYY-MM-DD     (re-)ship since an exact date
+    --since-days N        ship the last N days; overrides CCUSAGE_SINCE_DAYS
+    --since YYYY-MM-DD     ship since an exact date
     --granularity G       "session" (default) or "daily"; overrides
                           CCUSAGE_GRANULARITY
-    --dry-run             print the batch instead of POSTing
+    --reship-all          ignore the per-session state and (re-)ship every row
+                          in the window from scratch. Use after wiping the
+                          Langfuse project's data — with intact state AND data
+                          a reship would double-count, with only one of them
+                          it is a no-op.
+    --dry-run             print the OTLP request instead of POSTing
 e.g. a one-off backfill from anywhere:  token-usage --since-days 300
 
 Env vars:
@@ -28,15 +57,23 @@ Env vars:
     LANGFUSE_SECRET_KEY    sk-lf-...                     (required)
     CCUSAGE_SOURCES        comma-separated list, e.g.
                            "claude,codex,openclaw,copilot,gemini" (required)
-    CCUSAGE_SINCE_DAYS     how many days of history to (re-)ship per run.
-                           Default 14 — wide enough that a machine offline for
-                           a week or two backfills the gap on its next run,
-                           without ballooning request volume (upserts dedupe).
+    CCUSAGE_SINCE_DAYS     how many days of history to cover per run. Default
+                           14 — the window only bounds what ccusage is asked
+                           for; the state file dedupes anything already
+                           shipped, so a wide window's only cost is ccusage
+                           runtime. A machine offline for a week backfills the
+                           whole gap on its next run.
     CCUSAGE_GRANULARITY    "session" (default) or "daily". Session groups one
-                           trace per ccusage session (tagged with its project);
-                           daily groups one trace per calendar day.
-    TOKEN_USAGE_HOSTNAME   override the hostname used as the trace
+                           trace per ccusage session (tagged with its
+                           project); daily groups one trace per calendar day.
+    TOKEN_USAGE_HOSTNAME   override the hostname used as the user id and trace
                            grouping key (default: socket.gethostname()).
+    TOKEN_USAGE_STATE_FILE optional override for the delta-state file path
+                           (default: %LOCALAPPDATA%\\token-usage\\ship-state.json
+                           on Windows, $XDG_STATE_HOME/token-usage/
+                           (default ~/.local/state/token-usage/) elsewhere).
+                           Delete it only together with a Langfuse wipe,
+                           then `--reship-all`.
     HEARTBEAT_URL          optional dead-man's-switch monitor URL (Uptime
                            Kuma push, healthchecks.io, …), pinged with a GET
                            on a fully successful run only. A missing ping —
@@ -45,7 +82,7 @@ Env vars:
                            URL per machine; the ping never fails the run.
     TOKEN_USAGE_DRY_RUN    if set to "1", print what would be POSTed
                            instead of sending. Useful for first-time
-                           validation.
+                           validation. The state file is not touched.
 
 Exit codes:
     0  success (all source/day combinations ingested or already up to date)
@@ -56,6 +93,7 @@ from __future__ import annotations
 
 import argparse
 import functools
+import hashlib
 import json
 import os
 import re
@@ -70,9 +108,23 @@ from typing import Any
 
 import requests
 
+__version__ = "2.0.0"
+
 REQUIRED_ENV = ("LANGFUSE_HOST", "LANGFUSE_PUBLIC_KEY", "LANGFUSE_SECRET_KEY",
                 "CCUSAGE_SOURCES")
 
+# Langfuse's OTLP/HTTP traces endpoint (spec: /v1/traces under the OTel root).
+# Supported since Langfuse 3.22; the only real-time write path on v4.
+_OTEL_TRACES_PATH = "/api/public/otel/v1/traces"
+
+# Sent with every export, exactly like the current Langfuse SDKs do. On a v4
+# server it selects the direct write into the immutable events tables (no
+# ~15-minute staging delay); on anything older the header is ignored.
+_INGESTION_VERSION = "4"
+
+# OTLP/HTTP payloads are chunks of complete spans; keep each request modest.
+_SPANS_PER_REQUEST = 100
+
 
 def _config_dir() -> Path:
     """Durable per-user config dir for token-usage (XDG-aware)."""
@@ -208,33 +260,143 @@ def _cache_read_key(model: str) -> str:
     return "input_cache_read"
 
 
-def _usage_details(model: str, bd: dict[str, Any]) -> dict[str, int]:
-    """Token counts for one model's generation, keyed the way Langfuse's price
-    table for that provider expects."""
+def _usage_details(model: str, bd: dict[str, int]) -> dict[str, int]:
+    """Token counts for one model's generation window, keyed the way
+    Langfuse's price table for that provider expects."""
     return {
-        "input": int(bd.get("inputTokens", 0)),
-        "output": int(bd.get("outputTokens", 0)),
+        "input": int(bd.get("input", 0)),
+        "output": int(bd.get("output", 0)),
         # Anthropic charges a premium for cache writes; OpenAI does not price
         # them at all, and ccusage reports 0 there, so this key is harmless on
         # non-Anthropic models.
-        "cache_creation_input_tokens": int(bd.get("cacheCreationTokens", 0)),
-        _cache_read_key(model): int(bd.get("cacheReadTokens", 0)),
+        "cache_creation_input_tokens": int(bd.get("cache_creation", 0)),
+        _cache_read_key(model): int(bd.get("cache_read", 0)),
     }
 
 
-def _build_batch(rows: list[dict[str, Any]], host: str, source: str,
-                 granularity: str = "session") -> list[dict[str, Any]]:
-    """Map ccusage rows to a Langfuse ingestion batch.
+# ---------------------------------------------------------------------------
+# Delta state — v4 observations are immutable, so "what changed since the last
+# ship" is tracked locally instead of re-sending the window for upserting.
+# ---------------------------------------------------------------------------
 
-    granularity is "session" (default) or "daily":
-      * session — one trace per ccusage sessionId, timestamped at the session's
-        first activity and tagged with its project, so you can see which
-        session / project drove the spend.
-      * daily — one trace per calendar day.
+def _state_path() -> Path:
+    override = os.environ.get("TOKEN_USAGE_STATE_FILE")
+    if override:
+        return Path(override)
+    if sys.platform == "win32":
+        base = os.environ.get("LOCALAPPDATA") or str(Path.home() / "AppData" / "Local")
+        return Path(base) / "token-usage" / "ship-state.json"
+    xdg = os.environ.get("XDG_STATE_HOME")
+    base = Path(xdg) if xdg else Path.home() / ".local" / "state"
+    return base / "token-usage" / "ship-state.json"
+
+
+def _state_load() -> dict[str, Any]:
+    path = _state_path()
+    try:
+        data = json.loads(path.read_text(encoding="utf-8"))
+    except FileNotFoundError:
+        return {}
+    except (OSError, ValueError):
+        # Unreadable/corrupt state: treat as empty rather than refusing to
+        # ship. The consequence is a re-ship of the window's rows as first-seen
+        # (with fresh per-window span ids — v4 keeps whatever it already has
+        # and appends), so flag it loudly for the operator.
+        sys.stderr.write(
+            f"[ccusage-ship] state file {path} unreadable; re-shipping rows "
+            f"in the window as first-seen (check for double-counting!)\n")
+        return {}
+    return data if isinstance(data, dict) else {}
+
+
+def _state_save(state: dict[str, Any]) -> None:
+    path = _state_path()
+    path.parent.mkdir(parents=True, exist_ok=True)
+    tmp = path.with_name(path.name + ".tmp")
+    tmp.write_text(json.dumps(state, sort_keys=True), encoding="utf-8")
+    os.replace(tmp, path)
+
+
+# ---------------------------------------------------------------------------
+# OTLP/HTTP-JSON helpers
+# ---------------------------------------------------------------------------
+
+_EPOCH = datetime(1970, 1, 1, tzinfo=timezone.utc)
+
+
+def _to_nan(ts: str) -> int:
+    """ISO-8601 timestamp -> epoch nanoseconds (OTel span clock). Naive
+    timestamps are read as UTC. Python 3.10's fromisoformat rejects the `Z`
+    suffix, so normalize first."""
+    dt = datetime.fromisoformat(ts.replace("Z", "+00:00"))
+    if dt.tzinfo is None:
+        dt = dt.replace(tzinfo=timezone.utc)
+    delta = dt - _EPOCH
+    return (delta.days * 86_400 + delta.seconds) * 1_000_000_000 + delta.microseconds * 1_000
+
+
+def _hash_id(seed: str, hex_chars: int) -> str:
+    """Deterministic OTel id: trace ids are 16 bytes (32 hex chars), span ids
+    8 bytes (16 hex). Deterministic ids keep re-runs of a *failed* ship a
+    no-op: the recomputed spans carry the same ids as the ones already
+    ingested, and a v4 server keeps its earlier complete record."""
+    return hashlib.sha256(seed.encode("utf-8")).hexdigest()[:hex_chars]
+
+
+def _sattr(key: str, value: str) -> dict[str, Any]:
+    """One string-valued OTLP attribute."""
+    return {"key": key, "value": {"stringValue": value}}
+
+
+def _jattr(key: str, value: Any) -> dict[str, Any]:
+    """One attribute whose value is JSON-encoded inline — the shape the v5
+    Langfuse SDKs use for usage/cost/metadata, so the server decodes it."""
+    return {"key": key, "value": {"stringValue": json.dumps(value)}}
+
+
+def _tags_attr(tags: list[str]) -> dict[str, Any]:
+    return {"key": "langfuse.trace.tags",
+            "value": {"arrayValue": {"values": [{"stringValue": t}
+                                                for t in tags]}}}
 
-    Either way each trace gets one generation-create event per model, carrying
-    token counts in Langfuse v3 `usageDetails` (incl. cache tokens); cost is
-    left to Langfuse to compute from its dated model pricing.
+
+def _trace_attrs(source: str, host: str, tags: list[str],
+                 metadata: dict[str, Any],
+                 session_id: str | None = None) -> list[dict[str, Any]]:
+    """Trace-level attributes, copied onto EVERY span in the trace.
+
+    This client-side propagation is the point of the v4 data model: v4
+    aggregates over per-observation rows, so an attribute that lives only on
+    the root simply isn't there when filtering/grouping by it. The latest
+    Langfuse SDKs copy these attributes onto every span before export, and
+    that client-side propagation (not just the endpoint change) is what makes
+    the observations-first model fast and correct for this data.
+    """
+    attrs = [
+        _sattr("langfuse.trace.name", f"ccusage:{source}"),
+        _sattr("langfuse.user.id", host),
+        _sattr("langfuse.version", __version__),
+        _tags_attr(tags),
+    ]
+    if session_id:
+        # The first-class Sessions-view key, on every span like the rest.
+        attrs.append(_sattr("langfuse.session.id", session_id))
+    # Metadata values are JSON-encoded like the v5 SDKs encode them (strings
+    # included), which keeps "6" and 6 distinguishable on the server side.
+    # None-valued keys are skipped, mirroring the SDKs (an unset key is not
+    # written, not written as JSON null).
+    attrs += [_jattr(f"langfuse.trace.metadata.{k}", v)
+              for k, v in metadata.items() if v is not None]
+    return attrs
+
+
+# ccusage's raw token buckets -> our state buckets; the provider-specific
+# cache-read key naming happens at emit time (_usage_details).
+_BUCKETS = ("input", "output", "cache_creation", "cache_read")
+
+
+def _breakdowns(row: dict[str, Any], source: str) -> list[tuple[str, dict[str, int]]]:
+    """Per-model raw token buckets for a ccusage row.
 
     ccusage reports per-model breakdowns when `modelBreakdowns` is present
     (claude). When it isn't, the model name still lives elsewhere: codex puts
@@ -242,134 +404,214 @@ def _build_batch(rows: list[dict[str, Any]], host: str, source: str,
     name so Langfuse can price the generation; only if no model name is found
     anywhere do we fall back to the source name.
     """
-    events: list[dict[str, Any]] = []
+    raw = row.get("modelBreakdowns") or []
+    if raw:
+        return [(bd.get("modelName") or "unknown",
+                 {"input": int(bd.get("inputTokens", 0)),
+                  "output": int(bd.get("outputTokens", 0)),
+                  "cache_creation": int(bd.get("cacheCreationTokens", 0)),
+                  "cache_read": int(bd.get("cacheReadTokens", 0))})
+                for bd in raw]
+    # Sources without modelBreakdowns (e.g. codex) still name their model
+    # elsewhere: claude uses `modelsUsed` (a list), codex uses `models` (a
+    # dict keyed by model name). Prefer the real model name so Langfuse can
+    # price it (a generic "codex" label matches no model definition -> cost 0);
+    # fall back to the source name only if neither is present.
+    model_name = (
+        row.get("modelsUsed")
+        or list(row.get("models") or {})
+        or [source]
+    )[0]
+    return [(model_name,
+             {"input": int(row.get("inputTokens", 0)),
+              "output": int(row.get("outputTokens", 0)),
+              "cache_creation": int(row.get("cacheCreationTokens", 0)),
+              "cache_read": int(row.get("cacheReadTokens", 0))})]
+
+
+def _build_spans(rows: list[dict[str, Any]], host: str, source: str,
+                 state: dict[str, Any],
+                 granularity: str = "session",
+                 reship_all: bool = False) -> tuple[list[dict[str, Any]], dict[str, Any]]:
+    """Map ccusage rows to OTLP spans, plus the state records to persist if
+    the shipment succeeds.
+
+    granularity is "session" (default) or "daily":
+      * session — one trace per ccusage sessionId: a root span tagged with its
+        project, plus one generation span per model window.
+      * daily — one trace per calendar day, same structure.
+
+    A "window" is [previous ship end, current end] for rows the state knows,
+    or the row's full [firstActivity, lastActivity] (or the day bounds) for
+    first-seen rows. Totals are cumulative per session, so the delta between
+    consecutive windows is the window's own usage. Those two facts make every
+    exported span complete when it is written — v4's immutability contract —
+    and make unchanged rows produce no traffic at all.
+
+    The state records are returned rather than merged into `state` so the
+    caller can save them only after a successful ship; a failed source leaves
+    its baselines untouched and its next run recomputes identical windows
+    (identical span ids, which the server already has -> dedupe).
+    """
+    spans: list[dict[str, Any]] = []
+    records: dict[str, Any] = {}
     now_iso = datetime.now(timezone.utc).isoformat()
     for row in rows:
-        session_id: str | None = None
         if granularity == "daily":
             date = row.get("date")
             if not date:
                 continue
-            trace_id = f"ccusage-{host}-{source}-{date}"
-            trace_ts = start = f"{date}T00:00:00Z"
-            end = f"{date}T23:59:59Z"
-            metadata = {"host": host, "source": source, "date": date}
+            trace_key = f"{host}|{source}|{date}"
+            start, end = f"{date}T00:00:00Z", f"{date}T23:59:59Z"
+            session_id = None
             tags: list[str] = []
-        else:  # session
+            metadata = {"host": host, "source": source, "date": date}
+        else:
             sid = row.get("sessionId")
             if not sid:
                 continue
             session_id = sid
-            trace_id = f"ccusage-{host}-{source}-sess-{sid}"
-            start = row.get("firstActivity") or now_iso
+            trace_key = f"{host}|{source}|{sid}"
+            start = row.get("firstActivity") or row.get("lastActivity") or now_iso
             end = row.get("lastActivity") or start
-            trace_ts = start
             project = row.get("projectPath")
             label = _project_label(project)
+            tags = [f"project:{label}"] if label else []
             metadata = {"host": host, "source": source, "sessionId": sid,
                         "project": project,
                         "firstActivity": start, "lastActivity": end}
-            # host -> userId, source -> trace name, so the ONLY tag is the
-            # project (a machine-independent label). Keeps the tag picker clean.
-            tags = [f"project:{label}"] if label else []
-
-        # Map our dimensions onto Langfuse's first-class fields: host -> userId
-        # (Users view), source -> name, session -> sessionId (Sessions view).
-        trace_body: dict[str, Any] = {
-            "id": trace_id,
-            "name": f"ccusage:{source}",
-            "timestamp": trace_ts,
-            "userId": host,
-            "metadata": metadata,
-            "tags": tags,
+        # Same attrs on every span — see _trace_attrs.
+        common = _trace_attrs(source, host, tags, metadata, session_id)
+
+        prev = None if reship_all else state.get(trace_key)
+        record: dict[str, Any] = {
+            "end": end,
+            "root": bool(prev.get("root")) if prev else False,
+            "models": dict(prev.get("models") or {}) if prev else {},
         }
-        if session_id:
-            trace_body["sessionId"] = session_id
-        events.append({
-            "id": f"{trace_id}-trace-{int(time.time() * 1000)}",
-            "type": "trace-create",
-            "timestamp": now_iso,
-            "body": trace_body,
-        })
-
-        breakdowns = row.get("modelBreakdowns") or []
-        if not breakdowns:
-            # Sources without modelBreakdowns (e.g. codex) still name their
-            # model elsewhere: claude uses `modelsUsed` (a list), codex uses
-            # `models` (a dict keyed by model name, e.g. {"gpt-5.5": {...}}).
-            # Prefer the real model name so Langfuse can price it (a generic
-            # "codex" label matches no model definition -> cost 0); fall back
-            # to the source name only if neither is present.
-            model_name = (
-                row.get("modelsUsed")
-                or list(row.get("models") or {})
-                or [source]
-            )[0]
-            breakdowns = [{
-                "modelName": model_name,
-                "inputTokens": row.get("inputTokens", 0),
-                "outputTokens": row.get("outputTokens", 0),
-                "cacheCreationTokens": row.get("cacheCreationTokens", 0),
-                "cacheReadTokens": row.get("cacheReadTokens", 0),
-            }]
-
-        for bd in breakdowns:
-            model = bd.get("modelName") or "unknown"
-            gen_id = f"{trace_id}-gen-{model}"
-            events.append({
-                "id": f"{gen_id}-evt-{int(time.time() * 1000)}",
-                "type": "generation-create",
-                "timestamp": now_iso,
-                "body": {
-                    "id": gen_id,
+        trace_id = _hash_id(f"trace|{trace_key}", 32)
+        root_id = _hash_id(f"root|{trace_key}", 16)
+
+        # Root span ("the trace" in v4, where a trace is its root
+        # observation). Emitted once per trace — re-exporting a span id is
+        # undefined-ish on v4 and the immutable model has no updates, so a
+        # growing session's tail ends up on its new child windows instead of a
+        # re-timed root.
+        if not record["root"]:
+            spans.append({
+                "traceId": trace_id,
+                "spanId": root_id,
+                "name": f"ccusage:{source}",
+                "kind": 1,
+                "startTimeUnixNano": str(_to_nan(start)),
+                "endTimeUnixNano": str(_to_nan(end)),
+                "attributes": common + [_sattr("langfuse.observation.type", "span")],
+            })
+            record["root"] = True
+
+        for model, cur in _breakdowns(row, source):
+            mprev = record["models"].get(model)
+            base = mprev["totals"] if mprev else {b: 0 for b in _BUCKETS}
+            delta = {b: max(0, cur[b] - base[b]) for b in _BUCKETS}
+            if any(delta.values()):
+                # The window: from where the last ship ended (first-seen rows
+                # cover the whole session) to the row's current end. `n`
+                # numbers the windows of this (session, model) so two windows
+                # with identical bounds (possible in daily mode, where a row
+                # carries only a date) cannot collide on a span id.
+                n = mprev["n"] if mprev else 0
+                w_start = (prev.get("end") if prev and prev.get("end")
+                           else start)
+                gen_id = _hash_id(f"gen|{trace_key}|{model}|{w_start}|{end}|{n}", 16)
+                spans.append({
                     "traceId": trace_id,
+                    "spanId": gen_id,
+                    "parentSpanId": root_id,
                     "name": f"{source}:{model}",
-                    "model": model,
-                    "startTime": start,
-                    "endTime": end,
-                    # usageDetails (Langfuse v3) makes every token type
-                    # first-class: cache tokens count toward the totals and
-                    # show up in "Usage by type", instead of being buried in
-                    # metadata where Langfuse ignores them. Langfuse sums these
-                    # for the trace's total tokens. The cache_read bucket
-                    # dwarfs input/output, so this is the difference between
-                    # the dashboard undercounting by ~100x and being accurate.
-                    #
-                    # The cache-read key is provider-specific — see
-                    # _cache_read_key.
-                    "usageDetails": _usage_details(model, bd),
-                    # No costDetails: Langfuse computes cost itself from these
-                    # token counts x its dated model prices (historically
-                    # correct), and leaves self-hosted models with no price
-                    # definition at 0 instead of a bogus number.
-                },
-            })
-    return events
+                    "kind": 1,
+                    "startTimeUnixNano": str(_to_nan(w_start)),
+                    "endTimeUnixNano": str(_to_nan(end)),
+                    "attributes": common + [
+                        _sattr("langfuse.observation.type", "generation"),
+                        _sattr("langfuse.observation.model.name", model),
+                        # Same usageDetails the legacy batch API took, as the
+                        # JSON string the OTel mapping defines. `input` /
+                        # `output` / cache buckets stay first-class, so every
+                        # token type counts toward totals and (crucially for
+                        # codex) the cache-read tokens price under the right
+                        # per-provider key — see _cache_read_key. No
+                        # costDetails: Langfuse computes cost itself from
+                        # these token counts x its dated model prices, and
+                        # leaves unpriced models at 0 instead of a bogus
+                        # number.
+                        _jattr("langfuse.observation.usage_details",
+                               _usage_details(model, delta)),
+                    ],
+                })
+                record["models"] = dict(record["models"])
+                record["models"][model] = {"n": n + 1, "totals": dict(cur)}
+            else:
+                # Nothing new for this model; keep the baseline in step with
+                # whatever ccusage now reports (clamped above if it went
+                # backwards — log corruption or schema changes; never re-ship
+                # the difference).
+                record["models"] = dict(record["models"])
+                record["models"][model] = {"n": mprev["n"] if mprev else 0,
+                                           "totals": dict(cur)}
+        records[trace_key] = record
+    return spans, records
+
+
+def _otlp_request(spans: list[dict[str, Any]]) -> dict[str, Any]:
+    """Wrap spans in the OTLP/HTTP-JSON ExportTraceServiceRequest envelope."""
+    return {
+        "resourceSpans": [{
+            "resource": {"attributes": [
+                _sattr("service.name", "token-usage"),
+                _sattr("service.version", __version__),
+            ]},
+            "scopeSpans": [{
+                "scope": {"name": "token-usage", "version": __version__},
+                "spans": spans,
+            }],
+        }],
+    }
 
 
 def _ship(host_url: str, pk: str, sk: str,
-          batch: list[dict[str, Any]]) -> None:
-    if not batch:
+          spans: list[dict[str, Any]]) -> None:
+    if not spans:
         return
     if os.environ.get("TOKEN_USAGE_DRY_RUN") == "1":
-        print(json.dumps({"batch": batch}, indent=2))
+        print(json.dumps(_otlp_request(spans), indent=2))
         return
-    # Post in chunks so a source with many sessions stays well under Langfuse's
-    # request-size limit; each chunk is an independent ingestion request, and
-    # the deterministic ids mean a retried/overlapping chunk just upserts.
-    for i in range(0, len(batch), 100):
-        chunk = batch[i:i + 100]
-        # Retry transient network failures (the in-cluster gateway occasionally
-        # resets the connection mid-request); deterministic ids make a retried
-        # chunk a safe upsert. Give up after a few tries and let the caller mark
-        # the source failed — the next scheduled run backfills it.
+    # Post in independent requests: OTLP chunks complete spans, a chunk that
+    # fails doesn't invalidate the others, and deterministic span ids make a
+    # retried chunk dedupe against whatever a partially-successful attempt
+    # already ingested.
+    for i in range(0, len(spans), _SPANS_PER_REQUEST):
+        chunk = spans[i:i + _SPANS_PER_REQUEST]
+        # Retry transient network failures (the in-cluster gateway
+        # occasionally resets the connection mid-request). Give up after a
+        # few tries and let the caller mark the source failed — the next
+        # scheduled run recomputes the same windows.
         resp = None
         for attempt in range(4):
             try:
                 resp = requests.post(
-                    f"{host_url}/api/public/ingestion",
+                    f"{host_url}{_OTEL_TRACES_PATH}",
                     auth=(pk, sk),
-                    json={"batch": chunk},
+                    headers={
+                        "Content-Type": "application/json",
+                        # The v4 handshake: with this header the server writes
+                        # our spans straight into the events tables and they
+                        # are visible immediately, not ~15 minutes later.
+                        "x-langfuse-ingestion-version": _INGESTION_VERSION,
+                        "x-langfuse-public-key": pk,
+                        "x-langfuse-sdk-name": "token-usage",
+                        "x-langfuse-sdk-version": __version__,
+                    },
+                    json=_otlp_request(chunk),
                     timeout=30,
                 )
                 break
@@ -379,19 +621,9 @@ def _ship(host_url: str, pk: str, sk: str,
                 time.sleep(2 * (attempt + 1))
         if resp.status_code >= 400:
             sys.stderr.write(
-                f"[ccusage-ship] Langfuse rejected batch: "
+                f"[ccusage-ship] Langfuse rejected export: "
                 f"HTTP {resp.status_code} {resp.text[:500]}\n")
             resp.raise_for_status()
-        # 207 multi-status: the request succeeded but some events may have been
-        # rejected. Surface that instead of silently undercounting.
-        try:
-            errors = (resp.json() or {}).get("errors") or []
-        except ValueError:
-            errors = []
-        if errors:
-            sys.stderr.write(
-                f"[ccusage-ship] {len(errors)} event(s) rejected by Langfuse: "
-                f"{json.dumps(errors[:2])[:400]}\n")
 
 
 def _parse_args(argv: list[str]) -> argparse.Namespace:
@@ -413,10 +645,16 @@ def _parse_args(argv: list[str]) -> argparse.Namespace:
         help="Group traces by session (default) or by day. Overrides "
              "CCUSAGE_GRANULARITY. Session shows which session/project drove "
              "the spend; daily is one trace per calendar day.")
+    p.add_argument(
+        "--reship-all", action="store_true",
+        help="Ship every row in the window as if first seen, ignoring the "
+             "delta state. Use after wiping the Langfuse project's ingested "
+             "data (and clear the state file too); with Langfuse data intact "
+             "this DOUBLE-COUNTS.")
     p.add_argument(
         "--dry-run", action="store_true",
-        help="Print the batch instead of POSTing (same as "
-             "TOKEN_USAGE_DRY_RUN=1).")
+        help="Print the OTLP request instead of POSTing (same as "
+             "TOKEN_USAGE_DRY_RUN=1). Does not touch the state file.")
     return p.parse_args(argv)
 
 
@@ -456,6 +694,7 @@ def main(argv: list[str] | None = None) -> int:
         since = (datetime.now(timezone.utc) - timedelta(days=since_days)
                  ).date().isoformat()
 
+    state = _state_load()
     failures: list[str] = []
     for source in sources:
         try:
@@ -470,17 +709,26 @@ def main(argv: list[str] | None = None) -> int:
             sys.stderr.write(f"[ccusage-ship] {source}: {exc}\n")
             failures.append(source)
             continue
-        batch = _build_batch(rows, host, source, granularity)
+        spans, records = _build_spans(rows, host, source, state,
+                                      granularity, args.reship_all)
         try:
-            _ship(langfuse_host, pk, sk, batch)
+            _ship(langfuse_host, pk, sk, spans)
         except requests.RequestException as exc:
             sys.stderr.write(f"[ccusage-ship] {source}: ship failed: {exc}\n")
             failures.append(source)
             continue
+        # Advance the baselines only for rows whose spans were accepted (ship
+        # raises before these lines otherwise). Crash-safety: {ship, then
+        # persist} — a crash in between replays the same windows with the same
+        # span ids and the server keeps its earlier identical records.
+        dry_run = os.environ.get("TOKEN_USAGE_DRY_RUN") == "1"
+        if not dry_run and (spans or records):
+            state.update(records)
+            _state_save(state)
         unit = "session" if granularity == "session" else "day"
         sys.stderr.write(
-            f"[ccusage-ship] {source}: shipped {len(rows)} {unit}(s), "
-            f"{len(batch)} event(s)\n")
+            f"[ccusage-ship] {source}: {len(rows)} {unit}(s) -> "
+            f"{len(spans)} span(s)\n")
 
     # Heartbeat only on a fully clean run, so the monitor alerts on any failure
     # (including the timer not firing at all). Skipped in dry-run.
diff --git a/shim/test_ccusage_ship.py b/shim/test_ccusage_ship.py
index 0480182..e268d7a 100644
--- a/shim/test_ccusage_ship.py
+++ b/shim/test_ccusage_ship.py
@@ -1,11 +1,20 @@
-"""Tests for the Langfuse batch format produced by ccusage-ship.py.
-
-These guard the exact shape the dashboard depends on — usageDetails (incl.
-cache tokens), no costDetails (Langfuse computes cost), the real model name for
-breakdown-less sources like codex, deterministic ids, and slim tags — for both
-the default session granularity and daily.
+"""Tests for the Langfuse v4 OTel span format produced by ccusage-ship.py.
+
+Langfuse v4 moved to an observations-first data model: spans go to the OTLP
+endpoint instead of the legacy batch API, trace-level attributes (user, session,
+name, tags) must be propagated onto EVERY span client-side, usage rides along
+as a `langfuse.observation.usage_details` JSON string, and observations are
+immutable complete spans exported once (delta windows + local state replace
+upsert-by-id). These tests guard exactly that contract — plus the pricing
+semantics that outlived the v3 wire format: usageDetails keys (incl. the
+provider-specific cache-read key), no costDetails, the real model name for
+breakdown-less sources like codex, deterministic ids, and slim tags — for
+both the default session granularity and daily.
 """
 import importlib.util
+import json
+import os
+import re
 from pathlib import Path
 
 import pytest
@@ -51,6 +60,21 @@ def _session_row():
     }
 
 
+def _grown_session_row():
+    # Same session three quarters of an hour later; only some buckets grew.
+    return {
+        "sessionId": "abc-123",
+        "projectPath": "D--source-whisper-dictate",
+        "firstActivity": "2026-06-10T05:00:00.000Z",
+        "lastActivity": "2026-06-10T07:15:00.000Z",
+        "modelBreakdowns": [{
+            "modelName": "claude-opus-4-8",
+            "inputTokens": 150, "outputTokens": 290,
+            "cacheCreationTokens": 300, "cacheReadTokens": 5500,
+        }],
+    }
+
+
 def _codex_daily_row():
     # codex has no modelBreakdowns; the real model lives in a `models` dict.
     return {
@@ -61,10 +85,49 @@ def _codex_daily_row():
     }
 
 
-def _split(batch):
-    traces = [e for e in batch if e["type"] == "trace-create"]
-    gens = [e for e in batch if e["type"] == "generation-create"]
-    return traces, gens
+def _attribute_map(span):
+    """Key -> value, unwrapping OTLP attribute-value envelopes (incl. arrays)."""
+    out = {}
+    for a in span["attributes"]:
+        val = a["value"]
+        if "stringValue" in val:
+            out[a["key"]] = val["stringValue"]
+        elif "arrayValue" in val:
+            items = []
+            for v in val["arrayValue"]["values"]:
+                if "stringValue" in v:
+                    items.append(v["stringValue"])
+                else:
+                    items.append(v)
+            out[a["key"]] = items
+    return out
+
+
+def _root_and_gens(spans):
+    gens = [s for s in spans
+            if "langfuse.observation.type" in _attribute_map(s)
+            and _attribute_map(s)["langfuse.observation.type"] == "generation"]
+    roots = [s for s in spans
+             if "langfuse.observation.type" in _attribute_map(s)
+             and _attribute_map(s)["langfuse.observation.type"] == "span"]
+    return roots, gens
+
+
+def _usage_details_of(span):
+    return json.loads(_attribute_map(span)["langfuse.observation.usage_details"])
+
+
+def _ship_once(rows, host=HOST, source="claude", granularity="session",
+               state=None, reship_all=False):
+    spans, records = ship._build_spans(
+        rows, host, source, state or {}, granularity, reship_all)
+    return spans, records
+
+
+def _advance(state, records):
+    merged = dict(state)
+    merged.update(records)
+    return merged
 
 
 # --- session (default) -----------------------------------------------------
@@ -72,86 +135,199 @@ def _split(batch):
 def test_session_is_the_default_granularity():
     # No granularity arg -> session: a row with only a date and no sessionId
     # is skipped, while a session row is shipped.
-    assert ship._build_batch([_daily_row()], HOST, "claude") == []
-    assert ship._build_batch([_session_row()], HOST, "claude") != []
-
-
-def test_session_maps_to_native_langfuse_fields():
-    batch = ship._build_batch([_session_row()], HOST, "claude")
-    traces, gens = _split(batch)
-    body = traces[0]["body"]
-    assert body["id"] == "ccusage-test-host-claude-sess-abc-123"
-    assert body["timestamp"] == "2026-06-10T05:00:00.000Z"  # firstActivity
-    # host -> userId, session -> sessionId, source -> name (all native fields)
-    assert body["userId"] == HOST
-    assert body["sessionId"] == "abc-123"
-    assert body["name"] == "ccusage:claude"
-    # the only tag is the machine-independent project basename; host/source are
-    # NOT tags anymore
-    assert body["tags"] == ["project:whisper-dictate"]
-    assert HOST not in body["tags"] and "claude" not in body["tags"]
+    assert _ship_once([_daily_row()])[0] == []
+    assert _ship_once([_session_row()])[0] != []
+
+
+def test_ids_are_valid_deterministic_otel_hex():
+    spans, _ = _ship_once([_session_row()])
+    again, _ = _ship_once([_session_row()])
+    for span in spans:
+        assert re.fullmatch(r"[0-9a-f]{32}", span["traceId"])
+        assert re.fullmatch(r"[0-9a-f]{16}", span["spanId"])
+    assert [s["spanId"] for s in spans] == [s["spanId"] for s in again]
+
+
+def test_root_span_carries_native_trace_fields():
+    spans, _ = _ship_once([_session_row()])
+    roots, _ = _root_and_gens(spans)
+    assert len(roots) == 1
+    root = roots[0]
+    attrs = _attribute_map(root)
+    # host -> user id, session -> session id, source -> trace name; all native
+    # Langfuse fields, expressed as the trace-level OTel attributes.
+    assert attrs["langfuse.user.id"] == HOST
+    assert attrs["langfuse.session.id"] == "abc-123"
+    assert attrs["langfuse.trace.name"] == "ccusage:claude"
+    # the only tag is the machine-independent project basename
+    assert attrs["langfuse.trace.tags"] == ["project:whisper-dictate"]
+    assert HOST not in attrs["langfuse.trace.tags"]
     # full path kept in metadata for disambiguation
-    assert body["metadata"]["project"] == "D--source-whisper-dictate"
-    assert body["metadata"]["sessionId"] == "abc-123"
-    g = gens[0]["body"]
-    assert g["id"] == "ccusage-test-host-claude-sess-abc-123-gen-claude-opus-4-8"
-    assert g["startTime"] == "2026-06-10T05:00:00.000Z"
-    assert g["endTime"] == "2026-06-10T06:30:00.000Z"
-    assert set(g["usageDetails"]) == USAGE_KEYS
-    assert g["usageDetails"]["cache_read_input_tokens"] == 4000
-    assert "costDetails" not in g and "usage" not in g
+    metadata = {k: json.loads(v) for k, v in attrs.items()
+                if k.startswith("langfuse.trace.metadata.")}
+    assert metadata["langfuse.trace.metadata.project"] == "D--source-whisper-dictate"
+    assert metadata["langfuse.trace.metadata.sessionId"] == "abc-123"
+    # root bookkeeping
+    assert root["name"] == "ccusage:claude"
+    assert attrs["langfuse.observation.type"] == "span"
+    assert root["startTimeUnixNano"] == str(ship._to_nan("2026-06-10T05:00:00.000Z"))
+    assert root["endTimeUnixNano"] == str(ship._to_nan("2026-06-10T06:30:00.000Z"))
+
+
+def test_generation_span_shape_and_usage_details():
+    spans, _ = _ship_once([_session_row()])
+    roots, gens = _root_and_gens(spans)
+    gen = gens[0]
+    attrs = _attribute_map(gen)
+    assert gen["parentSpanId"] == roots[0]["spanId"]
+    assert gen["traceId"] == roots[0]["traceId"]
+    assert gen["name"] == "claude:claude-opus-4-8"
+    assert attrs["langfuse.observation.type"] == "generation"
+    assert attrs["langfuse.observation.model.name"] == "claude-opus-4-8"
+    # same usageDetails the legacy API took, now as the OTel JSON string
+    details = _usage_details_of(gen)
+    assert set(details) == USAGE_KEYS
+    assert details["cache_read_input_tokens"] == 4000
+    assert "langfuse.observation.cost_details" not in attrs  # Langfuse prices
+    # window = the whole session on first sight
+    assert gen["startTimeUnixNano"] == str(ship._to_nan("2026-06-10T05:00:00.000Z"))
+    assert gen["endTimeUnixNano"] == str(ship._to_nan("2026-06-10T06:30:00.000Z"))
+
+
+def test_trace_attributes_propagate_to_every_span():
+    """Client-side propagation IS the v4 fast path: user/session/trace-name/
+    tags must live on each observation, not just the root — v4 aggregates over
+    per-observation rows and an attribute missing from a span is simply absent
+    from its aggregations."""
+    spans, _ = _ship_once([_session_row()])
+    assert len(spans) >= 2
+    for span in spans:
+        attrs = _attribute_map(span)
+        assert attrs["langfuse.user.id"] == HOST
+        assert attrs["langfuse.session.id"] == "abc-123"
+        assert attrs["langfuse.trace.name"] == "ccusage:claude"
+        assert attrs["langfuse.trace.tags"] == ["project:whisper-dictate"]
+
+
+def test_first_ship_is_full_totals_then_deltas_only():
+    spans1, rec1 = _ship_once([_session_row()])
+    state = _advance({}, rec1)
+    assert len(spans1) == 2  # root + generation
+
+    # Same row again: nothing changed -> zero traffic.
+    spans2, rec2 = _ship_once([_session_row()], state=state)
+    assert spans2 == []
+
+    # Session grew: exactly one delta span, no root re-ship.
+    spans3, rec3 = _ship_once([_grown_session_row()], state=state)
+    roots3, gens3 = _root_and_gens(spans3)
+    assert len(spans3) == 1
+    assert roots3 == []
+    assert len(gens3) == 1
+    details = _usage_details_of(gens3[0])
+    assert details["input"] == 50
+    assert details["output"] == 90
+    assert details["cache_creation_input_tokens"] == 0
+    assert details["cache_read_input_tokens"] == 1500
+    # the delta window starts where the previous ship ended
+    assert gens3[0]["startTimeUnixNano"] == str(ship._to_nan("2026-06-10T06:30:00.000Z"))
+    assert gens3[0]["endTimeUnixNano"] == str(ship._to_nan("2026-06-10T07:15:00.000Z"))
+    assert gens3[0]["spanId"] != [s for s in spans1
+                                  if s["name"] == "claude:claude-opus-4-8"][0]["spanId"]
+
+    # Baselines advanced: a repeat of the grown row ships nothing.
+    state3 = _advance(state, rec3)
+    spans4, _ = _ship_once([_grown_session_row()], state=state3)
+    assert spans4 == []
+
+    # Sum of shipped windows == the session's current totals.
+    total_input = sum(_usage_details_of(s)["input"]
+                      for s in spans1 + spans3
+                      if "langfuse.observation.usage_details" in _attribute_map(s))
+    assert total_input == 150
+
+
+def test_shrinking_rows_clamp_instead_of_re_shipping():
+    # ccusage data going backwards (pref cleanup, schema change) must never
+    # produce a negative delta nor wedge the baseline: clamp to zero, move the
+    # baseline down silently.
+    spans1, rec1 = _ship_once([_grown_session_row()])
+    state = _advance({}, rec1)
+    spans2, rec2 = _ship_once([_session_row()], state=state)
+    assert spans2 == []
+    state2 = _advance(state, rec2)
+    assert state2[f"{HOST}|claude|abc-123"]["models"]["claude-opus-4-8"]["totals"][
+        "input"] == 100
+    # and back up again works
+    spans3, _ = _ship_once([_grown_session_row()], state=state2)
+    _, gens3 = _root_and_gens(spans3)
+    assert _usage_details_of(gens3[0])["input"] == 50
+
+
+def test_reship_all_ignores_state_and_resets_baselines():
+    spans1, rec1 = _ship_once([_session_row()])
+    state = _advance({}, rec1)
+    spans2, rec2 = _ship_once([_session_row()], state=state, reship_all=True)
+    # full structure again: root + full-totals generation, same root span id
+    assert len(spans2) == 2
+    assert [(s["spanId"], s["startTimeUnixNano"]) for s in spans2] == \
+        [(s["spanId"], s["startTimeUnixNano"]) for s in spans1]
+    # baselines were rebuilt from the reship
+    state2 = _advance({}, rec2)
+    assert state2[f"{HOST}|claude|abc-123"]["models"]["claude-opus-4-8"]["totals"][
+        "input"] == 100
 
 
 def test_session_without_id_is_skipped():
-    assert ship._build_batch([{"firstActivity": "x"}], HOST, "claude") == []
+    assert _ship_once([{"firstActivity": "x"}])[0] == []
 
 
 # --- daily -----------------------------------------------------------------
 
-def test_daily_trace_id_userid_and_no_tags():
-    batch = ship._build_batch([_daily_row()], HOST, "claude", "daily")
-    traces, _ = _split(batch)
-    body = traces[0]["body"]
-    assert body["id"] == "ccusage-test-host-claude-2026-06-10"
-    assert body["userId"] == HOST          # host is a userId, not a tag
-    assert body["tags"] == []              # daily has no project, no tags
-    assert "sessionId" not in body         # daily isn't a session
+def test_daily_root_and_generation():
+    spans, _ = _ship_once([_daily_row()], granularity="daily")
+    roots, gens = _root_and_gens(spans)
+    assert len(roots) == 1
+    attrs = _attribute_map(roots[0])
+    assert attrs["langfuse.user.id"] == HOST        # host is a user id, not a tag
+    assert "langfuse.session.id" not in attrs       # daily isn't a session
+    assert attrs["langfuse.trace.tags"] == []       # daily has no project, no tags
+    assert roots[0]["spanId"] not in ("", None)
+    ma = {k: json.loads(v) for k, v in attrs.items()
+          if k.startswith("langfuse.trace.metadata.")}
+    assert ma["langfuse.trace.metadata.date"] == "2026-06-10"
+    g = _attribute_map(gens[0])
+    assert g["langfuse.observation.model.name"] == "claude-opus-4-8"
+    # day bounds as the window
+    assert gens[0]["startTimeUnixNano"] == str(ship._to_nan("2026-06-10T00:00:00Z"))
+    assert gens[0]["endTimeUnixNano"] == str(ship._to_nan("2026-06-10T23:59:59Z"))
 
 
-@pytest.mark.parametrize("path,expected", [
-    ("D--source-whisper-dictate", "whisper-dictate"),
-    ("-home-lars-source-homelab", "homelab"),          # same project, WSL2
-    ("-home-lars-source-flux-home", "flux-home"),       # hyphen in name kept
-    ("-home-lars-source-homelab/abc/subagents", "homelab"),  # subagent path
-    ("home-lars/43f5-uuid/subagents/workflows", "home-lars"),  # no source +
-    ("--home-lars-source-flux-home--", "flux-home"),    # leading/trailing --
-    ("--home-lars-source-voice-pi--", "voice-pi"),      # trailing slash -> --
-    ("--tmp--", "tmp"),                                  # no `source`, stripped
-    ("C--Users-larsm", "C--Users-larsm"),               # no `source` -> raw
-    (None, None),
-])
-def test_project_label_unifies_across_machines(path, expected):
-    assert ship._project_label(path) == expected
+def test_daily_rows_without_date_are_skipped():
+    assert _ship_once([{"inputTokens": 1}], granularity="daily")[0] == []
 
 
-def test_daily_generation_usagedetails_no_costdetails():
-    batch = ship._build_batch([_daily_row()], HOST, "claude", "daily")
-    _, gens = _split(batch)
-    body = gens[0]["body"]
-    assert body["model"] == "claude-opus-4-8"
-    assert set(body["usageDetails"]) == USAGE_KEYS
-    assert "costDetails" not in body and "usage" not in body
+def test_daily_deltas_within_one_day_do_not_collide():
+    row = _daily_row()
+    spans1, rec1 = _ship_once([row], granularity="daily")
+    state = _advance({}, rec1)
+    row["modelBreakdowns"][0]["inputTokens"] += 25
+    spans2, _ = _ship_once([row], granularity="daily", state=state)
+    assert len(spans2) == 1
+    assert spans2[0]["spanId"] != spans1[1]["spanId"]
+    assert _usage_details_of(spans2[0])["input"] == 25
 
 
 def test_codex_uses_real_model_name_so_langfuse_can_price_it():
-    batch = ship._build_batch([_codex_daily_row()], HOST, "codex", "daily")
-    _, gens = _split(batch)
-    body = gens[0]["body"]
-    assert body["model"] == "gpt-5.5"  # not "codex"/"aggregate"
+    spans, _ = _ship_once([_codex_daily_row()], source="codex", granularity="daily")
+    _, gens = _root_and_gens(spans)
+    attrs = _attribute_map(gens[0])
+    assert attrs["langfuse.observation.model.name"] == "gpt-5.5"  # not "codex"
     # OpenAI models are priced under input_cache_read; Anthropic's key name
     # would leave these tokens worth $0.
-    assert body["usageDetails"]["input_cache_read"] == 60
-    assert "cache_read_input_tokens" not in body["usageDetails"]
+    details = _usage_details_of(gens[0])
+    assert details["input_cache_read"] == 60
+    assert "cache_read_input_tokens" not in details
 
 
 @pytest.mark.parametrize("model,expected", [
@@ -168,7 +344,7 @@ def test_cache_read_key_matches_the_provider_langfuse_prices(model, expected):
     """Langfuse prices cache reads under a provider-specific key, and a key it
     does not price contributes $0 while still showing up as tokens. Emitting
     the wrong one is silent, so pin the mapping."""
-    details = ship._usage_details(model, {"cacheReadTokens": 7})
+    details = ship._usage_details(model, {"cache_read": 7})
     assert details[expected] == 7
     other = ({"cache_read_input_tokens", "input_cache_read"} - {expected}).pop()
     assert other not in details
@@ -176,9 +352,9 @@ def test_cache_read_key_matches_the_provider_langfuse_prices(model, expected):
 
 def test_falls_back_to_source_when_no_model_name_anywhere():
     row = {"date": "2026-06-10", "inputTokens": 1, "outputTokens": 2}
-    batch = ship._build_batch([row], HOST, "mystery", "daily")
-    _, gens = _split(batch)
-    assert gens[0]["body"]["model"] == "mystery"
+    spans, _ = _ship_once([row], source="mystery", granularity="daily")
+    _, gens = _root_and_gens(spans)
+    assert _attribute_map(gens[0])["langfuse.observation.model.name"] == "mystery"
 
 
 def test_one_generation_per_model_breakdown():
@@ -188,14 +364,195 @@ def test_one_generation_per_model_breakdown():
         "inputTokens": 1, "outputTokens": 2,
         "cacheCreationTokens": 0, "cacheReadTokens": 0, "cost": 0.01,
     })
-    _, gens = _split(ship._build_batch([row], HOST, "claude", "daily"))
-    assert {g["body"]["model"] for g in gens} == {
-        "claude-opus-4-8", "claude-haiku-4-5"}
+    spans, _ = _ship_once([row], granularity="daily")
+    _, gens = _root_and_gens(spans)
+    assert {_attribute_map(g)["langfuse.observation.model.name"]
+            for g in gens} == {"claude-opus-4-8", "claude-haiku-4-5"}
 
 
-def test_daily_rows_without_date_are_skipped():
-    assert ship._build_batch([{"inputTokens": 1}], HOST, "claude", "daily") == []
+@pytest.mark.parametrize("path,expected", [
+    ("D--source-whisper-dictate", "whisper-dictate"),
+    ("-home-lars-source-homelab", "homelab"),          # same project, WSL2
+    ("-home-lars-source-flux-home", "flux-home"),       # hyphen in name kept
+    ("-home-lars-source-homelab/abc/subagents", "homelab"),  # subagent path
+    ("home-lars/43f5-uuid/subagents/workflows", "home-lars"),  # no source +
+    ("--home-lars-source-flux-home--", "flux-home"),    # leading/trailing --
+    ("--home-lars-source-voice-pi--", "voice-pi"),      # trailing slash -> --
+    ("--tmp--", "tmp"),                                  # no `source`, stripped
+    ("C--Users-larsm", "C--Users-larsm"),               # no `source` -> raw
+    (None, None),
+])
+def test_project_label_unifies_across_machines(path, expected):
+    assert ship._project_label(path) == expected
+
+
+# --- project labels / helpers ----------------------------------------------
+
+def test_to_nan_parses_z_and_naive_timestamps():
+    assert ship._to_nan("1970-01-01T00:00:00Z") == 0
+    assert ship._to_nan("1970-01-01T00:00:00.000Z") == 0
+    assert ship._to_nan("1970-01-01T01:00:00") == 3_600_000_000_000
+
+
+# --- OTLP transport --------------------------------------------------------
+
+class _Resp:
+    def __init__(self, status_code=200, text=""):
+        self.status_code = status_code
+        self.text = text
+
+    def json(self):
+        return {}
+
+    def raise_for_status(self):
+        if self.status_code >= 400:
+            raise ship.requests.HTTPError(f"{self.status_code}")
+
+
+def test_dry_run_prints_envelope_and_never_posts(monkeypatch, capsys):
+    monkeypatch.setenv("TOKEN_USAGE_DRY_RUN", "1")
+    posted = []
+    monkeypatch.setattr(ship.requests, "post",
+                        lambda *a, **k: posted.append(1) or _Resp())
+    ship._ship("https://lf.example", "pk", "sk", [{"spanId": "x"}][0:1])
+    assert posted == []
+    printed = json.loads(capsys.readouterr().out)
+    assert printed["resourceSpans"][0]["scopeSpans"][0]["spans"][0]["spanId"] == "x"
+
+
+def test_ship_posts_otel_envelope_with_v4_headers(monkeypatch):
+    calls = []
+
+    def _post(url, **kw):
+        calls.append((url, kw))
+        return _Resp()
+
+    monkeypatch.setattr(ship.requests, "post", _post)
+    spans, _ = _ship_once([_session_row()])
+    ship._ship("https://lf.example", "pk-lf-x", "sk-lf-y", spans)
+    assert len(calls) == 1
+    url, kw = calls[0]
+    assert url == "https://lf.example/api/public/otel/v1/traces"
+    assert kw["auth"] == ("pk-lf-x", "sk-lf-y")  # Basic pk:sk, like the SDKs
+    assert kw["headers"]["x-langfuse-ingestion-version"] == "4"
+    assert kw["headers"]["x-langfuse-public-key"] == "pk-lf-x"
+    assert kw["headers"]["x-langfuse-sdk-name"] == "token-usage"
+    assert kw["headers"]["Content-Type"] == "application/json"
+    body = kw["json"]
+    rs = body["resourceSpans"][0]
+    resource = {a["key"]: a["value"]["stringValue"]
+                for a in rs["resource"]["attributes"]}
+    assert resource["service.name"] == "token-usage"
+    assert rs["scopeSpans"][0]["spans"] == spans
+
+
+def test_ship_empty_spans_is_a_no_op(monkeypatch):
+    posted = []
+    monkeypatch.setattr(ship.requests, "post",
+                        lambda *a, **k: posted.append(1) or _Resp())
+    ship._ship("https://lf.example", "pk", "sk", [])
+    assert posted == []
+
+
+def test_ship_chunks_large_batches(monkeypatch):
+    ships_calls = []
+
+    def _post(url, **kw):
+        ships_calls.append(kw)
+        return _Resp()
+
+    monkeypatch.setattr(ship.requests, "post", _post)
+    spans = [{"traceId": "a" * 32, "spanId": f"{i:016x}", "attributes": []}
+             for i in range(250)]
+    ship._ship("https://lf.example", "pk", "sk", spans)
+    sizes = [len(kw["json"]["resourceSpans"][0]["scopeSpans"][0]["spans"])
+             for kw in ships_calls]
+    assert sizes == [100, 100, 50]
+
+
+def test_ship_retries_transient_failures_then_raises(monkeypatch):
+    attempts = []
+
+    class _Boom(ship.requests.RequestException):
+        pass
+
+    def _post(url, **kw):
+        attempts.append(1)
+        raise _Boom("reset")
+
+    monkeypatch.setattr(ship.requests, "post", _post)
+    monkeypatch.setattr(ship.time, "sleep", lambda s: None)
+    with pytest.raises(_Boom):
+        ship._ship("https://lf.example", "pk", "sk",
+                   [{"spanId": "x", "attributes": []}])
+    assert len(attempts) == 4
+
+    # recovering on the last attempt succeeds
+    calls = []
+
+    def _post2(url, **kw):
+        calls.append(1)
+        if len(calls) < 3:
+            raise _Boom("reset")
+        return _Resp()
+
+    monkeypatch.setattr(ship.requests, "post", _post2)
+    ship._ship("https://lf.example", "pk", "sk", [{"spanId": "x", "attributes": []}])
+    assert len(calls) == 3
+
+
+def test_ship_surfaces_rate_errors(monkeypatch):
+    def _post(url, **kw):
+        return _Resp(status_code=400, text='{"error": "bad span"}')
+
+    monkeypatch.setattr(ship.requests, "post", _post)
+    with pytest.raises(ship.requests.HTTPError):
+        ship._ship("https://lf.example", "pk", "sk",
+                   [{"spanId": "x", "attributes": []}])
+
+
+# --- state file ------------------------------------------------------------
+
+def test_state_roundtrip_and_atomic(monkeypatch, tmp_path):
+    path = tmp_path / "ship-state.json"
+    monkeypatch.setenv("TOKEN_USAGE_STATE_FILE", str(path))
+    assert ship._state_load() == {}  # missing file is empty, not an error
+    ship._state_save({"a": {"models": {}}})
+    assert json.loads(path.read_text())["a"]["models"] == {}
+    assert ship._state_load() == {"a": {"models": {}}}
+    assert not list(tmp_path.glob("*.tmp"))  # atomic replace cleaned up
+
+
+def test_state_corrupt_file_falls_back_to_empty(monkeypatch, tmp_path, capsys):
+    path = tmp_path / "ship-state.json"
+    monkeypatch.setenv("TOKEN_USAGE_STATE_FILE", str(path))
+    path.write_text("{ not json")
+    assert ship._state_load() == {}
+    assert "unreadable" in capsys.readouterr().err
+
+
+def test_state_exercise_via_full_main_flow(monkeypatch, tmp_path):
+    """A full two-run flow through main(): first run ships and persists; a
+    second identical run ships nothing (no POST at all)."""
+    monkeypatch.setenv("TOKEN_USAGE_STATE_FILE", str(tmp_path / "s.json"))
+    monkeypatch.setenv("LANGFUSE_HOST", "https://lf.example")
+    monkeypatch.setenv("LANGFUSE_PUBLIC_KEY", "pk")
+    monkeypatch.setenv("LANGFUSE_SECRET_KEY", "sk")
+    monkeypatch.setenv("CCUSAGE_SOURCES", "claude")
+    monkeypatch.setenv("TOKEN_USAGE_HOSTNAME", HOST)
+    monkeypatch.setattr(ship, "_ccusage_rows",
+                        lambda source, since, g: [_session_row()])
+
+    posts = []
+    monkeypatch.setattr(ship.requests, "post",
+                        lambda url, **kw: posts.append(url) or _Resp())
+    assert ship.main(["--since", "2026-06-01"]) == 0
+    assert len(posts) == 1
+    assert ship.main(["--since", "2026-06-01"]) == 0
+    assert len(posts) == 1  # unchanged data -> no second request
+
 
+# --- platform / heartbeat --------------------------------------------------
 
 def test_ccusage_subprocess_is_windowless_on_windows():
     # ccusage spawns under pythonw for the silent Scheduled Task; on Windows the
@@ -211,12 +568,12 @@ def test_heartbeat_pings_url_and_swallows_errors(monkeypatch):
     # success ping hits exactly the configured URL
     calls = []
 
-    class _Resp:
+    class _RespOK:
         def raise_for_status(self):
             pass
 
     monkeypatch.setattr(ship.requests, "get",
-                        lambda url, timeout=None: calls.append(url) or _Resp())
+                        lambda url, timeout=None: calls.append(url) or _RespOK())
     ship._ping_heartbeat("https://hc.example/abc")
     assert calls == ["https://hc.example/abc"]
 
```

Not shown inline: charts/langfuse-stack/Chart.lock (+3/-3, generated/lock file, not shown)

## Candidate B: final message to the user
```text
Everything is done and committed. Here's the summary of the work:

## What the Langfuse message actually meant

The [v4 changelog](https://langfuse.com/changelog/2026-08-17-langfuse-v4) performance story: older SDKs sent traces and observations into **separate tables**, forcing ClickHouse joins/dedup at read time. **Python SDK ≥4.7 / JS ≥5.4** denormalize trace-level attributes (`user_id`, `session_id`) onto **every observation**, so v4 writes each observation **once** into a new immutable append-only table (`events_full`/`events_core`) — the 10× dashboard speed-up. Crucially, that fast path is fed **only by the OpenTelemetry ingestion endpoint**; the legacy `/api/public/ingestion` batch API we were using is deprecated (rejected outright on `events_only` deployments, removed from Langfuse Cloud 2026‑11‑16) and never reaches the fast tables.

## What changed (3 local commits, no push)

**`feat(shim)!: ship OTLP/JSON spans to Langfuse's OpenTelemetry endpoint`** — the shim *is* our SDK, so it now speaks the new-SDK dialect (`POST /api/public/otel/v1/traces`, JSON-encoded, still only `requests`):
- one **root span per session/day** (a root span *is* the trace on the OTel path), carrying `user.id` (host), `session.id`, `langfuse.trace.name/tags/metadata`
- one **generation child span per model** with `langfuse.observation.type=generation`, `langfuse.observation.model.name`, and `usageDetails` as a JSON attribute — same provider-specific cache-key mapping as before
- trace-level attributes ride on **every** span (the exact denormalization the changelog describes)
- ids remain deterministic — md5 of the old stable keys in OTel 32/16-hex shape — so the hourly rolling-window re-ship still upserts (v4's `ReplacingMergeTree` is keyed by span id + start time, so timestamps are now derived deterministically too, never from the wall clock)

**`chore(deps): update dependency ccusage to v20.1.3`** — and the shim now maps ccusage's new `cacheCreation1hTokens` to `input_cache_creation_5m`/`input_cache_creation_1h`, which Langfuse prices at the two distinct rates — fixing the documented "1-hour cache writes undercounted" caveat.

**`chore(deps): update helm release langfuse to v2.4.0`** — upstream chart 2.1.5→2.4.0, image 4.46.0→**4.94.0** (the upstream-tested pairing; 4.98.0 exists but the repo convention pins image = chart appVersion), Chart.lock regenerated, `automountServiceAccountToken: true` made explicit on the backup-check Job (upstream 2.4.0 flipped the default), and README docs for the v4 write-mode sequencing (`legacy`/`dual` during the upgrade → backfill → `events_only`; for this shim's regenerable data the "backfill" is just a one-off `--since-days 300` per machine).

## Validation
- 49 pytest tests pass (rewritten to guard the OTLP wire format: ids, attrs, TTL split, chunking, retries, dry-run)
- full chart CI passes locally (helm lint, renders, all guards, PVC regression check)
- end-to-end dry-run smoke test with a synthetic ccusage produced a spec-correct OTLP payload, verified attribute-by-attribute against the actual v4 `OtelIngestionProcessor` source
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.github/workflows/test.yml b/.github/workflows/test.yml
index 01a09a6..f7e4a27 100644
--- a/.github/workflows/test.yml
+++ b/.github/workflows/test.yml
@@ -20,9 +20,9 @@ jobs:
         # during install.
         run: |
           pip install --quiet --only-binary :all: \
-            pytest==9.1.1 \
+            pytest==9.2.0 \
             requests==2.34.2 \
-            python-dotenv==1.2.2
+            python-dotenv==1.2.4
       - name: Run tests
         run: python -m pytest shim/ -v
 
@@ -90,7 +90,7 @@ jobs:
             --api-versions clickhouse.com/v1alpha1/ClickHouseCluster \
             --api-versions clickhouse.com/v1alpha1/KeeperCluster \
             --set langfuse.clickhouse.deploy=true \
-            --set langfuse.langfuse.image.tag=4.46.0 > /dev/null
+            --set langfuse.langfuse.image.tag=4.94.0 > /dev/null
       - name: Guard rejects chart-owned state when required external
         run: |
           out=$($CHART/ci/render.sh \
diff --git a/AGENTS.md b/AGENTS.md
index 4c08c85..f821063 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -89,10 +89,11 @@ and version bumps; everything else goes through review.
 
 The shim has `pytest` coverage in `shim/test_ccusage_ship.py` (run with the
 install's venv python, or any Python with `requests`), wired into CI via
-`.github/workflows/test.yml`. It guards the Langfuse batch format —
-`usageDetails`/no-`costDetails`, ids, native fields, and `_project_label`. The
-installers have no automated tests yet; validate those manually on each target
-OS before merging.
+`.github/workflows/test.yml`. It guards the OTLP span format the shim sends to
+Langfuse's OpenTelemetry endpoint — usageDetails/no-`costDetails`, ids,
+native trace-level fields, and `_project_label`. The installers have no
+automated tests yet; validate those manually on each target OS before
+merging.
 
 ## Related repos
 
diff --git a/CCUSAGE_VERSION b/CCUSAGE_VERSION
index 95b5a82..42ee6ac 100644
--- a/CCUSAGE_VERSION
+++ b/CCUSAGE_VERSION
@@ -1 +1 @@
-20.0.31
+20.1.3
diff --git a/charts/langfuse-stack/Chart.yaml b/charts/langfuse-stack/Chart.yaml
index 742cfb0..a396725 100644
--- a/charts/langfuse-stack/Chart.yaml
+++ b/charts/langfuse-stack/Chart.yaml
@@ -7,11 +7,11 @@ description: >-
 type: application
 
 # Chart version — bump on any change in this directory.
-version: 0.3.2
+version: 0.3.3
 
 # Mirrors the pinned upstream appVersion below. Override
 # langfuse.langfuse.image.tag to run a different Langfuse release.
-appVersion: "4.46.0"
+appVersion: "4.94.0"
 
 keywords:
   - langfuse
@@ -27,5 +27,5 @@ dependencies:
   # on every Langfuse release, which is exactly how the price table fell five
   # weeks behind in the first place.
   - name: langfuse
-    version: "2.1.5"
+    version: "2.4.0"
     repository: https://langfuse.github.io/langfuse-k8s
diff --git a/charts/langfuse-stack/README.md b/charts/langfuse-stack/README.md
index b156803..af5be67 100644
--- a/charts/langfuse-stack/README.md
+++ b/charts/langfuse-stack/README.md
@@ -54,7 +54,7 @@ while `langfuse.clickhouse.*` and friends are its sub-chart toggles:
 langfuse:
   langfuse:
     image:
-      tag: "4.46.0"      # pin explicitly; "latest" is refused
+      tag: "4.94.0"      # pin explicitly; "latest" is refused
   clickhouse:
     deploy: false        # external, operator-managed
 ```
@@ -63,6 +63,25 @@ Deployment-specific values (hostnames, resources, secret references) belong in
 the deploying repository, not here. See
 `flux-home/applications/langfuse/helm-values-configmap.yaml`.
 
+## Langfuse v4 ingestion modes
+
+Langfuse v4 reads from new append-only ClickHouse event tables that are fed by
+the OpenTelemetry ingestion path. Upgrading the server does not force an
+ingestion cutover: while the deploying repository sets
+`LANGFUSE_MIGRATION_V4_WRITE_MODE` to `legacy` or `dual`, the legacy
+`POST /api/public/ingestion` endpoint keeps working. On `events_only` (the v4
+defaults, and Langfuse Cloud since 2026-11-16) it rejects everything but
+scores.
+
+The `token-usage` shim in this repository has been moved to the OTLP endpoint
+(`POST /api/public/otel/v1/traces`), so it works in every write mode and its
+data lands in the fast event tables regardless. Once every shipper talks
+OTLP, the deploying repository can run the migration backfill for history and
+cut over to `events_only` — for this shim's data a backfill is even simpler:
+the aggregates are regenerable from the machines' local logs, so a one-off
+`token-usage --since-days 300` per machine re-creates history in the new
+tables.
+
 ## Why the metadata database matters
 
 Langfuse computes cost at ingestion from a model-price table stored in
diff --git a/charts/langfuse-stack/templates/pre-upgrade-backup-check.yaml b/charts/langfuse-stack/templates/pre-upgrade-backup-check.yaml
index 1713ce5..43164b0 100644
--- a/charts/langfuse-stack/templates/pre-upgrade-backup-check.yaml
+++ b/charts/langfuse-stack/templates/pre-upgrade-backup-check.yaml
@@ -74,6 +74,11 @@ spec:
     spec:
       restartPolicy: Never
       serviceAccountName: {{ include "langfuse-stack.fullname" . }}-backup-check
+      # kubectl needs the SA token to reach the API server. Upstream 2.4.0
+      # stopped mounting service-account tokens by default, and admission
+      # policies are trending the same way, so spell the requirement out here
+      # instead of relying on the pod-spec default.
+      automountServiceAccountToken: true
       securityContext:
         runAsNonRoot: true
         runAsUser: 65534
diff --git a/charts/langfuse-stack/values.yaml b/charts/langfuse-stack/values.yaml
index 8353200..fadcd01 100644
--- a/charts/langfuse-stack/values.yaml
+++ b/charts/langfuse-stack/values.yaml
@@ -130,7 +130,7 @@ langfuse:
       #
       # Kept equal to this chart's appVersion, which mirrors the appVersion of
       # the pinned upstream chart — that is the pairing upstream tests.
-      tag: "4.46.0"
+      tag: "4.94.0"
 
   # State lives outside the chart. Each of these must be pointed at an
   # external instance by the deploying repository.
diff --git a/docs/cost-and-tokens.md b/docs/cost-and-tokens.md
index 293a84b..978a0ca 100644
--- a/docs/cost-and-tokens.md
+++ b/docs/cost-and-tokens.md
@@ -27,30 +27,40 @@ What that means for the numbers on the dashboard:
 ## Data model: ccusage → Langfuse
 
 By default the shim ships at **session** granularity. For each ccusage session
-it emits:
+it sends one root span to Langfuse's OpenTelemetry endpoint — the root span
+*is* the trace, and its span-level attributes become trace fields:
 
-- **one trace** — id `ccusage-<host>-<source>-sess-<sessionId>`, mapped onto
-  Langfuse's first-class fields: `userId` = `<host>`, `sessionId` =
-  `<sessionId>`, name = `ccusage:<source>`. The only tag is
+- **one trace (root span)** — ids are md5 hashes of the stable key
+  `ccusage-<host>-<source>-sess-<sessionId>` (OTel-shaped 32/16-hex), mapped
+  onto Langfuse's first-class fields: `user.id` = `<host>`, `session.id` =
+  `<sessionId>`, `langfuse.trace.name` = `ccusage:<source>`. The only tag is
   `project:<basename>` — a machine-independent label, so the same project
-  unifies across machines; the full path stays in `metadata`.
-- **one generation per model** — id `<trace-id>-gen-<model>`, carrying that
-  model's token counts in Langfuse v3 **`usageDetails`**.
+  unifies across machines; the full path stays in `metadata`. The root span
+  also becomes the trace's root observation, which is how Langfuse v4's event
+  tables represent traces.
+- **one generation per model** — a child span of the root, id hashed from
+  `<trace-key>-gen-<model>`, carrying that model's token counts in
+  `langfuse.observation.usage_details`.
 
 `<host>` is `TOKEN_USAGE_HOSTNAME` (or `socket.gethostname()`), `<source>` is a
 ccusage source (claude, codex, …), `<model>` is the real model name. Set
-`CCUSAGE_GRANULARITY=daily` for one trace per calendar day instead
-(`ccusage-<host>-<source>-<date>`, no sessionId/project).
-
-Because the ids are **deterministic** (no timestamp), Langfuse **upserts** on
-re-send: the hourly timer re-shipping the same sessions never duplicates, it
-just refreshes the same records.
-
-> Re-tagging caveat: Langfuse is event-sourced (every event is a blob in its
-> MinIO store) and **merges** trace tags across re-ingests of the same id.
-> Re-importing therefore cannot *remove* an old tag — changing the tag scheme
-> needs a deep wipe (empty the MinIO bucket + truncate ClickHouse) first. This
-> only bites when you change the data model, never during normal imports.
+`CCUSAGE_GRANULARITY=daily` for one trace per calendar day instead (keyed on
+`ccusage-<host>-<source>-<date>`, no sessionId/project).
+
+Because the ids are **deterministic** (no timestamp, no randomness), Langfuse
+**upserts** on re-send: the hourly timer re-shipping the same sessions never
+duplicates, it just refreshes the same records. On v4's event tables the row
+is keyed by span id and start time, so both stay stable across re-ships; on
+the legacy tables the id alone upserts.
+
+> Re-tagging caveat: while a deployment still reads the *legacy* tables
+> (write mode `legacy`/`dual`), Langfuse is event-sourced and **merges** trace
+> tags across re-ingests of the same id, so re-importing cannot *remove* an
+> old tag. On the v4 event tables the whole row is replaced on re-ingest, so
+> re-shipping does correct tags there. Changing the tag scheme is still
+> easiest after the v4 cutover; a deep wipe of the legacy tables otherwise
+> applies. This only bites when you change the data model, never during
+> normal imports.
 
 ## Cost is computed by Langfuse, not ccusage
 
@@ -108,10 +118,25 @@ $0.50/M, not $5/M. Before this was wired up, cache tokens lived in trace
 `metadata` where Langfuse ignored them, so token totals undercounted by ~100×
 and costs were wrong.
 
-> Caveat: ccusage reports a single `cacheCreationTokens` figure and does not
-> split 5-minute vs 1-hour cache writes. Langfuse prices them at the 5-minute
-> rate; 1-hour cache writes (pricier) are slightly undercounted. Cache *reads*
-> dominate, so the effect is minimal.
+> Caveat, fixed in the shim that speaks ccusage ≥ 20.0.49: Claude Code records
+> whether each cache write used the 5-minute or the 1-hour TTL, and ccusage
+> exposes the split as `cacheCreation1hTokens` in `modelBreakdowns`. The shim
+> now ships the split as `input_cache_creation_5m` + `input_cache_creation_1h`,
+> which Langfuse prices at the two distinct rates. Sources that don't record
+> the split (and older ccusage data) keep the single
+> `cache_creation_input_tokens` key, priced at the 5-minute rate.
+
+## Which endpoint the shim uses
+
+`POST /api/public/otel/v1/traces` (OTLP/JSON) — the same wire format the
+Langfuse SDKs 4.7+ (Python) / 5.4+ (JS/TS) use. It is the only path whose
+data lands in Langfuse v4's new append-only event tables, where each
+observation carries its trace-level attributes (user, session, tags) and is
+written once — the change that makes v4 dashboards ~10× faster on large
+projects. The legacy `POST /api/public/ingestion` endpoint still works on
+self-hosted v4 (write modes `legacy`/`dual`) but is deprecated — Langfuse
+Cloud removed it on 2026-11-16, and a v4 deployment cut over to
+`events_only` rejects everything but scores there.
 
 ## Per-source model naming (e.g. codex)
 
diff --git a/docs/design.md b/docs/design.md
index 5f2428b..ced4252 100644
--- a/docs/design.md
+++ b/docs/design.md
@@ -7,36 +7,43 @@
 [PC B — WSL2]        ccusage daily        ┌─────────────────────────┐
 [PC C — Ubuntu]      --json --since=…     │  Langfuse               │
        │                                  │  (HelmRelease in        │
-       │  HTTPS POST                      │   flux-home repo)       │
-       │  /api/public/ingestion           │                         │
+       │                                  │   flux-home repo)       │
+       │  HTTPS POST                      │                         │
+       │  /api/public/otel/v1/traces      │                         │
        └──────────►  langfuse.lwa.dk ────► │  Postgres + ClickHouse  │
                      (or langfuse.factus.dk) │  + MinIO + Redis      │
                                           └─────────────────────────┘
 ```
 
 Each machine runs `ccusage` locally to read its own AI-tool session logs and
-POSTs the aggregated daily numbers to Langfuse. Nothing leaves the machine
-except the daily token/cost aggregates.
+POSTs the aggregated daily numbers to Langfuse as OTLP/JSON spans (the same
+wire format the Langfuse SDKs use, so the data lands in the fast v4 event
+tables). Nothing leaves the machine except the token aggregates.
 
 ## Data model
 
 `ccusage` produces aggregates (per-day / per-session / per-5h totals — never
 per-request data). By default the shim maps each ccusage **session** to:
 
-- **one Langfuse trace** per session — id
-  `ccusage-<host>-<source>-sess-<sessionId>`, mapped onto Langfuse's
-  first-class fields: `userId` = host (Users view), `sessionId` = the ccusage
-  session (Sessions view), `name` = `ccusage:<source>`. The only tag is the
-  project (a machine-independent basename, so the same project unifies across
-  machines); the full project path stays in metadata.
-- **one generation per model**, carrying token counts in Langfuse v3
-  `usageDetails` (input / output / cache-creation / cache-read).
+- **one trace** — sent as a root OpenTelemetry span whose id is a hash of
+  `ccusage-<host>-<source>-sess-<sessionId>`, carrying the trace-level
+  attributes Langfuse maps onto its first-class fields: `user.id` = host
+  (Users view), `session.id` = the ccusage session (Sessions view),
+  `langfuse.trace.name` = `ccusage:<source>`. The only tag is the project (a
+  machine-independent basename, so the same project unifies across machines);
+  the full project path stays in metadata. The root span also becomes the
+  trace's root observation, which is how the v4 event tables represent
+  traces.
+- **one generation per model** — a child span of the root, carrying token
+  counts in `langfuse.observation.usage_details` (input / output /
+  cache-creation / cache-read).
 
 Cost is left to Langfuse to compute from those token counts × its dated model
-pricing. Ids are deterministic, so re-running upserts instead of duplicating.
-`CCUSAGE_GRANULARITY=daily` switches to one trace per calendar day instead. The
-full details — cache-token pricing, per-source model naming, multi-machine
-hostnames — are in [cost-and-tokens.md](cost-and-tokens.md).
+pricing. Ids are deterministic (md5 of the stable trace/span keys, in OTel's
+32/16-hex format), so re-running upserts instead of duplicating.
+`CCUSAGE_GRANULARITY=daily` switches to one trace per calendar day instead.
+The full details — cache-token pricing, per-source model naming,
+multi-machine hostnames — are in [cost-and-tokens.md](cost-and-tokens.md).
 
 ## Why not LiteLLM or a proxy
 
@@ -58,7 +65,7 @@ half-empty observation per day per source.
 | Path | Purpose |
 | :--- | :--- |
 | `shim/ccusage-ship.py` | The shim. Reads `ccusage <source> daily --json` for each configured source and POSTs to Langfuse. Idempotent. |
-| `shim/test_ccusage_ship.py` | Tests guarding the Langfuse batch format (usageDetails, model naming, ids, tags). |
+| `shim/test_ccusage_ship.py` | Tests guarding the OTLP span format Langfuse receives (usageDetails, model naming, deterministic ids, tags). |
 | `shim/.env.example` | Config template. |
 | `installers/windows/install.ps1` | Clone-based Windows install (also run by the Chocolatey package): shim + Scheduled Task. |
 | `installers/ubuntu/install.sh` | Clone-based Linux/WSL2 install: shim + systemd user timer. |
diff --git a/shim/ccusage-ship.py b/shim/ccusage-ship.py
index c2b0092..5191869 100644
--- a/shim/ccusage-ship.py
+++ b/shim/ccusage-ship.py
@@ -3,7 +3,18 @@
 Reads `ccusage <source> <granularity> --json --since=<since>` for each
 configured source, then upserts one Langfuse trace per session (default) — or
 per day — and one generation observation per model. Re-runs are idempotent
-because Langfuse's ingestion API treats `id` as the stable upsert key.
+because every span carries a deterministic id that Langfuse's ingestion treats
+as the stable upsert key.
+
+Spans are sent to the OpenTelemetry ingestion endpoint
+(`POST /api/public/otel/v1/traces`, OTLP/JSON encoding) — the same wire format
+the Langfuse SDKs 4.7+ (Python) / 5.4+ (JS/TS) use. On Langfuse v4 that is the
+only path whose data lands in the new append-only event tables: each span is
+denormalized with its trace-level attributes (user, session, tags) and written
+once, which is what makes v4 queries and dashboards fast. The legacy
+`/api/public/ingestion` endpoint still exists on self-hosted v4 but is
+deprecated (Langfuse Cloud removed it on 2026-11-16) and its data never
+reaches the fast tables.
 
 Configuration comes from environment variables. They can be `export`ed by the
 shell/cron/systemd unit, or written to a `.env` that this script picks up via
@@ -56,6 +67,7 @@ from __future__ import annotations
 
 import argparse
 import functools
+import hashlib
 import json
 import os
 import re
@@ -73,6 +85,16 @@ import requests
 REQUIRED_ENV = ("LANGFUSE_HOST", "LANGFUSE_PUBLIC_KEY", "LANGFUSE_SECRET_KEY",
                 "CCUSAGE_SOURCES")
 
+# The OTLP/JSON trace endpoint shared by every Langfuse version this shim can
+# realistically meet: it exists on v3 (where it feeds the legacy tables) and
+# on v4 (where it is the only path into the fast event tables). The legacy
+# /api/public/ingestion endpoint it replaces rejects everything but scores on
+# a v4 deployment running its final write mode.
+_OTEL_TRACES_PATH = "/api/public/otel/v1/traces"
+
+# The epoch as a datetime, for exact ISO -> unix-nanoseconds conversion.
+_EPOCH = datetime(1970, 1, 1, tzinfo=timezone.utc)
+
 
 def _config_dir() -> Path:
     """Durable per-user config dir for token-usage (XDG-aware)."""
@@ -208,23 +230,137 @@ def _cache_read_key(model: str) -> str:
     return "input_cache_read"
 
 
+def _cache_write_keys(bd: dict[str, Any]) -> dict[str, int]:
+    """The usageDetails keys for cache writes, split by cache TTL when
+    ccusage recorded the split.
+
+    Anthropic bills 5-minute and 1-hour cache writes at different rates, and
+    Langfuse's built-in model prices carry both under `input_cache_creation_5m`
+    and `input_cache_creation_1h`. ccusage's `cacheCreationTokens` merges the
+    two; since 20.0.49 a Claude `modelBreakdowns` entry where at least one
+    record reported the split also carries `cacheCreation1hTokens`. Emitting
+    the aggregate key alone priced the 1-hour share at the cheaper 5-minute
+    rate; splitting fixes that. When the split is not recorded (other sources,
+    or entries where no record reported it), fall back to the single aggregate
+    key every provider prices (`cache_creation_input_tokens`).
+
+    Exactly one representation is emitted — Langfuse sums usageDetails, so
+    sending the aggregate alongside its own parts would double-count the cost.
+    """
+    creation = int(bd.get("cacheCreationTokens", 0))
+    one_hour = bd.get("cacheCreation1hTokens")
+    if one_hour is None:
+        return {"cache_creation_input_tokens": creation}
+    one_hour = int(one_hour)
+    # Defensive: a source could report a 1h figure above the total. Clamp so
+    # the 5m bucket never goes negative (Langfuse rejects negative tokens).
+    if one_hour > creation:
+        one_hour = creation
+    return {
+        "input_cache_creation_5m": creation - one_hour,
+        "input_cache_creation_1h": one_hour,
+    }
+
+
 def _usage_details(model: str, bd: dict[str, Any]) -> dict[str, int]:
     """Token counts for one model's generation, keyed the way Langfuse's price
     table for that provider expects."""
-    return {
+    details = {
         "input": int(bd.get("inputTokens", 0)),
         "output": int(bd.get("outputTokens", 0)),
         # Anthropic charges a premium for cache writes; OpenAI does not price
         # them at all, and ccusage reports 0 there, so this key is harmless on
         # non-Anthropic models.
-        "cache_creation_input_tokens": int(bd.get("cacheCreationTokens", 0)),
+        **_cache_write_keys(bd),
         _cache_read_key(model): int(bd.get("cacheReadTokens", 0)),
     }
+    return details
 
 
-def _build_batch(rows: list[dict[str, Any]], host: str, source: str,
-                 granularity: str = "session") -> list[dict[str, Any]]:
-    """Map ccusage rows to a Langfuse ingestion batch.
+def _hex_id(key: str, nbytes: int) -> str:
+    """A deterministic OTel-shaped hex id derived from a stable key.
+
+    The ids must be stable across runs — the hourly timer re-ships a rolling
+    window, and Langfuse (ReplacingMergeTree keyed by span id on v4, upsert by
+    id on the legacy path) deduplicates on them. md5 is fine for this: it is
+    not a security boundary, just a stable 128-bit hash, and it is in the
+    stdlib. traceId is 16 bytes (32 hex chars), spanId 8 bytes (16 hex chars)
+    per the OTLP wire format.
+    """
+    return hashlib.md5(key.encode()).hexdigest()[: 2 * nbytes]
+
+
+def _iso_to_unix_nano(iso: str) -> str:
+    """Parse an ISO 8601 timestamp into unix nanoseconds (OTLP wire format).
+
+    ccusage emits e.g. "2026-06-10T05:00:00.000Z"; the trailing `Z` is
+    RFC 3339 shorthand that `datetime.fromisoformat` only accepts from 3.11,
+    while the shim still targets 3.10 — normalise it first. Naive timestamps
+    are read as UTC.
+    """
+    text = iso.strip()
+    if text.endswith(("Z", "z")):
+        text = text[:-1] + "+00:00"
+    dt = datetime.fromisoformat(text)
+    if dt.tzinfo is None:
+        dt = dt.replace(tzinfo=timezone.utc)
+    micros = (dt - _EPOCH) // timedelta(microseconds=1)
+    return str(micros * 1000)
+
+
+def _attr(key: str, value: Any) -> dict[str, Any]:
+    """One OTLP attribute in JSON encoding. Integers go out as decimal
+    strings — proto3's JSON mapping for 64-bit ints, which every OTLP parser
+    accepts; the Langfuse OTLP processor also tolerates bare numbers."""
+    if isinstance(value, bool):
+        encoded: dict[str, Any] = {"boolValue": value}
+    elif isinstance(value, int):
+        encoded = {"intValue": str(value)}
+    elif isinstance(value, float):
+        encoded = {"doubleValue": value}
+    elif isinstance(value, list):
+        encoded = {"arrayValue": {
+            "values": [{"stringValue": str(v)} for v in value],
+        }}
+    else:
+        encoded = {"stringValue": str(value)}
+    return {"key": key, "value": encoded}
+
+
+def _trace_span_key(host: str, source: str, row: dict[str, Any],
+                    granularity: str) -> str | None:
+    """The stable identity of the trace this ccusage row maps to, or None when
+    the row cannot identify one (no sessionId for session granularity, no date
+    for daily). This key — not a timestamp — anchors the deterministic ids."""
+    if granularity == "daily":
+        date = row.get("date")
+        return f"ccusage:{host}:{source}:{date}" if date else None
+    sid = row.get("sessionId")
+    return f"ccusage:{host}:{source}:sess:{sid}" if sid else None
+
+
+def _row_times(row: dict[str, Any], since: str,
+               granularity: str) -> tuple[str, str]:
+    """(start, end) as ISO strings for one ccusage row.
+
+    The start time must be stable across runs: on Langfuse v4 the event row is
+    keyed by (project, start minute, trace id, span id, start time), so a start
+    that moved between re-ships would strand the old row instead of updating
+    it. Row-provided times satisfy that; the fallback — the start of the
+    `--since` window — is deterministic for a given window too.
+    """
+    if granularity == "daily":
+        return f"{row['date']}T00:00:00Z", f"{row['date']}T23:59:59Z"
+    start = row.get("firstActivity") or row.get("lastActivity") \
+        or f"{since}T00:00:00Z"
+    end = row.get("lastActivity") or start
+    return start, end
+
+
+def _build_spans(rows: list[dict[str, Any]], host: str, source: str,
+                 since: str, granularity: str = "session") -> list[dict[str,
+                                                                          Any]]:
+    """Map ccusage rows to an OTLP/JSON batch for Langfuse.
 
     granularity is "session" (default) or "daily":
       * session — one trace per ccusage sessionId, timestamped at the session's
@@ -232,9 +368,13 @@ def _build_batch(rows: list[dict[str, Any]], host: str, source: str,
         session / project drove the spend.
       * daily — one trace per calendar day.
 
-    Either way each trace gets one generation-create event per model, carrying
-    token counts in Langfuse v3 `usageDetails` (incl. cache tokens); cost is
-    left to Langfuse to compute from its dated model pricing.
+    Either way each trace is one root span — a root span *is* the trace on the
+    OpenTelemetry path, and carries the trace-level attributes (user, session,
+    tags, name, metadata) that Langfuse v4 denormalizes onto every event row.
+    Each trace gets one generation child span per model, carrying the same
+    trace-level attributes (as the newer Langfuse SDKs do) plus token counts in
+    `langfuse.observation.usage_details` (incl. cache tokens); cost is left to
+    Langfuse to compute from its dated model pricing.
 
     ccusage reports per-model breakdowns when `modelBreakdowns` is present
     (claude). When it isn't, the model name still lives elsewhere: codex puts
@@ -242,54 +382,63 @@ def _build_batch(rows: list[dict[str, Any]], host: str, source: str,
     name so Langfuse can price the generation; only if no model name is found
     anywhere do we fall back to the source name.
     """
-    events: list[dict[str, Any]] = []
-    now_iso = datetime.now(timezone.utc).isoformat()
+    spans: list[dict[str, Any]] = []
     for row in rows:
+        trace_key = _trace_span_key(host, source, row, granularity)
+        if not trace_key:
+            continue
+        trace_id = _hex_id(trace_key, 16)
+        root_span_id = _hex_id(f"{trace_key}:root", 8)
+        start_iso, end_iso = _row_times(row, since, granularity)
+        try:
+            start_nano = _iso_to_unix_nano(start_iso)
+            end_nano = _iso_to_unix_nano(end_iso)
+        except ValueError:
+            # An unparseable timestamp would poison the whole request; skip
+            # the row and let the next run (or the log) surface it.
+            sys.stderr.write(
+                f"[ccusage-ship] {source}: skipping row with unparseable "
+                f"timestamp {start_iso!r}\n")
+            continue
+
         session_id: str | None = None
+        tags: list[str] = []
         if granularity == "daily":
-            date = row.get("date")
-            if not date:
-                continue
-            trace_id = f"ccusage-{host}-{source}-{date}"
-            trace_ts = start = f"{date}T00:00:00Z"
-            end = f"{date}T23:59:59Z"
+            date = row["date"]
             metadata = {"host": host, "source": source, "date": date}
-            tags: list[str] = []
         else:  # session
-            sid = row.get("sessionId")
-            if not sid:
-                continue
-            session_id = sid
-            trace_id = f"ccusage-{host}-{source}-sess-{sid}"
-            start = row.get("firstActivity") or now_iso
-            end = row.get("lastActivity") or start
-            trace_ts = start
+            session_id = row["sessionId"]
             project = row.get("projectPath")
             label = _project_label(project)
-            metadata = {"host": host, "source": source, "sessionId": sid,
+            metadata = {"host": host, "source": source, "sessionId": session_id,
                         "project": project,
-                        "firstActivity": start, "lastActivity": end}
-            # host -> userId, source -> trace name, so the ONLY tag is the
+                        "firstActivity": start_iso, "lastActivity": end_iso}
+            # host -> user.id, source -> trace name, so the ONLY tag is the
             # project (a machine-independent label). Keeps the tag picker clean.
-            tags = [f"project:{label}"] if label else []
-
-        # Map our dimensions onto Langfuse's first-class fields: host -> userId
-        # (Users view), source -> name, session -> sessionId (Sessions view).
-        trace_body: dict[str, Any] = {
-            "id": trace_id,
-            "name": f"ccusage:{source}",
-            "timestamp": trace_ts,
-            "userId": host,
-            "metadata": metadata,
-            "tags": tags,
-        }
+            if label:
+                tags = [f"project:{label}"]
+
+        # Map our dimensions onto Langfuse's trace-level attributes: host ->
+        # user.id (Users view), session -> session.id (Sessions view),
+        # source -> the trace name. On v4 these ride on every span so each
+        # observation is written once into the fast event tables — the same
+        # denormalization the Langfuse SDKs 4.7+ / 5.4+ do.
+        trace_attrs = [
+            _attr("user.id", host),
+            _attr("langfuse.trace.name", f"ccusage:{source}"),
+            _attr("langfuse.trace.metadata", json.dumps(metadata)),
+        ]
         if session_id:
-            trace_body["sessionId"] = session_id
-        events.append({
-            "id": f"{trace_id}-trace-{int(time.time() * 1000)}",
-            "type": "trace-create",
-            "timestamp": now_iso,
-            "body": trace_body,
+            trace_attrs.append(_attr("session.id", session_id))
+        if tags:
+            trace_attrs.append(_attr("langfuse.trace.tags", tags))
+        spans.append({
+            "traceId": trace_id,
+            "spanId": root_span_id,
+            "name": f"ccusage:{source}",
+            "startTimeUnixNano": start_nano,
+            "endTimeUnixNano": end_nano,
+            "attributes": list(trace_attrs),
         })
 
         breakdowns = row.get("modelBreakdowns") or []
@@ -315,50 +464,82 @@ def _build_batch(rows: list[dict[str, Any]], host: str, source: str,
 
         for bd in breakdowns:
             model = bd.get("modelName") or "unknown"
-            gen_id = f"{trace_id}-gen-{model}"
-            events.append({
-                "id": f"{gen_id}-evt-{int(time.time() * 1000)}",
-                "type": "generation-create",
-                "timestamp": now_iso,
-                "body": {
-                    "id": gen_id,
-                    "traceId": trace_id,
-                    "name": f"{source}:{model}",
-                    "model": model,
-                    "startTime": start,
-                    "endTime": end,
-                    # usageDetails (Langfuse v3) makes every token type
-                    # first-class: cache tokens count toward the totals and
+            gen_key = f"{trace_key}:gen:{model}"
+            spans.append({
+                "traceId": trace_id,
+                "spanId": _hex_id(gen_key, 8),
+                "parentSpanId": root_span_id,
+                "name": f"{source}:{model}",
+                "startTimeUnixNano": start_nano,
+                "endTimeUnixNano": end_nano,
+                # The generation spans carry the same trace-level attributes
+                # as the root (user, session, tags, name, metadata). That is
+                # what the newer Langfuse SDKs do — v4 denormalizes them onto
+                # every event row, so a child observation is attributed
+                # without ever joining back to the trace.
+                "attributes": list(trace_attrs) + [
+                    # Mark the span as a generation so Langfuse prices it as
+                    # an LLM call rather than a plain span.
+                    _attr("langfuse.observation.type", "generation"),
+                    _attr("langfuse.observation.model.name", model),
+                    # usageDetails as a JSON attribute: every token type is
+                    # first-class (cache tokens count toward the totals and
                     # show up in "Usage by type", instead of being buried in
-                    # metadata where Langfuse ignores them. Langfuse sums these
-                    # for the trace's total tokens. The cache_read bucket
-                    # dwarfs input/output, so this is the difference between
-                    # the dashboard undercounting by ~100x and being accurate.
-                    #
-                    # The cache-read key is provider-specific — see
-                    # _cache_read_key.
-                    "usageDetails": _usage_details(model, bd),
+                    # metadata where Langfuse ignores them). Langfuse sums
+                    # these for the trace's total tokens. The cache-read and
+                    # cache-write keys are provider-specific — see
+                    # _cache_read_key / _cache_write_keys.
+                    _attr("langfuse.observation.usage_details",
+                          json.dumps(_usage_details(model, bd))),
                     # No costDetails: Langfuse computes cost itself from these
                     # token counts x its dated model prices (historically
                     # correct), and leaves self-hosted models with no price
                     # definition at 0 instead of a bogus number.
-                },
+                ],
             })
-    return events
+    return spans
+
+
+def _build_batch(rows: list[dict[str, Any]], host: str, source: str,
+                 since: str, granularity: str = "session") -> dict[str, Any]:
+    """Wrap the spans in the OTLP/JSON request envelope."""
+    spans = _build_spans(rows, host, source, since, granularity)
+    return _wrap_spans(spans)
+
+
+def _wrap_spans(spans: list[dict[str, Any]]) -> dict[str, Any]:
+    return {
+        "resourceSpans": [{
+            "resource": {
+                "attributes": [_attr("service.name", "token-usage")],
+            },
+            "scopeSpans": [{
+                "scope": {"name": "token-usage", "version": "1"},
+                "spans": spans,
+            }],
+        }],
+    }
+
+
+def _batch_spans(batch: dict[str, Any]) -> list[dict[str, Any]]:
+    """The spans a batch envelope carries (all sources ship one scope)."""
+    return (batch.get("resourceSpans") or [{}])[0].get(
+        "scopeSpans", [{}])[0].get("spans") or []
 
 
 def _ship(host_url: str, pk: str, sk: str,
-          batch: list[dict[str, Any]]) -> None:
-    if not batch:
+          batch: dict[str, Any]) -> None:
+    spans = _batch_spans(batch)
+    if not spans:
         return
     if os.environ.get("TOKEN_USAGE_DRY_RUN") == "1":
-        print(json.dumps({"batch": batch}, indent=2))
+        print(json.dumps(batch, indent=2))
         return
     # Post in chunks so a source with many sessions stays well under Langfuse's
     # request-size limit; each chunk is an independent ingestion request, and
     # the deterministic ids mean a retried/overlapping chunk just upserts.
-    for i in range(0, len(batch), 100):
-        chunk = batch[i:i + 100]
+    for i in range(0, len(spans), 200):
+        chunk = _wrap_spans(spans[i:i + 200])
         # Retry transient network failures (the in-cluster gateway occasionally
         # resets the connection mid-request); deterministic ids make a retried
         # chunk a safe upsert. Give up after a few tries and let the caller mark
@@ -367,9 +548,9 @@ def _ship(host_url: str, pk: str, sk: str,
         for attempt in range(4):
             try:
                 resp = requests.post(
-                    f"{host_url}/api/public/ingestion",
+                    f"{host_url}{_OTEL_TRACES_PATH}",
                     auth=(pk, sk),
-                    json={"batch": chunk},
+                    json=chunk,
                     timeout=30,
                 )
                 break
@@ -379,19 +560,12 @@ def _ship(host_url: str, pk: str, sk: str,
                 time.sleep(2 * (attempt + 1))
         if resp.status_code >= 400:
             sys.stderr.write(
-                f"[ccusage-ship] Langfuse rejected batch: "
+                f"[ccusage-ship] Langfuse rejected OTLP batch: "
                 f"HTTP {resp.status_code} {resp.text[:500]}\n")
             resp.raise_for_status()
-        # 207 multi-status: the request succeeded but some events may have been
-        # rejected. Surface that instead of silently undercounting.
-        try:
-            errors = (resp.json() or {}).get("errors") or []
-        except ValueError:
-            errors = []
-        if errors:
-            sys.stderr.write(
-                f"[ccusage-ship] {len(errors)} event(s) rejected by Langfuse: "
-                f"{json.dumps(errors[:2])[:400]}\n")
+        # The OTLP endpoint acknowledges receipt and validates shape only;
+        # per-event problems surface server-side afterwards, so unlike the
+        # legacy endpoint there is no 207 errors list to surface here.
 
 
 def _parse_args(argv: list[str]) -> argparse.Namespace:
@@ -470,17 +644,18 @@ def main(argv: list[str] | None = None) -> int:
             sys.stderr.write(f"[ccusage-ship] {source}: {exc}\n")
             failures.append(source)
             continue
-        batch = _build_batch(rows, host, source, granularity)
+        batch = _build_batch(rows, host, source, since, granularity)
         try:
             _ship(langfuse_host, pk, sk, batch)
         except requests.RequestException as exc:
             sys.stderr.write(f"[ccusage-ship] {source}: ship failed: {exc}\n")
             failures.append(source)
             continue
+        span_count = len(_batch_spans(batch))
         unit = "session" if granularity == "session" else "day"
         sys.stderr.write(
             f"[ccusage-ship] {source}: shipped {len(rows)} {unit}(s), "
-            f"{len(batch)} event(s)\n")
+            f"{span_count} span(s)\n")
 
     # Heartbeat only on a fully clean run, so the monitor alerts on any failure
     # (including the timer not firing at all). Skipped in dry-run.
diff --git a/shim/test_ccusage_ship.py b/shim/test_ccusage_ship.py
index 0480182..8570724 100644
--- a/shim/test_ccusage_ship.py
+++ b/shim/test_ccusage_ship.py
@@ -1,11 +1,17 @@
-"""Tests for the Langfuse batch format produced by ccusage-ship.py.
-
-These guard the exact shape the dashboard depends on — usageDetails (incl.
-cache tokens), no costDetails (Langfuse computes cost), the real model name for
-breakdown-less sources like codex, deterministic ids, and slim tags — for both
-the default session granularity and daily.
+"""Tests for the OTLP/JSON spans produced by ccusage-ship.py.
+
+The shim talks to Langfuse's OpenTelemetry ingestion endpoint
+(`POST /api/public/otel/v1/traces`, OTLP/JSON) — the same wire format the
+Langfuse SDKs 4.7+ / 5.4+ use, and the only path whose data lands in Langfuse
+v4's fast event tables. These tests guard the exact shape the dashboard
+depends on: usageDetails (incl. the cache-token pricing keys), no costDetails
+(Langfuse computes cost), the real model name for breakdown-less sources like
+codex, deterministic hex ids (the upsert key), trace-level attributes on the
+root span, and slim tags — for both the default session granularity and daily.
 """
 import importlib.util
+import json
+from datetime import datetime, timezone
 from pathlib import Path
 
 import pytest
@@ -61,61 +67,178 @@ def _codex_daily_row():
     }
 
 
+def _spans(batch):
+    return ship._batch_spans(batch)
+
+
 def _split(batch):
-    traces = [e for e in batch if e["type"] == "trace-create"]
-    gens = [e for e in batch if e["type"] == "generation-create"]
-    return traces, gens
+    spans = _spans(batch)
+    roots = [s for s in spans if "parentSpanId" not in s]
+    gens = [s for s in spans if "parentSpanId" in s]
+    return roots, gens
+
+
+def _attrs(span):
+    attrs = {}
+    for a in span["attributes"]:
+        value = a["value"]
+        if "arrayValue" in value:
+            attrs[a["key"]] = [v["stringValue"]
+                                for v in value["arrayValue"]["values"]]
+        else:
+            attrs[a["key"]] = next(iter(value.values()))
+    return attrs
+
+
+# --- OTLP wire shape --------------------------------------------------------
+
+def test_batch_is_an_otlp_json_envelope():
+    batch = ship._build_batch([_session_row()], HOST, "claude", "2026-06-01")
+    rs = batch["resourceSpans"]
+    assert len(rs) == 1
+    resource = {a["key"]: next(iter(a["value"].values()))
+                for a in rs[0]["resource"]["attributes"]}
+    assert resource["service.name"] == "token-usage"
+    scope = rs[0]["scopeSpans"][0]["scope"]
+    assert scope["name"] == "token-usage"
+    # ids are OTel-shaped hex strings: 32 hex for traceId, 16 for spanId
+    for span in _spans(batch):
+        assert len(span["traceId"]) == 32
+        assert len(span["spanId"]) == 16
+        int(span["traceId"], 16)
+        int(span["spanId"], 16)
+    # timestamps are unix-nano strings
+    assert all(isinstance(s["startTimeUnixNano"], str)
+               and s["startTimeUnixNano"].isdigit()
+               for s in _spans(batch))
+
+
+def test_usage_details_is_json_encoded_in_a_string_attribute():
+    # OTLP attributes cannot carry objects; the Langfuse OTLP processor parses
+    # `langfuse.observation.usage_details` from a JSON string.
+    batch = ship._build_batch([_session_row()], HOST, "claude", "2026-06-01")
+    _, gens = _split(batch)
+    raw = _attrs(gens[0])["langfuse.observation.usage_details"]
+    details = json.loads(raw)
+    assert set(details) == USAGE_KEYS
+    assert details["cache_read_input_tokens"] == 4000
 
 
-# --- session (default) -----------------------------------------------------
+# --- session (default) ------------------------------------------------------
 
 def test_session_is_the_default_granularity():
     # No granularity arg -> session: a row with only a date and no sessionId
     # is skipped, while a session row is shipped.
-    assert ship._build_batch([_daily_row()], HOST, "claude") == []
-    assert ship._build_batch([_session_row()], HOST, "claude") != []
-
-
-def test_session_maps_to_native_langfuse_fields():
-    batch = ship._build_batch([_session_row()], HOST, "claude")
-    traces, gens = _split(batch)
-    body = traces[0]["body"]
-    assert body["id"] == "ccusage-test-host-claude-sess-abc-123"
-    assert body["timestamp"] == "2026-06-10T05:00:00.000Z"  # firstActivity
-    # host -> userId, session -> sessionId, source -> name (all native fields)
-    assert body["userId"] == HOST
-    assert body["sessionId"] == "abc-123"
-    assert body["name"] == "ccusage:claude"
+    assert ship._build_batch([_daily_row()], HOST, "claude", "2026-06-01") \
+        == {"resourceSpans": [{"resource": {"attributes": [
+            {"key": "service.name", "value": {"stringValue": "token-usage"}}]},
+            "scopeSpans": [{"scope": {"name": "token-usage", "version": "1"},
+                            "spans": []}]}]}
+    assert _spans(ship._build_batch(
+        [_session_row()], HOST, "claude", "2026-06-01")) != []
+
+
+def test_session_root_span_carries_the_trace_level_attributes():
+    batch = ship._build_batch([_session_row()], HOST, "claude", "2026-06-01")
+    roots, gens = _split(batch)
+    assert len(roots) == 1 and len(gens) == 1
+    root = roots[0]
+    attrs = _attrs(root)
+    # host -> user.id, session -> session.id, source -> trace name (all native
+    # Langfuse trace fields, denormalized onto the span for v4's fast writes)
+    assert attrs["user.id"] == HOST
+    assert attrs["session.id"] == "abc-123"
+    assert attrs["langfuse.trace.name"] == "ccusage:claude"
+    assert root["name"] == "ccusage:claude"
     # the only tag is the machine-independent project basename; host/source are
-    # NOT tags anymore
-    assert body["tags"] == ["project:whisper-dictate"]
-    assert HOST not in body["tags"] and "claude" not in body["tags"]
+    # NOT tags anymore; tags ride as an OTLP string array
+    assert attrs["langfuse.trace.tags"] == ["project:whisper-dictate"]
+    assert HOST not in attrs["langfuse.trace.tags"]
     # full path kept in metadata for disambiguation
-    assert body["metadata"]["project"] == "D--source-whisper-dictate"
-    assert body["metadata"]["sessionId"] == "abc-123"
-    g = gens[0]["body"]
-    assert g["id"] == "ccusage-test-host-claude-sess-abc-123-gen-claude-opus-4-8"
-    assert g["startTime"] == "2026-06-10T05:00:00.000Z"
-    assert g["endTime"] == "2026-06-10T06:30:00.000Z"
-    assert set(g["usageDetails"]) == USAGE_KEYS
-    assert g["usageDetails"]["cache_read_input_tokens"] == 4000
-    assert "costDetails" not in g and "usage" not in g
+    metadata = json.loads(attrs["langfuse.trace.metadata"])
+    assert metadata["project"] == "D--source-whisper-dictate"
+    assert metadata["sessionId"] == "abc-123"
+    # root span times come from the session's own activity window
+    assert datetime.fromtimestamp(
+        int(root["startTimeUnixNano"]) / 1e9, tz=timezone.utc
+    ).isoformat() == "2026-06-10T05:00:00+00:00"
+    assert datetime.fromtimestamp(
+        int(root["endTimeUnixNano"]) / 1e9, tz=timezone.utc
+    ).isoformat() == "2026-06-10T06:30:00+00:00"
+
+
+def test_generation_is_a_child_span_of_the_root():
+    batch = ship._build_batch([_session_row()], HOST, "claude", "2026-06-01")
+    roots, gens = _split(batch)
+    gen = gens[0]
+    assert gen["parentSpanId"] == roots[0]["spanId"]
+    assert gen["traceId"] == roots[0]["traceId"]
+    attrs = _attrs(gen)
+    assert attrs["langfuse.observation.type"] == "generation"
+    assert attrs["langfuse.observation.model.name"] == "claude-opus-4-8"
+    assert gen["name"] == "claude:claude-opus-4-8"
+    details = json.loads(attrs["langfuse.observation.usage_details"])
+    assert details["input"] == 100 and details["output"] == 200
+    assert "costDetails" not in attrs and "input" in details
+    # the newer Langfuse SDKs denormalize trace-level attributes onto EVERY
+    # observation — v4 writes each row with user/session/tags resolved, no
+    # join against the trace needed
+    assert attrs["user.id"] == HOST
+    assert attrs["session.id"] == "abc-123"
+    assert attrs["langfuse.trace.tags"] == ["project:whisper-dictate"]
+    assert attrs["langfuse.trace.name"] == "ccusage:claude"
+    assert json.loads(attrs["langfuse.trace.metadata"])["sessionId"] == "abc-123"
+
+
+def test_ids_are_deterministic_and_distinct():
+    a = ship._build_batch([_session_row()], HOST, "claude", "2026-06-01")
+    b = ship._build_batch([_session_row()], HOST, "claude", "2026-06-05")
+    assert _spans(a) == _spans(b)  # same row -> byte-identical spans
+
+    other = ship._build_batch(
+        [{**_session_row(), "sessionId": "def-456"}],
+        HOST, "claude", "2026-06-01")
+    root_a, _ = _split(a)
+    root_o, _ = _split(other)
+    assert root_a[0]["traceId"] != root_o[0]["traceId"]
+
+    # within one trace, root and generation span ids differ
+    roots, gens = _split(a)
+    assert roots[0]["spanId"] != gens[0]["spanId"]
 
 
 def test_session_without_id_is_skipped():
-    assert ship._build_batch([{"firstActivity": "x"}], HOST, "claude") == []
-
-
-# --- daily -----------------------------------------------------------------
-
-def test_daily_trace_id_userid_and_no_tags():
-    batch = ship._build_batch([_daily_row()], HOST, "claude", "daily")
-    traces, _ = _split(batch)
-    body = traces[0]["body"]
-    assert body["id"] == "ccusage-test-host-claude-2026-06-10"
-    assert body["userId"] == HOST          # host is a userId, not a tag
-    assert body["tags"] == []              # daily has no project, no tags
-    assert "sessionId" not in body         # daily isn't a session
+    assert _spans(ship._build_batch(
+        [{"firstActivity": "x"}], HOST, "claude", "2026-06-01")) == []
+
+
+# --- daily ------------------------------------------------------------------
+
+def test_daily_root_has_no_session_and_no_tags():
+    batch = ship._build_batch([_daily_row()], HOST, "claude", "2026-06-01",
+                              "daily")
+    roots, _ = _split(batch)
+    attrs = _attrs(roots[0])
+    assert attrs["user.id"] == HOST          # host is a userId, not a tag
+    assert "session.id" not in attrs         # daily isn't a session
+    assert "langfuse.trace.tags" not in attrs  # daily has no project, no tags
+    assert json.loads(attrs["langfuse.trace.metadata"])["date"] == "2026-06-10"
+    # spans a full day
+    assert datetime.fromtimestamp(
+        int(roots[0]["startTimeUnixNano"]) / 1e9, tz=timezone.utc
+    ).isoformat() == "2026-06-10T00:00:00+00:00"
+    assert datetime.fromtimestamp(
+        int(roots[0]["endTimeUnixNano"]) / 1e9, tz=timezone.utc
+    ).isoformat() == "2026-06-10T23:59:59+00:00"
+
+
+def test_session_and_daily_ids_differ_for_the_same_day():
+    s = ship._build_batch([_session_row()], HOST, "claude", "2026-06-01")
+    d = ship._build_batch([_daily_row()], HOST, "claude", "2026-06-01",
+                          "daily")
+    s_roots, _ = _split(s)
+    d_roots, _ = _split(d)
+    assert s_roots[0]["traceId"] != d_roots[0]["traceId"]
 
 
 @pytest.mark.parametrize("path,expected", [
@@ -134,24 +257,31 @@ def test_project_label_unifies_across_machines(path, expected):
     assert ship._project_label(path) == expected
 
 
+# --- token buckets ----------------------------------------------------------
+
 def test_daily_generation_usagedetails_no_costdetails():
-    batch = ship._build_batch([_daily_row()], HOST, "claude", "daily")
+    batch = ship._build_batch([_daily_row()], HOST, "claude", "2026-06-01",
+                              "daily")
     _, gens = _split(batch)
-    body = gens[0]["body"]
-    assert body["model"] == "claude-opus-4-8"
-    assert set(body["usageDetails"]) == USAGE_KEYS
-    assert "costDetails" not in body and "usage" not in body
+    details = json.loads(
+        _attrs(gens[0])["langfuse.observation.usage_details"])
+    assert set(details) == USAGE_KEYS
+    assert "costDetails" not in _attrs(gens[0])
+    # trace attrs ride along on the daily generation too (minus session)
+    assert _attrs(gens[0])["user.id"] == HOST
+    assert "session.id" not in _attrs(gens[0])
 
 
 def test_codex_uses_real_model_name_so_langfuse_can_price_it():
-    batch = ship._build_batch([_codex_daily_row()], HOST, "codex", "daily")
+    batch = ship._build_batch([_codex_daily_row()], HOST, "codex",
+                              "2026-06-01", "daily")
     _, gens = _split(batch)
-    body = gens[0]["body"]
-    assert body["model"] == "gpt-5.5"  # not "codex"/"aggregate"
+    details = json.loads(
+        _attrs(gens[0])["langfuse.observation.usage_details"])
     # OpenAI models are priced under input_cache_read; Anthropic's key name
     # would leave these tokens worth $0.
-    assert body["usageDetails"]["input_cache_read"] == 60
-    assert "cache_read_input_tokens" not in body["usageDetails"]
+    assert details["input_cache_read"] == 60
+    assert "cache_read_input_tokens" not in details
 
 
 @pytest.mark.parametrize("model,expected", [
@@ -174,11 +304,46 @@ def test_cache_read_key_matches_the_provider_langfuse_prices(model, expected):
     assert other not in details
 
 
+def test_cache_writes_default_to_the_aggregate_key():
+    # No TTL split recorded -> the single key every provider prices.
+    details = ship._usage_details("claude-opus-4-8", {"cacheCreationTokens": 9})
+    assert details["cache_creation_input_tokens"] == 9
+    assert "input_cache_creation_5m" not in details
+    assert "input_cache_creation_1h" not in details
+
+
+def test_cache_writes_split_by_ttl_when_ccusage_records_it():
+    # ccusage >= 20.0.49 reports the 1-hour slice of Claude cache writes;
+    # Langfuse prices the two TTLs differently, so ship them apart.
+    details = ship._usage_details("claude-opus-4-8", {
+        "cacheCreationTokens": 400, "cacheCreation1hTokens": 300,
+    })
+    assert details["input_cache_creation_5m"] == 100
+    assert details["input_cache_creation_1h"] == 300
+    # never both representations — Langfuse sums usageDetails, so the
+    # aggregate key alongside its own parts would double-count the cost
+    assert "cache_creation_input_tokens" not in details
+    assert "input_cache_creation" not in details
+
+
+def test_ttl_split_clamps_an_out_of_range_one_hour_figure():
+    details = ship._usage_details("claude-opus-4-8", {
+        "cacheCreationTokens": 100, "cacheCreation1hTokens": 900,
+    })
+    assert details["input_cache_creation_5m"] == 0
+    assert details["input_cache_creation_1h"] == 100
+
+
+def test_ttl_split_only_applies_to_nonzero_totals():
+    details = ship._usage_details("gpt-5.5", {"cacheCreationTokens": 0})
+    assert details["cache_creation_input_tokens"] == 0
+
+
 def test_falls_back_to_source_when_no_model_name_anywhere():
     row = {"date": "2026-06-10", "inputTokens": 1, "outputTokens": 2}
-    batch = ship._build_batch([row], HOST, "mystery", "daily")
+    batch = ship._build_batch([row], HOST, "mystery", "2026-06-01", "daily")
     _, gens = _split(batch)
-    assert gens[0]["body"]["model"] == "mystery"
+    assert _attrs(gens[0])["langfuse.observation.model.name"] == "mystery"
 
 
 def test_one_generation_per_model_breakdown():
@@ -188,14 +353,127 @@ def test_one_generation_per_model_breakdown():
         "inputTokens": 1, "outputTokens": 2,
         "cacheCreationTokens": 0, "cacheReadTokens": 0, "cost": 0.01,
     })
-    _, gens = _split(ship._build_batch([row], HOST, "claude", "daily"))
-    assert {g["body"]["model"] for g in gens} == {
+    _, gens = _split(ship._build_batch([row], HOST, "claude", "2026-06-01",
+                                       "daily"))
+    assert {_attrs(g)["langfuse.observation.model.name"] for g in gens} == {
         "claude-opus-4-8", "claude-haiku-4-5"}
+    # distinct generation span ids per model, stable per model
+    ids = {g["spanId"] for g in gens}
+    assert len(ids) == 2
 
 
 def test_daily_rows_without_date_are_skipped():
-    assert ship._build_batch([{"inputTokens": 1}], HOST, "claude", "daily") == []
+    assert _spans(ship._build_batch(
+        [{"inputTokens": 1}], HOST, "claude", "2026-06-01", "daily")) == []
+
+
+# --- timestamps -------------------------------------------------------------
+
+@pytest.mark.parametrize("iso,expected_ns", [
+    ("2026-06-10T05:00:00.000Z", 1781067600000000000),
+    ("2026-06-10T05:00:00+00:00", 1781067600000000000),
+    ("2026-06-10T05:00:00", 1781067600000000000),       # naive read as UTC
+    ("1970-01-01T00:00:00Z", 0),
+])
+def test_iso_to_unix_nano(iso, expected_ns):
+    assert ship._iso_to_unix_nano(iso) == str(expected_ns)
+
+
+def test_row_without_activity_falls_back_to_the_since_window():
+    # The fallback start must be deterministic (it keys the v4 event row), so
+    # it derives from --since, never from the wall clock.
+    start, end = ship._row_times({"sessionId": "x"}, "2026-06-01", "session")
+    assert start == "2026-06-01T00:00:00Z" and end == start
+    # lastActivity alone still anchors the session
+    start, end = ship._row_times(
+        {"sessionId": "x", "lastActivity": "2026-06-10T06:30:00.000Z"},
+        "2026-06-01", "session")
+    assert start == "2026-06-10T06:30:00.000Z" and end == start
+
+
+def test_unparseable_timestamp_skips_the_row_not_the_run(capsys):
+    batch = ship._build_batch(
+        [{"sessionId": "x", "firstActivity": "not-a-date",
+          "modelBreakdowns": []}],
+        HOST, "claude", "2026-06-01")
+    assert _spans(batch) == []
+    assert "unparseable" in capsys.readouterr().err
+
+
+# --- shipping ---------------------------------------------------------------
+
+class _Resp:
+    def __init__(self, status=200, text=""):
+        self.status_code = status
+        self.text = text
+
+    def raise_for_status(self):
+        if self.status_code >= 400:
+            raise ship.requests.HTTPError(self.text)
+
+
+def _install_post(monkeypatch, responses=None):
+    calls = []
+    responses = responses if responses is not None else [_Resp()]
+
+    def post(url, auth=None, json=None, timeout=None):
+        calls.append({"url": url, "auth": auth, "json": json})
+        return responses[min(len(calls), len(responses)) - 1]
+
+    monkeypatch.setattr(ship.requests, "post", post)
+    return calls
+
+
+def test_ship_posts_otlp_json_to_the_otel_endpoint(monkeypatch):
+    calls = _install_post(monkeypatch)
+    batch = ship._build_batch([_session_row()], HOST, "claude", "2026-06-01")
+    ship._ship("https://lf.example", "pk", "sk", batch)
+    assert len(calls) == 1
+    call = calls[0]
+    assert call["url"] == "https://lf.example/api/public/otel/v1/traces"
+    assert call["auth"] == ("pk", "sk")
+    assert _spans(call["json"]) == _spans(batch)
+
+
+def test_ship_chunks_large_batches(monkeypatch):
+    calls = _install_post(monkeypatch)
+    # 100 rows -> 200 spans: exactly one full chunk
+    rows = [{**_session_row(), "sessionId": f"s{i}"} for i in range(100)]
+    batch = ship._build_batch(rows, HOST, "claude", "2026-06-01")
+    ship._ship("https://lf.example", "pk", "sk", batch)
+    assert [len(_spans(c["json"])) for c in calls] == [200]
+    # 150 rows -> 300 spans: one full chunk plus the remainder
+    rows = [{**_session_row(), "sessionId": f"t{i}"} for i in range(150)]
+    batch = ship._build_batch(rows, HOST, "claude", "2026-06-01")
+    calls.clear()
+    ship._ship("https://lf.example", "pk", "sk", batch)
+    assert [len(_spans(c["json"])) for c in calls] == [200, 100]
+
+
+def test_ship_empty_batch_posts_nothing(monkeypatch):
+    calls = _install_post(monkeypatch)
+    ship._ship("https://lf.example", "pk", "sk",
+               ship._build_batch([], HOST, "claude", "2026-06-01"))
+    assert calls == []
+
+
+def test_ship_rejects_error_responses(monkeypatch):
+    _install_post(monkeypatch, [_Resp(400, "bad request")])
+    batch = ship._build_batch([_session_row()], HOST, "claude", "2026-06-01")
+    with pytest.raises(ship.requests.HTTPError):
+        ship._ship("https://lf.example", "pk", "sk", batch)
+
+
+def test_ship_dry_run_prints_instead_of_posting(monkeypatch, capsys):
+    calls = _install_post(monkeypatch)
+    monkeypatch.setenv("TOKEN_USAGE_DRY_RUN", "1")
+    batch = ship._build_batch([_session_row()], HOST, "claude", "2026-06-01")
+    ship._ship("https://lf.example", "pk", "sk", batch)
+    assert calls == []
+    assert json.loads(capsys.readouterr().out) == batch
+
 
+# --- misc -------------------------------------------------------------------
 
 def test_ccusage_subprocess_is_windowless_on_windows():
     # ccusage spawns under pythonw for the silent Scheduled Task; on Windows the
@@ -211,12 +489,12 @@ def test_heartbeat_pings_url_and_swallows_errors(monkeypatch):
     # success ping hits exactly the configured URL
     calls = []
 
-    class _Resp:
+    class _PingResp:
         def raise_for_status(self):
             pass
 
     monkeypatch.setattr(ship.requests, "get",
-                        lambda url, timeout=None: calls.append(url) or _Resp())
+                        lambda url, timeout=None: calls.append(url) or _PingResp())
     ship._ping_heartbeat("https://hc.example/abc")
     assert calls == ["https://hc.example/abc"]
 
```

Not shown inline: charts/langfuse-stack/Chart.lock (+3/-3, generated/lock file, not shown)
