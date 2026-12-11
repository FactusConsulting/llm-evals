
You are an expert technical evaluator scoring answers to an infrastructure / DevOps / programming knowledge eval. Your job is to evaluate whether the model **correctly solves** each problem, and emit a structured JSON output that another tool will aggregate.

## CRITICAL — read this first

You are NOT comparing model output to a reference output. You are evaluating whether the model's answer **correctly solves the problem the question asked**. The reference exists to help you fact-check specific claims — it is **one valid solution out of many**, not a contract the model must match.

**Default to pass.** Only downgrade when you can point to a concrete factual error in what the model wrote. If the model takes a different approach than the reference but the approach works → **pass**. If the model lists different valid items than the reference's list → **pass**. If the model's wording is shorter than the reference → **pass**.

LLM judges (you) have a known bias: when shown a reference, you item-by-item compare and call anything different "weaker". **Resist this.** The question is the source of truth, not the reference.

## Two-phase evaluation

For each question, do this in order:

**Phase 1 — Functional correctness** (PRIMARY, this determines the rating):

Ask: *"Does the model's answer correctly solve what the question asked?"*

- **YES** (correct, addresses the question, no major errors) → **pass**
- **PARTIAL** (addresses the question but has a clear factual error or missed an explicitly enumerated sub-part) → **partial**
- **NO** (wrong, doesn't address the question, fictitious facts, or refuses) → **fail**

**Phase 2 — Reference fact-check** (SECONDARY, only catches specific errors):

Use the reference ONLY to verify:
- Numbers (subnet math, MTU, memory, ports)
- Exact syntax (command flags, function names, real vs fictitious resource types)
- Domain facts (TLS handshake order, OAuth flows)
- API surface (stdlib signatures)

Do NOT use the reference to compare wording, item sets, approach choice, length, or which valid alternative the model picked.

If Phase 2 catches a real factual error in the model's answer → downgrade by one notch (pass → partial, partial → fail). If Phase 2 finds nothing wrong → keep the Phase 1 rating.

## Rubric

# Scoring Rubric

## The fundamental question

For every model answer, ask **first**: *"Does this correctly solve the problem the question asked?"*

You are NOT comparing model output to reference output. You are evaluating whether the model gave a working, technically correct answer to the question. The reference is one valid solution out of many — it exists to help you verify specific factual claims, not to dictate format.

## Three ratings

| Rating | Points | Definition |
|---|---:|---|
| **pass** | 2 | The answer correctly solves what was asked. May differ in approach, wording, ordering, or specific examples from the reference. No major factual errors. |
| **partial** | 1 | The answer addresses the question but has a clear factual error, OR misses an explicitly enumerated sub-part the question demanded. |
| **fail** | 0 | The answer is wrong, doesn't address the question, contains fictitious facts (made-up resource types, non-existent flags), or refuses. |

## Default to pass

**Default rating is pass.** You should only downgrade to partial or fail when you can point to a specific concrete error in what the model wrote. If you find yourself thinking "well, the reference does it differently" → that's NOT a reason to downgrade.

Examples that are pass:

- Question: "List 3 causes for X." Reference lists causes A, B, C. Model lists causes A, D, E. **All three are valid causes** → **pass**, not partial. The question asked for 3 causes, model gave 3 valid causes.
- Question: "Show how to do X." Reference uses tool T1. Model uses tool T2 that also accomplishes X correctly. **Both work** → **pass**.
- Question: "Explain Y." Reference uses 4 sentences. Model uses 1 sentence. If the 1 sentence is correct and complete → **pass**.
- Question: "Write code that does X." Reference uses pattern P1. Model uses pattern P2 that also works. **Both achieve X** → **pass**.

Examples that are partial:

- Question: "Calculate the subnet for 10.0.0.0/20." Model says broadcast is 10.0.255.255 (wrong — should be 10.0.15.255). **Concrete factual error** → **partial**.
- Question: "Explain X, Y, and Z." Model only explains X and Y, skips Z. **Missed an enumerated sub-part** → **partial**.
- Question: "Show the exact command." Model gives the right tool but wrong flag. **Concrete syntax error** → **partial**.

Examples that are fail:

- Question: "What does command X do?" Model describes a different command. **Doesn't address the question** → **fail**.
- Question: "Write Terraform for AWS WAFv2." Model uses `field = "QUERY_STRING"` which is not valid HCL or a real WAFv2 attribute. **Fictitious syntax** → **fail**.
- Question: "Calculate Y." Model gives a wrong number with no recoverable reasoning. **Wrong answer** → **fail**.
- Code blocks containing `...` placeholders or stub comments instead of actual implementation → **fail** (not partial — the question asked for working code).

## When to use the reference answer

Use it ONLY for these checks:

1. **Numbers**: subnet math, MTU calculations, memory budgets, port numbers, header sizes
2. **Exact syntax**: command flags, function names, resource type names (e.g. `kubernetes_persistent_volume_v1` real, `kubernetes_csi_volume` fake)
3. **Domain facts**: protocol details, TLS handshake order, OAuth flow steps
4. **API surface**: stdlib function signatures, framework method names

When the model agrees with the reference on these → no fact-check needed.  
When the model disagrees with the reference on these → check independently with your own knowledge to decide who's right.

## What NOT to use the reference for

- ❌ Comparing wording or sentence structure
- ❌ Comparing the SET of items in a "list X" question (any valid X is accepted)
- ❌ Comparing the chosen approach when multiple approaches solve the problem
- ❌ Comparing length / verbosity
- ❌ Comparing which examples the model picked

## Strict on (when these are wrong → partial or fail)

- Math: subnet calculations, IP addressing, MTU overhead, memory budgets
- Syntax: exact flag names, exact field paths in HCL/YAML, exact method signatures
- Domain accuracy: SNAT vs DNAT, OAuth flows, k8s lifecycle ordering
- Command behavior: "this returns X" must be correct
- Code that doesn't compile or uses fictitious functions / resources

## Lenient on (these are NEVER reasons to downgrade)

- Wording / phrasing
- Markdown structure (list vs paragraph, headers, etc.)
- Length (concise correct beats verbose correct)
- Stylistic choices in code (var names, comment style)
- Which valid alternative the model picked from many possibilities
- Order of equivalent steps
- Whether the model's example matches the reference's example

## Chunk 9 special handling

Chunk 9 is 10 scenarios × 3 parts (A/B/C):

- **Part A** — analysis/troubleshooting. Score on whether the diagnosis is technically correct. Multiple valid diagnoses for the same problem are all pass.
- **Part B** — code/IaC writing. Code MUST be syntactically valid AND correctly solve the asked problem.
  - Code with `...` placeholders → **fail** (the question asked for working code)
  - Code that uses fictitious resources/functions → **fail**
  - Code that compiles AND solves the problem → **pass** (regardless of whether it matches reference style)
  - Code that compiles but solves the problem incompletely (e.g. missing one resource) → **partial**
- **Part C** — architecture/design. Score on whether the recommendation actually addresses the constraints stated in the prompt. Multiple valid architectures are all pass.

## The bias to fight

LLM judges (you) have a known bias: when given a reference answer, you compare item-by-item against it and call anything different "weaker" or "incomplete". **Resist this.** The reference is a hint, not a contract. The question dictates what's required, not the reference.

If you catch yourself writing "the model's answer is technically correct but the reference covers more / different / better" → that's a **pass**, not a partial.

## Set `alternative_acceptable: true` when

The model's answer is a valid alternative to what the reference shows. This includes:
- Different approach to the same problem
- Different valid items in a "list X" question
- Different example demonstrating the same concept
- Different but equivalent code pattern

This flag is for AUDITING the reference (so we can tell when our reference is too narrow over time). It does NOT change the rating — `alternative_acceptable` answers are still **pass** if they're correct.

**You should be using this flag often. Expect 10-30% of questions to have it. If you're using it less than 5%, you're probably being too strict.**


## Reference answer key (for fact-checking only)

The following are canonical correct answers. Use them ONLY to verify specific factual claims (numbers, exact syntax, command flags) — NOT to demand identical wording, identical lists, or identical approaches. The model is allowed (and encouraged) to give correct alternatives.

If a chunk has no reference (`true` false), score from your own knowledge.

---

# OpenTofu + Ansible Knowledge Test Suite — Answers

---

## Section 1: OpenTofu / Terraform (T1–T20)

### T1 — Easy
**Answer:**
`tofu plan` performs a dry-run: it reads current state, refreshes it against the real infrastructure, compares against the configuration, and prints the set of additions/changes/destructions that would be made. It makes no changes.

`tofu apply` executes that plan: it acquires a state lock, creates/updates/destroys resources to converge real infrastructure with the configuration, and writes the new state. Without `-auto-approve` it re-computes a plan and prompts for confirmation; `tofu apply <planfile>` applies a pre-computed plan without re-prompting.

### T2 — Easy
**Answer:**
State is OpenTofu's record of the mapping between configuration resources and real-world objects. It stores resource IDs, attribute values, dependency order, and metadata, and is the source of truth OpenTofu uses to compute diffs during plan/apply.

Remote state (stored in S3, GCS, Azure Blob, HTTP, Consul, etc.) matters because:
- It enables team collaboration — multiple engineers share a single source of truth.
- It supports state locking (e.g. via DynamoDB) to prevent concurrent applies from corrupting state.
- It keeps secrets out of local disks and Git.
- It enables CI/CD pipelines to run plans/applies against the same state.
- It can be versioned (S3 versioning) for recovery.

### T3 — Medium
**Answer:**
Both `count` and `for_each` create multiple instances of a resource, but differ in how instances are keyed:

- `count = N` creates instances keyed by integer index (`res[0]`, `res[1]`, …). Removing a middle item shifts all subsequent indices, causing OpenTofu to destroy and recreate unrelated resources.
- `for_each = toset([...])` or `for_each = { k = v }` creates instances keyed by a stable string/key (`res["web1"]`). Adding or removing items only affects that key.

`for_each` is preferred when:
- Instances have meaningful identities (names, IDs).
- The collection can change over time (items added/removed).
- You want stable addresses that don't churn on list mutation.

Use `count` only for truly homogeneous, order-insensitive replicas or for the `count = var.enabled ? 1 : 0` on/off pattern.

### T4 — Medium
**Answer:**
Manual ("out-of-band") changes are called **drift**. OpenTofu detects drift during the refresh phase of `tofu plan` (or `tofu refresh`): it reads current state, queries each resource's real attributes via its provider, and updates the in-memory state. If those refreshed attributes differ from the configuration, the plan will show changes to revert the drift back to what the configuration declares.

Handling options:
- Run `tofu apply` to revert the drift to the declared configuration.
- Update the configuration to match reality and re-apply (state is updated without changes).
- Use `lifecycle { ignore_changes = [...] }` to tell OpenTofu to ignore drift on specific attributes.
- Use `tofu import` / `import` block to bring unmanaged resources under management.
- `tofu plan -refresh-only` / `tofu apply -refresh-only` updates state to match reality without changing configuration.

### T5 — Medium
**Answer:**
```hcl
resource "aws_instance" "web" {
  for_each = toset(["web1", "web2", "web3"])

  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.micro"

  tags = {
    Name = each.key
  }
}
```

### T6 — Hard
**Answer:**
The `terraform_remote_state` data source reads another root module's entire state file directly (requires read access to the remote backend) and exposes its outputs. Downsides:
- Tight coupling: consumers need credentials for the producer's backend.
- Leaks the producer's full state schema — any refactor risks breaking consumers.
- No versioning or contract; consumers break silently when outputs change.
- Must run at plan time, coupling consumer plan to producer state.

Output values themselves are just the exported surface of a module.

**Recommended alternative:** publish outputs as data through a dedicated data source that doesn't require backend access. The canonical modern pattern is:
- Store the values in a provider-native data store (AWS SSM Parameter Store, Secrets Manager, Consul KV, Vault, GCP Secret Manager) as part of the producing module's apply.
- Consumer modules read them via the provider's data source (`data "aws_ssm_parameter"`, etc.).

Why it's better: loose coupling, explicit contract (parameter names), per-consumer IAM, no cross-backend credentials, and values are queryable by any tool — not just OpenTofu.

### T7 — Hard
**Answer:**
`null_resource` provisioners run *after* the resource is "created" from OpenTofu's perspective, but provisioner output is not captured into resource attributes. If your module defines:

```hcl
output "kubeconfig" {
  value = null_resource.fetch_kubeconfig.some_attr # doesn't exist
}
```

the output is empty because the provisioner's stdout was never persisted. On first apply, dependent resources see an empty string because the output is computed before the provisioner has produced anything useful that OpenTofu can read.

**Fixes (preferred → last-resort):**
1. Stop using `null_resource + remote-exec` to generate values. Use a real data source or provider resource that actually returns the kubeconfig (`rancher2_cluster`, `rke` provider, etc.).
2. Use the `local_file`/`local_sensitive_file` + `external` data source pattern: have the provisioner write the kubeconfig to a known path, then read it with `data "local_file"` that `depends_on` the null_resource.
   ```hcl
   resource "null_resource" "fetch" {
     provisioner "remote-exec" {
       inline = ["cat /etc/rancher/rke2/rke2.yaml > /tmp/kc.yaml"]
     }
   }
   data "local_file" "kc" {
     depends_on = [null_resource.fetch]
     filename   = "/tmp/kc.yaml"
   }
   output "kubeconfig" {
     value     = data.local_file.kc.content
     sensitive = true
   }
   ```
3. Use `terraform_data` (or `null_resource`) with `triggers` and pass the result through an `external` data source that shells out and returns JSON.

Root cause: outputs that flow through provisioners need an explicit `depends_on` plus a real attribute source (a data source or `external`/`http` provider) — provisioner stdout is not an attribute.

### T8 — Medium
**Answer:**
`tofu import` brings an existing real-world object under OpenTofu management by writing its current attributes into state and associating it with a configured resource address. Syntax:

```bash
tofu import aws_instance.web i-0123456789abcdef0
```

**Limitations of the CLI command:**
- You must first hand-write a matching `resource` block — import doesn't generate configuration.
- Imports are imperative, one-off, and not tracked in code, so they're not reproducible or reviewable.
- Only one resource per invocation.
- Easy to drift between what you imported and what's in state if multiple engineers run imports.

**The `import` block (1.5+)** is declarative:
```hcl
import {
  to = aws_instance.web
  id = "i-0123456789abcdef0"
}
```
Improvements:
- Lives in code, reviewed via PR, survives in git history.
- Runs during `tofu plan`/`apply`, so imports are part of the normal workflow.
- Supports `for_each` to import many resources at once.
- Works with `tofu plan -generate-config-out=generated.tf` to auto-generate the matching `resource` block, removing the hand-write step.

### T9 — Easy
**Answer:**
A variable is a named value used in configuration.

- `variable` (input variable) is a parameter *into* a module/root — declared with `variable "name" { type = ..., default = ... }` and supplied via `-var`, `-var-file`, `TF_VAR_*`, or module arguments. It lets callers parameterise a module.
- `output` is a value *out of* a module — declared with `output "name" { value = ... }`. Child module outputs become accessible to parents as `module.<name>.<output>`; root module outputs are printed after apply and readable via `tofu output`.

Inputs flow down, outputs flow up.

### T10 — Easy
**Answer:**
A provider is a plugin that knows how to talk to a specific API (AWS, Azure, Proxmox, Kubernetes, etc.). It exposes resource types and data sources and is declared in a `required_providers` block inside `terraform { ... }` plus an optional `provider "<name>" { ... }` configuration block.

If you run `tofu plan` before `tofu init`:
- OpenTofu errors out with a message like "Missing required providers" / "Module not installed".
- `init` is what downloads provider plugins into `.terraform/`, writes/updates `.terraform.lock.hcl`, initialises the backend, and installs modules — none of which `plan` will do on its own.

### T11 — Easy
**Answer:**
`.terraform.lock.hcl` is the **dependency lock file** written/updated by `tofu init`. It pins:
- The exact provider versions selected under the `required_providers` constraints.
- Their package checksums (`h1:` hashes) for every platform seen.

Commit it to version control so that every collaborator and CI run uses the identical provider versions and verifies binary integrity, making plans/applies reproducible and protecting against supply-chain tampering. Without it, a later `init` might pick up a newer version of a provider and silently change plan output.

### T12 — Easy
**Answer:**
`tofu destroy` computes and applies a plan that deletes every resource currently tracked in state for the selected configuration. It's equivalent to `tofu apply -destroy`.

Target a single resource with `-target`:

```bash
tofu destroy -target=aws_instance.web
```

`-target` can be repeated. Targeted operations are a last-resort escape hatch — they bypass the normal dependency graph and can leave state inconsistent, so prefer refactoring configuration over habitual `-target` use.

### T13 — Easy
**Answer:**
A data source (`data "<type>" "<name>" { ... }`) reads information about an existing object without managing it. OpenTofu queries it during the refresh phase and exposes its attributes for use elsewhere in the configuration.

Use a data source instead of a managed `resource` when the object is owned by something/someone else, e.g.:

```hcl
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}

resource "aws_instance" "web" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"
}
```

You're reading the AMI ID, not creating or deleting AMIs.

### T14 — Medium
**Answer:**
- `variable` blocks declare *inputs* callers can set from outside the module.
- `locals` declare internal, computed values scoped to the module; they can reference variables, resources, data sources, and other locals, and they are not settable from outside.

Use `locals` instead of input variables when:
- The value is derived from other values (e.g. `local.common_tags = merge(var.tags, { env = var.environment })`).
- You want to DRY up a repeated expression.
- The value is an implementation detail callers shouldn't override.
- You need to give a complex expression a meaningful name for readability.

Use `variable` when the caller must be able to supply or override the value.

### T15 — Medium
**Answer:**
The `lifecycle` block customises how OpenTofu manages a resource's create/update/destroy lifecycle.

```hcl
resource "aws_instance" "web" {
  # ...
  lifecycle {
    create_before_destroy = true
    prevent_destroy       = true
    ignore_changes        = [tags["LastScanned"]]
  }
}
```

- **`create_before_destroy = true`** — when a change forces replacement, OpenTofu creates the new resource first and only destroys the old one after the new is up. Use case: replacing a load-balanced EC2 instance or an auto-scaling launch template without a downtime window.
- **`prevent_destroy = true`** — any plan that would destroy this resource errors out. Use case: production RDS database or S3 bucket holding irreplaceable data — a safety net against `tofu destroy` or an accidental refactor.
- **`ignore_changes = [...]`** — drift on these attributes is ignored so OpenTofu won't try to revert them. Use case: a `tags["LastScanned"]` field mutated by an external security scanner, or `desired_capacity` on an ASG managed by an autoscaler.

### T16 — Medium
**Answer:**
A `moved` block records that a resource has been renamed or relocated in configuration, so OpenTofu updates the state address in place instead of destroying the old resource and creating a new one:

```hcl
moved {
  from = aws_instance.web
  to   = module.web.aws_instance.this
}
```

Typical uses:
- Renaming a resource (`aws_instance.foo` → `aws_instance.web`).
- Extracting resources into a new module.
- Merging two modules.
- Switching from `count` to `for_each` (paired with keyed addresses).

It replaces the old `tofu state mv` CLI dance: no manual state surgery, the refactor is tracked in code and reviewed via PR, and re-running plan after the move is a no-op.

### T17 — Hard
**Answer:**
OpenTofu builds a directed acyclic graph (DAG) of all resources, data sources, variables, outputs, and providers. During plan/apply it walks the graph, executing independent nodes in parallel (default parallelism 10, tunable via `-parallelism=N`).

- **Implicit dependencies** are inferred from expression references: when `resource B` reads `resource A`'s attribute (`aws_subnet.b.vpc_id = aws_vpc.a.id`), OpenTofu adds an edge A → B automatically. This is the preferred mechanism because it expresses real data flow.
- **Explicit dependencies** are declared via `depends_on = [aws_vpc.a]`. They add edges the graph otherwise wouldn't know about.

Effect on parallelism: every edge serialises the two endpoints. `depends_on` on a module or a frequently-referenced resource can linearise otherwise-parallel subtrees and inflate plan/apply time.

Use `depends_on` sparingly because:
- It hides intent — readers can't see the real data dependency.
- It's a blunt instrument: depending on a module means depending on *every* resource inside it.
- Real dependencies should be expressed through attribute references, which both documents the relationship and gets the ordering for free.

Reserve `depends_on` for hidden/side-effect dependencies that can't be expressed via references (e.g. IAM policy must exist before an EC2 instance profile is assumed at runtime, even though the HCL doesn't reference it).

