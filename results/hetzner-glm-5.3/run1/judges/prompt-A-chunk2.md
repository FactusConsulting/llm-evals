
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

# Kubernetes + Development Knowledge Test Suite — Answers

---

## Section 1: Kubernetes (K1–K20)

### K1 — Easy
**Answer:**
A Deployment manages stateless, interchangeable replica pods: pods get random names, any pod can replace any other, and scaling/rolling updates happen in arbitrary order. A StatefulSet manages stateful workloads where pod identity matters: pods get stable, ordinal names (`web-0`, `web-1`, ...), stable network identities via a headless Service, stable per-pod PersistentVolumeClaims via `volumeClaimTemplates`, and ordered (sequential) creation, update, and termination. Use Deployment for web servers/APIs; use StatefulSet for databases, Kafka, Zookeeper, or anything that needs stable identity and storage.

### K2 — Easy
**Answer:**
A ClusterIP Service is assigned a stable virtual IP from the service CIDR. kube-proxy on each node watches the API for Services and their Endpoints (or EndpointSlices — the pods matching the Service's label selector) and programs the node's packet path (iptables, ipvs, or nftables) so that traffic destined for the ClusterIP is DNAT'd to one of the healthy backend pod IPs, load-balanced (round-robin by default). DNS (CoreDNS) resolves `<svc>.<ns>.svc.cluster.local` to the ClusterIP. The ClusterIP is only reachable from inside the cluster.

### K3 — Medium
**Answer:**
- **PersistentVolume (PV):** A cluster-scoped resource representing an actual piece of storage (NFS share, EBS volume, Ceph RBD, local disk, etc.), provisioned either statically by an admin or dynamically by a StorageClass. It describes capacity, access modes, reclaim policy, and the backend driver.
- **PersistentVolumeClaim (PVC):** A namespaced request for storage by a user/pod — "I need 10Gi ReadWriteOnce". The pod mounts the PVC, not the PV directly.
- **StorageClass (SC):** A cluster-scoped template that describes a class of storage and, crucially, names a CSI/in-tree provisioner plus parameters (disk type, IOPS, zone, etc.).

Relation: A PVC references (explicitly or via default) a StorageClass. The control plane's PV controller uses the SC's provisioner to dynamically create a matching PV and binds PVC↔PV 1:1. The pod references the PVC in `volumes[].persistentVolumeClaim.claimName`. On deletion, the PV's `reclaimPolicy` (Delete/Retain) decides the fate of the underlying storage.

### K4 — Medium
**Answer:**
1. `kubectl describe pod <name>` — read the Events at the bottom for scheduler, kubelet, image-pull, and probe messages; check restart count and last state.
2. `kubectl logs <name> --previous` — the previous container instance's stdout/stderr is where the actual crash reason lives (current logs are from the new attempt).
3. Check image and command: wrong `image:` tag, missing binary, wrong `command`/`args`, or entrypoint exiting 0/non-zero immediately. Shell in with `kubectl debug` or an ephemeral container if the image has no shell.
4. Check configuration: missing/invalid ConfigMap, Secret, or env var; missing volume mount; wrong file permissions (runAsUser/fsGroup); DB or dependency unreachable.
5. Check probes: an overly aggressive livenessProbe killing the container before it's ready; too-short `initialDelaySeconds`.
6. Check resources: OOMKilled (exit 137) in `lastState.terminated.reason` means bump `limits.memory`; CPU throttling can also cause probe failures.
7. Check node: `kubectl get events -n <ns>`, node conditions, disk/inode pressure, image pull errors from a broken registry/credential.

### K5 — Medium
**Answer:**
CoreDNS is the in-cluster DNS server (a Deployment in `kube-system` fronted by a Service, usually named `kube-dns`, with ClusterIP `10.96.0.10` by default). Every pod's `/etc/resolv.conf` points at that ClusterIP (via kubelet's `--cluster-dns`). CoreDNS resolves:
- `*.svc.cluster.local` → Service ClusterIPs (and headless Services → pod IPs).
- Pod DNS names under `*.pod.cluster.local`.
- External names via upstream forwarders defined in the Corefile (`forward . /etc/resolv.conf` typically).

If all CoreDNS pods are down, in-cluster DNS resolution fails: new connections that rely on name lookups (to Services or external hostnames) break. Already-established TCP connections keep working because they have resolved IPs. Pods themselves keep running; kube-proxy and direct IP traffic still work. Kubelet's `nodelocaldns` cache (if deployed) can mitigate short CoreDNS outages.

### K6 — Hard
**Answer:**
The scheduler (kube-scheduler) runs a two-phase pipeline for each unscheduled pod:

1. **Filtering (predicates / Filter plugins):** Eliminate nodes that cannot run the pod. Plugins include:
   - `NodeResourcesFit` — node has enough allocatable CPU/memory/ephemeral-storage/extended resources to satisfy the pod's `requests`.
   - `NodeAffinity` / `NodeSelector` — node labels match `nodeSelector`/`nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution`.
   - `TaintToleration` — pod tolerates all `NoSchedule`/`NoExecute` taints on the node.
   - `PodTopologySpread`, `InterPodAffinity` — spread/affinity constraints feasible.
   - `VolumeBinding`, `VolumeZone`, `NodeVolumeLimits` — PVCs can bind and the node is in the right zone and under attach limits.
   - `NodePorts` — requested host ports free.
   - `NodeUnschedulable`, `NodeName` — node is schedulable and (if set) matches `.spec.nodeName`.

2. **Scoring (priorities / Score plugins):** Rank feasible nodes 0–100. Plugins include `NodeResourcesFit` (LeastAllocated/MostAllocated), `InterPodAffinity`, `PodTopologySpread`, `ImageLocality` (prefers nodes that already have the image), `TaintToleration`, and `NodeAffinity` (preferred). Scores are weighted and summed; the highest-scoring node wins (ties broken randomly).

After scoring, the scheduler writes `.spec.nodeName` via a `Bind` call; kubelet on that node takes over and starts the pod. Preemption runs if no node fits and the pod has a high `priorityClass` — lower-priority pods get evicted to make room.

### K7 — Hard
**Answer:**
Scheduling is based on **requests**, not limits. The node has 4 GiB allocatable, 3.5 GiB already requested, leaving 512 MiB. The pod requests 256 MiB, which fits, so the scheduler places it on the node (assuming no other filter fails).

At runtime the pod uses 600 MiB, which exceeds its 512 MiB memory limit. Memory limits are enforced by the kernel cgroup. Memory is incompressible, so the kernel OOM-killer kills the container with exit code 137 and kubelet records `State.Terminated.Reason: OOMKilled`. The pod's `restartPolicy` (default `Always` for Deployment-managed pods) then restarts the container; repeated kills drive it into `CrashLoopBackOff`. Note the node itself is fine — only the offending container is killed, because the cgroup limit scopes the OOM to that container.

### K8 — Hard
**Answer:**
1. **DNS / external LB:** Client resolves the hostname to the public IP of an external load balancer (cloud LB from a `LoadBalancer` Service fronting the ingress controller, or a DNS record pointing at a node IP / MetalLB VIP).
2. **External LB → node:** LB forwards TCP 80/443 to one of the nodes running an ingress-controller pod (via a NodePort or hostPort).
3. **kube-proxy / iptables on the node:** If it's a NodePort, iptables (or IPVS) DNATs the packet from `NODE_IP:NODEPORT` to the ingress controller pod IP on the overlay network (picking one backend from the EndpointSlice).
4. **CNI network:** The packet traverses the pod network (e.g., Cilium, Calico, Flannel) to the ingress controller pod.
5. **NGINX ingress controller:** Terminates TLS (using the Secret referenced by `tls.secretName`), parses `Host:` + path, and matches an `Ingress` rule. The controller has watched the API server and rebuilt its `nginx.conf` (or uses the Lua dynamic upstream) so that each ingress rule maps to an `upstream` block whose servers are the **pod IPs of the backend Service's EndpointSlice** — it bypasses the Service ClusterIP to do its own load balancing and keep-alives.
6. **Upstream selection:** NGINX picks a backend pod IP (round-robin / ewma) and opens a connection directly to `POD_IP:containerPort`.
7. **CNI to backend pod:** Packet is routed across the pod network to the destination node and delivered to the application container's listening socket.
8. **Response:** Flows back through the same path; TLS re-encryption if needed; LB returns bytes to the client.

`Service` + `Endpoints`/`EndpointSlice` are still critical — the ingress controller reads them to know which pod IPs to proxy to — but the actual data path skips the Service ClusterIP and `kube-proxy` DNAT.

### K9 — Medium
**Answer:**
A `NetworkPolicy` is a namespaced resource, enforced by the CNI plugin (Calico, Cilium, etc. — not kube-proxy), that restricts ingress and/or egress traffic to pods matching a `podSelector`.

Default behavior: **if no NetworkPolicy selects a pod, all traffic to and from that pod is allowed** (pods are "non-isolated"). Kubernetes networking is allow-all by default.

As soon as at least one NetworkPolicy selects a pod for a given direction (`policyTypes: [Ingress]` and/or `[Egress]`), that pod becomes **isolated for that direction**: only traffic explicitly permitted by the union of all policies selecting it is allowed; everything else is dropped. Policies are additive — there is no explicit `deny`, you achieve deny by isolating the pod and only allowing what you want. A typical "default deny ingress" policy selects all pods (`podSelector: {}`) with empty `ingress: []`.

