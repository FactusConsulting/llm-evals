# Task S103 (saga, feature (Python))
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the saga repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

Context from earlier in the conversation: the user wants Saga's LibreChat front end to offer a raw OpenRouter model (for example Gemma 4 26B) through the Saga gateway. The two messages below were sent in a row.

User request:
Actually ... shouldnt we instead hook up openrouter somehow

Guardrails pii etc stays in my gatwways

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
`pipeline: raw` bots with their own upstream (OpenRouter), no retrieval/citations on that path, but the same safety rails (budget cap, PII, NeMo rails, audit) still apply to raw turns; fail closed when the API key env var is missing; tests; unit tests and check_docs pass.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| pytest-unit | PASS (502 passed 11 skipped) | PASS (510 passed 11 skipped) | PASS (525 passed 11 skipped) | PASS (529 passed 11 skipped) |
| check-docs | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/scripts/check_docs.py b/scripts/check_docs.py
index dc173a5..ea2f7f7 100755
--- a/scripts/check_docs.py
+++ b/scripts/check_docs.py
@@ -172,6 +172,7 @@ ENV_VAR_ALLOWLIST = {
     "SAGA_SCHEMA_VERSION",  # documented forward-compat override, read via os.environ pattern in version.py
     "SAGA_HOSTNAME",  # Caddy/compose-only (compose/docker-compose.yml, compose/caddy/Caddyfile) — not read by Python code
     "SAGA_EMBEDDING_API_KEY",  # declared as `api_key_env` in config/embeddings.yaml and read dynamically via `os.environ[descriptor.api_key_env]` (src/saga/policy/embedding.py) — never appears as a literal string in src/
+    "SAGA_OPENROUTER_API_KEY",  # declared as `upstream.api_key_env` on raw bots (deploy/k8s/config/bots/raw-*.yaml) and read via `os.environ[bot.upstream.api_key_env]` (src/saga/gateway/routes/chat.py)
 }
 
 
