# Task S107 (saga, bug/debug)
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the saga repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

This was reported from production; you have no access to the cluster, so work from the repository.

User request:
After deploying #104, production answers `404 unknown model` for `raw-gemma-4-26b`. The bot YAML is in the ConfigMap. Find and fix it, with a test.

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
Root cause: deploy/k8s/gateway.yaml mounts each bot file by subPath, so the new bot's YAML is in the ConfigMap but not mounted; fix the manifest and add a test that fails when any configured bot lacks a mount.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| pytest-unit | PASS (511 passed 11 skipped) | PASS (512 passed 11 skipped) | PASS (516 passed 11 skipped) | PASS (513 passed 11 skipped) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/README.md b/README.md
index c7b34f8..44554e8 100644
--- a/README.md
+++ b/README.md
@@ -275,7 +275,9 @@ OpenRouter-nøglen, dens model-allowlist og månedsloft styres af
 `tofu/openrouter` i homelab-repoet, der skriver nøglen til
 `kv/shared/saga/openrouter` (VaultStaticSecret `saga-openrouter-key`). En ny
 model skal på allowlisten dér, ellers afviser OpenRouter kaldet. Rå bots vises
-kun på saga.ai-ops.dk (`deploy/k8s/librechat-config-aiops.yaml`).
+kun på saga.ai-ops.dk (`deploy/k8s/librechat-config-aiops.yaml`). Som alle bots
+i k8s skal filen både stå i `saga-config-bots` i `kustomization.yaml` og have
+sit eget `subPath`-mount i `gateway.yaml`, ellers svarer gatewayen "unknown model".
 
 ## Guardrails
 
diff --git a/deploy/k8s/gateway.yaml b/deploy/k8s/gateway.yaml
index 295f56a..732f38c 100644
--- a/deploy/k8s/gateway.yaml
+++ b/deploy/k8s/gateway.yaml
@@ -444,6 +444,10 @@ spec:
               mountPath: /etc/saga/config/bots/intern-ai-raadgiver.yaml
               subPath: intern-ai-raadgiver.yaml
               readOnly: true
+            - name: config-bots
+              mountPath: /etc/saga/config/bots/raw-gemma-4-26b.yaml
+              subPath: raw-gemma-4-26b.yaml
+              readOnly: true
             - name: hf-cache
               mountPath: /cache/hf
             # Projected API credentials (token, CA, namespace) at the standard
diff --git a/tests/unit/test_gateway_manifest.py b/tests/unit/test_gateway_manifest.py
new file mode 100644
index 0000000..4d9608c
--- /dev/null
+++ b/tests/unit/test_gateway_manifest.py
@@ -0,0 +1,30 @@
+"""The gateway mounts bot files one by one (subPath), so a bot added to the
+saga-config-bots ConfigMap is invisible to the gateway until it also gets a
+mount -- the gateway then 404s it as an unknown model."""
+
+from __future__ import annotations
+
+from pathlib import Path
+
+import yaml
+
+K8S = Path(__file__).resolve().parents[2] / "deploy" / "k8s"
+
+
+def test_every_deployed_bot_is_mounted_in_the_gateway() -> None:
+    kustomization = yaml.safe_load((K8S / "kustomization.yaml").read_text())
+    (bots_cm,) = [
+        g for g in kustomization["configMapGenerator"] if g["name"] == "saga-config-bots"
+    ]
+    in_configmap = {Path(f).name for f in bots_cm["files"]}
+
+    deployment = next(
+        d for d in yaml.safe_load_all((K8S / "gateway.yaml").read_text())
+        if d and d["kind"] == "Deployment"
+    )
+    (container,) = [
+        c for c in deployment["spec"]["template"]["spec"]["containers"] if c["name"] == "gateway"
+    ]
+    mounted = {m["subPath"] for m in container["volumeMounts"] if m["name"] == "config-bots"}
+
+    assert mounted == in_configmap
```

## Candidate A: final message to the user
```text
Done. Summary:

## Root cause

#104 added `deploy/k8s/config/bots/raw-gemma-4-26b.yaml` to the `saga-config-bots` **configMapGenerator** (so the YAML really was in the ConfigMap, as reported) and wired the `SAGA_OPENROUTER_API_KEY` env var — but the manifests consume that ConfigMap via **per-file `subPath` mounts**, and no `volumeMount` was added for the new file. The gateway pod therefore never saw the bot file, `ConfigRegistry` loaded only the two RAG bots, and `chat.py:130` answered `404 unknown model: raw-gemma-4-26b`. It's a silent failure: the gateway boots green, serves the other bots, and only 404s on the new one.