### K10 — Medium
**Answer:**
- **RollingUpdate (default):** New ReplicaSet is scaled up and old ReplicaSet is scaled down gradually, bounded by `maxSurge` (extra pods above desired) and `maxUnavailable` (how many can be down). Zero-downtime if the app supports it; old and new versions run simultaneously.
- **Recreate:** The old ReplicaSet is fully scaled to 0, then the new ReplicaSet is scaled up. Causes downtime; no two versions coexist.

Choose `Recreate` when:
- The app cannot tolerate two versions running at once (e.g., a schema migration that is not backward-compatible, or a singleton writer).
- You're using a `ReadWriteOnce` PVC that can only be mounted by one pod at a time.
- Downtime during deploys is acceptable and you want the simplest "stop, start" semantics.

### K11 — Easy
**Answer:**
A namespace is a virtual cluster scope that groups and isolates resources (Pods, Services, ConfigMaps, Secrets, RBAC bindings, quotas). It provides a naming scope (two Deployments named `api` can coexist in different namespaces) and a boundary for RBAC, ResourceQuotas, LimitRanges, and NetworkPolicies. Note: namespaces do not isolate network traffic by default — that requires NetworkPolicies.

Default namespaces in a new cluster:
- `default` — where resources without an explicit namespace land.
- `kube-system` — control-plane and add-on components (CoreDNS, kube-proxy, etc.).
- `kube-public` — world-readable, used for cluster-info.
- `kube-node-lease` — node heartbeat Lease objects.

### K12 — Easy
**Answer:**
`kubectl describe pod <name>` prints a human-readable dump of the pod object plus related events. Unlike `kubectl get pod` (which shows name, ready, status, restarts, age), `describe` additionally shows:
1. The full Events timeline (scheduling, image pull, container start, probe failures, OOMKills).
2. Container details: image, image ID, command/args, ports, environment variables, mounted volumes, resource requests/limits.
3. Current and last termination state (reason, exit code, signal, started/finished timestamps, restart count).
4. Readiness/liveness/startup probe definitions and their current status.
5. Node it's scheduled on, pod IP, QoS class, priority, tolerations, and node selectors.
6. Volumes and the Secrets/ConfigMaps/PVCs they resolve to.

### K13 — Easy
**Answer:**
A ConfigMap is a namespaced API object storing non-sensitive key/value configuration data (strings or binary). A pod can consume it in several ways:

1. **Environment variables:** `envFrom.configMapRef` (import all keys) or `env[].valueFrom.configMapKeyRef` (one key).
2. **Volume mount:** `volumes[].configMap.name` mounted into a path — each key becomes a file whose content is the value. Supports `items` to project specific keys, `defaultMode` for permissions, and automatic updates when the ConfigMap changes (subPath mounts do not auto-update).
3. **Command-line arguments:** via the env-var form above, then referenced in `args` with `$(VAR_NAME)`.
4. **By the kubelet itself:** e.g. the `--pod-manifest-path` static config is not a ConfigMap, but controllers like the kubelet config and kube-proxy consume ConfigMaps directly.

### K14 — Easy
**Answer:**
- **ClusterIP (default):** Allocates a virtual IP reachable only inside the cluster. Used for internal service-to-service communication.
- **NodePort:** Superset of ClusterIP. Additionally opens the same TCP/UDP port (30000–32767 by default) on every node; external traffic to `NODE_IP:NODEPORT` is forwarded by kube-proxy to the Service's ClusterIP and then to a pod.
- **LoadBalancer:** Superset of NodePort. Additionally tells the cloud provider's controller to provision an external load balancer (ELB, GCP LB, Azure LB, MetalLB, etc.) that targets the NodePort on the nodes and exposes a public IP/hostname in `.status.loadBalancer.ingress`.

### K15 — Easy
**Answer:**
A DaemonSet ensures that **one copy of a pod runs on every node** (or every node matching a `nodeSelector`/affinity). New nodes automatically get the pod; removed nodes have it cleaned up. Use it for node-level agents: log shippers (Fluent Bit, Promtail, Alloy), node-exporter, CNI plugins, kube-proxy, CSI node plugins, security agents (Falco). Choose a DaemonSet over a Deployment when the workload is tied to the node itself (needs access to host networking, `/var/log`, `/var/run/docker.sock`, or must be co-located 1:1 with each node), rather than being a scalable application.

### K16 — Medium
**Answer:**
- **Taints** are set on nodes (`kubectl taint nodes <n> key=value:NoSchedule|PreferNoSchedule|NoExecute`) and **repel** pods: only pods with a matching **toleration** can be scheduled (`NoSchedule`), preferred away (`PreferNoSchedule`), or are evicted if already running (`NoExecute`).
- **Node affinity** is set on the **pod** and **attracts** pods to nodes whose labels match, via `requiredDuringSchedulingIgnoredDuringExecution` (hard) or `preferredDuringSchedulingIgnoredDuringExecution` (soft).

Key difference: taints are a **node-driven opt-out** ("keep everyone off me unless they tolerate"), node affinity is a **pod-driven opt-in** ("I want to land on nodes like this"). They're complementary and are typically combined for dedicated nodes.

Practical use cases:
- Taints/tolerations: dedicate GPU nodes with `nvidia.com/gpu=true:NoSchedule` so only GPU workloads land there; mark nodes under maintenance with `NoExecute` to drain them.
- Node affinity: pin a latency-sensitive workload to nodes labeled `topology.kubernetes.io/zone=eu-west-1a` or `node-type=memory-optimized`.

### K17 — Medium
**Answer:**
A Kubernetes **Operator** is a custom controller plus one or more CustomResourceDefinitions (CRDs) that encodes **domain-specific operational knowledge** for a stateful or complex application (databases, message queues, etc.). Users declare desired state via a custom resource (e.g., `kind: PostgresCluster`) and the operator's reconcile loop drives the cluster toward that state — handling provisioning, backups, failover, version upgrades, scaling, and repair automatically.

A **standard controller** reconciles built-in resources (Deployment → ReplicaSets → Pods) and only knows about generic primitives. An **operator** is still a controller, but it:
- Extends the API with CRDs so the app's domain concepts become first-class Kubernetes objects.
- Bundles runbook-style operational logic ("Day 2 ops") into code — e.g. pausing writes, taking a consistent snapshot, rolling a primary.

Problems solved: encoding human SRE knowledge as software, declarative lifecycle management of stateful apps, consistent multi-tenant operation, version/upgrade automation, and self-healing beyond what generic Deployment/StatefulSet offer. Built using the Operator SDK, Kubebuilder, or controller-runtime. Examples: prometheus-operator, cert-manager, etcd-operator, CloudNativePG, Strimzi (Kafka).

### K18 — Hard
**Answer:**
etcd uses the **Raft** consensus algorithm and provides **strong (linearizable) consistency** for reads and writes by default. Every write must be committed to a majority (quorum) of the etcd members (⌊N/2⌋+1): 2 of 3, 3 of 5. Linearizable reads also go through the leader. `kube-apiserver` fronts etcd and offers two read modes: default strong (`ResourceVersion=""`) and cache/quorum-bypassing (`ResourceVersion="0"`, eventually consistent).

**Losing quorum:** If fewer than ⌊N/2⌋+1 members are alive, etcd cannot elect a leader or accept writes. The cluster becomes **read-only from cache** at best: `kube-apiserver` serves stale data from its watch cache, but no new writes, pod scheduling, lease renewals, or controller reconciliations succeed. Existing pods keep running (kubelet works off its local cache), but the control plane is effectively frozen. Node leases eventually expire and the cluster looks degraded.

**Recovery from losing 2 of 3 etcd members permanently:**
1. Stop the remaining etcd member.
2. On the surviving node, take an etcd snapshot (or use the existing data dir) and restore it with `etcdctl snapshot restore <snap> --name <m1> --initial-cluster m1=https://... --initial-cluster-token <new> --initial-advertise-peer-urls https://...` — this creates a **new** single-member cluster from the snapshot (etcd requires `--force-new-cluster` conceptually via the restore).
3. Start etcd with the restored data-dir. You now have a healthy 1-member cluster.
4. Add two fresh members with `etcdctl member add` and bring them online with matching `--initial-cluster-state=existing`, restoring the 3-member quorum.
5. Verify with `etcdctl endpoint health` and `member list`, then confirm `kube-apiserver` is healthy.

Always keep regular etcd snapshots (`etcdctl snapshot save`) — they're the authoritative recovery artifact.

### K19 — Hard
**Answer:**
Kubernetes RBAC authorizes API requests by matching a (subject, verb, resource) tuple against Roles.

- **Role:** Namespaced. Grants verbs (`get`, `list`, `watch`, `create`, `update`, `patch`, `delete`, `deletecollection`) on resources within a single namespace.
- **ClusterRole:** Cluster-scoped. Same shape as Role but applies cluster-wide, and is also the only way to grant permissions on cluster-scoped resources (nodes, PVs, namespaces themselves) or non-resource URLs (`/healthz`).
- **RoleBinding:** Namespaced. Binds a set of subjects (Users, Groups, ServiceAccounts) to a Role **or** a ClusterRole (in which case the ClusterRole's rules apply only within the binding's namespace — a common pattern for reusable role templates).
- **ClusterRoleBinding:** Cluster-scoped. Binds subjects to a ClusterRole cluster-wide.

