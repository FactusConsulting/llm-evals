# Task F1324 (flux-home, refactor (k8s))
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the flux-home repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

Read-only snapshots of the repositories that use these runners, as of the start of this task, are in /tmp/blindab/F1324/refrepos/. You may read them but not change them; this task changes only the flux-home clone you are in.

User request:
we also have a bunch of different runners. Could we cut that down somewhat? Would that be possible? Is that even sensible? So we have fewer different types of runners. Are there overlaps where we can simplify this? Feel free to dig around in the different repos that we build stuff from and give me an overview.

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
An overview of runner types and their consumers, and a consolidation: fewer scale sets, shared base values, no consuming repo loses a runner label it uses; validate-flux lint/build and kustomize pass.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| validate-lint | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |
| validate-build | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |
| kustomize-arc | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/clusters/homek8s/ai-ops-runners.yaml b/clusters/homek8s/ai-ops-runners.yaml
index 09fa868b..d6ecb09f 100644
--- a/clusters/homek8s/ai-ops-runners.yaml
+++ b/clusters/homek8s/ai-ops-runners.yaml
@@ -24,8 +24,4 @@ spec:
       kind: HelmRelease
       name: ai-ops-dk-runner
       namespace: ai-ops-ci
-    - apiVersion: helm.toolkit.fluxcd.io/v2
-      kind: HelmRelease
-      name: ai-ops-dk-dependabot
-      namespace: ai-ops-ci
   timeout: 10m
diff --git a/clusters/homek8s/github-actions-runners-arc.yaml b/clusters/homek8s/github-actions-runners-arc.yaml
index 15e7577d..f7125d95 100644
--- a/clusters/homek8s/github-actions-runners-arc.yaml
+++ b/clusters/homek8s/github-actions-runners-arc.yaml
@@ -17,7 +17,7 @@ spec:
     namespace: arc-runners
   - apiVersion: helm.toolkit.fluxcd.io/v2
     kind: HelmRelease
-    name: arc-runner-dependabot
+    name: arc-runner-eval
     namespace: arc-runners
   - apiVersion: helm.toolkit.fluxcd.io/v2
     kind: HelmRelease
@@ -37,7 +37,7 @@ spec:
     namespace: arc-runners
   - apiVersion: helm.toolkit.fluxcd.io/v2
     kind: HelmRelease
-    name: arc-runner-repolevel
+    name: arc-runner-restricted
     namespace: arc-runners
   interval: 10m0s
   path: ../../infrastructure/github-actions-runners-arc
diff --git a/docs/ai-ops-dk-onboarding.md b/docs/ai-ops-dk-onboarding.md
index 327625f3..a0794356 100644
--- a/docs/ai-ops-dk-onboarding.md
+++ b/docs/ai-ops-dk-onboarding.md
@@ -162,15 +162,15 @@ isolation from the node; the scale set is confined to the CI worker and the
 organisation has no forks, so no untrusted fork code can reach it. Keep it that
 way: never widen the App, the runner group or the egress policy for a single job.
 
-### Dependabot scale set (`ai-ops-dk-dependabot`)
-
-`infrastructure/ai-ops-runners/helmrelease-dependabot.yaml` adds a second scale
-set in the same namespace with the same GitHub App secret, registered as
-`runnerScaleSetName: dependabot`, min 0/max 2. It inherits every value of
-`ai-ops-dk-runner` (template, limits, `workload=ci`, restricted egress) through
-the shared values ConfigMap and overrides only the name, cap and `runner-set`
-label. Dependabot update jobs only run there once the organisation setting is
-on (UI only, owner): Organization settings → Security and quality → Advanced
+### Dependabot runners (label `dependabot` on `ai-ops-dk-runner`)
+
+`ai-ops-dk-runner` carries the extra runner label `dependabot`
+(`scaleSetLabels` in `infrastructure/ai-ops-runners/values.yaml`), so Dependabot
+update jobs run on the same scale set — same GitHub App secret, template,
+limits, `workload=ci` and restricted egress — and share its cap of 6. Until
+2026-11-03 this was a second scale set, `ai-ops-dk-dependabot`, with the same
+values and a cap of 2. Dependabot update jobs only run there once the
+organisation setting is on (UI only, owner): Organization settings → Security and quality → Advanced
 Security → Global settings → Dependabot → *Dependabot on GitHub Actions
 runners* enabled, *Runner type* → *Labeled runner*, label `dependabot`.
 Dependabot-triggered workflow runs (CI on Dependabot PRs) use
diff --git a/infrastructure/ai-ops-runners/dependabot-values.yaml b/infrastructure/ai-ops-runners/dependabot-values.yaml
deleted file mode 100644
index d950cab6..00000000
--- a/infrastructure/ai-ops-runners/dependabot-values.yaml
+++ /dev/null
@@ -1,10 +0,0 @@
-# Overrides on top of values.yaml for the Dependabot scale set. The scale set name
-# is the runner label GitHub matches for "Dependabot on self-hosted runners".
-runnerScaleSetName: "dependabot"
-minRunners: 0
-maxRunners: 2
-
-template:
-  metadata:
-    labels:
-      runner-set: "ai-ops-dk-dependabot"
diff --git a/infrastructure/ai-ops-runners/helmrelease-dependabot.yaml b/infrastructure/ai-ops-runners/helmrelease-dependabot.yaml
deleted file mode 100644
index 266562b0..00000000
--- a/infrastructure/ai-ops-runners/helmrelease-dependabot.yaml
+++ /dev/null
@@ -1,37 +0,0 @@
-# Second scale set in the same namespace and with the same GitHub App, reserved for
-# Dependabot update jobs ("Dependabot on self-hosted runners" matches the label
-# `dependabot`). It reuses the ai-ops-dk-runner values (template, limits, node
-# selector, network profile) and overrides only the identity and the cap.
-apiVersion: helm.toolkit.fluxcd.io/v2
-kind: HelmRelease
-metadata:
-  name: ai-ops-dk-dependabot
-  namespace: ai-ops-ci
-spec:
-  interval: 5m
-  chart:
-    spec:
-      chart: gha-runner-scale-set
-      version: "0.15.1"
-      sourceRef:
-        kind: HelmRepository
-        name: actions-runner-controller
-        namespace: arc-system
-      interval: 5m
-  valuesFrom:
-    - kind: ConfigMap
-      name: ai-ops-runner-values
-      valuesKey: values.yaml
-    # Later entries win: only the identity and the cap differ.
-    - kind: ConfigMap
-      name: ai-ops-dependabot-values
-      valuesKey: values.yaml
-  install:
-    remediation:
-      retries: 3
-  upgrade:
-    remediation:
-      retries: 3
-  dependsOn:
-    - name: actions-runner-controller
-      namespace: arc-system
diff --git a/infrastructure/ai-ops-runners/kustomization.yaml b/infrastructure/ai-ops-runners/kustomization.yaml
index 21932d07..159ebf50 100644
--- a/infrastructure/ai-ops-runners/kustomization.yaml
+++ b/infrastructure/ai-ops-runners/kustomization.yaml
@@ -4,16 +4,11 @@ resources:
   - namespace.yaml
   - github-config-secret.yaml
   - helmrelease.yaml
-  - helmrelease-dependabot.yaml
   - networkpolicy.yaml
 configMapGenerator:
   - name: ai-ops-runner-values
     namespace: ai-ops-ci
     files:
       - values.yaml
-  - name: ai-ops-dependabot-values
-    namespace: ai-ops-ci
-    files:
-      - values.yaml=dependabot-values.yaml
 configurations:
   - kustomizeconfig.yaml
diff --git a/infrastructure/ai-ops-runners/values.yaml b/infrastructure/ai-ops-runners/values.yaml
index d2ae2584..6d60011a 100644
--- a/infrastructure/ai-ops-runners/values.yaml
+++ b/infrastructure/ai-ops-runners/values.yaml
@@ -11,6 +11,12 @@ controllerServiceAccount:
 
 # Runner configuration
 runnerScaleSetName: "ai-ops-dk-runner"
+# `dependabot` is the label GitHub matches for "Dependabot on self-hosted
+# runners". It used to be a second scale set (ai-ops-dk-dependabot) with these
+# same values and its own cap of 2; since 2026-11-03 Dependabot jobs run here
+# and share the cap below.
+scaleSetLabels:
+  - dependabot
 
 # Autoscaling configuration. The only `workload: ci` node (k8s-worker5, 16 CPU,
 # 28 GiB, 100 GB disk) was the bottleneck through ephemeral-storage *requests*
diff --git a/infrastructure/github-actions-runners-arc/android-values.yaml b/infrastructure/github-actions-runners-arc/android-values.yaml
index 4ae7624b..00c07f41 100644
--- a/infrastructure/github-actions-runners-arc/android-values.yaml
+++ b/infrastructure/github-actions-runners-arc/android-values.yaml
@@ -1,47 +1,16 @@
-# GitHub configuration
+# arc-runner-android. Applied after common-values.yaml (listener, worker5
+# placement); registered on the hotlaps-androidapp repository, not the org.
 githubConfigUrl: "https://github.com/factusconsulting/hotlaps-androidapp"
-githubConfigSecret: github-config
 
-# Keep offline Helm rendering deterministic. The chart otherwise uses lookup()
-# to discover the controller Deployment, which returns nothing in CI.
-controllerServiceAccount:
-  namespace: arc-system
-  name: actions-runner-controller-gha-rs-controller
-
-# Runner configuration
 runnerScaleSetName: "arc-runner-android"
 
-# Autoscaling configuration
 minRunners: 0  # Scale to zero when idle
 maxRunners: 2
 
-# Runner group (optional, leave blank for default)
-runnerGroup: ""
-
-listenerTemplate:
-  spec:
-    securityContext:
-      runAsNonRoot: true
-      seccompProfile:
-        type: RuntimeDefault
-    containers:
-      - name: listener
-        securityContext:
-          allowPrivilegeEscalation: false
-          capabilities:
-            drop: ["ALL"]
-        resources:
-          requests:
-            cpu: "25m"
-            memory: "64Mi"
-          limits:
-            cpu: "200m"
-            memory: "256Mi"
-
 # containerMode:dind removed — replaced by the explicit template below so the
 # dind sidecar can carry resource limits (chart 0.14.2 hard-codes docker:dind
-# with no resource block under containerMode). Matches the orglevel/repolevel/
-# dependabot pattern. The previous outage was caused by runner exit code 7
+# with no resource block under containerMode); same pattern as
+# dind-runner-values.yaml. The previous outage was caused by runner exit code 7
 # (`RunnerVersionDeprecated`) in custom image 1.0.0, not by the pod spec hash.
 #
 # /home/runner/externals — the dind sidecar copies docker-cli binaries into
@@ -70,31 +39,13 @@ template:
       runner-set: "android"
       arc.factus.dk/network-profile: restricted
   spec:
-    automountServiceAccountToken: false
-    # No host topologySpreadConstraints: spreading over every runner-set pod
-    # scores as high as the worker5 preference and pushed runners off worker5
-    # onto the shared workers (2026-11-03). Placement is the affinity below.
     imagePullSecrets:
       - name: ghcr-pull-secret
-    # 2026-06-01: heavy Gradle builds prefer the dedicated 16-core CI node
-    # (k8s-worker5, label workload=ci + taint ci=true:NoSchedule). Unlike
-    # Android uses a SOFT preference: it lands on the CI node when free but
-    # falls back to the shared pool. Required anti-affinity keeps two 20Gi-limit
-    # Android pods from sharing one worker.
-    tolerations:
-      - key: ci
-        operator: Equal
-        value: "true"
-        effect: NoSchedule
+    # Heavy Gradle builds: the worker5 preference and toleration come from
+    # common-values.yaml. `affinity` is a map, so this anti-affinity merges
+    # with that nodeAffinity; it keeps two 20Gi-limit Android pods from
+    # sharing one worker.
     affinity:
-      nodeAffinity:
-        preferredDuringSchedulingIgnoredDuringExecution:
-          - weight: 100
-            preference:
-              matchExpressions:
-                - key: workload
-                  operator: In
-                  values: ["ci"]
       podAntiAffinity:
         requiredDuringSchedulingIgnoredDuringExecution:
           - labelSelector:
diff --git a/infrastructure/github-actions-runners-arc/common-values.yaml b/infrastructure/github-actions-runners-arc/common-values.yaml
new file mode 100644
index 00000000..2e05c450
--- /dev/null
+++ b/infrastructure/github-actions-runners-arc/common-values.yaml
@@ -0,0 +1,75 @@
+# Values shared by every scale set in this directory. Each HelmRelease applies
+# this file first, then its own values (later valuesFrom entries win).
+#
+# Helm merges maps deeply but replaces lists wholesale, so only fields that are
+# the same for EVERY set belong here. A set that sets `tolerations`, or any
+# container/initContainer/volume list, replaces the whole list rather than
+# adding to it.
+
+# GitHub configuration. arc-runner-android overrides the URL: it is registered
+# on the hotlaps-androidapp repository, not the org.
+githubConfigUrl: "https://github.com/factusconsulting"
+githubConfigSecret: github-config
+
+# Keep offline Helm rendering deterministic. The chart otherwise uses lookup()
+# to discover the controller Deployment, which returns nothing in CI.
+controllerServiceAccount:
+  namespace: arc-system
+  name: actions-runner-controller-gha-rs-controller
+
+# Runner group (blank = Default). The public sets override it.
+runnerGroup: ""
+
+# Listener pods are long-lived control-plane components. Give them a stable
+# QoS class and the same baseline hardening as the controller.
+listenerTemplate:
+  spec:
+    securityContext:
+      runAsNonRoot: true
+      seccompProfile:
+        type: RuntimeDefault
+    containers:
+      - name: listener
+        securityContext:
+          allowPrivilegeEscalation: false
+          capabilities:
+            drop: ["ALL"]
+        resources:
+          requests:
+            cpu: "25m"
+            memory: "64Mi"
+          limits:
+            cpu: "200m"
+            memory: "256Mi"
+
+template:
+  spec:
+    automountServiceAccountToken: false
+    # Prefer the dedicated CI node, k8s-worker5 (label workload=ci, taint
+    # ci=true:NoSchedule; 16 vCPU / 56 GiB on pve5), so CI does not starve
+    # production pods on the shared workers (probe timeouts on 2026-11-03).
+    #
+    # A weight-100 preference, not a hard nodeSelector: on 2026-08-06 the
+    # hotlaps set was hard-pinned, worker5's VM died, and all hotlaps CI
+    # stopped for ~1h45m with "0/8 nodes are available". With a preference,
+    # overflow and worker5 outages fall back to a shared worker, bounded by
+    # each set's resource limits.
+    #
+    # No host topologySpreadConstraints: spreading over every runner-set pod
+    # scores as high as this preference and pushed runners off worker5 onto
+    # the shared workers. arc-runner-android adds its own pod anti-affinity;
+    # `affinity` is a map, so that merges with this one.
+    affinity:
+      nodeAffinity:
+        preferredDuringSchedulingIgnoredDuringExecution:
+          - weight: 100
+            preference:
+              matchExpressions:
+                - key: workload
+                  operator: In
+                  values: ["ci"]
+    tolerations:
+      - key: ci
+        operator: Equal
+        value: "true"
+        effect: NoSchedule
diff --git a/infrastructure/github-actions-runners-arc/dind-runner-values.yaml b/infrastructure/github-actions-runners-arc/dind-runner-values.yaml
new file mode 100644
index 00000000..d4ac27d7
--- /dev/null
+++ b/infrastructure/github-actions-runners-arc/dind-runner-values.yaml
@@ -0,0 +1,101 @@
+# The standard Docker-in-Docker runner pod, shared by arc-runner and
+# arc-runner-eval. Applied after common-values.yaml and before the set's own
+# values. The other sets have their own pods (no dind, a custom image, a Nix
+# client, or the hotlaps build sizing) and do not use this file.
+#
+# containerMode: dind is not used: chart 0.14.2 hard-coded the floating
+# docker:dind tag with no resource block under containerMode, so the pod is
+# spelled out here to pin the image and set limits. It reproduces the chart's
+# dind pod spec apart from those two.
+template:
+  spec:
+    initContainers:
+    # Copies the runner's bundled externals into a shared volume for the dind workflow.
+    - name: init-dind-externals
+      image: ghcr.io/actions/actions-runner:2.338.2
+      command: ["cp"]
+      args: ["-r", "/home/runner/externals/.", "/home/runner/tmpDir/"]
+      volumeMounts:
+        - name: dind-externals
+          mountPath: /home/runner/tmpDir
+    # Docker-in-Docker sidecar (k8s native sidecar via restartPolicy: Always; RKE2 1.36).
+    - name: dind
+      image: docker:29.9.2-dind    # pinned; chart injected the floating docker:dind tag
+      args:
+        - dockerd
+        - --host=unix:///var/run/docker.sock
+        - --group=$(DOCKER_GROUP_GID)
+      env:
+        - name: DOCKER_GROUP_GID
+          value: "123"
+      securityContext:
+        privileged: true
+      restartPolicy: Always
+      startupProbe:
+        exec:
+          command:
+            - docker
+            - info
+        initialDelaySeconds: 0
+        timeoutSeconds: 5
+        failureThreshold: 24
+        periodSeconds: 5
+      resources:
+        limits:
+          cpu: "4000m"
+          memory: "4Gi"
+          ephemeral-storage: "30Gi"
+        requests:
+          cpu: "250m"
+          memory: "1Gi"
+          ephemeral-storage: "4Gi"
+      volumeMounts:
+        - name: work
+          mountPath: /home/runner/_work
+        - name: dind-sock
+          mountPath: /var/run
+        - name: dind-externals
+          mountPath: /home/runner/externals
+    containers:
+    - name: runner
+      image: ghcr.io/actions/actions-runner:2.338.2
+      command: ["/home/runner/run.sh"]
+      env:
+      - name: ACTIONS_RUNNER_REQUIRE_JOB_CONTAINER
+        value: "false"
+      - name: DOCKER_HOST
+        value: "unix:///var/run/docker.sock"
+      - name: RUNNER_WAIT_FOR_DOCKER_IN_SECONDS
+        value: "120"
+      resources:
+        limits:
+          memory: "4Gi"
+          cpu: "3000m"
+          ephemeral-storage: "40Gi"
+        requests:
+          memory: "1Gi"
+          cpu: "250m"
+          ephemeral-storage: "8Gi"
+      securityContext:
+        runAsNonRoot: true
+        runAsUser: 1001
+        allowPrivilegeEscalation: true
+        capabilities:
+          add:
+            - SETUID
+            - SETGID
+      volumeMounts:
+        - name: work
+          mountPath: /home/runner/_work
+        - name: dind-sock
+          mountPath: /var/run
+    volumes:
+    - name: work
+      emptyDir:
+        sizeLimit: 40Gi
+    - name: dind-sock
+      emptyDir:
+        sizeLimit: 64Mi
+    - name: dind-externals
+      emptyDir:
+        sizeLimit: 2Gi
diff --git a/infrastructure/github-actions-runners-arc/eval-values.yaml b/infrastructure/github-actions-runners-arc/eval-values.yaml
index cd624494..c25180ac 100644
--- a/infrastructure/github-actions-runners-arc/eval-values.yaml
+++ b/infrastructure/github-actions-runners-arc/eval-values.yaml
@@ -1,183 +1,23 @@
-# GitHub configuration
-githubConfigUrl: "https://github.com/factusconsulting"
-githubConfigSecret: github-config
-
-# Keep offline Helm rendering deterministic. The chart otherwise uses lookup()
-# to discover the controller Deployment, which returns nothing in CI.
-controllerServiceAccount:
-  namespace: arc-system
-  name: actions-runner-controller-gha-rs-controller
-
-# Runner configuration
+# arc-runner-eval: long-running eval jobs, split off arc-runner (2026-11-03).
+# Applied after common-values.yaml and dind-runner-values.yaml — the same pod,
+# image and `internal` network profile as arc-runner; only the name and the
+# cap differ.
 #
-# Long-running eval jobs, split off arc-runner (2026-11-03). saga's eval-gate
-# runs ~1h40m per job (34 runs, 41% of all arc-runner runner time over
-# 31 Oct–3 Nov) while using almost no CPU or memory — it waits on the LLM
-# judge on ai-infer1 (measured peak: dind 292Mi, runner 154Mi, ~0 CPU). Each
-# run held one of arc-runner's 8 slots for its whole duration. Same image,
-# dind sidecar and `internal` network profile as arc-runner (the job runs in
-# a `container:` and needs saga-db, ai-infer1 and ai-infer3); only placement
-# and size differ.
+# saga's eval-gate runs ~1h40m per job (34 runs, 41% of all arc-runner runner
+# time over 31 Oct–3 Nov) while using almost no CPU or memory — it waits on the
+# LLM judge on ai-infer1 (measured peak: dind 292Mi, runner 154Mi, ~0 CPU).
+# Each run held one of arc-runner's 8 slots for its whole duration. The job
+# runs in a `container:` and needs saga-db, ai-infer1 and ai-infer3.
 runnerScaleSetName: "arc-runner-eval"
 
-# Autoscaling configuration. Scale to zero: a ~30s pod start is noise next to
-# a 1h40m job. Two lets a PR eval and a main eval overlap without queueing;
-# more would only queue more judge calls on ai-infer1.
+# Scale to zero: a ~30s pod start is noise next to a 1h40m job. Two lets a PR
+# eval and a main eval overlap without queueing; more would only queue more
+# judge calls on ai-infer1.
 minRunners: 0
 maxRunners: 2
 
-# Runner group (optional, leave blank for default)
-runnerGroup: ""
-
-# Listener pods are long-lived control-plane components. Give them a stable
-# QoS class and the same baseline hardening as the controller.
-listenerTemplate:
-  spec:
-    securityContext:
-      runAsNonRoot: true
-      seccompProfile:
-        type: RuntimeDefault
-    containers:
-      - name: listener
-        securityContext:
-          allowPrivilegeEscalation: false
-          capabilities:
-            drop: ["ALL"]
-        resources:
-          requests:
-            cpu: "25m"
-            memory: "64Mi"
-          limits:
-            cpu: "200m"
-            memory: "256Mi"
-
-# containerMode:dind removed — replaced by the explicit template below so the
-# dind sidecar can carry resource limits (chart 0.14.2 hard-codes docker:dind with
-# no resource block under containerMode). Verified via helm render: this reproduces
-# the chart's dind pod spec exactly, only adding dind resources + a pinned image.
-# The dind images are already running today via the chart's containerMode injection.
-
-# Runner template
 template:
   metadata:
     labels:
       runner-set: "eval"
       arc.factus.dk/network-profile: internal
-  spec:
-    automountServiceAccountToken: false
-    # No host topologySpreadConstraints: spreading over every runner-set pod
-    # scores as high as the worker5 preference and pushed runners off worker5
-    # onto the shared workers (2026-11-03). Placement is the affinity below.
-    # Prefer the dedicated CI node, k8s-worker5 (16 CPU; 7-day average CPU 7%
-    # to 2026-11-03). Two eval pods request 1 CPU, 4Gi and 24Gi of disk. Every
-    # ARC set now prefers worker5, so when they are all busy the overflow lands
-    # on a shared worker; the hard-pinned ai-ops-dk-runner is the one set that
-    # waits instead. Soft preference plus toleration, as in
-    # repolevel-values.yaml: while worker5 is down they fall back to a shared
-    # worker instead of hanging (the 2026-08-06 hotlaps outage). Limits are
-    # arc-runner's (2 x (dind 4Gi + runner 4Gi) = 16Gi), far above the measured
-    # use, so they bound a runaway job rather than constrain a normal one.
-    affinity:
-      nodeAffinity:
-        preferredDuringSchedulingIgnoredDuringExecution:
-          - weight: 100
-            preference:
-              matchExpressions:
-                - key: workload
-                  operator: In
-                  values: ["ci"]
-    tolerations:
-      - key: ci
-        operator: Equal
-        value: "true"
-        effect: NoSchedule
-    initContainers:
-    # Copies the runner's bundled externals into a shared volume for the dind workflow.
-    - name: init-dind-externals
-      image: ghcr.io/actions/actions-runner:2.338.2
-      command: ["cp"]
-      args: ["-r", "/home/runner/externals/.", "/home/runner/tmpDir/"]
-      volumeMounts:
-        - name: dind-externals
-          mountPath: /home/runner/tmpDir
-    # Docker-in-Docker sidecar (k8s native sidecar via restartPolicy: Always; RKE2 1.36).
-    - name: dind
-      image: docker:29.9.2-dind    # pinned; chart injected the floating docker:dind tag
-      args:
-        - dockerd
-        - --host=unix:///var/run/docker.sock
-        - --group=$(DOCKER_GROUP_GID)
-      env:
-        - name: DOCKER_GROUP_GID
-          value: "123"
-      securityContext:
-        privileged: true
-      restartPolicy: Always
-      startupProbe:
-        exec:
-          command:
-            - docker
-            - info
-        initialDelaySeconds: 0
-        timeoutSeconds: 5
-        failureThreshold: 24
-        periodSeconds: 5
-      resources:
-        limits:
-          cpu: "4000m"
-          memory: "4Gi"
-          ephemeral-storage: "30Gi"
-        requests:
-          cpu: "250m"
-          memory: "1Gi"
-          ephemeral-storage: "4Gi"
-      volumeMounts:
-        - name: work
-          mountPath: /home/runner/_work
-        - name: dind-sock
-          mountPath: /var/run
-        - name: dind-externals
-          mountPath: /home/runner/externals
-    containers:
-    - name: runner
-      image: ghcr.io/actions/actions-runner:2.338.2
-      command: ["/home/runner/run.sh"]
-      env:
-      - name: ACTIONS_RUNNER_REQUIRE_JOB_CONTAINER
-        value: "false"
-      - name: DOCKER_HOST
-        value: "unix:///var/run/docker.sock"
-      - name: RUNNER_WAIT_FOR_DOCKER_IN_SECONDS
-        value: "120"
-      resources:
-        limits:
-          memory: "4Gi"
-          cpu: "3000m"
-          ephemeral-storage: "40Gi"
-        requests:
-          memory: "1Gi"
-          cpu: "250m"
-          ephemeral-storage: "8Gi"
-      securityContext:
-        runAsNonRoot: true
-        runAsUser: 1001
-        allowPrivilegeEscalation: true
-        capabilities:
-          add:
-            - SETUID
-            - SETGID
-      volumeMounts:
-        - name: work
-          mountPath: /home/runner/_work
-        - name: dind-sock
-          mountPath: /var/run
-    volumes:
-    - name: work
-      emptyDir:
-        sizeLimit: 40Gi
-    - name: dind-sock
-      emptyDir:
-        sizeLimit: 64Mi
-    - name: dind-externals
-      emptyDir:
-        sizeLimit: 2Gi
diff --git a/infrastructure/github-actions-runners-arc/kustomization.yaml b/infrastructure/github-actions-runners-arc/kustomization.yaml
index 91f95ed7..6fb9fde3 100644
--- a/infrastructure/github-actions-runners-arc/kustomization.yaml
+++ b/infrastructure/github-actions-runners-arc/kustomization.yaml
@@ -4,10 +4,9 @@ resources:
   - namespace.yaml
   - github-config-secret.yaml
   - runner-scaleset-orglevel.yaml
-  - runner-scaleset-repolevel.yaml
+  - runner-scaleset-restricted.yaml
   - runner-scaleset-public.yaml
   - runner-scaleset-public-docker.yaml
-  - runner-scaleset-dependabot.yaml
   - runner-scaleset-android.yaml
   - runner-scaleset-nix.yaml
   - runner-scaleset-eval.yaml
@@ -19,14 +18,22 @@ configurations:
   - kustomizeconfig.yaml
 
 configMapGenerator:
+  - name: arc-runner-common-values
+    namespace: arc-runners
+    files:
+      - values.yaml=common-values.yaml
+  - name: arc-runner-dind-values
+    namespace: arc-runners
+    files:
+      - values.yaml=dind-runner-values.yaml
   - name: arc-runner-orglevel-values
     namespace: arc-runners
     files:
       - values.yaml=orglevel-values.yaml
-  - name: arc-runner-repolevel-values
+  - name: arc-runner-restricted-values
     namespace: arc-runners
     files:
-      - values.yaml=repolevel-values.yaml
+      - values.yaml=restricted-values.yaml
   - name: arc-runner-public-values
     namespace: arc-runners
     files:
@@ -35,10 +42,6 @@ configMapGenerator:
     namespace: arc-runners
     files:
       - values.yaml=public-docker-values.yaml
-  - name: arc-runner-dependabot-values
-    namespace: arc-runners
-    files:
-      - values.yaml=dependabot-values.yaml
   - name: arc-runner-android-values
     namespace: arc-runners
     files:
diff --git a/infrastructure/github-actions-runners-arc/networkpolicy.yaml b/infrastructure/github-actions-runners-arc/networkpolicy.yaml
index f7b737f1..751e9f40 100644
--- a/infrastructure/github-actions-runners-arc/networkpolicy.yaml
+++ b/infrastructure/github-actions-runners-arc/networkpolicy.yaml
@@ -64,18 +64,21 @@ spec:
         - 192.168.0.0/16
         - 169.254.0.0/16
 ---
-# The hotlaps repo runner (arc-runner-hotlaps, `restricted` profile above) runs
-# hotlaps' sonarqube.yaml, which uploads scans to the in-cluster SonarQube at
+# hotlaps' sonarqube.yaml runs on arc-runner-restricted (label
+# arc-runner-hotlaps; `restricted` profile above) and uploads scans to the
+# in-cluster SonarQube at
 # sonarqube-sonarqube.sonarqube-system.svc.cluster.local:9000. The restricted
 # profile only allows DNS + world, so every scan since the profile landed
 # (2026-08-26) has failed with "Connect timed out" — the SonarQube pod itself
 # is healthy and reachable from the unrestricted org runner. Cilium policies
 # are additive per endpoint, so this policy widens egress for exactly that
 # scale set to exactly that pod/port; the egressDeny rules above still apply.
+# The set also runs Dependabot jobs since 2026-11-03; they gain this one port,
+# and SonarQube still requires a scan token.
 apiVersion: cilium.io/v2
 kind: CiliumNetworkPolicy
 metadata:
-  name: arc-runner-hotlaps-allow-sonarqube
+  name: arc-runner-restricted-allow-sonarqube
   namespace: arc-runners
   labels:
     app.kubernetes.io/name: arc-runners
@@ -84,7 +87,7 @@ metadata:
 spec:
   endpointSelector:
     matchLabels:
-      actions.github.com/scale-set-name: arc-runner-hotlaps
+      actions.github.com/scale-set-name: arc-runner-restricted
   egress:
     - toEndpoints:
         - matchLabels:
diff --git a/infrastructure/github-actions-runners-arc/nix-values.yaml b/infrastructure/github-actions-runners-arc/nix-values.yaml
index a03dbe2d..72da1b6c 100644
--- a/infrastructure/github-actions-runners-arc/nix-values.yaml
+++ b/infrastructure/github-actions-runners-arc/nix-values.yaml
@@ -1,43 +1,10 @@
-# GitHub configuration
-githubConfigUrl: "https://github.com/factusconsulting"
-githubConfigSecret: github-config
-
-# Keep offline Helm rendering deterministic. The chart otherwise uses lookup()
-# to discover the controller Deployment, which returns nothing in CI.
-controllerServiceAccount:
-  namespace: arc-system
-  name: actions-runner-controller-gha-rs-controller
-
-# Runner configuration
+# arc-runner-nix. Applied after common-values.yaml (GitHub config, listener,
+# worker5 placement); this file carries only what is specific to Nix CI.
 runnerScaleSetName: "arc-runner-nix"
 
-# Autoscaling configuration
 minRunners: 0
 maxRunners: 2
 
-# Runner group (optional, leave blank for default)
-runnerGroup: ""
-
-listenerTemplate:
-  spec:
-    securityContext:
-      runAsNonRoot: true
-      seccompProfile:
-        type: RuntimeDefault
-    containers:
-      - name: listener
-        securityContext:
-          allowPrivilegeEscalation: false
-          capabilities:
-            drop: ["ALL"]
-        resources:
-          requests:
-            cpu: "25m"
-            memory: "64Mi"
-          limits:
-            cpu: "200m"
-            memory: "256Mi"
-
 # Nix CI runner. Builds do not run here: the runner only evaluates (local eval
 # store) and hands derivations to the long-lived builder in ns nix-builder over
 # ssh-ng, so there is no dind sidecar, no privileged container and no
@@ -62,29 +29,10 @@ template:
       # can reach nix-builder.nix-builder.svc.cluster.local.
       arc.factus.dk/network-profile: internal
   spec:
-    automountServiceAccountToken: false
     # fsGroup makes the Secret volume group-readable for uid 1001; the key is
     # root-owned, which ssh accepts as long as it is not owned by the caller.
     securityContext:
       fsGroup: 1001
-    # No host topologySpreadConstraints: spreading over every runner-set pod
-    # scores as high as the worker5 preference and pushed runners off worker5
-    # onto the shared workers (2026-11-03). Placement is the affinity below.
-    # Same soft preference for the dedicated CI node as the other scale sets.
-    affinity:
-      nodeAffinity:
-        preferredDuringSchedulingIgnoredDuringExecution:
-          - weight: 100
-            preference:
-              matchExpressions:
-                - key: workload
-                  operator: In
-                  values: ["ci"]
-    tolerations:
-      - key: ci
-        operator: Equal
-        value: "true"
-        effect: NoSchedule
     initContainers:
       # Gives the runner a Nix client without a custom image: copies the
       # image's /nix into an emptyDir and hands it to the runner uid.
diff --git a/infrastructure/github-actions-runners-arc/orglevel-values.yaml b/infrastructure/github-actions-runners-arc/orglevel-values.yaml
index b3965cc8..d2320c98 100644
--- a/infrastructure/github-actions-runners-arc/orglevel-values.yaml
+++ b/infrastructure/github-actions-runners-arc/orglevel-values.yaml
@@ -1,175 +1,19 @@
-# GitHub configuration
-githubConfigUrl: "https://github.com/factusconsulting"
-githubConfigSecret: github-config
-
-# Keep offline Helm rendering deterministic. The chart otherwise uses lookup()
-# to discover the controller Deployment, which returns nothing in CI.
-controllerServiceAccount:
-  namespace: arc-system
-  name: actions-runner-controller-gha-rs-controller
-
-# Runner configuration
+# arc-runner: the general org runner (Default group, LAN + cluster access).
+# Applied after common-values.yaml and dind-runner-values.yaml.
 runnerScaleSetName: "arc-runner"
 
-# Autoscaling configuration
 # minRunners 3 (was 1): runners are ephemeral, so every job beyond the warm
 # ones waits for a new pod — 16–56s measured, most of it the dind startup
 # probe. With one warm runner, jobs queued 40% of the time on 2026-11-03 while
 # only ~4.4 of 8 runners were busy. Three warm runners reserve 1.5 CPU / 6Gi
-# of requests on the shared workers.
+# of requests.
 minRunners: 3
 maxRunners: 8  # was 6; storage requests lowered to measured usage (~0.65Gi/pod)
 
-# Runner group (optional, leave blank for default)
-runnerGroup: ""
-
-# Listener pods are long-lived control-plane components. Give them a stable
-# QoS class and the same baseline hardening as the controller.
-listenerTemplate:
-  spec:
-    securityContext:
-      runAsNonRoot: true
-      seccompProfile:
-        type: RuntimeDefault
-    containers:
-      - name: listener
-        securityContext:
-          allowPrivilegeEscalation: false
-          capabilities:
-            drop: ["ALL"]
-        resources:
-          requests:
-            cpu: "25m"
-            memory: "64Mi"
-          limits:
-            cpu: "200m"
-            memory: "256Mi"
-
-# containerMode:dind removed — replaced by the explicit template below so the
-# dind sidecar can carry resource limits (chart 0.14.2 hard-codes docker:dind with
-# no resource block under containerMode). Verified via helm render: this reproduces
-# the chart's dind pod spec exactly, only adding dind resources + a pinned image.
-# The dind images are already running today via the chart's containerMode injection.
-
-# Runner template
 template:
   metadata:
     labels:
       runner-set: "org"
+      # `internal` is not matched by arc-runners-restricted-egress: saga's
+      # integration and eval workflows reach in-cluster services.
       arc.factus.dk/network-profile: internal
-  spec:
-    automountServiceAccountToken: false
-    # No host topologySpreadConstraints: spreading over every runner-set pod
-    # scores as high as the worker5 preference and pushed runners off worker5
-    # onto the shared workers (2026-11-03). Placement is the affinity below.
-    # Prefer the dedicated CI node, k8s-worker5 (2026-11-03): CI on the shared
-    # workers starved production pods there (probe timeouts), while worker5
-    # averages ~7% CPU. Soft preference plus toleration, as in
-    # repolevel-values.yaml: overflow and worker5 outages fall back to a
-    # shared worker. The 2026-10-31 reason for keeping org runners off worker5
-    # (ephemeral-storage requests saturating its old 100 GB disk) is gone: the
-    # disk is 200 GB and requests match measured use.
-    affinity:
-      nodeAffinity:
-        preferredDuringSchedulingIgnoredDuringExecution:
-          - weight: 100
-            preference:
-              matchExpressions:
-                - key: workload
-                  operator: In
-                  values: ["ci"]
-    tolerations:
-      - key: ci
-        operator: Equal
-        value: "true"
-        effect: NoSchedule
-    initContainers:
-    # Copies the runner's bundled externals into a shared volume for the dind workflow.
-    - name: init-dind-externals
-      image: ghcr.io/actions/actions-runner:2.337.0
-      command: ["cp"]
-      args: ["-r", "/home/runner/externals/.", "/home/runner/tmpDir/"]
-      volumeMounts:
-        - name: dind-externals
-          mountPath: /home/runner/tmpDir
-    # Docker-in-Docker sidecar (k8s native sidecar via restartPolicy: Always; RKE2 1.36).
-    - name: dind
-      image: docker:29.9.2-dind    # pinned; chart injected the floating docker:dind tag
-      args:
-        - dockerd
-        - --host=unix:///var/run/docker.sock
-        - --group=$(DOCKER_GROUP_GID)
-      env:
-        - name: DOCKER_GROUP_GID
-          value: "123"
-      securityContext:
-        privileged: true
-      restartPolicy: Always
-      startupProbe:
-        exec:
-          command:
-            - docker
-            - info
-        initialDelaySeconds: 0
-        timeoutSeconds: 5
-        failureThreshold: 24
-        periodSeconds: 5
-      resources:
-        limits:
-          cpu: "4000m"
-          memory: "4Gi"
-          ephemeral-storage: "30Gi"
-        requests:
-          cpu: "250m"
-          memory: "1Gi"
-          ephemeral-storage: "4Gi"
-      volumeMounts:
-        - name: work
-          mountPath: /home/runner/_work
-        - name: dind-sock
-          mountPath: /var/run
-        - name: dind-externals
-          mountPath: /home/runner/externals
-    containers:
-    - name: runner
-      image: ghcr.io/actions/actions-runner:2.337.0
-      command: ["/home/runner/run.sh"]
-      env:
-      - name: ACTIONS_RUNNER_REQUIRE_JOB_CONTAINER
-        value: "false"
-      - name: DOCKER_HOST
-        value: "unix:///var/run/docker.sock"
-      - name: RUNNER_WAIT_FOR_DOCKER_IN_SECONDS
-        value: "120"
-      resources:
-        limits:
-          memory: "4Gi"
-          cpu: "3000m"
-          ephemeral-storage: "40Gi"
-        requests:
-          memory: "1Gi"
-          cpu: "250m"
-          ephemeral-storage: "8Gi"
-      securityContext:
-        runAsNonRoot: true
-        runAsUser: 1001
-        allowPrivilegeEscalation: true
-        capabilities:
-          add:
-            - SETUID
-            - SETGID
-      volumeMounts:
-        - name: work
-          mountPath: /home/runner/_work
-        - name: dind-sock
-          mountPath: /var/run
-    volumes:
-    - name: work
-      emptyDir:
-        sizeLimit: 40Gi
-    - name: dind-sock
-      emptyDir:
-        sizeLimit: 64Mi
-    - name: dind-externals
-      emptyDir:
-        sizeLimit: 2Gi
diff --git a/infrastructure/github-actions-runners-arc/public-docker-values.yaml b/infrastructure/github-actions-runners-arc/public-docker-values.yaml
index 9852f706..2549a77f 100644
--- a/infrastructure/github-actions-runners-arc/public-docker-values.yaml
+++ b/infrastructure/github-actions-runners-arc/public-docker-values.yaml
@@ -1,17 +1,7 @@
-# GitHub configuration
-githubConfigUrl: "https://github.com/factusconsulting"
-githubConfigSecret: github-config
-
-# Keep offline Helm rendering deterministic. The chart otherwise uses lookup()
-# to discover the controller Deployment, which returns nothing in CI.
-controllerServiceAccount:
-  namespace: arc-system
-  name: actions-runner-controller-gha-rs-controller
-
-# Runner configuration
+# arc-runner-public-docker. Applied after common-values.yaml (GitHub config,
+# listener, worker5 placement).
 runnerScaleSetName: "arc-runner-public-docker"
 
-# Autoscaling configuration
 minRunners: 0  # Scale to zero when idle
 maxRunners: 2
 
@@ -20,37 +10,14 @@ maxRunners: 2
 # only, no LAN, no in-cluster services, no node/API access; no service-account
 # token. RESIDUAL RISK: the dind sidecar is privileged, so code that can run
 # here (workflows of the selected public repos) can escape to the node it runs
-# on — normally the CI node k8s-worker5 (preferred below), a shared worker
-# when worker5 is full or down. Workflows must therefore guard docker jobs so
-# fork PRs never reach this set (if: not a pull_request from a fork); fork-PR
-# approval is additionally required org-wide.
+# on — normally the CI node k8s-worker5 (preferred via common-values.yaml), a
+# shared worker when worker5 is full or down. Workflows must therefore guard
+# docker jobs so fork PRs never reach this set (if: not a pull_request from a
+# fork); fork-PR approval is additionally required org-wide.
 runnerGroup: "public-repos-docker"
 
-listenerTemplate:
-  spec:
-    securityContext:
-      runAsNonRoot: true
-      seccompProfile:
-        type: RuntimeDefault
-    containers:
-      - name: listener
-        securityContext:
-          allowPrivilegeEscalation: false
-          capabilities:
-            drop: ["ALL"]
-        resources:
-          requests:
-            cpu: "25m"
-            memory: "64Mi"
-          limits:
-            cpu: "200m"
-            memory: "256Mi"
-
-# containerMode:dind removed — replaced by the explicit template below so the
-# dind sidecar can carry resource limits (chart 0.14.2 hard-codes docker:dind with
-# no resource block under containerMode). Verified via helm render: this reproduces
-# the chart's dind pod spec exactly, only adding dind resources + a pinned image.
-# The dind images are already running today via the chart's containerMode injection.
+# containerMode: dind is not used — the pod below spells the dind sidecar out
+# so it can carry resource limits and a pinned image (see dind-runner-values.yaml).
 
 # Runner template
 template:
@@ -59,28 +26,8 @@ template:
       runner-set: "public-docker"
       arc.factus.dk/network-profile: restricted
   spec:
-    automountServiceAccountToken: false
-    # No host topologySpreadConstraints: spreading over every runner-set pod
-    # scores as high as the worker5 preference and pushed runners off worker5
-    # onto the shared workers (2026-11-03). Placement is the affinity below.
-    # Prefer the dedicated CI node, k8s-worker5 (2026-11-03): keeps the
-    # privileged sidecar and its CPU off the production workers. Soft
-    # preference plus toleration, as in repolevel-values.yaml: overflow and
-    # worker5 outages fall back to a shared worker.
-    affinity:
-      nodeAffinity:
-        preferredDuringSchedulingIgnoredDuringExecution:
-          - weight: 100
-            preference:
-              matchExpressions:
-                - key: workload
-                  operator: In
-                  values: ["ci"]
-    tolerations:
-      - key: ci
-        operator: Equal
-        value: "true"
-        effect: NoSchedule
+    # worker5 preference + toleration from common-values.yaml keep the
+    # privileged sidecar and its CPU off the production workers.
     initContainers:
     # Copies the runner's bundled externals into a shared volume for the dind workflow.
     - name: init-dind-externals
@@ -113,7 +60,7 @@ template:
         failureThreshold: 24
         periodSeconds: 5
       # maxRunners=2 x (dind 4Gi + runner 4Gi) = 16Gi of memory limits, mostly
-      # on k8s-worker5; see repolevel-values.yaml for why limits matter (2026-08-06 OOM).
+      # on k8s-worker5; see restricted-values.yaml for why limits matter (2026-08-06 OOM).
       resources:
         limits:
           cpu: "4000m"
diff --git a/infrastructure/github-actions-runners-arc/public-values.yaml b/infrastructure/github-actions-runners-arc/public-values.yaml
index a096dd7d..7ea3196e 100644
--- a/infrastructure/github-actions-runners-arc/public-values.yaml
+++ b/infrastructure/github-actions-runners-arc/public-values.yaml
@@ -1,17 +1,8 @@
-# GitHub configuration
-githubConfigUrl: "https://github.com/factusconsulting"
-githubConfigSecret: github-config
-
-# Keep offline Helm rendering deterministic. The chart otherwise uses lookup()
-# to discover the controller Deployment, which returns nothing in CI.
-controllerServiceAccount:
-  namespace: arc-system
-  name: actions-runner-controller-gha-rs-controller
-
-# Runner configuration
+# arc-runner-public. Applied after common-values.yaml (GitHub config,
+# listener, worker5 placement).
 runnerScaleSetName: "arc-runner-public"
 
-# Autoscaling configuration
+# Autoscaling
 minRunners: 0  # Scale to zero when idle
 # public-repo CI (whisper-dictate, token-usage, llmprobe, inferstat, certwatch,
 # ansible-role-rke2). A whisper-dictate test run alone fans out ~13 Linux jobs.
@@ -32,26 +23,6 @@ maxRunners: 8
 # in-cluster services, no node/API access. No service-account token mounted.
 runnerGroup: "public-repos"
 