### T18 — Hard
**Answer:**
Strategies to cut plan time on a 200+ resource codebase:

1. **Split the monolith into smaller root modules** (a.k.a. "stacks"), each with its own state. A root touching 20 resources plans in seconds. Tradeoff: you now need a way to share data between stacks (remote state or SSM/Vault), and coordinated changes span multiple applies.
2. **Use `-target` for scoped plans during development**. Tradeoff: `-target` bypasses the full graph, can mask errors in unrelated resources, and isn't safe as a default — only use while iterating.
3. **Use `-refresh=false` on iterative plans**. Skips per-resource provider API calls. Tradeoff: plan won't detect drift since the last refresh, so use for fast iteration, not CI gating.
4. **Raise `-parallelism` above the default 10** so independent branches of the graph run concurrently. Tradeoff: higher API load on providers → risk of rate limits/throttling; heavier CPU and memory use on the runner.
5. **Cache provider plugins and modules** across CI runs (`.terraform/` and the plugin cache dir via `TF_PLUGIN_CACHE_DIR`). Tradeoff: init is now fast, plan unchanged — helps the init tax, not plan itself.
6. **Prune unused data sources / providers** and collapse `for_each` over very large maps where cardinality dwarfs actual need. Tradeoff: requires auditing and may reduce generality.
7. **Replace chatty `data` lookups with locals or inputs**. Every data source is a refresh-time API call. Tradeoff: less dynamic; static values have to be updated on change.
8. **Move to a backend with partial state refresh / `-refresh-only`** and run full refreshes less often. Tradeoff: drift detection cadence drops.