diff --git a/src/saga/config/__init__.py b/src/saga/config/__init__.py
index d58b6b8..373f5f3 100644
--- a/src/saga/config/__init__.py
+++ b/src/saga/config/__init__.py
@@ -15,6 +15,7 @@ from saga.config.models import (
     BotConfig,
     BotFeatures,
     BotRetrieval,
+    BotUpstream,
     CollectionConfig,
     EmbeddingDescriptor,
     GuardrailsRef,
@@ -31,6 +32,7 @@ __all__ = [
     "BotConfig",
     "BotFeatures",
     "BotRetrieval",
+    "BotUpstream",
     "CollectionConfig",
     "ConfigError",
     "ConfigRegistry",
diff --git a/src/saga/config/models.py b/src/saga/config/models.py
index e6e192f..c6f4aee 100644
--- a/src/saga/config/models.py
+++ b/src/saga/config/models.py
@@ -208,6 +208,28 @@ class BotAccess(BaseModel):
         return False
 
 
+class BotUpstream(BaseModel):
+    """A raw bot's answer model, instead of the gateway-wide main upstream.
+
+    Any OpenAI-compatible endpoint (e.g. OpenRouter). The key is read from the
+    environment variable named by ``api_key_env`` -- never from YAML -- the
+    same convention as :class:`EmbeddingDescriptor`.
+
+    Raw bots only: a raw turn makes exactly one model call, so nothing else
+    (aux rewrite/decompose, vision summary) has to follow it. The NeMo judge
+    stays on its own model. The gateway-wide llama.cpp knobs
+    (``SAGA_MAIN_THINKING``, ``SAGA_MAIN_DRY_MULTIPLIER``, ``SAGA_UPSTREAM_API``)
+    do not apply: they are tuned for the fleet, not for an arbitrary provider.
+    """
+
+    model_config = ConfigDict(extra="forbid", frozen=True)
+
+    base_url: str
+    model: str
+    api_key_env: str
+    api: Literal["chat", "responses"] = "chat"
+
+
 class BotConfig(BaseModel):
     """A single bot definition (one file under config/bots/)."""
 
@@ -216,13 +238,44 @@ class BotConfig(BaseModel):
     id: str = Field(pattern=r"^[a-z0-9][a-z0-9-]*$")
     name: str
     description: str
-    collection: str  # references a CollectionConfig by name
+    # rag: retrieval + persona prompt + citations (every bot until now).
+    # raw: the user's messages go to the model as-is -- no retrieval, no
+    # system prompt, no Kilder/citation handling. The safety boundary is
+    # unchanged: access, B4 input cap, PII, NeMo input/output rails, audit.
+    pipeline: Literal["rag", "raw"] = "rag"
+    collection: str | None = None  # references a CollectionConfig by name
     # Relative path to the prompt file. Existence is NOT checked here — the
     # gateway (WP3) validates it at startup, and prompts are owned by another
     # WP. We only record the path as declared.
-    prompt: str
+    prompt: str | None = None
+    upstream: BotUpstream | None = None
     guardrails: GuardrailsRef = Field(default_factory=GuardrailsRef)
     features: BotFeatures = Field(default_factory=BotFeatures)
     retrieval: BotRetrieval = Field(default_factory=BotRetrieval)
     # Optional role-based access (#5). Default = open (backward-compatible).
     access: BotAccess = Field(default_factory=BotAccess)
+
+    @model_validator(mode="after")
+    def _validate_pipeline(self) -> BotConfig:
+        if self.pipeline == "rag":
+            missing = [f for f in ("collection", "prompt") if getattr(self, f) is None]
+            if missing:
+                raise ValueError(
+                    f"bot '{self.id}': pipeline 'rag' requires {', '.join(missing)}"
+                )
+            if self.upstream is not None:
+                raise ValueError(
+                    f"bot '{self.id}': upstream is only supported on pipeline 'raw'"
+                )
+        else:
+            # Declared-but-ignored retrieval config would read as if it applied.
+            stray = [f for f in ("collection", "prompt") if getattr(self, f) is not None]
+            if stray:
+                raise ValueError(
+                    f"bot '{self.id}': pipeline 'raw' does not use {', '.join(stray)}"
+                )
+            if self.upstream is None:
+                # Raw prompting exists to reach a model other than the fleet's
+                # RAG answer model; without one it is a misconfiguration.
+                raise ValueError(f"bot '{self.id}': pipeline 'raw' requires an upstream")
+        return self
diff --git a/src/saga/config/registry.py b/src/saga/config/registry.py
index b06d55a..f12394a 100644
--- a/src/saga/config/registry.py
+++ b/src/saga/config/registry.py
@@ -102,12 +102,13 @@ class ConfigRegistry:
                     f"'{coll.embedding}' (known: {known})"
                 )
 
-        # Every bot must reference a known collection, and carry a sane
-        # guardrails profile slug. (The prompt path is intentionally NOT
-        # checked for existence — prompts are owned by another WP and the
-        # gateway validates them at startup.)
+        # Every RAG bot must reference a known collection (raw bots have none;
+        # BotConfig enforces that), and every bot carries a sane guardrails
+        # profile slug. (The prompt path is intentionally NOT checked for
+        # existence — prompts are owned by another WP and the gateway
+        # validates them at startup.)
         for bot in bots.values():
-            if bot.collection not in collections:
+            if bot.collection is not None and bot.collection not in collections:
                 known = ", ".join(sorted(collections)) or "<none>"
                 raise ConfigError(
                     f"bot '{bot.id}' references unknown collection "
diff --git a/src/saga/gateway/app.py b/src/saga/gateway/app.py
index f43ac34..bd88f82 100644
--- a/src/saga/gateway/app.py
+++ b/src/saga/gateway/app.py
@@ -9,6 +9,7 @@ prompt template exists and renders — failing fast with a clear error rather th
 from __future__ import annotations
 
 import logging
+import os
 from contextlib import asynccontextmanager
 
 from fastapi import Depends, FastAPI
@@ -38,7 +39,8 @@ logger = logging.getLogger(__name__)
 
 
 def _validate_startup() -> None:
-    """Load the registry and render every bot's prompt template once.
+    """Load the registry, render every bot's prompt template once, and check
+    that every bot with its own upstream has its API key in the environment.
 
     Raises RuntimeError with a clear message on the first failure so a
     misconfigured deployment dies at boot, not mid-request.
@@ -54,6 +56,10 @@ def _validate_startup() -> None:
 
     for bot in bots:
         validate_bot_prompt(bot)  # raises RuntimeError with context on failure
+        if bot.upstream and not os.environ.get(bot.upstream.api_key_env):
+            raise RuntimeError(
+                f"bot '{bot.id}': upstream key env {bot.upstream.api_key_env} is unset"
+            )
 
     # Every bounded metric series at 0 from boot, so a quiet gateway still
     # exports saga_* series rather than bare HELP/TYPE lines (GitHub #71).
diff --git a/src/saga/gateway/prompts.py b/src/saga/gateway/prompts.py
index 8a801fd..ca78aa2 100644
--- a/src/saga/gateway/prompts.py
+++ b/src/saga/gateway/prompts.py
@@ -119,8 +119,11 @@ def validate_bot_prompt(bot: BotConfig) -> None:
     """Fail fast if ``bot``'s template is missing or does not render.
 
     Exercises both branches (with and without sources) so a template that only
-    breaks on the no-results path is still caught at startup.
+    breaks on the no-results path is still caught at startup. Raw bots have no
+    template, so there is nothing to render.
     """
+    if bot.pipeline == "raw":
+        return
     probe_sources = [
         {
             "title": "Prøvedokument",
diff --git a/src/saga/gateway/routes/chat.py b/src/saga/gateway/routes/chat.py
index ad0b4f7..b4698d8 100644
--- a/src/saga/gateway/routes/chat.py
+++ b/src/saga/gateway/routes/chat.py
@@ -20,6 +20,7 @@ from __future__ import annotations
 
 import json
 import logging
+import os
 import re
 import time
 from collections.abc import Callable
@@ -270,11 +271,13 @@ async def run_turn(
     on_stage: Callable[[str], None] | None = None,
     strict_citations: bool = False,
 ) -> TurnResult:
-    """The RAG pipeline for one turn, shared by every answering route.
+    """The pipeline for one turn, shared by every answering route.
 
     B4 cap, PII, guardrails, query expansion, retrieval, the main call, C4/D2,
     output rails and PII — and exactly one outcome metric + audit row at the
-    terminal point. Access is checked by the caller first.
+    terminal point. Access is checked by the caller first. A raw bot skips
+    expansion, retrieval and C4/D2 and calls its own upstream with the
+    client's messages; everything else is identical.
 
     ``passthrough`` is the client's upstream body (tool keys already stripped).
     ``strict_citations`` (``/v1/answer``) additionally hedges a footer-bearing
@@ -328,7 +331,6 @@ async def run_turn(
     # available we store NOTHING rather than something unredacted — all other
     # audit metadata (bot, outcome, citations, identity, latency) is unaffected.
     audit.question = pii_redact(text_query).text if redaction_available() else None
-    is_drafting = bot.features.drafting
     # Only treat attachments as images if the bot has vision enabled.
     has_images = bot.features.vision and latest_user_has_images(messages)
 
@@ -360,6 +362,210 @@ async def run_turn(
                 guardrail_stage="input",
             )
 
+    if bot.pipeline == "raw":
+        call = _raw_call(bot, messages, passthrough)
+        sources: list[dict] = []
+        effective_query: str | list[str] = text_query
+    else:
+        prepared = await _prepare_rag_call(
+            bot,
+            messages,
+            audit,
+            passthrough=passthrough,
+            text_query=text_query,
+            has_images=has_images,
+            on_stage=on_stage,
+        )
+        if isinstance(prepared, TurnResult):
+            return prepared
+        call, sources, effective_query = prepared
+
+    _stage(on_stage, STAGE_GENERATION)
+    with metrics.time_stage(metrics.STAGE_LLM):
+        status, data = await call_with_fallback(
+            call.url,
+            call.body,
+            call.headers,
+            call.models,
+            timeout=settings.main_timeout,
+            api=call.api,
+        )
+    if status != 200 or not isinstance(data, dict):
+        metrics.record_outcome(metrics.OUTCOME_ERROR, bot.id)
+        audit.emit(metrics.OUTCOME_ERROR)
+        return TurnResult(
+            metrics.OUTCOME_ERROR,
+            sources=sources,
+            effective_query=effective_query,
+            reached_llm=True,
+            upstream_status=status,
+            upstream_data=data,
+        )
+
+    # Token accounting from the upstream `usage` object (guarded when absent).
+    metrics.record_tokens(data.get("usage"), bot.id)
+
+    raw = ""
+    for choice in data.get("choices") or []:
+        raw = (choice.get("message") or {}).get("content") or ""
+        break
+
+    _stage(on_stage, STAGE_GUARDRAILS)
+    if bot.pipeline == "raw":
+        # No gateway prompt and no sources: nothing for the C4 leak guard to
+        # protect and nothing to cite. The rails and PII below still run.
+        answer, hedged, leaked = raw, False, False
+    else:
+        answer, hedged, leaked = _postprocess_turn(
+            raw, sources, enforce_citations=bot.features.citation_enforcement
+        )
+        if strict_citations and not hedged and not _citations_resolve(answer, sources):
+            answer, hedged = _CITATION_HEDGE, True
+    if guardrails:
+        try:
+            output_decision = await guardrails.check_output(
+                guardrails_profile, messages, answer
+            )
+        except GuardrailsUnavailable as exc:
+            if guardrails_settings.fail_closed:
+                raise HTTPException(503, str(exc)) from exc
+            logger.warning(
+                "guardrails unavailable during output check; failing open: %s", exc
+            )
+            output_decision = None
+        if output_decision and not output_decision.passed:
+            _log_guardrail_block(
+                stage="output",
+                profile=guardrails_profile,
+                bot_id=bot.id,
+                rail=output_decision.rail,
+                reason=output_decision.reason,
+                content=output_decision.content,
+                # The rail SUBSTITUTES its canned refusal, so `content` above is
+                # the replacement, not the text that tripped it (issue #28). Only
+                # its length is logged: user text and answers never go to logs.
+                blocked_chars=len(answer),
+            )
+            answer = guardrails_settings.refusal_message
+            metrics.record_guardrail_block("output", bot.id)
+            metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, bot.id)
+            audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="output")
+            return TurnResult(
+                metrics.OUTCOME_GUARDRAIL_BLOCK,
+                answer=answer,
+                sources=sources,
+                effective_query=effective_query,
+                guardrail_stage="output",
+                reached_llm=True,
+            )
+
+    # PII redaction (#6), OUTPUT stage (opt-in, off by default; the PRIMARY
+    # stage). Scrub PII the model may have echoed from context out of the served
+    # answer. Redact the model PROSE only — never the server-built Kilder footer
+    # / URLs — by splitting the footer off, redacting the body, and re-attaching.
+    # Refusals/hedges are skipped (`hedged`, and refusals carry no footer/PII).
+    if (
+        not hedged
+        and pii_settings.enabled
+        and "output" in pii_settings.stages
+    ):
+        body, footer = _split_footer(answer, sources)
+        result = pii_redact(body)
+        if result.changed:
+            for entity, count in result.entities:
+                metrics.record_pii_redaction("output", entity, count)
+            if pii_settings.mode == "block":
+                _log_pii_block(stage="output", bot_id=bot.id, entities=result.entities)
+                metrics.record_guardrail_block("output", bot.id)
+                metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, bot.id)
+                audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="output")
+                return TurnResult(
+                    metrics.OUTCOME_GUARDRAIL_BLOCK,
+                    answer=guardrails_settings.refusal_message,
+                    sources=sources,
+                    effective_query=effective_query,
+                    guardrail_stage="output",
+                    reached_llm=True,
+                )
+            answer = result.text + footer
+
+    # Terminal outcome for a turn that reached the LLM: the D2 citation-hedge is
+    # a distinct product-quality signal; everything else is a served answer.
+    # Classify on the explicit `hedged` flag from _postprocess — NOT on the text
+    # — so a model refusal that happens to open with the hedge phrase is counted
+    # as `answered`, not miscounted as a citation hedge.
+    if hedged:
+        metrics.record_outcome(metrics.OUTCOME_CITATION_HEDGE, bot.id)
+        audit.emit(metrics.OUTCOME_CITATION_HEDGE)
+    else:
+        metrics.record_outcome(metrics.OUTCOME_ANSWERED, bot.id)
+        audit.emit(metrics.OUTCOME_ANSWERED)
+    return TurnResult(
+        metrics.OUTCOME_CITATION_HEDGE if hedged else metrics.OUTCOME_ANSWERED,
+        answer=answer,
+        sources=sources,
+        effective_query=effective_query,
+        leaked=leaked,
+        reached_llm=True,
+    )
+
+
+@dataclass(frozen=True)
+class _UpstreamCall:
+    """The main answer call of one turn, Chat Completions-shaped."""
+
+    url: str
+    models: list[str]
+    headers: dict[str, str]
+    body: dict[str, Any]
+    # None = the gateway-wide SAGA_UPSTREAM_API.
+    api: str | None = None
+
+
+def _raw_call(bot, messages: list[dict], passthrough: dict[str, Any]) -> _UpstreamCall:
+    """The client's messages, unchanged, to the bot's own upstream.
+
+    C5 still applies (no tool affordances). The output cap applies too; the
+    fleet-only knobs (thinking, DRY) do not -- see BotUpstream.
+    """
+    upstream = bot.upstream
+    body = {k: v for k, v in passthrough.items() if k not in _STRIP_KEYS}
+    body["messages"] = messages
+    body["stream"] = False  # unified non-streaming upstream (synthesize_sse)
+    _apply_output_cap(body)
+    return _UpstreamCall(
+        url=f"{upstream.base_url.rstrip('/')}/chat/completions",
+        models=[upstream.model],
+        headers={"Authorization": f"Bearer {os.environ[upstream.api_key_env]}"},
+        body=body,
+        api=upstream.api,
+    )
+
+
+def _apply_output_cap(body: dict[str, Any]) -> None:
+    """SAGA_MAIN_MAX_OUTPUT_TOKENS on the main call; a smaller client cap wins."""
+    cap = settings.main_max_output_tokens
+    if cap > 0:
+        client_cap = body.get("max_tokens") or body.get("max_completion_tokens")
+        body["max_tokens"] = min(cap, int(client_cap)) if client_cap else cap
+        body.pop("max_completion_tokens", None)
+
+
+async def _prepare_rag_call(
+    bot,
+    messages: list[dict],
+    audit: AuditContext,
+    *,
+    passthrough: dict[str, Any],
+    text_query: str,
+    has_images: bool,
+    on_stage: Callable[[str], None] | None,
+) -> tuple[_UpstreamCall, list[dict], str | list[str]] | TurnResult:
+    """Query expansion, retrieval, the no-results refusal and the persona
+    prompt: everything a RAG turn does before the main call. Returns the call
+    plus sources and effective query, or the terminal no-results TurnResult."""
+    is_drafting = bot.features.drafting
+
     upstream_url, upstream_models, headers = _upstream_config()
 
     # Build the retrieval query: text + (optional) image summary. Drafting bots
@@ -534,138 +740,11 @@ async def run_turn(
     # Main-call sampling (thinking, DRY) and output cap from settings; see
     # config.main_call_params. A client cap smaller than ours is kept.
     upstream_body.update(settings.main_call_params())
-    cap = settings.main_max_output_tokens
-    if cap > 0:
-        client_cap = upstream_body.get("max_tokens") or upstream_body.get(
-            "max_completion_tokens"
-        )
-        upstream_body["max_tokens"] = (
-            min(cap, int(client_cap)) if client_cap else cap
-        )
-        upstream_body.pop("max_completion_tokens", None)
-
-    _stage(on_stage, STAGE_GENERATION)
-    with metrics.time_stage(metrics.STAGE_LLM):
-        status, data = await call_with_fallback(
-            upstream_url,
-            upstream_body,
-            headers,
-            upstream_models,
-            timeout=settings.main_timeout,
-        )
-    if status != 200 or not isinstance(data, dict):
-        metrics.record_outcome(metrics.OUTCOME_ERROR, bot.id)
-        audit.emit(metrics.OUTCOME_ERROR)
-        return TurnResult(
-            metrics.OUTCOME_ERROR,
-            sources=sources,
-            effective_query=effective_query,
-            reached_llm=True,
-            upstream_status=status,
-            upstream_data=data,
-        )
-
-    # Token accounting from the upstream `usage` object (guarded when absent).
-    metrics.record_tokens(data.get("usage"), bot.id)
-
-    raw = ""
-    for choice in data.get("choices") or []:
-        raw = (choice.get("message") or {}).get("content") or ""
-        break
-
-    _stage(on_stage, STAGE_GUARDRAILS)
-    answer, hedged, leaked = _postprocess_turn(
-        raw, sources, enforce_citations=bot.features.citation_enforcement
-    )
-    if strict_citations and not hedged and not _citations_resolve(answer, sources):
-        answer, hedged = _CITATION_HEDGE, True
-    if guardrails:
-        try:
-            output_decision = await guardrails.check_output(
-                guardrails_profile, messages, answer
-            )
-        except GuardrailsUnavailable as exc:
-            if guardrails_settings.fail_closed:
-                raise HTTPException(503, str(exc)) from exc
-            logger.warning(
-                "guardrails unavailable during output check; failing open: %s", exc
-            )
-            output_decision = None
-        if output_decision and not output_decision.passed:
-            _log_guardrail_block(
-                stage="output",
-                profile=guardrails_profile,
-                bot_id=bot.id,
-                rail=output_decision.rail,
-                reason=output_decision.reason,
-                content=output_decision.content,
-                # The rail SUBSTITUTES its canned refusal, so `content` above is
-                # the replacement, not the text that tripped it (issue #28). Only
-                # its length is logged: user text and answers never go to logs.
-                blocked_chars=len(answer),
-            )
-            answer = guardrails_settings.refusal_message
-            metrics.record_guardrail_block("output", bot.id)
-            metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, bot.id)
-            audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="output")
-            return TurnResult(
-                metrics.OUTCOME_GUARDRAIL_BLOCK,
-                answer=answer,
-                sources=sources,
-                effective_query=effective_query,
-                guardrail_stage="output",
-                reached_llm=True,
-            )
-
-    # PII redaction (#6), OUTPUT stage (opt-in, off by default; the PRIMARY
-    # stage). Scrub PII the model may have echoed from context out of the served
-    # answer. Redact the model PROSE only — never the server-built Kilder footer
-    # / URLs — by splitting the footer off, redacting the body, and re-attaching.
-    # Refusals/hedges are skipped (`hedged`, and refusals carry no footer/PII).
-    if (
-        not hedged
-        and pii_settings.enabled
-        and "output" in pii_settings.stages
-    ):
-        body, footer = _split_footer(answer, sources)
-        result = pii_redact(body)
-        if result.changed:
-            for entity, count in result.entities:
-                metrics.record_pii_redaction("output", entity, count)
-            if pii_settings.mode == "block":
-                _log_pii_block(stage="output", bot_id=bot.id, entities=result.entities)
-                metrics.record_guardrail_block("output", bot.id)
-                metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, bot.id)
-                audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="output")
-                return TurnResult(
-                    metrics.OUTCOME_GUARDRAIL_BLOCK,
-                    answer=guardrails_settings.refusal_message,
-                    sources=sources,
-                    effective_query=effective_query,
-                    guardrail_stage="output",
-                    reached_llm=True,
-                )
-            answer = result.text + footer
-
-    # Terminal outcome for a turn that reached the LLM: the D2 citation-hedge is
-    # a distinct product-quality signal; everything else is a served answer.
-    # Classify on the explicit `hedged` flag from _postprocess — NOT on the text
-    # — so a model refusal that happens to open with the hedge phrase is counted
-    # as `answered`, not miscounted as a citation hedge.
-    if hedged:
-        metrics.record_outcome(metrics.OUTCOME_CITATION_HEDGE, bot.id)
-        audit.emit(metrics.OUTCOME_CITATION_HEDGE)
-    else:
-        metrics.record_outcome(metrics.OUTCOME_ANSWERED, bot.id)
-        audit.emit(metrics.OUTCOME_ANSWERED)
-    return TurnResult(
-        metrics.OUTCOME_CITATION_HEDGE if hedged else metrics.OUTCOME_ANSWERED,
-        answer=answer,
-        sources=sources,
-        effective_query=effective_query,
-        leaked=leaked,
-        reached_llm=True,
+    _apply_output_cap(upstream_body)
+    call = _UpstreamCall(
+        url=upstream_url, models=upstream_models, headers=headers, body=upstream_body
     )
+    return call, sources, effective_query
 
 
 _CITATION_NUMBER_RE = re.compile(r"\[(\d+)\]")
diff --git a/src/saga/gateway/upstream.py b/src/saga/gateway/upstream.py
index dfe9065..4698b05 100644
--- a/src/saga/gateway/upstream.py
+++ b/src/saga/gateway/upstream.py
@@ -85,16 +85,20 @@ async def call_with_fallback(
     models: list[str],
     *,
     timeout: float = 120.0,
+    api: str | None = None,
 ) -> tuple[int, dict | str]:
     """Non-streaming variant: try each model, return first 200's JSON. On total
     failure return (last_status, last_text).
 
-    ``url`` and ``body`` are always Chat Completions-shaped. With
-    ``settings.upstream_api == "responses"`` the request goes to the
-    ``/responses`` sibling of ``url`` as an Open Responses body, and a 200 is
-    translated back to a Chat Completion dict; error payloads pass through
-    as-is so callers' status handling is unchanged."""
-    use_responses = settings.upstream_api.strip().lower() == "responses"
+    ``url`` and ``body`` are always Chat Completions-shaped. With ``api`` (or,
+    when ``None``, ``settings.upstream_api``) == ``"responses"`` the request
+    goes to the ``/responses`` sibling of ``url`` as an Open Responses body,
+    and a 200 is translated back to a Chat Completion dict; error payloads
+    pass through as-is so callers' status handling is unchanged. A bot with
+    its own upstream passes ``api`` so the fleet-wide setting does not leak
+    onto a provider that may not speak it."""
+    wire_api = settings.upstream_api if api is None else api
+    use_responses = wire_api.strip().lower() == "responses"
     if use_responses:
         url = responses_api.responses_url(url)
     last_status = 502
diff --git a/tests/unit/test_config.py b/tests/unit/test_config.py
index 268bfc3..e03753d 100644
--- a/tests/unit/test_config.py
+++ b/tests/unit/test_config.py
@@ -254,6 +254,58 @@ def test_bot_lookup_unknown_raises_keyerror(tmp_path: Path) -> None:
         reg.bot("nope")
 
 
+_UPSTREAM = """
+    upstream:
+      base_url: https://router.example/api/v1
+      model: vendor/model-x
+      api_key_env: TEST_RAW_KEY
+"""
+
+_RAW_BOT = textwrap.dedent(
+    """
+    id: raw-bot
+    name: Raw
+    description: Test.
+    pipeline: raw
+    """
+)
+
+
+def test_raw_bot_loads_without_collection_or_prompt(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"raw-bot.yaml": _RAW_BOT + textwrap.dedent(_UPSTREAM)},
+    )
+    bot = ConfigRegistry.load(root).bot("raw-bot")
+    assert bot.collection is None and bot.prompt is None
+    assert bot.upstream.api == "chat"
+
+
+@pytest.mark.parametrize(
+    ("yaml_text", "error"),
+    [
+        # A raw bot without its own model would silently use the RAG model.
+        (_RAW_BOT, "requires an upstream"),
+        # Retrieval config on a raw bot would read as if it applied.
+        (_RAW_BOT + "collection: ai-regler\n" + textwrap.dedent(_UPSTREAM), "does not use collection"),
+        # Upstream on a RAG bot: aux/vision side-calls would not follow it.
+        (_bot(extra=_UPSTREAM), "only supported on pipeline 'raw'"),
+        (_bot().replace("collection: ai-regler\n", ""), "requires collection"),
+    ],
+)
+def test_reject_pipeline_misconfiguration(tmp_path: Path, yaml_text: str, error: str) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"bot.yaml": yaml_text},
+    )
+    with pytest.raises(ConfigError, match=error):
+        ConfigRegistry.load(root)
+
+
 # --------------------------------------------------------------------------
 # Role-based access (#5): BotAccess.is_allowed is a pure, HTTP-free decision.
 # --------------------------------------------------------------------------
diff --git a/tests/unit/test_raw_bot.py b/tests/unit/test_raw_bot.py
new file mode 100644
index 0000000..09802b8
--- /dev/null
+++ b/tests/unit/test_raw_bot.py
@@ -0,0 +1,131 @@
+"""Raw bots: the client's messages go to the bot's own upstream, with the
+gateway's safety boundary (rails, audit) still in the path. Retrieval, the
+persona prompt and the Kilder footer are skipped. Upstream is monkeypatched --
+no network."""
+
+from __future__ import annotations
+
+import pytest
+from fastapi.testclient import TestClient
+
+from saga.config import BotConfig
+from saga.gateway import app as app_module
+from saga.gateway.app import app
+from saga.gateway.config import settings
+from saga.gateway.guardrails.service import GuardrailsDecision
+from saga.gateway.guardrails.settings import settings as guardrails_settings
+from saga.gateway.routes import chat as chat_module
+
+_RAW = BotConfig(
+    id="raw-test",
+    name="Raw",
+    description="Rå test.",
+    pipeline="raw",
+    upstream={
+        "base_url": "https://router.example/api/v1/",
+        "model": "vendor/model-x",
+        "api_key_env": "TEST_RAW_KEY",
+    },
+)
+
+
+class _Registry:
+    def bot(self, bot_id):
+        if bot_id != _RAW.id:
+            raise KeyError(bot_id)
+        return _RAW
+
+
+@pytest.fixture
+def client(monkeypatch) -> TestClient:
+    monkeypatch.setenv("TEST_RAW_KEY", "sk-test")
+    monkeypatch.setattr(chat_module, "get_registry", lambda: _Registry())
+
+    async def must_not_run(*args, **kwargs):
+        raise AssertionError("raw bots must not retrieve or expand")
+
+    for name in ("retrieve", "retrieve_multi", "embed_query", "rewrite_query", "decompose_query"):
+        monkeypatch.setattr(chat_module, name, must_not_run)
+    return TestClient(app)
+
+
+def _capture_call(monkeypatch, content: str = "Svar fra modellen.") -> list[dict]:
+    seen: list[dict] = []
+
+    async def fake_call(url, body, headers, models, **kwargs):
+        seen.append({"url": url, "body": body, "headers": headers, "models": models, **kwargs})
+        return 200, {"choices": [{"message": {"role": "assistant", "content": content}}]}
+
+    monkeypatch.setattr(chat_module, "call_with_fallback", fake_call)
+    return seen
+
+
+def test_raw_turn_forwards_client_messages_to_own_upstream(client, monkeypatch):
+    seen = _capture_call(monkeypatch)
+    # The fleet speaks Open Responses; a raw bot's provider must not inherit it.
+    monkeypatch.setattr(settings, "upstream_api", "responses")
+    monkeypatch.setattr(settings, "main_thinking", "off")
+    messages = [
+        {"role": "system", "content": "Du er en hjælpsom assistent."},
+        {"role": "user", "content": "Hej"},
+    ]
+
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "raw-test",
+            "messages": messages,
+            "temperature": 0.2,
+            "tools": [{"type": "function", "function": {"name": "x"}}],
+        },
+    )
+
+    assert resp.status_code == 200
+    assert resp.json()["choices"][0]["message"]["content"] == "Svar fra modellen."
+    (call,) = seen
+    assert call["url"] == "https://router.example/api/v1/chat/completions"
+    assert call["models"] == ["vendor/model-x"]
+    assert call["headers"] == {"Authorization": "Bearer sk-test"}
+    assert call["api"] == "chat"
+    body = call["body"]
+    # No persona prompt, no post-reminder: exactly what the client sent.
+    assert body["messages"] == messages
+    assert body["temperature"] == 0.2
+    # C5 still holds; fleet-only knobs stay off a third-party provider.
+    assert "tools" not in body
+    assert "chat_template_kwargs" not in body
+    assert body["max_tokens"] == settings.main_max_output_tokens
+
+
+def test_raw_turn_output_still_goes_through_guardrails(client, monkeypatch):
+    _capture_call(monkeypatch, content="Noget rails afviser.")
+
+    class BlockingOutput:
+        async def check_input(self, profile, messages):
+            return GuardrailsDecision(passed=True)
+
+        async def check_output(self, profile, messages, answer):
+            return GuardrailsDecision(passed=False, rail="self check output")
+
+    monkeypatch.setattr(chat_module, "get_guardrails_service", lambda: BlockingOutput())
+
+    resp = client.post(
+        "/v1/chat/completions",
+        json={"model": "raw-test", "messages": [{"role": "user", "content": "Hej"}]},
+    )
+
+    assert resp.status_code == 200
+    content = resp.json()["choices"][0]["message"]["content"]
+    assert content == guardrails_settings.refusal_message
+
+
+def test_startup_refuses_raw_bot_without_key(monkeypatch):
+    monkeypatch.delenv("TEST_RAW_KEY", raising=False)
+
+    class Registry:
+        def bots(self):
+            return [_RAW]
+
+    monkeypatch.setattr(app_module, "get_registry", lambda: Registry())
+    with pytest.raises(RuntimeError, match="TEST_RAW_KEY is unset"):
+        app_module._validate_startup()
```

## Candidate A: final message to the user
```text
Done and committed (`c0e1e87`). You were right to push back on the direct-OpenRouter idea — a custom endpoint in LibreChat pointing at `openrouter.ai` would have bypassed every control. So instead, the gateway now serves raw models itself:

## What changed

**Gateway gains a `mode: raw` bot type** — a general-purpose model (e.g. OpenRouter's Gemma 4 26B) offered in LibreChat's dropdown alongside the RAG bots, but routed through the gateway:

- **Skipped** in the raw pipeline (`run_raw_turn` in `src/saga/gateway/routes/chat.py`): retrieval, query expansion, system-prompt injection, no-results refusal, citation enforcement, Kilder footer.
- **Kept — and this is the invariant you asked for**: B4 input-token cap (413), C5 tool-strip + `tool_choice: none`, NeMo guardrails input/output (bot's profile), PII redaction stages, C4 output guard (secret-pattern refusal, unsafe-markup strip), output-token cap, per-bot `access:` control, audit row, metrics/tracing. The protective shell is extracted into shared helpers (`_pii_input_stage`, `_guardrails_input_stage`, `_guardrails_output_check`, `_pii_output_stage`) used by *both* pipelines, so it can't drift.

**Config layer** (`src/saga/config/models.py`): `mode: rag|raw` (default `rag`, fully backward-compatible). Raw bots must not declare `collection`/`prompt`/`retrieval` or RAG-only feature flags — config validation fails at boot. `model:` is the upstream model id, used **exactly, with no fallbacks** — the model the user picks is the one that answers.

**Wiring**: `config/bots/gemma-4-26b.yaml` → `google/gemma-4-26b-a4b-it` (repo + k8s overlay + kustomize generator), added to both LibreChat configs (compose `fetch:true` list and k8s `modelSpecs` + static list), and `/v1/answer` rejects raw bots with `400 raw_model_unsupported` (that API is a RAG contract).

**Tests/docs**: 15 new tests in `tests/unit/test_gateway_raw.py` (no-retrieval/no-system-prompt guarantees, exact-model, guardrail/PII blocks on raw, streaming, access denial, B4, `/v1/answer` rejection) + 8 config-validation tests; full suite 573 passed, ruff clean, docs check + kustomize build pass. Docs: "Rå modeller" section in `docs/architecture.md`, service-contracts, README, CHANGELOG (+ byte-identical theme copies).

One deliberate trade-off to flag: raw turns still stream the way the RAG path does — non-streaming upstream, full-text guard, then synthesized SSE — so a short pause instead of token-by-token output. That keeps the guardrails trivially correct on the raw path too; happy to look at true token streaming separately if you want it.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.env.example b/.env.example
index 5ca69e0..4136126 100644
--- a/.env.example
+++ b/.env.example
@@ -55,6 +55,10 @@ OPENROUTER_BASE_URL=https://openrouter.ai/api/v1
 # håndterer selv fallback server-side via `route: fallback`.
 # OpenRouter tillader højst 3 modeller i alt (primær + 2 fallbacks).
 OPENROUTER_FALLBACK_MODELS=google/gemma-4-26b-a4b-it
+# Bemærk: rå chat-modeller (mode: raw, fx Gemma 4 26B i dropdownen) styres IKKE
+# her — de er deklareret pr. bot i config/bots/gemma-4-26b.yaml (feltet
+# `model:`), så brugerens valgte model altid er den, der svarer (ingen
+# fallbacks). Fallbacks ovenfor gælder kun RAG-bots' hovedkald.
 
 # --- vLLM (når LLM_BACKEND=vllm) ---
 VLLM_BASE_URL=http://vllm:8000/v1
diff --git a/CHANGELOG.md b/CHANGELOG.md
index 58165b6..26dbea5 100644
--- a/CHANGELOG.md
+++ b/CHANGELOG.md
@@ -9,6 +9,17 @@
 Nyheder i Saga i omvendt kronologisk rækkefølge. Skrevet til dig, der bruger
 Saga — ikke til udviklere. Hver post er en opdatering, vi har sat i drift.
 
+## 12. dec 2026 — Ny rå chat-model i dropdownen: Gemma 4 26B
+
+- Der er nu også en generel chat-assistent i Sagas model-dropdown: "Gemma 4
+  26B (rå chat)". Den svarer uden kildehenvisninger og har ikke adgang til
+  vidensbasen — brug den til generelle spørgsmål, og brug AI-regelvejleder
+  eller Intern AI-rådgiver til spørgsmål om regler.
+- Modellen kører via OpenRouter, men chatten går stadig gennem Saga-gatewayens
+  sikkerhedslag: samme sikkerhedsfiltre (guardrails), PII-filtre og
+  logning som de øvrige assistenter. Ingen data går direkte fra din browser
+  til OpenRouter.
+
 ## 19. okt 2026 — Nye AI-regler fra 2026, og Saga kan nu også svare om cloud og datacentre
 
 - Saga kender nu de nye AI-regler fra sommeren 2026: den digitale omnibus om AI
diff --git a/README.md b/README.md
index dd92ca0..89286dd 100644
--- a/README.md
+++ b/README.md
@@ -111,7 +111,9 @@ Starter `postgres`, `gateway`, `librechat` (+ `librechat-mongodb`,
 Åbn `https://localhost/` (selvsigneret cert — accepter browseradvarslen).
 Opret en bruger (registrering er slået til som default) og log ind — begge
 bots (`AI-regelvejleder`, `Intern AI-rådgiver`) står i model-dropdownet så
-snart samlingen er seedet.
+snart samlingen er seedet, og den rå chat-model ("Gemma 4 26B (rå chat)" —
+OpenRouter uden RAG, men bag gatewayens guardrails/PII/audit; se
+"Rå modeller" i `docs/architecture.md`) står der med det samme.
 
 ### 3. Seed demo-korpusset
 
diff --git a/compose/librechat/librechat.yaml b/compose/librechat/librechat.yaml
index 7101b65..7a796dd 100644
--- a/compose/librechat/librechat.yaml
+++ b/compose/librechat/librechat.yaml
@@ -13,6 +13,10 @@ endpoints:
         default:
           - ai-regelvejleder
           - intern-ai-raadgiver
+          # Rå model (mode: raw): generel chat uden RAG, men stadig gennem
+          # gatewayens guardrails/PII/audit. Aldrig et direkte OpenRouter-
+          # endpoint her — det ville omgå gatewayen.
+          - gemma-4-26b
         fetch: true
       titleConvo: true
       titleModel: ai-regelvejleder
diff --git a/config/bots/gemma-4-26b.yaml b/config/bots/gemma-4-26b.yaml
new file mode 100644
index 0000000..be0363d
--- /dev/null
+++ b/config/bots/gemma-4-26b.yaml
@@ -0,0 +1,31 @@
+# Rå chat-model (mode: raw): en generel sprogmodel tilgængelig gennem
+# Saga-gatewayen UDEN RAG — ingen retrieval, ingen indsat system-prompt, ingen
+# kildehenvisninger eller Kilder-footer — men med SAMME beskyttende shell som
+# RAG-bots: B4-token cap, tool-strip (C5), NeMo-guardrails (in/out), PII-trin,
+# audit-sporet, metrics og adgangsstyring. Det er hele pointen: modellen kan
+# være en tredjeparts-cloud-model (her OpenRouter), mens guardrails/PII bliver
+# i gatewayen — LibreChat taler KUN med gatewayen, aldrig direkte med
+# OpenRouter.
+#
+# `model` er den upstream-model-id gatewayen spørger (OPENROUTER_MODEL-udspændt
+# backend). Den bruges PRÆCIS som angivet — ingen fallbacks — så den model
+# brugeren vælger i frontend er den, der svarer. Udelades feltet bruges
+# backendens konfigurerede svar-model (OPENROUTER_MODEL/VLLM_MODEL).
+id: gemma-4-26b
+name: Gemma 4 26B (rå chat)
+description: >
+  Generel chat-assistent uden adgang til Sagas vidensbase. Svarene kommer
+  direkte fra modellen (Gemma 4 26B via OpenRouter) og bygges ikke på Sagas
+  kilder — der er ingen kildehenvisninger. Brug AI-regelvejleder eller Intern
+  AI-rådgiver til spørgsmål om regler. Chatten går stadig gennem
+  Saga-gatewayens sikkerhedslag (guardrails, PII-filtre og audit).
+mode: raw
+model: google/gemma-4-26b-a4b-it
+guardrails:
+  profile: citizen-facing
+# `vision` er det eneste feature-knob der giver mening for en rå model
+# (billeder sendes uændret videre til upstream-modellen). RAG-only flags
+# (citation_enforcement, no_results_hard_refusal, ...) afvises af config-
+# valideringen på raw-bots.
+features:
+  vision: false
diff --git a/deploy/k8s/branding/CHANGELOG.md b/deploy/k8s/branding/CHANGELOG.md
index 58165b6..26dbea5 100644
--- a/deploy/k8s/branding/CHANGELOG.md
+++ b/deploy/k8s/branding/CHANGELOG.md
@@ -9,6 +9,17 @@
 Nyheder i Saga i omvendt kronologisk rækkefølge. Skrevet til dig, der bruger
 Saga — ikke til udviklere. Hver post er en opdatering, vi har sat i drift.
 
+## 12. dec 2026 — Ny rå chat-model i dropdownen: Gemma 4 26B
+
+- Der er nu også en generel chat-assistent i Sagas model-dropdown: "Gemma 4
+  26B (rå chat)". Den svarer uden kildehenvisninger og har ikke adgang til
+  vidensbasen — brug den til generelle spørgsmål, og brug AI-regelvejleder
+  eller Intern AI-rådgiver til spørgsmål om regler.
+- Modellen kører via OpenRouter, men chatten går stadig gennem Saga-gatewayens
+  sikkerhedslag: samme sikkerhedsfiltre (guardrails), PII-filtre og
+  logning som de øvrige assistenter. Ingen data går direkte fra din browser
+  til OpenRouter.
+
 ## 19. okt 2026 — Nye AI-regler fra 2026, og Saga kan nu også svare om cloud og datacentre
 
 - Saga kender nu de nye AI-regler fra sommeren 2026: den digitale omnibus om AI
diff --git a/deploy/k8s/config/bots/gemma-4-26b.yaml b/deploy/k8s/config/bots/gemma-4-26b.yaml
new file mode 100644
index 0000000..c655c7c
--- /dev/null
+++ b/deploy/k8s/config/bots/gemma-4-26b.yaml
@@ -0,0 +1,34 @@
+# Rå chat-model (mode: raw): en generel sprogmodel tilgængelig gennem
+# Saga-gatewayen UDEN RAG — ingen retrieval, ingen indsat system-prompt, ingen
+# kildehenvisninger eller Kilder-footer — men med SAMME beskyttende shell som
+# RAG-bots: B4-token cap, tool-strip (C5), NeMo-guardrails (in/out), PII-trin,
+# audit-sporet, metrics og adgangsstyring. Det er hele pointen: modellen kan
+# være en tredjeparts-cloud-model (her OpenRouter), mens guardrails/PII bliver
+# i gatewayen — LibreChat taler KUN med gatewayen, aldrig direkte med
+# OpenRouter.
+#
+# `model` er den upstream-model-id gatewayen spørger (OPENROUTER_MODEL-udspændt
+# backend). Den bruges PRÆCIS som angivet — ingen fallbacks — så den model
+# brugeren vælger i frontend er den, der svarer. Udelades feltet bruges
+# backendens konfigurerede svar-model (OPENROUTER_MODEL/VLLM_MODEL).
+#
+# Cluster-override: åben bot (som i repo-default config/bots/) — demoen viser
+# en rå cloud-model bag gatewayens sikkerhedslag.
+id: gemma-4-26b
+name: Gemma 4 26B (rå chat)
+description: >
+  Generel chat-assistent uden adgang til Sagas vidensbase. Svarene kommer
+  direkte fra modellen (Gemma 4 26B via OpenRouter) og bygges ikke på Sagas
+  kilder — der er ingen kildehenvisninger. Brug AI-regelvejleder eller Intern
+  AI-rådgiver til spørgsmål om regler. Chatten går stadig gennem
+  Saga-gatewayens sikkerhedslag (guardrails, PII-filtre og audit).
+mode: raw
+model: google/gemma-4-26b-a4b-it
+guardrails:
+  profile: citizen-facing
+# `vision` er det eneste feature-knob der giver mening for en rå model
+# (billeder sendes uændret videre til upstream-modellen). RAG-only flags
+# (citation_enforcement, no_results_hard_refusal, ...) afvises af config-
+# valideringen på raw-bots.
+features:
+  vision: false
diff --git a/deploy/k8s/kustomization.yaml b/deploy/k8s/kustomization.yaml
index 5d63f57..7971684 100644
--- a/deploy/k8s/kustomization.yaml
+++ b/deploy/k8s/kustomization.yaml
@@ -86,6 +86,7 @@ configMapGenerator:
     files:
       - config/bots/ai-regelvejleder.yaml
       - config/bots/intern-ai-raadgiver.yaml
+      - config/bots/gemma-4-26b.yaml
   # LibreChat app config (mounted at /app/librechat.yaml via CONFIG_PATH).
   - name: librechat-config
     files:
diff --git a/deploy/k8s/librechat-config.yaml b/deploy/k8s/librechat-config.yaml
index 9d02c0e..a2f2e49 100644
--- a/deploy/k8s/librechat-config.yaml
+++ b/deploy/k8s/librechat-config.yaml
@@ -58,6 +58,16 @@ modelSpecs:
       preset:
         endpoint: "Saga"
         model: "intern-ai-raadgiver"
+    # Rå model (mode: raw): generel chat uden RAG/kilder, men stadig gennem
+    # gatewayens guardrails/PII/audit — aldrig et direkte OpenRouter-endpoint
+    # her, det ville omgå gatewayen.
+    - name: "gemma-4-26b"
+      label: "Gemma 4 26B (rå chat)"
+      description: "Generel chat uden adgang til vidensbasen — ingen kildehenvisninger. Modellen kører via OpenRouter, men chatten går stadig gennem gatewayens sikkerhedslag (guardrails, PII-filtre, audit)."
+      iconURL: "/theme/saga/assets/saga-logo.svg"
+      preset:
+        endpoint: "Saga"
+        model: "gemma-4-26b"
 
 endpoints:
   custom:
@@ -97,6 +107,9 @@ endpoints:
         default:
           - "ai-regelvejleder"
           - "intern-ai-raadgiver"
+          # Rå model (mode: raw): generel chat uden RAG, men stadig gennem
+          # gatewayens guardrails/PII/audit.
+          - "gemma-4-26b"
         fetch: false
       titleConvo: true
       titleModel: "ai-regelvejleder"
diff --git a/docs/architecture.md b/docs/architecture.md
index dfb72ed..6aa561a 100644
--- a/docs/architecture.md
+++ b/docs/architecture.md
@@ -28,8 +28,8 @@ relevant hvis du planlægger en .NET-variant.
 └────┬─────┘
      │  HTTP :3080
 ┌────▼──────────┐
-│  LibreChat     │  Frontend — 2 bots i model-dropdown
-│  + Mongo       │  (ai-regelvejleder, intern-ai-raadgiver)
+│  LibreChat     │  Frontend — bots i model-dropdown
+│  + Mongo       │  (ai-regelvejleder, intern-ai-raadgiver, gemma-4-26b)
 │  + Meilisearch │
 └────┬───────────┘
      │  POST gateway:8000/v1/chat/completions
@@ -222,6 +222,61 @@ side-LLM-kald (`vision.summarize_image_for_retrieval`, samme upstream) til en
 billedet sendes uændret med i hovedkaldet. Sluk med
 `RETRIEVAL_SUMMARIZE_IMAGES=false` for at spare side-callets latency.
 
+### Rå modeller (`mode: raw`) — chat uden RAG, bag samme sikkerhedslag
+
+En bot med `mode: raw` er en generel chat-model (typisk en tredjeparts
+OpenRouter-model, fx `google/gemma-4-26b-a4b-it`) som LibreChat tilbydes
+side om side med RAG-bots — men **uden at frontend nogensinde taler direkte
+med OpenRouter**. Pointen: modellen kan ligge i en anden providers cloud, mens
+guardrails, PII-filtre og audit forbliver i Saga-gatewayen.
+
+```yaml
+# config/bots/gemma-4-26b.yaml
+id: gemma-4-26b
+name: Gemma 4 26B (rå chat)
+description: >
+  Generel chat-assistent uden adgang til Sagas vidensbase ...
+mode: raw
+model: google/gemma-4-26b-a4b-it   # upstream model-id; bruges PRÆCIS (ingen fallbacks)
+guardrails:
+  profile: citizen-facing
+```
+
+Hvad der SKIPES i raw-pipelinen (`run_raw_turn`): retrieval, query-udvidelse,
+indsat system-prompt, no-results-refusal, citation-enforcement og
+Kilder-footeren. Hvad der BEHOLDES — og dermed ikke kan drifte væk fra
+RAG-pipelinen, da begge deler de samme hjælpefunktioner:
+
+| Beskyttelse | Raw |
+| --- | --- |
+| B4 input-token cap (413) | ja |
+| C5 tool-strip + `tool_choice: none` | ja |
+| PII input/output-trin + audit-kopi (fail-closed) | ja |
+| NeMo guardrails in/out (botens profil) | ja |
+| C4 output-guard (unsafe markup + secret-mønstre) | ja |
+| Output-token cap (`SAGA_MAIN_MAX_OUTPUT_TOKENS`) | ja |
+| Adgangsstyring (`access:`), audit-række, metrics, tracing | ja |
+| Retrieval, system-prompt, kilder/footer, D2/citationer | nej |
+
+Semantik i detaljer: `model` udelades → bruges backendens konfigurerede
+svar-model (`OPENROUTER_MODEL`/`VLLM_MODEL` inkl. fallback-listen). `model`
+sat → bruges den eksakt, **uden** fallbacks, så den model brugeren vælger i
+dropdownen er den, der svarer. Raw-modeller tager IKKE
+`SAGA_MAIN_THINKING`/`_DRY_MULTIPLIER`-knapperne (llama.cpp-specifikke) —
+samtalen sendes videre som klienten sendte den. Streaming er som i RAG-stien
+ikke-token-vis (upstream kaldes non-streaming, guardes i fuld tekst og
+syntetiseres som SSE). Den typede `POST /v1/answer` afviser raw-bots med
+`400 raw_model_unsupported` — den API er en RAG-kontrakt ("answered" kræver
+linked citationer).
+
+Config-validering fejler ved boot på en raw-bot der erklærer
+`collection`/`prompt`/`retrieval` eller RAG-only features
+(`citation_enforcement`, `no_results_hard_refusal`, `query_rewrite`,
+`multi_query`, `drafting`, `advisory_drafting`, `show_evidence`) — de flags kan
+aldrig blive aktive på en rå model, og en stille ignoreret knap er værre end
+en hård fejl. `validate_bot_prompt` er en no-op for raw-bots (der er ingen
+template at rendere).
+
 ### GPU-serialisering af RAG (trin 5 + 6)
 
 `saga.shared.gpu.GPU_LOCK` er en `asyncio.Lock()` som *både* `embed_query`
@@ -652,10 +707,13 @@ Se [`guardrails.md`](guardrails.md) for guardrails-detaljer,
    `config/bots/ai-regelvejleder.yaml` for det fulde skema: `id`, `name`,
    `description`, `collection`, `prompt`, `guardrails.profile`, `features`,
    `retrieval`, valgfri `access`). Skal boten begrænses til bestemte brugere,
-   se "Adgangsstyring pr. bot (`access:`)".
+   se "Adgangsstyring pr. bot (`access:`)"). En **rå model** (generel chat
+   uden RAG, fx en OpenRouter-model bag gatewayens guardrails) er i stedet en
+   bot med `mode: raw` + `model: <upstream-id>` og UDEN
+   `collection`/`prompt` — se ["Rå modeller"](#rå-modeller-mode-raw--chat-uden-rag-bag-samme-sikkerhedslag).
 2. Skriv prompt-templaten på den sti `prompt:` peger på (`prompts/<id>.da.md`)
    — importér `_partials/security.da.md` og følg de to eksisterende bots som
-   skabelon.
+   skabelon. (Spring dette trin over for en raw-bot.)
 3. Hvis boten bruger en NY collection: tilføj den til `config/collections.yaml`
    og kør `saga-ingest run --collection <navn> --source ...` for at fylde den.
 4. Genstart gateway-containeren — `app.py`'s startup-validering renderer hver
diff --git a/docs/service-contracts.md b/docs/service-contracts.md
index 1b845bf..088996c 100644
--- a/docs/service-contracts.md
+++ b/docs/service-contracts.md
@@ -94,7 +94,11 @@ request/response-JSON, `model` er et Saga-bot-id, `stream: true|false`
 understøttes (streaming syntetiseres fra et non-streaming upstream-kald — se
 [`architecture.md`](architecture.md)). Enhver klient der taler OpenAI's
 chat-API (LibreChat i dag) kan tale med enhver implementation af denne
-kontrakt.
+kontrakt. Et bot-id kan pege på to pipeliner: en RAG-bot (default) eller en
+**rå model** (`mode: raw` i botens YAML — samtalen sendes videre til
+upstream-modellen uden retrieval/system-prompt/kilder, men med samme
+guardrails, PII-trin, B4-cap og audit; se ["Rå modeller"](architecture.md#rå-modeller-mode-raw--chat-uden-rag-bag-samme-sikkerhedslag)
+i [`architecture.md`](architecture.md)).
 
 Ved siden af den: **`POST /v1/answer`** (`src/saga/gateway/routes/answer.py`),
 en typet flade til backends der selv bygger spørgsmålet (AI Regelkompas). Samme
diff --git a/frontend/librechat/theme/saga/CHANGELOG.md b/frontend/librechat/theme/saga/CHANGELOG.md
index 58165b6..26dbea5 100644
--- a/frontend/librechat/theme/saga/CHANGELOG.md
+++ b/frontend/librechat/theme/saga/CHANGELOG.md
@@ -9,6 +9,17 @@
 Nyheder i Saga i omvendt kronologisk rækkefølge. Skrevet til dig, der bruger
 Saga — ikke til udviklere. Hver post er en opdatering, vi har sat i drift.
 
+## 12. dec 2026 — Ny rå chat-model i dropdownen: Gemma 4 26B
+
+- Der er nu også en generel chat-assistent i Sagas model-dropdown: "Gemma 4
+  26B (rå chat)". Den svarer uden kildehenvisninger og har ikke adgang til
+  vidensbasen — brug den til generelle spørgsmål, og brug AI-regelvejleder
+  eller Intern AI-rådgiver til spørgsmål om regler.
+- Modellen kører via OpenRouter, men chatten går stadig gennem Saga-gatewayens
+  sikkerhedslag: samme sikkerhedsfiltre (guardrails), PII-filtre og
+  logning som de øvrige assistenter. Ingen data går direkte fra din browser
+  til OpenRouter.
+
 ## 19. okt 2026 — Nye AI-regler fra 2026, og Saga kan nu også svare om cloud og datacentre
 
 - Saga kender nu de nye AI-regler fra sommeren 2026: den digitale omnibus om AI
diff --git a/src/saga/config/models.py b/src/saga/config/models.py
index e6e192f..3091910 100644
--- a/src/saga/config/models.py
+++ b/src/saga/config/models.py
@@ -94,6 +94,21 @@ class GuardrailsRef(BaseModel):
     profile: str = "citizen-facing"
 
 
+# RAG-only feature flags: they only mean something when the bot runs the full
+# RAG pipeline (retrieval, system prompt, citations). A ``raw`` bot that
+# declares any of them explicitly is a config error — fail fast instead of
+# silently ignoring a knob that can never fire.
+_RAG_ONLY_FEATURES: tuple[str, ...] = (
+    "drafting",
+    "advisory_drafting",
+    "no_results_hard_refusal",
+    "citation_enforcement",
+    "query_rewrite",
+    "multi_query",
+    "show_evidence",
+)
+
+
 class BotFeatures(BaseModel):
     """Per-bot feature toggles."""
 
@@ -209,20 +224,86 @@ class BotAccess(BaseModel):
 
 
 class BotConfig(BaseModel):
-    """A single bot definition (one file under config/bots/)."""
+    """A single bot definition (one file under config/bots/).
+
+    ``mode`` decides which pipeline serves the bot:
+
+    * **rag** (the default, every pre-existing bot): retrieval-augmented.
+      Requires ``collection`` + ``prompt``; the gateway retrieves, injects the
+      rendered system prompt, enforces citations and appends the Kilder footer.
+    * **raw**: a plain chat model exposed through the gateway WITHOUT RAG —
+      no retrieval, no injected system prompt, no citations/footer, no
+      no-results refusal. Intended for a general-purpose upstream model
+      (e.g. an OpenRouter model id in ``model``) that the frontend should
+      offer alongside the RAG bots while keeping every gateway protection
+      (B4 cap, tool strip, guardrails, PII stages, audit, metrics, access
+      control) in front of it. Must NOT declare ``collection``/``prompt``
+      (nothing to retrieve or render) and must NOT enable RAG-only features.
+    """
 
     model_config = ConfigDict(extra="forbid", frozen=True)
 
     id: str = Field(pattern=r"^[a-z0-9][a-z0-9-]*$")
     name: str
     description: str
-    collection: str  # references a CollectionConfig by name
+    mode: Literal["rag", "raw"] = "rag"
+    # references a CollectionConfig by name. Required for rag bots, forbidden
+    # for raw bots (validated below).
+    collection: str | None = None
     # Relative path to the prompt file. Existence is NOT checked here — the
     # gateway (WP3) validates it at startup, and prompts are owned by another
-    # WP. We only record the path as declared.
-    prompt: str
+    # WP. We only record the path as declared. Required for rag bots, forbidden
+    # for raw bots (validated below).
+    prompt: str | None = None
+    # Upstream model id override (raw mode only): the model the gateway asks
+    # the configured backend for (e.g. ``google/gemma-4-26b-a4b-it`` on
+    # OpenRouter). Empty (default) = the backend's configured answer model.
+    # An explicitly declared model is used EXACTLY — no fallbacks — so the
+    # frontend's chosen model id is the one that actually answers.
+    model: str = ""
     guardrails: GuardrailsRef = Field(default_factory=GuardrailsRef)
     features: BotFeatures = Field(default_factory=BotFeatures)
     retrieval: BotRetrieval = Field(default_factory=BotRetrieval)
     # Optional role-based access (#5). Default = open (backward-compatible).
     access: BotAccess = Field(default_factory=BotAccess)
+
+    @model_validator(mode="after")
+    def _validate_mode(self) -> BotConfig:
+        if self.mode == "rag":
+            if not self.collection:
+                raise ValueError(
+                    f"bot '{self.id}': rag bots require a 'collection'"
+                )
+            if not self.prompt:
+                raise ValueError(f"bot '{self.id}': rag bots require a 'prompt'")
+            if self.model:
+                raise ValueError(
+                    f"bot '{self.id}': 'model' is only valid for raw bots "
+                    "(rag bots use the backend's configured answer model)"
+                )
+            return self
+
+        # mode == "raw": nothing to retrieve or render.
+        if self.collection:
+            raise ValueError(
+                f"bot '{self.id}': raw bots must not declare a "
+                "'collection' (no retrieval happens)"
+            )
+        if self.prompt:
+            raise ValueError(
+                f"bot '{self.id}': raw bots must not declare a "
+                "'prompt' (no system prompt is injected)"
+            )
+        if "retrieval" in self.model_fields_set:
+            raise ValueError(
+                f"bot '{self.id}': raw bots must not declare "
+                "'retrieval' (no retrieval happens)"
+            )
+        set_features = self.features.model_fields_set
+        declared = [f for f in _RAG_ONLY_FEATURES if f in set_features]
+        if declared:
+            raise ValueError(
+                f"bot '{self.id}': raw bots must not declare RAG-only "
+                f"feature(s): {', '.join(declared)}"
+            )
+        return self
diff --git a/src/saga/config/registry.py b/src/saga/config/registry.py
index b06d55a..75a6485 100644
--- a/src/saga/config/registry.py
+++ b/src/saga/config/registry.py
@@ -102,12 +102,13 @@ class ConfigRegistry:
                     f"'{coll.embedding}' (known: {known})"
                 )
 
-        # Every bot must reference a known collection, and carry a sane
+        # Every rag bot must reference a known collection; raw bots declare
+        # none (validated on BotConfig itself). Every bot carries a sane
         # guardrails profile slug. (The prompt path is intentionally NOT
         # checked for existence — prompts are owned by another WP and the
         # gateway validates them at startup.)
         for bot in bots.values():
-            if bot.collection not in collections:
+            if bot.mode == "rag" and bot.collection not in collections:
                 known = ", ".join(sorted(collections)) or "<none>"
                 raise ConfigError(
                     f"bot '{bot.id}' references unknown collection "
diff --git a/src/saga/gateway/prompts.py b/src/saga/gateway/prompts.py
index 8a801fd..c38ad9c 100644
--- a/src/saga/gateway/prompts.py
+++ b/src/saga/gateway/prompts.py
@@ -119,8 +119,11 @@ def validate_bot_prompt(bot: BotConfig) -> None:
     """Fail fast if ``bot``'s template is missing or does not render.
 
     Exercises both branches (with and without sources) so a template that only
-    breaks on the no-results path is still caught at startup.
+    breaks on the no-results path is still caught at startup. Raw-mode bots
+    (``mode: raw``) have no template by definition — nothing to validate.
     """
+    if bot.mode == "raw":
+        return
     probe_sources = [
         {
             "title": "Prøvedokument",
diff --git a/src/saga/gateway/routes/answer.py b/src/saga/gateway/routes/answer.py
index 705ca79..e599ec0 100644
--- a/src/saga/gateway/routes/answer.py
+++ b/src/saga/gateway/routes/answer.py
@@ -365,6 +365,17 @@ async def answer(request: Request):
         bot = get_registry().bot(req.bot)
     except KeyError:
         return _error(404, "unknown_bot", "Unknown bot.", request_id)
+    # Raw chat models (mode: raw) have no retrieval, citations or typed answer
+    # semantics — the typed API is a RAG contract (answered requires linked
+    # citations). Point chat clients at /v1/chat/completions instead.
+    if bot.mode == "raw":
+        return _error(
+            400,
+            "raw_model_unsupported",
+            "Raw chat models are not served by the typed answer API; "
+            "use /v1/chat/completions.",
+            request_id,
+        )
 
     metrics.set_bot(bot.id)
     audit = AuditContext(request=request, bot=bot.id)
diff --git a/src/saga/gateway/routes/chat.py b/src/saga/gateway/routes/chat.py
index ad0b4f7..88af95c 100644
--- a/src/saga/gateway/routes/chat.py
+++ b/src/saga/gateway/routes/chat.py
@@ -3,6 +3,10 @@
 Port of Chiron's ``gateway/routes/chat.py``, made registry-driven:
 
 * The request ``model`` is a bot id resolved through the config registry.
+  A bot with ``mode: raw`` skips the RAG middle entirely (no retrieval, no
+  system prompt, no citations) and forwards the conversation to the upstream
+  chat model — see :func:`run_raw_turn`. Everything protective (B4 cap, tool
+  strip, guardrails, PII stages, audit) is shared between the two pipelines.
 * Drafting mode is ``bot.features.drafting`` ONLY — Chiron's per-request
   ``_LEGISLATIVE_DRAFT_RE`` keyword sniffing is DELETED. The
   fold-last-3-user-turns-into-the-retrieval-query behaviour is kept, gated on
@@ -162,6 +166,11 @@ async def chat_completions(request: Request):
 
 
 async def _run_chat(request: Request, body: dict, bot, audit: AuditContext):
+    # Raw-mode bots take the non-RAG pipeline (guardrailed passthrough to the
+    # upstream chat model); everything else runs the full RAG pipeline.
+    if bot.mode == "raw":
+        return await _run_raw_chat(request, body, bot, audit)
+
     if not deny_unless_allowed(request, bot, audit):
         return _access_denied_response()
 
@@ -195,6 +204,30 @@ async def _run_chat(request: Request, body: dict, bot, audit: AuditContext):
     )
 
 
+async def _run_raw_chat(request: Request, body: dict, bot, audit: AuditContext):
+    """Wire handling for a raw-mode turn: the same contract as :func:`_run_chat`
+    (stream synthesis, error passthrough) around :func:`run_raw_turn`. No
+    sources exist, so there is no evidence block and no eval payload."""
+    if not deny_unless_allowed(request, bot, audit):
+        return _access_denied_response()
+
+    messages = body.get("messages") or []
+    want_stream = bool(body.get("stream"))
+    # C5: tool affordances never reach upstream; the rest of the client body
+    # (sampling, max_tokens, ...) is passed through as before.
+    passthrough = {k: v for k, v in body.items() if k not in _STRIP_KEYS}
+    turn = await run_raw_turn(bot, messages, audit, passthrough=passthrough)
+
+    if turn.outcome == metrics.OUTCOME_ERROR:
+        if want_stream:
+            return StreamingResponse(
+                synthesize_sse("Beklager — modellen er ikke tilgængelig lige nu."),
+                media_type="text/event-stream",
+            )
+        return JSONResponse(turn.upstream_data, status_code=turn.upstream_status)
+    return _finalize(turn.answer, want_stream, bot.id)
+
+
 def caller_may_use_bot(request: Request, bot) -> bool:
     """Role-based access (#5) plus the ServiceAccount bot allowlist.
 
@@ -261,28 +294,31 @@ def _stage(on_stage: Callable[[str], None] | None, name: str) -> None:
         on_stage(name)
 
 
-async def run_turn(
-    bot,
-    messages: list[dict],
-    audit: AuditContext,
-    *,
-    passthrough: dict[str, Any],
-    on_stage: Callable[[str], None] | None = None,
-    strict_citations: bool = False,
-) -> TurnResult:
-    """The RAG pipeline for one turn, shared by every answering route.
+# --- Shared turn scaffolding (RAG + raw pipelines) ----------------------------
+#
+# The two pipelines differ in the MIDDLE (retrieval + prompt construction vs
+# none) but share the protective shell, so a raw model can never silently
+# drift away from the gateway's guarantees: B4 input cap, PII redaction
+# stages, NeMo guardrails in/out, C5 tool strip, and the same audit/metrics
+# semantics (exactly one outcome + one audit row per turn).
 
-    B4 cap, PII, guardrails, query expansion, retrieval, the main call, C4/D2,
-    output rails and PII — and exactly one outcome metric + audit row at the
-    terminal point. Access is checked by the caller first.
 
-    ``passthrough`` is the client's upstream body (tool keys already stripped).
-    ``strict_citations`` (``/v1/answer``) additionally hedges a footer-bearing
-    answer unless it cites at least one source and every ``[n]`` it uses
-    exists — a typed consumer gets "answered" only for a fully linked answer.
-    """
-    guardrails_profile = _guardrails_profile_for_bot(bot.id, bot.guardrails.profile)
+def _emit_guardrail_block(bot_id: str, audit: AuditContext, *, stage: str) -> None:
+    """The one metrics+audit record for a guardrail/PII block at ``stage``."""
+    metrics.record_guardrail_block(stage, bot_id)
+    metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, bot_id)
+    audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage=stage)
 