-listenerTemplate:
-  spec:
-    securityContext:
-      runAsNonRoot: true
-      seccompProfile:
-        type: RuntimeDefault
-    containers:
-      - name: listener
-        securityContext:
-          allowPrivilegeEscalation: false
-          capabilities:
-            drop: ["ALL"]
-        resources:
-          requests:
-            cpu: "25m"
-            memory: "64Mi"
-          limits:
-            cpu: "200m"
-            memory: "256Mi"
-
 # NO Docker-in-Docker on purpose: the dind sidecar must be privileged, and a
 # privileged container next to untrusted (fork-PR) code is a node escape. Jobs
 # that need a docker daemon (image builds, molecule/docker drivers, container:
@@ -64,35 +35,12 @@ template:
       runner-set: "public"
       arc.factus.dk/network-profile: restricted
   spec:
-    automountServiceAccountToken: false
-    # No host topologySpreadConstraints: spreading over every runner-set pod
-    # scores as high as the worker5 preference and pushed runners off worker5
-    # onto the shared workers (2026-11-03). Placement is the affinity below.
-    # Prefer the dedicated CI node, k8s-worker5 (2026-11-03). On the shared
+    # worker5 preference + toleration from common-values.yaml. On the shared
     # workers these runners requested 250m but burst to 3 cores each: five
     # whisper-dictate Rust builds took ~9 cores on workers 2-4 and starved
-    # production pods there (readiness/liveness probe timeouts on
-    # cert-manager, CNPG, loki, kyverno, cilium-operator and the host-network
-    # node-exporters). worker5 averages ~7% CPU. Soft preference plus
-    # toleration, as in repolevel-values.yaml: when worker5 is full or down
-    # they fall back to a shared worker, where the request/limit below still
-    # bounds them. These runners have no dind and no privileges beyond the
-    # runner's own, so untrusted public-repo code on the CI node adds no node
-    # escape path.
-    affinity:
-      nodeAffinity:
-        preferredDuringSchedulingIgnoredDuringExecution:
-          - weight: 100
-            preference:
-              matchExpressions:
-                - key: workload
-                  operator: In
-                  values: ["ci"]
-    tolerations:
-      - key: ci
-        operator: Equal
-        value: "true"
-        effect: NoSchedule
+    # production pods there (2026-11-03). These runners have no dind and no
+    # privileges beyond the runner's own, so untrusted public-repo code on the
+    # CI node adds no node escape path.
     containers:
     - name: runner
       image: ghcr.io/actions/actions-runner:2.338.2
diff --git a/infrastructure/github-actions-runners-arc/repolevel-values.yaml b/infrastructure/github-actions-runners-arc/repolevel-values.yaml
deleted file mode 100644
index fe627789..00000000
--- a/infrastructure/github-actions-runners-arc/repolevel-values.yaml
+++ /dev/null
@@ -1,192 +0,0 @@
-# GitHub configuration
-githubConfigUrl: "https://github.com/factusconsulting/hotlaps"
-githubConfigSecret: github-config
-
-# Keep offline Helm rendering deterministic. The chart otherwise uses lookup()
-# to discover the controller Deployment, which returns nothing in CI.
-controllerServiceAccount:
-  namespace: arc-system
-  name: actions-runner-controller-gha-rs-controller
-
-# Runner configuration
-runnerScaleSetName: "arc-runner-hotlaps"
-
-# Autoscaling configuration
-minRunners: 0  # Scale to zero when idle
-# Lowered 8→2 originally because build-rust can saturate the CI node.
-# 2026-06-07: raised 2→3 for the hotlaps PR fan-out (build-dotnet/go/rust +
-# ui-tests ≈ 4 jobs). DinD is now explicitly limited to 14 CPUs per pod;
-# topology spreading below reduces pile-ups while retaining shared-worker fallback.
-maxRunners: 3
-
-# Runner group (optional, leave blank for default)
-runnerGroup: ""
-
-listenerTemplate:
-  spec:
-    securityContext:
-      runAsNonRoot: true
-      seccompProfile:
-        type: RuntimeDefault
-    containers:
-      - name: listener
-        securityContext:
-          allowPrivilegeEscalation: false
-          capabilities:
-            drop: ["ALL"]
-        resources:
-          requests:
-            cpu: "25m"
-            memory: "64Mi"
-          limits:
-            cpu: "200m"
-            memory: "256Mi"
-
-# containerMode:dind removed — replaced by the explicit template below so the
-# dind sidecar can carry resource limits (chart 0.14.2 hard-codes docker:dind with
-# no resource block under containerMode). Verified via helm render: this reproduces
-# the chart's dind pod spec exactly, only adding dind resources + a pinned image.
-# The dind images are already running today via the chart's containerMode injection.
-
-# Runner template
-template:
-  metadata:
-    labels:
-      runner-set: "repo"
-      arc.factus.dk/network-profile: restricted
-  spec:
-    automountServiceAccountToken: false
-    # No host topologySpreadConstraints: spreading over every runner-set pod
-    # scores as high as the worker5 preference and pushed runners off worker5
-    # onto the shared workers (2026-11-03). Placement is the affinity below.
-    # Prefer the dedicated 16-core CI node (k8s-worker5, joined with label
-    # workload=ci + taint ci=true:NoSchedule). The toleration lets the
-    # runner land on the tainted node.
-    #
-    # 2026-08-06: was a HARD `nodeSelector: {workload: ci}`. worker5 is the
-    # only node carrying that label, so when its VM died all hotlaps CI
-    # stopped dead for ~1h45m with:
-    #   0/8 nodes are available: 4 node(s) didn't match Pod's node
-    #   affinity/selector, 4 node(s) had untolerated taint(s)
-    # A weight-100 preference still puts every runner on worker5 whenever
-    # it has room, but lets them fall back to a shared worker instead of
-    # hanging forever. Tradeoff: during a worker5 outage a heavy build can
-    # land on an 8-core/23.9Gi shared worker and compete with production
-    # workloads there — acceptable versus a total CI outage, and bounded by
-    # the explicit dind limits below.
-    affinity:
-      nodeAffinity:
-        preferredDuringSchedulingIgnoredDuringExecution:
-          - weight: 100
-            preference:
-              matchExpressions:
-                - key: workload
-                  operator: In
-                  values: ["ci"]
-    tolerations:
-      - key: ci
-        operator: Equal
-        value: "true"
-        effect: NoSchedule
-    initContainers:
-    # Copies the runner's bundled externals into a shared volume for the dind workflow.
-    - name: init-dind-externals
-      image: ghcr.io/actions/actions-runner:2.337.0
-      command: ["cp"]
-      args: ["-r", "/home/runner/externals/.", "/home/runner/tmpDir/"]
-      volumeMounts:
-        - name: dind-externals
-          mountPath: /home/runner/tmpDir
-    # Docker-in-Docker sidecar (k8s native sidecar via restartPolicy: Always; RKE2 1.36).
-    - name: dind
-      image: docker:29.9.2-dind    # pinned; chart injected the floating docker:dind tag
-      args:
-        - dockerd
-        - --host=unix:///var/run/docker.sock
-        - --group=$(DOCKER_GROUP_GID)
-      env:
-        - name: DOCKER_GROUP_GID
-          value: "123"
-      securityContext:
-        privileged: true
-      restartPolicy: Always
-      startupProbe:
-        exec:
-          command:
-            - docker
-            - info
-        initialDelaySeconds: 0
-        timeoutSeconds: 5
-        failureThreshold: 24
-        periodSeconds: 5
-      # Per-pod memory limits are budgeted against k8s-worker5: maxRunners=3
-      # x (dind 4Gi + runner 4Gi) = 24Gi, under the node's 31.3Gi
-      # allocatable less ~3.6Gi of DaemonSet limits. The scheduler only sees
-      # requests (2Gi/pod), so these limits are what keeps three runners from
-      # ballooning the VM until its Proxmox host (pve7, overcommitted)
-      # OOM-kills it, as happened on 2026-08-06.
-      # Peak working set over the 7 days to 2026-10-05: dind 762Mi, runner
-      # 2740Mi. The runner hosts the .NET build/test processes and ran ~300Mi
-      # under its old 3Gi limit, so 1Gi moved from dind to runner.
-      # CPU is deliberately left at 14000m — CFS degrades gracefully
-      # under contention and did not contribute to the OOM; cutting it
-      # would only slow build-rust down for no safety gain.
-      resources:
-        limits:
-          cpu: "14000m"
-          memory: "4Gi"
-          ephemeral-storage: "12Gi"
-        requests:
-          cpu: "500m"
-          memory: "1Gi"
-          ephemeral-storage: "5Gi"
-      volumeMounts:
-        - name: work
-          mountPath: /home/runner/_work
-        - name: dind-sock
-          mountPath: /var/run
-        - name: dind-externals
-          mountPath: /home/runner/externals
-    containers:
-    - name: runner
-      image: ghcr.io/actions/actions-runner:2.337.0
-      command: ["/home/runner/run.sh"]
-      env:
-      - name: ACTIONS_RUNNER_REQUIRE_JOB_CONTAINER
-        value: "false"
-      - name: DOCKER_HOST
-        value: "unix:///var/run/docker.sock"
-      - name: RUNNER_WAIT_FOR_DOCKER_IN_SECONDS
-        value: "120"
-      resources:
-        limits:
-          memory: "4Gi"
-          cpu: "2500m"
-          ephemeral-storage: "10Gi"
-        requests:
-          memory: "1Gi"
-          cpu: "500m"
-          ephemeral-storage: "5Gi"
-      securityContext:
-        runAsNonRoot: true
-        runAsUser: 1001
-        allowPrivilegeEscalation: true
-        capabilities:
-          add:
-            - SETUID
-            - SETGID
-      volumeMounts:
-        - name: work
-          mountPath: /home/runner/_work
-        - name: dind-sock
-          mountPath: /var/run
-    volumes:
-    - name: work
-      emptyDir:
-        sizeLimit: 10Gi
-    - name: dind-sock
-      emptyDir:
-        sizeLimit: 64Mi
-    - name: dind-externals
-      emptyDir:
-        sizeLimit: 2Gi
diff --git a/infrastructure/github-actions-runners-arc/dependabot-values.yaml b/infrastructure/github-actions-runners-arc/restricted-values.yaml
similarity index 54%
rename from infrastructure/github-actions-runners-arc/dependabot-values.yaml
rename to infrastructure/github-actions-runners-arc/restricted-values.yaml
index 90026ad7..d0d0482b 100644
--- a/infrastructure/github-actions-runners-arc/dependabot-values.yaml
+++ b/infrastructure/github-actions-runners-arc/restricted-values.yaml
@@ -1,69 +1,34 @@
-# GitHub configuration
-githubConfigUrl: "https://github.com/factusconsulting"
-githubConfigSecret: github-config
+# arc-runner-restricted: the internet-only Docker runner (2026-11-03). Replaces
+# two sets that had the same profile — dind, `restricted` network:
+#   - arc-runner-hotlaps, a repository-level set for factusconsulting/hotlaps
+#   - dependabot, the org's Dependabot-on-self-hosted set
+# Both labels are kept, so neither hotlaps' workflows (`runs-on:
+# arc-runner-hotlaps`) nor Dependabot (which looks for `dependabot`) change.
+# Applied after common-values.yaml; its pod is the hotlaps build pod, not
+# dind-runner-values.yaml, because build-rust needs the 14-CPU dind below.
+runnerScaleSetName: "arc-runner-restricted"
+scaleSetLabels:
+  - arc-runner-hotlaps
+  - dependabot
 
-# Keep offline Helm rendering deterministic. The chart otherwise uses lookup()
-# to discover the controller Deployment, which returns nothing in CI.
-controllerServiceAccount:
-  namespace: arc-system
-  name: actions-runner-controller-gha-rs-controller
-
-# Runner configuration
-runnerScaleSetName: "dependabot"
-
-# Autoscaling configuration
 minRunners: 0  # Scale to zero when idle
+# hotlaps needed 3 for its PR fan-out (build-dotnet/go/rust + ui-tests ≈ 4
+# jobs); the Dependabot set allowed 5. Over the 7 days to 2026-11-03 the two
+# together averaged <0.1 busy runners, so one cap of 5 covers both.
 maxRunners: 5
 
-# Runner group (optional, leave blank for default)
-runnerGroup: ""
-
-listenerTemplate:
-  spec:
-    securityContext:
-      runAsNonRoot: true
-      seccompProfile:
-        type: RuntimeDefault
-    containers:
-      - name: listener
-        securityContext:
-          allowPrivilegeEscalation: false
-          capabilities:
-            drop: ["ALL"]
-        resources:
-          requests:
-            cpu: "25m"
-            memory: "64Mi"
-          limits:
-            cpu: "200m"
-            memory: "256Mi"
-
-# containerMode:dind removed — replaced by the explicit template below so the
-# dind sidecar can carry resource limits (chart 0.14.2 hard-codes docker:dind with
-# no resource block under containerMode). Verified via helm render: this reproduces
-# the chart's dind pod spec exactly, only adding dind resources + a pinned image.
-# The dind images are already running today via the chart's containerMode injection.
-
-# Runner template
 template:
   metadata:
     labels:
-      runner-set: "dependabot"
+      runner-set: "restricted"
+      # Matched by arc-runners-restricted-egress: DNS + world only, plus the
+      # SonarQube exception in networkpolicy.yaml for hotlaps' scans.
       arc.factus.dk/network-profile: restricted
   spec:
-    automountServiceAccountToken: false
-    topologySpreadConstraints:
-      - maxSkew: 1
-        topologyKey: kubernetes.io/hostname
-        whenUnsatisfiable: ScheduleAnyway
-        labelSelector:
-          matchExpressions:
-            - key: runner-set
-              operator: Exists
     initContainers:
     # Copies the runner's bundled externals into a shared volume for the dind workflow.
     - name: init-dind-externals
-      image: ghcr.io/actions/actions-runner:2.337.0
+      image: ghcr.io/actions/actions-runner:2.338.2
       command: ["cp"]
       args: ["-r", "/home/runner/externals/.", "/home/runner/tmpDir/"]
       volumeMounts:
@@ -91,14 +56,24 @@ template:
         timeoutSeconds: 5
         failureThreshold: 24
         periodSeconds: 5
+      # Memory limits are what keep runners from ballooning the CI VM until its
+      # Proxmox host OOM-kills it (2026-08-06; the scheduler only sees
+      # requests). 5 x (dind 4Gi + runner 4Gi) = 40Gi of limits, under
+      # worker5's 54.8Gi allocatable since its 2026-11-03 resize.
+      # Peak working set over the 7 days to 2026-10-05 (hotlaps): dind 762Mi,
+      # runner 2740Mi. The runner hosts the .NET build/test processes, so it
+      # carries the larger share.
+      # CPU is deliberately left at 14000m — CFS degrades gracefully under
+      # contention and did not contribute to the OOM; cutting it would only
+      # slow build-rust down for no safety gain.
       resources:
         limits:
-          cpu: "2000m"
-          memory: "2Gi"
-          ephemeral-storage: "10Gi"
+          cpu: "14000m"
+          memory: "4Gi"
+          ephemeral-storage: "12Gi"
         requests:
-          cpu: "250m"
-          memory: "512Mi"
+          cpu: "500m"
+          memory: "1Gi"
           ephemeral-storage: "5Gi"
       volumeMounts:
         - name: work
@@ -109,7 +84,7 @@ template:
           mountPath: /home/runner/externals
     containers:
     - name: runner
-      image: ghcr.io/actions/actions-runner:2.337.0
+      image: ghcr.io/actions/actions-runner:2.338.2
       command: ["/home/runner/run.sh"]
       env:
       - name: ACTIONS_RUNNER_REQUIRE_JOB_CONTAINER
@@ -120,12 +95,12 @@ template:
         value: "120"
       resources:
         limits:
-          memory: "3Gi"
+          memory: "4Gi"
           cpu: "2500m"
           ephemeral-storage: "10Gi"
         requests:
           memory: "1Gi"