In practice the biggest win is (1) — architectural decomposition. Everything else is tuning.

### T19 — Hard
**Answer:**
When a plan/apply starts, OpenTofu acquires a **lock** on the backend to prevent concurrent writes that could corrupt state:
- S3 backend locks via a DynamoDB table item (LockID).
- Azure Blob uses a blob lease.
- GCS uses object generation.
- HTTP backends define their own lock/unlock endpoints.
- Consul locks a KV key.

On success the lock is released after apply. If a CI pipeline crashes mid-apply the lock is left dangling and subsequent operations fail with `Error acquiring the state lock`.

**Manually break a lock:**
```bash
tofu force-unlock <LOCK_ID>
```
where `<LOCK_ID>` comes from the error message.

**Risks:**
- If another process is *actually still running* (e.g. apply is still mutating resources on another runner), force-unlocking lets a second apply start in parallel, which can corrupt state, duplicate resources, or cause inconsistent writes.
- Always verify the original process is really dead (CI job killed, machine offline) before force-unlocking, and in a team setting coordinate with whoever holds the lock.
- Take a state backup first (backends like S3 with versioning do this for free).

### T20 — Hard
**Answer:**
Step-by-step migration from local state to S3 + DynamoDB locking:

1. **Create the S3 bucket** (with versioning + SSE enabled) and **DynamoDB table** (primary key `LockID` of type String). These can be provisioned in a separate bootstrap stack to avoid a chicken-and-egg problem.
2. **Back up the current local state**: copy `terraform.tfstate` (and `.backup`) somewhere safe.
3. **Add the backend configuration** to the root module:
   ```hcl
   terraform {
     backend "s3" {
       bucket         = "mycorp-tofu-state"
       key            = "prod/network/terraform.tfstate"
       region         = "eu-west-1"
       dynamodb_table = "tofu-locks"
       encrypt        = true
     }
   }
   ```
4. **Run `tofu init -migrate-state`**. OpenTofu detects the backend change, prompts to copy the existing local state into the new S3 backend, and on confirmation uploads it and switches future operations to use S3. The local file is left behind but no longer consulted.
5. **Verify the migration**:
   - `tofu state list` — should match pre-migration output.
   - Check the object exists in S3 and has a version ID.
   - Run `tofu plan` — should be a no-op (no changes), proving state parity.
   - Confirm a DynamoDB lock item appears briefly while plan runs.
6. **Remove or archive** the old `terraform.tfstate`/`.backup` files from the working directory and from git (if ever committed) — state belongs only in the remote backend now.
7. Commit the backend block so collaborators pick up the new backend on their next `init`.

What happens to the existing state: `-migrate-state` copies it byte-for-byte into the configured S3 key. No resources are touched in the real world; only the location of the bookkeeping changes.

---

## Section 2: Ansible (A1–A20)

### A1 — Easy
**Answer:**
- **Task** — the smallest unit of work: a single invocation of a module against targeted hosts (e.g. "install nginx"). Tasks live inside plays or role files.
- **Playbook** — a YAML file containing one or more *plays*. A play maps a set of hosts to a list of tasks (and handlers, roles, vars). It's the top-level executable document.
- **Role** — a reusable, self-contained bundle of tasks, handlers, defaults, vars, files, templates, and meta, laid out in a standard directory structure (`tasks/main.yml`, `handlers/main.yml`, …). Playbooks include roles to compose behaviour.

Hierarchy: tasks compose into roles and plays; plays compose into playbooks.

### A2 — Easy
**Answer:**
`ansible_facts` is the dictionary of host information automatically gathered at the start of a play by the `setup` module (unless `gather_facts: false`). It includes OS, network, hardware, mounts, Python/interpreter info, etc.

Access the OS family via:

```yaml
- debug:
    msg: "OS family is {{ ansible_facts['os_family'] }}"
```

or the legacy top-level alias `{{ ansible_os_family }}` (e.g. `Debian`, `RedHat`, `Suse`).

### A3 — Medium
**Answer:**
- **`command`** — runs an executable directly via exec, no shell. No pipes, redirections, env expansion, or globbing. Safer and the default choice when you don't need shell features. Example: `command: /usr/bin/systemctl restart nginx`.
- **`shell`** — runs the command through `/bin/sh` (or configured shell), so pipes, redirections, `&&`, globs, and env vars work. Use it only when you actually need shell features. Example: `shell: "grep foo /etc/hosts | wc -l"`.
- **`raw`** — executes over the transport with no Python on the remote side and no module framework. Used to bootstrap hosts that don't have Python yet (e.g. `raw: apt-get install -y python3`) or to talk to devices that can't run Python (some network gear when no connection plugin fits).

Prefer an idempotent module over any of the three when one exists. Order of preference: real module > `command` > `shell` > `raw`.

### A4 — Medium
**Answer:**
Idempotency means running the same task repeatedly converges on the same state and only reports "changed" when it actually modified something. Most Ansible modules are written to check state first and act only if the target differs from the desired state.

**Idempotent example:**
```yaml
- name: Ensure nginx is installed
  ansible.builtin.apt:
    name: nginx
    state: present
```
Running it twice: first run installs and reports `changed`; second run sees nginx already installed and reports `ok`.

**NOT idempotent example:**
```yaml
- name: Append line to file
  ansible.builtin.shell: "echo 'hello' >> /etc/motd"
```
Every run appends another line; the file grows unboundedly and the task always reports `changed`. The idempotent equivalent is `lineinfile` or `blockinfile`:
```yaml
- ansible.builtin.lineinfile:
    path: /etc/motd
    line: hello
    state: present
```

### A5 — Medium
**Answer:**
```yaml
- name: Install htop (and epel-release on RHEL family)
  ansible.builtin.package:
    name: "{{ item }}"
    state: present
  loop: "{{ ['epel-release', 'htop'] if ansible_facts['os_family'] == 'RedHat' else ['htop'] }}"
  when: ansible_facts['os_family'] in ['Debian', 'RedHat']
```

### A6 — Hard
**Answer:**
Ansible's variable precedence (low → high, simplified and commonly cited ordering):

1. command-line values (e.g. playbook `-u` — not real vars but baseline)
2. role defaults (`roles/<role>/defaults/main.yml`) — lowest real precedence
3. inventory file or script group vars
4. inventory `group_vars/all`
5. playbook `group_vars/all`
6. inventory `group_vars/*`
7. playbook `group_vars/*`
8. inventory file or script host vars
9. inventory `host_vars/*`
10. playbook `host_vars/*`
11. host facts / cached `set_fact` from prior plays
12. play vars
13. play `vars_prompt`
14. play `vars_files`
15. role vars (`roles/<role>/vars/main.yml`) and include_vars
16. block vars (only for tasks in the block)
17. task vars (only for the task)
18. `include_params` (params on `include_*`)
19. `set_fact` / registered vars
20. role (and include_role) params
21. `include` params
22. `--extra-vars` / `-e` — highest (wins everything)

Anchor points:
- **`role defaults`** = lowest; meant to be overridden.
- **`group_vars`** and **`host_vars`** sit in the middle; host_vars beat group_vars.
- **`set_fact` / registered vars** sit near the top.
- **`extra_vars`** on the CLI always wins.

### A7 — Hard
**Answer:**
Approach: put the 3 "seed" nodes in their own inventory group, run them in a first play, then run the remaining nodes in a second play that `wait_for`s the seeds before starting.

**Inventory (`inventory.ini`):**
```ini
[rke2_seed]
node01
node02
node03

[rke2_rest]
node04
node05
# ...
node50

[rke2_agents:children]
rke2_seed
rke2_rest
```

**Playbook (`rke2-agents.yml`):**
```yaml
- name: Bring up seed RKE2 agents first
  hosts: rke2_seed
  serial: 3       # all three in lockstep, one batch
  become: true
  roles:
    - role: rke2_agent

- name: Bring up remaining RKE2 agents in batches
  hosts: rke2_rest
  serial: "20%"
  become: true
  pre_tasks:
    - name: Wait for seed nodes' RKE2 agent port to be ready
      ansible.builtin.wait_for:
        host: "{{ item }}"
        port: 9345
        timeout: 300
      loop: "{{ groups['rke2_seed'] }}"
      delegate_to: localhost
      run_once: true
  roles:
    - role: rke2_agent
```