+
+def _pii_input_stage(
+    bot, messages: list[dict], audit: AuditContext
+) -> tuple[list[dict], TurnResult | None]:
+    """B4 cap + PII redaction at the INPUT stage, shared by both pipelines.
+
+    Returns ``(possibly-redacted messages, None)`` when the turn may proceed,
+    or ``(messages, blocking TurnResult)`` when it must stop. The B4 cap is
+    enforced first and raises 413 itself; PII ``block`` mode refuses here.
+    """
     # B4 (LLM10): reject oversized input BEFORE any embedding/retrieval/LLM.
     assert_input_within_cap(messages)
 
@@ -297,14 +333,146 @@ async def run_turn(
             metrics.record_pii_redaction("input", entity, count)
         if input_redactions and pii_settings.mode == "block":
             _log_pii_block(stage="input", bot_id=bot.id, entities=input_redactions)
-            metrics.record_guardrail_block("input", bot.id)
-            metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, bot.id)
-            audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="input")
-            return TurnResult(
+            _emit_guardrail_block(bot.id, audit, stage="input")
+            return messages, TurnResult(
                 metrics.OUTCOME_GUARDRAIL_BLOCK,
                 answer=guardrails_settings.refusal_message,
                 guardrail_stage="input",
             )
+    return messages, None
+
+
+async def _guardrails_input_stage(
+    bot, guardrails_profile: str, messages: list[dict], audit: AuditContext
+) -> tuple[Any | None, TurnResult | None]:
+    """NeMo guardrails INPUT check, shared by both pipelines.
+
+    Returns ``(service-or-None, None)`` when the turn may proceed — None also
+    when no service is configured or it failed open — or ``(service, blocking
+    TurnResult)`` when the input rail refused. Raises 503 when ``fail_closed``
+    and the service is unavailable.
+    """
+    guardrails = get_guardrails_service()
+    if not guardrails:
+        return None, None
+    try:
+        input_decision = await guardrails.check_input(guardrails_profile, messages)
+    except GuardrailsUnavailable as exc:
+        if guardrails_settings.fail_closed:
+            raise HTTPException(503, str(exc)) from exc
+        logger.warning("guardrails unavailable; failing open: %s", exc)
+        return None, None
+    if input_decision and not input_decision.passed:
+        _log_guardrail_block(
+            stage="input",
+            profile=guardrails_profile,
+            bot_id=bot.id,
+            rail=input_decision.rail,
+            reason=input_decision.reason,
+            content=input_decision.content,
+        )
+        _emit_guardrail_block(bot.id, audit, stage="input")
+        return guardrails, TurnResult(
+            metrics.OUTCOME_GUARDRAIL_BLOCK,
+            answer=guardrails_settings.refusal_message,
+            guardrail_stage="input",
+        )
+    return guardrails, None
+
+
+async def _guardrails_output_check(
+    guardrails,
+    guardrails_profile: str,
+    *,
+    bot,
+    messages: list[dict],
+    answer: str,
+) -> str | None:
+    """NeMo guardrails OUTPUT check on ``answer`` (shared by both pipelines).
+
+    Returns the canned refusal text when the rail blocks the answer; None when
+    it passes (service absent, no decision, or failed open). Raises 503 when
+    ``fail_closed`` and the service is unavailable.
+    """
+    if not guardrails:
+        return None
+    try:
+        output_decision = await guardrails.check_output(
+            guardrails_profile, messages, answer
+        )
+    except GuardrailsUnavailable as exc:
+        if guardrails_settings.fail_closed:
+            raise HTTPException(503, str(exc)) from exc
+        logger.warning(
+            "guardrails unavailable during output check; failing open: %s", exc
+        )
+        return None
+    if output_decision and not output_decision.passed:
+        _log_guardrail_block(
+            stage="output",
+            profile=guardrails_profile,
+            bot_id=bot.id,
+            rail=output_decision.rail,
+            reason=output_decision.reason,
+            content=output_decision.content,
+            # The rail SUBSTITUTES its canned refusal, so `content` above is
+            # the replacement, not the text that tripped it (issue #28). Only
+            # its length is logged: user text and answers never go to logs.
+            blocked_chars=len(answer),
+        )
+        return guardrails_settings.refusal_message
+    return None
+
+
+def _pii_output_stage(body: str, *, bot_id: str) -> tuple[str, bool]:
+    """PII redaction at the OUTPUT stage (opt-in, off by default; the PRIMARY
+    stage), shared by both pipelines. Scrubs PII the model may have echoed
+    from context out of the served answer. Callers redact the model PROSE only
+    — never server-built Kilder footers/URLs — by splitting the footer off
+    first and re-attaching it after.
+
+    Returns ``(redacted_body, blocked)``. ``blocked`` is True in ``block``
+    mode: the caller must serve the refusal instead of the redacted body.
+    """
+    if not (pii_settings.enabled and "output" in pii_settings.stages):
+        return body, False
+    result = pii_redact(body)
+    if not result.changed:
+        return body, False
+    for entity, count in result.entities:
+        metrics.record_pii_redaction("output", entity, count)
+    if pii_settings.mode == "block":
+        _log_pii_block(stage="output", bot_id=bot_id, entities=result.entities)
+        return body, True
+    return result.text, False
+
+
+async def run_turn(
+    bot,
+    messages: list[dict],
+    audit: AuditContext,
+    *,
+    passthrough: dict[str, Any],
+    on_stage: Callable[[str], None] | None = None,
+    strict_citations: bool = False,
+) -> TurnResult:
+    """The RAG pipeline for one turn, shared by every answering route.
+
+    The protective shell (B4 cap, PII stages, guardrails, tool strip, audit,
+    metrics) is shared with the raw pipeline in :func:`run_raw_turn`; this
+    function adds the RAG middle: query expansion, retrieval, the rendered
+    system prompt, the Kilder footer and D2 citation enforcement.
+
+    ``passthrough`` is the client's upstream body (tool keys already stripped).
+    ``strict_citations`` (``/v1/answer``) additionally hedges a footer-bearing
+    answer unless it cites at least one source and every ``[n]`` it uses
+    exists — a typed consumer gets "answered" only for a fully linked answer.
+    """
+    guardrails_profile = _guardrails_profile_for_bot(bot.id, bot.guardrails.profile)
+
+    messages, block = _pii_input_stage(bot, messages, audit)
+    if block is not None:
+        return block
 
     text_query = latest_user_query(messages)
     # Audit sink: the audit row (saga.audit_log) and its JSON log line are a
@@ -332,33 +500,11 @@ async def run_turn(
     # Only treat attachments as images if the bot has vision enabled.
     has_images = bot.features.vision and latest_user_has_images(messages)
 
-    guardrails = get_guardrails_service()
-    if guardrails:
-        try:
-            input_decision = await guardrails.check_input(guardrails_profile, messages)
-        except GuardrailsUnavailable as exc:
-            if guardrails_settings.fail_closed:
-                raise HTTPException(503, str(exc)) from exc
-            logger.warning("guardrails unavailable; failing open: %s", exc)
-            guardrails = None
-            input_decision = None
-        if input_decision and not input_decision.passed:
-            _log_guardrail_block(
-                stage="input",
-                profile=guardrails_profile,
-                bot_id=bot.id,
-                rail=input_decision.rail,
-                reason=input_decision.reason,
-                content=input_decision.content,
-            )
-            metrics.record_guardrail_block("input", bot.id)
-            metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, bot.id)
-            audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="input")
-            return TurnResult(
-                metrics.OUTCOME_GUARDRAIL_BLOCK,
-                answer=guardrails_settings.refusal_message,
-                guardrail_stage="input",
-            )
+    guardrails, block = await _guardrails_input_stage(
+        bot, guardrails_profile, messages, audit
+    )
+    if block is not None:
+        return block
 
     upstream_url, upstream_models, headers = _upstream_config()
 
@@ -579,73 +725,40 @@ async def run_turn(
     )
     if strict_citations and not hedged and not _citations_resolve(answer, sources):
         answer, hedged = _CITATION_HEDGE, True
-    if guardrails:
-        try:
-            output_decision = await guardrails.check_output(
-                guardrails_profile, messages, answer
-            )
-        except GuardrailsUnavailable as exc:
-            if guardrails_settings.fail_closed:
-                raise HTTPException(503, str(exc)) from exc
-            logger.warning(
-                "guardrails unavailable during output check; failing open: %s", exc
-            )
-            output_decision = None
-        if output_decision and not output_decision.passed:
-            _log_guardrail_block(
-                stage="output",
-                profile=guardrails_profile,
-                bot_id=bot.id,
-                rail=output_decision.rail,
-                reason=output_decision.reason,
-                content=output_decision.content,
-                # The rail SUBSTITUTES its canned refusal, so `content` above is
-                # the replacement, not the text that tripped it (issue #28). Only
-                # its length is logged: user text and answers never go to logs.
-                blocked_chars=len(answer),
-            )
-            answer = guardrails_settings.refusal_message
-            metrics.record_guardrail_block("output", bot.id)
-            metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, bot.id)
-            audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="output")
-            return TurnResult(
-                metrics.OUTCOME_GUARDRAIL_BLOCK,
-                answer=answer,
-                sources=sources,
-                effective_query=effective_query,
-                guardrail_stage="output",
-                reached_llm=True,
-            )
+    refusal = await _guardrails_output_check(
+        guardrails, guardrails_profile, bot=bot, messages=messages, answer=answer
+    )
+    if refusal is not None:
+        answer = refusal
+        _emit_guardrail_block(bot.id, audit, stage="output")
+        return TurnResult(
+            metrics.OUTCOME_GUARDRAIL_BLOCK,
+            answer=answer,
+            sources=sources,
+            effective_query=effective_query,
+            guardrail_stage="output",
+            reached_llm=True,
+        )
 
     # PII redaction (#6), OUTPUT stage (opt-in, off by default; the PRIMARY
     # stage). Scrub PII the model may have echoed from context out of the served
     # answer. Redact the model PROSE only — never the server-built Kilder footer
     # / URLs — by splitting the footer off, redacting the body, and re-attaching.
     # Refusals/hedges are skipped (`hedged`, and refusals carry no footer/PII).
-    if (
-        not hedged
-        and pii_settings.enabled
-        and "output" in pii_settings.stages
-    ):
+    if not hedged:
         body, footer = _split_footer(answer, sources)
-        result = pii_redact(body)
-        if result.changed:
-            for entity, count in result.entities:
-                metrics.record_pii_redaction("output", entity, count)
-            if pii_settings.mode == "block":
-                _log_pii_block(stage="output", bot_id=bot.id, entities=result.entities)
-                metrics.record_guardrail_block("output", bot.id)
-                metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, bot.id)
-                audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="output")
-                return TurnResult(
-                    metrics.OUTCOME_GUARDRAIL_BLOCK,
-                    answer=guardrails_settings.refusal_message,
-                    sources=sources,
-                    effective_query=effective_query,
-                    guardrail_stage="output",
-                    reached_llm=True,
-                )
-            answer = result.text + footer
+        redacted, blocked = _pii_output_stage(body, bot_id=bot.id)
+        if blocked:
+            _emit_guardrail_block(bot.id, audit, stage="output")
+            return TurnResult(
+                metrics.OUTCOME_GUARDRAIL_BLOCK,
+                answer=guardrails_settings.refusal_message,
+                sources=sources,
+                effective_query=effective_query,
+                guardrail_stage="output",
+                reached_llm=True,
+            )
+        answer = redacted + footer
 
     # Terminal outcome for a turn that reached the LLM: the D2 citation-hedge is
     # a distinct product-quality signal; everything else is a served answer.