## Fix (commit `6ecb63d`)

- `deploy/k8s/gateway.yaml` — the missing subPath mount for `raw-gemma-4-26b.yaml` (the actual 404); the stale "(Add a mount when adding a bot.)" comment now names the enforcing test.
- `deploy/k8s/seed-job.yaml`, `deploy/k8s/refresh-cronjob.yaml` — same mount added for registry parity across all three `saga-config-bots` consumers (harmless there: ingest is collection-driven and raw bots have no collection).
- No other registration needed: `SAGA_K8S_SA_BOTS` is off by default, guardrails profile `internal` already exists, and startup validation (`app.py`) handles raw bots + checks the upstream key env #104 already provided.

## Test

`tests/unit/test_bot_deploy.py` pins the whole propagation chain — bot files on disk → configMapGenerator → subPath mounts in **every** consumer (walking Deployment/Job/CronJob pod specs) → `ConfigRegistry` ids. Verified **red on the pre-fix tree** (3 failures, one per consumer, exactly the missing `raw-gemma-4-26b.yaml` mount) and green after. Also: full unit suite **516 passed / 11 skipped**, ruff check+format clean, `kustomize build` renders all three bot mounts in the gateway Deployment and refresh CronJob.

Committed locally (not pushed). One ops note: applying the manifests rolls the gateway pods (Deployment spec change), which is what makes the bot appear.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/deploy/k8s/gateway.yaml b/deploy/k8s/gateway.yaml
index 295f56a..6d5f823 100644
--- a/deploy/k8s/gateway.yaml
+++ b/deploy/k8s/gateway.yaml
@@ -427,7 +427,11 @@ spec:
             # Per-file subPath mounts: the registry root needs a bots/ subdir,
             # which a nested whole-ConfigMap mount can't create inside a
             # read-only parent mount. subPath lets kubelet create the nested
-            # paths in the container filesystem. (Add a mount when adding a bot.)
+            # paths in the container filesystem. (Add a mount when adding a
+            # bot — tests/unit/test_bot_deploy.py fails the build if a bot is
+            # in the ConfigMap but not mounted here; a missing mount makes the
+            # gateway answer 404 "unknown model" for it while everything else
+            # keeps working, which is how #104 shipped.)
             - name: config
               mountPath: /etc/saga/config/embeddings.yaml
               subPath: embeddings.yaml
@@ -444,6 +448,10 @@ spec:
               mountPath: /etc/saga/config/bots/intern-ai-raadgiver.yaml
               subPath: intern-ai-raadgiver.yaml
               readOnly: true
+            - name: config-bots
+              mountPath: /etc/saga/config/bots/raw-gemma-4-26b.yaml
+              subPath: raw-gemma-4-26b.yaml
+              readOnly: true
             - name: hf-cache
               mountPath: /cache/hf
             # Projected API credentials (token, CA, namespace) at the standard
diff --git a/deploy/k8s/refresh-cronjob.yaml b/deploy/k8s/refresh-cronjob.yaml
index 3f53c05..961da7c 100644
--- a/deploy/k8s/refresh-cronjob.yaml
+++ b/deploy/k8s/refresh-cronjob.yaml
@@ -105,6 +105,10 @@ spec:
                   mountPath: /etc/saga/config/bots/intern-ai-raadgiver.yaml
                   subPath: intern-ai-raadgiver.yaml
                   readOnly: true
+                - name: config-bots
+                  mountPath: /etc/saga/config/bots/raw-gemma-4-26b.yaml
+                  subPath: raw-gemma-4-26b.yaml
+                  readOnly: true
                 - name: seed
                   mountPath: /etc/saga/seed
                   readOnly: true
diff --git a/deploy/k8s/seed-job.yaml b/deploy/k8s/seed-job.yaml
index 93d3530..18f756e 100644
--- a/deploy/k8s/seed-job.yaml
+++ b/deploy/k8s/seed-job.yaml
@@ -91,6 +91,10 @@ spec:
               mountPath: /etc/saga/config/bots/intern-ai-raadgiver.yaml
               subPath: intern-ai-raadgiver.yaml
               readOnly: true