**Manifests — read-only access to pods and pod logs in namespace `dev` for user `alice`:**

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  namespace: dev
  name: pod-and-log-reader
rules:
  - apiGroups: [""]
    resources: ["pods"]
    verbs: ["get", "list", "watch"]
  - apiGroups: [""]
    resources: ["pods/log"]
    verbs: ["get", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  namespace: dev
  name: alice-pod-and-log-reader
subjects:
  - kind: User
    name: alice
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: pod-and-log-reader
  apiGroup: rbac.authorization.k8s.io
```

### K20 — Hard
**Answer:**
Inside a pod, kubelet writes `/etc/resolv.conf` with a search list and `options ndots:5` (default). Example:

```
search myns.svc.cluster.local svc.cluster.local cluster.local
nameserver 10.96.0.10
options ndots:5
```

The `ndots:N` option tells the resolver: "if the queried name contains **fewer than N dots**, try it as a **relative** name against each search-domain entry **first**, and only fall back to treating it as absolute if none match". With `ndots:5`, a name like `api.github.com` has 2 dots (<5) so the resolver first tries `api.github.com.myns.svc.cluster.local`, `api.github.com.svc.cluster.local`, `api.github.com.cluster.local`, each returning NXDOMAIN, and only then `api.github.com` — each attempt doubled for A + AAAA — yielding 8+ DNS queries per lookup. Under CoreDNS load or transient packet loss, retries stack up and each external lookup can exceed 5 seconds.

**Fixes:**
1. **Fully qualify names** — append a trailing dot (`api.github.com.`) so the resolver treats them as absolute and skips the search list.
2. **Lower ndots** via `dnsConfig` on the pod:

```yaml
spec:
  dnsPolicy: ClusterFirst
  dnsConfig:
    options:
      - name: ndots
        value: "1"
      - name: single-request-reopen
  # Optionally restrict search domains to just what you need:
    searches:
      - myns.svc.cluster.local
```

3. Deploy **NodeLocal DNSCache** to move resolution to a per-node cache, reducing latency and retry cost.
4. On kernels where it helps, add `single-request` or `single-request-reopen` to serialize A/AAAA and avoid the glibc port-reuse conntrack race.

---

## Section 2: Docker/Development (D1–D20)

### D1 — Easy
**Answer:**
- **`git merge`** integrates one branch into another by creating a **merge commit** with two parents, preserving the exact history of both branches. Non-destructive; safe on shared branches.
- **`git rebase`** replays the commits of your branch on top of another base, producing a **linear history** with new commit hashes. It rewrites history.

Avoid rebasing commits that have already been **pushed and shared** with other collaborators — rewriting shared history forces everyone else to reset their branches and causes merge headaches. Rule of thumb: rebase local, private work; merge public, shared branches. Also avoid rebasing when preserving the exact merge topology matters (e.g., audit requirements).

### D2 — Easy
**Answer:**
- **TCP (Transmission Control Protocol):** connection-oriented, reliable, ordered, byte-stream; uses a 3-way handshake (SYN/SYN-ACK/ACK), acknowledgements, retransmission, flow control, and congestion control. Higher overhead, higher latency. Used by HTTP/1.1, HTTPS, SSH, SMTP, FTP.
- **UDP (User Datagram Protocol):** connectionless, unreliable, unordered datagrams; no handshake, no retransmission, no congestion control. Minimal overhead, low latency. Used by DNS, DHCP, NTP, QUIC (HTTP/3), VoIP/RTP, most video streaming.

### D3 — Medium
**Answer:**
A **race condition** occurs when the correctness of a program depends on the non-deterministic ordering or interleaving of concurrent operations on shared state. Two threads reading, modifying, and writing the same variable without synchronization can lose updates.

Concrete example in Go:

```go
var counter int
var wg sync.WaitGroup
for i := 0; i < 1000; i++ {
    wg.Add(1)
    go func() {
        defer wg.Done()
        counter++ // read-modify-write, not atomic
    }()
}
wg.Wait()
fmt.Println(counter) // often < 1000
```

`counter++` compiles to load → add → store. Two goroutines can load the same value, each increment to N+1, and both store N+1, losing one increment. Fix with a `sync.Mutex`, `atomic.AddInt64`, or a channel — anything that serializes access. (Run with `go run -race` to detect.)

### D4 — Medium
**Answer:**
- **Symmetric encryption:** same shared secret key encrypts and decrypts (AES, ChaCha20). Very fast, suitable for bulk data, but requires a secure way to share the key.
- **Asymmetric (public-key) encryption:** a keypair where the public key encrypts and only the matching private key decrypts (RSA, ECDH/ECDSA, Ed25519). Solves key distribution but is orders of magnitude slower.

**TLS combines both:**
1. Handshake uses **asymmetric** cryptography: the server presents an X.509 certificate containing its public key, signed by a CA. The client verifies the chain. The client and server then perform a key-exchange (ECDHE) to derive a shared secret without ever sending it on the wire — the asymmetric keys authenticate the exchange and (historically) encrypted the pre-master secret.
2. Once both sides have derived matching symmetric session keys, the bulk record layer uses **symmetric** encryption (AES-GCM or ChaCha20-Poly1305) for the actual application data — fast and cheap.

So: asymmetric for authentication + key agreement, symmetric for bulk data.

### D5 — Medium
**Answer:**
A Docker image is built as an ordered stack of **read-only layers**, one per image-building instruction (`FROM`, `RUN`, `COPY`, `ADD`). Each layer is a filesystem diff; containers add a thin read-write layer on top via an overlay filesystem (overlay2). Layers are content-addressed and shared between images.

Docker's build cache reuses a layer when the instruction and its inputs (file contents for `COPY`, the literal command for `RUN`, etc.) are identical to a previous build. If any layer's inputs change, that layer **and every layer after it** is invalidated and rebuilt.

**Dockerfile best practices that fall out of this:**
- Order instructions from **least to most frequently changing** so expensive layers (apt-get, package installs) stay cached.
- Copy dependency manifests (`package.json`, `go.mod`, `requirements.txt`) and install deps **before** copying your source, so source changes don't invalidate the dependency layer.
- Combine related `RUN` commands in one layer (`&&`) and clean up in the same layer (`rm -rf /var/lib/apt/lists/*`) so cleanup actually shrinks the image.
- Use `.dockerignore` to keep unrelated files out of the build context so they don't bust the cache.
- Use multi-stage builds to discard toolchains from the final image.
- Pin base images by digest for deterministic caching.

### D6 — Medium
**Answer:**
1. **Reproduce + scope:** Is every call 503, or only some? From one client or many? Which endpoint(s)? Add a request ID and curl the endpoint directly to bypass the SDK.
2. **Logs on the server:** application logs, access logs, and load-balancer/ingress logs for the failing requests — 503 from an ingress/LB often means "no healthy upstream", from the app often means "overloaded / shedding".
3. **Health and readiness:** are some backend instances failing readiness probes? `kubectl get pods`, `get endpoints`, ALB target health.
4. **Resource + saturation (USE method):** CPU, memory, file descriptors, DB connection pool, thread pool, event loop lag — 503 often correlates with a saturated pool timing out.
5. **Dependencies:** DB, cache, downstream APIs. Check their latency and error rates; circuit breakers tripping produce 503.
6. **Recent changes:** last deploy, config change, feature flag, traffic spike, cron job? Correlate the start of the 503s on a dashboard.
7. **Network path:** DNS, TLS handshake failures, keepalive timeouts, MTU/PMTUD, connection resets at the LB. `kubectl exec` + `curl -v` from inside the cluster vs. from outside.
8. **Rate limits / auth:** some gateways return 503 on throttling; check rate-limit metrics and WAF rules.

Order: start with logs + scope (cheap, narrows the space), then saturation and dependencies (most common cause), then recent changes, then network.

### D7 — Hard
**Answer:**
The **CAP theorem** (Brewer) states that a distributed data store can provide at most **two** of the following three guarantees in the face of a network partition:
- **Consistency (C):** every read sees the most recent successful write (linearizability).
- **Availability (A):** every request receives a non-error response (not necessarily the latest data).
- **Partition tolerance (P):** the system keeps operating despite arbitrary packet loss/delays between nodes.

Since partitions are unavoidable in real networks, the real choice during a partition is **CP vs. AP**.

- **CP example — etcd / ZooKeeper / Google Spanner / HBase:** during a partition, the minority side refuses writes (and often reads) to preserve consistency. etcd uses Raft: no quorum → no progress. You lose availability on the minority partition but never see stale or divergent data. This is why etcd backs Kubernetes — the control plane needs a single source of truth.
- **AP example — Cassandra / DynamoDB (tunable) / Riak / DNS:** during a partition, every node keeps accepting reads and writes. Replicas may diverge; conflicts are reconciled later (last-write-wins, vector clocks, CRDTs, read-repair). You get continuous availability at the cost of potentially stale or conflicting reads. Suitable for shopping carts, social feeds, metrics ingestion.

Modern systems are usually tunable: Cassandra and Dynamo let you pick per-request consistency levels; Spanner leans CP but uses TrueTime to minimize availability loss.

### D8 — Medium
**Answer:**
- **Vertical scaling (scale up):** give a single machine more resources — bigger CPU, more RAM, faster disk. Simple, no code changes, but bounded by hardware limits, expensive per unit capacity, and the single machine remains a single point of failure.
- **Horizontal scaling (scale out):** add more machines/instances and distribute load across them. Effectively unlimited ceiling, better fault tolerance, but requires the architecture to support it.

**Architectural patterns that enable horizontal scaling:**
- **Stateless services:** move session/state out of the process (into Redis, a DB, or JWTs) so any instance can handle any request; put a load balancer in front.
- **Sharding / partitioning:** split data by key range or hash across nodes (Cassandra, MongoDB, Kafka partitions).
- **Replication + read replicas:** scale read traffic by fanning out to replicas.
- **Message queues / event-driven architecture:** decouple producers from consumers so you can scale workers independently (Kafka, RabbitMQ, SQS).
- **Caching tiers:** Redis/Memcached/CDN offload hot reads from the backend.
- **CQRS / microservices:** isolate bounded contexts so each can scale on its own resource profile.
- **Consistent hashing / distributed hash tables:** allow adding/removing nodes without massive rebalancing.

### D9 — Easy
**Answer:**
An environment variable is a named string held in a process's environment block, inherited by child processes. Programs read them (e.g., `PATH`, `HOME`, `LANG`) to discover configuration without hard-coding it.

Set one for the current shell: `export FOO=bar`.

To persist across **shell sessions** on Linux, append the export to a shell startup file:
- Bash interactive login: `~/.bash_profile` or `~/.profile`.
- Bash interactive non-login (most terminal emulators): `~/.bashrc`.
- Zsh: `~/.zshrc` (or `~/.zshenv` for every zsh invocation).
- System-wide: `/etc/environment` (simple `KEY=value`, no `export`) or a file in `/etc/profile.d/`.

For graphical sessions / systemd user services, `~/.config/environment.d/*.conf` or `systemctl --user set-environment` may also be needed.

### D10 — Easy
**Answer:**
**JSON (JavaScript Object Notation)** is a lightweight data-interchange format with a strict grammar: objects (`{}`), arrays (`[]`), strings, numbers, booleans, and `null`. No comments, no trailing commas, keys must be double-quoted strings.

**YAML (YAML Ain't Markup Language)** is a human-friendly superset (in practice) of JSON that uses indentation for structure, supports comments (`#`), multi-line strings, anchors/aliases (`&a`, `*a`), and multiple documents per file (`---`).

**Advantages:**
- JSON: unambiguous, machine-parseable grammar; native in JavaScript; ubiquitous in HTTP APIs; fast to parse.
- YAML: much more readable for humans, supports comments, better for configuration files and Kubernetes/Ansible/CI manifests.

### D11 — Easy
**Answer:**
A **REST (Representational State Transfer) API** exposes resources over HTTP using URLs (`/users/123`) and standard HTTP verbs, typically exchanging JSON. It's stateless (each request carries all needed context) and follows conventions around resource naming, status codes, and HATEOAS (optional).

- **GET** — retrieve a resource. Safe (no side effects) and idempotent.
- **POST** — create a new resource (or invoke a non-idempotent action). Not idempotent: repeating may create duplicates.
- **PUT** — replace/upsert a resource at a known URL with the full representation. Idempotent.
- **DELETE** — remove the resource. Idempotent.

(PATCH exists for partial updates.)

### D12 — Easy
**Answer:**
**Version pinning** means specifying exact versions of your dependencies (and ideally of transitive dependencies via a lockfile) rather than relying on ranges like `^1.2.0` or `latest`. Examples: `requests==2.31.0` in `requirements.txt`, `package-lock.json` / `yarn.lock`, `go.sum`, `Gemfile.lock`, `Cargo.lock`, image digests (`@sha256:...`) in Dockerfiles.

It matters for **reproducible builds** because without pinning, two builds of the same commit — performed on different days or machines — can resolve to different versions, producing different artifacts, introducing surprise breakage, security regressions, or bugs that can't be bisected. Pinning guarantees bit-for-bit (or at least semantically) identical dependency closures, making builds deterministic, debuggable, auditable, and safe to re-run for security patches or rollbacks.

### D13 — Easy
**Answer:**
- **Compiled language:** source code is translated ahead-of-time into machine code (or another low-level form) by a compiler; the resulting binary runs directly on the CPU. Generally faster at runtime, catches more errors at build time, but build step required. Examples: **C, C++, Rust, Go**.
- **Interpreted language:** source code is executed directly by an interpreter at runtime, one statement at a time, without a prior native-code build. Faster iteration, more dynamic, but slower execution. Examples: **Python, Ruby, JavaScript (in the browser historically), Bash**.

The line is blurry: Java and C# compile to bytecode executed by a VM with JIT; modern JavaScript engines (V8) JIT-compile; Python compiles to `.pyc` bytecode. The key distinction is whether translation to machine code happens ahead of time or at runtime.

### D14 — Medium
**Answer:**
A **reverse proxy** sits in front of one or more backend servers and receives client requests on their behalf, then forwards them to the appropriate backend. Clients talk to the proxy as if it were the origin and usually don't know backends exist. A **forward proxy** sits in front of clients and forwards their outgoing requests to arbitrary servers on the internet; the proxy represents the client side.

Reverse proxy responsibilities: TLS termination, load balancing, caching, compression, request routing based on Host/path, authentication, rate limiting, WAF, centralized logging, hiding backend topology. Forward proxy responsibilities: egress control, content filtering, caching for a set of clients, anonymity (Tor), corporate internet access policy.

**Common reverse proxy servers:**
- **NGINX** — high-performance HTTP(S) reverse proxy / load balancer; common as a Kubernetes ingress controller terminating TLS and routing to Services.
- **HAProxy** — battle-tested TCP/HTTP load balancer; great for high-throughput L4/L7 load balancing in front of stateful services like databases or SMTP.
- (Also: Envoy, Traefik, Caddy, AWS ALB, Cloudflare.)

### D15 — Medium
**Answer:**
A **deadlock** is a state in which a set of processes/threads are each blocked waiting for a resource held by another in the set, so none can make progress.

The four **Coffman conditions**, all of which must hold simultaneously:
1. **Mutual exclusion** — at least one resource must be held in a non-shareable mode (only one holder at a time).
2. **Hold and wait** — a process holding at least one resource is waiting to acquire additional resources that are currently held by other processes.
3. **No preemption** — resources cannot be forcibly taken from the processes holding them; they must be released voluntarily.
4. **Circular wait** — there exists a set of processes {P1, P2, ..., Pn} such that P1 waits for a resource held by P2, P2 waits for P3, ..., Pn waits for P1.

Break any one condition to prevent deadlock: enforce a global lock ordering (breaks circular wait), use try-lock with back-off (breaks hold-and-wait / no-preemption), or reduce shared mutability.

### D16 — Hard
**Answer:**
**Eventual consistency** is a liveness guarantee: if no new writes are made to a given item, **eventually** all replicas will converge on the same value. It says nothing about how long "eventually" is; in between, reads may be stale or divergent.

**Cassandra** is eventually consistent with **tunable consistency** — every read and write specifies a consistency level that controls how many replicas must acknowledge the operation before it's considered successful. Core levels (assuming replication factor RF):
- `ONE`, `TWO`, `THREE` — N replicas must respond.
- `QUORUM` — ⌈RF/2⌉+1 replicas.
- `LOCAL_QUORUM` — quorum within the local datacenter.
- `EACH_QUORUM` — quorum in every datacenter.
- `ALL` — every replica.
- `ANY` (writes only) — at least one node, possibly a hinted handoff coordinator.
- `LOCAL_ONE`, `SERIAL` / `LOCAL_SERIAL` (for lightweight transactions / Paxos).

**Read-after-write (strong) consistency** in Cassandra is achieved when `R + W > RF` — the read and write quorums overlap by at least one replica, so any read is guaranteed to see at least one node that has the latest write. The canonical recipe is `QUORUM` reads + `QUORUM` writes (R=W=⌈RF/2⌉+1 → R+W > RF). In multi-DC, use `LOCAL_QUORUM` for both.

Additionally, Cassandra uses **read repair** (sync/async), **hinted handoff** (buffered writes for down nodes), and periodic **anti-entropy repair** (`nodetool repair`, Merkle trees) to converge replicas over time. For true linearizable operations (compare-and-set), Cassandra offers **lightweight transactions** using Paxos (`SERIAL`/`LOCAL_SERIAL` consistency), at a significant performance cost.

### D17 — Hard
**Answer:**
**mTLS (mutual TLS)** is TLS where **both** sides present and verify X.509 certificates, so the server authenticates the client **and** the client authenticates the server. Standard TLS only authenticates the server.

**Handshake (TLS 1.3, simplified):**
1. **ClientHello:** client sends supported TLS versions, cipher suites, a random nonce, its key-share (ECDHE public keys), SNI, and extensions.
2. **ServerHello:** server picks the version and cipher, sends its random nonce and its key-share. Both sides now derive the handshake traffic secret via ECDHE; subsequent handshake messages are encrypted (`EncryptedExtensions` comes first).
3. **Server `CertificateRequest`:** server asks the client for a cert, optionally constraining acceptable CAs / signature algorithms. This is what turns the handshake into mTLS. In TLS 1.3 it precedes the server's own certificate.
4. **Server `Certificate`:** server sends its X.509 certificate chain.
5. **Server `CertificateVerify`:** server signs a transcript hash with its certificate's private key — proves it **owns** the private key matching the cert.
6. **Server `Finished`:** MAC over the handshake transcript.
7. **Client `Certificate`:** client sends its X.509 cert chain.
8. **Client `CertificateVerify`:** client signs the transcript hash with its private key, proving possession.
9. **Client `Finished`:** MAC over the transcript.
10. Both sides derive application traffic secrets and switch to encrypted application data.

Each side verifies the other's certificate chain against a trusted CA bundle (for mTLS this is typically a **private CA** specific to the fleet), checks validity period, SAN/CN, revocation (CRL/OCSP), and the `CertificateVerify` signature.

**Where mTLS is used in infrastructure:**
- **Service mesh** (Istio, Linkerd, Consul Connect) — automatic pod-to-pod encryption and identity.
- **Kubernetes control plane** — kubelet ↔ apiserver, apiserver ↔ etcd, controller-manager, scheduler all use mTLS with certs issued by the cluster CA.
- **Zero-trust networks** — SPIFFE/SPIRE identities, BeyondCorp-style internal services.
- **High-security APIs** — banking, healthcare, B2B webhooks where API key alone is insufficient.
- **IoT / device provisioning** — each device ships with its own client cert.

### D18 — Hard
**Answer:**
A **hash table** maps keys to values by applying a **hash function** to the key to get an integer, then taking it modulo the table size (or masking against `size-1` for power-of-two tables) to pick a **bucket** in an underlying array. The value is stored in that bucket. A good hash function distributes keys uniformly.

Because the range of the hash modulo size is smaller than the key space, **collisions** — two keys mapping to the same bucket — are inevitable. Two classic resolution strategies:

- **Separate chaining:** each bucket holds a secondary data structure (linked list, dynamic array, or a small tree — Java's `HashMap` switches to a red-black tree after a threshold). On collision, append to the bucket's chain. Simple; degraded buckets only hurt locally; tolerates high load factors.
- **Open addressing:** all entries live in the main array. On collision, probe for the next free slot using a deterministic sequence — **linear probing** (`h+1, h+2, ...`), **quadratic probing** (`h+1, h+4, h+9, ...`), or **double hashing** (`h + i*h2(k)`). Better cache locality, no pointer overhead, but suffers from primary/secondary clustering and requires keeping the load factor well below 1 (typically ≤0.7); deletions need tombstones.

To keep operations fast, hash tables **rehash** (double the array and re-insert) when the load factor exceeds a threshold. Most implementations also randomize the hash seed to defeat hash-flooding attacks.

**Complexity** (n entries, load factor α bounded by a constant):

| Operation | Average | Worst case |
|-----------|---------|------------|
| Insert    | O(1)    | O(n)       |
| Lookup    | O(1)    | O(n)       |
| Delete    | O(1)    | O(n)       |

Worst case O(n) happens when all keys collide into a single bucket (pathological hash function or adversarial input). Java's tree-binning reduces that to O(log n).

### D19 — Hard
**Answer:**
The **circuit breaker** pattern (popularized by Michael Nygard / Hystrix) wraps calls to a remote dependency and trips "open" when the dependency is unhealthy, short-circuiting subsequent calls so the caller fails fast instead of piling up threads on a dying downstream. This prevents **cascade failures** where one slow service saturates thread/connection pools upstream and takes down a whole chain of services.

**Three states:**
- **Closed:** normal operation. Every call is forwarded to the downstream. The breaker counts failures (errors, timeouts, 5xx) in a rolling window. If the failure rate or count crosses a threshold, it trips to **open**.
- **Open:** calls short-circuit immediately with a failure (or a fallback), without touching the downstream. A timer runs (e.g., 30 s "open timeout") so the downstream gets breathing room.
- **Half-open:** when the timer expires, a limited number of trial calls are allowed through. If they succeed, the breaker **closes**; if they fail, it returns to **open** and the timer restarts.

**Relationship to retries and exponential backoff:**
- **Retries** handle *transient* failures (one bad packet, one slow TCP handshake). Without a breaker, naive retries can amplify load on a struggling downstream — a known "retry storm" cascade.
- **Exponential backoff + jitter** spaces retries so clients don't synchronize hammer a recovering service.
- A **circuit breaker** caps the blast radius: once the breaker opens, no retries run at all until the open timer expires. Breakers and retries are complementary: retry a few times with backoff for transient blips, but let the breaker kill the traffic entirely when the downstream is genuinely down. In practice you combine breaker + bounded retries + jittered exponential backoff + timeout + bulkhead (isolated thread/connection pools).

### D20 — Hard
**Answer:**
- **Optimistic concurrency control (OCC):** assume conflicts are rare. Transactions read without acquiring locks, do their work, and at commit time check whether any of the rows they read have been modified by another transaction. If yes, the transaction is aborted and retried. Implemented via a **version column** (row versioning / MVCC) or timestamp.
- **Pessimistic concurrency control (PCC):** assume conflicts are common. Lock the rows you plan to modify as soon as you read them, so no one else can change them until you commit or roll back. Implemented via `SELECT ... FOR UPDATE` (or `FOR SHARE`) and explicit row/table locks.

**When to choose which:**
- **Optimistic:** short read-heavy transactions, low contention, web apps with many users viewing and few updating the same row, long user-think-time workflows where holding a lock would be expensive (wiki edits with "someone else modified this record" detection). Cheaper: no lock manager overhead, high throughput when conflicts are rare.
- **Pessimistic:** high-contention write paths where retrying is costly (long transactions with lots of work), or where conflict detection is hard (multiple coordinated updates, money transfers). Simpler semantics: you block and wait rather than replay.

**Concrete examples:**

Optimistic (row versioning, e.g., Postgres):

```sql
-- table: UPDATE accounts SET balance = 100, version = version + 1
--        WHERE id = 42 AND version = 7;
-- if rowcount == 0, someone else beat us; re-read, recompute, retry.
```

ORMs like Hibernate and JPA implement this via `@Version` fields. Elasticsearch uses `if_seq_no` / `if_primary_term` for the same purpose.

Pessimistic (PostgreSQL / MySQL InnoDB):

```sql
BEGIN;
SELECT balance FROM accounts WHERE id = 42 FOR UPDATE; -- row lock acquired
-- other transactions touching id=42 block here until we commit
UPDATE accounts SET balance = balance - 50 WHERE id = 42;
COMMIT;
```

`FOR UPDATE` takes an exclusive row lock; `FOR SHARE` takes a shared lock allowing other readers but blocking writers. Use it when you need to read a row, compute something, and update it atomically without the risk of a lost update.


---

## Questions you are scoring

Answer all 40 questions below. Label each answer with its question ID. Be thorough but concise.

## Kubernetes (20 questions)

K1 — Easy: What is the difference between a Deployment and a StatefulSet?

K2 — Easy: How does a Kubernetes Service of type ClusterIP route traffic to pods?

K3 — Medium: Explain the difference between a PersistentVolume, a PersistentVolumeClaim, and a StorageClass. How do they relate?

K4 — Medium: A pod is stuck in CrashLoopBackOff. Describe your troubleshooting steps (at least 4 distinct checks).

K5 — Medium: What is the role of CoreDNS in a Kubernetes cluster? What happens to DNS resolution if the CoreDNS pods are down?

K6 — Hard: Explain how the Kubernetes scheduler decides which node to place a pod on. Cover: filtering, scoring, and at least 3 specific factors it considers.

K7 — Hard: You have a pod with requests.memory: 256Mi and limits.memory: 512Mi. The node has 4GB RAM with 3.5GB already requested. Will the pod be scheduled? What happens if it actually uses 600Mi at runtime?

K8 — Hard: Explain the full lifecycle of a request hitting a Kubernetes Ingress backed by an NGINX ingress controller, all the way to the application pod. Include at least: external LB, ingress controller, Service, Endpoints, kube-proxy/iptables.

K9 — Medium: What is a NetworkPolicy? If no NetworkPolicy exists in a namespace, what is the default behavior? What happens when you apply one that selects certain pods?

K10 — Medium: Explain the difference between RollingUpdate and Recreate deployment strategies. When would you choose Recreate?

K11 — Easy: What is a Kubernetes namespace, and what are the default namespaces created in a new cluster?

K12 — Easy: What is `kubectl describe pod <name>` used for? Name at least 3 pieces of information it shows that `kubectl get pod` does not.

K13 — Easy: What is a ConfigMap, and how can a pod consume it? Name at least two different methods.

K14 — Easy: What is the difference between a Service of type ClusterIP, NodePort, and LoadBalancer?

K15 — Easy: What is a DaemonSet, and when would you use one instead of a Deployment?

K16 — Medium: What are taints and tolerations? How do they differ from node affinity, and give a practical use case for each?

K17 — Medium: Explain what a Kubernetes Operator is. How does it differ from a standard controller, and what problems does the Operator pattern solve?

K18 — Hard: Explain the etcd consistency model used by Kubernetes. What happens to the cluster if the etcd quorum is lost? How do you recover from a situation where 2 out of 3 etcd nodes are permanently lost?

K19 — Hard: Describe how Kubernetes RBAC works. Explain the relationship between Role, ClusterRole, RoleBinding, and ClusterRoleBinding. A developer needs read-only access to pods and logs in a single namespace — write the RBAC manifests.

K20 — Hard: You notice pod DNS resolution is slow (>5s) for external domains. Explain how ndots in /etc/resolv.conf inside a pod causes excessive DNS queries, and how you would fix it using dnsConfig in the pod spec.

## Development (20 questions)

D1 — Easy: What is the difference between git rebase and git merge? When should you avoid rebasing?

D2 — Easy: Explain the difference between TCP and UDP. Name 2 protocols that use each.

D3 — Medium: What is a race condition? Give a concrete example in any language.

D4 — Medium: Explain the difference between symmetric and asymmetric encryption. How are both used together in TLS?

D5 — Medium: What is a container image layer? How does layer caching affect Dockerfile best practices?

D6 — Medium: You have a REST API returning HTTP 503 intermittently. Describe at least 4 things you would check, and in what order.

D7 — Hard: Explain the CAP theorem. Give a real-world example of a system that chooses CP over AP, and one that chooses AP over CP.

D8 — Medium: What is the difference between horizontal and vertical scaling? What architectural patterns enable horizontal scaling?

D9 — Easy: What is an environment variable? How do you set one that persists across shell sessions on Linux?

D10 — Easy: What is JSON, and how does it differ from YAML? Name one advantage of each format.

D11 — Easy: What is a REST API? Explain the difference between GET, POST, PUT, and DELETE HTTP methods.

D12 — Easy: What is version pinning in dependency management, and why is it important for reproducible builds?

D13 — Easy: What is the difference between a compiled language and an interpreted language? Give two examples of each.

D14 — Medium: Explain what a reverse proxy is and how it differs from a forward proxy. Name two common reverse proxy servers and a use case for each.

D15 — Medium: What is a deadlock? What four conditions (Coffman conditions) must hold simultaneously for a deadlock to occur?

D16 — Hard: Explain the concept of eventual consistency. How do distributed databases like Cassandra handle read-after-write consistency, and what tunable consistency levels exist?

D17 — Hard: What is mTLS (mutual TLS)? Explain the full handshake process, including how both client and server authenticate each other. Where is mTLS commonly used in infrastructure?

D18 — Hard: Explain how a hash table works internally, including collision resolution strategies (chaining vs. open addressing). What is the time complexity for insertion, lookup, and deletion in average and worst cases?

D19 — Hard: What is a circuit breaker pattern in microservices? Explain its three states (closed, open, half-open) and how it prevents cascade failures. How does it relate to retry policies and exponential backoff?

D20 — Hard: Explain the difference between optimistic and pessimistic concurrency control in databases. When would you choose each? Give a concrete example using database features (e.g., row versioning, SELECT FOR UPDATE).


---

## Model response to score

# Kubernetes

**K1 — Deployment vs StatefulSet**
A **Deployment** manages stateless, interchangeable replicas via ReplicaSets — pods have random hash-suffixed names, no guaranteed ordering, and shared identity. A **StatefulSet** manages pods that need stable identity: pods get predictable ordinal names (`db-0`, `db-1`), ordered startup/shutdown, a stable per-pod DNS name via a headless Service, and dedicated persistent storage via `volumeClaimTemplates` (PVC `db-data-db-0` sticks to pod `db-0` across reschedules). Use StatefulSets for databases, Kafka, ZooKeeper, Cassandra — anything where replicas are not fungible.

**K2 — ClusterIP routing**
A ClusterIP Service gets a virtual IP from the service CIDR — no interface or process owns it. kube-proxy on every node watches Services and Endpoints/EndpointSlices and programs iptables (or IPVS) rules. A packet sent to the ClusterIP hits the `KUBE-SERVICES` chain, is matched by service/port, and is **DNAT'd to a healthy pod IP** (random/probability-based selection, or consistent hashing with IPVS), then routed normally to the pod. Not-ready pods are removed from the endpoint list, so traffic only goes to pods passing readiness probes.

**K3 — PV, PVC, StorageClass**
- **PersistentVolume (PV)**: the actual storage resource, cluster-scoped — provisioned statically by an admin or dynamically by a provisioner.
- **PersistentVolumeClaim (PVC)**: the user's namespaced request ("I need 10Gi, ReadWriteOnce"). The control plane binds it to a matching PV.
- **StorageClass**: a template describing *how* to provision storage dynamically — provisioner (e.g., `ebs.csi.aws.com`), parameters (e.g., `gp3`), reclaim policy, binding mode.

Relationship: a PVC that names a `storageClassName` triggers dynamic provisioning → the provisioner creates a PV → the PV auto-binds to the PVC → the pod mounts the PVC. Without a StorageClass, PVCs bind only to pre-provisioned PVs (or the cluster's default StorageClass).

**K4 — CrashLoopBackOff troubleshooting**
1. `kubectl logs <pod> --previous` — see why the *last* container instance died (often the smoking gun).
2. `kubectl describe pod <pod>` — check Events, last State, and **exit code**: 137 = OOMKilled, 1 = app error, 143 = SIGTERM.
3. If OOMKilled: compare actual memory usage vs `limits.memory` — raise the limit or fix a leak.
4. Check **liveness probe** misconfiguration (probe kills the app before it finishes starting; look for probe failure events and consider a startupProbe).
5. Verify the container command/args, image tag, and entrypoint — a bad command exits immediately.
6. Verify mounted ConfigMaps/Secrets exist and are well-formed; check app logs for failed dependencies (DB unreachable from inside the cluster).

**K5 — CoreDNS**
CoreDNS is the cluster's DNS server (runs as a Deployment, exposed as the `kube-dns` Service). It resolves Service names (`svc.ns.svc.cluster.local`), pod records, SRV records for port discovery, and forwards external queries to upstream resolvers. If CoreDNS pods are down: **all new DNS lookups fail** — service-to-service calls by name break, external domain resolution breaks, and anything resolving hostnames at startup will fail. Existing connections and cached results keep working briefly. The control plane itself is unaffected (it talks to etcd/the API server directly, not via DNS), and running pods continue — but the cluster is effectively broken for name-based discovery until CoreDNS recovers.

**K6 — Scheduling: filtering and scoring**
The scheduler runs in two phases (implemented as plugins in the scheduling framework):
1. **Filtering (predicates)** — eliminate infeasible nodes: resource fit (pod's CPU/memory/GPU requests vs node allocatable), node name/label selectors and node affinity, **taints/tolerations**, hostPort conflicts, node conditions (disk/memory/PID pressure, unschedulable, not-ready), volume constraints (zone topology, attach limits), and inter-pod affinity/anti-affinity.
2. **Scoring (priorities)** — rank feasible nodes and pick the highest total (weighted) score. Specific factors: **LeastRequested / NodeResourcesFit** (bin-packing onto emptier nodes), **BalancedResourceAllocation** (even CPU/memory utilization), **ImageLocality** (prefer nodes that already have the image pulled), preferred node affinity, inter-pod (anti-)affinity, **PodTopologySpread** (even spread across zones/hosts), and TaintToleration scoring (prefer nodes with fewer untolerated taints). Ties are broken randomly; the result is written to etcd via the API server as a `binding`.

**K7 — Scheduling and OOM**
Scheduling is based on **requests**, not actual usage: 3.5Gi requested + 256Mi request = ~3.75Gi ≤ 4Gi allocatable, so **yes, the pod will be scheduled** (assuming allocatable is ~4Gi; real allocatable is slightly lower due to system reservations, but it fits here). At runtime, 600Mi exceeds the 512Mi limit → the cgroup memory limit is hit → the kernel OOM killer terminates the process → the container shows **OOMKilled (exit code 137)** and is restarted per the restart policy, with exponential backoff if it keeps happening.

**K8 — Ingress request lifecycle**
1. Client resolves the domain to the **external load balancer** IP (provisioned by the `ingress-nginx-controller` Service of type LoadBalancer).
2. The LB forwards to a node's **NodePort** (e.g., 30080/30443).
3. **kube-proxy iptables/IPVS rules** for the controller Service DNAT the traffic to an ingress-controller pod.
4. The **NGINX controller** (which watches Ingress resources) matches Host header + path against its loaded rules to pick the backend Service.
5. It queries that Service's **Endpoints/EndpointSlices** for ready pod IPs.
6. NGINX proxies **directly to the pod IP:port**, bypassing the Service VIP and kube-proxy (this is controller-specific but standard for NGINX).
7. The app pod processes the request; the response returns along the same path. Health checks, TLS termination, and rewrites happen at the controller.

**K9 — NetworkPolicy**
A NetworkPolicy is a namespaced object that selects pods (via `podSelector`) and defines allowed `ingress`/`egress` traffic (by pod/namespace selectors, IP blocks, ports). **Default behavior with no policy: all traffic is allowed** (open). When you apply a policy that selects certain pods, those pods become **isolated in the directions the policy specifies** — any traffic not explicitly allowed by a rule is dropped. Pods not selected by any policy remain fully open. Note: it requires a CNI that enforces policies (Calico, Cilium, etc.); otherwise the policy is silently ignored.

**K10 — RollingUpdate vs Recreate**
**RollingUpdate** replaces old pods with new ones gradually, controlled by `maxSurge`/`maxUnavailable` — zero downtime, but old and new versions coexist (requires N-1 compatibility). **Recreate** kills *all* old pods first, then creates new ones — there is a hard downtime window. Choose Recreate when two versions cannot run simultaneously: an app holding an exclusive lock on an external resource, `hostPort` conflicts, a data migration requiring a single writer, or dev environments where you don't want the resource cost of overlap.

**K11 — Namespaces**
A namespace is a virtual cluster boundary for scoping resource names, RBAC, quotas, and policies. A fresh cluster has four: **`default`** (user workloads), **`kube-system`** (control plane components and addons like CoreDNS, kube-proxy, CNI), **`kube-public`** (publicly readable resources, e.g., cluster info), and **`kube-node-lease`** (node heartbeat Lease objects).

**K12 — `kubectl describe pod`**
It shows the full pod detail including events and state history. Three+ things `get pod` doesn't show:
1. **Events** — scheduling decisions, image pull failures, probe failures, volume mount issues.
2. **Last state / exit code / reason** (e.g., `OOMKilled`, exit 137) and restart details.
3. **Probe definitions, resource requests/limits, QoS class, volumes and mounts, tolerations, node selectors, and the assigned node.**
(`get pod` shows only name, ready count, phase, restarts, age.)

**K13 — ConfigMap**
A ConfigMap is an API object holding non-confidential configuration as key-value pairs, decoupling config from image code. Consumption methods:
1. **Environment variables** — `env: valueFrom: configMapKeyRef` or `envFrom` (all keys).
2. **Volume-mounted files** — mount the ConfigMap as a volume; each key becomes a file (supports hot reload, unlike env vars).
3. Argument/command expansion via `$(KEY)`, or consumption by operators/CRDs.

**K14 — ClusterIP vs NodePort vs LoadBalancer**
- **ClusterIP**: virtual IP reachable only from inside the cluster.
- **NodePort**: ClusterIP **plus** a static port (30000–32767) opened on every node's IP — external clients can hit `nodeIP:nodePort`.
- **LoadBalancer**: NodePort **plus** the cloud provider provisions an external LB with a public IP; traffic flows LB → nodes:nodePort → pods. Each is a superset of the previous.

**K15 — DaemonSet**
A DaemonSet runs exactly one pod per (matching) node, automatically adding pods when nodes join and garbage-collecting them when nodes leave. Use it instead of a Deployment for **node-level agents**: log collectors (Fluentd, Filebeat), monitoring (node-exporter, Datadog agent), security agents, storage daemons (Ceph), and networking (kube-proxy, CNI plugins). A Deployment is right when pods are application-level, don't need per-node presence, and multiple pods may share a node.

**K16 — Taints/tolerations vs node affinity**
**Taints** are applied to nodes and *repel* pods; **tolerations** are on pods and permit (but don't guarantee) scheduling onto tainted nodes. **Node affinity** is pod-side and *attracts* pods to nodes — it's a pull, whereas taints are a push-away. Practical use cases: taint GPU nodes `nvidia.com/gpu=true:NoSchedule` so only ML workloads with the matching toleration land there; use node affinity (`requiredDuringScheduling`/`preferred`) to place latency-sensitive pods in a specific zone or on nodes with fast local SSDs.

**K17 — Operators**
An Operator is a **custom controller + Custom Resource Definition (CRD)** that encodes human operational knowledge for a specific application — backups, failover, scaling, version upgrades — as reconciliation loops. A standard controller (Deployment, ReplicaSet) reconciles only built-in resource types toward generic desired state; an Operator extends the same pattern to custom resources with domain-specific logic (e.g., a PostgreSQL operator handles primary election, replication, and backup schedules). It solves Day-2 operations: making stateful, complex software manageable and automated on Kubernetes instead of requiring manual runbooks.

**K18 — etcd consistency and recovery**
etcd uses **Raft consensus**: every write must be committed by a quorum (majority, N/2+1) before it's acknowledged. With 3 members, quorum is 2. If 2 of 3 are permanently lost, **quorum is lost**: no leader can be elected, no writes commit, and the cluster becomes effectively **read-only** — the API server serves cached reads, but no new deployments, scaling, or state changes occur (existing pods keep running). Recovery from a snapshot:
1. Stop the kube-apiservers.
2. On a fresh node, restore: `etcdutl snapshot restore snapshot.db --data-dir /var/lib/etcd-restore`.
3. Start etcd as a single-member cluster; point the API servers at it; verify.
4. `etcdctl member add` two new members, start them, confirm they sync.
If no snapshot exists but one member's data dir survives, you can restart it with `--force-new-cluster` — a last resort that discards uncommitted entries. This is why regular `etcdctl snapshot save` backups are mandatory.

**K19 — RBAC**
- **Role**: a set of permissions (rules), scoped to one namespace.
- **ClusterRole**: the same, but cluster-scoped (can cover cluster-scoped resources or grant across all namespaces).
- **RoleBinding**: grants a Role (or a ClusterRole, namespaced to that namespace) to subjects (users/groups/service accounts) within one namespace.
- **ClusterRoleBinding**: grants a ClusterRole cluster-wide.

Manifests for read-only pods + logs in namespace `dev`:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-reader
  namespace: dev
rules:
- apiGroups: [""]
  resources: ["pods", "pods/log"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: read-pods
  namespace: dev
subjects:
- kind: User
  name: jane
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: pod-reader
  apiGroup: rbac.authorization.k8s.io
```

**K20 — ndots and slow DNS**
Pods get `/etc/resolv.conf` with `search default.svc.cluster.local svc.cluster.local cluster.local` and `options ndots:5`. With `ndots:5`, any name with fewer than 5 dots is treated as potentially relative — so `api.example.com` (1 dot) is first tried as `api.example.com.default.svc.cluster.local.`, then `.svc...`, etc., generating 3+ **guaranteed-failing queries** before the absolute name is tried. Combined with the conntrack race (parallel A/AAAA queries from one source port colliding and dropping packets), you get multi-second — often exactly ~5s — delays. Fix with `dnsConfig`:

```yaml
spec:
  dnsConfig:
    options:
    - name: ndots
      value: "1"
    - name: single-request-reopen
```
`ndots: 1` makes multi-dot external names resolve absolutely first try; `single-request-reopen` serializes A/AAAA queries on separate sockets, avoiding the conntrack race. Also valid: use FQDNs with a trailing dot, trim `searches`, or deploy NodeLocal DNSCache.

# Development

**D1 — rebase vs merge**
`git merge` creates a merge commit preserving both branches' history exactly as it happened. `git rebase` replays your commits onto the new base, rewriting them to new SHAs and producing a clean linear history. **Avoid rebasing branches that others have already pulled** — rewriting shared history breaks collaborators' repos and invalidates existing commit hashes. Rebase is for local/private branches before opening a PR; merge is for integrating shared work.

**D2 — TCP vs UDP**
**TCP** is connection-oriented (3-way handshake), reliable, ordered, with flow and congestion control — a byte stream. **UDP** is connectionless datagrams with no delivery/ordering guarantees and minimal overhead, supporting broadcast/multicast. TCP: HTTP/HTTPS, SSH, SMTP, MySQL. UDP: DNS, DHCP, NTP, QUIC/HTTP-3, VoIP/RTP.

**D3 — Race condition**
A race condition occurs when correctness depends on the timing/interleaving of concurrent accesses to shared state. Example (Python):

```python
counter = 0
def increment():
    global counter
    for _ in range(100_000):
        tmp = counter   # read
        tmp += 1        # modify
        counter = tmp   # write — lost update if preempted between read and write
```
Two threads running this yield `counter < 200000` because read-modify-write interleaves. Fix with a `threading.Lock` or atomic operations.

**D4 — Symmetric vs asymmetric encryption, and TLS**
**Symmetric**: one shared key encrypts and decrypts (AES, ChaCha20) — very fast, but requires securely distributing the key. **Asymmetric**: a public/private key pair (RSA, ECDSA, ECDH) — slow, but enables key exchange without a pre-shared secret and digital signatures. **TLS uses both**: the handshake authenticates the server via its certificate (signed by a CA) and performs an (EC)DHE key exchange to derive a shared secret; all bulk application data is then encrypted with fast symmetric ciphers. Hybrid: asymmetric for trust and key agreement, symmetric for throughput.

**D5 — Image layers and caching**
Each Dockerfile instruction produces an **immutable layer** — a filesystem delta stacked via a union filesystem (overlayfs). Layers are content-addressed, cached, and shared between images and builds. Caching drives best practices: **order instructions from least to most frequently changing** — copy dependency manifests and install dependencies *before* copying source code, so a source edit doesn't invalidate the expensive dependency-install layer. Also: combine related `RUN` commands, use multi-stage builds, and keep a tight `.dockerignore`.

**D6 — Intermittent 503 troubleshooting**
1. **Identify the source**: check LB/ingress logs — is the LB returning 503 because it has no healthy backends?
2. **Backend health**: are pods/instances up and passing health checks? Verify the health check path, port, and protocol match the app (a common cause of intermittent flapping).
3. **App logs/metrics**: errors, GC pauses, thread/connection-pool exhaustion, timeouts.
4. **Resource saturation**: CPU throttling, memory pressure, file descriptors, connection limits.
5. **Dependencies**: DB or downstream services failing, causing health checks to time out.
6. **Deployments/capacity**: rollouts draining backends, HPA lagging, retry storms amplifying load.

**D7 — CAP theorem**
CAP states that under a network partition, a distributed system can guarantee only one of **Consistency** (every read sees the latest write) or **Availability** (every request receives a response) — partition tolerance is not optional in a distributed system. **CP examples**: etcd, ZooKeeper, HBase — they reject/deny requests during a partition rather than serve stale data. **AP examples**: Cassandra (default), Riak, CouchDB — they keep serving (possibly stale) data and reconcile after the partition heals. (Many systems, e.g., Cassandra and DynamoDB, are tunable across this spectrum.)

**D8 — Horizontal vs vertical scaling**
**Vertical** = scale up (bigger CPU/RAM on one machine) — simple but capped by hardware and a single point of failure. **Horizontal** = scale out (more instances). Patterns enabling horizontal scaling: **stateless services**, a **load balancer** in front, **shared-nothing architecture**, **data sharding/partitioning** (with consistent hashing), distributed caching, and queue-based load leveling to absorb bursts.

**D9 — Environment variables**
An environment variable is a named key-value pair in a process's environment, inherited by child processes. To persist across shell sessions on Linux: `export MY_VAR=value` in `~/.bashrc`, `~/.zshrc`, or `~/.profile` (then `source` it or reopen the shell). For system-wide, login-independent variables, use `/etc/environment`.

**D10 — JSON vs YAML**
**JSON**: strict, brace/bracket-delimited text format with quoted keys and strings. **YAML**: indentation-based, a superset of JSON, supporting comments, anchors/aliases, and multi-line strings. JSON advantage: strict and unambiguous parsing, ubiquitous in APIs. YAML advantage: human-readable and writable, supports comments — ideal for hand-edited configs (Kubernetes).

**D11 — REST API and HTTP methods**
REST is an architectural style where resources are identified by URIs and manipulated via HTTP methods, statelessly, typically with JSON representations. **GET** retrieves a resource (safe, idempotent). **POST** creates a resource or submits data (not idempotent — repeating creates duplicates). **PUT** replaces the resource at a known URI (idempotent). **DELETE** removes it (idempotent). (PATCH performs partial updates.)

**D12 — Version pinning**
Pinning means locking dependencies to exact versions (or content digests) rather than ranges. It matters because: builds are **reproducible** (same input → same artifact), you avoid surprise breaking changes from transitive upgrades, and you close supply-chain risk (a compromised upstream release can't silently slip in). Implemented via lockfiles (`package-lock.json`, `poetry.lock`, `go.sum`, `Gemfile.lock`) and image digests (`nginx@sha256:...`).

**D13 — Compiled vs interpreted**
**Compiled** languages translate source to machine code ahead of time: fast execution, compile-time checking — C, C++, Rust, Go. **Interpreted** languages execute via an interpreter at runtime: slower, but flexible and quick to iterate — Python, Ruby, JavaScript. In practice the line blurs: Python compiles to bytecode, and the JVM/JS engines use JIT compilation — the real trade-off is raw performance and early error detection vs. portability and iteration speed.

**D14 — Reverse vs forward proxy**
A **reverse proxy** sits in front of servers and receives client requests on the servers' behalf — clients see only the proxy. A **forward proxy** sits in front of clients and forwards their traffic to the internet — servers see only the proxy, not the client. Reverse proxies: **NGINX** (TLS termination, HTTP routing, caching) and **HAProxy** (high-performance TCP/HTTP load balancing); also Envoy (service mesh sidecar). Forward proxies: **Squid** (caching/content filtering) and corporate egress proxies (security/auditing).

**D15 — Deadlock and Coffman conditions**
A deadlock is a state where a set of processes are each holding a resource and waiting for a resource held by another, so none can proceed. The four **Coffman conditions** (all must hold simultaneously):
1. **Mutual exclusion** — resources can't be shared.
2. **Hold and wait** — a process holds resources while requesting more.
3. **No preemption** — resources can't be forcibly taken.
4. **Circular wait** — a cycle P1→P2→…→Pn→P1 of waiting.

Breaking any one prevents deadlock: e.g., global resource ordering breaks circular wait; requesting all resources at once breaks hold-and-wait; timeouts break no-preemption.

**D16 — Eventual consistency and Cassandra**
Eventual consistency means replicas may temporarily diverge, but if no new updates occur, they converge — reads in the window may return stale data. Cassandra makes consistency **tunable per operation**: write levels include `ONE`, `TWO`, `THREE`, `QUORUM`, `LOCAL_QUORUM`, `ALL`, `ANY`, `EACH_QUORUM`, and `SERIAL`/`LOCAL_SERIAL` (for lightweight transactions); read levels include `ONE`, `LOCAL_ONE`, `QUORUM`, `LOCAL_QUORUM`, `ALL`, and the `SERIAL` variants. For **read-after-write**: choose W + R > replication factor — e.g., write at `QUORUM` and read at `QUORUM` guarantees the read hits at least one node that saw the write. For strict linearizability on individual operations, use LWTs (Paxos-backed `SERIAL`). Convergence is maintained via timestamps/last-write-wins, read repair, hinted handoff, and anti-entropy repair.

**D17 — mTLS**
mTLS is TLS where **both** sides present certificates and authenticate each other (standard TLS authenticates only the server). Handshake (TLS 1.2 shape):
1. **ClientHello** — ciphers, random, SNI.
2. **ServerHello**, server **Certificate**, and — the mTLS-specific part — a **CertificateRequest**.
3. Client validates the server cert against its trusted CA.
4. Client sends its own **Certificate** plus a **CertificateVerify** — a signature over the handshake transcript proving possession of the private key.
5. Server validates the client's cert chain and signature.
6. (EC)DHE key exchange derives the shared secret → session keys → **Finished** messages → encrypted channel.

(TLS 1.3 compresses this into fewer round trips.) mTLS is common in **service meshes** (Istio/Linkerd sidecars), the Kubernetes API server (client certs), etcd peer communication, Kafka, and zero-trust internal networks (often with SPIFFE/SPIRE workload identities).

**D18 — Hash tables**
A hash table stores key-value pairs in an **array of buckets**: a hash function maps the key to an index (hash, then modulo or power-of-two masking). **Collision resolution**: **chaining** — each bucket holds a linked list (or red-black tree once long, as in Java 8+) of entries; **open addressing** — on collision, probe for the next free slot via linear probing, quadratic probing, double hashing, or Robin Hood/cuckoo variants. Performance depends on the **load factor** (n/m); when it exceeds a threshold (e.g., 0.75), the table is resized and all entries rehashed. Complexity: **average O(1)** for insert, lookup, and delete (insert amortized due to resizing); **worst case O(n)** — all keys colliding into one chain, or an open-addressed table nearly full. Treeified chaining caps the worst case at O(log n).

**D19 — Circuit breaker**
A circuit breaker wraps calls to a remote service, tracking failures and "tripping" to fail fast instead of letting calls pile up — preventing cascade failures (thread-pool exhaustion, latency amplification) and giving the downstream time to recover. Three states:
- **Closed**: normal operation; failures are counted, and a threshold (rate/count) trips the breaker.
- **Open**: all calls fail immediately (error/fallback) without touching the network; after a cool-down period, transitions to half-open.
- **Half-open**: a limited number of trial requests pass; success → Closed, failure → back to Open.

Relation to retries: retries with **exponential backoff + jitter** handle transient errors, but during a real outage they amplify load (retry storms). The breaker is the coarse-grained safety valve layered on top: fast retries for transient blips, backoff to respect downstream recovery, and the breaker to cut traffic entirely when failures are sustained.

**D20 — Optimistic vs pessimistic concurrency**
**Optimistic** control takes no locks; it assumes conflicts are rare and validates at write time — typically a **version column**: read the row with its version, then `UPDATE t SET data = 'new', version = version + 1 WHERE id = 1 AND version = 5`; zero rows affected means a conflict → retry or fail. **Pessimistic** control locks up front: `SELECT * FROM accounts WHERE id = 1 FOR UPDATE` holds a row lock until commit, blocking other writers. Choose **optimistic** for low contention, read-heavy workloads, and long/distributed transactions (holding locks that long is dangerous) — e.g., JPA/Hibernate `@Version`. Choose **pessimistic** for hot rows with high contention and short critical sections — e.g., bank account debits, or job queues using `FOR UPDATE SKIP LOCKED`.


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

You are Judge A. Score ONLY chunk 2 (chunk2-k8s-dev), run 1, model_dir hetzner-glm-5.3. The reference file may cover more than this chunk; use only the parts for these questions. Score exactly these 40 question IDs, no others: K1, K2, K3, K4, K5, K6, K7, K8, K9, K10, K11, K12, K13, K14, K15, K16, K17, K18, K19, K20, D1, D2, D3, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19, D20. Use chunk key "2" in the output JSON.