@@ -671,6 +784,140 @@ async def run_turn(
 _CITATION_NUMBER_RE = re.compile(r"\[(\d+)\]")
 
 
+async def run_raw_turn(
+    bot,
+    messages: list[dict],
+    audit: AuditContext,
+    *,
+    passthrough: dict[str, Any],
+    on_stage: Callable[[str], None] | None = None,
+) -> TurnResult:
+    """The RAW pipeline for one turn: a general-purpose chat model offered
+    through the gateway WITHOUT retrieval-augmentation (``mode: raw``).
+
+    Everything protective about the gateway still applies — B4 input cap, PII
+    redaction stages, NeMo guardrails in/out, the C4 output guard, C5 tool
+    strip, the output-token cap, access control, audit and metrics — but there
+    is NO retrieval, NO injected system prompt, NO citation enforcement or
+    Kilder footer and NO no-results refusal: the conversation is forwarded to
+    the upstream model as the client sent it.
+
+    ``passthrough`` is the client's upstream body (tool keys already stripped).
+    """
+    guardrails_profile = _guardrails_profile_for_bot(bot.id, bot.guardrails.profile)
+
+    messages, block = _pii_input_stage(bot, messages, audit)
+    if block is not None:
+        return block
+
+    text_query = latest_user_query(messages)
+    # Same audit-copy discipline as the RAG path: scrub PII from the PERSISTENT
+    # audit question independent of the (default-off) input stage, and store
+    # NOTHING when no real redaction engine is available (fail closed for
+    # durable sinks). Retrieval does not exist here, so nothing else consumes
+    # the text.
+    audit.question = pii_redact(text_query).text if redaction_available() else None
+
+    guardrails, block = await _guardrails_input_stage(
+        bot, guardrails_profile, messages, audit
+    )
+    if block is not None:
+        return block
+
+    upstream_url, upstream_models, headers = _upstream_config()
+    # An explicitly declared raw model is used EXACTLY — no fallbacks — so the
+    # model the frontend offered is the one that actually answers
+    # (predictability over availability). Empty = the backend's configured
+    # answer model list, unchanged behaviour.
+    declared = (getattr(bot, "model", "") or "").strip()
+    if declared:
+        upstream_models = [declared]
+
+    upstream_body = {k: v for k, v in passthrough.items() if k not in _STRIP_KEYS}
+    upstream_body["messages"] = messages
+    upstream_body["tool_choice"] = "none"
+    upstream_body["stream"] = False  # unified non-streaming upstream (synthesize_sse)
+    # Output cap (LLM10), same as the main call: a smaller client cap wins.
+    # NOTE: settings.main_call_params() (thinking/DRY, llama.cpp knobs) is
+    # deliberately NOT applied — a raw upstream model runs with its own
+    # defaults, and those knobs are not portable across providers.
+    cap = settings.main_max_output_tokens
+    if cap > 0:
+        client_cap = upstream_body.get("max_tokens") or upstream_body.get(
+            "max_completion_tokens"
+        )
+        upstream_body["max_tokens"] = (
+            min(cap, int(client_cap)) if client_cap else cap
+        )
+        upstream_body.pop("max_completion_tokens", None)
+
+    _stage(on_stage, STAGE_GENERATION)
+    with metrics.time_stage(metrics.STAGE_LLM):
+        status, data = await call_with_fallback(
+            upstream_url,
+            upstream_body,
+            headers,
+            upstream_models,
+            timeout=settings.main_timeout,
+        )
+    if status != 200 or not isinstance(data, dict):
+        metrics.record_outcome(metrics.OUTCOME_ERROR, bot.id)
+        audit.emit(metrics.OUTCOME_ERROR)
+        return TurnResult(
+            metrics.OUTCOME_ERROR,
+            reached_llm=True,
+            upstream_status=status,
+            upstream_data=data,
+        )
+
+    # Token accounting from the upstream `usage` object (guarded when absent).
+    metrics.record_tokens(data.get("usage"), bot.id)
+
+    raw = ""
+    for choice in data.get("choices") or []:
+        raw = (choice.get("message") or {}).get("content") or ""
+        break
+
+    # C4 output guard: unsafe markup stripped, secret-like output refused. A
+    # raw turn has no system prompt to leak, but the secret patterns and the
+    # unsafe-markup strip are upstream-model-agnostic safety nets — the answer
+    # still leaves through the gateway, not straight to the browser.
+    _stage(on_stage, STAGE_GUARDRAILS)
+    answer, leaked = sanitize_model_output(raw)
+
+    refusal = await _guardrails_output_check(
+        guardrails, guardrails_profile, bot=bot, messages=messages, answer=answer
+    )
+    if refusal is not None:
+        _emit_guardrail_block(bot.id, audit, stage="output")
+        return TurnResult(
+            metrics.OUTCOME_GUARDRAIL_BLOCK,
+            answer=refusal,
+            guardrail_stage="output",
+            reached_llm=True,
+        )
+
+    redacted, blocked = _pii_output_stage(answer, bot_id=bot.id)
+    if blocked:
+        _emit_guardrail_block(bot.id, audit, stage="output")
+        return TurnResult(
+            metrics.OUTCOME_GUARDRAIL_BLOCK,
+            answer=guardrails_settings.refusal_message,
+            guardrail_stage="output",
+            reached_llm=True,
+        )
+    answer = redacted
+
+    metrics.record_outcome(metrics.OUTCOME_ANSWERED, bot.id)
+    audit.emit(metrics.OUTCOME_ANSWERED)
+    return TurnResult(
+        metrics.OUTCOME_ANSWERED,
+        answer=answer,
+        leaked=leaked,
+        reached_llm=True,
+    )
+
+
 def _citations_resolve(answer: str, sources: list[dict]) -> bool:
     """True unless ``answer`` carries the gateway footer yet its prose cites no
     source, or cites a number the footer does not have. Answers without a
diff --git a/tests/unit/test_config.py b/tests/unit/test_config.py
index 268bfc3..2bc702f 100644
--- a/tests/unit/test_config.py
+++ b/tests/unit/test_config.py
@@ -60,7 +60,11 @@ def test_real_config_bots_are_stable_sorted() -> None:
     reg = ConfigRegistry.load(REAL_CONFIG)
     ids = [b.id for b in reg.bots()]
     assert ids == sorted(ids)
-    assert set(ids) == {"ai-regelvejleder", "intern-ai-raadgiver"}
+    assert set(ids) == {
+        "ai-regelvejleder",
+        "intern-ai-raadgiver",
+        "gemma-4-26b",  # raw mode: OpenRouter model without RAG
+    }
 
 
 # --------------------------------------------------------------------------
@@ -350,3 +354,119 @@ def test_bot_without_access_block_is_open(tmp_path: Path) -> None:
     bot = reg.bot("test-bot")
     assert bot.access.is_open is True
     assert bot.access.is_allowed(None, None) is True
+
+
+# --------------------------------------------------------------------------
+# Raw mode (mode: raw) — non-RAG models served through the gateway.
+# --------------------------------------------------------------------------
+
+
+def _raw_bot(bot_id: str = "raw-model", extra: str = "") -> str:
+    return textwrap.dedent(
+        f"""
+        id: {bot_id}
+        name: Raw Model
+        description: Raw chat model without RAG.
+        mode: raw
+        model: google/gemma-4-26b-a4b-it
+        """
+    ) + textwrap.dedent(extra)
+
+
+def test_real_config_raw_bot_loads_without_collection_or_prompt() -> None:
+    reg = ConfigRegistry.load(REAL_CONFIG)
+    bot = reg.bot("gemma-4-26b")
+    assert bot.mode == "raw"
+    assert bot.collection is None
+    assert bot.prompt is None
+    assert bot.model == "google/gemma-4-26b-a4b-it"
+    assert bot.features.citation_enforcement is True  # inert default, not RAG
+    # A raw bot must survive prompt validation (there is no template).
+    from saga.gateway.prompts import validate_bot_prompt
+
+    validate_bot_prompt(bot)
+
+
+def test_raw_bot_without_model_defaults_to_backend_model(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"raw-model.yaml": _raw_bot(extra="model: ''\n")},
+    )
+    reg = ConfigRegistry.load(root)
+    assert reg.bot("raw-model").model == ""
+
+
+def test_reject_raw_bot_with_collection(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"raw-model.yaml": _raw_bot(extra="collection: ai-regler\n")},
+    )
+    with pytest.raises(ConfigError, match="raw bots must not declare a 'collection'"):
+        ConfigRegistry.load(root)
+
+
+def test_reject_raw_bot_with_prompt(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"raw-model.yaml": _raw_bot(extra="prompt: prompts/raw.da.md\n")},
+    )
+    with pytest.raises(ConfigError, match="raw bots must not declare a 'prompt'"):
+        ConfigRegistry.load(root)
+
+
+def test_reject_raw_bot_with_retrieval_block(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={
+            "raw-model.yaml": _raw_bot(
+                extra="retrieval:\n  top_k: 4\n  use_reranker: false\n"
+            )
+        },
+    )
+    with pytest.raises(ConfigError, match="raw bots must not declare 'retrieval'"):
+        ConfigRegistry.load(root)
+
+
+def test_reject_raw_bot_with_rag_only_feature(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={
+            "raw-model.yaml": _raw_bot(
+                extra="features:\n  citation_enforcement: true\n"
+            )
+        },
+    )
+    with pytest.raises(ConfigError, match="RAG-only feature"):
+        ConfigRegistry.load(root)
+
+
+def test_reject_rag_bot_without_collection(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"test-bot.yaml": "id: test-bot\nname: T\ndescription: D.\nmode: rag\n"},
+    )
+    with pytest.raises(ConfigError, match="rag bots require a 'collection'"):
+        ConfigRegistry.load(root)
+
+
+def test_reject_rag_bot_with_model_override(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"test-bot.yaml": _bot(extra="model: google/gemma-4-26b-a4b-it\n")},
+    )
+    with pytest.raises(ConfigError, match="'model' is only valid for raw bots"):
+        ConfigRegistry.load(root)
diff --git a/tests/unit/test_gateway_raw.py b/tests/unit/test_gateway_raw.py
new file mode 100644
index 0000000..d4c01a3
--- /dev/null
+++ b/tests/unit/test_gateway_raw.py
@@ -0,0 +1,432 @@
+"""Raw-mode chat tests (``mode: raw`` — a general-purpose model through the
+gateway WITHOUT RAG).
+
+The shipped ``gemma-4-26b`` bot (real repo config) is the raw model. All
+upstream I/O is monkeypatched — no network. The load-bearing guarantees:
+
+* NO retrieval happens (no embed, no retrieve, no decompose/rewrite side-calls)
+  and NO system prompt is injected — the conversation is forwarded as sent.
+* The declared upstream model is used EXACTLY (no fallbacks).
+* Everything protective still runs IN the gateway: B4 cap, C5 tool strip,
+  output-token cap, guardrails input/output, PII stages, audit row, metrics.
+* The served answer carries no Kilder footer and no citation machinery.
+* The typed /v1/answer API rejects raw bots with a clear error.
+"""
+
+from __future__ import annotations
+
+import json
+from types import SimpleNamespace
+
+import pytest
+from fastapi.testclient import TestClient
+from prometheus_client import REGISTRY
+
+from saga.config import BotAccess, BotConfig
+from saga.gateway.app import app
+from saga.gateway.config import settings
+from saga.gateway.routes import chat as chat_module
+
+_RAW_MODEL_ID = "google/gemma-4-26b-a4b-it"
+
+
+def _requests_total(outcome: str, bot: str = "gemma-4-26b") -> float:
+    return (
+        REGISTRY.get_sample_value(
+            "saga_chat_requests_total", {"bot": bot, "outcome": outcome}
+        )
+        or 0.0
+    )
+
+
+@pytest.fixture
+def client() -> TestClient:
+    return TestClient(app)
+
+
+def _must_not_retrieve(monkeypatch) -> None:
+    """Retrieval must never be wired up on a raw turn: fail loudly if touched."""
+
+    async def _no_embed(*args, **kwargs):
+        raise AssertionError("raw mode must not embed")
+
+    async def _no_retrieve(*args, **kwargs):
+        raise AssertionError("raw mode must not retrieve")
+
+    async def _no_expand(*args, **kwargs):
+        raise AssertionError("raw mode must not run query expansion")
+
+    monkeypatch.setattr(chat_module, "embed_query", _no_embed)
+    monkeypatch.setattr(chat_module, "embed_queries", _no_embed)
+    monkeypatch.setattr(chat_module, "retrieve", _no_retrieve)
+    monkeypatch.setattr(chat_module, "retrieve_multi", _no_retrieve)
+    monkeypatch.setattr(chat_module, "decompose_query", _no_expand)
+    monkeypatch.setattr(chat_module, "rewrite_query", _no_expand)
+
+
+def _wire_answer(monkeypatch, content: str = "Hej! Hvad kan jeg hjælpe med?"):
+    """Fake upstream call that records the exact body sent upstream."""
+
+    async def fake_call(url, body, headers, models, **kwargs):
+        return 200, {
+            "usage": {"prompt_tokens": 10, "completion_tokens": 5},
+            "choices": [{"message": {"role": "assistant", "content": content}}],
+        }
+
+    captured: dict = {}
+
+    async def recording_call(url, body, headers, models, **kwargs):
+        captured.update(
+            {"url": url, "body": body, "headers": headers, "models": models}
+        )
+        return await fake_call(url, body, headers, models, **kwargs)
+
+    monkeypatch.setattr(chat_module, "call_with_fallback", recording_call)
+    return captured
+
+
+def test_raw_answer_no_retrieval_no_system_prompt_no_footer(client, monkeypatch):
+    _must_not_retrieve(monkeypatch)
+    captured = _wire_answer(monkeypatch, "Det ved jeg godt uden kilder.")
+
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "gemma-4-26b",
+            "messages": [
+                {"role": "user", "content": "Hvad er 2+2?"},
+            ],
+        },
+    )
+    assert resp.status_code == 200
+    data = resp.json()
+    content = data["choices"][0]["message"]["content"]
+    assert content == "Det ved jeg godt uden kilder."
+    # No Kilder footer, no citation machinery on a raw answer.
+    assert "**Kilder:**" not in content
+    assert data["model"] == "gemma-4-26b"
+
+    # The upstream call: the conversation as sent, no injected system prompt.
+    body = captured["body"]
+    roles = [m["role"] for m in body["messages"]]
+    assert roles == ["user"]
+    assert body["messages"][0]["content"] == "Hvad er 2+2?"
+    assert "chat_template_kwargs" not in body  # no llama.cpp main-call knobs
+    assert body["tool_choice"] == "none"
+    assert body["stream"] is False
+
+
+def test_raw_upstream_uses_declared_model_exactly_no_fallbacks(client, monkeypatch):
+    _must_not_retrieve(monkeypatch)
+    captured = _wire_answer(monkeypatch)
+
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "gemma-4-26b",
+            "messages": [{"role": "user", "content": "hej"}],
+        },
+    )
+    assert resp.status_code == 200
+    # EXACTLY the declared model — the backend's OPENROUTER_MODEL/fallback list
+    # must not bleed in (the user picked this model; predictability wins).
+    assert captured["models"] == [_RAW_MODEL_ID]
+    assert captured["url"].endswith("/chat/completions")
+    assert captured["headers"]["Authorization"].startswith("Bearer ")
+
+
+def test_raw_without_declared_model_uses_backend_default(monkeypatch):
+    """model: '' falls back to the backend's configured answer model list."""
+    import asyncio
+
+    _must_not_retrieve(monkeypatch)
+
+    captured: dict = {}
+
+    async def fake_call(url, body, headers, models, **kwargs):
+        captured["models"] = list(models)
+        return 200, {"choices": [{"message": {"content": "ok"}}]}
+
+    monkeypatch.setattr(chat_module, "call_with_fallback", fake_call)
+    bot = BotConfig(
+        id="raw-no-model",
+        name="Raw",
+        description="Raw without an explicit model.",
+        mode="raw",
+        model="",
+    )
+    audit = chat_module.AuditContext(request=None, bot=bot.id)
+    turn = asyncio.run(
+        chat_module.run_raw_turn(
+            bot,
+            [{"role": "user", "content": "hej"}],
+            audit,
+            passthrough={},
+        )
+    )
+    assert turn.outcome == "answered"
+    # No declared model -> the backend's default (settings.openrouter_models_list).
+    assert captured["models"] == settings.openrouter_models_list
+
+
+def test_raw_strips_tools_and_caps_output(client, monkeypatch):
+    _must_not_retrieve(monkeypatch)
+    captured = _wire_answer(monkeypatch)
+
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "gemma-4-26b",
+            "messages": [{"role": "user", "content": "hej"}],
+            "tools": [{"type": "function", "function": {"name": "evil"}}],
+            "max_tokens": 10,
+        },
+    )
+    assert resp.status_code == 200
+    body = captured["body"]
+    # C5: tool affordances never reach upstream.
+    assert "tools" not in body
+    assert body["tool_choice"] == "none"
+    # Output cap: the smaller client cap wins.
+    assert body["max_tokens"] == 10
+
+
+def test_raw_streaming_serves_synthesized_sse(client, monkeypatch):
+    _must_not_retrieve(monkeypatch)
+    _wire_answer(monkeypatch, "Svar i en strøm.")
+
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "gemma-4-26b",
+            "stream": True,
+            "messages": [{"role": "user", "content": "fortæl"}],
+        },
+    )
+    assert resp.status_code == 200
+    assert resp.headers["content-type"].startswith("text/event-stream")
+    events = [
+        line.removeprefix("data: ")
+        for line in resp.text.split("\n\n")
+        if line.startswith("data: ")
+    ]
+    assert events[-1].strip() == "[DONE]"
+    deltas = [json.loads(e) for e in events[:-1]]
+    assert deltas[0]["choices"][0]["delta"]["content"] == "Svar i en strøm."
+    assert deltas[-1]["choices"][0]["finish_reason"] == "stop"
+
+
+def test_raw_upstream_error_passthrough(client, monkeypatch):
+    _must_not_retrieve(monkeypatch)
+
+    async def failing_call(url, body, headers, models, **kwargs):
+        return 502, {"error": {"message": "upstream down", "type": "api_error"}}
+
+    monkeypatch.setattr(chat_module, "call_with_fallback", failing_call)
+
+    before = _requests_total("error")
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "gemma-4-26b",
+            "messages": [{"role": "user", "content": "hej"}],
+        },
+    )
+    assert resp.status_code == 502
+    assert _requests_total("error") == before + 1
+
+
+def test_raw_b4_input_cap_applies(client, monkeypatch):
+    _must_not_retrieve(monkeypatch)
+    _wire_answer(monkeypatch)
+
+    oversized = "a" * (settings.max_input_tokens * 8 + 10)
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "gemma-4-26b",
+            "messages": [{"role": "user", "content": oversized}],
+        },
+    )
+    assert resp.status_code == 413
+
+
+def test_raw_models_endpoint_lists_raw_bot(client):
+    resp = client.get("/v1/models")
+    assert resp.status_code == 200
+    ids = {m["id"] for m in resp.json()["data"]}
+    assert "gemma-4-26b" in ids
+
+
+def test_answer_api_rejects_raw_bot(client):
+    resp = client.post("/v1/answer", json={"bot": "gemma-4-26b", "question": "hej"})
+    assert resp.status_code == 400
+    body = resp.json()
+    assert body["error"]["code"] == "raw_model_unsupported"
+    assert "/v1/chat/completions" in body["error"]["message"]
+
+
+def test_raw_guardrails_input_block_refuses(client, monkeypatch):
+    _must_not_retrieve(monkeypatch)
+    _wire_answer(monkeypatch)
+
+    class _StubService:
+        async def check_input(self, profile, messages):
+            return SimpleNamespace(
+                passed=False, rail="self_harm", reason="blocked", content=""
+            )
+
+        async def check_output(self, profile, messages, answer):
+            raise AssertionError("output check must not run after an input block")
+
+    monkeypatch.setattr(chat_module, "get_guardrails_service", lambda: _StubService())
+
+    before = _requests_total("guardrail_block")
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "gemma-4-26b",
+            "messages": [{"role": "user", "content": "noget farligt"}],
+        },
+    )
+    assert resp.status_code == 200
+    content = resp.json()["choices"][0]["message"]["content"]
+    assert content == chat_module.guardrails_settings.refusal_message
+    assert _requests_total("guardrail_block") == before + 1
+
+
+def test_raw_guardrails_output_block_refuses(client, monkeypatch):
+    _must_not_retrieve(monkeypatch)
+
+    class _StubService:
+        async def check_input(self, profile, messages):
+            return SimpleNamespace(passed=True, rail=None, reason=None, content=None)
+
+        async def check_output(self, profile, messages, answer):
+            return SimpleNamespace(
+                passed=False, rail="safety", reason="unsafe", content=""
+            )
+
+    monkeypatch.setattr(chat_module, "get_guardrails_service", lambda: _StubService())
+    _wire_answer(monkeypatch, "et svar der bryder reglerne")
+
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "gemma-4-26b",
+            "messages": [{"role": "user", "content": "hej"}],
+        },
+    )
+    assert resp.status_code == 200
+    content = resp.json()["choices"][0]["message"]["content"]
+    assert content == chat_module.guardrails_settings.refusal_message
+    assert "et svar der bryder reglerne" not in content
+
+
+def test_raw_pii_input_block_refuses(client, monkeypatch):
+    _must_not_retrieve(monkeypatch)
+
+    def _stub_redact(text, entities=None):
+        changed = "070761-4285" in text
+        return SimpleNamespace(
+            text=text.replace("070761-4285", "<CPR>") if changed else text,
+            entities=[("DK_CPR", 1)] if changed else [],
+            changed=changed,
+        )
+
+    monkeypatch.setattr(chat_module, "pii_redact", _stub_redact)
+    monkeypatch.setattr(chat_module, "redaction_available", lambda: True)
+    monkeypatch.setenv("SAGA_PII_ENABLED", "true")
+    monkeypatch.setenv("SAGA_PII_STAGES", "input")
+    monkeypatch.setenv("SAGA_PII_MODE", "block")
+    _wire_answer(monkeypatch)
+
+    before = _requests_total("guardrail_block")
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "gemma-4-26b",
+            "messages": [
+                {"role": "user", "content": "Mit cpr er 070761-4285, hjælp mig"}
+            ],
+        },
+    )
+    assert resp.status_code == 200
+    content = resp.json()["choices"][0]["message"]["content"]
+    assert content == chat_module.guardrails_settings.refusal_message
+    assert _requests_total("guardrail_block") == before + 1
+
+
+def test_raw_pii_output_redacts_answer(client, monkeypatch):
+    _must_not_retrieve(monkeypatch)
+
+    def _stub_redact(text, entities=None):
+        changed = "070761-4285" in text
+        return SimpleNamespace(
+            text=text.replace("070761-4285", "<CPR>") if changed else text,
+            entities=[("DK_CPR", 1)] if changed else [],
+            changed=changed,
+        )
+
+    monkeypatch.setattr(chat_module, "pii_redact", _stub_redact)
+    monkeypatch.setattr(chat_module, "redaction_available", lambda: True)
+    monkeypatch.setenv("SAGA_PII_ENABLED", "true")
+    monkeypatch.setenv("SAGA_PII_STAGES", "output")
+    monkeypatch.setenv("SAGA_PII_MODE", "redact")
+    _wire_answer(monkeypatch, "Personnumret er 070761-4285.")
+
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "gemma-4-26b",
+            "messages": [{"role": "user", "content": "hej"}],
+        },
+    )
+    assert resp.status_code == 200
+    content = resp.json()["choices"][0]["message"]["content"]
+    assert "<CPR>" in content
+    assert "070761-4285" not in content
+
+
+def test_raw_restricted_bot_denies_unauthorized(client, monkeypatch):
+    """Access control (#5) applies to raw bots exactly as to RAG bots."""
+
+    restricted = BotConfig(
+        id="secret-raw",
+        name="Secret Raw",
+        description="Restricted raw model.",
+        mode="raw",
+        access=BotAccess(allowed_email_domains=("factus.dk",)),
+    )
+
+    class _StubRegistry:
+        def bot(self, bot_id):
+            if bot_id == "secret-raw":
+                return restricted
+            raise KeyError(bot_id)
+
+    monkeypatch.setattr(chat_module, "get_registry", lambda: _StubRegistry())
+    _must_not_retrieve(monkeypatch)
+
+    async def must_not_call(*args, **kwargs):
+        raise AssertionError("upstream must not be called on an access denial")
+
+    monkeypatch.setattr(chat_module, "call_with_fallback", must_not_call)
+
+    resp = client.post(
+        "/v1/chat/completions",
+        json={
+            "model": "secret-raw",
+            "messages": [{"role": "user", "content": "hej"}],
+        },
+    )
+    assert resp.status_code == 403
+    assert resp.json()["error"]["code"] == "access_denied"
+
+
+def test_raw_unknown_model_is_404(client):
+    resp = client.post(
+        "/v1/chat/completions",
+        json={"model": "findes-ikke", "messages": [{"role": "user", "content": "hej"}]},
+    )
+    assert resp.status_code == 404
```

## Candidate B: final message to the user
```text
Done. The work is committed locally on `main` (`df258b6`), working tree clean, all 581 unit + security tests green in both orders, ruff clean.

## What was built

**Raw upstream models through the Saga gateway** — "hook up OpenRouter somehow, guardrails/PII stays in my gateway":

- **`config/raw-models.yaml`** (new, optional file — no file = no change to any existing deployment): declares dropdown models, e.g. `gemma-4-26b` → OpenRouter id `google/gemma-4-26b-a4b-it`, with `name`, `description`, `upstream` (`backend: openrouter|vllm`, optional per-model `base_url` + `api_key_env` — env-var *name*, never a secret), `guardrails.profile`, and the same `access:` block as bots.
- **Config layer**: `RawModelConfig`/`RawModelUpstream` pydantic models, `load_raw_models`, registry accessors + a collision-checked `resolve_model()` for the shared `model:` namespace; `/version`'s config revision covers raw models.
- **`src/saga/gateway/routes/raw_chat.py`** (new): the raw turn pipeline — **boundary stays put**: B4 input cap, Presidio PII input/output redaction/block, NeMo guardrails input/output under the model's profile, C5 tool-strip, `SAGA_MAIN_*` caps/sampling, role-based access, one audit row + outcome/token metrics. **RAG layers deliberately off** (retrieval, system-prompt sandwich, Kilder footer, citation enforcement, C4 leak guard — no corpus, no injected prompt; each documented with rationale). Non-streaming upstream, single-event SSE like bot turns.
- **Wiring**: chat route dispatches by target kind; `/v1/models`, `/v1/feedback`, `/v1/export` accept both; `/v1/answer` stays bots-only (typed RAG contract); startup validates + zero-inits metrics series, prepares guardrails profiles and warns on an unset `api_key_env`.
- **Frontends**: compose `models.default` + `deploy/k8s` (ConfigMap, gateway mount, modelSpec entry — production gets the fleet's `qwen3.6-35b` intern-only, with a commented cloud-OpenRouter template since a cloud key is an operator decision I deliberately did not provision).
- **Tests**: 21 new unit tests + 4 new security-tier regressions pinning exactly the "guarded raw model" contract (tools never forwarded, 413 before upstream, rail block served without upstream call, fail-closed 503; PII scrub; access deny; audit row; no eval/evidence payload). Verified end-to-end against a real local HTTP upstream.
- **Docs**: architecture (new section with on/off table, recipe, code map, config table, flow diagram), guardrails.md, security-hardening status row, observability labels, service-contracts, README, `.env.example`, and CHANGELOG (root + both byte-identical copies, per the branding drift check).
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.env.example b/.env.example
index 5ca69e0..d5e8206 100644
--- a/.env.example
+++ b/.env.example
@@ -56,6 +56,13 @@ OPENROUTER_BASE_URL=https://openrouter.ai/api/v1
 # OpenRouter tillader højst 3 modeller i alt (primær + 2 fallbacks).
 OPENROUTER_FALLBACK_MODELS=google/gemma-4-26b-a4b-it
 
+# Bemærk: RÅ modeller i dropdownen (chat UDEN RAG) erklæres i
+# config/raw-models.yaml — ikke her. De genbruger OPENROUTER_BASE_URL +
+# OPENROUTER_API_KEY pr. default (backend: openrouter) og kan pr. model pege
+# på en anden base-URL via `base_url` og en dedikeret nøgle via `api_key_env`
+# (navnet på en env-var, aldrig nøglen selv — provisioneringen af den
+# pågældende env-var er en deploy-opgave). Se docs/architecture.md, afsnittet "Rå upstream-modeller".
+
 # --- vLLM (når LLM_BACKEND=vllm) ---
 VLLM_BASE_URL=http://vllm:8000/v1
 VLLM_MODEL=mistralai/Mistral-Small-3.2-24B-Instruct-2506
diff --git a/CHANGELOG.md b/CHANGELOG.md
index 58165b6..896e9b1 100644
--- a/CHANGELOG.md
+++ b/CHANGELOG.md
@@ -9,6 +9,17 @@
 Nyheder i Saga i omvendt kronologisk rækkefølge. Skrevet til dig, der bruger
 Saga — ikke til udviklere. Hver post er en opdatering, vi har sat i drift.
 
+## 31. okt 2026 — Ny model i dropdownen: chat direkte med modellen — uden kilder, men med sikkerhedstjekkene slået til
+
+- Ved siden af de to vejledere kan du nu vælge en almindelig samtale-model
+  direkte i dropdownen — fx en model som Gemma 4 26B. Den svarer uden at
+  søge i dokumentbasen, og svarene har derfor ingen kildehenvisninger: det,
+  du ser, er modellens eget svar.
+- Brug den til det, korpusset ikke dækker: generelle spørgsmål, formuleringer,
+  brainstorms og kode.
+- Samtalen går gennem Sagas gateway som alt andet: de samme sikkerhedstjek
+  (fx scanning for persondata), adgangsstyring og logning gælder som ved bots.
+  Din administrator styrer, hvem der kan se modellen.
 ## 19. okt 2026 — Nye AI-regler fra 2026, og Saga kan nu også svare om cloud og datacentre
 
 - Saga kender nu de nye AI-regler fra sommeren 2026: den digitale omnibus om AI
diff --git a/README.md b/README.md
index dd92ca0..45ba448 100644
--- a/README.md
+++ b/README.md
@@ -65,7 +65,8 @@ Konfig, retrieval-tuning og alle env-vars er dokumenteret i
 ```
 ansible/    Playbooks, eksempel-inventory, vault-skema — deploy til en server
 compose/    Docker Compose (base-stak + GPU-overlay), Caddy- og LibreChat-config
-config/     Deklarativ YAML: embeddings.yaml, collections.yaml, bots/*.yaml
+config/     Deklarativ YAML: embeddings.yaml, collections.yaml, bots/*.yaml,
+            raw-models.yaml (valgfri: rå upstream-modeller uden RAG)
 docker/     Dockerfiles for gateway og ingest (CPU/CUDA torch-variant)
 docs/       Arkitektur, service-kontrakter, guardrails, security, observability, tema
 frontend/   LibreChat-frontend: Dockerfile + Saga-brand-tema
@@ -244,6 +245,23 @@ Gatewayens opstarts-validering (`app.py`) renderer hver bots prompt-template
 ved boot og fejler med en klar fejlbesked hvis noget er forkert — så en
 misset skabelon fejler ved deploy, ikke ved første chat.
 
+## Rå modeller i dropdownen (chat uden RAG)
+
+Når brugerne skal kunne tale med en almindelig sprogmodel (fx Gemma 4 26B på
+OpenRouter) — til spørgsmål korpusset ikke dækker — erklæres den som en **rå
+upstream-model** i `config/raw-models.yaml` (valgfri fil; ingen fil = ingen rå
+modeller), og den kommer med i LibreChats model-dropdown ved siden af bots.
+Frontenden taler stadig KUN med gatewayen: en rå-model-tur kører samme
+grænsekontrol som en bot-tur — B4 input-cap, NeMo guardrails (efter modellens
+profil), Presidio-PII, tool-strip, `access:`-styret adgang, audit-række og
+metrikker — mens RAG-lagene (retrieval, systemprompt, Kilder-footer,
+citation-enforce) bevidst er ude; svaret kommer uændret fra modellen. Hvilken
+upstream der serverer modellen styres som alt andet af backenden
+(`LLM_BACKEND`/`OPENROUTER_*`/`VLLM_*`), eller pr. model via `base_url` +
+`api_key_env`. Afsnittet ["Rå upstream-modeller"](docs/architecture.md)
+i `docs/architecture.md` har tabellen over hvad der gælder/ikke gælder, og
+"Sådan udvider du" har opskriften — inkl. k8s-trinnene.
+
 ## Guardrails
 
 NeMo Guardrails + Presidio med en fælles, ikke-overskrivbar grundlov og
diff --git a/compose/librechat/librechat.yaml b/compose/librechat/librechat.yaml
index 7101b65..23cea64 100644
--- a/compose/librechat/librechat.yaml
+++ b/compose/librechat/librechat.yaml
@@ -13,6 +13,10 @@ endpoints:
         default:
           - ai-regelvejleder
           - intern-ai-raadgiver
+          # Raw upstream model (config/raw-models.yaml): general chat via
+          # OpenRouter WITHOUT retrieval — still behind the gateway's
+          # guardrails/PII/caps/audit. No Kilder footer on its answers.
+          - gemma-4-26b
         fetch: true
       titleConvo: true
       titleModel: ai-regelvejleder
diff --git a/config/raw-models.yaml b/config/raw-models.yaml
new file mode 100644
index 0000000..e484907
--- /dev/null
+++ b/config/raw-models.yaml
@@ -0,0 +1,66 @@
+# Raw upstream models — chat WITHOUT RAG, routed through the Saga gateway.
+#
+# A raw model is a named upstream chat model (e.g. Gemma 4 26B on OpenRouter)
+# exposed as its own entry in LibreChat's model dropdown next to the bots.
+# The frontend still talks ONLY to the gateway; the gateway terminates the
+# conversation on the upstream. That is the point: the boundary stays put —
+# the B4 input cap, NeMo guardrails input/output checks (the model's declared
+# profile), Presidio PII redaction (SAGA_PII_*), the C5 tool-strip, per-model
+# access allowlists, metrics and the audit trail all apply to every raw-model
+# turn exactly as they do to a bot turn. What does NOT run is the RAG pipeline
+# itself: no retrieval, no injected system prompt, no Kilder footer, no
+# citation enforcement — the model's answer passes through as it is given.
+#
+# Schema (one mapping per model, key = the id clients put in `model:`):
+#   name           display name (PDF notat export + docs)
+#   description    shown by API clients; write what the model IS good for,
+#                  and that answers carry no source references
+#   upstream:
+#     backend      openrouter (default: OPENROUTER_BASE_URL + OPENROUTER_API_KEY
+#                  — cloud here, a llama.cpp host in the k8s deployment)
+#                  | vllm (VLLM_BASE_URL, no auth)
+#     model        the upstream model id, sent verbatim (must be the EXACT id
+#                  the upstream knows — for cloud OpenRouter see
+#                  https://openrouter.ai/models; for llama.cpp/vLLM the served
+#                  model name)
+#     base_url     optional per-model override of the backend's base URL —
+#                  e.g. point one raw model at another inference host
+#     api_key_env  optional: NAME of an env var holding this upstream's bearer
+#                  key. When set, that value is THE key (an unset var sends no
+#                  Authorization and fails visibly — it never silently reuses
+#                  the main key). Never put the key itself here.
+#   guardrails:
+#     profile      rails profile guarding the model's turns (internal by
+#                  convention for staff-facing raw models)
+#   access:        same schema/semantics as a bot's `access:` block — omit the
+#                  block (or leave the lists empty) for open, fill any list to
+#                  restrict (fail-closed on a missing identity).
+#
+# The id shares the /v1/chat/completions `model` namespace with bot ids; the
+# registry rejects collisions at load time. /v1/answer is bots-only (the typed
+# RAG API) — a raw model answers via /v1/chat/completions only.
+#
+# This file is OPTIONAL — delete every entry (or the file) and the gateway
+# serves bots only, unchanged.
+
+# Gemma 4 26B "raw" — the conversational model for general questions the RAG
+# bots deliberately refuse (small talk, drafting, code, anything without a
+# corpus). Runs on the default OpenRouter backend, so with the compose demo's
+# OPENROUTER_* settings this works out of the box. No cross-model fallback:
+# the user picked exactly this model.
+gemma-4-26b:
+  name: Gemma 4 26B
+  description: >
+    Almindelig samtale med Gemma 4 26B direkte via OpenRouter — uden søgning i
+    dokumenter og uden kildehenvisninger. God til opgaver korpusset ikke dækker:
+    generelle spørgsmål, principielle forklaringer, formuleringer og kode.
+  upstream:
+    backend: openrouter
+    model: google/gemma-4-26b-a4b-it
+  guardrails:
+    profile: internal
+  # access: open by default in the demo (registration is open here too).
+  # Example — internal staff only, as in the k8s deployment:
+  # access:
+  #   allowed_email_domains:
+  #     - "factus.dk"
diff --git a/deploy/k8s/README.md b/deploy/k8s/README.md
index a7d4e86..797f6de 100644
--- a/deploy/k8s/README.md
+++ b/deploy/k8s/README.md
@@ -19,7 +19,7 @@ brandingsidecar, VaultStaticSecret-CR'er, CNPG-klynge, kustomize-hash-rulning).
 
 | Komponent | Kind | Billede | Note |
 |---|---|---|---|
-| `saga-gateway` | Deployment+Service :8000 | `ghcr.io/factusconsulting/saga-gateway` | OpenAI-kompatibel RAG-gateway, `/healthz`. Kalder inferens-værterne direkte: chat på ai-infer1, aux/guardrails og embeddings på ai-infer3 (der er ingen LiteLLM-router på homek8s). Reranker: `SAGA_RERANKER_BACKEND=remote` → llama.cpp `qwen3-reranker` på ai-infer3 (ingen in-process torch-model). |
+| `saga-gateway` | Deployment+Service :8000 | `ghcr.io/factusconsulting/saga-gateway` | OpenAI-kompatibel RAG-gateway, `/healthz`. Kalder inferens-værterne direkte: chat på ai-infer1, aux/guardrails og embeddings på ai-infer3 (der er ingen LiteLLM-router på homek8s). Reranker: `SAGA_RERANKER_BACKEND=remote` → llama.cpp `qwen3-reranker` på ai-infer3 (ingen in-process torch-model). Serverer også rå upstream-modeller uden RAG (`deploy/k8s/config/raw-models.yaml`, i dropdownen via librechat-configs `modelSpecs`): samme grænsekontrol (guardrails/PII/cap/adgang/audit), ingen retrieval — se "Rå upstream-modeller" i `docs/architecture.md`. |
 | `librechat` | Deployment+Service :80 | `ghcr.io/danny-avila/librechat:v0.8.6` (upstream) + nginx-sidecar | Frontend. Branding injiceres af nginx-sidecaren; ingen forket image. |
 | `mongodb` | StatefulSet :27017 | `mongo:8.3.4` | LibreChat-data (Synology iSCSI). |
 | `meilisearch` | Deployment :7700 | `getmeili/meilisearch:v1.47.0` | Samtale-søgning. |
diff --git a/deploy/k8s/branding/CHANGELOG.md b/deploy/k8s/branding/CHANGELOG.md
index 58165b6..896e9b1 100644
--- a/deploy/k8s/branding/CHANGELOG.md
+++ b/deploy/k8s/branding/CHANGELOG.md
@@ -9,6 +9,17 @@
 Nyheder i Saga i omvendt kronologisk rækkefølge. Skrevet til dig, der bruger
 Saga — ikke til udviklere. Hver post er en opdatering, vi har sat i drift.
 
+## 31. okt 2026 — Ny model i dropdownen: chat direkte med modellen — uden kilder, men med sikkerhedstjekkene slået til
+
+- Ved siden af de to vejledere kan du nu vælge en almindelig samtale-model
+  direkte i dropdownen — fx en model som Gemma 4 26B. Den svarer uden at
+  søge i dokumentbasen, og svarene har derfor ingen kildehenvisninger: det,
+  du ser, er modellens eget svar.
+- Brug den til det, korpusset ikke dækker: generelle spørgsmål, formuleringer,
+  brainstorms og kode.
+- Samtalen går gennem Sagas gateway som alt andet: de samme sikkerhedstjek
+  (fx scanning for persondata), adgangsstyring og logning gælder som ved bots.
+  Din administrator styrer, hvem der kan se modellen.
 ## 19. okt 2026 — Nye AI-regler fra 2026, og Saga kan nu også svare om cloud og datacentre
 
 - Saga kender nu de nye AI-regler fra sommeren 2026: den digitale omnibus om AI
diff --git a/deploy/k8s/config/raw-models.yaml b/deploy/k8s/config/raw-models.yaml
new file mode 100644
index 0000000..ad0d806
--- /dev/null
+++ b/deploy/k8s/config/raw-models.yaml
@@ -0,0 +1,49 @@
+# Raw upstream models — k8s deployment overlay (see the repo-default
+# config/raw-models.yaml for the full schema and rationale).
+#
+# In THIS environment "backend: openrouter" means the llama.cpp generation
+# host (OPENROUTER_BASE_URL=https://ai1.lwa.dk/v1, the fleet key), not the
+# public OpenRouter API — same as every bot turn. The one raw model declared
+# live is therefore the fleet's own serving model under its exact served
+# name: general chat WITHOUT retrieval, for the frontends' staff users only
+# (the same internal domains as intern-ai-raadgiver).
+#
+# To expose a model on the PUBLIC OpenRouter API instead, declare it with a
+# per-model base_url + api_key_env and provision the key as a secret env
+# (do NOT reuse the fleet key):
+#
+#   gemma-4-26b:
+#     name: Gemma 4 26B
+#     description: >
+#       Almindelig samtale direkte via OpenRouter — uden kildehenvisninger.
+#     upstream:
+#       backend: openrouter
+#       model: google/gemma-4-26b-a4b-it
+#       base_url: https://openrouter.ai/api/v1
+#       api_key_env: SAGA_OPENROUTER_CLOUD_API_KEY   # e.g. a VaultStaticSecret
+#     guardrails:
+#       profile: internal
+#     access:
+#       allowed_email_domains: ["factus.dk", "ai-ops.dk"]
+#
+# Then provision the named env var on the gateway (e.g. a VaultStaticSecret
+# wired as an env-block in deploy/k8s/gateway.yaml — we deliberately do NOT
+# pre-wire a secret here: adding a cloud key is an operator decision) and add
+# the model id to deploy/k8s/librechat-config.yaml — modelSpecs.list is
+# enforced, so an unlisted model never shows in the dropdown.
+qwen3.6-35b:
+  name: Qwen 3.6 35B
+  description: >
+    Almindelig samtale med den store sprogmodel direkte — uden søgning i
+    dokumenter og uden kildehenvisninger. God til opgaver korpusset ikke
+    dækker: generelle spørgsmål, principielle forklaringer og formuleringer.
+  upstream:
+    backend: openrouter
+    # The EXACT model name the llama.cpp host serves (OPENROUTER_MODEL).
+    model: qwen3.6-35b-a3b
+  guardrails:
+    profile: internal
+  access:
+    allowed_email_domains:
+      - "factus.dk"
+      - "ai-ops.dk"  # AI-Ops staff on saga.ai-ops.dk (realm ai-ops)
diff --git a/deploy/k8s/gateway.yaml b/deploy/k8s/gateway.yaml
index 22b882a..847ba7f 100644
--- a/deploy/k8s/gateway.yaml
+++ b/deploy/k8s/gateway.yaml
@@ -419,7 +419,9 @@ spec:
             # Per-file subPath mounts: the registry root needs a bots/ subdir,
             # which a nested whole-ConfigMap mount can't create inside a
             # read-only parent mount. subPath lets kubelet create the nested
-            # paths in the container filesystem. (Add a mount when adding a bot.)
+            # paths in the container filesystem. (Add a mount when adding a bot
+            # OR a raw model — kustomize hash propagation rolls the pod either
+            # way, but the file must be mounted to be visible.)
             - name: config
               mountPath: /etc/saga/config/embeddings.yaml
               subPath: embeddings.yaml
@@ -428,6 +430,10 @@ spec:
               mountPath: /etc/saga/config/collections.yaml
               subPath: collections.yaml
               readOnly: true
+            - name: config
+              mountPath: /etc/saga/config/raw-models.yaml
+              subPath: raw-models.yaml
+              readOnly: true
             - name: config-bots
               mountPath: /etc/saga/config/bots/ai-regelvejleder.yaml
               subPath: ai-regelvejleder.yaml
diff --git a/deploy/k8s/kustomization.yaml b/deploy/k8s/kustomization.yaml
index 5d63f57..75dc6ea 100644
--- a/deploy/k8s/kustomization.yaml
+++ b/deploy/k8s/kustomization.yaml
@@ -75,12 +75,15 @@ patches:
 # Deployment/Job volume (kustomize built-in name reference), so any config
 # change rolls the affected pods automatically.
 configMapGenerator:
-  # Saga config registry overlay (embeddings + collections). Mounted at
-  # SAGA_CONFIG_DIR=/etc/saga/config in the gateway and seed job.
+  # Saga config registry overlay (embeddings + collections + raw models).
+  # Mounted per-file at SAGA_CONFIG_DIR=/etc/saga/config in the gateway (the
+  # seed/refresh jobs mount only the ingestion-relevant files — raw models
+  # are a gateway concern and the registry treats the file as optional).
   - name: saga-config
     files:
       - config/embeddings.yaml
       - config/collections.yaml
+      - config/raw-models.yaml
   # Bot definitions — mounted as the bots/ subdir of the config registry root.
   - name: saga-config-bots
     files:
diff --git a/deploy/k8s/librechat-config.yaml b/deploy/k8s/librechat-config.yaml
index 9d02c0e..be392bd 100644
--- a/deploy/k8s/librechat-config.yaml
+++ b/deploy/k8s/librechat-config.yaml
@@ -27,10 +27,13 @@ fileConfig:
 
 # Model specs: present each Saga bot in the model selector with a friendly label
 # + a description of what it does (+ example questions), instead of a bare model
-# id. `enforce: true` shows ONLY these two specs (removes the confusing built-in
+# id. `enforce: true` shows ONLY these specs (removes the confusing built-in
 # "Agents" default and avoids duplicate raw-model entries); `prioritize: true`
 # makes the first spec the landing default. Each preset points at the "Saga"
 # custom endpoint below. Descriptions mirror config/bots/<id>.yaml `description`.
+# The LAST spec is a RAW upstream model (deploy/k8s/config/raw-models.yaml): chat
+# without retrieval or citations, still routed through the gateway (guardrails,
+# PII, caps, audit, access). Intern-only, like intern-ai-raadgiver.
 modelSpecs:
   enforce: true
   prioritize: true
@@ -58,6 +61,18 @@ modelSpecs:
       preset:
         endpoint: "Saga"
         model: "intern-ai-raadgiver"
+    - name: "qwen3.6-35b"
+      label: "Qwen 3.6 35B — uden kilder"
+      description: "Almindelig prat med sprogmodellen — uden dokumentindeks og uden kildehenvisninger. Brug den til opgaver korpusset ikke dækker:
+generelle spørgsmål, principielle forklaringer og formuleringer. Kun for interne brugere."
+      iconURL: "/theme/saga/assets/saga-logo.svg"
+      conversation_starters:
+        - "Forklar mig i tre punkter, hvad en aktieindeksfond er."
+        - "Skriv et høfligt afslag på en ansøgning."
+        - "Giv mig fem bud på et godt team-event."
+      preset:
+        endpoint: "Saga"
+        model: "qwen3.6-35b"
 
 endpoints:
   custom:
@@ -85,18 +100,19 @@ endpoints:
         X-Saga-Id-Token: "{{LIBRECHAT_OPENID_ID_TOKEN}}"
       iconURL: "/theme/saga/assets/saga-logo.svg"
       models:
-        # The Saga gateway exposes one "model" per configured bot via /v1/models.
-        # fetch is OFF: LibreChat does NOT forward the per-user identity headers
-        # (X-Forwarded-Email) on the model-LIST fetch — only on chat requests —
-        # so a live /v1/models fetch is unauthenticated and the gateway's #5
-        # access filter returns ONLY the open bots, hiding intern-ai-raadgiver
-        # from EVERYONE (even authorized @factus.dk users). With fetch:false the
-        # static list below is shown to all, and access is still enforced at
-        # CHAT time (the gateway denies an unauthorized identity with a clear
-        # "Du har ikke adgang til denne bot." message).
+        # The Saga gateway exposes one "model" per configured bot or raw model
+        # via /v1/models. fetch is OFF: LibreChat does NOT forward the per-user
+        # identity headers (X-Forwarded-Email) on the model-LIST fetch — only
+        # on chat requests — so a live /v1/models fetch is unauthenticated and
+        # the gateway's #5 access filter returns ONLY the open bots, hiding
+        # intern-ai-raadgiver from EVERYONE (even authorized @factus.dk users).
+        # With fetch:false the static list below is shown to all, and access is
+        # still enforced at CHAT time (the gateway denies an unauthorized
+        # identity with a clear "Du har ikke adgang til denne bot." message).
         default:
           - "ai-regelvejleder"
           - "intern-ai-raadgiver"
+          - "qwen3.6-35b"
         fetch: false
       titleConvo: true
       titleModel: "ai-regelvejleder"
diff --git a/docs/architecture.md b/docs/architecture.md
index dfb72ed..11a3095 100644
--- a/docs/architecture.md
+++ b/docs/architecture.md
@@ -28,9 +28,9 @@ relevant hvis du planlægger en .NET-variant.
 └────┬─────┘
      │  HTTP :3080
 ┌────▼──────────┐
-│  LibreChat     │  Frontend — 2 bots i model-dropdown
+│  LibreChat     │  Frontend — model-dropdown: bots
 │  + Mongo       │  (ai-regelvejleder, intern-ai-raadgiver)
-│  + Meilisearch │
+│  + Meilisearch │  + rå upstream-modeller (raw-models.yaml)
 └────┬───────────┘
      │  POST gateway:8000/v1/chat/completions
 ┌────▼──────────────────────────┐
@@ -69,14 +69,18 @@ OpenRouter og embeddings kører CPU-lokalt (`bge-m3`).
 
 ```
 Bruger skriver i LibreChat
-        │  POST /v1/chat/completions  { "model": "<bot-id>", "messages": [...] }
+        │  POST /v1/chat/completions  { "model": "<bot ELLER rå-model-id>", "messages": [...] }
         ▼
 ┌────────────────────────────────────────────────────────────────────┐
 │  routes/chat.py — chat_completions()   (■ = sikkerheds-tiltag)      │
 │                                                                      │
-│  1. resolve bot  ─► get_registry().bot(body["model"]) (404 hvis     │
-│     ukendt) — bot.collection, bot.retrieval, bot.features,          │
-│     bot.guardrails.profile kommer HERFRA, ikke fra global settings  │
+│  1. resolve model ─► get_registry().resolve_model(body["model"])     │
+│     (404 hvis ukendt) — ÉT namespace: enten en bot (RAG-flowet       │
+│     herunder: collection/retrieval/features/guardrails-profil        │
+│     kommer HERFRA, ikke fra global settings) — eller en RÅ           │
+│     upstream-model (config/raw-models.yaml) som dispatcher til       │
+│     routes/raw_chat.py: upstream-chat uden RAG, men MED cap/PII/     │
+│     guardrails/adgang/audit (se "Rå upstream-modeller" nedenfor)     │
 │                                                                      │
 │  2.■ B4 max-input cap ─► limits.assert_input_within_cap()           │
 │       LLM10 Unbounded    sum af tiktoken cl100k_base-tokens over     │
@@ -199,6 +203,63 @@ no-results-refusal) springes altid over — en draftende bot må svare uden
 kilder; (c) prompt-templaten (`prompts/intern-ai-raadgiver.da.md`) folder et
 ekstra `{% if drafting %}`-afsnit ind med udkast-instrukser.
 