+            - name: config-bots
+              mountPath: /etc/saga/config/bots/raw-gemma-4-26b.yaml
+              subPath: raw-gemma-4-26b.yaml
+              readOnly: true
             - name: seed
               mountPath: /etc/saga/seed
               readOnly: true
diff --git a/tests/unit/test_bot_deploy.py b/tests/unit/test_bot_deploy.py
new file mode 100644
index 0000000..fba98e9
--- /dev/null
+++ b/tests/unit/test_bot_deploy.py
@@ -0,0 +1,129 @@
+"""Every deployed bot file must reach every consumer of the bots ConfigMap.
+
+The k8s manifests mount the ``saga-config-bots`` ConfigMap ONE FILE AT A
+TIME via ``subPath`` (the registry root needs a ``bots/`` subdir, which a
+nested whole-ConfigMap mount can't create — see the volumeMounts comment
+in gateway.yaml). The flip side: a bot registered in the configMapGenerator
+but missing its volumeMount is silently ABSENT from the running registry.
+The gateway starts fine, serves the other bots, and answers
+``404 unknown model`` for the new one — which is exactly how #104 shipped
+(``raw-gemma-4-26b`` was in the ConfigMap but never mounted).
+
+These tests pin the whole chain so a bot cannot half-land again:
+
+    bots/*.yaml on disk  ->  configMapGenerator  ->  subPath mounts
+                                    ->  registry ids (deploy/k8s/config)
+"""
+
+from __future__ import annotations
+
+from pathlib import Path
+
+import pytest
+import yaml
+
+from saga.config import ConfigRegistry
+
+REPO = Path(__file__).resolve().parents[2]
+K8S = REPO / "deploy" / "k8s"
+BOTS_DIR = K8S / "config" / "bots"
+MOUNT_ROOT = "/etc/saga/config/bots"
+
+# Every manifest that mounts the saga-config-bots ConfigMap per file. Add a
+# manifest here when a new workload starts consuming bot config.
+CONSUMERS = ("gateway.yaml", "seed-job.yaml", "refresh-cronjob.yaml")
+
+
+def _bot_yaml_files() -> set[str]:
+    """Bot YAMLs on disk (the registry's source of truth for what exists)."""
+    return {p.name for p in sorted(BOTS_DIR.glob("*.yaml")) if not p.name.startswith("_")}
+
+
+def _generator_bot_keys() -> set[str]:
+    """ConfigMap keys the saga-config-bots configMapGenerator produces.
+
+    Entries are either ``path`` (key = basename) or ``key=path``.
+    """
+    kustomization = yaml.safe_load((K8S / "kustomization.yaml").read_text())
+    generators = [g for g in kustomization["configMapGenerator"] if g["name"] == "saga-config-bots"]
+    assert len(generators) == 1, "saga-config-bots must have exactly one generator"
+    return {
+        entry.split("=", 1)[0] if "=" in entry else Path(entry).name
+        for entry in generators[0]["files"]
+    }
+
+
+def _bot_mounts(manifest_name: str) -> dict[str, str]:
+    """{subPath: mountPath} for every saga-config-bots mount in a manifest.
+
+    Walks every YAML document and every container/pod-template in it, so
+    Deployment, Job, and CronJob shapes all work without per-kind parsing.
+    """
+    docs = list(yaml.safe_load_all((K8S / manifest_name).read_text()))
+
+    # The volume name that carries the bots ConfigMap in this manifest
+    # (source manifests reference the un-suffixed generator name).
+    volume_names = {
+        node["name"]
+        for doc in docs
+        for node in _walk(doc)
+        if isinstance(node.get("configMap"), dict)
+        and str(node["configMap"].get("name", "")).startswith("saga-config-bots")
+    }
+    assert volume_names, f"{manifest_name} declares no saga-config-bots volume"
+
+    mounts: dict[str, str] = {}
+    for doc in docs:
+        for node in _walk(doc):
+            node_mounts = node.get("volumeMounts")
+            if not isinstance(node_mounts, list):
+                continue
+            for mount in node_mounts:
+                if mount.get("name") not in volume_names:
+                    continue
+                sub_path = mount.get("subPath")
+                assert sub_path, (
+                    f"{manifest_name}: saga-config-bots mount without subPath "
+                    f"(a whole-volume mount would shadow per-file mounts): {mount}"
+                )
+                assert mount["mountPath"] == f"{MOUNT_ROOT}/{sub_path}", (
+                    f"{manifest_name}: bot mountPath does not match its subPath: {mount}"
+                )
+                mounts[sub_path] = mount["mountPath"]
+    return mounts
+
+
+def _walk(node: object):
+    """Yield every dict anywhere inside a parsed YAML structure."""
+    if isinstance(node, dict):
+        yield node
+        for value in node.values():
+            yield from _walk(value)
+    elif isinstance(node, list):
+        for item in node:
+            yield from _walk(item)
+
+
+def test_every_bot_file_is_registered_in_the_configmap_generator() -> None:
+    # A bot file on disk that the generator misses never reaches ANY pod —
+    # the gateway keeps serving the old registry (and the bot looks "added"
+    # because the file exists in git).
+    assert _generator_bot_keys() == _bot_yaml_files()
+
+
+@pytest.mark.parametrize("manifest", CONSUMERS)
+def test_every_configmap_bot_is_mounted_in_consumer(manifest: str) -> None:
+    # THE #104 BUG: the file was in the ConfigMap but had no subPath mount,
+    # so the gateway's registry never saw it and chat 404'd
+    # "unknown model: raw-gemma-4-26b" while /healthz stayed green.
+    assert set(_bot_mounts(manifest)) == _generator_bot_keys()
+
+
+def test_deployed_registry_matches_the_configmap() -> None:
+    # The registry loaded from deploy/k8s/config (what CI validates and the
+    # gateway is expected to serve) must contain exactly the bots shipped in
+    # the ConfigMap — ids == ConfigMap keys minus the .yaml suffix.
+    registry = ConfigRegistry.load(K8S / "config")
+    ids = {bot.id for bot in registry.bots()}
+    keys = {key[: -len(".yaml")] for key in _generator_bot_keys()}
+    assert ids == keys
```

## Candidate B: final message to the user
```text
Done. Work committed locally as `82e132c` — worktree clean.

