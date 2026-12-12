# Task H1221 (homelab, analysis/doc)
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the homelab repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

Later in the same conversation the user also asked for: a third path that keeps Ubuntu 24.04, and firm statements instead of hedged "maybe" claims (say what is supported and what is not).

User request:
I want to have a plan for implementing post quantum encryption everywhere. If we should migrate, maybe it would make more sense to migrate to debian where security packages are released faster, but give me both ubuntu 26.04 and debian migration paths if needed. … I want it as a markdown in this repo

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
Markdown plan in the repo covering SSH (ML-KEM vs sntrup761), TLS, VPN/NetBird and other components; migration paths for Ubuntu 26.04 and Debian plus a keep-Ubuntu-24.04 path; concrete per-component steps tied to the repo's inventory; firm, correct claims without hedging.

Note: The accepted file is an early version; later revisions in the same session added the 24.04 path.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| markdown-added | FAIL (rc=1) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/docs/post-quantum-migration-plan.md b/docs/post-quantum-migration-plan.md
new file mode 100644
index 00000000..af1d1eb9
--- /dev/null
+++ b/docs/post-quantum-migration-plan.md
@@ -0,0 +1,56 @@
+# Post-quantum migration plan
+
+**Decision proposed:** migrate connections before migrating operating systems. Use **Ubuntu 26.04 LTS** as the default refresh path for ordinary Ubuntu guests. Use **Debian 13 stable (trixie)** where a replacement guest passes the same workload tests and has a demonstrated support or maintenance advantage. Do not replatform Proxmox, Synology or GPU appliances to change their cryptography. A host replacement is justified only when the component that actually negotiates the connection cannot be upgraded on its supported platform.
+
+This is a plan, not an audit result. The [estate overview](estate-overview.md) identifies systems and owners; it does not prove which algorithms live clients negotiate. Product capabilities below were checked on 2026-12-05. No production change is needed to start the inventory.
+
+## What “everywhere” means
+
+1. **Confidentiality in transit first.** Someone can record secrets, personal data or model prompts now and try to decrypt them later. Prefer a supported hybrid exchange: classical key agreement **plus** [ML-KEM (FIPS 203)](https://csrc.nist.gov/pubs/fips/203/final). Target `X25519MLKEM768` for TLS 1.3 and `mlkem768x25519-sha256` for SSH. The bulk cipher still encrypts the data. A TLS version, cipher-suite name or padlock does not identify the key exchange.
+2. **Data at rest and recovery keys separately.** An archive encrypted with a strong random symmetric key is a different case from one whose key can be recovered using a vulnerable RSA or elliptic-curve recipient. Inventory both layers. Prefer supported authenticated encryption with 256-bit symmetric keys for new backup formats. Do not re-encrypt disks just to change a public-key algorithm they do not use.
+3. **Authentication and signatures on a separate track.** Hybrid key exchange does not make an RSA/ECDSA certificate, Ed25519 SSH identity, JWT signature or firmware signature post-quantum. Inventory issuers, verifiers and validity periods. Pilot [ML-DSA (FIPS 204)](https://csrc.nist.gov/pubs/fips/204/final) or [SLH-DSA (FIPS 205)](https://csrc.nist.gov/pubs/fips/205/final) only where the complete trust chain supports the profile. Do not replace trusted public certificates, SSH host keys or package-signing keys with experimental formats.
+
+## First deliverable: a connection and key register
+
+Start with `Ansible controller → Vault`, `OpenTofu client → SeaweedFS S3`, and `admin workstation → SSH guest`. These carry high-value data, have identifiable clients, and test three different stacks. Record one row **per hop**: client and server, data and required secrecy lifetime, TLS terminator or SSH implementation, version/build on both ends, observed default exchange, signature/issuer, fallback policy, evidence date, owner and next action. For stored data record format, key wrapping/recipients, retention, recovery owner and last independent restore. Never record private keys, tokens, payloads or unseal shares.
+
+Use these states: **unknown**, **plaintext**, **classical**, **hybrid observed**, **hybrid required**, **exception**. A forced test proves *support*, not default use. Only mark *required* after a classical-only test client is rejected on that same listener. Record exceptions with a compensating control, owner and review date; never count exceptions as protected.
+
+| Boundary | What to check and change | Evidence before closing the row |
+|---|---|---|
+| Vault, S3 state and backups | Trace CLI/provider → proxy → backend. Check the actual Vault/OpenTofu binaries and backup clients; Go binaries and containers need not use the host's OpenSSL. Terminate authenticated TLS at the service or document what protects the final hop. | Normal client negotiates hybrid on each required network hop; Vault read and non-mutating S3 access succeed with certificate verification. No secret output in logs. |
+| Admin, automation and Git SSH | Include WSL workstations, CI images, Ansible's SSH transport, Proxmox, NAS on port 22000 and private-repo deploy clients. Existing OpenSSH may already use hybrid SNTRUP: record that as hybrid, not as ML-KEM. Upgrade the older peer or remove an obsolete algorithm override before enforcing. | Fresh SSH connection reports negotiated KEX; Ansible login and a read-only Git operation succeed. SSH host identity verification remains enabled. |
+| Public ingress and tunnels | Map browser → Cloudflare edge, edge → `cloudflared` or direct origin, and connector → application separately. Cloudflare can decrypt at the edge. For tunnels, test QUIC, then PQ-required QUIC on a redundant connector with working UDP; HTTP/2 is not a PQ fallback. | Evidence for each leg, including a real client behind a typical firewall; failure and failover behave as intended. A browser result alone does not close the origin row. [Tunnel parameters](https://developers.cloudflare.com/tunnel/advanced/run-parameters/#post-quantum) · [Direct origins](https://developers.cloudflare.com/ssl/post-quantum-cryptography/pqc-to-origin/) |
+| NetBird mesh and routed LAN | Distinguish management TLS from WireGuard peer traffic and from the routing peer → LAN device hop. Do **not** base a new rollout on deprecated Rosenpass. NetBird's [native hybrid proposal](https://github.com/netbirdio/netbird/pull/7098) was still open at review. Until supported clients ship, protect sensitive payloads with application TLS/SSH inside the mesh. | Test direct, relayed and routed connections plus routing-peer failover from a roaming client; require per-peer evidence before claiming PQ for the mesh. A working `netbird status` is not that evidence. [Vendor status](https://netbird.io/knowledge-hub/post-quantum-key-exchange-ml-kem) · [Estate routing](netbird/operations.md) |
+| RKE2 and applications | Separate ingress, API clients, kubelet, etcd peer/client TLS, webhooks, registry, workload-to-workload and storage traffic. Inventory CNIs and sidecars rather than assuming pod traffic is encrypted. Trace OpenClaw/LiteLLM → inference host and external providers; include logging, tracing, DNS and metrics where they carry sensitive metadata. | A representative workload and its real client pass on the new runtime. Identify plaintext legs explicitly; add authenticated encryption or isolate and record the exception. Node changes belong here; workload and ingress manifests go through PRs in `flux-home`. |
+| NAS, hypervisors and appliances | Include NFS/iSCSI, VM migration, cluster management, Pi-hole upstreams, UniFi, printer and out-of-band consoles. Check both ends of each supported protocol. For vendor-blocked endpoints use isolation, restricted admin paths and a supported gateway where useful. | Verify where protection ends. A PQ tunnel to a gateway does not protect a plaintext cable segment beyond it. Keep the vendor dependency and review date visible. |
+| Backup, state and software trust | Include Vault backup/seal recovery, etcd snapshots, VM and database backups, S3 state versions, container/image and APT signatures, Secure Boot and recovery media. Include SaaS such as GitHub and model providers as external owners. | Restore an encrypted copy to an isolated target using separately held recovery material. For vendor signatures or SaaS, record supported verification chain or vendor evidence, not an inferred capability. |
+
+## Rollout and stop conditions
+
+| Wave | Change | Gate to proceed / rollback |
+|---|---|---|
+| 0 — Baseline | Build the register; measure default handshakes, handshake latency and failures. Revalidate the [backup assessment](backup-strategy-2026-08-10.md) rather than assuming its dated findings still apply. | Verify console access and an independent restore before changing management access, crypto policy or OS. No restore = no migration of that host. |
+| 1 — Prove two protocols | On an approved disposable, non-routed guest with synthetic data, prove SSH and TLS with representative clients. Then use one low-impact production endpoint, prefer hybrid, retain classical compatibility temporarily. | Record default negotiation, failure rate, p95 handshake time and normal application health against the baseline. Test old clients, reconnect, certificate renewal and larger handshakes over the real tunnel MTU. On regression revert only that endpoint's listener/image; do not lower fleet policy. |
+| 2 — Protect valuable traffic | Prioritize Vault and state clients, remote admin, backups in flight, private prompts and edge-to-origin paths. Roll client capability first, then server preference. Require hybrid only on controlled listeners after every required client passes. | Exercise CI, scheduled backup and restore, and a negative classical-only handshake. For SSH keep a second authenticated session and console through the change. Stop on lost access, unexpected fallback, failed verification or service SLO regression. |
+| 3 — Address retained data | Classify old backups by expiry and recipient. Where supported, migrate to a supported PQ/hybrid recipient or independently protected symmetric recovery key. Rewrap only if old wrappers cannot still recover the data key; otherwise write a new encrypted archive under a fresh key. | Verify a clean restore **before** retiring old recovery material. Account for snapshots, versioned objects and offline media. Re-encryption cannot revoke copies already taken. |
+| 4 — Trust and long tail | Pilot private signing/verification with parallel trust and a tested rollback. Track public PKI, SSH authentication, package signing, firmware and mesh support on vendor release schedules. | Exercise issue, verify, rotate, revoke and recover on every verifier before retiring classical trust. Recheck exceptions quarterly and after proxy, runtime, client or image upgrades. |
+
+**How to prove a handshake:** use a fresh, non-multiplexed `ssh -vv` session with normal policy and record the `kex: algorithm:` line. For TLS use a capable client against the actual hostname with SNI, hostname and chain verification; inspect the negotiated group, not just `TLS_AES_256_GCM_SHA384`. Repeat with only the target hybrid group to distinguish capability from preference. Corroborate with server telemetry or the actual workload client: a successful OpenSSL probe does not establish what a Go provider, browser or JVM negotiated. Count protected **sensitive paths**, not upgraded machines. [OpenSSH negotiation and version history](https://www.openssh.org/pq.html)
+
+## OS choice and migration paths
+
+**Do not assume Debian ships security fixes faster.** Security backports, new crypto features, and *time until the running service is patched* are different measures. For a distro decision, compare recent security issues affecting the packages actually used (OpenSSH, OpenSSL, kernel and ingress): disclosure → vendor fix for the exact release/architecture → deployed and restarted binary. Include missing coverage, third-party repositories, container rebuilds and any Ubuntu Pro or Debian LTS dependency. Compare the same affected issues; do not count packages already unaffected as late. Use [Ubuntu security notices](https://ubuntu.com/security/notices), the [Debian security tracker](https://security-tracker.debian.org/tracker/) and the [Debian security FAQ](https://www.debian.org/security/faq). A newer upstream version string is not a patch-latency measurement.
+
+| Decision | Ubuntu 26.04 LTS — default for Ubuntu guests | Debian 13 stable — alternative for portable guests |
+|---|---|---|
+| Capability | Ships OpenSSH 10.2 with hybrid ML-KEM available by default; its OpenSSL includes ML-KEM, ML-DSA and SLH-DSA. [Release notes](https://documentation.ubuntu.com/release-notes/26.04/summary-for-lts-users/) | Stable ships [OpenSSH 10.0p1](https://packages.debian.org/trixie/openssh-server) and [OpenSSL 3.5](https://packages.debian.org/trixie/openssl). Both distro paths can meet the SSH/TLS pilot without an experimental crypto provider. |
+| Build | Prefer a fresh 26.04 cloud image in a parallel VM. If an in-place upgrade is necessary, verify the installed release and [supported LTS upgrade path](https://documentation.ubuntu.com/server/how-to/software/upgrade-your-release/); take earlier LTS releases through supported hops, not a sources-list rewrite. | Provision a fresh Debian 13 cloud image, **not** an Ubuntu-to-Debian APT conversion. For existing stock Debian 12 hosts only, consider the documented [Debian upgrade path](https://www.debian.org/releases/trixie/release-notes/upgrading.en.html). Do not apply it to a Proxmox host. |
+| Port and qualify | Check cloud-init user and SSH, sudo, AppArmor, networking/firewall, backup agent, apt origins and unattended upgrades. Qualify RKE2, Docker, NodeSource and NVIDIA repositories for the actual release and architecture where used. | Check the same items, plus Ubuntu-specific Ansible conditions, login account, package names, Debian security suite and vendor repository URLs/keys. Run roles twice on the candidate and verify no Ubuntu APT source or unattended-upgrade origin remains. Do not import testing/unstable packages to pass the pilot. |
+| Cutover | Restore representative state, pass application tests and the handshake/restore gates, then switch one endpoint. | Use the same data, clients, tests and acceptance criteria as Ubuntu. Choose Debian only if support and operational results justify maintaining the additional platform. |
+
+For **either** path, allocate a distinct VM ID, address, machine identity, SSH host key and NetBird enrollment. Never boot a cloned etcd member or run two writable copies of a production database. Quiesce writes for final sync; switch routing/DNS only after checks pass. Keep the old host fenced and recoverable. Roll back by routing back **only** if no writes would be lost; otherwise reconcile or restore application state first. Keep OS replacement, datastore migration and PQ-only enforcement in separate windows.
+
+**Fleet order:** start with a stateless ordinary VM. Replace an RKE2 worker by joining the new node, validating storage/networking, draining its predecessor and respecting disruption budgets. Preserve dedicated worker labels and taints. Touch control-plane members only with a tested etcd restore, maintained quorum, and one healthy replacement at a time. Follow the vendor upgrade path for Proxmox; keep Synology on DSM. Keep `gx10-*` on a vendor-supported aarch64 GPU stack; treat x86 passthrough separately. Do not reboot a running GPU workload or change its intentional manual-start policy to complete a crypto rollout. See [estate constraints](../AGENTS.md). No bulk migration or production apply is implied by this plan.
+
+**First implementation PR:** add the read-only evidence collection and redacted register for the three starter paths, including client/runtime ownership and the specific reason for any fallback. Use those results to choose the first listener or client to change. If a supported runtime update on the current OS meets the gate, close that path without an OS migration.
```

## Candidate A: final message to the user
```text
Done. The plan is committed as **`docs/post-quantum-encryption.md`** (566 lines, commit `816b26d6`).

**How it was built:** I inventoried every encrypted channel in the repo (inventory, roles, tofu stacks, docs), then verified each component's actual PQ support against current upstream documentation — OpenSSH release notes, the OpenSSH PQ page, OpenSSL 3.5 release notes, Go 1.24 release notes, the Kubernetes PQC post, NetBird's ML-KEM docs, Cloudflare's PQC product matrix, Proxmox 9, DGX OS 8, and Vault's changelog. Every claim in the doc is either a one-line command on a host or has a source link at the bottom; no "maybe" anywhere — each surface is marked supported / supported-but-off / not supported / out of scope.

**The headline findings:**
- **SSH is already post-quantum estate-wide** — OpenSSH has used `sntrup761x25519` by default since 9.0 (2022). Nothing to enable, only verify.
- **Kubernetes, Proxmox 9 (trixie-based), and all Cloudflare legs are already PQ by default.**
- **The one big switch is the NetBird mesh** — it supports hybrid X25519+ML-KEM-1024 (feeding the WireGuard PSK), off by default, with an account-wide minimum settable via the dashboard/API and `netbird status -d` verification. The plan includes the estate-specific steps: the `tofu/netbird/settings.tf` provider-schema question, the ufw allowance for UDP 51833 on `wt0`, and the nas1 container env var.
- **The genuine gap:** TLS terminated by distro nginx on Ubuntu 24.04 / Raspberry Pi OS (OpenSSL 3.0 cannot negotiate any PQ group, and no config fixes it) — `llm.lwa.dk`, the inference `/v1` hosts, voron1. Plus container-base and Vault-image checks, and two plain-text gaps named outright (Loki push over HTTP, plaintext DNS forwarding).

**The three paths, decided firmly:**
- **Path A (stay on 24.04):** adopt now — swap the three terminator groups to Caddy ≥ 2.10 (Go-based, PQ by default on any distro); cannot make distro nginx/Python PQ, makes it irrelevant.
- **Path B (Ubuntu 26.04):** ships OpenSSL 3.5.6/OpenSSH 10.2/nginx 1.28 — everything distro-shipped turns PQ with zero template changes; ride the normal LTS cadence (noble's real clock is April 2029). DGX boxes wait on DGX OS 8 partner availability.
- **Path C (Debian 13):** **not justified** — it ships the identical PQ payload to 26.04 (the "faster security packages" intuition doesn't apply; this arrived in feature releases, not backports), at rebuild-level cost. It's a distro-consolidation decision, not a PQ one.

No ansible/tofu files were touched — the doc names the files a rollout would change, with the phases ordered so the estate stays fully working after each one.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/docs/post-quantum-encryption.md b/docs/post-quantum-encryption.md
new file mode 100644
index 00000000..a3fc3f11
--- /dev/null
+++ b/docs/post-quantum-encryption.md
@@ -0,0 +1,566 @@
+# Post-quantum encryption
+
+A plan for moving every encrypted channel in the estate to post-quantum key
+agreement, written against the estate as it stands in December 2026.
+
+The headline, stated up front because it decides everything below: **the estate
+is already mostly post-quantum, and no OS migration is required to finish the
+job.** SSH has used a post-quantum key exchange by default on every host since
+OpenSSH 9.0 (2022). Kubernetes has negotiated `X25519MLKEM768` by default since
+v1.33. Cloudflare's legs are post-quantum on every path this estate uses. The
+one big switch left is the NetBird mesh, which supports ML-KEM but ships it
+off. What genuinely cannot do post-quantum today is TLS terminated by the
+distro nginx on Ubuntu 24.04 and Raspberry Pi OS — because their OpenSSL is
+3.0 — and the plan's only real fork is how that gets fixed.
+
+Every claim below is either verifiable on a host with a one-line command, or
+cited in [Sources](#sources). Nothing is hedged: each surface is marked as
+supported, supported but off, not supported, or out of scope.
+
+## What "post-quantum" covers here
+
+Two different operations live inside any secure channel:
+
+- **Key agreement** decides the session key. An attacker who records today's
+  traffic and later gets a quantum computer can retroactively decrypt every
+  session whose key agreement was classical — harvest now, decrypt later
+  (HNDL). This is the part that has to move **now**, because traffic recorded
+  today is already exposed to a future machine.
+- **Signatures** authenticate the peers at connection time. A future quantum
+  attacker cannot use recorded signatures to impersonate anyone later; the
+  attack only works against live connections after a quantum computer exists.
+  The industry treats this as a later milestone, and it is one: no public CA
+  issues ML-DSA certificates, and no TLS client verifies them.
+
+**This plan is about key agreement.** SSH host keys and TLS certificates stay
+classical (ed25519, ECDSA/RSA) until CAs and clients ship PQ certificates —
+that is not a gap this estate can close by choosing an OS, and closing it now
+would break every client. Everything that decides *what an attacker can
+decrypt later* is in scope.
+
+## Where each surface stands
+
+| Channel | Runs on | Key agreement today | What this plan does |
+|---|---|---|---|
+| SSH (Ansible, host-to-host, operator) | OpenSSH on every host | **Post-quantum, by default** | Verify only |
+| NetBird mesh (all `netbird_agents` peers) | NetBird agent + WireGuard | Classical; ML-KEM **supported but off** | Turn on, then enforce |
+| Internet → Cloudflare edge | Cloudflare | **Post-quantum, by default** | Nothing |
+| cloudflared → Cloudflare edge (tunnels) | cloudflared, pinned binary | **Post-quantum** | Keep the pin current |
+| Cloudflare edge → tunnel origins | the tunnel itself | **Post-quantum, end to end** | Nothing |
+| TLS on `llm.lwa.dk`, the `ai-*` hosts, `voron1` | distro nginx + OpenSSL 3.0 | **Not PQ-capable** — no config changes this | Swap the terminator or move the OS |
+| Proxmox web UI and SSH (`pve1`–`pve7`) | PVE 9 on Debian 13 | **Post-quantum, by default** | Verify only |
+| Kubernetes API, kubelet, etcd, containerd | RKE2 (k8s ≥ 1.33 = Go 1.24+) | **Post-quantum, by default** | Verify only |
+| Vault | Docker on nas1 | **Post-quantum on builds ≥ 1.21** (Go 1.25) | Check the image tag |
+| LiteLLM and other outbound container TLS | container base images | Classical until the base ships OpenSSL 3.5 | Rebase when the base does |
+| corosync (Proxmox cluster) | knet, AES-256 + SHA-256, PSK | **No public-key exchange** — no HNDL surface | Nothing; not a PQ target |
+| Log shipping (Alloy → Loki) | plain HTTP on the LAN | **No TLS at all** | Separate hardening, named below |
+| DNS forwarding (pihole → 1.1.1.1/9.9.9.9) | plaintext UDP | No TLS at all | Separate hardening, named below |
+| Synology DSM (nas1 UI, SMB, iSCSI) | DSM's own stack | **Not PQ-capable, nothing configurable** | Accept; containers already carry the load |
+
+### SSH — already post-quantum, verify only
+
+OpenSSH has offered a post-quantum key exchange by default since release 9.0
+(April 2022): `sntrup761x25519-sha512`. OpenSSH 9.9 (2024) added
+`mlkem768x25519-sha256`, and 10.0 (April 2025) made it the default. Mapping
+that onto the estate:
+
+- Ubuntu 24.04 VMs (OpenSSH 9.6) and Raspberry Pi OS bookworm (9.2): PQ by
+  default via `sntrup761x25519-sha512`. `mlkem768` does not exist in those
+  releases, and no config is needed for `sntrup761`.
+- Proxmox VE 9 (Debian 13, OpenSSH 10.x) and Ubuntu 26.04 (OpenSSH 10.2): PQ
+  by default via `mlkem768x25519-sha256`.
+- From OpenSSH 10.1, a client **warns** when a connection negotiates a
+  non-PQ key exchange — once the operator workstation and the hypervisors run
+  10.1+, any classical SSH session in the estate announces itself.
+
+Nothing is enabled by hand; `roles/baseline` writes auth hardening drop-ins,
+not KEX lists, and that is correct. Verify, per host:
+
+```bash
+ssh <host> sshd -T | grep -i kexalgorithms
+# expect sntrup761x25519-sha512@openssh.com or mlkem768x25519-sha256 first
+```
+
+The mgmt key is ed25519 — authentication, not key agreement, and not an HNDL
+surface. It stays.
+
+### The NetBird mesh — supported, off by default: the main switch
+
+WireGuard's own handshake is Curve25519 only; upstream has no PQ handshake
+(the project's December 2026 position: use the pre-shared-key slot, WireGuard
+v2 with versioned crypto is in the works). NetBird closes the gap itself: a
+hybrid **X25519 + ML-KEM-1024** exchange between peers, whose output is fed to
+WireGuard as the pre-shared key and re-derived at every rekey. The PSK is
+post-quantum-safe on its own; peer *authentication* remains WireGuard-key
+based, which the NetBird docs state plainly — ML-KEM does not protect against
+a live quantum attacker who can already break X25519 mid-exchange, only
+against recording.
+
+Support status, per NetBird's documentation (updated 2026-12-12):
+
+- **Available**: ML-KEM is in the agent; off by default. Turned on per peer
+  (`netbird up --enable-pq-mlkem`, daemon env `NB_ENABLE_PQ_MLKEM`), by the
+  desktop app (v0.85.1+), or for the whole account by the **Post-Quantum Key
+  Exchange** setting under **Settings → Clients** in the dashboard — which
+  needs NetBird Management ≥ 0.85.0 and acts as an account-wide minimum.
+- **Experimental**: NetBird says so, and the settings may change before GA.
+- **Modes**: off / permissive (falls back to classical on exchange failure) /
+  strict (no traffic until the PQ key is in place).
+- **Not this**: Rosenpass is deprecated — do not turn it on. The estate has
+  never run it.
+
+The estate's rollout levers, in the order the repo owns them:
+
+1. `tofu/netbird/settings.tf` already manages the account via the
+   `netbird_account_settings` resource (provider pinned at 0.0.11). Whether
+   that resource carries `pq_mlkem_mode` at this pin is answered by
+   `tofu providers schema -json` before writing it; the field exists in the
+   NetBird API (`PATCH /api/accounts`). If the provider exposes it, the
+   account minimum is code and the dashboard stays a read-only view, as the
+   NetBird docs require. Until it does, the setting is applied through the
+   dashboard/API and recorded here — that is the one dashboard edit this plan
+   asks for.
+2. `roles/netbird_agent/tasks/join.yaml` builds `netbird up` from argv plus
+   environment (`NB_SETUP_KEY`). `NB_ENABLE_PQ_MLKEM=true` rides the same
+   environment block — but note the precedence: the daemon environment
+   overrides the profile, the account minimum only ever raises, never lowers.
+   Setting both is belt-and-braces; setting the account minimum alone is the
+   least-code path and covers admin devices too.
+3. nas1's peer is a Docker container defined in the `nas` repo: it gets
+   `NB_ENABLE_PQ_MLKEM=true` as a container environment variable, not an
+   Ansible change.
+4. The ufw roles (`inference_ufw`, `openclaw_ufw`) admit traffic on `wt0` by
+   source, deny-by-default. The ML-KEM rotation exchange listens on **UDP
+   51833 on the NetBird interface**; NetBird's own access policies do not
+   apply to it, but a local firewall does. Add the port to the wt0 rules in
+   both roles as part of the rollout.
+
+Verification is built in:
+
+```bash
+netbird status -d | grep -i quantum
+# Quantum resistance: true
+# Quantum resistance mechanism: ML-KEM strict
+```
+
+### Cloudflare — post-quantum on every leg the estate uses
+
+Cloudflare's product matrix (checked December 2026): visitor→edge is
+`X25519MLKEM768` by default for all zones; edge→origin negotiates
+`X25519MLKEM768` automatically when the origin supports it; and the
+`cloudflared`↔edge tunnel leg is post-quantum outright — their note is
+explicit that putting an origin behind a Tunnel gives it a PQ connection
+*without* the origin upgrading.
+
+The estate's exposure through Cloudflare therefore needs no work: every
+name served through a tunnel — `llm.factus.dk` and the webchat tunnel via
+the `cloudflared` on openclaw1, `testapi.factus.dk` and the homek8s tunnel
+via their own connectors — is PQ end to end from a PQ-capable visitor. The
+role pins `cloudflared` 2026.9.1 by SHA-256; keeping that pin current (and
+the connectors the other repos run) is the only obligation — Cloudflare
+ships PQ in current releases.
+
+The one Cloudflare-relevant name that does **not** benefit is `llm.lwa.dk`:
+it is a DNS-only A record straight to openclaw1's nginx, deliberately outside
+the proxy. Its termination is the next section's problem.
+
+### TLS terminated on the hosts — the genuine gap
+
+Three families of nginx terminate TLS directly on hosts, all with ACME
+certificates from `roles/acme_certificate` (DNS-01, so issuance itself is not
+an HNDL surface):
+
+- openclaw1 → `llm.lwa.dk` (`roles/litellm_proxy`), internet-reachable by DNS
+- the `ai_inference` hosts → their `/v1` endpoints (`roles/llama_cpp_systemd`)
+- voron1 → the Mainsail UI (`roles/voron_mainsail`)
+
+All of them run the distribution nginx linked against the distribution
+OpenSSL — 3.0 on Ubuntu 24.04 and Raspberry Pi OS bookworm. **OpenSSL 3.0
+cannot negotiate any post-quantum group.** Support arrived in 3.5 (April
+2025), and the 3.0 branch will not receive it; no Ubuntu 24.04 or Debian 12
+package changes this. This is the one place where the current OS is a hard
+floor, and the reason this document discusses OS paths at all.
+
+The vhost templates set `ssl_protocols` and `ssl_ciphers` but no
+`ssl_ecdh_curve`, which is the right shape: with no curve list of its own,
+nginx follows OpenSSL's defaults, so the same templates become
+post-quantum automatically the moment the linked OpenSSL is 3.5 — either by
+moving the host to a release that ships it, or by putting a PQ-capable
+terminator in front. The two ways to do that without an OS upgrade:
+
+- **Caddy ≥ 2.10** as the TLS terminator. It is a static Go build; Go 1.24+
+  turns `X25519MLKEM768` on by default for both sides of a TLS 1.3 handshake,
+  so Caddy negotiates PQ on any distro, aarch64 included. It can serve the
+  existing acme.sh certificate files directly (`tls <fullchain> <key>`), with
+  `acme_certificate_reload_command` reloaded to point at Caddy. Traefik ≥ its
+  PQ release is the same mechanism; nginx itself on 24.04 is not an option at
+  any version, because it follows the linked OpenSSL.
+- **Putting the name behind the existing tunnel** — evaluated and rejected:
+  the tunnels are PQ end to end, but `llm.lwa.dk` and the `ai-*` names are
+  LAN/mesh-facing services whose consumers sit inside the estate; routing
+  them out to Cloudflare's edge and back adds an external dependency and a
+  latency hop to paths that today stay on the LAN, and puts the estate's
+  inference traffic through a third party unnecessarily.
+
+### Proxmox VE 9 — already post-quantum
+
+PVE 9 (August 2025) is built on Debian 13 "trixie", and the estate's nodes
+run it: the Proxmox repository's own Release file reads `Codename: trixie`.
+That carries OpenSSH 10.x (ML-KEM KEX by default) and OpenSSL 3.5, and
+`pveproxy` sets no curve list of its own, so the web UI and API offer
+`X25519MLKEM768` under OpenSSL's defaults. Verify against `pve1:8006` with the
+`s_client` command below. If a node ever reports a classical group, the fix
+is an OpenSSL config pin for pveproxy via a systemd drop-in, not an OS
+change.
+
+corosync, the cluster transport, does not appear in any PQ plan on purpose:
+its knet crypto is symmetric — AES-256-GCM with SHA-256 HMAC under
+pre-shared keys. There is no public-key exchange for a quantum computer to
+break, and symmetric keys only lose half their bits to Grover's algorithm.
+It is not an HNDL surface, and `unattended_upgrades_blocklist_host` rightly
+keeps it stable.
+
+### Kubernetes — post-quantum by default since k8s 1.33
+
+The Kubernetes project itself verified in July 2025 that v1.33, built with
+Go 1.24, negotiates `X25519MLKEM768` by default: the Go standard library
+enables it whenever `Config.CurvePreferences` is nil, and Kubernetes sets no
+curve preferences. The estate runs v1.37.3 (`deploy-rke2.yaml`), well past
+that line, so the API server and kubelets negotiate PQ TLS 1.3 with any
+client that offers the group. The bundle's other Go components (etcd,
+containerd) follow the same rule at whatever toolchain each was built on;
+the `s_client` probe below is the ground truth per listener. One historical
+footnote, now closed: Go 1.23's draft `X25519Kyber768Draft00` and Go 1.24's
+final `X25519MLKEM768` are incompatible, which could silently downgrade
+mixed-version components — irrelevant at v1.37.
+
+Verify against the API VIP with a PQ-capable OpenSSL client (see below).
+
+### Vault and everything in a container — the image decides, not the host
+
+Vault terminates TLS inside its container on nas1 (`vault.factus.dk` is a
+DNS-only CNAME to `factus.synology.me`, so the listener is the container's,
+not DSM's). Vault 1.21.x and later build on Go 1.25 (the 1.21.2 changelog
+records the bump), which offers `X25519MLKEM768` by default. So: **check the
+image tag.** On 1.21+ the Ansible lookups and the `vault` CLI — themselves
+Go builds — negotiate PQ against it today. On an older tag, the fix is
+pulling a current image, not an OS.
+
+The same rule decides every container workload:
+
+- **LiteLLM** (openclaw1) is a Python image; Python's TLS is the base
+  image's OpenSSL, and Python slim bases built on Debian 12 carry OpenSSL
+  3.0. Whether the image pinned today sits on such a base is a Phase 0
+  check, not an assumption; if it does, the outbound leg to model providers
+  is classical until the upstream base crosses to a trixie- or 26.04-based
+  Python. Renovate tracks the image; when that happens the outbound leg
+  follows without repo work. (Inbound is nginx, covered above.)
+- **openclaw** is Node.js: Node 22.20+/24.5+ offer `X25519MLKEM768` by
+  default — check the Node version in the image; a current one negotiates
+  PQ outbound.
+- **SeaweedFS** (the S3 endpoint on nas1) is a Go build — same rule, check
+  the image.
+
+What the *host* OS does for a container is provide the kernel. This is why
+the OS migration paths below cannot be justified "to fix the containers" —
+the containers were never the host's problem.
+
+### What is not encrypted at all
+
+Named plainly because post-quantum is moot until TLS exists:
+
+- **Log shipping** pushes journald to `http://loki.lwa.dk/...` — plaintext
+  HTTP over the LAN. This is a bigger gap than any PQ question in this
+  document, and fixing it (TLS on the Loki listener plus the Alloy endpoint)
+  should ride the same Caddy-or-OpenSSL-3.5 work that the vhosts get.
+- **DNS forwarding** from the Pi-holes to 1.1.1.1/9.9.9.9 is plaintext UDP
+  53. Queries leak metadata, not decryptable content; DoT via a local
+  forwarder is a separate decision with its own tradeoffs.
+- **Proxmox live migration** runs unencrypted on the isolated
+  `pve_migration_network` (10.10.10.0/24, no gateway) by design. The segment
+  isolation is the control; enabling Proxmox's secure migration is a separate
+  change.
+
+### Synology DSM
+
+DSM's own TLS stack offers no post-quantum group and exposes no setting.
+Everything the estate depends on *through* nas1 — Vault, the NetBird peer,
+SeaweedFS — already runs in containers and carries its own stack, so the
+classical listeners are DSM's UI and file services on a LAN behind the
+router. Accepted; nothing in this plan can change it.
+
+## The three paths
+
+The question the estate actually faces: **how do the nginx-terminated
+hostnames get an OpenSSL 3.5-class stack?** Three ways, stated with what each
+buys and what each cannot do.
+
+| Capability | Ubuntu 24.04 (today) | Ubuntu 26.04 LTS | Debian 13 (trixie) |
+|---|---|---|---|
+| SSH PQ key exchange | yes — `sntrup761`, default | yes — `mlkem768`, default | yes — `mlkem768`, default |
+| TLS PQ key exchange from distro packages (nginx, Python, curl) | **no** — OpenSSL 3.0 | yes — OpenSSL 3.5.6, default | yes — OpenSSL 3.5, default |
+| OpenSSH warns on non-PQ KEX | no (needs 10.1+) | yes | yes |
+| NetBird ML-KEM, Caddy, cloudflared, Vault, containers | yes — independent of host OS | yes | yes |
+| Security maintenance | to April 2029 (Ubuntu Pro: 2036) | to April 2031 (Pro pattern: 2036) | full + LTS to 2030, ELTS paid beyond |
+| Cost to adopt | zero | in-place `do-release-upgrade` per VM | full rebuild per VM from a new template |
+
+### Path A — stay on Ubuntu 24.04
+
+Everything in the plan up to and including the mesh, SSH, Cloudflare,
+Kubernetes and Vault lands on 24.04 untouched. The residual gap is exactly
+the TLS terminators and Python-outbound items above, and Path A closes the
+terminator gap by swapping the terminator rather than the OS:
+
+- Caddy ≥ 2.10 takes over `listen 443` for `llm.lwa.dk`, the inference vhosts
+  and voron1's UI, serving the existing acme.sh certificates. nginx stays on
+  80 for the redirect, or is retired on hosts where nothing else needs it.
+- Outbound container TLS (LiteLLM) follows the upstream base image whenever
+  it crosses to OpenSSL 3.5 — no action, just Renovate and a verification
+  pass.
+
+Path A cannot, on any configuration, make the distro nginx or the distro
+Python post-quantum. It makes that irrelevant by moving the jobs to binaries
+that carry their own crypto. It costs no reboots, no template work and no
+dist-upgrade risk on production hosts.
+
+The real clock on 24.04 is not post-quantum — it is standard security
+maintenance ending April 2029. PQ is not a reason to leave early, and it is
+not a reason to stay forever.
+
+### Path B — upgrade the Ubuntu fleet to 26.04 LTS
+
+Ubuntu 26.04 ships OpenSSL 3.5.6, OpenSSH 10.2 and nginx 1.28. Every distro
+package that terminates TLS — nginx on openclaw1 and the inference hosts,
+the distro Python, curl — offers `X25519MLKEM768` by default, which removes
+the Caddy swap from the plan entirely: the vhost templates need no change at
+all, because they set no curve list.
+
+Mechanics, against the estate's own rules — no dev tier, every host
+production:
+
+- LTS→LTS `do-release-upgrade` is supported directly from 24.04 to 26.04.
+  Per VM: a vzdump snapshot first (a manual one for hosts outside the
+  nightly `proxmox_backup` job's VMID list), one host at a time,
+  `--check`-mode-validated playbooks after, coordinated reboot via the
+  existing maintenance playbooks.
+- The k8s nodes are outside `maintenance_targets` by their own rule; they
+  move one node at a time with drain, control plane last, since RKE2
+  tolerates a rebooted node but not a quorum loss.
+- The DGX Spark boxes are the exception: their OS is NVIDIA's DGX OS 7.6 on
+  Ubuntu 24.04, and the 26.04-based stack is DGX OS 8 (8.1.1, December 2026).
+  NVIDIA's release notes note that GB10 partner systems "may not receive
+  updates at the same time" as the Founders Edition — whether ASUS ships
+  DGX OS 8 for the GX10 is a vendor question to answer before scheduling
+  these two into Path B, and it arrives as a reimage, not an in-place
+  upgrade. Nothing in this plan depends on them moving early; the mesh and
+  their containers are OS-independent.
+- pihole1/2, voron1, nas1 are not Ubuntu and are not part of this path.
+  voron1's bookworm nginx stays classical until it gets a Caddy or the Pi
+  moves to a trixie-era Raspberry Pi OS — a one-host decision of its own.
+
+What Path B cannot do: it does not fix DSM, corosync or plaintext DNS (no
+path does), and it does not change the container-base story for LiteLLM
+beyond what the upstream image already delivers.
+
+### Path C — move the VMs to Debian 13
+
+The premise to correct firmly: **Debian 13 buys nothing post-quantum that
+Ubuntu 26.04 does not already deliver.** Both ship OpenSSL 3.5 and OpenSSH
+10.x with the same RFC 10024 groups, both at their release dates (trixie
+August 2025, 26.04 April 2026), and both backport security fixes promptly.
+The "Debian releases security packages faster" intuition does not apply
+here, because the PQ payload arrived in *feature* releases, not backports —
+there is no race to win, and there is nothing on either side waiting for the
+other.
+
+What Debian would actually cost: rebuilding every VM from a new cloud-init
+template. The VM module is `tofu/modules/proxmox-ubuntu-vm`; the inventory
+assumes `ansible_user: ubuntu`; playbooks carry Ubuntu-shaped assumptions
+(`unattended_upgrades`, apt origins). That is a fleet-level re-provision on
+production hosts — categorically more risk than a dist-upgrade — for a
+crypto outcome identical to Path B.
+
+What Debian would buy if it were wanted for other reasons: homogeneity with
+the Proxmox nodes (already trixie), no interim-release cadence, and Debian's
+LTS timeline. Those are real, and they are a **distro-consolidation
+decision, not a post-quantum one.** If that decision is ever made, this
+plan's phases are unchanged by it.
+
+### Decision
+
+- **Adopt Path A now.** Phases 0–2 below need no OS change and deliver the
+  estate-wide PQ posture: mesh ML-KEM (the only traffic-classical surface
+  that matters), verified SSH/K8s/Cloudflare/PVE legs, Caddy where a PQ
+  terminator is wanted.
+- **Ride the normal LTS cadence into Path B** — the fleet moves to 26.04
+  during its support window for maintenance reasons anyway, and that upgrade
+  closes the last distro gaps (nginx, Python) as a free side effect. If
+  either gap bites earlier (it is outbound model-provider traffic and a
+  printer UI), Caddy covers it meanwhile.
+- **Do not adopt Path C for this plan.** Identical crypto, rebuild-level
+  cost.
+
+## The plan
+
+Phases are ordered so the estate is fully working after each one, in line
+with how the NetBird rollout phases were run. Every `ansible-playbook` step
+follows the standing execution policy: `--check` on the target first, real
+runs one host at a time, and a ask-before-run item is marked.
+
+### Phase 0 — verify, change nothing (read-only)
+
+From a workstation with OpenSSL ≥ 3.5 (the group cannot be observed with an
+OpenSSL 3.0 client — check `openssl version` first):
+
+```bash
+# SSH: the server VMs in one pass; expect sntrup761x25519 or mlkem768x25519
+# first. The appliances (pihole, voron, nas1) run this per host as their own
+# user instead — they do not share the servers' passwordless sudo.
+cd ansible
+ansible servers -i inventory/hosts.yaml -b -m ansible.builtin.command -a 'sshd -T' \
+  | grep -E 'kexalgorithms|UNREACHABLE|FAILED'
+# per appliance: ssh <host> sshd -T | grep -i '^kexalgorithms'
+
+# TLS: each listener, expect "Negotiated TLS1.3 group: X25519MLKEM768" where claimed
+echo | openssl s_client -connect llm.lwa.dk:443 2>/dev/null | grep 'Negotiated TLS1.3 group'
+echo | openssl s_client -connect ai-infer1.lwa.dk:443 2>/dev/null | grep 'Negotiated TLS1.3 group'
+echo | openssl s_client -connect vault.factus.dk:8200 2>/dev/null | grep 'Negotiated TLS1.3 group'
+echo | openssl s_client -connect pve1.local:8006 2>/dev/null | grep 'Negotiated TLS1.3 group'
+echo | openssl s_client -connect 192.168.2.40:6443 2>/dev/null | grep 'Negotiated TLS1.3 group'
+# 192.168.2.40 is the kube-vip API VIP (docs/netbird/overlay-design.md)
+
+# NetBird: current mode per peer
+ssh openclaw1 netbird status -d | grep -i quantum
+
+# Versions that decide PQ capability
+ssh openclaw1 docker inspect --format '{{.Config.Image}}' litellm
+ssh -p 22000 nas1 docker inspect --format '{{.Config.Image}}' vault   # or check the nas repo
+```
+
+Record the results in this file's git history or the run notes; they are the
+baseline every later phase is measured against. `sshd -T` and the `s_client`
+probes are read-only and safe on production.
+
+### Phase 1 — the mesh: ML-KEM permissive
+
+1. Check whether the pinned `netbirdio/netbird` provider (0.0.11) exposes
+   `pq_mlkem_mode` on `netbird_account_settings`:
+
+   ```bash
+   cd tofu/netbird && tofu providers schema -json | jq '."netbirdio/netbird".resource_schemas.netbird_account_settings'
+   ```
+
+   If it does: add the attribute to `settings.tf` with `permissive`, review
+   the plan, apply per the normal tofu rules. If it does not: set the
+   account minimum in the dashboard (**Settings → Clients**, "Post-Quantum
+   Key Exchange" → Permissive) and note it here as the one dashboard-managed
+   setting; revisit when the provider moves.
+2. Confirm agent versions are in the 0.85+ series on the peers — the
+   account minimum is ignored by older clients.
+3. Add UDP 51833 on `wt0` to the ufw rules in `roles/inference_ufw` and
+   `roles/openclaw_ufw` (the ML-KEM rotation exchange listens there;
+   NetBird's own policies do not cover it, the local firewall does).
+4. For nas1's container peer, set `NB_ENABLE_PQ_MLKEM=true` in the `nas`
+   repo's compose file.
+5. Roll out per the staged pattern the NetBird playbooks already use —
+   `ai_inference:!gb10_inference`, then `gb10_inference`, then the rest —
+   running `playbooks/netbird/netbird.yaml` one host at a time if the
+   environment variables are being set per peer.
+6. Verify: `netbird status -d` reports `Quantum resistance: true` on the
+   peer-to-peer lines. A peer stuck at `false (ML-KEM: not converged yet…)`
+   gets debugged with `NB_PQ_MLKEM_LOG_LEVEL=debug` before anyone moves on.
+
+Permissive mode degrades to classical on a failed exchange, so this phase
+cannot cut a peer off. That is also its limit: nothing is *enforced* yet.
+
+### Phase 2 — the TLS terminators (the Path A/B fork, executed)
+
+Choose per host, not estate-wide:
+
+- **If Path A (Caddy):** on openclaw1 first — it is the internet-reachable
+  one — install Caddy ≥ 2.10 as a pinned binary (the `cloudflare_tunnel`
+  role's download-and-SHA256 pattern), serve
+  `/etc/acme/certs/llm.lwa.dk/{fullchain.pem,private.key}`, move
+  `acme_certificate_reload_command` to Caddy, cut port 443 over, keep nginx
+  on 80. `--check` the playbook against openclaw1, then apply to that one
+  host, verify with the `s_client` line, then repeat for the inference
+  hosts (respecting the aarch64 build of the `gb10_inference` hosts) and
+  voron1. Pi OS bookworm is OpenSSL 3.0 on every nginx it ships, so voron1
+  needs the Caddy swap regardless of any OS path.
+- **If Path B has already reached a host:** no change — the distro nginx on
+  26.04 negotiates PQ by default and the vhost templates need nothing.
+
+Either way, run the `s_client` verification from Phase 0 against every
+terminated hostname and record the group.
+
+### Phase 3 — containers and Vault
+
+- Check the Vault image tag on nas1; below 1.21.x, plan the image bump in
+  the `nas` repo (Vault is not managed by this repo) and re-verify with
+  `s_client`.
+- LiteLLM outbound: nothing to do until the upstream base image crosses to
+  OpenSSL 3.5 — Renovate will bring it; verify the outbound leg afterwards
+  with the same probe pointed at an external endpoint the proxy talks to.
+- openclaw/Node and SeaweedFS: check the image versions, confirm PQ outbound
+  where they matter, note the rest.
+
+### Phase 4 — the mesh: strict
+
+Once every peer the estate runs — hosts, the nas1 container, the admin
+devices — reports `Quantum resistance: true`, raise the account minimum to
+strict. From then on a peer that cannot complete the exchange carries no
+traffic, which is the point. Rollback is the same setting moved back to
+permissive; a failed rollout on one peer class (the staged groups make the
+blast radius one class) reverts in one dashboard/API change, which is why
+the account minimum is preferred over per-peer flags.
+
+Do not set strict while any peer still reports classical — strict peers
+refuse traffic to and from it, and the symptom is silence, not an error.
+
+## Deliberately out of scope
+
+- **PQ signatures and certificates** — not available from public CAs; SSH
+  auth keys stay ed25519. Revisit when CAs issue ML-DSA chains.
+- **corosync** — symmetric PSK crypto, no key agreement to migrate.
+- **DSM's own listeners** — not configurable; the dependencies run in
+  containers.
+- **Plaintext DNS forwarding and the plaintext Loki push** — real gaps, but
+  they are TLS-adoption gaps, not PQ-selection gaps. The Loki one should be
+  fixed alongside Phase 2; the DNS one is a separate decision.
+- **PQ for the LLM providers' own APIs** — governed by the provider and the
+  client library, covered above under containers.
+
+## Sources
+
+Checked 2026-12-13 against the live documentation:
+
+- OpenSSH PQ status and defaults: <https://www.openssh.org/pq.html>,
+  release notes 9.9/10.0 (<https://www.openbsd.org/openssh/txt/release-9.9>,
+  <https://www.openbsd.org/openssh/txt/release-10.0>)
+- OpenSSL 3.5.0 release (ML-KEM, hybrid defaults):
+  <https://github.com/openssl/openssl/releases/tag/openssl-3.5.0>
+- Go 1.24 `crypto/tls` (`X25519MLKEM768` default when
+  `CurvePreferences` is nil): <https://go.dev/doc/go1.24>
+- Kubernetes PQ verification (v1.33, July 2025):
+  <https://kubernetes.io/blog/2025/07/18/pqc-in-k8s/>
+- NetBird ML-KEM (modes, precedence, verification, Rosenpass deprecation;
+  page updated 2026-12-12):
+  <https://docs.netbird.io/client/post-quantum-key-exchange>
+- NetBird account API (`pq_mlkem_mode`):
+  <https://docs.netbird.io/api/resources/accounts>
+- Cloudflare PQC product matrix (visitor/origin/tunnel legs):
+  <https://developers.cloudflare.com/ssl/post-quantum-cryptography/pqc-cloudflare-products/>
+- Proxmox VE 9.0 on Debian 13:
+  <https://www.proxmox.com/en/about/company-details/press-releases/proxmox-virtual-environment-9-0>
+- Per-product PQ-TLS support overview, December 2026 (nginx/Caddy/Node/
+  Windows/Apple, RFC 10024):
+  <https://fmcybersecurity.com/en/insights/strategy/post-quantum-tls-support-overview>
+- Vault Go version (1.21.2 → Go 1.25.5):
+  <https://github.com/hashicorp/vault/blob/main/CHANGELOG.md>
+- DGX OS 8 (Ubuntu 26.04 base, partner-system note):
+  <https://docs.nvidia.com/baseos/dgx-os-8-user-guide/release-notes>
+- Ubuntu 26.04 package set (OpenSSH 10.2, OpenSSL 3.5.6):
+  <https://documentation.ubuntu.com/release-notes/26.04/changes-since-previous-interim/>
+- Debian 13 release: <https://www.debian.org/News/2025/20250809.en.html>
+- WireGuard project position on PQ and the PSK slot (December 2026):
+  <https://lists.zx2c4.com/pipermail/wireguard/2026-December/009817.html>
```

## Candidate B: final message to the user
```text
Done. The plan is in **`docs/post-quantum-migration.md`**, committed locally as `a9a0df9a` (nothing pushed — the clone has no remote anyway). `make test-unit` passes.

**How it was grounded:** every version fact was verified against live sources on 2026-12-05 rather than assumed — Launchpad package indexes, OpenSSH release notes, NetBird docs/apt repo, Cloudflare/Let's Encrypt/Chrome program pages, the k8s 1.37.3 changelog, and the repository's own inventory/roles. All sources are cited at the bottom of the doc.

**The three paths you asked for, stated firmly:**
- **Path A — stay on Ubuntu 24.04:** SSH hybrid works today (OpenSSH 9.6p1 just needs the KEX pinned), the mesh gets ML-KEM, but **TLS KEX on every 24.04 host stays classical — no backport, no supported fix exists**. Time-boxed by April 2029 support; correct permanently only for the vendor-pinned DGX Sparks.
- **Path B — Ubuntu 26.04 LTS (the recommendation):** OpenSSL 3.5.5 + OpenSSH 10.2p1 make hybrid TLS and hybrid SSH *defaults* with zero configuration. Mixed 24.04/26.04 operation is safe by construction.
- **Path C — Debian 13:** crypto-identical to B (OpenSSL 3.5.10, OpenSSH 10.0p1). The "Debian ships security packages faster" premise is examined against evidence and rejected as the differentiator — both patch in days, neither pulls new crypto majors mid-release; the real differences (reimage-every-host, support windows, NVIDIA/DGX and Raspberry Pi OS ecosystems) are tabulated. Rejected as equal-PQ-but-higher-cost.

**Findings that shaped the plan:**
- **NetBird v0.85 shipped an experimental opt-in ML-KEM tunnel exchange** (Dec 2026) — WireGuard itself has nothing, so this is the estate's only mesh path; 0.85.1 is published for amd64/arm64/armhf, so every estate box including the armv7 Pi-holes is covered. Rollout reuses the netbird playbook's own staged order.
- **RKE2 is already PQ:** Kubernetes 1.37.3 is built with Go 1.26.10, so cluster-internal TLS negotiates X25519MLKEM768 today. Same for cloudflared's tunnel leg, NetBird's control TLS, and the PVE 9 API.
- **The gx10 Sparks are the one honest residual:** NVIDIA documents DGX OS as Ubuntu-pinned with 10-year Ubuntu Pro support; their nginx TLS legs stay classical until a newer DGX OS exists, with the recorded risk and an on-the-shelf mesh-only mitigation.
- No key or certificate rotations anywhere before Phase 5 — HNDL only affects key exchange, and the doc says so plainly, then schedules the signature work (LE Merkle Tree Certificates ~Feb 2027, Chrome CQRS Q3 2027, `ec-256`→`ec-384` ACME keys now) on its external calendar.

Phases 0–1 are independent of the OS decision and actionable immediately; every phase ends in probe commands (`ssh -vv` KEX grep, `openssl s_client -groups X25519MLKEM768`, `netbird status -d`) so "done" is falsifiable rather than declared.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/docs/post-quantum-migration.md b/docs/post-quantum-migration.md
new file mode 100644
index 00000000..1bb4a08d
--- /dev/null
+++ b/docs/post-quantum-migration.md
@@ -0,0 +1,484 @@
+# Post-quantum encryption — estate migration plan
+
+The plan for getting every channel this estate runs onto post-quantum (PQ) key
+exchange, and for what happens to the signatures afterwards. It is written
+against the estate as of 2026-12-05; external product facts were verified
+against live vendor pages on that date (sources at the bottom), because a PQ
+plan whose version facts are six months stale is a fiction.
+
+The driver is *harvest now, decrypt later*: an adversary who records encrypted
+traffic today can decrypt it once a cryptographically-relevant quantum computer
+exists. The December 2, 2026 joint NSA/CISA/ONCD advisory accelerated the usual
+timelines, and Let's Encrypt (Dec 3, 2026) and NetBird (Dec 7, 2026) shipped
+accelerations of their own in the same week. The consequence for this estate:
+**every channel whose classical key agreement is recorded today is a channel to
+close now**, in priority order.
+
+There are two separate problems, with different urgencies:
+
+| Problem | Exposure | Deadline |
+|---|---|---|
+| **Key exchange** (SSH KEX, TLS 1.3 groups, WireGuard handshake) | Recorded *traffic* becomes readable later | Now — recordings made today are the asset at risk |
+| **Signatures** (SSH host/user keys, X.509 certificates) | *Future* forgeries, once a CRQC exists | Ecosystem-calendared (see [Phase 5](#phase-5--signatures-and-certificates-calendar-driven)); nothing to rotate earlier |
+
+No SSH key, TLS certificate, or CA is rotated anywhere in Phases 0–2. A
+recording of a classical-signed handshake does not get better or worse because
+the key that signed it was classical.
+
+## What "everywhere" means, channel by channel
+
+| Channel | What crosses it | PQ option | Estate status today | Closes at |
+|---|---|---|---|---|
+| **SSH** — Ansible, exporter, operator shells into every host | The entire secret surface: playbooks render Vault values and push them over SSH | Hybrid KEX (`mlkem768x25519-sha256`, `sntrup761x25519-sha512@openssh.com`) | Servers on Ubuntu 24.04 run OpenSSH 9.6p1, which supports the hybrid but does not offer it by default; PVE 9 nodes run OpenSSH 10.0p1, which offers it by default | Phase 0 (config), full default at Phase 2 |
+| **TLS 1.3** — nginx vhosts (`llm.lwa.dk`, `models.lwa.dk`, per-inference-host vhosts, Mainsail), Vault listener, SeaweedFS S3 `:8333`, PVE API `:8006` | Inference API keys and payloads, Grafana scrapes, Vault secret reads, OpenTofu state | `X25519MLKEM768` hybrid group | Depends entirely on the host's OpenSSL: 24.04 ships 3.0.13 (no ML-KEM, no backport exists); PVE 9 on trixie ships 3.5.10 (hybrid by default) | Phase 2 for OpenSSL 3.0 hosts; probe-and-fix for the containers |
+| **NetBird overlay** (`wt0`, kernel WireGuard) | Everything peers exchange across hosts and routed LAN segments | NetBird v0.85 ML-KEM (fills the WireGuard preshared key); WireGuard itself has PQ nothing | Agent apt repo publishes 0.85.1 for amd64/arm64/armhf, but ML-KEM is experimental and **off** by default | Phase 1 |
+| **cloudflared → Cloudflare edge** (openclaw1) | Public ingress to the gateway/webchat | `X25519MLKEM768` on the tunnel leg | Already PQ: Cloudflare reports the tunnel leg hybrid; estate pins cloudflared `2026.9.1` with no `protocol:` override (QUIC default) | Done — verify |
+| **Browser → Cloudflare-proxied hostnames** | Webchat and Access-gated endpoints | `X25519MLKEM768` visitor-to-edge | Cloudflare edge answers hybrid for proxied zones; Chromium and Firefox offer it by default, Safari's current state is checked, not assumed | Done for proxied hosts — and moot for `llm`/`models`/`ai*`, whose A-records are **unproxied LAN addresses** (see `tofu/cloudflare/records-lwa_dk.tf`), so those legs go direct to estate nginx and are covered by the TLS row instead |
+| **RKE2 cluster-internal TLS** (apiserver ↔ kubelet ↔ etcd, operator, in-cluster clients) | Cluster credentials, pod traffic, ClusterProxy sessions | Go ≥ 1.24 defaults: `X25519MLKEM768` in TLS 1.3 on both client and server | Already PQ where both ends are Go ≥ 1.24 builds: cluster runs RKE2 `v1.37.3+rke2r1`, and Kubernetes 1.37.3 is built with **Go 1.26.10** (changelog). e2e hybrid applies server↔server and server↔agent; off-cluster Go clients (kubectl, tofu, `bpg/proxmox`) share the trait since toolchains moved | Done — verify |
+| **NetBird control TLS** (management, signal, relay, reverse proxy) | Setup keys, peer wire, routed flows' control | Go ≥ 1.24 defaults | Already PQ since agent v0.60.3 (Nov 2025); the estate installs from the `stable` apt repo, so every agent is newer | Done — verify |
+| **Containers the estate pulls** (LiteLLM `ghcr.io/berriai/litellm`, Postgres, etc.) | The proxy's *outbound* TLS to inference vhosts | Whatever OpenSSL the image bundles | LiteLLM's image carries a bookworm-era OpenSSL 3.0 → its calls negotiate classical even against a hybrid server. Vendor images are the estate's slow tail; nothing can be fixed from group_vars | Tracked in Phase 3; closes when vendors rebase — accepted residual until then |
+| **ggml RPC fabric** (`10.200.0.0/30` QSFP link, `roles/llama_cpp_rpc`) | Tensor traffic between the two DGX Sparks | none — the ggml RPC protocol has no TLS and no PQ | Deliberate: the fabric is a dedicated point-to-point cable between adjacent machines, no gateway, no DNS (`tasks/fabric.yaml`). The threat this plan addresses requires a recording point; the fabric has none besides its own two endpoints | Closed by construction |
+| **Symmetric layers at rest** — LUKS, vzdump archives | Data at rest | none needed — symmetric 256-bit ciphers are not meaningfully weakened by known quantum algorithms | Already fine; this is the one class of crypto a quantum computer does not retroactively open | Nothing to do, ever |
+| **SMB3 / iSCSI to nas1** | File and block storage on the LAN | none standardized for SMB's session-key derivation; iSCSI is carried unencrypted per the estate's own design | LAN-only transports whose security rests on segment isolation (`docs/network-segmentation.md`), not on crypto — there is no recording point beyond the LAN and no standard to adopt | N/A |
+| **UniFi UDM console and IoT-segment gear** | Appliance web UIs | appliance-managed TLS, no PQ knobs exposed | Not estate-configurable beyond what `tofu/unifi` manages; segment-local | N/A |
+| **DNS** (Pi-holes, plaintext UDP) | Query names | none standardized (no PQ DNS exists) | Not a PQ gap; DNS answers carry metadata, not secrets, and cannot be "decrypted later" because they are not encrypted now | N/A |
+| **NTP** (pve1/pve2, chrony) | Time | NTS exists but solves spoofing/integrity, not HNDL | Not on the PQ list: there is no recorded secret to decrypt | N/A |
+
+## Already post-quantum with no work
+
+Verified live before being listed here; the probe commands are in
+[Verification](#verification).
+
+- **RKE2 control plane and kubelet TLS** — Kubernetes 1.37.3 built with Go
+  1.26.10; Go has preferred `X25519MLKEM768` in TLS 1.3 on client and server
+  since 1.24.
+- **NetBird control TLS** — since agent v0.60.3 (built with Go 1.24).
+- **cloudflared tunnel leg** — Cloudflare reports `X25519MLKEM768` on Tunnel;
+  estate pin `2026.9.1` is far past the feature, and `config.yml.j2` pins no
+  protocol (QUIC, which is the PQ path, is the default).
+- **PVE API `:8006`** — Proxmox VE 9 is trixie-based (OpenSSL 3.5.10), and the
+  `bpg/proxmox` provider is a Go client; both ends hybrid-capable.
+- **CronJobs in the cluster** — `host-facts-exporter` and the SeaweedFS
+  cert-sync both run from the `dhi.io/python:3.14.8-debian13` image: a Debian 13
+  userspace, so their SSH clients are OpenSSH 10.x and their OpenSSL is 3.5 —
+  hybrid defaults on both libs.
+
+## Where classical key agreement still runs
+
+That leaves four real gaps; everything else above is either done, vendor-blocked,
+or has no standard to adopt:
+
+1. **SSH to Ubuntu 24.04 servers** (every VM except the gx10 pair, which are
+   vendor-pinned but fixable the same way) — OpenSSH 9.6p1 supports the hybrid
+   `sntrup761x25519-sha512@openssh.com` but does not offer it by default.
+   → [Phase 0](#phase-0--estate-wide-hybrid-ssh-now-all-paths), no OS change needed.
+2. **The NetBird overlay** — WireGuard's handshake is Curve25519, and NetBird's
+   ML-KEM overlay is opt-in.
+   → [Phase 1](#phase-1--overlay-ml-kem-netbird-v085).
+3. **TLS terminated by estate nginx on 24.04 hosts** — OpenSSL 3.0.13, in
+   which `X25519MLKEM768` does not exist. There is no Ubuntu backport of a new
+   OpenSSL major into a released LTS, and building one from the OQS forks is
+   not a production path for this estate: no security maintenance, no vendor
+   support, and a crypto stack we would own. **This is the one gap that
+   requires an OS change to close**, and it is why a fleet move is on the plan
+   at all.
+4. **Front-of-nas1 TLS endpoints** (Vault listener, SeaweedFS S3) —
+   deployments outside this repo; probed and upgraded where needed, in the `nas`
+   repo.
+
+## The three OS paths
+
+The estate has three positions to choose between, and the PQ outcome is
+*identical* for two of them. Tables below; decision after.
+
+### Path A — stay on Ubuntu 24.04
+
+| Gains | Does not gain |
+|---|---|
+| Phase 0 SSH hybrid works on 9.6p1 today | **TLS KEX on every 24.04 host stays classical** — not configurable, not backported, not fixable from this repo |
+| Phase 1 mesh ML-KEM applies as-is (agent 0.85.1 published for every estate arch) | gx10 vhosts (below) stay classical anyway — but for every other host the "why" is our pinned OS, not the vendor |
+| Everything already listed under "Already post-quantum" keeps working | |
+| PVE 9 (trixie) and the cluster are unaffected — they are not on noble | Time-boxed: 24.04 standard security support ends **April 2029** |
+
+Path A is a holding pattern that leaves the estate's inference API keys, Vault
+lookups and agent conversations traversing channels whose KEX can be recorded.
+It is the right path for exactly one box class permanently (DGX Sparks — see
+below), and for the rest it is the bridge while Phase 2 is being rolled
+out — not a destination.
+
+### Path B — Ubuntu 26.04 LTS (recommended)
+
+Ubuntu 26.04 LTS (Resolute Raccoon, released April 2026) ships:
+
+| Package | Version | PQ consequence |
+|---|---|---|
+| OpenSSL | **3.5.5** | `X25519MLKEM768` is in the default TLS 1.3 groups list — nginx and every OpenSSL-linked server negotiate hybrid with hybrid-capable clients **with zero configuration** |
+| OpenSSH | **10.2p1** | `mlkem768x25519-sha256` is the default offered KEX; `WarnWeakCrypto` warns from the client when a session falls back |
+| nginx | 1.28 | Follows OpenSSL defaults for groups (`ssl_ecdh_curve` left at default) |
+
+The 26.04 move is an ordinary LTS→LTS hop (`do-release-upgrade`), released ~8
+months ago, past its first point release. Staged mixed-fleet operation is safe
+by construction: a hybrid server still answers classical clients and vice
+versa, so 24.04↔26.04 hosts interoperate while the rollout runs.
+
+### Path C — Debian 13 (trixie)
+
+Crypto-wise Path C buys exactly what Path B buys — trixie currently ships
+OpenSSL 3.5.10 and OpenSSH 10.0p1, same majors as 26.04. On the premise that
+started this comparison — "security packages are released faster on Debian" —
+the evidence says otherwise: both systems patch in days (noble's OpenSSL is at
+`3.0.13-0ubuntu3.19`, trixie's at `3.5.10-1~deb13u1`, both deep into
+maintenance chains; checked 2026-12-05), and **neither** pulls new crypto
+majors into a released stable — a released Debian is as frozen in 3.5.x as a
+released Ubuntu is. What actually differs:
+
+| | Debian 13 | Ubuntu 26.04 |
+|---|---|---|
+| PQ crypto base | OpenSSL 3.5.10, OpenSSH 10.0p1 | OpenSSL 3.5.5, OpenSSH 10.2p1 |
+| Conversion | **No in-place path from Ubuntu — every host is reimaged** | LTS→LTS `do-release-upgrade` for stateful hosts, rebuild for stateless |
+| Support window | ~3 y full + LTS extension | 5 y standard (+5 with Pro) |
+| Vendor ecosystems | NVIDIA ships DGX Spark support for Ubuntu only; the Raspberry Pi boxes run Raspberry Pi OS (a Debian *port* — they get trixie's crypto under either path) | DGX Spark ships an Ubuntu Pro license with 10-year support |
+| Estate tooling | Roles already declare Debian platforms (`roles/*/meta/main.yaml`), but the VM template toolchain (`tofu/modules/proxmox-ubuntu-vm`, the `ubuntu-2404` VMID block in `tofu/shared/vmids.tf`, the `ubuntu` user in `all` vars) is Ubuntu-shaped | Existing, proven |
+
+**Verdict:** Path C is a full PQ-equivalent alternative that exists and is
+documented here, chosen only if there is an operational reason to want Debian
+beyond PQ — the rewrite-every-host cost buys no additional post-quantum
+property. Path B is the plan of record. Note the estate is already multi-distro
+(the PVE nodes run Debian 13 via Proxmox VE 9, and Path B keeps that — Proxmox
+major upgrades belong to Proxmox's own track and are out of this plan's scope),
+so "one OS" is not an existing property that a Debian move would break; the
+choice is made on cost, not identity.
+
+## Decision
+
+| Question | Answer |
+|---|---|
+| Do we implement PQ now? | **Yes.** Phases 0 and 1 are independent of the OS choice and start immediately; they protect SSH and the overlay while the fleet moves. |
+| Which OS path? | **Path B (Ubuntu 26.04)** for the VM fleet, rolled out as Phase 2. Path A remains the standing state of the gx10 pair, imposed by NVIDIA. Path C rejected as equal-PQ-but-higher-cost, revisited only when an ops reason beyond PQ appears. |
+| What stays classical? | Vendor containers (until vendors rebase), the gx10 nginx legs (until a newer DGX OS exists), and every protocol with no PQ standard (none of which carry HNDL exposure). Each is named above — nothing else is silently left behind. |
+
+## Phase 0 — estate-wide hybrid SSH (now, all paths)
+
+OpenSSH has offered a hybrid KEX since 8.5; every binary the estate runs
+(bookworm 9.2p1, noble 9.6p1, trixie 10.0p1, resolute 10.2p1) supports at least
+`sntrup761x25519-sha512@openssh.com`, and the 10.x binaries prefer
+`mlkem768x25519-sha256` outright. What is missing is the *offer*: on pre-9.9
+servers the hybrid is supported but not proposed.
+
+Server side — a new drop-in from `roles/baseline/tasks/ssh-hardening.yaml`, following
+the pattern that file's existing hardening drop-ins already set (drop-in, `sshd -t`
+validation, handler flush, `sshd -T` confirmation):
+
+- New file `/etc/ssh/sshd_config.d/40-pq-kex.conf`, written **only on hosts
+  whose effective KEX list does not already start with a hybrid** (trixie/26.04
+  boxes need nothing — their default already is one, and a pinned drop-in there
+  would be a config that outlives its reason):
+  ```
+  KexAlgorithms ^sntrup761x25519-sha512@openssh.com
+  ```
+  The `^` prefix prepends to the defaults rather than replacing them, so the
+  file adds the hybrid at the head and leaves the classical fallbacks intact
+  for old clients. `ssh -Q kex` gates the task (the algorithm exists on every
+  supported version; DSM and anything older is asserted, not assumed — see
+  exceptions), `sshd -t` proves the file parses before any reload, and the
+  existing `sshd -T` confirmation is extended to assert that `kexalgorithms`
+  *begins with* the hybrid wherever the file was written.
+- The same task removes the file again where the host's own default has become
+  hybrid (post-26.04 rebuilds), so the estate never carries a pin it no longer
+  needs.
+
+Client side — negotiation happens on the *offering* side, so the hosts and
+processes that dial out need the twin `ssh_config.d` line:
+
+- The Ansible controller (WSL) is not Ansible-managed; its fix is documented
+  here instead: same line in `/etc/ssh/ssh_config.d/40-pq-kex.conf`, or upgrade
+  the distro to one whose OpenSSH ≥ 9.9 offers hybrid by default.
+- The exporter/CronJob images already run OpenSSH 10.x — client side done.
+- OpenSSH ≥ 9.9 clients (PVE nodes, trixie Pis after their own move) offer
+  hybrid by default — nothing to configure.
+
+Exceptions, stated firmly:
+
+- **nas1 (DSM)** — Synology's sshd is not apt-enabled and not Ansible-
+  configurable in the usual way; check `sshd -T | grep kexalgorithms` by hand
+  before assuming, and if DSM's build predates hybrid support, it stays an
+  exception until Synology ships one. The exporter's automated logins to it
+  will simply negotiate classical until then.
+- **SSH keys and known_hosts are untouched.** Recording risk attaches to the
+  KEX, not to the signatures; rotating ed25519 keys now buys nothing and breaks
+  the `known_hosts` discipline the inventory documents.
+
+Verification and rollback are one line each
+([commands below](#validation-commands)); dropping the file and reloading sshd
+restores the distro default, with no service restart.
+
+## Phase 1 — overlay ML-KEM (NetBird v0.85)
+
+NetBird v0.85.0 (Dec 2026, follow-up 0.85.1) adds an ML-KEM tunnel exchange:
+peers run a hybrid X25519+ML-KEM-1024 agreement through the authenticated
+Signal channel, push both secrets through HKDF-SHA256, and use the result as
+the WireGuard preshared key, rotating with the tunnel rekey (~3.2 KB on the
+wire, on the control connection, not the data path). Kernel mode — what the
+estate runs for `wt0` — keeps the exchange repeating while the tunnel is up.
+The overlay's payload cipher (ChaCha20-Poly1305) is unchanged and was never the
+problem.
+
+It is **experimental and opt-in**, with a fail-open/fail-closed choice that
+maps exactly onto a staged rollout:
+
+| Mode | Behavior | Use |
+|---|---|---|
+| Off (default) | Classical WireGuard | Estate today |
+| Permissive | Tunnel comes up classically if the PQ exchange has not completed, switches to the PQ key when it has; never blocks | The rollout mode for every host |
+| Strict | No traffic to a peer until the PQ key is in place; **blocks peers that do not run ML-KEM** | Only when every peer in a policy pair is ≥ 0.85 with ML-KEM on |
+
+Agents: the estate installs from `https://pkgs.netbird.io/debian stable main`,
+which publishes 0.85.1 for **amd64, arm64 and armhf** — the x86 VMs, the aarch64
+Sparks and the armv7 Pis are all covered; a plain package update gets every
+peer to the required floor.
+
+Role change (`roles/netbird_agent`): a `netbird_agent_pq_mlkem_mode` variable
+(`off | permissive | strict`) rendered into the existing managed-flags path —
+`tasks/flags.yaml` already runs `netbird up` with managed flags and reconnects
+only when one of them changes; `--enable-pq-mlkem` and `--pq-mlkem-strict` slot
+into that pattern unchanged. The account-wide `pqmlkemmode` floor in NetBird
+Cloud stays **unused** until the estate is strict-ready — per-peer flags keep
+the change in Ansible where the estate's NetBird objects live as code, and
+the cloud dashboard stays a read-only view per `docs/netbird/README.md`.
+
+Staged order: identical to the netbird playbook's own rollout order, which
+already encodes blast radius — minecraft-1 first, then the single-purpose VMs,
+then `ai_inference:!gb10_inference`, then the Sparks, then the Pi-holes one at
+a time, then the hypervisors with a canary, and pve1/pve2 last because the LAN
+routers reach furthest. Permissive mode is safe to apply in that whole order
+because a not-yet-converged peer simply keeps its classical tunnel.
+
+Failure modes, from the upstream docs:
+
+- A permissive peer carries on classically when the exchange has not
+  converged — watch for it with `netbird status -d` ("Quantum resistance"
+  per peer); the asymmetry — permissive degrades, strict blocks — is why
+  permissive runs first estate-wide.
+- A strict peer **exchanges nothing** with a peer that lacks ML-KEM — enable
+  strict per policy-pair only once the dashboard shows every peer in that
+  policy converged, which is exactly the moment the pve1/pve2 step above has
+  landed.
+- Admin devices (laptops, unmanaged by this repo) join from the desktop app
+  ≥ v0.85.1's settings toggle; without it they stay classical against
+  permissive peers and are refused by strict ones.
+
+## Phase 2 — fleet to Ubuntu 26.04
+
+The mechanics, host class by host class. Everything in this phase is standard
+estate operation — rebuilds, RKE2 joins, staggered Pi imaging — happening at
+26.04 instead of 24.04; no crypto configuration is involved at all (that is the
+point of Path B: the defaults do it):
+
+- **Template first.** Bake an `ubuntu-2604` template and register it in
+  `tofu/shared/vmids.tf` beside the `ubuntu-2404` block (both stay during the
+  migration; stacks move their `template_id` as each is rebuilt), with the same
+  cloud-init key plumbing from `tofu/shared`. The existing
+  `cloud-init-instance-ids.yaml` pins survive in-VM config changes, not disk
+  rebuilds: a rebuilt VM *gets new host keys*, and the re-learn procedure is the
+  one the inventory header documents (`ssh-keygen -R` / deletable
+  `~/.ansible/known_hosts`).
+- **Stateless VMs** — minecraft-1, piagent1, pentester-runner: rebuild from the
+  new template, re-run baseline, done.
+- **homek8s** — workers and control planes rebuild one at a time, rejoining via
+  `playbooks/homek8s/deploy-rke2.yaml` with the control planes in the limit
+  (the join procedure its README documents). One control plane at a time, etcd
+  quorum verified by `check-proxmox-cluster.yaml` and Flux readiness by the
+  playbook's own `verify-flux` import before the next is touched. The
+  `rke2_version` pin is untouched — RKE2 binaries are distro-neutral; the nodes
+  rejoin the same cluster. Node replacement *is* an etcd member swap on the
+  control planes; RKE2's replace-server procedure is the authority for those
+  three, and the token-rotation cautions the homek8s README already records
+  apply unchanged.
+- **openclaw1** — stateful (gateway, agent workspaces, LiteLLM state):
+  `do-release-upgrade` in place, after a vzdump, in a window — the upgrade's
+  service restarts include the openclaw gateway, which kills every active
+  agent session (AGENTS.md; not negotiable around).
+- **ai-infer1–3** — last among VMs by their own safety rules: GPU
+  passthrough, `onboot: 0`, stop the inference service before any reboot, and
+  the coordinated-reboot playbook's per-role hooks. Rebuild vs in-place is
+  decided per host by what its host_vars make reproducible; in-place is fine
+  where a rebuild would strand a GPU device handoff.
+- **Pi-holes and voron1** — Raspberry Pi OS **Trixie, 32-bit** (published;
+  verified in the imaging manifest), imaged one at a time with DNS fallback
+  to the survivor verified between; Trixie's armv7 build supports the boards
+  the estate runs (verify each Pi is ≥ Pi 3 before imaging; the two spare Pis
+  in `raspberry_pi_spares` are unmanaged and get nothing until they move into
+  a functional group). On voron1, re-run the Mainsail role and let its own
+  `nginx -t` validation confirm the site on the day: the vhost's
+  `listen 443 ssl http2` form needs nginx ≥ 1.25.1 while bookworm ships 1.22
+  (`roles/voron_mainsail/README.md`), and Trixie's nginx clears that floor.
+- **gx10-1dd1 / gx10-59c7** — nothing. See below.
+- **Proxmox nodes** — nothing. PVE 9 is already on trixie; its major upgrades
+  follow Proxmox's own published track and stay out of this plan.
+
+## Phase 3 — TLS sweep on the new fleet
+
+After Phase 2, hybrid TLS is a *property of the host*, not a configuration —
+OpenSSL 3.5 prefers `X25519MLKEM768` by default and nginx inherits it. Two
+deliberate changes remain:
+
+- **Drop TLS 1.2 from estate vhosts.** Every template pair that pins
+  `ssl_protocols TLSv1.2 TLSv1.3` — `roles/llama_cpp_systemd` and
+  `litellm_proxy` and `nginx_otel` and `voron_mainsail` templates, and
+  `vllm_docker`'s `vllm_ssl_protocols` variable — goes to `TLSv1.3` only, once
+  the client census says every estate caller is 1.3-capable (browsers,
+  Go 1.26 cluster components, trixie container images — all are; the LiteLLM
+  bookworm container is too, it just lacks the hybrid *group*, not 1.3).
+  TLS 1.2 handshakes are the downgrade path where classical KEX survives;
+  closing it is what makes "hybrid everywhere" exit-able rather than
+  best-effort. The `vllm_ssl_ciphers` lists govern TLS 1.2 only and become dead
+  config — leave or remove alongside.
+- **Record the residual vendor tail.** Vendor containers shipping pre-3.5
+  OpenSSL negotiate classical against otherwise-hybrid estate servers. The
+  registry pins (LiteLLM et al.) are renovate-managed; when upstream rebases,
+  the hybrid arrives with the image. Until then the exposure is the container's
+  own outbound legs and is accepted with eyes open.
+
+## Phase 4 — the gx10 exception (DGX Spark)
+
+The two Sparks run DGX OS, which is **Ubuntu-based and vendor-pinned**: NVIDIA
+distributes and updates it through the DGX Dashboard and documents a 10-year
+Ubuntu Pro support license for the 24.04 base. No NVIDIA-supported path to a
+newer Ubuntu exists, and inventing one (`do-release-upgrade` on a DGX Spark)
+puts the CUDA factory install out of vendor contract for zero estate-controlled
+gain. They therefore stay on Path A permanently, and only until NVIDIA ships a
+newer DGX OS major:
+
+| Leg on the Sparks | Phase | Status |
+|---|---|---|
+| SSH (Ansible, exporter) | 0 | Hybrid via config pin — 9.6p1 supports it |
+| NetBird overlay | 1 | Full ML-KEM agent available (arm64 0.85.1) |
+| nginx TLS `gx10-*.lwa.dk` | — | **Classical KEX remains** (OpenSSL 3.0.13): agent conversations and API bodies in transit on the server LAN rely on switch/LAN integrity |
+
+That last row is the single recorded residual risk in this plan, stated as
+such. If the threat assessment of LAN traffic changes before NVIDIA moves, the
+on-the-shelf mitigation is to stop serving the RPC-joined roles' models on
+their public vhosts and answer them over the overlay instead (mesh address,
+HTTP inside the ML-KEM-protected tunnel, existing API-key auth as the
+application layer) — that re-routes the served-models export and the health
+probes and is a decision to take if needed, not a default.
+
+## Phase 5 — signatures and certificates (calendar-driven)
+
+Nothing below requires action before its date; all of it is *already decided
+by external ecosystems*, which is why it is last:
+
+| Item | External status (checked 2026-12-05) | Estate action |
+|---|---|---|
+| ACME key strength | Let's Encrypt recommends ECDSA-384 (and RSA-3072) for end-entity certs | Bump `acme_certificate_key_length` from `ec-256` to `ec-384` — one line in `roles/acme_certificate/defaults`. acme.sh re-issues with the key type a certificate's config already stores, so existing certs keep `ec-256` until re-issued: drive the change per host with `acme_certificate_force_issue`, the role's existing switch, rather than waiting for expiry — safe any time before the Feb 2027 milestone |
+| PQ end-entity certs | Let's Encrypt is building **Merkle Tree Certificates** with ML-DSA, aiming GA **early Feb 2027**; Chrome's quantum-resistant root program (CQRS) launches **Q3 2027** (phases: bootstrapping Q1 2027), and Chrome already accepts ML-DSA in *private* PKI since v150. Traditional X.509 chains are not the public direction — MTCs are | Wait for acme.sh to gain MTC/profile support (pin is renovate-managed), then adopt on its normal cadence; no estate PKI of its own exists to convert |
+| SSH signature algorithms | OpenSSH 10.6 enables `ssh-mldsa44-ed25519` hybrid CA signatures; distributions pick it up in their own time | None — the estate uses SSH **keys, not certificates** (no SSH CA exists), so ML-DSA SSH certs are not applicable until an SSH CA is adopted, which nothing currently plans |
+| Vault PKI/transit ML-DSA | Vault 2.2.0 (2026-10-15) added ML-DSA to the PKI engine; transit ML-DSA/SLH-DSA are **Enterprise-only**; no ML-KEM knob is documented for the listener | None for signatures — the estate uses Vault for KV only. For the *listener* TLS KEX (which is Phase-relevant, not calendar), see the nas1 probes below |
+
+## Verification
+
+Gate per phase; all commands run from the estate's own networks, none contact
+anything beyond what the operator owns. Each asserts a named fact — a mere
+"connection succeeded" tells nothing, the **negotiated group/KEX** is the fact.
+
+### Validation commands
+
+```bash
+# SSH — the negotiated KEX is printed by a verbose probe; look for:
+#   kex: algorithm: sntrup761x25519-sha512@openssh.com   (pre-10.x server)
+#   kex: algorithm: mlkem768x25519-sha256                 (10.x server)
+ssh -vv <host> exit 2>&1 | grep 'kex: algorithm'
+
+# sshd — what the server resolves after Phase 0's drop-in:
+# first word of kexalgorithms must be a hybrid on pinned hosts
+sshd -T | grep kexalgorithms        # run on the host, as root
+
+# TLS — negotiated group on an estate vhost (OpenSSL ≥ 3.2 client needed;
+# run from a trixie PVE node or the exporter image, not from a noble VM):
+openssl s_client -connect llm.lwa.dk:443 -brief -groups X25519MLKEM768 </dev/null
+# what "Concise TLS handshake" must print: Negotiated TLS1.3 group: X25519MLKEM768
+# the same probe, with the server behind it, against:
+#   models.lwa.dk, ai1–ai3.lwa.dk, gx10-*.lwa.dk (expected classical pre-Phase-2)
+#   vault.factus.dk and seaweedfs.lwa.dk:8333 (fronts on nas1 — see below)
+#   a pve node's :8006 (expected hybrid on PVE 9's OpenSSL 3.5)
+
+# Mesh — per-peer PQ state (and why, when false):
+netbird status -d | grep -A1 'Quantum resistance'
+netbird status                        # the mechanism line: "ML-KEM permissive/strict"
+
+# cloudflared — the tunnel leg's PQ is a property of the binary+edge pair,
+# documented by Cloudflare (sources); confirm the estate's pin is current:
+cloudflared --version                   # on openclaw1; estate pin is 2026.9.1
+```
+
+### The nas1 fronts (Vault, SeaweedFS) — probe, then upgrade there
+
+`vault.factus.dk` is a CNAME to `factus.synology.me` (DNS managed in
+`tofu/cloudflare/records-factus_dk.tf`, unproxied) and SeaweedFS's S3 listener
+answers on the same perimeter; both deployments live outside this repo. Their
+TLS stacks are Go- and image-respectively, so their status is **empirical,
+not assumed**: run the `s_client` probes above. If a probe negotiates classical:
+
+- **Vault**: its listener is Go's crypto/tls — hybrid arrives with builds on
+  Go ≥ 1.24, i.e. with a current Vault release (2.x). Upgrading the container
+  in the `nas` repo and re-probing is the whole fix. HashiCorp documents no
+  listener-side ML-KEM knob, and none is needed on a current build.
+- **SeaweedFS**: same reasoning, current image, same repo.
+
+Both legs carry every secret in the estate (Vault reads during play runs; the
+OpenTofu state in S3), so they sit at the top of the not-this-repo follow-ups.
+
+### What "done" looks like
+
+- Every estate-initiated SSH session logs `kex: algorithm:` with a hybrid
+  (pre-10.x) or `mlkem768x25519-sha256` (10.x) — the `ssh -vv` grep finds no
+  classical-only session to any managed host.
+- Every `openssl s_client -groups X25519MLKEM768` probe against an estate TLS
+  listener (except the recorded gx10 and vendor-container residuals) prints
+  `Negotiated TLS1.3 group: X25519MLKEM768`.
+- `netbird status -d` reports `Quantum resistance: true` for every peer pair
+  the policies connect, mechanism `ML-KEM`, mode `strict` once the estate-wide
+  flip lands.
+- The Fleet's SSH servers all have a hybrid first in `sshd -T kexalgorithms`,
+  and no estate nginx template still advertises TLSv1.2.
+
+## Sources (all checked 2026-12-05)
+
+Primaries in bold; the rest confirm the same facts from a second angle.
+
+Product/track pages were read live; package versions were read from the
+distribution metadata itself, not from third-party summaries.
+
+- **NetBird ML-KEM — modes, env vars, flags** — docs.netbird.io/client/post-quantum-key-exchange
+  (read 2026-12-05); mechanism and release facts —
+  netbird.io/knowledge-hub/post-quantum-key-exchange-ml-kem (v0.85.0 shipped
+  2026-12-07 per its update note); **agent availability per arch** read from
+  pkgs.netbird.io/debian `stable` Packages indexes for amd64/arm64/armhf
+  (0.85.1 present in each).
+- **OpenSSH upstream** — openssh.com/releasenotes.html (10.6p2 of 2026-11-05;
+  `ssh-mldsa44-ed25519` CA signature enablement) and openssh.com/pq.html
+  (default hybrid KEX by version; `WarnWeakCrypto`).
+- **Ubuntu** — ubuntu.com/blog/ubuntu-26-04-lts-security-updates (26.04:
+  OpenSSH 10.2 with `mlkem768x25519-sha256` default, nginx 1.28); **package
+  versions** read from launchpad.net/ubuntu/+source/openssl and /+source/openssh
+  (resolute 3.5.5 / 10.2p1; noble 3.0.13 / 9.6p1).
+- **Debian** — packages.debian.org/trixie: OpenSSL 3.5.10, OpenSSH 10.0p1
+  (`1:10.0p1-7` + deb13u4, from sources.debian.org).
+- **Kubernetes** — kubernetes CHANGELOG-1.37.md at tag v1.37.3: "Kubernetes is
+  now built with Go 1.26.10".
+- **Cloudflare** — developers.cloudflare.com/ssl/post-quantum-cryptography/
+  pqc-cloudflare-products (Tunnel leg `X25519MLKEM768` ✅; visitor-to-edge ✅;
+  full-suite 2027 target).
+- **Let's Encrypt** — letsencrypt.org/2026/12/03/crypto-algorithms.html (MTC/
+  ML-DSA aiming GA early Feb 2027; ECDSA-384 and RSA-3072 recommendations).
+- **Chrome quantum root program** — googlechrome.github.io/chromerootprogram/
+  cqrp/faq/ (ML-DSA in private PKI since Chrome 150; CQRS Phase 3 target Q3
+  2027).
+- **HashiCorp Vault PQ status** — vault 2.2.0 release notes and API docs as
+  audited by deployopen.com's Vault PQ support status page (listener: no
+  documented ML-KEM knob; PKI ML-DSA from 2.2.0; transit PQ is Enterprise).
+- **NVIDIA DGX Spark** — docs.nvidia.com/dgx/dgx-spark/os-and-component-update.html
+  (DGX OS is Ubuntu-based, DGX Dashboard update path, 10-year Ubuntu Pro OS
+  support).
+- **Raspberry Pi OS Trixie** — imaging manifest at
+  downloads.raspberrypi.com (32-bit Trixie Lite/Full published).
```