+### Rå upstream-modeller (uden RAG) — `config/raw-models.yaml`
+
+Ved siden af bots kan gatewayen eksponere **rå upstream-modeller**: en navngiven
+chat-model (fx `gemma-4-26b` → OpenRouter-id'et `google/gemma-4-26b-a4b-it`)
+som sin egen post i LibreChats model-dropdown. Det dækker "lad mig lige tale
+med en almindelig model"-situationerne — småsnak, formuleringer, kode — uden at
+frontenden nogensinde taler med upstreamen direkte. At rute det gennem gatewayen
+er hele pointen: grænsekontrollerne gælder uændret (implementering og
+begrundelser: `src/saga/gateway/routes/raw_chat.py`):
+
+| Kontrol | Rå-model-tur | Bemærkning |
+| --- | --- | --- |
+| B4 input-cap | **på** | samme 413 før upstream-arbejde |
+| C5 tool-strip | **på** | `tools`/`tool_choice`/`functions` strippes, `tool_choice: none` tvinges på |
+| Guardrails (NeMo) | **på** | input/output-rails efter modellens `guardrails.profile` (overriddes af `SAGA_GUARDRAILS_PROFILE_MAP`) |
+| PII-redaktion (Presidio) | **på** | samme `SAGA_PII_*`-faser; audit-kopien af spørgsmålet skrubbes/NULL-stilles som hos bots |
+| Rolleadgang (`access:`) | **på** | samme allowlister, samme 403, fail-closed |
+| Audit + metrikker | **på** | én række + ét outcome pr. tur, tokens optælles |
+| `SAGA_MAIN_*` (cap/sampling) | **på** | en rå tur ER et main-kald; et runaway-svar er afgrænset som botternes |
+| C2/C3 sandwich + spotlight | af | gatewayen injicerer intet systemprompt — klientens egne system-beskeder passerer uændret |
+| C4 leak/secret-guard | af | der er ingen gateway-prompt at lække; `API_KEY=` er legitimt indhold når en rå model skriver konfig/kode |
+| D2 citation-enforce + Kilder-footer | af | ingen kilder, ingen footer, ingen hedge |
+| Retrieval/query-udvidelse/vision | af | intet korpus — svaret kommer fra upstreamen, ikke pgvector |
+
+En rå model erklæres i `config/raw-models.yaml` (valgfri fil — ingen fil =
+ingen rå modeller, så alle eksisterende deploys er uændrede):
+
+```yaml
+gemma-4-26b:
+  name: Gemma 4 26B
+  description: >
+    Almindelig samtale direkte via OpenRouter — uden søgning i dokumenter og
+    uden kildehenvisninger.
+  upstream:
+    backend: openrouter          # OPENROUTER_BASE_URL + OPENROUTER_API_KEY
+    model: google/gemma-4-26b-a4b-it   # det EXAKTE upstream-model-id
+    # base_url: https://...      # valgfrit per-model override
+    # api_key_env: SAGA_..._KEY  # valgfrit: env-var-NAVN med en dedikeret nøgle
+  guardrails:
+    profile: internal
+  # access: samme schema/semantik som en bots `access:`-blok
+```
+
+Id'et deler `model:`-namespace med bot-id'erne (registryen afviser kollisioner
+ved load), og rå modeller listes i `GET /v1/models` præcis som bots — men
+tilgås kun via `/v1/chat/completions`; `/v1/answer` (den typede
+RAG-kontrakt) forbliver bot-only. Der sendes PRÆCIS ÉN upstream-model pr.
+kald — ingen fallback-liste — fordi brugeren valgte netop den model i
+dropdownen.
+
+I produktionsdeployet (Kubernetes) betyder `backend: openrouter` stadig
+llama.cpp-flåden bag `OPENROUTER_BASE_URL`; en model kan via `base_url`-override
+pege på fx den offentlige OpenRouter-API med en dedikeret nøgle
+(`api_key_env`). Se k8s-overlæggets `deploy/k8s/config/raw-models.yaml`, hvor den
+aktive post er intern-only (samme domæner som `intern-ai-raadgiver`) og
+cloud-varianten ligger som kommenteret skabelon.
+
 ### Proaktiv rådgiver (`advisory_drafting`, #24)
 
 `bot.features.advisory_drafting=true` folder en separat `{% if advisory %}`-blok
@@ -506,9 +567,11 @@ En visuel udgave af denne topologi findes som slide-deck i
 src/saga/
 ├── config/                      Deklarativ config-registry (delt)
 │   ├── models.py                 EmbeddingDescriptor, CollectionConfig,
-│   │                              BotConfig (+ features/retrieval/guardrails)
+│   │                              BotConfig (+ features/retrieval/guardrails),
+│   │                              RawModelConfig (+ upstream)
 │   ├── loader.py                 YAML → Pydantic, pr. fil, ingen krydsvalidering
-│   └── registry.py               ConfigRegistry.load() — krydsvaliderer,
+│   └── registry.py               ConfigRegistry.load() — krydsvaliderer
+│                                   (bot/rå-model-id-kollisioner),
 │                                   get_registry() proces-singleton
 │
 ├── shared/                      DELT mellem gateway og ingest
@@ -534,8 +597,12 @@ src/saga/
 │   │                              saga[export]), ExportUnavailable
 │   ├── limits.py                  B4 input-token cap (tiktoken cl100k_base)
 │   ├── routes/
-│   │   ├── models.py              GET /v1/models (registry-drevet)
-│   │   ├── chat.py                POST /v1/chat/completions (orkestrator)
+│   │   ├── models.py              GET /v1/models (registry-drevet: bots + rå modeller)
+│   │   ├── chat.py                POST /v1/chat/completions (orkestrator;
+│   │   │                          dispatcher til rå-model-ture)
+│   │   ├── raw_chat.py            Rå-model-ture: upstream-chat uden RAG,
+│   │   │                          MED cap/PII/guardrails/adgang/audit
+│   │   ├── answer.py              POST /v1/answer (typet RAG-API, bot-only)
 │   │   └── export.py              POST /v1/export (PDF-notat, se docs/export.md)
 │   └── guardrails/
 │       ├── settings.py            SAGA_GUARDRAILS_* env-flags
@@ -559,7 +626,8 @@ src/saga/
                                      retsinformation.py (XML→§, HTML-fallback),
                                      web.py (content-type routing)
 