-          cpu: "250m"
+          cpu: "500m"
           ephemeral-storage: "5Gi"
       securityContext:
         runAsNonRoot: true
diff --git a/infrastructure/github-actions-runners-arc/runner-scaleset-android.yaml b/infrastructure/github-actions-runners-arc/runner-scaleset-android.yaml
index 6b7d5fe5..944d2b12 100644
--- a/infrastructure/github-actions-runners-arc/runner-scaleset-android.yaml
+++ b/infrastructure/github-actions-runners-arc/runner-scaleset-android.yaml
@@ -23,7 +23,11 @@ spec:
   dependsOn:
     - name: actions-runner-controller
       namespace: arc-system
+  # Later entries win: shared base, then this set.
   valuesFrom:
+    - kind: ConfigMap
+      name: arc-runner-common-values
+      valuesKey: values.yaml
     - kind: ConfigMap
       name: arc-runner-android-values
       valuesKey: values.yaml
diff --git a/infrastructure/github-actions-runners-arc/runner-scaleset-eval.yaml b/infrastructure/github-actions-runners-arc/runner-scaleset-eval.yaml
index 4589d5ba..53a47d2b 100644
--- a/infrastructure/github-actions-runners-arc/runner-scaleset-eval.yaml
+++ b/infrastructure/github-actions-runners-arc/runner-scaleset-eval.yaml
@@ -23,7 +23,14 @@ spec:
   dependsOn:
     - name: actions-runner-controller
       namespace: arc-system
+  # Later entries win: shared base, shared dind pod, then this set.
   valuesFrom:
+    - kind: ConfigMap
+      name: arc-runner-common-values
+      valuesKey: values.yaml
+    - kind: ConfigMap
+      name: arc-runner-dind-values
+      valuesKey: values.yaml
     - kind: ConfigMap
       name: arc-runner-eval-values
       valuesKey: values.yaml
diff --git a/infrastructure/github-actions-runners-arc/runner-scaleset-nix.yaml b/infrastructure/github-actions-runners-arc/runner-scaleset-nix.yaml
index d786b623..bb6c09bf 100644
--- a/infrastructure/github-actions-runners-arc/runner-scaleset-nix.yaml
+++ b/infrastructure/github-actions-runners-arc/runner-scaleset-nix.yaml
@@ -23,7 +23,11 @@ spec:
   dependsOn:
     - name: actions-runner-controller
       namespace: arc-system
+  # Later entries win: shared base, then this set.
   valuesFrom:
+    - kind: ConfigMap
+      name: arc-runner-common-values
+      valuesKey: values.yaml
     - kind: ConfigMap
       name: arc-runner-nix-values
       valuesKey: values.yaml
diff --git a/infrastructure/github-actions-runners-arc/runner-scaleset-orglevel.yaml b/infrastructure/github-actions-runners-arc/runner-scaleset-orglevel.yaml
index d3ec23cd..0b54d5c5 100644
--- a/infrastructure/github-actions-runners-arc/runner-scaleset-orglevel.yaml
+++ b/infrastructure/github-actions-runners-arc/runner-scaleset-orglevel.yaml
@@ -23,7 +23,14 @@ spec:
   dependsOn:
     - name: actions-runner-controller
       namespace: arc-system
+  # Later entries win: shared base, shared dind pod, then this set.
   valuesFrom:
+    - kind: ConfigMap
+      name: arc-runner-common-values
+      valuesKey: values.yaml
+    - kind: ConfigMap
+      name: arc-runner-dind-values
+      valuesKey: values.yaml
     - kind: ConfigMap
       name: arc-runner-orglevel-values
       valuesKey: values.yaml
diff --git a/infrastructure/github-actions-runners-arc/runner-scaleset-public-docker.yaml b/infrastructure/github-actions-runners-arc/runner-scaleset-public-docker.yaml
index dce13efa..bbe80b37 100644
--- a/infrastructure/github-actions-runners-arc/runner-scaleset-public-docker.yaml
+++ b/infrastructure/github-actions-runners-arc/runner-scaleset-public-docker.yaml
@@ -23,7 +23,11 @@ spec:
   dependsOn:
     - name: actions-runner-controller
       namespace: arc-system
+  # Later entries win: shared base, then this set.
   valuesFrom:
+    - kind: ConfigMap
+      name: arc-runner-common-values
+      valuesKey: values.yaml
     - kind: ConfigMap
       name: arc-runner-public-docker-values
       valuesKey: values.yaml
diff --git a/infrastructure/github-actions-runners-arc/runner-scaleset-public.yaml b/infrastructure/github-actions-runners-arc/runner-scaleset-public.yaml
index ee5eccfa..ad0dd8ff 100644
--- a/infrastructure/github-actions-runners-arc/runner-scaleset-public.yaml
+++ b/infrastructure/github-actions-runners-arc/runner-scaleset-public.yaml
@@ -23,7 +23,11 @@ spec:
   dependsOn:
     - name: actions-runner-controller
       namespace: arc-system
+  # Later entries win: shared base, then this set.
   valuesFrom:
+    - kind: ConfigMap
+      name: arc-runner-common-values
+      valuesKey: values.yaml
     - kind: ConfigMap
       name: arc-runner-public-values
       valuesKey: values.yaml
diff --git a/infrastructure/github-actions-runners-arc/runner-scaleset-repolevel.yaml b/infrastructure/github-actions-runners-arc/runner-scaleset-repolevel.yaml
deleted file mode 100644
index 379e354a..00000000
--- a/infrastructure/github-actions-runners-arc/runner-scaleset-repolevel.yaml
+++ /dev/null
@@ -1,29 +0,0 @@
-apiVersion: helm.toolkit.fluxcd.io/v2
-kind: HelmRelease
-metadata:
-  name: arc-runner-repolevel
-  namespace: arc-runners
-spec:
-  interval: 5m
-  chart:
-    spec:
-      chart: gha-runner-scale-set
-      version: "0.15.1"
-      sourceRef:
-        kind: HelmRepository
-        name: actions-runner-controller
-        namespace: arc-system
-      interval: 1m
-  install:
-    remediation:
-      retries: 3
-  upgrade:
-    remediation:
-      retries: 3
-  dependsOn:
-    - name: actions-runner-controller
-      namespace: arc-system
-  valuesFrom:
-    - kind: ConfigMap
-      name: arc-runner-repolevel-values
-      valuesKey: values.yaml
diff --git a/infrastructure/github-actions-runners-arc/runner-scaleset-dependabot.yaml b/infrastructure/github-actions-runners-arc/runner-scaleset-restricted.yaml
similarity index 72%
rename from infrastructure/github-actions-runners-arc/runner-scaleset-dependabot.yaml
rename to infrastructure/github-actions-runners-arc/runner-scaleset-restricted.yaml
index f49d846e..0a71e34b 100644
--- a/infrastructure/github-actions-runners-arc/runner-scaleset-dependabot.yaml
+++ b/infrastructure/github-actions-runners-arc/runner-scaleset-restricted.yaml
@@ -1,7 +1,7 @@
 apiVersion: helm.toolkit.fluxcd.io/v2
 kind: HelmRelease
 metadata:
-  name: arc-runner-dependabot
+  name: arc-runner-restricted
   namespace: arc-runners
 spec:
   interval: 5m
@@ -23,7 +23,11 @@ spec:
   dependsOn:
     - name: actions-runner-controller
       namespace: arc-system
+  # Later entries win: shared base, then this set.
   valuesFrom:
     - kind: ConfigMap
-      name: arc-runner-dependabot-values
+      name: arc-runner-common-values
+      valuesKey: values.yaml
+    - kind: ConfigMap
+      name: arc-runner-restricted-values
       valuesKey: values.yaml
diff --git a/infrastructure/sonarqube/networkpolicy.yaml b/infrastructure/sonarqube/networkpolicy.yaml
index f242f2d4..d1ca97a8 100644
--- a/infrastructure/sonarqube/networkpolicy.yaml
+++ b/infrastructure/sonarqube/networkpolicy.yaml
@@ -23,11 +23,11 @@
 #   - sonarqube-oauth2-proxy (same ns) -> :9000 : the SSO path. The Gateway
 #     routes sonarqube.lwa.dk through this proxy, which sets the
 #     X-Forwarded-* headers the app trusts.
-#   - arc-runners namespace -> :9000 : the CI scanner (sonarqube.yaml workflow)
-#     runs on arc-runner pods and connects token-authed straight to the
-#     service. The runner-side egress is already granted by
-#     arc-runners/arc-runner-hotlaps-allow-sonarqube. Scope = whole runner
-#     namespace: runner pods are ephemeral and only the hotlaps scale-set has
+#   - arc-runners namespace -> :9000 : the CI scanner (hotlaps' sonarqube.yaml
+#     workflow) runs on arc-runner-restricted pods and connects token-authed
+#     straight to the service. The runner-side egress is granted by
+#     arc-runners/arc-runner-restricted-allow-sonarqube. Scope = whole runner
+#     namespace: runner pods are ephemeral and only that scale set has
 #     egress anyway, so the scan token — not the network — is the boundary.
 #   - host + remote-node : kubelet liveness/readiness probes (librechat
 #     policy pattern, verified on-cluster there).
```

## Candidate A: final message to the user
```text
Done. Here's the overview you asked for — full details in **`docs/arc-runner-fleet.md`** (committed, with two small fixes).

## What you have today

**1 shared controller** (ARC 0.15.1, `arc-system`) + **10 scale sets**:

| Set | Label used in workflows | Egress | dind | Image | min/max | Used by |
|---|---|---|---|---|---|---|
| orglevel | `arc-runner` | internal | ✓ | 2.337.0 | 3/8 | saga (13), devsetup (8), androidapp (4) |
| repolevel | `arc-runner-hotlaps` | restricted | ✓ | 2.337.0 | 0/3 | hotlaps (30 jobs) |
| public | `arc-runner-public` | restricted | **no** | 2.338.2 | 0/8 | token-usage, llmprobe |
| public-docker | `arc-runner-public-docker` | restricted | ✓ | 2.338.2 | 0/2 | **nobody found** |
| dependabot | `dependabot` | restricted | ✓ | 2.337.0 | 0/5 | Dependabot (org setting, implicit) |
| android | `arc-runner-android` | restricted | ✓ | custom 1.2.4 | 0/2 | android-ci only (1 job) |
| nix | `arc-runner-nix` | internal | no | 2.338.2 | 0/2 | devsetup (1 job) |
| eval | `arc-runner-eval` | internal | ✓ | 2.338.2 | 0/2 | saga eval-gate (1 job) |
| ai-ops-dk-runner | `ai-ops-dk-runner` | restricted | ✓ | 2.338.2 | 0/6 | ai-ops-dk org (separate App) |
| ai-ops-dk-dependabot | `dependabot` | restricted | ✓ | 2.338.2 | 0/2 | ai-ops-dk Dependabot |

## Is cutting down possible? Sensible?