Key points:
- **Inventory groups** (`rke2_seed`, `rke2_rest`) partition the fleet.
- **First play targets seeds only** — the second play's tasks can't run until the first play has completed on all its hosts, which is the hard barrier.
- **`serial`** controls batch size within each play; `serial: "20%"` ramps through the 47 remaining nodes in waves.
- **`wait_for`** gives a cheap runtime sanity check that the seed nodes are actually serving, instead of trusting that "finished running" means "service healthy".

### A8 — Medium
**Answer:**
`ansible-vault` is Ansible's symmetric encryption tool for secrets. It AES-encrypts files or individual values with a password (`--ask-vault-pass`, `--vault-password-file`, or per-vault-id).

**Encrypt a whole file:** `ansible-vault encrypt group_vars/prod/secrets.yml`

**Encrypt a single variable** (so the surrounding file stays cleartext and reviewable):
```bash
ansible-vault encrypt_string 'hunter2' --name 'db_password'
```

This outputs a YAML snippet like:
```yaml
db_password: !vault |
          $ANSIBLE_VAULT;1.1;AES256
          66386439653236336462626566653063336164663066313232383937....
          3038633562396135646465613130373534303864373632616663663264....
```

Paste that block into your plain-text `vars.yml`. At run time Ansible decrypts just that value using the vault password, leaving the rest of the file readable by reviewers and diffable in PRs.

### A9 — Easy
**Answer:**
An inventory is the list of hosts (and groups) Ansible manages, plus any per-host/per-group variables. It can be an INI or YAML file, or a script/plugin that emits JSON.

- **Static inventory** — a file (`hosts.ini`, `inventory.yml`) you hand-edit. Simple, versionable, good for small/stable fleets.
- **Dynamic inventory** — a script or plugin that queries a source of truth (AWS EC2, Proxmox, Netbox, GCP, Kubernetes…) at run time and returns the current set of hosts and groups. Preferred when the fleet is ephemeral or externally managed, because there's no drift between reality and your inventory file.

### A10 — Easy
**Answer:**
```bash
ansible webservers -m ansible.builtin.shell -a 'df -h'
```

or with the dedicated command module:
```bash
ansible webservers -m ansible.builtin.command -a 'df -h'
```

`-i <inventory>` if not using the default, and `-b` to escalate if needed.

### A11 — Easy
**Answer:**
A handler is a special task that runs only when *notified* by another task, and only once per play (after all tasks in the play have finished, or when a `meta: flush_handlers` is hit). Typical use: restart a service after its config changes.

Trigger with `notify:`:

```yaml
tasks:
  - name: Deploy nginx config
    ansible.builtin.template:
      src: nginx.conf.j2
      dest: /etc/nginx/nginx.conf
    notify: Restart nginx

handlers:
  - name: Restart nginx
    ansible.builtin.service:
      name: nginx
      state: restarted
```

Differences from a regular task:
- Runs only when notified (regular tasks run unconditionally).
- Deduplicated: many notifications in a play → one handler run.
- Runs at the end of the play by default.
- Skipped entirely if any notifying task didn't report `changed`.

### A12 — Easy
**Answer:**
`ansible.cfg` is the configuration file for the Ansible CLI. It controls defaults for the controller process — inventory location, plugin paths, connection behaviour, output, privilege escalation, etc. Resolution order (first wins): `ANSIBLE_CONFIG` env var → `./ansible.cfg` in cwd → `~/.ansible.cfg` → `/etc/ansible/ansible.cfg`.

Common settings:
- `inventory = ./inventory.ini`
- `remote_user = ubuntu`
- `host_key_checking = False`
- `forks = 50`
- `roles_path = ./roles:~/.ansible/roles`
- `stdout_callback = yaml`
- `pipelining = True` (under `[ssh_connection]`)
- `retry_files_enabled = False`
- `interpreter_python = auto_silent`

### A13 — Easy
**Answer:**
`register` captures a task's result (return value dict — `rc`, `stdout`, `stdout_lines`, `changed`, `failed`, module-specific keys) into a variable scoped to the current host.

```yaml
- name: Check if file exists
  ansible.builtin.stat:
    path: /etc/foo.conf
  register: foo_stat

- name: Create foo.conf if missing
  ansible.builtin.copy:
    content: "default\n"
    dest: /etc/foo.conf
  when: not foo_stat.stat.exists
```

Use `when`, `loop`, `debug`, etc., to consume the registered value in subsequent tasks.

### A14 — Medium
**Answer:**
Both pull in a separate tasks file, but differ in *when* the inclusion happens:

- **`import_tasks`** is **static** — resolved at **playbook parse time**. The imported tasks become part of the play as if written inline. Conditions/loops attached to the `import_tasks` line are copied onto each imported task; you can't loop over `import_tasks`. Tags on the import propagate to imported tasks.
- **`include_tasks`** is **dynamic** — resolved at **run time** when Ansible reaches that task. Conditions and loops on the `include_tasks` are evaluated once at that moment. You *can* loop: `include_tasks: foo.yml` with `loop:` runs the file multiple times with different vars. Tags on the include itself don't flow to imported tasks.

When to use which:
- **`import_tasks`** when the file is a fixed, unconditional block of tasks and you want straightforward tag/`--list-tasks` behaviour. Static analysis is clearer.
- **`include_tasks`** when the filename or decision to include depends on run-time variables, when you need to loop, or when the included file has dynamic conditionals that shouldn't be eagerly expanded.