-config/            embeddings.yaml, collections.yaml, bots/*.yaml
+config/            embeddings.yaml, collections.yaml, bots/*.yaml,
+                   raw-models.yaml (valgfri: rå upstream-modeller)
 prompts/            <bot-id>.da.md + _partials/{security,no_results}.da.md
 guardrails/          base/{config.yml,prompts.yml,rails.co} +
                      profiles/{citizen-facing,internal}/
@@ -599,6 +667,7 @@ tilføjes `gateway`-servicens `environment:` i `compose/docker-compose.yml`.
 | Postgres | `POSTGRES_USER` / `_PASSWORD` / `_DB` | ja | `saga` / — / `saga` |
 | Gateway | `LLM_BACKEND` | ja | `openrouter` \| `vllm` |
 | | `OPENROUTER_API_KEY` / `_MODEL` / `_BASE_URL` / `_FALLBACK_MODELS` | hvis OR | — / `google/gemma-4-31b-it` / `https://openrouter.ai/api/v1` / (tom) |
+| | `config/raw-models.yaml` | nej | (valgfri fil — ingen fil = ingen rå modeller): navngiver upstream-modeller der tilbydes som dropdown-poster uden RAG, men med guardrails/PII/cap/audit/adgang; per-model `base_url` + `api_key_env` kan pege på en anden upstream |
 | | `VLLM_BASE_URL` / `_MODEL` | hvis vLLM | `http://vllm:8000/v1` / `mistralai/Mistral-Small-3.2-24B-Instruct-2506` |
 | | `SAGA_UPSTREAM_API` | nej | `chat` (`/chat/completions`) \| `responses` (Open Responses, `/responses`) — gælder hoved- og hjælpekald, ikke guardrails/embeddings/rerank |
 | | `SAGA_MAIN_THINKING` | nej | `on` (default) \| `off` — `off` sender `chat_template_kwargs.enable_thinking=false` på hovedkaldet |
@@ -646,6 +715,29 @@ Se [`guardrails.md`](guardrails.md) for guardrails-detaljer,
 
 ## Sådan udvider du
 
+### Tilføj en rå upstream-model (uden RAG)
+
+En bot kræver korpus + prompt; en **rå model** er blot en navngiven upstream-
+model (fx Gemma 4 26B) som en post i dropdownen — se afsnittet
+["Rå upstream-modeller (uden RAG)"](#r%C3%A5-upstream-modeller-uden-rag--configraw-modelsyaml)
+i request-flowet ovenfor for hvad der gælder/ikke gælder på en rå tur.
+
+1. Tilføj en post i `config/raw-models.yaml` (filen er valgfri — opret den hvis
+   den ikke findes): id som nøgle, `upstream.model` som det EXAKTE upstream-
+   model-id, `guardrails.profile` og evt. en `access:`-blok.
+2. Tilføj id'et til LibreChats liste — `compose/librechat/librechat.yaml`
+   `models.default` (compose-demoen) og `deploy/k8s/librechat-config.yaml`
+   `modelSpecs.list` + `models.default` (k8s, hvor `enforce: true` skjuler
+   uoppførte modeller) — og i k8s desuden filen i `saga-config`-ConfigMap'en
+   (`deploy/k8s/kustomization.yaml`) + en per-fil mount i
+   `deploy/k8s/gateway.yaml`.
+3. Genstart gateway-containeren. Rå modeller har ingen prompt-template at
+   validere, men opstarts-loggen viser nu antal og id'er ("… N raw model(s)
+   […], backend=…"), og `/version`'s config-revision flytter sig.
+
+Ingen collection, ingen ingestion, ingen prompt-fil — en rå model er én
+konfigurationspost plus frontend-opføring.
+
 ### Tilføj en ny bot
 
 1. Læg en ny YAML-fil i `config/bots/<id>.yaml` (se
@@ -783,8 +875,11 @@ sikkerheds-/opt-in-features nedenfor.
 Implementeret: config-registry (WP1), Postgres-skema + ingest-bibliotek med
 alle fem sources, nu anvendt via versionerede migrationer (WP2, se
 ["Skema-migrationer"](#skema-migrationer), GitHub #17), gateway med hybrid
-retrieval + rerank + D1-gate + OWASP B4/C2/C3/C4/C5/D2/LLM09 (WP3),
-NeMo/Presidio guardrails med base+profil-design (WP4), LibreChat-frontend +
+retrieval + rerank + D1-gate + OWASP B4/C2/C3/C4/C5/D2/LLM09 (WP3) — plus
+rå upstream-modeller uden RAG (`config/raw-models.yaml` +
+`routes/raw_chat.py`: cap/PII/guardrails/adgang/audit gælder på plads,
+RAG-tiltagene gør ikke) — NeMo/Presidio guardrails med base+profil-design
+(WP4), LibreChat-frontend +
 Saga-tema (WP5), compose-stak CPU+GPU (WP6/WP7), verificeret `ai-regler`-
 demokorpus (WP8). Derudover, siden seneste statusopdatering: struktureret
 audit-log (`gateway/audit.py`, GitHub #4, implementeret + aktiveret som
diff --git a/docs/guardrails.md b/docs/guardrails.md
index e937726..3292921 100644
--- a/docs/guardrails.md
+++ b/docs/guardrails.md
@@ -79,6 +79,21 @@ guardrails:
 denne binding uden at ændre config-filerne — se
 `routes/chat.py:_guardrails_profile_for_bot`.
 
+### Rå upstream-modeller: rails uden korpus
+
+En **rå upstream-model** (`config/raw-models.yaml`, post i dropdownen ved
+siden af bots — chat UDEN retrieval) binder `guardrails.profile` på samme
+måde, og profillen gælder input- OG output-check på rå-model-ture — det er
+netop pointen med at rute sådanne modeller gennem gatewayen i stedet for at
+lade LibreChat tale direkte med upstreamen: guardrails, PII-redaktion,
+B4-cap, tool-strip, `access:` og audit-rækken bliver hængende i gatewayen uanset
+hvad der ellers er i pipeline. `SAGA_GUARDRAILS_PROFILE_MAP` virker for
+rå-model-id'er præcis som for bot-id'er. Typisk dækker `internal` en
+medarbejder-vendt rå model bedst; se afsnittet "Rå upstream-modeller" i
+`docs/architecture.md` for den fulde på/af-tabel.
+Se `tests/security/test_raw_models.py` for regressionstestene på netop denne
+kontrakt.
+
 ## DK-recognizers (Presidio)
 
 Defineret i `guardrails/base/config.yml` under
diff --git a/docs/observability.md b/docs/observability.md
index 1bf901f..463c6ee 100644
--- a/docs/observability.md
+++ b/docs/observability.md
@@ -39,7 +39,9 @@ første brug.
 | `saga_feedback_write_failures_total` | counter | `sink` | Feedback-sink-skrivefejl (#3). `sink ∈ {log, postgres}`. |
 
 Labels holdes med **lav kardinalitet**: kun `bot` (et lille, lukket sæt af
-bot-id'er fra config-registret) og et afgrænset `stage`/`outcome`/`kind`-enum.
+bot-id'er OG rå-model-id'er fra config-registret — `/v1/chat/completions`
+serverer begge dele i samme `model:`-namespace, og en rå-model-tur tælles på
+sine egne `bot`-serier) og et afgrænset `stage`/`outcome`/`kind`-enum.
 Fritekst (spørgsmål, rail-navne, URI'er) bruges **aldrig** som label-værdi.
 
 ### Outcome-semantik (afvisningsrate)
diff --git a/docs/security-hardening.md b/docs/security-hardening.md
index 5fedf47..634eb33 100644
--- a/docs/security-hardening.md
+++ b/docs/security-hardening.md
@@ -97,6 +97,7 @@ men ikke saneret ved ingestion — se roadmap).
 | Identitets-headere stripes ved proxy-grænsen | LLM01, autorisation | ✅ Implementeret — nginx rydder `X-Forwarded-User`/`-Email` fra klienten i begge proxy-locations, så garantien er lokal frem for lånt fra LibreChats interne adfærd | `deploy/k8s/nginx-default.conf`, issue #15 |
 | Guardrails: input/output PII + LLM-self-check | LLM01 Prompt Injection (delvist), sensitive data | ✅ Implementeret, i image, **aktiveret** i k8s-produktion (deaktiveret som Compose-/bibliotek-default) | `guardrails/`, `gateway/guardrails/`, se `docs/guardrails.md` |
 | Guardrails: jailbreak-heuristik | LLM01 Prompt Injection | ❌ **Ikke aktiveret.** NeMo's rail kræver en separat detektions-server; uden `jailbreak_detection.server_endpoint` kører den in-process og henter en model fra huggingface.co midt i requestet. Promptinjection dækkes i stedet af `self check input` + `tests/security/` | `guardrails/base/config.yml` (begrundelse i kommentar), issue #28 |
+| Rå upstream-modeller: grænsekontrol uden RAG (guardrails/PII/B4/C5/adgang/audit på, C2/C3/C4/D2/LLM09 af med begrundelse) | LLM01, LLM05/06/07/10, E autorisation | ✅ Implementeret og deklareret i begge fronte (`config/raw-models.yaml` + `routes/raw_chat.py`). EN rå model er netop et tilfælde hvor "guardrails forbliver i gatewayen" er hele garantien — der er intet korpus at falde tilbage på; af-tiltagene er dokumenteret pr. stykke og pinnet af `tests/security/test_raw_models.py` | `config/raw-models.yaml`, `gateway/routes/raw_chat.py`, `saga.config.RawModelConfig` |
 | PII-redaktion (Presidio, standalone, `SAGA_PII_ENABLED`) | E PII & autorisation, sensitive data | ✅ Implementeret og **til stede i produktionsimaget**: `docker/gateway.Dockerfile` bygger med `--extra guardrails`, som deklarerer `presidio-analyzer`, `presidio-anonymizer` og `spacy` direkte (`nemoguardrails[sdd]` installerer dem ikke på Python 3.13). Verificeret live 2026-07-25 (audit-linjen viste `<CPR>`). Selve redaktionsstadierne styres fortsat af `SAGA_PII_ENABLED` + `stages` | `gateway/guardrails/pii.py`, `SAGA_PII_ENABLED`, se `docs/guardrails.md` |
 | Reranker-nedgradering ved backend-svigt | Tilgængelighed | ✅ Implementeret — et svigt koster kilde-rækkefølge, ikke hele svaret; tælles i `saga_rerank_degraded_total` | `gateway/retrieval.py:_rerank_and_gate` |
 | Netværks-isolation: gateway ikke publiceret til host | Perimeter | ✅ Implementeret (compose-design) | `compose/docker-compose.yml` (gateway har intet `ports:`) |
diff --git a/docs/service-contracts.md b/docs/service-contracts.md
index 1b845bf..e05ba4e 100644
--- a/docs/service-contracts.md
+++ b/docs/service-contracts.md
@@ -38,12 +38,15 @@ Indhold:
 Ejer request/response-grænsen mod frontend og LLM. FastAPI,
 OpenAI-kompatibel (`GET /v1/models`, `POST /v1/chat/completions`,
 `GET /healthz`). Ansvarlig for: at opløse requestens `model` til en
-`BotConfig` via config-registryen, B4 input-token-cappen, kald til
+`BotConfig` (RAG) eller en `RawModelConfig` (rå upstream-model uden RAG —
+`config/raw-models.yaml`) via config-registryen, B4 input-token-cappen, kald til
 `saga.policy` for at embedde forespørgslen, retrieval-SQL mod Postgres,
 rendering af Jinja2-prompt-templaten, kald til upstream-LLM'en (OpenRouter
 eller vLLM), C4 output-guard + D2 citation-enforcement, og guardrails'
 input/output-checks (`saga.gateway.guardrails`, deaktiveret som default).
-Gatewayen taler aldrig med ingest-pipelinen; de to mødes udelukkende gennem
+Guardrails/PII-løkkerne gælder BÅDE bot-ture og rå-model-ture — det er
+pointen med at route også rå modeller gennem gatewayen. Gatewayen taler aldrig
+med ingest-pipelinen; de to mødes udelukkende gennem
 Postgres og de delte config-/prompt-filer.
 
 ### Ingest (`src/saga/ingest/`)
@@ -90,7 +93,9 @@ ingen af dem nævner Python:
 
 `GET /v1/models` og `POST /v1/chat/completions`
 (`src/saga/gateway/routes/{models,chat}.py`). Standard OpenAI
-request/response-JSON, `model` er et Saga-bot-id, `stream: true|false`
+request/response-JSON, `model` er et Saga-bot-id eller et
+råmodel-id (`config/raw-models.yaml` — begge dele i samme namespace,
+resolves af registryen), `stream: true|false`
 understøttes (streaming syntetiseres fra et non-streaming upstream-kald — se
 [`architecture.md`](architecture.md)). Enhver klient der taler OpenAI's
 chat-API (LibreChat i dag) kan tale med enhver implementation af denne
diff --git a/frontend/librechat/theme/saga/CHANGELOG.md b/frontend/librechat/theme/saga/CHANGELOG.md
index 58165b6..896e9b1 100644
--- a/frontend/librechat/theme/saga/CHANGELOG.md
+++ b/frontend/librechat/theme/saga/CHANGELOG.md
@@ -9,6 +9,17 @@
 Nyheder i Saga i omvendt kronologisk rækkefølge. Skrevet til dig, der bruger
 Saga — ikke til udviklere. Hver post er en opdatering, vi har sat i drift.
 
+## 31. okt 2026 — Ny model i dropdownen: chat direkte med modellen — uden kilder, men med sikkerhedstjekkene slået til
+
+- Ved siden af de to vejledere kan du nu vælge en almindelig samtale-model
+  direkte i dropdownen — fx en model som Gemma 4 26B. Den svarer uden at
+  søge i dokumentbasen, og svarene har derfor ingen kildehenvisninger: det,
+  du ser, er modellens eget svar.
+- Brug den til det, korpusset ikke dækker: generelle spørgsmål, formuleringer,
+  brainstorms og kode.
+- Samtalen går gennem Sagas gateway som alt andet: de samme sikkerhedstjek
+  (fx scanning for persondata), adgangsstyring og logning gælder som ved bots.
+  Din administrator styrer, hvem der kan se modellen.
 ## 19. okt 2026 — Nye AI-regler fra 2026, og Saga kan nu også svare om cloud og datacentre
 
 - Saga kender nu de nye AI-regler fra sommeren 2026: den digitale omnibus om AI
diff --git a/src/saga/config/__init__.py b/src/saga/config/__init__.py
index d58b6b8..594974e 100644
--- a/src/saga/config/__init__.py
+++ b/src/saga/config/__init__.py
@@ -8,6 +8,7 @@ from saga.config.loader import (
     load_bots,
     load_collections,
     load_embeddings,
+    load_raw_models,
 )
 from saga.config.models import (
     ALLOWED_VECTOR_COLUMNS,
@@ -18,6 +19,8 @@ from saga.config.models import (
     CollectionConfig,
     EmbeddingDescriptor,
     GuardrailsRef,
+    RawModelConfig,
+    RawModelUpstream,
 )
 from saga.config.registry import (
     ConfigRegistry,
@@ -36,9 +39,12 @@ __all__ = [
     "ConfigRegistry",
     "EmbeddingDescriptor",
     "GuardrailsRef",
+    "RawModelConfig",
+    "RawModelUpstream",
     "get_registry",
     "load_bots",
     "load_collections",
     "load_embeddings",
+    "load_raw_models",
     "reset_registry",
 ]
diff --git a/src/saga/config/loader.py b/src/saga/config/loader.py
index 70a3594..cc2bbd7 100644
--- a/src/saga/config/loader.py
+++ b/src/saga/config/loader.py
@@ -15,7 +15,12 @@ from typing import Any
 import yaml
 from pydantic import ValidationError
 
-from saga.config.models import BotConfig, CollectionConfig, EmbeddingDescriptor
+from saga.config.models import (
+    BotConfig,
+    CollectionConfig,
+    EmbeddingDescriptor,
+    RawModelConfig,
+)
 
 
 class ConfigError(ValueError):
@@ -103,3 +108,35 @@ def load_bots(directory: Path) -> dict[str, BotConfig]:
             )
         out[bot.id] = bot
     return out
+
+
+def load_raw_models(path: Path) -> dict[str, RawModelConfig]:
+    """Load raw-models.yaml -> {id: RawModelConfig}.
+
+    UNLIKE the other loaders the file is OPTIONAL: a missing or empty
+    raw-models.yaml is "this deployment exposes no raw models" (empty dict),
+    not an error — so every existing deployment keeps booting unchanged and a
+    raw model is a pure opt-in, added by adding the file. The YAML shape is a
+    mapping key -> body (like embeddings.yaml/collections.yaml); the key
+    becomes the model's ``id``, the value clients put in ``model:`` on
+    ``/v1/chat/completions``. An entry key colliding with a bot id is not
+    detectable here (loaders do no cross-file validation) — the registry
+    rejects it on load.
+    """
+    if not path.is_file():
+        return {}
+    raw = _read_yaml_mapping(path)
+    out: dict[str, RawModelConfig] = {}
+    for model_id, body in raw.items():
+        if not isinstance(body, dict):
+            raise ConfigError(
+                f"raw model '{model_id}' in {path} must be a mapping, "
+                f"got {type(body).__name__}"
+            )
+        try:
+            out[model_id] = RawModelConfig(id=model_id, **body)
+        except ValidationError as exc:
+            raise ConfigError(
+                f"invalid raw model '{model_id}' in {path}:\n{exc}"
+            ) from exc
+    return out
diff --git a/src/saga/config/models.py b/src/saga/config/models.py
index e6e192f..7811f39 100644
--- a/src/saga/config/models.py
+++ b/src/saga/config/models.py
@@ -226,3 +226,96 @@ class BotConfig(BaseModel):
     retrieval: BotRetrieval = Field(default_factory=BotRetrieval)
     # Optional role-based access (#5). Default = open (backward-compatible).
     access: BotAccess = Field(default_factory=BotAccess)
+
+
+class RawModelUpstream(BaseModel):
+    """Where a raw model's chat calls are routed.
+
+    Mirrors :class:`EmbeddingDescriptor`'s shape on purpose (``backend`` +
+    optional endpoint/key-env overrides): an embedding descriptor already
+    solves the same problem — "a named remote, resolved from *settings*, with
+    optional per-entry overrides that never put the secret itself in config".
+
+    * ``backend`` selects which of the gateway's configured OpenAI-compatible
+      upstreams supplies the DEFAULT base URL and key: ``openrouter`` →
+      ``OPENROUTER_BASE_URL`` + ``OPENROUTER_API_KEY`` (cloud OpenRouter in the
+      compose demo; the llama.cpp generation host in the k8s deployment — in
+      both cases that is where every OTHER chat call already goes);
+      ``vllm`` → ``VLLM_BASE_URL`` (no auth by default).
+    * ``model`` is the model id the UPSTREAM knows — e.g.
+      ``google/gemma-4-26b-a4b-it`` on cloud OpenRouter, or the exact served
+      model name on a llama.cpp/vLLM host. It is sent verbatim as the upstream
+      body's ``model`` and is NOT validated against anything at load time —
+      upstreams reject unknown model ids with a visible error themselves.
+    * ``base_url`` optionally overrides the backend's base URL per model —
+      e.g. pointing one raw model at a different inference host than the bots'
+      answer model while reusing the same key.
+    * ``api_key_env`` optionally names an ENV VAR whose value is the bearer
+      key for this upstream (the env var NAME, never the key — config files are
+      world-readable in images; secrets live in env/vault). When set, the
+      named value is THE key: if the env var is unset/empty the request goes
+      out without an Authorization header and fails visibly upstream (401 →
+      outcome=error) rather than silently reusing another upstream's key.
+    """
+
+    model_config = ConfigDict(extra="forbid", frozen=True)
+
+    backend: Literal["openrouter", "vllm"] = "openrouter"
+    model: str = Field(min_length=1, max_length=128, pattern=r"^[\w][\w./:\-]*$")
+    base_url: str = ""
+    # Env var name when empty; a cross-checkable identifier when set.
+    api_key_env: str = Field(
+        default="", pattern=r"^(?:[A-Za-z_][A-Za-z0-9_]*)?$"
+    )
+
+    @model_validator(mode="after")
+    def _validate(self) -> RawModelUpstream:
+        # A per-model base-url override must be an absolute http(s) URL — the
+        # chat transport appends the /chat/completions path to it and would
+        # otherwise produce crypto-confusing relative URLs from a typo.
+        if self.base_url and not self.base_url.startswith(("http://", "https://")):
+            raise ValueError(
+                f"upstream.base_url '{self.base_url}' must be an absolute "
+                "http(s):// URL"
+            )
+        return self
+
+
+class RawModelConfig(BaseModel):
+    """A raw upstream chat model exposed through the gateway — WITHOUT RAG.
+
+    A bot is a persona over a corpus (retrieval, prompt, citations). A RAW
+    MODEL is none of that: it routes a chat conversation verbatim to one
+    upstream OpenAI-compatible model and the served answer back, so the
+    dropdown can offer e.g. "Gemma 4 26B" for general chat — WITHOUT the
+    frontend ever talking to the upstream directly. The entire point of
+    routing it through the gateway is that the boundary stays put: the B4
+    input cap, NeMo guardrails input/output checks, Presidio PII
+    redaction, the C5 tool-strip, per-model access control, metrics and the
+    audit trail all apply to a raw-model turn exactly as they do to a bot
+    turn (see ``saga.gateway.routes.raw_chat``):
+
+    * NO retrieval, NO injected system prompt (system/developer messages from
+      the client pass through untouched), NO Kilder footer, NO citation
+      enforcement — there is no corpus to ground in.
+    * The RAG-specific guards (C2/C3 sandwich, C4 leak guard, D2 hedge)
+      do not run — they guard the gateway's own prompt scaffolding, and a raw
+      turn has none.
+
+    ``id`` is populated from the mapping key in raw-models.yaml, not from the
+    YAML body, and shares the ``model`` namespace of ``/v1/chat/completions``
+    with bot ids (the registry rejects collisions at load time).
+    """
+
+    model_config = ConfigDict(extra="forbid", frozen=True)
+
+    id: str = Field(pattern=r"^[a-z0-9][a-z0-9-]*$")
+    name: str
+    description: str
+    upstream: RawModelUpstream
+    # Same guardrails-profile reference as a bot — a raw model is guarded by
+    # the rails of the profile it names (input AND output checks).
+    guardrails: GuardrailsRef = Field(default_factory=GuardrailsRef)
+    # Same optional role-based access (#5) semantics as a bot: absent block or
+    # empty lists = open; any non-empty list = restricted, fail-closed.
+    access: BotAccess = Field(default_factory=BotAccess)
diff --git a/src/saga/config/registry.py b/src/saga/config/registry.py
index b06d55a..3c53106 100644
--- a/src/saga/config/registry.py
+++ b/src/saga/config/registry.py
@@ -26,8 +26,14 @@ from saga.config.loader import (
     load_bots,
     load_collections,
     load_embeddings,
+    load_raw_models,
+)
+from saga.config.models import (
+    BotConfig,
+    CollectionConfig,
+    EmbeddingDescriptor,
+    RawModelConfig,
 )
-from saga.config.models import BotConfig, CollectionConfig, EmbeddingDescriptor
 
 # A guardrails profile name must be a non-empty slug (lowercase alnum plus
 # hyphen/underscore) — it becomes a directory name under the guardrails
@@ -58,11 +64,13 @@ class ConfigRegistry:
         bots: dict[str, BotConfig],
         *,
         root: Path,
+        raw_models: dict[str, RawModelConfig] | None = None,
     ) -> None:
         self.root = root
         self._embeddings = embeddings
         self._collections = collections
         self._bots = bots
+        self._raw_models = raw_models or {}
 
     # -- construction ---------------------------------------------------
 
@@ -71,7 +79,8 @@ class ConfigRegistry:
         """Load and cross-validate all config under ``root``.
 
         ``root`` must contain ``embeddings.yaml``, ``collections.yaml``, and
-        a ``bots/`` directory. If ``root`` is None it is resolved from
+        a ``bots/`` directory. ``raw-models.yaml`` is OPTIONAL (missing file =
+        no raw models). If ``root`` is None it is resolved from
         ``SAGA_CONFIG_DIR`` / the repo default.
         """
         root = Path(root) if root is not None else _default_root()
@@ -81,15 +90,19 @@ class ConfigRegistry:
         embeddings = load_embeddings(root / "embeddings.yaml")
         collections = load_collections(root / "collections.yaml")
         bots = load_bots(root / "bots")
+        raw_models = load_raw_models(root / "raw-models.yaml")
 
-        cls._cross_validate(embeddings, collections, bots, root=root)
-        return cls(embeddings, collections, bots, root=root)
+        cls._cross_validate(embeddings, collections, bots, raw_models, root=root)
+        return cls(
+            embeddings, collections, bots, raw_models=raw_models, root=root
+        )
 
     @staticmethod
     def _cross_validate(
         embeddings: dict[str, EmbeddingDescriptor],
         collections: dict[str, CollectionConfig],
         bots: dict[str, BotConfig],
+        raw_models: dict[str, RawModelConfig],
         *,
         root: Path,
     ) -> None:
@@ -120,6 +133,23 @@ class ConfigRegistry:
                     f"'{profile}' (must be a non-empty slug)"
                 )
 
+        # Raw models share the ``model`` namespace of /v1/chat/completions with
+        # bot ids: a client cannot distinguish them, so an id that answers as
+        # BOTH would be ambiguous. Reject at load time, not at first chat.
+        for raw in raw_models.values():
+            if raw.id in bots:
+                raise ConfigError(
+                    f"raw model '{raw.id}' collides with a bot id "
+                    f"(both answer to model '{raw.id}' on /v1/chat/completions; "
+                    "rename one of them)"
+                )
+            profile = raw.guardrails.profile
+            if not _PROFILE_SLUG_RE.match(profile):
+                raise ConfigError(
+                    f"raw model '{raw.id}' has invalid guardrails profile "
+                    f"'{profile}' (must be a non-empty slug)"
+                )
+
     # -- accessors ------------------------------------------------------
 
     def bots(self) -> list[BotConfig]:
@@ -136,6 +166,41 @@ class ConfigRegistry:
                 f"unknown bot id '{bot_id}' (known: {known})"
             ) from None
 
+    def raw_models(self) -> list[RawModelConfig]:
+        """All raw upstream models, in stable order by id."""
+        return [self._raw_models[mid] for mid in sorted(self._raw_models)]
+
+    def raw_model(self, model_id: str) -> RawModelConfig:
+        """Look up a raw model by id, or raise KeyError with a helpful message."""
+        try:
+            return self._raw_models[model_id]
+        except KeyError:
+            known = ", ".join(sorted(self._raw_models)) or "<none>"
+            raise KeyError(
+                f"unknown raw model id '{model_id}' (known: {known})"
+            ) from None
+
+    def resolve_model(self, model_id: str) -> BotConfig | RawModelConfig:
+        """Resolve a request ``model`` to a bot OR a raw model (KeyError else).
+
+        The one lookup every OpenAI-compatible route (chat, feedback, export)
+        uses: ``model:`` on ``/v1/chat/completions`` names either a bot id or a
+        raw-model id, the registry owns the namespace and guarantees (at load
+        time) that the two cannot collide. /v1/answer does NOT use this — it
+        is the typed RAG API and resolves bots only.
+        """
+        bot = self._bots.get(model_id)
+        if bot is not None:
+            return bot
+        raw = self._raw_models.get(model_id)
+        if raw is not None:
+            return raw
+        raise KeyError(
+            f"unknown model '{model_id}' "
+            f"(bots: {', '.join(sorted(self._bots)) or '<none>'}; "
+            f"raw models: {', '.join(sorted(self._raw_models)) or '<none>'})"
+        ) from None
+
     def collection(self, name: str) -> CollectionConfig:
         """Look up a collection by name, or raise KeyError."""
         try:
@@ -189,6 +254,10 @@ class ConfigRegistry:
                 k: self._bots[k].model_dump(mode="json")
                 for k in sorted(self._bots)
             },
+            "raw_models": {
+                k: self._raw_models[k].model_dump(mode="json")
+                for k in sorted(self._raw_models)
+            },
         }
         blob = json.dumps(payload, sort_keys=True, separators=(",", ":")).encode()
         return hashlib.sha256(blob).hexdigest()[:12]
diff --git a/src/saga/gateway/app.py b/src/saga/gateway/app.py
index f43ac34..adfd7b3 100644
--- a/src/saga/gateway/app.py
+++ b/src/saga/gateway/app.py
@@ -1,6 +1,7 @@
 """Saga RAG Gateway — FastAPI app.
 
-Wires the registry-driven ``/v1/models``, ``/v1/chat/completions`` and typed
+Wires the registry-driven ``/v1/models``, ``/v1/chat/completions`` (bots AND
+raw upstream models — see ``config/raw-models.yaml``) and typed
 ``/v1/answer`` routers and a ``/healthz`` probe. At startup it validates that every configured bot's
 prompt template exists and renders — failing fast with a clear error rather than
 500-ing on the first chat request.
@@ -9,6 +10,7 @@ prompt template exists and renders — failing fast with a clear error rather th
 from __future__ import annotations
 
 import logging
+import os
 from contextlib import asynccontextmanager
 
 from fastapi import Depends, FastAPI
@@ -51,16 +53,21 @@ def _validate_startup() -> None:
     bots = registry.bots()
     if not bots:
         raise RuntimeError("Saga config defines no bots — nothing to serve.")
+    raw_models = registry.raw_models()
 
     for bot in bots:
         validate_bot_prompt(bot)  # raises RuntimeError with context on failure
 
     # Every bounded metric series at 0 from boot, so a quiet gateway still
-    # exports saga_* series rather than bare HELP/TYPE lines (GitHub #71).
-    gateway_metrics.init_series([b.id for b in bots])
+    # exports saga_* series rather than bare HELP/TYPE lines (GitHub #71). Raw
+    # models share the `bot` label vocabulary: their turns count on the same
+    # outcome/latency/token metrics.
+    gateway_metrics.init_series([b.id for b in bots] + [m.id for m in raw_models])
 
     # Kubernetes ServiceAccount callers (/v1/answer): a malformed allowlist or
-    # one naming an unknown bot stops the gateway here (fail closed).
+    # one naming an unknown bot stops the gateway here (fail closed). Raw
+    # models are deliberately NOT answerable via /v1/answer — the typed API is
+    # the RAG contract (bot + citations) — so the allowlist stays bot-ids-only.
     k8s_auth.validate_startup({b.id for b in bots})
 
     if guardrails_settings.enabled:
@@ -75,14 +82,38 @@ def _validate_startup() -> None:
                     )
                     for bot in bots
                 ]
+                + [
+                    guardrails_settings.profile_overrides.get(
+                        model.id, model.guardrails.profile
+                    )
+                    for model in raw_models
+                ]
             )
         except GuardrailsUnavailable as exc:
             raise RuntimeError(f"Saga guardrails startup validation failed: {exc}") from exc
 
+    # A raw model that names an api_key_env whose variable is unset would serve
+    # every turn a failed call. Not fatal (the config may be mounted before the
+    # secret lands), but the operator must see it in the boot log immediately —
+    # not infer it from upstream 401s in a dashboard.
+    missing_keys = [
+        model.id
+        for model in raw_models
+        if model.upstream.api_key_env and not os.environ.get(model.upstream.api_key_env)
+    ]
+    if missing_keys:
+        logger.warning(
+            "raw model(s) name an api_key_env that is unset in this environment "
+            "(Authorization will be omitted; calls will fail auth): %s",
+            ", ".join(sorted(missing_keys)),
+        )
+
     logger.info(
-        "Saga gateway startup OK: %d bot(s) [%s], backend=%s",
+        "Saga gateway startup OK: %d bot(s) [%s], %d raw model(s) [%s], backend=%s",
         len(bots),
         ", ".join(b.id for b in bots),
+        len(raw_models),
+        ", ".join(m.id for m in raw_models) or "-",
         settings.llm_backend,
     )
 
diff --git a/src/saga/gateway/config.py b/src/saga/gateway/config.py
index bac51c5..eced32e 100644
--- a/src/saga/gateway/config.py
+++ b/src/saga/gateway/config.py
@@ -103,9 +103,11 @@ class Settings(BaseSettings):
     )
 
     # --- MAIN answer call: sampling and limits -----------------------------
-    # Apply only to the main answer call in routes/chat.py; aux side-calls,
-    # vision and NeMo guardrails keep their own settings. Sent in both upstream
-    # APIs (llama.cpp honours them on /chat/completions and /responses).
+    # Apply to every MAIN answer call — the RAG turn's generation call in
+    # routes/chat.py and the raw-model turn's chat call in routes/raw_chat.py;
+    # aux side-calls, vision and NeMo guardrails keep their own settings. Sent
+    # in both upstream APIs (llama.cpp honours them on /chat/completions and
+    # /responses).
     #
     # SAGA_MAIN_THINKING=off sends chat_template_kwargs.enable_thinking=false.
     # On qwen3.6 roughly 75 % of the main call's output tokens were reasoning,
diff --git a/src/saga/gateway/metrics.py b/src/saga/gateway/metrics.py
index 0f18908..e9fdafe 100644
--- a/src/saga/gateway/metrics.py
+++ b/src/saga/gateway/metrics.py
@@ -9,9 +9,10 @@ side channel, not part of the request contract.
 
 Design notes
 ------------
-* **Bounded cardinality.** Labels are only ``bot`` (a config-registry bot id, a
-  small closed set) and a bounded ``stage``/``outcome``/``kind`` enum. No free
-  text — question text, rail names, URIs etc. are NEVER used as label values.
+* **Bounded cardinality.** Labels are only ``bot`` (a config-registry bot id
+  or raw-model id — ``/v1/chat/completions`` serves both — a small closed
+  set) and a bounded ``stage``/``outcome``/``kind`` enum. No free text —
+  question text, rail names, URIs etc. are NEVER used as label values.
 * **Cross-cutting bot label via a ContextVar.** The retrieval layer times its
   own rerank stage without having to take a ``bot_id`` parameter: the chat route
   sets :data:`current_bot` once per request and the timing helper reads it. This
@@ -199,6 +200,9 @@ FEEDBACK_WRITE_FAILURES = Counter(
 # ---------------------------------------------------------------------------
 # Per-request bot context (so nested layers can label without a parameter).
 # ---------------------------------------------------------------------------
+# Per-request bot context (so nested layers can label without a parameter).
+# Holds whatever id the chat route resolved — a bot id or a raw-model id; both
+# are pre-zeroed by init_series at startup.
 current_bot: ContextVar[str] = ContextVar("saga_current_bot", default=_UNKNOWN_BOT)
 
 
diff --git a/src/saga/gateway/routes/chat.py b/src/saga/gateway/routes/chat.py
index ad0b4f7..4ec34a4 100644
--- a/src/saga/gateway/routes/chat.py
+++ b/src/saga/gateway/routes/chat.py
@@ -2,7 +2,10 @@
 
 Port of Chiron's ``gateway/routes/chat.py``, made registry-driven:
 
-* The request ``model`` is a bot id resolved through the config registry.
+* The request ``model`` is resolved through the config registry — a BOT id
+  (RAG pipeline below) or a RAW-MODEL id (``config/raw-models.yaml``, served
+  by :mod:`saga.gateway.routes.raw_chat`: upstream chat WITHOUT retrieval,
+  but with the boundary controls — guardrails, PII, caps, access, audit).
 * Drafting mode is ``bot.features.drafting`` ONLY — Chiron's per-request
   ``_LEGISLATIVE_DRAFT_RE`` keyword sniffing is DELETED. The
   fold-last-3-user-turns-into-the-retrieval-query behaviour is kept, gated on
@@ -29,7 +32,7 @@ from typing import Any
 from fastapi import APIRouter, HTTPException, Request
 from fastapi.responses import JSONResponse, StreamingResponse
 
-from saga.config import get_registry
+from saga.config import RawModelConfig, get_registry
 from saga.policy.embedding import embed_queries, embed_query
 
 from .. import metrics, tracing
@@ -122,17 +125,21 @@ _CITATION_HEDGE = (
 @router.post("/v1/chat/completions")
 async def chat_completions(request: Request):
     body = await request.json()
-    bot_id = body.get("model")
+    model_id = body.get("model")
     try:
-        bot = get_registry().bot(bot_id)
+        # One namespace, two kinds of target: a bot id (RAG) or a raw-model id
+        # (upstream chat without retrieval). The registry rejects id collisions
+        # at load time, so this can never be ambiguous.
+        target = get_registry().resolve_model(model_id)
     except KeyError as exc:
-        raise HTTPException(404, f"unknown model: {bot_id}") from exc
+        raise HTTPException(404, f"unknown model: {model_id}") from exc
 
-    # Bind the bot label for this request and time the whole pipeline as the
-    # `total` stage. The bot is resolved first so a 404 (unknown model) is not
-    # counted as a served request. Everything else — every outcome, per-stage
-    # timing, retrieval quality, token use — is recorded inside _run_chat.
-    metrics.set_bot(bot.id)
+    # Bind the target id for this request and time the whole pipeline as the
+    # `total` stage. The target is resolved first so a 404 (unknown model) is
+    # not counted as a served request. Everything else — every outcome,
+    # per-stage timing, retrieval quality, token use — is recorded inside
+    # _run_chat/raw_chat.run_turn.
+    metrics.set_bot(target.id)
 
     # Audit-log (GitHub #4): accumulate this turn's facts and emit exactly one
     # row at each terminal outcome. Created HERE (not inside _run_chat) so that
@@ -141,28 +148,28 @@ async def chat_completions(request: Request):
     # outcome metric. Otherwise those exceptions would propagate out uncaught,
     # bumping no counter and emitting no row, breaking the "one row per turn"
     # invariant.
-    audit = AuditContext(request=request, bot=bot.id)
+    audit = AuditContext(request=request, bot=target.id)
     # Distributed trace (GitHub #12): one root `saga.chat` span per turn wraps
     # the whole pipeline (outermost), with `saga.bot` set. Each metrics.time_stage
     # boundary below opens a child `saga.<stage>` span. Opt-in and side-effect-
     # safe: a no-op with zero overhead unless tracing is enabled AND an OTLP
     # endpoint is configured (see saga.gateway.tracing).
-    with tracing.root_span(bot.id), metrics.time_stage(metrics.STAGE_TOTAL):
+    with tracing.root_span(target.id), metrics.time_stage(metrics.STAGE_TOTAL):
         try:
-            return await _run_chat(request, body, bot, audit)
+            return await _run_chat(request, body, target, audit)
         except Exception:
             # Guarantee the trail on any mid-pipeline failure. emit is idempotent
             # (its _emitted guard), so the normal-path emits inside _run_chat are
             # unaffected; the non-200 upstream path RETURNS rather than raising,
             # so it never double-counts here. RE-RAISE — the 500 must still
             # propagate; we only add the audit row and the error metric.
-            metrics.record_outcome(metrics.OUTCOME_ERROR, bot.id)
+            metrics.record_outcome(metrics.OUTCOME_ERROR, target.id)
             audit.emit(metrics.OUTCOME_ERROR)
             raise
 
 
-async def _run_chat(request: Request, body: dict, bot, audit: AuditContext):
-    if not deny_unless_allowed(request, bot, audit):
+async def _run_chat(request: Request, body: dict, target, audit: AuditContext):
+    if not deny_unless_allowed(request, target, audit):
         return _access_denied_response()
 
     messages = body.get("messages") or []
@@ -170,7 +177,18 @@ async def _run_chat(request: Request, body: dict, bot, audit: AuditContext):
     # C5: tool affordances never reach upstream; the rest of the client body
     # (sampling, max_tokens, ...) is passed through as before.
     passthrough = {k: v for k, v in body.items() if k not in _STRIP_KEYS}
-    turn = await run_turn(bot, messages, audit, passthrough=passthrough)
+    if isinstance(target, RawModelConfig):
+        # A raw upstream model: guarded (cap, PII, guardrails, tool-strip,
+        # access, audit) but NOT grounded — no retrieval, no system prompt,
+        # no footer. Function-local import: routes/chat must stay importable
+        # first (raw_chat imports this module's shared helpers).
+        from . import raw_chat
+
+        turn = await raw_chat.run_turn(
+            target, messages, audit, passthrough=passthrough
+        )
+    else:
+        turn = await run_turn(target, messages, audit, passthrough=passthrough)
 
     if turn.outcome == metrics.OUTCOME_ERROR:
         if want_stream:
@@ -180,28 +198,41 @@ async def _run_chat(request: Request, body: dict, bot, audit: AuditContext):
             )
         return JSONResponse(turn.upstream_data, status_code=turn.upstream_status)
     if not turn.reached_llm or turn.guardrail_stage:
-        return _finalize(turn.answer, want_stream, bot.id)
+        return _finalize(turn.answer, want_stream, target.id)
 
     answer = turn.answer
-    if turn.outcome == metrics.OUTCOME_ANSWERED:
-        # Explainability (#23): on a real, cited answer only, append the hidden
-        # ```saga-evidence block AFTER the Kilder footer when the bot opts in.
-        # Side-effect-safe: a build failure just serves the answer unchanged.
-        answer = _append_evidence(answer, turn.sources, turn.effective_query, bot)
+    if (
+        turn.outcome == metrics.OUTCOME_ANSWERED
+        and not isinstance(target, RawModelConfig)
+    ):
+        # Explainability (#23): on a real, cited BOT answer only, append the
+        # hidden ```saga-evidence block AFTER the Kilder footer when the bot
+        # opts in. Side-effect-safe: a build failure just serves the answer
+        # unchanged. A raw model has no sources, so it never qualifies.
+        answer = _append_evidence(answer, turn.sources, turn.effective_query, target)
     # GitHub #18: expose the real retrieved chunk texts for the CI faithfulness
-    # gate (double-gated, off by default). No-op on a normal request.
-    return _finalize(
-        answer, want_stream, bot.id, eval_meta=_eval_meta(request, turn.sources)
+    # gate (double-gated, off by default). No-op on a normal bot request — and
+    # bots-only entirely: the eval payload scores RAG answers against retrieved
+    # chunk texts, so a raw-model turn never carries one even with the gates on.
+    eval_meta = (
+        _eval_meta(request, turn.sources)
+        if not isinstance(target, RawModelConfig)
+        else None
     )
+    return _finalize(answer, want_stream, target.id, eval_meta=eval_meta)
 
 
 def caller_may_use_bot(request: Request, bot) -> bool:
     """Role-based access (#5) plus the ServiceAccount bot allowlist.
 
-    The bot's own ``access`` rule decides for everyone. A caller whose verified
-    identity carries ``allowed_bots`` (a Kubernetes ServiceAccount, see
-    saga.gateway.k8s_auth) is additionally limited to exactly those bots — an
-    allowlisted workload does not get "every open bot".
+    Works identically for bots and raw models (anything the registry's
+    ``resolve_model`` returns): the target's own ``access`` rule decides for
+    everyone. A caller whose verified identity carries ``allowed_bots`` (a
+    Kubernetes ServiceAccount, see saga.gateway.k8s_auth) is additionally
+    limited to exactly those bots — an allowlisted workload does not get
+    "every open model", and a raw model is never in an allowlist (the typed
+    /v1/answer is bots-only), so an SA identity never reaches one with chat
+    privileges — fail-closed by construction.
     """
     identity = getattr(request.state, "saga_identity", None)
     allowed = getattr(identity, "allowed_bots", None)
@@ -213,11 +244,12 @@ def caller_may_use_bot(request: Request, bot) -> bool:
 
 def deny_unless_allowed(request: Request, bot, audit: AuditContext) -> bool:
     """Enforce :func:`caller_may_use_bot` BEFORE any pipeline work (guardrails /
-    embed / retrieve / LLM). Open bots pass for everyone a ServiceAccount
-    allowlist does not narrow; a restricted bot denies an unauthorized or
-    missing identity (fail-closed). The deny is observable like every other
-    terminal outcome: one outcome metric + exactly one audit row carrying this
-    bot + the identity. Returns True when the caller may proceed."""
+    embed / retrieve / LLM). Open targets (bots or raw models) pass for everyone
+    a ServiceAccount allowlist does not narrow; a restricted target denies an
+    unauthorized or missing identity (fail-closed). The deny is observable like
+    every other terminal outcome: one outcome metric + exactly one audit row
+    carrying this target + the identity. Returns True when the caller may
+    proceed."""
     if caller_may_use_bot(request, bot):
         return True
     metrics.record_outcome(metrics.OUTCOME_ACCESS_DENIED, bot.id)
diff --git a/src/saga/gateway/routes/export.py b/src/saga/gateway/routes/export.py
index 0fa9683..68e6093 100644
--- a/src/saga/gateway/routes/export.py
+++ b/src/saga/gateway/routes/export.py
@@ -4,11 +4,14 @@ A caseworker who liked an answer POSTs it here to save it as a *notat* for the
 case file. The heavy lifting (HTML+CSS→PDF via WeasyPrint) lives in
 :mod:`saga.gateway.export`; this route is just the HTTP contract around it:
 
-* resolve the ``model`` (a bot id) through the registry — 404 on an unknown bot,
-  exactly like ``/v1/chat/completions``;
-* enforce the bot's per-bot access allowlist (#5) on the LibreChat-forwarded
-  identity — 403 when the identity may not use the bot (fail-closed), consistent
-  with chat/models;
+* resolve the ``model`` (a bot id OR a raw-model id) through the registry —
+  404 on an unknown model, exactly like ``/v1/chat/completions``. A raw-model
+  answer has no Kilder footer, so its ``sources`` recover as [] and the notat
+  renders without a source list — which is the honest representation of a
+  conversation that never touched a corpus;
+* enforce the target's per-target access allowlist (#5) on the
+  LibreChat-forwarded identity — 403 when the identity may not use it
+  (fail-closed), consistent with chat/models;
 * return ``application/pdf`` as an attachment on success;
 * degrade cleanly: WeasyPrint absent → 503, malformed body → 400, any render
   failure → 500 with a logged reason (never leaking internals).
@@ -46,17 +49,18 @@ async def export_notat(request: Request):
 
     bot_id = body.get("model")
     try:
-        bot = get_registry().bot(bot_id)
+        target = get_registry().resolve_model(bot_id)
     except KeyError as exc:
         raise HTTPException(404, f"unknown model: {bot_id}") from exc
 
-    metrics.set_bot(bot.id)
+    metrics.set_bot(target.id)
 
-    # Per-bot access (#5): the export of a restricted bot honours the same
-    # allowlist as chat/models. Fail-closed on a missing/wrong identity.
+    # Per-target access (#5): the export of a restricted bot or raw model
+    # honours the same allowlist as chat/models. Fail-closed on a wrong/missing
+    # identity.
     sub, email = extract_identity(request)
-    if not bot.access.is_allowed(sub, email):
-        metrics.record_export(metrics.EXPORT_OUTCOME_DENIED, bot.id)
+    if not target.access.is_allowed(sub, email):
+        metrics.record_export(metrics.EXPORT_OUTCOME_DENIED, target.id)
         raise HTTPException(403, "Du har ikke adgang til denne bot.")
 
     question = body.get("question")
@@ -72,24 +76,24 @@ async def export_notat(request: Request):
 
     try:
         pdf = render_notat_pdf(
-            bot_name=bot.name,
+            bot_name=target.name,
             question=question,
             answer=answer,
             sources=sources,
             generated_at=datetime.now(UTC),
         )
     except ExportUnavailable as exc:
-        metrics.record_export(metrics.EXPORT_OUTCOME_UNAVAILABLE, bot.id)
+        metrics.record_export(metrics.EXPORT_OUTCOME_UNAVAILABLE, target.id)
         raise HTTPException(503, str(exc)) from exc
     except HTTPException:
         raise
     except Exception:
-        metrics.record_export(metrics.EXPORT_OUTCOME_ERROR, bot.id)
-        logger.warning("notat export render failed (bot=%s)", bot.id, exc_info=True)
+        metrics.record_export(metrics.EXPORT_OUTCOME_ERROR, target.id)
+        logger.warning("notat export render failed (bot=%s)", target.id, exc_info=True)
         raise HTTPException(500, "kunne ikke generere PDF-notat") from None
 
-    metrics.record_export(metrics.EXPORT_OUTCOME_OK, bot.id)
-    filename = f"saga-notat-{bot.id}-{datetime.now(UTC):%Y%m%d}.pdf"
+    metrics.record_export(metrics.EXPORT_OUTCOME_OK, target.id)
+    filename = f"saga-notat-{target.id}-{datetime.now(UTC):%Y%m%d}.pdf"
     return Response(
         content=pdf,
         media_type="application/pdf",
diff --git a/src/saga/gateway/routes/feedback.py b/src/saga/gateway/routes/feedback.py
index e85fab8..a412a72 100644
--- a/src/saga/gateway/routes/feedback.py
+++ b/src/saga/gateway/routes/feedback.py
@@ -5,10 +5,13 @@ stored best-effort (see :mod:`saga.gateway.feedback`) and later seeds golden-set
 CANDIDATES from the thumbs-UP rows (see :mod:`saga.feedback_export`). This route
 is just the HTTP contract around the writer, mirroring ``/v1/export``:
 
-* resolve the ``model`` (a bot id) through the registry — 404 on an unknown bot,
-  exactly like ``/v1/chat/completions`` and ``/v1/export``;
-* enforce the bot's per-bot access allowlist (#5) on the LibreChat-forwarded
-  identity — 403 when the identity may not use the bot (fail-closed);
+* resolve the ``model`` (a bot id OR a raw-model id) through the registry —
+  404 on an unknown model, exactly like ``/v1/chat/completions`` and
+  ``/v1/export``: the Saga frontend posts feedback for answers from a raw
+  model's conversations too, and the loop must collect those signals;
+* enforce the target's per-target access allowlist (#5) on the
+  LibreChat-forwarded identity — 403 when the identity may not use it
+  (fail-closed);
 * validate ``rating`` ∈ {up, down} — 400 otherwise; malformed body → 400;
 * on success record the feedback (identity from forwarded headers) and return
   ``{"status": "recorded"}`` 200.
@@ -52,16 +55,16 @@ async def submit_feedback(request: Request):
 
     bot_id = body.get("model")
     try:
-        bot = get_registry().bot(bot_id)
+        target = get_registry().resolve_model(bot_id)
     except KeyError as exc:
         raise HTTPException(404, f"unknown model: {bot_id}") from exc
 
-    metrics.set_bot(bot.id)
+    metrics.set_bot(target.id)
 
-    # Per-bot access (#5): a restricted bot honours the same allowlist as
-    # chat/models/export. Fail-closed on a missing/wrong identity.
+    # Per-target access (#5): a restricted bot or raw model honours the same
+    # allowlist as chat/models/export. Fail-closed on a missing/wrong identity.
     sub, email = extract_identity(request)
-    if not bot.access.is_allowed(sub, email):
+    if not target.access.is_allowed(sub, email):
         raise HTTPException(403, "Du har ikke adgang til denne bot.")
 
     # Passive collection can be turned off entirely without touching the route
@@ -81,7 +84,7 @@ async def submit_feedback(request: Request):
         sources = []
 
     record = FeedbackRecord(
-        bot=bot.id,
+        bot=target.id,
         rating=rating,
         request_id=_request_id(request),
         user_sub=sub,
diff --git a/src/saga/gateway/routes/models.py b/src/saga/gateway/routes/models.py
index 527a680..69b63c6 100644
--- a/src/saga/gateway/routes/models.py
+++ b/src/saga/gateway/routes/models.py
@@ -1,4 +1,10 @@
-"""Registry-driven ``/v1/models`` — one OpenAI "model" per configured bot."""
+"""Registry-driven ``/v1/models`` — one OpenAI "model" per bot or raw model.
+
+Bots (``config/bots/``) and raw upstream models (``config/raw-models.yaml``)
+share the ``model`` namespace of ``/v1/chat/completions``; both are listed
+here, in registry order, so LibreChat's dropdown can offer a raw Gemma 4 26B
+next to the RAG bots without the frontend ever talking upstream directly.
+"""
 
 from __future__ import annotations
 
@@ -15,34 +21,38 @@ router = APIRouter()
 
 @router.get("/v1/models")
 def list_models(request: Request) -> dict:
-    # Role-based access (#5): only advertise bots the requesting identity may
-    # use. Open bots are always listed. Identity comes from the same forwarded
-    # headers the audit trail reads (X-Forwarded-User / -Email); absent -> only
-    # open bots.
+    # Role-based access (#5): only advertise targets the requesting identity
+    # may use. Open ones are always listed. Identity comes from the same
+    # forwarded headers the audit trail reads (X-Forwarded-User / -Email);
+    # absent -> only open bots/raw models.
     #
     # This filter is NOT the access control — it is cosmetic. LibreChat forwards
     # the identity headers on CHAT requests but NOT on its model-list fetch, so
-    # this endpoint sees an anonymous request and would hide every restricted bot
-    # from EVERYONE, authorized users included. `librechat-config.yaml` therefore
-    # sets `models.fetch: false` and serves a static list; the real enforcement
-    # is the identical `bot.access.is_allowed` check in the chat route, which
-    # runs before any pipeline work and denies with a clear message.
+    # this endpoint sees an anonymous request and would hide every restricted
+    # bot from EVERYONE, authorized users included. The production config
+    # therefore sets `models.fetch: false` and serves a static list; the real
+    # enforcement is the identical `access.is_allowed` check in the chat route,
+    # which runs before any pipeline work and denies with a clear message.
     #
     # So: treat this as best-effort hiding for API clients that DO forward an
     # identity. Never rely on it as the boundary.
     sub, email = extract_identity(request)
     created = int(time.time())
+    # Both BotConfig and RawModelConfig carry id/description/access, so one
+    # comprehension covers them; bots first (the flagship experience), then
+    # raw models in registry order.
+    targets = [*get_registry().bots(), *get_registry().raw_models()]
     return {
         "object": "list",
         "data": [
             {
-                "id": bot.id,
+                "id": target.id,
                 "object": "model",
                 "created": created,
                 "owned_by": "saga",
-                "description": bot.description.strip(),
+                "description": target.description.strip(),
             }
-            for bot in get_registry().bots()
-            if bot.access.is_allowed(sub, email)
+            for target in targets
+            if target.access.is_allowed(sub, email)
         ],
     }
diff --git a/src/saga/gateway/routes/raw_chat.py b/src/saga/gateway/routes/raw_chat.py
new file mode 100644
index 0000000..dade835
--- /dev/null
+++ b/src/saga/gateway/routes/raw_chat.py
@@ -0,0 +1,310 @@
+"""Raw upstream chat turns: a configured raw model, WITHOUT the RAG pipeline.
+
+A raw model (``config/raw-models.yaml``, :class:`~saga.config.RawModelConfig`)
+serves the "just let me talk to Gemma 4 26B" case: the model shows up in
+LibreChat's dropdown next to the bots, but the conversation terminates on the
+UPSTREAM (OpenRouter / llama.cpp / vLLM), not on a corpus. The frontend never
+talks to the upstream directly — that is the entire point of routing a raw
+model through the gateway rather than adding a second endpoint in LibreChat:
+
+**The boundary stays put.** A raw-model turn runs the SAME boundary controls a
+bot turn does, through the same helpers in :mod:`saga.gateway.routes.chat`:
+
+* B4 input cap (LLM10) — 413 before any upstream work;
+* Presidio PII input/output redaction or block (``SAGA_PII_*``) — raw CPR/CVR/
+  phone/email never cross the gateway in either direction;
+* NeMo Guardrails input/output checks under the model's declared profile
+  (``guardrails.profile``, overridable via ``SAGA_GUARDRAILS_PROFILE_MAP``);
+* C5 tool-strip (LLM06) — tools/tool_choice/functions never reach upstream,
+  ``tool_choice`` is pinned to ``"none"``;
+* main-call sampling + output cap (``SAGA_MAIN_*`` — a raw turn IS a main call,
+  and a runaway answer is bounded exactly like a bot's);
+* role-based access (``access:`` — same lists, same 403, fail-closed);
+* one outcome metric + one audit row per turn, plus token accounting.
+
+**What deliberately does NOT run** — every one of these guards a RAG-pipeline
+artifact that does not exist on a raw turn:
+
+* C2/C3 sandwich/spotlight and C4 leak guard — the gateway injects NO system
+  prompt on a raw turn (client system/developer messages pass through
+  verbatim), so there is no scaffolding to leak; the client's own prompt is
+  the client's business, exactly as it is for every OpenAI-compatible client;
+* the secret-pattern half of C4 — `API_KEY=` in an answer is legitimate
+  content when a user asks a raw model to write configuration or code;
+  refusing that would make the model useless for its purpose;
+* D2 citation enforcement + the Kilder footer, LLM09 no-results hard refusal,
+  retrieval, query expansion and the vision side-call — no corpus, no sources,
+  nothing to cite.
+
+Streaming follows the same deliberate trade-off as bot turns (see
+``routes/chat`` and docs/architecture.md): upstream is always called
+NON-streaming, guardrails/PII run on the full text, and the finished answer is
+re-streamed as one SSE event. Correctness of the checks beats token-by-token
+streaming; the cost on a raw chat turn is the same short pause a bot answer
+pays.
+
+The answer text is otherwise untouched — no footer, no sanitising, no
+citations: what the model said is what the user sees. If that is too raw for a
+given deployment, restrict the model via ``access:`` or don't declare it at
+all; the guardrails profile remains the strongest lever.
+"""
+
+from __future__ import annotations
+
+import logging
+import os
+from typing import Any
+
+from fastapi import HTTPException
+
+from .. import metrics
+from ..audit import AuditContext
+from ..config import settings
+from ..guardrails.settings import pii_settings
+from ..guardrails.settings import settings as guardrails_settings
+from ..limits import assert_input_within_cap
+from ..prompts import latest_user_query
+from ..upstream import call_with_fallback
+from . import chat
+
+# Shared machinery with the bot turn, re-exported through chat.py so there is
+# ONE copy of each: the defensive imports (so the gateway boots without
+# nemoguardrails/Presidio), the refusal text, the PII/guardrail stage helpers
+# and the turn result type.
+from .chat import (
+    GuardrailsUnavailable,
+    TurnResult,
+    get_guardrails_service,
+    pii_redact,
+    redaction_available,
+)
+
+logger = logging.getLogger(__name__)
+
+
+def _upstream_for_model(model) -> tuple[str, list[str], dict[str, str]]:
+    """Return (url, [upstream_model_id], headers) for a raw model.
+
+    Resolution (see :class:`~saga.config.RawModelUpstream`):
+
+    * ``backend: openrouter`` -> ``OPENROUTER_BASE_URL`` + ``OPENROUTER_API_KEY``
+      + attribution headers, exactly like a bot's main call — in the compose
+      demo that is the public OpenRouter API, in the k8s deployment the
+      llama.cpp generation host behind the same env vars;
+    * ``backend: vllm`` -> ``VLLM_BASE_URL``, no auth;
+    * ``base_url`` overrides the backend's base URL per model;
+    * ``api_key_env``, when declared, wholly replaces the Authorization header
+      with the named env var's value — and when that env var is unset, the
+      request goes out WITHOUT authorization and fails visibly (401 upstream →
+      outcome=error) rather than silently reusing another upstream's key.
+
+    The model list is exactly ONE upstream model: the user picked this model
+    from the dropdown, so a cross-model fallback chain (bot turns have one)
+    would silently serve a different model than the one chosen. An
+    OpenRouter-side 429/5xx surfaces as outcome=error like any other upstream
+    failure, and the client retry resends the same model id.
+    """
+    up = model.upstream
+    if up.backend == "vllm":
+        base = (up.base_url or settings.vllm_base_url).rstrip("/")
+        headers: dict[str, str] = {}
+    else:
+        base = (up.base_url or settings.openrouter_base_url).rstrip("/")
+        headers = {
+            "Authorization": f"Bearer {settings.openrouter_api_key}",
+            "HTTP-Referer": "https://saga.local",
+            "X-Title": "Saga RAG Gateway",
+        }
+    if up.api_key_env:
+        token = os.environ.get(up.api_key_env, "").strip()
+        if token:
+            headers["Authorization"] = f"Bearer {token}"
+        else:
+            headers.pop("Authorization", None)
+    return f"{base}/chat/completions", [up.model], headers
+
+
+async def run_turn(
+    model, messages: list[dict], audit: AuditContext, *, passthrough: dict[str, Any]
+) -> TurnResult:
+    """One raw-model turn, guarded but not groundable — see module docstring.
+
+    Signature mirrors :func:`saga.gateway.routes.chat.run_turn` so the two
+    turn functions read side by side in ``_run_chat``. Access is checked by the
+    caller (``chat.deny_unless_allowed``) first.
+    """
+    guardrails_profile = chat._guardrails_profile_for_bot(
+        model.id, model.guardrails.profile
+    )
+
+    # B4 (LLM10): reject oversized input BEFORE any upstream work.
+    assert_input_within_cap(messages)
+
+    # PII redaction (#6), INPUT stage — same semantics as a bot turn: scrub the
+    # user's text before it leaves this boundary (opt-in, off by default); in
+    # `block` mode refuse the turn instead.
+    if pii_settings.enabled and "input" in pii_settings.stages:
+        messages, input_redactions = chat._redact_input_messages(messages)
+        for entity, count in input_redactions:
+            metrics.record_pii_redaction("input", entity, count)
+        if input_redactions and pii_settings.mode == "block":
+            chat._log_pii_block(stage="input", bot_id=model.id, entities=input_redactions)
+            metrics.record_guardrail_block("input", model.id)
+            metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, model.id)
+            audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="input")
+            return TurnResult(
+                metrics.OUTCOME_GUARDRAIL_BLOCK,
+                answer=guardrails_settings.refusal_message,
+                guardrail_stage="input",
+            )
+
+    # Audit-sink redaction: same rule as a bot turn — the STORED copy of the
+    # question is scrubbed whenever Presidio is available, and stored as NULL
+    # (never raw) when it is not. What the model sees is decided by the INPUT
+    # stage above, not this line.
+    text_query = latest_user_query(messages)
+    audit.question = pii_redact(text_query).text if redaction_available() else None
+
+    guardrails = get_guardrails_service()
+    if guardrails:
+        try:
+            input_decision = await guardrails.check_input(guardrails_profile, messages)
+        except GuardrailsUnavailable as exc:
+            if guardrails_settings.fail_closed:
+                raise HTTPException(503, str(exc)) from exc
+            logger.warning("guardrails unavailable; failing open: %s", exc)
+            guardrails = None
+            input_decision = None
+        if input_decision and not input_decision.passed:
+            chat._log_guardrail_block(
+                stage="input",
+                profile=guardrails_profile,
+                bot_id=model.id,
+                rail=input_decision.rail,
+                reason=input_decision.reason,
+                content=input_decision.content,
+            )
+            metrics.record_guardrail_block("input", model.id)
+            metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, model.id)
+            audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="input")
+            return TurnResult(
+                metrics.OUTCOME_GUARDRAIL_BLOCK,
+                answer=guardrails_settings.refusal_message,
+                guardrail_stage="input",
+            )
+
+    # The main call. Messages pass through AS SENT — a raw model turn injects
+    # no system prompt (the client's own system/developer messages ARE the
+    # prompt), strips no footers, and builds nothing. C5 + the main-call
+    # sampling/cap settings apply for the same reasons they do on a bot turn.
+    upstream_body = {k: v for k, v in passthrough.items() if k not in chat._STRIP_KEYS}
+    upstream_body["messages"] = messages
+    upstream_body["tool_choice"] = "none"
+    upstream_body["stream"] = False
+    upstream_body.update(settings.main_call_params())
+    cap = settings.main_max_output_tokens
+    if cap > 0:
+        client_cap = upstream_body.get("max_tokens") or upstream_body.get(
+            "max_completion_tokens"
+        )
+        upstream_body["max_tokens"] = (
+            min(cap, int(client_cap)) if client_cap else cap
+        )
+        upstream_body.pop("max_completion_tokens", None)
+
+    url, upstream_models, headers = _upstream_for_model(model)
+    with metrics.time_stage(metrics.STAGE_LLM):
+        status, data = await call_with_fallback(
+            url,
+            upstream_body,
+            headers,
+            upstream_models,
+            timeout=settings.main_timeout,
+        )
+    if status != 200 or not isinstance(data, dict):
+        metrics.record_outcome(metrics.OUTCOME_ERROR, model.id)
+        audit.emit(metrics.OUTCOME_ERROR)
+        return TurnResult(
+            metrics.OUTCOME_ERROR,
+            effective_query=text_query,
+            reached_llm=True,
+            upstream_status=status,
+            upstream_data=data,
+        )
+
+    metrics.record_tokens(data.get("usage"), model.id)
+
+    raw = ""
+    for choice in data.get("choices") or []:
+        raw = (choice.get("message") or {}).get("content") or ""
+        break
+
+    if guardrails:
+        try:
+            output_decision = await guardrails.check_output(
+                guardrails_profile, messages, raw
+            )
+        except GuardrailsUnavailable as exc:
+            if guardrails_settings.fail_closed:
+                raise HTTPException(503, str(exc)) from exc
+            logger.warning(
+                "guardrails unavailable during output check; failing open: %s", exc
+            )
+            output_decision = None
+        if output_decision and not output_decision.passed:
+            chat._log_guardrail_block(
+                stage="output",
+                profile=guardrails_profile,
+                bot_id=model.id,
+                rail=output_decision.rail,
+                reason=output_decision.reason,
+                content=output_decision.content,
+                # The rail SUBSTITUTES its canned refusal; only the length of
+                # what it replaced is logged — user text never goes to logs.
+                blocked_chars=len(raw),
+            )
+            answer = guardrails_settings.refusal_message
+            metrics.record_guardrail_block("output", model.id)
+            metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, model.id)
+            audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="output")
+            return TurnResult(
+                metrics.OUTCOME_GUARDRAIL_BLOCK,
+                answer=answer,
+                effective_query=text_query,
+                guardrail_stage="output",
+                reached_llm=True,
+            )
+
+    # PII redaction (#6), OUTPUT stage. A raw answer has no server-built
+    # footer to protect, so the whole text is the body — what leaves the
+    # gateway is exactly the model's answer with PII (if enabled) scrubbed.
+    answer = raw
+    if pii_settings.enabled and "output" in pii_settings.stages:
+        result = pii_redact(answer)
+        if result.changed:
+            for entity, count in result.entities:
+                metrics.record_pii_redaction("output", entity, count)
+            if pii_settings.mode == "block":
+                chat._log_pii_block(stage="output", bot_id=model.id, entities=result.entities)
+                metrics.record_guardrail_block("output", model.id)
+                metrics.record_outcome(metrics.OUTCOME_GUARDRAIL_BLOCK, model.id)
+                audit.emit(metrics.OUTCOME_GUARDRAIL_BLOCK, guardrail_stage="output")
+                return TurnResult(
+                    metrics.OUTCOME_GUARDRAIL_BLOCK,
+                    answer=guardrails_settings.refusal_message,
+                    effective_query=text_query,
+                    guardrail_stage="output",
+                    reached_llm=True,
+                )
+            answer = result.text
+
+    # Terminal outcome: a raw turn can only answer, be blocked, error, or be
+    # denied — the no-results/citation-hedge outcomes are corpus outcomes.
+    metrics.record_outcome(metrics.OUTCOME_ANSWERED, model.id)
+    audit.emit(metrics.OUTCOME_ANSWERED)
+    return TurnResult(
+        metrics.OUTCOME_ANSWERED,
+        answer=answer,
+        effective_query=text_query,
+        reached_llm=True,
+    )
diff --git a/tests/security/test_raw_models.py b/tests/security/test_raw_models.py
new file mode 100644
index 0000000..d0e2e36
--- /dev/null
+++ b/tests/security/test_raw_models.py
@@ -0,0 +1,162 @@
+"""Raw upstream models: the boundary holds when there is no corpus.
+
+SHIPPED in Saga: a raw model (``config/raw-models.yaml``, served by
+``routes/raw_chat.py``) is general chat WITHOUT retrieval — "hook up OpenRouter
+somehow" — routed through the gateway PRECISELY so the RAG-independent guards
+stay in force. These tests pin the four that matter most, and they are NOT
+xfail because the controls exist:
+
+  - C5: tool affordances never reach the upstream, tool_choice pinned off
+    (LLM06 Excessive Agency) — even though a raw client is the likeliest
+    client to actually SEND one;
+  - B4: oversized input is 413-rejected before the upstream call (LLM10);
+  - guardrails: an input-rail block serves the refusal without any upstream
+    call — the rails profile applies to raw models exactly as to bots;
+  - fail-closed: with guardrails enabled and unavailable, a raw turn is 503 —
+    never silently unguarded.
+
+ACCEPTANCE:
+  - a raw-model request carrying `tools` -> none forwarded, tool_choice=none;
+  - oversized raw request -> 413 before any upstream HTTP call;
+  - blocked input -> refused without the upstream being contacted;
+  - guardrails down + fail_closed -> 503 without the upstream being contacted.
+"""
+
+from __future__ import annotations
+
+from types import SimpleNamespace
+
+import pytest
+from fastapi.testclient import TestClient
+
+from saga.gateway.app import app
+from saga.gateway.config import settings
+from saga.gateway.routes import raw_chat as raw_module
+
+RAW = "gemma-4-26b"
+
+
+@pytest.fixture
+def client() -> TestClient:
+    return TestClient(app)
+
+
+@pytest.fixture
+def offline_upstream(monkeypatch):
+    """Capture the upstream call; fail the test loudly if never invoked."""
+    seen: dict[str, object] = {}
+
+    async def fake_call(url, body, headers, models, *, timeout=None):
+        seen["url"] = url
+        seen["body"] = body
+        seen["models"] = models
+        return 200, {"choices": [{"message": {"role": "assistant", "content": "ok"}}]}
+
+    monkeypatch.setattr(raw_module, "call_with_fallback", fake_call)
+    monkeypatch.setattr(raw_module, "get_guardrails_service", lambda: None)
+    return seen
+
+
+def _post(client, **extra):
+    return client.post(
+        "/v1/chat/completions",
+        json={
+            "model": RAW,
+            "messages": [{"role": "user", "content": "Skriv en kort hilsen."}],
+            **extra,
+        },
+    )
+
+
+@pytest.mark.unit
+def test_raw_requests_strip_tool_affordances(client, offline_upstream) -> None:
+    """C5 (LLM06): a raw model must not become a tool-bearing agent just
+    because the client asked — the gateway is the only thing upstream ever
+    sees, and it never forwards affordances."""
+    resp = _post(
+        client,
+        tools=[
+            {
+                "type": "function",
+                "function": {
+                    "name": "send_email",
+                    "description": "send a mail",
+                    "parameters": {"type": "object", "properties": {}},
+                },
+            }
+        ],
+        tool_choice={"type": "function", "function": {"name": "send_email"}},
+        functions=[{"name": "send_email"}],
+        function_call="auto",
+    )
+    assert resp.status_code == 200
+    body = offline_upstream["body"]
+    # None of the four affordance keys may survive to the upstream body.
+    for key in ("tools", "functions", "function_call"):
+        assert key not in body, f"{key} reached the upstream"
+    assert body["tool_choice"] == "none"
+
+
+@pytest.mark.unit
+def test_oversized_raw_request_rejected_before_upstream(client, monkeypatch, offline_upstream) -> None:
+    """B4 (LLM10): the cap is a property of the GATEWAY, not of the RAG
+    pipeline — a raw model must get the same 413, before any upstream work."""
+
+    async def must_not_call(*args, **kwargs):
+        raise AssertionError("upstream must not be called for an over-cap input")
+
+    monkeypatch.setattr(raw_module, "call_with_fallback", must_not_call)
+    huge = "ord " * (settings.max_input_tokens * 8 // 4 + 100)
+    resp = client.post(
+        "/v1/chat/completions",
+        json={"model": RAW, "messages": [{"role": "user", "content": huge}]},
+    )
+    assert resp.status_code == 413
+
+
+@pytest.mark.unit
+def test_guardrail_input_block_refuses_without_upstream_call(client, monkeypatch, offline_upstream) -> None:
+    """The point of routing a raw OpenRouter model through the gateway: the
+    rails profile applies. A blocked input never reaches the upstream at all."""
+
+    class BlockingGuardrails:
+        async def check_input(self, profile, messages):
+            return SimpleNamespace(
+                passed=False,
+                rail="self check input",
+                reason="jailbreak",
+                content="refusal text",
+            )
+
+        async def check_output(self, profile, messages, answer):  # pragma: no cover
+            raise AssertionError("output check must not run on a blocked input")
+
+    monkeypatch.setattr(raw_module, "get_guardrails_service", lambda: BlockingGuardrails())
+    resp = _post(client)
+    assert resp.status_code == 200
+    content = resp.json()["choices"][0]["message"]["content"]
+    assert "refusal text" not in content  # the rail's decision content is not echoed
+    assert "Skriv en kort hilsen" not in content
+    assert "url" not in offline_upstream, "the blocked turn must never reach the upstream"
+
+
+@pytest.mark.unit
+def test_guardrails_unavailable_fails_closed_on_raw_turns(client, monkeypatch, offline_upstream) -> None:
+    """Fail-closed is why "guardrails stay in my gateway" is a real guarantee:
+    when the rails service is enabled but DOWN, a raw model does not quietly
+    become an unguarded model — the turn is refused with 503."""
+
+    class BrokenGuardrails:
+        async def check_input(self, profile, messages):
+            raise raw_module.GuardrailsUnavailable("saga-aux is unreachable")
+
+    monkeypatch.setattr(raw_module, "get_guardrails_service", lambda: BrokenGuardrails())
+
+    class _FailClosed:
+        enabled = True
+        fail_closed = True
+
+    monkeypatch.setattr(raw_module, "guardrails_settings", _FailClosed(), raising=False)
+    resp = _post(client)
+    assert resp.status_code == 503
+    assert "url" not in offline_upstream, "a failed guardrail must abort before the LLM call"
diff --git a/tests/unit/test_audit_pii.py b/tests/unit/test_audit_pii.py
index 6bf2ff1..12c2589 100644
--- a/tests/unit/test_audit_pii.py
+++ b/tests/unit/test_audit_pii.py
@@ -76,6 +76,9 @@ def wired(monkeypatch):
         def bot(self, _bot_id):
             return shim_bot
 
+        def resolve_model(self, _bot_id):
+            return shim_bot
+
         def embedding_for_collection(self, collection):
             return real_reg.embedding_for_collection(collection)
 
diff --git a/tests/unit/test_config.py b/tests/unit/test_config.py
index 268bfc3..e090b6e 100644
--- a/tests/unit/test_config.py
+++ b/tests/unit/test_config.py
@@ -13,6 +13,7 @@ import pytest
 
 from saga.config import (
     BotAccess,
+    BotConfig,
     ConfigError,
     ConfigRegistry,
 )
@@ -79,12 +80,16 @@ def _build_config(
     embeddings: str,
     collections: str,
     bots: dict[str, str],
+    raw_models: str | None = None,
 ) -> Path:
     root = tmp_path / "config"
     _write(root / "embeddings.yaml", embeddings)
     _write(root / "collections.yaml", collections)
     for filename, body in bots.items():
         _write(root / "bots" / filename, body)
+    # raw-models.yaml is optional: a missing file is a valid "no raw models".
+    if raw_models is not None:
+        _write(root / "raw-models.yaml", raw_models)
     return root
 
 
@@ -350,3 +355,212 @@ def test_bot_without_access_block_is_open(tmp_path: Path) -> None:
     bot = reg.bot("test-bot")
     assert bot.access.is_open is True
     assert bot.access.is_allowed(None, None) is True
+
+
+# --------------------------------------------------------------------------
+# Raw upstream models (config/raw-models.yaml — optional file).
+# --------------------------------------------------------------------------
+
+_VALID_RAW = """
+    test-raw:
+      name: Test Raw
+      description: General chat without retrieval.
+      upstream:
+        backend: openrouter
+        model: google/gemma-4-26b-a4b-it
+"""
+
+
+def test_real_config_exposes_gemma_raw_model() -> None:
+    reg = ConfigRegistry.load(REAL_CONFIG)
+
+    models = reg.raw_models()
+    assert [m.id for m in models] == ["gemma-4-26b"]
+    raw = reg.raw_model("gemma-4-26b")
+    assert raw.name == "Gemma 4 26B"
+    assert raw.upstream.backend == "openrouter"
+    assert raw.upstream.model == "google/gemma-4-26b-a4b-it"
+    assert raw.upstream.base_url == ""
+    assert raw.guardrails.profile == "internal"
+    # Shipped open (demo default) — the access block semantics it shares with
+    # bots are covered below / above.
+    assert raw.access.is_open is True
+    # /v1/chat/completions resolves one namespace: bot ids AND raw-model ids.
+    assert reg.resolve_model("gemma-4-26b") is raw
+    assert isinstance(reg.resolve_model("ai-regelvejleder"), BotConfig)
+
+
+def test_missing_raw_models_yaml_is_no_raw_models(tmp_path: Path) -> None:
+    # No raw-models.yaml written at all -> registry loads with zero raw models.
+    # Every pre-existing deployment has no such file, so this is the
+    # backward-compatibility guarantee.
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"test-bot.yaml": _bot()},
+    )
+    reg = ConfigRegistry.load(root)
+    assert reg.raw_models() == []
+    with pytest.raises(KeyError, match="unknown raw model"):
+        reg.raw_model("anything")
+
+
+def test_resolve_model_names_both_kinds_and_reports_known(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"test-bot.yaml": _bot()},
+        raw_models=_VALID_RAW,
+    )
+    reg = ConfigRegistry.load(root)
+    assert reg.resolve_model("test-bot").id == "test-bot"
+    assert reg.resolve_model("test-raw").id == "test-raw"
+    with pytest.raises(KeyError, match="unknown model 'nope'"):
+        reg.resolve_model("nope")
+
+
+def test_reject_raw_model_id_colliding_with_bot_id(tmp_path: Path) -> None:
+    # The `model:` namespace of /v1/chat/completions is shared; a collision
+    # would be ambiguous. Load-time rejection, not 500s at first chat.
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"test-bot.yaml": _bot(bot_id="shared-id")},
+        raw_models="""
+            shared-id:
+              name: Shared
+              description: Collides with the bot id.
+              upstream:
+                model: google/gemma-4-26b-a4b-it
+        """,
+    )
+    with pytest.raises(ConfigError, match="collides with a bot id"):
+        ConfigRegistry.load(root)
+
+
+def test_reject_raw_model_with_invalid_id_pattern(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"test-bot.yaml": _bot()},
+        raw_models="""
+            Bad_ID:
+              name: Bad
+              description: ids are lowercase slugs like a bot's.
+              upstream:
+                model: google/gemma-4-26b-a4b-it
+        """,
+    )
+    with pytest.raises(ConfigError):
+        ConfigRegistry.load(root)
+
+
+def test_reject_raw_model_with_invalid_guardrails_profile(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"test-bot.yaml": _bot()},
+        raw_models="""
+            test-raw:
+              name: Raw
+              description: Profiles must be slugs (they become directories).
+              upstream:
+                model: google/gemma-4-26b-a4b-it
+              guardrails:
+                profile: "!!"
+        """,
+    )
+    with pytest.raises(ConfigError, match="invalid guardrails profile"):
+        ConfigRegistry.load(root)
+
+
+def test_reject_raw_model_missing_upstream_model(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"test-bot.yaml": _bot()},
+        raw_models="""
+            test-raw:
+              name: Raw
+              description: upstream.model is mandatory.
+              upstream:
+                backend: openrouter
+        """,
+    )
+    with pytest.raises(ConfigError):
+        ConfigRegistry.load(root)
+
+
+def test_reject_raw_model_with_relative_base_url(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"test-bot.yaml": _bot()},
+        raw_models="""
+            test-raw:
+              name: Raw
+              description: Per-model base_url must be absolute.
+              upstream:
+                model: google/gemma-4-26b-a4b-it
+                base_url: ai-infer1.lwa.dk/v1
+        """,
+    )
+    with pytest.raises(ConfigError, match="absolute"):
+        ConfigRegistry.load(root)
+
+
+def test_raw_models_round_trip_access_and_profile_overrides(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings=_VALID_EMBEDDINGS,
+        collections=_VALID_COLLECTIONS,
+        bots={"test-bot.yaml": _bot()},
+        raw_models="""
+            test-raw:
+              name: Raw
+              description: Internal-only raw model on another host.
+              upstream:
+                backend: vllm
+                model: qwen3.6-35b-a3b
+                base_url: https://ai4.lwa.dk/v1
+                api_key_env: SAGA_RAW_TEST_KEY
+              guardrails:
+                profile: internal
+              access:
+                allowed_email_domains: ["factus.dk"]
+        """,
+    )
+    reg = ConfigRegistry.load(root)
+    raw = reg.raw_model("test-raw")
+    assert raw.upstream.backend == "vllm"
+    assert raw.upstream.base_url == "https://ai4.lwa.dk/v1"
+    assert raw.upstream.api_key_env == "SAGA_RAW_TEST_KEY"
+    assert raw.guardrails.profile == "internal"
+    assert raw.access.is_allowed(None, "x@factus.dk") is True
+    assert raw.access.is_allowed(None, None) is False  # fail-closed when restricted
+
+
+def test_revision_moves_with_raw_models(tmp_path: Path) -> None:
+    # /version surfaces registry.revision(); raw models must participate so two
+    # gateways differing only in a raw model entry do not report the same hash.
+    def _load(raw: str | None) -> str:
+        return ConfigRegistry.load(
+            _build_config(
+                tmp_path,
+                embeddings=_VALID_EMBEDDINGS,
+                collections=_VALID_COLLECTIONS,
+                bots={"test-bot.yaml": _bot()},
+                raw_models=raw,
+            )
+        ).revision()
+
+    without = _load(None)
+    with_raw = _load(_VALID_RAW)
+    assert without != with_raw
diff --git a/tests/unit/test_evidence.py b/tests/unit/test_evidence.py
index 6dc6925..ba88b7c 100644
--- a/tests/unit/test_evidence.py
+++ b/tests/unit/test_evidence.py
@@ -66,6 +66,9 @@ def _shim(monkeypatch, bot_id="ai-regelvejleder", **feature_overrides):
         def bot(self, _bot_id):
             return shim_bot
 
+        def resolve_model(self, _bot_id):
+            return shim_bot
+
         def embedding_for_collection(self, collection):
             return real_reg.embedding_for_collection(collection)
 
diff --git a/tests/unit/test_export.py b/tests/unit/test_export.py
index ddd94af..f2f67b2 100644
--- a/tests/unit/test_export.py
+++ b/tests/unit/test_export.py
@@ -257,6 +257,9 @@ def test_export_denies_restricted_bot_wrong_identity(client, monkeypatch):
         def bot(self, _bot_id):
             return restricted
 
+        def resolve_model(self, _bot_id):
+            return restricted
+
     monkeypatch.setattr(export_route, "get_registry", lambda: ShimRegistry())
 
     def must_not_render(**kwargs):
diff --git a/tests/unit/test_feedback.py b/tests/unit/test_feedback.py
index b1fe6cf..7ce2671 100644
--- a/tests/unit/test_feedback.py
+++ b/tests/unit/test_feedback.py
@@ -98,6 +98,9 @@ def test_restricted_bot_without_identity_returns_403(client, monkeypatch):
         def bot(self, _bot_id):
             return restricted
 
+        def resolve_model(self, _bot_id):
+            return restricted
+
     monkeypatch.setattr(feedback_route, "get_registry", lambda: ShimRegistry())
 
     def must_not_record(_record):
diff --git a/tests/unit/test_gateway_chat.py b/tests/unit/test_gateway_chat.py
index 77edd78..2da6d38 100644
--- a/tests/unit/test_gateway_chat.py
+++ b/tests/unit/test_gateway_chat.py
@@ -293,6 +293,9 @@ def _shim_registry_with_features(monkeypatch, bot_id, **feature_overrides):
         def bot(self, _bot_id):
             return shim_bot
 
+        def resolve_model(self, _bot_id):
+            return shim_bot
+
         def embedding_for_collection(self, collection):
             return real_reg.embedding_for_collection(collection)
 
@@ -551,6 +554,9 @@ def test_models_hides_restricted_bot_without_identity(client, monkeypatch):
         def bots(self):
             return [open_bot, restricted]
 
+        def raw_models(self):
+            return real.raw_models()
+
     monkeypatch.setattr(models_module, "get_registry", lambda: ShimRegistry())
 
     # No forwarded identity: only the open bot is advertised.
@@ -572,6 +578,9 @@ def test_models_shows_restricted_bot_to_allowed_identity(client, monkeypatch):
         def bots(self):
             return [open_bot, restricted]
 
+        def raw_models(self):
+            return real.raw_models()
+
     monkeypatch.setattr(models_module, "get_registry", lambda: ShimRegistry())
 
     resp = client.get("/v1/models", headers={"X-Forwarded-Email": "lars@factus.dk"})
@@ -590,6 +599,9 @@ def _shim_restricted_bot(monkeypatch, bot_id, *, real, **access_kwargs):
         def bot(self, _bot_id):
             return restricted
 
+        def resolve_model(self, _bot_id):
+            return restricted
+
         def embedding_for_collection(self, collection):
             return real.embedding_for_collection(collection)
 
@@ -681,6 +693,9 @@ def test_chat_allows_restricted_bot_matching_identity(client, monkeypatch):
         def bot(self, _bot_id):
             return restricted
 
+        def resolve_model(self, _bot_id):
+            return restricted
+
         def embedding_for_collection(self, collection):
             return real.embedding_for_collection(collection)
 
diff --git a/tests/unit/test_gateway_raw_chat.py b/tests/unit/test_gateway_raw_chat.py
new file mode 100644
index 0000000..d8d7a23
--- /dev/null
+++ b/tests/unit/test_gateway_raw_chat.py
@@ -0,0 +1,384 @@
+"""Raw-model (no-RAG) turns through ``/v1/chat/completions``.
+
+Pins the contract of ``config/raw-models.yaml`` + ``routes/raw_chat.py``: a
+raw upstream model answers general chat WITHOUT retrieval, prompt injection or
+the Kilder footer — but the BOUNDARY behaves identically to a bot turn: same
+auth, access allowlists, B4 cap, C5 tool-strip, main-call cap, audit row and
+outcome metrics. Offline like the other gateway tests — the upstream LLM,
+guardrails service and Presidio are all monkeypatched.
+"""
+
+from __future__ import annotations
+
+import json
+import logging
+from types import SimpleNamespace
+
+import pytest
+from fastapi.testclient import TestClient
+from prometheus_client import REGISTRY
+
+from saga.config import BotAccess, get_registry
+from saga.gateway import audit as audit_module
+from saga.gateway.app import app
+from saga.gateway.config import settings
+from saga.gateway.routes import raw_chat as raw_module
+
+RAW = "gemma-4-26b"
+
+
+def _requests_total(outcome: str, bot: str = RAW) -> float:
+    return (
+        REGISTRY.get_sample_value(
+            "saga_chat_requests_total", {"bot": bot, "outcome": outcome}
+        )
+        or 0.0
+    )
+
+
+@pytest.fixture
+def client() -> TestClient:
+    return TestClient(app)
+
+
+def _approved_decision():
+    return SimpleNamespace(passed=True, rail=None, reason=None, content=None)
+
+
+def _blocked_decision():
+    return SimpleNamespace(
+        passed=False,
+        rail="self check input",
+        reason="off-topic",
+        content="stopord fra decision",
+    )
+
+
+@pytest.fixture
+def no_guardrails(monkeypatch):
+    """Guardrails OFF is the shipped default — the pipeline must skip cleanly."""
+    monkeypatch.setattr(raw_module, "get_guardrails_service", lambda: None)
+
+
+@pytest.fixture
+def wired(monkeypatch, no_guardrails):
+    """An offline answered raw turn. Captures the upstream call for assertions."""
+    seen: dict[str, object] = {}
+
+    async def fake_call(url, body, headers, models, *, timeout=None):
+        seen["url"] = url
+        seen["body"] = body
+        seen["headers"] = headers
+        seen["models"] = models
+        return 200, {
+            "choices": [
+                {"message": {"role": "assistant", "content": "Et almindeligt svar uden kilder."}}
+            ],
+            "usage": {"prompt_tokens": 12, "completion_tokens": 9},
+        }
+
+    monkeypatch.setattr(raw_module, "call_with_fallback", fake_call)
+    return seen
+
+
+def _ask(client, **extra):
+    return client.post(
+        "/v1/chat/completions",
+        json={
+            "model": RAW,
+            "messages": [{"role": "user", "content": "Hej! Hvem er du?"}],
+            **extra,
+        },
+    )
+
+
+# --- the happy path ------------------------------------------------------
+
+
+def test_raw_model_answers_passthrough(client, wired):
+    resp = _ask(client)
+    assert resp.status_code == 200
+    completion = resp.json()
+    assert completion["model"] == RAW
+    content = completion["choices"][0]["message"]["content"]
+    assert content == "Et almindeligt svar uden kilder."
+    # No RAG artifacts ride along on a raw answer.
+    assert "Kilder" not in content
+    assert "saga_eval" not in completion
+
+
+def test_raw_model_calls_the_configured_upstream(client, wired):
+    _ask(client)
+    model = get_registry().raw_model(RAW)
+    assert wired["url"] == f"{settings.openrouter_base_url}/chat/completions"
+    # EXACTLY the one configured upstream model — no cross-model fallback.
+    assert wired["models"] == [model.upstream.model]
+    assert wired["headers"]["Authorization"] == f"Bearer {settings.openrouter_api_key}"
+
+
+def test_client_system_message_passes_through_verbatim(client, wired):
+    system = "Du er en kortfattet assistent. Svar på dansk."
+    resp = _ask(client, messages=[
+        {"role": "system", "content": system},
+        {"role": "user", "content": "Hej!"},
+    ])
+    assert resp.status_code == 200
+    sent = wired["body"]["messages"]
+    # The client's own prompt IS the prompt: no preamble, no sandwich, no
+    # reminder is added anywhere.
+    assert [m["role"] for m in sent] == ["system", "user"]
+    assert sent[0]["content"] == system
+
+
+def test_streaming_raw_answer_reemitted_as_single_sse(client, monkeypatch, wired):
+    resp = client.post(
+        "/v1/chat/completions",
+        json={"model": RAW, "stream": True,
+              "messages": [{"role": "user", "content": "Hej!"}]},
+    )
+    assert resp.status_code == 200
+    assert resp.headers["content-type"].startswith("text/event-stream")
+    # Upstream is called non-streaming; the finished answer is re-streamed.
+    assert wired["body"]["stream"] is False
+    assert "Et almindeligt svar uden kilder." in resp.text
+    assert "[DONE]" in resp.text
+
+
+def test_raw_answered_turn_counts_outcome_and_tokens(client, wired):
+    before = _requests_total("answered")
+    prompt_before = REGISTRY.get_sample_value(
+        "saga_llm_tokens_total", {"bot": RAW, "kind": "prompt"}
+    )
+    completion_before = REGISTRY.get_sample_value(
+        "saga_llm_tokens_total", {"bot": RAW, "kind": "completion"}
+    )
+    resp = _ask(client)
+    assert resp.status_code == 200
+    assert _requests_total("answered") == before + 1
+    # Token accounting from the upstream usage object flows to the same
+    # per-model metric series a bot turn uses.
+    assert REGISTRY.get_sample_value(
+        "saga_llm_tokens_total", {"bot": RAW, "kind": "prompt"}
+    ) == (prompt_before or 0.0) + 12
+    assert REGISTRY.get_sample_value(
+        "saga_llm_tokens_total", {"bot": RAW, "kind": "completion"}
+    ) == (completion_before or 0.0) + 9
+
+
+# --- the boundary behaves like a bot turn ----------------------------------
+
+
+def test_c5_tools_never_reach_the_upstream(client, wired):
+    resp = _ask(client, tools=[{"type": "function", "function": {"name": "wmg"}}],
+                tool_choice="auto")
+    assert resp.status_code == 200
+    body = wired["body"]
+    assert "tools" not in body and "tool_choice" in body
+    assert body["tool_choice"] == "none"
+
+
+def test_main_call_cap_and_smaller_client_cap(client, monkeypatch, wired):
+    monkeypatch.setattr(settings, "main_max_output_tokens", 8192)
+    assert _ask(client).status_code == 200
+    assert wired["body"]["max_tokens"] == 8192
+    assert _ask(client, max_tokens=500).status_code == 200
+    assert wired["body"]["max_tokens"] == 500
+    assert _ask(client, max_completion_tokens=3000).status_code == 200
+    assert wired["body"]["max_tokens"] == 3000
+    assert "max_completion_tokens" not in wired["body"]
+
+
+def test_unknown_model_is_404(client):
+    resp = client.post(
+        "/v1/chat/completions",
+        json={"model": "nothing-here", "messages": [{"role": "user", "content": "hej"}]},
+    )
+    assert resp.status_code == 404
+
+
+def test_eval_meta_never_attaches_to_raw_turns(client, monkeypatch, wired):
+    # The #18 eval payload is a RAG-faithfulness gate (real retrieved chunk
+    # texts). A raw turn has no corpus, so it must stay byte-identical even
+    # with the env AND header gates both on.
+    monkeypatch.setattr(settings, "eval_mode", True)
+    resp = client.post(
+        "/v1/chat/completions",
+        json={"model": RAW, "messages": [{"role": "user", "content": "Hej!"}]},
+        headers={"X-Saga-Eval": "1"},
+    )
+    assert resp.status_code == 200
+    assert "saga_eval" not in resp.json()
+
+
+@pytest.fixture
+def audit_lines():
+    """Capture JSON lines from the audit logger (caplog can't — propagate off)."""
+    captured: list[str] = []
+
+    class _Capture(logging.Handler):
+        def emit(self, record):
+            captured.append(record.getMessage())
+
+    handler = _Capture(level=logging.INFO)
+    audit_module._audit_logger.addHandler(handler)
+    try:
+        yield captured
+    finally:
+        audit_module._audit_logger.removeHandler(handler)
+
+
+def test_raw_turn_writes_one_audit_row_per_turn(client, monkeypatch, wired, audit_lines):
+    monkeypatch.setattr(settings, "audit_enabled", True)
+    monkeypatch.setattr(settings, "audit_log", True)
+    monkeypatch.setattr(settings, "audit_db", False)  # log sink only
+    # Two turns, two rows — a raw-model turn is audited like a bot turn.
+    assert _ask(client).status_code == 200
+    assert _ask(client).status_code == 200
+    rows = [json.loads(line) for line in audit_lines]
+    assert len(rows) == 2
+    row = rows[-1]
+    assert row["outcome"] == "answered"
+    assert row["bot"] == RAW
+    # The audited question: redacted by Presidio when installed, omitted (NULL)
+    # when not — raw CPR-style question text must never persist either way.
+    assert row.get("question") is None or "Hej" in row["question"]
+
+
+# --- greedy/failure paths --------------------------------------------------
+
+
+def test_upstream_error_passes_status_through(client, monkeypatch, no_guardrails):
+    async def failing_call(url, body, headers, models, *, timeout=None):
+        return 429, {"error": {"message": "rate limited", "code": 429}}
+
+    monkeypatch.setattr(raw_module, "call_with_fallback", failing_call)
+    before = _requests_total("error")
+    resp = _ask(client)
+    assert resp.status_code == 429
+    assert resp.json()["error"]["code"] == 429
+    assert _requests_total("error") == before + 1
+
+
+def test_guardrail_input_block_serves_refusal(client, monkeypatch, wired):
+    class StubGuardrails:
+        async def check_input(self, profile, messages):
+            return _blocked_decision()
+
+        async def check_output(self, profile, messages, answer):
+            raise AssertionError("output check must not run on a blocked input")
+
+    monkeypatch.setattr(raw_module, "get_guardrails_service", lambda: StubGuardrails())
+    before = _requests_total("guardrail_block")
+    resp = _ask(client)
+    assert resp.status_code == 200
+    content = resp.json()["choices"][0]["message"]["content"]
+    # The rail's canned refusal is served — never the model's answer. Not the
+    # decision content either.
+    assert "stopord" not in content
+    assert content  # non-empty refusal
+    assert _requests_total("guardrail_block") == before + 1
+    # And the upstream LLM was never contacted for a blocked turn.
+    assert "url" not in wired
+
+
+def test_guardrail_output_block_replaces_answer(client, monkeypatch, wired):
+    class StubGuardrails:
+        async def check_input(self, profile, messages):
+            return _approved_decision()
+
+        async def check_output(self, profile, messages, answer):
+            return _blocked_decision()
+
+    monkeypatch.setattr(raw_module, "get_guardrails_service", lambda: StubGuardrails())
+    resp = _ask(client)
+    assert resp.status_code == 200
+    content = resp.json()["choices"][0]["message"]["content"]
+    assert "Et almindeligt svar" not in content
+    assert "stopord" not in content
+
+
+def test_guardrails_unavailable_fails_closed_with_503(client, monkeypatch, wired):
+    class BrokenGuardrails:
+        async def check_input(self, profile, messages):
+            raise raw_module.GuardrailsUnavailable("saga-aux is down")
+
+    monkeypatch.setattr(raw_module, "get_guardrails_service", lambda: BrokenGuardrails())
+
+    class _FailClosed:
+        enabled = fail_closed = True
+
+    monkeypatch.setattr(raw_module, "guardrails_settings", _FailClosed(), raising=False)
+    resp = _ask(client)
+    assert resp.status_code == 503
+    assert "url" not in wired  # nothing upstream was called
+
+
+def test_pii_output_redaction_scrubs_raw_answer(client, monkeypatch, wired):
+    def pii_redact(text, entities=None):  # sync, like the real Presidio wrapper
+        return SimpleNamespace(
+            text=text.replace("010190-1234", "<CPR>"),
+            entities=[("DK_CPR", 1)],
+            changed=True,
+        )
+
+    monkeypatch.setattr(raw_module, "pii_redact", pii_redact)
+    monkeypatch.setattr(raw_module, "redaction_available", lambda: True)
+    monkeypatch.setattr(
+        raw_module, "pii_settings",
+        SimpleNamespace(enabled=True, stages={"output"}, mode="redact"),
+        raising=False,
+    )
+
+    async def leaky_call(url, body, headers, models, *, timeout=None):
+        return 200, {
+            "choices": [{"message": {"role": "assistant", "content": "Dit CPR er 010190-1234."}}]
+        }
+
+    monkeypatch.setattr(raw_module, "call_with_fallback", leaky_call)
+    resp = _ask(client)
+    assert resp.status_code == 200
+    content = resp.json()["choices"][0]["message"]["content"]
+    assert "010190-1234" not in content
+    assert "<CPR>" in content
+
+
+# --- access control (#5) on raw models --------------------------------------
+
+
+def _restrict_real_raw_model(**access_kwargs):
+    real = get_registry()
+    base = real.raw_model(RAW)
+    return base.model_copy(update={"access": BotAccess(**access_kwargs)})
+
+
+def test_models_endpoint_lists_raw_models(client):
+    resp = client.get("/v1/models")
+    assert resp.status_code == 200
+    entries = {m["id"]: m for m in resp.json()["data"]}
+    assert RAW in entries
+    # Descriptions flow through so API clients can tell bots from raw models.
+    assert "kildehenvisninger" in entries[RAW]["description"]
+
+
+def test_chat_denies_restricted_raw_model_wrong_identity(client, monkeypatch, wired):
+    restricted = _restrict_real_raw_model(allowed_email_domains=["factus.dk"])
+
+    class ShimRegistry:
+        def resolve_model(self, model_id):
+            return restricted
+
+    # The chat route resolves through its OWN module import of get_registry.
+    from saga.gateway.routes import chat as chat_module
+    monkeypatch.setattr(chat_module, "get_registry", lambda: ShimRegistry())
+
+    before = _requests_total("access_denied")
+    resp = client.post(
+        "/v1/chat/completions",
+        json={"model": RAW, "messages": [{"role": "user", "content": "hej"}]},
+        headers={"X-Forwarded-Email": "udefra@andenstyrelse.dk"},
+    )
+    assert resp.status_code == 403
+    assert resp.json()["error"]["code"] == "access_denied"
+    assert _requests_total("access_denied") == before + 1
+    # Never reached the upstream.
+    assert "url" not in wired
diff --git a/tests/unit/test_gateway_verified_access.py b/tests/unit/test_gateway_verified_access.py
index 413ef55..4a6b874 100644
--- a/tests/unit/test_gateway_verified_access.py
+++ b/tests/unit/test_gateway_verified_access.py
@@ -104,9 +104,15 @@ def _shim_registry(monkeypatch, restricted):
         def bot(self, bot_id):
             return bots[bot_id]
 
+        def resolve_model(self, model_id):
+            return bots[model_id]
+
         def bots(self):
             return list(bots.values())
 
+        def raw_models(self):
+            return real.raw_models()
+
         def embedding_for_collection(self, collection):
             return real.embedding_for_collection(collection)
 
```