## Root cause

The `404 unknown model` came from the gateway's registry (`routes/chat.py` resolves the request `model` as a bot id via `get_registry().bot(...)`). In k8s the registry root `SAGA_CONFIG_DIR=/etc/saga/config` is assembled from **per-file subPath mounts** — a whole-ConfigMap mount can't create the `bots/` subdir inside the read-only parent (the comment in `gateway.yaml` even says *"Add a mount when adding a bot"*). PR #104 added `raw-gemma-4-26b.yaml` to the `saga-config-bots` configMapGenerator (so the YAML was in the ConfigMap, as reported) but never added its volumeMount — the running registry only ever saw `ai-regelvejleder` and `intern-ai-raadgiver`. The gateway booted fine and served the other bots; only `raw-gemma-4-26b` was invisible, which is exactly the observed silent 404. (If the file *had* been mounted without the key, the gateway would have refused to start — `SAGA_OPENROUTER_API_KEY` was correctly wired by #104, so only the mount was missing.)

## Fix

- **`deploy/k8s/gateway.yaml`** — added the missing mount: `/etc/saga/config/bots/raw-gemma-4-26b.yaml` ← `subPath: raw-gemma-4-26b.yaml`. The ConfigMap hash change rolls the pods automatically.
- **`deploy/k8s/kustomization.yaml`** — the generator comment now points at the guarding test, mirroring the `librechat-config` convention.

## Test

