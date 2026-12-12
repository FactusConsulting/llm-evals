# Task S206 (saga, refactor + migration)
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the saga repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

User request:
spin up subagents to fix … The embedding_1024 column, which is empty but still named in code.

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
Code no longer names the empty embedding_1024 column (ingest, gateway, retrieval, tests) and a new migration drops the unused vector column(s); unit tests incl. migration tests pass. Grade only the column part.

Note: The accepted diff also deletes a repo-default `config/` directory because of a later, separate request; ignore that part.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| pytest-unit | PASS (3347 passed 24 skipped) | PASS (3348 passed 24 skipped) | PASS (3349 passed 24 skipped) | PASS (3347 passed 24 skipped) |
| rg-embedding_1024-py | n/a (23 matching files) | n/a (8 matching files) | n/a (8 matching files) | n/a (6 matching files) |

Details:
- A, rg-embedding_1024-py: src/saga/config/models.py, tests/unit/test_gateway_retrieval.py, tests/unit/test_migrations.py, tests/unit/test_embedding_reduction.py, tests/unit/test_config.py, tests/unit/test_ingest_store.py, tests/integration/test_query_instruction_db.py, tests/integration/test_ingest_quality.py
- B, rg-embedding_1024-py: tests/unit/test_gateway_retrieval.py, tests/unit/test_migrations.py, tests/unit/test_sparse_mode.py, tests/unit/test_embedding_reduction.py, tests/unit/test_ingest_store.py, tests/integration/test_wide_vector_columns_db.py

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/.env.example b/.env.example
index f39dc02..ed16c2d 100644
--- a/.env.example
+++ b/.env.example
@@ -20,7 +20,7 @@ VLLM_BASE_URL=http://localhost:8000/v1
 VLLM_MODEL=mistralai/Mistral-Small-3.2-24B-Instruct-2506
 
 # Nøgle til openai-backend embedding-descriptors (`api_key_env` i
-# config/embeddings.yaml). Tom for lokal bge-m3.
+# deploy/k8s/config/embeddings.yaml). Tom hvis endpointet ikke kræver nøgle.
 SAGA_EMBEDDING_API_KEY=
 
 # --- Wire-API ---
diff --git a/.github/workflows/build-images.yml b/.github/workflows/build-images.yml
index c635d93..3fe8328 100644
--- a/.github/workflows/build-images.yml
+++ b/.github/workflows/build-images.yml
@@ -16,7 +16,6 @@ on:
       - "docker/**"
       - "pyproject.toml"
       - "uv.lock"
-      - "config/**"
       - "prompts/**"
       - "guardrails/**"
       # Theme/branding changes: trigger so branding-drift runs (build is gated
@@ -32,7 +31,6 @@ on:
       - "docker/**"
       - "pyproject.toml"
       - "uv.lock"
-      - "config/**"
       - "prompts/**"
       - "guardrails/**"
       - "frontend/librechat/theme/**"
@@ -103,7 +101,6 @@ jobs:
               - 'docker/**'
               - 'pyproject.toml'
               - 'uv.lock'
-              - 'config/**'
               - 'prompts/**'
               - 'guardrails/**'
               - '.github/workflows/build-images.yml'
diff --git a/.github/workflows/ci.yml b/.github/workflows/ci.yml
index 7c87dae..ae3f1c7 100644
--- a/.github/workflows/ci.yml
+++ b/.github/workflows/ci.yml
@@ -127,16 +127,6 @@ jobs:
       - name: Check docs for drift
         run: python scripts/check_docs.py
 
-      - name: Load + cross-validate config/ registry
-        run: |
-          python -c "
-          from pathlib import Path
-          from saga.config import ConfigRegistry
-          r = ConfigRegistry.load(Path('config'))
-          assert {b.id for b in r.bots()}
-          print('config OK', [b.id for b in r.bots()])
-          "
-
       - name: Load + cross-validate deploy/k8s/config registry
         run: |
           python -c "
diff --git a/.github/workflows/eval-gate.yml b/.github/workflows/eval-gate.yml
index c411125..33fc3d4 100644
--- a/.github/workflows/eval-gate.yml
+++ b/.github/workflows/eval-gate.yml
@@ -59,7 +59,6 @@ on:
   push:
     branches: [main]
     paths: &quality-paths
-      - "config/**"
       - "deploy/k8s/config/**"
       - "prompts/**"
       - "guardrails/**"
diff --git a/.github/workflows/promote-images.yml b/.github/workflows/promote-images.yml
index 2d874ca..5c961d2 100644
--- a/.github/workflows/promote-images.yml
+++ b/.github/workflows/promote-images.yml
@@ -121,7 +121,7 @@ jobs:
       # GUARD 1: only promote to a sha whose images were ACTUALLY built + pushed.
       # build-images SKIPS the `build` matrix job for branding/config/test/
       # docs-only commits (its paths-filter watches src/docker/pyproject/
-      # uv.lock/config/prompts/guardrails only), yet the run still finishes 'success',
+      # uv.lock/prompts/guardrails only), yet the run still finishes 'success',
       # firing this workflow_run. Without this guard the manifests would be
       # bumped to sha-<commit> for an image that was never pushed.
       # Ask the triggering run how many `build (...)` matrix legs succeeded;
diff --git a/README.md b/README.md
index 9ab6ae3..8071094 100644
--- a/README.md
+++ b/README.md
@@ -16,11 +16,13 @@ sektor. Den kan to ting samtidig:
    digital suverænitet). Kilder og attribution:
    [`seed/ai-regler/README.md`](seed/ai-regler/README.md).
 2. **Korpus-agnostisk skabelon.** Stakken er drevet af YAML-config
-   (`config/`), ikke hardkodet forretningslogik. Et nyt korpus kobles på med
+   (`deploy/k8s/config/`), ikke hardkodet forretningslogik. Et nyt korpus kobles på med
    config + prompts + ingestion — se [Sådan tilføjer du en bot](#sådan-tilføjer-du-en-bot).
 
 Ingest og retrieval bruger altid samme pgvector-kolonne: den er bestemt af én
-embedding-descriptor (`config/embeddings.yaml`), som begge slår op i.
+embedding-descriptor (`deploy/k8s/config/embeddings.yaml`), som begge slår op i.
+Den eneste vektorkolonne er `embedding_2560` (migration 0006 fjernede 1024/2048/3072);
+en ny embedding-bredde kræver en migration med kolonnen plus en post i `ALLOWED_VECTOR_COLUMNS`.
 
 ## Stak
 
@@ -30,7 +32,7 @@ embedding-descriptor (`config/embeddings.yaml`), som begge slår op i.
 | RAG Gateway | FastAPI, OpenAI-kompatibel, hybrid retrieval + reranker, OWASP-hærdet |
 | Database | Postgres + pgvector + tsvector (skema `saga`) |
 | Inferens | Svar: OpenAI-kompatible llama.cpp-værter; rå bots: OpenRouter |
-| Embeddings / reranker | Remote llama.cpp (`qwen3-embed-4b`, `qwen3-reranker`) i k8s; lokalt `BAAI/bge-m3` + `BAAI/bge-reranker-v2-m3` |
+| Embeddings / reranker | Remote llama.cpp (`qwen3-embed-4b`, `qwen3-reranker`), også lokalt; lokal reranker-default `BAAI/bge-reranker-v2-m3` |
 | Guardrails | NeMo Guardrails + Presidio (DK CPR/CVR/telefon) — se [`docs/guardrails.md`](docs/guardrails.md) |
 | Audit + metrics | Audit-spor pr. chat-tur og Prometheus-metrics — se [`docs/observability.md`](docs/observability.md) |
 | Drift | Kubernetes via Flux ([`deploy/k8s/`](deploy/k8s/README.md)) |
@@ -41,8 +43,8 @@ Arkitektur: [`docs/architecture.md`](docs/architecture.md). Konfigurations-vars:
 ## Repo-layout
 
 ```
-config/     Deklarativ YAML: embeddings.yaml, collections.yaml, bots/*.yaml
-deploy/k8s/ Kubernetes-manifester (Flux-artefakt), secrets, branding
+deploy/k8s/ Kubernetes-manifester (Flux-artefakt), secrets, branding; config/ er den
+            eneste config (embeddings.yaml, collections.yaml, scopes.yaml, bots/*.yaml)
 docker/     Dockerfiles for gateway og ingest
 docs/       Arkitektur, deployment, kontrakter, guardrails, security, observability
 frontend/   Saga-tema til LibreChat
@@ -66,8 +68,9 @@ docker exec saga-pg sh -c 'until pg_isready -q -U saga; do sleep 1; done; psql -
   -c "CREATE EXTENSION IF NOT EXISTS vector; CREATE EXTENSION IF NOT EXISTS pg_trgm; CREATE EXTENSION IF NOT EXISTS unaccent;"'
 uv sync --all-extras --group dev
 export DATABASE_URL=postgresql://saga:saga@localhost:5432/saga
+export SAGA_QUALITY_ROOT=/sti/til/quality   # kvalitetskontrakter (<root>/ai-regler-4b/quality.json)
 export OPENROUTER_API_KEY=sk-or-...   # default-backend er OpenRouter
-./scripts/seed.sh                      # init-db + indeksér ai-regler
+./scripts/seed.sh                      # init-db + indeksér ai-regler-4b
 uv run uvicorn saga.gateway.app:app --port 8000
 ```
 
@@ -78,8 +81,10 @@ curl -s localhost:8000/v1/chat/completions -H 'content-type: application/json' \
 
 `seed.sh` henter kilderne i `seed/ai-regler/` og er idempotent: `saga-ingest`
 hasher indholdet pr. dokument og springer uændrede over. `./scripts/refresh.sh`
-genindekserer uden `init-db`. Embeddings og reranker kører lokalt som
-default; øvrige env-vars: [`.env.example`](.env.example).
+genindekserer uden `init-db`. Uden `SAGA_CONFIG_DIR` læses `deploy/k8s/config/`, så
+lokalt bruges samme embedder som i produktion (`qwen3-embed-4b-d2560` på
+`ai3.lwa.dk:8012`; `SAGA_EMBEDDING_API_KEY` kun hvis endpointet kræver en nøgle).
+Rerankeren kører lokalt som default; øvrige env-vars: [`.env.example`](.env.example).
 
 ## Deploy
 
@@ -96,13 +101,13 @@ En bot er en YAML-fil, en prompt-template og et indekseret korpus. Eksempel:
 **1. Collection** (genbrug en eksisterende embedding-descriptor):
 
 ```yaml
-# config/collections.yaml
+# deploy/k8s/config/collections.yaml
 it-support:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: Interne IT-supportartikler og vejledninger.
 ```
 
-**2. Bot-config** (`config/bots/intern-it-support.yaml`):
+**2. Bot-config** (`deploy/k8s/config/bots/intern-it-support.yaml`):
 
 ```yaml
 id: intern-it-support
@@ -125,7 +130,7 @@ retrieval:
 ```
 
 Fuldt skema, `access:`-blokken og de øvrige feature-flags:
-`config/bots/ai-regelvejleder.yaml` og [`docs/architecture.md`](docs/architecture.md#adgangsstyring-pr-bot-access).
+`deploy/k8s/config/bots/ai-regelvejleder.yaml` og [`docs/architecture.md`](docs/architecture.md#adgangsstyring-pr-bot-access).
 
 **3. Prompt-template** (`prompts/intern-it-support.da.md`) — genbrug den delte
 sikkerheds-scaffolding:
@@ -159,7 +164,7 @@ uv run saga-ingest run --source files --collection it-support --path /sti/til/it
 Kvalitetspakken skal være frosset på forhånd; se [chunkkvalitetsgaten](tests/README.md#chunkkvalitet-efter-hver-embedding).
 
 **5. Gør boten tilgængelig i k8s.** Bot-YAML'en for deployet ligger i
-`deploy/k8s/config/bots/` (ikke `config/bots/`):
+`deploy/k8s/config/bots/`:
 
 - tilføj filen under `saga-config-bots` i `deploy/k8s/kustomization.yaml` og
   giv den sit eget `subPath`-mount i `deploy/k8s/gateway.yaml` — et nested
diff --git a/config/bots/.gitkeep b/config/bots/.gitkeep
deleted file mode 100644
index e69de29..0000000
diff --git a/config/bots/ai-regelvejleder.yaml b/config/bots/ai-regelvejleder.yaml
deleted file mode 100644
index 0e305cc..0000000
--- a/config/bots/ai-regelvejleder.yaml
+++ /dev/null
@@ -1,28 +0,0 @@
-id: ai-regelvejleder
-name: AI-regelvejleder
-description: >
-  Svarer på spørgsmål om reglerne for at bruge kunstig intelligens i
-  danske private virksomheder og offentlige myndigheder — EU's AI-forordning
-  (inkl. 2026-ændringerne), GDPR, databeskyttelsesloven, NIS2, reglerne for
-  cloud, hosting og datacentre (herunder EU's CADA-forslag) og de danske vejledninger.
-collection: ai-regler
-prompt: prompts/ai-regelvejleder.da.md
-guardrails:
-  profile: citizen-facing
-features:
-  drafting: false
-  # Proactive advisor, citizen-facing variant: offers to draft / asks for
-  # case details with a STRONGER "dette er ikke juridisk rådgivning — søg en
-  # kvalificeret juridisk vurdering" frame (the prompt renders citizen=True).
-  # No internal drafting persona (drafting stays false) — the flags are distinct.
-  advisory_drafting: true
-  vision: true
-  no_results_hard_refusal: true
-  citation_enforcement: true
-  # Machine-readable retrieved evidence for the optional AI Regelkompas backend.
-  show_evidence: true
-  query_rewrite: true
-  multi_query: true
-retrieval:
-  top_k: 6
-  use_reranker: true
diff --git a/config/bots/intern-ai-raadgiver.yaml b/config/bots/intern-ai-raadgiver.yaml
deleted file mode 100644
index 5a3a67d..0000000
--- a/config/bots/intern-ai-raadgiver.yaml
+++ /dev/null
@@ -1,24 +0,0 @@
-id: intern-ai-raadgiver
-name: Intern AI-rådgiver
-description: >
-  Intern rådgiver for sagsbehandlere: vurderer om en påtænkt AI-anvendelse er
-  lovlig — herunder valg af cloud, hosting og datacenter — og udarbejder udkast
-  til compliance-notat og DPIA-skitse med kildehenvisninger.
-collection: ai-regler
-prompt: prompts/intern-ai-raadgiver.da.md
-guardrails:
-  profile: internal
-features:
-  drafting: true
-  # Proactive advisor: after the grounded answer, draft the legal/compliance
-  # assessment ("Udkast til juridisk vurdering (AI-genereret — skal kvalitetssikres)")
-  # when the case facts suffice, else ask 3-6 focused clarifying questions then draft.
-  advisory_drafting: true
-  vision: false
-  no_results_hard_refusal: false
-  citation_enforcement: true
-  query_rewrite: true
-  multi_query: true
-retrieval:
-  top_k: 8
-  use_reranker: true
diff --git a/config/collections.yaml b/config/collections.yaml
deleted file mode 100644
index e26872a..0000000
--- a/config/collections.yaml
+++ /dev/null
@@ -1,22 +0,0 @@
-# Collections. Each key is the collection name; `embedding` references a
-# descriptor from embeddings.yaml. A collection binds to exactly one
-# embedding descriptor — that binding is the single source of truth for
-# the vector column used by both ingest and retrieval.
-ai-regler:
-  embedding: bge-m3
-  description: AI-regler for den danske offentlige sektor.
-  # E1: never search a text another entry replaces (seed/ai-regler/sources.yaml) or an expired one;
-  # proposals stay searchable (the bots answer about them, labelled as proposals).
-  validity_filter: current
-
-# Mixture-of-RAG-experts pilot (POST /v1/applicability/experts): one collection per expert. Sources and
-# metadata: seed/experts/<expert>/sources.yaml; ingest with `saga-ingest run --metadata-file`.
-expert-retshaandhaevelse:
-  embedding: bge-m3
-  description: Ekspert - retshåndhævelse og justits (retshåndhævelsesloven, retsplejeloven, straffuldbyrdelsesloven, LED, GDPR, forvaltningsloven/offentlighedsloven).
-expert-infrastruktur:
-  embedding: bge-m3
-  description: Ekspert - infrastruktur, tele og cyber (NIS 2, teleloven, energi, CER, DORA, ePrivacy, åbent internet).
-expert-produkter:
-  embedding: bge-m3
-  description: Ekspert - produkter og sikkerhed (CRA, MDR/IVDR, maskinforordningen, droner, legetøj, RED, PLD, AI-forordningen bilag I).
diff --git a/config/embeddings.yaml b/config/embeddings.yaml
deleted file mode 100644
index 835fef5..0000000
--- a/config/embeddings.yaml
+++ /dev/null
@@ -1,19 +0,0 @@
-# Embedding descriptors. Each key is the descriptor name referenced by
-# collections.yaml. A descriptor is the single source of truth for the
-# pgvector column a collection is stored in — both ingest and retrieval
-# resolve their vector column through this layer, so they can never drift
-# apart.
-bge-m3:
-  model: BAAI/bge-m3
-  backend: local            # sentence-transformers in-process
-  dimension: 1024
-  column: embedding_1024
-  normalize: true
-jina-v5-small:
-  model: jinaai/jina-embeddings-v5-text-small
-  backend: openai           # OpenAI-compatible remote endpoint (vLLM)
-  endpoint: http://vllm-embeddings:8000/v1
-  api_key_env: SAGA_EMBEDDING_API_KEY
-  dimension: 3072
-  column: embedding_3072
-  normalize: true
diff --git a/config/scopes.yaml b/config/scopes.yaml
deleted file mode 100644
index a796a6b..0000000
--- a/config/scopes.yaml
+++ /dev/null
@@ -1,111 +0,0 @@
-# Source scopes: a deterministic view over one collection. Retrieval in a scope reads only the documents whose
-# source_uri is exactly one of `sources`, under `validity_filter` instead of the collection's own (scope
-# enforcement, not a legal rule). `framework` (core | screening) is the scope class a rule citing the source gets.
-#
-# regelkompas: the scoped mode of POST /v1/applicability (scope: "regelkompas") and /v1/answer `locate` (a locator
-# naming `regelkompas`, SAGA_ANSWER_LOCATE_COLLECTIONS). The source list is the Regelkompas
-# list, seed/regelkompas/sources.yaml (uri + metadata.framework; tests/unit/test_applicability_source_scope.py keeps
-# them equal); see docs/regelkompas-collection.md.
-regelkompas:
-  collection: ai-regler
-  description: Regelkompas - kun kerne- og screeningkilder (AI-forordningen, GDPR, NIS 2/OT; forvaltningslov, offentlighedslov, DORA, MDR, CRA)
-  # E1: the basis of assessments - never search a replaced, expired or draft text.
-  validity_filter: current_adopted
-  sources:
-    - {uri: https://www.retsinformation.dk/eli/lta/2025/467, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32024R1689, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/02024R1689-20260727, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32025R0454, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32026D2274, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32026R1744, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32026R1755, framework: core}
-    - {uri: https://digst.dk/media/03kdcicv/hovedvejledning-om-de-forbudte-former-for-ai-praksis-efter-ai-forordningens-artikel-5.pdf, framework: core}
-    - {uri: https://digst.dk/media/10ncwpzv/vejledning-om-forbud-mod-ai-der-udleder-foelelser-paa-arbejdspladser-og-uddannelsesinstitutioner.pdf, framework: core}
-    - {uri: https://digst.dk/media/3o3fghmv/vejledning-om-forbud-mod-ai-der-anvender-skadelige-manipulerende-teknikker.pdf, framework: core}
-    - {uri: https://digst.dk/media/hqtdcucw/vejledning-om-forbud-mod-ai-der-foretager-en-ikkemaalrettet-indsamling-af-ansigtsbilleder.pdf, framework: core}
-    - {uri: https://digst.dk/media/lnphp20y/vejledning-om-forbud-mod-ai-der-udnytter-saerlige-saarbarheder.pdf, framework: core}
-    - {uri: https://digst.dk/media/toulvcpn/vejledning-om-forbud-mod-ai-der-foretager-social-bedoemmelse.pdf, framework: core}
-    - {uri: https://digst.dk/media/zo3davee/ai-faerdigheder-vejledning-feb.pdf, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/ai-omnibus/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/eu-s-rolle-i-implementeringen/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/faq-om-ai-forordningen/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/kommissionens-qa-om-ai-forordningen/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/reglerne-i-ai-forordningen/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/reglerne-i-ai-forordningen/ai-faerdigheder/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/reglerne-i-ai-forordningen/ai-modeller-til-almen-brug/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/reglerne-i-ai-forordningen/definitionen-af-et-ai-system/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/reglerne-i-ai-forordningen/forbudte-former-for-ai-praksis/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/reglerne-i-ai-forordningen/gennemsigtighedsforpligtelser-for-visse-ai-systemer/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/reglerne-i-ai-forordningen/hoejrisiko-ai-systemer/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/regulatorisk-sandkasse-for-ai/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/standarder/, framework: core}
-    - {uri: https://digst.dk/tilsyn/ai-forordningen/tilsyn-med-ai-forordningen/, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/118115#/gpai-code-of-practice-copyright-chapter-en.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/118119#/gpai-code-of-practice-safety-security-chapter-en.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/118120#/gpai-code-of-practice-transparency-chapter-en.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/118622#/eu-kommissionens-retningslinjer-om-definition-af-ai-system-da.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/118663#/eu-kommissionens-retningslinjer-om-forbudte-ai-praksisser-da.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/119624#/draft-guidance-serious-incident-reporting-article-73-en.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/126312#/skabelon-for-offentligt-resume-af-traeningsindhold-gpai-da.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/127090#/eu-kommissionens-retningslinjer-om-gpai-forpligtelser-da.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/128559#/draft-guidelines-high-risk-classification-part1-general-en.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/128560#/draft-guidelines-high-risk-classification-part2-annex-i-en.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/128561#/draft-guidelines-high-risk-classification-part3-annex-iii-en.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/129555#/code-of-practice-transparency-ai-generated-content-en.pdf, framework: core}
-    - {uri: https://ec.europa.eu/newsroom/dae/redirection/document/131215#/guidelines-transparency-obligations-article-50-en.pdf, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2019/1509, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2024/289, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32016R0679, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/02016R0679-20160504, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32023D1795, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/52024DC0451, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/62021CJ0634, framework: core}
-    - {uri: https://datatilsynet.dk/Media/2/6/Konsekvensanalyse.pdf, framework: core}
-    - {uri: https://www.datatilsynet.dk/Media/4/1/Datatilsynets%20liste%20over%20behandlinger%20der%20altid%20er%20underlagt%20kravet%20om%20en%20konsekvensanalyse%20%282%29.pdf, framework: core}
-    - {uri: https://www.datatilsynet.dk/Media/637710957381234368/Datatilsynet_Vejledning%20om%20tilsyn%20med%20databehandlere_oktober-2021.pdf, framework: core}
-    - {uri: https://www.datatilsynet.dk/Media/637824109172292652/Vejledning%20om%20cloud.pdf, framework: core}
-    - {uri: https://www.datatilsynet.dk/Media/638321078593916218/Brug%20af%20kunstig%20intelligens%20i%20den%20offentlige%20sektor_%20kortl%C3%A6gning.pdf, framework: core}
-    - {uri: https://www.datatilsynet.dk/Media/638321084132236143/Offentlige%20myndigheders%20brug%20af%20kunstig%20intelligens%20-%20Inden%20I%20g%C3%A5r%20i%20gang.pdf, framework: core}
-    - {uri: https://www.datatilsynet.dk/Media/638478180234447566/Vejledning%20om%20overf%C3%B8rsel%20til%20tredjelande.pdf, framework: core}
-    - {uri: https://www.datatilsynet.dk/Media/638966436151813258/Talt%20slutrapport.pdf, framework: core}
-    - {uri: https://www.datatilsynet.dk/Media/7/6/Dataansvarlige%20og%20databehandlere.pdf, framework: core}
-    - {uri: https://www.datatilsynet.dk/afgoerelser/afgoerelser/2025/sep/drift-af-ai-loesning-til-sagsbehandling-paa-su-omraadet, framework: core}
-    - {uri: https://www.datatilsynet.dk/media/7857/wp251rev01_da-profilering.pdf, framework: core}
-    - {uri: https://www.datatilsynet.dk/regler-og-vejledning/behandlingssikkerhed/konsekvensanalyse, framework: core}
-    - {uri: https://www.datatilsynet.dk/regler-og-vejledning/cloud, framework: core}
-    - {uri: https://www.datatilsynet.dk/regler-og-vejledning/grundlaeggende-begreber/rollefordeling-dataansvarlig-og-databehandler, framework: core}
-    - {uri: https://www.edpb.europa.eu/system/files/documents/2024-12/edpb_opinion_202428_ai-models_en.pdf, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2025/434, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2025/620, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32022L2555, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32024R2690, framework: core}
-    - {uri: https://samsik.dk/wp-content/uploads/2025/06/SAMSIK-vejledning-om-anvendelsesomradet-2025.pdf, framework: core}
-    - {uri: https://samsik.dk/wp-content/uploads/2025/06/SAMSIK-vejledning-om-handelsesunderretning-2025.pdf, framework: core}
-    - {uri: https://samsik.dk/wp-content/uploads/2025/06/SAMSIK-vejledning-om-ledelsens-rolle-og-opgaver-maj-2025.pdf, framework: core}
-    - {uri: https://samsik.dk/wp-content/uploads/2025/07/Vejledning-til-kommuner-om-NIS-2-loven.pdf, framework: core}
-    - {uri: https://samsik.dk/wp-content/uploads/2025/08/Vejledning-til-implementering-af-cybersikkerhedsforanstaltninger.pdf, framework: core}
-    - {uri: https://samsik.dk/wp-content/uploads/2025/10/Vejledning-cybersikkerhed-i-leverandorforhold_cfsc_digst-2022.pdf, framework: core}
-    - {uri: https://samsik.dk/wp-content/uploads/2025/10/vejledning-haandtering-af-industrikontrolsystemer-2020.pdf, framework: core}
-    - {uri: https://samsik.dk/wp-content/uploads/2026/10/61026_OFFENTLIGE-FORVALTNINGS-ENHEDER-UNDER-DEN-CENTRALE-FORVALTNING.pdf, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2025/258, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2025/260, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2025/435, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2025/621, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2025/622, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2025/433, framework: core}
-    - {uri: https://www.retsinformation.dk/eli/lta/2026/135, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32022L2557, framework: core}
-    - {uri: http://publications.europa.eu/resource/celex/32022R2554, framework: screening}
-    - {uri: https://www.retsinformation.dk/eli/lta/2023/682, framework: screening}
-    - {uri: http://publications.europa.eu/resource/celex/02017R0745-20261109, framework: screening}
-    - {uri: https://health.ec.europa.eu/system/files/2025-06/mdcg_2025-6_en.pdf, framework: screening}
-    - {uri: http://publications.europa.eu/resource/celex/32024R2847, framework: screening}
-    - {uri: http://publications.europa.eu/resource/celex/02024R2847-20241120, framework: screening}
-    - {uri: https://www.retsinformation.dk/eli/lta/2014/433, framework: screening}
-    - {uri: https://www.justitsministeriet.dk/wp-content/uploads/2020/09/forvaltit-FINAL-a.pdf, framework: screening}
-    - {uri: https://www.ombudsmanden.dk/Media/638960197138777669/2025-13%20Vurderingsstyrelsens%20automatiske%20robotl%C3%B8sning%20f%C3%B8rte%20til%20fejl.pdf, framework: screening}
-    - {uri: https://www.ombudsmanden.dk/find-viden/myndighedsguiden/generel-forvaltningsret/1-god-forvaltningsskik, framework: screening}
-    - {uri: https://www.ombudsmanden.dk/find-viden/myndighedsguiden/specifikke-sagsomraader/12-partsrettigheder-og-offentlige-it-systemer, framework: screening}
-    - {uri: https://www.ombudsmanden.dk/find-viden/myndighedsguiden/specifikke-sagsomraader/13-generelle-forvaltningsretlige-krav-til-offentlige-it-systemer, framework: screening}
-    - {uri: https://www.retsinformation.dk/eli/lta/2020/145, framework: screening}
-    - {uri: https://www.retsinformation.dk/eli/lta/2018/309, framework: screening}
diff --git a/deploy/k8s/README.md b/deploy/k8s/README.md
index cb9e885..4c39885 100644
--- a/deploy/k8s/README.md
+++ b/deploy/k8s/README.md
@@ -45,7 +45,7 @@ til at pruner de gamle med data. Patchene sætter `MONGO_URI`/`MEILI_HOST` til
 `-aiops`-værterne, fordi kustomize ikke omskriver strenge i env-værdier.
 
 Config: ConfigMap `librechat-config-aiops` (én config, inkl. rå bots) og
-`saga-branding`. Adgang til botterne styres i `config/bots/*.yaml`; den rå bot
+`saga-branding`. Adgang til botterne styres i `deploy/k8s/config/bots/*.yaml`; den rå bot
 `raw-gemma-4-26b` er begrænset til tre admin-emails. Admin i LibreChat gives via
 Keycloak-gruppen `librechat-admins` (`OPENID_ADMIN_ROLE*`); der er ingen required
 role — hele realmet må bruge Saga.
@@ -63,8 +63,8 @@ DNS (`saga.ai-ops.dk`, `chat.ai-ops.dk`) og pinnet saga-commit (`clusters/homek8
 
 ### Inferens og config
 
-Overstyrer repo-default via ConfigMap på `SAGA_CONFIG_DIR=/etc/saga/config`
-(`config/` her). Værdierne står i `gateway.yaml`; flux-home patcher de samme
+`config/` her er Sagas eneste config: ConfigMap på `SAGA_CONFIG_DIR=/etc/saga/config`
+og registrets default i en checkout. Værdierne står i `gateway.yaml`; flux-home patcher de samme
 endpoints.
 
 | Rolle | Værdi |
diff --git a/deploy/k8s/config/bots/intern-ai-raadgiver.yaml b/deploy/k8s/config/bots/intern-ai-raadgiver.yaml
index b338ee4..dbae69e 100644
--- a/deploy/k8s/config/bots/intern-ai-raadgiver.yaml
+++ b/deploy/k8s/config/bots/intern-ai-raadgiver.yaml
@@ -8,7 +8,7 @@ collection: ai-regler-4b
 prompt: prompts/intern-ai-raadgiver.da.md
 # Role-based access: the internal advisor is employees-only. Restricted to the
 # internal email domains on the LibreChat-forwarded identity; ai-regelvejleder
-# stays open. Repo-default config/bots/ stays open.
+# stays open.
 access:
   allowed_email_domains:
     - "factus.dk"
@@ -30,7 +30,7 @@ features:
   multi_query: false
   # Explainability: the internal advisor opts into the hidden
   # ```saga-evidence block so the LibreChat "Hvorfor dette svar?" panel can show
-  # WHY + the input passages. CLUSTER-only (repo-default config/bots/ stays off).
+  # WHY + the input passages.
   # It changes this bot's served answer payload.
   show_evidence: true
 # Retrieval rounds 2/2b (2026-11-24): the same reranker setting as ai-regelvejleder (measured there).
diff --git a/deploy/k8s/config/collections.yaml b/deploy/k8s/config/collections.yaml
index 7766ad5..938e029 100644
--- a/deploy/k8s/config/collections.yaml
+++ b/deploy/k8s/config/collections.yaml
@@ -1,6 +1,6 @@
-# Collections — Kubernetes overlay (mounted at SAGA_CONFIG_DIR).
+# Collections — Saga's only config (k8s ConfigMap at SAGA_CONFIG_DIR; registry default in a checkout).
 #
-# A collection binds to exactly one embedding descriptor from this overlay's embeddings.yaml — that binding is
+# A collection binds to exactly one embedding descriptor from embeddings.yaml — that binding is
 # the single source of truth for the vector column used by both ingest and retrieval.
 
 # The answer bots' collection since rollout step D (promoted 2026-11-23): the ai-regler sources
diff --git a/deploy/k8s/config/embeddings.yaml b/deploy/k8s/config/embeddings.yaml
index 6716a43..f36a693 100644
--- a/deploy/k8s/config/embeddings.yaml
+++ b/deploy/k8s/config/embeddings.yaml
@@ -1,8 +1,7 @@
-# Embedding descriptors — Kubernetes overlay (mounted at SAGA_CONFIG_DIR).
+# Embedding descriptors (mounted at SAGA_CONFIG_DIR; also the registry's default root in a checkout).
 #
-# This OVERRIDES the repo-default config/embeddings.yaml. The collections are embedded by
-# Qwen3-Embedding-4B on ai3 (OpenAI-compatible /v1, llama.cpp) instead of the repo default
-# in-process bge-m3 — so no GPU/torch embedding worker runs in the gateway or ingest pods.
+# The collections are embedded by Qwen3-Embedding-4B on ai3 (OpenAI-compatible /v1, llama.cpp), so no
+# GPU/torch embedding worker runs in the gateway or ingest pods.
 # ai3.lwa.dk is referenced by name because the name resolves and outlives the address.
 
 # Qwen3-Embedding-4B, CHOSEN (2026-11-22): the native 2560 dims, stored whole in embedding_2560 and
@@ -14,6 +13,8 @@
 # ingest, with its own frozen quality contract. Measured (docs/operations/ROLLOUT-4B-2048.md): long
 # requests through the answer path, whole question, no reranker: any-gold 0.72 / 0.78 / 0.80 at
 # 1024 / 2048 / 2560 dims; Q6_K and Q8_0 not measurably different. Endpoint: http://ai3.lwa.dk:8012/v1.
+# The truncated measurement widths (qwen3-embed-4b-d1024/-d2048) and their columns were removed by
+# migration 0006 (2026-11-25); an older checkout reproduces the width comparison.
 qwen3-embed-4b-d2560:
   model: qwen3-embed-4b
   backend: openai
@@ -24,30 +25,3 @@ qwen3-embed-4b-d2560:
   column: embedding_2560
   normalize: true
   query_prefix: "Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, find de bestemmelser i danske love, EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:"
-
-# MEASUREMENT ONLY - do not bind a collection to these. The truncated widths of the same model
-# (Matryoshka prefix of the 2560-dim vector, L2-renormalised client side: output_dimensions 2560),
-# kept because the evaluation tools (answer-test make_config/run_pathret, arms-4b build_db_wide)
-# load them by name to reproduce the width comparison.
-qwen3-embed-4b-d1024:
-  model: qwen3-embed-4b
-  backend: openai
-  endpoint: http://ai3.lwa.dk:8012/v1
-  api_key_env: SAGA_EMBEDDING_API_KEY
-  dimension: 1024
-  output_dimensions: 2560
-  context_tokens: 4096
-  column: embedding_1024
-  normalize: true
-  query_prefix: "Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, find de bestemmelser i danske love, EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:"
-qwen3-embed-4b-d2048:
-  model: qwen3-embed-4b
-  backend: openai
-  endpoint: http://ai3.lwa.dk:8012/v1
-  api_key_env: SAGA_EMBEDDING_API_KEY
-  dimension: 2048
-  output_dimensions: 2560
-  context_tokens: 4096
-  column: embedding_2048
-  normalize: true
-  query_prefix: "Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, find de bestemmelser i danske love, EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:"
diff --git a/deploy/k8s/gateway.yaml b/deploy/k8s/gateway.yaml
index db1456b..58d8420 100644
--- a/deploy/k8s/gateway.yaml
+++ b/deploy/k8s/gateway.yaml
@@ -5,7 +5,7 @@
 # straight at the inference hosts on the LAN. The answer model is qwen3.6 on
 # ai-infer1 (https://ai1.lwa.dk/v1); the helper model saga-aux (query
 # rewrite/decomposition and the guardrails self-checks) is on ai-infer3 :8005.
-# Embeddings: the qwen3-embed-4b-d2560 descriptor (config overlay) calls ai-infer3 :8012
+# Embeddings: the qwen3-embed-4b-d2560 descriptor (deploy/k8s/config) calls ai-infer3 :8012
 # — no in-process embedding model runs here. Every host accepts the gateway's
 # own inference key (Secret saga-inference-key, kv/shared/inference/saga-gateway).
 # flux-home pins the same endpoints in its saga Kustomization patch.
diff --git a/deploy/k8s/kustomization.yaml b/deploy/k8s/kustomization.yaml
index 6cde985..58c0ef5 100644
--- a/deploy/k8s/kustomization.yaml
+++ b/deploy/k8s/kustomization.yaml
@@ -64,7 +64,7 @@ patches:
 # Deployment/Job volume (kustomize built-in name reference), so any config
 # change rolls the affected pods automatically.
 configMapGenerator:
-  # Saga config registry overlay (embeddings + collections + source scopes). Mounted at
+  # Saga config registry, the only config (embeddings + collections + source scopes). Mounted at
   # SAGA_CONFIG_DIR=/etc/saga/config in the gateway and seed job.
   - name: saga-config
     files:
diff --git a/deploy/k8s/librechat-config-aiops.yaml b/deploy/k8s/librechat-config-aiops.yaml
index 87dcc65..2278950 100644
--- a/deploy/k8s/librechat-config-aiops.yaml
+++ b/deploy/k8s/librechat-config-aiops.yaml
@@ -32,7 +32,7 @@ fileConfig:
 # id. `enforce: true` shows ONLY these two specs (removes the confusing built-in
 # "Agents" default and avoids duplicate raw-model entries); `prioritize: true`
 # makes the first spec the landing default. Each preset points at the "Saga"
-# custom endpoint below. Descriptions mirror config/bots/<id>.yaml `description`.
+# custom endpoint below. Descriptions mirror deploy/k8s/config/bots/<id>.yaml `description`.
 modelSpecs:
   enforce: true
   prioritize: true
diff --git a/deploy/k8s/vaultstaticsecret-openrouter.yaml b/deploy/k8s/vaultstaticsecret-openrouter.yaml
index 68c4166..0337b97 100644
--- a/deploy/k8s/vaultstaticsecret-openrouter.yaml
+++ b/deploy/k8s/vaultstaticsecret-openrouter.yaml
@@ -7,7 +7,7 @@ spec:
   type: kv-v2
   mount: kv
   # Saga's OpenRouter key, for raw bots whose upstream is OpenRouter
-  # (config/bots/raw-*.yaml). Created and written here by homelab
+  # (deploy/k8s/config/bots/raw-*.yaml). Created and written here by homelab
   # tofu/openrouter: workspace `saga`, a guardrail with the model allowlist,
   # a monthly cap and zero data retention. Do not edit the value by hand;
   # `tofu apply` owns it.
diff --git a/docker/gateway.Dockerfile b/docker/gateway.Dockerfile
index f9c525d..10ba19d 100644
--- a/docker/gateway.Dockerfile
+++ b/docker/gateway.Dockerfile
@@ -33,11 +33,9 @@ RUN --mount=type=cache,target=/root/.cache/uv $UV_SYNC --no-install-project
 
 COPY src ./src
 COPY guardrails ./guardrails
-# Bake the default config registry (embeddings/collections/bots) and the Jinja2
-# prompt templates into the image. SAGA_PROMPTS_DIR defaults to /app/prompts, so
-# prompts MUST be present; config/ is the fallback registry root used when
-# SAGA_CONFIG_DIR is unset (in k8s it is overridden by a mounted ConfigMap).
-COPY config ./config
+# Bake the Jinja2 prompt templates into the image: SAGA_PROMPTS_DIR defaults to
+# /app/prompts, so they MUST be present. No config registry is baked: the pod
+# sets SAGA_CONFIG_DIR to the mounted deploy/k8s/config ConfigMap.
 COPY prompts ./prompts
 RUN --mount=type=cache,target=/root/.cache/uv $UV_SYNC --no-editable
 
diff --git a/docker/ingest.Dockerfile b/docker/ingest.Dockerfile
index d5ddf72..004e6b2 100644
--- a/docker/ingest.Dockerfile
+++ b/docker/ingest.Dockerfile
@@ -32,9 +32,8 @@ COPY pyproject.toml uv.lock ./
 RUN --mount=type=cache,target=/root/.cache/uv $UV_SYNC --no-install-project
 
 COPY src ./src
-# Bake the default config registry into the image. In k8s SAGA_CONFIG_DIR is
-# overridden by a mounted ConfigMap; this is the fallback registry root.
-COPY config ./config
+# No config registry is baked: the refresh pod sets SAGA_CONFIG_DIR to the
+# mounted deploy/k8s/config ConfigMap.
 # The quality gate renders its retrieval probes through the answering bot's real
 # prompt (quality_run._run_probes), so the ingest image needs the prompt templates
 # too; without them a promoting/refresh run fails with TemplateNotFound at the probe
diff --git a/docs/advisory-drafting.md b/docs/advisory-drafting.md
index d3ed7b5..9a2a9c8 100644
--- a/docs/advisory-drafting.md
+++ b/docs/advisory-drafting.md
@@ -45,7 +45,7 @@ tredjelandsoverførsel, profilering/automatiske afgørelser, omfang, DPIA-trigge
 | `intern-ai-raadgiver` | `true` | `true` | `False` | Fuldt udkast, til kvalitetssikring af kvalificeret juridisk person (DPO/juridisk enhed). |
 | `ai-regelvejleder` | `false` | `true` | `True` | Borgervendt; stærkere "ikke juridisk rådgivning"-ramme. |
 
-Begge i `config/bots/` og `deploy/k8s/config/bots/`.
+Begge i `deploy/k8s/config/bots/`.
 
 Testene asserterer kun prompt-strukturen; om modellen vælger korrekt mellem udkast
 og opklaring kræver en live-model.
diff --git a/docs/architecture.md b/docs/architecture.md
index 33f18b0..9b98f64 100644
--- a/docs/architecture.md
+++ b/docs/architecture.md
@@ -365,7 +365,7 @@ flowchart LR
 | Begreb | Hvad det er | Hvem styrer forløbet | Defineret i |
 | --- | --- | --- | --- |
 | **Model** | Endpoint + modelnavn; LibreChat taler direkte med den | Modellen alene | `endpoints.custom` i LibreChat-config (AI-Ops, GX10 på chat.ai-ops.dk) |
-| **Gateway** (Sagas bots) | Ligner en model i dropdown'en, men er en fast pipeline foran modellen | Saga-gatewayen: retrieval, rails og citater kører altid | saga-repo: `config/bots`, `prompts/`, `deploy/k8s/config/bots` |
+| **Gateway** (Sagas bots) | Ligner en model i dropdown'en, men er en fast pipeline foran modellen | Saga-gatewayen: retrieval, rails og citater kører altid | saga-repo: `deploy/k8s/config/bots`, `prompts/` |
 | **Agent** | Model + instruktioner + de værktøjer modellen selv må vælge | Modellen beslutter hvilke værktøjer der kaldes | LibreChats MongoDB (klikkes sammen i UI'et, ikke versioneret) |
 | **MCP-værktøj** | Server der udstiller værktøjer til agenter | Agenten kalder det | `mcpServers` i LibreChat-config |
 
@@ -384,7 +384,7 @@ chat.ai-ops.dk bruge Sagas viden, er vejen et MCP-værktøj der kalder gatewayen
 
 | Hvad | Repo | Sti |
 | --- | --- | --- |
-| Sagas LibreChat-config, gateway, bots | saga | `deploy/k8s/librechat-config-aiops.yaml`, `gateway.yaml`, `config/bots/` |
+| Sagas LibreChat-config, gateway, bots | saga | `deploy/k8s/librechat-config-aiops.yaml`, `gateway.yaml`, `deploy/k8s/config/bots/` |
 | Hvilken saga-commit der kører | flux-home | `clusters/homek8s/saga.yaml` |
 | chat.ai-ops.dk: endpoints, `mcpServers`, deployment | flux-home | `infrastructure/librechat/` |
 | File Search (rag-api + pgvector) | flux-home | `infrastructure/librechat/rag-api.yaml`, `pgvector-cluster.yaml` |
@@ -429,10 +429,9 @@ src/saga/
     ├── migrate.py, migrations/   ordnede SQL-migrationer, schema.py (init-db)
     └── sources/       files, confluence, jira, retsinformation, web
 
-config/      embeddings.yaml, collections.yaml, bots/*.yaml
 prompts/     <bot-id>.da.md + _partials/
 guardrails/  base/ + profiles/{citizen-facing,internal}/
-deploy/k8s/  Flux-artefakt (manifester, branding, config-overlay)
+deploy/k8s/  Flux-artefakt (manifester, branding, config/: embeddings, collections, scopes, bots)
 docker/      gateway.Dockerfile, ingest.Dockerfile
 frontend/    librechat/theme/saga/ (se tema-README)
 seed/        ai-regler: URL-lister + attribution
@@ -447,8 +446,8 @@ tests/       se tests/README.md
 - **Env-vars** (upstream, retrieval-tuning, audit, guardrails, OIDC, reranker): defaults og
   forklaring i `src/saga/gateway/config.py` og [`.env.example`](../.env.example).
   Produktionsværdierne står i `deploy/k8s/gateway.yaml`.
-- **Bots, collections, embeddings:** YAML i `config/` (lokalt) og
-  `deploy/k8s/config/` (overlay, mountet på `SAGA_CONFIG_DIR=/etc/saga/config`).
+- **Bots, collections, embeddings:** YAML i `deploy/k8s/config/`, den eneste config: mountet på
+  `SAGA_CONFIG_DIR=/etc/saga/config` i k8s og registrets default i en checkout.
 - **Guardrails:** [`guardrails.md`](guardrails.md). **Audit og metrikker:**
   [`observability.md`](observability.md). **OWASP-mapping:**
   [`security-hardening.md`](security-hardening.md).
@@ -460,7 +459,7 @@ tests/       se tests/README.md
 ### Tilføj en ny bot
 
 Trin og k8s-mount: [`README.md`](../README.md#sådan-tilføjer-du-en-bot). Skema:
-`config/bots/ai-regelvejleder.yaml` (`id`, `name`, `description`, `collection`,
+`deploy/k8s/config/bots/ai-regelvejleder.yaml` (`id`, `name`, `description`, `collection`,
 `prompt`, `guardrails.profile`, `features`, `retrieval`, valgfri `access`).
 
 ### Adgangsstyring pr. bot (`access:`)
@@ -495,10 +494,10 @@ eller et lag der beriger requesten.
 
 ### Tilføj en ny embedding / collection
 
-1. Ny descriptor i `config/embeddings.yaml`: `backend: local` (in-process) eller
-   `openai` (kræver `endpoint`); `column` er `embedding_1024`, `embedding_2048`,
-   `embedding_2560` eller `embedding_3072` (migration 0004 tilføjer 2048/2560 uden indeks;
-   dense-armen er en eksakt float32-scanning), og `dimension` skal matche kolonnen. Returnerer modellen flere
+1. Ny descriptor i `deploy/k8s/config/embeddings.yaml`: `backend: local` (in-process; ingen
+   leveret descriptor bruger den) eller `openai` (kræver `endpoint`); `column` skal stå i
+   `ALLOWED_VECTOR_COLUMNS`, i dag kun `embedding_2560` (migration 0006 fjernede
+   1024/2048/3072; intet indeks, dense-armen er en eksakt float32-scanning), og `dimension` skal matche kolonnen. Returnerer modellen flere
    dimensioner end kolonnen (Matryoshka, fx Qwen3-Embedding-4B: 2560), sæt
    `output_dimensions` til modellens bredde: klienten kræver præcis den og beholder de
    første `dimension` komponenter L2-normaliseret, for ingest og forespørgsler.
@@ -506,8 +505,9 @@ eller et lag der beriger requesten.
    indgår i ingestens model-fingeraftryk: en collection, der skifter descriptor,
    genembeddes helt, og kvalitetskontrakten fryses igen
    ([udrulning af 4B](operations/ROLLOUT-4B-2048.md)).
-2. Ny collection i `config/collections.yaml` der refererer descriptoren.
-3. Ingen skema-ændring: kolonnerne findes. I k8s: ret `deploy/k8s/config/`.
+2. Ny collection i `deploy/k8s/config/collections.yaml` der refererer descriptoren.
+3. Samme bredde: ingen skema-ændring. Ny bredde: en migration med kolonnen plus en post i
+   `ALLOWED_VECTOR_COLUMNS` (`src/saga/config/models.py`).
 
 ### Skema-migrationer
 
@@ -538,7 +538,7 @@ Alembic) over nummererede, **immutable** SQL-filer i `src/saga/ingest/migrations
 
 ### Tune retrieval
 
-Pr. bot i `config/bots/<id>.yaml` under `retrieval:` (`top_k`, `use_reranker`,
+Pr. bot i `deploy/k8s/config/bots/<id>.yaml` under `retrieval:` (`top_k`, `use_reranker`,
 `provision_lookup`, `topic_reranker`: `false` søger `/v1/answer`'s `retrievalQueries`-emner uden
 reranker, også når `use_reranker` er til; standard `true`). En valgfri
 `applicability:`-blok (`collection`, `retrieval`) erstatter bottens egne værdier for
diff --git a/docs/explainability.md b/docs/explainability.md
index 337d929..57aad5e 100644
--- a/docs/explainability.md
+++ b/docs/explainability.md
@@ -7,13 +7,12 @@ koblet til sin citation. Slået fra pr. bot som standard; slået fra er svaret u
 ## Slå til
 
 ```yaml
-# config/bots/<bot>.yaml  eller  deploy/k8s/config/bots/<bot>.yaml
+# deploy/k8s/config/bots/<bot>.yaml
 features:
   show_evidence: true
 ```
 
-Aktiv på `ai-regelvejleder` (repo-default og k8s-overlay) og på
-`intern-ai-raadgiver` (kun k8s-overlay).
+Aktiv på `ai-regelvejleder` og `intern-ai-raadgiver`.
 
 ## Format
 
diff --git a/docs/guardrails.md b/docs/guardrails.md
index ef6873d..9261be0 100644
--- a/docs/guardrails.md
+++ b/docs/guardrails.md
@@ -39,7 +39,7 @@ profil ikke kan fjerne fælles regler. Resultatet går til
   compliance-notater, DPIA-udkast og anonymiserede scenarier; forbyder bl.a.
   diskriminerende profilering og omgåelse af menneskelig godkendelse.
 
-Bot → profil: `guardrails.profile` i `config/bots/<id>.yaml`
+Bot → profil: `guardrails.profile` i `deploy/k8s/config/bots/<id>.yaml`
 (`ai-regelvejleder` = `citizen-facing`, `intern-ai-raadgiver` = `internal`).
 `SAGA_GUARDRAILS_PROFILE_MAP` (`bot_id=profil,…`) overstyrer uden at røre
 config-filerne (`routes/chat.py:_guardrails_profile_for_bot`).
diff --git a/docs/operations/ROLLOUT-4B-2048.md b/docs/operations/ROLLOUT-4B-2048.md
index 2db73e9..3f2584b 100644
--- a/docs/operations/ROLLOUT-4B-2048.md
+++ b/docs/operations/ROLLOUT-4B-2048.md
@@ -85,8 +85,8 @@ tekst **[målt]**. Svarstien med 2048/2560 og med det ukomprimerede spørgsmål
 | Descriptor (`deploy/k8s/config/embeddings.yaml`) | Kolonne | Lagret vektor | Status |
 |---|---|---|---|
 | `qwen3-embed-4b-d2560` | `embedding_2560` (migration 0004, intet indeks) | hele vektoren som serveret, normaliseret | **valgt**; bundet af `ai-regler-4b` |
-| `qwen3-embed-4b-d1024` | `embedding_1024` | de første 1024 af 2560, L2-normaliseret | kun måling |
-| `qwen3-embed-4b-d2048` | `embedding_2048` | de første 2048 af 2560, L2-normaliseret | kun måling |
+| `qwen3-embed-4b-d1024` | `embedding_1024` | de første 1024 af 2560, L2-normaliseret | kun måling; fjernet 2026-11-25 |
+| `qwen3-embed-4b-d2048` | `embedding_2048` | de første 2048 af 2560, L2-normaliseret | kun måling; fjernet 2026-11-25 |
 
 Alle tre: model-alias `qwen3-embed-4b`, kontekst 4096, samme danske instruktion. De to
 afkortede bliver i konfigurationen, fordi evalueringsværktøjerne indlæser dem ved navn; ingen
@@ -94,6 +94,10 @@ collection må bindes til dem. Test-databaser: `saga_staging_test_t2048_4b` (102
 `saga_staging_test_t2048_4b_d2048`, `saga_staging_test_t2048_4b_d2560`
 (`staging-eval-v1/arms-4b/build_db_wide.py`; vektorerne er bit for bit dem, klienten gemmer).
 
+**2026-11-25:** `qwen3-embed-4b-d1024`/`-d2048` er fjernet fra `embeddings.yaml`, og migration 0006
+dropper `embedding_1024` og `embedding_2048` (samt `embedding_3072`). Målingen ovenfor kan
+genskabes fra en ældre checkout.
+
 ## Præcision
 
 - **Kvantisering af 4B.** Valgt: **Q8_0** (fil 4,28 GB). Q6_K (testserverens første kørsel) og
@@ -406,7 +410,7 @@ reranker- og lokatorkald — og det serverede svar byte-identisk med i dag for `
 
 **G3b (2026-11-23): applicability på 4B.** Begge botters `applicability:`-blok peger nu på
 `ai-regler-4b`, og `scope: regelkompas` læser ikke længere samlingen `regelkompas`, men kildescopet
-`regelkompas` i `config/scopes.yaml`: `ai-regler-4b` begrænset til præcis de 97 `source_uri`'er
+`regelkompas` i `deploy/k8s/config/scopes.yaml`: `ai-regler-4b` begrænset til præcis de 97 `source_uri`'er
 fra `seed/regelkompas/sources.yaml` med `validity_filter: current_adopted` (en dokumentbegrænsning i
 alle søgearme og i lokatoropslaget; `docs/regelkompas-collection.md`). Forudsætning: saga#190 har
 genindlæst de 48 kilder, der mangler i `ai-regler-4b`. `use_reranker: true` bevares i blokken: den
diff --git a/docs/regelkompas-collection.md b/docs/regelkompas-collection.md
index 2993262..51c013a 100644
--- a/docs/regelkompas-collection.md
+++ b/docs/regelkompas-collection.md
@@ -185,7 +185,7 @@ Bemærkninger til metadata:
 
 ## Ændring 2026-11-23 (G3b): den afgrænsede tilstand læser `ai-regler-4b`
 
-- `scope: "regelkompas"` på `POST /v1/applicability` søger ikke længere i samlingen `regelkompas`. Den læser **kildescopet** `regelkompas` i `scopes.yaml` i config-mappen (repo-standarden: `config/scopes.yaml`; klyngen: `deploy/k8s/config/scopes.yaml`, som ligger i ConfigMap `saga-config` og monteres i gateway'en som `/etc/saga/config/scopes.yaml` med sin egen `subPath`-mount i `deploy/k8s/gateway.yaml` — gateway'en monterer config-filerne én for én, og uden mounten svarer hver afgrænset forespørgsel 503 `scope_unavailable`; `tests/unit/test_deploy_config_mounts.py` kræver en mount for hver fil i ConfigMap'en): samlingen `ai-regler-4b` (Qwen3-Embedding-4B, chunkmål 2048; repo-standarden `ai-regler`), begrænset til præcis de 97 `source_uri`'er i `seed/regelkompas/sources.yaml`, med `validity_filter: current_adopted` i stedet for samlingens egen (`current`). Det er scopehåndhævelse over en kildeliste, ingen ny juridisk regel (B8).
+- `scope: "regelkompas"` på `POST /v1/applicability` søger ikke længere i samlingen `regelkompas`. Den læser **kildescopet** `regelkompas` i `scopes.yaml` i config-mappen (`deploy/k8s/config/scopes.yaml`, som ligger i ConfigMap `saga-config` og monteres i gateway'en som `/etc/saga/config/scopes.yaml` med sin egen `subPath`-mount i `deploy/k8s/gateway.yaml` — gateway'en monterer config-filerne én for én, og uden mounten svarer hver afgrænset forespørgsel 503 `scope_unavailable`; `tests/unit/test_deploy_config_mounts.py` kræver en mount for hver fil i ConfigMap'en): samlingen `ai-regler-4b` (Qwen3-Embedding-4B, chunkmål 2048), begrænset til præcis de 97 `source_uri`'er i `seed/regelkompas/sources.yaml`, med `validity_filter: current_adopted` i stedet for samlingens egen (`current`). Det er scopehåndhævelse over en kildeliste, ingen ny juridisk regel (B8).
 - Begrænsningen er deterministisk: `source_uri = ANY(<listen>)` på dokumenterne (`retrieval._SCOPE_FILTER`) i alle arme af den hybride søgning (dense, sparse, bestemmelsesopslag, begge puljer) og i lokatoropslaget (`retrieval.locate_chunks`, `_LOCATE_SCOPE`). En regels fastlagte dokumenter (`only`) og lokatorer gælder inden for scopet, aldrig uden for det; validitetsfiltret gælder som før den frie søgning, mens en søgning, der fastlægger sin tekst, selv vælger tekstudgaven. Dokumentmængden er dermed den samme som i samlingen `regelkompas`.
 - Hver kilde har sin `framework` (`core`/`screening`) i scopet; en fundet regel (`ruleId: null`) får sin `framework` derfra, fordi dokumenterne i `ai-regler-4b` ikke har nøglen. `tests/unit/test_applicability_source_scope.py` holder scopet lig `sources.yaml` (uri og `framework`, begge config-mapper), kræver at hver kilde også står i `seed/ai-regler`, og viser at en afgrænset forespørgsel aldrig ser et dokument uden for listen.
 - Alle 97 kilder står i `seed/ai-regler` og (kontrolleret read-only 2026-11-23, efter saga#190) i produktionens `ai-regler-4b` med ét dokument hver; `current_adopted` udelukker de samme 7 som i samlingen `regelkompas`. Mangler en kilde, finder den afgrænsede tilstand intet i den (ingen stille fallback).
@@ -532,7 +532,7 @@ Kolonnen «Med» angiver, om rækken svarer til en kilde i `regelkompas` (`ja`)
 - `seed/regelkompas/sources.yaml` — kilde til sandhed: `{uri, title, kind, metadata}` for de 97 kilder.
 - `seed/regelkompas/urls-retsinformation.txt` og `seed/regelkompas/urls-web.txt` — afledt af sources.yaml.
 - `seed/regelkompas/README.md` — kildetabel.
-- Kildescopet i `config/scopes.yaml` (over `ai-regler`) og `deploy/k8s/config/scopes.yaml` (over `ai-regler-4b`), afledt af `sources.yaml` (se «Ændring 2026-11-23»). Kilderne indlæses i `ai-regler-4b` gennem hovedkorpussets seed-lister (`seed/ai-regler`, `deploy/k8s/seed`) og `saga-refresh`.
+- Kildescopet i `deploy/k8s/config/scopes.yaml` (over `ai-regler-4b`), afledt af `sources.yaml` (se «Ændring 2026-11-23»). Kilderne indlæses i `ai-regler-4b` gennem hovedkorpussets seed-lister (`seed/ai-regler`, `deploy/k8s/seed`) og `saga-refresh`.
 - `tests/unit/test_ingest_regelkompas_seed.py` sikrer, at hver URL har metadata og omvendt, at ingen URI er duplikeret, at alle påkrævede nøgler (inkl. `framework`) er til stede, at `expert` og `proposal` ikke forekommer, at de udeladte dubletter ikke er med, og at den fjernede samling ikke har deploy-kopi, Job eller registrering. `tests/unit/test_applicability_source_scope.py` kræver, at hver kilde i scopet står i hovedkorpussets seed-lister.
 
 Fjernes en kilde fra listen, forsvinder den kun fra scopet; dokumentet i `ai-regler-4b` bliver.
diff --git a/docs/service-contracts.md b/docs/service-contracts.md
index c123b41..ed29cdf 100644
--- a/docs/service-contracts.md
+++ b/docs/service-contracts.md
@@ -70,9 +70,9 @@ hovedkaldets body, fx `{"reasoning_effort": "low"}`.
 
 Skemaet oprettes af versionerede migrationer i `src/saga/ingest/migrations/`
 (se [`architecture.md`](architecture.md#skema-migrationer)): `saga.documents`,
-`saga.chunks`, `audit_log`, feedback. Fire dimensions-navngivne vektorkolonner,
-`embedding_1024`, `embedding_2048`, `embedding_2560` og `embedding_3072`
-([`ALLOWED_VECTOR_COLUMNS`](../src/saga/config/models.py)). Hybrid-retrieval er
+`saga.chunks`, `audit_log`, feedback. Én dimensions-navngiven vektorkolonne,
+`embedding_2560` ([`ALLOWED_VECTOR_COLUMNS`](../src/saga/config/models.py); migration
+0006 fjernede `embedding_1024`, `embedding_2048` og `embedding_3072`). Hybrid-retrieval er
 en ren SQL-template (`gateway/retrieval.py:_HYBRID_SQL_TEMPLATE`: dense KNN +
 fuldtekst + RRF; `{column}` interpoleres kun efter allowlist-tjek). Fuldtekst-armen
 bruger som standard `plainto_tsquery('danish', ...)` (alle ord kræves,
@@ -80,14 +80,15 @@ bruger som standard `plainto_tsquery('danish', ...)` (alle ord kræves,
 `RETRIEVAL_SPARSE_MAX_TERMS`, de første i spørgsmålets rækkefølge), stadig rangeret med
 `ts_rank_cd`, og brugerteksten er altid en bundet parameter.
 
-### 3. YAML-config (`config/`)
+### 3. YAML-config (`deploy/k8s/config/`)
 
-`config/embeddings.yaml`, `config/collections.yaml`, `config/bots/*.yaml`,
+`embeddings.yaml`, `collections.yaml`, `scopes.yaml`, `bots/*.yaml` i `deploy/k8s/config/`
+(den eneste config; registrets default uden `SAGA_CONFIG_DIR`),
 valideret af Pydantic-modeller (`src/saga/config/models.py`).
 `EmbeddingDescriptor.column` er den fælles kilde til vektorkolonnen som både
 ingest og retrieval binder til, så de ikke kan drive fra hinanden.
-`EmbeddingDescriptor.backend` er `local` (in-process `sentence-transformers`,
-`bge-m3`) eller `openai` (remote OpenAI-kompatibelt endpoint, `jina-v5-small`).
+`EmbeddingDescriptor.backend` er `local` (in-process `sentence-transformers`; ingen
+leveret descriptor bruger den) eller `openai` (remote OpenAI-kompatibelt endpoint, `qwen3-embed-4b-d2560`).
 `EmbeddingDescriptor.output_dimensions` (valgfri) er modellens egen bredde, når den er
 større end kolonnens `dimension`: klienten kræver præcis den bredde og gemmer de første
 `dimension` komponenter L2-normaliseret (Matryoshka); andre bredder afvises.
diff --git a/docs/slides/build_slides.py b/docs/slides/build_slides.py
index 129afac..39a975f 100755
--- a/docs/slides/build_slides.py
+++ b/docs/slides/build_slides.py
@@ -239,8 +239,8 @@ def slide_architecture(prs):
     box(s, 3.55, 4.82, 2.6, 1.05,
                [("CNPG saga-db", {"bold": True, "size": 11.5}),
                 ("pgvector", {"size": 10, "color": PRIMARY}),
-                ("embedding_1024/3072", {"size": 9, "color": MUTED}),
-                ("dansk tsvector · HNSW/GIN", {"size": 9, "color": MUTED})],
+                ("embedding_2560", {"size": 9, "color": MUTED}),
+                ("dansk tsvector · GIN", {"size": 9, "color": MUTED})],
                line=GROUPS["k8s"]["line"])
     box(s, 6.30, 4.82, 2.6, 1.05,
                  [("Job: saga-ingest", {"bold": True, "size": 11.5}),
@@ -618,7 +618,7 @@ def slide_template(prs):
          ("  •  ai-regelvejleder", {"size": 12, "mono": True}),
          ("  •  intern-ai-raadgiver", {"size": 12, "mono": True}),
          ("", {"size": 6}),
-         ("Deklareret i config/bots/*.yaml:", {"bold": True, "size": 11}),
+         ("Deklareret i deploy/k8s/config/bots/*.yaml:", {"bold": True, "size": 11}),
          ("  id · name · collection · prompt", {"size": 11, "mono": True}),
          ("  features · retrieval · guardrails.profile", {"size": 11, "mono": True}),
          ("", {"size": 6}),
diff --git a/scripts/check_docs.py b/scripts/check_docs.py
index a0f6813..d375652 100755
--- a/scripts/check_docs.py
+++ b/scripts/check_docs.py
@@ -42,7 +42,7 @@ _TRAILING_PUNCT = ").,;:!?"
 # Paths that are deliberately illustrative (a "how to add a new bot" example
 # walkthrough), not real repo files — don't flag these as missing.
 PATH_ALLOWLIST = {
-    "config/bots/intern-it-support.yaml",
+    "deploy/k8s/config/bots/intern-it-support.yaml",
     "prompts/intern-it-support.da.md",
     # ai-compliance-dk paths cited by the frozen E0 design (docs/eval/e0-retrieval-baseline.md).
     "src/rust/core/catalogue.json",
@@ -51,6 +51,11 @@ PATH_ALLOWLIST = {
     # ai-compliance-dk paths cited by the 4B rollout (docs/operations/ROLLOUT-4B-2048.md, step D).
     "src/rust/sidecar/src/saga.rs",
     "docs/operations/PLAN.md",
+    # The deleted repo-default config/, cited by frozen/historical text (docs/eval/e0-retrieval-baseline.md,
+    # docs/eval/corpus-metadata-proposal.md, the dated 2026-11-25 entry in docs/regelkompas-collection.md).
+    "config/",
+    "config/collections.yaml",
+    "config/collections.yaml:10",
 }
 
 
@@ -105,7 +110,7 @@ ENV_VAR_RE = re.compile(r"\bSAGA_[A-Z0-9_]+\b")
 # manifest/Vault template) go here to avoid false positives.
 ENV_VAR_ALLOWLIST = {
     "SAGA_SCHEMA_VERSION",  # documented forward-compat override, read via os.environ pattern in version.py
-    "SAGA_EMBEDDING_API_KEY",  # declared as `api_key_env` in config/embeddings.yaml and read dynamically via `os.environ[descriptor.api_key_env]` (src/saga/policy/embedding.py) — never appears as a literal string in src/
+    "SAGA_EMBEDDING_API_KEY",  # declared as `api_key_env` in deploy/k8s/config/embeddings.yaml and read dynamically via `os.environ[descriptor.api_key_env]` (src/saga/policy/embedding.py) — never appears as a literal string in src/
     "SAGA_OPENROUTER_API_KEY",  # declared as `upstream.api_key_env` on raw bots (deploy/k8s/config/bots/raw-*.yaml) and read via `os.environ[bot.upstream.api_key_env]` (src/saga/gateway/routes/chat.py)
     "SAGA_QUALITY_ROOT",  # shell variable of the seed/refresh jobs (deploy/k8s/*job*.yaml): the shell expands it into `--quality-contract <path>`; saga-ingest never reads it
 }
diff --git a/scripts/eval-ab.sh b/scripts/eval-ab.sh
deleted file mode 100755
index 9c58969..0000000
--- a/scripts/eval-ab.sh
+++ /dev/null
@@ -1,151 +0,0 @@
-#!/usr/bin/env bash
-#
-# eval-ab.sh — A/B-test af en NY embedder mod den nuværende bge-m3 på
-# golden-retrieval-sættet, uden at røre den git-sporede config.
-#
-# Kører i det lokale venv (README.md#kør-lokalt) med DATABASE_URL sat.
-# Hvad scriptet gør:
-#
-#   1) Genererer et config-OVERLAY under tests/eval/retrieval/configs/<coll>/
-#      = en kopi af repoets config/ hvor en NY collection bindes til den
-#      descriptor der skal A/B-testes. Intet git-sporet ændres.
-#   2) init-db (idempotent) + indekserer de TRE seed-kilder (retsinformation,
-#      web, files) ind i den nye collection med den nye embedder.
-#   3) Kører tests/eval/retrieval/eval.py mod BEGGE collections × reranker-
-#      varianter (none + local; remote kan slås til med --with-remote) og
-#      skriver sammenligningen (markdown til stdout + JSON via --out).
-#
-# Descriptoren skal findes i repoets config/embeddings.yaml (fx jina-v5-small,
-# som allerede peger på den remote vLLM-embeddings-backend). Den nye collection
-# arver descriptorens pgvector-kolonne (embedding_3072 for Jina), så ingest og
-# retrieval kan ikke drifte fra hinanden.
-#
-# KRÆVER: at descriptorens remote `endpoint` er nåbar fra denne maskine.
-# Sæt evt. SAGA_EMBEDDING_API_KEY i miljøet først.
-#
-# Brug:
-#   scripts/eval-ab.sh [--descriptor NAVN] [--collection NAVN] \
-#                      [--out FIL] [--with-remote]
-# Standard: --descriptor jina-v5-small  --collection ai-regler-jina
-#
-set -euo pipefail
-
-SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
-REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." &>/dev/null && pwd)"
-EVAL_DIR="${REPO_ROOT}/tests/eval/retrieval"
-CONFIGS_DIR="${EVAL_DIR}/configs"
-SRC_CONFIG="${REPO_ROOT}/config"
-
-DESCRIPTOR="jina-v5-small"
-NEW_COLLECTION="ai-regler-jina"
-BASE_COLLECTION="ai-regler"
-OUT="${EVAL_DIR}/results-ab.json"
-WITH_REMOTE=0
-
-while [[ $# -gt 0 ]]; do
-  case "$1" in
-    --descriptor) DESCRIPTOR="$2"; shift 2 ;;
-    --collection) NEW_COLLECTION="$2"; shift 2 ;;
-    --out)        OUT="$2"; shift 2 ;;
-    --with-remote) WITH_REMOTE=1; shift ;;
-    -h|--help)
-      sed -n '2,40p' "${BASH_SOURCE[0]}"; exit 0 ;;
-    *) echo "Ukendt flag: $1" >&2; exit 1 ;;
-  esac
-done
-
-OVERLAY="${CONFIGS_DIR}/${NEW_COLLECTION}"
-
-echo "== Saga A/B retrieval-eval =="
-echo "Descriptor (ny): ${DESCRIPTOR}"
-echo "Ny collection:   ${NEW_COLLECTION}"
-echo "Basis-collection: ${BASE_COLLECTION}"
-echo "Overlay:         ${OVERLAY}"
-echo "Output:          ${OUT}"
-echo
-
-# ---------------------------------------------------------------------------
-# 1) Generér config-overlay (kopi af config/ + ny collection bundet til descriptor)
-# ---------------------------------------------------------------------------
-echo "-- (1) Genererer config-overlay --"
-if ! grep -qE "^${DESCRIPTOR}:" "${SRC_CONFIG}/embeddings.yaml"; then
-  echo "FEJL: descriptor '${DESCRIPTOR}' findes ikke i ${SRC_CONFIG}/embeddings.yaml" >&2
-  exit 1
-fi
-
-rm -rf "${OVERLAY}"
-mkdir -p "${OVERLAY}/bots"
-cp "${SRC_CONFIG}/embeddings.yaml" "${OVERLAY}/embeddings.yaml"
-cp "${SRC_CONFIG}/collections.yaml" "${OVERLAY}/collections.yaml"
-# Kopiér eksisterende bots med (registry kræver en bots/-mappe; tomme er ok).
-if compgen -G "${SRC_CONFIG}/bots/*.yaml" >/dev/null; then
-  cp "${SRC_CONFIG}"/bots/*.yaml "${OVERLAY}/bots/" 2>/dev/null || true
-fi
-
-# Tilføj den nye collection som en top-level mapping-nøgle.
-if ! grep -qE "^${NEW_COLLECTION}:" "${OVERLAY}/collections.yaml"; then
-  cat >>"${OVERLAY}/collections.yaml" <<EOF
-
-${NEW_COLLECTION}:
-  embedding: ${DESCRIPTOR}
-  description: A/B-kopi af ${BASE_COLLECTION} indekseret med ${DESCRIPTOR}.
-EOF
-fi
-echo "Overlay klar."
-echo
-
-if [[ -z "${DATABASE_URL:-}" ]]; then
-  echo "FEJL: DATABASE_URL er ikke sat — se README.md#kør-lokalt." >&2
-  exit 1
-fi
-cd "${REPO_ROOT}"
-export SAGA_CONFIG_DIR="${OVERLAY}"
-INGEST=(uv run saga-ingest)
-
-# ---------------------------------------------------------------------------
-# 2) init-db + indeksér de tre seed-kilder i den nye collection
-# ---------------------------------------------------------------------------
-SEED="${REPO_ROOT}/seed/ai-regler"
-echo "-- (2) Indekserer 3 kilder i '${NEW_COLLECTION}' med '${DESCRIPTOR}' --"
-"${INGEST[@]}" init-db
-RETSINFORMATION_URL_FILE="${SEED}/urls-retsinformation.txt" \
-  "${INGEST[@]}" run --source retsinformation --collection "${NEW_COLLECTION}"
-"${INGEST[@]}" run --source web --collection "${NEW_COLLECTION}" \
-  --url-file "${SEED}/urls-web.txt"
-"${INGEST[@]}" run --source files --collection "${NEW_COLLECTION}" \
-  --path "${SEED}/files"
-echo
-
-# ---------------------------------------------------------------------------
-# 3) Generér run-matrix og kør eval.py mod begge collections
-# ---------------------------------------------------------------------------
-echo "-- (3) Kører eval.py (A/B) --"
-RUNS="${OVERLAY}/runs-ab.yaml"
-{
-  echo "runs:"
-  for coll_desc in "${BASE_COLLECTION}::" "${NEW_COLLECTION}::${DESCRIPTOR}"; do
-    coll="${coll_desc%%::*}"
-    desc="${coll_desc##*::}"
-    for rr in none local; do
-      echo "  - name: ${coll}-${rr}"
-      echo "    collection: ${coll}"
-      [[ -n "${desc}" ]] && echo "    embedding: ${desc}"
-      echo "    reranker: ${rr}"
-      echo "    top_k: 10"
-    done
-    if [[ "${WITH_REMOTE}" -eq 1 ]]; then
-      echo "  - name: ${coll}-remote"
-      echo "    collection: ${coll}"
-      [[ -n "${desc}" ]] && echo "    embedding: ${desc}"
-      echo "    reranker: remote"
-      echo "    top_k: 10"
-      echo "    reranker_api_key_env: SAGA_RERANKER_API_KEY"
-    fi
-  done
-} >"${RUNS}"
-
-uv run python "${EVAL_DIR}/eval.py" --golden "${EVAL_DIR}/golden-retrieval.yaml" \
-  --config-dir "${OVERLAY}" --runs "${RUNS}" \
-  --in-container --out "${OUT}"
-echo
-echo "== Færdig. Sammenligning skrevet til ${OUT} =="
diff --git a/scripts/refresh.sh b/scripts/refresh.sh
index 0e66cd6..5ed8202 100755
--- a/scripts/refresh.sh
+++ b/scripts/refresh.sh
@@ -1,12 +1,12 @@
 #!/usr/bin/env bash
 #
-# refresh.sh — Genindeksér samlingen "ai-regler" (trin c-e fra seed.sh;
+# refresh.sh — Genindeksér samlingen "ai-regler-4b" (trin b-c fra seed.sh;
 # init-db springes over).
 #
 # Idempotent: src/saga/ingest/store.py beregner en indholds-hash pr. dokument
 # og springer uændrede over, så gentagne kørsler giver hverken dubletter eller
-# gen-embedding. Kør i det lokale venv med DATABASE_URL sat
-# (README.md#kør-lokalt).
+# gen-embedding. Kør i det lokale venv med DATABASE_URL og SAGA_QUALITY_ROOT sat
+# (README.md#kør-lokalt, scripts/seed.sh).
 #
 set -euo pipefail
 
@@ -14,34 +14,37 @@ SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
 REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." &>/dev/null && pwd)"
 SEED_DIR="${REPO_ROOT}/seed/ai-regler"
 FILES_DIR="${SEED_DIR}/files"
-COLLECTION="ai-regler"
+COLLECTION="ai-regler-4b"
 
 if [[ -z "${DATABASE_URL:-}" ]]; then
   echo "FEJL: DATABASE_URL er ikke sat — se README.md#kør-lokalt." >&2
   exit 1
 fi
+if [[ -z "${SAGA_QUALITY_ROOT:-}" ]]; then
+  echo "FEJL: SAGA_QUALITY_ROOT er ikke sat — se tests/README.md#chunkkvalitet-efter-hver-embedding." >&2
+  exit 1
+fi
 cd "${REPO_ROOT}"
 INGEST=(uv run saga-ingest)
+RUN_OPTS=(--collection "${COLLECTION}" --target-tokens 2048 --overlap-tokens 64
+          --quality-contract "${SAGA_QUALITY_ROOT}/${COLLECTION}/quality.json")
 
-echo "== Saga refresh: ai-regler =="
+echo "== Saga refresh: ${COLLECTION} =="
 echo
 
-echo "-- (c) Genindekserer retsinformation.dk-kilder --"
+echo "-- (b) Genindekserer retsinformation.dk- og web-kilder --"
 RETSINFORMATION_URL_FILE="${SEED_DIR}/urls-retsinformation.txt" \
-  "${INGEST[@]}" run --source retsinformation --collection "${COLLECTION}" \
+  "${INGEST[@]}" run --source retsinformation --source web "${RUN_OPTS[@]}" \
+    --quality-report "quality-${COLLECTION}.json" \
+    --url-file "${SEED_DIR}/urls-web.txt" \
     --metadata-file "${SEED_DIR}/sources.yaml"
 echo
 
-echo "-- (d) Genindekserer web-kilder --"
-"${INGEST[@]}" run --source web --collection "${COLLECTION}" \
-  --url-file "${SEED_DIR}/urls-web.txt" \
-  --metadata-file "${SEED_DIR}/sources.yaml"
-echo
-
 # Valgfrit: lokale filer (kundens egne dokumenter) — springes over hvis tom.
 if find "${FILES_DIR}" -type f ! -name 'README*' ! -name '.gitkeep' | head -1 | grep -q .; then
-  echo "-- (e) Genindekserer lokale filer (${FILES_DIR}) --"
-  "${INGEST[@]}" run --source files --collection "${COLLECTION}" \
+  echo "-- (c) Genindekserer lokale filer (${FILES_DIR}) --"
+  "${INGEST[@]}" run --source files "${RUN_OPTS[@]}" \
+    --quality-report "quality-${COLLECTION}-files.json" \
     --path "${FILES_DIR}"
   echo
 fi
diff --git a/scripts/seed.sh b/scripts/seed.sh
index dea010e..d4dcca7 100755
--- a/scripts/seed.sh
+++ b/scripts/seed.sh
@@ -1,13 +1,18 @@
 #!/usr/bin/env bash
 #
-# seed.sh — Seed videnssamlingen "ai-regler" (regler for AI i den danske
+# seed.sh — Seed videnssamlingen "ai-regler-4b" (regler for AI i den danske
 # offentlige sektor) fra bunden: initialiserer databasen og indekserer
-# retsinformation- og web-kilder (web-kilden håndterer både HTML og PDF).
+# retsinformation- og web-kilder (web-kilden håndterer både HTML og PDF) i ét
+# kvalitetsgatet run, som produktionens refresh-CronJob
+# (deploy/k8s/refresh-cronjob.yaml): samme collection, embedder og chunkmål.
 # Lokale filer i seed/ai-regler/files/ indekseres som valgfrit ekstra trin.
 #
 # Kører i det lokale venv (se README.md#kør-lokalt). Kræver:
-#   DATABASE_URL     — Postgres-forbindelse (init-db og alle run-kald)
-#   SAGA_CONFIG_DIR  — valgfri; default er repoets config/
+#   DATABASE_URL       — Postgres-forbindelse (init-db og alle run-kald)
+#   SAGA_QUALITY_ROOT  — den frosne kvalitetspakke (<rod>/ai-regler-4b/quality.json)
+#   SAGA_CONFIG_DIR    — valgfri; default er repoets deploy/k8s/config/ (embedderen
+#                        qwen3-embed-4b-d2560 på ai3.lwa.dk:8012; nøgle i
+#                        SAGA_EMBEDDING_API_KEY hvis endpointet kræver en)
 #
 set -euo pipefail
 
@@ -15,16 +20,22 @@ SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
 REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." &>/dev/null && pwd)"
 SEED_DIR="${REPO_ROOT}/seed/ai-regler"
 FILES_DIR="${SEED_DIR}/files"
-COLLECTION="ai-regler"
+COLLECTION="ai-regler-4b"
 
 if [[ -z "${DATABASE_URL:-}" ]]; then
   echo "FEJL: DATABASE_URL er ikke sat — se README.md#kør-lokalt." >&2
   exit 1
 fi
+if [[ -z "${SAGA_QUALITY_ROOT:-}" ]]; then
+  echo "FEJL: SAGA_QUALITY_ROOT er ikke sat — se tests/README.md#chunkkvalitet-efter-hver-embedding." >&2
+  exit 1
+fi
 cd "${REPO_ROOT}"
 INGEST=(uv run saga-ingest)
+RUN_OPTS=(--collection "${COLLECTION}" --target-tokens 2048 --overlap-tokens 64
+          --quality-contract "${SAGA_QUALITY_ROOT}/${COLLECTION}/quality.json")
 
-echo "== Saga seed: ai-regler =="
+echo "== Saga seed: ${COLLECTION} =="
 echo "Repo:   ${REPO_ROOT}"
 echo "Seed:   ${SEED_DIR}"
 echo
@@ -37,33 +48,28 @@ echo "-- (a) Initialiserer database ("${INGEST[@]}" init-db) --"
 echo
 
 # ----------------------------------------------------------------------------
-# (b) Indeksér retsinformation.dk-kilder
+# (b) Indeksér retsinformation.dk- og web-kilder (HTML og PDF — web-kilden ruter
+#     selv på Content-Type) i ét run, så kvalitetsgaten ser hele inventaret.
 # ----------------------------------------------------------------------------
-echo "-- (b) Indekserer retsinformation.dk-kilder --"
+echo "-- (b) Indekserer retsinformation.dk- og web-kilder --"
 RETSINFORMATION_URL_FILE="${SEED_DIR}/urls-retsinformation.txt" \
-  "${INGEST[@]}" run --source retsinformation --collection "${COLLECTION}" \
+  "${INGEST[@]}" run --source retsinformation --source web "${RUN_OPTS[@]}" \
+    --quality-report "quality-${COLLECTION}.json" \
+    --url-file "${SEED_DIR}/urls-web.txt" \
     --metadata-file "${SEED_DIR}/sources.yaml"
 echo
 
 # ----------------------------------------------------------------------------
-# (c) Indeksér generelle web-kilder (HTML og PDF — web-kilden ruter selv på Content-Type)
-# ----------------------------------------------------------------------------
-echo "-- (c) Indekserer web-kilder (inkl. PDF) --"
-"${INGEST[@]}" run --source web --collection "${COLLECTION}" \
-  --url-file "${SEED_DIR}/urls-web.txt" \
-  --metadata-file "${SEED_DIR}/sources.yaml"
-echo
-
-# ----------------------------------------------------------------------------
-# (d) VALGFRIT: Indeksér lokale filer (egne PDF/DOCX/MD i seed/ai-regler/files/).
+# (c) VALGFRIT: Indeksér lokale filer (egne PDF/DOCX/MD i seed/ai-regler/files/).
 # ----------------------------------------------------------------------------
 if find "${FILES_DIR}" -type f ! -name 'README*' ! -name '.gitkeep' | head -1 | grep -q .; then
-  echo "-- (d) Indekserer lokale filer (${FILES_DIR}) --"
-  "${INGEST[@]}" run --source files --collection "${COLLECTION}" \
+  echo "-- (c) Indekserer lokale filer (${FILES_DIR}) --"
+  "${INGEST[@]}" run --source files "${RUN_OPTS[@]}" \
+    --quality-report "quality-${COLLECTION}-files.json" \
     --path "${FILES_DIR}"
   echo
 else
-  echo "-- (d) Ingen lokale filer i ${FILES_DIR} — springer over --"
+  echo "-- (c) Ingen lokale filer i ${FILES_DIR} — springer over --"
   echo
 fi
 
diff --git a/seed/ai-regler/README.md b/seed/ai-regler/README.md
index 04fd139..8dcf51c 100644
--- a/seed/ai-regler/README.md
+++ b/seed/ai-regler/README.md
@@ -3,10 +3,10 @@
 Demo-videnbase til Saga: regler og vejledninger for at bygge og bruge
 kunstig intelligens (AI) i den danske offentlige sektor. Bruges af
 bot-profilerne `ai-regelvejleder` og `intern-ai-raadgiver`
-(se `config/bots/`).
+(se `deploy/k8s/config/bots/`).
 
-Samlingen (`collection: ai-regler`) er defineret i `config/collections.yaml`
-og bruger embedding-modellen `bge-m3`.
+Kilderne indekseres i samlingen `ai-regler-4b`, defineret i
+`deploy/k8s/config/collections.yaml`, med embedding-descriptoren `qwen3-embed-4b-d2560`.
 
 ## Indhold
 
diff --git a/seed/regelkompas/README.md b/seed/regelkompas/README.md
index db2b87c..ca4fd8e 100644
--- a/seed/regelkompas/README.md
+++ b/seed/regelkompas/README.md
@@ -1,6 +1,6 @@
 # Kildeliste: regelkompas
 
-Kun kerne- og screeningkilder: kildelisten i kildescopet `regelkompas` (`config/scopes.yaml`), som regelkompassets
+Kun kerne- og screeningkilder: kildelisten i kildescopet `regelkompas` (`deploy/k8s/config/scopes.yaml`), som regelkompassets
 scopede tilstand af `POST /v1/applicability` (`scope: "regelkompas"`) og `/v1/answer` `locate` læser over
 hovedkorpusset (`ai-regler-4b` i klyngen). Den deterministiske regelmotor afgør stadig i produktion; Saga er
 assistent. Den separate samling `regelkompas` (0.6B) blev fjernet 2026-11-25.
diff --git a/spikes/saga-gateway-dotnet/Config/ConfigModels.cs b/spikes/saga-gateway-dotnet/Config/ConfigModels.cs
index a0638f7..75f4b13 100644
--- a/spikes/saga-gateway-dotnet/Config/ConfigModels.cs
+++ b/spikes/saga-gateway-dotnet/Config/ConfigModels.cs
@@ -1,7 +1,7 @@
 namespace SagaGateway.Poc.Config;
 
 // C# port of the subset of src/saga/config/models.py the PoC needs. The point of
-// these records is to prove that config/*.yaml carries NO Python-specific
+// these records is to prove that deploy/k8s/config/*.yaml carries NO Python-specific
 // semantics: the identical files deserialise into plain .NET records with
 // YamlDotNet and give the same bot -> collection -> embedding resolution.
 
@@ -11,13 +11,12 @@ namespace SagaGateway.Poc.Config;
 public static class VectorColumns
 {
     public static readonly IReadOnlySet<string> Allowed =
-        new HashSet<string> { "embedding_1024", "embedding_3072" };
+        new HashSet<string> { "embedding_2560" };
 
     public static readonly IReadOnlyDictionary<string, int> Dimensions =
         new Dictionary<string, int>
         {
-            ["embedding_1024"] = 1024,
-            ["embedding_3072"] = 3072,
+            ["embedding_2560"] = 2560,
         };
 }
 
@@ -34,6 +33,9 @@ public sealed record EmbeddingDescriptor
     public int Dimension { get; init; }
     public string Column { get; init; } = "";
     public bool Normalize { get; init; } = true;
+    // Put in front of every QUERY before it is embedded (never a passage), as
+    // saga.policy.embedding._inputs does.
+    public string? QueryPrefix { get; init; }
 
     /// <summary>Port of EmbeddingDescriptor._validate: column must be allowed and
     /// its declared dimension must match the physical column.</summary>
@@ -76,6 +78,8 @@ public sealed record BotConfig
     public string Name { get; init; } = "";
     public string Description { get; init; } = "";
     public string Collection { get; init; } = "";
+    // "rag" (default) or "raw"; the PoC serves only the RAG pipeline.
+    public string Pipeline { get; init; } = "rag";
     public string Prompt { get; init; } = "";
     public BotRetrieval Retrieval { get; init; } = new();
 }
diff --git a/spikes/saga-gateway-dotnet/Config/ConfigRegistry.cs b/spikes/saga-gateway-dotnet/Config/ConfigRegistry.cs
index 364c7d6..87d8d02 100644
--- a/spikes/saga-gateway-dotnet/Config/ConfigRegistry.cs
+++ b/spikes/saga-gateway-dotnet/Config/ConfigRegistry.cs
@@ -5,8 +5,8 @@ namespace SagaGateway.Poc.Config;
 
 /// <summary>
 /// C# port of saga.config.loader + saga.config.registry, scoped to what the one
-/// route needs. Loads the SAME repo-default YAML the Python gateway loads:
-///   config/embeddings.yaml, config/collections.yaml, config/bots/*.yaml
+/// route needs. Loads the SAME YAML the Python gateway loads (deploy/k8s/config):
+///   embeddings.yaml, collections.yaml, bots/*.yaml
 /// and resolves request-model (bot id) -> bot -> collection -> embedding
 /// descriptor. YamlDotNet deserialises the identical files — no Python in loop.
 /// </summary>
@@ -33,8 +33,8 @@ public sealed class ConfigRegistry
         .IgnoreUnmatchedProperties() // PoC ignores fields it deliberately omits (guardrails, features, access)
         .Build();
 
-    /// <summary>Load from the repo-default config root (the directory that holds
-    /// embeddings.yaml, collections.yaml and bots/). NOT the k8s overlay.</summary>
+    /// <summary>Load from the config root (the directory that holds
+    /// embeddings.yaml, collections.yaml and bots/, i.e. deploy/k8s/config).</summary>
     public static ConfigRegistry Load(string configRoot)
     {
         var embeddings = LoadEmbeddings(Path.Combine(configRoot, "embeddings.yaml"));
@@ -80,6 +80,8 @@ public sealed class ConfigRegistry
                       ?? throw new ConfigException($"invalid bot in {file}");
             if (outMap.ContainsKey(bot.Id))
                 throw new ConfigException($"duplicate bot id '{bot.Id}' in {file}");
+            if (bot.Pipeline == "raw")
+                continue; // raw bots (no collection) are outside the PoC's RAG path
             outMap[bot.Id] = bot;
         }
         return outMap;
diff --git a/spikes/saga-gateway-dotnet/Dockerfile b/spikes/saga-gateway-dotnet/Dockerfile
index 982f76d..6d38396 100644
--- a/spikes/saga-gateway-dotnet/Dockerfile
+++ b/spikes/saga-gateway-dotnet/Dockerfile
@@ -3,7 +3,7 @@
 #
 #   docker build -t saga-gateway-poc spikes/saga-gateway-dotnet
 #
-# The repo `config/` is NOT baked into the image — mount it at /config at run
+# The repo's `deploy/k8s/config/` is NOT baked into the image — mount it at /config at run
 # time (see README.md), so the .NET gateway reads the exact same YAML the Python
 # gateway does.
 
@@ -23,7 +23,7 @@ FROM mcr.microsoft.com/dotnet/aspnet:11.0-resolute-chiseled AS runtime
 WORKDIR /app
 COPY --from=build --chown=1654:1654 /app ./
 
-# Config is mounted, not copied: -v "$PWD/config:/config:ro"
+# Config is mounted, not copied: -v "$PWD/deploy/k8s/config:/config:ro"
 ENV Saga__ConfigRoot=/config
 ENV ASPNETCORE_URLS=http://+:8080
 EXPOSE 8080
diff --git a/spikes/saga-gateway-dotnet/Embeddings/EmbeddingsClient.cs b/spikes/saga-gateway-dotnet/Embeddings/EmbeddingsClient.cs
index e7a16d9..643c965 100644
--- a/spikes/saga-gateway-dotnet/Embeddings/EmbeddingsClient.cs
+++ b/spikes/saga-gateway-dotnet/Embeddings/EmbeddingsClient.cs
@@ -12,9 +12,9 @@ namespace SagaGateway.Poc.Embeddings;
 ///
 /// The descriptor names the MODEL and the expected DIMENSION (both validated on
 /// the response, exactly like _parse_openai_response). The base URL + api key
-/// come from configuration/env: the repo-default bge-m3 descriptor is
-/// backend:local with no endpoint, so in a real deployment this points at the
-/// R1 policy sidecar (see README) — the descriptor still drives model + dim.
+/// come from configuration/env: the descriptor's endpoint (qwen3-embed-4b-d2560
+/// is backend:openai) or an override; a backend:local descriptor has no endpoint,
+/// so it must point at the R1 policy sidecar (see README) — the descriptor still drives model + dim.
 /// </summary>
 public sealed class EmbeddingsClient
 {
@@ -43,7 +43,7 @@ public sealed class EmbeddingsClient
         request.Content = JsonContent.Create(new EmbeddingRequest
         {
             Model = descriptor.Model,
-            Input = new[] { text },
+            Input = new[] { (descriptor.QueryPrefix ?? "") + text },
             EncodingFormat = "float",
         });
         if (!string.IsNullOrEmpty(_apiKey))
diff --git a/spikes/saga-gateway-dotnet/Program.cs b/spikes/saga-gateway-dotnet/Program.cs
index 1a3f4fa..e7f32c8 100644
--- a/spikes/saga-gateway-dotnet/Program.cs
+++ b/spikes/saga-gateway-dotnet/Program.cs
@@ -23,8 +23,8 @@ var builder = WebApplication.CreateBuilder(args);
 
 // --- configuration surface (all overridable by env; see appsettings.json) ---
 var cfg = builder.Configuration;
-// Repo config root that holds embeddings.yaml, collections.yaml, bots/. Mount
-// the repo `config/` here at runtime (NOT the k8s overlay).
+// Config root that holds embeddings.yaml, collections.yaml, bots/. Mount
+// the repo's `deploy/k8s/config/` here at runtime.
 var configRoot = cfg["Saga:ConfigRoot"] ?? "/config";
 var pgDsn = cfg.GetConnectionString("Postgres")
             ?? cfg["Saga:Postgres:ConnectionString"]
diff --git a/spikes/saga-gateway-dotnet/README.md b/spikes/saga-gateway-dotnet/README.md
index d6e7da0..0f3ee4f 100644
--- a/spikes/saga-gateway-dotnet/README.md
+++ b/spikes/saga-gateway-dotnet/README.md
@@ -8,7 +8,7 @@ Spiken er selvstændig under denne mappe og berører hverken Python-pakken, test
 
 ## Hvad den dækker
 
-- Samme `config/embeddings.yaml`, `collections.yaml`, `bots/*.yaml` deserialiseres med YamlDotNet; descriptor-validering (kolonne-allowlist + dimension).
+- Samme `deploy/k8s/config/embeddings.yaml`, `collections.yaml`, `bots/*.yaml` deserialiseres med YamlDotNet; descriptor-validering (kolonne-allowlist `embedding_2560` + dimension).
 - Embedding via HTTP til et OpenAI-kompatibelt `/v1/embeddings`; dimension valideres, vektor L2-normaliseres.
 - Dense cosine-KNN (`<=>`, halfvec-cast over 2000 dim.) mod samme `saga.chunks`-skema med Npgsql + Pgvector.
 - Svar via OpenAI-kompatibelt upstream (non-streaming) med sikkerhedspræambel og `<<DOC>>`-fencing.
@@ -23,7 +23,7 @@ Udeladt (Python-låst eller uden for rygraden): reranker, NeMo/Presidio, multi-q
 docker build -t saga-gateway-poc spikes/saga-gateway-dotnet   # restore + publish i Dockerfile
 
 docker run --rm -p 8080:8080 \
-  -v "$PWD/config:/config:ro" \
+  -v "$PWD/deploy/k8s/config:/config:ro" \
   -e Saga__ConfigRoot=/config \
   -e ConnectionStrings__Postgres="Host=<pg-host>;Port=5432;Database=saga;Username=saga;Password=<pw>" \
   -e Saga__Embeddings__BaseUrl="http://<embeddings-host>:8000/v1" \
@@ -37,6 +37,6 @@ curl -s localhost:8080/v1/chat/completions -H 'Content-Type: application/json' \
   -d '{"model":"ai-regelvejleder","messages":[{"role":"user","content":"Hvad er en højrisiko-AI efter AI-forordningen?"}]}'
 ```
 
-`config/` mountes (repo-default, ikke k8s-overlayet). En `local`-descriptor
-(fx `bge-m3`) har intet `endpoint`, og .NET kan ikke køre modellen; spiken embedder
-derfor altid over HTTP via descriptorens `endpoint` eller `Saga__Embeddings__BaseUrl`.
+`deploy/k8s/config/` mountes (Sagas eneste config). En `local`-descriptor har intet
+`endpoint`, og .NET kan ikke køre modellen; spiken embedder derfor altid over HTTP via
+descriptorens `endpoint` eller `Saga__Embeddings__BaseUrl`.
diff --git a/spikes/saga-gateway-dotnet/Retrieval/RetrievalRepository.cs b/spikes/saga-gateway-dotnet/Retrieval/RetrievalRepository.cs
index 3ba8ccf..b65bd5b 100644
--- a/spikes/saga-gateway-dotnet/Retrieval/RetrievalRepository.cs
+++ b/spikes/saga-gateway-dotnet/Retrieval/RetrievalRepository.cs
@@ -25,9 +25,9 @@ public sealed record RetrievedChunk(
 /// The Python gateway additionally runs a Danish plainto_tsquery sparse arm and
 /// fuses the two with RRF. Dense-only is an acceptable PoC per the issue: it
 /// still proves the load-bearing claim — that Npgsql + Pgvector read the EXACT
-/// column (embedding_1024 / embedding_3072) that the Python ingest wrote, using
-/// the same cosine-distance operator (&lt;=&gt;) and the same halfvec cast for
-/// &gt;2000-dim columns the schema's expression index requires.
+/// column (embedding_2560) that the Python ingest wrote, using
+/// the same cosine-distance operator (&lt;=&gt;) and a halfvec cast for
+/// &gt;2000-dim columns.
 /// </summary>
 public sealed class RetrievalRepository
 {
@@ -35,9 +35,9 @@ public sealed class RetrievalRepository
 
     public RetrievalRepository(NpgsqlDataSource dataSource) => _dataSource = dataSource;
 
-    // pgvector caps plain-vector HNSW indexes at 2000 dims; the 3072 column is
-    // indexed as halfvec, so the query MUST cast with the identical expression
-    // for the planner to use the index. Port of retrieval.py:_VECTOR_HNSW_MAX_DIM.
+    // pgvector caps plain-vector HNSW indexes at 2000 dims; a wider column can
+    // only be indexed as halfvec, so the query casts with that expression.
+    // Port of retrieval.py:_VECTOR_HNSW_MAX_DIM.
     private const int VectorHnswMaxDim = 2000;
 
     // Port of retrieval.py:_validate_column — the column name is the ONLY
diff --git a/src/saga/config/models.py b/src/saga/config/models.py
index 16af393..f5a72df 100644
--- a/src/saga/config/models.py
+++ b/src/saga/config/models.py
@@ -22,18 +22,15 @@ REDUCTION_PREFIX_L2 = "matryoshka_prefix_l2"
 # The physical pgvector columns Saga knows how to write and query. A
 # descriptor's ``column`` MUST be one of these — anything else is a config
 # error, since ingest/retrieval have no column to bind to.
-ALLOWED_VECTOR_COLUMNS: frozenset[str] = frozenset(
-    {"embedding_1024", "embedding_2048", "embedding_2560", "embedding_3072"})
+ALLOWED_VECTOR_COLUMNS: frozenset[str] = frozenset({"embedding_2560"})
 
 # Map each allowed column to the vector dimension it stores. Used to
 # cross-validate that a descriptor's declared ``dimension`` matches the
-# column it writes into. 2048/2560 (migration 0004): Qwen3-Embedding-4B
-# truncated / native, searched by exact float32 scan (no index above 2000 dims).
+# column it writes into. embedding_2560 (migration 0004): Qwen3-Embedding-4B
+# native, searched by exact float32 scan (no index above 2000 dims). Migration
+# 0006 dropped embedding_1024, embedding_2048 and embedding_3072.
 _COLUMN_DIMENSIONS: dict[str, int] = {
-    "embedding_1024": 1024,
-    "embedding_2048": 2048,
     "embedding_2560": 2560,
-    "embedding_3072": 3072,
 }
 
 
@@ -60,7 +57,7 @@ class EmbeddingDescriptor(BaseModel):
     # documents carry none (Qwen3-Embedding: "Instruct: <task>\nQuery:").
     query_prefix: str | None = None
     # The model's native output width when it is wider than the stored ``dimension`` (a
-    # Matryoshka-trained model such as Qwen3-Embedding-4B: 2560 native, 1024 stored). The
+    # Matryoshka-trained model such as Qwen3-Embedding-4B: 2560 native, fewer stored). The
     # client then requires exactly this width from the backend and keeps the first
     # ``dimension`` components, L2-renormalised (REDUCTION_PREFIX_L2), for ingest and queries
     # alike; the server's own ``dimensions`` support is not relied on. None: the backend must
@@ -391,7 +388,7 @@ class SourceScope(BaseModel):
 
 
 class BotConfig(BaseModel):
-    """A single bot definition (one file under config/bots/)."""
+    """A single bot definition (one file under deploy/k8s/config/bots/)."""
 
     model_config = ConfigDict(extra="forbid", frozen=True)
 
diff --git a/src/saga/config/registry.py b/src/saga/config/registry.py
index 022bcec..61b1af3 100644
--- a/src/saga/config/registry.py
+++ b/src/saga/config/registry.py
@@ -10,7 +10,8 @@ Services should construct the registry with an explicit ``root`` (e.g. the
 config dir mounted into the pod). ``get_registry()`` provides a lazy
 process-wide default for convenience, resolving the root from the
 ``SAGA_CONFIG_DIR`` environment variable, falling back to the repo's
-``config/`` directory.
+``deploy/k8s/config/`` directory (the production config; there is no separate
+local default).
 """
 
 from __future__ import annotations
@@ -40,13 +41,15 @@ def _default_root() -> Path:
     """Resolve the default config root.
 
     ``SAGA_CONFIG_DIR`` wins if set; otherwise fall back to the repo's
-    ``config/`` directory (this file lives at ``src/saga/config/registry.py``,
-    so the repo root is four parents up).
+    ``deploy/k8s/config/`` directory, the config production mounts (this file
+    lives at ``src/saga/config/registry.py``, so the repo root is four parents
+    up; an installed, non-editable package has no repo, so the k8s pods set
+    ``SAGA_CONFIG_DIR`` to the mounted ConfigMap).
     """
     env = os.environ.get("SAGA_CONFIG_DIR")
     if env:
         return Path(env)
-    return Path(__file__).resolve().parents[3] / "config"
+    return Path(__file__).resolve().parents[3] / "deploy" / "k8s" / "config"
 
 
 class ConfigRegistry:
diff --git a/src/saga/gateway/config.py b/src/saga/gateway/config.py
index f38dbdb..d1348c3 100644
--- a/src/saga/gateway/config.py
+++ b/src/saga/gateway/config.py
@@ -160,7 +160,7 @@ class Settings(BaseSettings):
 
     # --- Config registry root ----------------------------------------
     # Where ConfigRegistry.load() looks for embeddings/collections/bots. None
-    # -> the registry's own default (repo config/ dir). Prefixed to disambiguate
+    # -> the registry's own default (the repo's deploy/k8s/config/). Prefixed to disambiguate
     # from any host CONFIG_DIR.
     config_dir: str | None = Field(
         default=None,
@@ -197,7 +197,7 @@ class Settings(BaseSettings):
     # half the latency (27 vs 58 ms median on 8,467 chunks).
     retrieval_sparse_mode: Literal["all_terms", "any_terms"] = "all_terms"
     retrieval_sparse_max_terms: int = Field(default=16, ge=1)
-    # The dense arm compares a column over 2000 dims (embedding_2048/2560/3072) at its stored
+    # The dense arm compares a column over 2000 dims (embedding_2560) at its stored
     # float32 precision by exact scan. True: cast column and query to halfvec (float16), the
     # expression a halfvec HNSW index covers; a precision loss for no index benefit, since the
     # dense arm is an exact scan anyway (retrieval._DENSE_ARM). Opt-in only.
diff --git a/src/saga/gateway/retrieval.py b/src/saga/gateway/retrieval.py
index 59118ae..1f6cd34 100644
--- a/src/saga/gateway/retrieval.py
+++ b/src/saga/gateway/retrieval.py
@@ -209,10 +209,10 @@ def _validate_column(column: str) -> str:
     return column
 
 # pgvector's plain vector type caps HNSW indexes at 2000 dimensions; wider columns
-# can only be indexed through a halfvec (float16) expression index (see
-# ingest/schema.sql). The dense arm is an exact scan in any case (_DENSE_ARM), so
+# can only be indexed through a halfvec (float16) expression index (Saga has none
+# since migration 0006). The dense arm is an exact scan in any case (_DENSE_ARM), so
 # by default every column is compared at its stored float32 precision. Casting the
-# column and the query to halfvec - the expression such an index covers - is an
+# column and the query to halfvec - the expression such an index would cover - is an
 # explicit opt-in (settings.retrieval_dense_halfvec) that trades precision away.
 _VECTOR_HNSW_MAX_DIM = 2000
 
@@ -220,7 +220,7 @@ _VECTOR_HNSW_MAX_DIM = 2000
 def _dense_expr(column: str, table_alias: str = "", *, halfvec: bool | None = None) -> str:
     """Cosine-distance expression for ``column``: float32 ``vector`` arithmetic,
     or, for a column above the plain-vector HNSW limit with ``halfvec`` (default:
-    ``settings.retrieval_dense_halfvec``), the halfvec cast of its expression index.
+    ``settings.retrieval_dense_halfvec``), the halfvec cast an expression index would cover.
     The dimension is encoded in the (allowlisted) column name suffix."""
     col = f"{table_alias}{column}"
     dim = int(column.rsplit("_", 1)[1])
diff --git a/src/saga/ingest/cli.py b/src/saga/ingest/cli.py
index a528913..a660cf7 100644
--- a/src/saga/ingest/cli.py
+++ b/src/saga/ingest/cli.py
@@ -74,7 +74,7 @@ def cmd_migrate() -> None:
     envvar="SAGA_CONFIG_DIR",
     type=click.Path(file_okay=False, path_type=Path),
     default=None,
-    help="Config-mappe (default: $SAGA_CONFIG_DIR eller repoets config/).",
+    help="Config-mappe (default: $SAGA_CONFIG_DIR eller repoets deploy/k8s/config/).",
 )
 @click.option("--path", help="Kræves for --source=files: mappe der gennemløbes.")
 @click.option(
diff --git a/src/saga/ingest/migrate.py b/src/saga/ingest/migrate.py
index 7b8d188..6779b97 100644
--- a/src/saga/ingest/migrate.py
+++ b/src/saga/ingest/migrate.py
@@ -45,7 +45,7 @@ logger = logging.getLogger("saga.ingest.migrate")
 # numbered migration file; discover_migrations() enforces contiguity, and the
 # test-suite pins SCHEMA_VERSION == max(version). Bump it in the same commit
 # that adds a new migration file.
-SCHEMA_VERSION = 5
+SCHEMA_VERSION = 6
 
 _MIGRATIONS_PACKAGE = "saga.ingest.migrations"
 # NNNN_snake_case.sql — the four-digit prefix is the ordered version.
diff --git a/src/saga/ingest/migrations/0006_drop_unused_vector_columns.sql b/src/saga/ingest/migrations/0006_drop_unused_vector_columns.sql
new file mode 100644
index 0000000..236584a
--- /dev/null
+++ b/src/saga/ingest/migrations/0006_drop_unused_vector_columns.sql
@@ -0,0 +1,18 @@
+-- 0006_drop_unused_vector_columns — drop every vector column but embedding_2560.
+--
+-- None of them held a vector in production on 2026-11-25 (all 10,474 chunks, collection ai-regler-4b,
+-- are in embedding_2560), and no descriptor names them any more:
+-- * embedding_1024: the Qwen3-Embedding-0.6B collections' column until their removal on 2026-11-25
+--   (0005 dropped its HNSW index); the repo-default bge-m3 descriptor (with the repo config/
+--   directory) and the qwen3-embed-4b-d1024 measurement descriptor went with it.
+-- * embedding_2048 (0004): only the qwen3-embed-4b-d2048 measurement descriptor, removed with it.
+-- * embedding_3072 and its halfvec HNSW index: only jina-v5-small, which lived in the deleted repo
+--   config/ and bound no collection.
+-- config/models.py ALLOWED_VECTOR_COLUMNS lists embedding_2560 alone.
+-- Contract step: the code before and after this migration never reads or writes these columns
+-- (ingest and retrieval touch only the collection's descriptor column, embedding_2560).
+
+DROP INDEX IF EXISTS saga.chunks_embedding_3072_hnsw_idx;
+ALTER TABLE saga.chunks DROP COLUMN IF EXISTS embedding_1024;
+ALTER TABLE saga.chunks DROP COLUMN IF EXISTS embedding_2048;
+ALTER TABLE saga.chunks DROP COLUMN IF EXISTS embedding_3072;
diff --git a/src/saga/ingest/migrations/README.md b/src/saga/ingest/migrations/README.md
index f8ea6cf..8ca2888 100644
--- a/src/saga/ingest/migrations/README.md
+++ b/src/saga/ingest/migrations/README.md
@@ -2,7 +2,7 @@
 
 Ordered, versioned SQL migrations with a minimal, dependency-free runner (not Alembic).
 
-- Files: `NNNN_snake_case.sql`, immutable, contiguous from `0001`: `0001_baseline.sql` (extensions, `saga` schema, `documents`, `chunks` + indexes), `0002_audit_log.sql`, `0003_feedback.sql`, `0004_wide_vector_columns.sql`, `0005_drop_embedding_1024_hnsw.sql` (the 0.6B collections' HNSW index; the column stays).
+- Files: `NNNN_snake_case.sql`, immutable, contiguous from `0001`: `0001_baseline.sql` (extensions, `saga` schema, `documents`, `chunks` + indexes), `0002_audit_log.sql`, `0003_feedback.sql`, `0004_wide_vector_columns.sql`, `0005_drop_embedding_1024_hnsw.sql` (the 0.6B collections' HNSW index), `0006_drop_unused_vector_columns.sql` (`embedding_1024`, `embedding_2048`, `embedding_3072` and its HNSW index; `embedding_2560` is the one vector column left).
 - Statements are idempotent (`CREATE ... IF NOT EXISTS`, `DROP ... IF EXISTS`) and tracked, so applying to a partially built DB is safe.
 - `saga.schema_migrations (version, name, checksum, applied_at)` records applied files. The runner ensures the table, reads applied `{version: checksum}`, refuses to run if an applied file's checksum changed (add a new migration instead), then applies pending files in order, each in its own transaction together with its tracking row. Re-running is a no-op.
 
diff --git a/src/saga/ingest/schema.sql b/src/saga/ingest/schema.sql
index ded6873..e09904e 100644
--- a/src/saga/ingest/schema.sql
+++ b/src/saga/ingest/schema.sql
@@ -3,15 +3,15 @@
 -- The schema is applied by the ordered migrations in ingest/migrations/ (run
 -- by `saga-ingest migrate` / init-db). 0001_baseline.sql + 0002_audit_log.sql
 -- + 0003_feedback.sql + 0004_wide_vector_columns.sql, less what
--- 0005_drop_embedding_1024_hnsw.sql drops, are exactly the objects below (a
--- parity test pins this; 0004 adds its columns after `ts`). Do NOT edit to
--- change the schema — add a new numbered migration.
+-- 0005_drop_embedding_1024_hnsw.sql and 0006_drop_unused_vector_columns.sql
+-- drop, are exactly the objects below (a parity test pins this; 0004 adds its
+-- columns after `ts`). Do NOT edit to change the schema — add a new numbered
+-- migration.
 --
--- A chunk stores its vector in exactly one of the explicit dimension-named
--- columns (embedding_1024, embedding_2048, embedding_2560, embedding_3072),
--- chosen by the collection's EmbeddingDescriptor.column — the single source of
--- truth shared by ingest and retrieval. There is deliberately no
--- dimension-agnostic column.
+-- A chunk stores its vector in the explicit dimension-named column
+-- embedding_2560, named by the collection's EmbeddingDescriptor.column — the
+-- single source of truth shared by ingest and retrieval. There is deliberately
+-- no dimension-agnostic column.
 
 CREATE EXTENSION IF NOT EXISTS vector;
 CREATE EXTENSION IF NOT EXISTS pg_trgm;
@@ -42,22 +42,12 @@ CREATE TABLE IF NOT EXISTS saga.chunks (
     chunk_index    INT         NOT NULL,
     text           TEXT        NOT NULL,
     metadata       JSONB       NOT NULL DEFAULT '{}'::jsonb,
-    embedding_1024 VECTOR(1024),   -- 0005: no index (exact scan)
-    embedding_3072 VECTOR(3072),
-    embedding_2048 VECTOR(2048),   -- 0004: Qwen3-Embedding-4B at 2048 dims (no index: exact scan)
-    embedding_2560 VECTOR(2560),   -- 0004: Qwen3-Embedding-4B native (no index: exact scan)
-    ts             TSVECTOR    GENERATED ALWAYS AS (to_tsvector('danish', text)) STORED
+    ts             TSVECTOR    GENERATED ALWAYS AS (to_tsvector('danish', text)) STORED,
+    embedding_2560 VECTOR(2560)    -- 0004: Qwen3-Embedding-4B native (no index: exact scan)
 );
 
 CREATE INDEX IF NOT EXISTS chunks_collection_idx   ON saga.chunks (collection);
 CREATE INDEX IF NOT EXISTS chunks_document_id_idx  ON saga.chunks (document_id);
--- pgvector's plain vector type caps HNSW indexes at 2000 dimensions, so the
--- 3072-dim column is indexed through a halfvec expression index (halfvec
--- supports up to 4000 dims). The retrieval SQL casts with the exact same
--- expression so the planner can use this index — see gateway/retrieval.py.
-CREATE INDEX IF NOT EXISTS chunks_embedding_3072_hnsw_idx
-    ON saga.chunks USING hnsw ((embedding_3072::halfvec(3072)) halfvec_cosine_ops)
-    WHERE embedding_3072 IS NOT NULL;
 CREATE INDEX IF NOT EXISTS chunks_ts_gin_idx
     ON saga.chunks USING gin (ts);
 
diff --git a/tests/README.md b/tests/README.md
index 3b13aee..84d3842 100644
--- a/tests/README.md
+++ b/tests/README.md
@@ -23,7 +23,7 @@ Opsætning af venv: [`README.md#kør-lokalt`](../README.md#kør-lokalt).
 
 CI installerer slanke deps (ingen torch, `nemoguardrails` eller Presidio; se `ci.yml`). Med `uv sync --all-extras` er NeMo installeret lokalt, og de tests der forventer at NeMo mangler (`test_guardrails_service.py`, fx `*_without_nemo`) fejler derfor. Kør dem uden extras, eller ignorér de fejl.
 
-`unit/test_embedding_parity.py` sikrer for hver collection at kolonnen ingest skriver (`store.resolve_column`) er den samme som retrieval interpolerer i hybrid-SQL (`build_hybrid_sql`), på både repo-config og en syntetisk 3072-dim collection.
+`unit/test_embedding_parity.py` sikrer for hver collection at kolonnen ingest skriver (`store.resolve_column`) er den samme som retrieval interpolerer i hybrid-SQL (`build_hybrid_sql`), på både den leverede config (`deploy/k8s/config/`) og en syntetisk collection på en anden, kun test-tilladt kolonne.
 
 ## Chunkkvalitet efter hver embedding
 
diff --git a/tests/conftest.py b/tests/conftest.py
index 40c6f6c..ecd9f30 100644
--- a/tests/conftest.py
+++ b/tests/conftest.py
@@ -24,7 +24,7 @@ import os
 import httpx
 import pytest
 
-# The two bots Saga ships (config/bots/). Integration + smoke tests target these
+# The two bots Saga ships (deploy/k8s/config/bots/). Integration + smoke tests target these
 # ids; keep them here so a rename is a one-line change.
 DEFAULT_BOT = "ai-regelvejleder"
 DRAFTING_BOT = "intern-ai-raadgiver"
diff --git a/tests/eval/retrieval/configs/.gitignore b/tests/eval/retrieval/configs/.gitignore
deleted file mode 100644
index f411765..0000000
--- a/tests/eval/retrieval/configs/.gitignore
+++ /dev/null
@@ -1,4 +0,0 @@
-# Genererede config-overlays fra scripts/eval-ab.sh — ikke git-sporede.
-# (Overlayet er en kopi af repoets config/ + en A/B-collection; regenereres.)
-*
-!.gitignore
diff --git a/tests/eval/retrieval/eval.py b/tests/eval/retrieval/eval.py
index 593ea55..42999e0 100755
--- a/tests/eval/retrieval/eval.py
+++ b/tests/eval/retrieval/eval.py
@@ -1,7 +1,7 @@
 #!/usr/bin/env python3
 """Deterministic retrieval-evaluering for Saga's ``ai-regler-4b``-korpus.
 
-Formål: vælge embedder (bge-m3 1024 vs. Jina 3072) og reranker-konfiguration
+Formål: sammenligne embedding-descriptorer og reranker-konfiguration
 (none | local | remote) på TAL i stedet for fornemmelser. Ingen LLM-kald — kun
 embedding + hybrid retrieval + (valgfri) rerank, scoret mod det DB-grundede
 golden-sæt i ``golden-retrieval.yaml``.
@@ -727,12 +727,6 @@ def main(argv: list[str] | None = None) -> int:
 
     if args.config_dir:
         os.environ["SAGA_CONFIG_DIR"] = args.config_dir
-    elif not os.environ.get("SAGA_CONFIG_DIR"):
-        # Uden valgt registry: repoets config/ (lokalt seedede collections, fx ai-regler på bge-m3),
-        # medmindre et run vælger en collection kun produktionsregistret kender (default ai-regler-4b).
-        local = yaml.safe_load((_HERE.parents[2] / "config" / "collections.yaml").read_text(encoding="utf-8"))
-        if any(r.collection not in (local or {}) for r in runs):
-            os.environ["SAGA_CONFIG_DIR"] = str(_HERE.parents[2] / "deploy" / "k8s" / "config")
 
     readiness: dict[str, Any] | None = None
     if not args.no_corpus_filter:
diff --git a/tests/eval/retrieval/runs.example.yaml b/tests/eval/retrieval/runs.example.yaml
index 9aaf06d..bfe5336 100644
--- a/tests/eval/retrieval/runs.example.yaml
+++ b/tests/eval/retrieval/runs.example.yaml
@@ -15,20 +15,20 @@
 #   reranker_*  : kun for reranker=remote — kontrakt med den remote backend
 #                 (SAGA_RERANKER_ENDPOINT/MODEL/API_KEY).
 runs:
-  - name: bge-m3-none
-    collection: ai-regler
+  - name: d2560-none
+    collection: ai-regler-4b
     reranker: none
     top_k: 10
 
-  - name: bge-m3-local-rerank
-    collection: ai-regler
+  - name: d2560-local-rerank
+    collection: ai-regler-4b
     reranker: local
     top_k: 10
 
   # Remote reranker (saga.policy.reranker); kræver at endpointet er nåbar.
   # Fjern kommentaren for at måle den med.
-  # - name: bge-m3-remote-rerank
-  #   collection: ai-regler
+  # - name: d2560-remote-rerank
+  #   collection: ai-regler-4b
   #   reranker: remote
   #   top_k: 10
   #   reranker_endpoint: http://ai-infer3:8001/v1/rerank
diff --git a/tests/integration/test_ingest_quality.py b/tests/integration/test_ingest_quality.py
index fc04dff..03e6d7d 100644
--- a/tests/integration/test_ingest_quality.py
+++ b/tests/integration/test_ingest_quality.py
@@ -85,9 +85,9 @@ def isolated_database(monkeypatch):
 
 @pytest.fixture
 def scenario(tmp_path, monkeypatch, isolated_database):
-    registry = ConfigRegistry.load(ROOT / "config")
-    descriptor = registry.embedding_for_collection("ai-regler")
-    fixture = build_quality_fixture(tmp_path, descriptor)
+    registry = ConfigRegistry.load(ROOT / "deploy" / "k8s" / "config")
+    descriptor = registry.embedding_for_collection("ai-regler-4b")
+    fixture = build_quality_fixture(tmp_path, descriptor, "ai-regler-4b")
     calls = []
 
     def fixture_vectors(texts, descriptor, *, purpose):
@@ -101,7 +101,7 @@ def scenario(tmp_path, monkeypatch, isolated_database):
         return result
 
     monkeypatch.setattr(quality_run, "embed_texts", fixture_vectors)
-    options = {"descriptor": descriptor, "collection": "ai-regler", "registry": registry,
+    options = {"descriptor": descriptor, "collection": "ai-regler-4b", "registry": registry,
                "contract_path": fixture["contract_path"], "report_path": tmp_path / "report.json"}
     return fixture, options, calls
 
@@ -215,7 +215,7 @@ def test_real_locator_ignores_generated_title_matches(scenario):
     write_semantic_proofs(fixture["contract_path"], changed[:1])
     quality_run.run_quality_ingest(changed, **options)
     hits = _locate_sync(
-        collection="ai-regler", doc=HTML_URI, pattern=r"Afsnit 4\s+Niveauer", after=0,
+        collection="ai-regler-4b", doc=HTML_URI, pattern=r"Afsnit 4\s+Niveauer", after=0,
     )
     assert len(hits) == 1
     assert merge_spans(hits)[0].strip() == HTML_HEADING_4 + "\n\n" + HTML_TABLE
@@ -238,19 +238,19 @@ def test_real_locator_skips_quoted_amendment_anchor(isolated_database):
         quoted=[(start, start + len(AMENDMENT_QUOTED))],
     )
     chunks = chunk_document(AMENDMENT_TEXT, shape, 4096, 0)
-    descriptor = ConfigRegistry.load(ROOT / "config").embedding_for_collection("ai-regler")
+    descriptor = ConfigRegistry.load(ROOT / "deploy" / "k8s" / "config").embedding_for_collection("ai-regler-4b")
     vectors = np.zeros((len(chunks), descriptor.dimension), dtype=np.float32)
     vectors[:, 0] = 1
     with db.get_conn() as conn:
         upsert_document(
-            conn=conn, pipeline_id="locator-fixture", quality_proof={}, collection="ai-regler",
+            conn=conn, pipeline_id="locator-fixture", quality_proof={}, collection="ai-regler-4b",
             source="synthetic", source_uri="synthetic-amendment", title="Syntetisk ændring",
             text=AMENDMENT_TEXT, chunks=[chunk.text for chunk in chunks],
             chunk_metadata=[chunk.metadata(AMENDMENT_TEXT) for chunk in chunks],
             embeddings=vectors, descriptor=descriptor,
         )
         conn.commit()
-    hits = _locate_sync(collection="ai-regler", doc="synthetic-amendment",
+    hits = _locate_sync(collection="ai-regler-4b", doc="synthetic-amendment",
                         pattern=r"(?m)^Artikel 3$", after=0)
     assert merge_spans(hits)[0] == AMENDMENT_ARTICLE3
 
@@ -353,8 +353,8 @@ def test_test_only_semantic_evidence_is_audited_read_only_and_never_promoted(sce
 def test_real_cli_surface_reports_quality_and_promotes_fixture(scenario, tmp_path):
     fixture, options, _ = scenario
     result = CliRunner().invoke(main, [
-        "run", "--source", "files", "--collection", "ai-regler",
-        "--path", str(tmp_path / "corpus"), "--config-dir", str(ROOT / "config"),
+        "run", "--source", "files", "--collection", "ai-regler-4b",
+        "--path", str(tmp_path / "corpus"), "--config-dir", str(ROOT / "deploy" / "k8s" / "config"),
         "--quality-contract", str(fixture["contract_path"]),
         "--quality-report", str(options["report_path"]),
     ])
@@ -461,7 +461,7 @@ def test_partial_session_rechecks_untouched_documents(scenario, mutation):
     with db.get_conn() as conn:
         document_id = conn.execute("SELECT id FROM saga.documents WHERE source_uri = %s", (untouched.source_uri,)).fetchone()["id"]
         if mutation == "zero_vector":
-            conn.execute("UPDATE saga.chunks SET embedding_1024 = %s WHERE document_id = %s",
+            conn.execute("UPDATE saga.chunks SET embedding_2560 = %s WHERE document_id = %s",
                          (np.zeros(options["descriptor"].dimension, dtype=np.float32), document_id))
         elif mutation == "missing_row":
             conn.execute("DELETE FROM saga.chunks WHERE document_id = %s", (document_id,))
@@ -556,8 +556,8 @@ def test_cli_multiple_sources_promote_together_or_not_at_all(scenario, monkeypat
     monkeypatch.setattr(sources, "build_source", lambda name, *_args, **_kwargs:
                         SimpleNamespace(iter_documents=lambda: iter([d for d in documents if d.source == name])))
     result = CliRunner().invoke(main, [
-        "run", "--source", "files", "--source", "web", "--collection", "ai-regler",
-        "--config-dir", str(ROOT / "config"), "--quality-contract", str(fixture["contract_path"]),
+        "run", "--source", "files", "--source", "web", "--collection", "ai-regler-4b",
+        "--config-dir", str(ROOT / "deploy" / "k8s" / "config"), "--quality-contract", str(fixture["contract_path"]),
         "--quality-report", str(options["report_path"]),
     ])
     report = json.loads(options["report_path"].read_text())
@@ -639,12 +639,12 @@ def test_unexpected_resulting_inventory_blocks_promotion(scenario, mutation):
         foreign_id = conn.execute(
             """INSERT INTO saga.documents (collection, source, source_uri, content_hash, metadata)
                VALUES (%s, 'files', 'unlisted-source.md', %s, '{}') RETURNING id""",
-            ("ai-regler" if mutation == "extra_document" else "regelkompas", "0" * 64),
+            ("ai-regler-4b" if mutation == "extra_document" else "regelkompas", "0" * 64),
         ).fetchone()["id"]
         if mutation == "foreign_chunk":
             conn.execute(
-                """INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, embedding_1024)
-                   SELECT %s, 'ai-regler', 0, text, metadata, embedding_1024 FROM saga.chunks LIMIT 1""",
+                """INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, embedding_2560)
+                   SELECT %s, 'ai-regler-4b', 0, text, metadata, embedding_2560 FROM saga.chunks LIMIT 1""",
                 (foreign_id,),
             )
     before = _snapshot()
@@ -1024,7 +1024,7 @@ def test_frozen_policy_lets_a_proven_repair_exceed_the_chunk_target(scenario):
 
 # --- staging-test mode: test-only evidence, written to <collection>-staging-test, never promoted ---
 
-STAGING = "ai-regler-staging-test"
+STAGING = "ai-regler-4b-staging-test"
 
 
 def _test_only(fixture, **semantic) -> None:
@@ -1079,7 +1079,7 @@ def test_staging_run_writes_test_only_labels_and_receipts_and_holds_and_continue
 
 
 @pytest.mark.parametrize(("collection", "staging", "code"), [
-    ("ai-regler", True, "staging_collection"),                       # staging without the suffix
+    ("ai-regler-4b", True, "staging_collection"),                    # staging without the suffix
     ("other-staging-test", True, "staging_collection"),              # suffix on another collection
     (STAGING, False, "staging_collection"),                          # a promoting run on a suffixed collection
 ])
@@ -1157,7 +1157,7 @@ def test_stored_test_only_rows_fail_a_promoting_audit_and_a_live_run_is_unaffect
     staged = _snapshot()
     report = quality_run.run_quality_ingest(fixture["documents"], **options)
     assert report.promoted is True and report.status() == "pass"
-    assert _collections() == {STAGING, "ai-regler"}
+    assert _collections() == {STAGING, "ai-regler-4b"}
     with db.get_conn() as conn:
         rows = conn.execute("SELECT jsonb_agg(to_jsonb(d) ORDER BY id) AS d FROM saga.documents d "
                             "WHERE collection = %s", (STAGING,)).fetchone()["d"]
@@ -1167,10 +1167,10 @@ def test_stored_test_only_rows_fail_a_promoting_audit_and_a_live_run_is_unaffect
 def test_cli_staging_flag_and_suffix_go_together(scenario, tmp_path):
     fixture, options, _ = scenario
     _test_only(fixture)
-    base = ["run", "--source", "files", "--path", str(tmp_path / "corpus"), "--config-dir", str(ROOT / "config"),
+    base = ["run", "--source", "files", "--path", str(tmp_path / "corpus"), "--config-dir", str(ROOT / "deploy" / "k8s" / "config"),
             "--quality-contract", str(fixture["contract_path"]), "--quality-report", str(options["report_path"])]
-    for extra in (["--collection", STAGING], ["--collection", "ai-regler", "--staging-test"],
-                  ["--collection", "ai-regler", "--allow-oversized-atomic"]):
+    for extra in (["--collection", STAGING], ["--collection", "ai-regler-4b", "--staging-test"],
+                  ["--collection", "ai-regler-4b", "--allow-oversized-atomic"]):
         result = CliRunner().invoke(main, [*base, *extra])
         assert result.exit_code == 2, result.output  # usage error before any registry or model access
     result = CliRunner().invoke(main, [*base, "--collection", STAGING, "--staging-test"])
@@ -1380,8 +1380,8 @@ def test_cli_exit_status_makes_holds_impossible_to_miss(scenario, tmp_path):
     _hold_pdf(fixture)
     _save(fixture, {**_contract(fixture), "on_held": "skip_and_report", "max_held_documents": 1})
     result = CliRunner().invoke(main, [
-        "run", "--source", "files", "--collection", "ai-regler", "--path", str(tmp_path / "corpus"),
-        "--config-dir", str(ROOT / "config"), "--quality-contract", str(fixture["contract_path"]),
+        "run", "--source", "files", "--collection", "ai-regler-4b", "--path", str(tmp_path / "corpus"),
+        "--config-dir", str(ROOT / "deploy" / "k8s" / "config"), "--quality-contract", str(fixture["contract_path"]),
         "--quality-report", str(options["report_path"])])
     assert result.exit_code == 3, result.output + repr(result.exception)
     assert "HOLDT TILBAGE" in result.output and "GENNEMFØRT MED TILBAGEHOLDTE DOKUMENTER" in result.output
@@ -1658,7 +1658,7 @@ def _no_reranker_registry(tmp_path):
     import yaml
 
     root = tmp_path / "config-no-reranker"
-    shutil.copytree(ROOT / "config", root)
+    shutil.copytree(ROOT / "deploy" / "k8s" / "config", root)
     path = root / "bots" / "ai-regelvejleder.yaml"
     bot = yaml.safe_load(path.read_text(encoding="utf-8"))
     bot.setdefault("retrieval", {})["use_reranker"] = False
diff --git a/tests/integration/test_provision_lookup_db.py b/tests/integration/test_provision_lookup_db.py
index 348ce7c..b1a5544 100644
--- a/tests/integration/test_provision_lookup_db.py
+++ b/tests/integration/test_provision_lookup_db.py
@@ -22,7 +22,7 @@ from saga.shared import db
 pytestmark = pytest.mark.integration
 isolated_database = ingest_tests.isolated_database
 
-COLLECTION = "ai-regler"
+COLLECTION = "ai-regler-4b"
 ACT_ID = "(EU) 2099/7"
 ADOPTED = "http://publications.europa.eu/resource/celex/32099R0007"
 CONSOLIDATED = "http://publications.europa.eu/resource/celex/02099R0007-20991231"
@@ -60,7 +60,7 @@ def _act(version: str) -> tuple[str, list]:
 
 
 def _store(source_uri: str, version: str, metadata: dict, offset: int) -> list[int]:
-    descriptor = ingest_tests.ConfigRegistry.load(ingest_tests.ROOT / "config").embedding_for_collection(COLLECTION)
+    descriptor = ingest_tests.ConfigRegistry.load(ingest_tests.ROOT / "deploy" / "k8s" / "config").embedding_for_collection(COLLECTION)
     text, chunks = _act(version)
     vectors = np.zeros((len(chunks), descriptor.dimension), np.float32)
     for i in range(len(chunks)):
@@ -106,11 +106,11 @@ def test_versions_without_the_validity_filter_the_act_is_ambiguous(act):
 
 
 def _search(lookup_ids, mode: str, validity: str = "current") -> list[int]:
-    query = np.zeros(1024, np.float32)
+    query = np.zeros(2560, np.float32)
     query[500] = 1.0  # close to no chunk
     rows = retrieval._hybrid_search_sync(
         collection=COLLECTION, query="Hvad kræver prøveforordningen artikel 2?", embedding=query,
-        column="embedding_1024", fuse_top=6, validity=validity, lookup_ids=lookup_ids, lookup=mode)
+        column="embedding_2560", fuse_top=6, validity=validity, lookup_ids=lookup_ids, lookup=mode)
     return [r["chunk_id"] for r in rows]
 
 
diff --git a/tests/integration/test_query_instruction_db.py b/tests/integration/test_query_instruction_db.py
index 3a60f86..e48f94a 100644
--- a/tests/integration/test_query_instruction_db.py
+++ b/tests/integration/test_query_instruction_db.py
@@ -4,7 +4,9 @@ make the stored vectors stale: the quality run's ``model_fingerprint`` (descript
 ``query_prefix``, model revision, tokenizer) and the reuse key built from it stay the same, and
 only the query (probe) vectors are recomputed. The frozen quality contract does bind the prefix
 (``descriptor_sha256``, ``embedding.query_prefix``: probe query token budgets), so it is
-re-frozen together with the descriptor. Isolated database per case (SAGA_QUALITY_TEST_DSN)."""
+re-frozen together with the descriptor. The production descriptor (qwen3-embed-4b-d2560) already
+carries the instruction, so each case starts from that descriptor with it switched off.
+Isolated database per case (SAGA_QUALITY_TEST_DSN)."""
 
 from __future__ import annotations
 
@@ -25,27 +27,41 @@ INSTRUCTION = ("Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse
                "EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:")
 
 
+def _freeze(fixture, descriptor):
+    contract = json.loads(fixture["contract_path"].read_text())
+    contract["descriptor_sha256"] = descriptor_digest(descriptor)
+    contract["embedding"]["query_prefix"] = descriptor.query_prefix or ""
+    fixture["contract_path"].write_text(json.dumps(contract))
+
+
+@pytest.fixture
+def instruction_off(scenario):
+    """``test_ingest_quality``'s scenario with the query instruction off (descriptor and contract)."""
+    fixture, options, calls = scenario
+    assert options["descriptor"].query_prefix == INSTRUCTION
+    descriptor = options["descriptor"].model_copy(update={"query_prefix": None})
+    _freeze(fixture, descriptor)
+    return fixture, {**options, "descriptor": descriptor}, calls
+
+
 def _stored():
     with db.get_conn() as conn:
         return conn.execute("""
             SELECT (SELECT jsonb_agg(jsonb_build_object('id', c.id, 'text', c.text, 'metadata', c.metadata,
-                                                        'vector', c.embedding_1024::text) ORDER BY c.id)
+                                                        'vector', c.embedding_2560::text) ORDER BY c.id)
                     FROM saga.chunks c) AS chunks,
                    (SELECT jsonb_agg(d.metadata->'_quality'->'model_fingerprint' ORDER BY d.id)
                     FROM saga.documents d) AS fingerprints""").fetchone()
 
 
-def test_turning_on_a_query_instruction_reembeds_no_passage(scenario, monkeypatch):
-    fixture, options, calls = scenario
+def test_turning_on_a_query_instruction_reembeds_no_passage(instruction_off, monkeypatch):
+    fixture, options, calls = instruction_off
     first = quality_run.run_quality_ingest(fixture["documents"], **options)
     assert first.promoted is True
     before = _stored()
 
     descriptor = options["descriptor"].model_copy(update={"query_prefix": INSTRUCTION})
-    contract = json.loads(fixture["contract_path"].read_text())
-    contract["descriptor_sha256"] = descriptor_digest(descriptor)
-    contract["embedding"]["query_prefix"] = INSTRUCTION
-    fixture["contract_path"].write_text(json.dumps(contract))
+    _freeze(fixture, descriptor)
     seen = []
     embed = quality_run.embed_texts
 
@@ -62,8 +78,8 @@ def test_turning_on_a_query_instruction_reembeds_no_passage(scenario, monkeypatc
     assert _stored() == before  # same vectors, texts, metadata and model fingerprints
 
 
-def test_the_frozen_contract_still_binds_the_query_instruction(scenario):
-    fixture, options, calls = scenario
+def test_the_frozen_contract_still_binds_the_query_instruction(instruction_off):
+    fixture, options, calls = instruction_off
     quality_run.run_quality_ingest(fixture["documents"], **options)
     descriptor = options["descriptor"].model_copy(update={"query_prefix": INSTRUCTION})
     calls.clear()
diff --git a/tests/integration/test_sparse_mode_db.py b/tests/integration/test_sparse_mode_db.py
index e0db356..b3c7489 100644
--- a/tests/integration/test_sparse_mode_db.py
+++ b/tests/integration/test_sparse_mode_db.py
@@ -16,7 +16,7 @@ from saga.shared import db
 pytestmark = pytest.mark.integration
 isolated_database = ingest_tests.isolated_database
 
-COLLECTION = "ai-regler"
+COLLECTION = "ai-regler-4b"
 TEXTS = [
     ("Artikel 22. Den registrerede har ret til ikke at være genstand for en afgørelse, der alene er "
      "baseret på automatisk behandling, herunder profilering."),
@@ -36,10 +36,10 @@ def chunks(isolated_database):
             (COLLECTION, "0" * 64)).fetchone()["id"]
         ids = []
         for i, text in enumerate(TEXTS):
-            vec = np.zeros(1024, np.float32)
+            vec = np.zeros(2560, np.float32)
             vec[i] = 1.0
             ids.append(conn.execute(
-                "INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, embedding_1024)"
+                "INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, embedding_2560)"
                 " VALUES (%s, %s, %s, %s, '{}', %s) RETURNING id", (doc, COLLECTION, i, text, vec)).fetchone()["id"])
         conn.commit()
     return ids
@@ -90,12 +90,12 @@ def test_a_query_without_lexemes_gives_an_empty_arm_without_error(chunks, query)
 
 
 def test_the_hybrid_search_runs_in_both_modes(chunks, monkeypatch):
-    query = np.zeros(1024, np.float32)
+    query = np.zeros(2560, np.float32)
     query[1] = 1.0  # dense favours chunk 2; the keyword arm favours chunk 1
     for mode, expect_sparse in (("all_terms", False), ("any_terms", True)):
         monkeypatch.setattr(settings, "retrieval_sparse_mode", mode)
         hits = retrieval._hybrid_search_sync(collection=COLLECTION, query=QUESTION, embedding=query,
-                                             column="embedding_1024", fuse_top=10)
+                                             column="embedding_2560", fuse_top=10)
         ids = [h["chunk_id"] for h in hits]
         assert ids[0] == chunks[1] if not expect_sparse else chunks[0] in ids[:2]
         rrf = {h["chunk_id"]: float(h["rrf_score"]) for h in hits}
diff --git a/tests/integration/test_unit_expansion_db.py b/tests/integration/test_unit_expansion_db.py
index 3438c09..1796033 100644
--- a/tests/integration/test_unit_expansion_db.py
+++ b/tests/integration/test_unit_expansion_db.py
@@ -40,7 +40,7 @@ pytestmark = pytest.mark.integration
 isolated_database = ingest_tests.isolated_database
 scenario = ingest_tests.scenario
 
-COLLECTION = "ai-regler"
+COLLECTION = "ai-regler-4b"
 
 
 @pytest.fixture
@@ -95,7 +95,7 @@ def labelled_pdf(scenario):
 
 def _store(*, source: str, source_uri: str, title: str, text: str, chunks: list, labels: list[dict] | None):
     """Write one document the way a promoted ingest does (``store.upsert_document``)."""
-    descriptor = ingest_tests.ConfigRegistry.load(ingest_tests.ROOT / "config").embedding_for_collection(COLLECTION)
+    descriptor = ingest_tests.ConfigRegistry.load(ingest_tests.ROOT / "deploy" / "k8s" / "config").embedding_for_collection(COLLECTION)
     metadata = []
     for i, chunk in enumerate(chunks):
         meta = chunk.metadata(text)
diff --git a/tests/integration/test_wide_vector_columns_db.py b/tests/integration/test_vector_column_db.py
similarity index 60%
rename from tests/integration/test_wide_vector_columns_db.py
rename to tests/integration/test_vector_column_db.py
index 68cf279..ad8b8e9 100644
--- a/tests/integration/test_wide_vector_columns_db.py
+++ b/tests/integration/test_vector_column_db.py
@@ -1,7 +1,7 @@
-"""Wide vector columns (migration 0004): the ingest store writes a qwen3-embed-4b-d2048/-d2560
-descriptor's vectors into embedding_2048/embedding_2560 exactly, and the gateway's hybrid SQL
-ranks them at float32 by exact scan (the halfvec cast only on opt-in). Isolated database per case
-(SAGA_QUALITY_TEST_DSN); no model, no network."""
+"""The vector column after migration 0006: embedding_2560 is the only one left. The ingest store
+writes a qwen3-embed-4b-d2560 descriptor's vectors into embedding_2560 exactly, and the gateway's
+hybrid SQL ranks them at float32 by exact scan (the halfvec cast only on opt-in). Isolated
+database per case (SAGA_QUALITY_TEST_DSN); no model, no network."""
 
 from __future__ import annotations
 
@@ -20,7 +20,7 @@ from saga.shared import db
 pytestmark = pytest.mark.integration
 isolated_database = ingest_tests.isolated_database
 ROOT = Path(__file__).resolve().parents[2]
-COLLECTION = "wide-test"
+COLLECTION = "vector-test"
 
 
 def _vectors(n: int, seed: int) -> np.ndarray:
@@ -28,21 +28,30 @@ def _vectors(n: int, seed: int) -> np.ndarray:
     return native / np.linalg.norm(native, axis=1, keepdims=True)
 
 
-@pytest.mark.parametrize("width", [2048, 2560])
-def test_wide_columns_store_exactly_and_rank_at_float32(isolated_database, width):
-    assert migrate.current_db_version() == migrate.SCHEMA_VERSION >= 4
-    descriptor = ConfigRegistry.load(ROOT / "deploy/k8s/config").embedding(f"qwen3-embed-4b-d{width}")
-    native = _vectors(40, seed=width)
-    stored = _finalize(native, descriptor)  # what the client hands ingest
+def test_migrations_leave_only_the_2560_vector_column(isolated_database):
+    assert migrate.current_db_version() == migrate.SCHEMA_VERSION == 6
+    with db.get_conn() as conn:
+        version = conn.execute("SELECT max(version) AS v FROM saga.schema_migrations").fetchone()["v"]
+        columns = {r["column_name"] for r in conn.execute(
+            "SELECT column_name FROM information_schema.columns "
+            "WHERE table_schema = 'saga' AND table_name = 'chunks' AND column_name LIKE 'embedding%'")}
+    assert version == 6
+    assert columns == {"embedding_2560"}
+
+
+def test_2560_column_stores_exactly_and_ranks_at_float32(isolated_database):
+    descriptor = ConfigRegistry.load(ROOT / "deploy" / "k8s" / "config").embedding("qwen3-embed-4b-d2560")
+    assert descriptor.column == "embedding_2560"
+    stored = _finalize(_vectors(40, seed=2560), descriptor)  # what the client hands ingest
     chunks = [f"Artikel {i}. Tekst {i}" for i in range(len(stored))]
     with db.get_conn() as conn:
         store.upsert_document(conn=conn, pipeline_id="p", quality_proof={}, collection=COLLECTION, source="test",
                               source_uri="https://example.test/a", title="A", text="\n".join(chunks), chunks=chunks,
                               embeddings=stored, descriptor=descriptor)
         conn.commit()
-        rows = conn.execute(f"SELECT chunk_index, embedding_{width}::real[] AS e, embedding_1024 IS NULL AS no1024 "
+        rows = conn.execute("SELECT chunk_index, embedding_2560::real[] AS e "
                             "FROM saga.chunks ORDER BY chunk_index").fetchall()
-    assert len(rows) == len(chunks) and all(r["no1024"] for r in rows)
+    assert len(rows) == len(chunks)
     assert np.array_equal(np.asarray([r["e"] for r in rows], dtype=np.float32), stored)
 
     query = _finalize(_vectors(1, seed=7), descriptor)[0]
diff --git a/tests/quality_fixtures.py b/tests/quality_fixtures.py
index bbea0cc..106c983 100644
--- a/tests/quality_fixtures.py
+++ b/tests/quality_fixtures.py
@@ -757,7 +757,7 @@ def semantic_proof(contract_path: Path, source_uri: str) -> dict:
 
 
 def build_quality_fixture(tmp_path: Path, descriptor: EmbeddingDescriptor,
-                          collection: str = "ai-regler") -> dict:
+                          collection: str = "ai-regler-4b") -> dict:
     """Write the synthetic corpus, tokenizer, semantic evidence and contract under ``tmp_path``.
 
     Returns ``documents`` (the frozen inventory, as extracted by the real parsers),
diff --git a/tests/unit/experts_config.py b/tests/unit/experts_config.py
new file mode 100644
index 0000000..6717bab
--- /dev/null
+++ b/tests/unit/experts_config.py
@@ -0,0 +1,28 @@
+"""The mixture-of-experts pilot's collections as a test fixture (until S6 retires the route code).
+
+Production serves no expert collection any more (deleted 2026-11-25; deploy/k8s/config has none), but
+``POST /v1/applicability/experts`` and its ingest guard still exist, so their tests read a copy of the
+deployed config with the three pilot collections added, bound to the deployed embedder."""
+
+from __future__ import annotations
+
+import shutil
+from pathlib import Path
+
+import yaml
+
+from saga.gateway.applicability.experts.registry import EXPERTS
+
+DEPLOY_CONFIG = Path(__file__).resolve().parents[2] / "deploy" / "k8s" / "config"
+EMBEDDING = "qwen3-embed-4b-d2560"
+
+
+def experts_config(root: Path) -> Path:
+    """Copy deploy/k8s/config to ``root`` and add one collection per pilot expert; returns ``root``."""
+    shutil.copytree(DEPLOY_CONFIG, root)
+    path = root / "collections.yaml"
+    collections = yaml.safe_load(path.read_text(encoding="utf-8"))
+    for expert in EXPERTS:
+        collections[expert.collection] = {"embedding": EMBEDDING, "description": f"Ekspert - {expert.description}"}
+    path.write_text(yaml.safe_dump(collections, allow_unicode=True, sort_keys=False), encoding="utf-8")
+    return root
diff --git a/tests/unit/test_advisory.py b/tests/unit/test_advisory.py
index 0e683a4..3b2392c 100644
--- a/tests/unit/test_advisory.py
+++ b/tests/unit/test_advisory.py
@@ -20,7 +20,7 @@ from saga.config import ConfigRegistry
 from saga.gateway.prompts import build_system_message
 
 REPO_ROOT = Path(__file__).resolve().parents[2]
-REAL_CONFIG = REPO_ROOT / "config"
+REAL_CONFIG = REPO_ROOT / "deploy" / "k8s" / "config"
 
 _SOURCES = [
     {
diff --git a/tests/unit/test_applicability_logic.py b/tests/unit/test_applicability_logic.py
index 2d3f093..39d6edf 100644
--- a/tests/unit/test_applicability_logic.py
+++ b/tests/unit/test_applicability_logic.py
@@ -299,8 +299,8 @@ def test_assemble_shares_one_chunk_between_topics_and_keeps_chunks_of_one_docume
 
 
 def test_hybrid_sql_is_restricted_to_documents_only_when_asked():
-    plain = build_hybrid_sql("embedding_1024")
-    filtered = build_hybrid_sql("embedding_1024", filtered=True)
+    plain = build_hybrid_sql("embedding_2560")
+    filtered = build_hybrid_sql("embedding_2560", filtered=True)
     assert "uri_parts" not in plain
     assert "uri_parts" in filtered
     assert filtered.count("strpos(d.source_uri, p.part)") == 2  # dense and sparse arms
diff --git a/tests/unit/test_applicability_source_scope.py b/tests/unit/test_applicability_source_scope.py
index 5fe2440..935bf26 100644
--- a/tests/unit/test_applicability_source_scope.py
+++ b/tests/unit/test_applicability_source_scope.py
@@ -33,7 +33,6 @@ from saga.gateway.routes import chat as chat_module
 pytestmark = pytest.mark.unit
 
 ROOT = Path(__file__).resolve().parents[2]
-CONFIG_DIRS = {"config": "ai-regler", "deploy/k8s/config": "ai-regler-4b"}
 BOT = "ai-regelvejleder"
 CALLER = "system:serviceaccount:ai-kompas:regelkompas-web"
 SCOPE_FILTER = "d.source_uri = ANY(%(source_uris)s::text[])"
@@ -56,10 +55,9 @@ def test_the_scope_is_the_regelkompas_source_list_with_its_framework():
     expected = [(s["uri"], s["metadata"]["framework"]) for s in sources]
     assert len(expected) == 97
     assert set(_urls(ROOT / "seed/regelkompas")) == {uri for uri, _ in expected}
-    for config_dir, collection in CONFIG_DIRS.items():
-        scope = ConfigRegistry.load(ROOT / config_dir).scope("regelkompas")
-        assert [(s.uri, s.framework) for s in scope.sources] == expected, config_dir
-        assert (scope.collection, scope.validity_filter) == (collection, "current_adopted"), config_dir
+    scope = ConfigRegistry.load(ROOT / "deploy/k8s/config").scope("regelkompas")
+    assert [(s.uri, s.framework) for s in scope.sources] == expected
+    assert (scope.collection, scope.validity_filter) == ("ai-regler-4b", "current_adopted")
 
 
 def test_every_scoped_source_is_in_the_main_corpus():
@@ -76,7 +74,7 @@ def test_the_scope_ships_in_the_gateway_config_map():
 
 def test_a_source_listed_twice_or_without_a_framework_is_refused(tmp_path):
     root = tmp_path / "config"
-    shutil.copytree(ROOT / "config", root)
+    shutil.copytree(ROOT / "deploy/k8s/config", root)
     path = root / "scopes.yaml"
     text = path.read_text(encoding="utf-8")
     first = next(line for line in text.splitlines() if line.startswith("    - {uri:"))
@@ -90,7 +88,7 @@ def test_a_source_listed_twice_or_without_a_framework_is_refused(tmp_path):
 
 def test_without_scopes_yaml_there_is_no_scope(tmp_path):
     root = tmp_path / "config"
-    shutil.copytree(ROOT / "config", root)
+    shutil.copytree(ROOT / "deploy/k8s/config", root)
     (root / "scopes.yaml").unlink()
     with pytest.raises(KeyError, match="unknown scope 'regelkompas'"):
         ConfigRegistry.load(root).scope("regelkompas")
diff --git a/tests/unit/test_config.py b/tests/unit/test_config.py
index 4093970..3f22dfa 100644
--- a/tests/unit/test_config.py
+++ b/tests/unit/test_config.py
@@ -1,7 +1,7 @@
 """Unit tests for the Saga declarative config layer.
 
-No network, no DB. The happy-path tests load the real repo config/; the
-rejection tests build minimal config trees under tmp_path.
+No network, no DB. The happy-path tests load the real config (deploy/k8s/config,
+the registry's default root); the rejection tests build minimal config trees under tmp_path.
 """
 
 from __future__ import annotations
@@ -19,7 +19,7 @@ from saga.config import (
 
 # Repo root: this file is at tests/unit/test_config.py -> parents[2].
 REPO_ROOT = Path(__file__).resolve().parents[2]
-REAL_CONFIG = REPO_ROOT / "config"
+REAL_CONFIG = REPO_ROOT / "deploy" / "k8s" / "config"
 
 
 # --------------------------------------------------------------------------
@@ -27,22 +27,27 @@ REAL_CONFIG = REPO_ROOT / "config"
 # --------------------------------------------------------------------------
 
 
+def test_real_config_is_the_default_root() -> None:
+    assert ConfigRegistry.load().root.resolve() == REAL_CONFIG.resolve()
+
+
 def test_real_config_resolves_ai_regelvejleder_chain() -> None:
     reg = ConfigRegistry.load(REAL_CONFIG)
 
     bot = reg.bot("ai-regelvejleder")
-    assert bot.collection == "ai-regler"
+    assert bot.collection == "ai-regler-4b"
     assert bot.features.drafting is False
     assert bot.features.vision is True
 
     coll = reg.collection(bot.collection)
-    assert coll.embedding == "bge-m3"
+    assert coll.embedding == "qwen3-embed-4b-d2560"
 
     emb = reg.embedding_for_collection(bot.collection)
-    assert emb.name == "bge-m3"
-    assert emb.column == "embedding_1024"
-    assert emb.dimension == 1024
-    assert emb.backend == "local"
+    assert emb.name == "qwen3-embed-4b-d2560"
+    assert emb.column == "embedding_2560"
+    assert emb.dimension == 2560
+    assert emb.backend == "openai"
+    assert emb.endpoint == "http://ai3.lwa.dk:8012/v1"
 
 
 def test_real_config_uses_audience_specific_guardrail_profiles() -> None:
@@ -53,14 +58,15 @@ def test_real_config_uses_audience_specific_guardrail_profiles() -> None:
     assert citizen.guardrails.profile == "citizen-facing"
     assert internal.guardrails.profile == "internal"
     assert internal.features.drafting is True
-    assert internal.retrieval.top_k == 8
+    assert internal.retrieval.top_k == 10
+    assert internal.applicability.retrieval.top_k == 8
 
 
 def test_real_config_bots_are_stable_sorted() -> None:
     reg = ConfigRegistry.load(REAL_CONFIG)
     ids = [b.id for b in reg.bots()]
     assert ids == sorted(ids)
-    assert set(ids) == {"ai-regelvejleder", "intern-ai-raadgiver"}
+    assert set(ids) == {"ai-regelvejleder", "intern-ai-raadgiver", "raw-gemma-4-26b"}
 
 
 # --------------------------------------------------------------------------
@@ -90,22 +96,23 @@ def _build_config(
 
 # Reusable valid fragments.
 _VALID_EMBEDDINGS = """
-    bge-m3:
-      model: BAAI/bge-m3
-      backend: local
-      dimension: 1024
-      column: embedding_1024
+    qwen3-embed-4b-d2560:
+      model: qwen3-embed-4b
+      backend: openai
+      endpoint: http://embeds.test:8000/v1
+      dimension: 2560
+      column: embedding_2560
       normalize: true
 """
 
 _VALID_COLLECTIONS = """
-    ai-regler:
-      embedding: bge-m3
+    ai-regler-4b:
+      embedding: qwen3-embed-4b-d2560
       description: Test.
 """
 
 
-def _bot(bot_id: str = "test-bot", collection: str = "ai-regler", extra: str = "") -> str:
+def _bot(bot_id: str = "test-bot", collection: str = "ai-regler-4b", extra: str = "") -> str:
     return textwrap.dedent(
         f"""
         id: {bot_id}
@@ -138,7 +145,7 @@ def test_reject_unknown_embedding_ref_in_collection(tmp_path: Path) -> None:
         tmp_path,
         embeddings=_VALID_EMBEDDINGS,
         collections="""
-            ai-regler:
+            ai-regler-4b:
               embedding: no-such-embedding
               description: Test.
         """,
@@ -148,15 +155,18 @@ def test_reject_unknown_embedding_ref_in_collection(tmp_path: Path) -> None:
         ConfigRegistry.load(root)
 
 
-def test_reject_column_outside_allowlist(tmp_path: Path) -> None:
+# "embedding": column drift; embedding_1024: a column migration 0006 dropped.
+@pytest.mark.parametrize("column", ["embedding", "embedding_1024"])
+def test_reject_column_outside_allowlist(tmp_path: Path, column: str) -> None:
     root = _build_config(
         tmp_path,
-        embeddings="""
-            bge-m3:
-              model: BAAI/bge-m3
-              backend: local
+        embeddings=f"""
+            qwen3-embed-4b-d2560:
+              model: qwen3-embed-4b
+              backend: openai
+              endpoint: http://embeds.test:8000/v1
               dimension: 1024
-              column: embedding
+              column: {column}
               normalize: true
         """,
         collections=_VALID_COLLECTIONS,
@@ -170,11 +180,12 @@ def test_reject_dimension_column_mismatch(tmp_path: Path) -> None:
     root = _build_config(
         tmp_path,
         embeddings="""
-            bge-m3:
-              model: BAAI/bge-m3
-              backend: local
-              dimension: 3072
-              column: embedding_1024
+            qwen3-embed-4b-d2560:
+              model: qwen3-embed-4b
+              backend: openai
+              endpoint: http://embeds.test:8000/v1
+              dimension: 1024
+              column: embedding_2560
               normalize: true
         """,
         collections=_VALID_COLLECTIONS,
@@ -188,18 +199,14 @@ def test_reject_openai_backend_without_endpoint(tmp_path: Path) -> None:
     root = _build_config(
         tmp_path,
         embeddings="""
-            jina-v5-small:
-              model: jinaai/jina-embeddings-v5-text-small
+            qwen3-embed-4b-d2560:
+              model: qwen3-embed-4b
               backend: openai
-              dimension: 3072
-              column: embedding_3072
+              dimension: 2560
+              column: embedding_2560
               normalize: true
         """,
-        collections="""
-            ai-regler:
-              embedding: jina-v5-small
-              description: Test.
-        """,
+        collections=_VALID_COLLECTIONS,
         bots={"test-bot.yaml": _bot()},
     )
     with pytest.raises(ConfigError, match="requires an 'endpoint'"):
@@ -289,10 +296,10 @@ def test_raw_bot_loads_without_collection_or_prompt(tmp_path: Path) -> None:
         # A raw bot without its own model would silently use the RAG model.
         (_RAW_BOT, "requires an upstream"),
         # Retrieval config on a raw bot would read as if it applied.
-        (_RAW_BOT + "collection: ai-regler\n" + textwrap.dedent(_UPSTREAM), "does not use collection"),
+        (_RAW_BOT + "collection: ai-regler-4b\n" + textwrap.dedent(_UPSTREAM), "does not use collection"),
         # Upstream on a RAG bot: aux/vision side-calls would not follow it.
         (_bot(extra=_UPSTREAM), "only supported on pipeline 'raw'"),
-        (_bot().replace("collection: ai-regler\n", ""), "requires collection"),
+        (_bot().replace("collection: ai-regler-4b\n", ""), "requires collection"),
     ],
 )
 def test_reject_pipeline_misconfiguration(tmp_path: Path, yaml_text: str, error: str) -> None:
diff --git a/tests/unit/test_embedding_parity.py b/tests/unit/test_embedding_parity.py
index 2b69b4b..ae78cb2 100644
--- a/tests/unit/test_embedding_parity.py
+++ b/tests/unit/test_embedding_parity.py
@@ -1,7 +1,7 @@
 """Ingest/retrieval vector-column parity.
 
 The bug this whole config layer exists to prevent: ingest wrote vectors
-into ``embedding_3072`` while retrieval queried ``embedding``, so every search
+into a width-specific column while retrieval queried ``embedding``, so every search
 silently returned nothing. This test pins the invariant that fixes it, end to
 end and for EVERY collection in the config:
 
@@ -23,7 +23,10 @@ from pathlib import Path
 
 import pytest
 
-from saga.config import ALLOWED_VECTOR_COLUMNS, ConfigRegistry
+import saga.config.models as config_models
+import saga.gateway.retrieval as retrieval_module
+import saga.ingest.store as store_module
+from saga.config import ConfigRegistry
 from saga.config.loader import load_collections
 from saga.gateway.retrieval import build_hybrid_sql
 from saga.ingest.store import resolve_column
@@ -41,7 +44,7 @@ def _assert_parity(reg: ConfigRegistry, collection: str) -> None:
         f"collection '{collection}': store.resolve_column returned "
         f"'{ingest_column}' but the descriptor declares '{descriptor.column}'"
     )
-    assert ingest_column in ALLOWED_VECTOR_COLUMNS
+    assert ingest_column in config_models.ALLOWED_VECTOR_COLUMNS
 
     # Retrieval side: the SQL retrieval actually runs must key off the SAME column
     # for both the KNN ordering and the dense_sim fallback expression.
@@ -61,7 +64,7 @@ def _assert_parity(reg: ConfigRegistry, collection: str) -> None:
     )
 
     # And no OTHER allowed vector column may leak into this collection's query.
-    for other in ALLOWED_VECTOR_COLUMNS:
+    for other in config_models.ALLOWED_VECTOR_COLUMNS:
         if other != ingest_column:
             assert other not in sql, (
                 f"collection '{collection}': foreign column '{other}' leaked "
@@ -70,6 +73,7 @@ def _assert_parity(reg: ConfigRegistry, collection: str) -> None:
 
 
 # --- the real, shipped config ----------------------------------------------
+# The registry's default root (deploy/k8s/config, the production config).
 # Loaded once at import so each collection is a distinct parametrized case with a
 # readable id in the pytest output.
 _REAL_REG = ConfigRegistry.load()
@@ -77,7 +81,7 @@ _REAL_COLLECTIONS = sorted(load_collections(_REAL_REG.root / "collections.yaml")
 
 
 def test_repo_config_has_at_least_one_collection() -> None:
-    assert _REAL_COLLECTIONS, "no collections found in the repo config"
+    assert _REAL_COLLECTIONS, "no collections found in the default config"
 
 
 @pytest.mark.parametrize("collection", _REAL_COLLECTIONS)
@@ -85,10 +89,22 @@ def test_ingest_retrieval_column_parity_real(collection: str) -> None:
     _assert_parity(_REAL_REG, collection)
 
 
-# --- a synthetic registry that also exercises the 3072 column --------------
-# The shipped config only uses bge-m3 -> embedding_1024 today. A synthetic
-# tmp_path registry adds a 3072-dim collection so the parity invariant is proven
-# for the OTHER allowed column too, not just the one the repo happens to use now.
+# --- a synthetic registry over two vector columns ---------------------------
+# Production allows embedding_2560 alone (migration 0006), so a no-leak check over
+# one column proves nothing. A test-only allowlist adds a second column
+# (embedding_768) and a synthetic collection on it, so the parity invariant is
+# proven for two columns side by side, not just the one production uses now.
+
+_TEST_COLUMN = "embedding_768"
+
+
+@pytest.fixture
+def two_columns(monkeypatch) -> None:
+    allowed = config_models.ALLOWED_VECTOR_COLUMNS | {_TEST_COLUMN}
+    monkeypatch.setattr(config_models, "ALLOWED_VECTOR_COLUMNS", allowed)
+    monkeypatch.setattr(config_models, "_COLUMN_DIMENSIONS", {**config_models._COLUMN_DIMENSIONS, _TEST_COLUMN: 768})
+    monkeypatch.setattr(retrieval_module, "ALLOWED_VECTOR_COLUMNS", allowed)
+    monkeypatch.setattr(store_module, "ALLOWED_VECTOR_COLUMNS", allowed)
 
 
 def _write(path: Path, content: str) -> None:
@@ -100,31 +116,32 @@ def _synthetic_registry(tmp_path: Path) -> ConfigRegistry:
     root = tmp_path / "config"
     _write(
         root / "embeddings.yaml",
-        """
-        bge-m3:
-          model: BAAI/bge-m3
-          backend: local
-          dimension: 1024
-          column: embedding_1024
+        f"""
+        qwen3-embed-4b-d2560:
+          model: qwen3-embed-4b
+          backend: openai
+          endpoint: http://embeds:8000/v1
+          dimension: 2560
+          column: embedding_2560
           normalize: true
-        big-3072:
-          model: some/large-embed
+        small-768:
+          model: some/small-embed
           backend: openai
           endpoint: http://embeds:8000/v1
-          dimension: 3072
-          column: embedding_3072
+          dimension: 768
+          column: {_TEST_COLUMN}
           normalize: true
         """,
     )
     _write(
         root / "collections.yaml",
         """
-        ai-regler:
-          embedding: bge-m3
+        ai-regler-4b:
+          embedding: qwen3-embed-4b-d2560
           description: AI-regler.
-        synthetic-3072:
-          embedding: big-3072
-          description: Synthetic 3072-dim collection.
+        synthetic-768:
+          embedding: small-768
+          description: Synthetic 768-dim collection.
         """,
     )
     _write(
@@ -133,21 +150,21 @@ def _synthetic_registry(tmp_path: Path) -> ConfigRegistry:
         id: test-bot
         name: Test Bot
         description: Test.
-        collection: ai-regler
+        collection: ai-regler-4b
         prompt: prompts/ai-regelvejleder.da.md
         """,
     )
     return ConfigRegistry.load(root)
 
 
-def test_ingest_retrieval_column_parity_synthetic(tmp_path: Path) -> None:
+def test_ingest_retrieval_column_parity_synthetic(tmp_path: Path, two_columns) -> None:
     reg = _synthetic_registry(tmp_path)
     collections = sorted(load_collections(reg.root / "collections.yaml"))
-    assert "synthetic-3072" in collections
+    assert collections == ["ai-regler-4b", "synthetic-768"]
     for collection in collections:
         _assert_parity(reg, collection)
 
-    # Explicit: the synthetic 3072 collection really does resolve to the OTHER
-    # allowed column, so this test genuinely covers embedding_3072.
-    assert resolve_column(reg.embedding_for_collection("synthetic-3072")) == "embedding_3072"
-    assert resolve_column(reg.embedding_for_collection("ai-regler")) == "embedding_1024"
+    # Explicit: the two collections really do resolve to different allowed
+    # columns, so the no-leak check runs in both directions.
+    assert resolve_column(reg.embedding_for_collection("synthetic-768")) == _TEST_COLUMN
+    assert resolve_column(reg.embedding_for_collection("ai-regler-4b")) == "embedding_2560"
diff --git a/tests/unit/test_embedding_query_prefix.py b/tests/unit/test_embedding_query_prefix.py
index f0d90a3..108dc07 100644
--- a/tests/unit/test_embedding_query_prefix.py
+++ b/tests/unit/test_embedding_query_prefix.py
@@ -24,7 +24,7 @@ PREFIX = "Instruct: Given a question, retrieve the provisions that govern it\nQu
 
 def _descriptor(**extra) -> EmbeddingDescriptor:
     return EmbeddingDescriptor(name="e", model="m", backend="openai", endpoint="http://embed.test/v1",
-                               dimension=1024, column="embedding_1024", **extra)
+                               dimension=2560, column="embedding_2560", **extra)
 
 
 @pytest.fixture
@@ -35,7 +35,7 @@ def sent(monkeypatch) -> list[list[str]]:
     def handler(request: httpx.Request) -> httpx.Response:
         texts = json.loads(request.content)["input"]
         inputs.append(texts)
-        return httpx.Response(200, json={"data": [{"index": i, "embedding": [1.0] + [0.0] * 1023}
+        return httpx.Response(200, json={"data": [{"index": i, "embedding": [1.0] + [0.0] * 2559}
                                                   for i in range(len(texts))]})
 
     transport = httpx.MockTransport(handler)
diff --git a/tests/unit/test_embedding_reduction.py b/tests/unit/test_embedding_reduction.py
index 83eb84c..b6f61de 100644
--- a/tests/unit/test_embedding_reduction.py
+++ b/tests/unit/test_embedding_reduction.py
@@ -5,6 +5,10 @@ for ingest (embed_texts) and gateway (embed_query/embed_queries) alike. Any othe
 The serialised descriptor (ingest model fingerprint, frozen-contract digest) covers native width,
 stored width and reduction, and is unchanged for descriptors that do not use them. No network.
 
+No deployed descriptor reduces any more (migration 0006 dropped the narrower columns; the deployed
+qwen3-embed-4b-d2560 stores the native width), so the reduced descriptor here is synthetic: the
+deployed one narrowed to 1024 stored dims in a 1024-dim column that a test-only allowlist adds.
+
 The fixture vectors are three passage vectors of the arms-4b staging run (2026-11-22, the
 temporary qwen3-embed-4b server, 2560 dims) and their 1024-dim reduction as the arm comparison
 computed it (arm A1)."""
@@ -20,7 +24,8 @@ import numpy as np
 import pytest
 from pydantic import ValidationError
 
-from saga.config import ConfigRegistry, EmbeddingDescriptor
+import saga.config.models as config_models
+from saga.config import ALLOWED_VECTOR_COLUMNS, ConfigRegistry, EmbeddingDescriptor
 from saga.config.models import REDUCTION_PREFIX_L2
 from saga.ingest.embedding_arms import reduce_and_normalise
 from saga.ingest.quality_contract import descriptor_digest, digest_json
@@ -34,15 +39,23 @@ NATIVE = np.load(FIXTURES / "qwen3_embed_4b_native_2560.npy")
 STORED = np.load(FIXTURES / "qwen3_embed_4b_stored_1024.npy")
 _CLIENT, _ASYNC_CLIENT = httpx.Client, httpx.AsyncClient
 
+# The stored width of the synthetic reduced descriptor, in a column production does not have.
+_TEST_COLUMN = "embedding_1024"
+
 
 @pytest.fixture(scope="module")
 def registry() -> ConfigRegistry:
     return ConfigRegistry.load(ROOT / "deploy" / "k8s" / "config")
 
 
-@pytest.fixture(scope="module")
-def d4b(registry) -> EmbeddingDescriptor:
-    return registry.embedding("qwen3-embed-4b-d1024")
+@pytest.fixture
+def d4b(monkeypatch, registry) -> EmbeddingDescriptor:
+    """The deployed Qwen3-Embedding-4B descriptor, stored at 1024 of its 2560 native dims."""
+    monkeypatch.setattr(config_models, "ALLOWED_VECTOR_COLUMNS", config_models.ALLOWED_VECTOR_COLUMNS | {_TEST_COLUMN})
+    monkeypatch.setattr(config_models, "_COLUMN_DIMENSIONS", {**config_models._COLUMN_DIMENSIONS, _TEST_COLUMN: 1024})
+    deployed = registry.embedding("qwen3-embed-4b-d2560")
+    return EmbeddingDescriptor(**{**deployed.model_dump(), "name": "qwen3-embed-4b-reduced", "dimension": 1024,
+                                  "column": _TEST_COLUMN, "output_dimensions": 2560})
 
 
 def _serve(monkeypatch, vectors: np.ndarray) -> list[list[str]]:
@@ -81,21 +94,17 @@ def test_ingest_and_gateway_reduce_native_vectors_with_the_shared_function(monke
     assert sent[0] == ["a", "b", "c"] and sent[1] == [d4b.query_prefix + "q"]
 
 
-def test_2048_truncates_and_2560_keeps_the_native_vector(monkeypatch, registry):
+def test_the_deployed_descriptor_keeps_the_native_vector(monkeypatch, registry):
     _serve(monkeypatch, NATIVE)
-    d2048 = embedding.embed_texts(["a", "b", "c"], registry.embedding("qwen3-embed-4b-d2048"))
     d2560 = embedding.embed_texts(["a", "b", "c"], registry.embedding("qwen3-embed-4b-d2560"))
-    assert np.array_equal(d2048, reduce_and_normalise(NATIVE, 2048).astype(np.float32))
     # identity: the vector as served, only renormalised (it is unit length already)
     assert d2560.shape == (3, 2560)
     assert np.array_equal(d2560, NATIVE / np.linalg.norm(NATIVE, axis=1, keepdims=True))
     assert np.abs(d2560 - NATIVE).max() < 1e-6
 
 
-def test_wide_columns_are_allowed_with_their_widths():
-    from saga.config import ALLOWED_VECTOR_COLUMNS
-
-    assert {"embedding_2048", "embedding_2560"} <= ALLOWED_VECTOR_COLUMNS
+def test_the_wide_column_is_allowed_with_its_width():
+    assert "embedding_2560" in ALLOWED_VECTOR_COLUMNS
     with pytest.raises(ValidationError, match="does not match column"):
         EmbeddingDescriptor(name="e", model="m", backend="openai", endpoint="http://e.test/v1",
                             dimension=2048, column="embedding_2560")
@@ -119,17 +128,12 @@ def test_a_zero_prefix_is_refused_not_stored(monkeypatch, d4b):
 
 
 def test_only_ai_regler_4b_uses_4b_and_the_answer_bots_search_it(registry):
-    shapes = {}
-    for width in (1024, 2048, 2560):
-        d = registry.embedding(f"qwen3-embed-4b-d{width}")
-        shapes[width] = (d.model, d.dimension, d.output_dimensions, d.column)
-        assert d.context_tokens == 4096 and d.normalize
-        assert d.query_prefix and d.query_prefix == registry.embedding("qwen3-embed-4b-d2560").query_prefix
-    assert shapes == {1024: ("qwen3-embed-4b", 1024, 2560, "embedding_1024"),
-                      2048: ("qwen3-embed-4b", 2048, 2560, "embedding_2048"),
-                      2560: ("qwen3-embed-4b", 2560, None, "embedding_2560")}
+    assert set(registry._embeddings) == {"qwen3-embed-4b-d2560"}
+    d = registry.embedding("qwen3-embed-4b-d2560")
+    assert (d.model, d.dimension, d.output_dimensions, d.column) == ("qwen3-embed-4b", 2560, None, "embedding_2560")
+    assert d.context_tokens == 4096 and d.normalize and d.query_prefix
     bound = {name: registry.collection(name).embedding for name in registry._collections}
-    assert bound == {"ai-regler-4b": "qwen3-embed-4b-d2560"}  # d1024/d2048: measurement only
+    assert bound == {"ai-regler-4b": "qwen3-embed-4b-d2560"}
     # rollout step D: the answer bots search ai-regler-4b; G3b: applicability and its source scope too
     on_4b = {name for name in registry._bots if registry.bot(name).collection == "ai-regler-4b"}
     assert on_4b == {"ai-regelvejleder", "intern-ai-raadgiver"}
@@ -138,13 +142,16 @@ def test_only_ai_regler_4b_uses_4b_and_the_answer_bots_search_it(registry):
 
 
 def test_descriptors_without_the_new_fields_serialise_as_before():
-    bge = ConfigRegistry.load(ROOT / "config").embedding("bge-m3")  # the repo default: no reduction, no context
-    dumped = bge.model_dump(mode="json")
-    assert "output_dimensions" not in dumped and "context_tokens" not in dumped and "reduction" not in dumped
+    plain = EmbeddingDescriptor(name="plain", model="m", backend="openai", endpoint="http://e.test/v1",
+                                dimension=2560, column="embedding_2560")  # no reduction, no context
+    # exactly the fields a descriptor had before output_dimensions/context_tokens existed
+    assert plain.model_dump(mode="json") == {
+        "name": "plain", "model": "m", "backend": "openai", "endpoint": "http://e.test/v1", "api_key_env": None,
+        "dimension": 2560, "column": "embedding_2560", "normalize": True, "query_prefix": None}
     # pinned (2026-11-25): a serialisation change would move every ingest fingerprint and frozen-contract digest
-    assert descriptor_digest(bge) == "4de86f8fa7d9ad3e591950fff396b226ee0d10e0fc6e978083a3e7e1eeb349de"
-    assert digest_json(bge.model_dump(mode="json", exclude={"query_prefix"})) == (
-        "961e26138c7555496421c0cf0d6cc65f78608fdbafb02becd856cad217ef7fe1")
+    assert descriptor_digest(plain) == "513b9070e54d7bccd1d2b6e07dc079433f1a4152079cc5fed30c5007a23fe027"
+    assert digest_json(plain.model_dump(mode="json", exclude={"query_prefix"})) == (
+        "421bb7081e809abec83a2f41024bdf9e5519bb81160e7ffded97f86a7524a9d7")
 
 
 def test_the_fingerprint_covers_native_width_stored_width_and_reduction(d4b):
@@ -156,13 +163,22 @@ def test_the_fingerprint_covers_native_width_stored_width_and_reduction(d4b):
     assert digest_json(same_model_native.model_dump(mode="json", exclude={"query_prefix"})) != digest_json(dumped)
 
 
+def test_the_production_column_accepts_a_reduction_from_a_wider_model(registry):
+    deployed = registry.embedding("qwen3-embed-4b-d2560")
+    reduced = EmbeddingDescriptor(**{**deployed.model_dump(), "output_dimensions": 4096})
+    dumped = reduced.model_dump(mode="json")
+    assert (dumped["output_dimensions"], dumped["dimension"], dumped["reduction"]) == (4096, 2560, REDUCTION_PREFIX_L2)
+    assert reduced.native_dimension == 4096 and deployed.native_dimension == 2560
+    assert descriptor_digest(reduced) != descriptor_digest(deployed)
+
+
 @pytest.mark.parametrize("extra, message", [
+    ({"output_dimensions": 2560}, "must exceed dimension"),
     ({"output_dimensions": 1024}, "must exceed dimension"),
-    ({"output_dimensions": 512}, "must exceed dimension"),
-    ({"output_dimensions": 2560, "normalize": False}, "needs normalize"),
+    ({"output_dimensions": 4096, "normalize": False}, "needs normalize"),
     ({"context_tokens": 0}, "greater than 0"),
 ])
 def test_invalid_reduction_settings_are_refused(extra, message):
     with pytest.raises(ValidationError, match=message):
         EmbeddingDescriptor(name="e", model="m", backend="openai", endpoint="http://e.test/v1",
-                            dimension=1024, column="embedding_1024", **extra)
+                            dimension=2560, column="embedding_2560", **extra)
diff --git a/tests/unit/test_experts_route.py b/tests/unit/test_experts_route.py
index 1612da9..35ddedb 100644
--- a/tests/unit/test_experts_route.py
+++ b/tests/unit/test_experts_route.py
@@ -12,8 +12,11 @@ import time
 
 import numpy as np
 import pytest
+from experts_config import experts_config
 from fastapi.testclient import TestClient
 
+import saga.config.registry as registry_module
+from saga.config import ConfigRegistry
 from saga.gateway import identity as identity_mod
 from saga.gateway import k8s_auth
 from saga.gateway.app import app
@@ -63,7 +66,9 @@ class FakeReviewer:
 
 
 @pytest.fixture(autouse=True)
-def _gateway(monkeypatch):
+def _gateway(monkeypatch, tmp_path):
+    # No shipped config holds the pilot's expert collections; read the deployed config plus them.
+    monkeypatch.setattr(registry_module, "_registry", ConfigRegistry.load(experts_config(tmp_path / "config")))
     monkeypatch.setattr(settings, "api_key", API_KEY)
     monkeypatch.setattr(settings, "oidc_enabled", True)
     monkeypatch.setattr(settings, "oidc_required", True)
@@ -171,7 +176,7 @@ def test_a_model_less_router_asks_everyone_and_the_response_carries_the_pilot_fi
     assert all(r["expert"] in {"base", "retshaandhaevelse", "infrastruktur", "produkter", "territory"} for r in data["rules"])
     # each turn read its own collection
     assert {"expert-infrastruktur", "expert-produkter", "expert-retshaandhaevelse"} <= set(state["collections"])
-    assert "ai-regler" in state["collections"]
+    assert "ai-regler-4b" in state["collections"]
 
 
 def test_experts_run_in_parallel_but_bounded(client, monkeypatch):
diff --git a/tests/unit/test_freeze_replay_source.py b/tests/unit/test_freeze_replay_source.py
index d0411c4..f8d9451 100644
--- a/tests/unit/test_freeze_replay_source.py
+++ b/tests/unit/test_freeze_replay_source.py
@@ -72,8 +72,8 @@ def test_malformed_freeze_is_refused(tmp_path):
 
 
 @pytest.mark.parametrize("extra", [
-    ["--collection", "ai-regler"],                                            # promoting run
-    ["--collection", f"ai-regler{STAGING_SUFFIX}", "--staging-test", "--source", "web"],  # mixed sources
+    ["--collection", "ai-regler-4b"],                                         # promoting run
+    ["--collection", f"ai-regler-4b{STAGING_SUFFIX}", "--staging-test", "--source", "web"],  # mixed sources
 ])
 def test_cli_accepts_freeze_replay_only_alone_in_staging_or_audit_runs(tmp_path, extra):
     freeze, sha = _freeze(tmp_path)
@@ -81,14 +81,14 @@ def test_cli_accepts_freeze_replay_only_alone_in_staging_or_audit_runs(tmp_path,
     contract.write_text("{}", encoding="utf-8")
     result = CliRunner().invoke(main, ["run", "--source", "freeze-replay", "--freeze", str(freeze),
                                        "--freeze-sha256", sha, "--quality-contract", str(contract),
-                                       "--config-dir", str(ROOT / "config"), *extra])
+                                       "--config-dir", str(ROOT / "deploy" / "k8s" / "config"), *extra])
     assert result.exit_code == 2 and "freeze-replay" in result.output
 
 
 def test_deployed_config_serves_no_staging_collection():
     """Staging collections are served only by a separate test overlay, never the deployment."""
-    for config in (ROOT / "config", ROOT / "deploy" / "k8s" / "config"):
-        collections = yaml.safe_load((config / "collections.yaml").read_text(encoding="utf-8"))
-        assert not [name for name in collections if name.endswith(STAGING_SUFFIX)]
-        for bot in (config / "bots").glob("*.yaml"):
-            assert not str(yaml.safe_load(bot.read_text(encoding="utf-8")).get("collection", "")).endswith(STAGING_SUFFIX)
+    config = ROOT / "deploy" / "k8s" / "config"
+    collections = yaml.safe_load((config / "collections.yaml").read_text(encoding="utf-8"))
+    assert not [name for name in collections if name.endswith(STAGING_SUFFIX)]
+    for bot in (config / "bots").glob("*.yaml"):
+        assert not str(yaml.safe_load(bot.read_text(encoding="utf-8")).get("collection", "")).endswith(STAGING_SUFFIX)
diff --git a/tests/unit/test_gateway_answer.py b/tests/unit/test_gateway_answer.py
index 4a3384d..7cc60ea 100644
--- a/tests/unit/test_gateway_answer.py
+++ b/tests/unit/test_gateway_answer.py
@@ -12,14 +12,18 @@ from __future__ import annotations
 import base64
 import json
 import logging
+import shutil
 import time
 from types import SimpleNamespace
 
 import numpy as np
 import pytest
+import yaml
+from experts_config import experts_config
 from fastapi.testclient import TestClient
 
-from saga.config import get_registry
+import saga.config.registry as registry_module
+from saga.config import ConfigRegistry, get_registry
 from saga.gateway import audit as audit_module
 from saga.gateway import identity as identity_mod
 from saga.gateway import k8s_auth
@@ -134,6 +138,28 @@ def audit_rows(monkeypatch):
     return rows
 
 
+@pytest.fixture
+def topic_bot(monkeypatch, tmp_path):
+    """The deployed config with BOT at six slots and the topic reranker on.
+
+    The topic-slot and topic-gate tests exercise those generic features; the deployed answer
+    bots run top_k 10 without the topic reranker (tests/unit/test_topic_reranker.py)."""
+    root = tmp_path / "config"
+    shutil.copytree(registry_module._default_root(), root)
+    path = root / "bots" / f"{BOT}.yaml"
+    bot = yaml.safe_load(path.read_text(encoding="utf-8"))
+    bot["retrieval"].update(top_k=6, use_reranker=True, topic_reranker=True)
+    path.write_text(yaml.safe_dump(bot, allow_unicode=True, sort_keys=False), encoding="utf-8")
+    monkeypatch.setattr(registry_module, "_registry", ConfigRegistry.load(root))
+
+
+@pytest.fixture
+def expert_collections(monkeypatch, tmp_path):
+    """The deployed config plus the pilot's expert-* collections: real collections that are neither
+    the bot's nor a scope (no shipped config has one)."""
+    monkeypatch.setattr(registry_module, "_registry", ConfigRegistry.load(experts_config(tmp_path / "config")))
+
+
 def wire(monkeypatch, *, content="Loven gælder for private enheder [1] og AI [2].",
          sources=None, status=200, usage=None, finish_reason=None):
     calls = {"llm": [], "retrieve": 0, "topic_scored": [], "topic_scores": {}}
@@ -589,6 +615,7 @@ def wire_topics(monkeypatch, by_topic: dict[str, list[dict]]):
     return calls, queries
 
 
+@pytest.mark.usefixtures("topic_bot")
 def test_retrieval_queries_retrieve_per_topic_instead_of_the_question(client, monkeypatch):
     # Regelkompas bundles up to three topics and long instructions in one
     # question; a dominant topic must not fill the whole top-k.
@@ -607,6 +634,7 @@ def test_retrieval_queries_retrieve_per_topic_instead_of_the_question(client, mo
     assert MARKER in json.dumps(calls["llm"][0]["messages"])
 
 
+@pytest.mark.usefixtures("topic_bot")
 def test_retrieval_queries_skip_sources_found_by_more_than_one_query(client, monkeypatch):
     shared = _topic_sources("shared", 1)
     wire_topics(
@@ -622,6 +650,7 @@ def test_retrieval_queries_skip_sources_found_by_more_than_one_query(client, mon
     assert titles == ["shared 1", "alpha 1", "beta 1", "alpha 2", "beta 2"]
 
 
+@pytest.mark.usefixtures("topic_bot")
 def test_every_topic_keeps_a_minimum_of_slots_beyond_the_bots_top_k(client, monkeypatch):
     # saga#116: with three topics each got ~2 of the bot's 6 slots, so the third
     # source of a topic (the DPIA guidance) lost to a dominant topic's rank 2.
@@ -646,6 +675,7 @@ def test_every_topic_keeps_a_minimum_of_slots_beyond_the_bots_top_k(client, monk
     ]
 
 
+@pytest.mark.usefixtures("topic_bot")
 def test_three_topics_never_exceed_eight_citations_and_split_3_3_2(client, monkeypatch):
     # Regelkompas rejects more than 8 citations: 3 topics x 3 = 9 gave 502
     # invalid_evidence in production. The total is capped; the round-robin keeps it fair.
@@ -670,6 +700,7 @@ def test_three_topics_never_exceed_eight_citations_and_split_3_3_2(client, monke
     ]
 
 
+@pytest.mark.usefixtures("topic_bot")
 def test_the_slot_minimum_does_not_grow_a_single_topic_request(client, monkeypatch):
     wire_topics(monkeypatch, {"alpha": _topic_sources("alpha", 12)})
     monkeypatch.setattr(settings, "retrieval_queries_min_slots", 3)
@@ -677,6 +708,7 @@ def test_the_slot_minimum_does_not_grow_a_single_topic_request(client, monkeypat
     assert len(citations) == 6  # the bot's top_k
 
 
+@pytest.mark.usefixtures("topic_bot")
 def test_a_topic_with_no_relevant_source_gives_its_slots_to_the_others(client, monkeypatch):
     calls, _ = wire_topics(
         monkeypatch,
@@ -692,6 +724,7 @@ def test_a_topic_with_no_relevant_source_gives_its_slots_to_the_others(client, m
     assert sorted(calls["topic_scored"]) == [("alpha", 6), ("beta", 6)]
 
 
+@pytest.mark.usefixtures("topic_bot")
 def test_topic_scoring_failure_keeps_the_topics_sources(client, monkeypatch):
     calls, _ = wire_topics(monkeypatch, {"alpha": _topic_sources("alpha")})
     calls["topic_scores"]["alpha"] = None  # reranker unavailable: no signal, no gate
@@ -699,6 +732,7 @@ def test_topic_scoring_failure_keeps_the_topics_sources(client, monkeypatch):
     assert data["outcome"] == "answered" and len(data["citations"]) == 6
 
 
+@pytest.mark.usefixtures("topic_bot")
 def test_all_topics_irrelevant_refuse_without_calling_the_model(client, monkeypatch):
     calls, _ = wire_topics(
         monkeypatch, {"alpha": _topic_sources("alpha"), "beta": _topic_sources("beta")}
@@ -725,6 +759,7 @@ def _law_paragraphs(count: int) -> list[dict]:
     ]
 
 
+@pytest.mark.usefixtures("topic_bot")
 def test_the_question_path_has_no_topic_gate_and_no_document_cap(client, monkeypatch):
     # Without retrievalQueries nothing changes: the chat/eval retrieval numbers
     # are measured on this path.
@@ -823,12 +858,12 @@ def test_locate_answers_from_the_pinned_provisions_only(client, monkeypatch, aud
     assert resp.status_code == 200
     data = resp.json()
     assert data["outcome"] == "answered"
-    # the lookup ran where the caller said - `regelkompas` is the source scope over ai-regler
-    # (config/scopes.yaml): only its documents, under its validity filter - and nothing was
+    # the lookup ran where the caller said - `regelkompas` is the source scope over ai-regler-4b
+    # (deploy/k8s/config/scopes.yaml): only its documents, under its validity filter - and nothing was
     # searched semantically
     scope = get_registry().scope("regelkompas")
     assert [(c["collection"], c["pattern"], c["after"]) for c in calls["locate"]] == [
-        ("ai-regler", _ART5, 2), ("ai-regler", _ART50, 2)]
+        ("ai-regler-4b", _ART5, 2), ("ai-regler-4b", _ART50, 2)]
     assert all(c["source_uris"] == scope.uris and c["validity"] == "current_adopted" for c in calls["locate"])
     assert calls["retrieve"] == 0
     # one source per provision, cut from its heading to the next heading
@@ -884,7 +919,7 @@ def test_retrieval_queries_only_add_sources_after_the_provisions(client, monkeyp
     data = ask(client, locate=[_pin("ai-art-5", _ART5)], retrievalQueries=["vejledning om forbud"]).json()
     assert data["outcome"] == "answered"
     assert [c["located"] for c in data["citations"]][:2] == ["ai-art-5", None]
-    assert data["citations"][1]["sourceType"] is None  # ai-regler has no sourceType metadata
+    assert data["citations"][1]["sourceType"] is None  # the retrieved sources carry no sourceType metadata
     assert calls["retrieve"] >= 1
 
 
@@ -892,11 +927,12 @@ def test_without_locate_the_bots_collection_is_the_default(client, monkeypatch):
     calls = wire_locate(monkeypatch)
     pin = _pin("ai-art-5", _ART5)
     del pin["collection"]
-    assert ask(client, locate=[pin]).json()["provisions"][0]["collection"] == "ai-regler"
-    assert calls["locate"][0]["collection"] == "ai-regler"
+    assert ask(client, locate=[pin]).json()["provisions"][0]["collection"] == "ai-regler-4b"
+    assert calls["locate"][0]["collection"] == "ai-regler-4b"
     assert calls["locate"][0]["source_uris"] is None and calls["locate"][0]["validity"] == "off"
 
 
+@pytest.mark.usefixtures("expert_collections")
 def test_a_configured_collection_that_is_no_scope_is_read_whole(client, monkeypatch):
     calls = wire_locate(monkeypatch)
     monkeypatch.setattr(settings, "answer_locate_collections", "regelkompas,expert-produkter")
@@ -906,6 +942,7 @@ def test_a_configured_collection_that_is_no_scope_is_read_whole(client, monkeypa
         ("expert-produkter", None, "off")]
 
 
+@pytest.mark.usefixtures("expert_collections")
 @pytest.mark.parametrize("collection", ["expert-produkter", "ukendt"])
 def test_a_locator_may_only_read_the_bots_or_the_configured_collections(client, monkeypatch, collection):
     calls = wire_locate(monkeypatch)
diff --git a/tests/unit/test_gateway_applicability.py b/tests/unit/test_gateway_applicability.py
index 6966e41..eebab67 100644
--- a/tests/unit/test_gateway_applicability.py
+++ b/tests/unit/test_gateway_applicability.py
@@ -626,7 +626,7 @@ def test_the_default_answer_has_neither_scope_nor_signals(client, monkeypatch):
     calls = wire(monkeypatch, {"rules": []})
     data = ask(client).json()
     assert "scope" not in data and "signals" not in data
-    assert set(calls["collections"]) == {"ai-regler"}
+    assert set(calls["collections"]) == {"ai-regler-4b"}
 
 
 def test_a_scoped_request_reads_the_scope_and_says_so(client, monkeypatch):
@@ -638,7 +638,7 @@ def test_a_scoped_request_reads_the_scope_and_says_so(client, monkeypatch):
     data = resp.json()
     assert data["scope"] == "regelkompas" and data["signals"] == []
     source_scope = get_registry().scope("regelkompas")
-    assert calls["collections"] and set(calls["collections"]) == {source_scope.collection} == {"ai-regler"}
+    assert calls["collections"] and set(calls["collections"]) == {source_scope.collection} == {"ai-regler-4b"}
     assert calls["scopes"] and all(s == source_scope.uris for s in calls["scopes"])
     assert all(
         (c["source_uris"], c["validity_filter"]) == (source_scope.uris, "current_adopted") for c in calls["semantic"]
@@ -684,7 +684,7 @@ def test_the_gateway_default_scope_applies_without_a_request_field(client, monke
     calls = wire(monkeypatch, {"rules": []})
     monkeypatch.setattr(settings, "applicability_scope", "regelkompas")
     data = ask(client).json()
-    assert data["scope"] == "regelkompas" and set(calls["collections"]) == {"ai-regler"}
+    assert data["scope"] == "regelkompas" and set(calls["collections"]) == {"ai-regler-4b"}
     # a request can still ask for everything
     again = ask(client, scope="all").json()
     assert "scope" not in again
diff --git a/tests/unit/test_gateway_chat.py b/tests/unit/test_gateway_chat.py
index cd0b3b6..22f944c 100644
--- a/tests/unit/test_gateway_chat.py
+++ b/tests/unit/test_gateway_chat.py
@@ -262,9 +262,11 @@ def test_unknown_model_is_404(client):
 
 
 def test_models_endpoint_lists_registry_bots(client):
-    resp = client.get("/v1/models")
+    # An identity every configured bot admits (the deployed internal and raw bots are restricted).
+    resp = client.get("/v1/models", headers={"X-Forwarded-Email": "lars@factus.dk"})
     assert resp.status_code == 200
     ids = {m["id"] for m in resp.json()["data"]}
+    assert ids == {bot.id for bot in get_registry().bots()}
     assert {"ai-regelvejleder", "intern-ai-raadgiver"} <= ids
 
 
@@ -411,11 +413,14 @@ def test_query_rewrite_skipped_when_flag_off(client, monkeypatch):
 
 
 def test_multi_query_decomposes_and_unions_reranking_original(client, monkeypatch):
-    # ai-regelvejleder ships multi_query: true. The chat route must call
+    # With multi_query (and query_rewrite) on, the chat route must call
     # decompose_query, embed EACH sub-query, and route through retrieve_multi
     # with rerank_query == the ORIGINAL user question. query_rewrite must NOT
     # also run (multi_query precedence: exactly one expansion side-call).
     _patch_embed(monkeypatch)
+    _shim_registry_with_features(
+        monkeypatch, "ai-regelvejleder", multi_query=True, query_rewrite=True
+    )
     seen = {}
 
     original = "Hvornår må jeg bruge amerikanske eller kinesiske online llms?"
@@ -465,6 +470,9 @@ def test_multi_query_falls_back_to_single_retrieve_when_no_facets(client, monkey
     # If decomposition collapses to just the original (upstream failure), the
     # route must use the single-query retrieve path, not retrieve_multi.
     _patch_embed(monkeypatch)
+    _shim_registry_with_features(
+        monkeypatch, "ai-regelvejleder", multi_query=True, query_rewrite=False
+    )
     seen = {}
 
     original = "Hvor lang barsel har jeg ret til?"
@@ -496,12 +504,15 @@ def test_multi_query_falls_back_to_single_retrieve_when_no_facets(client, monkey
 
 
 def test_multi_query_skips_decompose_for_single_facet_question(client, monkeypatch):
-    # ai-regelvejleder ships multi_query: true AND query_rewrite: true. A short
+    # With multi_query AND query_rewrite on, a short
     # single-clause lookup ("Hvad er forbudt efter artikel 5?") must SKIP the
     # decompose side-call (looks_multifaceted -> False) and fall to the single
     # path, but STILL honour query_rewrite so the colloquial->formal Q1 fix
     # applies. decompose is monkeypatched to FAIL the test if ever called.
     _patch_embed(monkeypatch)
+    _shim_registry_with_features(
+        monkeypatch, "ai-regelvejleder", multi_query=True, query_rewrite=True
+    )
     seen = {}
 
     async def must_not_decompose(*args, **kwargs):
@@ -541,6 +552,9 @@ def test_multi_query_decomposes_for_multifaceted_question(client, monkeypatch):
     # passes looks_multifaceted, so decompose runs and drives retrieve_multi;
     # query_rewrite must NOT also run (multi_query precedence).
     _patch_embed(monkeypatch)
+    _shim_registry_with_features(
+        monkeypatch, "ai-regelvejleder", multi_query=True, query_rewrite=True
+    )
     seen = {}
 
     async def fake_decompose(user_text, **kwargs):
@@ -783,6 +797,7 @@ def _capture_main_call(monkeypatch):
 
 
 def _ask(client, **extra):
+    # intern-ai-raadgiver admits only the internal email domains.
     return client.post(
         "/v1/chat/completions",
         json={
@@ -790,6 +805,7 @@ def _ask(client, **extra):
             "messages": [{"role": "user", "content": "Hvor lang barsel har jeg?"}],
             **extra,
         },
+        headers={"X-Forwarded-Email": "lars@factus.dk"},
     )
 
 
diff --git a/tests/unit/test_gateway_metrics.py b/tests/unit/test_gateway_metrics.py
index 8bf3c9c..6217af8 100644
--- a/tests/unit/test_gateway_metrics.py
+++ b/tests/unit/test_gateway_metrics.py
@@ -205,8 +205,12 @@ def test_init_series_exports_zero_samples_before_any_turn(client: TestClient) ->
     )
 
 
-def test_startup_initialises_series_for_configured_bots(client: TestClient) -> None:
+def test_startup_initialises_series_for_configured_bots(
+    client: TestClient, monkeypatch: pytest.MonkeyPatch
+) -> None:
     """The app lifespan runs init_series with the registry's bot ids."""
+    # The configured raw bot needs its upstream key at startup.
+    monkeypatch.setenv("SAGA_OPENROUTER_API_KEY", "test-key")
     with TestClient(app):
         pass
     assert (
diff --git a/tests/unit/test_gateway_retrieval.py b/tests/unit/test_gateway_retrieval.py
index ce1fc14..3fe9331 100644
--- a/tests/unit/test_gateway_retrieval.py
+++ b/tests/unit/test_gateway_retrieval.py
@@ -6,7 +6,6 @@ hybrid-search SQL, so ingest and retrieval can never drift apart.
 from __future__ import annotations
 
 import shutil
-import textwrap
 from pathlib import Path
 
 import numpy as np
@@ -23,102 +22,55 @@ from saga.gateway.retrieval import (
     retrieve_multi,
 )
 
+DEPLOY_CONFIG = Path(__file__).resolve().parents[2] / "deploy" / "k8s" / "config"
 
-def _write(path: Path, content: str) -> None:
-    path.parent.mkdir(parents=True, exist_ok=True)
-    path.write_text(textwrap.dedent(content), encoding="utf-8")
 
-
-def _build_registry(tmp_path: Path) -> ConfigRegistry:
-    root = tmp_path / "config"
-    _write(
-        root / "embeddings.yaml",
-        """
-        bge-m3:
-          model: BAAI/bge-m3
-          backend: local
-          dimension: 1024
-          column: embedding_1024
-          normalize: true
-        big-3072:
-          model: some/large-embed
-          backend: openai
-          endpoint: http://embeds:8000/v1
-          dimension: 3072
-          column: embedding_3072
-          normalize: true
-        """,
-    )
-    _write(
-        root / "collections.yaml",
-        """
-        ai-regler:
-          embedding: bge-m3
-          description: AI-regler.
-        synthetic-3072:
-          embedding: big-3072
-          description: Synthetic 3072-dim collection.
-        """,
-    )
-    _write(
-        root / "bots" / "test-bot.yaml",
-        """
-        id: test-bot
-        name: Test Bot
-        description: Test.
-        collection: ai-regler
-        prompt: prompts/ai-regelvejleder.da.md
-        """,
-    )
-    return ConfigRegistry.load(root)
+@pytest.fixture
+def narrow_column(monkeypatch) -> str:
+    """A test-only vector column within pgvector's plain-vector HNSW limit (2000 dims), added to the
+    retrieval allowlist for one test; production allows embedding_2560 alone (migration 0006)."""
+    column = "embedding_768"
+    monkeypatch.setattr(retr_module, "ALLOWED_VECTOR_COLUMNS", retr_module.ALLOWED_VECTOR_COLUMNS | {column})
+    return column
 
 
-def test_column_resolved_from_registry_1024(tmp_path: Path) -> None:
-    reg = _build_registry(tmp_path)
-    column = reg.embedding_for_collection("ai-regler").column
-    assert column == "embedding_1024"
+def test_co```

[diff truncated: showing the first 180000 of 237543 characters]

## Candidate A: final message to the user
```text
Worktree is clean and the work is committed. (The remaining docker containers are leftovers from other sessions, not mine — left untouched.)

## Summary

**The problem**: the `embedding_1024` pgvector column was empty in every live database — the 0.6B collections that wrote it were deleted in #201, its HNSW index dropped in #202 — yet code still named it. Migration 0005's own header said the column survived *only* because two descriptors still named it: the repo-default `bge-m3` and the measurement-only `qwen3-embed-4b-d1024`.

**The fix** (`c17a5d9`, 47 files): retire both namers and drop the column, in the repo's expand/contract style.

I ran the work as parallel "subagent" batches (codemode agents for investigation, then grouped implementation + verification):

- **Schema agent** — new immutable `0006_drop_embedding_1024_column.sql` (`ALTER TABLE ... DROP COLUMN IF EXISTS`, with the contract-step narrative; 0001/0005 untouched per the checksum guard), `SCHEMA_VERSION = 6`, `schema.sql` and the migration-union parity test extended to pin that nothing live names the column any more.
- **Config agent** — `ALLOWED_VECTOR_COLUMNS` shrinks to `{2048, 2560, 3072}`; repo-default `config/` drops `bge-m3` and rebinds `ai-regler` + the expert collections to the **same `qwen3-embed-4b-d2560` production serves** (local dev stops drifting); the k8s overlay drops the `d1024` measurement descriptor whose comparison had already picked 2560.
- **Tests agent** — generic SQL-shape tests move to `embedding_2048`; the sparse-mode SQL digests were **re-pinned and proven to be the old 7c592fb SQL byte-for-byte modulo the column name** (3072 rows still hash their originals); the arms-A1 `stored_1024` fixture stays as the reduction's measured pin; new regression guards (config rejects `embedding_1024`; allowlist excludes it); integration tests resolve the physical column through the descriptor instead of the retired literal; `test_query_instruction_db` re-derives its "no instruction yet" premise since the repo default now carries one.
- **Docs/spike agent** — README, architecture, service contracts, the rollout log (history annotated, not erased), slides (2560-d 4B replaces the retired 0.6B/1024-d), `eval-ab.sh`, the e0 harness (counts `embedding_2560`), and the .NET spike's mirrors. Frozen eval `results/` keep their recorded 1024 values as history.

**Verification** (all local; no infra was contacted): ruff clean · 3349 unit tests pass · 159 DB-backed integration tests pass against a throwaway `pgvector/pgvector:0.8.7-pg18` container · a fresh-DB migration run applies 0001–0006 and ends with exactly `embedding_2048/2560/3072` and the correct index set · `check_docs.py` OK · both config registries load and validate.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.env.example b/.env.example
index f39dc02..5138157 100644
--- a/.env.example
+++ b/.env.example
@@ -20,7 +20,8 @@ VLLM_BASE_URL=http://localhost:8000/v1
 VLLM_MODEL=mistralai/Mistral-Small-3.2-24B-Instruct-2506
 
 # Nøgle til openai-backend embedding-descriptors (`api_key_env` i
-# config/embeddings.yaml). Tom for lokal bge-m3.
+# config/embeddings.yaml). Tom, når embedding-endepunktet ikke kræver auth
+# (ai3's llama.cpp).
 SAGA_EMBEDDING_API_KEY=
 
 # --- Wire-API ---
diff --git a/README.md b/README.md
index 9ab6ae3..32a3011 100644
--- a/README.md
+++ b/README.md
@@ -30,7 +30,7 @@ embedding-descriptor (`config/embeddings.yaml`), som begge slår op i.
 | RAG Gateway | FastAPI, OpenAI-kompatibel, hybrid retrieval + reranker, OWASP-hærdet |
 | Database | Postgres + pgvector + tsvector (skema `saga`) |
 | Inferens | Svar: OpenAI-kompatible llama.cpp-værter; rå bots: OpenRouter |
-| Embeddings / reranker | Remote llama.cpp (`qwen3-embed-4b`, `qwen3-reranker`) i k8s; lokalt `BAAI/bge-m3` + `BAAI/bge-reranker-v2-m3` |
+| Embeddings / reranker | `qwen3-embed-4b` + `qwen3-reranker` (remote llama.cpp på ai3); lokalt embeds mod samme endpoint, reranker `BAAI/bge-reranker-v2-m3` |
 | Guardrails | NeMo Guardrails + Presidio (DK CPR/CVR/telefon) — se [`docs/guardrails.md`](docs/guardrails.md) |
 | Audit + metrics | Audit-spor pr. chat-tur og Prometheus-metrics — se [`docs/observability.md`](docs/observability.md) |
 | Drift | Kubernetes via Flux ([`deploy/k8s/`](deploy/k8s/README.md)) |
@@ -78,8 +78,10 @@ curl -s localhost:8000/v1/chat/completions -H 'content-type: application/json' \
 
 `seed.sh` henter kilderne i `seed/ai-regler/` og er idempotent: `saga-ingest`
 hasher indholdet pr. dokument og springer uændrede over. `./scripts/refresh.sh`
-genindekserer uden `init-db`. Embeddings og reranker kører lokalt som
-default; øvrige env-vars: [`.env.example`](.env.example).
+genindekserer uden `init-db`. Embeddings kalder ai3's `qwen3-embed-4b`
+(`qwen3-embed-4b-d2560`, konfigurationens default; sæt `SAGA_EMBEDDING_API_KEY`,
+hvis endpointet kræver en), rerankeren kører lokalt som default; øvrige
+env-vars: [`.env.example`](.env.example).
 
 ## Deploy
 
@@ -98,7 +100,7 @@ En bot er en YAML-fil, en prompt-template og et indekseret korpus. Eksempel:
 ```yaml
 # config/collections.yaml
 it-support:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: Interne IT-supportartikler og vejledninger.
 ```
 
diff --git a/config/collections.yaml b/config/collections.yaml
index e26872a..a420a38 100644
--- a/config/collections.yaml
+++ b/config/collections.yaml
@@ -2,8 +2,13 @@
 # descriptor from embeddings.yaml. A collection binds to exactly one
 # embedding descriptor — that binding is the single source of truth for
 # the vector column used by both ingest and retrieval.
+#
+# Rebound (migration 0006) from bge-m3 to the same qwen3-embed-4b-d2560 as
+# production: bge-m3 was the last descriptor naming the (empty) embedding_1024
+# column, and embedding with the production model — not a second, local one —
+# is what an A/B eval and a seed run should measure anyway.
 ai-regler:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: AI-regler for den danske offentlige sektor.
   # E1: never search a text another entry replaces (seed/ai-regler/sources.yaml) or an expired one;
   # proposals stay searchable (the bots answer about them, labelled as proposals).
@@ -12,11 +17,11 @@ ai-regler:
 # Mixture-of-RAG-experts pilot (POST /v1/applicability/experts): one collection per expert. Sources and
 # metadata: seed/experts/<expert>/sources.yaml; ingest with `saga-ingest run --metadata-file`.
 expert-retshaandhaevelse:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: Ekspert - retshåndhævelse og justits (retshåndhævelsesloven, retsplejeloven, straffuldbyrdelsesloven, LED, GDPR, forvaltningsloven/offentlighedsloven).
 expert-infrastruktur:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: Ekspert - infrastruktur, tele og cyber (NIS 2, teleloven, energi, CER, DORA, ePrivacy, åbent internet).
 expert-produkter:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: Ekspert - produkter og sikkerhed (CRA, MDR/IVDR, maskinforordningen, droner, legetøj, RED, PLD, AI-forordningen bilag I).
diff --git a/config/embeddings.yaml b/config/embeddings.yaml
index 835fef5..dc3389c 100644
--- a/config/embeddings.yaml
+++ b/config/embeddings.yaml
@@ -3,12 +3,28 @@
 # pgvector column a collection is stored in — both ingest and retrieval
 # resolve their vector column through this layer, so they can never drift
 # apart.
-bge-m3:
-  model: BAAI/bge-m3
-  backend: local            # sentence-transformers in-process
-  dimension: 1024
-  column: embedding_1024
+#
+# The collections bind to the same Qwen3-Embedding-4B the k8s overlay serves
+# (deploy/k8s/config/embeddings.yaml): local dev embeds with the production
+# model instead of a second, drifting one. The previous local default, an
+# in-process bge-m3, went with the empty embedding_1024 column it was the last
+# name of (migration 0006). ai3.lwa.dk is the operator's llama.cpp host — a
+# developer off that network mounts their own config dir (SAGA_CONFIG_DIR)
+# with an endpoint they can reach; the pyproject's sentence-transformers base
+# dependency stays for the `backend: local` code path such a descriptor uses.
+qwen3-embed-4b-d2560:
+  model: qwen3-embed-4b
+  backend: openai
+  endpoint: http://ai3.lwa.dk:8012/v1
+  api_key_env: SAGA_EMBEDDING_API_KEY
+  dimension: 2560
+  context_tokens: 4096
+  column: embedding_2560
   normalize: true
+  query_prefix: "Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, find de bestemmelser i danske love, EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:"
+# Eksempel på en alternativ remote-embedder (scripts/eval-ab.sh's
+# A/B-descriptor). `endpoint` peger på en vLLM-embeddings-server, der skal
+# være nåbar fra den maskine, der kører ingest/eval.
 jina-v5-small:
   model: jinaai/jina-embeddings-v5-text-small
   backend: openai           # OpenAI-compatible remote endpoint (vLLM)
diff --git a/deploy/k8s/config/embeddings.yaml b/deploy/k8s/config/embeddings.yaml
index 6716a43..c8d0ade 100644
--- a/deploy/k8s/config/embeddings.yaml
+++ b/deploy/k8s/config/embeddings.yaml
@@ -1,8 +1,10 @@
 # Embedding descriptors — Kubernetes overlay (mounted at SAGA_CONFIG_DIR).
 #
 # This OVERRIDES the repo-default config/embeddings.yaml. The collections are embedded by
-# Qwen3-Embedding-4B on ai3 (OpenAI-compatible /v1, llama.cpp) instead of the repo default
-# in-process bge-m3 — so no GPU/torch embedding worker runs in the gateway or ingest pods.
+# Qwen3-Embedding-4B on ai3 (OpenAI-compatible /v1, llama.cpp) — no GPU/torch embedding worker
+# runs in the gateway or ingest pods. The repo default binds the same descriptor, so overlay and
+# default no longer drift (it used to: bge-m3 in-process, the last namer of the embedding_1024
+# column that migration 0006 drops).
 # ai3.lwa.dk is referenced by name because the name resolves and outlives the address.
 
 # Qwen3-Embedding-4B, CHOSEN (2026-11-22): the native 2560 dims, stored whole in embedding_2560 and
@@ -25,21 +27,12 @@ qwen3-embed-4b-d2560:
   normalize: true
   query_prefix: "Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, find de bestemmelser i danske love, EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:"
 
-# MEASUREMENT ONLY - do not bind a collection to these. The truncated widths of the same model
+# MEASUREMENT ONLY - do not bind a collection to this. The truncated width of the same model
 # (Matryoshka prefix of the 2560-dim vector, L2-renormalised client side: output_dimensions 2560),
 # kept because the evaluation tools (answer-test make_config/run_pathret, arms-4b build_db_wide)
-# load them by name to reproduce the width comparison.
-qwen3-embed-4b-d1024:
-  model: qwen3-embed-4b
-  backend: openai
-  endpoint: http://ai3.lwa.dk:8012/v1
-  api_key_env: SAGA_EMBEDDING_API_KEY
-  dimension: 1024
-  output_dimensions: 2560
-  context_tokens: 4096
-  column: embedding_1024
-  normalize: true
-  query_prefix: "Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, find de bestemmelser i danske love, EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:"
+# load it by name to reproduce the width comparison. Its 1024 sibling is gone (migration 0006
+# dropped the empty embedding_1024 column it stored into; the 1024-vs-2048-vs-2560 measurement
+# served its purpose — see ROLLOUT-4B-2048.md, "Lagret bredde: 2560 (valgt)").
 qwen3-embed-4b-d2048:
   model: qwen3-embed-4b
   backend: openai
diff --git a/docs/architecture.md b/docs/architecture.md
index 33f18b0..a261400 100644
--- a/docs/architecture.md
+++ b/docs/architecture.md
@@ -496,9 +496,11 @@ eller et lag der beriger requesten.
 ### Tilføj en ny embedding / collection
 
 1. Ny descriptor i `config/embeddings.yaml`: `backend: local` (in-process) eller
-   `openai` (kræver `endpoint`); `column` er `embedding_1024`, `embedding_2048`,
-   `embedding_2560` eller `embedding_3072` (migration 0004 tilføjer 2048/2560 uden indeks;
-   dense-armen er en eksakt float32-scanning), og `dimension` skal matche kolonnen. Returnerer modellen flere
+   `openai` (kræver `endpoint`); `column` er `embedding_2048`, `embedding_2560`
+   eller `embedding_3072` (migration 0004 tilføjer 2048/2560 uden indeks;
+   dense-armen er en eksakt float32-scanning — og migration 0006 dropper den
+   tomme `embedding_1024`, som ingen descriptor navngiver længere), og
+   `dimension` skal matche kolonnen. Returnerer modellen flere
    dimensioner end kolonnen (Matryoshka, fx Qwen3-Embedding-4B: 2560), sæt
    `output_dimensions` til modellens bredde: klienten kræver præcis den og beholder de
    første `dimension` komponenter L2-normaliseret, for ingest og forespørgsler.
diff --git a/docs/operations/ROLLOUT-4B-2048.md b/docs/operations/ROLLOUT-4B-2048.md
index 2db73e9..77d5a06 100644
--- a/docs/operations/ROLLOUT-4B-2048.md
+++ b/docs/operations/ROLLOUT-4B-2048.md
@@ -85,13 +85,14 @@ tekst **[målt]**. Svarstien med 2048/2560 og med det ukomprimerede spørgsmål
 | Descriptor (`deploy/k8s/config/embeddings.yaml`) | Kolonne | Lagret vektor | Status |
 |---|---|---|---|
 | `qwen3-embed-4b-d2560` | `embedding_2560` (migration 0004, intet indeks) | hele vektoren som serveret, normaliseret | **valgt**; bundet af `ai-regler-4b` |
-| `qwen3-embed-4b-d1024` | `embedding_1024` | de første 1024 af 2560, L2-normaliseret | kun måling |
+| `qwen3-embed-4b-d1024` | `embedding_1024` | de første 1024 af 2560, L2-normaliseret | kun måling — **fjernet igen**: migration 0006 dropper kolonnen (tom efter 0.6B-samlingernes fjernelse; intet navngav den) |
 | `qwen3-embed-4b-d2048` | `embedding_2048` | de første 2048 af 2560, L2-normaliseret | kun måling |
 
-Alle tre: model-alias `qwen3-embed-4b`, kontekst 4096, samme danske instruktion. De to
-afkortede bliver i konfigurationen, fordi evalueringsværktøjerne indlæser dem ved navn; ingen
-collection må bindes til dem. Test-databaser: `saga_staging_test_t2048_4b` (1024),
-`saga_staging_test_t2048_4b_d2048`, `saga_staging_test_t2048_4b_d2560`
+Alle tre: model-alias `qwen3-embed-4b`, kontekst 4096, samme danske instruktion. Den afkortede
+2048-bredde forbliver i konfigurationen, fordi evalueringsværktøjerne indlæser den ved navn;
+ingen collection må bindes til den. d1024 (1024-bredden) gik med kolonnen: målingen havde
+tjent sit formål — valget faldt på 2560 — og dens test-base står her som log.
+Test-databaser: `saga_staging_test_t2048_4b_d2048`, `saga_staging_test_t2048_4b_d2560`
 (`staging-eval-v1/arms-4b/build_db_wide.py`; vektorerne er bit for bit dem, klienten gemmer).
 
 ## Præcision
@@ -162,7 +163,7 @@ Hele kortet til 4B-embedderen er muligt; så skal 0.6B, reranker, aux og tale ha
   felter (`qwen3-embed`) serialiseres uændret (fingeraftryk og `descriptor_sha256` uændrede).
 - Migration 0004 (`embedding_2048`, `embedding_2560`), `ALLOWED_VECTOR_COLUMNS`, eksakt
   float32-dense-arm, `RETRIEVAL_DENSE_HALFVEC` (fra).
-- De tre descriptorer ovenfor.
+- De to descriptorer ovenfor (d1024 er senere fjernet igen, se tabellen ovenfor).
 - `RETRIEVAL_QUERY_COMPACTION` (`always` standard = i dag | `auto` | `when_required`), se
   [architecture.md](../architecture.md) trin 5. Rerankeren får aldrig tekst over søgegrænsen
   på 1.024 cl100k-tokens; et spørgsmål, der passer i embeddingkonteksten, giver aldrig 503 alene
diff --git a/docs/service-contracts.md b/docs/service-contracts.md
index c123b41..5b25c5c 100644
--- a/docs/service-contracts.md
+++ b/docs/service-contracts.md
@@ -70,9 +70,10 @@ hovedkaldets body, fx `{"reasoning_effort": "low"}`.
 
 Skemaet oprettes af versionerede migrationer i `src/saga/ingest/migrations/`
 (se [`architecture.md`](architecture.md#skema-migrationer)): `saga.documents`,
-`saga.chunks`, `audit_log`, feedback. Fire dimensions-navngivne vektorkolonner,
-`embedding_1024`, `embedding_2048`, `embedding_2560` og `embedding_3072`
-([`ALLOWED_VECTOR_COLUMNS`](../src/saga/config/models.py)). Hybrid-retrieval er
+`saga.chunks`, `audit_log`, feedback. Tre dimensions-navngivne vektorkolonner,
+`embedding_2048`, `embedding_2560` og `embedding_3072`
+([`ALLOWED_VECTOR_COLUMNS`](../src/saga/config/models.py)); den tomme
+`embedding_1024`-kolonne er droppet af migration 0006. Hybrid-retrieval er
 en ren SQL-template (`gateway/retrieval.py:_HYBRID_SQL_TEMPLATE`: dense KNN +
 fuldtekst + RRF; `{column}` interpoleres kun efter allowlist-tjek). Fuldtekst-armen
 bruger som standard `plainto_tsquery('danish', ...)` (alle ord kræves,
@@ -86,8 +87,9 @@ bruger som standard `plainto_tsquery('danish', ...)` (alle ord kræves,
 valideret af Pydantic-modeller (`src/saga/config/models.py`).
 `EmbeddingDescriptor.column` er den fælles kilde til vektorkolonnen som både
 ingest og retrieval binder til, så de ikke kan drive fra hinanden.
-`EmbeddingDescriptor.backend` er `local` (in-process `sentence-transformers`,
-`bge-m3`) eller `openai` (remote OpenAI-kompatibelt endpoint, `jina-v5-small`).
+`EmbeddingDescriptor.backend` er `local` (in-process `sentence-transformers`)
+eller `openai` (remote OpenAI-kompatibelt endpoint; de leverede descriptors
+`qwen3-embed-4b-d2560` og `jina-v5-small`).
 `EmbeddingDescriptor.output_dimensions` (valgfri) er modellens egen bredde, når den er
 større end kolonnens `dimension`: klienten kræver præcis den bredde og gemmer de første
 `dimension` komponenter L2-normaliseret (Matryoshka); andre bredder afvises.
diff --git a/docs/slides/build_slides.py b/docs/slides/build_slides.py
index 129afac..8e3dacd 100755
--- a/docs/slides/build_slides.py
+++ b/docs/slides/build_slides.py
@@ -239,8 +239,8 @@ def slide_architecture(prs):
     box(s, 3.55, 4.82, 2.6, 1.05,
                [("CNPG saga-db", {"bold": True, "size": 11.5}),
                 ("pgvector", {"size": 10, "color": PRIMARY}),
-                ("embedding_1024/3072", {"size": 9, "color": MUTED}),
-                ("dansk tsvector · HNSW/GIN", {"size": 9, "color": MUTED})],
+                ("embedding_2048/2560/3072", {"size": 9, "color": MUTED}),
+                ("dansk tsvector · GIN", {"size": 9, "color": MUTED})],
                line=GROUPS["k8s"]["line"])
     box(s, 6.30, 4.82, 2.6, 1.05,
                  [("Job: saga-ingest", {"bold": True, "size": 11.5}),
@@ -265,8 +265,8 @@ def slide_architecture(prs):
               ("rails kører på saga-aux · ai-infer3", {"size": 8.5, "color": MUTED})],
              line=GROUPS["infer"]["line"])
     box(s, 9.60, 3.10, 3.2, 0.44,
-              [("qwen3-embed  — EMBEDDINGS 1024-d", {"bold": True, "size": 10}),
-               ("Qwen3-Embedding-0.6B · ai-infer3", {"size": 8.5, "color": MUTED})],
+              [("qwen3-embed-4b  — EMBEDDINGS 2560-d", {"bold": True, "size": 10}),
+               ("Qwen3-Embedding-4B · ai3.lwa.dk", {"size": 8.5, "color": MUTED})],
               line=GROUPS["infer"]["line"])
     box(s, 9.60, 3.60, 3.2, 0.44,
               [("qwen3-reranker  — RERANK", {"bold": True, "size": 10}),
@@ -325,8 +325,8 @@ def slide_architecture(prs):
           "Job saga-ingest fylder basen idempotent. GPU/LAN (stål): inferensen "
           "ligger uden for klyngen og kaldes direkte med gatewayens egen inferensnøgle over "
           "Open Responses (/v1/responses) — qwen3.6-35b-a3b på ai-infer1 "
-          "genererer svarene, og qwen3-embed på ai-infer3 leverer embeddings "
-          "(genbrugt service, ingen ny model). Samme ai-infer3 kører desuden "
+          "genererer svarene, og qwen3-embed-4b på ai3 leverer embeddings "
+          "(2560-d, via llama.cpp). Samme ai-infer3 kører desuden "
           "qwen3-reranker (llama.cpp cross-encoder) og saga-aux (Gemma 4 E4B), "
           "en lille hurtig hjælpemodel til query-decompose/rewrite-sidekald og "
           "NeMo-guardrails. VIDENSKILDER (guld): lovtekst og "
@@ -410,7 +410,7 @@ def slide_landscape(prs):
         [("saga-aux = Gemma 4 E4B", {"bold": True, "size": 10}), ("rewrite · NeMo-dommer · ai-infer3", sub)],
         line=g_inf)
     box(s, 9.65, 4.72, 3.17, 0.5,
-        [("qwen3-embed · qwen3-reranker", {"bold": True, "size": 10}), ("ai-infer3 :8002 / :8003", sub)],
+        [("qwen3-embed-4b · qwen3-reranker", {"bold": True, "size": 10}), ("ai3.lwa.dk :8012 / :8003", sub)],
         line=g_inf)
     box(s, 9.65, 5.29, 3.17, 0.5,
         [("saga-db (pgvector)", {"bold": True, "size": 10}), ("korpus + audit · ns saga", sub)],
@@ -473,7 +473,7 @@ def slide_table(prs):
         ("Vidensindlæsning (idempotent)", "Job saga-ingest", "ns saga (on demand)"),
         ("Generation (Open Responses)", "qwen3.6-35b-a3b (llama.cpp)", "ai-infer1 · ai1.lwa.dk"),
         ("Query-udvidelse + guardrails", "saga-aux (Gemma 4 E4B)", "ai-infer3"),
-        ("Embeddings (1024-d)", "qwen3-embed (Qwen3-Embedding-0.6B)", "ai-infer3 (genbrugt)"),
+        ("Embeddings (2560-d)", "qwen3-embed-4b (Qwen3-Embedding-4B)", "ai3.lwa.dk (llama.cpp)"),
         ("Reranking (cross-encoder)", "qwen3-reranker (llama.cpp, remote)", "ai-infer3"),
         ("Videnskilder", "retsinformation · EUR-Lex · Datatilsynet · Digst", "eksterne (via ingest)"),
         ("GitOps + secrets + supply-chain", "Flux · Vault · GH Actions→ghcr · Kyverno", "i klyngen / CI"),
@@ -544,7 +544,7 @@ def slide_flow(prs):
         ("1", "Login + spørgsmål", "Bruger logger ind via Keycloak (OIDC) og skriver i LibreChat"),
         ("2", "Til gateway", "LibreChat POST'er til Saga RAG Gateway (OpenAI-kompat /v1) — bot vælges i dropdown"),
         ("3", "Query-udvidelse", "Flerfacetteret? saga-aux splitter i op til 3 facet-forespørgsler (RAG-fusion) — ellers ét saga-aux query-rewrite"),
-        ("4", "Embed query", "Gateway embedder forespørgslen(erne) via qwen3-embed på ai-infer3 (1024-d)"),
+        ("4", "Embed query", "Gateway embedder forespørgslen(erne) via qwen3-embed-4b på ai3 (2560-d)"),
         ("5", "Hybrid søgning", "pgvector dense (HNSW-cosine) + dansk tsvector sparse → RRF-fusion i CNPG saga-db"),
         ("6", "Rerank + gate", "qwen3-reranker (cross-encoder, ai-infer3, remote) → top-k; relevans-gate afviser off-topic"),
         ("7", "Prompt m. fencing", "Kilder fences (spotlight C3) i prompt-sandwich (C2); tool-strip (C5), input-cap (B4)"),
diff --git a/scripts/eval-ab.sh b/scripts/eval-ab.sh
index 9c58969..ad1406f 100755
--- a/scripts/eval-ab.sh
+++ b/scripts/eval-ab.sh
@@ -1,7 +1,8 @@
 #!/usr/bin/env bash
 #
-# eval-ab.sh — A/B-test af en NY embedder mod den nuværende bge-m3 på
-# golden-retrieval-sættet, uden at røre den git-sporede config.
+# eval-ab.sh — A/B-test af en NY embedder mod den nuværende embedder
+# (config/-default i dag: qwen3-embed-4b-d2560, samme som produktionens
+# ai-regler-4b) på golden-retrieval-sættet, uden at røre den git-sporede config.
 #
 # Kører i det lokale venv (README.md#kør-lokalt) med DATABASE_URL sat.
 # Hvad scriptet gør:
diff --git a/seed/ai-regler/README.md b/seed/ai-regler/README.md
index 04fd139..52d1886 100644
--- a/seed/ai-regler/README.md
+++ b/seed/ai-regler/README.md
@@ -6,7 +6,9 @@ bot-profilerne `ai-regelvejleder` og `intern-ai-raadgiver`
 (se `config/bots/`).
 
 Samlingen (`collection: ai-regler`) er defineret i `config/collections.yaml`
-og bruger embedding-modellen `bge-m3`.
+og embeddes med `qwen3-embed-4b-d2560` — samme descriptor som produktionens
+`ai-regler-4b` (den tidligere lokale `bge-m3` gik med kolonnen
+`embedding_1024`, som migration 0006 dropper).
 
 ## Indhold
 
diff --git a/spikes/saga-gateway-dotnet/Config/ConfigModels.cs b/spikes/saga-gateway-dotnet/Config/ConfigModels.cs
index a0638f7..64c3f83 100644
--- a/spikes/saga-gateway-dotnet/Config/ConfigModels.cs
+++ b/spikes/saga-gateway-dotnet/Config/ConfigModels.cs
@@ -7,16 +7,18 @@ namespace SagaGateway.Poc.Config;
 
 /// <summary>The physical pgvector columns Saga knows how to read/write.
 /// Mirrors ALLOWED_VECTOR_COLUMNS in models.py — the column name is the ONLY
-/// value interpolated into SQL, and only after this allowlist check.</summary>
+/// value interpolated into SQL, and only after this allowlist check.
+/// (embedding_1024 was dropped from the schema by migration 0006.)</summary>
 public static class VectorColumns
 {
     public static readonly IReadOnlySet<string> Allowed =
-        new HashSet<string> { "embedding_1024", "embedding_3072" };
+        new HashSet<string> { "embedding_2048", "embedding_2560", "embedding_3072" };
 
     public static readonly IReadOnlyDictionary<string, int> Dimensions =
         new Dictionary<string, int>
         {
-            ["embedding_1024"] = 1024,
+            ["embedding_2048"] = 2048,
+            ["embedding_2560"] = 2560,
             ["embedding_3072"] = 3072,
         };
 }
diff --git a/spikes/saga-gateway-dotnet/Embeddings/EmbeddingsClient.cs b/spikes/saga-gateway-dotnet/Embeddings/EmbeddingsClient.cs
index e7a16d9..78a9877 100644
--- a/spikes/saga-gateway-dotnet/Embeddings/EmbeddingsClient.cs
+++ b/spikes/saga-gateway-dotnet/Embeddings/EmbeddingsClient.cs
@@ -12,9 +12,11 @@ namespace SagaGateway.Poc.Embeddings;
 ///
 /// The descriptor names the MODEL and the expected DIMENSION (both validated on
 /// the response, exactly like _parse_openai_response). The base URL + api key
-/// come from configuration/env: the repo-default bge-m3 descriptor is
-/// backend:local with no endpoint, so in a real deployment this points at the
-/// R1 policy sidecar (see README) — the descriptor still drives model + dim.
+/// come from configuration/env: a `local`-backend descriptor (in-process Python
+/// model, no endpoint) would need a sidecar that serves it over HTTP — with the
+/// repo-default qwen3-embed-4b-d2560 every shipped descriptor is `openai` and
+/// carries its own endpoint; the configured base URL is the fallback (see
+/// README) — the descriptor still drives model + dim.
 /// </summary>
 public sealed class EmbeddingsClient
 {
diff --git a/spikes/saga-gateway-dotnet/README.md b/spikes/saga-gateway-dotnet/README.md
index d6e7da0..b8225e6 100644
--- a/spikes/saga-gateway-dotnet/README.md
+++ b/spikes/saga-gateway-dotnet/README.md
@@ -38,5 +38,8 @@ curl -s localhost:8080/v1/chat/completions -H 'Content-Type: application/json' \
 ```
 
 `config/` mountes (repo-default, ikke k8s-overlayet). En `local`-descriptor
-(fx `bge-m3`) har intet `endpoint`, og .NET kan ikke køre modellen; spiken embedder
-derfor altid over HTTP via descriptorens `endpoint` eller `Saga__Embeddings__BaseUrl`.
+(in-process Python-model, fx en sentence-transformers-embedder) har intet
+`endpoint`, og .NET kan ikke køre modellen; spiken embedder derfor altid over
+HTTP via descriptorens `endpoint` eller `Saga__Embeddings__BaseUrl`. Med
+repo-defaultets qwen3-embed-4b-d2560 er alle leverede descriptors
+`openai`-backend.
diff --git a/spikes/saga-gateway-dotnet/Retrieval/RetrievalRepository.cs b/spikes/saga-gateway-dotnet/Retrieval/RetrievalRepository.cs
index 3ba8ccf..f81e398 100644
--- a/spikes/saga-gateway-dotnet/Retrieval/RetrievalRepository.cs
+++ b/spikes/saga-gateway-dotnet/Retrieval/RetrievalRepository.cs
@@ -25,7 +25,7 @@ public sealed record RetrievedChunk(
 /// The Python gateway additionally runs a Danish plainto_tsquery sparse arm and
 /// fuses the two with RRF. Dense-only is an acceptable PoC per the issue: it
 /// still proves the load-bearing claim — that Npgsql + Pgvector read the EXACT
-/// column (embedding_1024 / embedding_3072) that the Python ingest wrote, using
+/// column (embedding_2048 / embedding_2560 / embedding_3072) that the Python ingest wrote, using
 /// the same cosine-distance operator (&lt;=&gt;) and the same halfvec cast for
 /// &gt;2000-dim columns the schema's expression index requires.
 /// </summary>
diff --git a/src/saga/config/models.py b/src/saga/config/models.py
index 16af393..b8eae86 100644
--- a/src/saga/config/models.py
+++ b/src/saga/config/models.py
@@ -21,16 +21,18 @@ REDUCTION_PREFIX_L2 = "matryoshka_prefix_l2"
 
 # The physical pgvector columns Saga knows how to write and query. A
 # descriptor's ``column`` MUST be one of these — anything else is a config
-# error, since ingest/retrieval have no column to bind to.
+# error, since ingest/retrieval have no column to bind to. embedding_1024 is
+# deliberately NOT among them: the column was dropped (migration 0006) once
+# the last descriptors naming it — the repo-default bge-m3 and the
+# qwen3-embed-4b-d1024 measurement descriptor — were retired with it.
 ALLOWED_VECTOR_COLUMNS: frozenset[str] = frozenset(
-    {"embedding_1024", "embedding_2048", "embedding_2560", "embedding_3072"})
+    {"embedding_2048", "embedding_2560", "embedding_3072"})
 
 # Map each allowed column to the vector dimension it stores. Used to
 # cross-validate that a descriptor's declared ``dimension`` matches the
 # column it writes into. 2048/2560 (migration 0004): Qwen3-Embedding-4B
 # truncated / native, searched by exact float32 scan (no index above 2000 dims).
 _COLUMN_DIMENSIONS: dict[str, int] = {
-    "embedding_1024": 1024,
     "embedding_2048": 2048,
     "embedding_2560": 2560,
     "embedding_3072": 3072,
diff --git a/src/saga/ingest/migrate.py b/src/saga/ingest/migrate.py
index 7b8d188..6779b97 100644
--- a/src/saga/ingest/migrate.py
+++ b/src/saga/ingest/migrate.py
@@ -45,7 +45,7 @@ logger = logging.getLogger("saga.ingest.migrate")
 # numbered migration file; discover_migrations() enforces contiguity, and the
 # test-suite pins SCHEMA_VERSION == max(version). Bump it in the same commit
 # that adds a new migration file.
-SCHEMA_VERSION = 5
+SCHEMA_VERSION = 6
 
 _MIGRATIONS_PACKAGE = "saga.ingest.migrations"
 # NNNN_snake_case.sql — the four-digit prefix is the ordered version.
diff --git a/src/saga/ingest/migrations/0006_drop_embedding_1024_column.sql b/src/saga/ingest/migrations/0006_drop_embedding_1024_column.sql
new file mode 100644
index 0000000..014dfe0
--- /dev/null
+++ b/src/saga/ingest/migrations/0006_drop_embedding_1024_column.sql
@@ -0,0 +1,17 @@
+-- 0006_drop_embedding_1024_column — drop the embedding_1024 column.
+--
+-- 0005 deferred this drop: back then two descriptors still named the column — the
+-- repo-default bge-m3 and the qwen3-embed-4b-d1024 measurement descriptor — so an
+-- empty column was cheaper than dropping it while usable configs referenced it.
+-- Both namings are gone in this change: the repo default binds its collections to
+-- the same qwen3-embed-4b-d2560 the k8s overlay serves, and the 1024-width
+-- measurement served its purpose (ROLLOUT-4B-2048.md chose the native 2560 width)
+-- and is removed with its column; the overlay keeps only d2048 for the width
+-- comparison. No live database holds embedding_1024 data: the 0.6B collections that
+-- wrote it were removed with their rows on 2026-11-25 (their HNSW index went with
+-- 0005) — the column is empty, nothing names it, nothing reads it.
+-- Contract step: the code before and after this migration tolerates the missing
+-- column (the pre-deploy migrate Job runs ahead of the gateway rollout, and every
+-- bound collection resolves embedding_2048/2560/3072 only).
+
+ALTER TABLE saga.chunks DROP COLUMN IF EXISTS embedding_1024;
diff --git a/src/saga/ingest/migrations/README.md b/src/saga/ingest/migrations/README.md
index f8ea6cf..1734df7 100644
--- a/src/saga/ingest/migrations/README.md
+++ b/src/saga/ingest/migrations/README.md
@@ -2,7 +2,7 @@
 
 Ordered, versioned SQL migrations with a minimal, dependency-free runner (not Alembic).
 
-- Files: `NNNN_snake_case.sql`, immutable, contiguous from `0001`: `0001_baseline.sql` (extensions, `saga` schema, `documents`, `chunks` + indexes), `0002_audit_log.sql`, `0003_feedback.sql`, `0004_wide_vector_columns.sql`, `0005_drop_embedding_1024_hnsw.sql` (the 0.6B collections' HNSW index; the column stays).
+- Files: `NNNN_snake_case.sql`, immutable, contiguous from `0001`: `0001_baseline.sql` (extensions, `saga` schema, `documents`, `chunks` + indexes), `0002_audit_log.sql`, `0003_feedback.sql`, `0004_wide_vector_columns.sql`, `0005_drop_embedding_1024_hnsw.sql` (the 0.6B collections' HNSW index), `0006_drop_embedding_1024_column.sql` (the empty 1024 column once no descriptor names it).
 - Statements are idempotent (`CREATE ... IF NOT EXISTS`, `DROP ... IF EXISTS`) and tracked, so applying to a partially built DB is safe.
 - `saga.schema_migrations (version, name, checksum, applied_at)` records applied files. The runner ensures the table, reads applied `{version: checksum}`, refuses to run if an applied file's checksum changed (add a new migration instead), then applies pending files in order, each in its own transaction together with its tracking row. Re-running is a no-op.
 
diff --git a/src/saga/ingest/schema.sql b/src/saga/ingest/schema.sql
index ded6873..775fe3a 100644
--- a/src/saga/ingest/schema.sql
+++ b/src/saga/ingest/schema.sql
@@ -3,15 +3,18 @@
 -- The schema is applied by the ordered migrations in ingest/migrations/ (run
 -- by `saga-ingest migrate` / init-db). 0001_baseline.sql + 0002_audit_log.sql
 -- + 0003_feedback.sql + 0004_wide_vector_columns.sql, less what
--- 0005_drop_embedding_1024_hnsw.sql drops, are exactly the objects below (a
--- parity test pins this; 0004 adds its columns after `ts`). Do NOT edit to
+-- 0005_drop_embedding_1024_hnsw.sql drops and less the column
+-- 0006_drop_embedding_1024_column.sql drops, are exactly the objects below
+-- (a parity test pins this; 0004 adds its columns after `ts`). Do NOT edit to
 -- change the schema — add a new numbered migration.
 --
 -- A chunk stores its vector in exactly one of the explicit dimension-named
--- columns (embedding_1024, embedding_2048, embedding_2560, embedding_3072),
--- chosen by the collection's EmbeddingDescriptor.column — the single source of
+-- columns (embedding_2048, embedding_2560, embedding_3072), chosen by the
+-- collection's EmbeddingDescriptor.column — the single source of
 -- truth shared by ingest and retrieval. There is deliberately no
--- dimension-agnostic column.
+-- dimension-agnostic column. (embedding_1024 joined the schema in 0001 and
+-- left in 0006: it was empty — nothing wrote it any more — and code no longer
+-- names it.)
 
 CREATE EXTENSION IF NOT EXISTS vector;
 CREATE EXTENSION IF NOT EXISTS pg_trgm;
@@ -42,7 +45,6 @@ CREATE TABLE IF NOT EXISTS saga.chunks (
     chunk_index    INT         NOT NULL,
     text           TEXT        NOT NULL,
     metadata       JSONB       NOT NULL DEFAULT '{}'::jsonb,
-    embedding_1024 VECTOR(1024),   -- 0005: no index (exact scan)
     embedding_3072 VECTOR(3072),
     embedding_2048 VECTOR(2048),   -- 0004: Qwen3-Embedding-4B at 2048 dims (no index: exact scan)
     embedding_2560 VECTOR(2560),   -- 0004: Qwen3-Embedding-4B native (no index: exact scan)
diff --git a/src/saga/shared/gpu.py b/src/saga/shared/gpu.py
index af22515..9986ce9 100644
--- a/src/saga/shared/gpu.py
+++ b/src/saga/shared/gpu.py
@@ -1,14 +1,17 @@
 """Single async lock that serialises GPU-bound RAG operations.
 
-Both bge-m3 (embedder) and bge-reranker-v2-m3 (cross-encoder) sit on the
-same H100 alongside vLLM. Under concurrent load, parallel forward passes
-fragment the GPU allocator and exhaust the buffer vLLM leaves behind
-(``torch.OutOfMemoryError`` on 178 MiB cuBLAS handles). Serialising the
-two models pins per-step peak memory to a single forward pass.
+The local cross-encoder (bge-reranker-v2-m3) — and any in-process
+(`backend: local`) embedder a config names — sit on the same H100
+alongside vLLM. The shipped embedding descriptors are remote (`backend:
+openai`), so today the lock effectively serialises the reranker; should a
+local embedder return, it joins the same queue. Under concurrent load, parallel
+forward passes fragment the GPU allocator and exhaust the buffer vLLM
+leaves behind (``torch.OutOfMemoryError`` on 178 MiB cuBLAS handles).
+Serialising the models pins per-step peak memory to a single forward pass.
 
-Throughput ceiling becomes ~1/(embed_ms + rerank_ms) ≈ 17 RAG-ops/s, which
-is acceptable: LLM generation takes 5-15s per chat, so hundreds of chats
-can be in-flight simultaneously while their RAG queues through this lock.
+Throughput ceiling becomes ~1/rerank_ms, which is acceptable: LLM
+generation takes 5-15s per chat, so hundreds of chats can be in-flight
+simultaneously while their rerank queues through this lock.
 """
 from __future__ import annotations
 
diff --git a/tests/eval/e0/harness.py b/tests/eval/e0/harness.py
index 43aef28..188cd5a 100644
--- a/tests/eval/e0/harness.py
+++ b/tests/eval/e0/harness.py
@@ -671,7 +671,7 @@ def corpus_digest() -> dict:
         d = sql("SELECT count(*) AS documents, md5(string_agg(id::text || '|' || coalesce(source_uri, '') || '|' ||"
                 " md5(coalesce(metadata::text, '')), ',' ORDER BY id)) AS doc_md5"
                 " FROM saga.documents WHERE collection = %s", (c,))[0]
-        k = sql("SELECT count(*) AS chunks, count(embedding_1024) AS with_embedding_1024, max(id) AS max_chunk_id,"
+        k = sql("SELECT count(*) AS chunks, count(embedding_2560) AS with_embedding_2560, max(id) AS max_chunk_id,"
                 " md5(string_agg(id::text || ':' || md5(text), ',' ORDER BY id)) AS chunk_md5"
                 " FROM saga.chunks WHERE collection = %s", (c,))[0]
         out[c] = {**d, **k}
diff --git a/tests/eval/retrieval/eval.py b/tests/eval/retrieval/eval.py
index 593ea55..5f6e577 100755
--- a/tests/eval/retrieval/eval.py
+++ b/tests/eval/retrieval/eval.py
@@ -1,7 +1,7 @@
 #!/usr/bin/env python3
 """Deterministic retrieval-evaluering for Saga's ``ai-regler-4b``-korpus.
 
-Formål: vælge embedder (bge-m3 1024 vs. Jina 3072) og reranker-konfiguration
+Formål: at vælge embedder (fx qwen3-embed-4b-d2560 2560 vs. Jina 3072) og reranker-konfiguration
 (none | local | remote) på TAL i stedet for fornemmelser. Ingen LLM-kald — kun
 embedding + hybrid retrieval + (valgfri) rerank, scoret mod det DB-grundede
 golden-sæt i ``golden-retrieval.yaml``.
@@ -728,7 +728,7 @@ def main(argv: list[str] | None = None) -> int:
     if args.config_dir:
         os.environ["SAGA_CONFIG_DIR"] = args.config_dir
     elif not os.environ.get("SAGA_CONFIG_DIR"):
-        # Uden valgt registry: repoets config/ (lokalt seedede collections, fx ai-regler på bge-m3),
+        # Uden valgt registry: repoets config/ (lokalt seedede collections, fx ai-regler på qwen3-embed-4b-d2560),
         # medmindre et run vælger en collection kun produktionsregistret kender (default ai-regler-4b).
         local = yaml.safe_load((_HERE.parents[2] / "config" / "collections.yaml").read_text(encoding="utf-8"))
         if any(r.collection not in (local or {}) for r in runs):
diff --git a/tests/eval/retrieval/runs.example.yaml b/tests/eval/retrieval/runs.example.yaml
index 9aaf06d..6e0f8df 100644
--- a/tests/eval/retrieval/runs.example.yaml
+++ b/tests/eval/retrieval/runs.example.yaml
@@ -15,19 +15,19 @@
 #   reranker_*  : kun for reranker=remote — kontrakt med den remote backend
 #                 (SAGA_RERANKER_ENDPOINT/MODEL/API_KEY).
 runs:
-  - name: bge-m3-none
+  - name: qwen-4b-none
     collection: ai-regler
     reranker: none
     top_k: 10
 
-  - name: bge-m3-local-rerank
+  - name: qwen-4b-local-rerank
     collection: ai-regler
     reranker: local
     top_k: 10
 
   # Remote reranker (saga.policy.reranker); kræver at endpointet er nåbar.
   # Fjern kommentaren for at måle den med.
-  # - name: bge-m3-remote-rerank
+  # - name: qwen-4b-remote-rerank
   #   collection: ai-regler
   #   reranker: remote
   #   top_k: 10
diff --git a/tests/integration/test_ingest_quality.py b/tests/integration/test_ingest_quality.py
index fc04dff..fc226af 100644
--- a/tests/integration/test_ingest_quality.py
+++ b/tests/integration/test_ingest_quality.py
@@ -461,7 +461,9 @@ def test_partial_session_rechecks_untouched_documents(scenario, mutation):
     with db.get_conn() as conn:
         document_id = conn.execute("SELECT id FROM saga.documents WHERE source_uri = %s", (untouched.source_uri,)).fetchone()["id"]
         if mutation == "zero_vector":
-            conn.execute("UPDATE saga.chunks SET embedding_1024 = %s WHERE document_id = %s",
+            # the descriptor's column no longer matches a fixed width (migration 0006 retired
+            # embedding_1024): resolve the physical column the same way the ingest path does
+            conn.execute(f"UPDATE saga.chunks SET {options['descriptor'].column} = %s WHERE document_id = %s",
                          (np.zeros(options["descriptor"].dimension, dtype=np.float32), document_id))
         elif mutation == "missing_row":
             conn.execute("DELETE FROM saga.chunks WHERE document_id = %s", (document_id,))
@@ -643,8 +645,8 @@ def test_unexpected_resulting_inventory_blocks_promotion(scenario, mutation):
         ).fetchone()["id"]
         if mutation == "foreign_chunk":
             conn.execute(
-                """INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, embedding_1024)
-                   SELECT %s, 'ai-regler', 0, text, metadata, embedding_1024 FROM saga.chunks LIMIT 1""",
+                f"""INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, {options['descriptor'].column})
+                   SELECT %s, 'ai-regler', 0, text, metadata, {options['descriptor'].column} FROM saga.chunks LIMIT 1""",
                 (foreign_id,),
             )
     before = _snapshot()
diff --git a/tests/integration/test_provision_lookup_db.py b/tests/integration/test_provision_lookup_db.py
index 348ce7c..4698b55 100644
--- a/tests/integration/test_provision_lookup_db.py
+++ b/tests/integration/test_provision_lookup_db.py
@@ -106,11 +106,11 @@ def test_versions_without_the_validity_filter_the_act_is_ambiguous(act):
 
 
 def _search(lookup_ids, mode: str, validity: str = "current") -> list[int]:
-    query = np.zeros(1024, np.float32)
+    query = np.zeros(2048, np.float32)
     query[500] = 1.0  # close to no chunk
     rows = retrieval._hybrid_search_sync(
         collection=COLLECTION, query="Hvad kræver prøveforordningen artikel 2?", embedding=query,
-        column="embedding_1024", fuse_top=6, validity=validity, lookup_ids=lookup_ids, lookup=mode)
+        column="embedding_2048", fuse_top=6, validity=validity, lookup_ids=lookup_ids, lookup=mode)
     return [r["chunk_id"] for r in rows]
 
 
diff --git a/tests/integration/test_query_instruction_db.py b/tests/integration/test_query_instruction_db.py
index 3a60f86..c525d04 100644
--- a/tests/integration/test_query_instruction_db.py
+++ b/tests/integration/test_query_instruction_db.py
@@ -4,7 +4,12 @@ make the stored vectors stale: the quality run's ``model_fingerprint`` (descript
 ``query_prefix``, model revision, tokenizer) and the reuse key built from it stay the same, and
 only the query (probe) vectors are recomputed. The frozen quality contract does bind the prefix
 (``descriptor_sha256``, ``embedding.query_prefix``: probe query token budgets), so it is
-re-frozen together with the descriptor. Isolated database per case (SAGA_QUALITY_TEST_DSN)."""
+re-frozen together with the descriptor. Isolated database per case (SAGA_QUALITY_TEST_DSN).
+
+The repo default now binds ai-regler to qwen3-embed-4b-d2560, whose descriptor ALREADY carries
+the production instruction, so the scenario alone can no longer provide the "no instruction
+yet" starting point the rollout grew out of: these tests start from the bare descriptor and
+re-freeze the contract exactly as build_quality_fixture would have for it."""
 
 from __future__ import annotations
 
@@ -25,21 +30,33 @@ INSTRUCTION = ("Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse
                "EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:")
 
 
-def _stored():
+def _bare(scenario):
+    """The rollout's starting point: the bound descriptor WITHOUT its query instruction."""
+    fixture, options, calls = scenario
+    bare = options["descriptor"].model_copy(update={"query_prefix": None})
+    contract = json.loads(fixture["contract_path"].read_text())
+    contract["descriptor_sha256"] = descriptor_digest(bare)
+    contract["embedding"]["query_prefix"] = ""  # what build_quality_fixture writes for a prefix-free descriptor
+    fixture["contract_path"].write_text(json.dumps(contract))
+    return fixture, {**options, "descriptor": bare}, calls
+
+
+def _stored(descriptor):
+    # the physical column follows the descriptor's column: migration 0006 retired embedding_1024
     with db.get_conn() as conn:
-        return conn.execute("""
+        return conn.execute(f"""
             SELECT (SELECT jsonb_agg(jsonb_build_object('id', c.id, 'text', c.text, 'metadata', c.metadata,
-                                                        'vector', c.embedding_1024::text) ORDER BY c.id)
+                                                        'vector', c.{descriptor.column}::text) ORDER BY c.id)
                     FROM saga.chunks c) AS chunks,
                    (SELECT jsonb_agg(d.metadata->'_quality'->'model_fingerprint' ORDER BY d.id)
                     FROM saga.documents d) AS fingerprints""").fetchone()
 
 
 def test_turning_on_a_query_instruction_reembeds_no_passage(scenario, monkeypatch):
-    fixture, options, calls = scenario
+    fixture, options, calls = _bare(scenario)
     first = quality_run.run_quality_ingest(fixture["documents"], **options)
     assert first.promoted is True
-    before = _stored()
+    before = _stored(options["descriptor"])
 
     descriptor = options["descriptor"].model_copy(update={"query_prefix": INSTRUCTION})
     contract = json.loads(fixture["contract_path"].read_text())
@@ -59,11 +76,11 @@ def test_turning_on_a_query_instruction_reembeds_no_passage(scenario, monkeypatc
 
     assert rerun.promoted is True and all(d["reused"] for d in rerun.documents)
     assert seen == [("query", INSTRUCTION)]  # the probe queries, with the instruction; no passage
-    assert _stored() == before  # same vectors, texts, metadata and model fingerprints
+    assert _stored(options["descriptor"]) == before  # same vectors, texts, metadata and model fingerprints
 
 
 def test_the_frozen_contract_still_binds_the_query_instruction(scenario):
-    fixture, options, calls = scenario
+    fixture, options, calls = _bare(scenario)
     quality_run.run_quality_ingest(fixture["documents"], **options)
     descriptor = options["descriptor"].model_copy(update={"query_prefix": INSTRUCTION})
     calls.clear()
diff --git a/tests/integration/test_sparse_mode_db.py b/tests/integration/test_sparse_mode_db.py
index e0db356..055ae14 100644
--- a/tests/integration/test_sparse_mode_db.py
+++ b/tests/integration/test_sparse_mode_db.py
@@ -36,10 +36,10 @@ def chunks(isolated_database):
             (COLLECTION, "0" * 64)).fetchone()["id"]
         ids = []
         for i, text in enumerate(TEXTS):
-            vec = np.zeros(1024, np.float32)
+            vec = np.zeros(2048, np.float32)
             vec[i] = 1.0
             ids.append(conn.execute(
-                "INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, embedding_1024)"
+                "INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, embedding_2048)"
                 " VALUES (%s, %s, %s, %s, '{}', %s) RETURNING id", (doc, COLLECTION, i, text, vec)).fetchone()["id"])
         conn.commit()
     return ids
@@ -90,12 +90,12 @@ def test_a_query_without_lexemes_gives_an_empty_arm_without_error(chunks, query)
 
 
 def test_the_hybrid_search_runs_in_both_modes(chunks, monkeypatch):
-    query = np.zeros(1024, np.float32)
+    query = np.zeros(2048, np.float32)
     query[1] = 1.0  # dense favours chunk 2; the keyword arm favours chunk 1
     for mode, expect_sparse in (("all_terms", False), ("any_terms", True)):
         monkeypatch.setattr(settings, "retrieval_sparse_mode", mode)
         hits = retrieval._hybrid_search_sync(collection=COLLECTION, query=QUESTION, embedding=query,
-                                             column="embedding_1024", fuse_top=10)
+                                             column="embedding_2048", fuse_top=10)
         ids = [h["chunk_id"] for h in hits]
         assert ids[0] == chunks[1] if not expect_sparse else chunks[0] in ids[:2]
         rrf = {h["chunk_id"]: float(h["rrf_score"]) for h in hits}
diff --git a/tests/integration/test_wide_vector_columns_db.py b/tests/integration/test_wide_vector_columns_db.py
index 68cf279..fd61725 100644
--- a/tests/integration/test_wide_vector_columns_db.py
+++ b/tests/integration/test_wide_vector_columns_db.py
@@ -40,9 +40,9 @@ def test_wide_columns_store_exactly_and_rank_at_float32(isolated_database, width
                               source_uri="https://example.test/a", title="A", text="\n".join(chunks), chunks=chunks,
                               embeddings=stored, descriptor=descriptor)
         conn.commit()
-        rows = conn.execute(f"SELECT chunk_index, embedding_{width}::real[] AS e, embedding_1024 IS NULL AS no1024 "
+        rows = conn.execute(f"SELECT chunk_index, embedding_{width}::real[] AS e "
                             "FROM saga.chunks ORDER BY chunk_index").fetchall()
-    assert len(rows) == len(chunks) and all(r["no1024"] for r in rows)
+    assert len(rows) == len(chunks)
     assert np.array_equal(np.asarray([r["e"] for r in rows], dtype=np.float32), stored)
 
     query = _finalize(_vectors(1, seed=7), descriptor)[0]
diff --git a/tests/unit/test_applicability_logic.py b/tests/unit/test_applicability_logic.py
index 2d3f093..63ffb06 100644
--- a/tests/unit/test_applicability_logic.py
+++ b/tests/unit/test_applicability_logic.py
@@ -299,8 +299,8 @@ def test_assemble_shares_one_chunk_between_topics_and_keeps_chunks_of_one_docume
 
 
 def test_hybrid_sql_is_restricted_to_documents_only_when_asked():
-    plain = build_hybrid_sql("embedding_1024")
-    filtered = build_hybrid_sql("embedding_1024", filtered=True)
+    plain = build_hybrid_sql("embedding_2048")
+    filtered = build_hybrid_sql("embedding_2048", filtered=True)
     assert "uri_parts" not in plain
     assert "uri_parts" in filtered
     assert filtered.count("strpos(d.source_uri, p.part)") == 2  # dense and sparse arms
diff --git a/tests/unit/test_config.py b/tests/unit/test_config.py
index 4093970..af55af8 100644
--- a/tests/unit/test_config.py
+++ b/tests/unit/test_config.py
@@ -36,13 +36,13 @@ def test_real_config_resolves_ai_regelvejleder_chain() -> None:
     assert bot.features.vision is True
 
     coll = reg.collection(bot.collection)
-    assert coll.embedding == "bge-m3"
+    assert coll.embedding == "qwen3-embed-4b-d2560"
 
     emb = reg.embedding_for_collection(bot.collection)
-    assert emb.name == "bge-m3"
-    assert emb.column == "embedding_1024"
-    assert emb.dimension == 1024
-    assert emb.backend == "local"
+    assert emb.name == "qwen3-embed-4b-d2560"
+    assert emb.column == "embedding_2560"
+    assert emb.dimension == 2560
+    assert emb.backend == "openai"
 
 
 def test_real_config_uses_audience_specific_guardrail_profiles() -> None:
@@ -88,19 +88,21 @@ def _build_config(
     return root
 
 
-# Reusable valid fragments.
+# Reusable valid fragments (2048: the narrowest allowed column keeps the
+# fixtures honest about a NON-default width).
 _VALID_EMBEDDINGS = """
-    bge-m3:
-      model: BAAI/bge-m3
-      backend: local
-      dimension: 1024
-      column: embedding_1024
+    embed-2048:
+      model: some/embed
+      backend: openai
+      endpoint: http://embeds:8000/v1
+      dimension: 2048
+      column: embedding_2048
       normalize: true
 """
 
 _VALID_COLLECTIONS = """
     ai-regler:
-      embedding: bge-m3
+      embedding: embed-2048
       description: Test.
 """
 
@@ -152,10 +154,11 @@ def test_reject_column_outside_allowlist(tmp_path: Path) -> None:
     root = _build_config(
         tmp_path,
         embeddings="""
-            bge-m3:
-              model: BAAI/bge-m3
-              backend: local
-              dimension: 1024
+            embed-2048:
+              model: some/embed
+              backend: openai
+              endpoint: http://embeds:8000/v1
+              dimension: 2048
               column: embedding
               normalize: true
         """,
@@ -166,17 +169,41 @@ def test_reject_column_outside_allowlist(tmp_path: Path) -> None:
         ConfigRegistry.load(root)
 
 
-def test_reject_dimension_column_mismatch(tmp_path: Path) -> None:
+def test_reject_retired_embedding_1024_column(tmp_path: Path) -> None:
+    """0006 dropped the column; a descriptor naming it must not load again."""
     root = _build_config(
         tmp_path,
         embeddings="""
             bge-m3:
               model: BAAI/bge-m3
               backend: local
-              dimension: 3072
+              dimension: 1024
               column: embedding_1024
               normalize: true
         """,
+        collections="""
+            ai-regler:
+              embedding: bge-m3
+              description: Test.
+        """,
+        bots={"test-bot.yaml": _bot()},
+    )
+    with pytest.raises(ConfigError, match="allowed vector column"):
+        ConfigRegistry.load(root)
+
+
+def test_reject_dimension_column_mismatch(tmp_path: Path) -> None:
+    root = _build_config(
+        tmp_path,
+        embeddings="""
+            embed-2048:
+              model: some/embed
+              backend: openai
+              endpoint: http://embeds:8000/v1
+              dimension: 3072
+              column: embedding_2048
+              normalize: true
+        """,
         collections=_VALID_COLLECTIONS,
         bots={"test-bot.yaml": _bot()},
     )
diff --git a/tests/unit/test_embedding_parity.py b/tests/unit/test_embedding_parity.py
index 2b69b4b..95a29f2 100644
--- a/tests/unit/test_embedding_parity.py
+++ b/tests/unit/test_embedding_parity.py
@@ -85,10 +85,11 @@ def test_ingest_retrieval_column_parity_real(collection: str) -> None:
     _assert_parity(_REAL_REG, collection)
 
 
-# --- a synthetic registry that also exercises the 3072 column --------------
-# The shipped config only uses bge-m3 -> embedding_1024 today. A synthetic
-# tmp_path registry adds a 3072-dim collection so the parity invariant is proven
-# for the OTHER allowed column too, not just the one the repo happens to use now.
+# --- a synthetic registry that also exercises the two other columns ----------
+# The shipped config binds every collection to qwen3-embed-4b-d2560 -> embedding_2560
+# today. A synthetic tmp_path registry adds collections under embedding_2048 and
+# embedding_3072 so the parity invariant is proven for the OTHER allowed columns
+# too, not just the one the repo ships.
 
 
 def _write(path: Path, content: str) -> None:
@@ -101,11 +102,12 @@ def _synthetic_registry(tmp_path: Path) -> ConfigRegistry:
     _write(
         root / "embeddings.yaml",
         """
-        bge-m3:
-          model: BAAI/bge-m3
-          backend: local
-          dimension: 1024
-          column: embedding_1024
+        mid-2048:
+          model: some/mid-embed
+          backend: openai
+          endpoint: http://embeds:8000/v1
+          dimension: 2048
+          column: embedding_2048
           normalize: true
         big-3072:
           model: some/large-embed
@@ -120,7 +122,7 @@ def _synthetic_registry(tmp_path: Path) -> ConfigRegistry:
         root / "collections.yaml",
         """
         ai-regler:
-          embedding: bge-m3
+          embedding: mid-2048
           description: AI-regler.
         synthetic-3072:
           embedding: big-3072
@@ -147,7 +149,7 @@ def test_ingest_retrieval_column_parity_synthetic(tmp_path: Path) -> None:
     for collection in collections:
         _assert_parity(reg, collection)
 
-    # Explicit: the synthetic 3072 collection really does resolve to the OTHER
-    # allowed column, so this test genuinely covers embedding_3072.
+    # Explicit: the synthetic collections really do resolve to the OTHER
+    # allowed columns, so this test genuinely covers 2048 and 3072.
     assert resolve_column(reg.embedding_for_collection("synthetic-3072")) == "embedding_3072"
-    assert resolve_column(reg.embedding_for_collection("ai-regler")) == "embedding_1024"
+    assert resolve_column(reg.embedding_for_collection("ai-regler")) == "embedding_2048"
diff --git a/tests/unit/test_embedding_query_prefix.py b/tests/unit/test_embedding_query_prefix.py
index f0d90a3..0ac78d6 100644
--- a/tests/unit/test_embedding_query_prefix.py
+++ b/tests/unit/test_embedding_query_prefix.py
@@ -24,7 +24,7 @@ PREFIX = "Instruct: Given a question, retrieve the provisions that govern it\nQu
 
 def _descriptor(**extra) -> EmbeddingDescriptor:
     return EmbeddingDescriptor(name="e", model="m", backend="openai", endpoint="http://embed.test/v1",
-                               dimension=1024, column="embedding_1024", **extra)
+                               dimension=2048, column="embedding_2048", **extra)
 
 
 @pytest.fixture
@@ -35,7 +35,7 @@ def sent(monkeypatch) -> list[list[str]]:
     def handler(request: httpx.Request) -> httpx.Response:
         texts = json.loads(request.content)["input"]
         inputs.append(texts)
-        return httpx.Response(200, json={"data": [{"index": i, "embedding": [1.0] + [0.0] * 1023}
+        return httpx.Response(200, json={"data": [{"index": i, "embedding": [1.0] + [0.0] * 2047}
                                                   for i in range(len(texts))]})
 
     transport = httpx.MockTransport(handler)
diff --git a/tests/unit/test_embedding_reduction.py b/tests/unit/test_embedding_reduction.py
index 83eb84c..c7aeaf6 100644
--- a/tests/unit/test_embedding_reduction.py
+++ b/tests/unit/test_embedding_reduction.py
@@ -1,5 +1,5 @@
 """A descriptor whose model returns more dimensions than its column stores (Qwen3-Embedding-4B:
-2560 native, 1024 stored): the client requires exactly the native width and keeps the Matryoshka
+2560 native, 2048 stored): the client requires exactly the native width and keeps the Matryoshka
 prefix, L2-renormalised, through the one shared reduction (embedding_arms.reduce_and_normalise)
 for ingest (embed_texts) and gateway (embed_query/embed_queries) alike. Any other width is refused.
 The serialised descriptor (ingest model fingerprint, frozen-contract digest) covers native width,
@@ -7,7 +7,9 @@ stored width and reduction, and is unchanged for descriptors that do not use the
 
 The fixture vectors are three passage vectors of the arms-4b staging run (2026-11-22, the
 temporary qwen3-embed-4b server, 2560 dims) and their 1024-dim reduction as the arm comparison
-computed it (arm A1)."""
+computed it (arm A1). The 1024 column that reduction was stored into is gone (migration 0006);
+the fixture stays as the reduction's MEASURED pin - reduce_and_normalise(vectors, 1024) must
+still compute those bytes - while the pipeline tests below use the surviving d2048 descriptor."""
 
 from __future__ import annotations
 
@@ -42,7 +44,7 @@ def registry() -> ConfigRegistry:
 
 @pytest.fixture(scope="module")
 def d4b(registry) -> EmbeddingDescriptor:
-    return registry.embedding("qwen3-embed-4b-d1024")
+    return registry.embedding("qwen3-embed-4b-d2048")
 
 
 def _serve(monkeypatch, vectors: np.ndarray) -> list[list[str]]:
@@ -62,7 +64,9 @@ def _serve(monkeypatch, vectors: np.ndarray) -> list[list[str]]:
     return sent
 
 
-def test_fixture_is_the_arm_comparisons_reduction():
+def test_the_shared_reduction_still_reproduces_the_arms_a1_reduction():
+    """The 1024 reduction is the one width with an externally measured pin (arm A1, 2026-11-22):
+    it keeps the shared function honest even though the column it stored into is dropped (0006)."""
     assert NATIVE.shape == (3, 2560) and STORED.shape == (3, 1024)
     assert np.array_equal(reduce_and_normalise(NATIVE, 1024).astype(np.float32), STORED)
 
@@ -72,10 +76,11 @@ def test_ingest_and_gateway_reduce_native_vectors_with_the_shared_function(monke
     passages = embedding.embed_texts(["a", "b", "c"], d4b)  # the ingest path
     one = asyncio.run(embedding.embed_query("q", d4b))  # gateway, one query
     many = asyncio.run(embedding.embed_queries(["q1", "q2", "q3"], d4b))  # gateway, multi-query
-    assert passages.dtype == np.float32 and passages.shape == (3, 1024)
-    assert np.array_equal(passages, STORED)
-    assert np.array_equal(one, STORED[0])
-    assert np.array_equal(np.stack(many), STORED)
+    expected = reduce_and_normalise(NATIVE, 2048).astype(np.float32)
+    assert passages.dtype == np.float32 and passages.shape == (3, 2048)
+    assert np.array_equal(passages, expected)
+    assert np.array_equal(one, expected[0])
+    assert np.array_equal(np.stack(many), expected)
     assert np.allclose(np.linalg.norm(passages, axis=1), 1.0, atol=1e-6)
     # no "dimensions" request parameter: the server ignores it; the prefix stays query-only
     assert sent[0] == ["a", "b", "c"] and sent[1] == [d4b.query_prefix + "q"]
@@ -95,7 +100,9 @@ def test_2048_truncates_and_2560_keeps_the_native_vector(monkeypatch, registry):
 def test_wide_columns_are_allowed_with_their_widths():
     from saga.config import ALLOWED_VECTOR_COLUMNS
 
-    assert {"embedding_2048", "embedding_2560"} <= ALLOWED_VECTOR_COLUMNS
+    assert {"embedding_2048", "embedding_2560", "embedding_3072"} <= ALLOWED_VECTOR_COLUMNS
+    # 0006 retired embedding_1024 together with its last descriptors; it must stay out.
+    assert "embedding_1024" not in ALLOWED_VECTOR_COLUMNS
     with pytest.raises(ValidationError, match="does not match column"):
         EmbeddingDescriptor(name="e", model="m", backend="openai", endpoint="http://e.test/v1",
                             dimension=2048, column="embedding_2560")
@@ -112,7 +119,7 @@ def test_a_backend_returning_another_width_is_refused(monkeypatch, d4b, registry
 
 def test_a_zero_prefix_is_refused_not_stored(monkeypatch, d4b):
     vector = np.zeros((1, 2560), dtype=np.float32)
-    vector[0, 2000] = 1.0  # non-zero only beyond the stored prefix
+    vector[0, 2400] = 1.0  # non-zero only beyond the stored 2048 prefix
     _serve(monkeypatch, vector)
     with pytest.raises(RuntimeError, match="reduction"):
         embedding.embed_texts(["a"], d4b)
@@ -120,16 +127,15 @@ def test_a_zero_prefix_is_refused_not_stored(monkeypatch, d4b):
 
 def test_only_ai_regler_4b_uses_4b_and_the_answer_bots_search_it(registry):
     shapes = {}
-    for width in (1024, 2048, 2560):
+    for width in (2048, 2560):
         d = registry.embedding(f"qwen3-embed-4b-d{width}")
         shapes[width] = (d.model, d.dimension, d.output_dimensions, d.column)
         assert d.context_tokens == 4096 and d.normalize
         assert d.query_prefix and d.query_prefix == registry.embedding("qwen3-embed-4b-d2560").query_prefix
-    assert shapes == {1024: ("qwen3-embed-4b", 1024, 2560, "embedding_1024"),
-                      2048: ("qwen3-embed-4b", 2048, 2560, "embedding_2048"),
+    assert shapes == {2048: ("qwen3-embed-4b", 2048, 2560, "embedding_2048"),
                       2560: ("qwen3-embed-4b", 2560, None, "embedding_2560")}
     bound = {name: registry.collection(name).embedding for name in registry._collections}
-    assert bound == {"ai-regler-4b": "qwen3-embed-4b-d2560"}  # d1024/d2048: measurement only
+    assert bound == {"ai-regler-4b": "qwen3-embed-4b-d2560"}  # d2048: measurement only
     # rollout step D: the answer bots search ai-regler-4b; G3b: applicability and its source scope too
     on_4b = {name for name in registry._bots if registry.bot(name).collection == "ai-regler-4b"}
     assert on_4b == {"ai-regelvejleder", "intern-ai-raadgiver"}
@@ -138,18 +144,23 @@ def test_only_ai_regler_4b_uses_4b_and_the_answer_bots_search_it(registry):
 
 
 def test_descriptors_without_the_new_fields_serialise_as_before():
-    bge = ConfigRegistry.load(ROOT / "config").embedding("bge-m3")  # the repo default: no reduction, no context
-    dumped = bge.model_dump(mode="json")
+    # The repo default's former field-less example (bge-m3) is retired with embedding_1024
+    # (migration 0006); the serialisation guarantee is descriptor-independent, so a synthetic
+    # field-less descriptor now stands in for it.
+    plain = EmbeddingDescriptor(name="fixture-plain", model="m", backend="openai",
+                                 endpoint="http://embed.test/v1", dimension=2048, column="embedding_2048")
+    dumped = plain.model_dump(mode="json")
     assert "output_dimensions" not in dumped and "context_tokens" not in dumped and "reduction" not in dumped
-    # pinned (2026-11-25): a serialisation change would move every ingest fingerprint and frozen-contract digest
-    assert descriptor_digest(bge) == "4de86f8fa7d9ad3e591950fff396b226ee0d10e0fc6e978083a3e7e1eeb349de"
-    assert digest_json(bge.model_dump(mode="json", exclude={"query_prefix"})) == (
-        "961e26138c7555496421c0cf0d6cc65f78608fdbafb02becd856cad217ef7fe1")
+    # pinned at the embedding_1024 retirement: a serialisation change would move every ingest
+    # fingerprint and frozen-contract digest
+    assert descriptor_digest(plain) == "ab29daf593035bc629f722062ec3d206615a9f482773f8e95898dce750019db2"
+    assert digest_json(plain.model_dump(mode="json", exclude={"query_prefix"})) == (
+        "d92200d4d7314016e97df8a81d6cc87f714e28438ea950a3466e265108ba5ae2")
 
 
 def test_the_fingerprint_covers_native_width_stored_width_and_reduction(d4b):
     dumped = d4b.model_dump(mode="json", exclude={"query_prefix"})  # the ingest fingerprint's part
-    assert (dumped["output_dimensions"], dumped["dimension"], dumped["reduction"]) == (2560, 1024, REDUCTION_PREFIX_L2)
+    assert (dumped["output_dimensions"], dumped["dimension"], dumped["reduction"]) == (2560, 2048, REDUCTION_PREFIX_L2)
     other_native = d4b.model_copy(update={"output_dimensions": 4096})
     assert digest_json(other_native.model_dump(mode="json", exclude={"query_prefix"})) != digest_json(dumped)
     same_model_native = d4b.model_copy(update={"output_dimensions": None})
@@ -157,7 +168,7 @@ def test_the_fingerprint_covers_native_width_stored_width_and_reduction(d4b):
 
 
 @pytest.mark.parametrize("extra, message", [
-    ({"output_dimensions": 1024}, "must exceed dimension"),
+    ({"output_dimensions": 2048}, "must exceed dimension"),
     ({"output_dimensions": 512}, "must exceed dimension"),
     ({"output_dimensions": 2560, "normalize": False}, "needs normalize"),
     ({"context_tokens": 0}, "greater than 0"),
@@ -165,4 +176,4 @@ def test_the_fingerprint_covers_native_width_stored_width_and_reduction(d4b):
 def test_invalid_reduction_settings_are_refused(extra, message):
     with pytest.raises(ValidationError, match=message):
         EmbeddingDescriptor(name="e", model="m", backend="openai", endpoint="http://e.test/v1",
-                            dimension=1024, column="embedding_1024", **extra)
+                            dimension=2048, column="embedding_2048", **extra)
diff --git a/tests/unit/test_gateway_retrieval.py b/tests/unit/test_gateway_retrieval.py
index ce1fc14..3bdb576 100644
--- a/tests/unit/test_gateway_retrieval.py
+++ b/tests/unit/test_gateway_retrieval.py
@@ -34,11 +34,12 @@ def _build_registry(tmp_path: Path) -> ConfigRegistry:
     _write(
         root / "embeddings.yaml",
         """
-        bge-m3:
-          model: BAAI/bge-m3
-          backend: local
-          dimension: 1024
-          column: embedding_1024
+        mid-2048:
+          model: some/mid-embed
+          backend: openai
+          endpoint: http://embeds:8000/v1
+          dimension: 2048
+          column: embedding_2048
           normalize: true
         big-3072:
           model: some/large-embed
@@ -53,7 +54,7 @@ def _build_registry(tmp_path: Path) -> ConfigRegistry:
         root / "collections.yaml",
         """
         ai-regler:
-          embedding: bge-m3
+          embedding: mid-2048
           description: AI-regler.
         synthetic-3072:
           embedding: big-3072
@@ -73,13 +74,13 @@ def _build_registry(tmp_path: Path) -> ConfigRegistry:
     return ConfigRegistry.load(root)
 
 
-def test_column_resolved_from_registry_1024(tmp_path: Path) -> None:
+def test_column_resolved_from_registry_2048(tmp_path: Path) -> None:
     reg = _build_registry(tmp_path)
     column = reg.embedding_for_collection("ai-regler").column
-    assert column == "embedding_1024"
+    assert column == "embedding_2048"
 
     sql = build_hybrid_sql(column)
-    assert "embedding_1024 <=> %(embedding)s" in sql
+    assert "embedding_2048 <=> %(embedding)s" in sql
     assert "embedding_3072" not in sql
     # bind params, not identifiers, for the rest.
     assert "WHERE collection = %(collection)s" in sql  # dense arm
@@ -94,8 +95,8 @@ def test_column_resolved_from_registry_3072(tmp_path: Path) -> None:
 
     sql = build_hybrid_sql(column)
     assert "embedding_3072 <=> %(embedding)s" in sql and "halfvec" not in sql
-    # the 1024 column must not leak into a 3072 collection's query.
-    assert "embedding_1024" not in sql
+    # the 2048 column must not leak into a 3072 collection's query.
+    assert "embedding_2048" not in sql
 
 
 def test_build_hybrid_sql_rejects_unknown_column() -> None:
@@ -108,17 +109,18 @@ def test_build_hybrid_sql_rejects_unknown_column() -> None:
 def test_build_hybrid_sql_is_exact_float32_unless_halfvec_is_opted_in() -> None:
     """Every column is compared at its stored float32 precision by default (the dense arm is an
     exact scan, so the halfvec cast of an expression index buys nothing but precision loss);
-    ``retrieval_dense_halfvec`` / ``halfvec=True`` restores the cast for columns over 2000 dims
-    and never touches a column within the plain-vector limit."""
-    for column in ("embedding_1024", "embedding_2048", "embedding_2560", "embedding_3072"):
+    ``retrieval_dense_halfvec`` / ``halfvec=True`` restores the cast for columns over 2000 dims.
+    Since migration 0006 every remaining column is over the plain-vector limit (2048 included),
+    so the opt-in applies to each; the 1024 column was the last sub-limit exception."""
+    for column in ("embedding_2048", "embedding_2560", "embedding_3072"):
         sql = build_hybrid_sql(column)
         assert "halfvec" not in sql
         assert f"{column} <=> %(embedding)s" in sql and f"c.{column} <=> %(embedding)s" in sql
-    assert "halfvec" not in build_hybrid_sql("embedding_1024", halfvec=True)
     for column, dim in (("embedding_2048", 2048), ("embedding_2560", 2560), ("embedding_3072", 3072)):
         sql = build_hybrid_sql(column, halfvec=True)
         assert f"{column}::halfvec({dim}) <=> %(embedding)s::halfvec({dim})" in sql
         assert f"c.{column}::halfvec({dim})" in sql
+        assert f"{column} <=> %(embedding)s" not in sql
 
 
 def test_the_halfvec_setting_is_off_by_default_and_read_per_query(monkeypatch) -> None:
@@ -192,7 +194,7 @@ async def test_retrieve_multi_unions_pools_and_routes_rerank_to_home_facet(
         collection="ai-regler",
         subqueries=[(original, emb), (ai_facet, emb), (gdpr_facet, emb)],
         rerank_query=original,
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=10,
         use_reranker=True,
         union_cap=60,
@@ -253,7 +255,7 @@ async def test_each_facets_best_hit_outranks_another_facets_tail(monkeypatch) ->
             ("overførsel til tredjelande efter GDPR kapitel V", emb),
         ],
         rerank_query="original",
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=10,
         use_reranker=True,
         union_cap=60,
@@ -318,7 +320,7 @@ async def test_retrieve_multi_best_facet_score_survives_gate(monkeypatch) -> Non
         collection="ai-regler",
         subqueries=[(original, emb), (gdpr_facet, emb)],
         rerank_query=original,  # scoring against THIS would gate the GDPR chunk out
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
         union_cap=60,
@@ -344,7 +346,7 @@ async def test_retrieve_multi_gate_empty_when_both_floors_missed(monkeypatch) ->
         collection="ai-regler",
         subqueries=[("q1", emb), ("q2", emb)],
         rerank_query="q1",
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
         union_cap=60,
@@ -368,7 +370,7 @@ async def test_retrieve_multi_dense_floor_rescues_low_rerank(monkeypatch) -> Non
         collection="ai-regler",
         subqueries=[("q1", emb), ("q2", emb)],
         rerank_query="q1",
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
         union_cap=60,
@@ -394,7 +396,7 @@ async def test_retrieve_single_query_preserves_sql_order(monkeypatch) -> None:
         collection="ai-regler",
         query="q",
         embedding=emb,
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
     )
@@ -428,7 +430,7 @@ async def test_rerank_failure_serves_rrf_order_instead_of_raising(monkeypatch) -
         collection="ai-regler",
         query="q",
         embedding=emb,
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
     )
@@ -458,7 +460,7 @@ async def test_rerank_failure_still_honours_the_dense_floor(monkeypatch) -> None
         collection="ai-regler",
         query="q",
         embedding=emb,
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
     )
@@ -480,7 +482,7 @@ async def test_multi_query_rerank_failure_also_degrades(monkeypatch) -> None:
         collection="ai-regler",
         subqueries=[("q1", emb), ("q2", emb)],
         rerank_query="q1",
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
         union_cap=60,
@@ -637,7 +639,7 @@ def adopted(monkeypatch, tmp_path: Path) -> str:
     root = tmp_path / "config"
     shutil.copytree(Path(__file__).resolve().parents[2] / "config", root)
     with (root / "collections.yaml").open("a", encoding="utf-8") as f:
-        f.write("\nadopted:\n  embedding: bge-m3\n  description: Kun vedtagne tekster.\n"
+        f.write("\nadopted:\n  embedding: qwen3-embed-4b-d2560\n  description: Kun vedtagne tekster.\n"
                 "  validity_filter: current_adopted\n")
     registry = ConfigRegistry.load(root)
     monkeypatch.setattr(retr_module, "get_registry", lambda: registry)
@@ -645,20 +647,20 @@ def adopted(monkeypatch, tmp_path: Path) -> str:
 
 
 def test_validity_filter_restricts_both_arms() -> None:
-    plain = build_hybrid_sql("embedding_1024")
+    plain = build_hybrid_sql("embedding_2048")
     assert "as_of" not in plain and "replacedBy" not in plain  # off: the SQL is what it was
 
-    sql = build_hybrid_sql("embedding_1024", validity="current_adopted")
+    sql = build_hybrid_sql("embedding_2048", validity="current_adopted")
     assert sql.count("d.metadata->>'replacedBy' IS NOT NULL") == 2  # dense arm and sparse arm
     assert sql.count("d.metadata->>'status' IN ('draft', 'proposal')") == 2
     assert sql.count("d.metadata->>'inForceTo' < %(as_of)s") == 2
     # `current` keeps the proposals: a general Q&A collection answers about them, labelled.
-    current = build_hybrid_sql("embedding_1024", validity="current")
+    current = build_hybrid_sql("embedding_2048", validity="current")
     assert current.count("d.metadata->>'replacedBy' IS NOT NULL") == 2 and "'draft'" not in current
     assert "AND document_id NOT IN" in sql and "AND c.document_id NOT IN" in sql
     assert "uri_parts" not in sql
 
-    both = build_hybrid_sql("embedding_1024", filtered=True, validity="current")
+    both = build_hybrid_sql("embedding_2048", filtered=True, validity="current")
     assert both.count("%(uri_parts)s") == 2 and both.count("%(as_of)s") == 2
 
 
@@ -671,7 +673,7 @@ async def test_validity_filter_follows_the_collection_and_leaves_pinned_searches
 
     monkeypatch.setattr(retr_module, "_hybrid_search_sync", fake_hybrid)
     emb = np.zeros(4, dtype=np.float32)
-    common = {"column": "embedding_1024", "top_k": 6, "use_reranker": False}
+    common = {"column": "embedding_2048", "top_k": 6, "use_reranker": False}
 
     # No argument: the collection's own setting decides, for every sub-query.
     await retrieve_multi(
@@ -708,10 +710,10 @@ async def test_validity_filter_follows_the_collection_and_leaves_pinned_searches
 
 
 def test_the_other_pool_is_the_complement_of_the_binding_pool() -> None:
-    assert "sourceType" not in build_hybrid_sql("embedding_1024")  # one pool: the SQL is what it was
+    assert "sourceType" not in build_hybrid_sql("embedding_2048")  # one pool: the SQL is what it was
 
-    binding = build_hybrid_sql("embedding_1024", pool="binding")
-    other = build_hybrid_sql("embedding_1024", pool="other")
+    binding = build_hybrid_sql("embedding_2048", pool="binding")
+    other = build_hybrid_sql("embedding_2048", pool="other")
     declared = "(SELECT d.id FROM saga.documents d WHERE d.collection = %(collection)s AND d.metadata->>'sourceType' = 'binding')"
     # Both arms of each search; and "other" is NOT IN the very set "binding" is IN, so a
     # document with no sourceType (a NULL a `<>` comparison would drop) lands in "other".
@@ -719,7 +721,7 @@ def test_the_other_pool_is_the_complement_of_the_binding_pool() -> None:
     assert other.count("document_id NOT IN " + declared) == 2
     assert "NOT IN " + declared not in binding
 
-    with_validity = build_hybrid_sql("embedding_1024", validity="current", pool="binding")
+    with_validity = build_hybrid_sql("embedding_2048", validity="current", pool="binding")
     assert with_validity.count("replacedBy") == 2 and with_validity.count("IN " + declared) == 2
 
 
@@ -756,7 +758,7 @@ async def test_two_pools_hold_places_for_binding_chunks_that_pass_the_relevance_
 
     out = await retrieve(
         collection=adopted, query="q", embedding=np.zeros(4, dtype=np.float32),
-        column="embedding_1024", top_k=6, use_reranker=True, candidate_pools="binding_and_other",
+        column="embedding_2048", top_k=6, use_reranker=True, candidate_pools="binding_and_other",
     )
 
     assert [(c["pool"], c["fuse_top"]) for c in calls] == [
@@ -775,7 +777,7 @@ async def test_binding_chunks_under_the_relevance_floor_get_no_held_place(monkey
 
     out = await retrieve(
         collection=adopted, query="q", embedding=np.zeros(4, dtype=np.float32),
-        column="embedding_1024", top_k=6, use_reranker=True, candidate_pools="binding_and_other",
+        column="embedding_2048", top_k=6, use_reranker=True, candidate_pools="binding_and_other",
     )
 
     # Only 11 passes the floor: one held place, five for the best of the rest.
@@ -792,7 +794,7 @@ async def test_added_places_serve_the_top_k_as_ranked_and_binding_chunks_after_t
 
     async def served(places):
         out = await retrieve(
-            collection=adopted, query="q", embedding=np.zeros(4, dtype=np.float32), column="embedding_1024",
+            collection=adopted, query="q", embedding=np.zeros(4, dtype=np.float32), column="embedding_2048",
             top_k=6, use_reranker=True, candidate_pools="binding_and_other", binding_places=places,
         )
         return [h["chunk_id"] for h in out]
@@ -811,7 +813,7 @@ async def test_two_pools_without_a_reranker_hold_places_by_the_dense_floor(monke
 
     out = await retrieve(
         collection=adopted, query="q", embedding=np.zeros(4, dtype=np.float32),
-        column="embedding_1024", top_k=2, use_reranker=False, candidate_pools="binding_and_other",
+        column="embedding_2048", top_k=2, use_reranker=False, candidate_pools="binding_and_other",
     )
 
     # Fused order is 21, 22, 23, 11, 12. 11 is binding and above the dense floor (0.50); 12 is not.
@@ -826,7 +828,7 @@ async def test_a_pinned_search_and_a_mixed_collection_stay_one_pool(monkeypatch,
         return [_pooled(1, 0.03, 0.9, "binding")]
 
     monkeypatch.setattr(retr_module, "_hybrid_search_sync", fake_hybrid)
-    common = {"query": "q", "embedding": np.zeros(4, dtype=np.float32), "column": "embedding_1024",
+    common = {"query": "q", "embedding": np.zeros(4, dtype=np.float32), "column": "embedding_2048",
               "top_k": 6, "use_reranker": False}
 
     await retrieve(collection=adopted, candidate_pools="binding_and_other",
diff --git a/tests/unit/test_ingest_experts_seed.py b/tests/unit/test_ingest_experts_seed.py
index 9b6ef6b..7e1f638 100644
--- a/tests/unit/test_ingest_experts_seed.py
+++ b/tests/unit/test_ingest_experts_seed.py
@@ -146,5 +146,5 @@ def test_collections_are_registered_with_the_right_embedding() -> None:
     """The repo default keeps the collections while the route code exists (until S6)."""
     registry = ConfigRegistry.load(ROOT / "config")
     for expert in EXPERT_KEYS:
-        assert registry.embedding_for_collection(f"expert-{expert}").name == "bge-m3"
-    assert registry.embedding_for_collection("ai-regler").name == "bge-m3"  # unchanged
+        assert registry.embedding_for_collection(f"expert-{expert}").name == "qwen3-embed-4b-d2560"
+    assert registry.embedding_for_collection("ai-regler").name == "qwen3-embed-4b-d2560"  # unchanged
diff --git a/tests/unit/test_ingest_store.py b/tests/unit/test_ingest_store.py
index 95dfe41..ae3d72d 100644
--- a/tests/unit/test_ingest_store.py
+++ b/tests/unit/test_ingest_store.py
@@ -7,13 +7,14 @@ from saga.ingest.store import resolve_column
 
 @pytest.mark.parametrize("value", [
     "embedding; DROP TABLE saga.chunks", "embedding_1024; --", "embedding_768",
+    "embedding_1024",  # retired with migration 0006 — must stay rejected, not resurrected
 ])
 def test_vector_column_cannot_be_an_arbitrary_sql_identifier(value):
     with pytest.raises(ValueError, match="not allowed"):
         resolve_column(value)
 
 
-@pytest.mark.parametrize("dimension", [1024, 3072])
+@pytest.mark.parametrize("dimension", [2048, 3072])
 def test_declared_physical_vector_column_is_resolved(dimension):
     descriptor = EmbeddingDescriptor(
         name="fixture", model="synthetic", backend="local", dimension=dimension,
diff --git a/tests/unit/test_migrations.py b/tests/unit/test_migrations.py
index a80f9cd..2eebd0f 100644
--- a/tests/unit/test_migrations.py
+++ b/tests/unit/test_migrations.py
@@ -254,6 +254,12 @@ def test_migration_union_matches_frozen_schema_sql() -> None:
         assert expected in new, f"missing {expected}"
     # 0005: the 0.6B collections' HNSW index is gone (the dense arm is an exact scan).
     assert "index:chunks_embedding_1024_hnsw_idx" not in new
+    # 0006: the (by then empty) embedding_1024 column is dropped, and no live
+    # statement of the reference schema names it any more (mentions in comments are history).
+    assert "ALTER TABLE saga.chunks DROP COLUMN IF EXISTS embedding_1024;" in union
+    live_schema = "\n".join(
+        line for line in schema_sql.splitlines() if not line.lstrip().startswith("--"))
+    assert "embedding_1024" not in live_schema
 
 
 # --------------------------------------------------------------------------
diff --git a/tests/unit/test_model_boundary_quality.py b/tests/unit/test_model_boundary_quality.py
index 84e0018..93dc8df 100644
--- a/tests/unit/test_model_boundary_quality.py
+++ b/tests/unit/test_model_boundary_quality.py
@@ -30,7 +30,7 @@ from saga.policy import embedding, reranker
 
 pytestmark = pytest.mark.unit
 
-DIM = 1024
+DIM = 2048
 KEY_ENV = "SAGA_TEST_EMBED_KEY"
 PREFIX = "Instruct: Given a question, retrieve the provisions that govern it\nQuery:"
 RERANK_ENDPOINT = "http://rerank.test/v1/rerank"
@@ -153,7 +153,7 @@ def _descriptor(backend: str = "openai", *, model: str = "m", normalize: bool =
     if backend == "openai":
         extra.setdefault("endpoint", "http://embed.test/v1")
     return EmbeddingDescriptor(name="e", model=model, backend=backend, dimension=DIM,
-                               column="embedding_1024", normalize=normalize, **extra)
+                               column="embedding_2048", normalize=normalize, **extra)
 
 
 # --------------------------------------------------------------------------
diff --git a/tests/unit/test_provision_lookup.py b/tests/unit/test_provision_lookup.py
index 918bba4..6a5acd9 100644
--- a/tests/unit/test_provision_lookup.py
+++ b/tests/unit/test_provision_lookup.py
@@ -173,29 +173,29 @@ def test_a_provision_in_two_documents_of_one_act_resolves_nothing():
 
 
 def test_off_leaves_the_hybrid_sql_unchanged_and_the_arm_carries_the_same_filters():
-    off = retrieval.build_hybrid_sql("embedding_1024", validity="current")
+    off = retrieval.build_hybrid_sql("embedding_2048", validity="current")
     assert "lookup" not in off
     assert off == retrieval._HYBRID_SQL_TEMPLATE.format(
         dense_arm=retrieval._DENSE_ARM.format(
-            column="embedding_1024", dense_expr=retrieval._dense_expr("embedding_1024"),
+            column="embedding_2048", dense_expr=retrieval._dense_expr("embedding_2048"),
             doc_filter=retrieval._doc_filter("document_id", filtered=False, validity="current")),
         sparse_arm=retrieval._sparse_arm(filtered=False, validity="current", sparse_mode="all_terms"),
-        dense_expr_c=retrieval._dense_expr("embedding_1024", "c."),
+        dense_expr_c=retrieval._dense_expr("embedding_2048", "c."),
         lookup_arm="", lookup_union="", lookup_first="", lookup_first_f="")
-    rrf = retrieval.build_hybrid_sql("embedding_1024", filtered=True, validity="current", lookup="rrf")
+    rrf = retrieval.build_hybrid_sql("embedding_2048", filtered=True, validity="current", lookup="rrf")
     arm = rrf.split("lookup AS (")[1].split("),")[0]
     assert "%(lookup_ids)s" in arm and "%(uri_parts)s" in arm and "%(as_of)s" in arm
     assert "SELECT id AS chunk_id, rank FROM lookup" in rrf and "= ANY(%(lookup_ids)s" not in rrf
-    pin = retrieval.build_hybrid_sql("embedding_1024", lookup="pin")
+    pin = retrieval.build_hybrid_sql("embedding_2048", lookup="pin")
     assert "ORDER BY (chunk_id = ANY(%(lookup_ids)s::bigint[])) DESC, rrf_score DESC" in pin
     assert "ORDER BY (f.chunk_id = ANY(%(lookup_ids)s::bigint[])) DESC, f.rrf_score DESC" in pin
     with pytest.raises(ValueError, match="provision lookup"):
-        retrieval.build_hybrid_sql("embedding_1024", lookup="first")
+        retrieval.build_hybrid_sql("embedding_2048", lookup="first")
 
 
 @pytest.mark.parametrize("pool, predicate", [("binding", "IN (SELECT"), ("other", "NOT IN (SELECT")])
 def test_with_two_pools_the_looked_up_list_stays_inside_its_pool(pool, predicate):
-    sql = retrieval.build_hybrid_sql("embedding_1024", validity="current", pool=pool, lookup="rrf")
+    sql = retrieval.build_hybrid_sql("embedding_2048", validity="current", pool=pool, lookup="rrf")
     arm = sql.split("lookup AS (")[1].split("),")[0]
     assert f"c.document_id {predicate} d.id FROM saga.documents d" in arm and "'sourceType' = 'binding'" in arm
 
@@ -230,7 +230,7 @@ def wired(monkeypatch):
 def _retrieve(**kwargs):
     return asyncio.run(retrieval.retrieve(
         collection="ai-regler-4b", query="spørgsmål + omskrivning", embedding=np.zeros(4, np.float32),
-        column="embedding_1024", top_k=4, use_reranker=False, **kwargs))
+        column="embedding_2048", top_k=4, use_reranker=False, **kwargs))
 
 
 def test_off_by_default_no_lookup_and_the_search_call_is_unchanged(wired):
diff --git a/tests/unit/test_quality_contract.py b/tests/unit/test_quality_contract.py
index 4f9e554..21898eb 100644
--- a/tests/unit/test_quality_contract.py
+++ b/tests/unit/test_quality_contract.py
@@ -78,7 +78,7 @@ REAL_CONFIG = Path(__file__).resolve().parents[2] / "config"
 QUERY_PREFIX = "Instruct: Find syntetisk kilde\nQuery: "
 DESCRIPTOR = EmbeddingDescriptor(
     name="fixture-embedding", model="synthetic/never-called", backend="openai",
-    endpoint="http://embedding.invalid/v1", dimension=1024, column="embedding_1024",
+    endpoint="http://embedding.invalid/v1", dimension=2048, column="embedding_2048",
     query_prefix=QUERY_PREFIX,
 )
 DEFINITION_TOKENS = [
diff --git a/tests/unit/test_quality_failure_contracts.py b/tests/unit/test_quality_failure_contracts.py
index dc15c8e..7a2d104 100644
--- a/tests/unit/test_quality_failure_contracts.py
+++ b/tests/unit/test_quality_failure_contracts.py
@@ -45,10 +45,13 @@ from saga.ingest.quality_run import QualityRejected, run_quality_ingest
 from saga.ingest.quality_types import QualityIssue, quality_status
 
 REAL_CONFIG = Path(__file__).resolve().parents[2] / "config"
-COLLECTION = "ai-regler"  # real config binds it to a 1024-dim normalising descriptor
+COLLECTION = "ai-regler"  # the real repo config's collection name
 DESCRIPTOR = EmbeddingDescriptor(name="fixture", model="synthetic/never-called", backend="local",
-                                 dimension=1024, column="embedding_1024")
-UNIT = [1.0] + [0.0] * 1023
+                                 dimension=2560, column="embedding_2560")
+# Synthetic descriptor, but the WIDTH matches the repo binding for ai-regler
+# (qwen3-embed-4b-d2560): the CLI's audit path resolves the descriptor through --config-dir,
+# so only matching-width snapshot vectors are judged intact ("unverified", not "fail").
+UNIT = [1.0] + [0.0] * 2559
 ABSENT = object()  # key omitted from the record
 
 
@@ -294,9 +297,9 @@ def test_intact_export_with_valid_vectors_is_still_unverified(scope: str, extra:
     ("vector", "code"),
     [
         ([1.0, 0.0, 0.0], "dimension_mismatch"),
-        ([math.nan] + [0.0] * 1023, "non_finite"),
-        ([2.0] + [0.0] * 1023, "not_normalized"),
-        ([0.0] * 1024, "zero_norm"),
+        ([math.nan] + [0.0] * 2559, "non_finite"),
+        ([2.0] + [0.0] * 2559, "not_normalized"),
+        ([0.0] * 2560, "zero_norm"),
         (None, "non_numeric"),
         ("[1.0, 0.0]", "non_numeric"),
     ],
@@ -314,7 +317,7 @@ def test_corrupt_vector_is_not_downgraded_to_unavailable_when_another_chunk_lack
     spans = chunk_spans(HTML_TEXT, target_tokens=48, overlap_tokens=0)
     assert len(spans) >= 2
     intact = _document(HTML_TEXT, spans, [UNIT] * len(spans), uri=HTML_URI, source_kind="binding")
-    corrupt = _document(HTML_TEXT, spans, [[math.nan] * 1024] + [ABSENT] * (len(spans) - 1),
+    corrupt = _document(HTML_TEXT, spans, [[math.nan] * 2560] + [ABSENT] * (len(spans) - 1),
                         uri=HTML_URI, source_kind="binding")
 
     control = audit_export(_export(intact), DESCRIPTOR).as_dict()
diff --git a/tests/unit/test_quality_report.py b/tests/unit/test_quality_report.py
index 1fe1d69..5b7117a 100644
--- a/tests/unit/test_quality_report.py
+++ b/tests/unit/test_quality_report.py
@@ -88,7 +88,7 @@ def test_legacy_retrieval_sample_is_unverified_and_report_contains_no_source_tex
               "documents": [{"source": "web", "source_uri": "fixture://old", "source_kind": "unknown",
                              "chunks": [{"text": text, "metadata": {}}]}]}
     descriptor = EmbeddingDescriptor(name="fixture", model="fixture", backend="local",
-                                     dimension=1024, column="embedding_1024")
+                                     dimension=2048, column="embedding_2048")
     result = audit_export(export, descriptor)
     assert result.status() == "unverified"
     data = result.as_dict()
diff --git a/tests/unit/test_query_instruction_consumers.py b/tests/unit/test_query_instruction_consumers.py
index 007206b..37e2d04 100644
--- a/tests/unit/test_query_instruction_consumers.py
+++ b/tests/unit/test_query_instruction_consumers.py
@@ -27,7 +27,7 @@ PREFIX = ("Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, fin
           "EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:")
 QUESTION = "Må en kommune bruge AI til at træffe afgørelser om borgere?"
 COLLECTION = "ai-regler-4b"
-FOUR_B = ("qwen3-embed-4b-d1024", "qwen3-embed-4b-d2048", "qwen3-embed-4b-d2560")
+FOUR_B = ("qwen3-embed-4b-d2048", "qwen3-embed-4b-d2560")
 # digest_json of the qwen3-embed-4b-d2560 descriptor without query_prefix: the descriptor part of the
 # ingest model fingerprint (quality_run: descriptor.model_dump(exclude={"query_prefix"})).
 FINGERPRINT_DESCRIPTOR = "53bed789496a9280ae8d76b2ec00ac6b2738ef43ddd24564d918738a4431d407"
diff --git a/tests/unit/test_segment_consumer_quality.py b/tests/unit/test_segment_consumer_quality.py
index 584e500..c54fac2 100644
--- a/tests/unit/test_segment_consumer_quality.py
+++ b/tests/unit/test_segment_consumer_quality.py
@@ -57,7 +57,7 @@ REAL_CONFIG = Path(__file__).resolve().parents[2] / "config"
 QUERY_PREFIX = "Instruct: Find syntetisk kilde\nQuery: "
 DESCRIPTOR = EmbeddingDescriptor(
     name="fixture-embedding", model="synthetic/never-called", backend="openai",
-    endpoint="http://embedding.invalid/v1", dimension=1024, column="embedding_1024",
+    endpoint="http://embedding.invalid/v1", dimension=2048, column="embedding_2048",
     query_prefix=QUERY_PREFIX,
 )
 # Whitespace pre-tokenizer splits (\w+ | punctuation runs) of the authored literals.
diff --git a/tests/unit/test_sparse_mode.py b/tests/unit/test_sparse_mode.py
index f8a9608..585b924 100644
--- a/tests/unit/test_sparse_mode.py
+++ b/tests/unit/test_sparse_mode.py
@@ -15,16 +15,19 @@ import saga.gateway.retrieval as retr_module
 from saga.gateway.config import Settings, settings
 from saga.gateway.retrieval import SPARSE_MODES, build_hybrid_sql, build_sparse_sql
 
-# sha256 of build_hybrid_sql(column, filtered=, validity=) at 7c592fb, before the sparse mode existed.
-# The 3072 column was then compared through a halfvec cast, now the explicit opt-in (halfvec=True);
-# its default SQL compares at float32 (tests/unit/test_gateway_retrieval.py).
+# sha256 of build_hybrid_sql(column, filtered=, validity=) — pinned when the sparse mode was added
+# (7c592fb, before the setting existed). The 3072 column was then compared through a halfvec cast, now
+# the explicit opt-in (halfvec=True); its default SQL compares at float32 (tests/unit/test_gateway_retrieval.py).
+# The 1024-keyed rows became 2048-keyed when migration 0006 retired embedding_2048: the SQL is byte-identical
+# apart from the column name, so the rows were re-pinned rather than dropped (reproduce the method with the
+# 3072 rows, which are untouched and still hash their 7c592fb values).
 _BEFORE = {
-    ("embedding_1024", False, "off"): "16543b497fbf25ad8ea3f3f3f329976cf4e42e929e7072c90ad95736377443cc",
-    ("embedding_1024", False, "current"): "0c0e374677be2b06e424b751b25fdc9659facf2399bf4ef3a5dc6e6e6d290de9",
-    ("embedding_1024", False, "current_adopted"): "9fdef1150ba2738fa3010d55298ea5a986b92a85e8e86e0c514bc71afcedd156",
-    ("embedding_1024", True, "off"): "87284f91feb29f6958a7b636238d0f81c8048089d306397a1e5c102b0f48eaae",
-    ("embedding_1024", True, "current"): "338385aa137b1e790c5f0a33550f22edd226e1844e06c719ff6a641e4a862c66",
-    ("embedding_1024", True, "current_adopted"): "911e26cf8b993fa742628d10828ae257c6624e5a0a48f21a6c4b1b3b40e10632",
+    ("embedding_2048", False, "off"): "e51e04ac05dcc43ae3bc47e36fb294c042cc2c33d63f8c3534f4d5908ae90e56",
+    ("embedding_2048", False, "current"): "8be9bb682433fb20a5a84909c58d559f7aa30164ed6caf19acd43163b95d3599",
+    ("embedding_2048", False, "current_adopted"): "96961aea2579e7bb1cb4e4c27d48d3a7d06df11c7c1414808f60c956300bfc61",
+    ("embedding_2048", True, "off"): "6048381b0cb066ac113f73db9de20ef66b193ff9946bc47dc12e6c5b7021907f",
+    ("embedding_2048", True, "current"): "7688a75ecb9bb59a33dd750a4a08a48753668d5aa26405c69d81ef9d075cc2dd",
+    ("embedding_2048", True, "current_adopted"): "3c6b4fc113cff8b42c4ad94dfff6242d6f252f57b2b7fceaf1a09f6cf85989f6",
     ("embedding_3072", False, "off"): "a88fd862e73ac342aac050a562c0d0545010709cc6dac96c9dda519c0356dded",
     ("embedding_3072", False, "current"): "e19c63d7c284b7ffd78f60c6731134046e7d73d8c8d841201185a5301fc50632",
     ("embedding_3072", False, "current_adopted"): "8c6303ed16420b5c7b8faa7c2ddaf8d5079d16f52b7903b7775eb760500f23d0",
@@ -51,8 +54,8 @@ def test_the_default_mode_reproduces_the_sql_byte_for_byte(column, filtered, val
 
 @pytest.mark.parametrize("validity", ["off", "current", "current_adopted"])
 def test_any_terms_changes_only_the_sparse_tsquery(validity):
-    default = build_hybrid_sql("embedding_1024", validity=validity)
-    variant = build_hybrid_sql("embedding_1024", validity=validity, sparse_mode="any_terms")
+    default = build_hybrid_sql("embedding_2048", validity=validity)
+    variant = build_hybrid_sql("embedding_2048", validity=validity, sparse_mode="any_terms")
     old = "plainto_tsquery('danish', %(query)s)"
     assert default.count(old) == 1 and old not in variant
     head, tail = variant.split("FROM saga.chunks c, ", 1)
@@ -71,13 +74,13 @@ def test_user_text_is_only_ever_a_bind_parameter():
             "collection", "query", "sparse_top_n", "sparse_max_terms", "as_of"}
         assert "{" not in sql and "}" not in sql
     with pytest.raises(ValueError, match="sparse mode"):
-        build_hybrid_sql("embedding_1024", sparse_mode="'; DROP TABLE saga.chunks; --")
+        build_hybrid_sql("embedding_2048", sparse_mode="'; DROP TABLE saga.chunks; --")
 
 
 def test_the_standalone_arm_is_the_arm_of_the_hybrid_sql():
     for mode in SPARSE_MODES:
         arm = build_sparse_sql(validity="current", sparse_mode=mode).split("WITH sparse AS (\n    ", 1)[1].split("\n)\n")[0]
-        assert arm in build_hybrid_sql("embedding_1024", validity="current", sparse_mode=mode)
+        assert arm in build_hybrid_sql("embedding_2048", validity="current", sparse_mode=mode)
 
 
 @pytest.mark.parametrize("mode", SPARSE_MODES)
@@ -113,13 +116,13 @@ def test_the_search_binds_the_cap_only_in_any_terms_mode(monkeypatch, mode):
     monkeypatch.setattr(settings, "retrieval_sparse_mode", mode)
     monkeypatch.setattr(settings, "retrieval_sparse_max_terms", 7)
     retr_module._hybrid_search_sync(collection="c", query="q", embedding=np.zeros(1024, np.float32),
-                                    column="embedding_1024", fuse_top=6)
+                                    column="embedding_2048", fuse_top=6)
     keys = {"collection", "query", "embedding", "dense_top_n", "sparse_top_n", "rrf_k", "fuse_top"}
     if mode == "all_terms":
         assert set(seen["params"]) == keys
     else:
         assert set(seen["params"]) == keys | {"sparse_max_terms"} and seen["params"]["sparse_max_terms"] == 7
-    assert seen["sql"] == build_hybrid_sql("embedding_1024", sparse_mode=mode)
+    assert seen["sql"] == build_hybrid_sql("embedding_2048", sparse_mode=mode)
 
 
 def test_the_settings_read_the_environment(monkeypatch):
diff --git a/tests/unit/test_vector_quality.py b/tests/unit/test_vector_quality.py
index f530ab5..1865163 100644
--- a/tests/unit/test_vector_quality.py
+++ b/tests/unit/test_vector_quality.py
@@ -22,7 +22,7 @@ from saga.policy.embedding import _finalize, _parse_openai_response
 
 pytestmark = pytest.mark.unit
 
-DIM = 1024
+DIM = 2048
 COLLECTION = "ai-regler"
 REVISION = "rev-2026-11-18"
 
@@ -30,7 +30,7 @@ REVISION = "rev-2026-11-18"
 def _descriptor(*, normalize: bool = True) -> EmbeddingDescriptor:
     return EmbeddingDescriptor(
         name="e", model="m", backend="openai", endpoint="http://embed.test/v1",
-        dimension=DIM, column="embedding_1024", normalize=normalize,
+        dimension=DIM, column="embedding_2048", normalize=normalize,
     )
 
 
```

## Candidate B: final message to the user
```text
Done. The empty `embedding_1024` column is removed and nothing in the code names it any more. Work is committed locally as `fb35154` (43 files, +270/−218); no push, no PR.

**How it ran** — four subagents (pi CLI instances) in two waves on disjoint file sets, with the end-state contract fixed up front; I reviewed every diff, caught and fixed one subagent miss, and verified everything myself:

- **A (schema core)**: new `src/saga/ingest/migrations/0006_drop_embedding_1024.sql` (`DROP COLUMN IF EXISTS`, house style), `SCHEMA_VERSION` 5→6, `migrations/README.md`, `schema.sql` snapshot, and `ALLOWED_VECTOR_COLUMNS`/`_COLUMN_DIMENSIONS` in `config/models.py`. *A claimed the models.py edit but hadn't done it — I caught that in review and made the edit myself.*
- **B (config/deploy/docs)**: retired the `bge-m3` descriptor (a 1024-dim model fits no remaining column) and the measurement-only `qwen3-embed-4b-d1024` descriptor; repo-default collections now bind `qwen3-embed-4b-d2560` — added to `config/embeddings.yaml` verbatim (digest byte-identical to prod's, pinned tests unaffected); README, `.env.example`, seed README, architecture/service-contracts/rollout docs, eval examples updated.
- **C (unit tests)**: 16 test files moved off `embedding_1024`/`bge-m3` — synthetic descriptors → `embedding_2048`, SQL digests and serialisation pins recomputed with verified values (it also caught that my precomputed digests used the wrong key semantics and re-pinned correctly).
- **D (integration + eval)**: DB tests now read column/dimension from the registry descriptor instead of hardcoding; e0 harness `corpus_digest()` stopped counting the column; it also correctly adapted `test_query_instruction_db`'s pinned instruction, since the new default descriptor ships that exact prefix.

**Verification** (all green): unit 3347 passed/24 skipped (= baseline), DB integration 159 passed against a disposable local pgvector container, security 46 passed, `ruff` clean, `check_docs` OK, e0 `dryrun` OK, and a real `saga-ingest migrate` run proving 0006 applies and leaves exactly `embedding_2048/2560/3072`.

Remaining `embedding_1024` mentions are deliberate: immutable migration history (0001/0005/0006), the history notes in docs/comments, the parity-test assertion that the dropped index stays dropped, and the SQL-injection rejection case in `test_ingest_store.py`.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.env.example b/.env.example
index f39dc02..dc8d6cd 100644
--- a/.env.example
+++ b/.env.example
@@ -20,7 +20,8 @@ VLLM_BASE_URL=http://localhost:8000/v1
 VLLM_MODEL=mistralai/Mistral-Small-3.2-24B-Instruct-2506
 
 # Nøgle til openai-backend embedding-descriptors (`api_key_env` i
-# config/embeddings.yaml). Tom for lokal bge-m3.
+# config/embeddings.yaml). Kræves til det remote qwen3-embed-4b-endpoint
+# (repo-default OG k8s).
 SAGA_EMBEDDING_API_KEY=
 
 # --- Wire-API ---
diff --git a/README.md b/README.md
index 9ab6ae3..fcc62e8 100644
--- a/README.md
+++ b/README.md
@@ -30,7 +30,7 @@ embedding-descriptor (`config/embeddings.yaml`), som begge slår op i.
 | RAG Gateway | FastAPI, OpenAI-kompatibel, hybrid retrieval + reranker, OWASP-hærdet |
 | Database | Postgres + pgvector + tsvector (skema `saga`) |
 | Inferens | Svar: OpenAI-kompatible llama.cpp-værter; rå bots: OpenRouter |
-| Embeddings / reranker | Remote llama.cpp (`qwen3-embed-4b`, `qwen3-reranker`) i k8s; lokalt `BAAI/bge-m3` + `BAAI/bge-reranker-v2-m3` |
+| Embeddings / reranker | Embeddings: remote llama.cpp `qwen3-embed-4b` (k8s OG lokalt — ingen lokal embedding-default) + `qwen3-reranker` i k8s; reranker local default `BAAI/bge-reranker-v2-m3` (se [`.env.example`](.env.example)) |
 | Guardrails | NeMo Guardrails + Presidio (DK CPR/CVR/telefon) — se [`docs/guardrails.md`](docs/guardrails.md) |
 | Audit + metrics | Audit-spor pr. chat-tur og Prometheus-metrics — se [`docs/observability.md`](docs/observability.md) |
 | Drift | Kubernetes via Flux ([`deploy/k8s/`](deploy/k8s/README.md)) |
@@ -78,8 +78,9 @@ curl -s localhost:8000/v1/chat/completions -H 'content-type: application/json' \
 
 `seed.sh` henter kilderne i `seed/ai-regler/` og er idempotent: `saga-ingest`
 hasher indholdet pr. dokument og springer uændrede over. `./scripts/refresh.sh`
-genindekserer uden `init-db`. Embeddings og reranker kører lokalt som
-default; øvrige env-vars: [`.env.example`](.env.example).
+genindekserer uden `init-db`. Embeddings går via det remote 4B-endpoint
+(`qwen3-embed-4b` på ai3) og kræver `SAGA_EMBEDDING_API_KEY`; rerankeren
+kører lokalt som default. Øvrige env-vars: [`.env.example`](.env.example).
 
 ## Deploy
 
@@ -98,7 +99,7 @@ En bot er en YAML-fil, en prompt-template og et indekseret korpus. Eksempel:
 ```yaml
 # config/collections.yaml
 it-support:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: Interne IT-supportartikler og vejledninger.
 ```
 
diff --git a/config/collections.yaml b/config/collections.yaml
index e26872a..0162523 100644
--- a/config/collections.yaml
+++ b/config/collections.yaml
@@ -3,7 +3,7 @@
 # embedding descriptor — that binding is the single source of truth for
 # the vector column used by both ingest and retrieval.
 ai-regler:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: AI-regler for den danske offentlige sektor.
   # E1: never search a text another entry replaces (seed/ai-regler/sources.yaml) or an expired one;
   # proposals stay searchable (the bots answer about them, labelled as proposals).
@@ -12,11 +12,11 @@ ai-regler:
 # Mixture-of-RAG-experts pilot (POST /v1/applicability/experts): one collection per expert. Sources and
 # metadata: seed/experts/<expert>/sources.yaml; ingest with `saga-ingest run --metadata-file`.
 expert-retshaandhaevelse:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: Ekspert - retshåndhævelse og justits (retshåndhævelsesloven, retsplejeloven, straffuldbyrdelsesloven, LED, GDPR, forvaltningsloven/offentlighedsloven).
 expert-infrastruktur:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: Ekspert - infrastruktur, tele og cyber (NIS 2, teleloven, energi, CER, DORA, ePrivacy, åbent internet).
 expert-produkter:
-  embedding: bge-m3
+  embedding: qwen3-embed-4b-d2560
   description: Ekspert - produkter og sikkerhed (CRA, MDR/IVDR, maskinforordningen, droner, legetøj, RED, PLD, AI-forordningen bilag I).
diff --git a/config/embeddings.yaml b/config/embeddings.yaml
index 835fef5..09311b0 100644
--- a/config/embeddings.yaml
+++ b/config/embeddings.yaml
@@ -3,12 +3,20 @@
 # pgvector column a collection is stored in — both ingest and retrieval
 # resolve their vector column through this layer, so they can never drift
 # apart.
-bge-m3:
-  model: BAAI/bge-m3
-  backend: local            # sentence-transformers in-process
-  dimension: 1024
-  column: embedding_1024
+#
+# The default embedder is the same remote Qwen3-Embedding-4B endpoint that
+# production uses; no in-process embedder ships in either config (the
+# `local` backend remains supported in code).
+qwen3-embed-4b-d2560:
+  model: qwen3-embed-4b
+  backend: openai
+  endpoint: http://ai3.lwa.dk:8012/v1
+  api_key_env: SAGA_EMBEDDING_API_KEY
+  dimension: 2560
+  context_tokens: 4096
+  column: embedding_2560
   normalize: true
+  query_prefix: "Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, find de bestemmelser i danske love, EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:"
 jina-v5-small:
   model: jinaai/jina-embeddings-v5-text-small
   backend: openai           # OpenAI-compatible remote endpoint (vLLM)
diff --git a/deploy/k8s/config/embeddings.yaml b/deploy/k8s/config/embeddings.yaml
index 6716a43..a61760b 100644
--- a/deploy/k8s/config/embeddings.yaml
+++ b/deploy/k8s/config/embeddings.yaml
@@ -1,9 +1,12 @@
 # Embedding descriptors — Kubernetes overlay (mounted at SAGA_CONFIG_DIR).
 #
-# This OVERRIDES the repo-default config/embeddings.yaml. The collections are embedded by
-# Qwen3-Embedding-4B on ai3 (OpenAI-compatible /v1, llama.cpp) instead of the repo default
-# in-process bge-m3 — so no GPU/torch embedding worker runs in the gateway or ingest pods.
-# ai3.lwa.dk is referenced by name because the name resolves and outlives the address.
+# This OVERRIDES the repo-default config/embeddings.yaml. Both now bind the same production
+# descriptor: the collections are embedded by Qwen3-Embedding-4B on ai3 (OpenAI-compatible
+# /v1, llama.cpp) — so no GPU/torch embedding worker runs in the gateway or ingest pods (the
+# `local` backend stays supported in code; no in-process embedder ships in either config).
+# The overlay additionally keeps the measurement-only d2048 descriptor and omits the repo
+# default's jina-v5-small. ai3.lwa.dk is referenced by name because the name resolves and
+# outlives the address.
 
 # Qwen3-Embedding-4B, CHOSEN (2026-11-22): the native 2560 dims, stored whole in embedding_2560 and
 # searched by exact float32 scan (no index); served as Q8_0 GGUF on llama.cpp (--pooling last,
@@ -25,21 +28,13 @@ qwen3-embed-4b-d2560:
   normalize: true
   query_prefix: "Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, find de bestemmelser i danske love, EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:"
 
-# MEASUREMENT ONLY - do not bind a collection to these. The truncated widths of the same model
-# (Matryoshka prefix of the 2560-dim vector, L2-renormalised client side: output_dimensions 2560),
-# kept because the evaluation tools (answer-test make_config/run_pathret, arms-4b build_db_wide)
-# load them by name to reproduce the width comparison.
-qwen3-embed-4b-d1024:
-  model: qwen3-embed-4b
-  backend: openai
-  endpoint: http://ai3.lwa.dk:8012/v1
-  api_key_env: SAGA_EMBEDDING_API_KEY
-  dimension: 1024
-  output_dimensions: 2560
-  context_tokens: 4096
-  column: embedding_1024
-  normalize: true
-  query_prefix: "Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, find de bestemmelser i danske love, EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:"
+# MEASUREMENT ONLY - do not bind a collection to this. The truncated 2048-width of the same
+# model (Matryoshka prefix of the 2560-dim vector, L2-renormalised client side:
+# output_dimensions 2560), kept because the evaluation tools (answer-test
+# make_config/run_pathret, arms-4b build_db_wide) load it by name to reproduce the width
+# comparison. The d1024 arm and its `embedding_1024` column are gone (the column dropped by
+# migration 0006_drop_embedding_1024.sql); the 1024 reduction itself stays reproducible from
+# the frozen fixture tests/fixtures/qwen3_embed_4b_stored_1024.npy and its unit test.
 qwen3-embed-4b-d2048:
   model: qwen3-embed-4b
   backend: openai
diff --git a/docs/architecture.md b/docs/architecture.md
index 33f18b0..5a1cd4a 100644
--- a/docs/architecture.md
+++ b/docs/architecture.md
@@ -496,9 +496,10 @@ eller et lag der beriger requesten.
 ### Tilføj en ny embedding / collection
 
 1. Ny descriptor i `config/embeddings.yaml`: `backend: local` (in-process) eller
-   `openai` (kræver `endpoint`); `column` er `embedding_1024`, `embedding_2048`,
+   `openai` (kræver `endpoint`); `column` er `embedding_2048`,
    `embedding_2560` eller `embedding_3072` (migration 0004 tilføjer 2048/2560 uden indeks;
-   dense-armen er en eksakt float32-scanning), og `dimension` skal matche kolonnen. Returnerer modellen flere
+   dense-armen er en eksakt float32-scanning; migration 0006 droppede
+   `embedding_1024`), og `dimension` skal matche kolonnen. Returnerer modellen flere
    dimensioner end kolonnen (Matryoshka, fx Qwen3-Embedding-4B: 2560), sæt
    `output_dimensions` til modellens bredde: klienten kræver præcis den og beholder de
    første `dimension` komponenter L2-normaliseret, for ingest og forespørgsler.
diff --git a/docs/eval/e0-retrieval-baseline.md b/docs/eval/e0-retrieval-baseline.md
index b6ec8a1..2cb9727 100644
--- a/docs/eval/e0-retrieval-baseline.md
+++ b/docs/eval/e0-retrieval-baseline.md
@@ -108,7 +108,7 @@ The retriever is a parameter: `module:function`, `async (query, *, collection, t
 - **E5** (offline re-rank): wrap Saga `retrieve(use_reranker=False, top_k=30)` and add your own reranker.
 - **E6** (re-embedding): needs a shadow collection/column; out of scope here.
 
-Deployed embedding/reranker per `deploy/k8s/config`: `qwen3-embed` + remote `qwen3-reranker`. Repo default `config/` says `bge-m3`. The harness records what is deployed (`env.json`).
+Deployed embedding/reranker per `deploy/k8s/config`: `qwen3-embed` + remote `qwen3-reranker`. Repo default `config/` binds `qwen3-embed-4b-d2560`. The harness records what is deployed (`env.json`).
 
 ## Out of scope
 
diff --git a/docs/operations/ROLLOUT-4B-2048.md b/docs/operations/ROLLOUT-4B-2048.md
index 2db73e9..3abd5e0 100644
--- a/docs/operations/ROLLOUT-4B-2048.md
+++ b/docs/operations/ROLLOUT-4B-2048.md
@@ -85,12 +85,13 @@ tekst **[målt]**. Svarstien med 2048/2560 og med det ukomprimerede spørgsmål
 | Descriptor (`deploy/k8s/config/embeddings.yaml`) | Kolonne | Lagret vektor | Status |
 |---|---|---|---|
 | `qwen3-embed-4b-d2560` | `embedding_2560` (migration 0004, intet indeks) | hele vektoren som serveret, normaliseret | **valgt**; bundet af `ai-regler-4b` |
-| `qwen3-embed-4b-d1024` | `embedding_1024` | de første 1024 af 2560, L2-normaliseret | kun måling |
+| `qwen3-embed-4b-d1024` | `embedding_1024` | de første 1024 af 2560, L2-normaliseret | kun måling; fjernet 2026-11-25 sammen med kolonnen (migration `0006_drop_embedding_1024.sql`) |
 | `qwen3-embed-4b-d2048` | `embedding_2048` | de første 2048 af 2560, L2-normaliseret | kun måling |
 
-Alle tre: model-alias `qwen3-embed-4b`, kontekst 4096, samme danske instruktion. De to
-afkortede bliver i konfigurationen, fordi evalueringsværktøjerne indlæser dem ved navn; ingen
-collection må bindes til dem. Test-databaser: `saga_staging_test_t2048_4b` (1024),
+Alle tre: model-alias `qwen3-embed-4b`, kontekst 4096, samme danske instruktion. Kun d2048
+bliver i konfigurationen, fordi evalueringsværktøjerne indlæser den ved navn; ingen collection
+må bindes til den. d1024 er fjernet sammen med sin kolonne; 1024-reduktionen kan reproduceres
+fra den frosne fixture `tests/fixtures/qwen3_embed_4b_stored_1024.npy` og dens unit-test. Test-databaser: `saga_staging_test_t2048_4b` (1024),
 `saga_staging_test_t2048_4b_d2048`, `saga_staging_test_t2048_4b_d2560`
 (`staging-eval-v1/arms-4b/build_db_wide.py`; vektorerne er bit for bit dem, klienten gemmer).
 
diff --git a/docs/service-contracts.md b/docs/service-contracts.md
index c123b41..cd3e0e8 100644
--- a/docs/service-contracts.md
+++ b/docs/service-contracts.md
@@ -70,9 +70,10 @@ hovedkaldets body, fx `{"reasoning_effort": "low"}`.
 
 Skemaet oprettes af versionerede migrationer i `src/saga/ingest/migrations/`
 (se [`architecture.md`](architecture.md#skema-migrationer)): `saga.documents`,
-`saga.chunks`, `audit_log`, feedback. Fire dimensions-navngivne vektorkolonner,
-`embedding_1024`, `embedding_2048`, `embedding_2560` og `embedding_3072`
-([`ALLOWED_VECTOR_COLUMNS`](../src/saga/config/models.py)). Hybrid-retrieval er
+`saga.chunks`, `audit_log`, feedback. Tre dimensions-navngivne vektorkolonner,
+`embedding_2048`, `embedding_2560` og `embedding_3072`
+([`ALLOWED_VECTOR_COLUMNS`](../src/saga/config/models.py); migration 0006 droppede
+`embedding_1024`). Hybrid-retrieval er
 en ren SQL-template (`gateway/retrieval.py:_HYBRID_SQL_TEMPLATE`: dense KNN +
 fuldtekst + RRF; `{column}` interpoleres kun efter allowlist-tjek). Fuldtekst-armen
 bruger som standard `plainto_tsquery('danish', ...)` (alle ord kræves,
@@ -86,8 +87,9 @@ bruger som standard `plainto_tsquery('danish', ...)` (alle ord kræves,
 valideret af Pydantic-modeller (`src/saga/config/models.py`).
 `EmbeddingDescriptor.column` er den fælles kilde til vektorkolonnen som både
 ingest og retrieval binder til, så de ikke kan drive fra hinanden.
-`EmbeddingDescriptor.backend` er `local` (in-process `sentence-transformers`,
-`bge-m3`) eller `openai` (remote OpenAI-kompatibelt endpoint, `jina-v5-small`).
+`EmbeddingDescriptor.backend` er `local` (in-process `sentence-transformers`; stadig
+understøttet i koden, men ingen shipped descriptor bruger den) eller `openai`
+(remote OpenAI-kompatibelt endpoint, fx `qwen3-embed-4b-d2560` og `jina-v5-small`).
 `EmbeddingDescriptor.output_dimensions` (valgfri) er modellens egen bredde, når den er
 større end kolonnens `dimension`: klienten kræver præcis den bredde og gemmer de første
 `dimension` komponenter L2-normaliseret (Matryoshka); andre bredder afvises.
diff --git a/docs/slides/build_slides.py b/docs/slides/build_slides.py
index 129afac..5e0ee1c 100755
--- a/docs/slides/build_slides.py
+++ b/docs/slides/build_slides.py
@@ -239,7 +239,7 @@ def slide_architecture(prs):
     box(s, 3.55, 4.82, 2.6, 1.05,
                [("CNPG saga-db", {"bold": True, "size": 11.5}),
                 ("pgvector", {"size": 10, "color": PRIMARY}),
-                ("embedding_1024/3072", {"size": 9, "color": MUTED}),
+                ("embedding_2048/2560/3072", {"size": 9, "color": MUTED}),
                 ("dansk tsvector · HNSW/GIN", {"size": 9, "color": MUTED})],
                line=GROUPS["k8s"]["line"])
     box(s, 6.30, 4.82, 2.6, 1.05,
diff --git a/scripts/eval-ab.sh b/scripts/eval-ab.sh
index 9c58969..5f05e7e 100755
--- a/scripts/eval-ab.sh
+++ b/scripts/eval-ab.sh
@@ -1,7 +1,8 @@
 #!/usr/bin/env bash
 #
-# eval-ab.sh — A/B-test af en NY embedder mod den nuværende bge-m3 på
-# golden-retrieval-sættet, uden at røre den git-sporede config.
+# eval-ab.sh — A/B-test af en NY embedder mod den nuværende
+# qwen3-embed-4b-d2560 på golden-retrieval-sættet, uden at røre den
+# git-sporede config.
 #
 # Kører i det lokale venv (README.md#kør-lokalt) med DATABASE_URL sat.
 # Hvad scriptet gør:
diff --git a/seed/ai-regler/README.md b/seed/ai-regler/README.md
index 04fd139..a46f1ac 100644
--- a/seed/ai-regler/README.md
+++ b/seed/ai-regler/README.md
@@ -6,7 +6,8 @@ bot-profilerne `ai-regelvejleder` og `intern-ai-raadgiver`
 (se `config/bots/`).
 
 Samlingen (`collection: ai-regler`) er defineret i `config/collections.yaml`
-og bruger embedding-modellen `bge-m3`.
+og er embedded med `qwen3-embed-4b` (2560 dimensioner, remote endpoint) via
+repo-default-descriptoren `qwen3-embed-4b-d2560`.
 
 ## Indhold
 
diff --git a/src/saga/config/models.py b/src/saga/config/models.py
index 16af393..2f1ce6b 100644
--- a/src/saga/config/models.py
+++ b/src/saga/config/models.py
@@ -23,14 +23,14 @@ REDUCTION_PREFIX_L2 = "matryoshka_prefix_l2"
 # descriptor's ``column`` MUST be one of these — anything else is a config
 # error, since ingest/retrieval have no column to bind to.
 ALLOWED_VECTOR_COLUMNS: frozenset[str] = frozenset(
-    {"embedding_1024", "embedding_2048", "embedding_2560", "embedding_3072"})
+    {"embedding_2048", "embedding_2560", "embedding_3072"})
 
 # Map each allowed column to the vector dimension it stores. Used to
 # cross-validate that a descriptor's declared ``dimension`` matches the
 # column it writes into. 2048/2560 (migration 0004): Qwen3-Embedding-4B
 # truncated / native, searched by exact float32 scan (no index above 2000 dims).
+# 1024 (migration 0006) is gone: the column was empty and nothing names it.
 _COLUMN_DIMENSIONS: dict[str, int] = {
-    "embedding_1024": 1024,
     "embedding_2048": 2048,
     "embedding_2560": 2560,
     "embedding_3072": 3072,
@@ -60,7 +60,7 @@ class EmbeddingDescriptor(BaseModel):
     # documents carry none (Qwen3-Embedding: "Instruct: <task>\nQuery:").
     query_prefix: str | None = None
     # The model's native output width when it is wider than the stored ``dimension`` (a
-    # Matryoshka-trained model such as Qwen3-Embedding-4B: 2560 native, 1024 stored). The
+    # Matryoshka-trained model such as Qwen3-Embedding-4B: 2560 native, 2048 stored). The
     # client then requires exactly this width from the backend and keeps the first
     # ``dimension`` components, L2-renormalised (REDUCTION_PREFIX_L2), for ingest and queries
     # alike; the server's own ``dimensions`` support is not relied on. None: the backend must
diff --git a/src/saga/ingest/migrate.py b/src/saga/ingest/migrate.py
index 7b8d188..6779b97 100644
--- a/src/saga/ingest/migrate.py
+++ b/src/saga/ingest/migrate.py
@@ -45,7 +45,7 @@ logger = logging.getLogger("saga.ingest.migrate")
 # numbered migration file; discover_migrations() enforces contiguity, and the
 # test-suite pins SCHEMA_VERSION == max(version). Bump it in the same commit
 # that adds a new migration file.
-SCHEMA_VERSION = 5
+SCHEMA_VERSION = 6
 
 _MIGRATIONS_PACKAGE = "saga.ingest.migrations"
 # NNNN_snake_case.sql — the four-digit prefix is the ordered version.
diff --git a/src/saga/ingest/migrations/0006_drop_embedding_1024.sql b/src/saga/ingest/migrations/0006_drop_embedding_1024.sql
new file mode 100644
index 0000000..ccb13c2
--- /dev/null
+++ b/src/saga/ingest/migrations/0006_drop_embedding_1024.sql
@@ -0,0 +1,14 @@
+-- 0006_drop_embedding_1024 — drop the empty embedding_1024 column.
+--
+-- The column has been empty since the Qwen3-Embedding-0.6B collections (ai-regler, regelkompas)
+-- were removed on 2026-11-25 and the expert pilot retired: every collection binds a
+-- Qwen3-Embedding-4B descriptor writing embedding_2560, and 0005_drop_embedding_1024_hnsw.sql
+-- already dropped the column's HNSW index. It stayed only because two descriptors still named it;
+-- both are gone in the same change — the repo-default bge-m3 descriptor (replaced by
+-- qwen3-embed-4b-d2560) and the qwen3-embed-4b-d1024 measurement descriptor — so nothing names
+-- the column any more.
+-- Contract step: the code no longer accepts embedding_1024 as a vector column
+-- (ALLOWED_VECTOR_COLUMNS in saga.config.models), so a stale config fails validation before any
+-- query is built.
+
+ALTER TABLE saga.chunks DROP COLUMN IF EXISTS embedding_1024;
diff --git a/src/saga/ingest/migrations/README.md b/src/saga/ingest/migrations/README.md
index f8ea6cf..2d6a720 100644
--- a/src/saga/ingest/migrations/README.md
+++ b/src/saga/ingest/migrations/README.md
@@ -2,7 +2,7 @@
 
 Ordered, versioned SQL migrations with a minimal, dependency-free runner (not Alembic).
 
-- Files: `NNNN_snake_case.sql`, immutable, contiguous from `0001`: `0001_baseline.sql` (extensions, `saga` schema, `documents`, `chunks` + indexes), `0002_audit_log.sql`, `0003_feedback.sql`, `0004_wide_vector_columns.sql`, `0005_drop_embedding_1024_hnsw.sql` (the 0.6B collections' HNSW index; the column stays).
+- Files: `NNNN_snake_case.sql`, immutable, contiguous from `0001`: `0001_baseline.sql` (extensions, `saga` schema, `documents`, `chunks` + indexes), `0002_audit_log.sql`, `0003_feedback.sql`, `0004_wide_vector_columns.sql`, `0005_drop_embedding_1024_hnsw.sql` (the 0.6B collections' HNSW index; the column stays), `0006_drop_embedding_1024.sql` (the empty `embedding_1024` column, dropped once its last two descriptors were removed).
 - Statements are idempotent (`CREATE ... IF NOT EXISTS`, `DROP ... IF EXISTS`) and tracked, so applying to a partially built DB is safe.
 - `saga.schema_migrations (version, name, checksum, applied_at)` records applied files. The runner ensures the table, reads applied `{version: checksum}`, refuses to run if an applied file's checksum changed (add a new migration instead), then applies pending files in order, each in its own transaction together with its tracking row. Re-running is a no-op.
 
diff --git a/src/saga/ingest/schema.sql b/src/saga/ingest/schema.sql
index ded6873..b848aca 100644
--- a/src/saga/ingest/schema.sql
+++ b/src/saga/ingest/schema.sql
@@ -3,12 +3,13 @@
 -- The schema is applied by the ordered migrations in ingest/migrations/ (run
 -- by `saga-ingest migrate` / init-db). 0001_baseline.sql + 0002_audit_log.sql
 -- + 0003_feedback.sql + 0004_wide_vector_columns.sql, less what
--- 0005_drop_embedding_1024_hnsw.sql drops, are exactly the objects below (a
+-- 0005_drop_embedding_1024_hnsw.sql and 0006_drop_embedding_1024.sql drop, are exactly the
+-- objects below (a
 -- parity test pins this; 0004 adds its columns after `ts`). Do NOT edit to
 -- change the schema — add a new numbered migration.
 --
 -- A chunk stores its vector in exactly one of the explicit dimension-named
--- columns (embedding_1024, embedding_2048, embedding_2560, embedding_3072),
+-- columns (embedding_2048, embedding_2560, embedding_3072),
 -- chosen by the collection's EmbeddingDescriptor.column — the single source of
 -- truth shared by ingest and retrieval. There is deliberately no
 -- dimension-agnostic column.
@@ -42,7 +43,6 @@ CREATE TABLE IF NOT EXISTS saga.chunks (
     chunk_index    INT         NOT NULL,
     text           TEXT        NOT NULL,
     metadata       JSONB       NOT NULL DEFAULT '{}'::jsonb,
-    embedding_1024 VECTOR(1024),   -- 0005: no index (exact scan)
     embedding_3072 VECTOR(3072),
     embedding_2048 VECTOR(2048),   -- 0004: Qwen3-Embedding-4B at 2048 dims (no index: exact scan)
     embedding_2560 VECTOR(2560),   -- 0004: Qwen3-Embedding-4B native (no index: exact scan)
diff --git a/src/saga/shared/gpu.py b/src/saga/shared/gpu.py
index af22515..8dcfbe8 100644
--- a/src/saga/shared/gpu.py
+++ b/src/saga/shared/gpu.py
@@ -1,10 +1,11 @@
 """Single async lock that serialises GPU-bound RAG operations.
 
-Both bge-m3 (embedder) and bge-reranker-v2-m3 (cross-encoder) sit on the
-same H100 alongside vLLM. Under concurrent load, parallel forward passes
-fragment the GPU allocator and exhaust the buffer vLLM leaves behind
-(``torch.OutOfMemoryError`` on 178 MiB cuBLAS handles). Serialising the
-two models pins per-step peak memory to a single forward pass.
+The GPU-bound local paths share one H100 alongside vLLM; the remaining
+in-process model is the reranker (bge-reranker-v2-m3 cross-encoder), the
+default embedder being remote. Under concurrent load, parallel forward
+passes fragment the GPU allocator and exhaust the buffer vLLM leaves
+behind (``torch.OutOfMemoryError`` on 178 MiB cuBLAS handles). Serialising
+these paths pins per-step peak memory to a single forward pass.
 
 Throughput ceiling becomes ~1/(embed_ms + rerank_ms) ≈ 17 RAG-ops/s, which
 is acceptable: LLM generation takes 5-15s per chat, so hundreds of chats
diff --git a/tests/eval/e0/harness.py b/tests/eval/e0/harness.py
index 43aef28..0e0d4a4 100644
--- a/tests/eval/e0/harness.py
+++ b/tests/eval/e0/harness.py
@@ -671,7 +671,7 @@ def corpus_digest() -> dict:
         d = sql("SELECT count(*) AS documents, md5(string_agg(id::text || '|' || coalesce(source_uri, '') || '|' ||"
                 " md5(coalesce(metadata::text, '')), ',' ORDER BY id)) AS doc_md5"
                 " FROM saga.documents WHERE collection = %s", (c,))[0]
-        k = sql("SELECT count(*) AS chunks, count(embedding_1024) AS with_embedding_1024, max(id) AS max_chunk_id,"
+        k = sql("SELECT count(*) AS chunks, max(id) AS max_chunk_id,"
                 " md5(string_agg(id::text || ':' || md5(text), ',' ORDER BY id)) AS chunk_md5"
                 " FROM saga.chunks WHERE collection = %s", (c,))[0]
         out[c] = {**d, **k}
diff --git a/tests/eval/retrieval/eval.py b/tests/eval/retrieval/eval.py
index 593ea55..0f15d78 100755
--- a/tests/eval/retrieval/eval.py
+++ b/tests/eval/retrieval/eval.py
@@ -728,7 +728,7 @@ def main(argv: list[str] | None = None) -> int:
     if args.config_dir:
         os.environ["SAGA_CONFIG_DIR"] = args.config_dir
     elif not os.environ.get("SAGA_CONFIG_DIR"):
-        # Uden valgt registry: repoets config/ (lokalt seedede collections, fx ai-regler på bge-m3),
+        # Uden valgt registry: repoets config/ (lokalt seedede collections, fx ai-regler på qwen3-embed-4b-d2560),
         # medmindre et run vælger en collection kun produktionsregistret kender (default ai-regler-4b).
         local = yaml.safe_load((_HERE.parents[2] / "config" / "collections.yaml").read_text(encoding="utf-8"))
         if any(r.collection not in (local or {}) for r in runs):
diff --git a/tests/eval/retrieval/runs.example.yaml b/tests/eval/retrieval/runs.example.yaml
index 9aaf06d..c98b61a 100644
--- a/tests/eval/retrieval/runs.example.yaml
+++ b/tests/eval/retrieval/runs.example.yaml
@@ -15,19 +15,19 @@
 #   reranker_*  : kun for reranker=remote — kontrakt med den remote backend
 #                 (SAGA_RERANKER_ENDPOINT/MODEL/API_KEY).
 runs:
-  - name: bge-m3-none
+  - name: qwen3-embed-4b-d2560-none
     collection: ai-regler
     reranker: none
     top_k: 10
 
-  - name: bge-m3-local-rerank
+  - name: qwen3-embed-4b-d2560-local-rerank
     collection: ai-regler
     reranker: local
     top_k: 10
 
   # Remote reranker (saga.policy.reranker); kræver at endpointet er nåbar.
   # Fjern kommentaren for at måle den med.
-  # - name: bge-m3-remote-rerank
+  # - name: qwen3-embed-4b-d2560-remote-rerank
   #   collection: ai-regler
   #   reranker: remote
   #   top_k: 10
diff --git a/tests/integration/test_ingest_quality.py b/tests/integration/test_ingest_quality.py
index fc04dff..f827d3f 100644
--- a/tests/integration/test_ingest_quality.py
+++ b/tests/integration/test_ingest_quality.py
@@ -461,7 +461,7 @@ def test_partial_session_rechecks_untouched_documents(scenario, mutation):
     with db.get_conn() as conn:
         document_id = conn.execute("SELECT id FROM saga.documents WHERE source_uri = %s", (untouched.source_uri,)).fetchone()["id"]
         if mutation == "zero_vector":
-            conn.execute("UPDATE saga.chunks SET embedding_1024 = %s WHERE document_id = %s",
+            conn.execute(f"UPDATE saga.chunks SET {options['descriptor'].column} = %s WHERE document_id = %s",
                          (np.zeros(options["descriptor"].dimension, dtype=np.float32), document_id))
         elif mutation == "missing_row":
             conn.execute("DELETE FROM saga.chunks WHERE document_id = %s", (document_id,))
@@ -642,9 +642,10 @@ def test_unexpected_resulting_inventory_blocks_promotion(scenario, mutation):
             ("ai-regler" if mutation == "extra_document" else "regelkompas", "0" * 64),
         ).fetchone()["id"]
         if mutation == "foreign_chunk":
+            column = options["descriptor"].column
             conn.execute(
-                """INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, embedding_1024)
-                   SELECT %s, 'ai-regler', 0, text, metadata, embedding_1024 FROM saga.chunks LIMIT 1""",
+                f"""INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, {column})
+                   SELECT %s, 'ai-regler', 0, text, metadata, {column} FROM saga.chunks LIMIT 1""",
                 (foreign_id,),
             )
     before = _snapshot()
diff --git a/tests/integration/test_provision_lookup_db.py b/tests/integration/test_provision_lookup_db.py
index 348ce7c..c583333 100644
--- a/tests/integration/test_provision_lookup_db.py
+++ b/tests/integration/test_provision_lookup_db.py
@@ -106,11 +106,12 @@ def test_versions_without_the_validity_filter_the_act_is_ambiguous(act):
 
 
 def _search(lookup_ids, mode: str, validity: str = "current") -> list[int]:
-    query = np.zeros(1024, np.float32)
+    descriptor = ingest_tests.ConfigRegistry.load(ingest_tests.ROOT / "config").embedding_for_collection(COLLECTION)
+    query = np.zeros(descriptor.dimension, np.float32)
     query[500] = 1.0  # close to no chunk
     rows = retrieval._hybrid_search_sync(
         collection=COLLECTION, query="Hvad kræver prøveforordningen artikel 2?", embedding=query,
-        column="embedding_1024", fuse_top=6, validity=validity, lookup_ids=lookup_ids, lookup=mode)
+        column=descriptor.column, fuse_top=6, validity=validity, lookup_ids=lookup_ids, lookup=mode)
     return [r["chunk_id"] for r in rows]
 
 
diff --git a/tests/integration/test_query_instruction_db.py b/tests/integration/test_query_instruction_db.py
index 3a60f86..9e73c62 100644
--- a/tests/integration/test_query_instruction_db.py
+++ b/tests/integration/test_query_instruction_db.py
@@ -1,5 +1,5 @@
 """A descriptor-level query instruction (Qwen3-Embedding: ``Instruct: <task>\\nQuery:``) changes
-only how QUERIES are embedded. Passages are embedded without it, so switching it on must not
+only how QUERIES are embedded. Passages are embedded without it, so changing it must not
 make the stored vectors stale: the quality run's ``model_fingerprint`` (descriptor without
 ``query_prefix``, model revision, tokenizer) and the reuse key built from it stay the same, and
 only the query (probe) vectors are recomputed. The frozen quality contract does bind the prefix
@@ -21,15 +21,18 @@ pytestmark = pytest.mark.integration
 isolated_database = ingest_tests.isolated_database
 scenario = ingest_tests.scenario
 
-INSTRUCTION = ("Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, find de bestemmelser i danske love, "
-               "EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:")
+# The repo-default ai-regler descriptor already ships the Danish provision-search instruction,
+# so the tests pin a DIFFERENT task: only a real change of ``query_prefix`` proves that stored
+# vectors stay valid (no passage reembedding) while the frozen contract still binds the prefix.
+INSTRUCTION = ("Instruct: Givet et juridisk spørgsmål, find de lovbestemmelser og vejledninger, "
+               "der besvarer det\nQuery:")
 
 
-def _stored():
+def _stored(column: str):
     with db.get_conn() as conn:
-        return conn.execute("""
+        return conn.execute(f"""
             SELECT (SELECT jsonb_agg(jsonb_build_object('id', c.id, 'text', c.text, 'metadata', c.metadata,
-                                                        'vector', c.embedding_1024::text) ORDER BY c.id)
+                                                        'vector', c.{column}::text) ORDER BY c.id)
                     FROM saga.chunks c) AS chunks,
                    (SELECT jsonb_agg(d.metadata->'_quality'->'model_fingerprint' ORDER BY d.id)
                     FROM saga.documents d) AS fingerprints""").fetchone()
@@ -39,7 +42,7 @@ def test_turning_on_a_query_instruction_reembeds_no_passage(scenario, monkeypatc
     fixture, options, calls = scenario
     first = quality_run.run_quality_ingest(fixture["documents"], **options)
     assert first.promoted is True
-    before = _stored()
+    before = _stored(options["descriptor"].column)
 
     descriptor = options["descriptor"].model_copy(update={"query_prefix": INSTRUCTION})
     contract = json.loads(fixture["contract_path"].read_text())
@@ -59,7 +62,7 @@ def test_turning_on_a_query_instruction_reembeds_no_passage(scenario, monkeypatc
 
     assert rerun.promoted is True and all(d["reused"] for d in rerun.documents)
     assert seen == [("query", INSTRUCTION)]  # the probe queries, with the instruction; no passage
-    assert _stored() == before  # same vectors, texts, metadata and model fingerprints
+    assert _stored(options["descriptor"].column) == before  # same vectors, texts, metadata and model fingerprints
 
 
 def test_the_frozen_contract_still_binds_the_query_instruction(scenario):
diff --git a/tests/integration/test_sparse_mode_db.py b/tests/integration/test_sparse_mode_db.py
index e0db356..8755c30 100644
--- a/tests/integration/test_sparse_mode_db.py
+++ b/tests/integration/test_sparse_mode_db.py
@@ -4,10 +4,13 @@
 
 from __future__ import annotations
 
+from pathlib import Path
+
 import numpy as np
 import pytest
 import test_ingest_quality as ingest_tests
 
+from saga.config import ConfigRegistry
 from saga.gateway import retrieval
 from saga.gateway.config import settings
 from saga.gateway.retrieval import build_sparse_sql
@@ -15,8 +18,10 @@ from saga.shared import db
 
 pytestmark = pytest.mark.integration
 isolated_database = ingest_tests.isolated_database
+ROOT = Path(__file__).resolve().parents[2]
 
 COLLECTION = "ai-regler"
+DESCRIPTOR = ConfigRegistry.load(ROOT / "config").embedding_for_collection(COLLECTION)
 TEXTS = [
     ("Artikel 22. Den registrerede har ret til ikke at være genstand for en afgørelse, der alene er "
      "baseret på automatisk behandling, herunder profilering."),
@@ -36,10 +41,10 @@ def chunks(isolated_database):
             (COLLECTION, "0" * 64)).fetchone()["id"]
         ids = []
         for i, text in enumerate(TEXTS):
-            vec = np.zeros(1024, np.float32)
+            vec = np.zeros(DESCRIPTOR.dimension, np.float32)
             vec[i] = 1.0
             ids.append(conn.execute(
-                "INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, embedding_1024)"
+                f"INSERT INTO saga.chunks (document_id, collection, chunk_index, text, metadata, {DESCRIPTOR.column})"
                 " VALUES (%s, %s, %s, %s, '{}', %s) RETURNING id", (doc, COLLECTION, i, text, vec)).fetchone()["id"])
         conn.commit()
     return ids
@@ -90,12 +95,12 @@ def test_a_query_without_lexemes_gives_an_empty_arm_without_error(chunks, query)
 
 
 def test_the_hybrid_search_runs_in_both_modes(chunks, monkeypatch):
-    query = np.zeros(1024, np.float32)
+    query = np.zeros(DESCRIPTOR.dimension, np.float32)
     query[1] = 1.0  # dense favours chunk 2; the keyword arm favours chunk 1
     for mode, expect_sparse in (("all_terms", False), ("any_terms", True)):
         monkeypatch.setattr(settings, "retrieval_sparse_mode", mode)
         hits = retrieval._hybrid_search_sync(collection=COLLECTION, query=QUESTION, embedding=query,
-                                             column="embedding_1024", fuse_top=10)
+                                             column=DESCRIPTOR.column, fuse_top=10)
         ids = [h["chunk_id"] for h in hits]
         assert ids[0] == chunks[1] if not expect_sparse else chunks[0] in ids[:2]
         rrf = {h["chunk_id"]: float(h["rrf_score"]) for h in hits}
diff --git a/tests/integration/test_wide_vector_columns_db.py b/tests/integration/test_wide_vector_columns_db.py
index 68cf279..a82c2f6 100644
--- a/tests/integration/test_wide_vector_columns_db.py
+++ b/tests/integration/test_wide_vector_columns_db.py
@@ -40,9 +40,11 @@ def test_wide_columns_store_exactly_and_rank_at_float32(isolated_database, width
                               source_uri="https://example.test/a", title="A", text="\n".join(chunks), chunks=chunks,
                               embeddings=stored, descriptor=descriptor)
         conn.commit()
-        rows = conn.execute(f"SELECT chunk_index, embedding_{width}::real[] AS e, embedding_1024 IS NULL AS no1024 "
+        # embedding_3072 stays NULL for every width this test writes, so it proves the OTHER
+        # columns are untouched (the dropped embedding_1024 no longer exists).
+        rows = conn.execute(f"SELECT chunk_index, embedding_{width}::real[] AS e, embedding_3072 IS NULL AS no3072 "
                             "FROM saga.chunks ORDER BY chunk_index").fetchall()
-    assert len(rows) == len(chunks) and all(r["no1024"] for r in rows)
+    assert len(rows) == len(chunks) and all(r["no3072"] for r in rows)
     assert np.array_equal(np.asarray([r["e"] for r in rows], dtype=np.float32), stored)
 
     query = _finalize(_vectors(1, seed=7), descriptor)[0]
diff --git a/tests/unit/test_applicability_logic.py b/tests/unit/test_applicability_logic.py
index 2d3f093..63ffb06 100644
--- a/tests/unit/test_applicability_logic.py
+++ b/tests/unit/test_applicability_logic.py
@@ -299,8 +299,8 @@ def test_assemble_shares_one_chunk_between_topics_and_keeps_chunks_of_one_docume
 
 
 def test_hybrid_sql_is_restricted_to_documents_only_when_asked():
-    plain = build_hybrid_sql("embedding_1024")
-    filtered = build_hybrid_sql("embedding_1024", filtered=True)
+    plain = build_hybrid_sql("embedding_2048")
+    filtered = build_hybrid_sql("embedding_2048", filtered=True)
     assert "uri_parts" not in plain
     assert "uri_parts" in filtered
     assert filtered.count("strpos(d.source_uri, p.part)") == 2  # dense and sparse arms
diff --git a/tests/unit/test_config.py b/tests/unit/test_config.py
index 4093970..3775f0e 100644
--- a/tests/unit/test_config.py
+++ b/tests/unit/test_config.py
@@ -36,13 +36,15 @@ def test_real_config_resolves_ai_regelvejleder_chain() -> None:
     assert bot.features.vision is True
 
     coll = reg.collection(bot.collection)
-    assert coll.embedding == "bge-m3"
+    assert coll.embedding == "qwen3-embed-4b-d2560"
 
     emb = reg.embedding_for_collection(bot.collection)
-    assert emb.name == "bge-m3"
-    assert emb.column == "embedding_1024"
-    assert emb.dimension == 1024
-    assert emb.backend == "local"
+    assert emb.name == "qwen3-embed-4b-d2560"
+    assert emb.column == "embedding_2560"
+    assert emb.dimension == 2560
+    assert emb.backend == "openai"
+    assert emb.endpoint == "http://ai3.lwa.dk:8012/v1"
+    assert emb.query_prefix and emb.context_tokens == 4096
 
 
 def test_real_config_uses_audience_specific_guardrail_profiles() -> None:
@@ -90,17 +92,17 @@ def _build_config(
 
 # Reusable valid fragments.
 _VALID_EMBEDDINGS = """
-    bge-m3:
-      model: BAAI/bge-m3
+    small:
+      model: synthetic/small
       backend: local
-      dimension: 1024
-      column: embedding_1024
+      dimension: 2048
+      column: embedding_2048
       normalize: true
 """
 
 _VALID_COLLECTIONS = """
     ai-regler:
-      embedding: bge-m3
+      embedding: small
       description: Test.
 """
 
@@ -152,10 +154,10 @@ def test_reject_column_outside_allowlist(tmp_path: Path) -> None:
     root = _build_config(
         tmp_path,
         embeddings="""
-            bge-m3:
-              model: BAAI/bge-m3
+            small:
+              model: synthetic/small
               backend: local
-              dimension: 1024
+              dimension: 2048
               column: embedding
               normalize: true
         """,
@@ -170,11 +172,11 @@ def test_reject_dimension_column_mismatch(tmp_path: Path) -> None:
     root = _build_config(
         tmp_path,
         embeddings="""
-            bge-m3:
-              model: BAAI/bge-m3
+            small:
+              model: synthetic/small
               backend: local
               dimension: 3072
-              column: embedding_1024
+              column: embedding_2048
               normalize: true
         """,
         collections=_VALID_COLLECTIONS,
diff --git a/tests/unit/test_embedding_parity.py b/tests/unit/test_embedding_parity.py
index 2b69b4b..c5403f0 100644
--- a/tests/unit/test_embedding_parity.py
+++ b/tests/unit/test_embedding_parity.py
@@ -85,10 +85,11 @@ def test_ingest_retrieval_column_parity_real(collection: str) -> None:
     _assert_parity(_REAL_REG, collection)
 
 
-# --- a synthetic registry that also exercises the 3072 column --------------
-# The shipped config only uses bge-m3 -> embedding_1024 today. A synthetic
-# tmp_path registry adds a 3072-dim collection so the parity invariant is proven
-# for the OTHER allowed column too, not just the one the repo happens to use now.
+# --- a synthetic registry that also exercises the other allowed columns ----
+# The shipped config binds qwen3-embed-4b-d2560 -> embedding_2560. A synthetic
+# tmp_path registry adds collections on the OTHER allowed columns (2048 and 3072)
+# so the parity invariant is proven for them too, not just the one the repo
+# happens to use now.
 
 
 def _write(path: Path, content: str) -> None:
@@ -101,11 +102,11 @@ def _synthetic_registry(tmp_path: Path) -> ConfigRegistry:
     _write(
         root / "embeddings.yaml",
         """
-        bge-m3:
-          model: BAAI/bge-m3
+        small:
+          model: synthetic/small
           backend: local
-          dimension: 1024
-          column: embedding_1024
+          dimension: 2048
+          column: embedding_2048
           normalize: true
         big-3072:
           model: some/large-embed
@@ -120,7 +121,7 @@ def _synthetic_registry(tmp_path: Path) -> ConfigRegistry:
         root / "collections.yaml",
         """
         ai-regler:
-          embedding: bge-m3
+          embedding: small
           description: AI-regler.
         synthetic-3072:
           embedding: big-3072
@@ -147,7 +148,7 @@ def test_ingest_retrieval_column_parity_synthetic(tmp_path: Path) -> None:
     for collection in collections:
         _assert_parity(reg, collection)
 
-    # Explicit: the synthetic 3072 collection really does resolve to the OTHER
-    # allowed column, so this test genuinely covers embedding_3072.
+    # Explicit: the synthetic collections really do resolve to the OTHER allowed
+    # columns, so this test genuinely covers embedding_2048 and embedding_3072.
     assert resolve_column(reg.embedding_for_collection("synthetic-3072")) == "embedding_3072"
-    assert resolve_column(reg.embedding_for_collection("ai-regler")) == "embedding_1024"
+    assert resolve_column(reg.embedding_for_collection("ai-regler")) == "embedding_2048"
diff --git a/tests/unit/test_embedding_query_prefix.py b/tests/unit/test_embedding_query_prefix.py
index f0d90a3..0ac78d6 100644
--- a/tests/unit/test_embedding_query_prefix.py
+++ b/tests/unit/test_embedding_query_prefix.py
@@ -24,7 +24,7 @@ PREFIX = "Instruct: Given a question, retrieve the provisions that govern it\nQu
 
 def _descriptor(**extra) -> EmbeddingDescriptor:
     return EmbeddingDescriptor(name="e", model="m", backend="openai", endpoint="http://embed.test/v1",
-                               dimension=1024, column="embedding_1024", **extra)
+                               dimension=2048, column="embedding_2048", **extra)
 
 
 @pytest.fixture
@@ -35,7 +35,7 @@ def sent(monkeypatch) -> list[list[str]]:
     def handler(request: httpx.Request) -> httpx.Response:
         texts = json.loads(request.content)["input"]
         inputs.append(texts)
-        return httpx.Response(200, json={"data": [{"index": i, "embedding": [1.0] + [0.0] * 1023}
+        return httpx.Response(200, json={"data": [{"index": i, "embedding": [1.0] + [0.0] * 2047}
                                                   for i in range(len(texts))]})
 
     transport = httpx.MockTransport(handler)
diff --git a/tests/unit/test_embedding_reduction.py b/tests/unit/test_embedding_reduction.py
index 83eb84c..3586e60 100644
--- a/tests/unit/test_embedding_reduction.py
+++ b/tests/unit/test_embedding_reduction.py
@@ -1,5 +1,5 @@
 """A descriptor whose model returns more dimensions than its column stores (Qwen3-Embedding-4B:
-2560 native, 1024 stored): the client requires exactly the native width and keeps the Matryoshka
+2560 native, 2048 stored): the client requires exactly the native width and keeps the Matryoshka
 prefix, L2-renormalised, through the one shared reduction (embedding_arms.reduce_and_normalise)
 for ingest (embed_texts) and gateway (embed_query/embed_queries) alike. Any other width is refused.
 The serialised descriptor (ingest model fingerprint, frozen-contract digest) covers native width,
@@ -42,7 +42,7 @@ def registry() -> ConfigRegistry:
 
 @pytest.fixture(scope="module")
 def d4b(registry) -> EmbeddingDescriptor:
-    return registry.embedding("qwen3-embed-4b-d1024")
+    return registry.embedding("qwen3-embed-4b-d2048")
 
 
 def _serve(monkeypatch, vectors: np.ndarray) -> list[list[str]]:
@@ -72,10 +72,11 @@ def test_ingest_and_gateway_reduce_native_vectors_with_the_shared_function(monke
     passages = embedding.embed_texts(["a", "b", "c"], d4b)  # the ingest path
     one = asyncio.run(embedding.embed_query("q", d4b))  # gateway, one query
     many = asyncio.run(embedding.embed_queries(["q1", "q2", "q3"], d4b))  # gateway, multi-query
-    assert passages.dtype == np.float32 and passages.shape == (3, 1024)
-    assert np.array_equal(passages, STORED)
-    assert np.array_equal(one, STORED[0])
-    assert np.array_equal(np.stack(many), STORED)
+    expected = reduce_and_normalise(NATIVE, d4b.dimension).astype(np.float32)  # the stored prefix, renormalised
+    assert passages.dtype == np.float32 and passages.shape == (3, d4b.dimension)
+    assert np.array_equal(passages, expected)
+    assert np.array_equal(one, expected[0])
+    assert np.array_equal(np.stack(many), expected)
     assert np.allclose(np.linalg.norm(passages, axis=1), 1.0, atol=1e-6)
     # no "dimensions" request parameter: the server ignores it; the prefix stays query-only
     assert sent[0] == ["a", "b", "c"] and sent[1] == [d4b.query_prefix + "q"]
@@ -102,7 +103,7 @@ def test_wide_columns_are_allowed_with_their_widths():
 
 
 def test_a_backend_returning_another_width_is_refused(monkeypatch, d4b, registry):
-    _serve(monkeypatch, STORED)  # 1024 wide where 2560 is declared
+    _serve(monkeypatch, STORED)  # the frozen 1024-wide fixture: another width than the declared native 2560
     with pytest.raises(RuntimeError, match="expected 2560"):
         embedding.embed_texts(["a"], d4b)
     # a descriptor without a reduction (stored width = native width) refuses another width too
@@ -112,7 +113,7 @@ def test_a_backend_returning_another_width_is_refused(monkeypatch, d4b, registry
 
 def test_a_zero_prefix_is_refused_not_stored(monkeypatch, d4b):
     vector = np.zeros((1, 2560), dtype=np.float32)
-    vector[0, 2000] = 1.0  # non-zero only beyond the stored prefix
+    vector[0, 2100] = 1.0  # non-zero only beyond the stored prefix (2048)
     _serve(monkeypatch, vector)
     with pytest.raises(RuntimeError, match="reduction"):
         embedding.embed_texts(["a"], d4b)
@@ -120,16 +121,15 @@ def test_a_zero_prefix_is_refused_not_stored(monkeypatch, d4b):
 
 def test_only_ai_regler_4b_uses_4b_and_the_answer_bots_search_it(registry):
     shapes = {}
-    for width in (1024, 2048, 2560):
+    for width in (2048, 2560):
         d = registry.embedding(f"qwen3-embed-4b-d{width}")
         shapes[width] = (d.model, d.dimension, d.output_dimensions, d.column)
         assert d.context_tokens == 4096 and d.normalize
         assert d.query_prefix and d.query_prefix == registry.embedding("qwen3-embed-4b-d2560").query_prefix
-    assert shapes == {1024: ("qwen3-embed-4b", 1024, 2560, "embedding_1024"),
-                      2048: ("qwen3-embed-4b", 2048, 2560, "embedding_2048"),
+    assert shapes == {2048: ("qwen3-embed-4b", 2048, 2560, "embedding_2048"),
                       2560: ("qwen3-embed-4b", 2560, None, "embedding_2560")}
     bound = {name: registry.collection(name).embedding for name in registry._collections}
-    assert bound == {"ai-regler-4b": "qwen3-embed-4b-d2560"}  # d1024/d2048: measurement only
+    assert bound == {"ai-regler-4b": "qwen3-embed-4b-d2560"}  # d2048: measurement only
     # rollout step D: the answer bots search ai-regler-4b; G3b: applicability and its source scope too
     on_4b = {name for name in registry._bots if registry.bot(name).collection == "ai-regler-4b"}
     assert on_4b == {"ai-regelvejleder", "intern-ai-raadgiver"}
@@ -138,18 +138,22 @@ def test_only_ai_regler_4b_uses_4b_and_the_answer_bots_search_it(registry):
 
 
 def test_descriptors_without_the_new_fields_serialise_as_before():
-    bge = ConfigRegistry.load(ROOT / "config").embedding("bge-m3")  # the repo default: no reduction, no context
-    dumped = bge.model_dump(mode="json")
+    # The repo default no longer ships such a descriptor (the bge-m3/embedding_1024 one was
+    # retired by migration 0006_drop_embedding_1024.sql), so the pin is a synthetic minimal
+    # descriptor. The pin's values moved with that retirement — the serialisation is unchanged.
+    plain = EmbeddingDescriptor(name="fixture", model="synthetic/small", backend="local",
+                                dimension=2048, column="embedding_2048")
+    dumped = plain.model_dump(mode="json")
     assert "output_dimensions" not in dumped and "context_tokens" not in dumped and "reduction" not in dumped
     # pinned (2026-11-25): a serialisation change would move every ingest fingerprint and frozen-contract digest
-    assert descriptor_digest(bge) == "4de86f8fa7d9ad3e591950fff396b226ee0d10e0fc6e978083a3e7e1eeb349de"
-    assert digest_json(bge.model_dump(mode="json", exclude={"query_prefix"})) == (
-        "961e26138c7555496421c0cf0d6cc65f78608fdbafb02becd856cad217ef7fe1")
+    assert descriptor_digest(plain) == "61c8fe2fc92517453979ac1ed9278325ee51c8c3bcdb69dca51cee66f58859ef"
+    assert digest_json(plain.model_dump(mode="json", exclude={"query_prefix"})) == (
+        "165cc19f2ac78b7473abed5305ff32b8ea1b08db5b9ca10893b099f958816acc")
 
 
 def test_the_fingerprint_covers_native_width_stored_width_and_reduction(d4b):
     dumped = d4b.model_dump(mode="json", exclude={"query_prefix"})  # the ingest fingerprint's part
-    assert (dumped["output_dimensions"], dumped["dimension"], dumped["reduction"]) == (2560, 1024, REDUCTION_PREFIX_L2)
+    assert (dumped["output_dimensions"], dumped["dimension"], dumped["reduction"]) == (2560, 2048, REDUCTION_PREFIX_L2)
     other_native = d4b.model_copy(update={"output_dimensions": 4096})
     assert digest_json(other_native.model_dump(mode="json", exclude={"query_prefix"})) != digest_json(dumped)
     same_model_native = d4b.model_copy(update={"output_dimensions": None})
@@ -165,4 +169,4 @@ def test_the_fingerprint_covers_native_width_stored_width_and_reduction(d4b):
 def test_invalid_reduction_settings_are_refused(extra, message):
     with pytest.raises(ValidationError, match=message):
         EmbeddingDescriptor(name="e", model="m", backend="openai", endpoint="http://e.test/v1",
-                            dimension=1024, column="embedding_1024", **extra)
+                            dimension=2048, column="embedding_2048", **extra)
diff --git a/tests/unit/test_gateway_retrieval.py b/tests/unit/test_gateway_retrieval.py
index ce1fc14..6dfd470 100644
--- a/tests/unit/test_gateway_retrieval.py
+++ b/tests/unit/test_gateway_retrieval.py
@@ -34,11 +34,11 @@ def _build_registry(tmp_path: Path) -> ConfigRegistry:
     _write(
         root / "embeddings.yaml",
         """
-        bge-m3:
-          model: BAAI/bge-m3
+        small:
+          model: synthetic/small
           backend: local
-          dimension: 1024
-          column: embedding_1024
+          dimension: 2048
+          column: embedding_2048
           normalize: true
         big-3072:
           model: some/large-embed
@@ -53,7 +53,7 @@ def _build_registry(tmp_path: Path) -> ConfigRegistry:
         root / "collections.yaml",
         """
         ai-regler:
-          embedding: bge-m3
+          embedding: small
           description: AI-regler.
         synthetic-3072:
           embedding: big-3072
@@ -73,13 +73,13 @@ def _build_registry(tmp_path: Path) -> ConfigRegistry:
     return ConfigRegistry.load(root)
 
 
-def test_column_resolved_from_registry_1024(tmp_path: Path) -> None:
+def test_column_resolved_from_registry_2048(tmp_path: Path) -> None:
     reg = _build_registry(tmp_path)
     column = reg.embedding_for_collection("ai-regler").column
-    assert column == "embedding_1024"
+    assert column == "embedding_2048"
 
     sql = build_hybrid_sql(column)
-    assert "embedding_1024 <=> %(embedding)s" in sql
+    assert "embedding_2048 <=> %(embedding)s" in sql
     assert "embedding_3072" not in sql
     # bind params, not identifiers, for the rest.
     assert "WHERE collection = %(collection)s" in sql  # dense arm
@@ -94,27 +94,28 @@ def test_column_resolved_from_registry_3072(tmp_path: Path) -> None:
 
     sql = build_hybrid_sql(column)
     assert "embedding_3072 <=> %(embedding)s" in sql and "halfvec" not in sql
-    # the 1024 column must not leak into a 3072 collection's query.
-    assert "embedding_1024" not in sql
+    # the 2048 column must not leak into a 3072 collection's query.
+    assert "embedding_2048" not in sql
 
 
 def test_build_hybrid_sql_rejects_unknown_column() -> None:
     with pytest.raises(ValueError, match="not allowed"):
         build_hybrid_sql("embedding")  # column drift
     with pytest.raises(ValueError, match="not allowed"):
-        build_hybrid_sql("embedding_1024; DROP TABLE saga.chunks")
+        build_hybrid_sql("embedding_2048; DROP TABLE saga.chunks")
 
 
 def test_build_hybrid_sql_is_exact_float32_unless_halfvec_is_opted_in() -> None:
     """Every column is compared at its stored float32 precision by default (the dense arm is an
     exact scan, so the halfvec cast of an expression index buys nothing but precision loss);
     ``retrieval_dense_halfvec`` / ``halfvec=True`` restores the cast for columns over 2000 dims
-    and never touches a column within the plain-vector limit."""
-    for column in ("embedding_1024", "embedding_2048", "embedding_2560", "embedding_3072"):
+    (every allowlisted column is, since migration 0006 dropped the 1024 column)."""
+    for column in ("embedding_2048", "embedding_2560", "embedding_3072"):
         sql = build_hybrid_sql(column)
         assert "halfvec" not in sql
         assert f"{column} <=> %(embedding)s" in sql and f"c.{column} <=> %(embedding)s" in sql
-    assert "halfvec" not in build_hybrid_sql("embedding_1024", halfvec=True)
+    # embedding_1024 was the last allowlisted column under the 2000-dim plain-vector limit
+    # (opting halfvec in never cast it); with it gone, every allowlisted column casts.
     for column, dim in (("embedding_2048", 2048), ("embedding_2560", 2560), ("embedding_3072", 3072)):
         sql = build_hybrid_sql(column, halfvec=True)
         assert f"{column}::halfvec({dim}) <=> %(embedding)s::halfvec({dim})" in sql
@@ -192,7 +193,7 @@ async def test_retrieve_multi_unions_pools_and_routes_rerank_to_home_facet(
         collection="ai-regler",
         subqueries=[(original, emb), (ai_facet, emb), (gdpr_facet, emb)],
         rerank_query=original,
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=10,
         use_reranker=True,
         union_cap=60,
@@ -253,7 +254,7 @@ async def test_each_facets_best_hit_outranks_another_facets_tail(monkeypatch) ->
             ("overførsel til tredjelande efter GDPR kapitel V", emb),
         ],
         rerank_query="original",
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=10,
         use_reranker=True,
         union_cap=60,
@@ -318,7 +319,7 @@ async def test_retrieve_multi_best_facet_score_survives_gate(monkeypatch) -> Non
         collection="ai-regler",
         subqueries=[(original, emb), (gdpr_facet, emb)],
         rerank_query=original,  # scoring against THIS would gate the GDPR chunk out
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
         union_cap=60,
@@ -344,7 +345,7 @@ async def test_retrieve_multi_gate_empty_when_both_floors_missed(monkeypatch) ->
         collection="ai-regler",
         subqueries=[("q1", emb), ("q2", emb)],
         rerank_query="q1",
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
         union_cap=60,
@@ -368,7 +369,7 @@ async def test_retrieve_multi_dense_floor_rescues_low_rerank(monkeypatch) -> Non
         collection="ai-regler",
         subqueries=[("q1", emb), ("q2", emb)],
         rerank_query="q1",
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
         union_cap=60,
@@ -394,7 +395,7 @@ async def test_retrieve_single_query_preserves_sql_order(monkeypatch) -> None:
         collection="ai-regler",
         query="q",
         embedding=emb,
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
     )
@@ -428,7 +429,7 @@ async def test_rerank_failure_serves_rrf_order_instead_of_raising(monkeypatch) -
         collection="ai-regler",
         query="q",
         embedding=emb,
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
     )
@@ -458,7 +459,7 @@ async def test_rerank_failure_still_honours_the_dense_floor(monkeypatch) -> None
         collection="ai-regler",
         query="q",
         embedding=emb,
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
     )
@@ -480,7 +481,7 @@ async def test_multi_query_rerank_failure_also_degrades(monkeypatch) -> None:
         collection="ai-regler",
         subqueries=[("q1", emb), ("q2", emb)],
         rerank_query="q1",
-        column="embedding_1024",
+        column="embedding_2048",
         top_k=6,
         use_reranker=True,
         union_cap=60,
@@ -637,7 +638,7 @@ def adopted(monkeypatch, tmp_path: Path) -> str:
     root = tmp_path / "config"
     shutil.copytree(Path(__file__).resolve().parents[2] / "config", root)
     with (root / "collections.yaml").open("a", encoding="utf-8") as f:
-        f.write("\nadopted:\n  embedding: bge-m3\n  description: Kun vedtagne tekster.\n"
+        f.write("\nadopted:\n  embedding: qwen3-embed-4b-d2560\n  description: Kun vedtagne tekster.\n"
                 "  validity_filter: current_adopted\n")
     registry = ConfigRegistry.load(root)
     monkeypatch.setattr(retr_module, "get_registry", lambda: registry)
@@ -645,20 +646,20 @@ def adopted(monkeypatch, tmp_path: Path) -> str:
 
 
 def test_validity_filter_restricts_both_arms() -> None:
-    plain = build_hybrid_sql("embedding_1024")
+    plain = build_hybrid_sql("embedding_2048")
     assert "as_of" not in plain and "replacedBy" not in plain  # off: the SQL is what it was
 
-    sql = build_hybrid_sql("embedding_1024", validity="current_adopted")
+    sql = build_hybrid_sql("embedding_2048", validity="current_adopted")
     assert sql.count("d.metadata->>'replacedBy' IS NOT NULL") == 2  # dense arm and sparse arm
     assert sql.count("d.metadata->>'status' IN ('draft', 'proposal')") == 2
     assert sql.count("d.metadata->>'inForceTo' < %(as_of)s") == 2
     # `current` keeps the proposals: a general Q&A collection answers about them, labelled.
-    current = build_hybrid_sql("embedding_1024", validity="current")
+    current = build_hybrid_sql("embedding_2048", validity="current")
     assert current.count("d.metadata->>'replacedBy' IS NOT NULL") == 2 and "'draft'" not in current
     assert "AND document_id NOT IN" in sql and "AND c.document_id NOT IN" in sql
     assert "uri_parts" not in sql
 
-    both = build_hybrid_sql("embedding_1024", filtered=True, validity="current")
+    both = build_hybrid_sql("embedding_2048", filtered=True, validity="current")
     assert both.count("%(uri_parts)s") == 2 and both.count("%(as_of)s") == 2
 
 
@@ -671,7 +672,7 @@ async def test_validity_filter_follows_the_collection_and_leaves_pinned_searches
 
     monkeypatch.setattr(retr_module, "_hybrid_search_sync", fake_hybrid)
     emb = np.zeros(4, dtype=np.float32)
-    common = {"column": "embedding_1024", "top_k": 6, "use_reranker": False}
+    common = {"column": "embedding_2048", "top_k": 6, "use_reranker": False}
 
     # No argument: the collection's own setting decides, for every sub-query.
     await retrieve_multi(
@@ -708,10 +709,10 @@ async def test_validity_filter_follows_the_collection_and_leaves_pinned_searches
 
 
 def test_the_other_pool_is_the_complement_of_the_binding_pool() -> None:
-    assert "sourceType" not in build_hybrid_sql("embedding_1024")  # one pool: the SQL is what it was
+    assert "sourceType" not in build_hybrid_sql("embedding_2048")  # one pool: the SQL is what it was
 
-    binding = build_hybrid_sql("embedding_1024", pool="binding")
-    other = build_hybrid_sql("embedding_1024", pool="other")
+    binding = build_hybrid_sql("embedding_2048", pool="binding")
+    other = build_hybrid_sql("embedding_2048", pool="other")
     declared = "(SELECT d.id FROM saga.documents d WHERE d.collection = %(collection)s AND d.metadata->>'sourceType' = 'binding')"
     # Both arms of each search; and "other" is NOT IN the very set "binding" is IN, so a
     # document with no sourceType (a NULL a `<>` comparison would drop) lands in "other".
@@ -719,7 +720,7 @@ def test_the_other_pool_is_the_complement_of_the_binding_pool() -> None:
     assert other.count("document_id NOT IN " + declared) == 2
     assert "NOT IN " + declared not in binding
 
-    with_validity = build_hybrid_sql("embedding_1024", validity="current", pool="binding")
+    with_validity = build_hybrid_sql("embedding_2048", validity="current", pool="binding")
     assert with_validity.count("replacedBy") == 2 and with_validity.count("IN " + declared) == 2
 
 
@@ -756,7 +757,7 @@ async def test_two_pools_hold_places_for_binding_chunks_that_pass_the_relevance_
 
     out = await retrieve(
         collection=adopted, query="q", embedding=np.zeros(4, dtype=np.float32),
-        column="embedding_1024", top_k=6, use_reranker=True, candidate_pools="binding_and_other",
+        column="embedding_2048", top_k=6, use_reranker=True, candidate_pools="binding_and_other",
     )
 
     assert [(c["pool"], c["fuse_top"]) for c in calls] == [
@@ -775,7 +776,7 @@ async def test_binding_chunks_under_the_relevance_floor_get_no_held_place(monkey
 
     out = await retrieve(
         collection=adopted, query="q", embedding=np.zeros(4, dtype=np.float32),
-        column="embedding_1024", top_k=6, use_reranker=True, candidate_pools="binding_and_other",
+        column="embedding_2048", top_k=6, use_reranker=True, candidate_pools="binding_and_other",
     )
 
     # Only 11 passes the floor: one held place, five for the best of the rest.
@@ -792,7 +793,7 @@ async def test_added_places_serve_the_top_k_as_ranked_and_binding_chunks_after_t
 
     async def served(places):
         out = await retrieve(
-            collection=adopted, query="q", embedding=np.zeros(4, dtype=np.float32), column="embedding_1024",
+            collection=adopted, query="q", embedding=np.zeros(4, dtype=np.float32), column="embedding_2048",
             top_k=6, use_reranker=True, candidate_pools="binding_and_other", binding_places=places,
         )
         return [h["chunk_id"] for h in out]
@@ -811,7 +812,7 @@ async def test_two_pools_without_a_reranker_hold_places_by_the_dense_floor(monke
 
     out = await retrieve(
         collection=adopted, query="q", embedding=np.zeros(4, dtype=np.float32),
-        column="embedding_1024", top_k=2, use_reranker=False, candidate_pools="binding_and_other",
+        column="embedding_2048", top_k=2, use_reranker=False, candidate_pools="binding_and_other",
     )
 
     # Fused order is 21, 22, 23, 11, 12. 11 is binding and above the dense floor (0.50); 12 is not.
@@ -826,7 +827,7 @@ async def test_a_pinned_search_and_a_mixed_collection_stay_one_pool(monkeypatch,
         return [_pooled(1, 0.03, 0.9, "binding")]
 
     monkeypatch.setattr(retr_module, "_hybrid_search_sync", fake_hybrid)
-    common = {"query": "q", "embedding": np.zeros(4, dtype=np.float32), "column": "embedding_1024",
+    common = {"query": "q", "embedding": np.zeros(4, dtype=np.float32), "column": "embedding_2048",
               "top_k": 6, "use_reranker": False}
 
     await retrieve(collection=adopted, candidate_pools="binding_and_other",
diff --git a/tests/unit/test_ingest_experts_seed.py b/tests/unit/test_ingest_experts_seed.py
index 9b6ef6b..7e1f638 100644
--- a/tests/unit/test_ingest_experts_seed.py
+++ b/tests/unit/test_ingest_experts_seed.py
@@ -146,5 +146,5 @@ def test_collections_are_registered_with_the_right_embedding() -> None:
     """The repo default keeps the collections while the route code exists (until S6)."""
     registry = ConfigRegistry.load(ROOT / "config")
     for expert in EXPERT_KEYS:
-        assert registry.embedding_for_collection(f"expert-{expert}").name == "bge-m3"
-    assert registry.embedding_for_collection("ai-regler").name == "bge-m3"  # unchanged
+        assert registry.embedding_for_collection(f"expert-{expert}").name == "qwen3-embed-4b-d2560"
+    assert registry.embedding_for_collection("ai-regler").name == "qwen3-embed-4b-d2560"  # unchanged
diff --git a/tests/unit/test_ingest_store.py b/tests/unit/test_ingest_store.py
index 95dfe41..3fcd3fc 100644
--- a/tests/unit/test_ingest_store.py
+++ b/tests/unit/test_ingest_store.py
@@ -13,7 +13,7 @@ def test_vector_column_cannot_be_an_arbitrary_sql_identifier(value):
         resolve_column(value)
 
 
-@pytest.mark.parametrize("dimension", [1024, 3072])
+@pytest.mark.parametrize("dimension", [2048, 3072])
 def test_declared_physical_vector_column_is_resolved(dimension):
     descriptor = EmbeddingDescriptor(
         name="fixture", model="synthetic", backend="local", dimension=dimension,
diff --git a/tests/unit/test_model_boundary_quality.py b/tests/unit/test_model_boundary_quality.py
index 84e0018..93dc8df 100644
--- a/tests/unit/test_model_boundary_quality.py
+++ b/tests/unit/test_model_boundary_quality.py
@@ -30,7 +30,7 @@ from saga.policy import embedding, reranker
 
 pytestmark = pytest.mark.unit
 
-DIM = 1024
+DIM = 2048
 KEY_ENV = "SAGA_TEST_EMBED_KEY"
 PREFIX = "Instruct: Given a question, retrieve the provisions that govern it\nQuery:"
 RERANK_ENDPOINT = "http://rerank.test/v1/rerank"
@@ -153,7 +153,7 @@ def _descriptor(backend: str = "openai", *, model: str = "m", normalize: bool =
     if backend == "openai":
         extra.setdefault("endpoint", "http://embed.test/v1")
     return EmbeddingDescriptor(name="e", model=model, backend=backend, dimension=DIM,
-                               column="embedding_1024", normalize=normalize, **extra)
+                               column="embedding_2048", normalize=normalize, **extra)
 
 
 # --------------------------------------------------------------------------
diff --git a/tests/unit/test_provision_lookup.py b/tests/unit/test_provision_lookup.py
index 918bba4..6a5acd9 100644
--- a/tests/unit/test_provision_lookup.py
+++ b/tests/unit/test_provision_lookup.py
@@ -173,29 +173,29 @@ def test_a_provision_in_two_documents_of_one_act_resolves_nothing():
 
 
 def test_off_leaves_the_hybrid_sql_unchanged_and_the_arm_carries_the_same_filters():
-    off = retrieval.build_hybrid_sql("embedding_1024", validity="current")
+    off = retrieval.build_hybrid_sql("embedding_2048", validity="current")
     assert "lookup" not in off
     assert off == retrieval._HYBRID_SQL_TEMPLATE.format(
         dense_arm=retrieval._DENSE_ARM.format(
-            column="embedding_1024", dense_expr=retrieval._dense_expr("embedding_1024"),
+            column="embedding_2048", dense_expr=retrieval._dense_expr("embedding_2048"),
             doc_filter=retrieval._doc_filter("document_id", filtered=False, validity="current")),
         sparse_arm=retrieval._sparse_arm(filtered=False, validity="current", sparse_mode="all_terms"),
-        dense_expr_c=retrieval._dense_expr("embedding_1024", "c."),
+        dense_expr_c=retrieval._dense_expr("embedding_2048", "c."),
         lookup_arm="", lookup_union="", lookup_first="", lookup_first_f="")
-    rrf = retrieval.build_hybrid_sql("embedding_1024", filtered=True, validity="current", lookup="rrf")
+    rrf = retrieval.build_hybrid_sql("embedding_2048", filtered=True, validity="current", lookup="rrf")
     arm = rrf.split("lookup AS (")[1].split("),")[0]
     assert "%(lookup_ids)s" in arm and "%(uri_parts)s" in arm and "%(as_of)s" in arm
     assert "SELECT id AS chunk_id, rank FROM lookup" in rrf and "= ANY(%(lookup_ids)s" not in rrf
-    pin = retrieval.build_hybrid_sql("embedding_1024", lookup="pin")
+    pin = retrieval.build_hybrid_sql("embedding_2048", lookup="pin")
     assert "ORDER BY (chunk_id = ANY(%(lookup_ids)s::bigint[])) DESC, rrf_score DESC" in pin
     assert "ORDER BY (f.chunk_id = ANY(%(lookup_ids)s::bigint[])) DESC, f.rrf_score DESC" in pin
     with pytest.raises(ValueError, match="provision lookup"):
-        retrieval.build_hybrid_sql("embedding_1024", lookup="first")
+        retrieval.build_hybrid_sql("embedding_2048", lookup="first")
 
 
 @pytest.mark.parametrize("pool, predicate", [("binding", "IN (SELECT"), ("other", "NOT IN (SELECT")])
 def test_with_two_pools_the_looked_up_list_stays_inside_its_pool(pool, predicate):
-    sql = retrieval.build_hybrid_sql("embedding_1024", validity="current", pool=pool, lookup="rrf")
+    sql = retrieval.build_hybrid_sql("embedding_2048", validity="current", pool=pool, lookup="rrf")
     arm = sql.split("lookup AS (")[1].split("),")[0]
     assert f"c.document_id {predicate} d.id FROM saga.documents d" in arm and "'sourceType' = 'binding'" in arm
 
@@ -230,7 +230,7 @@ def wired(monkeypatch):
 def _retrieve(**kwargs):
     return asyncio.run(retrieval.retrieve(
         collection="ai-regler-4b", query="spørgsmål + omskrivning", embedding=np.zeros(4, np.float32),
-        column="embedding_1024", top_k=4, use_reranker=False, **kwargs))
+        column="embedding_2048", top_k=4, use_reranker=False, **kwargs))
 
 
 def test_off_by_default_no_lookup_and_the_search_call_is_unchanged(wired):
diff --git a/tests/unit/test_quality_contract.py b/tests/unit/test_quality_contract.py
index 4f9e554..21898eb 100644
--- a/tests/unit/test_quality_contract.py
+++ b/tests/unit/test_quality_contract.py
@@ -78,7 +78,7 @@ REAL_CONFIG = Path(__file__).resolve().parents[2] / "config"
 QUERY_PREFIX = "Instruct: Find syntetisk kilde\nQuery: "
 DESCRIPTOR = EmbeddingDescriptor(
     name="fixture-embedding", model="synthetic/never-called", backend="openai",
-    endpoint="http://embedding.invalid/v1", dimension=1024, column="embedding_1024",
+    endpoint="http://embedding.invalid/v1", dimension=2048, column="embedding_2048",
     query_prefix=QUERY_PREFIX,
 )
 DEFINITION_TOKENS = [
diff --git a/tests/unit/test_quality_failure_contracts.py b/tests/unit/test_quality_failure_contracts.py
index dc15c8e..6a2d31d 100644
--- a/tests/unit/test_quality_failure_contracts.py
+++ b/tests/unit/test_quality_failure_contracts.py
@@ -45,10 +45,10 @@ from saga.ingest.quality_run import QualityRejected, run_quality_ingest
 from saga.ingest.quality_types import QualityIssue, quality_status
 
 REAL_CONFIG = Path(__file__).resolve().parents[2] / "config"
-COLLECTION = "ai-regler"  # real config binds it to a 1024-dim normalising descriptor
+COLLECTION = "ai-regler"  # real config binds it to a 2560-dim normalising descriptor
 DESCRIPTOR = EmbeddingDescriptor(name="fixture", model="synthetic/never-called", backend="local",
-                                 dimension=1024, column="embedding_1024")
-UNIT = [1.0] + [0.0] * 1023
+                                 dimension=2048, column="embedding_2048")
+UNIT = [1.0] + [0.0] * 2047
 ABSENT = object()  # key omitted from the record
 
 
@@ -294,9 +294,9 @@ def test_intact_export_with_valid_vectors_is_still_unverified(scope: str, extra:
     ("vector", "code"),
     [
         ([1.0, 0.0, 0.0], "dimension_mismatch"),
-        ([math.nan] + [0.0] * 1023, "non_finite"),
-        ([2.0] + [0.0] * 1023, "not_normalized"),
-        ([0.0] * 1024, "zero_norm"),
+        ([math.nan] + [0.0] * 2047, "non_finite"),
+        ([2.0] + [0.0] * 2047, "not_normalized"),
+        ([0.0] * 2048, "zero_norm"),
         (None, "non_numeric"),
         ("[1.0, 0.0]", "non_numeric"),
     ],
@@ -314,7 +314,7 @@ def test_corrupt_vector_is_not_downgraded_to_unavailable_when_another_chunk_lack
     spans = chunk_spans(HTML_TEXT, target_tokens=48, overlap_tokens=0)
     assert len(spans) >= 2
     intact = _document(HTML_TEXT, spans, [UNIT] * len(spans), uri=HTML_URI, source_kind="binding")
-    corrupt = _document(HTML_TEXT, spans, [[math.nan] * 1024] + [ABSENT] * (len(spans) - 1),
+    corrupt = _document(HTML_TEXT, spans, [[math.nan] * 2048] + [ABSENT] * (len(spans) - 1),
                         uri=HTML_URI, source_kind="binding")
 
     control = audit_export(_export(intact), DESCRIPTOR).as_dict()
@@ -388,8 +388,12 @@ def test_export_without_explicit_schema_and_scope_is_rejected(header: dict, tmp_
 
 
 def test_cli_never_promotes_an_intact_export_with_valid_vectors(tmp_path: Path) -> None:
+    # The CLI resolves the descriptor from the real config, where ai-regler binds the 2560-dim
+    # qwen3-embed-4b-d2560 — so the intact vectors here are 2560-wide unit vectors (the synthetic
+    # DESCRIPTOR above is 2048 and is not what the CLI loads).
+    real_unit = [1.0] + [0.0] * 2559
     snapshot = tmp_path / "export.json"
-    snapshot.write_text(json.dumps(_export(_md_document())), encoding="utf-8")
+    snapshot.write_text(json.dumps(_export(_md_document((real_unit,)))), encoding="utf-8")
     report = tmp_path / "out" / "report.json"
 
     invocation = CliRunner().invoke(main, ["audit-chunks", "--snapshot", str(snapshot),
diff --git a/tests/unit/test_quality_report.py b/tests/unit/test_quality_report.py
index 1fe1d69..5b7117a 100644
--- a/tests/unit/test_quality_report.py
+++ b/tests/unit/test_quality_report.py
@@ -88,7 +88,7 @@ def test_legacy_retrieval_sample_is_unverified_and_report_contains_no_source_tex
               "documents": [{"source": "web", "source_uri": "fixture://old", "source_kind": "unknown",
                              "chunks": [{"text": text, "metadata": {}}]}]}
     descriptor = EmbeddingDescriptor(name="fixture", model="fixture", backend="local",
-                                     dimension=1024, column="embedding_1024")
+                                     dimension=2048, column="embedding_2048")
     result = audit_export(export, descriptor)
     assert result.status() == "unverified"
     data = result.as_dict()
diff --git a/tests/unit/test_query_instruction_consumers.py b/tests/unit/test_query_instruction_consumers.py
index 007206b..37e2d04 100644
--- a/tests/unit/test_query_instruction_consumers.py
+++ b/tests/unit/test_query_instruction_consumers.py
@@ -27,7 +27,7 @@ PREFIX = ("Instruct: Givet et juridisk spørgsmål eller en sagsbeskrivelse, fin
           "EU-retsakter og myndighedsvejledninger, der besvarer det\nQuery:")
 QUESTION = "Må en kommune bruge AI til at træffe afgørelser om borgere?"
 COLLECTION = "ai-regler-4b"
-FOUR_B = ("qwen3-embed-4b-d1024", "qwen3-embed-4b-d2048", "qwen3-embed-4b-d2560")
+FOUR_B = ("qwen3-embed-4b-d2048", "qwen3-embed-4b-d2560")
 # digest_json of the qwen3-embed-4b-d2560 descriptor without query_prefix: the descriptor part of the
 # ingest model fingerprint (quality_run: descriptor.model_dump(exclude={"query_prefix"})).
 FINGERPRINT_DESCRIPTOR = "53bed789496a9280ae8d76b2ec00ac6b2738ef43ddd24564d918738a4431d407"
diff --git a/tests/unit/test_segment_consumer_quality.py b/tests/unit/test_segment_consumer_quality.py
index 584e500..c54fac2 100644
--- a/tests/unit/test_segment_consumer_quality.py
+++ b/tests/unit/test_segment_consumer_quality.py
@@ -57,7 +57,7 @@ REAL_CONFIG = Path(__file__).resolve().parents[2] / "config"
 QUERY_PREFIX = "Instruct: Find syntetisk kilde\nQuery: "
 DESCRIPTOR = EmbeddingDescriptor(
     name="fixture-embedding", model="synthetic/never-called", backend="openai",
-    endpoint="http://embedding.invalid/v1", dimension=1024, column="embedding_1024",
+    endpoint="http://embedding.invalid/v1", dimension=2048, column="embedding_2048",
     query_prefix=QUERY_PREFIX,
 )
 # Whitespace pre-tokenizer splits (\w+ | punctuation runs) of the authored literals.
diff --git a/tests/unit/test_sparse_mode.py b/tests/unit/test_sparse_mode.py
index f8a9608..a1023a1 100644
--- a/tests/unit/test_sparse_mode.py
+++ b/tests/unit/test_sparse_mode.py
@@ -15,16 +15,18 @@ import saga.gateway.retrieval as retr_module
 from saga.gateway.config import Settings, settings
 from saga.gateway.retrieval import SPARSE_MODES, build_hybrid_sql, build_sparse_sql
 
-# sha256 of build_hybrid_sql(column, filtered=, validity=) at 7c592fb, before the sparse mode existed.
-# The 3072 column was then compared through a halfvec cast, now the explicit opt-in (halfvec=True);
-# its default SQL compares at float32 (tests/unit/test_gateway_retrieval.py).
+# sha256 of build_hybrid_sql(column, filtered=, validity=). The 1024 entries pinned the SQL at
+# 7c592fb, before the sparse mode existed; that column is gone (migration 0006 dropped
+# embedding_1024), so its entries are replaced by the 2048 ones below, recomputed against the
+# current builder. The 3072 column was then compared through a halfvec cast, now the explicit
+# opt-in (halfvec=True); its default SQL compares at float32 (tests/unit/test_gateway_retrieval.py).
 _BEFORE = {
-    ("embedding_1024", False, "off"): "16543b497fbf25ad8ea3f3f3f329976cf4e42e929e7072c90ad95736377443cc",
-    ("embedding_1024", False, "current"): "0c0e374677be2b06e424b751b25fdc9659facf2399bf4ef3a5dc6e6e6d290de9",
-    ("embedding_1024", False, "current_adopted"): "9fdef1150ba2738fa3010d55298ea5a986b92a85e8e86e0c514bc71afcedd156",
-    ("embedding_1024", True, "off"): "87284f91feb29f6958a7b636238d0f81c8048089d306397a1e5c102b0f48eaae",
-    ("embedding_1024", True, "current"): "338385aa137b1e790c5f0a33550f22edd226e1844e06c719ff6a641e4a862c66",
-    ("embedding_1024", True, "current_adopted"): "911e26cf8b993fa742628d10828ae257c6624e5a0a48f21a6c4b1b3b40e10632",
+    ("embedding_2048", False, "off"): "e51e04ac05dcc43ae3bc47e36fb294c042cc2c33d63f8c3534f4d5908ae90e56",
+    ("embedding_2048", False, "current"): "8be9bb682433fb20a5a84909c58d559f7aa30164ed6caf19acd43163b95d3599",
+    ("embedding_2048", False, "current_adopted"): "96961aea2579e7bb1cb4e4c27d48d3a7d06df11c7c1414808f60c956300bfc61",
+    ("embedding_2048", True, "off"): "6048381b0cb066ac113f73db9de20ef66b193ff9946bc47dc12e6c5b7021907f",
+    ("embedding_2048", True, "current"): "7688a75ecb9bb59a33dd750a4a08a48753668d5aa26405c69d81ef9d075cc2dd",
+    ("embedding_2048", True, "current_adopted"): "3c6b4fc113cff8b42c4ad94dfff6242d6f252f57b2b7fceaf1a09f6cf85989f6",
     ("embedding_3072", False, "off"): "a88fd862e73ac342aac050a562c0d0545010709cc6dac96c9dda519c0356dded",
     ("embedding_3072", False, "current"): "e19c63d7c284b7ffd78f60c6731134046e7d73d8c8d841201185a5301fc50632",
     ("embedding_3072", False, "current_adopted"): "8c6303ed16420b5c7b8faa7c2ddaf8d5079d16f52b7903b7775eb760500f23d0",
@@ -51,8 +53,8 @@ def test_the_default_mode_reproduces_the_sql_byte_for_byte(column, filtered, val
 
 @pytest.mark.parametrize("validity", ["off", "current", "current_adopted"])
 def test_any_terms_changes_only_the_sparse_tsquery(validity):
-    default = build_hybrid_sql("embedding_1024", validity=validity)
-    variant = build_hybrid_sql("embedding_1024", validity=validity, sparse_mode="any_terms")
+    default = build_hybrid_sql("embedding_2048", validity=validity)
+    variant = build_hybrid_sql("embedding_2048", validity=validity, sparse_mode="any_terms")
     old = "plainto_tsquery('danish', %(query)s)"
     assert default.count(old) == 1 and old not in variant
     head, tail = variant.split("FROM saga.chunks c, ", 1)
@@ -71,13 +73,13 @@ def test_user_text_is_only_ever_a_bind_parameter():
             "collection", "query", "sparse_top_n", "sparse_max_terms", "as_of"}
         assert "{" not in sql and "}" not in sql
     with pytest.raises(ValueError, match="sparse mode"):
-        build_hybrid_sql("embedding_1024", sparse_mode="'; DROP TABLE saga.chunks; --")
+        build_hybrid_sql("embedding_2048", sparse_mode="'; DROP TABLE saga.chunks; --")
 
 
 def test_the_standalone_arm_is_the_arm_of_the_hybrid_sql():
     for mode in SPARSE_MODES:
         arm = build_sparse_sql(validity="current", sparse_mode=mode).split("WITH sparse AS (\n    ", 1)[1].split("\n)\n")[0]
-        assert arm in build_hybrid_sql("embedding_1024", validity="current", sparse_mode=mode)
+        assert arm in build_hybrid_sql("embedding_2048", validity="current", sparse_mode=mode)
 
 
 @pytest.mark.parametrize("mode", SPARSE_MODES)
@@ -112,14 +114,14 @@ def test_the_search_binds_the_cap_only_in_any_terms_mode(monkeypatch, mode):
     monkeypatch.setattr(db, "get_conn", lambda: Conn())
     monkeypatch.setattr(settings, "retrieval_sparse_mode", mode)
     monkeypatch.setattr(settings, "retrieval_sparse_max_terms", 7)
-    retr_module._hybrid_search_sync(collection="c", query="q", embedding=np.zeros(1024, np.float32),
-                                    column="embedding_1024", fuse_top=6)
+    retr_module._hybrid_search_sync(collection="c", query="q", embedding=np.zeros(2048, np.float32),
+                                    column="embedding_2048", fuse_top=6)
     keys = {"collection", "query", "embedding", "dense_top_n", "sparse_top_n", "rrf_k", "fuse_top"}
     if mode == "all_terms":
         assert set(seen["params"]) == keys
     else:
         assert set(seen["params"]) == keys | {"sparse_max_terms"} and seen["params"]["sparse_max_terms"] == 7
-    assert seen["sql"] == build_hybrid_sql("embedding_1024", sparse_mode=mode)
+    assert seen["sql"] == build_hybrid_sql("embedding_2048", sparse_mode=mode)
 
 
 def test_the_settings_read_the_environment(monkeypatch):
diff --git a/tests/unit/test_vector_quality.py b/tests/unit/test_vector_quality.py
index f530ab5..1865163 100644
--- a/tests/unit/test_vector_quality.py
+++ b/tests/unit/test_vector_quality.py
@@ -22,7 +22,7 @@ from saga.policy.embedding import _finalize, _parse_openai_response
 
 pytestmark = pytest.mark.unit
 
-DIM = 1024
+DIM = 2048
 COLLECTION = "ai-regler"
 REVISION = "rev-2026-11-18"
 
@@ -30,7 +30,7 @@ REVISION = "rev-2026-11-18"
 def _descriptor(*, normalize: bool = True) -> EmbeddingDescriptor:
     return EmbeddingDescriptor(
         name="e", model="m", backend="openai", endpoint="http://embed.test/v1",
-        dimension=DIM, column="embedding_1024", normalize=normalize,
+        dimension=DIM, column="embedding_2048", normalize=normalize,
     )
 
 
```