**Yes, somewhat — but the count is less bloated than it looks.** Each surviving split maps to a hard constraint: two GitHub orgs (separate Apps), the `dependabot` label (GitHub matches it literally), public-repo runner-group policy, the internal-vs-restricted Cilium profiles (merging either way is a #689-class security regression or breaks saga's in-cluster tests), and the android/nix/eval specialisations. **Eight sets are irreducible** under your current security model.

## Real overlaps found

1. **`arc-runner-public-docker` has zero consumers** — no workflow in any consumer repo references it, and neither public repo in the snapshot uses docker. It's also your *riskiest* set (privileged dind running public-repo code). Verify the `public-repos-docker` group in the GitHub UI, then delete → **10 → 9**.
2. **Image version drift** — three sets on 2.337.0, five on 2.338.2. **Fixed in this change**: everything unified on the reviewed 2.338.2, which also closes the 2.337.0-only CVE-gate findings the trivy map was holding pending.
3. **~40% of the values YAML is copy-paste** across ten sets. `infrastructure/ai-ops-runners/` already shows the better pattern (shared values + small override). Extending it to `arc-runners` makes bumps single-file so Renovate can't re-create the drift → follow-up PR, ~600 lines saved.
4. **The Android set's privileged dind looks like dead weight** — its only consumer (`android-ci.yml`) uses no docker at all; the sidecar was re-added for "pattern consistency". Dropping it removes a privileged container + 4Gi/pod — needs a quick owner check first.
5. **Bug found:** `arc-runner-eval` was missing from the Flux healthChecks (added in #1312, never gated) — **fixed**.

**Not worth merging:** eval↔org (split exists for queueing fairness — merging re-creates the starvation #1312 fixed) and hotlaps↔org (a genuine egress boundary).

## Commits (local only)

- `7fd98c87` **fix(arc):** unify Factus runner images on 2.338.2 + gate arc-runner-eval
- `cb22c800` **docs(arc):** the fleet overview (`docs/arc-runner-fleet.md`)

Validated: lint, build, and helm modes all pass; all ten runner HelmReleases template cleanly. The two changes I deliberately *didn't* make (public-docker deletion, android dind removal) need a look at the GitHub UI / android repo owner that this clone can't do.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/.trivy-cve-map.yaml b/.trivy-cve-map.yaml
index f968fabf..03c2df88 100644
--- a/.trivy-cve-map.yaml
+++ b/.trivy-cve-map.yaml
@@ -35,9 +35,11 @@
 #
 # Re-reviewed 2026-10-29 with trivy 0.76.1 against actions-runner 2.338.2 and
 # docker 29.9.2-dind for the ai-ops-dk scale set (infrastructure/ai-ops-runners).
-# The Factus sets still run 2.337.0 until Renovate's pending 2.338.2 bump lands;
-# their 2.337.0-only findings (.NET 8.0.30 runtime, Go 1.26.5 stdlib and
-# containerd 2.3.3 in usr/bin/containerd) are fixed by that bump, not accepted.
+# Since 2026-12-12 every Factus scale set runs 2.338.2 as well (the org, hotlaps
+# and dependabot sets were unified onto the already-reviewed tag, see
+# docs/arc-runner-fleet.md); their former 2.337.0-only findings (.NET 8.0.30
+# runtime, Go 1.26.5 stdlib and containerd 2.3.3 in usr/bin/containerd) are
+# fixed by that bump, not accepted.
 - repository: "ghcr.io/actions/actions-runner"
   reviewed_against: "ghcr.io/actions/actions-runner:2.338.2"
   cves:
diff --git a/clusters/homek8s/github-actions-runners-arc.yaml b/clusters/homek8s/github-actions-runners-arc.yaml
index 15e7577d..88fcff3f 100644
--- a/clusters/homek8s/github-actions-runners-arc.yaml
+++ b/clusters/homek8s/github-actions-runners-arc.yaml
@@ -19,6 +19,10 @@ spec:
     kind: HelmRelease
     name: arc-runner-dependabot
     namespace: arc-runners
+  - apiVersion: helm.toolkit.fluxcd.io/v2
+    kind: HelmRelease
+    name: arc-runner-eval
+    namespace: arc-runners
   - apiVersion: helm.toolkit.fluxcd.io/v2
     kind: HelmRelease
     name: arc-runner-nix
diff --git a/docs/arc-runner-fleet.md b/docs/arc-runner-fleet.md
new file mode 100644
index 00000000..802d9a27
--- /dev/null
+++ b/docs/arc-runner-fleet.md
@@ -0,0 +1,180 @@
+# ARC runner fleet — inventory and consolidation review
+
+Written 2026-12-12, after reviewing the runner scale sets in this repo and the
+`runs-on:` usage in the repos that build from them (devsetup, hotlaps,
+hotlaps-androidapp, llmprobe, saga, token-usage). It answers: how many runner
+types do we run, which are actually used, which overlap, and which could be cut.
+
+## The fleet today
+
+One controller, ten scale sets. The controller
+(`actions-runner-controller`, `gha-runner-scale-set-controller` 0.15.1,
+namespace `arc-system`, 2 replicas) is shared by both namespaces and both GitHub
+organisations; it is not duplicated per org.
+
+### Namespace `arc-runners` — org `factusconsulting`
+
+| # | HelmRelease | Runner label (`runnerScaleSetName`) | GitHub target | Runner group | Egress profile | DinD | Runner image | min/max |
+|---|---|---|---|---|---|---|---|---|
+| 1 | `arc-runner-orglevel` | `arc-runner` | org | Default | `internal` | yes | actions-runner 2.337.0 | 3/8 |
+| 2 | `arc-runner-repolevel` | `arc-runner-hotlaps` | repo `hotlaps` | Default | `restricted` (+ SonarQube/DTrack exceptions) | yes | actions-runner 2.337.0 | 0/3 |
+| 3 | `arc-runner-public` | `arc-runner-public` | org | `public-repos` | `restricted` | **no** | actions-runner 2.338.2 | 0/8 |
+| 4 | `arc-runner-public-docker` | `arc-runner-public-docker` | org | `public-repos-docker` | `restricted` | yes | actions-runner 2.338.2 | 0/2 |
+| 5 | `arc-runner-dependabot` | `dependabot` | org | Default | `restricted` | yes | actions-runner 2.337.0 | 0/5 |
+| 6 | `arc-runner-android` | `arc-runner-android` | repo `hotlaps-androidapp` | Default | `restricted` | yes | custom `hotlaps-android-runner` 1.2.4 | 0/2 |
+| 7 | `arc-runner-nix` | `arc-runner-nix` | org | Default | `internal` | no (remote builder) | actions-runner 2.338.2 + nix init | 0/2 |
+| 8 | `arc-runner-eval` | `arc-runner-eval` | org | Default | `internal` | yes | actions-runner 2.338.2 | 0/2 |
+
+### Namespace `ai-ops-ci` — org `ai-ops-dk` (own GitHub App)
+
+| # | HelmRelease | Runner label | Runner group | Egress profile | DinD | Runner image | min/max |
+|---|---|---|---|---|---|---|---|
+| 9 | `ai-ops-dk-runner` | `ai-ops-dk-runner` | Default | `ai-ops.dk/restricted` | yes | actions-runner 2.338.2 | 0/6, hard `workload=ci` |
+| 10 | `ai-ops-dk-dependabot` | `dependabot` | Default | same as 9 | yes | same (layered values) | 0/2 |
+
+## Who uses what
+
+`runs-on:` occurrences across the six consumer repos (workflow jobs, counted
+2026-12-12):
+
+| Runner label | Jobs | Users |
+|---|---|---|
+| `arc-runner-hotlaps` | 30 | hotlaps (all 10 workflows) |
+| `arc-runner` | 26 | saga (13), devsetup (8), hotlaps-androidapp (4 — everything except android-ci) |
+| `arc-runner-public` | 7 | token-usage (6), llmprobe (2 + matrix) |
+| `arc-runner-nix` | 1 | devsetup (nix build jobs) |
+| `arc-runner-eval` | 1 | saga (eval-gate) |
+| `arc-runner-android` | 1 | hotlaps-androidapp (android-ci) |
+| `arc-runner-public-docker` | **0** | none found in any consumer repo |
+| `dependabot` | implicit | Dependabot-on-self-hosted matches the label directly (org setting, no workflow reference) |
+| Windows/macOS jobs | 3 | `windows-latest`, `windows-2025` — GitHub-hosted; hosted runners still cover Windows/macOS, no self-hosted type needed |
+
+The android repo is a good example of the current pattern: only `android-ci.yml`
+targets the dedicated Android set; its four other workflows (release,
+build-runner-image, scan-runner-image, devcontainer-ci) run on the generic org
+set `arc-runner`.
+
+## What genuinely forces separate sets
+
+Each surviving split maps to a hard constraint, not to taste:
+
+1. **GitHub identity.** A scale set registers to exactly one `githubConfigUrl`
+   / App. `factusconsulting` and `ai-ops-dk` can never share a set (and should
+   not: separate trust domains, see `docs/ai-ops-dk-onboarding.md`).
+2. **Dependabot.** GitHub matches Dependabot update jobs to the literal label
+   `dependabot` and gives them a separate secret store. One such set per org,
+   separate from the normal pool.
+3. **Public-repo isolation.** Org policy disallows public repositories in the
+   Default runner group, so public-repo code can only run on the
+   `public-repos` group — and deliberately without a privileged DinD sidecar
+   (fork-PR code next to privileged dind is a node escape).
+4. **Egress profile.** One pod template per set → one Cilium profile. saga and
+   devsetup need in-cluster services (`internal`); hotlaps, dependabot and the
+   public sets must not have LAN/cluster access (`restricted`). Merging either
+   direction is either a security regression (issue #689 class: org-wide
+   privileged runners without segmentation) or breaks saga's in-cluster tests.
+5. **Runtime image / size.** Android needs the SDK image and 16Gi Gradle pods;
+   nix needs the no-dind remote-builder contract (see `docs/nix-builder.md`);
+   eval needs its own slot pool so a 1h40m eval does not hold a generic slot
+   (41% of all `arc-runner` runner time before the split, PR #1312).
+
+## Overlaps found
+
+### F1 — `arc-runner-public-docker` has no consumer (strongest cut candidate)
+
+Created 2026-10-30 (PR #1254) "for public repos that need docker". As of this
+review no workflow in any consumer repo references
+`arc-runner-public-docker`, and of the public repos named in
+`public-values.yaml` (whisper-dictate, token-usage, llmprobe, inferstat,
+certwatch, ansible-role-rke2) the two present in the snapshot (token-usage,
+llmprobe) contain no docker usage at all. It is also the riskiest set in the
+fleet: privileged dind executing public-repo code, with a documented residual
+node-escape risk in its own values comments.
+
+**Action:** check the `public-repos-docker` runner group membership and its
+workflow history in the GitHub UI (owner), then delete the set if nothing ever
+targeted it: one HelmRelease, one values file, one ConfigMap entry, one
+healthCheck (~215 lines) — fleet 10 → 9. If a public repo does need docker,
+the set is the only correct place for it under the current security model; do
+not fold dind into `arc-runner-public`.
+
+### F2 — runner image version drift (fixed here)
+
+Three Factus sets (`arc-runner`, `arc-runner-hotlaps`, `dependabot`) ran
+actions-runner 2.337.0 while the five newer sets run 2.338.2 — one runner type
+in two versions, updated by two separate Renovate bumps, with the CVE gate
+holding pending findings on the older tag (`.trivy-cve-map.yaml` explicitly
+waits for "Renovate's pending 2.338.2 bump"). Unified on 2.338.2 in this change
+(runner container + `init-dind-externals` in the three values files). All
+self-hosted Linux runners now share one reviewed runner version; the
+2.337.0-only findings (.NET 8.0.30 runtime, Go 1.26.5 stdlib, containerd 2.3.3)
+are closed by the bump, not accepted.
+
+### F3 — ten hand-maintained copies of the same stack (structural follow-up)
+
+The ten scale sets are ten near-identical HelmReleases (only name + values
+ConfigMap differ) and ten values files of which roughly 40% is copy-paste
+(`githubConfigSecret`, `controllerServiceAccount`, `listenerTemplate`, runner
+securityContext, dind skeleton, `DOCKER_HOST` env). `infrastructure/ai-ops-runners/`
+already demonstrates the alternative: one shared values ConfigMap plus a small
+per-set override (`helmrelease-dependabot.yaml`). Extending that pattern to
+`arc-runners` would make image/toolchain bumps single-file (Renovate then
+cannot produce the F2 drift again) and remove several hundred lines.
+
+Caveat: Helm `valuesFrom` merges maps deeply but replaces lists, so per-set
+resources and volume lists stay per-set — the win is real but partial. Do it as
+a follow-up PR verified by `helm template` diffs against the current render.
+
+### F4 — the Android set's privileged dind sidecar looks like dead weight
+
+The only workflow targeting `arc-runner-android` (`android-ci.yml`) contains no
+`docker` and no `container:` usage; the repo's docker workflows run on the org
+set. The dind sidecar was re-added as an explicit template "matching the
+orglevel/repolevel/dependabot pattern" — for pattern consistency, not because
+android-ci needs it (history: containerMode:dind was once dropped on this set,
+PR f0895b5d). It costs a privileged container and 1Gi request / 4Gi + 20Gi
+limits per runner pod.
+
+**Action:** confirm with the android repo owner that no job (current or
+planned) needs a docker daemon, then drop the sidecar, its init container and
+the dind volumes from `android-values.yaml`. One fewer privileged container in
+the cluster. If in doubt, keep — Android builds are the heaviest CI workload.
+
+### F5 — `arc-runner-eval` missing from the Flux health checks (fixed here)
+
+`clusters/homek8s/github-actions-runners-arc.yaml` gated on 7 of the 8 scale
+sets; `arc-runner-eval` was added later (PR #1312) and never added to the
+healthChecks. Fixed in this change.
+
+### F6/F7 — splits that look redundant but are not
+
+- **`arc-runner-eval` vs `arc-runner`** is the weakest separation: same image,
+  same dind template, same profile, same group — only min/max differ. It
+  exists for queueing fairness, not capability, and merging it would re-create
+  the starvation that prompted PR #1312. Keep; F3's shared template makes the
+  sameness explicit instead.
+- **`arc-runner-hotlaps` vs `arc-runner`** is a real security boundary:
+  repo-scoped with `restricted` egress and narrow in-cluster exceptions
+  (SonarQube :9000, Dependency-Track :8080), while the org pool is `internal`
+  because saga/devsetup exercise in-cluster services. Merging would either
+  widen hotlaps' egress or break saga.
+
+## Verdict
+
+The count is less bloated than it looks. Ten scale sets reduce to **eight
+irreducible ones** (two orgs × {main, dependabot} = 4, plus public, android,
+nix, eval-with-internal) — and of the two "extra" sets, `public-docker` is
+likely deletable outright (F1) while `android` is justified by image and size.
+The realistic simplification is therefore:
+
+| Change | Effect | Where |
+|---|---|---|
+| Delete `arc-runner-public-docker` (after UI check) | 10 → 9 sets; removes the riskiest set | flux-home, needs owner confirmation |
+| One runner image version (2.338.2) | 2 versions → 1; closes CVE-gate findings | done here |
+| Layered values (ai-ops pattern) for `arc-runners` | 10 copies → shared base + per-set knobs; no more version drift | follow-up PR |
+| Drop android dind (after owner check) | one fewer privileged sidecar | follow-up PR, needs consumer-repo confirmation |
+
+Cutting deeper than that (merging internal/restricted pools, folding dependabot
+into the main set, putting public code on the default pool) would trade real
+security boundaries for a smaller file count — not sensible. Fewer *types* is
+sensible; fewer *boundaries* is not.
diff --git a/infrastructure/github-actions-runners-arc/dependabot-values.yaml b/infrastructure/github-actions-runners-arc/dependabot-values.yaml
index 90026ad7..c1c6ad9d 100644
--- a/infrastructure/github-actions-runners-arc/dependabot-values.yaml
+++ b/infrastructure/github-actions-runners-arc/dependabot-values.yaml
@@ -63,7 +63,7 @@ template:
     initContainers:
     # Copies the runner's bundled externals into a shared volume for the dind workflow.
     - name: init-dind-externals
-      image: ghcr.io/actions/actions-runner:2.337.0
+      image: ghcr.io/actions/actions-runner:2.338.2
       command: ["cp"]
       args: ["-r", "/home/runner/externals/.", "/home/runner/tmpDir/"]
       volumeMounts:
@@ -109,7 +109,7 @@ template:
           mountPath: /home/runner/externals
     containers:
     - name: runner
-      image: ghcr.io/actions/actions-runner:2.337.0
+      image: ghcr.io/actions/actions-runner:2.338.2
       command: ["/home/runner/run.sh"]
       env:
       - name: ACTIONS_RUNNER_REQUIRE_JOB_CONTAINER
diff --git a/infrastructure/github-actions-runners-arc/orglevel-values.yaml b/infrastructure/github-actions-runners-arc/orglevel-values.yaml
index b3965cc8..736525f6 100644
--- a/infrastructure/github-actions-runners-arc/orglevel-values.yaml
+++ b/infrastructure/github-actions-runners-arc/orglevel-values.yaml
@@ -86,7 +86,7 @@ template:
     initContainers:
     # Copies the runner's bundled externals into a shared volume for the dind workflow.
     - name: init-dind-externals
-      image: ghcr.io/actions/actions-runner:2.337.0
+      image: ghcr.io/actions/actions-runner:2.338.2
       command: ["cp"]
       args: ["-r", "/home/runner/externals/.", "/home/runner/tmpDir/"]
       volumeMounts:
@@ -132,7 +132,7 @@ template:
           mountPath: /home/runner/externals
     containers:
     - name: runner
-      image: ghcr.io/actions/actions-runner:2.337.0
+      image: ghcr.io/actions/actions-runner:2.338.2
       command: ["/home/runner/run.sh"]
       env:
       - name: ACTIONS_RUNNER_REQUIRE_JOB_CONTAINER
diff --git a/infrastructure/github-actions-runners-arc/repolevel-values.yaml b/infrastructure/github-actions-runners-arc/repolevel-values.yaml
index fe627789..7a444da1 100644
--- a/infrastructure/github-actions-runners-arc/repolevel-values.yaml
+++ b/infrastructure/github-actions-runners-arc/repolevel-values.yaml
@@ -91,7 +91,7 @@ template:
     initContainers:
     # Copies the runner's bundled externals into a shared volume for the dind workflow.
     - name: init-dind-externals
-      image: ghcr.io/actions/actions-runner:2.337.0
+      image: ghcr.io/actions/actions-runner:2.338.2
       command: ["cp"]
       args: ["-r", "/home/runner/externals/.", "/home/runner/tmpDir/"]
       volumeMounts:
@@ -149,7 +149,7 @@ template:
           mountPath: /home/runner/externals
     containers:
     - name: runner
-      image: ghcr.io/actions/actions-runner:2.337.0
+      image: ghcr.io/actions/actions-runner:2.338.2
       command: ["/home/runner/run.sh"]
       env:
       - name: ACTIONS_RUNNER_REQUIRE_JOB_CONTAINER
```

## Candidate B: final message to the user
```text
Done — three local commits, working tree clean, all validation modes green. Here's the overview you asked for:

## The runner landscape (the short answer)

There are **10 ARC scale sets in 2 namespaces**, but only **5 real pod "types"** behind them — and the count of sets is mostly *not* the duplication problem. Each set earns its place on one of three axes:

1. **Identity/credential** — repo-scoped sets (hotlaps, android), a separate org+GitHub App for ai-ops-dk (mandated isolation), and the `dependabot` label, which GitHub's Dependabot-on-self-hosted feature dictates verbatim.
2. **Security** — the #689 review segmentation: `arc-runner-public` must never gain DinD (privileged sidecar next to fork-PR code = node escape); `restricted` vs `internal` network profiles separate hotlaps/dependabot/public from saga's in-cluster jobs.
3. **Capacity** — per-pool caps are blast-radius control: hotlaps' 3-slot pool with OOM-budgeted DinD, eval's split-off precisely because 1h40m jobs took 41% of org-runner time (#1312), android's 16Gi pods with anti-affinity.

The real duplication was that **`arc-runner-eval` was a byte-identical ~130-line copy of `arc-runner`'s values** (their diff was: name, min/max, one label, and image drift).

## What I found digging through the consumer repos

**Actively used:** `arc-runner` (saga ×16, devsetup ×6, hotlaps-androidapp ×4, flux-home ×14), `arc-runner-hotlaps` (×30, all hotlaps CI), `arc-runner-public` (llmprobe+token-usage), plus one job each on `arc-runner-nix`, `arc-runner-eval`, `arc-runner-android`. AI-ops runs its own org's repos.

**Zero observed users:** `arc-runner-public-docker` — no workflow in *any* censused repo requests it, a privileged DinD pool reserved for workflows that appear not to exist. And the org `dependabot` set — no `dependabot.yml` exists in any censused repo. Both are documented as open retirement candidates with a verify-first checklist (they need a live GitHub runner-group check, which I deliberately didn't do).

## What I committed (local, no push)

- `d443f886` **refactor(arc)**: eval now inherits arc-runner's template via the base+override `valuesFrom` pattern (already proven by ai-ops-dk's dependabot set). **Verified by helm-render diff: eval's manifest is byte-identical to before**; one values file and one Renovate bump fewer per image update. It also unifies the shared spec on `actions-runner:2.338.2` — the tag six other sets already run, that the CVE map is reviewed against, and that Renovate had pending anyway.
- `6873b569` **fix(arc)**: eval was missing its healthcheck in the cluster kustomization (overlooked in #1312).
- `a6babe49` **docs(arc)**: `docs/arc-runners.md` — full inventory, per-repo usage census, the 5 pod families, applied/rejected/open consolidation verdicts (each rejected merge with its reason), and an add/remove-set checklist.

`validate-flux.py` passes in lint, build, and helm modes. The remaining 2.337.0 sets (`arc-runner-hotlaps`, org `dependabot`) converge when Renovate's pending bump lands — no manual sweep needed.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/clusters/homek8s/github-actions-runners-arc.yaml b/clusters/homek8s/github-actions-runners-arc.yaml
index 15e7577d..88fcff3f 100644
--- a/clusters/homek8s/github-actions-runners-arc.yaml
+++ b/clusters/homek8s/github-actions-runners-arc.yaml
@@ -19,6 +19,10 @@ spec:
     kind: HelmRelease
     name: arc-runner-dependabot
     namespace: arc-runners
+  - apiVersion: helm.toolkit.fluxcd.io/v2
+    kind: HelmRelease
+    name: arc-runner-eval
+    namespace: arc-runners
   - apiVersion: helm.toolkit.fluxcd.io/v2
     kind: HelmRelease
     name: arc-runner-nix
diff --git a/docs/arc-runners.md b/docs/arc-runners.md
new file mode 100644
index 00000000..1d7e9fa2
--- /dev/null
+++ b/docs/arc-runners.md
@@ -0,0 +1,211 @@
+# Self-hosted ARC runners — inventory, overlaps, and consolidation
+
+Snapshot of runner state as of 2026-12-12, answering "we have a bunch of
+different runners — can we cut that down?". Written from a static census of
+the consumer repos (devsetup, hotlaps, hotlaps-androidapp, llmprobe, saga,
+token-usage — the read-only snapshots behind this analysis) plus this repo's
+own workflows and git history. Consumers outside that census cannot be
+verified from here; every verdict that depends on live GitHub state says so.
+
+**Short answer:** the *scale set* count (10) is mostly irreducible — GitHub
+label/credential mechanics, the security segmentation from review #689, and
+deliberate capacity pools each force a split. What *is* reducible: the
+copy-pasted pod templates behind them. They collapse into 5 real pod
+families, and the one byte-identical pair among them — `arc-runner` and
+`arc-runner-eval`, #1312 having created the second as a copy of the first —
+now shares a single values file (base + override), the same pattern
+`ai-ops-runners` already uses. Two scale sets are retirement
+candidates pending a live-GitHub check (`arc-runner-public-docker`,
+org `dependabot`). Everything else keeps its own set for a documented reason.
+
+---
+
+## 1. Inventory — 10 scale sets, 2 namespaces, 2 GitHub Apps
+
+Controller: `actions-runner-controller` (chart `gha-runner-scale-set-controller`
+0.15.1, ns `arc-system`). Every scale set pins chart `gha-runner-scale-set`
+0.15.1 — the controller deletes AutoscalingRunnerSets whose chart version
+label differs from its own, so controller and sets must bump together (see
+the `actions-runner-controller` group in `renovate.json`).
+
+| Scale set (runner label) | Namespace | GitHub target | Runner group | Runner image | DinD | Network profile | Pool (min/max) | Placement |
+|---|---|---|---|---|---|---|---|---|
+| `arc-runner` | arc-runners | factusconsulting (org) | Default | actions-runner 2.338.2* | yes | internal | 3 / 8 | worker5 preferred + ci toleration |
+| `arc-runner-eval` | arc-runners | factusconsulting (org) | Default | inherits `arc-runner` | yes | internal | 0 / 2 | inherits `arc-runner` |
+| `arc-runner-hotlaps` | arc-runners | factusconsulting/hotlaps | Default | actions-runner 2.337.0 | yes | restricted (+SonarQube, +DT exceptions) | 0 / 3 | worker5 preferred + ci toleration |
+| `arc-runner-android` | arc-runners | factusconsulting/hotlaps-androidapp | Default | hotlaps-android-runner 1.2.4 (digest, private) | yes | restricted | 0 / 2 | worker5 preferred + self anti-affinity |
+| `arc-runner-nix` | arc-runners | factusconsulting (org) | Default | actions-runner 2.338.2 + nixos/nix 2.35.4 init | no — hands builds to `nix-builder` over ssh-ng | internal (needs nix-builder svc) | 0 / 2 | worker5 preferred + ci toleration |
+| `arc-runner-public` | arc-runners | factusconsulting (org) | `public-repos` (selected public repos) | actions-runner 2.338.2 | **no — deliberate**, fork-PR node-escape risk | restricted | 0 / 8 | worker5 preferred + ci toleration |
+| `arc-runner-public-docker` | arc-runners | factusconsulting (org) | `public-repos-docker` (selected public repos) | actions-runner 2.338.2 | yes (residual risk documented in values) | restricted | 0 / 2 | worker5 preferred + ci toleration |
+| `dependabot` | arc-runners | factusconsulting (org) | Default | actions-runner 2.337.0 | yes | restricted | 0 / 5 | shared workers only — **no** ci toleration (by design, #1318) |
+| `ai-ops-dk-runner` | ai-ops-ci | ai-ops-dk (own App, kv `ai-ops-dk/github/actions-runner-app`) | Default | actions-runner 2.338.2 | yes | restricted (`ai-ops.dk` label) | 0 / 6 | **hard** `workload: ci` nodeSelector |
+| `dependabot` | ai-ops-ci | ai-ops-dk (own App) | Default | inherits `ai-ops-dk-runner` | yes | restricted | 0 / 2 | inherits |
+
+\* unified to 2.338.2 in the same change that shared the template (see §4);
+`arc-runner-hotlaps` and the org `dependabot` set still wait on Renovate's
+pending 2.337.0 → 2.338.2 bump — the CVE map is already reviewed against
+2.338.2 (`.trivy-cve-map.yaml`).
+
+Each scale set costs one listener pod (~25m / 64Mi requests) when idle;
+only `arc-runner` keeps warm runners (`minRunners: 3`). Retiring scale sets
+saves little runtime — the win is maintenance and audit surface: 8 values
+files to keep in behavioural sync, 10 charts to bump in lockstep, and two
+more privileged DinD pools than needed.
+
+## 2. Who actually uses what (census of the snapshot repos)
+
+`runs-on:` labels, counted per job (matrix entries counted where the matrix
+expands):
+
+| Repo | Labels used | Jobs (workflow) |
+|---|---|---|
+| flux-home itself | `arc-runner` | 14 jobs across 11 workflows (validate, image-update, CVE scans, SonarQube, helm-diff, keycloak builds, ray build) |
+| saga | `arc-runner` ×16, `arc-runner-eval` ×1 | ci (lint/unit-tests/package-smoke/config-and-manifests), build-images (4), promote-images (2), integration (2), e2e, sonarqube, eval-gate preflight + nightly-canary; **eval-gate job → arc-runner-eval** |
+| devsetup | `arc-runner` ×6, `arc-runner-nix` ×1 | validate (checks/tests/nix/validate), scheduled-update (validate/merge); nix build → `arc-runner-nix` |
+| hotlaps | `arc-runner-hotlaps` ×30 | every workflow: ci (incl. build-dotnet/go/rust, ui-tests), deploy-pr-to-dev, release-component (5), sonarqube (4), warm-caches (3), renovate, integration-smoke, verify-deployed-ui, release-chart, build-rust-builder |
+| hotlaps-androidapp | `arc-runner` ×4, `arc-runner-android` ×1 | release, scan-runner-image, devcontainer-ci, build-runner-image → org runner; android-ci build → android runner |
+| llmprobe (public) | `arc-runner-public` ×4, `windows-latest` | release (build-linux ×2 matrix, homebrew, release); chocolatey stays GitHub-hosted |
+| token-usage (public) | `arc-runner-public` ×5, `windows-2025` | release (build-tarball, publish-homebrew), test (chart, nix, shim); publish-chocolatey stays GitHub-hosted |
+
+**Labels with zero observed users among the snapshot repos:**
+
+- `arc-runner-public-docker` — no workflow in any snapshotted repo requests
+  it. The `public-values.yaml` comment names whisper-dictate, inferstat,
+  certwatch and ansible-role-rke2 as public-repo CI too (those repos are not
+  in the snapshot), but attributes them to `arc-runner-public`, not the
+  docker set. → §5 candidate 1.
+- `dependabot` (factusconsulting) — Dependabot-on-self-hosted jobs only
+  match this label via per-repo `dependabot.yml` + the org setting; **no
+  `dependabot.yml` exists in any snapshotted repo**, so the set has nothing
+  to run. → §5 candidate 2. (The ai-ops-dk dependabot set is equally
+  unwired today but is documented as staged for the organisation setting —
+  see `docs/ai-ops-dk-onboarding.md`.)
+- `ai-ops-dk-runner` — used by the ai-ops-dk org's own repos
+  (ai-compliance-dk / Regelkompas; Rust API builds inside DinD), not in the
+  snapshot. Verify against that org before acting.
+
+Windows jobs (`llmprobe`, `token-usage` chocolatey) run GitHub-hosted. There
+is no Windows node pool anywhere; that is a *simplification by omission* —
+adding one would add a runner type, not remove one.
+
+## 3. Why there are ten — the split axes
+
+Most of the count is not duplication; each set differs on at least one of
+three axes that cannot be collapsed by YAML:
+
+1. **Identity / credential.** Where a set registers (org vs repo), and with
+   which GitHub App. arc-runner-hotlaps and arc-runner-android are
+   repo-scoped; ai-ops-dk carries its own org + App by explicit mandate ("no
+   Factus runner App credential is reused" — onboarding doc); Dependabot on
+   self-hosted runners matches the literal label `dependabot`, so any org
+   that wants the feature needs a set named exactly that.
+2. **Security.** Review #689 (org-wide privileged DinD runners without
+   segmentation) produced the current shape: `arc-runner-public` must stay
+   DinD-free (privileged sidecar next to untrusted fork code is a node
+   escape); `restricted` pods get DNS + world only with explicit egressDeny
+   on host/LAN/API, punched with exactly SonarQube (hotlaps set) and
+   Dependency-Track (all restricted sets); `internal` stays open for jobs
+   that need in-cluster services (saga integration, eval's saga-db and
+   ai-infer1/3, nix's builder svc).
+3. **Capacity / scheduling.** Per-pool caps are the blast-radius control:
+   hotlaps ≥3 rusty build jobs would starve the org pool (max 3 with its own
+   OOM-budgeted DinD limits); eval's 1h40m/41%-of-runner-time jobs would hog
+   the shared slots (measured, #1312); android builds need 16Gi pods with
+   required anti-affinity so two never share a worker.
+
+## 4. Pod families — the actual "types"
+
+| Family | Sets | Template kept where |
+|---|---|---|
+| A. Org DinD runner (internal egress) | arc-runner, arc-runner-eval | **shared**: `orglevel-values.yaml` (base) + `eval-values.yaml` (override), since the 2026-12 consolidation below |
+| B. Restricted DinD runner | arc-runner-hotlaps, dependabot (org), arc-runner-public-docker, ai-ops-dk-runner + its dependabot | per-set copies with per-set resources; the ai-ops pair shares via its own base + override |
+| C. Unprivileged runner, no DinD | arc-runner-public | `public-values.yaml` |
+| D. Android runner (custom SDK image, private GHCR + pull secret) | arc-runner-android | `android-values.yaml` |
+| E. Nix eval runner (no DinD, ssh-ng to nix-builder) | arc-runner-nix | `nix-values.yaml` |
+
+Families A–E cannot merge into each other. Helm values merge semantics
+(maps merge, **lists replace wholesale**) is also why only byte-identical
+sets can share a template: a "common dind base" that hotlaps or dependabot
+inherits would drag `arc-runner`'s resource limits, worker5 preference and
+tolerations along as indivisible list fields.
+
+## 5. Consolidation verdicts
+
+### Applied in the 2026-12 consolidation PR
+
+1. **`arc-runner-eval` now inherits `arc-runner`'s template** via the
+   base+override valuesFrom pattern (same as ai-ops-dk's dependabot set).
+   One whole copy of the ~130-line DinD pod spec disappears; Renovate from
+   now on bumps the shared base once for both. **Verified by helm-render
+   diff against chart 0.15.1: the eval set's rendered manifest is
+   byte-identical to before** (not even the `actions.github.com/values-hash`
+   label moved), and the only delta for `arc-runner` itself is the
+   runner image 2.337.0 → 2.338.2 — the reviewed tag its 2.337.0-only CVE
+   findings are already pinned to be fixed by (`.trivy-cve-map.yaml`), and
+   the tag six other scale sets already ran. When editing values, remember:
+   override order = last value wins, lists replace — see the header comment
+   of `eval-values.yaml`.
+2. **Health-check parity for `arc-runner-eval`.** The cluster kustomization
+   health-checked 7 of 8 sets; eval was forgotten in #1312. It now gates the
+   Flux Kustomization like its siblings.
+3. **Runner image drift halved** (see §1 footnote). After Renovate's pending
+   bump for `arc-runner-hotlaps` + `dependabot`, every non-android set will
+   run the same runner tag — which is also the tag the weekly
+   `cve-scan-arc-scheduled` gate has fresh accept-lists for.
+
+### Rejected — merging these would cost more than it saves
+
+| Merge | Why not |
+|---|---|
+| eval → org pool | Undoes #1312: measured 41% slot-hogging by 1h40m judge-bound jobs. The set split was the fix. |
+| hotlaps → org | Different security posture (restricted vs internal) and its own OOM-budgeted DinD limits (2026-08-06 incident, worker5 24Gi budget math) — merging overwrites both with the org template. Also 30 workflow edits for nothing. |
+| public (-docker) → org | Fork-PR code must never reach a privileged or `internal` pod. The runner group boundary *is* the security control; only `arc-runner-public` may take public-repo work. |
+| org dependabot → anywhere | The label `dependabot` is dictated by GitHub's Dependabot-on-self-hosted-runners feature. Its shared-worker-only placement is also deliberate (#1318: no worker5 toleration, keeps its spread). |
+| android → org | Custom SDK image (16Gi pods, anti-affinity) is the entire point. |
+| nix → org | Different executor model: no DinD, nix client from an init container, builds over ssh-ng to the nix-builder StatefulSet. |
+| ai-ops-* → factusconsulting sets | Cross-org isolation is mandated (own App, own namespace, own network policies). Not a consolidation question. |
+
+### Open candidates — need a live GitHub check before acting
+
+**Candidate 1: retire `arc-runner-public-docker`.** Zero census users; a
+privileged DinD pool reserved for workflows that may not exist. Check:
+
+1. Org Settings → Actions → Runner groups → `public-repos-docker`: which
+   repos are members, and do any of their workflows (or dependabot configs)
+   say `runs-on: arc-runner-public-docker`?
+2. If unused: remove `runner-scaleset-public-docker.yaml`,
+   `public-docker-values.yaml`, its kustomization `configMapGenerator` entry
+   and the healthCheck in `clusters/homek8s/github-actions-runners-arc.yaml`;
+   delete the GitHub runner group afterwards. Re-adding later is one values
+   file + one HelmRelease, so this is low-regret.
+
+**Candidate 2: retire (or formally wire) the org `dependabot` set.** No
+snapshot repo has a `dependabot.yml`. If the organisation setting
+"Dependabot on GitHub Actions runners" is off (or repos run Dependabot
+GitHub-hosted), the set is pure ballast — one values file, a privileged DinD
+pool and chart-bump churn for nothing. Same removal steps as above (its
+group is org Default, so no runner-group cleanup). If the feature *is*
+active on some repo, keep — min 0 means it sits idle between update waves.
+
+Candidate 3 (smaller): when `arc-runner-hotlaps` and `dependabot` pick up
+Renovate's 2.338.2 bump, the remaining image-tag divergence across the
+factusconsulting sets disappears on its own — nothing to do, but worth
+knowing it is Renovate's to close, not a manual sweep.
+
+## 6. Adding or removing a scale set — checklist
+
+- New set: copy `runner-scaleset-<name>.yaml`, pin chart to the controller's
+  current version (lockstep rule, `renovate.json`), add a
+  `<name>-values.yaml` + `configMapGenerator` entry, add the healthCheck to
+  `clusters/homek8s/github-actions-runners-arc.yaml`, and read §3 first —
+  a new set needs a reason on all three axes that an existing set cannot
+  cover. If it can be byte-identical to an existing one, make it a valuesFrom
+  override pair instead (see §5.1 / `eval-values.yaml`).
+- Removing a set: confirm census-emptiness *live* (§5 candidate template),
+  delete the HelmRelease + values + generator + healthCheck, clean up any
+  CiliumNetworkPolicy selector that pins to its
+  `actions.github.com/scale-set-name` label, delete the GitHub runner group.
+- Keep the `runner-set` pod label, the `arc.factus.dk/network-profile`
+  (or `ai-ops.dk/network-profile`) label and the `app.kubernetes.io/*` labels
+  in sync on every template — the network policies, dashboards
+  (`gha_*` metrics are labelled `scale_set`) and Kyverno all select on them.
diff --git a/infrastructure/github-actions-runners-arc/eval-values.yaml b/infrastructure/github-actions-runners-arc/eval-values.yaml
index cd624494..d00a4ab5 100644
--- a/infrastructure/github-actions-runners-arc/eval-values.yaml
+++ b/infrastructure/github-actions-runners-arc/eval-values.yaml
@@ -1,183 +1,36 @@
-# GitHub configuration
-githubConfigUrl: "https://github.com/factusconsulting"
-githubConfigSecret: github-config
-
-# Keep offline Helm rendering deterministic. The chart otherwise uses lookup()
-# to discover the controller Deployment, which returns nothing in CI.
-controllerServiceAccount:
-  namespace: arc-system
-  name: actions-runner-controller-gha-rs-controller
-
-# Runner configuration
+# Overrides layered on orglevel-values.yaml for the arc-runner-eval scale set.
+# runner-scaleset-eval.yaml lists the org-level values ConfigMap first and
+# this ConfigMap second, so the two merge like consecutive `helm -f` files
+# (the ai-ops-dk-runner / ai-ops-dk-dependabot pattern): scalars and map keys
+# below override the base, everything else — the entire DinD pod template and
+# its limits, the runner image, the listenerTemplate, the worker5 preference
+# and toleration, and the `arc.factus.dk/network-profile: internal` label —
+# is inherited. Lists replace wholesale in that merge, so never set
+# template.spec.containers, initContainers or volumes here: change
+# orglevel-values.yaml instead (both scale sets change together).
+#
+# Long-running eval jobs, split off arc-runner (2026-11-03, #1312), previously
+# a copy of the arc-runner values. saga's eval-gate runs ~1h40m per job
+# (34 runs, 41% of all arc-runner runner time over 31 Oct–3 Nov) while using
+# almost no CPU or memory — it waits on the LLM judge on ai-infer1 (measured
+# peak: dind 292Mi, runner 154Mi, ~0 CPU). Each run held one of arc-runner's
+# 8 slots for its whole duration; the split keeps them off that pool. The
+# inherited pod spec is deliberate: the job runs in a `container:` and needs
+# saga-db, ai-infer1 and ai-infer3, so it keeps the org set's `internal`
+# network profile and DinD. Limits are arc-runner's (2 x (dind 4Gi +
+# runner 4Gi) = 16Gi), far above the measured use, so they bound a runaway
+# job rather than constrain a normal one.
 #
-# Long-running eval jobs, split off arc-runner (2026-11-03). saga's eval-gate
-# runs ~1h40m per job (34 runs, 41% of all arc-runner runner time over
-# 31 Oct–3 Nov) while using almost no CPU or memory — it waits on the LLM
-# judge on ai-infer1 (measured peak: dind 292Mi, runner 154Mi, ~0 CPU). Each
-# run held one of arc-runner's 8 slots for its whole duration. Same image,
-# dind sidecar and `internal` network profile as arc-runner (the job runs in
-# a `container:` and needs saga-db, ai-infer1 and ai-infer3); only placement
-# and size differ.
+# Scale to zero: a ~30s pod start is noise next to a 1h40m job. Two lets a
+# PR eval and a main eval overlap without queueing; more would only queue
+# more judge calls on ai-infer1.
 runnerScaleSetName: "arc-runner-eval"
 
-# Autoscaling configuration. Scale to zero: a ~30s pod start is noise next to
-# a 1h40m job. Two lets a PR eval and a main eval overlap without queueing;
-# more would only queue more judge calls on ai-infer1.
+# Autoscaling configuration
 minRunners: 0
 maxRunners: 2
 
-# Runner group (optional, leave blank for default)
-runnerGroup: ""
-
-# Listener pods are long-lived control-plane components. Give them a stable
-# QoS class and the same baseline hardening as the controller.
-listenerTemplate:
-  spec:
-    securityContext:
-      runAsNonRoot: true
-      seccompProfile:
-        type: RuntimeDefault
-    containers:
-      - name: listener
-        securityContext:
-          allowPrivilegeEscalation: false
-          capabilities:
-            drop: ["ALL"]
-        resources:
-          requests:
-            cpu: "25m"
-            memory: "64Mi"
-          limits:
-            cpu: "200m"
-            memory: "256Mi"
-
-# containerMode:dind removed — replaced by the explicit template below so the
-# dind sidecar can carry resource limits (chart 0.14.2 hard-codes docker:dind with
-# no resource block under containerMode). Verified via helm render: this reproduces
-# the chart's dind pod spec exactly, only adding dind resources + a pinned image.
-# The dind images are already running today via the chart's containerMode injection.
-
-# Runner template
 template:
   metadata:
     labels:
       runner-set: "eval"
-      arc.factus.dk/network-profile: internal
-  spec:
-    automountServiceAccountToken: false
-    # No host topologySpreadConstraints: spreading over every runner-set pod
-    # scores as high as the worker5 preference and pushed runners off worker5
-    # onto the shared workers (2026-11-03). Placement is the affinity below.
-    # Prefer the dedicated CI node, k8s-worker5 (16 CPU; 7-day average CPU 7%
-    # to 2026-11-03). Two eval pods request 1 CPU, 4Gi and 24Gi of disk. Every
-    # ARC set now prefers worker5, so when they are all busy the overflow lands
-    # on a shared worker; the hard-pinned ai-ops-dk-runner is the one set that
-    # waits instead. Soft preference plus toleration, as in
-    # repolevel-values.yaml: while worker5 is down they fall back to a shared
-    # worker instead of hanging (the 2026-08-06 hotlaps outage). Limits are
-    # arc-runner's (2 x (dind 4Gi + runner 4Gi) = 16Gi), far above the measured
-    # use, so they bound a runaway job rather than constrain a normal one.
-    affinity:
-      nodeAffinity:
-        preferredDuringSchedulingIgnoredDuringExecution:
-          - weight: 100
-            preference:
-              matchExpressions:
-                - key: workload
-                  operator: In
-                  values: ["ci"]
-    tolerations:
-      - key: ci
-        operator: Equal
-        value: "true"
-        effect: NoSchedule
-    initContainers:
-    # Copies the runner's bundled externals into a shared volume for the dind workflow.
-    - name: init-dind-externals
-      image: ghcr.io/actions/actions-runner:2.338.2
-      command: ["cp"]
-      args: ["-r", "/home/runner/externals/.", "/home/runner/tmpDir/"]
-      volumeMounts:
-        - name: dind-externals
-          mountPath: /home/runner/tmpDir
-    # Docker-in-Docker sidecar (k8s native sidecar via restartPolicy: Always; RKE2 1.36).
-    - name: dind
-      image: docker:29.9.2-dind    # pinned; chart injected the floating docker:dind tag
-      args:
-        - dockerd
-        - --host=unix:///var/run/docker.sock
-        - --group=$(DOCKER_GROUP_GID)
-      env:
-        - name: DOCKER_GROUP_GID
-          value: "123"
-      securityContext:
-        privileged: true
-      restartPolicy: Always
-      startupProbe:
-        exec:
-          command:
-            - docker
-            - info
-        initialDelaySeconds: 0
-        timeoutSeconds: 5
-        failureThreshold: 24
-        periodSeconds: 5
-      resources:
-        limits:
-          cpu: "4000m"
-          memory: "4Gi"
-          ephemeral-storage: "30Gi"
-        requests:
-          cpu: "250m"
-          memory: "1Gi"
-          ephemeral-storage: "4Gi"
-      volumeMounts:
-        - name: work
-          mountPath: /home/runner/_work
-        - name: dind-sock
-          mountPath: /var/run
-        - name: dind-externals
-          mountPath: /home/runner/externals
-    containers:
-    - name: runner
-      image: ghcr.io/actions/actions-runner:2.338.2
-      command: ["/home/runner/run.sh"]
-      env:
-      - name: ACTIONS_RUNNER_REQUIRE_JOB_CONTAINER
-        value: "false"
-      - name: DOCKER_HOST
-        value: "unix:///var/run/docker.sock"
-      - name: RUNNER_WAIT_FOR_DOCKER_IN_SECONDS
-        value: "120"
-      resources:
-        limits:
-          memory: "4Gi"
-          cpu: "3000m"
-          ephemeral-storage: "40Gi"
-        requests:
-          memory: "1Gi"
-          cpu: "250m"
-          ephemeral-storage: "8Gi"
-      securityContext:
-        runAsNonRoot: true
-        runAsUser: 1001
-        allowPrivilegeEscalation: true
-        capabilities:
-          add:
-            - SETUID
-            - SETGID
-      volumeMounts:
-        - name: work
-          mountPath: /home/runner/_work
-        - name: dind-sock
-          mountPath: /var/run
-    volumes:
-    - name: work
-      emptyDir:
-        sizeLimit: 40Gi
-    - name: dind-sock
-      emptyDir:
-        sizeLimit: 64Mi
-    - name: dind-externals
-      emptyDir:
-        sizeLimit: 2Gi
diff --git a/infrastructure/github-actions-runners-arc/kustomization.yaml b/infrastructure/github-actions-runners-arc/kustomization.yaml
index 91f95ed7..21f98baa 100644
--- a/infrastructure/github-actions-runners-arc/kustomization.yaml
+++ b/infrastructure/github-actions-runners-arc/kustomization.yaml
@@ -1,3 +1,7 @@
+# GitHub Actions self-hosted runner scale sets (factusconsulting GitHub
+# App). Inventory, per-repo usage census and consolidation rules:
+# docs/arc-runners.md. ai-ops-dk has its own sets in
+# infrastructure/ai-ops-runners (separate org, own GitHub App).
 apiVersion: kustomize.config.k8s.io/v1beta1
 kind: Kustomization
 resources:
diff --git a/infrastructure/github-actions-runners-arc/orglevel-values.yaml b/infrastructure/github-actions-runners-arc/orglevel-values.yaml
index b3965cc8..d885edfc 100644
--- a/infrastructure/github-actions-runners-arc/orglevel-values.yaml
+++ b/infrastructure/github-actions-runners-arc/orglevel-values.yaml
@@ -11,6 +11,14 @@ controllerServiceAccount:
 # Runner configuration
 runnerScaleSetName: "arc-runner"
 
+# This file is also the pod-template base for arc-runner-eval:
+# runner-scaleset-eval.yaml lists this ConfigMap first in valuesFrom and
+# eval-values.yaml second, so the two merge like consecutive `helm -f` files
+# (the ai-ops-dk-runner / ai-ops-dk-dependabot pattern). arc-runner-eval
+# overrides only its identity, cap and runner-set label — the entire pod
+# template below, its limits and the runner image, are inherited. Change the
+# template here and both scale sets change together.
+
 # Autoscaling configuration
 # minRunners 3 (was 1): runners are ephemeral, so every job beyond the warm
 # ones waits for a new pod — 16–56s measured, most of it the dind startup
@@ -85,8 +93,11 @@ template:
         effect: NoSchedule
     initContainers:
     # Copies the runner's bundled externals into a shared volume for the dind workflow.
+    # 2.338.2 — the reviewed tag the public, nix, eval and ai-ops sets already
+    # run (see .trivy-cve-map.yaml); unifying the shared template finished
+    # Renovate's pending bump for this set.
     - name: init-dind-externals
-      image: ghcr.io/actions/actions-runner:2.337.0
+      image: ghcr.io/actions/actions-runner:2.338.2
       command: ["cp"]
       args: ["-r", "/home/runner/externals/.", "/home/runner/tmpDir/"]
       volumeMounts:
@@ -132,7 +143,8 @@ template:
           mountPath: /home/runner/externals
     containers:
     - name: runner
-      image: ghcr.io/actions/actions-runner:2.337.0
+      # Same reviewed tag as the init container; see the note above.
+      image: ghcr.io/actions/actions-runner:2.338.2
       command: ["/home/runner/run.sh"]
       env:
       - name: ACTIONS_RUNNER_REQUIRE_JOB_CONTAINER
diff --git a/infrastructure/github-actions-runners-arc/runner-scaleset-eval.yaml b/infrastructure/github-actions-runners-arc/runner-scaleset-eval.yaml
index 4589d5ba..e7524e2f 100644
--- a/infrastructure/github-actions-runners-arc/runner-scaleset-eval.yaml
+++ b/infrastructure/github-actions-runners-arc/runner-scaleset-eval.yaml
@@ -24,6 +24,13 @@ spec:
     - name: actions-runner-controller
       namespace: arc-system
   valuesFrom:
+    # Merge order is significant: the base ConfigMap (orglevel-values.yaml)
+    # carries the whole shared pod template; the override (eval-values.yaml)
+    # only re-identifies the set — name, cap, runner-set label. Later entries
+    # win, as in the ai-ops-dk dependabot HelmRelease.
+    - kind: ConfigMap
+      name: arc-runner-orglevel-values
+      valuesKey: values.yaml
     - kind: ConfigMap
       name: arc-runner-eval-values
       valuesKey: values.yaml
```
