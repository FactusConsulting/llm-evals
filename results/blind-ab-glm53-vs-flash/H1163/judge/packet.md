# Task H1163 (homelab, IaC cleanup)
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the homelab repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

The message was dictated: "Turku" means Tofu (OpenTofu) and "Hedstner" means Hetzner. This session covers the homelab repository only; the flux-home repository is handled separately. The server itself is destroyed when the user later applies the Tofu change, so you only change the repository.

User request:
I don't want to use the Hedstner server that we used as a check server. Can you delete that and also remove it from Turku? And also clean up anything across Fluxhome and the Homelab repo that uses that?

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
The Hetzner check server (it is `watch1`) is removed from Tofu, Ansible inventory/roles, monitoring, docs and CI in the homelab repo without deleting shared code; `make test-unit` and `tofu fmt` pass; no `watch1` references left.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| test-unit | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |
| tofu-fmt | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |
| rg-watch1 | FAIL (27 matching files) | PASS (0 matching files) | FAIL (7 matching files) | FAIL (10 matching files) |

Details:
- A, rg-watch1: AGENTS.md, docs/secrets.md, tofu/hetzner-watch/hetzner-watch.tf, tofu/hetzner-watch/variables.tf, scripts/ci/test-integration.sh, tofu/hetzner-watch/README.md, scripts/homelab-env.sh
- B, rg-watch1: scripts/homelab-env.sh, docs/config-ownership.svg, scripts/ci/test-integration.sh, docs/netbird/flows.md, tofu/hetzner-watch/hetzner-watch.tf, tofu/hetzner-watch/variables.tf, tofu/hetzner-watch/README.md, docs/config-ownership.d2, ansible/inventory/group_vars/printers_3d.yaml, docs/secrets.md

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/AGENTS.md b/AGENTS.md
index f2911cd4..a7cc6911 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -60,7 +60,6 @@ Host-by-host detail, addresses and external dependencies are in
 | Agents | `openclaw1`, `pentester-runner`, `piagent1` | Autonomous agent fleet |
 | Network/services | `pihole1`, `pihole2`, `nas1`, `minecraft-1` | DNS, storage, misc |
 | Printers | `voron1` | 3D printer host |
-| External | `watch1` | Outside the estate, watching it; reached over NetBird |
 
 ## Execution Policy
 
diff --git a/ansible/exports/cve-pentester-manifest.json b/ansible/exports/cve-pentester-manifest.json
index 67795eae..fd09985e 100644
--- a/ansible/exports/cve-pentester-manifest.json
+++ b/ansible/exports/cve-pentester-manifest.json
@@ -19,8 +19,7 @@
       "ray-worker1",
       "ray-worker2",
       "rpi1",
-      "rpi2",
-      "watch1"
+      "rpi2"
     ],
     "http_scopes": {
       "ai-infer1": {
@@ -98,7 +97,7 @@
       "piagent1",
       "voron1"
     ],
-    "inventory_hosts": 34,
+    "inventory_hosts": 33,
     "kernel_policies": {
       "ai-infer1": {
         "port": 22,
@@ -244,17 +243,13 @@
         "port": 22,
         "status": "read-only-ssh",
         "user": "cve-collector"
-      },
-      "watch1": {
-        "category": "external",
-        "status": "excluded"
       }
     },
     "source": {
       "complete": true,
       "format": "ansible-inventory",
-      "host_count": 34,
-      "sha256": "0d0618649d48bd49dc80f3f812df3e34bf62f8218ee5031cff87fa65e705336b"
+      "host_count": 33,
+      "sha256": "c1de7aa501e7cf224cb15912da036e56ed7983dc495335a06d1db5ce5d0d29dd"
     },
     "unexported_hosts": []
   },
@@ -346,10 +341,6 @@
         "absent": true,
         "host": "rpi2",
         "reason": "Spare Raspberry Pis assigned to no service and powered off (no route on 2026-11-03); if one is powered on, remove absent and give it an SBOM"
-      },
-      {
-        "host": "watch1",
-        "reason": "External Hetzner host reached by NetBird name over the public internet; not reachable by a fixed LAN SSH check"
       }
     ],
     "hosts": [
@@ -715,8 +706,7 @@
       "ray-worker2",
       "rpi1",
       "rpi2",
-      "voron1",
-      "watch1"
+      "voron1"
     ],
     "note": "Reviewed scope: user-facing services plus read-only kernel evidence; every inventory host is accounted for",
     "products_complete": false
diff --git a/ansible/exports/cve-pentester-policy.json b/ansible/exports/cve-pentester-policy.json
index aaa39ab7..eddbd166 100644
--- a/ansible/exports/cve-pentester-policy.json
+++ b/ansible/exports/cve-pentester-policy.json
@@ -46,13 +46,6 @@
       "category": "infrastructure",
       "reason": "Kubernetes control plane was deliberately absent from the active-probing scope; add a kernel-only include here after review"
     },
-    {
-      "action": "exclude",
-      "group": "external_watch",
-      "hosts": ["watch1"],
-      "category": "external",
-      "reason": "External Hetzner host reached by NetBird name over the public internet; not reachable by a fixed LAN SSH check"
-    },
     {
       "action": "exclude",
       "hosts": ["pentester-runner"],
diff --git a/ansible/exports/inventory-hosts.json b/ansible/exports/inventory-hosts.json
index ea7c495c..ae63524f 100644
--- a/ansible/exports/inventory-hosts.json
+++ b/ansible/exports/inventory-hosts.json
@@ -140,11 +140,6 @@
             "address": "192.168.1.208",
             "name": "voron1",
             "user": "pi"
-        },
-        {
-            "address": "watch1.netbird.cloud",
-            "name": "watch1",
-            "user": "ubuntu"
         }
     ],
     "version": 1
diff --git a/ansible/inventory/group_vars/all.yaml b/ansible/inventory/group_vars/all.yaml
index 79dc4c1c..6afcc8b7 100644
--- a/ansible/inventory/group_vars/all.yaml
+++ b/ansible/inventory/group_vars/all.yaml
@@ -28,7 +28,7 @@ baseline_ntp_servers:
   - 192.168.2.11 # pve1
   - 192.168.2.12 # pve2
 # DNS: both Pi-holes; the public fallbacks come from the role default. The
-# Pi-holes themselves and watch1 override this in their own vars.
+# Pi-holes override this in their own vars.
 baseline_dns_servers:
   - 192.168.1.3 # pihole1
   - 192.168.1.4 # pihole2
diff --git a/ansible/inventory/group_vars/external_watch.yaml b/ansible/inventory/group_vars/external_watch.yaml
deleted file mode 100644
index f479b498..00000000
--- a/ansible/inventory/group_vars/external_watch.yaml
+++ /dev/null
@@ -1,46 +0,0 @@
----
-# Hosts outside the estate that watch it.
-#
-# In a group_vars FILE, not inline in hosts.yaml. Those are separate precedence
-# tiers: an inventory group_vars/ file beats inventory-file group vars whatever
-# the group depth, so an inline `netbird_setup_key_class` here loses to
-# group_vars/netbird_agents.yaml and the host enrols as `vms`. That is not a
-# theory — watch1 did exactly that, and had to be deleted and re-enrolled,
-# because setup-key groups are applied at registration only.
-#
-# Its own class rather than `vms`: tofu/netbird/groups.tf says why. In short,
-# `vms` is only ever a policy destination and this host must be a source, and
-# accept rules are additive so an internet-facing box would inherit any future
-# estate-wide grant to `vms`.
-netbird_setup_key_class: external
-
-# Refusing root over SSH is the estate default (roles/baseline/defaults) and only
-# the hypervisors opt out, so this group sets nothing — but it is the host where
-# it matters most.
-#
-# The Hetzner image inverts the distro default: its cloud-init drop-in sets
-# disable_root: false, so a fresh server comes up accepting root with the raw
-# key in /root/.ssh/authorized_keys. The cloud-init template says
-# disable_root: true for future rebuilds, but user_data is ForceNew and ignored,
-# so it cannot reach a running host. The baseline is what does.
-#
-# Losing SSH here is survivable: the ubuntu user has NOPASSWD sudo, and
-# Hetzner's web console bypasses SSH entirely if that fails.
-
-# Off the LAN: no local NTP servers, no Pi-holes — the public fallbacks only.
-baseline_ntp_servers: []
-baseline_dns_servers: []
-
-# The control-plane probe (playbooks/external-watch/k8s-api-probe.yaml). The
-# API VIP is reachable from here only over NetBird, through the port-scoped
-# external_probe_access grant in tofu/netbird/policies.tf.
-#
-# Four failed probes five minutes apart alert after 15 to 20 minutes. A
-# server's planned upgrade or reboot is NotReady for a few minutes, which is
-# well under that.
-k8s_api_probe_cluster_name: homek8s
-k8s_api_probe_url: https://192.168.2.40:6443
-k8s_api_probe_control_plane_nodes: 3
-k8s_api_probe_interval: 5min
-k8s_api_probe_alert_after_failures: 4
-k8s_api_probe_repeat_seconds: 3600
diff --git a/ansible/inventory/group_vars/printers_3d.yaml b/ansible/inventory/group_vars/printers_3d.yaml
index 93144380..b36eec08 100644
--- a/ansible/inventory/group_vars/printers_3d.yaml
+++ b/ansible/inventory/group_vars/printers_3d.yaml
@@ -3,9 +3,8 @@
 #
 # In a group_vars FILE, not inline in hosts.yaml: those are separate precedence
 # tiers, and an inline value loses to group_vars/netbird_agents.yaml whatever
-# the group depth. watch1 enrolled in the wrong NetBird group that way and had
-# to be deleted and re-enrolled — setup-key groups are applied at registration
-# only.
+# the group depth — and since setup-key groups are applied at registration
+# only, the wrong class means deleting the peer and enrolling again.
 netbird_setup_key_class: printers
 
 # No unattended package upgrades. Klipper, Moonraker and Mainsail are installed
diff --git a/ansible/inventory/hosts.yaml b/ansible/inventory/hosts.yaml
index 8f44f1ac..5c69bfc7 100644
--- a/ansible/inventory/hosts.yaml
+++ b/ansible/inventory/hosts.yaml
@@ -272,28 +272,6 @@ all:
           # DSM's /usr/bin/python3 is 3.8 (< ansible-core 2.21's 3.9 floor); python312 package ships this.
           ansible_python_interpreter: /usr/local/bin/python3.12
 
-    # Hosts outside the estate that watch it. Not on the LAN, reached over the
-    # public internet until the mesh carries management — so anything assuming
-    # an internal address has to be checked before it is applied here.
-    # The setup-key class is in inventory/group_vars/external_watch.yaml, NOT
-    # inline here: an inline group var loses to a group_vars/ file regardless
-    # of group depth, so it would silently enrol as `vms`.
-    external_watch:
-      hosts:
-        watch1:
-          # The NetBird name, not the public IPv4. Public tcp/22 exists only
-          # for the bootstrap window — tofu/hetzner-watch closes it the moment
-          # ssh_allowed_cidrs returns to its empty default — so an inventory
-          # pointing at 178.105.74.114 would lose the host on the very change
-          # that is supposed to be routine. The name also survives the peer
-          # being re-enrolled, which the overlay IP does not: watch1 has
-          # already moved once.
-          #
-          # Requires the operator's own machine to be a mesh peer. That is the
-          # intended shape — management arrives over the overlay — but it does
-          # mean a non-peer cannot run this play.
-          ansible_host: watch1.netbird.cloud
-
     # ── Cross-cutting ────────────────────────────────────────────────────────
     # Hosts appear here by name only; their definition lives above.
     #
@@ -329,7 +307,6 @@ all:
         openclaw_pentester:
         minecraft:
         piagent:
-        external_watch:
 
     # Host-agnostic: move the MCP skills server by repointing this group at
     # another host and re-running. It shares openclaw1 but does not depend on it.
@@ -353,7 +330,6 @@ all:
         minecraft:
         k8s_cluster:
         rke2cluster1:
-        external_watch:
         piagent:
 
     # Hosts that run a NetBird agent and become mesh peers.
@@ -377,7 +353,6 @@ all:
         minecraft:
         ai_inference:
         pihole:
-        external_watch:
         printers_3d:
         piagent:
 
diff --git a/ansible/playbooks/external-watch/README.md b/ansible/playbooks/external-watch/README.md
deleted file mode 100644
index 34d1deb7..00000000
--- a/ansible/playbooks/external-watch/README.md
+++ /dev/null
@@ -1,65 +0,0 @@
-# external-watch
-
-Configures what `watch1`, the Hetzner host outside the estate, watches. Every
-other alert path runs inside homek8s and goes down with it.
-`tofu/hetzner-watch/README.md` explains why the host exists and how it is
-reached.
-
-## k8s-api-probe.yaml
-
-A systemd timer runs `k8s-api-probe` every five minutes (role
-`k8s_api_probe`). A probe is healthy when:
-
-- `GET /readyz` on the API VIP answers 200. `/readyz` includes the API
-  server's etcd check, so it fails when etcd has no quorum, even if an
-  orphaned API server still accepts connections.
-- The expected number of control-plane nodes are registered, and all of them
-  are Ready. This catches a server that is NotReady, cordoned or not, while
-  the API still answers.
-
-After `k8s_api_probe_alert_after_failures` failed probes in a row, the probe
-posts to the Slack infrastructure channel. It repeats hourly while the
-problem lasts and posts once more on recovery. Settings are in
-`inventory/group_vars/external_watch.yaml`.
-
-The probe is read-only. Its ServiceAccount, `observability/external-watch-probe`
-in flux-home `infrastructure/monitoring/external-watch-probe.yaml`, may get
-and list Node objects and nothing else.
-
-### First install, and after rotating the token
-
-The token and CA come from the ServiceAccount's token Secret. Copy them into
-Vault, then run the playbook. The subshell stops before `vault kv put` if the
-Secret cannot be read or decoded, so a wrong context cannot blank the stored
-token:
-
-```bash
-(
-  set -euo pipefail
-  s=$(kubectl --context homek8s -n observability \
-        get secret external-watch-probe-token -o json)
-  token=$(jq -er '.data.token | @base64d' <<<"$s")
-  ca=$(jq -er '.data["ca.crt"] | @base64d' <<<"$s")
-  [[ $ca == *'BEGIN CERTIFICATE'* ]]
-  vault kv put -mount=kv watch1/k8s-api-probe token="$token" ca_crt="$ca"
-)
-
-cd ansible/
-ansible-playbook -i inventory/hosts.yaml playbooks/external-watch/k8s-api-probe.yaml
-```
-
-The play needs a NetBird connection to `watch1.netbird.cloud`, like every play
-against this host.
-
-### Checking it
-
-```bash
-ssh ubuntu@watch1.netbird.cloud journalctl -u k8s-api-probe --since -1h
-```
-
-A healthy run logs `healthy`. An unhealthy run lists every problem and the
-consecutive-failure count. The service unit fails only when the probe itself
-is broken, such as a missing credential.
-
-Nothing watches the watcher. If `watch1` or its timer stops, the probe goes
-silent and nothing reports it, so check the journal after changing the role.
diff --git a/ansible/playbooks/external-watch/group_vars/external_watch/vars.yaml b/ansible/playbooks/external-watch/group_vars/external_watch/vars.yaml
deleted file mode 100644
index c46f9911..00000000
--- a/ansible/playbooks/external-watch/group_vars/external_watch/vars.yaml
+++ /dev/null
@@ -1,20 +0,0 @@
----
-# Secrets for the control-plane probe, read inline from Vault at render time
-# (docs/secrets.md).
-#
-# kv/watch1/k8s-api-probe holds the token and CA of the external-watch-probe
-# ServiceAccount, which flux-home creates in infrastructure/monitoring/. The
-# README beside the playbook has the command that copies them into Vault.
-k8s_api_probe_token: >-
-  {{ lookup('ansible.builtin.pipe',
-            'vault kv get -mount=kv -field=token watch1/k8s-api-probe') }}
-k8s_api_probe_ca_crt: >-
-  {{ lookup('ansible.builtin.pipe',
-            'vault kv get -mount=kv -field=ca_crt watch1/k8s-api-probe') }}
-
-# The infrastructure channel's webhook, which Alertmanager's
-# slack-infrastructure receiver also posts to. This alert has to arrive when
-# Alertmanager cannot, so it goes to Slack directly.
-k8s_api_probe_slack_webhook_url: >-
-  {{ lookup('ansible.builtin.pipe',
-            'vault kv get -mount=kv -field=webhookurl shared/slack-node-exporter-alerts') }}
diff --git a/ansible/playbooks/external-watch/k8s-api-probe.yaml b/ansible/playbooks/external-watch/k8s-api-probe.yaml
deleted file mode 100644
index d5f3ca32..00000000
--- a/ansible/playbooks/external-watch/k8s-api-probe.yaml
+++ /dev/null
@@ -1,11 +0,0 @@
----
-# Probes the Kubernetes control plane from outside the estate.
-#
-#   cd ansible/
-#   ansible-playbook -i inventory/hosts.yaml playbooks/external-watch/k8s-api-probe.yaml
-- name: External control-plane probe
-  hosts: external_watch
-  become: true
-  gather_facts: false
-  roles:
-    - k8s_api_probe
diff --git a/ansible/roles/k8s_api_probe/defaults/main.yaml b/ansible/roles/k8s_api_probe/defaults/main.yaml
deleted file mode 100644
index 5c666c8f..00000000
--- a/ansible/roles/k8s_api_probe/defaults/main.yaml
+++ /dev/null
@@ -1,9 +0,0 @@
----
-# Mechanism only. What to probe, how often and when to alert are decisions and
-# come from inventory (inventory/group_vars/external_watch.yaml); the token, CA
-# and Slack webhook come from Vault (playbooks/external-watch/group_vars/).
-k8s_api_probe_config_dir: /etc/k8s-api-probe
-k8s_api_probe_script_path: /usr/local/bin/k8s-api-probe
-k8s_api_probe_packages:
-  - curl
-  - jq
diff --git a/ansible/roles/k8s_api_probe/files/k8s-api-probe.sh b/ansible/roles/k8s_api_probe/files/k8s-api-probe.sh
deleted file mode 100644
index a774d49e..00000000
--- a/ansible/roles/k8s_api_probe/files/k8s-api-probe.sh
+++ /dev/null
@@ -1,111 +0,0 @@
-#!/usr/bin/env bash
-# Probes the Kubernetes control plane from outside the estate and posts to
-# Slack when it stays unhealthy. Run by k8s-api-probe.service, which supplies
-# the credentials and state directory and the K8S_API_PROBE_* settings.
-#
-# Healthy means: GET /readyz on the API answers 200 (it fails when the API
-# server cannot reach etcd), and the expected number of control-plane nodes
-# exist and are all Ready.
-#
-# Exits 0 when the probe ran, healthy or not. A non-zero exit means the probe
-# itself is broken.
-set -euo pipefail
-# The token and webhook are written to files below; keep them owner-only.
-umask 077
-
-: "${CREDENTIALS_DIRECTORY:?}" "${STATE_DIRECTORY:?}" "${RUNTIME_DIRECTORY:?}"
-api_url=${K8S_API_PROBE_URL:?}
-expected_nodes=${K8S_API_PROBE_CONTROL_PLANE_NODES:?}
-alert_after=${K8S_API_PROBE_ALERT_AFTER_FAILURES:?}
-repeat_seconds=${K8S_API_PROBE_REPEAT_SECONDS:?}
-cluster=${K8S_API_PROBE_CLUSTER_NAME:?}
-
-state_file=$STATE_DIRECTORY/state
-# The token and webhook go to curl through files, never argv, which any local
-# user can read from /proc.
-auth_header=$RUNTIME_DIRECTORY/auth-header
-slack_config=$RUNTIME_DIRECTORY/slack.curlrc
-printf 'Authorization: Bearer %s\n' "$(<"$CREDENTIALS_DIRECTORY/token")" >"$auth_header"
-printf 'url = "%s"\n' "$(<"$CREDENTIALS_DIRECTORY/slack-webhook")" >"$slack_config"
-
-api_get() {
-  rm -f "$RUNTIME_DIRECTORY/body" "$RUNTIME_DIRECTORY/error"
-  curl --silent --show-error --max-time 10 \
-    --cacert "$CREDENTIALS_DIRECTORY/ca.crt" \
-    --header "@$auth_header" \
-    --output "$RUNTIME_DIRECTORY/body" --write-out '%{http_code}' \
-    "$api_url$1" 2>"$RUNTIME_DIRECTORY/error" || true
-}
-
-notify() {
-  jq --null-input --arg text "$1" '{username: "watch1", text: $text}' \
-    | curl --silent --show-error --fail --max-time 10 \
-        --config "$slack_config" \
-        --header 'Content-Type: application/json' --data @- >/dev/null
-}
-
-problems=()
-
-code=$(api_get /readyz)
-if [[ $code != 200 ]]; then
-  # A failing /readyz lists every check; keep the failed ones ("[-]...").
-  detail=$({
-    cat "$RUNTIME_DIRECTORY/error"
-    grep -F -- '[-]' "$RUNTIME_DIRECTORY/body" 2>/dev/null || head -c 300 "$RUNTIME_DIRECTORY/body" 2>/dev/null || true
-  } | tr -s '\n' ' ')
-  problems+=("API $api_url/readyz answered HTTP $code: $detail")
-else
-  code=$(api_get '/api/v1/nodes?labelSelector=node-role.kubernetes.io%2Fcontrol-plane')
-  if [[ $code != 200 ]]; then
-    problems+=("listing control-plane nodes answered HTTP $code")
-  else
-    count=$(jq '.items | length' "$RUNTIME_DIRECTORY/body")
-    if ((count < expected_nodes)); then
-      problems+=("only $count of $expected_nodes control-plane nodes are registered")
-    fi
-    while IFS= read -r node; do
-      [[ -n $node ]] && problems+=("control-plane node $node is not Ready")
-    done < <(jq -r '.items[]
-      | select(any(.status.conditions[]?; .type == "Ready" and .status == "True") | not)
-      | .metadata.name' "$RUNTIME_DIRECTORY/body")
-  fi
-fi
-
-failures=0
-alerted_at=0
-if [[ -r $state_file ]]; then
-  read -r failures alerted_at <"$state_file" || true
-fi
-now=$(date +%s)
-
-if ((${#problems[@]} == 0)); then
-  # alerted_at stays set until the resolve is delivered, so a failed post is
-  # retried on the next healthy probe.
-  if ((alerted_at > 0)); then
-    if notify ":white_check_mark: RESOLVED: $cluster control plane is healthy again, seen from watch1."; then
-      alerted_at=0
-    else
-      echo "Slack notification failed; retrying the resolve on the next probe" >&2
-    fi
-  fi
-  echo "0 $alerted_at" >"$state_file"
-  echo "healthy"
-  exit 0
-fi
-
-failures=$((failures + 1))
-summary=$(printf -- '- %s\n' "${problems[@]}")
-echo "unhealthy, consecutive failure $failures:"
-echo "$summary"
-
-if ((failures >= alert_after && now - alerted_at >= repeat_seconds)); then
-  if notify ":rotating_light: $cluster control plane unhealthy for $failures consecutive probes from watch1 (outside the estate):
-$summary
-Runbook: homelab ansible/playbooks/homek8s/README.md, section 'When the control plane will not start after losing quorum'"; then
-    alerted_at=$now
-  else
-    echo "Slack notification failed; retrying on the next probe" >&2
-  fi
-fi
-
-echo "$failures $alerted_at" >"$state_file"
diff --git a/ansible/roles/k8s_api_probe/handlers/main.yaml b/ansible/roles/k8s_api_probe/handlers/main.yaml
deleted file mode 100644
index c28484f7..00000000
--- a/ansible/roles/k8s_api_probe/handlers/main.yaml
+++ /dev/null
@@ -1,4 +0,0 @@
----
-- name: Reload systemd
-  ansible.builtin.systemd:
-    daemon_reload: true
diff --git a/ansible/roles/k8s_api_probe/meta/main.yaml b/ansible/roles/k8s_api_probe/meta/main.yaml
deleted file mode 100644
index 8ed51e2e..00000000
--- a/ansible/roles/k8s_api_probe/meta/main.yaml
+++ /dev/null
@@ -1,16 +0,0 @@
----
-galaxy_info:
-  role_name: k8s_api_probe
-  author: Lars W. Andersen
-  license: MIT
-  min_ansible_version: "2.14"
-  description: >-
-    Probes the Kubernetes control plane from a host outside the cluster
-    (/readyz on the API VIP and the Ready condition of the control-plane
-    nodes) and posts to Slack when it stays unhealthy. Needs systemd 247 or
-    newer for LoadCredential.
-  platforms:
-    - name: Ubuntu
-      versions:
-        - noble
-dependencies: []
diff --git a/ansible/roles/k8s_api_probe/tasks/main.yaml b/ansible/roles/k8s_api_probe/tasks/main.yaml
deleted file mode 100644
index d7901fb9..00000000
--- a/ansible/roles/k8s_api_probe/tasks/main.yaml
+++ /dev/null
@@ -1,108 +0,0 @@
----
-- name: Validate the probe settings
-  ansible.builtin.assert:
-    that:
-      - k8s_api_probe_url is match('^https://')
-      - k8s_api_probe_control_plane_nodes | int > 0
-      - k8s_api_probe_alert_after_failures | int > 0
-      - k8s_api_probe_repeat_seconds | int > 0
-    fail_msg: >-
-      k8s_api_probe settings are incomplete: url={{ k8s_api_probe_url }},
-      control_plane_nodes={{ k8s_api_probe_control_plane_nodes }},
-      alert_after_failures={{ k8s_api_probe_alert_after_failures }},
-      repeat_seconds={{ k8s_api_probe_repeat_seconds }}
-
-# Reports presence and shape only. An empty Vault field would otherwise
-# install a probe that fails every run and reports the cluster down.
-- name: Validate the credentials read from Vault
-  ansible.builtin.assert:
-    that:
-      - k8s_api_probe_token | length > 0
-      - k8s_api_probe_ca_crt is search('BEGIN CERTIFICATE')
-      - k8s_api_probe_slack_webhook_url is match('^https://hooks\.slack\.com/')
-    fail_msg: >-
-      A k8s_api_probe credential is missing or malformed (token length
-      {{ k8s_api_probe_token | length }}, CA is PEM:
-      {{ k8s_api_probe_ca_crt is search('BEGIN CERTIFICATE') }}, webhook is a
-      Slack URL: {{ k8s_api_probe_slack_webhook_url is match('^https://hooks\.slack\.com/') }}).
-
-- name: Install the probe's tools
-  ansible.builtin.apt:
-    name: "{{ k8s_api_probe_packages }}"
-    state: present
-    update_cache: true
-    cache_valid_time: 3600
-
-- name: Create the credentials directory
-  ansible.builtin.file:
-    path: "{{ k8s_api_probe_config_dir }}"
-    state: directory
-    owner: root
-    group: root
-    mode: "0700"
-
-# Root-only files. systemd hands them to the unprivileged service through
-# LoadCredential, and each run reads them afresh, so no restart is needed.
-- name: Install the probe credentials
-  ansible.builtin.copy:
-    dest: "{{ k8s_api_probe_config_dir }}/{{ k8s_api_probe_credential.name }}"
-    content: "{{ k8s_api_probe_credential.value }}\n"
-    owner: root
-    group: root
-    mode: "0600"
-  loop:
-    - { name: token, value: "{{ k8s_api_probe_token }}" }
-    - { name: ca.crt, value: "{{ k8s_api_probe_ca_crt }}" }
-    - { name: slack-webhook, value: "{{ k8s_api_probe_slack_webhook_url }}" }
-  loop_control:
-    loop_var: k8s_api_probe_credential
-    label: "{{ k8s_api_probe_credential.name }}"
-  no_log: true
-
-- name: Install the probe script
-  ansible.builtin.copy:
-    src: k8s-api-probe.sh
-    dest: "{{ k8s_api_probe_script_path }}"
-    owner: root
-    group: root
-    mode: "0755"
-
-- name: Install the probe service and timer
-  ansible.builtin.template:
-    src: "{{ k8s_api_probe_unit }}.j2"
-    dest: "/etc/systemd/system/{{ k8s_api_probe_unit }}"
-    owner: root
-    group: root
-    mode: "0644"
-  loop:
-    - k8s-api-probe.service
-    - k8s-api-probe.timer
-  loop_control:
-    loop_var: k8s_api_probe_unit
-  notify: Reload systemd
-
-- name: Flush handlers so systemd knows the units
-  ansible.builtin.meta: flush_handlers
-
-# Absent only on a fresh install under --check, where nothing was written.
-- name: Check whether the timer unit exists
-  ansible.builtin.stat:
-    path: /etc/systemd/system/k8s-api-probe.timer
-  register: k8s_api_probe_timer_file
-
-- name: Enable and start the probe timer
-  ansible.builtin.systemd:
-    name: k8s-api-probe.timer
-    enabled: true
-    state: started
-  when: k8s_api_probe_timer_file.stat.exists
-
-# A oneshot start returns when the script exits and fails if it exits
-# non-zero, which happens only when the probe itself is broken. An unhealthy
-# cluster still exits 0; its result is in the journal.
-- name: Run the probe once to prove it works
-  ansible.builtin.systemd:
-    name: k8s-api-probe.service
-    state: started
-  changed_when: false
-  when: not ansible_check_mode
diff --git a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.service.j2 b/ansible/roles/k8s_api_probe/templates/k8s-api-probe.service.j2
deleted file mode 100644
index 6e747119..00000000
--- a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.service.j2
+++ /dev/null
@@ -1,25 +0,0 @@
-# {{ ansible_managed }}
-[Unit]
-Description=Probe the {{ k8s_api_probe_cluster_name }} control plane from outside the cluster
-Wants=network-online.target
-After=network-online.target
-
-[Service]
-Type=oneshot
-DynamicUser=yes
-StateDirectory=k8s-api-probe
-RuntimeDirectory=k8s-api-probe
-RuntimeDirectoryMode=0700
-LoadCredential=token:{{ k8s_api_probe_config_dir }}/token
-LoadCredential=ca.crt:{{ k8s_api_probe_config_dir }}/ca.crt
-LoadCredential=slack-webhook:{{ k8s_api_probe_config_dir }}/slack-webhook
-Environment=K8S_API_PROBE_URL={{ k8s_api_probe_url }}
-Environment=K8S_API_PROBE_CLUSTER_NAME={{ k8s_api_probe_cluster_name }}
-Environment=K8S_API_PROBE_CONTROL_PLANE_NODES={{ k8s_api_probe_control_plane_nodes }}
-Environment=K8S_API_PROBE_ALERT_AFTER_FAILURES={{ k8s_api_probe_alert_after_failures }}
-Environment=K8S_API_PROBE_REPEAT_SECONDS={{ k8s_api_probe_repeat_seconds }}
-ExecStart={{ k8s_api_probe_script_path }}
-NoNewPrivileges=yes
-ProtectSystem=strict
-ProtectHome=yes
-PrivateTmp=yes
diff --git a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.timer.j2 b/ansible/roles/k8s_api_probe/templates/k8s-api-probe.timer.j2
deleted file mode 100644
index 30979f39..00000000
--- a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.timer.j2
+++ /dev/null
@@ -1,10 +0,0 @@
-# {{ ansible_managed }}
-[Unit]
-Description=Probe the {{ k8s_api_probe_cluster_name }} control plane every {{ k8s_api_probe_interval }}
-
-[Timer]
-OnBootSec=2min
-OnUnitActiveSec={{ k8s_api_probe_interval }}
-
-[Install]
-WantedBy=timers.target
diff --git a/ansible/roles/netbird_agent/tasks/flags.yaml b/ansible/roles/netbird_agent/tasks/flags.yaml
index 35647ee8..7a89e091 100644
--- a/ansible/roles/netbird_agent/tasks/flags.yaml
+++ b/ansible/roles/netbird_agent/tasks/flags.yaml
@@ -113,7 +113,7 @@
 #
 # One transient systemd unit does the down, the up, and the wait for
 # "Management: Connected", for two reasons. A host reached over the overlay
-# itself (watch1) loses this SSH session at the down, and a unit under
+# itself loses this SSH session at the down, and a unit under
 # systemd — not under the session — carries on to the up regardless; the
 # controller then sees the host unreachable for the rest of this run, and the
 # next run finds it reconnected. And `throttle: 1` only serialises a single
@@ -134,7 +134,7 @@
       # good file goes back immediately after the down, not after the up: the
       # baseline's DNS bootstrap ran first this play, so what the snapshot holds
       # is already correct. A trap puts it back on every exit path too, so a
-      # failed up does not strand an overlay-only host (watch1) on the stale
+      # failed up does not strand an overlay-only host on the stale
       # file. Only a file-mode resolv.conf is saved — the systemd-resolved
       # symlink's config is a persistent drop-in NetBird cannot touch.
       #
diff --git a/docs/config-ownership.d2 b/docs/config-ownership.d2
index d286a19a..1bf5c4b4 100644
--- a/docs/config-ownership.d2
+++ b/docs/config-ownership.d2
@@ -39,7 +39,6 @@ tofu: "OpenTofu — existence" {
   a: "tofu/proxmox-k8scluster,\nai-model-host, openclaw, …\nVMs on the hypervisors" {class: thing}
   b: "tofu/cloudflare\nthe DNS zones and their records" {class: thing}
   c: "tofu/netbird\ngroups, policies, setup keys" {class: thing}
-  d: "tofu/hetzner-watch\nwatch1, its firewall" {class: thing}
   note: "Creates and destroys. Does NOT configure\na running host — see the seam below." {shape: text; style.font-size: 12}
 }
 
@@ -68,7 +67,6 @@ loader -> tofu: "TF_VAR_*"
 loader -> ansible: "vault lookup in group_vars"
 
 tofu.a -> ansible: "host exists →\nAnsible configures it" {style.stroke-width: 2}
-tofu.d -> ansible: "" {style.stroke-width: 2}
 tofu.c -> ansible: "setup key via Vault" {style.stroke-dash: 3}
 tofu.c -> flux.b: "operator PAT via Vault" {style.stroke-dash: 3}
 
@@ -78,8 +76,8 @@ seam: "THE SEAM: cloud-init is boot-time only.\n\nuser_data is ForceNew and carr
   shape: rectangle
 }
 
-tofu -> seam {style.stroke-dash: 4}
-seam -> ansible {style.stroke-dash: 4}
+tofu -> seam: {style.stroke-dash: 4}
+seam -> ansible: {style.stroke-dash: 4}
 
 nowhere: "Where secrets must NOT go — all three hit in one day:\n\n· a saved `tofu plan -out` file — a zip holding state\n  and every variable in cleartext (PR #640)\n· container Config.Env — readable via docker inspect\n· a GitHub secret — rotates independently of Vault,\n  so the nightly eventually reports a stale token as drift" {
   class: warn
diff --git a/docs/config-ownership.svg b/docs/config-ownership.svg
index 7ea1cb36..3122c902 100644
--- a/docs/config-ownership.svg
+++ b/docs/config-ownership.svg
@@ -1,23 +1,23 @@
-<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2104 1729"><svg class="d2-1087676184 d2-svg" width="2104" height="1729" viewBox="-89 -89 2104 1729"><rect x="-89.000000" y="-89.000000" width="2104.000000" height="1729.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
-.d2-1087676184 .text {
-	font-family: "d2-1087676184-font-regular";
+<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 1988 1679"><svg class="d2-1605402163 d2-svg" width="1988" height="1679" viewBox="-89 -89 1988 1679"><rect x="-89.000000" y="-89.000000" width="1988.000000" height="1679.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
+.d2-1605402163 .text {
+	font-family: "d2-1605402163-font-regular";
 }
 @font-face {
-	font-family: d2-1087676184-font-regular;
+	font-family: d2-1605402163-font-regular;
 	src: url("data:application/font-woff;base64,d09GRgABAAAAABXUAAoAAAAAILwAAguFAAAAAAAAAAAAAAAAAAAAAAAAAABPUy8yAAAA9AAAAGAAAABgXd/Vo2NtYXAAAAFUAAABAgAAAYYqxk1eZ2x5ZgAAAlgAAA4zAAATxMmCfCFoZWFkAAAQjAAAADYAAAA2G4Ue32hoZWEAABDEAAAAJAAAACQKhAYKaG10eAAAEOgAAADxAAABIIWDDlFsb2NhAAAR3AAAAJIAAACSx1jCaG1heHAAABJwAAAAIAAAACAAYAD2bmFtZQAAEpAAAAMjAAAIFAbDVU1wb3N0AAAVtAAAAB0AAAAg/9EAMgADAgkBkAAFAAACigJYAAAASwKKAlgAAAFeADIBIwAAAgsFAwMEAwICBGAAAvcAAAADAAAAAAAAAABBREJPAEAAIP//Au7/BgAAA9gBESAAAZ8AAAAAAeYClAAAACAAA3icnNBLblIBHMXh7wooKiooKr7wIorvB4KI4At14sDEGKNDdWjcAWNX4E5sB520TbqQNjTpKkqbf5Mb2qbTnvmX/HKQyElQkk/G6Evl1aSabrvrnvseeOiRx9q6evqGPvrsq+9++Om3sYW0mrYa/yKYyTsH5BOdTA6MfPLFt0z+8mdfxrq6ivMuuKiopKAc27EV09iMaazEcizFYqzGRszHXPydtCaVtf9Z++GWGOl75bW33ul6oePNXm/bU8/0HJGTV3DUMUXHnXBSySmnnVFWcdY5L31QnZXXXHLZFVddU3ddquGGpptuaWW/7H46NPDce3YAAAD//wEAAP//kWU8bAAAeJyMWH1wG+WZf95Xa60dyZZlSV7JlqyPtbXWt63Vai3JlmxZkr+/JH/Eju3gxI7tOEkTp0cmbZrQYiAFSnXXMHAQaNpmBriDI73OJDCZuT/IkDNHgGuvB6WQlOvcuMxB28PnXg+KVze7kh0HrjP3h2Z3dt59Pn7P7/k9zwqKYBwAc/gcyKAEVFABOgBWbVXXWRmGJnmW52lKxjNITY6j94UsQl0BIhgkGuMfxU+eOYN2n8bnNg+FV+bnX50+cUL4ztqHgh+9+SFgkAFgE85CCagBNCTL2O0MLZfLNKyGZmjydfOr5gpLOaGy/PLW9K3x6O9j6Cuzs/zhUOiwMIGzm0dXVwEAZDABgGtxFtRQBbQYG+uvrNRp5aROushpGesPcgE7Tau3biautc+FGn2RntjR7tMzw919fXPLI9NTo8s4a0mFGwdUhKI/0TrqRCfD/lDD5kYs3hICAASB3AauxufBBFBks9u5QDDI+isp0m6nbXK5TltZyfqDPCWXo3T6mz29K5nmSaOnKu6MTrH+PVFft9nL7FMOPb508PF0oyVotLXdnU6fjNfbAh4/AGAplwDOQrGIiZSJTiunme24Lz7+9FOPjvQcP378eA/OPnf+qb9LPHTq1H1SbBMA6BbOgkKqj86qY3W0zqqbQF8T3v30U9SIs6k3O37XsX325xL2t8+qpZOffYazqVsp4Zfb+drxebD8uXzFdDmaY9VyOZocvb+3/+xYYsroNcT98X3csUW6VfPQO+bFQspsTbCqtu3u9Km/1FX8bVL42OoqxIL9W3GLzGLVtNqqnsigxuFh4S2cFX6LNJtHESe8vhU7vICzIn/E8xMZkQwFO9/AWbE2rJrVVFZSbDDIa0RrgSBPkzJaxtCVlTr1xOxpJaUklDrlqbn+YhkROMWfChAyEmeFH9qSNlvShqY3j6JF95LrUeF5NPyoa8ktPLblG3twFjR5HxRrt3NivFuWR3/bQcjIgdHfdRCEaG/2rH8pgDKbR9FTDzQuBITnAEuYzuHzoPoCiySyMv6gVGqbRCbUmz7T0XEmnTnd2Xk6ExlrOLh798GG3crhJxYXHxsaemxx8YnhrvaT6a898sjX0ifbYZtDCglP7Y5uoGn1bfpf7T4Svf/QoX2jmbHRaZytHemcnxU+R51tqQ5+24YFZ6EMqJ0dpaFlO8280b4QGUw8M/30iSN96XTfEZylhxK9U2rh10gnfITGY61tAZBwc+Y20O/xefBIGTO81CdcwG5nGC++k1Vi3hRVg0U0UHnybpef3su2dZoazdPmFgc3HYnM0p6aLi/fbvVXTdlbaoOzSs4drvNEGmz1xjJHqTPe4B/weGqDJmvAbXZUKerLPW2NgRE/IDACoM9xFkgxK5qz6mj1r6+jD67j7lRq83I+VhEAGc5CKQAr28Ej2c9+Nr5YUa0hKozqxZF/xlnh6fBcODwXRvsk/lEA+DOcBesX3tthgZblNY6U/fCh0WSJtoRQ6BV7evco9UqipGJXcvDs7P4SVTFBVhTP4KzwJHeQ45YCaE54MrCUv9s8ih6yd9ntXXbhL/JcQj9G61AFtQCUTaQSH5BgJBkJVJ2aFh0yYptKDftKy9B3n1S76p3dJottf3h8MEHKbEOVdJQ+OeNXdrUNjqjNTbRFG6p0HN4jvB02OuM28wOqZp+jDjCkcxvoT3gVNAVFYGiSVrM6Mu8rz988fUX1RQ5bl0VGxtPYOlC/d19kb6p5IJI0t9KWmNJq8uPVV3abmPuPZe6OJucnBvfbLDkjla+BN7eBXkTrYr3+vO6IMlvRutDcthRtSBqcOp/JnWQy7bZwZa11UNm8PJhebrZRQY3eN9KUmTdpeZNV5LYvt4He3cohj5lknOHYLbB4btvR/+w5EpnhnVELkUmQMmOvobXZHKphYvaU8r6TA8ejNVWZq5tNIaMj2S4YKV+maWw/YCn+f0LroAfzHRmITWTdHhIyqwQVotoORmOz/NQcwsJLRWMpOlJtMg+8johYiB1StiwPDC5HTy2UGkr6JnXqoLYG2bv7BiScagBQDP88P5NpjucCBZxom07S9Lvi8WQX5SyvqDYm5ufRj6JFfd1jJWRMOd3XLkxJ89OTs6CP0To0Qgv0bbOIs++4SEZZHV0YqDYmX4NCzWX+25KlKWiDzZ4/89/jR+3WCoNNo2f8w43a2tLnZtVUw6CfsZVW1DVOj4w0H+l1tjS7XM0twdQw6xsus5ZX6Xs+SMTMoUpCUW80e0sJbcLF9TvJolg5Zw70OtSKai1Vw7d4en3oxzGOa27muJhwtsVuqyIIjVPHeCVs0gDoHbxaUMEtjorTQOKnOp2W0X3+vo60u6EuUodXX5m1+mamhBvIkYja64QLkMtBEgB+gi9ju3Qnh9Qp2La9hldBmZ9BrIYlNTRD6tJDsrf2/OjliUf24FWhBsE14eZ/HLyn8E5uA36BV0GVx1jNqrdp/JzXkS4rIUhSUVypDHH4wOY5jRqhKEHkfeFP0LqkK2pWlBKxGndkQ25f0wlSZul1NcVU9n53T1fa7Q0m0m5fMIHWUrSv0e0IbKXYI1woXLawQusFrAo+dmKVIGV0/zZYkrE7sCpw/j/ROqig+v+ca9scQarIfCw2H2k+EIsdaI719cWi/f2Ffm1eTg8uNyfmM8MLC8OZeZA0h0V/QuuFfr0dncREO0PpNDs1R4zUOuCa3hfZ22Rrt+ETkuTEaq3RN/BPmoz1DxxL3x2tqRq5iOR3aI6oCyx6d8tPEcdL5rfJz7Nq2U5dQPcTph5nXhxarbg4/ta2MLzxwm5jvSQOJpN3sw/JbyvDFnem0Xphw8tnU1C2PNCGToeJKldqVeZ2A1rb7Q3u6iQIf1RYzfPImNtA96J1cEo82jlLpVH6hUmaH6Q/DUzTDkvC1dBgZattcef4gKffWG8IWryumoZqOuFxDCgZI2+weswGG7Wr1Mo5IgMWKqDRO42USacotfJeJl4v+dfnNlASHxHnncRjmuN5VhKbbT5/1N/S2bsree+9VmdpjbJc61NOdKLSaNHZs+3CuqexhIiSCslWT24DvYnWRN7d0RPqghR/0NeZcTXYIzYRF1uvcmYKBYR3ElHGhcaFqt76BkBiD6J/RGtfntdXXxyZVFAKQkHtmhx6Hq0JH9d20nRnLdIKVWIeAPgyWvv/zevvPzDcWVxGEsXlJT2DvSXqYqJYRXb0f2s2VaIqIYrLdyXQmvAbW7vN1m5Dhh13VaiITtTVJWnhc0BQBoAuoTUwALA8w1IFVzxLUnTh+4cky77/vfE2hb6UUFQqIqPfe3q8o7SqjCjVK+PCh0sap1br1Cx98odjlW6dzkUdk3BU5nwSBtU7OcHzd8BRhifKTcryYm2JI6hSXBvZrzAoCIV219jgFbUv+VM50YaLIp5a9Bvhv8ydNmunBZVurjf0ekT7ZgD0XbQmfS9wSFyckFVnRvDvqDcHqNiNTrS7hW+3S33kzm2gV/GDoNhiSKDQrjs14NO7Dh++a+/hw3ubEommpmRS+cKFHzz77A8uvBA/8/DDX//6ww+fkfIaAEBX8GlJZ8XxzAWDvCjmA3/1VXdbVWwlgd7miqnyzeuJfG9U5TbQP+AHv9wbNLe9WG9tRre/ED/uPWBxmvqbwt3MeG9iwBZh69tN7rqJpsyh1kB4sGmvkqeDNd5Wzh6yxCxBqy9YawrQnpG+cLeWKM3Em9JuwGI/o3/Fp6FEZDPPitNTLKeGs3JIjJnWLawSiFBWlbHCvyH15NjY+stVnQbKTQmBS0H0uPDV+CURv4bcBnpNwq8eANnk5FYSsi9vQrcXL1Rk7qwp7mjxtUYC0dlw8iuxQE+1V9NU4+n24ZpBJrM/MII6691T+/pi0S7h+cS3D9xzvoMxsVQ1e2KuzrV/X8tkQNoHHLkNtIofBDO4ISThKHndsQqI/khdXllkO79XZAUhkhTys+ZpnuZr6GBDms3MGOu1Jr+FnVJb6DDnjjgSRU3JhgGvnR1Qegb9zrbGcsLQ6W/sdtzVbY34VES5u8Xl6/egBVMr7Ys3+ex+Wrgea3QE7BWGlJtL5uvdltuAl2BZ/HbcybRvGGjaoKdpJV1tomlTNS2e9eVG4TosQwUAxQSDjNxG73ilXetqQFiO9XStwVKX+psGTawemYzV5oCndQbEXUDyhd7DDLAAaBHk4jWXy9u943lAej6d25Adh2WwA2sCYIBFhwCABBZflWIfRC/Cs/jvoQhAwzAsSe4vl+2WlaMXn5mcfAYQOOA9pEJV4ncuz7E6x9p7sRhIz3+F/4j0+edWnQO/+atQSIwPyeAl9E1MSnGoCrrwLfRh7mXxLMVZdUr0/mmel3aRQVSC3xc1k8ovepRUM+rtaCoVZcOhUPjS3M2VlVuz+r03l5dv7gUE9twg3Cy8w0hVF/tLp5WPS+fZaCp1qXBaP3trZeUmINiVuwsN4euSf8SiXUjRLPzhguzA50/k6xdGF9ECXhV1UcPwDE/xLMVTJEUyD9aHZlQHShpL5lUzTUwHumiarvcaDi3pvfXTplGxT8Si/gt+EKpFdWJ5msv/WFL66WjpR/M0qWF5esIwOFYxMklx1H16Tj8k3hs4/YrBslKxciN0LnzlypUr4XOhGzduoKJz+dhssIDewm6RW9JfHJw05HS/uHy57fLlhWvRa9ei18RzTO4TPIBJURuLGN7KWRke6VDM9ZrQjS6/5kLlKu/VxFWv8EcCJF7cg1tQh6wUSOiQqlTYCeAiWtv6TyOdRmvijMq9hruBx5fFGNQ7yKo3m/V6sxl3mwz6mhq9wQSAcsdwCzTJSkUbGoanyp4Kfwe3/DX/DPwvAAAA//8BAAD//x3gPO8AAAEAAAACC4UNlAVnXw889QADA+gAAAAA2F2goQAAAADdZi82/jr+2whvA8gAAAADAAIAAAAAAAAAAQAAA9j+7wAACJj+Ov46CG8AAQAAAAAAAAAAAAAAAAAAAEh4nDTKPy97YQDF8e85d/glvzSEgUaaulEh9afXcEMQg8FEQp7NI+kqYvIObBZ2M5PdbK7FYvAu8CTStNMVFdM5yffjG47pgXMyHxC9TelToseJeif6jNLXRP0j+o3oK6JvKb1O9CbRUyy5TsMZZJNMa0DpNkE9Ol6m0CcdzdPUgFXnBPrs6YNARch2CG4R3BzZMPInBN3TUKDunH29UvMLdT0x9vP1wKwSK0ocKjGjxIQSa0q0GbLLkOJvs0e6DDnSBu0s/+36oqaCoIIFdfmvO7aUaCkx53MW3eSSPgGqZ6guvgEAAP//AQAA//89pzkwAAAAAAAALAAsAFAAhgC2ANQA6gD+ATABSAFUAYYBqAHYAfoCIgJmAngClALOAwYDOgNoA5oDzgPwBFwEfgSKBKQEwATyBRQFQAV0BagFyAYIBi4GUAZsBqYG0gcCBxgHPgdWB5QHuAf4CE4IZAiECJAInAisCLwIyAjUCN4I6gkECR4JLglMCXwJkAmoCbIJvgnUCeIAAAABAAAASACMAAwAZgAHAAEAAAAAAAAAAAAAAAAABAADeJyclN1OG1cUhT8H221UNRcVisgNOpdtlYzdCKIErkwJilWEU4/TH6mqNHjGP2I8M/IMUKo+QK/7Fn2LXPU5+hBVr6uzvA02qhSBELDOnL33WWevtQ+wyb9sUKs/BP5q/mC4xnZzz/ADHjWfGt7guPG34fpKTIO48ZvhJl82+oY/4n39D8Mfs1P/2fBDtupHhj/heX3T8Kcbjn8MP2KH9wtcg5f8brjGFoXhB2zyk+ENHmM1a3Ue0zbc4DO2DTfZBgZMqUiZkjHGMWLKmHPmJJSEJMyZMiIhxtGlQ0qlrxmRkGP8v18jQirmRKo4ocKREpISUTKxir8qK+etThxpNbe9DhUTIk6VcUZEhiNnTE5GwpnqVFQU7NGiRclQfAsqSgJKpqQE5MwZ06LHEccMmDClxHGkSp5ZSM6Iiksine8swndmSEJGaazOyYjF04lfouwuxzh6FIpdrXy8VuEpju+U7bnliv2KQL9uhdn6uUs2ERfqZ6qupNq5lIIT7fpzO3wrXLGHu1d/1pl8uEex/leqfMq59I+lVCYmGc5t0SGUg0L3BMeB1l1CdeR7ugx4Q493DLTu0KdPhxMGdHmt3B59HF/T44RDZXSFF3tHcswJP+L4hq5ifO3E+rNQLOEXCnN3KY5z3WNGoZ575oHumuiGd1fYz1C+5o5SOUPNkY900i/TnEWMzRWFGM7Uy6U3SutfbI6Y6S5e25t9Pw0XNnvLKb4i1wx7ty44eeUWjD6kanDLM5f6CYiIyTlVxJCcGS0qrsT7LRHnpDgO1b03mpKKznWOP+dKLkmYiUGXTHXmFPobmW9C4z5c872ztyRWvmd6dn2r+5zi1Ksbjd6pe8u90LqcrCjQMlXzFTcNxTUz7yeaqVX+oXJLvW45z+iTSPVUN7j9DjwnoM0Ou+wz0TlD7VzYG9HWO9HmFfvqwRmJokZydWIVdgl4wS67vOLFWs0OhxzQY/8OHBdZPQ54fWtnXadlFWd1/hSbtvg6nl2vXt5br8/v4MsvNFE3L2Nf2vhuX1i1G/+fEDHzXNzW6p3cE4L/AAAA//8BAAD//wdbTDAAeJxiYGYAg//nGIwYsAAAAAAA//8BAAD//y8BAgMAAAA=");
 }
-.d2-1087676184 .text-bold {
-	font-family: "d2-1087676184-font-bold";
+.d2-1605402163 .text-bold {
+	font-family: "d2-1605402163-font-bold";
 }
 @font-face {
-	font-family: d2-1087676184-font-bold;
+	font-family: d2-1605402163-font-bold;
 	src: url("data:application/font-woff;base64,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");
 }
-.d2-1087676184 .text-italic {
-	font-family: "d2-1087676184-font-italic";
+.d2-1605402163 .text-italic {
+	font-family: "d2-1605402163-font-italic";
 }
 @font-face {
-	font-family: d2-1087676184-font-italic;
+	font-family: d2-1605402163-font-italic;
 	src: url("data:application/font-woff;base64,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");
 }]]></style><style type="text/css"><![CDATA[.shape {
   shape-rendering: geometricPrecision;
@@ -32,156 +32,156 @@
   opacity: 0.5;
 }
 
-		.d2-1087676184 .fill-N1{fill:#CDD6F4;}
-		.d2-1087676184 .fill-N2{fill:#BAC2DE;}
-		.d2-1087676184 .fill-N3{fill:#A6ADC8;}
-		.d2-1087676184 .fill-N4{fill:#585B70;}
-		.d2-1087676184 .fill-N5{fill:#45475A;}
-		.d2-1087676184 .fill-N6{fill:#313244;}
-		.d2-1087676184 .fill-N7{fill:#1E1E2E;}
-		.d2-1087676184 .fill-B1{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B2{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B3{fill:#6C7086;}
-		.d2-1087676184 .fill-B4{fill:#585B70;}
-		.d2-1087676184 .fill-B5{fill:#45475A;}
-		.d2-1087676184 .fill-B6{fill:#313244;}
-		.d2-1087676184 .fill-AA2{fill:#f38BA8;}
-		.d2-1087676184 .fill-AA4{fill:#45475A;}
-		.d2-1087676184 .fill-AA5{fill:#313244;}
-		.d2-1087676184 .fill-AB4{fill:#45475A;}
-		.d2-1087676184 .fill-AB5{fill:#313244;}
-		.d2-1087676184 .stroke-N1{stroke:#CDD6F4;}
-		.d2-1087676184 .stroke-N2{stroke:#BAC2DE;}
-		.d2-1087676184 .stroke-N3{stroke:#A6ADC8;}
-		.d2-1087676184 .stroke-N4{stroke:#585B70;}
-		.d2-1087676184 .stroke-N5{stroke:#45475A;}
-		.d2-1087676184 .stroke-N6{stroke:#313244;}
-		.d2-1087676184 .stroke-N7{stroke:#1E1E2E;}
-		.d2-1087676184 .stroke-B1{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B2{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B3{stroke:#6C7086;}
-		.d2-1087676184 .stroke-B4{stroke:#585B70;}
-		.d2-1087676184 .stroke-B5{stroke:#45475A;}
-		.d2-1087676184 .stroke-B6{stroke:#313244;}
-		.d2-1087676184 .stroke-AA2{stroke:#f38BA8;}
-		.d2-1087676184 .stroke-AA4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AA5{stroke:#313244;}
-		.d2-1087676184 .stroke-AB4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AB5{stroke:#313244;}
-		.d2-1087676184 .background-color-N1{background-color:#CDD6F4;}
-		.d2-1087676184 .background-color-N2{background-color:#BAC2DE;}
-		.d2-1087676184 .background-color-N3{background-color:#A6ADC8;}
-		.d2-1087676184 .background-color-N4{background-color:#585B70;}
-		.d2-1087676184 .background-color-N5{background-color:#45475A;}
-		.d2-1087676184 .background-color-N6{background-color:#313244;}
-		.d2-1087676184 .background-color-N7{background-color:#1E1E2E;}
-		.d2-1087676184 .background-color-B1{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B2{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B3{background-color:#6C7086;}
-		.d2-1087676184 .background-color-B4{background-color:#585B70;}
-		.d2-1087676184 .background-color-B5{background-color:#45475A;}
-		.d2-1087676184 .background-color-B6{background-color:#313244;}
-		.d2-1087676184 .background-color-AA2{background-color:#f38BA8;}
-		.d2-1087676184 .background-color-AA4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AA5{background-color:#313244;}
-		.d2-1087676184 .background-color-AB4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AB5{background-color:#313244;}
-		.d2-1087676184 .color-N1{color:#CDD6F4;}
-		.d2-1087676184 .color-N2{color:#BAC2DE;}
-		.d2-1087676184 .color-N3{color:#A6ADC8;}
-		.d2-1087676184 .color-N4{color:#585B70;}
-		.d2-1087676184 .color-N5{color:#45475A;}
-		.d2-1087676184 .color-N6{color:#313244;}
-		.d2-1087676184 .color-N7{color:#1E1E2E;}
-		.d2-1087676184 .color-B1{color:#CBA6f7;}
-		.d2-1087676184 .color-B2{color:#CBA6f7;}
-		.d2-1087676184 .color-B3{color:#6C7086;}
-		.d2-1087676184 .color-B4{color:#585B70;}
-		.d2-1087676184 .color-B5{color:#45475A;}
-		.d2-1087676184 .color-B6{color:#313244;}
-		.d2-1087676184 .color-AA2{color:#f38BA8;}
-		.d2-1087676184 .color-AA4{color:#45475A;}
-		.d2-1087676184 .color-AA5{color:#313244;}
-		.d2-1087676184 .color-AB4{color:#45475A;}
-		.d2-1087676184 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}@media screen and (prefers-color-scheme:dark){
-		.d2-1087676184 .fill-N1{fill:#CDD6F4;}
-		.d2-1087676184 .fill-N2{fill:#BAC2DE;}
-		.d2-1087676184 .fill-N3{fill:#A6ADC8;}
-		.d2-1087676184 .fill-N4{fill:#585B70;}
-		.d2-1087676184 .fill-N5{fill:#45475A;}
-		.d2-1087676184 .fill-N6{fill:#313244;}
-		.d2-1087676184 .fill-N7{fill:#1E1E2E;}
-		.d2-1087676184 .fill-B1{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B2{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B3{fill:#6C7086;}
-		.d2-1087676184 .fill-B4{fill:#585B70;}
-		.d2-1087676184 .fill-B5{fill:#45475A;}
-		.d2-1087676184 .fill-B6{fill:#313244;}
-		.d2-1087676184 .fill-AA2{fill:#f38BA8;}
-		.d2-1087676184 .fill-AA4{fill:#45475A;}
-		.d2-1087676184 .fill-AA5{fill:#313244;}
-		.d2-1087676184 .fill-AB4{fill:#45475A;}
-		.d2-1087676184 .fill-AB5{fill:#313244;}
-		.d2-1087676184 .stroke-N1{stroke:#CDD6F4;}
-		.d2-1087676184 .stroke-N2{stroke:#BAC2DE;}
-		.d2-1087676184 .stroke-N3{stroke:#A6ADC8;}
-		.d2-1087676184 .stroke-N4{stroke:#585B70;}
-		.d2-1087676184 .stroke-N5{stroke:#45475A;}
-		.d2-1087676184 .stroke-N6{stroke:#313244;}
-		.d2-1087676184 .stroke-N7{stroke:#1E1E2E;}
-		.d2-1087676184 .stroke-B1{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B2{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B3{stroke:#6C7086;}
-		.d2-1087676184 .stroke-B4{stroke:#585B70;}
-		.d2-1087676184 .stroke-B5{stroke:#45475A;}
-		.d2-1087676184 .stroke-B6{stroke:#313244;}
-		.d2-1087676184 .stroke-AA2{stroke:#f38BA8;}
-		.d2-1087676184 .stroke-AA4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AA5{stroke:#313244;}
-		.d2-1087676184 .stroke-AB4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AB5{stroke:#313244;}
-		.d2-1087676184 .background-color-N1{background-color:#CDD6F4;}
-		.d2-1087676184 .background-color-N2{background-color:#BAC2DE;}
-		.d2-1087676184 .background-color-N3{background-color:#A6ADC8;}
-		.d2-1087676184 .background-color-N4{background-color:#585B70;}
-		.d2-1087676184 .background-color-N5{background-color:#45475A;}
-		.d2-1087676184 .background-color-N6{background-color:#313244;}
-		.d2-1087676184 .background-color-N7{background-color:#1E1E2E;}
-		.d2-1087676184 .background-color-B1{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B2{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B3{background-color:#6C7086;}
-		.d2-1087676184 .background-color-B4{background-color:#585B70;}
-		.d2-1087676184 .background-color-B5{background-color:#45475A;}
-		.d2-1087676184 .background-color-B6{background-color:#313244;}
-		.d2-1087676184 .background-color-AA2{background-color:#f38BA8;}
-		.d2-1087676184 .background-color-AA4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AA5{background-color:#313244;}
-		.d2-1087676184 .background-color-AB4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AB5{background-color:#313244;}
-		.d2-1087676184 .color-N1{color:#CDD6F4;}
-		.d2-1087676184 .color-N2{color:#BAC2DE;}
-		.d2-1087676184 .color-N3{color:#A6ADC8;}
-		.d2-1087676184 .color-N4{color:#585B70;}
-		.d2-1087676184 .color-N5{color:#45475A;}
-		.d2-1087676184 .color-N6{color:#313244;}
-		.d2-1087676184 .color-N7{color:#1E1E2E;}
-		.d2-1087676184 .color-B1{color:#CBA6f7;}
-		.d2-1087676184 .color-B2{color:#CBA6f7;}
-		.d2-1087676184 .color-B3{color:#6C7086;}
-		.d2-1087676184 .color-B4{color:#585B70;}
-		.d2-1087676184 .color-B5{color:#45475A;}
-		.d2-1087676184 .color-B6{color:#313244;}
-		.d2-1087676184 .color-AA2{color:#f38BA8;}
-		.d2-1087676184 .color-AA4{color:#45475A;}
-		.d2-1087676184 .color-AA5{color:#313244;}
-		.d2-1087676184 .color-AB4{color:#45475A;}
-		.d2-1087676184 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}}]]></style><g class="dmF1bHQ= tool"><g class="shape" ><rect x="1066.000000" y="57.000000" width="292.000000" height="140.000000" rx="8.000000" fill="#1f6f5c" class=" stroke-B1" style="stroke-width:2;" /></g><text x="1212.000000" y="77.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:15px"><tspan x="1212.000000" dy="0.000000">HashiCorp Vault</tspan><tspan x="1212.000000" dy="17.000000">vault.factus.dk</tspan></text></g><g class="bG9hZGVy tool"><g class="shape" ><rect x="874.000000" y="368.000000" width="289.000000" height="152.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1018.500000" y="388.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">scripts/homelab-env.sh</text></g><g class="dG9mdQ== tool"><g class="shape" ><rect x="164.000000" y="691.000000" width="1138.000000" height="265.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="733.000000" y="711.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">OpenTofu — existence</text></g><g class="YW5zaWJsZQ== tool"><g class="shape" ><rect x="668.000000" y="1342.000000" width="776.000000" height="197.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1056.000000" y="1362.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Ansible — configuration</text></g><g class="Zmx1eA== tool"><g class="shape" ><rect x="12.000000" y="1347.000000" width="541.000000" height="173.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="282.500000" y="1367.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Flux — the cluster</text></g><g class="bmFzcmVwbw== tool"><g class="shape" ><rect x="1378.000000" y="12.000000" width="536.000000" height="185.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1646.000000" y="32.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">FactusConsulting/nas</text></g><g class="c2VhbQ== warn"><g class="shape" ><rect x="1023.000000" y="1091.000000" width="325.000000" height="121.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1185.500000" y="1125.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1185.500000" dy="0.000000">THE SEAM: cloud-init is boot-time only.</tspan><tspan x="1185.500000" dy="12.666667"> </tspan><tspan x="1185.500000" dy="12.666667">user_data is ForceNew and carries ignore_changes,</tspan><tspan x="1185.500000" dy="12.666667">so editing a template does NOT touch a running host.</tspan><tspan x="1185.500000" dy="12.666667">It only matters at rebuild. Change a live machine</tspan><tspan x="1185.500000" dy="12.666667">through Ansible — always.</tspan></text></g><g class="bm93aGVyZQ== warn"><g class="shape" ><rect x="1183.000000" y="368.000000" width="334.000000" height="133.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1350.000000" y="402.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1350.000000" dy="0.000000">Where secrets must NOT go — all three hit in one day:</tspan><tspan x="1350.000000" dy="12.571429"> </tspan><tspan x="1350.000000" dy="12.571429">· a saved `tofu plan -out` file — a zip holding state</tspan><tspan x="1350.000000" dy="12.571429">  and every variable in cleartext (PR #640)</tspan><tspan x="1350.000000" dy="12.571429">· container Config.Env — readable via docker inspect</tspan><tspan x="1350.000000" dy="12.571429">· a GitHub secret — rotates independently of Vault,</tspan><tspan x="1350.000000" dy="12.571429">  so the nightly eventually reports a stale token as drift</tspan></text></g><g class="dmF1bHQubm90ZQ=="><g class="shape" ></g><text x="1212.000000" y="119.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:12px"><tspan x="1212.000000" dy="0.000000">The only home for a secret.</tspan><tspan x="1212.000000" dy="13.333333">Everything below reads from here;</tspan><tspan x="1212.000000" dy="13.333333">nothing writes a secret anywhere else.</tspan></text></g><g class="bG9hZGVyLm5vdGU="><g class="shape" ></g><text x="1018.500000" y="430.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1018.500000" dy="0.000000">Vault first, 1Password as break-glass.</tspan><tspan x="1018.500000" dy="13.000000">Exports TF_VAR_* for one command.</tspan><tspan x="1018.500000" dy="13.000000">New credentials are `optional` — a</tspan><tspan x="1018.500000" dy="13.000000">required one breaks unrelated stacks.</tspan></text></g><g class="dG9mdS5h thing"><g class="shape" ><rect x="214.000000" y="741.000000" width="192.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="310.000000" y="775.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="310.000000" dy="0.000000">tofu/proxmox-k8scluster,</tspan><tspan x="310.000000" dy="13.333333">ai-model-host, openclaw, …</tspan><tspan x="310.000000" dy="13.333333">VMs on the hypervisors</tspan></text></g><g class="dG9mdS5i thing"><g class="shape" ><rect x="426.000000" y="747.000000" width="214.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="533.000000" y="781.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="533.000000" dy="0.000000">tofu/cloudflare</tspan><tspan x="533.000000" dy="14.000000">the DNS zones and their records</tspan></text></g><g class="dG9mdS5j thing"><g class="shape" ><rect x="660.000000" y="753.000000" width="191.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="755.500000" y="787.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="755.500000" dy="0.000000">tofu/netbird</tspan><tspan x="755.500000" dy="14.000000">groups, policies, setup keys</tspan></text></g><g class="dG9mdS5k thing"><g class="shape" ><rect x="871.000000" y="753.000000" width="150.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="946.000000" y="787.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="946.000000" dy="0.000000">tofu/hetzner-watch</tspan><tspan x="946.000000" dy="14.000000">watch1, its firewall</tspan></text></g><g class="dG9mdS5ub3Rl"><g class="shape" ></g><text x="1146.500000" y="781.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1146.500000" dy="0.000000">Creates and destroys. Does NOT configure</tspan><tspan x="1146.500000" dy="14.000000">a running host — see the seam below.</tspan></text></g><g class="YW5zaWJsZS5iYXNl thing"><g class="shape" ><rect x="718.000000" y="1392.000000" width="232.000000" height="97.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="834.000000" y="1426.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="834.000000" dy="0.000000">roles/baseline</tspan><tspan x="834.000000" dy="13.000000">what every host gets:</tspan><tspan x="834.000000" dy="13.000000">upgrades, logs, metrics, mgmt key,</tspan><tspan x="834.000000" dy="13.000000">watchdog, NetBird agent</tspan></text></g><g class="YW5zaWJsZS5hcHA= thing"><g class="shape" ><rect x="970.000000" y="1398.000000" width="214.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1077.000000" y="1432.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1077.000000" dy="0.000000">playbooks/*</tspan><tspan x="1077.000000" dy="13.333333">llm, openclaw, pihole,</tspan><tspan x="1077.000000" dy="13.333333">proxmox, netbird, maintenance</tspan></text></g><g class="YW5zaWJsZS5pbnY= thing"><g class="shape" ><rect x="1204.000000" y="1404.000000" width="190.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1299.000000" y="1438.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1299.000000" dy="0.000000">inventory/</tspan><tspan x="1299.000000" dy="14.000000">groups decide what applies</tspan></text></g><g class="Zmx1eC5h thing"><g class="shape" ><rect x="62.000000" y="1397.000000" width="150.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="137.000000" y="1431.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="137.000000" dy="0.000000">flux-home repo</tspan><tspan x="137.000000" dy="14.000000">reconciles homek8s</tspan></text></g><g class="Zmx1eC5i thing"><g class="shape" ><rect x="232.000000" y="1397.000000" width="136.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="300.000000" y="1431.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="300.000000" dy="0.000000">netbird-operator</tspan><tspan x="300.000000" dy="14.000000">+ ClusterProxy</tspan></text></g><g class="Zmx1eC5ub3Rl"><g class="shape" ></g><text x="445.500000" y="1431.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="445.500000" dy="0.000000">Git is the desired state.</tspan><tspan x="445.500000" dy="14.000000">kubectl apply is drift.</tspan></text></g><g class="bmFzcmVwby5h thing"><g class="shape" ><rect x="1428.000000" y="62.000000" width="221.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1538.500000" y="96.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1538.500000" dy="0.000000">docker compose on the Synology</tspan><tspan x="1538.500000" dy="13.333333">root stack + seaweedfs +</tspan><tspan x="1538.500000" dy="13.333333">netbird + ghost</tspan></text></g><g class="bmFzcmVwby5ub3Rl"><g class="shape" ></g><text x="1766.500000" y="96.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1766.500000" dy="0.000000">Its own repo because DSM has no apt</tspan><tspan x="1766.500000" dy="13.333333">and ships Python 3.8 — below Ansible&#39;s</tspan><tspan x="1766.500000" dy="13.333333">floor, so no module runs there at all.</tspan></text></g><g class="KHZhdWx0IC0mZ3Q7IGxvYWRlcilbMF0="><marker id="mk-d2-1087676184-3488378134" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B1" stroke-width="2" /> </marker><path d="M 1163.333008 199.000000 L 1163.333008 227.000000 S 1163.333008 237.000000 1153.333008 237.000000 L 1029.000000 237.000000 S 1019.000000 237.000000 1019.000000 247.000000 L 1019.000000 364.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="1046.000000" y="243.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">read at run time</text></g><g class="KGxvYWRlciAtJmd0OyB0b2Z1KVswXQ=="><path d="M 970.833008 522.000000 L 970.833008 687.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="970.500000" y="611.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">TF_VAR_*</text></g><g class="KGxvYWRlciAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 1067.166016 522.000000 L 1067.166016 550.000000 S 1067.166016 560.000000 1077.166016 560.000000 L 1400.000000 560.000000 S 1410.000000 560.000000 1410.000000 570.000000 L 1410.000000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="1410.000000" y="765.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">vault lookup in group_vars</text></g><g class="KHRvZnUuYSAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 310.000000 828.000000 L 310.000000 991.000000 S 310.000000 1001.000000 320.000000 1001.000000 L 539.416016 1001.000000 S 549.416016 1001.000000 549.416016 1011.000000 L 549.416016 1292.000000 S 549.416016 1302.000000 559.416016 1302.000000 L 787.500000 1302.000000 S 797.500000 1302.000000 797.500000 1312.000000 L 797.500000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="549.500000" y="1086.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px"><tspan x="549.500000" dy="0.000000">host exists →</tspan><tspan x="549.500000" dy="18.500000">Ansible configures it</tspan></text></g><g class="KHRvZnUuZCAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 946.000000 828.000000 L 946.000000 1041.000000 S 946.000000 1051.000000 956.000000 1051.000000 L 972.500000 1051.000000 S 982.500000 1051.000000 982.500000 1061.000000 L 982.500000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /></g><g class="KHRvZnUuYyAtJmd0OyBhbnNpYmxlKVswXQ=="><marker id="mk-d2-1087676184-2177206569" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B2" stroke-width="2" /> </marker><path d="M 787.333008 828.000000 L 787.333008 1242.000000 S 787.333008 1252.000000 797.333008 1252.000000 L 916.833008 1252.000000 S 926.833008 1252.000000 926.833008 1262.000000 L 926.833008 1338.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /><text x="787.000000" y="1159.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">setup key via Vault</text></g><g class="KHRvZnUuYyAtJmd0OyBmbHV4LmIpWzBd"><path d="M 723.666016 828.000000 L 723.666016 856.000000 S 723.666016 866.000000 713.666016 866.000000 L 310.000000 866.000000 S 300.000000 866.000000 300.000000 876.000000 L 300.000000 1393.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /><text x="300.500000" y="905.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">operator PAT via Vault</text></g><g class="KHRvZnUgLSZndDsgc2VhbSlbMF0="><path d="M 1186.000000 958.000000 L 1186.000000 1087.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /></g><g class="KHNlYW0gLSZndDsgYW5zaWJsZSlbMF0="><path d="M 1185.500000 1214.000000 L 1185.500000 1338.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /></g><g class="KHZhdWx0IC0mZ3Q7IG5vd2hlcmUpWzBd"><marker id="mk-d2-1087676184-2765316440" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" fill="#8a6410" class="connection" stroke-width="2" /> </marker><path d="M 1260.666016 199.000000 L 1260.666016 364.000000" stroke="#8a6410" fill="none" class="connection" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1087676184-2765316440)" mask="url(#d2-1087676184)" /><text x="1261.000000" y="288.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">never</text></g><mask id="d2-1087676184" maskUnits="userSpaceOnUse" x="-89" y="-89" width="2104" height="1729">
-<rect x="-89" y="-89" width="2104" height="1729" fill="white"></rect>
-<rect x="991.000000" y="227.000000" width="110" height="21" fill="black"></rect>
-<rect x="937.000000" y="595.000000" width="67" height="21" fill="black"></rect>
-<rect x="1320.000000" y="749.000000" width="180" height="21" fill="black"></rect>
-<rect x="481.000000" y="1070.000000" width="137" height="37" fill="black"></rect>
-<rect x="723.000000" y="1143.000000" width="128" height="21" fill="black"></rect>
-<rect x="225.000000" y="889.000000" width="151" height="21" fill="black"></rect>
-<rect x="1240.000000" y="272.000000" width="42" height="21" fill="black"></rect>
+		.d2-1605402163 .fill-N1{fill:#CDD6F4;}
+		.d2-1605402163 .fill-N2{fill:#BAC2DE;}
+		.d2-1605402163 .fill-N3{fill:#A6ADC8;}
+		.d2-1605402163 .fill-N4{fill:#585B70;}
+		.d2-1605402163 .fill-N5{fill:#45475A;}
+		.d2-1605402163 .fill-N6{fill:#313244;}
+		.d2-1605402163 .fill-N7{fill:#1E1E2E;}
+		.d2-1605402163 .fill-B1{fill:#CBA6f7;}
+		.d2-1605402163 .fill-B2{fill:#CBA6f7;}
+		.d2-1605402163 .fill-B3{fill:#6C7086;}
+		.d2-1605402163 .fill-B4{fill:#585B70;}
+		.d2-1605402163 .fill-B5{fill:#45475A;}
+		.d2-1605402163 .fill-B6{fill:#313244;}
+		.d2-1605402163 .fill-AA2{fill:#f38BA8;}
+		.d2-1605402163 .fill-AA4{fill:#45475A;}
+		.d2-1605402163 .fill-AA5{fill:#313244;}
+		.d2-1605402163 .fill-AB4{fill:#45475A;}
+		.d2-1605402163 .fill-AB5{fill:#313244;}
+		.d2-1605402163 .stroke-N1{stroke:#CDD6F4;}
+		.d2-1605402163 .stroke-N2{stroke:#BAC2DE;}
+		.d2-1605402163 .stroke-N3{stroke:#A6ADC8;}
+		.d2-1605402163 .stroke-N4{stroke:#585B70;}
+		.d2-1605402163 .stroke-N5{stroke:#45475A;}
+		.d2-1605402163 .stroke-N6{stroke:#313244;}
+		.d2-1605402163 .stroke-N7{stroke:#1E1E2E;}
+		.d2-1605402163 .stroke-B1{stroke:#CBA6f7;}
+		.d2-1605402163 .stroke-B2{stroke:#CBA6f7;}
+		.d2-1605402163 .stroke-B3{stroke:#6C7086;}
+		.d2-1605402163 .stroke-B4{stroke:#585B70;}
+		.d2-1605402163 .stroke-B5{stroke:#45475A;}
+		.d2-1605402163 .stroke-B6{stroke:#313244;}
+		.d2-1605402163 .stroke-AA2{stroke:#f38BA8;}
+		.d2-1605402163 .stroke-AA4{stroke:#45475A;}
+		.d2-1605402163 .stroke-AA5{stroke:#313244;}
+		.d2-1605402163 .stroke-AB4{stroke:#45475A;}
+		.d2-1605402163 .stroke-AB5{stroke:#313244;}
+		.d2-1605402163 .background-color-N1{background-color:#CDD6F4;}
+		.d2-1605402163 .background-color-N2{background-color:#BAC2DE;}
+		.d2-1605402163 .background-color-N3{background-color:#A6ADC8;}
+		.d2-1605402163 .background-color-N4{background-color:#585B70;}
+		.d2-1605402163 .background-color-N5{background-color:#45475A;}
+		.d2-1605402163 .background-color-N6{background-color:#313244;}
+		.d2-1605402163 .background-color-N7{background-color:#1E1E2E;}
+		.d2-1605402163 .background-color-B1{background-color:#CBA6f7;}
+		.d2-1605402163 .background-color-B2{background-color:#CBA6f7;}
+		.d2-1605402163 .background-color-B3{background-color:#6C7086;}
+		.d2-1605402163 .background-color-B4{background-color:#585B70;}
+		.d2-1605402163 .background-color-B5{background-color:#45475A;}
+		.d2-1605402163 .background-color-B6{background-color:#313244;}
+		.d2-1605402163 .background-color-AA2{background-color:#f38BA8;}
+		.d2-1605402163 .background-color-AA4{background-color:#45475A;}
+		.d2-1605402163 .background-color-AA5{background-color:#313244;}
+		.d2-1605402163 .background-color-AB4{background-color:#45475A;}
+		.d2-1605402163 .background-color-AB5{background-color:#313244;}
+		.d2-1605402163 .color-N1{color:#CDD6F4;}
+		.d2-1605402163 .color-N2{color:#BAC2DE;}
+		.d2-1605402163 .color-N3{color:#A6ADC8;}
+		.d2-1605402163 .color-N4{color:#585B70;}
+		.d2-1605402163 .color-N5{color:#45475A;}
+		.d2-1605402163 .color-N6{color:#313244;}
+		.d2-1605402163 .color-N7{color:#1E1E2E;}
+		.d2-1605402163 .color-B1{color:#CBA6f7;}
+		.d2-1605402163 .color-B2{color:#CBA6f7;}
+		.d2-1605402163 .color-B3{color:#6C7086;}
+		.d2-1605402163 .color-B4{color:#585B70;}
+		.d2-1605402163 .color-B5{color:#45475A;}
+		.d2-1605402163 .color-B6{color:#313244;}
+		.d2-1605402163 .color-AA2{color:#f38BA8;}
+		.d2-1605402163 .color-AA4{color:#45475A;}
+		.d2-1605402163 .color-AA5{color:#313244;}
+		.d2-1605402163 .color-AB4{color:#45475A;}
+		.d2-1605402163 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-1605402163);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-1605402163);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-1605402163);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}@media screen and (prefers-color-scheme:dark){
+		.d2-1605402163 .fill-N1{fill:#CDD6F4;}
+		.d2-1605402163 .fill-N2{fill:#BAC2DE;}
+		.d2-1605402163 .fill-N3{fill:#A6ADC8;}
+		.d2-1605402163 .fill-N4{fill:#585B70;}
+		.d2-1605402163 .fill-N5{fill:#45475A;}
+		.d2-1605402163 .fill-N6{fill:#313244;}
+		.d2-1605402163 .fill-N7{fill:#1E1E2E;}
+		.d2-1605402163 .fill-B1{fill:#CBA6f7;}
+		.d2-1605402163 .fill-B2{fill:#CBA6f7;}
+		.d2-1605402163 .fill-B3{fill:#6C7086;}
+		.d2-1605402163 .fill-B4{fill:#585B70;}
+		.d2-1605402163 .fill-B5{fill:#45475A;}
+		.d2-1605402163 .fill-B6{fill:#313244;}
+		.d2-1605402163 .fill-AA2{fill:#f38BA8;}
+		.d2-1605402163 .fill-AA4{fill:#45475A;}
+		.d2-1605402163 .fill-AA5{fill:#313244;}
+		.d2-1605402163 .fill-AB4{fill:#45475A;}
+		.d2-1605402163 .fill-AB5{fill:#313244;}
+		.d2-1605402163 .stroke-N1{stroke:#CDD6F4;}
+		.d2-1605402163 .stroke-N2{stroke:#BAC2DE;}
+		.d2-1605402163 .stroke-N3{stroke:#A6ADC8;}
+		.d2-1605402163 .stroke-N4{stroke:#585B70;}
+		.d2-1605402163 .stroke-N5{stroke:#45475A;}
+		.d2-1605402163 .stroke-N6{stroke:#313244;}
+		.d2-1605402163 .stroke-N7{stroke:#1E1E2E;}
+		.d2-1605402163 .stroke-B1{stroke:#CBA6f7;}
+		.d2-1605402163 .stroke-B2{stroke:#CBA6f7;}
+		.d2-1605402163 .stroke-B3{stroke:#6C7086;}
+		.d2-1605402163 .stroke-B4{stroke:#585B70;}
+		.d2-1605402163 .stroke-B5{stroke:#45475A;}
+		.d2-1605402163 .stroke-B6{stroke:#313244;}
+		.d2-1605402163 .stroke-AA2{stroke:#f38BA8;}
+		.d2-1605402163 .stroke-AA4{stroke:#45475A;}
+		.d2-1605402163 .stroke-AA5{stroke:#313244;}
+		.d2-1605402163 .stroke-AB4{stroke:#45475A;}
+		.d2-1605402163 .stroke-AB5{stroke:#313244;}
+		.d2-1605402163 .background-color-N1{background-color:#CDD6F4;}
+		.d2-1605402163 .background-color-N2{background-color:#BAC2DE;}
+		.d2-1605402163 .background-color-N3{background-color:#A6ADC8;}
+		.d2-1605402163 .background-color-N4{background-color:#585B70;}
+		.d2-1605402163 .background-color-N5{background-color:#45475A;}
+		.d2-1605402163 .background-color-N6{background-color:#313244;}
+		.d2-1605402163 .background-color-N7{background-color:#1E1E2E;}
+		.d2-1605402163 .background-color-B1{background-color:#CBA6f7;}
+		.d2-1605402163 .background-color-B2{background-color:#CBA6f7;}
+		.d2-1605402163 .background-color-B3{background-color:#6C7086;}
+		.d2-1605402163 .background-color-B4{background-color:#585B70;}
+		.d2-1605402163 .background-color-B5{background-color:#45475A;}
+		.d2-1605402163 .background-color-B6{background-color:#313244;}
+		.d2-1605402163 .background-color-AA2{background-color:#f38BA8;}
+		.d2-1605402163 .background-color-AA4{background-color:#45475A;}
+		.d2-1605402163 .background-color-AA5{background-color:#313244;}
+		.d2-1605402163 .background-color-AB4{background-color:#45475A;}
+		.d2-1605402163 .background-color-AB5{background-color:#313244;}
+		.d2-1605402163 .color-N1{color:#CDD6F4;}
+		.d2-1605402163 .color-N2{color:#BAC2DE;}
+		.d2-1605402163 .color-N3{color:#A6ADC8;}
+		.d2-1605402163 .color-N4{color:#585B70;}
+		.d2-1605402163 .color-N5{color:#45475A;}
+		.d2-1605402163 .color-N6{color:#313244;}
+		.d2-1605402163 .color-N7{color:#1E1E2E;}
+		.d2-1605402163 .color-B1{color:#CBA6f7;}
+		.d2-1605402163 .color-B2{color:#CBA6f7;}
+		.d2-1605402163 .color-B3{color:#6C7086;}
+		.d2-1605402163 .color-B4{color:#585B70;}
+		.d2-1605402163 .color-B5{color:#45475A;}
+		.d2-1605402163 .color-B6{color:#313244;}
+		.d2-1605402163 .color-AA2{color:#f38BA8;}
+		.d2-1605402163 .color-AA4{color:#45475A;}
+		.d2-1605402163 .color-AA5{color:#313244;}
+		.d2-1605402163 .color-AB4{color:#45475A;}
+		.d2-1605402163 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-1605402163);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-1605402163);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-1605402163);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-1605402163);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-1605402163);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}}]]></style><g class="dmF1bHQ= tool"><g class="shape" ><rect x="950.000000" y="57.000000" width="292.000000" height="140.000000" rx="8.000000" fill="#1f6f5c" class=" stroke-B1" style="stroke-width:2;" /></g><text x="1096.000000" y="77.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:15px"><tspan x="1096.000000" dy="0.000000">HashiCorp Vault</tspan><tspan x="1096.000000" dy="17.000000">vault.factus.dk</tspan></text></g><g class="bG9hZGVy tool"><g class="shape" ><rect x="749.000000" y="368.000000" width="289.000000" height="152.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="893.500000" y="388.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">scripts/homelab-env.sh</text></g><g class="dG9mdQ== tool"><g class="shape" ><rect x="164.000000" y="691.000000" width="968.000000" height="265.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="648.000000" y="711.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">OpenTofu — existence</text></g><g class="YW5zaWJsZQ== tool"><g class="shape" ><rect x="596.000000" y="1292.000000" width="776.000000" height="197.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="984.000000" y="1312.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Ansible — configuration</text></g><g class="Zmx1eA== tool"><g class="shape" ><rect x="12.000000" y="1297.000000" width="541.000000" height="173.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="282.500000" y="1317.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Flux — the cluster</text></g><g class="bmFzcmVwbw== tool"><g class="shape" ><rect x="1262.000000" y="12.000000" width="536.000000" height="185.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1530.000000" y="32.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">FactusConsulting/nas</text></g><g class="c2VhbQ== warn"><g class="shape" ><rect x="920.000000" y="1091.000000" width="325.000000" height="121.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1082.500000" y="1125.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1082.500000" dy="0.000000">THE SEAM: cloud-init is boot-time only.</tspan><tspan x="1082.500000" dy="12.666667"> </tspan><tspan x="1082.500000" dy="12.666667">user_data is ForceNew and carries ignore_changes,</tspan><tspan x="1082.500000" dy="12.666667">so editing a template does NOT touch a running host.</tspan><tspan x="1082.500000" dy="12.666667">It only matters at rebuild. Change a live machine</tspan><tspan x="1082.500000" dy="12.666667">through Ansible — always.</tspan></text></g><g class="bm93aGVyZQ== warn"><g class="shape" ><rect x="1058.000000" y="368.000000" width="334.000000" height="133.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1225.000000" y="402.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1225.000000" dy="0.000000">Where secrets must NOT go — all three hit in one day:</tspan><tspan x="1225.000000" dy="12.571429"> </tspan><tspan x="1225.000000" dy="12.571429">· a saved `tofu plan -out` file — a zip holding state</tspan><tspan x="1225.000000" dy="12.571429">  and every variable in cleartext (PR #640)</tspan><tspan x="1225.000000" dy="12.571429">· container Config.Env — readable via docker inspect</tspan><tspan x="1225.000000" dy="12.571429">· a GitHub secret — rotates independently of Vault,</tspan><tspan x="1225.000000" dy="12.571429">  so the nightly eventually reports a stale token as drift</tspan></text></g><g class="dmF1bHQubm90ZQ=="><g class="shape" ></g><text x="1096.000000" y="119.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:12px"><tspan x="1096.000000" dy="0.000000">The only home for a secret.</tspan><tspan x="1096.000000" dy="13.333333">Everything below reads from here;</tspan><tspan x="1096.000000" dy="13.333333">nothing writes a secret anywhere else.</tspan></text></g><g class="bG9hZGVyLm5vdGU="><g class="shape" ></g><text x="893.500000" y="430.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="893.500000" dy="0.000000">Vault first, 1Password as break-glass.</tspan><tspan x="893.500000" dy="13.000000">Exports TF_VAR_* for one command.</tspan><tspan x="893.500000" dy="13.000000">New credentials are `optional` — a</tspan><tspan x="893.500000" dy="13.000000">required one breaks unrelated stacks.</tspan></text></g><g class="dG9mdS5h thing"><g class="shape" ><rect x="214.000000" y="741.000000" width="192.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="310.000000" y="775.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="310.000000" dy="0.000000">tofu/proxmox-k8scluster,</tspan><tspan x="310.000000" dy="13.333333">ai-model-host, openclaw, …</tspan><tspan x="310.000000" dy="13.333333">VMs on the hypervisors</tspan></text></g><g class="dG9mdS5i thing"><g class="shape" ><rect x="426.000000" y="747.000000" width="214.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="533.000000" y="781.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="533.000000" dy="0.000000">tofu/cloudflare</tspan><tspan x="533.000000" dy="14.000000">the DNS zones and their records</tspan></text></g><g class="dG9mdS5j thing"><g class="shape" ><rect x="660.000000" y="753.000000" width="191.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="755.500000" y="787.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="755.500000" dy="0.000000">tofu/netbird</tspan><tspan x="755.500000" dy="14.000000">groups, policies, setup keys</tspan></text></g><g class="dG9mdS5ub3Rl"><g class="shape" ></g><text x="976.500000" y="781.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="976.500000" dy="0.000000">Creates and destroys. Does NOT configure</tspan><tspan x="976.500000" dy="14.000000">a running host — see the seam below.</tspan></text></g><g class="YW5zaWJsZS5iYXNl thing"><g class="shape" ><rect x="646.000000" y="1342.000000" width="232.000000" height="97.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="762.000000" y="1376.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="762.000000" dy="0.000000">roles/baseline</tspan><tspan x="762.000000" dy="13.000000">what every host gets:</tspan><tspan x="762.000000" dy="13.000000">upgrades, logs, metrics, mgmt key,</tspan><tspan x="762.000000" dy="13.000000">watchdog, NetBird agent</tspan></text></g><g class="YW5zaWJsZS5hcHA= thing"><g class="shape" ><rect x="898.000000" y="1348.000000" width="214.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1005.000000" y="1382.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1005.000000" dy="0.000000">playbooks/*</tspan><tspan x="1005.000000" dy="13.333333">llm, openclaw, pihole,</tspan><tspan x="1005.000000" dy="13.333333">proxmox, netbird, maintenance</tspan></text></g><g class="YW5zaWJsZS5pbnY= thing"><g class="shape" ><rect x="1132.000000" y="1354.000000" width="190.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1227.000000" y="1388.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1227.000000" dy="0.000000">inventory/</tspan><tspan x="1227.000000" dy="14.000000">groups decide what applies</tspan></text></g><g class="Zmx1eC5h thing"><g class="shape" ><rect x="62.000000" y="1347.000000" width="150.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="137.000000" y="1381.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="137.000000" dy="0.000000">flux-home repo</tspan><tspan x="137.000000" dy="14.000000">reconciles homek8s</tspan></text></g><g class="Zmx1eC5i thing"><g class="shape" ><rect x="232.000000" y="1347.000000" width="136.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="300.000000" y="1381.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="300.000000" dy="0.000000">netbird-operator</tspan><tspan x="300.000000" dy="14.000000">+ ClusterProxy</tspan></text></g><g class="Zmx1eC5ub3Rl"><g class="shape" ></g><text x="445.500000" y="1381.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="445.500000" dy="0.000000">Git is the desired state.</tspan><tspan x="445.500000" dy="14.000000">kubectl apply is drift.</tspan></text></g><g class="bmFzcmVwby5h thing"><g class="shape" ><rect x="1312.000000" y="62.000000" width="221.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1422.500000" y="96.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1422.500000" dy="0.000000">docker compose on the Synology</tspan><tspan x="1422.500000" dy="13.333333">root stack + seaweedfs +</tspan><tspan x="1422.500000" dy="13.333333">netbird + ghost</tspan></text></g><g class="bmFzcmVwby5ub3Rl"><g class="shape" ></g><text x="1650.500000" y="96.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1650.500000" dy="0.000000">Its own repo because DSM has no apt</tspan><tspan x="1650.500000" dy="13.333333">and ships Python 3.8 — below Ansible&#39;s</tspan><tspan x="1650.500000" dy="13.333333">floor, so no module runs there at all.</tspan></text></g><g class="KHZhdWx0IC0mZ3Q7IGxvYWRlcilbMF0="><marker id="mk-d2-1605402163-3488378134" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B1" stroke-width="2" /> </marker><path d="M 1047.865967 199.000000 L 1047.865967 227.000000 S 1047.865967 237.000000 1037.865967 237.000000 L 904.333008 237.000000 S 894.333008 237.000000 894.333008 247.000000 L 894.333008 364.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1605402163-3488378134)" mask="url(#d2-1605402163)" /><text x="926.000000" y="243.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">read at run time</text></g><g class="KGxvYWRlciAtJmd0OyB0b2Z1KVswXQ=="><path d="M 846.166016 522.000000 L 846.166016 687.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1605402163-3488378134)" mask="url(#d2-1605402163)" /><text x="846.500000" y="611.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">TF_VAR_*</text></g><g class="KGxvYWRlciAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 942.500000 522.000000 L 942.500000 550.000000 S 942.500000 560.000000 952.500000 560.000000 L 1275.699951 560.000000 S 1285.699951 560.000000 1285.699951 570.000000 L 1285.699951 1288.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1605402163-3488378134)" mask="url(#d2-1605402163)" /><text x="1286.000000" y="740.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">vault lookup in group_vars</text></g><g class="KHRvZnUuYSAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 310.000000 828.000000 L 310.000000 991.000000 S 310.000000 1001.000000 320.000000 1001.000000 L 741.299988 1001.000000 S 751.299988 1001.000000 751.299988 1011.000000 L 751.299988 1288.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1605402163-3488378134)" mask="url(#d2-1605402163)" /><text x="588.500000" y="999.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px"><tspan x="588.500000" dy="0.000000">host exists →</tspan><tspan x="588.500000" dy="18.500000">Ansible configures it</tspan></text></g><g class="KHRvZnUuYyAtJmd0OyBhbnNpYmxlKVswXQ=="><marker id="mk-d2-1605402163-2177206569" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B2" stroke-width="2" /> </marker><path d="M 787.333008 828.000000 L 787.333008 1041.000000 S 787.333008 1051.000000 797.333008 1051.000000 L 825.366028 1051.000000 S 835.366028 1051.000000 835.366028 1061.000000 L 835.366028 1288.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-1605402163-2177206569)" mask="url(#d2-1605402163)" /><text x="819.000000" y="1057.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">setup key via Vault</text></g><g class="KHRvZnUuYyAtJmd0OyBmbHV4LmIpWzBd"><path d="M 723.666016 828.000000 L 723.666016 856.000000 S 723.666016 866.000000 713.666016 866.000000 L 310.000000 866.000000 S 300.000000 866.000000 300.000000 876.000000 L 300.000000 1343.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-1605402163-2177206569)" mask="url(#d2-1605402163)" /><text x="300.500000" y="880.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">operator PAT via Vault</text></g><g class="KHRvZnUgLSZndDsgc2VhbSlbMF0="><path d="M 1083.198975 958.000000 L 1083.198975 1087.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1605402163-2177206569)" mask="url(#d2-1605402163)" /></g><g class="KHNlYW0gLSZndDsgYW5zaWJsZSlbMF0="><path d="M 1061.698975 1214.000000 L 1061.698975 1288.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1605402163-2177206569)" mask="url(#d2-1605402163)" /></g><g class="KHZhdWx0IC0mZ3Q7IG5vd2hlcmUpWzBd"><marker id="mk-d2-1605402163-2765316440" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" fill="#8a6410" class="connection" stroke-width="2" /> </marker><path d="M 1145.199951 199.000000 L 1145.199951 364.000000" stroke="#8a6410" fill="none" class="connection" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1605402163-2765316440)" mask="url(#d2-1605402163)" /><text x="1145.000000" y="288.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">never</text></g><mask id="d2-1605402163" maskUnits="userSpaceOnUse" x="-89" y="-89" width="1988" height="1679">
+<rect x="-89" y="-89" width="1988" height="1679" fill="white"></rect>
+<rect x="871.000000" y="227.000000" width="110" height="21" fill="black"></rect>
+<rect x="813.000000" y="595.000000" width="67" height="21" fill="black"></rect>
+<rect x="1196.000000" y="724.000000" width="180" height="21" fill="black"></rect>
+<rect x="520.000000" y="983.000000" width="137" height="37" fill="black"></rect>
+<rect x="755.000000" y="1041.000000" width="128" height="21" fill="black"></rect>
+<rect x="225.000000" y="864.000000" width="151" height="21" fill="black"></rect>
+<rect x="1124.000000" y="272.000000" width="42" height="21" fill="black"></rect>
 </mask></svg></svg>
diff --git a/docs/estate-overview.md b/docs/estate-overview.md
index 32a19017..48c8c7fb 100644
--- a/docs/estate-overview.md
+++ b/docs/estate-overview.md
@@ -128,36 +128,6 @@ One guest is provisioned but unmanaged: `eval-server` (VM 390 on pve4,
 it appears in no Ansible group, so it gets no baseline, no NetBird agent and no
 log shipping.
 
-## Outside the estate
-
-| Host | Address | Purpose |
-|---|---|---|
-| watch1 | `watch1.netbird.cloud` | External vantage point — Hetzner cx23, Falkenstein |
-
-The only host that is not here. Everything that watches the estate otherwise
-runs inside it, so the one condition it cannot report is the estate's total
-absence — which happened on 2026-07-21, when pve5 and pve6 fell together and
-nothing alerted because what would have alerted was on them.
-
-Deliberately in a different failure domain: different power, different network,
-different provider. Its Ansible group is `external_watch`, a child of `servers`
-and `netbird_agents` and deliberately **not** of `maintenance_targets` — the
-one host that must be up while the estate is down does not belong in a
-coordinated reboot rota.
-
-The inventory reaches it by its **NetBird name**, not its public IPv4, which is
-why running a play against it requires the operator's own machine to be a mesh
-peer. Public tcp/22 exists only for a bootstrap window — `tofu/hetzner-watch`
-closes it the moment `ssh_allowed_cidrs` returns to its empty default — so an
-inventory pointing at the address would lose the host on exactly the change
-that is supposed to be routine, and the name also survives a re-enrolment,
-which the overlay IP does not.
-
-On the mesh it is a peer in the NetBird group `external`, which grants it
-exactly two ways in: tcp/443 to the Gateway VIP (`192.168.2.53/32`) and
-tcp/6443 to the API VIP (`192.168.2.40/32`), both as `/32` network resources.
-It is provisioned by `tofu/hetzner-watch`.
-
 ## External dependencies
 
 | Service | Endpoint | Used for |
diff --git a/docs/netbird/flows.md b/docs/netbird/flows.md
index 3dab6329..b39d797e 100644
--- a/docs/netbird/flows.md
+++ b/docs/netbird/flows.md
@@ -59,8 +59,8 @@ the inventory has since changed its mind. Without that, changing a host from
 `pve-router` to `pve` would withdraw its IP forwarding while the control plane
 still routed through it — a black hole rather than a failover.
 
-**The trap on the left is not hypothetical.** `watch1` enrolled as `vms`
-because its class was set inline in `hosts.yaml`, and an inventory
+**The trap on the left is not hypothetical.** A host has already enrolled as
+`vms` because its class was set inline in `hosts.yaml`, and an inventory
 `group_vars/` file beats inventory-file group vars regardless of group depth.
 Fixing it meant deleting the peer.
 
@@ -70,8 +70,8 @@ Fixing it meant deleting the peer.
 
 Deny-by-default: NetBird permits nothing between groups until a policy says
 otherwise. Every arrow below is one-way, and **accept rules are additive** —
-a narrower rule cannot revoke a broader one, only add to it. That is why
-`external` does not get `lan`.
+a narrower rule cannot revoke a broader one, only add to it. That is why the
+API VIP is reached by a port-scoped rule rather than by a `lan` grant.
 
 The D2 source is in [`topology.d2`](topology.d2); regenerate
 the SVG with:
@@ -82,21 +82,19 @@ d2 --theme 200 --dark-theme 200 docs/netbird/topology.d2 docs/netbird/topology.s
 
 ![NetBird overlay topology](topology.svg)
 
-**This is the design, and as of 2026-08-27 it is also the current state.** The
-account holds 26 peers: all 19 hosts the inventory declares a class for are
-enrolled and online in exactly the groups the table above assigns, plus nas1
-through its own Docker container, the 3 operator `kubeproxy` peers, and the
-admin devices. Both LAN routers are active — `home-lan` reports two routing
-peers.
+**This is the design.** Every host the inventory declares a class for is
+enrolled in exactly the groups the table above assigns, plus nas1 through its
+own Docker container, the 3 operator `kubeproxy` peers, and the admin devices.
+Both LAN routers are active — `home-lan` reports two routing peers.
 
-The counts come from `GET /api/peers` on the date above, not from the
-inventory. Re-take the measurement rather than trusting this line.
+Verify against `GET /api/peers` rather than the inventory when this line
+matters.
 
 **Reading it.** Solid arrows are policies in `tofu/netbird/policies.tf`. The
 LAN segments and both VIPs are routed resources, reachable only because pve1
 and pve2 advertise them — so every arrow crossing into the LAN column depends
 on `lan-routers` having at least one peer. It has two, so the routed column is
-reachable, and `watch1`'s two probes land.
+reachable.
 
 **The `lan` arrow starts at `roaming`, not at `admins`.** That is the one place
 where the source group is not the one you would guess, and the reason is that
@@ -111,7 +109,3 @@ admin nothing the `lan` grant had not; it is now the only mesh path an on-LAN
 admin device has to the API VIP. The `ingress` and `k8s-api` resources stay on
 `admins` deliberately — a `/32` that dead-ends while the routers are down is a
 much smaller wound than a `/24` that swallows the LAN.
-
-**The heartbeat is deliberately absent from this diagram.** It goes from the
-estate to `watch1` over the public internet, not over the mesh. A heartbeat
-carried by the thing it exists to survive proves nothing.
diff --git a/docs/netbird/implementation-plan.md b/docs/netbird/implementation-plan.md
index 811b5826..ee5adeb8 100644
--- a/docs/netbird/implementation-plan.md
+++ b/docs/netbird/implementation-plan.md
@@ -310,8 +310,8 @@ netbird_agent_setup_key: "{{ vault_netbird_setup_key }}"
 ```
 
 Class overrides, all in `inventory/group_vars/`: `proxmox_nodes` → `pve`,
-`ai_inference` → `ai`, `pihole` → `dns`, `external_watch` → `external`,
-`printers_3d` → `printers`. The router override rides **host_vars** —
+`ai_inference` → `ai`, `pihole` → `dns`, `printers_3d` → `printers`.
+The router override rides **host_vars** —
 `inventory/host_vars/pve1.yaml` and `pve2.yaml` get
 `netbird_setup_key_class: pve-router` — because two sibling groups would merge
 unpredictably. `nas` has a class and a Vault key but no Ansible host to apply
@@ -370,11 +370,8 @@ auto-opens the host-facts sync PR on flux-home; merge it.
 6. `--limit pve3` first (one hypervisor as canary), then `pve4,pve5,pve6,pve7`,
    then `pve1`, verify, then `pve2`.
 
-Two classes joined after that order was written and are covered by it only by
-implication: `printers_3d` (voron1, class `printers`) and `external_watch`
-(watch1, class `external`). Both are single hosts, and watch1 is reached over
-the mesh by name, so the operator's own machine has to be a peer before a play
-can run against it at all.
+One class joined after that order was written and is covered by it only by
+implication: `printers_3d` (voron1, class `printers`).
 
 Gate: every agent host shows in the dashboard with the right groups; from an
 admin device `ping 100.x` and `ssh` work to each; a server peer **cannot**
diff --git a/docs/netbird/mesh-access-control.md b/docs/netbird/mesh-access-control.md
index 6196e376..3c7779a0 100644
--- a/docs/netbird/mesh-access-control.md
+++ b/docs/netbird/mesh-access-control.md
@@ -6,26 +6,26 @@ they apply in, and what each can and cannot do.
 
 ## A request, end to end
 
-`watch1` probing `grafana.lwa.dk` is the most instructive path in the estate:
-it is the only peer with a public IP and no LAN, it holds the narrowest grant,
-and it reaches a private address it has no route to of its own.
+A roaming admin device reaching `grafana.lwa.dk` is the most instructive path
+in the estate: it starts off-LAN with one broad grant, reaches a private VIP
+through a routing peer, and shows where a one-way rule refuses.
 
 ```mermaid
 sequenceDiagram
     autonumber
-    participant W as watch1<br/>group: external
+    participant W as lwax1<br/>groups: admins, roaming
     participant M as NetBird<br/>control plane
     participant R as pve1 / pve2<br/>group: lan-routers
     participant S as 192.168.2.53<br/>the Gateway VIP
 
-    Note over W,M: At enrolment, once and never again
-    W->>M: netbird up, setup key for class `external`
-    M-->>W: peer identity + the key's auto_groups
+    Note over W,M: At first login, once and never again
+    W->>M: netbird login (SSO)
+    M-->>W: peer identity + user auto-groups
     Note right of M: Groups are fixed HERE.<br/>Re-running changes nothing.
 
     Note over W,R: Every session afterwards
     W->>M: which peers and routes may I see?
-    M-->>W: policy: external → ingress tcp/443<br/>route: 192.168.2.53/32 via lan-routers
+    M-->>W: policy: roaming → lan, all<br/>route: 192.168.2.0/24 via lan-routers
     Note right of M: A peer is never told about<br/>what it may not reach.
 
     W->>R: WireGuard, encrypted, to the routing peer
@@ -35,8 +35,8 @@ sequenceDiagram
     R-->>W: 200
 
     Note over W,S: Refused earlier, not here
-    W--xR: tcp/22 to a hypervisor
-    Note right of W: No policy names it, so the peer<br/>is never given the route.<br/>Nothing on the LAN had to say no.
+    W--xW: the session reversed — W dialling W<br/>from a compromised server's view
+    Note right of W: Every rule is bidirectional=false,<br/>so no server is ever given a route<br/>back to the laptop. Nothing had to say no.
 ```
 
 ## The three points, and what each one cannot do
@@ -56,9 +56,9 @@ cannot use the mesh to reach back at an admin laptop.
 
 The property that shapes every design decision here: **a narrower rule cannot
 revoke a broader one.** Granting `lan` to a group and then adding a
-port-scoped rule for one address inside it restricts nothing. That is why
-`external` is its own group rather than a member of `vms` — and why the two
-things it may probe are `/32` network resources rather than ports on `lan`.
+port-scoped rule for one address inside it restricts nothing. That is why the
+API VIP's admin grant is a port-scoped rule on a `/32` network resource
+rather than a port on `lan`.
 
 **3 · Routes decide whether a path exists at all.**
 `lan` is not a group of peers; it is two `/24` segments advertised by whichever
@@ -95,8 +95,7 @@ host unenrolled. Allow a minute between the two.
 manual step in the dashboard, recorded in the implementation plan.
 
 **A group's name is not its purpose.** `vms`, `pve`, `ai`, `nas`, `dns` and
-`printers` are only ever policy *destinations*. `admins`, `roaming` and
-`external` are the only sources — and `external` is both, because the watcher
-is reached to be maintained as well as reaching in to probe. Adding a host to a
+`printers` are only ever policy *destinations*. `admins` and `roaming` are
+the only sources. Adding a host to a
 destination group grants it nothing; adding it to a source group grants it
 everything that group can reach.
diff --git a/docs/netbird/operations.md b/docs/netbird/operations.md
index e805e130..c6ed04ac 100644
--- a/docs/netbird/operations.md
+++ b/docs/netbird/operations.md
@@ -144,8 +144,8 @@ which is the intended control point.
   worth a periodic glance until alerting exists: both `lan-routers` peers
   connected; the operator's routing peers connected.
 - **Nightly tofu drift does *not* cover this stack.** `netbird` is named in
-  `SKIPPED_STACKS` in `scripts/ci/test-integration.sh`, alongside `cloudflare`
-  and `hetzner-watch`, and for the same reason: the provider needs a Vault
+  `SKIPPED_STACKS` in `scripts/ci/test-integration.sh`, alongside `cloudflare`,
+  and for the same reason: the provider needs a Vault
   login CI does not have. The nightly names what it skipped rather than
   filtering it silently, so the drift issue cannot close on a run that never
   looked. Until a CI AppRole exists, drift detection here is the manual
diff --git a/docs/netbird/overlay-design.md b/docs/netbird/overlay-design.md
index 690eb91b..120fa514 100644
--- a/docs/netbird/overlay-design.md
+++ b/docs/netbird/overlay-design.md
@@ -81,9 +81,9 @@ door is NetBird's self-hosted mode, which accepts the same agents.
 
 Membership is not a list kept here; it is the `netbird_agents` group in
 `ansible/inventory/hosts.yaml`, composed of `proxmox_nodes`, `openclaw`,
-`openclaw_pentester`, `minecraft`, `ai_inference`, `pihole`, `external_watch`,
-`printers_3d` and `piagent` — nineteen hosts, spanning x86_64 Ubuntu, an
-aarch64 DGX box, two armhf Pi-holes and a Klipper printer controller.
+`openclaw_pentester`, `minecraft`, `ai_inference`, `pihole`, `printers_3d` and
+`piagent` — eighteen hosts, spanning x86_64 Ubuntu, an aarch64 DGX box, two
+armhf Pi-holes and a Klipper printer controller.
 
 `nas1` is a peer too but is not in that group and does not go through the
 playbook: DSM has no apt and ships a Python below Ansible's floor, so no module
@@ -311,7 +311,6 @@ provider whose upgrades deserve reading the changelog, not auto-merge.
 | nas1 | `nas` | `nas` |
 | pihole1, pihole2 | `dns` | `dns` |
 | voron1 | `printers` | `printers` |
-| watch1 | `external` | `external` |
 | Operator routing peers / ClusterProxy | operator-managed, joins `kubeproxy` | operator-created |
 | Lars's devices (login peers) | `admins` (user auto-group), and `roaming` for the two that leave the house | — (SSO login) |
 
@@ -334,13 +333,11 @@ policy is removed). One rule per policy:
 
 | Policy | Source → destination | Ports | Note |
 |---|---|---|---|
-| `admins-to-<class>` | `admins` → `pve`, `vms`, `ai`, `nas`, `dns`, `printers`, `k8s-services`, `external` | all | full admin reach to agent hosts and to the operator-exposed ClusterIPs |
+| `admins-to-<class>` | `admins` → `pve`, `vms`, `ai`, `nas`, `dns`, `printers`, `k8s-services` | all | full admin reach to agent hosts and to the operator-exposed ClusterIPs |
 | `roaming-to-lan` | `roaming` → `lan` | all | both LAN segments, for admin devices that are not sitting on them |
 | `admins-to-k8s-api` | `admins` → `k8s-api` | TCP 6443 | the only mesh path to the VIP for an on-LAN admin device |
 | `admins-to-kubeproxy` | `admins` → `kubeproxy` | TCP 443 | ClusterProxy reachability |
 | `admins-to-openclaw-ai` | `admins` → `openclaw-ai` | all | OpenClaw gateway and the three direct chat-model endpoints |
-| `external-to-ingress` | `external` → `ingress` | TCP 443 | watch1 probes the Gateway VIP |
-| `external-to-k8s-api` | `external` → `k8s-api` | TCP 6443 | watch1 probes the API VIP |
 
 ### `lan` hangs off `roaming`, not `admins` — because a grant is also a route
 
diff --git a/docs/netbird/topology.d2 b/docs/netbird/topology.d2
index 51ea357f..9541107b 100644
--- a/docs/netbird/topology.d2
+++ b/docs/netbird/topology.d2
@@ -80,13 +80,6 @@ admins: "admins" {
   }
 }
 
-external: "external" {
-  class: grp
-  style.fill: "#8a6410"
-  style.font-color: "#ffffff"
-  watch1: "watch1\nHetzner · Falkenstein\noutside the estate" {class: peer}
-}
-
 estate: "peers inside the estate" {
   class: grp
 
@@ -143,7 +136,6 @@ admins -> estate.pve: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.ai: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.dns: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.kubeproxy: "tcp/443" {style.stroke: "#1f6f5c"}
-admins -> external.watch1: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.printers: "all" {style.stroke: "#1f6f5c"}
 admins -> lan.k8s_svc: "all" {style.stroke: "#1f6f5c"}
 # Port-scoped, and no longer redundant: since `lan` moved to `roaming` this is
@@ -155,9 +147,6 @@ admins -> lan.vip_api: "tcp/6443" {style.stroke: "#1f6f5c"}
 admins.roaming -> lan.lan1: "all" {style.stroke: "#2a8f77"; style.stroke-width: 3}
 admins.roaming -> lan.lan2: "all" {style.stroke: "#2a8f77"; style.stroke-width: 3}
 
-external.watch1 -> lan.vip_ing: "tcp/443" {style.stroke: "#8a6410"; style.stroke-width: 3}
-external.watch1 -> lan.vip_api: "tcp/6443" {style.stroke: "#8a6410"; style.stroke-width: 3}
-
 estate.pve.a -> lan.lan1: "advertises" {style.stroke-dash: 4}
 estate.pve.a -> lan.lan2: "advertises" {style.stroke-dash: 4}
 
diff --git a/docs/netbird/topology.svg b/docs/netbird/topology.svg
index 027405dc..cc3fb4b9 100644
--- a/docs/netbird/topology.svg
+++ b/docs/netbird/topology.svg
@@ -1,24 +1,24 @@
-<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2502 2169"><svg class="d2-2620142169 d2-svg" width="2502" height="2169" viewBox="-89 -87 2502 2169"><rect x="-89.000000" y="-87.000000" width="2502.000000" height="2169.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
-.d2-2620142169 .text {
-	font-family: "d2-2620142169-font-regular";
+<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2352 2058"><svg class="d2-719728206 d2-svg" width="2352" height="2058" viewBox="-89 -87 2352 2058"><rect x="-89.000000" y="-87.000000" width="2352.000000" height="2058.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
+.d2-719728206 .text {
+	font-family: "d2-719728206-font-regular";
 }
 @font-face {
-	font-family: d2-2620142169-font-regular;
-	src: url("data:application/font-woff;base64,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");
+	font-family: d2-719728206-font-regular;
+	src: url("data:application/font-woff;base64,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");
 }
-.d2-2620142169 .text-bold {
-	font-family: "d2-2620142169-font-bold";
+.d2-719728206 .text-bold {
+	font-family: "d2-719728206-font-bold";
 }
 @font-face {
-	font-family: d2-2620142169-font-bold;
-	src: url("data:application/font-woff;base64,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");
+	font-family: d2-719728206-font-bold;
+	src: url("data:application/font-woff;base64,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");
 }
-.d2-2620142169 .text-italic {
-	font-family: "d2-2620142169-font-italic";
+.d2-719728206 .text-italic {
+	font-family: "d2-719728206-font-italic";
 }
 @font-face {
-	font-family: d2-2620142169-font-italic;
-	src: url("data:application/font-woff;base64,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");
+	font-family: d2-719728206-font-italic;
+	src: url("data:application/font-woff;base64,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");
 }]]></style><style type="text/css"><![CDATA[.shape {
   shape-rendering: geometricPrecision;
   stroke-linejoin: round;
@@ -32,165 +32,162 @@
   opacity: 0.5;
 }
 
-		.d2-2620142169 .fill-N1{fill:#CDD6F4;}
-		.d2-2620142169 .fill-N2{fill:#BAC2DE;}
-		.d2-2620142169 .fill-N3{fill:#A6ADC8;}
-		.d2-2620142169 .fill-N4{fill:#585B70;}
-		.d2-2620142169 .fill-N5{fill:#45475A;}
-		.d2-2620142169 .fill-N6{fill:#313244;}
-		.d2-2620142169 .fill-N7{fill:#1E1E2E;}
-		.d2-2620142169 .fill-B1{fill:#CBA6f7;}
-		.d2-2620142169 .fill-B2{fill:#CBA6f7;}
-		.d2-2620142169 .fill-B3{fill:#6C7086;}
-		.d2-2620142169 .fill-B4{fill:#585B70;}
-		.d2-2620142169 .fill-B5{fill:#45475A;}
-		.d2-2620142169 .fill-B6{fill:#313244;}
-		.d2-2620142169 .fill-AA2{fill:#f38BA8;}
-		.d2-2620142169 .fill-AA4{fill:#45475A;}
-		.d2-2620142169 .fill-AA5{fill:#313244;}
-		.d2-2620142169 .fill-AB4{fill:#45475A;}
-		.d2-2620142169 .fill-AB5{fill:#313244;}
-		.d2-2620142169 .stroke-N1{stroke:#CDD6F4;}
-		.d2-2620142169 .stroke-N2{stroke:#BAC2DE;}
-		.d2-2620142169 .stroke-N3{stroke:#A6ADC8;}
-		.d2-2620142169 .stroke-N4{stroke:#585B70;}
-		.d2-2620142169 .stroke-N5{stroke:#45475A;}
-		.d2-2620142169 .stroke-N6{stroke:#313244;}
-		.d2-2620142169 .stroke-N7{stroke:#1E1E2E;}
-		.d2-2620142169 .stroke-B1{stroke:#CBA6f7;}
-		.d2-2620142169 .stroke-B2{stroke:#CBA6f7;}
-		.d2-2620142169 .stroke-B3{stroke:#6C7086;}
-		.d2-2620142169 .stroke-B4{stroke:#585B70;}
-		.d2-2620142169 .stroke-B5{stroke:#45475A;}
-		.d2-2620142169 .stroke-B6{stroke:#313244;}
-		.d2-2620142169 .stroke-AA2{stroke:#f38BA8;}
-		.d2-2620142169 .stroke-AA4{stroke:#45475A;}
-		.d2-2620142169 .stroke-AA5{stroke:#313244;}
-		.d2-2620142169 .stroke-AB4{stroke:#45475A;}
-		.d2-2620142169 .stroke-AB5{stroke:#313244;}
-		.d2-2620142169 .background-color-N1{background-color:#CDD6F4;}
-		.d2-2620142169 .background-color-N2{background-color:#BAC2DE;}
-		.d2-2620142169 .background-color-N3{background-color:#A6ADC8;}
-		.d2-2620142169 .background-color-N4{background-color:#585B70;}
-		.d2-2620142169 .background-color-N5{background-color:#45475A;}
-		.d2-2620142169 .background-color-N6{background-color:#313244;}
-		.d2-2620142169 .background-color-N7{background-color:#1E1E2E;}
-		.d2-2620142169 .background-color-B1{background-color:#CBA6f7;}
-		.d2-2620142169 .background-color-B2{background-color:#CBA6f7;}
-		.d2-2620142169 .background-color-B3{background-color:#6C7086;}
-		.d2-2620142169 .background-color-B4{background-color:#585B70;}
-		.d2-2620142169 .background-color-B5{background-color:#45475A;}
-		.d2-2620142169 .background-color-B6{background-color:#313244;}
-		.d2-2620142169 .background-color-AA2{background-color:#f38BA8;}
-		.d2-2620142169 .background-color-AA4{background-color:#45475A;}
-		.d2-2620142169 .background-color-AA5{background-color:#313244;}
-		.d2-2620142169 .background-color-AB4{background-color:#45475A;}
-		.d2-2620142169 .background-color-AB5{background-color:#313244;}
-		.d2-2620142169 .color-N1{color:#CDD6F4;}
-		.d2-2620142169 .color-N2{color:#BAC2DE;}
-		.d2-2620142169 .color-N3{color:#A6ADC8;}
-		.d2-2620142169 .color-N4{color:#585B70;}
-		.d2-2620142169 .color-N5{color:#45475A;}
-		.d2-2620142169 .color-N6{color:#313244;}
-		.d2-2620142169 .color-N7{color:#1E1E2E;}
-		.d2-2620142169 .color-B1{color:#CBA6f7;}
-		.d2-2620142169 .color-B2{color:#CBA6f7;}
-		.d2-2620142169 .color-B3{color:#6C7086;}
-		.d2-2620142169 .color-B4{color:#585B70;}
-		.d2-2620142169 .color-B5{color:#45475A;}
-		.d2-2620142169 .color-B6{color:#313244;}
-		.d2-2620142169 .color-AA2{color:#f38BA8;}
-		.d2-2620142169 .color-AA4{color:#45475A;}
-		.d2-2620142169 .color-AA5{color:#313244;}
-		.d2-2620142169 .color-AB4{color:#45475A;}
-		.d2-2620142169 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-2620142169);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-2620142169);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-2620142169);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}@media screen and (prefers-color-scheme:dark){
-		.d2-2620142169 .fill-N1{fill:#CDD6F4;}
-		.d2-2620142169 .fill-N2{fill:#BAC2DE;}
-		.d2-2620142169 .fill-N3{fill:#A6ADC8;}
-		.d2-2620142169 .fill-N4{fill:#585B70;}
-		.d2-2620142169 .fill-N5{fill:#45475A;}
-		.d2-2620142169 .fill-N6{fill:#313244;}
-		.d2-2620142169 .fill-N7{fill:#1E1E2E;}
-		.d2-2620142169 .fill-B1{fill:#CBA6f7;}
-		.d2-2620142169 .fill-B2{fill:#CBA6f7;}
-		.d2-2620142169 .fill-B3{fill:#6C7086;}
-		.d2-2620142169 .fill-B4{fill:#585B70;}
-		.d2-2620142169 .fill-B5{fill:#45475A;}
-		.d2-2620142169 .fill-B6{fill:#313244;}
-		.d2-2620142169 .fill-AA2{fill:#f38BA8;}
-		.d2-2620142169 .fill-AA4{fill:#45475A;}
-		.d2-2620142169 .fill-AA5{fill:#313244;}
-		.d2-2620142169 .fill-AB4{fill:#45475A;}
-		.d2-2620142169 .fill-AB5{fill:#313244;}
-		.d2-2620142169 .stroke-N1{stroke:#CDD6F4;}
-		.d2-2620142169 .stroke-N2{stroke:#BAC2DE;}
-		.d2-2620142169 .stroke-N3{stroke:#A6ADC8;}
-		.d2-2620142169 .stroke-N4{stroke:#585B70;}
-		.d2-2620142169 .stroke-N5{stroke:#45475A;}
-		.d2-2620142169 .stroke-N6{stroke:#313244;}
-		.d2-2620142169 .stroke-N7{stroke:#1E1E2E;}
-		.d2-2620142169 .stroke-B1{stroke:#CBA6f7;}
-		.d2-2620142169 .stroke-B2{stroke:#CBA6f7;}
-		.d2-2620142169 .stroke-B3{stroke:#6C7086;}
-		.d2-2620142169 .stroke-B4{stroke:#585B70;}
-		.d2-2620142169 .stroke-B5{stroke:#45475A;}
-		.d2-2620142169 .stroke-B6{stroke:#313244;}
-		.d2-2620142169 .stroke-AA2{stroke:#f38BA8;}
-		.d2-2620142169 .stroke-AA4{stroke:#45475A;}
-		.d2-2620142169 .stroke-AA5{stroke:#313244;}
-		.d2-2620142169 .stroke-AB4{stroke:#45475A;}
-		.d2-2620142169 .stroke-AB5{stroke:#313244;}
-		.d2-2620142169 .background-color-N1{background-color:#CDD6F4;}
-		.d2-2620142169 .background-color-N2{background-color:#BAC2DE;}
-		.d2-2620142169 .background-color-N3{background-color:#A6ADC8;}
-		.d2-2620142169 .background-color-N4{background-color:#585B70;}
-		.d2-2620142169 .background-color-N5{background-color:#45475A;}
-		.d2-2620142169 .background-color-N6{background-color:#313244;}
-		.d2-2620142169 .background-color-N7{background-color:#1E1E2E;}
-		.d2-2620142169 .background-color-B1{background-color:#CBA6f7;}
-		.d2-2620142169 .background-color-B2{background-color:#CBA6f7;}
-		.d2-2620142169 .background-color-B3{background-color:#6C7086;}
-		.d2-2620142169 .background-color-B4{background-color:#585B70;}
-		.d2-2620142169 .background-color-B5{background-color:#45475A;}
-		.d2-2620142169 .background-color-B6{background-color:#313244;}
-		.d2-2620142169 .background-color-AA2{background-color:#f38BA8;}
-		.d2-2620142169 .background-color-AA4{background-color:#45475A;}
-		.d2-2620142169 .background-color-AA5{background-color:#313244;}
-		.d2-2620142169 .background-color-AB4{background-color:#45475A;}
-		.d2-2620142169 .background-color-AB5{background-color:#313244;}
-		.d2-2620142169 .color-N1{color:#CDD6F4;}
-		.d2-2620142169 .color-N2{color:#BAC2DE;}
-		.d2-2620142169 .color-N3{color:#A6ADC8;}
-		.d2-2620142169 .color-N4{color:#585B70;}
-		.d2-2620142169 .color-N5{color:#45475A;}
-		.d2-2620142169 .color-N6{color:#313244;}
-		.d2-2620142169 .color-N7{color:#1E1E2E;}
-		.d2-2620142169 .color-B1{color:#CBA6f7;}
-		.d2-2620142169 .color-B2{color:#CBA6f7;}
-		.d2-2620142169 .color-B3{color:#6C7086;}
-		.d2-2620142169 .color-B4{color:#585B70;}
-		.d2-2620142169 .color-B5{color:#45475A;}
-		.d2-2620142169 .color-B6{color:#313244;}
-		.d2-2620142169 .color-AA2{color:#f38BA8;}
-		.d2-2620142169 .color-AA4{color:#45475A;}
-		.d2-2620142169 .color-AA5{color:#313244;}
-		.d2-2620142169 .color-AB4{color:#45475A;}
-		.d2-2620142169 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-mu```

[diff truncated: showing the first 180000 of 287538 characters]

## Candidate A: final message to the user
```text
The commit is in and the tree is clean. Here's what was done:

## What changed

**Tofu (`tofu/hetzner-watch` → teardown tombstone).** All resource definitions are gone, but the directory — `backend.tf`, `providers.tf`, the lone `hcloud_token` variable and the lock file — stays, because its state still claims the live server. Your later `tofu apply` there reads as a destroy of the whole state: the `watch1` cx23, its managed Primary IPv4, the firewall and the cloud-init SSH keys. The rewritten `README.md` is the runbook, including the one tripwire the old config planted: the server and IP carry `delete_protection`, which Hetzner refuses to delete until you lift it — two one-line `hcloud` commands, then destroy. It also lists what to remove once the destroy reports 0/0/0: the directory, the `hetzner-watch.tfstate` object on SeaweedFS, the stack's entry in `scripts/ci/test-integration.sh`'s `UNCHECKED_DEPLOYED_STACKS`, and the `TF_VAR_hcloud_token` export in `homelab-env.sh` (the object-storage stack keeps its own separate credentials and is untouched).

**Tofu netbird.** The `external` setup-key class and group, both `external-to-*` probe policies, and the `ingress` VIP `/32` (which existed only to be probed) are removed. The k8s-api VIP stays — it's also the admin kubectl path.

**Ansible.** Deleted: the `external_watch` group and its `watch1` host from `hosts.yaml` (and from `servers`/`netbird_agents`/`log_shippers`), `group_vars/external_watch.yaml`, the whole `playbooks/external-watch/` area, and the `k8s_api_probe` role. Regenerated `exports/inventory-hosts.json`, and re-reviewed + regenerated `exports/cve-pentester-policy.json` / `cve-pentester-manifest.json` with the pinned generator (the manifest now accounts for 33 hosts, zero watch1). Stale story-comments citing watch1 as a live example were generalized.

**Docs, scripts, meta.** `AGENTS.md` estate table, `docs/estate-overview.md` "Outside the estate", `docs/secrets.md`, `.d2` diagrams + regenerated SVGs, the netbird design docs (the mesh-access-control walkthrough now uses the roaming-laptop kubectl path as its instructive example), phase-2 gate script, and SBOM test fixtures. `make test-unit` passes end-to-end (all 21 sections green).

## Outside this repo, still on you

Per the tombstone README's runbook: delete the watch1 peer in the NetBird dashboard *before* applying `tofu/netbird` (a group with a peer in it refuses to be destroyed); drop the Vault path `kv/watch1/k8s-api-probe`; and in flux-home — which this session doesn't cover — the `infrastructure/monitoring/external-watch-probe.yaml` ServiceAccount should go by PR, alongside the homelab references there.
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/AGENTS.md b/AGENTS.md
index f2911cd4..a86de0d9 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -60,7 +60,8 @@ Host-by-host detail, addresses and external dependencies are in
 | Agents | `openclaw1`, `pentester-runner`, `piagent1` | Autonomous agent fleet |
 | Network/services | `pihole1`, `pihole2`, `nas1`, `minecraft-1` | DNS, storage, misc |
 | Printers | `voron1` | 3D printer host |
-| External | `watch1` | Outside the estate, watching it; reached over NetBird |
+
+The estate has no external hosts. The Hetzner check server (`watch1`) is being retired: `tofu/hetzner-watch` exists only as a teardown tombstone whose apply destroys the machine — see that stack's README for the runbook and what remains to be done after it.
 
 ## Execution Policy
 
diff --git a/ansible/exports/cve-pentester-manifest.json b/ansible/exports/cve-pentester-manifest.json
index 67795eae..fd09985e 100644
--- a/ansible/exports/cve-pentester-manifest.json
+++ b/ansible/exports/cve-pentester-manifest.json
@@ -19,8 +19,7 @@
       "ray-worker1",
       "ray-worker2",
       "rpi1",
-      "rpi2",
-      "watch1"
+      "rpi2"
     ],
     "http_scopes": {
       "ai-infer1": {
@@ -98,7 +97,7 @@
       "piagent1",
       "voron1"
     ],
-    "inventory_hosts": 34,
+    "inventory_hosts": 33,
     "kernel_policies": {
       "ai-infer1": {
         "port": 22,
@@ -244,17 +243,13 @@
         "port": 22,
         "status": "read-only-ssh",
         "user": "cve-collector"
-      },
-      "watch1": {
-        "category": "external",
-        "status": "excluded"
       }
     },
     "source": {
       "complete": true,
       "format": "ansible-inventory",
-      "host_count": 34,
-      "sha256": "0d0618649d48bd49dc80f3f812df3e34bf62f8218ee5031cff87fa65e705336b"
+      "host_count": 33,
+      "sha256": "c1de7aa501e7cf224cb15912da036e56ed7983dc495335a06d1db5ce5d0d29dd"
     },
     "unexported_hosts": []
   },
@@ -346,10 +341,6 @@
         "absent": true,
         "host": "rpi2",
         "reason": "Spare Raspberry Pis assigned to no service and powered off (no route on 2026-11-03); if one is powered on, remove absent and give it an SBOM"
-      },
-      {
-        "host": "watch1",
-        "reason": "External Hetzner host reached by NetBird name over the public internet; not reachable by a fixed LAN SSH check"
       }
     ],
     "hosts": [
@@ -715,8 +706,7 @@
       "ray-worker2",
       "rpi1",
       "rpi2",
-      "voron1",
-      "watch1"
+      "voron1"
     ],
     "note": "Reviewed scope: user-facing services plus read-only kernel evidence; every inventory host is accounted for",
     "products_complete": false
diff --git a/ansible/exports/cve-pentester-policy.json b/ansible/exports/cve-pentester-policy.json
index aaa39ab7..eddbd166 100644
--- a/ansible/exports/cve-pentester-policy.json
+++ b/ansible/exports/cve-pentester-policy.json
@@ -46,13 +46,6 @@
       "category": "infrastructure",
       "reason": "Kubernetes control plane was deliberately absent from the active-probing scope; add a kernel-only include here after review"
     },
-    {
-      "action": "exclude",
-      "group": "external_watch",
-      "hosts": ["watch1"],
-      "category": "external",
-      "reason": "External Hetzner host reached by NetBird name over the public internet; not reachable by a fixed LAN SSH check"
-    },
     {
       "action": "exclude",
       "hosts": ["pentester-runner"],
diff --git a/ansible/exports/inventory-hosts.json b/ansible/exports/inventory-hosts.json
index ea7c495c..ae63524f 100644
--- a/ansible/exports/inventory-hosts.json
+++ b/ansible/exports/inventory-hosts.json
@@ -140,11 +140,6 @@
             "address": "192.168.1.208",
             "name": "voron1",
             "user": "pi"
-        },
-        {
-            "address": "watch1.netbird.cloud",
-            "name": "watch1",
-            "user": "ubuntu"
         }
     ],
     "version": 1
diff --git a/ansible/inventory/group_vars/all.yaml b/ansible/inventory/group_vars/all.yaml
index 79dc4c1c..c6990d45 100644
--- a/ansible/inventory/group_vars/all.yaml
+++ b/ansible/inventory/group_vars/all.yaml
@@ -28,7 +28,7 @@ baseline_ntp_servers:
   - 192.168.2.11 # pve1
   - 192.168.2.12 # pve2
 # DNS: both Pi-holes; the public fallbacks come from the role default. The
-# Pi-holes themselves and watch1 override this in their own vars.
+# Pi-holes themselves override this in their own vars.
 baseline_dns_servers:
   - 192.168.1.3 # pihole1
   - 192.168.1.4 # pihole2
diff --git a/ansible/inventory/group_vars/external_watch.yaml b/ansible/inventory/group_vars/external_watch.yaml
deleted file mode 100644
index f479b498..00000000
--- a/ansible/inventory/group_vars/external_watch.yaml
+++ /dev/null
@@ -1,46 +0,0 @@
----
-# Hosts outside the estate that watch it.
-#
-# In a group_vars FILE, not inline in hosts.yaml. Those are separate precedence
-# tiers: an inventory group_vars/ file beats inventory-file group vars whatever
-# the group depth, so an inline `netbird_setup_key_class` here loses to
-# group_vars/netbird_agents.yaml and the host enrols as `vms`. That is not a
-# theory — watch1 did exactly that, and had to be deleted and re-enrolled,
-# because setup-key groups are applied at registration only.
-#
-# Its own class rather than `vms`: tofu/netbird/groups.tf says why. In short,
-# `vms` is only ever a policy destination and this host must be a source, and
-# accept rules are additive so an internet-facing box would inherit any future
-# estate-wide grant to `vms`.
-netbird_setup_key_class: external
-
-# Refusing root over SSH is the estate default (roles/baseline/defaults) and only
-# the hypervisors opt out, so this group sets nothing — but it is the host where
-# it matters most.
-#
-# The Hetzner image inverts the distro default: its cloud-init drop-in sets
-# disable_root: false, so a fresh server comes up accepting root with the raw
-# key in /root/.ssh/authorized_keys. The cloud-init template says
-# disable_root: true for future rebuilds, but user_data is ForceNew and ignored,
-# so it cannot reach a running host. The baseline is what does.
-#
-# Losing SSH here is survivable: the ubuntu user has NOPASSWD sudo, and
-# Hetzner's web console bypasses SSH entirely if that fails.
-
-# Off the LAN: no local NTP servers, no Pi-holes — the public fallbacks only.
-baseline_ntp_servers: []
-baseline_dns_servers: []
-
-# The control-plane probe (playbooks/external-watch/k8s-api-probe.yaml). The
-# API VIP is reachable from here only over NetBird, through the port-scoped
-# external_probe_access grant in tofu/netbird/policies.tf.
-#
-# Four failed probes five minutes apart alert after 15 to 20 minutes. A
-# server's planned upgrade or reboot is NotReady for a few minutes, which is
-# well under that.
-k8s_api_probe_cluster_name: homek8s
-k8s_api_probe_url: https://192.168.2.40:6443
-k8s_api_probe_control_plane_nodes: 3
-k8s_api_probe_interval: 5min
-k8s_api_probe_alert_after_failures: 4
-k8s_api_probe_repeat_seconds: 3600
diff --git a/ansible/inventory/group_vars/printers_3d.yaml b/ansible/inventory/group_vars/printers_3d.yaml
index 93144380..6bc8f348 100644
--- a/ansible/inventory/group_vars/printers_3d.yaml
+++ b/ansible/inventory/group_vars/printers_3d.yaml
@@ -3,9 +3,9 @@
 #
 # In a group_vars FILE, not inline in hosts.yaml: those are separate precedence
 # tiers, and an inline value loses to group_vars/netbird_agents.yaml whatever
-# the group depth. watch1 enrolled in the wrong NetBird group that way and had
-# to be deleted and re-enrolled — setup-key groups are applied at registration
-# only.
+# the group depth. Setup-key groups are applied at registration only, so a
+# class silently overridden there enrols the host in the wrong NetBird group
+# that stays until the peer is deleted and re-enrolled.
 netbird_setup_key_class: printers
 
 # No unattended package upgrades. Klipper, Moonraker and Mainsail are installed
diff --git a/ansible/inventory/hosts.yaml b/ansible/inventory/hosts.yaml
index 8f44f1ac..5c69bfc7 100644
--- a/ansible/inventory/hosts.yaml
+++ b/ansible/inventory/hosts.yaml
@@ -272,28 +272,6 @@ all:
           # DSM's /usr/bin/python3 is 3.8 (< ansible-core 2.21's 3.9 floor); python312 package ships this.
           ansible_python_interpreter: /usr/local/bin/python3.12
 
-    # Hosts outside the estate that watch it. Not on the LAN, reached over the
-    # public internet until the mesh carries management — so anything assuming
-    # an internal address has to be checked before it is applied here.
-    # The setup-key class is in inventory/group_vars/external_watch.yaml, NOT
-    # inline here: an inline group var loses to a group_vars/ file regardless
-    # of group depth, so it would silently enrol as `vms`.
-    external_watch:
-      hosts:
-        watch1:
-          # The NetBird name, not the public IPv4. Public tcp/22 exists only
-          # for the bootstrap window — tofu/hetzner-watch closes it the moment
-          # ssh_allowed_cidrs returns to its empty default — so an inventory
-          # pointing at 178.105.74.114 would lose the host on the very change
-          # that is supposed to be routine. The name also survives the peer
-          # being re-enrolled, which the overlay IP does not: watch1 has
-          # already moved once.
-          #
-          # Requires the operator's own machine to be a mesh peer. That is the
-          # intended shape — management arrives over the overlay — but it does
-          # mean a non-peer cannot run this play.
-          ansible_host: watch1.netbird.cloud
-
     # ── Cross-cutting ────────────────────────────────────────────────────────
     # Hosts appear here by name only; their definition lives above.
     #
@@ -329,7 +307,6 @@ all:
         openclaw_pentester:
         minecraft:
         piagent:
-        external_watch:
 
     # Host-agnostic: move the MCP skills server by repointing this group at
     # another host and re-running. It shares openclaw1 but does not depend on it.
@@ -353,7 +330,6 @@ all:
         minecraft:
         k8s_cluster:
         rke2cluster1:
-        external_watch:
         piagent:
 
     # Hosts that run a NetBird agent and become mesh peers.
@@ -377,7 +353,6 @@ all:
         minecraft:
         ai_inference:
         pihole:
-        external_watch:
         printers_3d:
         piagent:
 
diff --git a/ansible/playbooks/external-watch/README.md b/ansible/playbooks/external-watch/README.md
deleted file mode 100644
index 34d1deb7..00000000
--- a/ansible/playbooks/external-watch/README.md
+++ /dev/null
@@ -1,65 +0,0 @@
-# external-watch
-
-Configures what `watch1`, the Hetzner host outside the estate, watches. Every
-other alert path runs inside homek8s and goes down with it.
-`tofu/hetzner-watch/README.md` explains why the host exists and how it is
-reached.
-
-## k8s-api-probe.yaml
-
-A systemd timer runs `k8s-api-probe` every five minutes (role
-`k8s_api_probe`). A probe is healthy when:
-
-- `GET /readyz` on the API VIP answers 200. `/readyz` includes the API
-  server's etcd check, so it fails when etcd has no quorum, even if an
-  orphaned API server still accepts connections.
-- The expected number of control-plane nodes are registered, and all of them
-  are Ready. This catches a server that is NotReady, cordoned or not, while
-  the API still answers.
-
-After `k8s_api_probe_alert_after_failures` failed probes in a row, the probe
-posts to the Slack infrastructure channel. It repeats hourly while the
-problem lasts and posts once more on recovery. Settings are in
-`inventory/group_vars/external_watch.yaml`.
-
-The probe is read-only. Its ServiceAccount, `observability/external-watch-probe`
-in flux-home `infrastructure/monitoring/external-watch-probe.yaml`, may get
-and list Node objects and nothing else.
-
-### First install, and after rotating the token
-
-The token and CA come from the ServiceAccount's token Secret. Copy them into
-Vault, then run the playbook. The subshell stops before `vault kv put` if the
-Secret cannot be read or decoded, so a wrong context cannot blank the stored
-token:
-
-```bash
-(
-  set -euo pipefail
-  s=$(kubectl --context homek8s -n observability \
-        get secret external-watch-probe-token -o json)
-  token=$(jq -er '.data.token | @base64d' <<<"$s")
-  ca=$(jq -er '.data["ca.crt"] | @base64d' <<<"$s")
-  [[ $ca == *'BEGIN CERTIFICATE'* ]]
-  vault kv put -mount=kv watch1/k8s-api-probe token="$token" ca_crt="$ca"
-)
-
-cd ansible/
-ansible-playbook -i inventory/hosts.yaml playbooks/external-watch/k8s-api-probe.yaml
-```
-
-The play needs a NetBird connection to `watch1.netbird.cloud`, like every play
-against this host.
-
-### Checking it
-
-```bash
-ssh ubuntu@watch1.netbird.cloud journalctl -u k8s-api-probe --since -1h
-```
-
-A healthy run logs `healthy`. An unhealthy run lists every problem and the
-consecutive-failure count. The service unit fails only when the probe itself
-is broken, such as a missing credential.
-
-Nothing watches the watcher. If `watch1` or its timer stops, the probe goes
-silent and nothing reports it, so check the journal after changing the role.
diff --git a/ansible/playbooks/external-watch/group_vars/external_watch/vars.yaml b/ansible/playbooks/external-watch/group_vars/external_watch/vars.yaml
deleted file mode 100644
index c46f9911..00000000
--- a/ansible/playbooks/external-watch/group_vars/external_watch/vars.yaml
+++ /dev/null
@@ -1,20 +0,0 @@
----
-# Secrets for the control-plane probe, read inline from Vault at render time
-# (docs/secrets.md).
-#
-# kv/watch1/k8s-api-probe holds the token and CA of the external-watch-probe
-# ServiceAccount, which flux-home creates in infrastructure/monitoring/. The
-# README beside the playbook has the command that copies them into Vault.
-k8s_api_probe_token: >-
-  {{ lookup('ansible.builtin.pipe',
-            'vault kv get -mount=kv -field=token watch1/k8s-api-probe') }}
-k8s_api_probe_ca_crt: >-
-  {{ lookup('ansible.builtin.pipe',
-            'vault kv get -mount=kv -field=ca_crt watch1/k8s-api-probe') }}
-
-# The infrastructure channel's webhook, which Alertmanager's
-# slack-infrastructure receiver also posts to. This alert has to arrive when
-# Alertmanager cannot, so it goes to Slack directly.
-k8s_api_probe_slack_webhook_url: >-
-  {{ lookup('ansible.builtin.pipe',
-            'vault kv get -mount=kv -field=webhookurl shared/slack-node-exporter-alerts') }}
diff --git a/ansible/playbooks/external-watch/k8s-api-probe.yaml b/ansible/playbooks/external-watch/k8s-api-probe.yaml
deleted file mode 100644
index d5f3ca32..00000000
--- a/ansible/playbooks/external-watch/k8s-api-probe.yaml
+++ /dev/null
@@ -1,11 +0,0 @@
----
-# Probes the Kubernetes control plane from outside the estate.
-#
-#   cd ansible/
-#   ansible-playbook -i inventory/hosts.yaml playbooks/external-watch/k8s-api-probe.yaml
-- name: External control-plane probe
-  hosts: external_watch
-  become: true
-  gather_facts: false
-  roles:
-    - k8s_api_probe
diff --git a/ansible/playbooks/inventory-export/README.md b/ansible/playbooks/inventory-export/README.md
index 17a4a924..66aba875 100644
--- a/ansible/playbooks/inventory-export/README.md
+++ b/ansible/playbooks/inventory-export/README.md
@@ -93,7 +93,7 @@ generator opens no sockets.
 appears in exactly one decision: `include` (with its declared services,
 products and a read-only SSH or node-exporter kernel check, or an explicit
 `unsupported` reason) or `exclude` (with a category and reason: hypervisors,
-the unused Ray cluster, spares, DNS, external hosts, the runner, the model host). A
+the unused Ray cluster, spares, DNS, the runner, the model host). A
 decision that names a `group` must list exactly that group's members, so a
 host added to the group later is a review decision, not an implicit expansion.
 A host without a decision, a decision for a host the inventory lacks, a
diff --git a/ansible/roles/k8s_api_probe/defaults/main.yaml b/ansible/roles/k8s_api_probe/defaults/main.yaml
deleted file mode 100644
index 5c666c8f..00000000
--- a/ansible/roles/k8s_api_probe/defaults/main.yaml
+++ /dev/null
@@ -1,9 +0,0 @@
----
-# Mechanism only. What to probe, how often and when to alert are decisions and
-# come from inventory (inventory/group_vars/external_watch.yaml); the token, CA
-# and Slack webhook come from Vault (playbooks/external-watch/group_vars/).
-k8s_api_probe_config_dir: /etc/k8s-api-probe
-k8s_api_probe_script_path: /usr/local/bin/k8s-api-probe
-k8s_api_probe_packages:
-  - curl
-  - jq
diff --git a/ansible/roles/k8s_api_probe/files/k8s-api-probe.sh b/ansible/roles/k8s_api_probe/files/k8s-api-probe.sh
deleted file mode 100644
index a774d49e..00000000
--- a/ansible/roles/k8s_api_probe/files/k8s-api-probe.sh
+++ /dev/null
@@ -1,111 +0,0 @@
-#!/usr/bin/env bash
-# Probes the Kubernetes control plane from outside the estate and posts to
-# Slack when it stays unhealthy. Run by k8s-api-probe.service, which supplies
-# the credentials and state directory and the K8S_API_PROBE_* settings.
-#
-# Healthy means: GET /readyz on the API answers 200 (it fails when the API
-# server cannot reach etcd), and the expected number of control-plane nodes
-# exist and are all Ready.
-#
-# Exits 0 when the probe ran, healthy or not. A non-zero exit means the probe
-# itself is broken.
-set -euo pipefail
-# The token and webhook are written to files below; keep them owner-only.
-umask 077
-
-: "${CREDENTIALS_DIRECTORY:?}" "${STATE_DIRECTORY:?}" "${RUNTIME_DIRECTORY:?}"
-api_url=${K8S_API_PROBE_URL:?}
-expected_nodes=${K8S_API_PROBE_CONTROL_PLANE_NODES:?}
-alert_after=${K8S_API_PROBE_ALERT_AFTER_FAILURES:?}
-repeat_seconds=${K8S_API_PROBE_REPEAT_SECONDS:?}
-cluster=${K8S_API_PROBE_CLUSTER_NAME:?}
-
-state_file=$STATE_DIRECTORY/state
-# The token and webhook go to curl through files, never argv, which any local
-# user can read from /proc.
-auth_header=$RUNTIME_DIRECTORY/auth-header
-slack_config=$RUNTIME_DIRECTORY/slack.curlrc
-printf 'Authorization: Bearer %s\n' "$(<"$CREDENTIALS_DIRECTORY/token")" >"$auth_header"
-printf 'url = "%s"\n' "$(<"$CREDENTIALS_DIRECTORY/slack-webhook")" >"$slack_config"
-
-api_get() {
-  rm -f "$RUNTIME_DIRECTORY/body" "$RUNTIME_DIRECTORY/error"
-  curl --silent --show-error --max-time 10 \
-    --cacert "$CREDENTIALS_DIRECTORY/ca.crt" \
-    --header "@$auth_header" \
-    --output "$RUNTIME_DIRECTORY/body" --write-out '%{http_code}' \
-    "$api_url$1" 2>"$RUNTIME_DIRECTORY/error" || true
-}
-
-notify() {
-  jq --null-input --arg text "$1" '{username: "watch1", text: $text}' \
-    | curl --silent --show-error --fail --max-time 10 \
-        --config "$slack_config" \
-        --header 'Content-Type: application/json' --data @- >/dev/null
-}
-
-problems=()
-
-code=$(api_get /readyz)
-if [[ $code != 200 ]]; then
-  # A failing /readyz lists every check; keep the failed ones ("[-]...").
-  detail=$({
-    cat "$RUNTIME_DIRECTORY/error"
-    grep -F -- '[-]' "$RUNTIME_DIRECTORY/body" 2>/dev/null || head -c 300 "$RUNTIME_DIRECTORY/body" 2>/dev/null || true
-  } | tr -s '\n' ' ')
-  problems+=("API $api_url/readyz answered HTTP $code: $detail")
-else
-  code=$(api_get '/api/v1/nodes?labelSelector=node-role.kubernetes.io%2Fcontrol-plane')
-  if [[ $code != 200 ]]; then
-    problems+=("listing control-plane nodes answered HTTP $code")
-  else
-    count=$(jq '.items | length' "$RUNTIME_DIRECTORY/body")
-    if ((count < expected_nodes)); then
-      problems+=("only $count of $expected_nodes control-plane nodes are registered")
-    fi
-    while IFS= read -r node; do
-      [[ -n $node ]] && problems+=("control-plane node $node is not Ready")
-    done < <(jq -r '.items[]
-      | select(any(.status.conditions[]?; .type == "Ready" and .status == "True") | not)
-      | .metadata.name' "$RUNTIME_DIRECTORY/body")
-  fi
-fi
-
-failures=0
-alerted_at=0
-if [[ -r $state_file ]]; then
-  read -r failures alerted_at <"$state_file" || true
-fi
-now=$(date +%s)
-
-if ((${#problems[@]} == 0)); then
-  # alerted_at stays set until the resolve is delivered, so a failed post is
-  # retried on the next healthy probe.
-  if ((alerted_at > 0)); then
-    if notify ":white_check_mark: RESOLVED: $cluster control plane is healthy again, seen from watch1."; then
-      alerted_at=0
-    else
-      echo "Slack notification failed; retrying the resolve on the next probe" >&2
-    fi
-  fi
-  echo "0 $alerted_at" >"$state_file"
-  echo "healthy"
-  exit 0
-fi
-
-failures=$((failures + 1))
-summary=$(printf -- '- %s\n' "${problems[@]}")
-echo "unhealthy, consecutive failure $failures:"
-echo "$summary"
-
-if ((failures >= alert_after && now - alerted_at >= repeat_seconds)); then
-  if notify ":rotating_light: $cluster control plane unhealthy for $failures consecutive probes from watch1 (outside the estate):
-$summary
-Runbook: homelab ansible/playbooks/homek8s/README.md, section 'When the control plane will not start after losing quorum'"; then
-    alerted_at=$now
-  else
-    echo "Slack notification failed; retrying on the next probe" >&2
-  fi
-fi
-
-echo "$failures $alerted_at" >"$state_file"
diff --git a/ansible/roles/k8s_api_probe/handlers/main.yaml b/ansible/roles/k8s_api_probe/handlers/main.yaml
deleted file mode 100644
index c28484f7..00000000
--- a/ansible/roles/k8s_api_probe/handlers/main.yaml
+++ /dev/null
@@ -1,4 +0,0 @@
----
-- name: Reload systemd
-  ansible.builtin.systemd:
-    daemon_reload: true
diff --git a/ansible/roles/k8s_api_probe/meta/main.yaml b/ansible/roles/k8s_api_probe/meta/main.yaml
deleted file mode 100644
index 8ed51e2e..00000000
--- a/ansible/roles/k8s_api_probe/meta/main.yaml
+++ /dev/null
@@ -1,16 +0,0 @@
----
-galaxy_info:
-  role_name: k8s_api_probe
-  author: Lars W. Andersen
-  license: MIT
-  min_ansible_version: "2.14"
-  description: >-
-    Probes the Kubernetes control plane from a host outside the cluster
-    (/readyz on the API VIP and the Ready condition of the control-plane
-    nodes) and posts to Slack when it stays unhealthy. Needs systemd 247 or
-    newer for LoadCredential.
-  platforms:
-    - name: Ubuntu
-      versions:
-        - noble
-dependencies: []
diff --git a/ansible/roles/k8s_api_probe/tasks/main.yaml b/ansible/roles/k8s_api_probe/tasks/main.yaml
deleted file mode 100644
index d7901fb9..00000000
--- a/ansible/roles/k8s_api_probe/tasks/main.yaml
+++ /dev/null
@@ -1,108 +0,0 @@
----
-- name: Validate the probe settings
-  ansible.builtin.assert:
-    that:
-      - k8s_api_probe_url is match('^https://')
-      - k8s_api_probe_control_plane_nodes | int > 0
-      - k8s_api_probe_alert_after_failures | int > 0
-      - k8s_api_probe_repeat_seconds | int > 0
-    fail_msg: >-
-      k8s_api_probe settings are incomplete: url={{ k8s_api_probe_url }},
-      control_plane_nodes={{ k8s_api_probe_control_plane_nodes }},
-      alert_after_failures={{ k8s_api_probe_alert_after_failures }},
-      repeat_seconds={{ k8s_api_probe_repeat_seconds }}
-
-# Reports presence and shape only. An empty Vault field would otherwise
-# install a probe that fails every run and reports the cluster down.
-- name: Validate the credentials read from Vault
-  ansible.builtin.assert:
-    that:
-      - k8s_api_probe_token | length > 0
-      - k8s_api_probe_ca_crt is search('BEGIN CERTIFICATE')
-      - k8s_api_probe_slack_webhook_url is match('^https://hooks\.slack\.com/')
-    fail_msg: >-
-      A k8s_api_probe credential is missing or malformed (token length
-      {{ k8s_api_probe_token | length }}, CA is PEM:
-      {{ k8s_api_probe_ca_crt is search('BEGIN CERTIFICATE') }}, webhook is a
-      Slack URL: {{ k8s_api_probe_slack_webhook_url is match('^https://hooks\.slack\.com/') }}).
-
-- name: Install the probe's tools
-  ansible.builtin.apt:
-    name: "{{ k8s_api_probe_packages }}"
-    state: present
-    update_cache: true
-    cache_valid_time: 3600
-
-- name: Create the credentials directory
-  ansible.builtin.file:
-    path: "{{ k8s_api_probe_config_dir }}"
-    state: directory
-    owner: root
-    group: root
-    mode: "0700"
-
-# Root-only files. systemd hands them to the unprivileged service through
-# LoadCredential, and each run reads them afresh, so no restart is needed.
-- name: Install the probe credentials
-  ansible.builtin.copy:
-    dest: "{{ k8s_api_probe_config_dir }}/{{ k8s_api_probe_credential.name }}"
-    content: "{{ k8s_api_probe_credential.value }}\n"
-    owner: root
-    group: root
-    mode: "0600"
-  loop:
-    - { name: token, value: "{{ k8s_api_probe_token }}" }
-    - { name: ca.crt, value: "{{ k8s_api_probe_ca_crt }}" }
-    - { name: slack-webhook, value: "{{ k8s_api_probe_slack_webhook_url }}" }
-  loop_control:
-    loop_var: k8s_api_probe_credential
-    label: "{{ k8s_api_probe_credential.name }}"
-  no_log: true
-
-- name: Install the probe script
-  ansible.builtin.copy:
-    src: k8s-api-probe.sh
-    dest: "{{ k8s_api_probe_script_path }}"
-    owner: root
-    group: root
-    mode: "0755"
-
-- name: Install the probe service and timer
-  ansible.builtin.template:
-    src: "{{ k8s_api_probe_unit }}.j2"
-    dest: "/etc/systemd/system/{{ k8s_api_probe_unit }}"
-    owner: root
-    group: root
-    mode: "0644"
-  loop:
-    - k8s-api-probe.service
-    - k8s-api-probe.timer
-  loop_control:
-    loop_var: k8s_api_probe_unit
-  notify: Reload systemd
-
-- name: Flush handlers so systemd knows the units
-  ansible.builtin.meta: flush_handlers
-
-# Absent only on a fresh install under --check, where nothing was written.
-- name: Check whether the timer unit exists
-  ansible.builtin.stat:
-    path: /etc/systemd/system/k8s-api-probe.timer
-  register: k8s_api_probe_timer_file
-
-- name: Enable and start the probe timer
-  ansible.builtin.systemd:
-    name: k8s-api-probe.timer
-    enabled: true
-    state: started
-  when: k8s_api_probe_timer_file.stat.exists
-
-# A oneshot start returns when the script exits and fails if it exits
-# non-zero, which happens only when the probe itself is broken. An unhealthy
-# cluster still exits 0; its result is in the journal.
-- name: Run the probe once to prove it works
-  ansible.builtin.systemd:
-    name: k8s-api-probe.service
-    state: started
-  changed_when: false
-  when: not ansible_check_mode
diff --git a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.service.j2 b/ansible/roles/k8s_api_probe/templates/k8s-api-probe.service.j2
deleted file mode 100644
index 6e747119..00000000
--- a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.service.j2
+++ /dev/null
@@ -1,25 +0,0 @@
-# {{ ansible_managed }}
-[Unit]
-Description=Probe the {{ k8s_api_probe_cluster_name }} control plane from outside the cluster
-Wants=network-online.target
-After=network-online.target
-
-[Service]
-Type=oneshot
-DynamicUser=yes
-StateDirectory=k8s-api-probe
-RuntimeDirectory=k8s-api-probe
-RuntimeDirectoryMode=0700
-LoadCredential=token:{{ k8s_api_probe_config_dir }}/token
-LoadCredential=ca.crt:{{ k8s_api_probe_config_dir }}/ca.crt
-LoadCredential=slack-webhook:{{ k8s_api_probe_config_dir }}/slack-webhook
-Environment=K8S_API_PROBE_URL={{ k8s_api_probe_url }}
-Environment=K8S_API_PROBE_CLUSTER_NAME={{ k8s_api_probe_cluster_name }}
-Environment=K8S_API_PROBE_CONTROL_PLANE_NODES={{ k8s_api_probe_control_plane_nodes }}
-Environment=K8S_API_PROBE_ALERT_AFTER_FAILURES={{ k8s_api_probe_alert_after_failures }}
-Environment=K8S_API_PROBE_REPEAT_SECONDS={{ k8s_api_probe_repeat_seconds }}
-ExecStart={{ k8s_api_probe_script_path }}
-NoNewPrivileges=yes
-ProtectSystem=strict
-ProtectHome=yes
-PrivateTmp=yes
diff --git a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.timer.j2 b/ansible/roles/k8s_api_probe/templates/k8s-api-probe.timer.j2
deleted file mode 100644
index 30979f39..00000000
--- a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.timer.j2
+++ /dev/null
@@ -1,10 +0,0 @@
-# {{ ansible_managed }}
-[Unit]
-Description=Probe the {{ k8s_api_probe_cluster_name }} control plane every {{ k8s_api_probe_interval }}
-
-[Timer]
-OnBootSec=2min
-OnUnitActiveSec={{ k8s_api_probe_interval }}
-
-[Install]
-WantedBy=timers.target
diff --git a/ansible/roles/netbird_agent/tasks/flags.yaml b/ansible/roles/netbird_agent/tasks/flags.yaml
index 35647ee8..7a89e091 100644
--- a/ansible/roles/netbird_agent/tasks/flags.yaml
+++ b/ansible/roles/netbird_agent/tasks/flags.yaml
@@ -113,7 +113,7 @@
 #
 # One transient systemd unit does the down, the up, and the wait for
 # "Management: Connected", for two reasons. A host reached over the overlay
-# itself (watch1) loses this SSH session at the down, and a unit under
+# itself loses this SSH session at the down, and a unit under
 # systemd — not under the session — carries on to the up regardless; the
 # controller then sees the host unreachable for the rest of this run, and the
 # next run finds it reconnected. And `throttle: 1` only serialises a single
@@ -134,7 +134,7 @@
       # good file goes back immediately after the down, not after the up: the
       # baseline's DNS bootstrap ran first this play, so what the snapshot holds
       # is already correct. A trap puts it back on every exit path too, so a
-      # failed up does not strand an overlay-only host (watch1) on the stale
+      # failed up does not strand an overlay-only host on the stale
       # file. Only a file-mode resolv.conf is saved — the systemd-resolved
       # symlink's config is a persistent drop-in NetBird cannot touch.
       #
diff --git a/docs/config-ownership.d2 b/docs/config-ownership.d2
index d286a19a..7eec36c2 100644
--- a/docs/config-ownership.d2
+++ b/docs/config-ownership.d2
@@ -39,7 +39,6 @@ tofu: "OpenTofu — existence" {
   a: "tofu/proxmox-k8scluster,\nai-model-host, openclaw, …\nVMs on the hypervisors" {class: thing}
   b: "tofu/cloudflare\nthe DNS zones and their records" {class: thing}
   c: "tofu/netbird\ngroups, policies, setup keys" {class: thing}
-  d: "tofu/hetzner-watch\nwatch1, its firewall" {class: thing}
   note: "Creates and destroys. Does NOT configure\na running host — see the seam below." {shape: text; style.font-size: 12}
 }
 
diff --git a/docs/config-ownership.svg b/docs/config-ownership.svg
index 7ea1cb36..2c4a29d8 100644
--- a/docs/config-ownership.svg
+++ b/docs/config-ownership.svg
@@ -1,23 +1,23 @@
-<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2104 1729"><svg class="d2-1087676184 d2-svg" width="2104" height="1729" viewBox="-89 -89 2104 1729"><rect x="-89.000000" y="-89.000000" width="2104.000000" height="1729.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
-.d2-1087676184 .text {
-	font-family: "d2-1087676184-font-regular";
+<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2101 1679"><svg class="d2-1068898145 d2-svg" width="2101" height="1679" viewBox="-89 -89 2101 1679"><rect x="-89.000000" y="-89.000000" width="2101.000000" height="1679.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
+.d2-1068898145 .text {
+	font-family: "d2-1068898145-font-regular";
 }
 @font-face {
-	font-family: d2-1087676184-font-regular;
+	font-family: d2-1068898145-font-regular;
 	src: url("data:application/font-woff;base64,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");
 }
-.d2-1087676184 .text-bold {
-	font-family: "d2-1087676184-font-bold";
+.d2-1068898145 .text-bold {
+	font-family: "d2-1068898145-font-bold";
 }
 @font-face {
-	font-family: d2-1087676184-font-bold;
+	font-family: d2-1068898145-font-bold;
 	src: url("data:application/font-woff;base64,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");
 }
-.d2-1087676184 .text-italic {
-	font-family: "d2-1087676184-font-italic";
+.d2-1068898145 .text-italic {
+	font-family: "d2-1068898145-font-italic";
 }
 @font-face {
-	font-family: d2-1087676184-font-italic;
+	font-family: d2-1068898145-font-italic;
 	src: url("data:application/font-woff;base64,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");
 }]]></style><style type="text/css"><![CDATA[.shape {
   shape-rendering: geometricPrecision;
@@ -32,156 +32,156 @@
   opacity: 0.5;
 }
 
-		.d2-1087676184 .fill-N1{fill:#CDD6F4;}
-		.d2-1087676184 .fill-N2{fill:#BAC2DE;}
-		.d2-1087676184 .fill-N3{fill:#A6ADC8;}
-		.d2-1087676184 .fill-N4{fill:#585B70;}
-		.d2-1087676184 .fill-N5{fill:#45475A;}
-		.d2-1087676184 .fill-N6{fill:#313244;}
-		.d2-1087676184 .fill-N7{fill:#1E1E2E;}
-		.d2-1087676184 .fill-B1{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B2{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B3{fill:#6C7086;}
-		.d2-1087676184 .fill-B4{fill:#585B70;}
-		.d2-1087676184 .fill-B5{fill:#45475A;}
-		.d2-1087676184 .fill-B6{fill:#313244;}
-		.d2-1087676184 .fill-AA2{fill:#f38BA8;}
-		.d2-1087676184 .fill-AA4{fill:#45475A;}
-		.d2-1087676184 .fill-AA5{fill:#313244;}
-		.d2-1087676184 .fill-AB4{fill:#45475A;}
-		.d2-1087676184 .fill-AB5{fill:#313244;}
-		.d2-1087676184 .stroke-N1{stroke:#CDD6F4;}
-		.d2-1087676184 .stroke-N2{stroke:#BAC2DE;}
-		.d2-1087676184 .stroke-N3{stroke:#A6ADC8;}
-		.d2-1087676184 .stroke-N4{stroke:#585B70;}
-		.d2-1087676184 .stroke-N5{stroke:#45475A;}
-		.d2-1087676184 .stroke-N6{stroke:#313244;}
-		.d2-1087676184 .stroke-N7{stroke:#1E1E2E;}
-		.d2-1087676184 .stroke-B1{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B2{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B3{stroke:#6C7086;}
-		.d2-1087676184 .stroke-B4{stroke:#585B70;}
-		.d2-1087676184 .stroke-B5{stroke:#45475A;}
-		.d2-1087676184 .stroke-B6{stroke:#313244;}
-		.d2-1087676184 .stroke-AA2{stroke:#f38BA8;}
-		.d2-1087676184 .stroke-AA4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AA5{stroke:#313244;}
-		.d2-1087676184 .stroke-AB4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AB5{stroke:#313244;}
-		.d2-1087676184 .background-color-N1{background-color:#CDD6F4;}
-		.d2-1087676184 .background-color-N2{background-color:#BAC2DE;}
-		.d2-1087676184 .background-color-N3{background-color:#A6ADC8;}
-		.d2-1087676184 .background-color-N4{background-color:#585B70;}
-		.d2-1087676184 .background-color-N5{background-color:#45475A;}
-		.d2-1087676184 .background-color-N6{background-color:#313244;}
-		.d2-1087676184 .background-color-N7{background-color:#1E1E2E;}
-		.d2-1087676184 .background-color-B1{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B2{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B3{background-color:#6C7086;}
-		.d2-1087676184 .background-color-B4{background-color:#585B70;}
-		.d2-1087676184 .background-color-B5{background-color:#45475A;}
-		.d2-1087676184 .background-color-B6{background-color:#313244;}
-		.d2-1087676184 .background-color-AA2{background-color:#f38BA8;}
-		.d2-1087676184 .background-color-AA4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AA5{background-color:#313244;}
-		.d2-1087676184 .background-color-AB4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AB5{background-color:#313244;}
-		.d2-1087676184 .color-N1{color:#CDD6F4;}
-		.d2-1087676184 .color-N2{color:#BAC2DE;}
-		.d2-1087676184 .color-N3{color:#A6ADC8;}
-		.d2-1087676184 .color-N4{color:#585B70;}
-		.d2-1087676184 .color-N5{color:#45475A;}
-		.d2-1087676184 .color-N6{color:#313244;}
-		.d2-1087676184 .color-N7{color:#1E1E2E;}
-		.d2-1087676184 .color-B1{color:#CBA6f7;}
-		.d2-1087676184 .color-B2{color:#CBA6f7;}
-		.d2-1087676184 .color-B3{color:#6C7086;}
-		.d2-1087676184 .color-B4{color:#585B70;}
-		.d2-1087676184 .color-B5{color:#45475A;}
-		.d2-1087676184 .color-B6{color:#313244;}
-		.d2-1087676184 .color-AA2{color:#f38BA8;}
-		.d2-1087676184 .color-AA4{color:#45475A;}
-		.d2-1087676184 .color-AA5{color:#313244;}
-		.d2-1087676184 .color-AB4{color:#45475A;}
-		.d2-1087676184 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}@media screen and (prefers-color-scheme:dark){
-		.d2-1087676184 .fill-N1{fill:#CDD6F4;}
-		.d2-1087676184 .fill-N2{fill:#BAC2DE;}
-		.d2-1087676184 .fill-N3{fill:#A6ADC8;}
-		.d2-1087676184 .fill-N4{fill:#585B70;}
-		.d2-1087676184 .fill-N5{fill:#45475A;}
-		.d2-1087676184 .fill-N6{fill:#313244;}
-		.d2-1087676184 .fill-N7{fill:#1E1E2E;}
-		.d2-1087676184 .fill-B1{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B2{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B3{fill:#6C7086;}
-		.d2-1087676184 .fill-B4{fill:#585B70;}
-		.d2-1087676184 .fill-B5{fill:#45475A;}
-		.d2-1087676184 .fill-B6{fill:#313244;}
-		.d2-1087676184 .fill-AA2{fill:#f38BA8;}
-		.d2-1087676184 .fill-AA4{fill:#45475A;}
-		.d2-1087676184 .fill-AA5{fill:#313244;}
-		.d2-1087676184 .fill-AB4{fill:#45475A;}
-		.d2-1087676184 .fill-AB5{fill:#313244;}
-		.d2-1087676184 .stroke-N1{stroke:#CDD6F4;}
-		.d2-1087676184 .stroke-N2{stroke:#BAC2DE;}
-		.d2-1087676184 .stroke-N3{stroke:#A6ADC8;}
-		.d2-1087676184 .stroke-N4{stroke:#585B70;}
-		.d2-1087676184 .stroke-N5{stroke:#45475A;}
-		.d2-1087676184 .stroke-N6{stroke:#313244;}
-		.d2-1087676184 .stroke-N7{stroke:#1E1E2E;}
-		.d2-1087676184 .stroke-B1{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B2{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B3{stroke:#6C7086;}
-		.d2-1087676184 .stroke-B4{stroke:#585B70;}
-		.d2-1087676184 .stroke-B5{stroke:#45475A;}
-		.d2-1087676184 .stroke-B6{stroke:#313244;}
-		.d2-1087676184 .stroke-AA2{stroke:#f38BA8;}
-		.d2-1087676184 .stroke-AA4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AA5{stroke:#313244;}
-		.d2-1087676184 .stroke-AB4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AB5{stroke:#313244;}
-		.d2-1087676184 .background-color-N1{background-color:#CDD6F4;}
-		.d2-1087676184 .background-color-N2{background-color:#BAC2DE;}
-		.d2-1087676184 .background-color-N3{background-color:#A6ADC8;}
-		.d2-1087676184 .background-color-N4{background-color:#585B70;}
-		.d2-1087676184 .background-color-N5{background-color:#45475A;}
-		.d2-1087676184 .background-color-N6{background-color:#313244;}
-		.d2-1087676184 .background-color-N7{background-color:#1E1E2E;}
-		.d2-1087676184 .background-color-B1{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B2{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B3{background-color:#6C7086;}
-		.d2-1087676184 .background-color-B4{background-color:#585B70;}
-		.d2-1087676184 .background-color-B5{background-color:#45475A;}
-		.d2-1087676184 .background-color-B6{background-color:#313244;}
-		.d2-1087676184 .background-color-AA2{background-color:#f38BA8;}
-		.d2-1087676184 .background-color-AA4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AA5{background-color:#313244;}
-		.d2-1087676184 .background-color-AB4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AB5{background-color:#313244;}
-		.d2-1087676184 .color-N1{color:#CDD6F4;}
-		.d2-1087676184 .color-N2{color:#BAC2DE;}
-		.d2-1087676184 .color-N3{color:#A6ADC8;}
-		.d2-1087676184 .color-N4{color:#585B70;}
-		.d2-1087676184 .color-N5{color:#45475A;}
-		.d2-1087676184 .color-N6{color:#313244;}
-		.d2-1087676184 .color-N7{color:#1E1E2E;}
-		.d2-1087676184 .color-B1{color:#CBA6f7;}
-		.d2-1087676184 .color-B2{color:#CBA6f7;}
-		.d2-1087676184 .color-B3{color:#6C7086;}
-		.d2-1087676184 .color-B4{color:#585B70;}
-		.d2-1087676184 .color-B5{color:#45475A;}
-		.d2-1087676184 .color-B6{color:#313244;}
-		.d2-1087676184 .color-AA2{color:#f38BA8;}
-		.d2-1087676184 .color-AA4{color:#45475A;}
-		.d2-1087676184 .color-AA5{color:#313244;}
-		.d2-1087676184 .color-AB4{color:#45475A;}
-		.d2-1087676184 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}}]]></style><g class="dmF1bHQ= tool"><g class="shape" ><rect x="1066.000000" y="57.000000" width="292.000000" height="140.000000" rx="8.000000" fill="#1f6f5c" class=" stroke-B1" style="stroke-width:2;" /></g><text x="1212.000000" y="77.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:15px"><tspan x="1212.000000" dy="0.000000">HashiCorp Vault</tspan><tspan x="1212.000000" dy="17.000000">vault.factus.dk</tspan></text></g><g class="bG9hZGVy tool"><g class="shape" ><rect x="874.000000" y="368.000000" width="289.000000" height="152.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1018.500000" y="388.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">scripts/homelab-env.sh</text></g><g class="dG9mdQ== tool"><g class="shape" ><rect x="164.000000" y="691.000000" width="1138.000000" height="265.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="733.000000" y="711.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">OpenTofu — existence</text></g><g class="YW5zaWJsZQ== tool"><g class="shape" ><rect x="668.000000" y="1342.000000" width="776.000000" height="197.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1056.000000" y="1362.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Ansible — configuration</text></g><g class="Zmx1eA== tool"><g class="shape" ><rect x="12.000000" y="1347.000000" width="541.000000" height="173.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="282.500000" y="1367.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Flux — the cluster</text></g><g class="bmFzcmVwbw== tool"><g class="shape" ><rect x="1378.000000" y="12.000000" width="536.000000" height="185.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1646.000000" y="32.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">FactusConsulting/nas</text></g><g class="c2VhbQ== warn"><g class="shape" ><rect x="1023.000000" y="1091.000000" width="325.000000" height="121.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1185.500000" y="1125.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1185.500000" dy="0.000000">THE SEAM: cloud-init is boot-time only.</tspan><tspan x="1185.500000" dy="12.666667"> </tspan><tspan x="1185.500000" dy="12.666667">user_data is ForceNew and carries ignore_changes,</tspan><tspan x="1185.500000" dy="12.666667">so editing a template does NOT touch a running host.</tspan><tspan x="1185.500000" dy="12.666667">It only matters at rebuild. Change a live machine</tspan><tspan x="1185.500000" dy="12.666667">through Ansible — always.</tspan></text></g><g class="bm93aGVyZQ== warn"><g class="shape" ><rect x="1183.000000" y="368.000000" width="334.000000" height="133.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1350.000000" y="402.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1350.000000" dy="0.000000">Where secrets must NOT go — all three hit in one day:</tspan><tspan x="1350.000000" dy="12.571429"> </tspan><tspan x="1350.000000" dy="12.571429">· a saved `tofu plan -out` file — a zip holding state</tspan><tspan x="1350.000000" dy="12.571429">  and every variable in cleartext (PR #640)</tspan><tspan x="1350.000000" dy="12.571429">· container Config.Env — readable via docker inspect</tspan><tspan x="1350.000000" dy="12.571429">· a GitHub secret — rotates independently of Vault,</tspan><tspan x="1350.000000" dy="12.571429">  so the nightly eventually reports a stale token as drift</tspan></text></g><g class="dmF1bHQubm90ZQ=="><g class="shape" ></g><text x="1212.000000" y="119.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:12px"><tspan x="1212.000000" dy="0.000000">The only home for a secret.</tspan><tspan x="1212.000000" dy="13.333333">Everything below reads from here;</tspan><tspan x="1212.000000" dy="13.333333">nothing writes a secret anywhere else.</tspan></text></g><g class="bG9hZGVyLm5vdGU="><g class="shape" ></g><text x="1018.500000" y="430.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1018.500000" dy="0.000000">Vault first, 1Password as break-glass.</tspan><tspan x="1018.500000" dy="13.000000">Exports TF_VAR_* for one command.</tspan><tspan x="1018.500000" dy="13.000000">New credentials are `optional` — a</tspan><tspan x="1018.500000" dy="13.000000">required one breaks unrelated stacks.</tspan></text></g><g class="dG9mdS5h thing"><g class="shape" ><rect x="214.000000" y="741.000000" width="192.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="310.000000" y="775.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="310.000000" dy="0.000000">tofu/proxmox-k8scluster,</tspan><tspan x="310.000000" dy="13.333333">ai-model-host, openclaw, …</tspan><tspan x="310.000000" dy="13.333333">VMs on the hypervisors</tspan></text></g><g class="dG9mdS5i thing"><g class="shape" ><rect x="426.000000" y="747.000000" width="214.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="533.000000" y="781.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="533.000000" dy="0.000000">tofu/cloudflare</tspan><tspan x="533.000000" dy="14.000000">the DNS zones and their records</tspan></text></g><g class="dG9mdS5j thing"><g class="shape" ><rect x="660.000000" y="753.000000" width="191.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="755.500000" y="787.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="755.500000" dy="0.000000">tofu/netbird</tspan><tspan x="755.500000" dy="14.000000">groups, policies, setup keys</tspan></text></g><g class="dG9mdS5k thing"><g class="shape" ><rect x="871.000000" y="753.000000" width="150.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="946.000000" y="787.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="946.000000" dy="0.000000">tofu/hetzner-watch</tspan><tspan x="946.000000" dy="14.000000">watch1, its firewall</tspan></text></g><g class="dG9mdS5ub3Rl"><g class="shape" ></g><text x="1146.500000" y="781.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1146.500000" dy="0.000000">Creates and destroys. Does NOT configure</tspan><tspan x="1146.500000" dy="14.000000">a running host — see the seam below.</tspan></text></g><g class="YW5zaWJsZS5iYXNl thing"><g class="shape" ><rect x="718.000000" y="1392.000000" width="232.000000" height="97.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="834.000000" y="1426.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="834.000000" dy="0.000000">roles/baseline</tspan><tspan x="834.000000" dy="13.000000">what every host gets:</tspan><tspan x="834.000000" dy="13.000000">upgrades, logs, metrics, mgmt key,</tspan><tspan x="834.000000" dy="13.000000">watchdog, NetBird agent</tspan></text></g><g class="YW5zaWJsZS5hcHA= thing"><g class="shape" ><rect x="970.000000" y="1398.000000" width="214.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1077.000000" y="1432.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1077.000000" dy="0.000000">playbooks/*</tspan><tspan x="1077.000000" dy="13.333333">llm, openclaw, pihole,</tspan><tspan x="1077.000000" dy="13.333333">proxmox, netbird, maintenance</tspan></text></g><g class="YW5zaWJsZS5pbnY= thing"><g class="shape" ><rect x="1204.000000" y="1404.000000" width="190.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1299.000000" y="1438.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1299.000000" dy="0.000000">inventory/</tspan><tspan x="1299.000000" dy="14.000000">groups decide what applies</tspan></text></g><g class="Zmx1eC5h thing"><g class="shape" ><rect x="62.000000" y="1397.000000" width="150.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="137.000000" y="1431.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="137.000000" dy="0.000000">flux-home repo</tspan><tspan x="137.000000" dy="14.000000">reconciles homek8s</tspan></text></g><g class="Zmx1eC5i thing"><g class="shape" ><rect x="232.000000" y="1397.000000" width="136.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="300.000000" y="1431.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="300.000000" dy="0.000000">netbird-operator</tspan><tspan x="300.000000" dy="14.000000">+ ClusterProxy</tspan></text></g><g class="Zmx1eC5ub3Rl"><g class="shape" ></g><text x="445.500000" y="1431.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="445.500000" dy="0.000000">Git is the desired state.</tspan><tspan x="445.500000" dy="14.000000">kubectl apply is drift.</tspan></text></g><g class="bmFzcmVwby5h thing"><g class="shape" ><rect x="1428.000000" y="62.000000" width="221.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1538.500000" y="96.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1538.500000" dy="0.000000">docker compose on the Synology</tspan><tspan x="1538.500000" dy="13.333333">root stack + seaweedfs +</tspan><tspan x="1538.500000" dy="13.333333">netbird + ghost</tspan></text></g><g class="bmFzcmVwby5ub3Rl"><g class="shape" ></g><text x="1766.500000" y="96.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1766.500000" dy="0.000000">Its own repo because DSM has no apt</tspan><tspan x="1766.500000" dy="13.333333">and ships Python 3.8 — below Ansible&#39;s</tspan><tspan x="1766.500000" dy="13.333333">floor, so no module runs there at all.</tspan></text></g><g class="KHZhdWx0IC0mZ3Q7IGxvYWRlcilbMF0="><marker id="mk-d2-1087676184-3488378134" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B1" stroke-width="2" /> </marker><path d="M 1163.333008 199.000000 L 1163.333008 227.000000 S 1163.333008 237.000000 1153.333008 237.000000 L 1029.000000 237.000000 S 1019.000000 237.000000 1019.000000 247.000000 L 1019.000000 364.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="1046.000000" y="243.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">read at run time</text></g><g class="KGxvYWRlciAtJmd0OyB0b2Z1KVswXQ=="><path d="M 970.833008 522.000000 L 970.833008 687.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="970.500000" y="611.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">TF_VAR_*</text></g><g class="KGxvYWRlciAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 1067.166016 522.000000 L 1067.166016 550.000000 S 1067.166016 560.000000 1077.166016 560.000000 L 1400.000000 560.000000 S 1410.000000 560.000000 1410.000000 570.000000 L 1410.000000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="1410.000000" y="765.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">vault lookup in group_vars</text></g><g class="KHRvZnUuYSAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 310.000000 828.000000 L 310.000000 991.000000 S 310.000000 1001.000000 320.000000 1001.000000 L 539.416016 1001.000000 S 549.416016 1001.000000 549.416016 1011.000000 L 549.416016 1292.000000 S 549.416016 1302.000000 559.416016 1302.000000 L 787.500000 1302.000000 S 797.500000 1302.000000 797.500000 1312.000000 L 797.500000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="549.500000" y="1086.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px"><tspan x="549.500000" dy="0.000000">host exists →</tspan><tspan x="549.500000" dy="18.500000">Ansible configures it</tspan></text></g><g class="KHRvZnUuZCAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 946.000000 828.000000 L 946.000000 1041.000000 S 946.000000 1051.000000 956.000000 1051.000000 L 972.500000 1051.000000 S 982.500000 1051.000000 982.500000 1061.000000 L 982.500000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /></g><g class="KHRvZnUuYyAtJmd0OyBhbnNpYmxlKVswXQ=="><marker id="mk-d2-1087676184-2177206569" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B2" stroke-width="2" /> </marker><path d="M 787.333008 828.000000 L 787.333008 1242.000000 S 787.333008 1252.000000 797.333008 1252.000000 L 916.833008 1252.000000 S 926.833008 1252.000000 926.833008 1262.000000 L 926.833008 1338.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /><text x="787.000000" y="1159.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">setup key via Vault</text></g><g class="KHRvZnUuYyAtJmd0OyBmbHV4LmIpWzBd"><path d="M 723.666016 828.000000 L 723.666016 856.000000 S 723.666016 866.000000 713.666016 866.000000 L 310.000000 866.000000 S 300.000000 866.000000 300.000000 876.000000 L 300.000000 1393.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /><text x="300.500000" y="905.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">operator PAT via Vault</text></g><g class="KHRvZnUgLSZndDsgc2VhbSlbMF0="><path d="M 1186.000000 958.000000 L 1186.000000 1087.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /></g><g class="KHNlYW0gLSZndDsgYW5zaWJsZSlbMF0="><path d="M 1185.500000 1214.000000 L 1185.500000 1338.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /></g><g class="KHZhdWx0IC0mZ3Q7IG5vd2hlcmUpWzBd"><marker id="mk-d2-1087676184-2765316440" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" fill="#8a6410" class="connection" stroke-width="2" /> </marker><path d="M 1260.666016 199.000000 L 1260.666016 364.000000" stroke="#8a6410" fill="none" class="connection" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1087676184-2765316440)" mask="url(#d2-1087676184)" /><text x="1261.000000" y="288.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">never</text></g><mask id="d2-1087676184" maskUnits="userSpaceOnUse" x="-89" y="-89" width="2104" height="1729">
-<rect x="-89" y="-89" width="2104" height="1729" fill="white"></rect>
-<rect x="991.000000" y="227.000000" width="110" height="21" fill="black"></rect>
-<rect x="937.000000" y="595.000000" width="67" height="21" fill="black"></rect>
-<rect x="1320.000000" y="749.000000" width="180" height="21" fill="black"></rect>
-<rect x="481.000000" y="1070.000000" width="137" height="37" fill="black"></rect>
-<rect x="723.000000" y="1143.000000" width="128" height="21" fill="black"></rect>
-<rect x="225.000000" y="889.000000" width="151" height="21" fill="black"></rect>
-<rect x="1240.000000" y="272.000000" width="42" height="21" fill="black"></rect>
+		.d2-1068898145 .fill-N1{fill:#CDD6F4;}
+		.d2-1068898145 .fill-N2{fill:#BAC2DE;}
+		.d2-1068898145 .fill-N3{fill:#A6ADC8;}
+		.d2-1068898145 .fill-N4{fill:#585B70;}
+		.d2-1068898145 .fill-N5{fill:#45475A;}
+		.d2-1068898145 .fill-N6{fill:#313244;}
+		.d2-1068898145 .fill-N7{fill:#1E1E2E;}
+		.d2-1068898145 .fill-B1{fill:#CBA6f7;}
+		.d2-1068898145 .fill-B2{fill:#CBA6f7;}
+		.d2-1068898145 .fill-B3{fill:#6C7086;}
+		.d2-1068898145 .fill-B4{fill:#585B70;}
+		.d2-1068898145 .fill-B5{fill:#45475A;}
+		.d2-1068898145 .fill-B6{fill:#313244;}
+		.d2-1068898145 .fill-AA2{fill:#f38BA8;}
+		.d2-1068898145 .fill-AA4{fill:#45475A;}
+		.d2-1068898145 .fill-AA5{fill:#313244;}
+		.d2-1068898145 .fill-AB4{fill:#45475A;}
+		.d2-1068898145 .fill-AB5{fill:#313244;}
+		.d2-1068898145 .stroke-N1{stroke:#CDD6F4;}
+		.d2-1068898145 .stroke-N2{stroke:#BAC2DE;}
+		.d2-1068898145 .stroke-N3{stroke:#A6ADC8;}
+		.d2-1068898145 .stroke-N4{stroke:#585B70;}
+		.d2-1068898145 .stroke-N5{stroke:#45475A;}
+		.d2-1068898145 .stroke-N6{stroke:#313244;}
+		.d2-1068898145 .stroke-N7{stroke:#1E1E2E;}
+		.d2-1068898145 .stroke-B1{stroke:#CBA6f7;}
+		.d2-1068898145 .stroke-B2{stroke:#CBA6f7;}
+		.d2-1068898145 .stroke-B3{stroke:#6C7086;}
+		.d2-1068898145 .stroke-B4{stroke:#585B70;}
+		.d2-1068898145 .stroke-B5{stroke:#45475A;}
+		.d2-1068898145 .stroke-B6{stroke:#313244;}
+		.d2-1068898145 .stroke-AA2{stroke:#f38BA8;}
+		.d2-1068898145 .stroke-AA4{stroke:#45475A;}
+		.d2-1068898145 .stroke-AA5{stroke:#313244;}
+		.d2-1068898145 .stroke-AB4{stroke:#45475A;}
+		.d2-1068898145 .stroke-AB5{stroke:#313244;}
+		.d2-1068898145 .background-color-N1{background-color:#CDD6F4;}
+		.d2-1068898145 .background-color-N2{background-color:#BAC2DE;}
+		.d2-1068898145 .background-color-N3{background-color:#A6ADC8;}
+		.d2-1068898145 .background-color-N4{background-color:#585B70;}
+		.d2-1068898145 .background-color-N5{background-color:#45475A;}
+		.d2-1068898145 .background-color-N6{background-color:#313244;}
+		.d2-1068898145 .background-color-N7{background-color:#1E1E2E;}
+		.d2-1068898145 .background-color-B1{background-color:#CBA6f7;}
+		.d2-1068898145 .background-color-B2{background-color:#CBA6f7;}
+		.d2-1068898145 .background-color-B3{background-color:#6C7086;}
+		.d2-1068898145 .background-color-B4{background-color:#585B70;}
+		.d2-1068898145 .background-color-B5{background-color:#45475A;}
+		.d2-1068898145 .background-color-B6{background-color:#313244;}
+		.d2-1068898145 .background-color-AA2{background-color:#f38BA8;}
+		.d2-1068898145 .background-color-AA4{background-color:#45475A;}
+		.d2-1068898145 .background-color-AA5{background-color:#313244;}
+		.d2-1068898145 .background-color-AB4{background-color:#45475A;}
+		.d2-1068898145 .background-color-AB5{background-color:#313244;}
+		.d2-1068898145 .color-N1{color:#CDD6F4;}
+		.d2-1068898145 .color-N2{color:#BAC2DE;}
+		.d2-1068898145 .color-N3{color:#A6ADC8;}
+		.d2-1068898145 .color-N4{color:#585B70;}
+		.d2-1068898145 .color-N5{color:#45475A;}
+		.d2-1068898145 .color-N6{color:#313244;}
+		.d2-1068898145 .color-N7{color:#1E1E2E;}
+		.d2-1068898145 .color-B1{color:#CBA6f7;}
+		.d2-1068898145 .color-B2{color:#CBA6f7;}
+		.d2-1068898145 .color-B3{color:#6C7086;}
+		.d2-1068898145 .color-B4{color:#585B70;}
+		.d2-1068898145 .color-B5{color:#45475A;}
+		.d2-1068898145 .color-B6{color:#313244;}
+		.d2-1068898145 .color-AA2{color:#f38BA8;}
+		.d2-1068898145 .color-AA4{color:#45475A;}
+		.d2-1068898145 .color-AA5{color:#313244;}
+		.d2-1068898145 .color-AB4{color:#45475A;}
+		.d2-1068898145 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-1068898145);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-1068898145);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-1068898145);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}@media screen and (prefers-color-scheme:dark){
+		.d2-1068898145 .fill-N1{fill:#CDD6F4;}
+		.d2-1068898145 .fill-N2{fill:#BAC2DE;}
+		.d2-1068898145 .fill-N3{fill:#A6ADC8;}
+		.d2-1068898145 .fill-N4{fill:#585B70;}
+		.d2-1068898145 .fill-N5{fill:#45475A;}
+		.d2-1068898145 .fill-N6{fill:#313244;}
+		.d2-1068898145 .fill-N7{fill:#1E1E2E;}
+		.d2-1068898145 .fill-B1{fill:#CBA6f7;}
+		.d2-1068898145 .fill-B2{fill:#CBA6f7;}
+		.d2-1068898145 .fill-B3{fill:#6C7086;}
+		.d2-1068898145 .fill-B4{fill:#585B70;}
+		.d2-1068898145 .fill-B5{fill:#45475A;}
+		.d2-1068898145 .fill-B6{fill:#313244;}
+		.d2-1068898145 .fill-AA2{fill:#f38BA8;}
+		.d2-1068898145 .fill-AA4{fill:#45475A;}
+		.d2-1068898145 .fill-AA5{fill:#313244;}
+		.d2-1068898145 .fill-AB4{fill:#45475A;}
+		.d2-1068898145 .fill-AB5{fill:#313244;}
+		.d2-1068898145 .stroke-N1{stroke:#CDD6F4;}
+		.d2-1068898145 .stroke-N2{stroke:#BAC2DE;}
+		.d2-1068898145 .stroke-N3{stroke:#A6ADC8;}
+		.d2-1068898145 .stroke-N4{stroke:#585B70;}
+		.d2-1068898145 .stroke-N5{stroke:#45475A;}
+		.d2-1068898145 .stroke-N6{stroke:#313244;}
+		.d2-1068898145 .stroke-N7{stroke:#1E1E2E;}
+		.d2-1068898145 .stroke-B1{stroke:#CBA6f7;}
+		.d2-1068898145 .stroke-B2{stroke:#CBA6f7;}
+		.d2-1068898145 .stroke-B3{stroke:#6C7086;}
+		.d2-1068898145 .stroke-B4{stroke:#585B70;}
+		.d2-1068898145 .stroke-B5{stroke:#45475A;}
+		.d2-1068898145 .stroke-B6{stroke:#313244;}
+		.d2-1068898145 .stroke-AA2{stroke:#f38BA8;}
+		.d2-1068898145 .stroke-AA4{stroke:#45475A;}
+		.d2-1068898145 .stroke-AA5{stroke:#313244;}
+		.d2-1068898145 .stroke-AB4{stroke:#45475A;}
+		.d2-1068898145 .stroke-AB5{stroke:#313244;}
+		.d2-1068898145 .background-color-N1{background-color:#CDD6F4;}
+		.d2-1068898145 .background-color-N2{background-color:#BAC2DE;}
+		.d2-1068898145 .background-color-N3{background-color:#A6ADC8;}
+		.d2-1068898145 .background-color-N4{background-color:#585B70;}
+		.d2-1068898145 .background-color-N5{background-color:#45475A;}
+		.d2-1068898145 .background-color-N6{background-color:#313244;}
+		.d2-1068898145 .background-color-N7{background-color:#1E1E2E;}
+		.d2-1068898145 .background-color-B1{background-color:#CBA6f7;}
+		.d2-1068898145 .background-color-B2{background-color:#CBA6f7;}
+		.d2-1068898145 .background-color-B3{background-color:#6C7086;}
+		.d2-1068898145 .background-color-B4{background-color:#585B70;}
+		.d2-1068898145 .background-color-B5{background-color:#45475A;}
+		.d2-1068898145 .background-color-B6{background-color:#313244;}
+		.d2-1068898145 .background-color-AA2{background-color:#f38BA8;}
+		.d2-1068898145 .background-color-AA4{background-color:#45475A;}
+		.d2-1068898145 .background-color-AA5{background-color:#313244;}
+		.d2-1068898145 .background-color-AB4{background-color:#45475A;}
+		.d2-1068898145 .background-color-AB5{background-color:#313244;}
+		.d2-1068898145 .color-N1{color:#CDD6F4;}
+		.d2-1068898145 .color-N2{color:#BAC2DE;}
+		.d2-1068898145 .color-N3{color:#A6ADC8;}
+		.d2-1068898145 .color-N4{color:#585B70;}
+		.d2-1068898145 .color-N5{color:#45475A;}
+		.d2-1068898145 .color-N6{color:#313244;}
+		.d2-1068898145 .color-N7{color:#1E1E2E;}
+		.d2-1068898145 .color-B1{color:#CBA6f7;}
+		.d2-1068898145 .color-B2{color:#CBA6f7;}
+		.d2-1068898145 .color-B3{color:#6C7086;}
+		.d2-1068898145 .color-B4{color:#585B70;}
+		.d2-1068898145 .color-B5{color:#45475A;}
+		.d2-1068898145 .color-B6{color:#313244;}
+		.d2-1068898145 .color-AA2{color:#f38BA8;}
+		.d2-1068898145 .color-AA4{color:#45475A;}
+		.d2-1068898145 .color-AA5{color:#313244;}
+		.d2-1068898145 .color-AB4{color:#45475A;}
+		.d2-1068898145 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-1068898145);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-1068898145);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-1068898145);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-1068898145);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-1068898145);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}}]]></style><g class="dmF1bHQ= tool"><g class="shape" ><rect x="1063.000000" y="57.000000" width="292.000000" height="140.000000" rx="8.000000" fill="#1f6f5c" class=" stroke-B1" style="stroke-width:2;" /></g><text x="1209.000000" y="77.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:15px"><tspan x="1209.000000" dy="0.000000">HashiCorp Vault</tspan><tspan x="1209.000000" dy="17.000000">vault.factus.dk</tspan></text></g><g class="bG9hZGVy tool"><g class="shape" ><rect x="872.000000" y="368.000000" width="289.000000" height="152.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1016.500000" y="388.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">scripts/homelab-env.sh</text></g><g class="dG9mdQ== tool"><g class="shape" ><rect x="164.000000" y="691.000000" width="1042.000000" height="265.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="685.000000" y="711.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">OpenTofu — existence</text></g><g class="YW5zaWJsZQ== tool"><g class="shape" ><rect x="620.000000" y="1292.000000" width="776.000000" height="197.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1008.000000" y="1312.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Ansible — configuration</text></g><g class="Zmx1eA== tool"><g class="shape" ><rect x="12.000000" y="1297.000000" width="541.000000" height="173.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="282.500000" y="1317.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Flux — the cluster</text></g><g class="bmFzcmVwbw== tool"><g class="shape" ><rect x="1375.000000" y="12.000000" width="536.000000" height="185.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1643.000000" y="32.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">FactusConsulting/nas</text></g><g class="c2VhbQ== warn"><g class="shape" ><rect x="975.000000" y="1091.000000" width="325.000000" height="121.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1137.500000" y="1125.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1137.500000" dy="0.000000">THE SEAM: cloud-init is boot-time only.</tspan><tspan x="1137.500000" dy="12.666667"> </tspan><tspan x="1137.500000" dy="12.666667">user_data is ForceNew and carries ignore_changes,</tspan><tspan x="1137.500000" dy="12.666667">so editing a template does NOT touch a running host.</tspan><tspan x="1137.500000" dy="12.666667">It only matters at rebuild. Change a live machine</tspan><tspan x="1137.500000" dy="12.666667">through Ansible — always.</tspan></text></g><g class="bm93aGVyZQ== warn"><g class="shape" ><rect x="1181.000000" y="368.000000" width="334.000000" height="133.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1348.000000" y="402.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1348.000000" dy="0.000000">Where secrets must NOT go — all three hit in one day:</tspan><tspan x="1348.000000" dy="12.571429"> </tspan><tspan x="1348.000000" dy="12.571429">· a saved `tofu plan -out` file — a zip holding state</tspan><tspan x="1348.000000" dy="12.571429">  and every variable in cleartext (PR #640)</tspan><tspan x="1348.000000" dy="12.571429">· container Config.Env — readable via docker inspect</tspan><tspan x="1348.000000" dy="12.571429">· a GitHub secret — rotates independently of Vault,</tspan><tspan x="1348.000000" dy="12.571429">  so the nightly eventually reports a stale token as drift</tspan></text></g><g class="dmF1bHQubm90ZQ=="><g class="shape" ></g><text x="1209.000000" y="119.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:12px"><tspan x="1209.000000" dy="0.000000">The only home for a secret.</tspan><tspan x="1209.000000" dy="13.333333">Everything below reads from here;</tspan><tspan x="1209.000000" dy="13.333333">nothing writes a secret anywhere else.</tspan></text></g><g class="bG9hZGVyLm5vdGU="><g class="shape" ></g><text x="1016.500000" y="430.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1016.500000" dy="0.000000">Vault first, 1Password as break-glass.</tspan><tspan x="1016.500000" dy="13.000000">Exports TF_VAR_* for one command.</tspan><tspan x="1016.500000" dy="13.000000">New credentials are `optional` — a</tspan><tspan x="1016.500000" dy="13.000000">required one breaks unrelated stacks.</tspan></text></g><g class="dG9mdS5h thing"><g class="shape" ><rect x="214.000000" y="741.000000" width="192.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="310.000000" y="775.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="310.000000" dy="0.000000">tofu/proxmox-k8scluster,</tspan><tspan x="310.000000" dy="13.333333">ai-model-host, openclaw, …</tspan><tspan x="310.000000" dy="13.333333">VMs on the hypervisors</tspan></text></g><g class="dG9mdS5i thing"><g class="shape" ><rect x="426.000000" y="747.000000" width="214.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="533.000000" y="781.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="533.000000" dy="0.000000">tofu/cloudflare</tspan><tspan x="533.000000" dy="14.000000">the DNS zones and their records</tspan></text></g><g class="dG9mdS5j thing"><g class="shape" ><rect x="660.000000" y="753.000000" width="191.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="755.500000" y="787.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="755.500000" dy="0.000000">tofu/netbird</tspan><tspan x="755.500000" dy="14.000000">groups, policies, setup keys</tspan></text></g><g class="dG9mdS5ub3Rl"><g class="shape" ></g><text x="976.500000" y="781.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="976.500000" dy="0.000000">Creates and destroys. Does NOT configure</tspan><tspan x="976.500000" dy="14.000000">a running host — see the seam below.</tspan></text></g><g class="YW5zaWJsZS5iYXNl thing"><g class="shape" ><rect x="670.000000" y="1342.000000" width="232.000000" height="97.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="786.000000" y="1376.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="786.000000" dy="0.000000">roles/baseline</tspan><tspan x="786.000000" dy="13.000000">what every host gets:</tspan><tspan x="786.000000" dy="13.000000">upgrades, logs, metrics, mgmt key,</tspan><tspan x="786.000000" dy="13.000000">watchdog, NetBird agent</tspan></text></g><g class="YW5zaWJsZS5hcHA= thing"><g class="shape" ><rect x="922.000000" y="1348.000000" width="214.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1029.000000" y="1382.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1029.000000" dy="0.000000">playbooks/*</tspan><tspan x="1029.000000" dy="13.333333">llm, openclaw, pihole,</tspan><tspan x="1029.000000" dy="13.333333">proxmox, netbird, maintenance</tspan></text></g><g class="YW5zaWJsZS5pbnY= thing"><g class="shape" ><rect x="1156.000000" y="1354.000000" width="190.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1251.000000" y="1388.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1251.000000" dy="0.000000">inventory/</tspan><tspan x="1251.000000" dy="14.000000">groups decide what applies</tspan></text></g><g class="Zmx1eC5h thing"><g class="shape" ><rect x="62.000000" y="1347.000000" width="150.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="137.000000" y="1381.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="137.000000" dy="0.000000">flux-home repo</tspan><tspan x="137.000000" dy="14.000000">reconciles homek8s</tspan></text></g><g class="Zmx1eC5i thing"><g class="shape" ><rect x="232.000000" y="1347.000000" width="136.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="300.000000" y="1381.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="300.000000" dy="0.000000">netbird-operator</tspan><tspan x="300.000000" dy="14.000000">+ ClusterProxy</tspan></text></g><g class="Zmx1eC5ub3Rl"><g class="shape" ></g><text x="445.500000" y="1381.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="445.500000" dy="0.000000">Git is the desired state.</tspan><tspan x="445.500000" dy="14.000000">kubectl apply is drift.</tspan></text></g><g class="bmFzcmVwby5h thing"><g class="shape" ><rect x="1425.000000" y="62.000000" width="221.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1535.500000" y="96.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1535.500000" dy="0.000000">docker compose on the Synology</tspan><tspan x="1535.500000" dy="13.333333">root stack + seaweedfs +</tspan><tspan x="1535.500000" dy="13.333333">netbird + ghost</tspan></text></g><g class="bmFzcmVwby5ub3Rl"><g class="shape" ></g><text x="1763.500000" y="96.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1763.500000" dy="0.000000">Its own repo because DSM has no apt</tspan><tspan x="1763.500000" dy="13.333333">and ships Python 3.8 — below Ansible&#39;s</tspan><tspan x="1763.500000" dy="13.333333">floor, so no module runs there at all.</tspan></text></g><g class="dG9mdS5k"><g class="shape" ><rect x="1102.000000" y="760.000000" width="54.000000" height="66.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1129.000000" y="798.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:16px">d</text></g><g class="KHZhdWx0IC0mZ3Q7IGxvYWRlcilbMF0="><marker id="mk-d2-1068898145-3488378134" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B1" stroke-width="2" /> </marker><path d="M 1161.083008 199.000000 L 1161.083008 227.000000 S 1161.083008 237.000000 1151.083008 237.000000 L 1026.750000 237.000000 S 1016.750000 237.000000 1016.750000 247.000000 L 1016.750000 364.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1068898145-3488378134)" mask="url(#d2-1068898145)" /><text x="1043.000000" y="243.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">read at run time</text></g><g class="KGxvYWRlciAtJmd0OyB0b2Z1KVswXQ=="><path d="M 968.583008 522.000000 L 968.583008 687.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1068898145-3488378134)" mask="url(#d2-1068898145)" /><text x="968.500000" y="611.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">TF_VAR_*</text></g><g class="KGxvYWRlciAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 1064.916016 522.000000 L 1064.916016 550.000000 S 1064.916016 560.000000 1074.916016 560.000000 L 1331.250000 560.000000 S 1341.250000 560.000000 1341.250000 570.000000 L 1341.250000 1288.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1068898145-3488378134)" mask="url(#d2-1068898145)" /><text x="1341.000000" y="773.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">vault lookup in group_vars</text></g><g class="KHRvZnUuYSAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 310.000000 828.000000 L 310.000000 991.000000 S 310.000000 1001.000000 320.000000 1001.000000 L 739.500000 1001.000000 S 749.500000 1001.000000 749.500000 1011.000000 L 749.500000 1288.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1068898145-3488378134)" mask="url(#d2-1068898145)" /><text x="587.500000" y="999.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px"><tspan x="587.500000" dy="0.000000">host exists →</tspan><tspan x="587.500000" dy="18.500000">Ansible configures it</tspan></text></g><g class="KHRvZnUuZCAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 1129.000000 828.000000 L 1129.000000 991.000000 S 1129.000000 1001.000000 1119.000000 1001.000000 L 944.500000 1001.000000 S 934.500000 1001.000000 934.500000 1011.000000 L 934.500000 1288.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1068898145-3488378134)" mask="url(#d2-1068898145)" /></g><g class="KHRvZnUuYyAtJmd0OyBhbnNpYmxlKVswXQ=="><marker id="mk-d2-1068898145-2177206569" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B2" stroke-width="2" /> </marker><path d="M 787.333008 828.000000 L 787.333008 1288.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-1068898145-2177206569)" mask="url(#d2-1068898145)" /><text x="787.000000" y="1065.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">setup key via Vault</text></g><g class="KHRvZnUuYyAtJmd0OyBmbHV4LmIpWzBd"><path d="M 723.666016 828.000000 L 723.666016 856.000000 S 723.666016 866.000000 713.666016 866.000000 L 310.000000 866.000000 S 300.000000 866.000000 300.000000 876.000000 L 300.000000 1343.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-1068898145-2177206569)" mask="url(#d2-1068898145)" /><text x="300.500000" y="880.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">operator PAT via Vault</text></g><g class="KHRvZnUgLSZndDsgc2VhbSlbMF0="><path d="M 1139.000000 958.000000 L 1139.000000 1087.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1068898145-2177206569)" mask="url(#d2-1068898145)" /></g><g class="KHNlYW0gLSZndDsgYW5zaWJsZSlbMF0="><path d="M 1137.500000 1214.000000 L 1137.500000 1288.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1068898145-2177206569)" mask="url(#d2-1068898145)" /></g><g class="KHZhdWx0IC0mZ3Q7IG5vd2hlcmUpWzBd"><marker id="mk-d2-1068898145-2765316440" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" fill="#8a6410" class="connection" stroke-width="2" /> </marker><path d="M 1258.416016 199.000000 L 1258.416016 364.000000" stroke="#8a6410" fill="none" class="connection" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1068898145-2765316440)" mask="url(#d2-1068898145)" /><text x="1258.000000" y="288.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">never</text></g><mask id="d2-1068898145" maskUnits="userSpaceOnUse" x="-89" y="-89" width="2101" height="1679">
+<rect x="-89" y="-89" width="2101" height="1679" fill="white"></rect>
+<rect x="988.000000" y="227.000000" width="110" height="21" fill="black"></rect>
+<rect x="935.000000" y="595.000000" width="67" height="21" fill="black"></rect>
+<rect x="1251.000000" y="757.000000" width="180" height="21" fill="black"></rect>
+<rect x="519.000000" y="983.000000" width="137" height="37" fill="black"></rect>
+<rect x="723.000000" y="1049.000000" width="128" height="21" fill="black"></rect>
+<rect x="225.000000" y="864.000000" width="151" height="21" fill="black"></rect>
+<rect x="1237.000000" y="272.000000" width="42" height="21" fill="black"></rect>
 </mask></svg></svg>
diff --git a/docs/estate-overview.md b/docs/estate-overview.md
index 32a19017..48c8c7fb 100644
--- a/docs/estate-overview.md
+++ b/docs/estate-overview.md
@@ -128,36 +128,6 @@ One guest is provisioned but unmanaged: `eval-server` (VM 390 on pve4,
 it appears in no Ansible group, so it gets no baseline, no NetBird agent and no
 log shipping.
 
-## Outside the estate
-
-| Host | Address | Purpose |
-|---|---|---|
-| watch1 | `watch1.netbird.cloud` | External vantage point — Hetzner cx23, Falkenstein |
-
-The only host that is not here. Everything that watches the estate otherwise
-runs inside it, so the one condition it cannot report is the estate's total
-absence — which happened on 2026-07-21, when pve5 and pve6 fell together and
-nothing alerted because what would have alerted was on them.
-
-Deliberately in a different failure domain: different power, different network,
-different provider. Its Ansible group is `external_watch`, a child of `servers`
-and `netbird_agents` and deliberately **not** of `maintenance_targets` — the
-one host that must be up while the estate is down does not belong in a
-coordinated reboot rota.
-
-The inventory reaches it by its **NetBird name**, not its public IPv4, which is
-why running a play against it requires the operator's own machine to be a mesh
-peer. Public tcp/22 exists only for a bootstrap window — `tofu/hetzner-watch`
-closes it the moment `ssh_allowed_cidrs` returns to its empty default — so an
-inventory pointing at the address would lose the host on exactly the change
-that is supposed to be routine, and the name also survives a re-enrolment,
-which the overlay IP does not.
-
-On the mesh it is a peer in the NetBird group `external`, which grants it
-exactly two ways in: tcp/443 to the Gateway VIP (`192.168.2.53/32`) and
-tcp/6443 to the API VIP (`192.168.2.40/32`), both as `/32` network resources.
-It is provisioned by `tofu/hetzner-watch`.
-
 ## External dependencies
 
 | Service | Endpoint | Used for |
diff --git a/docs/netbird/flows.md b/docs/netbird/flows.md
index 3dab6329..12196169 100644
--- a/docs/netbird/flows.md
+++ b/docs/netbird/flows.md
@@ -59,10 +59,12 @@ the inventory has since changed its mind. Without that, changing a host from
 `pve-router` to `pve` would withdraw its IP forwarding while the control plane
 still routed through it — a black hole rather than a failover.
 
-**The trap on the left is not hypothetical.** `watch1` enrolled as `vms`
-because its class was set inline in `hosts.yaml`, and an inventory
-`group_vars/` file beats inventory-file group vars regardless of group depth.
-Fixing it meant deleting the peer.
+**The trap on the left is not hypothetical — it has been fallen into
+once already.** A host whose class was set inline under its group in
+`hosts.yaml` enrolled as `vms`, because an inventory `group_vars/` file beats
+inventory-file group vars regardless of group depth. Fixing it meant
+deleting the peer and starting over, and no class has been set inline since —
+which is what the whole section is here to keep true.
 
 ---
 
@@ -70,8 +72,7 @@ Fixing it meant deleting the peer.
 
 Deny-by-default: NetBird permits nothing between groups until a policy says
 otherwise. Every arrow below is one-way, and **accept rules are additive** —
-a narrower rule cannot revoke a broader one, only add to it. That is why
-`external` does not get `lan`.
+a narrower rule cannot revoke a broader one, only add to it.
 
 The D2 source is in [`topology.d2`](topology.d2); regenerate
 the SVG with:
@@ -82,21 +83,21 @@ d2 --theme 200 --dark-theme 200 docs/netbird/topology.d2 docs/netbird/topology.s
 
 ![NetBird overlay topology](topology.svg)
 
-**This is the design, and as of 2026-08-27 it is also the current state.** The
-account holds 26 peers: all 19 hosts the inventory declares a class for are
+**This is the design in `tofu/netbird`, and the state of the account wherever
+that stack is applied.** Every host the inventory declares a class for is
 enrolled and online in exactly the groups the table above assigns, plus nas1
 through its own Docker container, the 3 operator `kubeproxy` peers, and the
 admin devices. Both LAN routers are active — `home-lan` reports two routing
 peers.
 
-The counts come from `GET /api/peers` on the date above, not from the
-inventory. Re-take the measurement rather than trusting this line.
+Peer counts come from `GET /api/peers`, not from the inventory. Re-take that
+measurement rather than trusting a number written here.
 
 **Reading it.** Solid arrows are policies in `tofu/netbird/policies.tf`. The
-LAN segments and both VIPs are routed resources, reachable only because pve1
+LAN segments and the API VIP are routed resources, reachable only because pve1
 and pve2 advertise them — so every arrow crossing into the LAN column depends
 on `lan-routers` having at least one peer. It has two, so the routed column is
-reachable, and `watch1`'s two probes land.
+reachable.
 
 **The `lan` arrow starts at `roaming`, not at `admins`.** That is the one place
 where the source group is not the one you would guess, and the reason is that
@@ -108,10 +109,6 @@ So `roaming` holds the two devices that leave the house, and `LWA002` does not.
 
 **Which makes the port-scoped 6443 rule load-bearing.** It used to grant an
 admin nothing the `lan` grant had not; it is now the only mesh path an on-LAN
-admin device has to the API VIP. The `ingress` and `k8s-api` resources stay on
-`admins` deliberately — a `/32` that dead-ends while the routers are down is a
+admin device has to the API VIP. The `k8s-api` resource stays on `admins`
+deliberately — a `/32` that dead-ends while the routers are down is a
 much smaller wound than a `/24` that swallows the LAN.
-
-**The heartbeat is deliberately absent from this diagram.** It goes from the
-estate to `watch1` over the public internet, not over the mesh. A heartbeat
-carried by the thing it exists to survive proves nothing.
diff --git a/docs/netbird/implementation-plan.md b/docs/netbird/implementation-plan.md
index 811b5826..2f764294 100644
--- a/docs/netbird/implementation-plan.md
+++ b/docs/netbird/implementation-plan.md
@@ -129,10 +129,10 @@ resource "vault_kv_secret_v2" "setup_key_pve" {
 }
 ```
 
-Setup-key classes — eight, all reusable, no usage limit, 365-day expiry:
+Setup-key classes — seven, all reusable, no usage limit, 365-day expiry:
 `pve` → [`pve`], `pve-router` → [`pve`, `lan-routers`], `vms` → [`vms`],
 `ai` → [`vms`, `ai`], `nas` → [`nas`], `dns` → [`dns`],
-`external` → [`external`], `printers` → [`printers`].
+`printers` → [`printers`].
 
 ```hcl
 resource "netbird_network" "home_lan" { name = "home-lan" }
@@ -310,7 +310,7 @@ netbird_agent_setup_key: "{{ vault_netbird_setup_key }}"
 ```
 
 Class overrides, all in `inventory/group_vars/`: `proxmox_nodes` → `pve`,
-`ai_inference` → `ai`, `pihole` → `dns`, `external_watch` → `external`,
+`ai_inference` → `ai`, `pihole` → `dns`,
 `printers_3d` → `printers`. The router override rides **host_vars** —
 `inventory/host_vars/pve1.yaml` and `pve2.yaml` get
 `netbird_setup_key_class: pve-router` — because two sibling groups would merge
@@ -370,11 +370,8 @@ auto-opens the host-facts sync PR on flux-home; merge it.
 6. `--limit pve3` first (one hypervisor as canary), then `pve4,pve5,pve6,pve7`,
    then `pve1`, verify, then `pve2`.
 
-Two classes joined after that order was written and are covered by it only by
-implication: `printers_3d` (voron1, class `printers`) and `external_watch`
-(watch1, class `external`). Both are single hosts, and watch1 is reached over
-the mesh by name, so the operator's own machine has to be a peer before a play
-can run against it at all.
+One class joined after that order was written and is covered by it only by
+implication: `printers_3d` (voron1, class `printers`), a single host.
 
 Gate: every agent host shows in the dashboard with the right groups; from an
 admin device `ping 100.x` and `ssh` work to each; a server peer **cannot**
diff --git a/docs/netbird/mesh-access-control.md b/docs/netbird/mesh-access-control.md
index 6196e376..e03e2514 100644
--- a/docs/netbird/mesh-access-control.md
+++ b/docs/netbird/mesh-access-control.md
@@ -6,37 +6,39 @@ they apply in, and what each can and cannot do.
 
 ## A request, end to end
 
-`watch1` probing `grafana.lwa.dk` is the most instructive path in the estate:
-it is the only peer with a public IP and no LAN, it holds the narrowest grant,
-and it reaches a private address it has no route to of its own.
+An admin laptop away from home running `kubectl` against the API VIP is the
+most instructive path left in the estate: it is a login peer rather than a
+setup-key one, it crosses a port-scoped policy, a routed resource and a
+masquerading router — every layer of the mesh in one request, on the one
+address the estate guards most narrowly.
 
 ```mermaid
 sequenceDiagram
     autonumber
-    participant W as watch1<br/>group: external
+    participant A as lwax1, away from home<br/>group: admins, roaming
     participant M as NetBird<br/>control plane
     participant R as pve1 / pve2<br/>group: lan-routers
-    participant S as 192.168.2.53<br/>the Gateway VIP
+    participant S as 192.168.2.40<br/>the API VIP
 
-    Note over W,M: At enrolment, once and never again
-    W->>M: netbird up, setup key for class `external`
-    M-->>W: peer identity + the key's auto_groups
-    Note right of M: Groups are fixed HERE.<br/>Re-running changes nothing.
+    Note over A,M: At enrolment, once and never again
+    A->>M: netbird up, SSO login
+    M-->>A: peer identity + the user's auto_groups
+    Note right of M: Groups are fixed HERE.<br/>Server hosts get theirs from a setup<br/>key's auto_groups instead — either way,<br/>re-running changes nothing.
 
-    Note over W,R: Every session afterwards
-    W->>M: which peers and routes may I see?
-    M-->>W: policy: external → ingress tcp/443<br/>route: 192.168.2.53/32 via lan-routers
+    Note over A,R: Every session afterwards
+    A->>M: which peers and routes may I see?
+    M-->>A: policy: admins → k8s-api tcp/6443<br/>route: 192.168.2.40/32 via lan-routers
     Note right of M: A peer is never told about<br/>what it may not reach.
 
-    W->>R: WireGuard, encrypted, to the routing peer
+    A->>R: WireGuard, encrypted, to the routing peer
     Note over R: IP forwarding must be on here.<br/>A router that advertises a route<br/>it cannot forward is a black hole.
     R->>S: masqueraded — the LAN never sees 100.x
-    S-->>R: 200
-    R-->>W: 200
+    S-->>R: TLS handshake
+    R-->>A: the API server answers
 
-    Note over W,S: Refused earlier, not here
-    W--xR: tcp/22 to a hypervisor
-    Note right of W: No policy names it, so the peer<br/>is never given the route.<br/>Nothing on the LAN had to say no.
+    Note over A,S: Refused earlier, not here
+    A--xR: tcp/443 to the same VIP
+    Note right of A: The /32 route came WITH the<br/>policy, but the policy is port-<br/>scoped: only 6443 may cross it.<br/>The VIP never saw the attempt.
 ```
 
 ## The three points, and what each one cannot do
@@ -55,10 +57,12 @@ Deny-by-default: nothing is permitted until a rule says so. Every rule in
 cannot use the mesh to reach back at an admin laptop.
 
 The property that shapes every design decision here: **a narrower rule cannot
-revoke a broader one.** Granting `lan` to a group and then adding a
-port-scoped rule for one address inside it restricts nothing. That is why
-`external` is its own group rather than a member of `vms` — and why the two
-things it may probe are `/32` network resources rather than ports on `lan`.
+revoke a broader one.** Granting `lan` to a group and then adding a rule for
+one address inside it restricts nothing — the second grant adds, it cannot
+narrow. That is why the API VIP's policy grants only tcp/6443 from the start
+rather than granting `lan` and trying to take the rest back later: no later
+rule could reclaim tcp/443 to that /32 once a blanket grant had covered it,
+so the narrow grant has to be the only one made.
 
 **3 · Routes decide whether a path exists at all.**
 `lan` is not a group of peers; it is two `/24` segments advertised by whichever
@@ -95,8 +99,7 @@ host unenrolled. Allow a minute between the two.
 manual step in the dashboard, recorded in the implementation plan.
 
 **A group's name is not its purpose.** `vms`, `pve`, `ai`, `nas`, `dns` and
-`printers` are only ever policy *destinations*. `admins`, `roaming` and
-`external` are the only sources — and `external` is both, because the watcher
-is reached to be maintained as well as reaching in to probe. Adding a host to a
-destination group grants it nothing; adding it to a source group grants it
-everything that group can reach.
+`printers` are only ever policy *destinations*, and so are `lan`, `k8s-api`,
+`k8s-services`, `kubeproxy` and `openclaw-ai`. `admins` and `roaming` are the
+only sources. Adding a host to a destination group grants it nothing; adding
+it to a source group grants it everything that group can reach.
diff --git a/docs/netbird/overlay-design.md b/docs/netbird/overlay-design.md
index 690eb91b..ce921a45 100644
--- a/docs/netbird/overlay-design.md
+++ b/docs/netbird/overlay-design.md
@@ -81,8 +81,8 @@ door is NetBird's self-hosted mode, which accepts the same agents.
 
 Membership is not a list kept here; it is the `netbird_agents` group in
 `ansible/inventory/hosts.yaml`, composed of `proxmox_nodes`, `openclaw`,
-`openclaw_pentester`, `minecraft`, `ai_inference`, `pihole`, `external_watch`,
-`printers_3d` and `piagent` — nineteen hosts, spanning x86_64 Ubuntu, an
+`openclaw_pentester`, `minecraft`, `ai_inference`, `pihole`,
+`printers_3d` and `piagent` — eighteen hosts, spanning x86_64 Ubuntu, an
 aarch64 DGX box, two armhf Pi-holes and a Klipper printer controller.
 
 `nas1` is a peer too but is not in that group and does not go through the
@@ -311,7 +311,6 @@ provider whose upgrades deserve reading the changelog, not auto-merge.
 | nas1 | `nas` | `nas` |
 | pihole1, pihole2 | `dns` | `dns` |
 | voron1 | `printers` | `printers` |
-| watch1 | `external` | `external` |
 | Operator routing peers / ClusterProxy | operator-managed, joins `kubeproxy` | operator-created |
 | Lars's devices (login peers) | `admins` (user auto-group), and `roaming` for the two that leave the house | — (SSO login) |
 
@@ -322,7 +321,6 @@ Networks and resources:
 | `home-lan` | `lan-1` | `192.168.1.0/24` | `lan` |
 | `home-lan` | `lan-2` | `192.168.2.0/24` | `lan` |
 | `home-lan` | `k8s-api-vip` | `192.168.2.40/32` | `k8s-api` |
-| `home-lan` | `ingress-vip` | `192.168.2.53/32` | `ingress` |
 | `home-lan` | `openclaw1` | `192.168.2.160/32` | `openclaw-ai` |
 | `home-lan` | `ai-infer1` | `192.168.2.170/32` | `openclaw-ai` |
 | `home-lan` | `ai-infer2` | `192.168.2.171/32` | `openclaw-ai` |
@@ -334,13 +332,11 @@ policy is removed). One rule per policy:
 
 | Policy | Source → destination | Ports | Note |
 |---|---|---|---|
-| `admins-to-<class>` | `admins` → `pve`, `vms`, `ai`, `nas`, `dns`, `printers`, `k8s-services`, `external` | all | full admin reach to agent hosts and to the operator-exposed ClusterIPs |
+| `admins-to-<class>` | `admins` → `pve`, `vms`, `ai`, `nas`, `dns`, `printers`, `k8s-services` | all | full admin reach to agent hosts and to the operator-exposed ClusterIPs |
 | `roaming-to-lan` | `roaming` → `lan` | all | both LAN segments, for admin devices that are not sitting on them |
 | `admins-to-k8s-api` | `admins` → `k8s-api` | TCP 6443 | the only mesh path to the VIP for an on-LAN admin device |
 | `admins-to-kubeproxy` | `admins` → `kubeproxy` | TCP 443 | ClusterProxy reachability |
 | `admins-to-openclaw-ai` | `admins` → `openclaw-ai` | all | OpenClaw gateway and the three direct chat-model endpoints |
-| `external-to-ingress` | `external` → `ingress` | TCP 443 | watch1 probes the Gateway VIP |
-| `external-to-k8s-api` | `external` → `k8s-api` | TCP 6443 | watch1 probes the API VIP |
 
 ### `lan` hangs off `roaming`, not `admins` — because a grant is also a route
 
@@ -370,7 +366,7 @@ LAN over its own NIC. That also makes the port-scoped 6443 rule load-bearing
 rather than redundant: it used to grant an admin nothing `lan` had not already
 granted, and it is now the only mesh path an on-LAN device has to the VIP.
 
-The same reasoning applies to `k8s-api` and `ingress`, which are routed too.
+The same reasoning applies to `k8s-api`, which is routed too.
 They are left on `admins` deliberately: a `/32` that dead-ends while the
 routers are down is a far smaller wound than a `/24` that swallows the LAN.
 
diff --git a/docs/netbird/topology.d2 b/docs/netbird/topology.d2
index 51ea357f..5819575b 100644
--- a/docs/netbird/topology.d2
+++ b/docs/netbird/topology.d2
@@ -9,14 +9,14 @@
 # a group is a thing peers belong to, and the LAN is a thing reached through
 # a router. Mermaid subgraphs draw boxes; D2 nests them.
 #
-# This diagram shows the design, and as of 2026-08-27 also the current state:
-# all 19 hosts the inventory declares a class for are enrolled and online in
-# the groups drawn here, plus nas1 through its own Docker container, and both
-# LAN routers are active. A member that had not enrolled would be marked
-# "not joined yet"; none is.
+# This diagram shows the design in tofu/netbird, and the state of the account
+# wherever that stack is applied: all the hosts the inventory declares a class
+# for are enrolled and online in the groups drawn here, plus nas1 through its
+# own Docker container, and both LAN routers are active. A member that had
+# not enrolled would be marked "not joined yet"; none is.
 #
 # Membership comes from `GET /api/peers`, not from the inventory. Read it as a
-# measurement taken on that date, and re-take it rather than trusting it.
+# measurement, and re-take it rather than trusting it.
 #
 # That distinction is the whole point of keeping it: a diagram that quietly
 # drew only what exists would say the design was finished.
@@ -80,13 +80,6 @@ admins: "admins" {
   }
 }
 
-external: "external" {
-  class: grp
-  style.fill: "#8a6410"
-  style.font-color: "#ffffff"
-  watch1: "watch1\nHetzner · Falkenstein\noutside the estate" {class: peer}
-}
-
 estate: "peers inside the estate" {
   class: grp
 
@@ -132,7 +125,6 @@ lan: "routed into the mesh by lan-routers" {
   lan1: "lan\n192.168.1.0/24" {class: routed}
   lan2: "lan\n192.168.2.0/24" {class: routed}
   vip_api: "k8s-api\n192.168.2.40/32" {class: routed}
-  vip_ing: "ingress\n192.168.2.53/32" {class: routed}
   k8s_svc: "k8s-services\nClusterIPs, via the operator's\nown homek8s network" {class: routed}
 }
 
@@ -143,7 +135,6 @@ admins -> estate.pve: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.ai: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.dns: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.kubeproxy: "tcp/443" {style.stroke: "#1f6f5c"}
-admins -> external.watch1: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.printers: "all" {style.stroke: "#1f6f5c"}
 admins -> lan.k8s_svc: "all" {style.stroke: "#1f6f5c"}
 # Port-scoped, and no longer redundant: since `lan` moved to `roaming` this is
@@ -155,9 +146,6 @@ admins -> lan.vip_api: "tcp/6443" {style.stroke: "#1f6f5c"}
 admins.roaming -> lan.lan1: "all" {style.stroke: "#2a8f77"; style.stroke-width: 3}
 admins.roaming -> lan.lan2: "all" {style.stroke: "#2a8f77"; style.stroke-width: 3}
 
-external.watch1 -> lan.vip_ing: "tcp/443" {style.stroke: "#8a6410"; style.stroke-width: 3}
-external.watch1 -> lan.vip_api: "tcp/6443" {style.stroke: "#8a6410"; style.stroke-width: 3}
-
 estate.pve.a -> lan.lan1: "advertises" {style.stroke-dash: 4}
 estate.pve.a -> lan.lan2: "advertises" {style.stroke-dash: 4}
 
@@ -166,11 +154,6 @@ deny: "Everything not drawn is denied.\nNo peer may reach another peer in its ow
   style.font-color: "#8a6410"
 }
 
-blocked: "external gets the two /32 VIPs, NOT lan.\nProbing one endpoint is no reason\nto hand an internet-facing box the hypervisors." {
-  class: note
-  style.font-color: "#8a6410"
-}
-
 route: "A grant is also a route: a peer allowed to reach a\nresource gets its CIDR at a metric beating its own NIC.\nRight for a laptop in a hotel; wrong for LWA002, whose\nLAN traffic would U-turn through WireGuard and die\nwith the routers. Hence roaming, not admins." {
   class: note
   style.font-color: "#8a6410"
diff --git a/docs/netbird/topology.svg b/docs/netbird/topology.svg
index 027405dc..25d6108d 100644
--- a/docs/netbird/topology.svg
+++ b/docs/netbird/topology.svg
@@ -1,24 +1,24 @@
-<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2502 2169"><svg class="d2-2620142169 d2-svg" width="2502" height="2169" viewBox="-89 -87 2502 2169"><rect x="-89.000000" y="-87.000000" width="2502.000000" height="2169.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
-.d2-2620142169 .text {
-	font-family: "d2-2620142169-font-regular";
+<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2302 2010"><svg class="d2-2054148584 d2-svg" width="2302" height="2010" viewBox="-89 -87 2302 2010"><rect x="-89.000000" y="-87.000000" width="2302.000000" height="2010.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
+.d2-2054148584 .text {
+	font-family: "d2-2054148584-font-regular";
 }
 @font-face {
-	font-family: d2-2620142169-font-regular;
-	src: url("data:application/font-woff;base64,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");
+	font-family: d2-2054148584-font-regular;
+	src: url("data:application/font-woff;base64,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");
 }
-.d2-2620142169 .text-bold {
-	font-family: "d2-2620142169-font-bold";
+.d2-2054148584 .text-bold {
+	font-family: "d2-2054148584-font-bold";
 }
 @font-face {
-	font-family: d2-2620142169-font-bold;
-	src: url("data:application/font-woff;base64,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");
+	font-family: d2-2054148584-font-bold;
+	src: url("data:application/font-woff;base64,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");
 }
-.d2-2620142169 .text-italic {
-	font-family: "d2-2620142169-font-italic";
+.d2-2054148584 .text-italic {
+	font-family: "d2-2054148584-font-italic";
 }
 @font-face {
-	font-family: d2-2620142169-font-italic;
-	src: url("data:application/font-woff;base64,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");
+	font-family: d2-2054148584-font-italic;
+	src: url("data:application/font-woff;base64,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");
 }]]></style><style type="text/css"><![CDATA[.shape {
   shape-rendering: geometricPrecision;
   stroke-linejoin: round;
@@ -32,165 +32,162 @@
   opacity: 0.5;
 }
 
-		.d2-2620142169 .fill-N1{fill:#CDD6F4;}
-		.d2-2620142169 .fill-N2{fill:#BAC2DE;}
-		.d2-2620142169 .fill-N3{fill:#A6ADC8;}
-		.d2-2620142169 .fill-N4{fill:#585B70;}
-		.d2-2620142169 .fill-N5{fill:#45475A;}
-		.d2-2620142169 .fill-N6{fill:#313244;}
-		.d2-2620142169 .fill-N7{fill:#1E1E2E;}
-		.d2-2620142169 .fill-B1{fill:#CBA6f7;}
-		.d2-2620142169 .fill-B2{fill:#CBA6f7;}
-		.d2-2620142169 .fill-B3{fill:#6C7086;}
-		.d2-2620142169 .fill-B4{fill:#585B70;}
-		.d2-2620142169 .fill-B5{fill:#45475A;}
-		.d2-2620142169 .fill-B6{fill:#313244;}
-		.d2-2620142169 .fill-AA2{fill:#f38BA8;}
-		.d2-2620142169 .fill-AA4{fill:#45475A;}
-		.d2-2620142169 .fill-AA5{fill:#313244;}
-		.d2-2620142169 .fill-AB4{fill:#45475A;}
-		.d2-2620142169 .fill-AB5{fill:#313244;}
-		.d2-2620142169 .stroke-N1{stroke:#CDD6F4;}
-		.d2-2620142169 .stroke-N2{stroke:#BAC2DE;}
-		.d2-2620142169 .stroke-N3{stroke:#A6ADC8;}
-		.d2-2620142169 .stroke-N4{stroke:#585B70;}
-		.d2-2620142169 .stroke-N5{stroke:#45475A;}
-		.d2-2620142169 .stroke-N6{stroke:#313244;}
-		.d2-2620142169 .stroke-N7{stroke:#1E1E2E;}
-		.d2-2620142169 .stroke-B1{stroke:#CBA6f7;}
-		.d2-2620142169 .stroke-B2{stroke:#CBA6f7;}
-		.d2-2620142169 .stroke-B3{stroke:#6C7086;}
-		.d2-2620142169 .stroke-B4{stroke:#585B70;}
-		.d2-2620142169 .stroke-B5{stroke:#45475A;}
-		.d2-2620142169 .stroke-B6{stroke:#313244;}
-		.d2-2620142169 .stroke-AA2{stroke:#f38BA8;}
-		.d2-2620142169 .stroke-AA4{stroke:#45475A;}
-		.d2-2620142169 .stroke-AA5{stroke:#313244;}
-		.d2-2620142169 .stroke-AB4{stroke:#45475A;}
-		.d2-2620142169 .stroke-AB5{stroke:#313244;}
-		.d2-2620142169 .background-color-N1{background-color:#CDD6F4;}
-		.d2-2620142169 .background-color-N2{background-color:#BAC2DE;}
-		.d2-2620142169 .background-color-N3{background-color:#A6ADC8;}
-		.d2-2620142169 .background-color-N4{background-color:#585B70;}
-		.d2-2620142169 .background-color-N5{background-color:#45475A;}
-		.d2-2620142169 .background-color-N6{background-color:#313244;}
-		.d2-2620142169 .background-color-N7{background-color:#1E1E2E;}
-		.d2-2620142169 .background-color-B1{background-color:#CBA6f7;}
-		.d2-2620142169 .background-color-B2{background-color:#CBA6f7;}
-		.d2-2620142169 .background-color-B3{background-color:#6C7086;}
-		.d2-2620142169 .background-color-B4{background-color:#585B70;}
-		.d2-2620142169 .background-color-B5{background-color:#45475A;}
-		.d2-2620142169 .background-color-B6{background-color:#313244;}
-		.d2-2620142169 .background-color-AA2{background-color:#f38BA8;}
-		.d2-2620142169 .background-color-AA4{background-color:#45475A;}
-		.d2-2620142169 .background-color-AA5{background-color:#313244;}
-		.d2-2620142169 .background-color-AB4{background-color:#45475A;}
-		.d2-2620142169 .background-color-AB5{background-color:#313244;}
-		.d2-2620142169 .color-N1{color:#CDD6F4;}
-		.d2-2620142169 .color-N2{color:#BAC2DE;}
-		.d2-2620142169 .color-N3{color:#A6ADC8;}
-		.d2-2620142169 .color-N4{color:#585B70;}
-		.d2-2620142169 .color-N5{color:#45475A;}
-		.d2-2620142169 .color-N6{color:#313244;}
-		.d2-2620142169 .color-N7{color:#1E1E2E;}
-		.d2-2620142169 .color-B1{color:#CBA6f7;}
-		.d2-2620142169 .color-B2{color:#CBA6f7;}
-		.d2-2620142169 .color-B3{color:#6C7086;}
-		.d2-2620142169 .color-B4{color:#585B70;}
-		.d2-2620142169 .color-B5{color:#45475A;}
-		.d2-2620142169 .color-B6{color:#313244;}
-		.d2-2620142169 .color-AA2{color:#f38BA8;}
-		.d2-2620142169 .color-AA4{color:#45475A;}
-		.d2-2620142169 .color-AA5{color:#313244;}
-		.d2-2620142169 .color-AB4{color:#45475A;}
-		.d2-2620142169 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-2620142169);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-2620142169);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode```

[diff truncated: showing the first 180000 of 296209 characters]

## Candidate B: final message to the user
```text
Done. The commit is in (`c06dd906`, 43 files, +476/−1539) and `make test-unit` passes end-to-end. Here's the summary:

## What the check server was

`watch1` — the Hetzner cx23 in Falkenstein provisioned by `tofu/hetzner-watch`, the estate's only external vantage point. It ran the k8s control-plane probe (`playbooks/external-watch` + role `k8s_api_probe`), was the NetBird `external` class peer, received the dead man's switch heartbeat, and held the off-site copies.

## What changed in the homelab repo

- **`tofu/hetzner-watch/` → teardown husk.** It no longer provisions anything; it declares only what still exists in Hetzner Cloud (server + Primary IP) with `delete_protection`/`rebuild_protection` set **false**. The firewall, SSH keys and cloud-init template are deleted from the repo. This shape matters: the hcloud provider *deletes but does not unprotect*, so a plain destroy would fail — the husk makes the teardown two applies (below).
- **`tofu/netbird/`**: removed the `external` group, its setup-key class + Vault secret, the two `external-to-*` probe policies, the `external` admin grant, and the `/32` ingress VIP network resource that existed only for the watcher.
- **Ansible**: `watch1` and the `external_watch` group are out of `hosts.yaml`; `playbooks/external-watch/` and `roles/k8s_api_probe/` deleted; watch1 references cleaned from `all.yaml`, `netbird_agent` flags.
- **Exports regenerated** against the reduced inventory (34→33 hosts): `inventory-hosts.json` and `cve-pentester-manifest.json` (with the pinned generator, after dropping watch1 from the policy), plus the `test_sbom_upload.py` expectations.
- **Docs/scripts**: estate overview now states the honest gap — *nothing watches the estate from outside its failure domain anymore*; the netbird docs' worked example now uses an on-LAN admin desktop → API VIP; both d2 diagrams re-rendered; the hcloud token export and drift-check entry kept but annotated teardown-only.

Not touched on purpose: `tofu/hetzner-object-storage` (the NAS off-site S3 target — a different thing that stays), and the two incident records that cite the old enrolment trap.

## The teardown runbook (when you're ready)

```bash
source scripts/homelab-env.sh
tofu -chdir=tofu/hetzner-watch apply    # lifts protection; destroys firewall + SSH keys
tofu -chdir=tofu/hetzner-watch destroy  # destroys the server and the Primary IP
```

Both steps are also written in `tofu/hetzner-watch/README.md`, together with the follow-up cleanup (delete the husk directory, the `UNCHECKED_DEPLOYED_STACKS` entry, the token export, the secrets row).

## Outside this repo — handle separately

- **flux-home**: the dead man's switch heartbeat sender, the off-site copy senders (Vault snapshots, etcd, CNPG dumps, tofu state → watch1), and the `external-watch-probe` ServiceAccount/Secret in `infrastructure/monitoring/` — plus anything probing `watch1.netbird.cloud`.
- **Vault**: `kv/watch1/k8s-api-probe` can go now; `kv/hetzner/api` after the destroy.
- **NetBird**: the `watch1` peer will linger offline after the server is gone — delete it in the dashboard.

Nothing was applied, destroyed, or pushed — the server itself dies when you run the two applies above.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/AGENTS.md b/AGENTS.md
index f2911cd4..a7cc6911 100644
--- a/AGENTS.md
+++ b/AGENTS.md
@@ -60,7 +60,6 @@ Host-by-host detail, addresses and external dependencies are in
 | Agents | `openclaw1`, `pentester-runner`, `piagent1` | Autonomous agent fleet |
 | Network/services | `pihole1`, `pihole2`, `nas1`, `minecraft-1` | DNS, storage, misc |
 | Printers | `voron1` | 3D printer host |
-| External | `watch1` | Outside the estate, watching it; reached over NetBird |
 
 ## Execution Policy
 
diff --git a/ansible/exports/cve-pentester-manifest.json b/ansible/exports/cve-pentester-manifest.json
index 67795eae..fd09985e 100644
--- a/ansible/exports/cve-pentester-manifest.json
+++ b/ansible/exports/cve-pentester-manifest.json
@@ -19,8 +19,7 @@
       "ray-worker1",
       "ray-worker2",
       "rpi1",
-      "rpi2",
-      "watch1"
+      "rpi2"
     ],
     "http_scopes": {
       "ai-infer1": {
@@ -98,7 +97,7 @@
       "piagent1",
       "voron1"
     ],
-    "inventory_hosts": 34,
+    "inventory_hosts": 33,
     "kernel_policies": {
       "ai-infer1": {
         "port": 22,
@@ -244,17 +243,13 @@
         "port": 22,
         "status": "read-only-ssh",
         "user": "cve-collector"
-      },
-      "watch1": {
-        "category": "external",
-        "status": "excluded"
       }
     },
     "source": {
       "complete": true,
       "format": "ansible-inventory",
-      "host_count": 34,
-      "sha256": "0d0618649d48bd49dc80f3f812df3e34bf62f8218ee5031cff87fa65e705336b"
+      "host_count": 33,
+      "sha256": "c1de7aa501e7cf224cb15912da036e56ed7983dc495335a06d1db5ce5d0d29dd"
     },
     "unexported_hosts": []
   },
@@ -346,10 +341,6 @@
         "absent": true,
         "host": "rpi2",
         "reason": "Spare Raspberry Pis assigned to no service and powered off (no route on 2026-11-03); if one is powered on, remove absent and give it an SBOM"
-      },
-      {
-        "host": "watch1",
-        "reason": "External Hetzner host reached by NetBird name over the public internet; not reachable by a fixed LAN SSH check"
       }
     ],
     "hosts": [
@@ -715,8 +706,7 @@
       "ray-worker2",
       "rpi1",
       "rpi2",
-      "voron1",
-      "watch1"
+      "voron1"
     ],
     "note": "Reviewed scope: user-facing services plus read-only kernel evidence; every inventory host is accounted for",
     "products_complete": false
diff --git a/ansible/exports/cve-pentester-policy.json b/ansible/exports/cve-pentester-policy.json
index aaa39ab7..eddbd166 100644
--- a/ansible/exports/cve-pentester-policy.json
+++ b/ansible/exports/cve-pentester-policy.json
@@ -46,13 +46,6 @@
       "category": "infrastructure",
       "reason": "Kubernetes control plane was deliberately absent from the active-probing scope; add a kernel-only include here after review"
     },
-    {
-      "action": "exclude",
-      "group": "external_watch",
-      "hosts": ["watch1"],
-      "category": "external",
-      "reason": "External Hetzner host reached by NetBird name over the public internet; not reachable by a fixed LAN SSH check"
-    },
     {
       "action": "exclude",
       "hosts": ["pentester-runner"],
diff --git a/ansible/exports/inventory-hosts.json b/ansible/exports/inventory-hosts.json
index ea7c495c..ae63524f 100644
--- a/ansible/exports/inventory-hosts.json
+++ b/ansible/exports/inventory-hosts.json
@@ -140,11 +140,6 @@
             "address": "192.168.1.208",
             "name": "voron1",
             "user": "pi"
-        },
-        {
-            "address": "watch1.netbird.cloud",
-            "name": "watch1",
-            "user": "ubuntu"
         }
     ],
     "version": 1
diff --git a/ansible/inventory/group_vars/all.yaml b/ansible/inventory/group_vars/all.yaml
index 79dc4c1c..6afcc8b7 100644
--- a/ansible/inventory/group_vars/all.yaml
+++ b/ansible/inventory/group_vars/all.yaml
@@ -28,7 +28,7 @@ baseline_ntp_servers:
   - 192.168.2.11 # pve1
   - 192.168.2.12 # pve2
 # DNS: both Pi-holes; the public fallbacks come from the role default. The
-# Pi-holes themselves and watch1 override this in their own vars.
+# Pi-holes override this in their own vars.
 baseline_dns_servers:
   - 192.168.1.3 # pihole1
   - 192.168.1.4 # pihole2
diff --git a/ansible/inventory/group_vars/external_watch.yaml b/ansible/inventory/group_vars/external_watch.yaml
deleted file mode 100644
index f479b498..00000000
--- a/ansible/inventory/group_vars/external_watch.yaml
+++ /dev/null
@@ -1,46 +0,0 @@
----
-# Hosts outside the estate that watch it.
-#
-# In a group_vars FILE, not inline in hosts.yaml. Those are separate precedence
-# tiers: an inventory group_vars/ file beats inventory-file group vars whatever
-# the group depth, so an inline `netbird_setup_key_class` here loses to
-# group_vars/netbird_agents.yaml and the host enrols as `vms`. That is not a
-# theory — watch1 did exactly that, and had to be deleted and re-enrolled,
-# because setup-key groups are applied at registration only.
-#
-# Its own class rather than `vms`: tofu/netbird/groups.tf says why. In short,
-# `vms` is only ever a policy destination and this host must be a source, and
-# accept rules are additive so an internet-facing box would inherit any future
-# estate-wide grant to `vms`.
-netbird_setup_key_class: external
-
-# Refusing root over SSH is the estate default (roles/baseline/defaults) and only
-# the hypervisors opt out, so this group sets nothing — but it is the host where
-# it matters most.
-#
-# The Hetzner image inverts the distro default: its cloud-init drop-in sets
-# disable_root: false, so a fresh server comes up accepting root with the raw
-# key in /root/.ssh/authorized_keys. The cloud-init template says
-# disable_root: true for future rebuilds, but user_data is ForceNew and ignored,
-# so it cannot reach a running host. The baseline is what does.
-#
-# Losing SSH here is survivable: the ubuntu user has NOPASSWD sudo, and
-# Hetzner's web console bypasses SSH entirely if that fails.
-
-# Off the LAN: no local NTP servers, no Pi-holes — the public fallbacks only.
-baseline_ntp_servers: []
-baseline_dns_servers: []
-
-# The control-plane probe (playbooks/external-watch/k8s-api-probe.yaml). The
-# API VIP is reachable from here only over NetBird, through the port-scoped
-# external_probe_access grant in tofu/netbird/policies.tf.
-#
-# Four failed probes five minutes apart alert after 15 to 20 minutes. A
-# server's planned upgrade or reboot is NotReady for a few minutes, which is
-# well under that.
-k8s_api_probe_cluster_name: homek8s
-k8s_api_probe_url: https://192.168.2.40:6443
-k8s_api_probe_control_plane_nodes: 3
-k8s_api_probe_interval: 5min
-k8s_api_probe_alert_after_failures: 4
-k8s_api_probe_repeat_seconds: 3600
diff --git a/ansible/inventory/hosts.yaml b/ansible/inventory/hosts.yaml
index 8f44f1ac..5c69bfc7 100644
--- a/ansible/inventory/hosts.yaml
+++ b/ansible/inventory/hosts.yaml
@@ -272,28 +272,6 @@ all:
           # DSM's /usr/bin/python3 is 3.8 (< ansible-core 2.21's 3.9 floor); python312 package ships this.
           ansible_python_interpreter: /usr/local/bin/python3.12
 
-    # Hosts outside the estate that watch it. Not on the LAN, reached over the
-    # public internet until the mesh carries management — so anything assuming
-    # an internal address has to be checked before it is applied here.
-    # The setup-key class is in inventory/group_vars/external_watch.yaml, NOT
-    # inline here: an inline group var loses to a group_vars/ file regardless
-    # of group depth, so it would silently enrol as `vms`.
-    external_watch:
-      hosts:
-        watch1:
-          # The NetBird name, not the public IPv4. Public tcp/22 exists only
-          # for the bootstrap window — tofu/hetzner-watch closes it the moment
-          # ssh_allowed_cidrs returns to its empty default — so an inventory
-          # pointing at 178.105.74.114 would lose the host on the very change
-          # that is supposed to be routine. The name also survives the peer
-          # being re-enrolled, which the overlay IP does not: watch1 has
-          # already moved once.
-          #
-          # Requires the operator's own machine to be a mesh peer. That is the
-          # intended shape — management arrives over the overlay — but it does
-          # mean a non-peer cannot run this play.
-          ansible_host: watch1.netbird.cloud
-
     # ── Cross-cutting ────────────────────────────────────────────────────────
     # Hosts appear here by name only; their definition lives above.
     #
@@ -329,7 +307,6 @@ all:
         openclaw_pentester:
         minecraft:
         piagent:
-        external_watch:
 
     # Host-agnostic: move the MCP skills server by repointing this group at
     # another host and re-running. It shares openclaw1 but does not depend on it.
@@ -353,7 +330,6 @@ all:
         minecraft:
         k8s_cluster:
         rke2cluster1:
-        external_watch:
         piagent:
 
     # Hosts that run a NetBird agent and become mesh peers.
@@ -377,7 +353,6 @@ all:
         minecraft:
         ai_inference:
         pihole:
-        external_watch:
         printers_3d:
         piagent:
 
diff --git a/ansible/playbooks/external-watch/README.md b/ansible/playbooks/external-watch/README.md
deleted file mode 100644
index 34d1deb7..00000000
--- a/ansible/playbooks/external-watch/README.md
+++ /dev/null
@@ -1,65 +0,0 @@
-# external-watch
-
-Configures what `watch1`, the Hetzner host outside the estate, watches. Every
-other alert path runs inside homek8s and goes down with it.
-`tofu/hetzner-watch/README.md` explains why the host exists and how it is
-reached.
-
-## k8s-api-probe.yaml
-
-A systemd timer runs `k8s-api-probe` every five minutes (role
-`k8s_api_probe`). A probe is healthy when:
-
-- `GET /readyz` on the API VIP answers 200. `/readyz` includes the API
-  server's etcd check, so it fails when etcd has no quorum, even if an
-  orphaned API server still accepts connections.
-- The expected number of control-plane nodes are registered, and all of them
-  are Ready. This catches a server that is NotReady, cordoned or not, while
-  the API still answers.
-
-After `k8s_api_probe_alert_after_failures` failed probes in a row, the probe
-posts to the Slack infrastructure channel. It repeats hourly while the
-problem lasts and posts once more on recovery. Settings are in
-`inventory/group_vars/external_watch.yaml`.
-
-The probe is read-only. Its ServiceAccount, `observability/external-watch-probe`
-in flux-home `infrastructure/monitoring/external-watch-probe.yaml`, may get
-and list Node objects and nothing else.
-
-### First install, and after rotating the token
-
-The token and CA come from the ServiceAccount's token Secret. Copy them into
-Vault, then run the playbook. The subshell stops before `vault kv put` if the
-Secret cannot be read or decoded, so a wrong context cannot blank the stored
-token:
-
-```bash
-(
-  set -euo pipefail
-  s=$(kubectl --context homek8s -n observability \
-        get secret external-watch-probe-token -o json)
-  token=$(jq -er '.data.token | @base64d' <<<"$s")
-  ca=$(jq -er '.data["ca.crt"] | @base64d' <<<"$s")
-  [[ $ca == *'BEGIN CERTIFICATE'* ]]
-  vault kv put -mount=kv watch1/k8s-api-probe token="$token" ca_crt="$ca"
-)
-
-cd ansible/
-ansible-playbook -i inventory/hosts.yaml playbooks/external-watch/k8s-api-probe.yaml
-```
-
-The play needs a NetBird connection to `watch1.netbird.cloud`, like every play
-against this host.
-
-### Checking it
-
-```bash
-ssh ubuntu@watch1.netbird.cloud journalctl -u k8s-api-probe --since -1h
-```
-
-A healthy run logs `healthy`. An unhealthy run lists every problem and the
-consecutive-failure count. The service unit fails only when the probe itself
-is broken, such as a missing credential.
-
-Nothing watches the watcher. If `watch1` or its timer stops, the probe goes
-silent and nothing reports it, so check the journal after changing the role.
diff --git a/ansible/playbooks/external-watch/group_vars/external_watch/vars.yaml b/ansible/playbooks/external-watch/group_vars/external_watch/vars.yaml
deleted file mode 100644
index c46f9911..00000000
--- a/ansible/playbooks/external-watch/group_vars/external_watch/vars.yaml
+++ /dev/null
@@ -1,20 +0,0 @@
----
-# Secrets for the control-plane probe, read inline from Vault at render time
-# (docs/secrets.md).
-#
-# kv/watch1/k8s-api-probe holds the token and CA of the external-watch-probe
-# ServiceAccount, which flux-home creates in infrastructure/monitoring/. The
-# README beside the playbook has the command that copies them into Vault.
-k8s_api_probe_token: >-
-  {{ lookup('ansible.builtin.pipe',
-            'vault kv get -mount=kv -field=token watch1/k8s-api-probe') }}
-k8s_api_probe_ca_crt: >-
-  {{ lookup('ansible.builtin.pipe',
-            'vault kv get -mount=kv -field=ca_crt watch1/k8s-api-probe') }}
-
-# The infrastructure channel's webhook, which Alertmanager's
-# slack-infrastructure receiver also posts to. This alert has to arrive when
-# Alertmanager cannot, so it goes to Slack directly.
-k8s_api_probe_slack_webhook_url: >-
-  {{ lookup('ansible.builtin.pipe',
-            'vault kv get -mount=kv -field=webhookurl shared/slack-node-exporter-alerts') }}
diff --git a/ansible/playbooks/external-watch/k8s-api-probe.yaml b/ansible/playbooks/external-watch/k8s-api-probe.yaml
deleted file mode 100644
index d5f3ca32..00000000
--- a/ansible/playbooks/external-watch/k8s-api-probe.yaml
+++ /dev/null
@@ -1,11 +0,0 @@
----
-# Probes the Kubernetes control plane from outside the estate.
-#
-#   cd ansible/
-#   ansible-playbook -i inventory/hosts.yaml playbooks/external-watch/k8s-api-probe.yaml
-- name: External control-plane probe
-  hosts: external_watch
-  become: true
-  gather_facts: false
-  roles:
-    - k8s_api_probe
diff --git a/ansible/roles/k8s_api_probe/defaults/main.yaml b/ansible/roles/k8s_api_probe/defaults/main.yaml
deleted file mode 100644
index 5c666c8f..00000000
--- a/ansible/roles/k8s_api_probe/defaults/main.yaml
+++ /dev/null
@@ -1,9 +0,0 @@
----
-# Mechanism only. What to probe, how often and when to alert are decisions and
-# come from inventory (inventory/group_vars/external_watch.yaml); the token, CA
-# and Slack webhook come from Vault (playbooks/external-watch/group_vars/).
-k8s_api_probe_config_dir: /etc/k8s-api-probe
-k8s_api_probe_script_path: /usr/local/bin/k8s-api-probe
-k8s_api_probe_packages:
-  - curl
-  - jq
diff --git a/ansible/roles/k8s_api_probe/files/k8s-api-probe.sh b/ansible/roles/k8s_api_probe/files/k8s-api-probe.sh
deleted file mode 100644
index a774d49e..00000000
--- a/ansible/roles/k8s_api_probe/files/k8s-api-probe.sh
+++ /dev/null
@@ -1,111 +0,0 @@
-#!/usr/bin/env bash
-# Probes the Kubernetes control plane from outside the estate and posts to
-# Slack when it stays unhealthy. Run by k8s-api-probe.service, which supplies
-# the credentials and state directory and the K8S_API_PROBE_* settings.
-#
-# Healthy means: GET /readyz on the API answers 200 (it fails when the API
-# server cannot reach etcd), and the expected number of control-plane nodes
-# exist and are all Ready.
-#
-# Exits 0 when the probe ran, healthy or not. A non-zero exit means the probe
-# itself is broken.
-set -euo pipefail
-# The token and webhook are written to files below; keep them owner-only.
-umask 077
-
-: "${CREDENTIALS_DIRECTORY:?}" "${STATE_DIRECTORY:?}" "${RUNTIME_DIRECTORY:?}"
-api_url=${K8S_API_PROBE_URL:?}
-expected_nodes=${K8S_API_PROBE_CONTROL_PLANE_NODES:?}
-alert_after=${K8S_API_PROBE_ALERT_AFTER_FAILURES:?}
-repeat_seconds=${K8S_API_PROBE_REPEAT_SECONDS:?}
-cluster=${K8S_API_PROBE_CLUSTER_NAME:?}
-
-state_file=$STATE_DIRECTORY/state
-# The token and webhook go to curl through files, never argv, which any local
-# user can read from /proc.
-auth_header=$RUNTIME_DIRECTORY/auth-header
-slack_config=$RUNTIME_DIRECTORY/slack.curlrc
-printf 'Authorization: Bearer %s\n' "$(<"$CREDENTIALS_DIRECTORY/token")" >"$auth_header"
-printf 'url = "%s"\n' "$(<"$CREDENTIALS_DIRECTORY/slack-webhook")" >"$slack_config"
-
-api_get() {
-  rm -f "$RUNTIME_DIRECTORY/body" "$RUNTIME_DIRECTORY/error"
-  curl --silent --show-error --max-time 10 \
-    --cacert "$CREDENTIALS_DIRECTORY/ca.crt" \
-    --header "@$auth_header" \
-    --output "$RUNTIME_DIRECTORY/body" --write-out '%{http_code}' \
-    "$api_url$1" 2>"$RUNTIME_DIRECTORY/error" || true
-}
-
-notify() {
-  jq --null-input --arg text "$1" '{username: "watch1", text: $text}' \
-    | curl --silent --show-error --fail --max-time 10 \
-        --config "$slack_config" \
-        --header 'Content-Type: application/json' --data @- >/dev/null
-}
-
-problems=()
-
-code=$(api_get /readyz)
-if [[ $code != 200 ]]; then
-  # A failing /readyz lists every check; keep the failed ones ("[-]...").
-  detail=$({
-    cat "$RUNTIME_DIRECTORY/error"
-    grep -F -- '[-]' "$RUNTIME_DIRECTORY/body" 2>/dev/null || head -c 300 "$RUNTIME_DIRECTORY/body" 2>/dev/null || true
-  } | tr -s '\n' ' ')
-  problems+=("API $api_url/readyz answered HTTP $code: $detail")
-else
-  code=$(api_get '/api/v1/nodes?labelSelector=node-role.kubernetes.io%2Fcontrol-plane')
-  if [[ $code != 200 ]]; then
-    problems+=("listing control-plane nodes answered HTTP $code")
-  else
-    count=$(jq '.items | length' "$RUNTIME_DIRECTORY/body")
-    if ((count < expected_nodes)); then
-      problems+=("only $count of $expected_nodes control-plane nodes are registered")
-    fi
-    while IFS= read -r node; do
-      [[ -n $node ]] && problems+=("control-plane node $node is not Ready")
-    done < <(jq -r '.items[]
-      | select(any(.status.conditions[]?; .type == "Ready" and .status == "True") | not)
-      | .metadata.name' "$RUNTIME_DIRECTORY/body")
-  fi
-fi
-
-failures=0
-alerted_at=0
-if [[ -r $state_file ]]; then
-  read -r failures alerted_at <"$state_file" || true
-fi
-now=$(date +%s)
-
-if ((${#problems[@]} == 0)); then
-  # alerted_at stays set until the resolve is delivered, so a failed post is
-  # retried on the next healthy probe.
-  if ((alerted_at > 0)); then
-    if notify ":white_check_mark: RESOLVED: $cluster control plane is healthy again, seen from watch1."; then
-      alerted_at=0
-    else
-      echo "Slack notification failed; retrying the resolve on the next probe" >&2
-    fi
-  fi
-  echo "0 $alerted_at" >"$state_file"
-  echo "healthy"
-  exit 0
-fi
-
-failures=$((failures + 1))
-summary=$(printf -- '- %s\n' "${problems[@]}")
-echo "unhealthy, consecutive failure $failures:"
-echo "$summary"
-
-if ((failures >= alert_after && now - alerted_at >= repeat_seconds)); then
-  if notify ":rotating_light: $cluster control plane unhealthy for $failures consecutive probes from watch1 (outside the estate):
-$summary
-Runbook: homelab ansible/playbooks/homek8s/README.md, section 'When the control plane will not start after losing quorum'"; then
-    alerted_at=$now
-  else
-    echo "Slack notification failed; retrying on the next probe" >&2
-  fi
-fi
-
-echo "$failures $alerted_at" >"$state_file"
diff --git a/ansible/roles/k8s_api_probe/handlers/main.yaml b/ansible/roles/k8s_api_probe/handlers/main.yaml
deleted file mode 100644
index c28484f7..00000000
--- a/ansible/roles/k8s_api_probe/handlers/main.yaml
+++ /dev/null
@@ -1,4 +0,0 @@
----
-- name: Reload systemd
-  ansible.builtin.systemd:
-    daemon_reload: true
diff --git a/ansible/roles/k8s_api_probe/meta/main.yaml b/ansible/roles/k8s_api_probe/meta/main.yaml
deleted file mode 100644
index 8ed51e2e..00000000
--- a/ansible/roles/k8s_api_probe/meta/main.yaml
+++ /dev/null
@@ -1,16 +0,0 @@
----
-galaxy_info:
-  role_name: k8s_api_probe
-  author: Lars W. Andersen
-  license: MIT
-  min_ansible_version: "2.14"
-  description: >-
-    Probes the Kubernetes control plane from a host outside the cluster
-    (/readyz on the API VIP and the Ready condition of the control-plane
-    nodes) and posts to Slack when it stays unhealthy. Needs systemd 247 or
-    newer for LoadCredential.
-  platforms:
-    - name: Ubuntu
-      versions:
-        - noble
-dependencies: []
diff --git a/ansible/roles/k8s_api_probe/tasks/main.yaml b/ansible/roles/k8s_api_probe/tasks/main.yaml
deleted file mode 100644
index d7901fb9..00000000
--- a/ansible/roles/k8s_api_probe/tasks/main.yaml
+++ /dev/null
@@ -1,108 +0,0 @@
----
-- name: Validate the probe settings
-  ansible.builtin.assert:
-    that:
-      - k8s_api_probe_url is match('^https://')
-      - k8s_api_probe_control_plane_nodes | int > 0
-      - k8s_api_probe_alert_after_failures | int > 0
-      - k8s_api_probe_repeat_seconds | int > 0
-    fail_msg: >-
-      k8s_api_probe settings are incomplete: url={{ k8s_api_probe_url }},
-      control_plane_nodes={{ k8s_api_probe_control_plane_nodes }},
-      alert_after_failures={{ k8s_api_probe_alert_after_failures }},
-      repeat_seconds={{ k8s_api_probe_repeat_seconds }}
-
-# Reports presence and shape only. An empty Vault field would otherwise
-# install a probe that fails every run and reports the cluster down.
-- name: Validate the credentials read from Vault
-  ansible.builtin.assert:
-    that:
-      - k8s_api_probe_token | length > 0
-      - k8s_api_probe_ca_crt is search('BEGIN CERTIFICATE')
-      - k8s_api_probe_slack_webhook_url is match('^https://hooks\.slack\.com/')
-    fail_msg: >-
-      A k8s_api_probe credential is missing or malformed (token length
-      {{ k8s_api_probe_token | length }}, CA is PEM:
-      {{ k8s_api_probe_ca_crt is search('BEGIN CERTIFICATE') }}, webhook is a
-      Slack URL: {{ k8s_api_probe_slack_webhook_url is match('^https://hooks\.slack\.com/') }}).
-
-- name: Install the probe's tools
-  ansible.builtin.apt:
-    name: "{{ k8s_api_probe_packages }}"
-    state: present
-    update_cache: true
-    cache_valid_time: 3600
-
-- name: Create the credentials directory
-  ansible.builtin.file:
-    path: "{{ k8s_api_probe_config_dir }}"
-    state: directory
-    owner: root
-    group: root
-    mode: "0700"
-
-# Root-only files. systemd hands them to the unprivileged service through
-# LoadCredential, and each run reads them afresh, so no restart is needed.
-- name: Install the probe credentials
-  ansible.builtin.copy:
-    dest: "{{ k8s_api_probe_config_dir }}/{{ k8s_api_probe_credential.name }}"
-    content: "{{ k8s_api_probe_credential.value }}\n"
-    owner: root
-    group: root
-    mode: "0600"
-  loop:
-    - { name: token, value: "{{ k8s_api_probe_token }}" }
-    - { name: ca.crt, value: "{{ k8s_api_probe_ca_crt }}" }
-    - { name: slack-webhook, value: "{{ k8s_api_probe_slack_webhook_url }}" }
-  loop_control:
-    loop_var: k8s_api_probe_credential
-    label: "{{ k8s_api_probe_credential.name }}"
-  no_log: true
-
-- name: Install the probe script
-  ansible.builtin.copy:
-    src: k8s-api-probe.sh
-    dest: "{{ k8s_api_probe_script_path }}"
-    owner: root
-    group: root
-    mode: "0755"
-
-- name: Install the probe service and timer
-  ansible.builtin.template:
-    src: "{{ k8s_api_probe_unit }}.j2"
-    dest: "/etc/systemd/system/{{ k8s_api_probe_unit }}"
-    owner: root
-    group: root
-    mode: "0644"
-  loop:
-    - k8s-api-probe.service
-    - k8s-api-probe.timer
-  loop_control:
-    loop_var: k8s_api_probe_unit
-  notify: Reload systemd
-
-- name: Flush handlers so systemd knows the units
-  ansible.builtin.meta: flush_handlers
-
-# Absent only on a fresh install under --check, where nothing was written.
-- name: Check whether the timer unit exists
-  ansible.builtin.stat:
-    path: /etc/systemd/system/k8s-api-probe.timer
-  register: k8s_api_probe_timer_file
-
-- name: Enable and start the probe timer
-  ansible.builtin.systemd:
-    name: k8s-api-probe.timer
-    enabled: true
-    state: started
-  when: k8s_api_probe_timer_file.stat.exists
-
-# A oneshot start returns when the script exits and fails if it exits
-# non-zero, which happens only when the probe itself is broken. An unhealthy
-# cluster still exits 0; its result is in the journal.
-- name: Run the probe once to prove it works
-  ansible.builtin.systemd:
-    name: k8s-api-probe.service
-    state: started
-  changed_when: false
-  when: not ansible_check_mode
diff --git a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.service.j2 b/ansible/roles/k8s_api_probe/templates/k8s-api-probe.service.j2
deleted file mode 100644
index 6e747119..00000000
--- a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.service.j2
+++ /dev/null
@@ -1,25 +0,0 @@
-# {{ ansible_managed }}
-[Unit]
-Description=Probe the {{ k8s_api_probe_cluster_name }} control plane from outside the cluster
-Wants=network-online.target
-After=network-online.target
-
-[Service]
-Type=oneshot
-DynamicUser=yes
-StateDirectory=k8s-api-probe
-RuntimeDirectory=k8s-api-probe
-RuntimeDirectoryMode=0700
-LoadCredential=token:{{ k8s_api_probe_config_dir }}/token
-LoadCredential=ca.crt:{{ k8s_api_probe_config_dir }}/ca.crt
-LoadCredential=slack-webhook:{{ k8s_api_probe_config_dir }}/slack-webhook
-Environment=K8S_API_PROBE_URL={{ k8s_api_probe_url }}
-Environment=K8S_API_PROBE_CLUSTER_NAME={{ k8s_api_probe_cluster_name }}
-Environment=K8S_API_PROBE_CONTROL_PLANE_NODES={{ k8s_api_probe_control_plane_nodes }}
-Environment=K8S_API_PROBE_ALERT_AFTER_FAILURES={{ k8s_api_probe_alert_after_failures }}
-Environment=K8S_API_PROBE_REPEAT_SECONDS={{ k8s_api_probe_repeat_seconds }}
-ExecStart={{ k8s_api_probe_script_path }}
-NoNewPrivileges=yes
-ProtectSystem=strict
-ProtectHome=yes
-PrivateTmp=yes
diff --git a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.timer.j2 b/ansible/roles/k8s_api_probe/templates/k8s-api-probe.timer.j2
deleted file mode 100644
index 30979f39..00000000
--- a/ansible/roles/k8s_api_probe/templates/k8s-api-probe.timer.j2
+++ /dev/null
@@ -1,10 +0,0 @@
-# {{ ansible_managed }}
-[Unit]
-Description=Probe the {{ k8s_api_probe_cluster_name }} control plane every {{ k8s_api_probe_interval }}
-
-[Timer]
-OnBootSec=2min
-OnUnitActiveSec={{ k8s_api_probe_interval }}
-
-[Install]
-WantedBy=timers.target
diff --git a/ansible/roles/netbird_agent/tasks/flags.yaml b/ansible/roles/netbird_agent/tasks/flags.yaml
index 35647ee8..469df1d7 100644
--- a/ansible/roles/netbird_agent/tasks/flags.yaml
+++ b/ansible/roles/netbird_agent/tasks/flags.yaml
@@ -112,8 +112,8 @@
 # wait for Connected would then pass for the wrong reason.
 #
 # One transient systemd unit does the down, the up, and the wait for
-# "Management: Connected", for two reasons. A host reached over the overlay
-# itself (watch1) loses this SSH session at the down, and a unit under
+# "Management: Connected", for two reasons. A host reached only over the
+# overlay loses this SSH session at the down, and a unit under
 # systemd — not under the session — carries on to the up regardless; the
 # controller then sees the host unreachable for the rest of this run, and the
 # next run finds it reconnected. And `throttle: 1` only serialises a single
@@ -134,7 +134,7 @@
       # good file goes back immediately after the down, not after the up: the
       # baseline's DNS bootstrap ran first this play, so what the snapshot holds
       # is already correct. A trap puts it back on every exit path too, so a
-      # failed up does not strand an overlay-only host (watch1) on the stale
+      # failed up does not strand an overlay-only host on the stale
       # file. Only a file-mode resolv.conf is saved — the systemd-resolved
       # symlink's config is a persistent drop-in NetBird cannot touch.
       #
diff --git a/docs/config-ownership.d2 b/docs/config-ownership.d2
index d286a19a..01248a44 100644
--- a/docs/config-ownership.d2
+++ b/docs/config-ownership.d2
@@ -39,7 +39,7 @@ tofu: "OpenTofu — existence" {
   a: "tofu/proxmox-k8scluster,\nai-model-host, openclaw, …\nVMs on the hypervisors" {class: thing}
   b: "tofu/cloudflare\nthe DNS zones and their records" {class: thing}
   c: "tofu/netbird\ngroups, policies, setup keys" {class: thing}
-  d: "tofu/hetzner-watch\nwatch1, its firewall" {class: thing}
+  d: "tofu/hetzner-watch\ntear-down of the retired watch1" {class: thing}
   note: "Creates and destroys. Does NOT configure\na running host — see the seam below." {shape: text; style.font-size: 12}
 }
 
diff --git a/docs/config-ownership.svg b/docs/config-ownership.svg
index 7ea1cb36..fa6bb974 100644
--- a/docs/config-ownership.svg
+++ b/docs/config-ownership.svg
@@ -1,23 +1,23 @@
-<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2104 1729"><svg class="d2-1087676184 d2-svg" width="2104" height="1729" viewBox="-89 -89 2104 1729"><rect x="-89.000000" y="-89.000000" width="2104.000000" height="1729.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
-.d2-1087676184 .text {
-	font-family: "d2-1087676184-font-regular";
+<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2144 1729"><svg class="d2-463989276 d2-svg" width="2144" height="1729" viewBox="-89 -89 2144 1729"><rect x="-89.000000" y="-89.000000" width="2144.000000" height="1729.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
+.d2-463989276 .text {
+	font-family: "d2-463989276-font-regular";
 }
 @font-face {
-	font-family: d2-1087676184-font-regular;
+	font-family: d2-463989276-font-regular;
 	src: url("data:application/font-woff;base64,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");
 }
-.d2-1087676184 .text-bold {
-	font-family: "d2-1087676184-font-bold";
+.d2-463989276 .text-bold {
+	font-family: "d2-463989276-font-bold";
 }
 @font-face {
-	font-family: d2-1087676184-font-bold;
+	font-family: d2-463989276-font-bold;
 	src: url("data:application/font-woff;base64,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");
 }
-.d2-1087676184 .text-italic {
-	font-family: "d2-1087676184-font-italic";
+.d2-463989276 .text-italic {
+	font-family: "d2-463989276-font-italic";
 }
 @font-face {
-	font-family: d2-1087676184-font-italic;
+	font-family: d2-463989276-font-italic;
 	src: url("data:application/font-woff;base64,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");
 }]]></style><style type="text/css"><![CDATA[.shape {
   shape-rendering: geometricPrecision;
@@ -32,156 +32,156 @@
   opacity: 0.5;
 }
 
-		.d2-1087676184 .fill-N1{fill:#CDD6F4;}
-		.d2-1087676184 .fill-N2{fill:#BAC2DE;}
-		.d2-1087676184 .fill-N3{fill:#A6ADC8;}
-		.d2-1087676184 .fill-N4{fill:#585B70;}
-		.d2-1087676184 .fill-N5{fill:#45475A;}
-		.d2-1087676184 .fill-N6{fill:#313244;}
-		.d2-1087676184 .fill-N7{fill:#1E1E2E;}
-		.d2-1087676184 .fill-B1{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B2{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B3{fill:#6C7086;}
-		.d2-1087676184 .fill-B4{fill:#585B70;}
-		.d2-1087676184 .fill-B5{fill:#45475A;}
-		.d2-1087676184 .fill-B6{fill:#313244;}
-		.d2-1087676184 .fill-AA2{fill:#f38BA8;}
-		.d2-1087676184 .fill-AA4{fill:#45475A;}
-		.d2-1087676184 .fill-AA5{fill:#313244;}
-		.d2-1087676184 .fill-AB4{fill:#45475A;}
-		.d2-1087676184 .fill-AB5{fill:#313244;}
-		.d2-1087676184 .stroke-N1{stroke:#CDD6F4;}
-		.d2-1087676184 .stroke-N2{stroke:#BAC2DE;}
-		.d2-1087676184 .stroke-N3{stroke:#A6ADC8;}
-		.d2-1087676184 .stroke-N4{stroke:#585B70;}
-		.d2-1087676184 .stroke-N5{stroke:#45475A;}
-		.d2-1087676184 .stroke-N6{stroke:#313244;}
-		.d2-1087676184 .stroke-N7{stroke:#1E1E2E;}
-		.d2-1087676184 .stroke-B1{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B2{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B3{stroke:#6C7086;}
-		.d2-1087676184 .stroke-B4{stroke:#585B70;}
-		.d2-1087676184 .stroke-B5{stroke:#45475A;}
-		.d2-1087676184 .stroke-B6{stroke:#313244;}
-		.d2-1087676184 .stroke-AA2{stroke:#f38BA8;}
-		.d2-1087676184 .stroke-AA4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AA5{stroke:#313244;}
-		.d2-1087676184 .stroke-AB4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AB5{stroke:#313244;}
-		.d2-1087676184 .background-color-N1{background-color:#CDD6F4;}
-		.d2-1087676184 .background-color-N2{background-color:#BAC2DE;}
-		.d2-1087676184 .background-color-N3{background-color:#A6ADC8;}
-		.d2-1087676184 .background-color-N4{background-color:#585B70;}
-		.d2-1087676184 .background-color-N5{background-color:#45475A;}
-		.d2-1087676184 .background-color-N6{background-color:#313244;}
-		.d2-1087676184 .background-color-N7{background-color:#1E1E2E;}
-		.d2-1087676184 .background-color-B1{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B2{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B3{background-color:#6C7086;}
-		.d2-1087676184 .background-color-B4{background-color:#585B70;}
-		.d2-1087676184 .background-color-B5{background-color:#45475A;}
-		.d2-1087676184 .background-color-B6{background-color:#313244;}
-		.d2-1087676184 .background-color-AA2{background-color:#f38BA8;}
-		.d2-1087676184 .background-color-AA4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AA5{background-color:#313244;}
-		.d2-1087676184 .background-color-AB4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AB5{background-color:#313244;}
-		.d2-1087676184 .color-N1{color:#CDD6F4;}
-		.d2-1087676184 .color-N2{color:#BAC2DE;}
-		.d2-1087676184 .color-N3{color:#A6ADC8;}
-		.d2-1087676184 .color-N4{color:#585B70;}
-		.d2-1087676184 .color-N5{color:#45475A;}
-		.d2-1087676184 .color-N6{color:#313244;}
-		.d2-1087676184 .color-N7{color:#1E1E2E;}
-		.d2-1087676184 .color-B1{color:#CBA6f7;}
-		.d2-1087676184 .color-B2{color:#CBA6f7;}
-		.d2-1087676184 .color-B3{color:#6C7086;}
-		.d2-1087676184 .color-B4{color:#585B70;}
-		.d2-1087676184 .color-B5{color:#45475A;}
-		.d2-1087676184 .color-B6{color:#313244;}
-		.d2-1087676184 .color-AA2{color:#f38BA8;}
-		.d2-1087676184 .color-AA4{color:#45475A;}
-		.d2-1087676184 .color-AA5{color:#313244;}
-		.d2-1087676184 .color-AB4{color:#45475A;}
-		.d2-1087676184 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}@media screen and (prefers-color-scheme:dark){
-		.d2-1087676184 .fill-N1{fill:#CDD6F4;}
-		.d2-1087676184 .fill-N2{fill:#BAC2DE;}
-		.d2-1087676184 .fill-N3{fill:#A6ADC8;}
-		.d2-1087676184 .fill-N4{fill:#585B70;}
-		.d2-1087676184 .fill-N5{fill:#45475A;}
-		.d2-1087676184 .fill-N6{fill:#313244;}
-		.d2-1087676184 .fill-N7{fill:#1E1E2E;}
-		.d2-1087676184 .fill-B1{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B2{fill:#CBA6f7;}
-		.d2-1087676184 .fill-B3{fill:#6C7086;}
-		.d2-1087676184 .fill-B4{fill:#585B70;}
-		.d2-1087676184 .fill-B5{fill:#45475A;}
-		.d2-1087676184 .fill-B6{fill:#313244;}
-		.d2-1087676184 .fill-AA2{fill:#f38BA8;}
-		.d2-1087676184 .fill-AA4{fill:#45475A;}
-		.d2-1087676184 .fill-AA5{fill:#313244;}
-		.d2-1087676184 .fill-AB4{fill:#45475A;}
-		.d2-1087676184 .fill-AB5{fill:#313244;}
-		.d2-1087676184 .stroke-N1{stroke:#CDD6F4;}
-		.d2-1087676184 .stroke-N2{stroke:#BAC2DE;}
-		.d2-1087676184 .stroke-N3{stroke:#A6ADC8;}
-		.d2-1087676184 .stroke-N4{stroke:#585B70;}
-		.d2-1087676184 .stroke-N5{stroke:#45475A;}
-		.d2-1087676184 .stroke-N6{stroke:#313244;}
-		.d2-1087676184 .stroke-N7{stroke:#1E1E2E;}
-		.d2-1087676184 .stroke-B1{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B2{stroke:#CBA6f7;}
-		.d2-1087676184 .stroke-B3{stroke:#6C7086;}
-		.d2-1087676184 .stroke-B4{stroke:#585B70;}
-		.d2-1087676184 .stroke-B5{stroke:#45475A;}
-		.d2-1087676184 .stroke-B6{stroke:#313244;}
-		.d2-1087676184 .stroke-AA2{stroke:#f38BA8;}
-		.d2-1087676184 .stroke-AA4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AA5{stroke:#313244;}
-		.d2-1087676184 .stroke-AB4{stroke:#45475A;}
-		.d2-1087676184 .stroke-AB5{stroke:#313244;}
-		.d2-1087676184 .background-color-N1{background-color:#CDD6F4;}
-		.d2-1087676184 .background-color-N2{background-color:#BAC2DE;}
-		.d2-1087676184 .background-color-N3{background-color:#A6ADC8;}
-		.d2-1087676184 .background-color-N4{background-color:#585B70;}
-		.d2-1087676184 .background-color-N5{background-color:#45475A;}
-		.d2-1087676184 .background-color-N6{background-color:#313244;}
-		.d2-1087676184 .background-color-N7{background-color:#1E1E2E;}
-		.d2-1087676184 .background-color-B1{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B2{background-color:#CBA6f7;}
-		.d2-1087676184 .background-color-B3{background-color:#6C7086;}
-		.d2-1087676184 .background-color-B4{background-color:#585B70;}
-		.d2-1087676184 .background-color-B5{background-color:#45475A;}
-		.d2-1087676184 .background-color-B6{background-color:#313244;}
-		.d2-1087676184 .background-color-AA2{background-color:#f38BA8;}
-		.d2-1087676184 .background-color-AA4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AA5{background-color:#313244;}
-		.d2-1087676184 .background-color-AB4{background-color:#45475A;}
-		.d2-1087676184 .background-color-AB5{background-color:#313244;}
-		.d2-1087676184 .color-N1{color:#CDD6F4;}
-		.d2-1087676184 .color-N2{color:#BAC2DE;}
-		.d2-1087676184 .color-N3{color:#A6ADC8;}
-		.d2-1087676184 .color-N4{color:#585B70;}
-		.d2-1087676184 .color-N5{color:#45475A;}
-		.d2-1087676184 .color-N6{color:#313244;}
-		.d2-1087676184 .color-N7{color:#1E1E2E;}
-		.d2-1087676184 .color-B1{color:#CBA6f7;}
-		.d2-1087676184 .color-B2{color:#CBA6f7;}
-		.d2-1087676184 .color-B3{color:#6C7086;}
-		.d2-1087676184 .color-B4{color:#585B70;}
-		.d2-1087676184 .color-B5{color:#45475A;}
-		.d2-1087676184 .color-B6{color:#313244;}
-		.d2-1087676184 .color-AA2{color:#f38BA8;}
-		.d2-1087676184 .color-AA4{color:#45475A;}
-		.d2-1087676184 .color-AA5{color:#313244;}
-		.d2-1087676184 .color-AB4{color:#45475A;}
-		.d2-1087676184 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-1087676184);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-1087676184);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-1087676184);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}}]]></style><g class="dmF1bHQ= tool"><g class="shape" ><rect x="1066.000000" y="57.000000" width="292.000000" height="140.000000" rx="8.000000" fill="#1f6f5c" class=" stroke-B1" style="stroke-width:2;" /></g><text x="1212.000000" y="77.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:15px"><tspan x="1212.000000" dy="0.000000">HashiCorp Vault</tspan><tspan x="1212.000000" dy="17.000000">vault.factus.dk</tspan></text></g><g class="bG9hZGVy tool"><g class="shape" ><rect x="874.000000" y="368.000000" width="289.000000" height="152.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1018.500000" y="388.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">scripts/homelab-env.sh</text></g><g class="dG9mdQ== tool"><g class="shape" ><rect x="164.000000" y="691.000000" width="1138.000000" height="265.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="733.000000" y="711.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">OpenTofu — existence</text></g><g class="YW5zaWJsZQ== tool"><g class="shape" ><rect x="668.000000" y="1342.000000" width="776.000000" height="197.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1056.000000" y="1362.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Ansible — configuration</text></g><g class="Zmx1eA== tool"><g class="shape" ><rect x="12.000000" y="1347.000000" width="541.000000" height="173.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="282.500000" y="1367.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Flux — the cluster</text></g><g class="bmFzcmVwbw== tool"><g class="shape" ><rect x="1378.000000" y="12.000000" width="536.000000" height="185.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1646.000000" y="32.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">FactusConsulting/nas</text></g><g class="c2VhbQ== warn"><g class="shape" ><rect x="1023.000000" y="1091.000000" width="325.000000" height="121.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1185.500000" y="1125.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1185.500000" dy="0.000000">THE SEAM: cloud-init is boot-time only.</tspan><tspan x="1185.500000" dy="12.666667"> </tspan><tspan x="1185.500000" dy="12.666667">user_data is ForceNew and carries ignore_changes,</tspan><tspan x="1185.500000" dy="12.666667">so editing a template does NOT touch a running host.</tspan><tspan x="1185.500000" dy="12.666667">It only matters at rebuild. Change a live machine</tspan><tspan x="1185.500000" dy="12.666667">through Ansible — always.</tspan></text></g><g class="bm93aGVyZQ== warn"><g class="shape" ><rect x="1183.000000" y="368.000000" width="334.000000" height="133.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1350.000000" y="402.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1350.000000" dy="0.000000">Where secrets must NOT go — all three hit in one day:</tspan><tspan x="1350.000000" dy="12.571429"> </tspan><tspan x="1350.000000" dy="12.571429">· a saved `tofu plan -out` file — a zip holding state</tspan><tspan x="1350.000000" dy="12.571429">  and every variable in cleartext (PR #640)</tspan><tspan x="1350.000000" dy="12.571429">· container Config.Env — readable via docker inspect</tspan><tspan x="1350.000000" dy="12.571429">· a GitHub secret — rotates independently of Vault,</tspan><tspan x="1350.000000" dy="12.571429">  so the nightly eventually reports a stale token as drift</tspan></text></g><g class="dmF1bHQubm90ZQ=="><g class="shape" ></g><text x="1212.000000" y="119.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:12px"><tspan x="1212.000000" dy="0.000000">The only home for a secret.</tspan><tspan x="1212.000000" dy="13.333333">Everything below reads from here;</tspan><tspan x="1212.000000" dy="13.333333">nothing writes a secret anywhere else.</tspan></text></g><g class="bG9hZGVyLm5vdGU="><g class="shape" ></g><text x="1018.500000" y="430.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1018.500000" dy="0.000000">Vault first, 1Password as break-glass.</tspan><tspan x="1018.500000" dy="13.000000">Exports TF_VAR_* for one command.</tspan><tspan x="1018.500000" dy="13.000000">New credentials are `optional` — a</tspan><tspan x="1018.500000" dy="13.000000">required one breaks unrelated stacks.</tspan></text></g><g class="dG9mdS5h thing"><g class="shape" ><rect x="214.000000" y="741.000000" width="192.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="310.000000" y="775.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="310.000000" dy="0.000000">tofu/proxmox-k8scluster,</tspan><tspan x="310.000000" dy="13.333333">ai-model-host, openclaw, …</tspan><tspan x="310.000000" dy="13.333333">VMs on the hypervisors</tspan></text></g><g class="dG9mdS5i thing"><g class="shape" ><rect x="426.000000" y="747.000000" width="214.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="533.000000" y="781.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="533.000000" dy="0.000000">tofu/cloudflare</tspan><tspan x="533.000000" dy="14.000000">the DNS zones and their records</tspan></text></g><g class="dG9mdS5j thing"><g class="shape" ><rect x="660.000000" y="753.000000" width="191.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="755.500000" y="787.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="755.500000" dy="0.000000">tofu/netbird</tspan><tspan x="755.500000" dy="14.000000">groups, policies, setup keys</tspan></text></g><g class="dG9mdS5k thing"><g class="shape" ><rect x="871.000000" y="753.000000" width="150.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="946.000000" y="787.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="946.000000" dy="0.000000">tofu/hetzner-watch</tspan><tspan x="946.000000" dy="14.000000">watch1, its firewall</tspan></text></g><g class="dG9mdS5ub3Rl"><g class="shape" ></g><text x="1146.500000" y="781.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1146.500000" dy="0.000000">Creates and destroys. Does NOT configure</tspan><tspan x="1146.500000" dy="14.000000">a running host — see the seam below.</tspan></text></g><g class="YW5zaWJsZS5iYXNl thing"><g class="shape" ><rect x="718.000000" y="1392.000000" width="232.000000" height="97.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="834.000000" y="1426.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="834.000000" dy="0.000000">roles/baseline</tspan><tspan x="834.000000" dy="13.000000">what every host gets:</tspan><tspan x="834.000000" dy="13.000000">upgrades, logs, metrics, mgmt key,</tspan><tspan x="834.000000" dy="13.000000">watchdog, NetBird agent</tspan></text></g><g class="YW5zaWJsZS5hcHA= thing"><g class="shape" ><rect x="970.000000" y="1398.000000" width="214.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1077.000000" y="1432.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1077.000000" dy="0.000000">playbooks/*</tspan><tspan x="1077.000000" dy="13.333333">llm, openclaw, pihole,</tspan><tspan x="1077.000000" dy="13.333333">proxmox, netbird, maintenance</tspan></text></g><g class="YW5zaWJsZS5pbnY= thing"><g class="shape" ><rect x="1204.000000" y="1404.000000" width="190.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1299.000000" y="1438.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1299.000000" dy="0.000000">inventory/</tspan><tspan x="1299.000000" dy="14.000000">groups decide what applies</tspan></text></g><g class="Zmx1eC5h thing"><g class="shape" ><rect x="62.000000" y="1397.000000" width="150.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="137.000000" y="1431.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="137.000000" dy="0.000000">flux-home repo</tspan><tspan x="137.000000" dy="14.000000">reconciles homek8s</tspan></text></g><g class="Zmx1eC5i thing"><g class="shape" ><rect x="232.000000" y="1397.000000" width="136.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="300.000000" y="1431.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="300.000000" dy="0.000000">netbird-operator</tspan><tspan x="300.000000" dy="14.000000">+ ClusterProxy</tspan></text></g><g class="Zmx1eC5ub3Rl"><g class="shape" ></g><text x="445.500000" y="1431.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="445.500000" dy="0.000000">Git is the desired state.</tspan><tspan x="445.500000" dy="14.000000">kubectl apply is drift.</tspan></text></g><g class="bmFzcmVwby5h thing"><g class="shape" ><rect x="1428.000000" y="62.000000" width="221.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1538.500000" y="96.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1538.500000" dy="0.000000">docker compose on the Synology</tspan><tspan x="1538.500000" dy="13.333333">root stack + seaweedfs +</tspan><tspan x="1538.500000" dy="13.333333">netbird + ghost</tspan></text></g><g class="bmFzcmVwby5ub3Rl"><g class="shape" ></g><text x="1766.500000" y="96.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1766.500000" dy="0.000000">Its own repo because DSM has no apt</tspan><tspan x="1766.500000" dy="13.333333">and ships Python 3.8 — below Ansible&#39;s</tspan><tspan x="1766.500000" dy="13.333333">floor, so no module runs there at all.</tspan></text></g><g class="KHZhdWx0IC0mZ3Q7IGxvYWRlcilbMF0="><marker id="mk-d2-1087676184-3488378134" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B1" stroke-width="2" /> </marker><path d="M 1163.333008 199.000000 L 1163.333008 227.000000 S 1163.333008 237.000000 1153.333008 237.000000 L 1029.000000 237.000000 S 1019.000000 237.000000 1019.000000 247.000000 L 1019.000000 364.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="1046.000000" y="243.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">read at run time</text></g><g class="KGxvYWRlciAtJmd0OyB0b2Z1KVswXQ=="><path d="M 970.833008 522.000000 L 970.833008 687.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="970.500000" y="611.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">TF_VAR_*</text></g><g class="KGxvYWRlciAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 1067.166016 522.000000 L 1067.166016 550.000000 S 1067.166016 560.000000 1077.166016 560.000000 L 1400.000000 560.000000 S 1410.000000 560.000000 1410.000000 570.000000 L 1410.000000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="1410.000000" y="765.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">vault lookup in group_vars</text></g><g class="KHRvZnUuYSAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 310.000000 828.000000 L 310.000000 991.000000 S 310.000000 1001.000000 320.000000 1001.000000 L 539.416016 1001.000000 S 549.416016 1001.000000 549.416016 1011.000000 L 549.416016 1292.000000 S 549.416016 1302.000000 559.416016 1302.000000 L 787.500000 1302.000000 S 797.500000 1302.000000 797.500000 1312.000000 L 797.500000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /><text x="549.500000" y="1086.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px"><tspan x="549.500000" dy="0.000000">host exists →</tspan><tspan x="549.500000" dy="18.500000">Ansible configures it</tspan></text></g><g class="KHRvZnUuZCAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 946.000000 828.000000 L 946.000000 1041.000000 S 946.000000 1051.000000 956.000000 1051.000000 L 972.500000 1051.000000 S 982.500000 1051.000000 982.500000 1061.000000 L 982.500000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-1087676184-3488378134)" mask="url(#d2-1087676184)" /></g><g class="KHRvZnUuYyAtJmd0OyBhbnNpYmxlKVswXQ=="><marker id="mk-d2-1087676184-2177206569" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B2" stroke-width="2" /> </marker><path d="M 787.333008 828.000000 L 787.333008 1242.000000 S 787.333008 1252.000000 797.333008 1252.000000 L 916.833008 1252.000000 S 926.833008 1252.000000 926.833008 1262.000000 L 926.833008 1338.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /><text x="787.000000" y="1159.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">setup key via Vault</text></g><g class="KHRvZnUuYyAtJmd0OyBmbHV4LmIpWzBd"><path d="M 723.666016 828.000000 L 723.666016 856.000000 S 723.666016 866.000000 713.666016 866.000000 L 310.000000 866.000000 S 300.000000 866.000000 300.000000 876.000000 L 300.000000 1393.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /><text x="300.500000" y="905.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">operator PAT via Vault</text></g><g class="KHRvZnUgLSZndDsgc2VhbSlbMF0="><path d="M 1186.000000 958.000000 L 1186.000000 1087.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /></g><g class="KHNlYW0gLSZndDsgYW5zaWJsZSlbMF0="><path d="M 1185.500000 1214.000000 L 1185.500000 1338.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1087676184-2177206569)" mask="url(#d2-1087676184)" /></g><g class="KHZhdWx0IC0mZ3Q7IG5vd2hlcmUpWzBd"><marker id="mk-d2-1087676184-2765316440" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" fill="#8a6410" class="connection" stroke-width="2" /> </marker><path d="M 1260.666016 199.000000 L 1260.666016 364.000000" stroke="#8a6410" fill="none" class="connection" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-1087676184-2765316440)" mask="url(#d2-1087676184)" /><text x="1261.000000" y="288.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">never</text></g><mask id="d2-1087676184" maskUnits="userSpaceOnUse" x="-89" y="-89" width="2104" height="1729">
-<rect x="-89" y="-89" width="2104" height="1729" fill="white"></rect>
-<rect x="991.000000" y="227.000000" width="110" height="21" fill="black"></rect>
-<rect x="937.000000" y="595.000000" width="67" height="21" fill="black"></rect>
-<rect x="1320.000000" y="749.000000" width="180" height="21" fill="black"></rect>
-<rect x="481.000000" y="1070.000000" width="137" height="37" fill="black"></rect>
-<rect x="723.000000" y="1143.000000" width="128" height="21" fill="black"></rect>
+		.d2-463989276 .fill-N1{fill:#CDD6F4;}
+		.d2-463989276 .fill-N2{fill:#BAC2DE;}
+		.d2-463989276 .fill-N3{fill:#A6ADC8;}
+		.d2-463989276 .fill-N4{fill:#585B70;}
+		.d2-463989276 .fill-N5{fill:#45475A;}
+		.d2-463989276 .fill-N6{fill:#313244;}
+		.d2-463989276 .fill-N7{fill:#1E1E2E;}
+		.d2-463989276 .fill-B1{fill:#CBA6f7;}
+		.d2-463989276 .fill-B2{fill:#CBA6f7;}
+		.d2-463989276 .fill-B3{fill:#6C7086;}
+		.d2-463989276 .fill-B4{fill:#585B70;}
+		.d2-463989276 .fill-B5{fill:#45475A;}
+		.d2-463989276 .fill-B6{fill:#313244;}
+		.d2-463989276 .fill-AA2{fill:#f38BA8;}
+		.d2-463989276 .fill-AA4{fill:#45475A;}
+		.d2-463989276 .fill-AA5{fill:#313244;}
+		.d2-463989276 .fill-AB4{fill:#45475A;}
+		.d2-463989276 .fill-AB5{fill:#313244;}
+		.d2-463989276 .stroke-N1{stroke:#CDD6F4;}
+		.d2-463989276 .stroke-N2{stroke:#BAC2DE;}
+		.d2-463989276 .stroke-N3{stroke:#A6ADC8;}
+		.d2-463989276 .stroke-N4{stroke:#585B70;}
+		.d2-463989276 .stroke-N5{stroke:#45475A;}
+		.d2-463989276 .stroke-N6{stroke:#313244;}
+		.d2-463989276 .stroke-N7{stroke:#1E1E2E;}
+		.d2-463989276 .stroke-B1{stroke:#CBA6f7;}
+		.d2-463989276 .stroke-B2{stroke:#CBA6f7;}
+		.d2-463989276 .stroke-B3{stroke:#6C7086;}
+		.d2-463989276 .stroke-B4{stroke:#585B70;}
+		.d2-463989276 .stroke-B5{stroke:#45475A;}
+		.d2-463989276 .stroke-B6{stroke:#313244;}
+		.d2-463989276 .stroke-AA2{stroke:#f38BA8;}
+		.d2-463989276 .stroke-AA4{stroke:#45475A;}
+		.d2-463989276 .stroke-AA5{stroke:#313244;}
+		.d2-463989276 .stroke-AB4{stroke:#45475A;}
+		.d2-463989276 .stroke-AB5{stroke:#313244;}
+		.d2-463989276 .background-color-N1{background-color:#CDD6F4;}
+		.d2-463989276 .background-color-N2{background-color:#BAC2DE;}
+		.d2-463989276 .background-color-N3{background-color:#A6ADC8;}
+		.d2-463989276 .background-color-N4{background-color:#585B70;}
+		.d2-463989276 .background-color-N5{background-color:#45475A;}
+		.d2-463989276 .background-color-N6{background-color:#313244;}
+		.d2-463989276 .background-color-N7{background-color:#1E1E2E;}
+		.d2-463989276 .background-color-B1{background-color:#CBA6f7;}
+		.d2-463989276 .background-color-B2{background-color:#CBA6f7;}
+		.d2-463989276 .background-color-B3{background-color:#6C7086;}
+		.d2-463989276 .background-color-B4{background-color:#585B70;}
+		.d2-463989276 .background-color-B5{background-color:#45475A;}
+		.d2-463989276 .background-color-B6{background-color:#313244;}
+		.d2-463989276 .background-color-AA2{background-color:#f38BA8;}
+		.d2-463989276 .background-color-AA4{background-color:#45475A;}
+		.d2-463989276 .background-color-AA5{background-color:#313244;}
+		.d2-463989276 .background-color-AB4{background-color:#45475A;}
+		.d2-463989276 .background-color-AB5{background-color:#313244;}
+		.d2-463989276 .color-N1{color:#CDD6F4;}
+		.d2-463989276 .color-N2{color:#BAC2DE;}
+		.d2-463989276 .color-N3{color:#A6ADC8;}
+		.d2-463989276 .color-N4{color:#585B70;}
+		.d2-463989276 .color-N5{color:#45475A;}
+		.d2-463989276 .color-N6{color:#313244;}
+		.d2-463989276 .color-N7{color:#1E1E2E;}
+		.d2-463989276 .color-B1{color:#CBA6f7;}
+		.d2-463989276 .color-B2{color:#CBA6f7;}
+		.d2-463989276 .color-B3{color:#6C7086;}
+		.d2-463989276 .color-B4{color:#585B70;}
+		.d2-463989276 .color-B5{color:#45475A;}
+		.d2-463989276 .color-B6{color:#313244;}
+		.d2-463989276 .color-AA2{color:#f38BA8;}
+		.d2-463989276 .color-AA4{color:#45475A;}
+		.d2-463989276 .color-AA5{color:#313244;}
+		.d2-463989276 .color-AB4{color:#45475A;}
+		.d2-463989276 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-463989276);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-463989276);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-463989276);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}@media screen and (prefers-color-scheme:dark){
+		.d2-463989276 .fill-N1{fill:#CDD6F4;}
+		.d2-463989276 .fill-N2{fill:#BAC2DE;}
+		.d2-463989276 .fill-N3{fill:#A6ADC8;}
+		.d2-463989276 .fill-N4{fill:#585B70;}
+		.d2-463989276 .fill-N5{fill:#45475A;}
+		.d2-463989276 .fill-N6{fill:#313244;}
+		.d2-463989276 .fill-N7{fill:#1E1E2E;}
+		.d2-463989276 .fill-B1{fill:#CBA6f7;}
+		.d2-463989276 .fill-B2{fill:#CBA6f7;}
+		.d2-463989276 .fill-B3{fill:#6C7086;}
+		.d2-463989276 .fill-B4{fill:#585B70;}
+		.d2-463989276 .fill-B5{fill:#45475A;}
+		.d2-463989276 .fill-B6{fill:#313244;}
+		.d2-463989276 .fill-AA2{fill:#f38BA8;}
+		.d2-463989276 .fill-AA4{fill:#45475A;}
+		.d2-463989276 .fill-AA5{fill:#313244;}
+		.d2-463989276 .fill-AB4{fill:#45475A;}
+		.d2-463989276 .fill-AB5{fill:#313244;}
+		.d2-463989276 .stroke-N1{stroke:#CDD6F4;}
+		.d2-463989276 .stroke-N2{stroke:#BAC2DE;}
+		.d2-463989276 .stroke-N3{stroke:#A6ADC8;}
+		.d2-463989276 .stroke-N4{stroke:#585B70;}
+		.d2-463989276 .stroke-N5{stroke:#45475A;}
+		.d2-463989276 .stroke-N6{stroke:#313244;}
+		.d2-463989276 .stroke-N7{stroke:#1E1E2E;}
+		.d2-463989276 .stroke-B1{stroke:#CBA6f7;}
+		.d2-463989276 .stroke-B2{stroke:#CBA6f7;}
+		.d2-463989276 .stroke-B3{stroke:#6C7086;}
+		.d2-463989276 .stroke-B4{stroke:#585B70;}
+		.d2-463989276 .stroke-B5{stroke:#45475A;}
+		.d2-463989276 .stroke-B6{stroke:#313244;}
+		.d2-463989276 .stroke-AA2{stroke:#f38BA8;}
+		.d2-463989276 .stroke-AA4{stroke:#45475A;}
+		.d2-463989276 .stroke-AA5{stroke:#313244;}
+		.d2-463989276 .stroke-AB4{stroke:#45475A;}
+		.d2-463989276 .stroke-AB5{stroke:#313244;}
+		.d2-463989276 .background-color-N1{background-color:#CDD6F4;}
+		.d2-463989276 .background-color-N2{background-color:#BAC2DE;}
+		.d2-463989276 .background-color-N3{background-color:#A6ADC8;}
+		.d2-463989276 .background-color-N4{background-color:#585B70;}
+		.d2-463989276 .background-color-N5{background-color:#45475A;}
+		.d2-463989276 .background-color-N6{background-color:#313244;}
+		.d2-463989276 .background-color-N7{background-color:#1E1E2E;}
+		.d2-463989276 .background-color-B1{background-color:#CBA6f7;}
+		.d2-463989276 .background-color-B2{background-color:#CBA6f7;}
+		.d2-463989276 .background-color-B3{background-color:#6C7086;}
+		.d2-463989276 .background-color-B4{background-color:#585B70;}
+		.d2-463989276 .background-color-B5{background-color:#45475A;}
+		.d2-463989276 .background-color-B6{background-color:#313244;}
+		.d2-463989276 .background-color-AA2{background-color:#f38BA8;}
+		.d2-463989276 .background-color-AA4{background-color:#45475A;}
+		.d2-463989276 .background-color-AA5{background-color:#313244;}
+		.d2-463989276 .background-color-AB4{background-color:#45475A;}
+		.d2-463989276 .background-color-AB5{background-color:#313244;}
+		.d2-463989276 .color-N1{color:#CDD6F4;}
+		.d2-463989276 .color-N2{color:#BAC2DE;}
+		.d2-463989276 .color-N3{color:#A6ADC8;}
+		.d2-463989276 .color-N4{color:#585B70;}
+		.d2-463989276 .color-N5{color:#45475A;}
+		.d2-463989276 .color-N6{color:#313244;}
+		.d2-463989276 .color-N7{color:#1E1E2E;}
+		.d2-463989276 .color-B1{color:#CBA6f7;}
+		.d2-463989276 .color-B2{color:#CBA6f7;}
+		.d2-463989276 .color-B3{color:#6C7086;}
+		.d2-463989276 .color-B4{color:#585B70;}
+		.d2-463989276 .color-B5{color:#45475A;}
+		.d2-463989276 .color-B6{color:#313244;}
+		.d2-463989276 .color-AA2{color:#f38BA8;}
+		.d2-463989276 .color-AA4{color:#45475A;}
+		.d2-463989276 .color-AA5{color:#313244;}
+		.d2-463989276 .color-AB4{color:#45475A;}
+		.d2-463989276 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-463989276);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-463989276);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-463989276);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-463989276);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-463989276);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}}]]></style><g class="dmF1bHQ= tool"><g class="shape" ><rect x="1106.000000" y="57.000000" width="292.000000" height="140.000000" rx="8.000000" fill="#1f6f5c" class=" stroke-B1" style="stroke-width:2;" /></g><text x="1252.000000" y="77.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:15px"><tspan x="1252.000000" dy="0.000000">HashiCorp Vault</tspan><tspan x="1252.000000" dy="17.000000">vault.factus.dk</tspan></text></g><g class="bG9hZGVy tool"><g class="shape" ><rect x="915.000000" y="368.000000" width="289.000000" height="152.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1059.500000" y="388.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">scripts/homelab-env.sh</text></g><g class="dG9mdQ== tool"><g class="shape" ><rect x="164.000000" y="691.000000" width="1203.000000" height="265.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="765.500000" y="711.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">OpenTofu — existence</text></g><g class="YW5zaWJsZQ== tool"><g class="shape" ><rect x="700.000000" y="1342.000000" width="776.000000" height="197.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1088.000000" y="1362.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Ansible — configuration</text></g><g class="Zmx1eA== tool"><g class="shape" ><rect x="12.000000" y="1347.000000" width="541.000000" height="173.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="282.500000" y="1367.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">Flux — the cluster</text></g><g class="bmFzcmVwbw== tool"><g class="shape" ><rect x="1418.000000" y="12.000000" width="536.000000" height="185.000000" rx="8.000000" class=" stroke-B1 fill-B4" style="stroke-width:2;" /></g><text x="1686.000000" y="32.000000" class="text fill-N1" style="text-anchor:middle;font-size:15px">FactusConsulting/nas</text></g><g class="c2VhbQ== warn"><g class="shape" ><rect x="1056.000000" y="1091.000000" width="325.000000" height="121.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1218.500000" y="1125.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1218.500000" dy="0.000000">THE SEAM: cloud-init is boot-time only.</tspan><tspan x="1218.500000" dy="12.666667"> </tspan><tspan x="1218.500000" dy="12.666667">user_data is ForceNew and carries ignore_changes,</tspan><tspan x="1218.500000" dy="12.666667">so editing a template does NOT touch a running host.</tspan><tspan x="1218.500000" dy="12.666667">It only matters at rebuild. Change a live machine</tspan><tspan x="1218.500000" dy="12.666667">through Ansible — always.</tspan></text></g><g class="bm93aGVyZQ== warn"><g class="shape" ><rect x="1224.000000" y="368.000000" width="334.000000" height="133.000000" class=" stroke-B1 fill-B6" style="stroke-width:2;" /></g><text x="1391.000000" y="402.500000" fill="#8a6410" class="text-bold" style="text-anchor:middle;font-size:12px"><tspan x="1391.000000" dy="0.000000">Where secrets must NOT go — all three hit in one day:</tspan><tspan x="1391.000000" dy="12.571429"> </tspan><tspan x="1391.000000" dy="12.571429">· a saved `tofu plan -out` file — a zip holding state</tspan><tspan x="1391.000000" dy="12.571429">  and every variable in cleartext (PR #640)</tspan><tspan x="1391.000000" dy="12.571429">· container Config.Env — readable via docker inspect</tspan><tspan x="1391.000000" dy="12.571429">· a GitHub secret — rotates independently of Vault,</tspan><tspan x="1391.000000" dy="12.571429">  so the nightly eventually reports a stale token as drift</tspan></text></g><g class="dmF1bHQubm90ZQ=="><g class="shape" ></g><text x="1252.000000" y="119.000000" fill="#ffffff" class="text" style="text-anchor:middle;font-size:12px"><tspan x="1252.000000" dy="0.000000">The only home for a secret.</tspan><tspan x="1252.000000" dy="13.333333">Everything below reads from here;</tspan><tspan x="1252.000000" dy="13.333333">nothing writes a secret anywhere else.</tspan></text></g><g class="bG9hZGVyLm5vdGU="><g class="shape" ></g><text x="1059.500000" y="430.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1059.500000" dy="0.000000">Vault first, 1Password as break-glass.</tspan><tspan x="1059.500000" dy="13.000000">Exports TF_VAR_* for one command.</tspan><tspan x="1059.500000" dy="13.000000">New credentials are `optional` — a</tspan><tspan x="1059.500000" dy="13.000000">required one breaks unrelated stacks.</tspan></text></g><g class="dG9mdS5h thing"><g class="shape" ><rect x="214.000000" y="741.000000" width="192.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="310.000000" y="775.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="310.000000" dy="0.000000">tofu/proxmox-k8scluster,</tspan><tspan x="310.000000" dy="13.333333">ai-model-host, openclaw, …</tspan><tspan x="310.000000" dy="13.333333">VMs on the hypervisors</tspan></text></g><g class="dG9mdS5i thing"><g class="shape" ><rect x="426.000000" y="747.000000" width="214.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="533.000000" y="781.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="533.000000" dy="0.000000">tofu/cloudflare</tspan><tspan x="533.000000" dy="14.000000">the DNS zones and their records</tspan></text></g><g class="dG9mdS5j thing"><g class="shape" ><rect x="660.000000" y="753.000000" width="191.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="755.500000" y="787.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="755.500000" dy="0.000000">tofu/netbird</tspan><tspan x="755.500000" dy="14.000000">groups, policies, setup keys</tspan></text></g><g class="dG9mdS5k thing"><g class="shape" ><rect x="871.000000" y="753.000000" width="215.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="978.500000" y="787.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="978.500000" dy="0.000000">tofu/hetzner-watch</tspan><tspan x="978.500000" dy="14.000000">tear-down of the retired watch1</tspan></text></g><g class="dG9mdS5ub3Rl"><g class="shape" ></g><text x="1211.500000" y="781.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1211.500000" dy="0.000000">Creates and destroys. Does NOT configure</tspan><tspan x="1211.500000" dy="14.000000">a running host — see the seam below.</tspan></text></g><g class="YW5zaWJsZS5iYXNl thing"><g class="shape" ><rect x="750.000000" y="1392.000000" width="232.000000" height="97.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="866.000000" y="1426.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="866.000000" dy="0.000000">roles/baseline</tspan><tspan x="866.000000" dy="13.000000">what every host gets:</tspan><tspan x="866.000000" dy="13.000000">upgrades, logs, metrics, mgmt key,</tspan><tspan x="866.000000" dy="13.000000">watchdog, NetBird agent</tspan></text></g><g class="YW5zaWJsZS5hcHA= thing"><g class="shape" ><rect x="1002.000000" y="1398.000000" width="214.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1109.000000" y="1432.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1109.000000" dy="0.000000">playbooks/*</tspan><tspan x="1109.000000" dy="13.333333">llm, openclaw, pihole,</tspan><tspan x="1109.000000" dy="13.333333">proxmox, netbird, maintenance</tspan></text></g><g class="YW5zaWJsZS5pbnY= thing"><g class="shape" ><rect x="1236.000000" y="1404.000000" width="190.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1331.000000" y="1438.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1331.000000" dy="0.000000">inventory/</tspan><tspan x="1331.000000" dy="14.000000">groups decide what applies</tspan></text></g><g class="Zmx1eC5h thing"><g class="shape" ><rect x="62.000000" y="1397.000000" width="150.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="137.000000" y="1431.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="137.000000" dy="0.000000">flux-home repo</tspan><tspan x="137.000000" dy="14.000000">reconciles homek8s</tspan></text></g><g class="Zmx1eC5i thing"><g class="shape" ><rect x="232.000000" y="1397.000000" width="136.000000" height="73.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="300.000000" y="1431.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="300.000000" dy="0.000000">netbird-operator</tspan><tspan x="300.000000" dy="14.000000">+ ClusterProxy</tspan></text></g><g class="Zmx1eC5ub3Rl"><g class="shape" ></g><text x="445.500000" y="1431.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="445.500000" dy="0.000000">Git is the desired state.</tspan><tspan x="445.500000" dy="14.000000">kubectl apply is drift.</tspan></text></g><g class="bmFzcmVwby5h thing"><g class="shape" ><rect x="1468.000000" y="62.000000" width="221.000000" height="85.000000" class=" stroke-B1 fill-B5" style="stroke-width:2;" /></g><text x="1578.500000" y="96.500000" class="text-bold fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1578.500000" dy="0.000000">docker compose on the Synology</tspan><tspan x="1578.500000" dy="13.333333">root stack + seaweedfs +</tspan><tspan x="1578.500000" dy="13.333333">netbird + ghost</tspan></text></g><g class="bmFzcmVwby5ub3Rl"><g class="shape" ></g><text x="1806.500000" y="96.000000" class="text fill-N1" style="text-anchor:middle;font-size:12px"><tspan x="1806.500000" dy="0.000000">Its own repo because DSM has no apt</tspan><tspan x="1806.500000" dy="13.333333">and ships Python 3.8 — below Ansible&#39;s</tspan><tspan x="1806.500000" dy="13.333333">floor, so no module runs there at all.</tspan></text></g><g class="KHZhdWx0IC0mZ3Q7IGxvYWRlcilbMF0="><marker id="mk-d2-463989276-3488378134" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B1" stroke-width="2" /> </marker><path d="M 1203.958008 199.000000 L 1203.958008 227.000000 S 1203.958008 237.000000 1193.958008 237.000000 L 1069.625000 237.000000 S 1059.625000 237.000000 1059.625000 247.000000 L 1059.625000 364.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-463989276-3488378134)" mask="url(#d2-463989276)" /><text x="1086.000000" y="243.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">read at run time</text></g><g class="KGxvYWRlciAtJmd0OyB0b2Z1KVswXQ=="><path d="M 1011.458008 522.000000 L 1011.458008 687.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-463989276-3488378134)" mask="url(#d2-463989276)" /><text x="1011.500000" y="611.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">TF_VAR_*</text></g><g class="KGxvYWRlciAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 1107.791016 522.000000 L 1107.791016 550.000000 S 1107.791016 560.000000 1117.791016 560.000000 L 1465.000000 560.000000 S 1475.000000 560.000000 1475.000000 570.000000 L 1475.000000 1242.000000 S 1475.000000 1252.000000 1465.000000 1252.000000 L 1357.333008 1252.000000 S 1347.333008 1252.000000 1347.333008 1262.000000 L 1347.333008 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-463989276-3488378134)" mask="url(#d2-463989276)" /><text x="1475.000000" y="817.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">vault lookup in group_vars</text></g><g class="KHRvZnUuYSAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 310.000000 828.000000 L 310.000000 991.000000 S 310.000000 1001.000000 320.000000 1001.000000 L 539.416016 1001.000000 S 549.416016 1001.000000 549.416016 1011.000000 L 549.416016 1292.000000 S 549.416016 1302.000000 559.416016 1302.000000 L 820.000000 1302.000000 S 830.000000 1302.000000 830.000000 1312.000000 L 830.000000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-463989276-3488378134)" mask="url(#d2-463989276)" /><text x="549.500000" y="1102.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px"><tspan x="549.500000" dy="0.000000">host exists →</tspan><tspan x="549.500000" dy="18.500000">Ansible configures it</tspan></text></g><g class="KHRvZnUuZCAtJmd0OyBhbnNpYmxlKVswXQ=="><path d="M 978.500000 828.000000 L 978.500000 1041.000000 S 978.500000 1051.000000 988.500000 1051.000000 L 1005.000000 1051.000000 S 1015.000000 1051.000000 1015.000000 1061.000000 L 1015.000000 1338.000000" fill="none" class="connection stroke-B1" style="stroke-width:2;" marker-end="url(#mk-d2-463989276-3488378134)" mask="url(#d2-463989276)" /></g><g class="KHRvZnUuYyAtJmd0OyBhbnNpYmxlKVswXQ=="><marker id="mk-d2-463989276-2177206569" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" class="connection fill-B2" stroke-width="2" /> </marker><path d="M 787.333008 828.000000 L 787.333008 1242.000000 S 787.333008 1252.000000 797.333008 1252.000000 L 949.333008 1252.000000 S 959.333008 1252.000000 959.333008 1262.000000 L 959.333008 1338.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-463989276-2177206569)" mask="url(#d2-463989276)" /><text x="787.000000" y="1176.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">setup key via Vault</text></g><g class="KHRvZnUuYyAtJmd0OyBmbHV4LmIpWzBd"><path d="M 723.666016 828.000000 L 723.666016 856.000000 S 723.666016 866.000000 713.666016 866.000000 L 310.000000 866.000000 S 300.000000 866.000000 300.000000 876.000000 L 300.000000 1393.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:6.000000,5.919384;" marker-end="url(#mk-d2-463989276-2177206569)" mask="url(#d2-463989276)" /><text x="300.500000" y="905.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">operator PAT via Vault</text></g><g class="KHRvZnUgLSZndDsgc2VhbSlbMF0="><path d="M 1218.500000 958.000000 L 1218.500000 1087.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-463989276-2177206569)" mask="url(#d2-463989276)" /></g><g class="KHNlYW0gLSZndDsgYW5zaWJsZSlbMF0="><path d="M 1218.000000 1214.000000 L 1218.000000 1338.000000" fill="none" class="connection stroke-B2" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-463989276-2177206569)" mask="url(#d2-463989276)" /></g><g class="KHZhdWx0IC0mZ3Q7IG5vd2hlcmUpWzBd"><marker id="mk-d2-463989276-2765316440" markerWidth="10.000000" markerHeight="12.000000" refX="7.000000" refY="6.000000" viewBox="0.000000 0.000000 10.000000 12.000000" orient="auto" markerUnits="userSpaceOnUse"> <polygon points="0.000000,0.000000 10.000000,6.000000 0.000000,12.000000" fill="#8a6410" class="connection" stroke-width="2" /> </marker><path d="M 1301.291016 199.000000 L 1301.291016 364.000000" stroke="#8a6410" fill="none" class="connection" style="stroke-width:2;stroke-dasharray:8.000000,7.892511;" marker-end="url(#mk-d2-463989276-2765316440)" mask="url(#d2-463989276)" /><text x="1301.000000" y="288.000000" class="text-italic fill-N2" style="text-anchor:middle;font-size:16px">never</text></g><mask id="d2-463989276" maskUnits="userSpaceOnUse" x="-89" y="-89" width="2144" height="1729">
+<rect x="-89" y="-89" width="2144" height="1729" fill="white"></rect>
+<rect x="1031.000000" y="227.000000" width="110" height="21" fill="black"></rect>
+<rect x="978.000000" y="595.000000" width="67" height="21" fill="black"></rect>
+<rect x="1385.000000" y="801.000000" width="180" height="21" fill="black"></rect>
+<rect x="481.000000" y="1086.000000" width="137" height="37" fill="black"></rect>
+<rect x="723.000000" y="1160.000000" width="128" height="21" fill="black"></rect>
 <rect x="225.000000" y="889.000000" width="151" height="21" fill="black"></rect>
-<rect x="1240.000000" y="272.000000" width="42" height="21" fill="black"></rect>
+<rect x="1280.000000" y="272.000000" width="42" height="21" fill="black"></rect>
 </mask></svg></svg>
diff --git a/docs/estate-overview.md b/docs/estate-overview.md
index 32a19017..be21d489 100644
--- a/docs/estate-overview.md
+++ b/docs/estate-overview.md
@@ -130,33 +130,10 @@ log shipping.
 
 ## Outside the estate
 
-| Host | Address | Purpose |
-|---|---|---|
-| watch1 | `watch1.netbird.cloud` | External vantage point — Hetzner cx23, Falkenstein |
-
-The only host that is not here. Everything that watches the estate otherwise
-runs inside it, so the one condition it cannot report is the estate's total
-absence — which happened on 2026-07-21, when pve5 and pve6 fell together and
-nothing alerted because what would have alerted was on them.
-
-Deliberately in a different failure domain: different power, different network,
-different provider. Its Ansible group is `external_watch`, a child of `servers`
-and `netbird_agents` and deliberately **not** of `maintenance_targets` — the
-one host that must be up while the estate is down does not belong in a
-coordinated reboot rota.
-
-The inventory reaches it by its **NetBird name**, not its public IPv4, which is
-why running a play against it requires the operator's own machine to be a mesh
-peer. Public tcp/22 exists only for a bootstrap window — `tofu/hetzner-watch`
-closes it the moment `ssh_allowed_cidrs` returns to its empty default — so an
-inventory pointing at the address would lose the host on exactly the change
-that is supposed to be routine, and the name also survives a re-enrolment,
-which the overlay IP does not.
-
-On the mesh it is a peer in the NetBird group `external`, which grants it
-exactly two ways in: tcp/443 to the Gateway VIP (`192.168.2.53/32`) and
-tcp/6443 to the API VIP (`192.168.2.40/32`), both as `/32` network resources.
-It is provisioned by `tofu/hetzner-watch`.
+Nothing. Every component that watches the estate runs inside it, so a total
+outage — the estate's own absence — is unobservable from outside. The last
+time that condition was live, on 2026-07-21, pve5 and pve6 fell together and
+nothing alerted.
 
 ## External dependencies
 
diff --git a/docs/netbird/flows.md b/docs/netbird/flows.md
index 3dab6329..d99cdeed 100644
--- a/docs/netbird/flows.md
+++ b/docs/netbird/flows.md
@@ -70,8 +70,7 @@ Fixing it meant deleting the peer.
 
 Deny-by-default: NetBird permits nothing between groups until a policy says
 otherwise. Every arrow below is one-way, and **accept rules are additive** —
-a narrower rule cannot revoke a broader one, only add to it. That is why
-`external` does not get `lan`.
+a narrower rule cannot revoke a broader one, only add to it.
 
 The D2 source is in [`topology.d2`](topology.d2); regenerate
 the SVG with:
@@ -82,21 +81,20 @@ d2 --theme 200 --dark-theme 200 docs/netbird/topology.d2 docs/netbird/topology.s
 
 ![NetBird overlay topology](topology.svg)
 
-**This is the design, and as of 2026-08-27 it is also the current state.** The
-account holds 26 peers: all 19 hosts the inventory declares a class for are
-enrolled and online in exactly the groups the table above assigns, plus nas1
-through its own Docker container, the 3 operator `kubeproxy` peers, and the
-admin devices. Both LAN routers are active — `home-lan` reports two routing
-peers.
+**This is the design.** The 18 hosts the inventory declares a class for should
+all be enrolled and online in exactly the groups the table above assigns, plus
+nas1 through its own Docker container, the 3 operator `kubeproxy` peers, and
+the admin devices. Both LAN routers active — `home-lan` reporting two routing
+peers — is the other thing to check.
 
-The counts come from `GET /api/peers` on the date above, not from the
-inventory. Re-take the measurement rather than trusting this line.
+The live answer is `GET /api/peers`, not this document: re-take the
+measurement rather than trusting any count here.
 
 **Reading it.** Solid arrows are policies in `tofu/netbird/policies.tf`. The
-LAN segments and both VIPs are routed resources, reachable only because pve1
+LAN segments and the API VIP are routed resources, reachable only because pve1
 and pve2 advertise them — so every arrow crossing into the LAN column depends
 on `lan-routers` having at least one peer. It has two, so the routed column is
-reachable, and `watch1`'s two probes land.
+reachable.
 
 **The `lan` arrow starts at `roaming`, not at `admins`.** That is the one place
 where the source group is not the one you would guess, and the reason is that
@@ -106,12 +104,7 @@ from home; wrong for the desktop already wired into `192.168.1.0/24`, whose
 traffic would U-turn through WireGuard and stop entirely when the routers do.
 So `roaming` holds the two devices that leave the house, and `LWA002` does not.
 
-**Which makes the port-scoped 6443 rule load-bearing.** It used to grant an
-admin nothing the `lan` grant had not; it is now the only mesh path an on-LAN
-admin device has to the API VIP. The `ingress` and `k8s-api` resources stay on
-`admins` deliberately — a `/32` that dead-ends while the routers are down is a
-much smaller wound than a `/24` that swallows the LAN.
-
-**The heartbeat is deliberately absent from this diagram.** It goes from the
-estate to `watch1` over the public internet, not over the mesh. A heartbeat
-carried by the thing it exists to survive proves nothing.
+**Which makes the port-scoped 6443 rule load-bearing.** It is the only mesh
+path an on-LAN admin device has to the API VIP. The `k8s-api` resource is
+granted as a `/32` deliberately — one that dead-ends while the routers are
+down is a much smaller wound than a `/24` that swallows the LAN.
diff --git a/docs/netbird/implementation-plan.md b/docs/netbird/implementation-plan.md
index 811b5826..b3cd0bfa 100644
--- a/docs/netbird/implementation-plan.md
+++ b/docs/netbird/implementation-plan.md
@@ -310,7 +310,7 @@ netbird_agent_setup_key: "{{ vault_netbird_setup_key }}"
 ```
 
 Class overrides, all in `inventory/group_vars/`: `proxmox_nodes` → `pve`,
-`ai_inference` → `ai`, `pihole` → `dns`, `external_watch` → `external`,
+`ai_inference` → `ai`, `pihole` → `dns`,
 `printers_3d` → `printers`. The router override rides **host_vars** —
 `inventory/host_vars/pve1.yaml` and `pve2.yaml` get
 `netbird_setup_key_class: pve-router` — because two sibling groups would merge
@@ -370,11 +370,8 @@ auto-opens the host-facts sync PR on flux-home; merge it.
 6. `--limit pve3` first (one hypervisor as canary), then `pve4,pve5,pve6,pve7`,
    then `pve1`, verify, then `pve2`.
 
-Two classes joined after that order was written and are covered by it only by
-implication: `printers_3d` (voron1, class `printers`) and `external_watch`
-(watch1, class `external`). Both are single hosts, and watch1 is reached over
-the mesh by name, so the operator's own machine has to be a peer before a play
-can run against it at all.
+One class joined after that order was written and is covered by it only by
+implication: `printers_3d` (voron1, class `printers`), a single host.
 
 Gate: every agent host shows in the dashboard with the right groups; from an
 admin device `ping 100.x` and `ssh` work to each; a server peer **cannot**
diff --git a/docs/netbird/mesh-access-control.md b/docs/netbird/mesh-access-control.md
index 6196e376..4cd8f841 100644
--- a/docs/netbird/mesh-access-control.md
+++ b/docs/netbird/mesh-access-control.md
@@ -6,26 +6,27 @@ they apply in, and what each can and cannot do.
 
 ## A request, end to end
 
-`watch1` probing `grafana.lwa.dk` is the most instructive path in the estate:
-it is the only peer with a public IP and no LAN, it holds the narrowest grant,
-and it reaches a private address it has no route to of its own.
+An on-LAN admin desktop reaching the API VIP is the most instructive path in
+the estate: the desktop sits on `192.168.1.0/24`, holds no `lan` grant, and
+still reaches a private address on the other segment — through a port-scoped
+rule and a routed `/32`, and nothing wider.
 
 ```mermaid
 sequenceDiagram
     autonumber
-    participant W as watch1<br/>group: external
+    participant W as LWA002<br/>group: admins
     participant M as NetBird<br/>control plane
     participant R as pve1 / pve2<br/>group: lan-routers
-    participant S as 192.168.2.53<br/>the Gateway VIP
+    participant S as 192.168.2.40<br/>the API VIP
 
-    Note over W,M: At enrolment, once and never again
-    W->>M: netbird up, setup key for class `external`
-    M-->>W: peer identity + the key's auto_groups
-    Note right of M: Groups are fixed HERE.<br/>Re-running changes nothing.
+    Note over W,M: At admission, once and never again
+    W->>M: netbird login (SSO)
+    M-->>W: peer identity + the user's auto-groups
+    Note right of M: Groups are fixed HERE.<br/>Re-logging in changes nothing.
 
     Note over W,R: Every session afterwards
     W->>M: which peers and routes may I see?
-    M-->>W: policy: external → ingress tcp/443<br/>route: 192.168.2.53/32 via lan-routers
+    M-->>W: policy: admins → k8s-api tcp/6443<br/>route: 192.168.2.40/32 via lan-routers
     Note right of M: A peer is never told about<br/>what it may not reach.
 
     W->>R: WireGuard, encrypted, to the routing peer
@@ -35,7 +36,7 @@ sequenceDiagram
     R-->>W: 200
 
     Note over W,S: Refused earlier, not here
-    W--xR: tcp/22 to a hypervisor
+    W--xR: anything else on 192.168.2.0/24
     Note right of W: No policy names it, so the peer<br/>is never given the route.<br/>Nothing on the LAN had to say no.
 ```
 
@@ -56,9 +57,9 @@ cannot use the mesh to reach back at an admin laptop.
 
 The property that shapes every design decision here: **a narrower rule cannot
 revoke a broader one.** Granting `lan` to a group and then adding a
-port-scoped rule for one address inside it restricts nothing. That is why
-`external` is its own group rather than a member of `vms` — and why the two
-things it may probe are `/32` network resources rather than ports on `lan`.
+port-scoped rule for one address inside it restricts nothing. That is why the
+API VIP is a `/32` network resource with a port-scoped rule, rather than a
+reason to grant anyone the server segment.
 
 **3 · Routes decide whether a path exists at all.**
 `lan` is not a group of peers; it is two `/24` segments advertised by whichever
@@ -95,8 +96,7 @@ host unenrolled. Allow a minute between the two.
 manual step in the dashboard, recorded in the implementation plan.
 
 **A group's name is not its purpose.** `vms`, `pve`, `ai`, `nas`, `dns` and
-`printers` are only ever policy *destinations*. `admins`, `roaming` and
-`external` are the only sources — and `external` is both, because the watcher
-is reached to be maintained as well as reaching in to probe. Adding a host to a
-destination group grants it nothing; adding it to a source group grants it
-everything that group can reach.
+`printers` are only ever policy *destinations*. `admins` and `roaming` are the
+only sources: every rule in `policies.tf` originates at an admin device, and
+no server peer can open a mesh connection to any other peer. Adding a host to
+a destination group grants it nothing.
diff --git a/docs/netbird/overlay-design.md b/docs/netbird/overlay-design.md
index 690eb91b..260b4a38 100644
--- a/docs/netbird/overlay-design.md
+++ b/docs/netbird/overlay-design.md
@@ -81,8 +81,8 @@ door is NetBird's self-hosted mode, which accepts the same agents.
 
 Membership is not a list kept here; it is the `netbird_agents` group in
 `ansible/inventory/hosts.yaml`, composed of `proxmox_nodes`, `openclaw`,
-`openclaw_pentester`, `minecraft`, `ai_inference`, `pihole`, `external_watch`,
-`printers_3d` and `piagent` — nineteen hosts, spanning x86_64 Ubuntu, an
+`openclaw_pentester`, `minecraft`, `ai_inference`, `pihole`,
+`printers_3d` and `piagent` — eighteen hosts, spanning x86_64 Ubuntu, an
 aarch64 DGX box, two armhf Pi-holes and a Klipper printer controller.
 
 `nas1` is a peer too but is not in that group and does not go through the
@@ -311,7 +311,6 @@ provider whose upgrades deserve reading the changelog, not auto-merge.
 | nas1 | `nas` | `nas` |
 | pihole1, pihole2 | `dns` | `dns` |
 | voron1 | `printers` | `printers` |
-| watch1 | `external` | `external` |
 | Operator routing peers / ClusterProxy | operator-managed, joins `kubeproxy` | operator-created |
 | Lars's devices (login peers) | `admins` (user auto-group), and `roaming` for the two that leave the house | — (SSO login) |
 
@@ -322,7 +321,6 @@ Networks and resources:
 | `home-lan` | `lan-1` | `192.168.1.0/24` | `lan` |
 | `home-lan` | `lan-2` | `192.168.2.0/24` | `lan` |
 | `home-lan` | `k8s-api-vip` | `192.168.2.40/32` | `k8s-api` |
-| `home-lan` | `ingress-vip` | `192.168.2.53/32` | `ingress` |
 | `home-lan` | `openclaw1` | `192.168.2.160/32` | `openclaw-ai` |
 | `home-lan` | `ai-infer1` | `192.168.2.170/32` | `openclaw-ai` |
 | `home-lan` | `ai-infer2` | `192.168.2.171/32` | `openclaw-ai` |
@@ -334,13 +332,11 @@ policy is removed). One rule per policy:
 
 | Policy | Source → destination | Ports | Note |
 |---|---|---|---|
-| `admins-to-<class>` | `admins` → `pve`, `vms`, `ai`, `nas`, `dns`, `printers`, `k8s-services`, `external` | all | full admin reach to agent hosts and to the operator-exposed ClusterIPs |
+| `admins-to-<class>` | `admins` → `pve`, `vms`, `ai`, `nas`, `dns`, `printers`, `k8s-services` | all | full admin reach to agent hosts and to the operator-exposed ClusterIPs |
 | `roaming-to-lan` | `roaming` → `lan` | all | both LAN segments, for admin devices that are not sitting on them |
 | `admins-to-k8s-api` | `admins` → `k8s-api` | TCP 6443 | the only mesh path to the VIP for an on-LAN admin device |
 | `admins-to-kubeproxy` | `admins` → `kubeproxy` | TCP 443 | ClusterProxy reachability |
 | `admins-to-openclaw-ai` | `admins` → `openclaw-ai` | all | OpenClaw gateway and the three direct chat-model endpoints |
-| `external-to-ingress` | `external` → `ingress` | TCP 443 | watch1 probes the Gateway VIP |
-| `external-to-k8s-api` | `external` → `k8s-api` | TCP 6443 | watch1 probes the API VIP |
 
 ### `lan` hangs off `roaming`, not `admins` — because a grant is also a route
 
diff --git a/docs/netbird/topology.d2 b/docs/netbird/topology.d2
index 51ea357f..a77a7746 100644
--- a/docs/netbird/topology.d2
+++ b/docs/netbird/topology.d2
@@ -80,13 +80,6 @@ admins: "admins" {
   }
 }
 
-external: "external" {
-  class: grp
-  style.fill: "#8a6410"
-  style.font-color: "#ffffff"
-  watch1: "watch1\nHetzner · Falkenstein\noutside the estate" {class: peer}
-}
-
 estate: "peers inside the estate" {
   class: grp
 
@@ -132,7 +125,6 @@ lan: "routed into the mesh by lan-routers" {
   lan1: "lan\n192.168.1.0/24" {class: routed}
   lan2: "lan\n192.168.2.0/24" {class: routed}
   vip_api: "k8s-api\n192.168.2.40/32" {class: routed}
-  vip_ing: "ingress\n192.168.2.53/32" {class: routed}
   k8s_svc: "k8s-services\nClusterIPs, via the operator's\nown homek8s network" {class: routed}
 }
 
@@ -143,7 +135,6 @@ admins -> estate.pve: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.ai: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.dns: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.kubeproxy: "tcp/443" {style.stroke: "#1f6f5c"}
-admins -> external.watch1: "all" {style.stroke: "#1f6f5c"}
 admins -> estate.printers: "all" {style.stroke: "#1f6f5c"}
 admins -> lan.k8s_svc: "all" {style.stroke: "#1f6f5c"}
 # Port-scoped, and no longer redundant: since `lan` moved to `roaming` this is
@@ -155,9 +146,6 @@ admins -> lan.vip_api: "tcp/6443" {style.stroke: "#1f6f5c"}
 admins.roaming -> lan.lan1: "all" {style.stroke: "#2a8f77"; style.stroke-width: 3}
 admins.roaming -> lan.lan2: "all" {style.stroke: "#2a8f77"; style.stroke-width: 3}
 
-external.watch1 -> lan.vip_ing: "tcp/443" {style.stroke: "#8a6410"; style.stroke-width: 3}
-external.watch1 -> lan.vip_api: "tcp/6443" {style.stroke: "#8a6410"; style.stroke-width: 3}
-
 estate.pve.a -> lan.lan1: "advertises" {style.stroke-dash: 4}
 estate.pve.a -> lan.lan2: "advertises" {style.stroke-dash: 4}
 
@@ -166,11 +154,6 @@ deny: "Everything not drawn is denied.\nNo peer may reach another peer in its ow
   style.font-color: "#8a6410"
 }
 
-blocked: "external gets the two /32 VIPs, NOT lan.\nProbing one endpoint is no reason\nto hand an internet-facing box the hypervisors." {
-  class: note
-  style.font-color: "#8a6410"
-}
-
 route: "A grant is also a route: a peer allowed to reach a\nresource gets its CIDR at a metric beating its own NIC.\nRight for a laptop in a hotel; wrong for LWA002, whose\nLAN traffic would U-turn through WireGuard and die\nwith the routers. Hence roaming, not admins." {
   class: note
   style.font-color: "#8a6410"
diff --git a/docs/netbird/topology.svg b/docs/netbird/topology.svg
index 027405dc..25d6108d 100644
--- a/docs/netbird/topology.svg
+++ b/docs/netbird/topology.svg
@@ -1,24 +1,24 @@
-<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2502 2169"><svg class="d2-2620142169 d2-svg" width="2502" height="2169" viewBox="-89 -87 2502 2169"><rect x="-89.000000" y="-87.000000" width="2502.000000" height="2169.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
-.d2-2620142169 .text {
-	font-family: "d2-2620142169-font-regular";
+<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" data-d2-version="v0.7.1" preserveAspectRatio="xMinYMin meet" viewBox="0 0 2302 2010"><svg class="d2-2054148584 d2-svg" width="2302" height="2010" viewBox="-89 -87 2302 2010"><rect x="-89.000000" y="-87.000000" width="2302.000000" height="2010.000000" rx="0.000000" class=" fill-N7" stroke-width="0" /><style type="text/css"><![CDATA[
+.d2-2054148584 .text {
+	font-family: "d2-2054148584-font-regular";
 }
 @font-face {
-	font-family: d2-2620142169-font-regular;
-	src: url("data:application/font-woff;base64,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");
+	font-family: d2-2054148584-font-regular;
+	src: url("data:application/font-woff;base64,d09GRgABAAAAABR8AAoAAAAAHrAAAguFAAAAAAAAAAAAAAAAAAAAAAAAAABPUy8yAAAA9AAAAGAAAABgXd/Vo2NtYXAAAAFUAAAA4AAAAUgIWim8Z2x5ZgAAAjQAAA0oAAASJEhNbMloZWFkAAAPXAAAADYAAAA2G4Ue32hoZWEAAA+UAAAAJAAAACQKhAYDaG10eAAAD7gAAADaAAABBHSADJ9sb2NhAAAQlAAAAIQAAACEmQiduG1heHAAABEYAAAAIAAAACAAWQD2bmFtZQAAETgAAAMjAAAIFAbDVU1wb3N0AAAUXAAAAB0AAAAg/9EAMgADAgkBkAAFAAACigJYAAAASwKKAlgAAAFeADIBIwAAAgsFAwMEAwICBGAAAvcAAAADAAAAAAAAAABBREJPAEAAIP//Au7/BgAAA9gBESAAAZ8AAAAAAeYClAAAACAAA3icjM45S5sBHIDx39ukadO+aZum9/n20HjE+8zhEEREFBFBnF2cxdHZ76ObiPencNWvIcJfEAXdfObf8CCRkyCVT1qoyeSlMlU1ffoNqGtqmzFnwaIly1Zt2LLnPKtE8EgPamibNmv+Tq9Ys3mv41JZUaqgFFdxHWdxGidxHEdxGAexH7uxE9uxflG9/Xp6iUlj6ka19Oh98DNk2IhxE57JyXuu4IWXil55LVXyxlvvlL1X8cFHn3z2xVfffPfDT7/8lvnjr3/+69Cpqku3pikNbgAAAP//AQAA//8ayTQfeJyMV3lwG/d1fr8fllhSAI8lsFiAxLVYEguQAEFisViQAAESBEiQAgkIEEWRFKmLEnVYio7YimtFsutDiu0mSOPOeCxZUhp3bLVxbSczlj2eNK0Tu0wdO8e0cVy3TnoM44nttGGZNnbMRWcXIEXZ007+4WKWu+/43vd9v7dQA9MAWMSPgAbqoBGagQYQKJZqZ3meIyVBkjhGI/GIIqfRP8klhEZDRDhM9CTfS955/jzaeQ4/snZb332Li6/Mnzkj/9Hyu3IQvfEuYNAAYBsuQR1QAAZS4N1untNqNQbBwPEc+ZrjFUezs4lodP7jO/PvTMf/I4E+s7AgHevtPSbP4NLaiaUlAAAEofIqbsWXwQZQ43K7xVA4LARNDOl2cy6tljaaTEIwLDFaLSoU7tmava8Y22X1tyQ74nNCcDYeGHN08fv02x49euTRQo8zbHUN3lEo3Jn0uEL+IABgmAHAIVyCWqVOgRKCJtqo5XghGBZDbo6beeLRK4//yeTW06dPn96KS9cvP/6XqYfOnr1frW0GAL2DS6BTMaNZWqA5mqVn0B/Ib334IerBpeE3Rn41stGHG18G5//Vh9KGyIkCpdWiXTseyE5cnErNWbssyWByn3jyMDdgeOhNx+FqK4I93NI2eEfh7Jfp5r9Iy++zndV6cHC9HmWKAsVRLDVTRD3bt8s/wCX5A2RYO4FE+bX1+uFpXFJmpTw/U1SAr8ZJ4BLoK/cFJJAGTkPSM0UNouZf/2DuuydxSb6BRj+Sj6DJ+3+4jsX3cQlqqrnpmSJy4NLajRFYz4X9uAQG9f8GRnC7RaU+Dc+ZTDQ1s+ODEUJD5nb8aoQgSFySFy4Gj4ZQce0EevxCz6GQfL06K53an7E6K3VYHEVtjOulsePxB267bd+O4tSOeVxqm8wsLsgfo8zg8Ii0MW8nLkEDMJtiKP1tDvP60KFoPvXk/JUzx8cLhfHjuMRtS2XnKPlfES2/h6YTA4OhSl9T5VXchUuKbtS5UgJV4WRY/anVoqGho/GiN93pG/bm40f04bOH0T3y53OzbvdsDt0rnz98NgxICYY1uAT1AIJGMJhMjBAOSwZB8+MfTx9ubjUQzVbq8OQPcUm+0negr+9AH9qnzooBwB/hErCfeG9TBE5T0R6p+dOHdqTrjHWEzqybzc7qzXqirnlLOn9xYX9dYy1BNtfuxSX5knhEFI+G0AH5Uuho5dfaCfSQe9TtHnXLtwNWuIyeQyvQAm0AjEshsxRSiUzyKq1pilMS8gqlVXK/3L/tS5eoTk/HmM3p2t83nU+RGtc2Exfn7twb1I8O5icpR4RzGntN3mOz8k/6rB1Jl+NCYyzgbQcMhfIq+h1eAkNVPTxHcpRAk5VcRjWRMjeXlqRNJuR1jTo1ZLKA2Zxn977o7uFYLpp2DHDOhJ61BfHSyztt/AMni3fE04sz+f0uZ9nKVGbZVV5Fz6AVsP5/GlWspnngUGzwaLw7bemgAzZfmi8OufpMbWxeHzuVL5yKuZiwwRyYjBQXbUbJxiq8C5RX0VvrPVQwU4PzorAOliRuJPrt7PHoXqkj7iSKKVJjzVoGYo5eO59wD+vvvzN3Om5vKb60Fum1etNDspUJFCNT+wGr9f8dWgEzOG7pQCE4u2GUGlaFCjGDR+KJBWnuAMLyCzVTw1y01ebIvYaIRK+wTd9/Kpc/FT97qN5SN76LpsJGO3KPjedUnOwAKIH/vnJWcKIkhqo4cS5a8UBqTzKZHmU6mppbranFRfS1eM342FQdmdDPjw/JcwCgAX/Zid5HK9AD/TC+wSLRvemiBhVoTlWolnPxlRlUZ65ZnzltNBmqunW5K8/89/QJN9tscRnMfHB7j7Gt/voCxXTng7yrvrm9Z35yMnY829Ef6+yM9YeHtwuB7Q1sU4t5689TCUevidB5rI6uesKY6hQnOsiaRJPoCGW9lK7VyNilfn82gJ5LiGIsJooJ+WK/29VCEIYOmu9SsSkAoDfxUtWh1jlKcVSFn1ShoOHGg+MjBV93e7QdL728wAb2zsnfR95U3N0uX4NyGdIA8E38PHZDHAC0kDgLAOVy+adlHr6h3h+o3L8LNnIu46UNvzYofs2TdGGb5gezX3tx5ouzeEm2I/iO/M+/PHJ39Z3yKvwUL0FjBXvVtqoEud7lLTTUESSpqzXpe0V8cO0RA4VQnCAqufCv0YrqN5SgWIwypVu6JDeuhRSpcWY7I4lG94Rv62jB1xVOFXyBcAotD3OBHp83tN76Vvla9bKOIVqpYljNsRnDFKnhJjZAVIPdgmFVC/+JVqARWm/Rwq1+QRtNqDG6mEgsRmMHE4mDscT4eCI+MVHVcexUIX8qllosbj90aHtxEVQvEtDv0EpVxzerUxnq5hnasNmLlErZXOf8vujuiGvIhc+oVpRoY+Ov429GrJ4LJwt3xO0tk08g7Se8SMFgHq1Ut5JKlqoTVQCwZLw2pklvbHQMWdDyzq7wlgxBBONydW+yllfRvWgFOtT58pIqfzHkdvNdeEOvVQhMjB0rDfwoNM95nanO7m5WaHUlO6Zz/gmrxxJ2dnXau1u5lN+b0/NWycL6HRYXs6WeFb3RnJMJGcwdVsZG6+pZqYtPetT85vIqSuPjyvmk8osTJUlQzWGDZ+9N9GeyW9L33st21Nv1TcaAfiaD6uM1Fy8OySv+njoiTurUWFvLq+gNtKzw4RauUlXr/Pl4ptjZ7Y66FFxcWf3eORSS30zF+U40LbdkPd2AFG2gv0XLnz5fX3pmcpeO0RE6ZsuubV9Hy/L7bRmOy7Qho9yi9AGAn0fLv9/5evXC9kxtA0nUNtVtzWfrqFqitpEcmfjDheG6xjqitmlLCi3Lv3ANuVxDLmTZ9KsF1XCp9vY0J38MCBoA0LNoGSwAgsQLTDWVJJAMV92jSbLh6lemB3XmekJn0kV3fOXK9Eh9SwNRb9Yn5XePGjqMxg7D0V//5qTJR9OdzEkVR305oGLQupkTknQLHA14psmmb6o11nnDjbrvTO7XWXSEzrhlKn+DCqR/pCUGcU3U34Z+If+XI+NiM05Uv7bSnfUr8R0A6EtoGeoABBFxIksjlnYg+HeULQOq9aEzQz75C0PqHuYrr6JX8IOgW2dIqCqjzdr8cM+xY3t2Hzu2O5JKRSLptP7pa1996qmvXns6ef7hh++66+GHz6t95QDQDXxO9T/lOBXDYUkx39wff9Y32JK4L4V+ItYyTWuvpiraaANA38UPKjgIYhxX5cpvCFkxbYH27HlgONbvSVkDntn49MGh27MtEcuLPXu+fLsgDfudAZ+4OBm760IOEyOAoKW8iv4KP/hpvXGisgt+IoXiDUqm97MHnR22iUjfGD+dTeVcUcEzZPO1z0SKtw2E+vKR3XqJC9u7BkR3rzPhDLOBcJstxPknx/vGjER9MRkp+AArHoH+AZ+DOkUhkqCcoApFDCIrIgUHjj60RCBC39IgyP+CqF1TUysvtmQsjI+RQ8+G0aPyZ5PPKrhYyqvob/C56oZyswe1dANLc+RNC/1ldoH12LKR6LaxOBuw+WiU+B+K6bJJ0+H+ffowG7b6c0PJMaPBioSRb+kbOnem03uD6poL3eVV9D119h4A5NKS64k0n966bi55qMaRsdeO9AcGoqH4Ql/6M4nQ1tYuQ8TuHwtge54v7g9NoozHN7dvPBEflb+e+sLBuy+P8DaBaRXOHGjv3L+vf1dInb9P8QJ8TvWCOJZYkaUbNORzWn48Ib+MLvVmPEbic9++PjUiZO6/8FhlX/GWV9ESfhAc4INeFR+10k2risocuuKkmvBNEps0VeNVV5OPYvMSJ9m5cHdBKO61eoy2oFOYo5xcn+iLelM1kXR3rsst5PT+fLBjsKeJsGSCPWPePWNsNNBINPn6OwMTfnTINsAFkpGAO8jJryZ6vCF3s2XYJ6Yr+HrKq+iv1/E1VLxSRdOwMdWwpJ5Xmw/F26NR54ijNtPfNbhTGG/pMkp2Zdex5z2F/aFJIbHQmz6OvhUf9fjn9o6v/Za3hhhr6HMH3T4V2NTFxbsvV7/1Bsur8AKcUr5DNyv78xaOs5g5Ts+12jjO1sopzwbKO+BVOAXNAAwfDvNaF7fplSFjZzfCWmzm2izO9uE/7zYkPMhmbXWE/AN7lZ2okgu9jXkIAaDDoFWu5XIl7i33RbW2PHoGnsLfUL5TDTwvkOT+Js1OTRN65sldu54EBF54GzWiFuWbWBIF2rv8diIB6v2foRvIXLnP0l70xZ/19ir5kQZeQPdgUs3TqObYUt6DtuFXlWcZJKAtSBeTf3NNc/Djxyr4BOEc+jamFXwkXuIlRmJIhuTnfZcu+S49pvx97Jz/6hX/1av+K1f919b3AXgCLa9/qxcKaFk5n8rfw2Mg4eeVWNQm4MwOh9nscOAxm8Vst5stNgCk7o9/hparO9+6vtXPVKepvZ6qM9e3mQuxt2pr4poawYdta/82tvN/AQAA//8BAAD//5Pf3AYAAQAAAAILhdOKyDVfDzz1AAMD6AAAAADYXaChAAAAAN1mLzb+Ov7bCG8DyAAAAAMAAgAAAAAAAAABAAAD2P7vAAAImP46/joIbwABAAAAAAAAAAAAAAAAAAAAQXicTI6xLkRhGETPzC0kIoTGElmb2MINdkVuiIhCRKUgXyN+iVY8iGh4CpWXUK9Go1GqtPzN2q2uXFGoZjJziuN7zhmAOxTeo/IVyTMkX1P5jqQJkg9J+iD5luRtkndJvuHMBRRzzGtE5ZLQgJ7X6OuLnrq0NWLDHYIhR3zXb/okqIlin/AK4fYvH7og9MCSgpY7HOuVKb/Q0hPTTdcjy8qsK3OiTFeZRWVmlVlQZvPvK5VZZcwBY/r/8lQ7lHqnbDZdMqnMFkMC6ufG6wcAAP//AQAA//+qvzpnAAAAAAAsACwAUACAAJ4AtADmAP4BCgEkATQBVgF4AaABxAHgAhoCUgKGArQC5gMaAzwDqAPKA9YD4gP8BBgESgRsBJgEzATsBSwFUgV0BZAFygX2BiYGPAZiBnoGpAbiBwYHOgd6B5QH6ggqCEAIYAhsCHgIiAiUCKAIqgi6CNQI4Aj2CRIAAQAAAEEAjAAMAGYABwABAAAAAAAAAAAAAAAAAAQAA3icnJTdThtXFIU/B9ttVDUXFYrIDTqXbZWM3QiiBK5MCYpVhFOP0x+pqjR4xj9iPDPyDFCqPkCv+xZ9i1z1OfoQVa+rs7wNNqoUgRCwzpy991lnr7UPsMm/bFCrPwT+av5guMZ2c8/wAx41nxre4Ljxt+H6SkyDuPGb4SZfNvqGP+J9/Q/DH7NT/9nwQ7bqR4Y/4Xl90/CnG45/DD9ih/cLXIOX/G64xhaF4Qds8pPhDR5jNWt1HtM23OAztg032QYGTKlImZIxxjFiyphz5iSUhCTMmTIiIcbRpUNKpa8ZkZBj/L9fI0Iq5kSqOKHCkRKSElEysYq/KivnrU4caTW3vQ4VEyJOlXFGRIYjZ0xORsKZ6lRUFOzRokXJUHwLKkoCSqakBOTMGdOixxHHDJgwpcRxpEqeWUjOiIpLIp3vLMJ3ZkhCRmmszsmIxdOJX6LsLsc4ehSKXa18vFbhKY7vlO255Yr9ikC/boXZ+rlLNhEX6meqrqTauZSCE+36czt8K1yxh7tXf9aZfLhHsf5XqnzKufSPpVQmJhnObdEhlINC9wTHgdZdQnXke7oMeEOPdwy07tCnT4cTBnR5rdwefRxf0+OEQ2V0hRd7R3LMCT/i+IauYnztxPqzUCzhFwpzdymOc91jRqGee+aB7prohndX2M9QvuaOUjlDzZGPdNIv05xFjM0VhRjO1MulN0rrX2yOmOkuXtubfT8NFzZ7yym+ItcMe7cuOHnlFow+pGpwyzOX+gmIiMk5VcSQnBktKq7E+y0R56Q4DtW9N5qSis51jj/nSi5JmIlBl0x15hT6G5lvQuM+XPO9s7ckVr5nenZ9q/uc4tSrG43eqXvLvdC6nKwo0DJV8xU3DcU1M+8nmqlV/qFyS71uOc/ok0j1VDe4/Q48J6DNDrvsM9E5Q+1c2BvR1jvR5hX76sEZiaJGcnViFXYJeMEuu7zixVrNDocc0GP/DhwXWT0OeH1rZ12nZRVndf4Um7b4Op5dr17eW6/P7+DLLzRRNy9jX9r4bl9YtRv/nxAx81zc1uqd3BOC/wAAAP//AQAA//8HW0wwAHicYmBmAIP/5xiMGLAAAAAAAP//AQAA//8vAQIDAAAA");
 }
-.d2-2620142169 .text-bold {
-	font-family: "d2-2620142169-font-bold";
+.d2-2054148584 .text-bold {
+	font-family: "d2-2054148584-font-bold";
 }
 @font-face {
-	font-family: d2-2620142169-font-bold;
-	src: url("data:application/font-woff;base64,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");
+	font-family: d2-2054148584-font-bold;
+	src: url("data:application/font-woff;base64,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");
 }
-.d2-2620142169 .text-italic {
-	font-family: "d2-2620142169-font-italic";
+.d2-2054148584 .text-italic {
+	font-family: "d2-2054148584-font-italic";
 }
 @font-face {
-	font-family: d2-2620142169-font-italic;
-	src: url("data:application/font-woff;base64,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");
+	font-family: d2-2054148584-font-italic;
+	src: url("data:application/font-woff;base64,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");
 }]]></style><style type="text/css"><![CDATA[.shape {
   shape-rendering: geometricPrecision;
   stroke-linejoin: round;
@@ -32,165 +32,162 @@
   opacity: 0.5;
 }
 
-		.d2-2620142169 .fill-N1{fill:#CDD6F4;}
-		.d2-2620142169 .fill-N2{fill:#BAC2DE;}
-		.d2-2620142169 .fill-N3{fill:#A6ADC8;}
-		.d2-2620142169 .fill-N4{fill:#585B70;}
-		.d2-2620142169 .fill-N5{fill:#45475A;}
-		.d2-2620142169 .fill-N6{fill:#313244;}
-		.d2-2620142169 .fill-N7{fill:#1E1E2E;}
-		.d2-2620142169 .fill-B1{fill:#CBA6f7;}
-		.d2-2620142169 .fill-B2{fill:#CBA6f7;}
-		.d2-2620142169 .fill-B3{fill:#6C7086;}
-		.d2-2620142169 .fill-B4{fill:#585B70;}
-		.d2-2620142169 .fill-B5{fill:#45475A;}
-		.d2-2620142169 .fill-B6{fill:#313244;}
-		.d2-2620142169 .fill-AA2{fill:#f38BA8;}
-		.d2-2620142169 .fill-AA4{fill:#45475A;}
-		.d2-2620142169 .fill-AA5{fill:#313244;}
-		.d2-2620142169 .fill-AB4{fill:#45475A;}
-		.d2-2620142169 .fill-AB5{fill:#313244;}
-		.d2-2620142169 .stroke-N1{stroke:#CDD6F4;}
-		.d2-2620142169 .stroke-N2{stroke:#BAC2DE;}
-		.d2-2620142169 .stroke-N3{stroke:#A6ADC8;}
-		.d2-2620142169 .stroke-N4{stroke:#585B70;}
-		.d2-2620142169 .stroke-N5{stroke:#45475A;}
-		.d2-2620142169 .stroke-N6{stroke:#313244;}
-		.d2-2620142169 .stroke-N7{stroke:#1E1E2E;}
-		.d2-2620142169 .stroke-B1{stroke:#CBA6f7;}
-		.d2-2620142169 .stroke-B2{stroke:#CBA6f7;}
-		.d2-2620142169 .stroke-B3{stroke:#6C7086;}
-		.d2-2620142169 .stroke-B4{stroke:#585B70;}
-		.d2-2620142169 .stroke-B5{stroke:#45475A;}
-		.d2-2620142169 .stroke-B6{stroke:#313244;}
-		.d2-2620142169 .stroke-AA2{stroke:#f38BA8;}
-		.d2-2620142169 .stroke-AA4{stroke:#45475A;}
-		.d2-2620142169 .stroke-AA5{stroke:#313244;}
-		.d2-2620142169 .stroke-AB4{stroke:#45475A;}
-		.d2-2620142169 .stroke-AB5{stroke:#313244;}
-		.d2-2620142169 .background-color-N1{background-color:#CDD6F4;}
-		.d2-2620142169 .background-color-N2{background-color:#BAC2DE;}
-		.d2-2620142169 .background-color-N3{background-color:#A6ADC8;}
-		.d2-2620142169 .background-color-N4{background-color:#585B70;}
-		.d2-2620142169 .background-color-N5{background-color:#45475A;}
-		.d2-2620142169 .background-color-N6{background-color:#313244;}
-		.d2-2620142169 .background-color-N7{background-color:#1E1E2E;}
-		.d2-2620142169 .background-color-B1{background-color:#CBA6f7;}
-		.d2-2620142169 .background-color-B2{background-color:#CBA6f7;}
-		.d2-2620142169 .background-color-B3{background-color:#6C7086;}
-		.d2-2620142169 .background-color-B4{background-color:#585B70;}
-		.d2-2620142169 .background-color-B5{background-color:#45475A;}
-		.d2-2620142169 .background-color-B6{background-color:#313244;}
-		.d2-2620142169 .background-color-AA2{background-color:#f38BA8;}
-		.d2-2620142169 .background-color-AA4{background-color:#45475A;}
-		.d2-2620142169 .background-color-AA5{background-color:#313244;}
-		.d2-2620142169 .background-color-AB4{background-color:#45475A;}
-		.d2-2620142169 .background-color-AB5{background-color:#313244;}
-		.d2-2620142169 .color-N1{color:#CDD6F4;}
-		.d2-2620142169 .color-N2{color:#BAC2DE;}
-		.d2-2620142169 .color-N3{color:#A6ADC8;}
-		.d2-2620142169 .color-N4{color:#585B70;}
-		.d2-2620142169 .color-N5{color:#45475A;}
-		.d2-2620142169 .color-N6{color:#313244;}
-		.d2-2620142169 .color-N7{color:#1E1E2E;}
-		.d2-2620142169 .color-B1{color:#CBA6f7;}
-		.d2-2620142169 .color-B2{color:#CBA6f7;}
-		.d2-2620142169 .color-B3{color:#6C7086;}
-		.d2-2620142169 .color-B4{color:#585B70;}
-		.d2-2620142169 .color-B5{color:#45475A;}
-		.d2-2620142169 .color-B6{color:#313244;}
-		.d2-2620142169 .color-AA2{color:#f38BA8;}
-		.d2-2620142169 .color-AA4{color:#45475A;}
-		.d2-2620142169 .color-AA5{color:#313244;}
-		.d2-2620142169 .color-AB4{color:#45475A;}
-		.d2-2620142169 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-2620142169);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-2620142169);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-AA4{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AA5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AB4{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AB5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-N1{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-N2{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-N3{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-N4{fill:url(#streaks-dark-d2-2620142169);mix-blend-mode:overlay}.sketch-overlay-N5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-N6{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-N7{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.light-code{display: none}.dark-code{display: block}@media screen and (prefers-color-scheme:dark){
-		.d2-2620142169 .fill-N1{fill:#CDD6F4;}
-		.d2-2620142169 .fill-N2{fill:#BAC2DE;}
-		.d2-2620142169 .fill-N3{fill:#A6ADC8;}
-		.d2-2620142169 .fill-N4{fill:#585B70;}
-		.d2-2620142169 .fill-N5{fill:#45475A;}
-		.d2-2620142169 .fill-N6{fill:#313244;}
-		.d2-2620142169 .fill-N7{fill:#1E1E2E;}
-		.d2-2620142169 .fill-B1{fill:#CBA6f7;}
-		.d2-2620142169 .fill-B2{fill:#CBA6f7;}
-		.d2-2620142169 .fill-B3{fill:#6C7086;}
-		.d2-2620142169 .fill-B4{fill:#585B70;}
-		.d2-2620142169 .fill-B5{fill:#45475A;}
-		.d2-2620142169 .fill-B6{fill:#313244;}
-		.d2-2620142169 .fill-AA2{fill:#f38BA8;}
-		.d2-2620142169 .fill-AA4{fill:#45475A;}
-		.d2-2620142169 .fill-AA5{fill:#313244;}
-		.d2-2620142169 .fill-AB4{fill:#45475A;}
-		.d2-2620142169 .fill-AB5{fill:#313244;}
-		.d2-2620142169 .stroke-N1{stroke:#CDD6F4;}
-		.d2-2620142169 .stroke-N2{stroke:#BAC2DE;}
-		.d2-2620142169 .stroke-N3{stroke:#A6ADC8;}
-		.d2-2620142169 .stroke-N4{stroke:#585B70;}
-		.d2-2620142169 .stroke-N5{stroke:#45475A;}
-		.d2-2620142169 .stroke-N6{stroke:#313244;}
-		.d2-2620142169 .stroke-N7{stroke:#1E1E2E;}
-		.d2-2620142169 .stroke-B1{stroke:#CBA6f7;}
-		.d2-2620142169 .stroke-B2{stroke:#CBA6f7;}
-		.d2-2620142169 .stroke-B3{stroke:#6C7086;}
-		.d2-2620142169 .stroke-B4{stroke:#585B70;}
-		.d2-2620142169 .stroke-B5{stroke:#45475A;}
-		.d2-2620142169 .stroke-B6{stroke:#313244;}
-		.d2-2620142169 .stroke-AA2{stroke:#f38BA8;}
-		.d2-2620142169 .stroke-AA4{stroke:#45475A;}
-		.d2-2620142169 .stroke-AA5{stroke:#313244;}
-		.d2-2620142169 .stroke-AB4{stroke:#45475A;}
-		.d2-2620142169 .stroke-AB5{stroke:#313244;}
-		.d2-2620142169 .background-color-N1{background-color:#CDD6F4;}
-		.d2-2620142169 .background-color-N2{background-color:#BAC2DE;}
-		.d2-2620142169 .background-color-N3{background-color:#A6ADC8;}
-		.d2-2620142169 .background-color-N4{background-color:#585B70;}
-		.d2-2620142169 .background-color-N5{background-color:#45475A;}
-		.d2-2620142169 .background-color-N6{background-color:#313244;}
-		.d2-2620142169 .background-color-N7{background-color:#1E1E2E;}
-		.d2-2620142169 .background-color-B1{background-color:#CBA6f7;}
-		.d2-2620142169 .background-color-B2{background-color:#CBA6f7;}
-		.d2-2620142169 .background-color-B3{background-color:#6C7086;}
-		.d2-2620142169 .background-color-B4{background-color:#585B70;}
-		.d2-2620142169 .background-color-B5{background-color:#45475A;}
-		.d2-2620142169 .background-color-B6{background-color:#313244;}
-		.d2-2620142169 .background-color-AA2{background-color:#f38BA8;}
-		.d2-2620142169 .background-color-AA4{background-color:#45475A;}
-		.d2-2620142169 .background-color-AA5{background-color:#313244;}
-		.d2-2620142169 .background-color-AB4{background-color:#45475A;}
-		.d2-2620142169 .background-color-AB5{background-color:#313244;}
-		.d2-2620142169 .color-N1{color:#CDD6F4;}
-		.d2-2620142169 .color-N2{color:#BAC2DE;}
-		.d2-2620142169 .color-N3{color:#A6ADC8;}
-		.d2-2620142169 .color-N4{color:#585B70;}
-		.d2-2620142169 .color-N5{color:#45475A;}
-		.d2-2620142169 .color-N6{color:#313244;}
-		.d2-2620142169 .color-N7{color:#1E1E2E;}
-		.d2-2620142169 .color-B1{color:#CBA6f7;}
-		.d2-2620142169 .color-B2{color:#CBA6f7;}
-		.d2-2620142169 .color-B3{color:#6C7086;}
-		.d2-2620142169 .color-B4{color:#585B70;}
-		.d2-2620142169 .color-B5{color:#45475A;}
-		.d2-2620142169 .color-B6{color:#313244;}
-		.d2-2620142169 .color-AA2{color:#f38BA8;}
-		.d2-2620142169 .color-AA4{color:#45475A;}
-		.d2-2620142169 .color-AA5{color:#313244;}
-		.d2-2620142169 .color-AB4{color:#45475A;}
-		.d2-2620142169 .color-AB5{color:#313244;}.appendix text.text{fill:#CDD6F4}.md{--color-fg-default:#CDD6F4;--color-fg-muted:#BAC2DE;--color-fg-subtle:#A6ADC8;--color-canvas-default:#1E1E2E;--color-canvas-subtle:#313244;--color-border-default:#CBA6f7;--color-border-muted:#CBA6f7;--color-neutral-muted:#313244;--color-accent-fg:#CBA6f7;--color-accent-emphasis:#CBA6f7;--color-attention-subtle:#BAC2DE;--color-danger-fg:red;}.sketch-overlay-B1{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-B2{fill:url(#streaks-normal-d2-2620142169);mix-blend-mode:color-burn}.sketch-overlay-B3{fill:url(#streaks-dark-d2-2620142169);mix-blend-mode:overlay}.sketch-overlay-B4{fill:url(#streaks-dark-d2-2620142169);mix-blend-mode:overlay}.sketch-overlay-B5{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-B6{fill:url(#streaks-darker-d2-2620142169);mix-blend-mode:lighten}.sketch-overlay-AA2{fill:url(#streaks-normal-d2-262```

[diff truncated: showing the first 180000 of 285403 characters]