**`tests/unit/test_gateway_bot_mounts.py`** (runs in CI's slim dep set) pins the contract in the deploy manifests, both directions:
1. Every `saga-config-bots` ConfigMap key must have a `config-bots` subPath mount at `<SAGA_CONFIG_DIR>/bots/<key>` in the gateway — fails on the pre-fix manifest with a message naming this exact bug; also catches stale mounts (kubelet pod-startup failures) and wrong mount paths.
2. Every deployed raw bot's `upstream.api_key_env` must be declared in the gateway env — the gateway fails closed at startup otherwise, so this locks in #104's key wiring for future raw bots.

Deliberately scoped to the gateway only: the seed/refresh jobs mount just the bots whose collections they ingest and never resolve bot ids.

## Verification (all local, no cluster contact)

- New test fails against the pre-fix `gateway.yaml`, passes after the fix.
- `kustomize build deploy/k8s` renders all three bot mounts against the hash-suffixed `saga-config-bots-…` ConfigMap.
- With `SAGA_CONFIG_DIR=deploy/k8s/config` + the wired env var: registry resolves `raw-gemma-4-26b` (→ `google/gemma-4-26b-a4b-it` on OpenRouter) and `_validate_startup` passes.
- Full `tests/unit` green under the CI dependency set (513 passed, 11 skipped); ruff clean. The 5 failures seen only with the full extras installed are pre-existing on HEAD and unrelated.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/deploy/k8s/gateway.yaml b/deploy/k8s/gateway.yaml
index 295f56a..da874fe 100644
--- a/deploy/k8s/gateway.yaml
+++ b/deploy/k8s/gateway.yaml
@@ -427,7 +427,11 @@ spec:
             # Per-file subPath mounts: the registry root needs a bots/ subdir,
             # which a nested whole-ConfigMap mount can't create inside a
             # read-only parent mount. subPath lets kubelet create the nested
-            # paths in the container filesystem. (Add a mount when adding a bot.)
+            # paths in the container filesystem. (Add a mount when adding a bot;
+            # tests/unit/test_gateway_bot_mounts.py fails when one is forgotten
+            # — the #104 bug this file shipped once: the bot YAML was in the
+            # saga-config-bots ConfigMap, but without its mount the registry
+            # never saw it and /v1 answered 404 unknown model.)
             - name: config
               mountPath: /etc/saga/config/embeddings.yaml
               subPath: embeddings.yaml
@@ -444,6 +448,10 @@ spec:
               mountPath: /etc/saga/config/bots/intern-ai-raadgiver.yaml
               subPath: intern-ai-raadgiver.yaml
               readOnly: true
+            - name: config-bots
+              mountPath: /etc/saga/config/bots/raw-gemma-4-26b.yaml
+              subPath: raw-gemma-4-26b.yaml
+              readOnly: true
             - name: hf-cache
               mountPath: /cache/hf
             # Projected API credentials (token, CA, namespace) at the standard
diff --git a/deploy/k8s/kustomization.yaml b/deploy/k8s/kustomization.yaml
index 5ff4215..bd57f8a 100644
--- a/deploy/k8s/kustomization.yaml
+++ b/deploy/k8s/kustomization.yaml
@@ -82,7 +82,11 @@ configMapGenerator:
     files:
       - config/embeddings.yaml
       - config/collections.yaml
-  # Bot definitions — mounted as the bots/ subdir of the config registry root.
+  # Bot definitions — mounted as the bots/ subdir of the config registry root
+  # via per-file subPath mounts in the gateway (a whole-ConfigMap mount cannot
+  # create the subdir under the read-only parent).
+  # tests/unit/test_gateway_bot_mounts.py fails when a file lands here without
+  # its matching gateway volumeMount (the #104 raw-gemma-4-26b 404).
   - name: saga-config-bots
     files:
       - config/bots/ai-regelvejleder.yaml
diff --git a/tests/unit/test_gateway_bot_mounts.py b/tests/unit/test_gateway_bot_mounts.py
new file mode 100644
index 0000000..2c46c16
--- /dev/null
+++ b/tests/unit/test_gateway_bot_mounts.py
@@ -0,0 +1,127 @@
+"""Every bot generated into the ``saga-config-bots`` ConfigMap must be
+subPath-mounted into the gateway pod.
+
+The gateway's config registry root (SAGA_CONFIG_DIR) is assembled from PER-FILE
+subPath mounts: Kubernetes cannot mount a whole ConfigMap as a ``bots/``
+subdirectory of the read-only parent mount, so each bot file needs its own
+volumeMount (see the comment above the mounts in deploy/k8s/gateway.yaml). A
+bot that is only added to the configMapGenerator is therefore IN the ConfigMap
+but INVISIBLE to the registry — /v1 answers ``404 unknown model`` for it. That
+is exactly what production served for ``raw-gemma-4-26b`` after #104 added the
+bot file without its mount.
+
+These tests pin the contract from both sides (the gateway is the only
+component that resolves bot ids on /v1; the seed and refresh jobs mount just
+the bots whose collections they ingest):
+
+* every ``saga-config-bots`` key is mounted at ``<SAGA_CONFIG_DIR>/bots/<key>``
+  in the gateway container, and
+* no gateway mount names a key the ConfigMap does not generate (kubelet then
+  fails the pod at startup), and
+* every deployed raw bot's ``upstream.api_key_env`` is declared in the gateway
+  container env — the gateway refuses to boot when one is missing
+  (``app._validate_startup``), so a raw bot with an unwired key takes the
+  whole deployment down.
+"""
+
+from __future__ import annotations
+
+from pathlib import Path
+
+import yaml
+
+from saga.config import ConfigRegistry
+
+K8S = Path(__file__).resolve().parents[2] / "deploy" / "k8s"
+
+
+def _bot_configmap_keys() -> set[str]:
+    """Keys of the ``saga-config-bots`` configMapGenerator.
+
+    Bare ``dir/file.yaml`` entries key the ConfigMap data by the file's
+    basename; ``key=file.yaml`` entries name the key before the ``=``.
+    """
+    kus = yaml.safe_load((K8S / "kustomization.yaml").read_text())
+    for gen in kus.get("configMapGenerator", []):
+        if gen.get("name") == "saga-config-bots":
+            keys: set[str] = set()
+            for entry in gen.get("files", []):
+                head, sep, _tail = str(entry).partition("=")
+                keys.add(head if sep else Path(head).name)
+            return keys
+    raise AssertionError("saga-config-bots generator missing from kustomization.yaml")
+
+
+def _gateway_container() -> dict:
+    doc = next(
+        d
+        for d in yaml.safe_load_all((K8S / "gateway.yaml").read_text())
+        if d and d.get("kind") == "Deployment"
+    )
+    containers = doc["spec"]["template"]["spec"]["containers"]
+    return next(c for c in containers if c["name"] == "gateway")
+
+
+def _config_dir() -> str:
+    for env in _gateway_container().get("env", []):
+        if env["name"] == "SAGA_CONFIG_DIR":
+            return env["value"].rstrip("/")
+    raise AssertionError("gateway declares no SAGA_CONFIG_DIR")
+
+
+def _gateway_bot_mounts() -> dict[str, str]:
+    """{subPath: mountPath} of the gateway's config-bots volumeMounts."""
+    return {
+        vm["subPath"]: vm["mountPath"]
+        for vm in _gateway_container().get("volumeMounts", [])
+        if vm.get("name") == "config-bots"
+    }
+
+
+def test_every_configmap_bot_is_mounted_into_the_gateway() -> None:
+    keys = _bot_configmap_keys()
+    assert keys, "no bot files generated into saga-config-bots"
+
+    mounts = _gateway_bot_mounts()
+
+    missing = keys - set(mounts)
+    assert not missing, (
+        f"bot file(s) {sorted(missing)} are in the saga-config-bots ConfigMap "
+        "but have no config-bots subPath mount in the gateway Deployment: the "
+        f"registry under {_config_dir()}/bots never sees them, so /v1 answers "
+        "`404 unknown model` for those bots — the exact #104 raw-gemma-4-26b "
+        "bug. Add the volumeMount (see the 'Add a mount when adding a bot' "
+        "comment in deploy/k8s/gateway.yaml)."
+    )
+
+    stale = set(mounts) - keys
+    assert not stale, (
+        f"the gateway subPath-mounts bot file(s) {sorted(stale)} that "
+        "saga-config-bots no longer generates: kubelet fails the pod at "
+        "startup on a ConfigMap key that is not there."
+    )
+
+    bots_dir = f"{_config_dir()}/bots"
+    for key, mount_path in sorted(mounts.items()):
+        assert mount_path == f"{bots_dir}/{key}", (
+            f"bot '{key}' is mounted at {mount_path}, expected "
+            f"{bots_dir}/{key} — outside the registry's bots/ dir the "
+            "loaded registry cannot see it."
+        )
+
+
+def test_raw_bots_upstream_keys_are_declared_in_the_gateway_env() -> None:
+    bots_dir = K8S / "config"
+    raw = [b for b in ConfigRegistry.load(bots_dir).bots() if b.pipeline == "raw"]
+
+    declared = {env["name"] for env in _gateway_container().get("env", [])}
+    for bot in raw:
+        # bot.upstream is not None by BotConfig's pipeline validation.
+        assert bot.upstream is not None
+        assert bot.upstream.api_key_env in declared, (
+            f"raw bot '{bot.id}' reads its key from env "
+            f"{bot.upstream.api_key_env}, which the gateway Deployment does "
+            "not declare: the gateway refuses to start (_validate_startup), "
+            "so this takes the whole deployment down. Wire the env var "
+            "(see the raw-bots SAGA_OPENROUTER_API_KEY block in gateway.yaml)."
+        )
```