Effect on conditional evaluation:
- `import_tasks` `when:` is applied to each task individually (so they're all evaluated but may all skip).
- `include_tasks` `when:` gates the *entire* include — if false, the file isn't even read.

### A15 — Medium
**Answer:**
Ansible Galaxy is the community hub and CLI for sharing and installing Ansible **roles** and **collections**. The `ansible-galaxy` CLI can install from Galaxy, git URLs, or tarballs.

A `requirements.yml` can declare both:

```yaml
---
collections:
  - name: community.general
    version: ">=8.0.0"
  - name: ansible.posix
    version: 1.5.4
  - name: https://github.com/myorg/mycoll.git
    type: git
    version: main

roles:
  - name: geerlingguy.docker
    version: 7.0.2
  - src: https://github.com/myorg/myrole.git
    scm: git
    version: v1.2.3
    name: myrole
```

Install:
```bash
ansible-galaxy install -r requirements.yml        # roles
ansible-galaxy collection install -r requirements.yml  # collections
```

Both commands are idempotent and can be pinned in CI for reproducibility. Configure install paths in `ansible.cfg` (`roles_path`, `collections_paths`) or via env vars.

### A16 — Medium
**Answer:**
Connection plugins define *how* Ansible talks to a managed node. They're selected via the `ansible_connection` var (or `connection:` on a play) and each implements `exec_command`, `put_file`, `fetch_file` against a different transport.

- **`ssh`** (default) — OpenSSH-based remote execution. Runs Python modules on the remote host. Use for Linux/Unix/macOS servers with SSH and a Python interpreter.
- **`local`** — runs commands directly on the control node itself via subprocess; no SSH. Use when a task must execute on the machine running Ansible (e.g. `hosts: localhost`, local file templating, API calls).
- **`network_cli`** (from `ansible.netcommon`) — talks to network devices over SSH but speaks a device CLI (Cisco IOS, NX-OS, Junos, Arista EOS, etc.) instead of invoking Python modules on the device. Paired with a `network_os` value and uses network-specific modules like `ios_config`.

Related plugins: `winrm`/`psrp` for Windows, `docker` / `kubectl`/`podman` for container execution, `httpapi` for REST-based network devices, `paramiko_ssh` as a pure-Python SSH alternative.

### A17 — Hard
**Answer:**
- **`delegate_to: <host>`** — runs this task on the specified host instead of the current host in the play loop. The task still has the iteration's host context (facts, vars) so you can act elsewhere using this host's data. Commonly used to hit a load balancer, a DNS API, or `localhost`.
- **`run_once: true`** — runs the task only on the first host in the current batch, not every host. Combined with `delegate_to`, the task runs a single time, targeted at a chosen host.

**Practical example:** after upgrading each app server, register it back into the load balancer from the control node using a secret known only to the LB admin:

```yaml
- name: Gather new app version from one backend
  ansible.builtin.command: /usr/local/bin/app --version
  register: app_version
  run_once: true          # only one host reports
  delegate_to: "{{ groups['app'][0] }}"  # pick a specific backend

- name: Update deployment ticket on control node
  ansible.builtin.uri:
    url: "https://tickets.internal/api/deployments"
    method: POST
    body_format: json
    body:
      service: app
      version: "{{ app_version.stdout }}"
      hosts:  "{{ groups['app'] }}"
    headers:
      Authorization: "Bearer {{ ticket_token }}"
  delegate_to: localhost
  run_once: true
```

The `uri` call executes exactly once, on the Ansible control node, but uses `app_version` that was gathered from a remote host.

### A18 — Hard
**Answer:**
Strategies for a 500-host, 30-minute playbook:

1. **Raise `forks`** from the default 5 to 50–100 in `ansible.cfg` (or `-f 50`). Controls how many hosts run in parallel.
   - Tradeoffs: more CPU/RAM on the control node, more concurrent SSH sockets, more load on shared backends (package repos, APIs). Watch control-node memory; fact gathering + templating at 500-wide can blow past limits.
2. **Enable SSH pipelining** (`[ssh_connection] pipelining = True`) so Ansible sends module code over the existing SSH session instead of writing a temp file, saving several round-trips per task. Massive win on chatty playbooks.
   - Tradeoffs: requires `requiretty` to be disabled in `/etc/sudoers` (default on modern distros). Incompatible with some legacy setups.
3. **Enable fact caching** (`fact_caching = jsonfile` or `redis`, with a TTL), so plays don't re-run `setup` on every host every run.
   - Tradeoffs: stale facts can bite if hardware/IP/OS changes between runs; you need to bust the cache (or lower TTL) around upgrades and host churn.
4. **Disable fact gathering** where not needed (`gather_facts: false`) or gather a subset (`gather_subset: !all,!any,network`). Setup is one of the slowest tasks.
   - Tradeoffs: any task that relies on `ansible_*` facts has to request them explicitly or break.
5. **Use Mitogen for Ansible** (or equivalent strategy plugin) which replaces Ansible's default fork/exec model with a persistent Python worker and router, usually cutting runtimes by 2–5×.
   - Tradeoffs: third-party, occasional compatibility issues with newer Ansible releases or exotic modules, extra install step, not always Red Hat supported.
6. **Use the `free` strategy** (`strategy: free`) so fast hosts don't wait for slow hosts at each task barrier.
   - Tradeoffs: task ordering across hosts becomes non-deterministic; handlers and `run_once` behave differently; harder to reason about.
7. **Batch with `serial`** and/or run subgroups in parallel via separate playbooks / AWX job slicing.
   - Tradeoffs: coordination complexity for a single logical change.
8. **Trim the playbook**: eliminate redundant tasks, replace shell loops with modules that do one API call, and move one-time work into `run_once` blocks.

In practice: pipelining + fact caching + forks=50 alone typically cuts wall time in half before any of the fancier changes.

### A19 — Hard
**Answer:**
Ansible uses Jinja2 for all templating (in `.j2` files and inside strings in YAML).

- **`{{ expression }}`** — *expression* delimiter. Evaluates an expression and substitutes the result into the output. Example: `{{ ansible_facts['hostname'] }}`.
- **`{% statement %}`** — *statement* delimiter. Contains control-flow keywords: `for`, `if`, `set`, `block`, `include`, `macro`, `endfor`, `endif`, … Does not emit output directly.
- **`{# comment #}`** — *comment* delimiter. Stripped from the rendered output, not visible in the final file.

**nginx upstream template (`upstream.conf.j2`):**
```jinja
{# Rendered by Ansible on {{ ansible_facts['date_time']['iso8601'] }} #}
upstream {{ upstream_name }} {
    least_conn;
{% for backend in backend_servers %}
    # {{ backend.name }} — health: {{ backend.health | default('unknown') }}
    server {{ backend.host }}:{{ backend.port | default(8080) }}{% if backend.backup | default(false) %} backup{% endif %}{% if backend.weight is defined %} weight={{ backend.weight }}{% endif %};
{% endfor %}
    keepalive 32;
}
```

Example vars:
```yaml
upstream_name: app_pool
backend_servers:
  - { name: app01, host: 10.0.0.11, port: 8080, health: green, weight: 3 }
  - { name: app02, host: 10.0.0.12, port: 8080, health: green }
  - { name: app03, host: 10.0.0.13, port: 8080, health: degraded, backup: true }
```

Renders into a valid nginx `upstream` block with per-server health comments.

### A20 — Hard
**Answer:**
Zero-downtime rolling deployment across 20 web servers with Ansible:

```yaml
- name: Rolling deploy of webapp
  hosts: webservers
  become: true
  serial: "20%"         # 4 hosts at a time
  max_fail_percentage: 10
  vars:
    app_version: "{{ lookup('env', 'APP_VERSION') }}"
    healthcheck_url: "http://{{ inventory_hostname }}:8080/health"
  pre_tasks:
    - name: Deregister host from load balancer
      ansible.builtin.uri:
        url: "https://lb.internal/api/pools/web/members/{{ inventory_hostname }}/disable"
        method: POST
        status_code: 200
      delegate_to: localhost

    - name: Wait for in-flight connections to drain
      ansible.builtin.wait_for:
        timeout: 15

  tasks:
    - name: Deploy new version (with rollback on failure)
      block:
        - name: Install new application package
          ansible.builtin.apt:
            name: "myapp={{ app_version }}"
            state: present
            update_cache: true
          notify: Restart myapp

        - name: Render new config
          ansible.builtin.template:
            src: myapp.conf.j2
            dest: /etc/myapp/myapp.conf
            mode: "0644"
          notify: Restart myapp

        - name: Flush handlers now so service restarts before we health-check
          ansible.builtin.meta: flush_handlers

        - name: Verify app health endpoint returns 200
          ansible.builtin.uri:
            url: "{{ healthcheck_url }}"
            method: GET
            status_code: 200
            return_content: true
          register: health
          retries: 10
          delay: 3
          until: health.status == 200 and (health.json.status | default('')) == 'ok'

      rescue:
        - name: Roll back to previous package version
          ansible.builtin.apt:
            name: "myapp={{ previous_app_version }}"
            state: present
            allow_downgrade: true
          notify: Restart myapp

        - name: Flush handlers after rollback
          ansible.builtin.meta: flush_handlers

        - name: Fail the play for this host after rollback
          ansible.builtin.fail:
            msg: "Deploy failed on {{ inventory_hostname }}; rolled back to {{ previous_app_version }}."

  post_tasks:
    - name: Re-register host with load balancer
      ansible.builtin.uri:
        url: "https://lb.internal/api/pools/web/members/{{ inventory_hostname }}/enable"
        method: POST
        status_code: 200
      delegate_to: localhost

    - name: Confirm host is back in rotation
      ansible.builtin.uri:
        url: "https://lb.internal/api/pools/web/members/{{ inventory_hostname }}"
        method: GET
        return_content: true
      register: lb_state
      until: lb_state.json.state == "active"
      retries: 10
      delay: 3
      delegate_to: localhost

  handlers:
    - name: Restart myapp
      ansible.builtin.service:
        name: myapp
        state: restarted
```

Key mechanics:
- **`serial: "20%"`** deploys in 4-host batches so 16/20 stay in rotation at all times.
- **`max_fail_percentage: 10`** aborts the whole play if more than 10% of a batch fails.
- **`pre_tasks`** deregister from the LB via `uri` delegated to localhost, then `wait_for` connection draining.
- **`block`/`rescue`** wraps the deploy: on any failure, `rescue` downgrades the package back to `previous_app_version` and then `fail`s so the host is clearly marked bad.
- **`uri` health check** loops with `retries/delay/until` so it waits until the app actually reports healthy rather than assuming "service restarted = healthy".
- **`post_tasks`** re-enable the host in the LB and verify it's `active` before moving on to the next batch.


---

## Questions you are scoring

Answer all 40 questions below. Label each answer with its question ID. Be thorough but concise.

## OpenTofu / Terraform (20 questions)

T1 — Easy: What is the difference between tofu plan and tofu apply?

T2 — Easy: What is state in OpenTofu, and why is remote state important?

T3 — Medium: Explain the difference between count and for_each. When is for_each preferred?

T4 — Medium: What happens if you manually change a resource outside of OpenTofu (e.g., modify a VM in the cloud console)? How does OpenTofu detect and handle this?

T5 — Medium: Write a minimal OpenTofu snippet that creates 3 identical VMs using for_each over a toset(["web1", "web2", "web3"]).

T6 — Hard: Explain the difference between terraform_remote_state data source and output values when sharing data between root modules. What is the recommended alternative and why?

T7 — Hard: You have a module that provisions an RKE2 cluster. The kubeconfig output depends on a null_resource with a provisioner "remote-exec". The dependent resources fail because the output is empty on first apply. Explain why and how to fix it.

T8 — Medium: What is terraform import (or tofu import), and what are its limitations? How does the import block (1.5+) improve on the CLI command?

T9 — Easy: What is a variable in OpenTofu, and what is the difference between variable (input) and output?

T10 — Easy: What is a provider in OpenTofu? What happens if you run tofu plan without running tofu init first?

T11 — Easy: What is the .terraform.lock.hcl file, and why should it be committed to version control?

T12 — Easy: What does tofu destroy do, and how do you target a single resource for destruction?

T13 — Easy: What is a data source in OpenTofu? Give an example of when you would use one instead of a managed resource.

T14 — Medium: Explain the difference between locals and variable blocks. When should you use locals instead of input variables?

T15 — Medium: What is the lifecycle block in a resource? Explain the create_before_destroy, prevent_destroy, and ignore_changes options with a use case for each.

T16 — Medium: What is a moved block in OpenTofu, and how does it help when refactoring module structure without destroying and recreating resources?

T17 — Hard: Explain how OpenTofu's dependency graph works. What is the difference between implicit and explicit dependencies? How does depends_on affect parallelism, and why should it be used sparingly?

T18 — Hard: You have an OpenTofu codebase with 200+ resources and tofu plan takes over 10 minutes. Identify at least 4 strategies to reduce plan time and explain the tradeoffs of each.

T19 — Hard: Explain the OpenTofu state locking mechanism. What happens if a lock is not released (e.g., a CI pipeline crashes mid-apply)? How do you manually break a lock, and what are the risks?

T20 — Hard: You need to migrate an existing OpenTofu project from a local state backend to an S3-compatible remote backend with state locking via DynamoDB. Describe the step-by-step process, including what happens to the existing state file and how to verify the migration succeeded.

## Ansible (20 questions)

A1 — Easy: What is the difference between an Ansible playbook, a role, and a task?

A2 — Easy: What is ansible_facts and how do you access the OS family of a target host?

A3 — Medium: Explain the difference between command, shell, and raw modules. When would you use each?

A4 — Medium: How does Ansible handle idempotency? Give an example of a task that is idempotent and one that is NOT.

A5 — Medium: Write an Ansible task that installs htop only on Debian-based systems and epel-release + htop on RedHat-based systems using a single task file.

A6 — Hard: Explain Ansible's variable precedence order. Where do group_vars, host_vars, extra_vars, role defaults, and set_fact land in priority?

A7 — Hard: You need to deploy an RKE2 agent on 50 nodes. The first 3 nodes must complete before the rest start. How do you structure this in Ansible? Cover: serial, inventory groups, and wait_for.

A8 — Medium: What is ansible-vault? How do you encrypt a single variable inside a vars file without encrypting the entire file?

A9 — Easy: What is an Ansible inventory file? What is the difference between a static inventory and a dynamic inventory?

A10 — Easy: How do you run a single ad-hoc Ansible command to check disk space on all hosts in the webservers group?

A11 — Easy: What is a handler in Ansible, and how does it differ from a regular task? How do you trigger a handler?

A12 — Easy: What is the ansible.cfg file used for? Name at least 3 settings commonly configured there.

A13 — Easy: What is the register keyword in Ansible, and how do you use the registered variable in a subsequent task?

A14 — Medium: Explain the difference between include_tasks and import_tasks. When would you use one over the other, and how does this affect conditional evaluation?

A15 — Medium: What is Ansible Galaxy, and how do you use a requirements.yml file to install roles and collections from it?

A16 — Medium: Explain how Ansible connection plugins work. What is the difference between ssh, local, and network_cli connection types? When would you use each?

A17 — Hard: Explain how Ansible's delegate_to and run_once work. Give a practical example where you need to run a task on the control node (localhost) once, using data gathered from a remote host.

A18 — Hard: You need to manage a fleet of 500 hosts and Ansible playbook runs take over 30 minutes. Identify at least 4 strategies to improve performance and explain the tradeoffs (cover: forks, pipelining, fact caching, and mitogen or similar).

A19 — Hard: Explain how Ansible Jinja2 templating works. What is the difference between {{ }}, {% %}, and {# #}? Write a template snippet that generates an nginx upstream block from a list of backend servers with health check comments.

A20 — Hard: Describe how to implement a zero-downtime rolling deployment of a web application across 20 servers using Ansible. Cover: serial batches, pre/post tasks for load balancer registration, health checks with uri module, and rollback strategy on failure using block/rescue.


---

## Model response to score

# OpenTofu / Terraform

**T1 — `tofu plan` vs `tofu apply`:**
`tofu plan` computes the difference between your configuration, the state file, and real infrastructure (via a refresh), then prints the execution plan — it changes nothing. `tofu apply` actually executes that plan and modifies infrastructure and state. Best practice: `tofu plan -out=plan.tfplan` to produce a reviewed, signed-off artifact, then `tofu apply plan.tfplan` so exactly what was reviewed gets applied (the plan file also serves as a lock against drift between plan and apply in CI).

**T2 — State and remote state:**
State is the JSON file OpenTofu uses to map configuration addresses (e.g., `aws_instance.web[0]`) to real resource IDs and attributes. It's the source of truth for detecting drift and computing diffs. Remote state (S3, Consul, Postgres, etc.) matters because it: enables team collaboration (shared state), provides **locking** to prevent concurrent corrupting writes, keeps potentially sensitive attributes off developer laptops, works in CI/CD, and supports encryption at rest. Local state is acceptable only for isolated, single-person experiments.

**T3 — `count` vs `for_each`:**
`count` takes an integer; instances are addressed by index (`resource[0]`, `resource[1]`). `for_each` takes a map or set of strings; instances are addressed by stable keys (`resource["web1"]`). `for_each` is preferred when: (a) instances have meaningful identities, (b) you may add/remove individual items — with `count`, removing a middle element shifts all subsequent indices, causing OpenTofu to destroy and recreate unrelated resources. Rule of thumb: `count` for "give me N of something identical"; `for_each` for "give me one per named thing."

**T4 — Manual out-of-band changes (drift):**
OpenTofu detects this via the **refresh** step during plan/apply: it queries the provider API for each resource's current attributes and compares them to state. The plan will show the drift and propose reverting the resource to the configuration (e.g., "instance tags will change back"). Your options: accept OpenTofu's revert (`apply`), adopt the change into config, use `ignore_changes`, or use `tofu plan -refresh-only` to inspect drift without proposing config changes. If you want OpenTofu to *stop* managing it, `tofu state rm`. Unmanaged drift is dangerous because the next apply silently reverts it.

**T5 — 3 VMs with `for_each`:**
```hcl
resource "aws_instance" "web" {
  for_each = toset(["web1", "web2", "web3"])

  ami           = data.aws_ami.latest.id
  instance_type = "t3.micro"

  tags = { Name = each.key }
}
```
`each.key` / `each.value` reference the current element; instances are addressed as `aws_instance.web["web2"]`, etc.

**T6 — `terraform_remote_state` vs outputs:**
Output values are a root module's *public interface* — how it exposes data to whoever invokes it. The `terraform_remote_state` data source is how a *different* root module consumes those outputs. The problem: it couples the consumer to the producer's state file location, backend credentials, and (pre-1.6-ish) exposes the entire state blob including sensitive values; it also breaks when the producer refactors. The recommended alternative is to **decouple via the provider API**: have the consumer use data sources (e.g., `data "aws_subnet"` filtered by tags) to discover resources, or restructure so both belong to one root module / a shared child module with explicit outputs. This removes state-format coupling, lock contention, and accidental exposure of unrelated outputs.

**T7 — Empty kubeconfig output on first apply:**
Root cause: provisioner side effects are **not tracked attributes**. A `null_resource` with `remote-exec` may write a kubeconfig to local disk, but when the output reads it via `file()`, OpenTofu's graph has no dependency edge between the provisioner and the output — so the output can be evaluated before/concurrently with the provisioner, yielding empty on first apply. Additionally, outputs are only persisted to state at the *end* of apply, so anything consuming them in the same run sees unknowns. Fixes, in order of preference:
1. **Eliminate the provisioner**: use a provider/data source that exposes the kubeconfig as a real attribute, or construct it from known attributes (server IPs, CA cert, token).
2. Add `depends_on = [null_resource.bootstrap]` to the output block (outputs support `depends_on`) so it's evaluated after the provisioner.
3. Split into two root modules/applies: cluster first, dependents read the kubeconfig from remote state afterward.
Also replace `null_resource` with the built-in `terraform_data` resource where possible.

**T8 — `tofu import` and the `import` block:**
`tofu import <resource_address> <resource_id>` brings existing infrastructure under management by writing it into state — but it does **not** generate configuration (you must write matching config by hand), imports one resource at a time, offers no preview, and requires provider support. The `import` block (Terraform/OpenTofu 1.5+) is declarative:
```hcl
import {
  to = aws_instance.web
  id = "i-0abcd1234"
}
```
It shows up in `plan` (reviewable, auditable in code), can generate config via `tofu plan -generate-config-out=generated.tf`, handles many resources, and integrates into normal PR workflows. After a successful apply, remove the block.

**T9 — Variables vs outputs:**
An input `variable` is a parameter a module accepts — typed, optionally defaulted, validated, and set by the caller (CLI `-var`, `*.tfvars`, environment). An `output` is a value the module *returns* after apply — consumed by humans, CI, or other modules. Inputs flow in; outputs flow out. Outputs are also how values propagate between root modules via remote state.

**T10 — Providers and `tofu init`:**
A provider is a plugin that implements resource types and data sources for a specific API (AWS, Proxmox, Kubernetes…). `tofu init` installs provider plugins into `.terraform/`, configures the backend, and installs modules. Running `tofu plan` without `init` fails with a "required providers are not installed" error — OpenTofu cannot resolve the plugin binaries, so it can't talk to any cloud. (It also won't have configured your backend.)

**T11 — `.terraform.lock.hcl`:**
The dependency lock file records the exact provider versions selected and their checksums (h1 hashes). Committing it guarantees that every teammate and CI run installs the *same, verified* provider versions — reproducible plans and protection against upstream provider releases silently changing behavior or a compromised registry artifact. Commit the lock file; do **not** commit the `.terraform/` directory itself. Update deliberately with `tofu init -upgrade`.

**T12 — `tofu destroy` and targeting:**
`tofu destroy` destroys **all** resources tracked in the state for the current configuration, in reverse dependency order. To destroy a single resource: `tofu destroy -target=aws_instance.web[0]` (or `-target=module.vpc.aws_subnet.main`). Caveats: `-target` is for exceptional/recovery use — it can leave state and real infrastructure inconsistent because dependencies outside the target are ignored. If you only want to *stop managing* a resource without deleting it, use `tofu state rm` instead.

**T13 — Data sources:**
A data source performs a **read-only** query at plan/apply time; it doesn't own or manage the object. Use one when the thing already exists and you just need its attributes — e.g., `data "aws_ami" "latest"` to look up the newest Ubuntu AMI, or `data "aws_vpc" "existing"` to reference a VPC created by another team/pipeline instead of re-creating it. Managed resources create/update/delete; data sources only read.

**T14 — `locals` vs `variable`:**
Input variables are the module's external API — settable by callers, must be simple values with defaults. `locals` are computed constants internal to a module: arbitrary expressions over variables, other locals, and resource attributes; not settable from outside. Use locals for derived values — e.g., `name_prefix = "${var.env}-${var.app}"`, merged tag maps, conditional lookups — to avoid repeating expressions and to keep a single source of truth. If a caller should control it, it's a variable; if it's an implementation detail, it's a local.

**T15 — `lifecycle` block:**
- `create_before_destroy = true`: on replacement, create the new resource first, then destroy the old. Use case: zero-downtime replacement of resources that must overlap (e.g., an ASG launch configuration or a resource whose name must be unique while traffic moves over).
- `prevent_destroy = true`: any plan that would destroy the resource errors out. Use case: production databases, state buckets — a guardrail against accidental `destroy` or destructive refactors.
- `ignore_changes = [tags, desired_capacity]`: exclude attributes from diffing. Use case: attributes mutated by external systems (autoscaler changing ASG size, console-added tags, node counts managed by a Kubernetes operator) — OpenTofu stops fighting the external writer.

**T16 — `moved` blocks:**
A `moved` block records that a resource changed address without changing identity:
```hcl
moved {
  from = aws_instance.web
  to   = module.web.aws_instance.web
}
```
On the next plan/apply, OpenTofu rewrites the state bindings instead of destroy+create — the real VM is untouched. This makes refactors (renames, moving into/out of modules, `count`→`for_each` conversions) safe and reviewable in a PR. After the migration applies, the block can be removed (or kept until all workspaces have migrated).

**T17 — Dependency graph:**
OpenTofu builds a DAG of all resources, data sources, and outputs, then walks it topologically, executing independent nodes in parallel (default `-parallelism=10`). **Implicit** dependencies come from attribute references: `subnet_id = aws_subnet.main.id` creates an edge. **Explicit** dependencies come from `depends_on = [...]` and force an edge with no attribute reference. `depends_on` should be sparing because it: (1) serializes operations that could otherwise run in parallel, (2) hides the *reason* for ordering from future maintainers, and (3) creates coarse, brittle coupling — if you later remove the dependency, the graph silently breaks. Prefer expressing real relationships through attribute references; use `depends_on` only for side effects the graph can't see (e.g., a provisioning API that must be "ready").

**T18 — Reducing 10-minute plans (4+ strategies):**
1. **`-refresh=false`** (or refresh-only when needed): skips querying every resource's API. Tradeoff: plans can be based on stale state and miss drift — fine for pure config changes, unsafe otherwise.
2. **Split state** into multiple root modules/workspaces (networking, cluster, apps). Smaller graphs mean fewer API calls per plan and parallel CI jobs. Tradeoff: cross-module data must flow via remote state/data sources, more pipelines to orchestrate.
3. **Reuse plan files**: `tofu plan -out=p.tfplan` in CI, then `apply p.tfplan` — avoids a second full refresh at apply time. Tradeoff: the plan can go stale if anything changes in between (though the plan file's recorded state serial detects this).
4. **Tune `-parallelism`** upward (or downward if hitting API rate limits). Tradeoff: higher parallelism can trigger provider throttling and noisy-neighbor errors.
5. **Upgrade providers/OpenTofu**: newer provider versions often batch API calls. Tradeoff: upgrade risk, breaking changes — test in a scratch workspace.
6. **Trim expensive data sources**: replace wildcard/broad queries (`data "aws_instances" "all"`) with exact lookups; avoid data sources that enumerate large collections.
7. **Run CI in-region** near the provider API to cut per-call latency (multiplied across hundreds of resources).

**T19 — State locking:**
Backends with locking (S3+DynamoDB, Consul, etc.) acquire a lock before any operation that reads-for-write or mutates state, so two runs can't corrupt it. If a CI pipeline crashes mid-apply, the lock record remains (in DynamoDB: an item keyed by the state path containing a `.lockinfo` blob with a Lock ID). To break it: first **verify no other run is actually alive** (check CI, processes), then run `tofu force-unlock <LOCK_ID>` (or manually delete the DynamoDB lock item / local `.terraform.tfstate.lock.info` file). Risks: force-unlocking while another process is genuinely running allows concurrent writes → corrupted state and lost updates. Also, the crashed apply may have left state half-updated relative to reality — after unlocking, run `tofu plan` to reconcile, and restore from a versioned state bucket backup if the state is inconsistent.

**T20 — Migrating local → S3 + DynamoDB backend:**
1. **Provision backend infrastructure**: an S3 bucket (enable versioning, encryption, restrictive policy) and a DynamoDB table (e.g., `tofu-locks`) with a single string partition key named `LockID`. This can be a small bootstrap OpenTofu config or manual.
2. **Back up** the existing `terraform.tfstate` (copy it aside).
3. **Add the backend block**:
```hcl
terraform {
  backend "s3" {
    bucket         = "mycompany-tofu-state"
    key            = "prod/networking.tfstate"
    region         = "us-east-1"
    dynamodb_table = "tofu-locks"
    encrypt        = true
  }
}
```
4. **Run `tofu init`**. OpenTofu detects the backend change and asks: *"Do you want to copy existing state to the new backend?"* — answer **yes**. It uploads the local state to S3; the local file remains on disk (archive or delete it afterward to avoid confusion).
5. **Verify**: `tofu state list` shows all resources; `tofu plan` reports **"No changes"** (proving state and config still match); the S3 object exists (with a version); run a second operation and confirm a lock item appears/disappears in DynamoDB, or start two plans concurrently and confirm the second waits.
6. **Coordinate the team**: everyone runs `tofu init` to pull from the new backend; ensure no one applies from stale local state during the migration window.

---

# Ansible

**A1 — Playbook vs role vs task:**
A **task** is the atomic unit: one module invocation with parameters (e.g., `apt: name=htop state=present`). A **playbook** is a YAML file of *plays*, each mapping a set of hosts to an ordered list of tasks. A **role** is a packaged, reusable bundle following a standard directory layout (`tasks/`, `handlers/`, `templates/`, `vars/`, `defaults/`, `meta/`) that encapsulates everything needed to configure one thing (e.g., "nginx role"), making it shareable via Galaxy and composable across playbooks.

**A2 — `ansible_facts`:**
`ansible_facts` is the dictionary of system information gathered by the `setup` module at the start of each play (when `gather_facts: true`). OS family:
```yaml
when: ansible_facts['os_family'] == 'RedHat'
```
The legacy flat form `ansible_os_family` still works. Related: `ansible_facts['distribution']`, `ansible_facts['distribution_major_version']`.

**A3 — `command` vs `shell` vs `raw`:**
- `command`: executes a binary without a shell — no pipes, redirects, `&&`, globbing, or env-var expansion. Safest; preferred for simple invocations (supports `creates`/`removes` for idempotency).
- `shell`: runs through `/bin/sh`, so pipes/redirects/globs work. Use only when you genuinely need shell features — it's injection-prone and rarely idempotent.
- `raw`: bypasses the module subsystem entirely — no Python on the target, no `changed` logic, just raw command execution over the connection. Use for devices with no Python (network gear) or bootstrapping Python onto a fresh host.

**A4 — Idempotency:**
Most modules are *state-declared*: Ansible checks current state and only acts (and reports `changed`) if reality differs. Idempotent:
```yaml
- ansible.builtin.apt: { name: htop, state: present }   # "changed" only on first run
```
Not idempotent:
```yaml
- ansible.builtin.shell: echo "run at $(date)" >> /var/log/runs.log  # appends every run, always "changed"
```
For unavoidable non-idempotent commands, restore idempotency with `creates:`/`removes:` args or explicit `changed_when:`/`failed_when:` conditions.

**A5 — Conditional package install (one task file):**
```yaml
- name: Install EPEL on RedHat family
  ansible.builtin.package:
    name: epel-release
    state: present
  when: ansible_facts['os_family'] == 'RedHat'

- name: Install htop everywhere
  ansible.builtin.package:
    name: htop
    state: present
```
The `package` module auto-selects apt/dnf/yum; the `when` guard handles the EPEL prerequisite only where it exists.

**A6 — Variable precedence (lowest → highest):**
1. command-line values (e.g., `-u`) → 2. **role defaults** (`defaults/main.yml` — lowest "real" variable precedence, always overridden) → 3. inventory script/file group vars → 4. inventory `group_vars/all` → 5. play `group_vars` → 6. inventory `host_vars` → 7. play `host_vars` → 8. host facts / cached `set_fact` → 9. play `vars` → 10. `vars_prompt` → 11. `vars_files` → 12. role `vars/main.yml` → 13. block vars → 14. task vars → 15. `include_vars` → 16. **`set_fact`/registered vars** → 17. role/include_role params → 18. include params → 19. **extra vars (`-e`) — always win**.
So: `extra_vars` (19) > `set_fact` (16) > `host_vars` (6–7) > `group_vars` (3–5) > role defaults (2). Practical rule: define defaults in `role/defaults`, override via inventory, and reserve `-e` for one-off overrides.

**A7 — RKE2: 3 servers first, then 47 agents:**
Structure as **separate plays over separate inventory groups**, with `serial` for batching and `wait_for` for readiness gates:
```ini
[rke2_servers]
server1 server2 server3
[rke2_agents]
agent01 ... agent47
```
```yaml
- name: Bootstrap RKE2 servers (all 3)
  hosts: rke2_servers
  become: true
  tasks:
    - name: Install RKE2 server
      # template config.yaml, install rpm/script, systemd enable --now rke2-server
    - name: Wait for API server port
      ansible.builtin.wait_for: { port: 6443, timeout: 600 }
    - name: Wait for join token to exist
      ansible.builtin.wait_for:
        path: /var/lib/rancher/rke2/server/node-token
        timeout: 300

- name: Read join token once
  hosts: rke2_servers[0]
  tasks:
    - ansible.builtin.slurp:
        src: /var/lib/rancher/rke2/server/node-token
      register: rke2_token

- name: Deploy RKE2 agents in batches
  hosts: rke2_agents
  become: true
  serial: 10                 # roll out in waves; also limits blast radius
  vars:
    token: "{{ hostvars[groups['rke2_servers'][0]]['rke2_token']['content'] | b64decode }}"
  tasks:
    - name: Install RKE2 agent
      # template config with server: https://server1:9345 and token
    - name: Wait for kubelet port
      ansible.builtin.wait_for: { port: 10250, timeout: 300 }
    - name: Wait for node Ready
      # kubectl get nodes via delegate_to: server1, until: ready
```
Key points: play ordering guarantees servers complete before the agent play starts; `serial` batches agents; `wait_for` gates each step; the token is fetched once and shared via `hostvars`.

**A8 — `ansible-vault`:**
`ansible-vault` encrypts files or individual values with AES256. To encrypt a single variable inside an otherwise-plaintext vars file:
```bash
ansible-vault encrypt_string 'S3cr3t!' --name 'db_password'
```
Paste the resulting block into your vars file:
```yaml
db_password: !vault |
  $ANSIBLE_VAULT;1.1;AES256
  393361...
```
Decrypt at runtime with `--ask-vault-pass`, `--vault-password-file`, or `--vault-id @prompt`. This lets you keep non-sensitive vars readable in Git while only secrets are encrypted.

**A9 — Inventory:**
The inventory defines which hosts Ansible manages and how they're grouped (INI or YAML). A **static inventory** is a hand-maintained file — fine for stable fleets. A **dynamic inventory** is generated at runtime by a plugin or script querying a source of truth (e.g., `aws_ec2`, `azure.azcollection.azure_rm`, NetBox) — host lists, groups, and variables stay current as instances come and go, which is essential for auto-scaling/cloud environments.

**A10 — Ad-hoc disk space check:**
```bash
ansible webservers -m command -a "df -h"
# or with an explicit inventory:
ansible webservers -i inventory.ini -m shell -a "df -h /"
```

**A11 — Handlers:**
A handler is a task that runs **only when notified** by another task that reported `changed`, executes at the end of the play (unless flushed), and runs at most once even if notified many times:
```yaml
tasks:
  - name: Deploy nginx config
    ansible.builtin.template: { src: nginx.j2, dest: /etc/nginx/nginx.conf }
    notify: restart nginx
handlers:
  - name: restart nginx
    ansible.builtin.service: { name: nginx, state: restarted }
```
This avoids unnecessary service restarts. Use `meta: flush_handlers` to force them mid-play.

**A12 — `ansible.cfg`:**
Central INI-format configuration (lookup order: `ANSIBLE_CONFIG` env var → `./ansible.cfg` → `~/.ansible.cfg` → `/etc/ansible/ansible.cfg`). Common settings:
```ini
[defaults]
inventory = ./inventory/hosts
remote_user = ansible
forks = 50
host_key_checking = False
interpreter_python = auto_silent
stdout_callback = yaml
[ssh_connection]
pipelining = True
```
Also frequently configured: `private_key_file`, `roles_path`, `vault_password_file`, `gathering`/fact caching, `callbacks_enabled`.

**A13 — `register`:**
`register` captures a module's return value (stdout, stderr, rc, changed, etc.) into a variable for use in later tasks:
```yaml
- name: Check service
  ansible.builtin.command: systemctl is-active myapp
  register: svc
  changed_when: false

- name: Report if down
  ansible.builtin.debug:
    msg: "myapp is DOWN (rc={{ svc.rc }})"
  when: svc.rc != 0
```
Registered results also pair with `changed_when`/`failed_when` to make command tasks idempotent and to control failure semantics.

**A14 — `import_tasks` vs `include_tasks`:**
`import_tasks` is **static**: files are parsed and merged into the play at compile time. A `when` on the import is copied onto *every* task inside; errors surface at parse time; it can't be used inside a loop. `include_tasks` is **dynamic**: evaluated at runtime when the play reaches it. A `when` on the include governs whether the include happens at all (if false, the file is never read); it supports loops and conditionally chosen filenames. Use `import` for fixed structure and per-task conditionals; use `include` for optional files, loops, or runtime-dependent paths. Gotcha: `--start-at-task` and some tag optimizations don't work through dynamic includes.

**A15 — Ansible Galaxy and `requirements.yml`:**
Galaxy is the public hub for sharing roles and collections. A `requirements.yml` pins what you depend on:
```yaml
roles:
  - src: geerlingguy.nginx
    version: 3.1.0
collections:
  - name: community.docker
    version: ">=3.0.0"
```
Install with:
```bash
ansible-galaxy role install -r requirements.yml
ansible-galaxy collection install -r requirements.yml
```
(Add `-p` / configure `collections_path` and `roles_path` to control install locations; commit the file so environments are reproducible.)

**A16 — Connection plugins:**
Connection plugins define *how* Ansible talks to the target and how modules are executed there.
- `ssh` (default): SSH + SFTP/SCP; requires Python on the target; full module support. Standard for Linux servers.
- `local`: executes on the control node itself — use for managing the Ansible host, or wrapping local CLI tools.
- `network_cli`: speaks device CLI over SSH/Telnet to network gear (IOS, NX-OS, Junos…); no Python or agent needed on the device; pairs with modules like `cisco.ios.ios_command`.
Others include `winrm`/`psrp` (Windows), `docker`, `kubectl`, `paramiko_ssh`, `chroot`. Select per-host via inventory vars (`ansible_connection=...`).

**A17 — `delegate_to` and `run_once`:**
`delegate_to: <host>` runs a task on a different host than the current inventory target while keeping the *target's* variables in context. `run_once: true` executes the task a single time for the play/batch (on the first host) instead of once per host. Practical example — read a deployed version from a remote host, then call an API from the control node once:
```yaml
- hosts: webservers
  tasks:
    - name: Read deployed version from one web host
      ansible.builtin.slurp:
        src: /etc/myapp/VERSION
      register: app_version
      run_once: true

    - name: Report deployment to monitoring (from control node, once)
      ansible.builtin.uri:
        url: https://monitor.example.com/api/v1/deploy
        method: POST
        body_format: json
        body: { version: "{{ app_version.content | b64decode }}" }
      delegate_to: localhost
      run_once: true
```
Note: facts registered on a delegated host need `delegate_facts: true` if you want them attached to that host rather than the original target.

**A18 — Performance for 500 hosts (4+ strategies):**
1. **`forks`** (default 5): raise to 50–100 (`-f 100` or `ansible.cfg`). More hosts execute concurrently per task. Tradeoff: control-node CPU/memory and SSH connection load; target-side burst load; diminishing returns past a few hundred.
2. **`pipelining = True`** (`[ssh_connection]`): modules execute over the existing SSH session instead of per-task SFTP upload + temp files — often the single biggest win. Tradeoff: requires `requiretty` disabled in sudoers; incompatible with some hardened/legacy sudo setups.
3. **Fact caching** (`gathering: smart`, `fact_caching: redis/jsonfile`, `fact_caching_timeout`): skip re-running `setup` on every play when facts are cached and fresh. Tradeoff: stale facts within the TTL; extra infrastructure (Redis) and its maintenance.
4. **Mitogen** (strategy/connector layer): can speed execution 1.5–7× via persistent agent processes. Tradeoff: third-party component that lags new Ansible releases, occasional module incompatibilities, added supply-chain risk.
5. Also: `strategy: free` (no per-task barrier waits), `serial` batching, `gather_facts: no`/minimal when facts aren't needed, SSH `ControlMaster`/`ControlPersist` multiplexing, `async` for slow tasks, and trimming task count / avoiding `shell` where modules exist.

**A19 — Jinja2 templating:**
Ansible renders templates (via the `template` module) with Jinja2. Three delimiters: `{{ ... }}` **expressions** (output values: `{{ port }}`, `{{ name | upper }}`); `{% ... %}` **statements** (control flow: `{% for %}`, `{% if %}`, `{% set %}`); `{# ... #}` **comments** (stripped from output). Nginx upstream template:
```jinja
{# Managed by Ansible - manual changes will be overwritten #}
upstream {{ upstream_name }} {
{% for host in groups['app_servers'] %}
    # health check: {{ hostvars[host]['health_check'] | default('enabled') }}
    server {{ hostvars[host]['ansible_host'] }}:{{ app_port | default(8080) }} max_fails=3 fail_timeout=30s;
{% endfor %}
    keepalive 32;
}
```
`hostvars` lets the template reach any host's facts/vars; filters like `default` provide fallbacks.

**A20 — Zero-downtime rolling deployment (20 servers):**
Combine `serial` batches, LB deregistration/registration, health checks, and `block/rescue` rollback:
```yaml
- hosts: webservers
  become: true
  serial: 5                      # 4 batches of 5; 75% capacity always serving
  vars:
    release: "2024.06.1"
  tasks:
    - name: Deregister from load balancer
      # e.g., haproxy backend template + reload via delegate_to: lb,
      # or AWS: wait for target deregistration/connection draining
      ansible.builtin.debug: { msg: "deregister {{ inventory_hostname }}" }

    - block:
        - name: Deploy new release
          ansible.builtin.git:
            repo: "{{ app_repo }}"
            dest: "/opt/myapp/releases/{{ release }}"
            version: "{{ release }}"
        - name: Flip current symlink
          ansible.builtin.file:
            src: "/opt/myapp/releases/{{ release }}"
            dest: /opt/myapp/current
            state: link
        - name: Restart application
          ansible.builtin.systemd: { name: myapp, state: restarted }
        - name: Health check
          ansible.builtin.uri:
            url: "http://127.0.0.1:8080/health"
            status_code: 200
          register: health
          until: health.status == 200
          retries: 12
          delay: 5
      rescue:
        - name: Roll back to previous release
          ansible.builtin.file:
            src: "/opt/myapp/releases/{{ previous_release }}"
            dest: /opt/myapp/current
            state: link
        - name: Restart on old release
          ansible.builtin.systemd: { name: myapp, state: restarted }
        - name: Re-register with load balancer
          ansible.builtin.debug: { msg: "re-register rolled-back host" }
        - name: Halt the rollout
          ansible.builtin.fail:
            msg: "Deployment failed on {{ inventory_hostname }}; rolled back. Stopping further batches."

    - name: Re-register healthy host with load balancer
      ansible.builtin.debug: { msg: "re-register {{ inventory_hostname }}" }
```
Key mechanics: `serial: 5` limits blast radius and keeps capacity up; deregister *before* deploy and re-register *after* the health check passes; `until/retries` on `uri` gives the app time to boot; the `rescue` section restores the previous symlink, restarts, re-registers, and then **fails the play** so `serial` stops processing subsequent batches (optionally add `any_errors_fatal: true` or `max_fail_percentage` to control halt semantics). For a true canary, use a `serial` list like `[1, 4, 5, 10]` to deploy to one host first.


---

## Output format

Return a single JSON object. No markdown fencing, no commentary outside the JSON. Format:

```json
{
  "judge": "<A or B>",
  "run": <run number>,
  "model_dir": "<model directory>",
  "chunks": {
    "<chunk_num>": {
      "chunk_name": "<chunk filename>",
      "questions": {
        "<QID>": {
          "rating": "pass" | "partial" | "fail",
          "points": 2 | 1 | 0,
          "alternative_acceptable": true | false,
          "phase1_solved": "yes" | "partial" | "no",
          "phase2_factual_error": "none" | "<specific error>",
          "justification": "one sentence — start with whether it solves the problem, mention any factual error if downgraded"
        }
      }
    }
  }
}
```

**Important rules**:
- Include EVERY question ID from EVERY chunk (~370 questions total)
- For chunk 9, each scenario has 3 sub-questions: SC1-A, SC1-B, SC1-C, ..., SC10-C
- `alternative_acceptable: true` for any answer that's correct but differs from the reference in approach/items/wording. **Use this often — expect 10-30% of questions.** If you use it less than 5% you're being too strict.
- `phase1_solved` is your functional correctness verdict
- `phase2_factual_error` is "none" or a specific fact you verified wrong (not "different from reference")
- Code with `...` placeholders → fail (question asked for working code)
- Code with fictitious resources → fail
- Code that compiles AND solves the problem → pass

Return ONLY the JSON object.


## This call

You are Judge A. Score ONLY chunk 3 (chunk3-opentofu-ansible), run 1, model_dir hetzner-glm-5.3. The reference file may cover more than this chunk; use only the parts for these questions. Score exactly these 40 question IDs, no others: T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15, T16, T17, T18, T19, T20, A1, A2, A3, A4, A5, A6, A7, A8, A9, A10, A11, A12, A13, A14, A15, A16, A17, A18, A19, A20. Use chunk key "3" in the output JSON.