# Task H1218 (homelab, IaC (Ansible))
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the homelab repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

The user sent these two messages in a row. They are about OpenClaw, which this repository deploys with Ansible.

User request:
Isnt upgrades supposed to be easier now ... when do we got to where I can just click the upgrade button inside the ui

We dont want to enforce a spec version. Why do we do that

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
OpenClaw's own runtime updater (the UI upgrade button) is used; the pinned version/spec enforcement and the custom update script/timer are retired, safely for live hosts (e.g. a migration/retirement step that removes the old timer/script); `make test-unit` and ansible-lint pass.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| test-unit | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |
| ansible-lint | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/ansible/playbooks/openclaw/README.md b/ansible/playbooks/openclaw/README.md
index 41ed61a3..79dc2e9d 100644
--- a/ansible/playbooks/openclaw/README.md
+++ b/ansible/playbooks/openclaw/README.md
@@ -7,7 +7,7 @@ Ansible playbooks for provisioning and managing the OpenClaw AI agent platform.
 | Playbook | Hosts | Description |
 |---|---|---|
 | `openclaw-setup.yaml` | `openclaw` | Full agent provisioning — runtime, channels, models, agents |
-| `openclaw-update.yaml` | `openclaw` | Deploys `update-openclaw.sh` and its weekly timer; `--tags run` updates now |
+| `openclaw-update.yaml` | `openclaw` | Removes the Ansible-managed update timer without updating OpenClaw |
 | `openclaw-backup.yaml` | `openclaw` | Deploys the daily backup timer; `--tags run` backs up now |
 | `refresh-agents.yaml` | `openclaw` | Pulls the `oc-<id>` repos, rewrites `IDENTITY.md` and `INSTRUCTIONS.md`, and sets heartbeat instructions; nothing else |
 | `openclaw-config-shadow.yaml` | `openclaw` | Drift check: renders `openclaw.json.j2` in memory and diffs it against the live file |
@@ -23,10 +23,9 @@ instead, which has no `openclaw` role. `openclaw_role_pin` fails a play that
 would resolve the role anywhere else, or from a clone that is off the pin.
 
 The play never runs that role whole. Its `main.yml` ends by installing
-`openclaw@latest` and registering the result as `openclaw_version`, which
-outranks the pin in `group_vars`. `roles/openclaw_upstream` includes its other
-task files one at a time and mirrors the rest; `roles/openclaw_runtime`
-installs the pinned release. Its mirror of `firewall-linux.yml` leaves out
+`openclaw@latest`. `roles/openclaw_upstream` includes its other task files
+one at a time and mirrors the rest; `roles/openclaw_runtime` handles first
+installation. Its mirror of `firewall-linux.yml` leaves out
 upstream's unattended-upgrades policy: `/etc/apt/apt.conf.d/20auto-upgrades`
 and `50unattended-upgrades` belong to the `baseline` role
 (`playbooks/baseline.yaml --tags baseline-upgrades`). `--tags
@@ -47,63 +46,30 @@ changes the task files `openclaw_upstream` includes or mirrors.
 
 ### Runtime upgrades
 
-`group_vars/openclaw/main.yaml` pins the core and external plugins together.
-Before changing it, check the npm release's Node.js engine requirement and
-availability of matching versions for `openclaw_plugins_external`.
+Use **Settings → Updates** in the OpenClaw Control UI as a gateway administrator.
+Ansible bootstraps missing packages; it does not select the next release for
+an existing installation. Keep backups enabled and choose a maintenance window:
+activating a release restarts the gateway and interrupts active sessions.
 
-```bash
-# From this directory; the real run stops the gateway and ends agent sessions.
-ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1 --tags run --check
-ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1 --tags run
-```
-
-The updater backs up `openclaw.json` under `~openclaw/.openclaw/backups/`
-before running `doctor --fix` with the services stopped. State migration can
-take minutes; leave the systemd update service running until it completes.
-Afterward, verify the installed version, `openclaw config validate --json`,
-and `openclaw health --json` as the `openclaw` user. Confirm both gateway and
-node units are active and external plugins match the pin. `/healthz` proves
-liveness only; `/readyz` can return HTTP 503 while channels initialize.
-Require readiness and inspect the channel and plugin results in `health`
-before declaring the upgrade healthy.
-
-**Doctor blocked by an installed plugin:** the core package can reach the pin
-before Doctor rejects an old plugin's migration contract. An `acpx` failure
-mentioning immutable action order or authority, together with `ENOENT` for an
-`openclaw` peer link under `tmp/plugin-captures/`, can require replacing the
-old plugin payload before migration. When the installed core already matches
-the pin, converge its external plugins through Ansible, then rerun the full
-update:
+Before the first UI upgrade on a host with the weekly updater, schedule a
+maintenance window. The first play retires the timer; the second rewrites
+the gateway environment and re-registers the units without the forced
+wrapper. Re-registration restarts the gateway and interrupts active sessions.
 
 ```bash
-ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1 --tags plugins
-ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1 --tags run
+ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1 --check
+ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1
+ansible-playbook -i ../../inventory/hosts.yaml openclaw-setup.yaml --limit openclaw1 --tags retire-updater,systemd-units --check
+ansible-playbook -i ../../inventory/hosts.yaml openclaw-setup.yaml --limit openclaw1 --tags retire-updater,systemd-units
 ```
 
-The plugin-only run stops the gateway while replacing packages; it does not
-complete Doctor's state migration or service registration. The full rerun and
-health checks above remain required. Do not delete state or migration records
-to bypass the refusal.
-
-**Plugins blocked by an invalid config:** the plugin run needs a config the new
-core accepts, and Doctor, which repairs the config, can be blocked by the old
-plugins above. On 2026.11.5 the key that started this loop was a legacy
-`agents.entries.<id>.heartbeat`. Doctor removes such a key itself, but only
-after converting it into an automation job ("Proactive check (<id>)"). A key
-removed by hand is never converted, and the heartbeat is silently lost. If the
-loop forces a hand edit:
-
-1. Back up `openclaw.json`, remove the key and run `--tags plugins`.
-2. Put the key back, stop the gateway and node, and run
-   `openclaw doctor --fix --non-interactive` as the `openclaw` user.
-3. Start the gateway and node.
-4. Confirm `openclaw automations list --all` shows the job.
-5. Run `openclaw-setup.yaml --tags heartbeats` to write its scratch from
-   `files/agent-heartbeats/<id>.md`.
-
-**Temp root:** 2026.11.5 refuses to start while `~openclaw/.cache` is group-
-or world-writable ("No safe OpenClaw temp root"). `openclaw_runtime` sets it to
-`0755` in both the setup and update playbooks.
+As the `openclaw` user, run `openclaw update --dry-run --json`. Resolve any
+service-inspection warning and confirm `/readyz` is ready before using the UI.
+
+After an update, verify `/readyz`, both user units, `openclaw config validate
+--json`, `openclaw health --json` and `openclaw plugins list --json`. A
+successful core update can still report plugin maintenance warnings. See
+the [upstream update and recovery guide](https://docs.openclaw.ai/install/updating).
 
 Agent model routing is static: `group_vars/openclaw/agents.yaml`
 (`openclaw_agents`) merged with each agent's `oc-<id>/models.yml`, applied via
@@ -165,8 +131,6 @@ files/
 templates/
   openclaw.json.j2         # the whole gateway config
   agent-instructions/      # per-agent AGENTS.md
-  scripts/
-    update-openclaw.sh.j2  # installs the pinned openclaw_version, restarts services
 ```
 
 ## Scope
@@ -183,8 +147,7 @@ Ansible manages:
   `--tags docker-prune`): build cache unused for `openclaw_docker_prune_keep`
   and dangling images. Tagged images are kept, so a superseded LiteLLM tag or an
   agent's old image stays until someone removes it.
-- The OpenClaw install, pinned by `openclaw_version`, and its updates
-  (`update-openclaw.sh`)
+- Initial installation of OpenClaw and required plugins
 - `openclaw.json` — models, channels, and agent registration
 - `.env` — API keys and secrets, rendered by `openclaw_env_file` from
   HashiCorp Vault lookups in `group_vars/openclaw/vars.yaml`
@@ -216,24 +179,17 @@ two layers:
 - **The base unit** (`~/.config/systemd/user/openclaw-{gateway,node}.service`)
   is openclaw's. `roles/openclaw_registration` writes it with
   `openclaw gateway install --force` / `openclaw node install --force`, never
-  by hand, so restart, stop and kill policy follow the installed release. The
-  install runs with `OPENCLAW_WRAPPER=~/.local/bin/openclaw`, so ExecStart
-  launches through the pnpm shim and a package upgrade needs no reinstall to
-  run the new code. It also runs with only the system directories on `PATH`:
-  openclaw builds the unit's `PATH` from the install's environment, and its
-  own audit (`gateway status --json`) flags any pnpm directory it finds there.
+  by hand. OpenClaw selects its own service entry so its updater can identify
+  and restart the running gateway. Do not force the pnpm wrapper or set
+  `OPENCLAW_NO_RESPAWN` or `NODE_COMPILE_CACHE` in the gateway environment.
 - **The drop-in** (`<unit>.d/override.conf`, `roles/openclaw_systemd_overrides`)
   holds only this site's policy, each setting with its reason beside it.
 
 An install restarts its service, and a gateway restart ends every agent
-session, so a setup run installs only when the unit is stale. openclaw has no
-dry run; instead each install records its inputs — release, arguments,
-environment, wrapper, drop-in and `.env` checksums — and the checksum of the unit it wrote, in
-`~/.local/state/openclaw-deploy/<unit>.json`. A later run reinstalls when any
-input changed or the unit no longer matches its record. A run with nothing
-changed restarts nothing; the first run after a version bump reinstalls both
-units once. The installer's own restart replaces the one the play would
-otherwise make for a changed drop-in or `.env`.
+session. Setup reinstalls a missing unit, migrates a forced wrapper, or
+reinstalls when site-managed inputs (arguments, environment, drop-in or `.env`)
+change. It does not reinstall merely because an update changed the release or
+rewrote its own service unit. Avoid running setup during a UI update.
 
 openclaw refuses to install, and the play then fails, when:
 
diff --git a/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml b/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml
index f1bc2371..33a01fcd 100644
--- a/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml
+++ b/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml
@@ -2,22 +2,12 @@
 # Non-secret OpenClaw defaults tracked in Git.
 # Secrets are HashiCorp Vault lookups in group_vars/openclaw/vars.yaml.
 
-# OpenClaw npm package version — single source of truth. Both the
-# fresh-host install in openclaw-setup.yaml and the rendered
-# update-openclaw.sh script (templated from
-# templates/scripts/update-openclaw.sh.j2) read this variable, so the
-# two install paths cannot drift. Pinning replaces the historical
-# `openclaw@latest` (a foot-gun: re-runs silently picked up whatever
-# npm tagged latest). Bump deliberately, then re-run
-# openclaw-update.yaml to roll forward.
-openclaw_version: "2026.11.8"
-
 # V8 old-space ceiling for the gateway, in MiB. openclaw's installer would size
 # it at half the host's RAM, at least 2048 and at most the greater of 8192 or a
-# quarter of RAM: 8192 for this 32 GiB host. It applies none itself to a unit
-# that launches through the CLI wrapper, so the gateway drop-in sets this one.
-# It is a ceiling, not an allocation; openclaw's RSS pressure warning sits at
-# half the heap ceiling.
+# quarter of RAM: 8192 for this 32 GiB host. The gateway drop-in states it
+# through NODE_OPTIONS, so it holds whichever entry the installed unit launches
+# through. It is a ceiling, not an allocation; openclaw's RSS pressure warning
+# sits at half the heap ceiling.
 openclaw_gateway_max_old_space_mib: 8192
 
 # Which networks may reach the gateway port. The gateway binds past loopback so a
@@ -35,17 +25,18 @@ openclaw_ufw_sources:
 openclaw_docker_prune_keep: 168h
 openclaw_docker_prune_on_calendar: daily
 
-# npm plugins the gateway's config names, as install spec and manifest id. Play
-# scope, not a role default: openclaw-update.yaml renders the update script from
-# the play, where role defaults are not visible.
+# npm plugins the gateway's config names, as install spec and manifest id.
+# roles/openclaw_plugins installs one only when it is missing, from the bare
+# spec, so its install record keeps the default intent and Settings → Updates
+# moves it with the core. A plugin already installed is never touched. `npm:`
+# selects the registry, not a version: without it the CLI resolves the package
+# on ClawHub.
 openclaw_plugins_external:
-  - {spec: "@openclaw/slack", id: slack}
-  - {spec: "@openclaw/diagnostics-otel", id: diagnostics-otel}
-  - {spec: "@openclaw/tavily-plugin", id: tavily}
-  - {spec: "@openclaw/acpx", id: acpx}
-  # npm, not ClawHub: ClawHub lags the core releases, so a clawhub: spec pinned
-  # to the core version fails to resolve and the plugin is never current.
-  - {spec: "@openclaw/llama-cpp-provider", id: llama-cpp}
+  - {spec: "npm:@openclaw/slack", id: slack}
+  - {spec: "npm:@openclaw/diagnostics-otel", id: diagnostics-otel}
+  - {spec: "npm:@openclaw/tavily-plugin", id: tavily}
+  - {spec: "npm:@openclaw/acpx", id: acpx}
+  - {spec: "npm:@openclaw/llama-cpp-provider", id: llama-cpp}
 
 # Coding-harness CLIs that acpx spawns, installed as pnpm globals of the service
 # user at exactly these versions. Bump one deliberately and re-run with
@@ -59,10 +50,11 @@ openclaw_harness_clis:
 # is absent, so changing this value moves no existing host to another channel.
 nodejs_version: "24.x"
 
-# The pinned release accepts `node >=24.16.0 <25 || >=26.1.0`; keep the
-# estate's 24.22.1 floor rather than lowering it. openclaw_runtime upgrades
-# nodejs within the channel above to meet it, and fails the run when it cannot.
-# Check `npm view openclaw@<ver> engines` before bumping openclaw_version.
+# The Node.js floor for the release a fresh host installs; keep the estate's
+# 24.22.1 rather than lowering it. openclaw_runtime upgrades nodejs within the
+# channel above to meet it, and fails the run when it cannot. When Settings →
+# Updates refuses a release on its engine range, raise this to the floor
+# `npm view openclaw@<release> engines` names and re-run openclaw-setup.yaml.
 openclaw_nodejs_min_version: "24.22.1"
 
 # Agent-turn (orchestration) timeout — single source of truth for both
diff --git a/ansible/playbooks/openclaw/openclaw-setup.yaml b/ansible/playbooks/openclaw/openclaw-setup.yaml
index 17ce675d..b19895fc 100644
--- a/ansible/playbooks/openclaw/openclaw-setup.yaml
+++ b/ansible/playbooks/openclaw/openclaw-setup.yaml
@@ -141,6 +141,17 @@
           tags: [always]
       tags: [always]
 
+    # Before the runtime and plugin bootstrap below, so the retired weekly
+    # updater can neither fire during this run nor reinstall a fixed release
+    # after it. Fails while that updater is running. openclaw-update.yaml runs
+    # the same role on its own, with no setup run.
+    - name: Retire the Ansible-managed OpenClaw updater
+      ansible.builtin.include_role:
+        name: openclaw_update_retirement
+        apply:
+          tags: [retire-updater]
+      tags: [retire-updater]
+
     # Bootstrap runs the pnpm v10 approve-builds workaround, snapshots
     # the openclaw.json hash for the end-of-play restart decision,
     # clones every per-agent oc-<id> repo (async + wait, with
@@ -161,8 +172,9 @@
       # every tag bucket depend on those facts.
       tags: [always]
 
-    # Before `roles:`: OpenClaw's patch-level Node floor and the pinned pnpm
-    # CLI have to hold before anything below runs the CLI.
+    # Before `roles:`: OpenClaw's patch-level Node floor and, on a fresh host,
+    # the CLI have to hold before anything below runs it. An existing CLI is
+    # left on the release Settings → Updates selected.
     - name: Ensure the Node runtime and openclaw CLI exist
       ansible.builtin.include_role:
         name: openclaw_runtime
@@ -172,7 +184,8 @@
 
   roles:
     # The upstream role's host preparation, without its `openclaw@latest`
-    # install; the pinned release is installed above.
+    # install, which would run on every play; openclaw_runtime installs only
+    # where the CLI is missing.
     - role: openclaw_upstream
       when: openclaw_manage_runtime | default(true) | bool
 
@@ -185,18 +198,6 @@
       tags: [secure-wrappers]
 
   tasks:
-    # Upstream's own install registers its result as `openclaw_version`, which
-    # outranks inventory. Everything below installs `openclaw@<this>`.
-    - name: Require openclaw_version to still be the pinned release
-      ansible.builtin.assert:
-        that:
-          - openclaw_version is string
-        fail_msg: >-
-          openclaw_version is no longer the pin from group_vars; something
-          registered over it: {{ openclaw_version }}
-        quiet: true
-      tags: [always]
-
     # The gateway binds past loopback so a phone can pair, and NetBird routes the
     # server segment to off-LAN admin devices. Traffic arriving that way is
     # masqueraded onto eth0 by the router peer, so it meets ufw as LAN traffic
@@ -517,8 +518,8 @@
     # `openclaw plugins install` validates the live config before it does
     # anything, so every CLI plugin command has to follow the installed config.
     # Same tags as the render: without it the roster on disk is the old one.
-    # apply: adds `plugins` only. The bundled-plugin postinstall is needed after
-    # a core move, which a run without the plugins tag refuses to make.
+    # apply: adds `plugins` only, so --tags plugins reaches the postinstall a
+    # freshly bootstrapped package still needs.
     - name: Install openclaw plugins and CLI tooling
       ansible.builtin.include_role:
         name: openclaw_plugins
@@ -560,9 +561,10 @@
       ansible.builtin.include_role:
         name: openclaw_lifecycle
 
-    # After the units exist and are up: the sync stops and starts them, which
-    # a fresh host cannot do before registration has created them.
-    - name: Bring the openclaw plugins to the pinned release
+    # After the units exist and are up: an install stops and starts them, which
+    # a fresh host cannot do before registration has created them. Installs a
+    # missing plugin only; Settings → Updates moves the installed ones.
+    - name: Install the openclaw plugins that are missing
       ansible.builtin.include_role:
         name: openclaw_plugins
         tasks_from: sync.yaml
diff --git a/ansible/playbooks/openclaw/openclaw-update.yaml b/ansible/playbooks/openclaw/openclaw-update.yaml
index 6ae205fd..828dee91 100644
--- a/ansible/playbooks/openclaw/openclaw-update.yaml
+++ b/ansible/playbooks/openclaw/openclaw-update.yaml
@@ -1,75 +1,46 @@
 ---
-# openclaw-update.yaml — Update OpenClaw to latest and configure auto-updates.
+# openclaw-update.yaml — Retire the Ansible-managed OpenClaw updater.
 #
-# What this does:
-#   1. Deploys the update script to the openclaw server.
-#   2. Installs a systemd user service + weekly timer for automatic updates.
-#   3. Deploys the gateway and node drop-ins and reinstalls a stale unit, as
-#      openclaw-setup.yaml does (roles/openclaw_registration).
+# OpenClaw releases come from Settings → Updates in the Control UI, and this
+# play installs none. It:
+#   1. Removes the weekly openclaw-update.timer, its service and
+#      update-openclaw.sh (roles/openclaw_update_retirement). The timer would
+#      otherwise install the old pin over the release the UI selected.
+#   2. Makes the scheduled gateway restart skip while a native update runs
+#      (roles/openclaw_timers, restart.yaml).
 #
-# NOTE: OpenClaw updates occasionally include breaking changes (config schema
-# changes, new required packages, exec security policy changes). When a major
-# version increment happens, check the release notes before the next auto-update
-# fires, and re-run openclaw-setup.yaml if needed.
+# It refuses while a legacy update is still running, and restarts neither the
+# gateway nor the node. openclaw-setup.yaml does both steps as well; this play
+# does them without the rest of setup.
 #
-# Run manually, from ansible/playbooks/openclaw:
-#   ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml
-#
-# Update now (in addition to deploying):
-#   ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --tags run
+# From ansible/playbooks/openclaw:
+#   ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1 --check
+#   ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1
 
-- name: Deploy OpenClaw auto-update timer
+- name: Retire the pinned OpenClaw updater
   hosts: openclaw
   become: true
+  gather_facts: false
 
   vars:
     openclaw_user: openclaw
     openclaw_home: /home/openclaw
     openclaw_cli: "{{ openclaw_home }}/.local/bin/openclaw"
-    # The unit installs and drop-ins render the port from this; the setup play
-    # defines it too.
-    openclaw_ui_port: 18789
-    scripts_dir: "{{ openclaw_home }}/.openclaw/scripts"
-    update_schedule: "Sun *-*-* 03:00:00" # weekly, Sunday 03:00
-
-  pre_tasks:
-    - name: Check the vendored openclaw role against the pin
-      ansible.builtin.include_role:
-        name: openclaw_role_pin
-        apply:
-          tags: [always]
-      tags: [always]
-
-    - name: Ensure acl package is installed (required for become_user to unprivileged users)
-      ansible.builtin.apt:
-        name: acl
-        state: present
-        update_cache: false
-      tags: [always]
-
-    - name: Ensure Node.js meets the pinned OpenClaw engine requirement
-      ansible.builtin.include_role:
-        name: openclaw_runtime
-        tasks_from: nodejs.yaml
-      tags: [always]
 
-    # Before the update script restarts the gateway, which will not start on a
-    # group-writable ~/.cache (openclaw 2026.11.5).
-    - name: Ensure a temp root the openclaw gateway will accept
+  tasks:
+    # First, so a running legacy update fails the play before anything changes.
+    - name: Retire the legacy update timer, service and script
       ansible.builtin.include_role:
-        name: openclaw_runtime
-        tasks_from: temp_root.yaml
-      tags: [always]
+        name: openclaw_update_retirement
 
-  tasks:
     - name: Resolve openclaw UID
-      ansible.builtin.command: id -u {{ openclaw_user }}
+      ansible.builtin.command:
+        argv: [id, -u, "{{ openclaw_user }}"]
       register: openclaw_uid_result
       changed_when: false
       # Pure read; without this a --check run leaves the uid empty and every
       # openclaw_dbus_env consumer points at /run/user//bus.
       check_mode: false
-      tags: [always]
 
     - name: Set openclaw environment facts
       ansible.builtin.set_fact:
@@ -80,349 +51,11 @@
         openclaw_dbus_env:
           XDG_RUNTIME_DIR: "/run/user/{{ openclaw_uid_result.stdout }}"
           DBUS_SESSION_BUS_ADDRESS: "unix:path=/run/user/{{ openclaw_uid_result.stdout }}/bus"
-      tags: [always]
-
-    - name: Ensure scripts and logs dirs exist
-      ansible.builtin.file:
-        path: "{{ item }}"
-        state: directory
-        owner: "{{ openclaw_user }}"
-        group: "{{ openclaw_user }}"
-        mode: "0750"
-      loop:
-        - "{{ scripts_dir }}"
-        - "{{ openclaw_home }}/.openclaw/logs"
-      tags: [always]
-
-    # ── Update script ──────────────────────────────────────────────────────────
-    # Templated rather than copied so `openclaw_version` (defined in
-    # group_vars/openclaw/main.yaml) flows in as a single source of
-    # truth. Both this rendered script AND the seed install in
-    # openclaw-setup.yaml read the same variable; they cannot drift.
-    - name: Deploy update script
-      ansible.builtin.template:
-        src: templates/scripts/update-openclaw.sh.j2
-        dest: "{{ scripts_dir }}/update-openclaw.sh"
-        owner: "{{ openclaw_user }}"
-        group: "{{ openclaw_user }}"
-        mode: "0750"
-      notify: Restart update timer
-      tags: [always]
-
-    # ── Gateway and node units ─────────────────────────────────────────────────
-    # The same role as openclaw-setup.yaml, never the drop-ins alone: the
-    # drop-ins assume a base unit that launches through the CLI wrapper, and
-    # only the role's stale-gated install writes that. An install restarts its
-    # service itself; the handlers below cover a drop-in change it did not.
-    - name: Deploy the unit drop-ins and reinstall stale units
-      ansible.builtin.include_role:
-        name: openclaw_registration
-        apply:
-          tags: [systemd-units]
-      tags: [systemd-units]
 
-    - name: Restart the gateway when its drop-in changed
-      ansible.builtin.debug:
-        msg: gateway drop-in changed
-      changed_when:
-        - systemd_override is changed
-        - gateway_install is not changed
-      notify: Reload and restart gateway
-      tags: [systemd-units]
-
-    # A gateway reinstall restarts the node too, through PartOf=.
-    - name: Restart the node when its drop-in changed
-      ansible.builtin.debug:
-        msg: node drop-in changed
-      changed_when:
-        - node_systemd_override is changed
-        - node_install is not changed
-        - gateway_install is not changed
-      notify: Reload and restart node
-      tags: [systemd-units]
-
-    # ── systemd service + timer ────────────────────────────────────────────────
-    # The units and the reload below are tagged always: `--tags run` starts this
-    # unit, and it must start the one deployed here, not whatever was loaded.
-    - name: Ensure systemd user dir exists for openclaw
-      ansible.builtin.file:
-        path: "{{ openclaw_home }}/.config/systemd/user"
-        state: directory
-        owner: "{{ openclaw_user }}"
-        group: "{{ openclaw_user }}"
-        mode: "0755"
-      tags: [always]
-
-    - name: Deploy openclaw-update.service
-      ansible.builtin.copy:
-        dest: "{{ openclaw_home }}/.config/systemd/user/openclaw-update.service"
-        owner: "{{ openclaw_user }}"
-        group: "{{ openclaw_user }}"
-        mode: "0644"
-        content: |
-          [Unit]
-          Description=OpenClaw auto-update
-          After=network-online.target
-          Wants=network-online.target
-
-          [Service]
-          Type=oneshot
-          ExecStart={{ scripts_dir }}/update-openclaw.sh
-          StandardOutput=journal
-          StandardError=journal
-          # No start deadline. The one step in the script without its own bound
-          # is doctor's state migration, and killing it is the worst outcome on
-          # offer: the gateway is down for its whole length, and the next run
-          # redoes the work. 2026.9.8's took over 14 min on the per-agent
-          # databases before a 900 s deadline killed it, and about 30 min of
-          # CPU when rerun. Everything else that can
-          # hang — package install, plugin installs, health probes — carries a
-          # timeout in the script, so a run still ends.
-          TimeoutStartSec=infinity
-          # Runs however the script ended, SIGKILL included, which no trap in
-          # the script survives. The marker exists only while the script has
-          # the services stopped and has not restarted them itself.
-          ExecStopPost=/bin/sh -c 'm=%t/openclaw-update.services-stopped; \
-            [ -e "$$m" ] || exit 0; rm -f "$$m"; \
-            systemctl --user --no-block start openclaw-gateway.service openclaw-node.service'
-      notify: Restart update timer
-      tags: [always]
-
-    # Under --check the timer unit may not exist yet and cannot be written, so
-    # the restart handler is skipped there instead of failing on a unit systemd
-    # cannot find. A real run has written it by the time handlers run.
-    - name: Check whether openclaw-update.timer is already deployed
-      ansible.builtin.stat:
-        path: "{{ openclaw_home }}/.config/systemd/user/openclaw-update.timer"
-      register: openclaw_update_timer_unit
-      tags: [always]
-
-    # No Requires= on the service: a timer's Requires= starts that service the
-    # moment the timer starts — at every boot and every timer restart below —
-    # regardless of OnCalendar. The timer activates its service by name.
-    - name: Deploy openclaw-update.timer
-      ansible.builtin.copy:
-        dest: "{{ openclaw_home }}/.config/systemd/user/openclaw-update.timer"
-        owner: "{{ openclaw_user }}"
-        group: "{{ openclaw_user }}"
-        mode: "0644"
-        content: |
-          [Unit]
-          Description=Weekly OpenClaw auto-update
-
-          [Timer]
-          OnCalendar={{ update_schedule }}
-          Persistent=true
-
-          [Install]
-          WantedBy=timers.target
-      notify: Restart update timer
-      tags: [always]
-
-    - name: Reload systemd user daemon
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      ansible.builtin.systemd_service:
-        daemon_reload: true
-        scope: user
-      tags: [always]
-
-    - name: Enable and start update timer
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      # See openclaw-backup.yaml: --now also starts an enabled-but-inactive
-      # unit, so prior state decides changed, not systemctl's output.
-      ansible.builtin.shell: |
-        set -uo pipefail
-        was_enabled=$(systemctl --user is-enabled openclaw-update.timer 2>/dev/null || true)
-        was_active=$(systemctl --user is-active openclaw-update.timer 2>/dev/null || true)
-        systemctl --user enable --now openclaw-update.timer || exit 1
-        [ "$was_enabled" = enabled ] && [ "$was_active" = active ] || echo CHANGED
-      args:
-        executable: /bin/bash
-      register: update_timer_enable
-      changed_when: "'CHANGED' in update_timer_enable.stdout"
-      tags: [always]
-
-    # The 6-hourly gateway restart skips its run while this unit is activating.
-    # Deployed here as well as by openclaw-setup.yaml, because this play is how
-    # an update starts, and the guard has to be in place before it does.
-    - name: Guard the scheduled gateway restart against a running update
+    # After the retirement: the new guard no longer watches
+    # openclaw-update.service, so that service must be confirmed idle and its
+    # timer stopped first.
+    - name: Guard the scheduled gateway restart against a native update
       ansible.builtin.include_role:
         name: openclaw_timers
         tasks_from: restart.yaml
-        apply:
-          tags: [always]
-      tags: [always]
-
-    - name: Show timer status
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      ansible.builtin.command: systemctl --user status openclaw-update.timer --no-pager # noqa: command-instead-of-module
-      register: timer_status
-      changed_when: false
-      failed_when: false
-
-    - name: Print timer status
-      ansible.builtin.debug:
-        msg: "{{ timer_status.stdout_lines }}"
-
-    # ── Optional: run update now ───────────────────────────────────────────────
-    # We launch the update via the systemd user service rather than calling the
-    # script directly. Running through systemctl gives the script a real user
-    # session with a working dbus, so its `systemctl --user` steps actually
-    # work. Calling the script via ansible's become_user fails on dbus
-    # permission denied otherwise.
-    - name: Reset openclaw-update.service result (allow re-run)
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      ansible.builtin.command: systemctl --user reset-failed openclaw-update.service # noqa: command-instead-of-module
-      changed_when: false
-      failed_when: false
-      tags: [run, never]
-
-    # `systemctl start` on a oneshot returns when the run ends, which after a
-    # major release can be most of an hour. Nothing on this side can cut the
-    # run short: the unit has no start deadline, the task has no timeout, and a
-    # dropped connection only loses the client — systemd finishes the job. A
-    # failure is recorded rather than raised, so the log below is printed before
-    # the verdict; that covers a start request refused before the script ran.
-    - name: Run update now
-      tags: [run, never]
-      block:
-        - name: Run update now via openclaw-update.service
-          become: true
-          become_user: "{{ openclaw_user }}"
-          environment: "{{ openclaw_dbus_env }}"
-          ansible.builtin.systemd_service:
-            name: openclaw-update.service
-            state: started
-            scope: user
-      rescue:
-        - name: Record why the update run failed
-          ansible.builtin.set_fact:
-            openclaw_update_start_error: "{{ ansible_failed_result.msg | default('systemctl start failed') }}"
-
-    - name: Read the update run's result
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      ansible.builtin.command: systemctl --user show -P Result openclaw-update.service # noqa: command-instead-of-module
-      register: openclaw_update_result
-      changed_when: false
-      check_mode: false
-      tags: [run, never]
-
-    - name: Show update service log
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      ansible.builtin.command: journalctl --user -u openclaw-update.service -n 60 --no-pager
-      register: update_log
-      changed_when: false
-      check_mode: false
-      tags: [run, never]
-
-    - name: Print update output
-      ansible.builtin.debug:
-        msg: "{{ update_log.stdout_lines }}"
-      tags: [run, never]
-
-    # Under --check nothing ran, and Result still describes the previous run.
-    - name: Fail when the update run failed
-      ansible.builtin.fail:
-        msg: >-
-          openclaw-update.service ended with result
-          '{{ openclaw_update_result.stdout | trim }}'; systemctl start:
-          {{ openclaw_update_start_error | default('ok') }}. The log is above.
-          The script restarts the gateway and node on failure.
-      when:
-        - not ansible_check_mode
-        - openclaw_update_start_error is defined
-          or openclaw_update_result.stdout | trim != 'success'
-      tags: [run, never]
-
-
-    # After the core: a plugin built against the old release breaks at runtime
-    # (Slack, 2026-09-14). Gated exactly like the core-update tasks above, so
-    # only --tags run (or --tags plugins) reaches it and the core is always in
-    # place first. Scheduled updates are covered by the rendered script, which
-    # installs the plugins itself.
-    - name: Bring the openclaw plugins to the pinned release
-      ansible.builtin.include_role:
-        name: openclaw_plugins
-        tasks_from: sync.yaml
-        apply:
-          tags: [plugins, run, never]
-      vars:
-        openclaw_user_uid: "{{ openclaw_uid_result.stdout | trim }}"
-      tags: [plugins, run, never]
-
-    # The units are rendered by the release, so the new one may render them
-    # differently; the install stamps see the changed release and reinstall.
-    # Run here, after the update, rather than at the next play: that restart is
-    # due either way, and this keeps it in the update's window. The scheduled
-    # update runs only the script and leaves this to the next play.
-    - name: Reinstall the units the updated release renders differently
-      ansible.builtin.include_role:
-        name: openclaw_registration
-        apply:
-          tags: [run, never]
-      tags: [run, never]
-
-  handlers:
-    # Two handlers listen on each restart name: the user's systemd is reloaded
-    # first, so the restart sees the unit file as deployed. Handlers run in the
-    # order they are defined here.
-    - name: Reload the user's systemd before restarting the gateway
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      ansible.builtin.systemd_service:
-        daemon_reload: true
-        scope: user
-      listen: Reload and restart gateway
-
-    - name: Reload and restart gateway
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      ansible.builtin.systemd_service:
-        name: openclaw-gateway.service
-        state: restarted
-        scope: user
-
-    - name: Reload the user's systemd before restarting the node
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      ansible.builtin.systemd_service:
-        daemon_reload: true
-        scope: user
-      listen: Reload and restart node
-
-    - name: Reload and restart node
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      ansible.builtin.systemd_service:
-        name: openclaw-node.service
-        state: restarted
-        scope: user
-
-    - name: Restart update timer
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_dbus_env }}"
-      ansible.builtin.systemd_service:
-        name: openclaw-update.timer
-        state: restarted
-        scope: user
-      # `| default(false)`: with --tags run the stat above is not selected, so
-      # under --check the second operand would be an undefined variable rather
-      # than a skip.
-      when: not ansible_check_mode or (openclaw_update_timer_unit.stat.exists | default(false))
diff --git a/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2 b/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2
deleted file mode 100644
index a6558ed9..00000000
--- a/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2
+++ /dev/null
@@ -1,322 +0,0 @@
-#!/usr/bin/env bash
-# update-openclaw.sh — Enforce the pinned OpenClaw version via pnpm, then restart services.
-#
-# Rendered by ansible from `templates/scripts/update-openclaw.sh.j2`. The
-# version below is the single source of truth `openclaw_version` from
-# `group_vars/openclaw/main.yml`. Bump the variable, re-deploy this
-# script, run it. Pinning replaces the historical `@latest` foot-gun
-# (re-runs silently picked up whatever npm tagged latest).
-#
-# Designed to run as the openclaw user (systemd user service or cron).
-# Behaviour: pnpm install -g openclaw@<pinned> is idempotent, but "already
-# installed" is NOT the same as "already deployed" — the no-op path requires
-# the RUNNING gateway to be on the pinned version too. Without that check a
-# half-finished earlier run (package installed, restart never reached) makes
-# every later run exit 0 while the old process keeps serving. A re-run on a
-# host with a NEWER version installed will DOWNGRADE to the pinned version
-# (this is the intended enforcement semantic; bump `openclaw_version` first
-# if that's not what you want).
-#
-# Usage:
-#   update-openclaw.sh             # enforce pin (no-op if already on it)
-#   update-openclaw.sh --force     # restart even if version unchanged
-
-set -euo pipefail
-
-FORCE=false
-for arg in "$@"; do [[ "$arg" == "--force" ]] && FORCE=true; done
-
-export HOME=/home/openclaw
-export PNPM_HOME=/home/openclaw/.local/share/pnpm
-export PATH=/home/openclaw/.local/bin:/home/openclaw/.local/share/pnpm:/usr/local/bin:/usr/bin:/bin
-export XDG_RUNTIME_DIR=/run/user/$(id -u)
-export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus
-
-OC=/home/openclaw/.local/bin/openclaw
-PNPM=$(command -v pnpm || echo /usr/bin/pnpm)
-
-log() { echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] $*"; }
-
-# How long the gateway gets to answer `gateway health` after a start. It takes
-# 3–6 min to listen after a restart on this host, longer straight after a state
-# migration.
-GATEWAY_READY_SECONDS=900
-
-# ── Failsafe ───────────────────────────────────────────────────────────────────
-# Everything below the "stop services" step runs with openclaw down. If any of
-# it fails, or the run is killed, the services have to come back or a failed
-# update becomes an outage.
-#
-# TERM, INT and HUP exit through the EXIT trap: bash's default action for them
-# skips EXIT traps entirely, which is how a killed update once left the gateway
-# down for 1.5 h. SIGKILL skips every trap, so the marker below lets the unit's
-# ExecStopPost start the services from outside; this script removes it on every
-# exit it gets to handle.
-SERVICES_STOPPED=false
-SERVICES_STOPPED_MARKER="$XDG_RUNTIME_DIR/openclaw-update.services-stopped"
-restore_services_on_failure() {
-  local rc=$?
-  trap - EXIT TERM INT HUP
-  if [[ $rc -ne 0 && "$SERVICES_STOPPED" == "true" ]]; then
-    log "ERROR: update failed (exit $rc) — restarting services so a failed update is not an outage"
-    # --no-block: queue the starts and return. A killed run has seconds left,
-    # and the node's start waits on the gateway for minutes.
-    systemctl --user --no-block start openclaw-gateway.service openclaw-node.service 2>&1 || true
-  fi
-  rm -f "$SERVICES_STOPPED_MARKER"
-  exit $rc
-}
-trap restore_services_on_failure EXIT
-trap 'log "Received SIGTERM"; exit 143' TERM
-trap 'log "Received SIGINT"; exit 130' INT
-trap 'log "Received SIGHUP"; exit 129' HUP
-
-# ── Current version ────────────────────────────────────────────────────────────
-BEFORE=$("$OC" --version 2>/dev/null | grep -oP '\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?' || echo "unknown")
-log "Current version: $BEFORE"
-
-# ── Update ─────────────────────────────────────────────────────────────────────
-# Ensure openclaw's postinstall build script is approved before installing.
-# pnpm v10+ blocks lifecycle scripts by default; add openclaw to the allowlist
-# in the global package.json so the postinstall-bundled-plugins.mjs runs and
-# installs bundled deps like @buape/carbon.
-GLOBAL_PKG="$PNPM_HOME/5/package.json"
-if [[ -f "$GLOBAL_PKG" ]] && python3 -c "
-import json, sys
-d = json.load(open('$GLOBAL_PKG'))
-built = d.get('onlyBuiltDependencies', [])
-needed = {'openclaw', '@napi-rs/canvas'}
-if not needed.issubset(set(built)):
-    d['onlyBuiltDependencies'] = sorted(set(built) | needed)
-    json.dump(d, open('$GLOBAL_PKG', 'w'), indent='\t')
-    sys.exit(1)  # changed
-" 2>/dev/null; then
-  : # already set
-else
-  log "Added openclaw to pnpm onlyBuiltDependencies"
-fi
-
-# Pinned version comes from `openclaw_version` in
-# `group_vars/openclaw/main.yml` — single source of truth. The
-# `openclaw-setup.yaml` task that seeds fresh hosts uses the same
-# variable so the two installs cannot drift.
-log "Running: pnpm install -g openclaw@{{ openclaw_version }}"
-# Bounded, like every step here that waits on something external: the unit has
-# no start deadline (see openclaw-update.yaml), so a hang must end here. Every
-# timeout carries -k: a command that ignores SIGTERM is killed 30 s later.
-timeout -k 30 30m "$PNPM" install -g openclaw@{{ openclaw_version }} 2>&1
-
-# Run postinstall manually in case pnpm still skipped it (cached package).
-# This installs bundled plugin deps (e.g. @buape/carbon) that postinstall provides.
-OC_PKG_DIR=$(find "$PNPM_HOME/5/.pnpm" -maxdepth 3 -name "package.json" -path "*/openclaw@*/node_modules/openclaw/package.json" 2>/dev/null | sort -V | tail -1 | sed 's|/package.json||')
-if [[ -n "$OC_PKG_DIR" && -f "$OC_PKG_DIR/scripts/postinstall-bundled-plugins.mjs" ]]; then
-  log "Running postinstall-bundled-plugins.mjs to ensure bundled deps are installed..."
-  timeout -k 30 15m node "$OC_PKG_DIR/scripts/postinstall-bundled-plugins.mjs" 2>&1 || log "WARN: postinstall script failed — check manually"
-fi
-
-AFTER=$("$OC" --version 2>/dev/null | grep -oP '\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?' || echo "unknown")
-log "New version: $AFTER"
-
-# What the gateway is ACTUALLY executing, which is not the same question as what
-# is on disk. pnpm installs into a versioned path and the running process keeps
-# the path it started with, so the command line names its own version.
-#
-# This distinction is the whole point. If an earlier run installed the package
-# and then died before restarting — which 2026.9.1 makes easy, see below — then
-# BEFORE and AFTER are both the new version on the next run, and comparing only
-# those two skips the restart and leaves the old process running forever. Worse,
-# if that earlier run got as far as stopping the services, skipping here leaves
-# openclaw down and reports success.
-RUNNING=$(ps -u "$(id -un)" -o args= 2>/dev/null \
-  | grep -F 'openclaw.mjs gateway' \
-  | grep -oP 'openclaw@\K[0-9]{4}\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?' \
-  | head -1 || true)
-log "Running gateway version: ${RUNNING:-<not running>}"
-
-# Plugins are part of "up to date": a plugin left behind by an earlier failed
-# run would otherwise never be retried, because core and gateway already match
-# the pin. An unreadable plugin list counts as stale rather than converged.
-PLUGIN_IDS="{% for p in openclaw_plugins_external %}{{ p.id }}{{ " " if not loop.last }}{% endfor %}"
-count_stale_plugins() {
-  timeout -k 30 5m "$OC" plugins list --json 2>/dev/null | python3 -c '
-import json, re, sys
-want = set(sys.argv[1].split())
-pin = sys.argv[2]
-raw = sys.stdin.read()
-obj = None
-for m in re.finditer(r"[{\[]", raw):
-    try:
-        cand, _ = json.JSONDecoder().raw_decode(raw[m.start():])
-    except Exception:
-        continue
-    if isinstance(cand, dict) and "plugins" in cand:
-        obj = cand
-        break
-if obj is None:
-    print(len(want))
-else:
-    have = {p.get("id"): p.get("version") for p in obj.get("plugins", [])}
-    print(sum(1 for i in want if have.get(i) != pin))
-' "$PLUGIN_IDS" "{{ openclaw_version }}"
-}
-PLUGINS_STALE=$(count_stale_plugins || echo 1)
-log "Plugins off the pin: ${PLUGINS_STALE:-unknown}"
-
-if [[ "$BEFORE" == "$AFTER" && "$RUNNING" == "$AFTER" && "${PLUGINS_STALE:-1}" == "0" && "$FORCE" == "false" ]]; then
-  log "Already up to date and the gateway is running $RUNNING — nothing to do."
-  exit 0
-fi
-
-if [[ "$BEFORE" != "$AFTER" ]]; then
-  log "Updated: $BEFORE → $AFTER"
-elif [[ "$FORCE" == "true" ]]; then
-  log "Version unchanged ($AFTER) — forcing restart as requested."
-else
-  log "Version unchanged ($AFTER) — converging the running gateway and plugins."
-fi
-
-# ── Service units ─────────────────────────────────────────────────────────────
-# The units launch through the stable CLI symlink, so a package upgrade needs no
-# `gateway/node install`; openclaw-setup.yaml reinstalls them when a release
-# changes what they should contain. Stop the services only after the package is
-# installed, immediately before the remaining asset refresh and restart steps.
-log "Stopping node and gateway before refreshing runtime assets..."
-touch "$SERVICES_STOPPED_MARKER"
-SERVICES_STOPPED=true
-if ! systemctl --user stop openclaw-node.service openclaw-gateway.service 2>&1; then
-  log "ERROR: could not stop the services; refusing to migrate or write plugins under a live gateway"
-  exit 1
-fi
-
-# ── On-disk state migration ───────────────────────────────────────────────────
-# A core release can require a state migration, and the gateway then refuses to
-# start with gateway.maintenance_required — 2026.9.4 did, and it surfaced hours
-# later when the restart timer fired. doctor rewrites the config, so copy first.
-# Only a core the gateway has not yet run needs it: plugin drift alone migrates
-# nothing, and doctor holds the state database for minutes.
-if [[ "$BEFORE" != "$AFTER" || "$RUNNING" != "$AFTER" || "$FORCE" == "true" ]]; then
-  log "Migrating on-disk state for {{ openclaw_version }}..."
-  mkdir -p "$HOME/.openclaw/backups"
-  cp -a "$HOME/.openclaw/openclaw.json" \
-    "$HOME/.openclaw/backups/openclaw.json.pre-doctor.$(date -u +%Y%m%dT%H%M%SZ)" 2>/dev/null || true
-  # Deliberately unbounded. Interrupting the migration is worse than waiting
-  # for it: the per-agent databases alone took over 14 min for 2026.9.8.
-  if ! "$OC" doctor --fix 2>&1; then
-    log "ERROR: doctor --fix failed; services will be restarted by the failsafe"
-    exit 1
-  fi
-else
-  log "Core {{ openclaw_version }} already running — only plugins are off the pin, skipping doctor."
-fi
-
-# ── Plugins at the pinned core ────────────────────────────────────────────────
-# A plugin built against another core breaks at runtime, so the weekly timer has
-# to move both. Execution only reaches here on a real upgrade or --force, and
-# plugin writes need the gateway down, which it now is. Failures are collected
-# rather than fatal: the services come back first, then the script exits
-# non-zero so systemd marks the run failed.
-PLUGIN_FAILURES=0
-for entry in {% for p in openclaw_plugins_external %}"{{ p.spec }}|{{ p.id }}"{{ " " if not loop.last }}{% endfor %}; do
-  pkg="${entry%%|*}"
-  id="${entry##*|}"
-  log "Installing plugin $id at {{ openclaw_version }}..."
-  if ! (cd "$HOME" && timeout -k 30 15m "$OC" plugins install "$pkg@{{ openclaw_version }}" --force) 2>&1; then
-    log "WARN: plugin $id failed to reach {{ openclaw_version }}"
-    PLUGIN_FAILURES=$((PLUGIN_FAILURES + 1))
-  fi
-done
-
-# ── Strip inline secret Environment= lines from base service files ───────────
-# `openclaw {gateway,node} install` bakes every secret env var into the .service
-# file as inline `Environment=` lines that are world-readable via systemctl show.
-# The override.conf already adds `EnvironmentFile=~/.openclaw/.env` so secrets
-# come from a chmod-600 file. We delete the inline secret lines after each
-# install so the base unit no longer leaks them. Pattern matches keys ending
-# in TOKEN/KEY/SECRET/PASSWORD/PASSWD, plus GOG_*/OP_*.
-log "Stripping inline secret Environment= lines from service files..."
-for unit in \
-  "$HOME/.config/systemd/user/openclaw-gateway.service" \
-  "$HOME/.config/systemd/user/openclaw-node.service"; do
-  [[ -f "$unit" ]] || continue
-  sed -i -E '/^Environment="?[A-Z_]*(TOKEN|KEY|SECRET|PASSWORD|PASSWD)[A-Z_]*=/d; /^Environment="?(GOG|OP)_[A-Z_]*=/d' "$unit"
-done
-
-# ── Refresh Control UI assets (break pnpm hardlinks) ─────────────────────────
-# The gateway rejects hardlinked files (rejectHardlinks security check).
-CONTROL_UI_SRC=$(find /home/openclaw/.local/share/pnpm \
-  -path "*/openclaw/dist/control-ui/index.html" -type f 2>/dev/null \
-  | sort -V | tail -1 | sed 's|/index.html$||' || true)
-
-if [[ -n "$CONTROL_UI_SRC" ]]; then
-  log "Refreshing Control UI assets from: $CONTROL_UI_SRC"
-  rm -rf /home/openclaw/control-ui
-  mkdir -p /home/openclaw/control-ui
-  cp -rL "$CONTROL_UI_SRC/." /home/openclaw/control-ui/
-fi
-
-# ── Reload + restart ───────────────────────────────────────────────────────────
-log "Reloading systemd user daemon..."
-systemctl --user daemon-reload
-
-gateway_healthy() { timeout -k 30 60 "$OC" gateway health >/dev/null 2>&1; }
-
-# Exit 78 "SQLite … did not stabilize" is a startup race the unit restarts on,
-# but a run of them exhausts its start limit and leaves it failed; reset-failed
-# and start is the recovery, offered twice before the wait gives up.
-wait_for_gateway() {
-  local deadline=$((SECONDS + GATEWAY_READY_SECONDS)) recoveries=0
-  until gateway_healthy; do
-    if (( SECONDS >= deadline )); then
-      return 1
-    fi
-    if systemctl --user is-failed --quiet openclaw-gateway.service && (( recoveries < 2 )); then
-      recoveries=$((recoveries + 1))
-      log "WARN: gateway unit failed while starting — reset-failed and start ($recoveries/2)"
-      systemctl --user reset-failed openclaw-gateway.service 2>&1 || true
-      systemctl --user start openclaw-gateway.service 2>&1 || true
-    fi
-    sleep 5
-  done
-}
-
-# Gateway first, node once the gateway answers. The node's ExecStartPre gives
-# the gateway two minutes, so a node started beside a gateway that needs three
-# to six fails its first start; under `set -e` that failure used to end this
-# script before the gateway was ever checked. The gateway's Upholds= may start
-# the node early anyway, and its own restart policy carries it until then.
-log "Starting openclaw-gateway..."
-systemctl --user restart openclaw-gateway.service 2>&1 \
-  || log "WARN: gateway restart returned non-zero; the wait below retries it"
-
-log "Waiting up to ${GATEWAY_READY_SECONDS}s for the gateway to become healthy..."
-if ! wait_for_gateway; then
-  log "ERROR: gateway not healthy after ${GATEWAY_READY_SECONDS}s — check: journalctl --user -u openclaw-gateway.service -n 50"
-  exit 1
-fi
-timeout -k 30 60 "$OC" gateway health 2>&1 || true
-
-log "Starting openclaw-node..."
-node_started=false
-for attempt in 1 2 3; do
-  if systemctl --user start openclaw-node.service 2>&1; then
-    node_started=true
-    break
-  fi
-  log "WARN: node start attempt $attempt/3 failed"
-  systemctl --user reset-failed openclaw-node.service 2>&1 || true
-  sleep 10
-done
-if [[ "$node_started" != "true" ]]; then
-  log "ERROR: openclaw-node would not start against a healthy gateway — check: journalctl --user -u openclaw-node.service -n 50"
-  exit 1
-fi
-
-# Both services are up: from here a failure must not restart them.
-SERVICES_STOPPED=false
-rm -f "$SERVICES_STOPPED_MARKER"
-
-if [[ "${PLUGIN_FAILURES:-0}" -gt 0 ]]; then
-  log "ERROR: $PLUGIN_FAILURES plugin(s) did not reach {{ openclaw_version }} — gateway is up on a mixed set"
-  exit 1
-fi
-log "Update complete: $BEFORE → $AFTER"
diff --git a/ansible/roles/openclaw_config/tasks/render.yaml b/ansible/roles/openclaw_config/tasks/render.yaml
index 08916a73..e7224579 100644
--- a/ansible/roles/openclaw_config/tasks/render.yaml
+++ b/ansible/roles/openclaw_config/tasks/render.yaml
@@ -120,7 +120,7 @@
 - name: Refuse to install a config the gateway would reject
   ansible.builtin.fail:
     msg: >-
-      openclaw {{ openclaw_version | default('(installed)') }} rejects the
+      The installed openclaw rejects the
       rendered config, so the live file is untouched. Fix
       templates/openclaw.json.j2, then re-run:
       {{ (verdict.issues | default(verdict.errors) | default([]))
diff --git a/ansible/roles/openclaw_env_file/templates/env.j2 b/ansible/roles/openclaw_env_file/templates/env.j2
index 1e5c5f8f..6d4f871c 100644
--- a/ansible/roles/openclaw_env_file/templates/env.j2
+++ b/ansible/roles/openclaw_env_file/templates/env.j2
@@ -23,8 +23,11 @@ SLACK_BOT_TOKEN={{ vault_slack_bot_token }}
 {% if openrouter_api_key | length > 0 %}
 OPENROUTER_API_KEY={{ openrouter_api_key }}
 {% endif %}
-NODE_COMPILE_CACHE=/var/tmp/openclaw-compile-cache
-OPENCLAW_NO_RESPAWN=1
+{# No NODE_COMPILE_CACHE or OPENCLAW_NO_RESPAWN. Both reach the gateway
+   through this file, and openclaw's updater documents each as stalling a
+   release switch: the respawn flag restarts the old gateway in-process instead
+   of the prepared release, and an inherited compile cache loses the
+   launcher's readiness connection, so the trial rolls back. #}
 OPENCLAW_HOOKS_TOKEN={{ vault_openclaw_hooks_token }}
 {# Automatic PR-open review master switch — read by the
    github-webhook-bridge to gate its automatic PR-review
diff --git a/ansible/roles/openclaw_plugins/tasks/main.yaml b/ansible/roles/openclaw_plugins/tasks/main.yaml
index 579d2c2c..1995859c 100644
--- a/ansible/roles/openclaw_plugins/tasks/main.yaml
+++ b/ansible/roles/openclaw_plugins/tasks/main.yaml
@@ -1,8 +1,8 @@
 ---
 # The externalized @openclaw/* npm plugins (openclaw_plugins_external) are
-# installed and kept at the core release by tasks/sync.yaml, which the
-# playbooks include separately because an install or update stops the
-# gateway.
+# installed by tasks/sync.yaml when missing, which the playbooks include
+# separately because an install stops the gateway. Their releases after that
+# follow the core through Settings → Updates.
 # ── Local note-capture plugin ─────────────────────────────────────
 # Unlike the externalized npm plugins, note-capture is a local
 # plain-ESM plugin whose source lives in this repo
@@ -124,67 +124,73 @@
 # Run the openclaw postinstall script manually to install bundled
 # plugin dependencies (e.g. @buape/carbon, sharp, koffi).
 #
-# Postinstall takes ~18s, so first resolve the active openclaw
-# package dir and check for a sentinel that the script populates
-# (node_modules/@buape/carbon/package.json — one of the explicit
-# BUNDLED_PLUGIN_INSTALL_TARGETS). On fresh installs and after a
-# pnpm openclaw upgrade the nested node_modules is empty until
-# postinstall runs, so the sentinel correctly flags both cases.
-- name: Locate active openclaw package dir
-  ansible.builtin.shell: |
-    set -euo pipefail
-    find {{ openclaw_home }}/.local/share/pnpm/5/.pnpm -maxdepth 4 \
-      -name "package.json" -path "*/openclaw@*/node_modules/openclaw/package.json" \
-      2>/dev/null | sort -V | tail -1 | sed 's|/package.json||'
-  args:
-    executable: /bin/bash
+# Only for the package openclaw_runtime bootstrapped, which leaves the marker
+# below until this has run. Every later release is staged by the native
+# updater, which keeps the release's bundled dependencies and verifies the
+# package tree it publishes; editing that tree from here would break the
+# verification and could land in a release that is not the one serving.
+- name: Check for a bootstrapped package that still needs its postinstall
+  ansible.builtin.stat:
+    path: "{{ openclaw_home }}/.local/state/openclaw-deploy/postinstall-pending"
+  register: openclaw_postinstall_pending
+
+- name: Run the postinstall of the bootstrapped package
+  when: openclaw_postinstall_pending.stat.exists
   become: true
   become_user: "{{ openclaw_user }}"
-  register: openclaw_package_dir_lookup
-  changed_when: false
-  # Pure read. Without this, --check skips the shell module, stdout is empty,
-  # and the next task fails claiming the package dir does not exist — which is
-  # what made a --check run of this playbook unusable.
-  check_mode: false
+  block:
+    # A fresh host has the one release the bootstrap installed.
+    - name: Locate the bootstrapped openclaw package dir
+      ansible.builtin.shell: |
+        set -euo pipefail
+        find {{ openclaw_home }}/.local/share/pnpm/5/.pnpm -maxdepth 4 \
+          -name "package.json" -path "*/openclaw@*/node_modules/openclaw/package.json" \
+          2>/dev/null | sort -V | tail -1 | sed 's|/package.json||'
+      args:
+        executable: /bin/bash
+      register: openclaw_package_dir_lookup
+      changed_when: false
+      check_mode: false
 
-- name: Fail if openclaw package dir not found
-  ansible.builtin.fail:
-    msg: "openclaw package dir not found under {{ openclaw_home }}/.local/share/pnpm/5/.pnpm"
-  when: openclaw_package_dir_lookup.stdout | trim | length == 0
+    - name: Fail if openclaw package dir not found
+      ansible.builtin.fail:
+        msg: "openclaw package dir not found under {{ openclaw_home }}/.local/share/pnpm/5/.pnpm"
+      when: openclaw_package_dir_lookup.stdout | trim | length == 0
 
-- name: Check bundled plugin postinstall sentinel
-  ansible.builtin.stat:
-    path: "{{ openclaw_package_dir_lookup.stdout | trim }}/node_modules/@buape/carbon/package.json"
-  become: true
-  become_user: "{{ openclaw_user }}"
-  register: openclaw_postinstall_sentinel
+    # The script populates node_modules/@buape/carbon, one of its explicit
+    # BUNDLED_PLUGIN_INSTALL_TARGETS; ~18s saved when it already ran.
+    - name: Check bundled plugin postinstall sentinel
+      ansible.builtin.stat:
+        path: "{{ openclaw_package_dir_lookup.stdout | trim }}/node_modules/@buape/carbon/package.json"
+      register: openclaw_postinstall_sentinel
 
-# openclaw 2026.4.21 postinstall-bundled-plugins.mjs treats ANY symlink
-# under dist/ as "unsafe dist entry" and aborts. pnpm install always
-# creates dist/extensions/*/node_modules/.bin/* symlinks, so we must
-# strip them before the postinstall sentinel check runs. See #57737 +
-# the 2026.4.21 release-note thread on the postinstall safety rewrite.
-- name: Strip pnpm-created .bin symlinks from bundled extensions (2026.4.21 postinstall guard)
-  ansible.builtin.shell: |
-    set -euo pipefail
-    find "{{ openclaw_package_dir_lookup.stdout | trim }}/dist/extensions" \
-      -type d -name .bin -prune -exec rm -rf {} +
-  args:
-    executable: /bin/bash
-  become: true
-  become_user: "{{ openclaw_user }}"
-  when: not openclaw_postinstall_sentinel.stat.exists
-  changed_when: false
+    # openclaw 2026.4.21 postinstall-bundled-plugins.mjs treats ANY symlink
+    # under dist/ as "unsafe dist entry" and aborts. pnpm install always
+    # creates dist/extensions/*/node_modules/.bin/* symlinks, so we must
+    # strip them before the postinstall runs. See #57737 + the 2026.4.21
+    # release-note thread on the postinstall safety rewrite.
+    - name: Strip pnpm-created .bin symlinks from bundled extensions (2026.4.21 postinstall guard)
+      ansible.builtin.shell: |
+        set -euo pipefail
+        find "{{ openclaw_package_dir_lookup.stdout | trim }}/dist/extensions" \
+          -type d -name .bin -prune -exec rm -rf {} +
+      args:
+        executable: /bin/bash
+      when: not openclaw_postinstall_sentinel.stat.exists
+      changed_when: false
 
-- name: Run openclaw postinstall for bundled plugin deps
-  ansible.builtin.shell: |
-    set -euo pipefail
-    cd "{{ openclaw_package_dir_lookup.stdout | trim }}"
-    node scripts/postinstall-bundled-plugins.mjs
-  args:
-    executable: /bin/bash
-  become: true
-  become_user: "{{ openclaw_user }}"
-  environment: "{{ openclaw_path_env }}"
-  when: not openclaw_postinstall_sentinel.stat.exists
-  changed_when: false
+    - name: Run openclaw postinstall for bundled plugin deps
+      ansible.builtin.shell: |
+        set -euo pipefail
+        cd "{{ openclaw_package_dir_lookup.stdout | trim }}"
+        node scripts/postinstall-bundled-plugins.mjs
+      args:
+        executable: /bin/bash
+      environment: "{{ openclaw_path_env }}"
+      when: not openclaw_postinstall_sentinel.stat.exists
+      changed_when: true
+
+    - name: Clear the pending postinstall
+      ansible.builtin.file:
+        path: "{{ openclaw_home }}/.local/state/openclaw-deploy/postinstall-pending"
+        state: absent
diff --git a/ansible/roles/openclaw_plugins/tasks/sync.yaml b/ansible/roles/openclaw_plugins/tasks/sync.yaml
index bc156ede..fc2a18d7 100644
--- a/ansible/roles/openclaw_plugins/tasks/sync.yaml
+++ b/ansible/roles/openclaw_plugins/tasks/sync.yaml
@@ -1,7 +1,11 @@
 ---
+# Installs the external plugins that are missing, and nothing else: one that is
+# installed, on whatever release, belongs to the native updater, which moves
+# official plugins with the core when Settings → Updates switches releases.
+#
 # openclaw 2026.9.x refuses plugin writes while a gateway owns the state
-# directory, so installs and updates run with it stopped. The CLI is run from
-# the service user's home: a cwd it cannot read fails with EACCES.
+# directory, so installs run with it stopped. The CLI is run from the service
+# user's home: a cwd it cannot read fails with EACCES.
 - name: Read the installed openclaw plugins
   become: true
   become_user: "{{ openclaw_user }}"
@@ -12,21 +16,18 @@
   register: openclaw_plugins_list
   changed_when: false
   # A probe that cannot read the installed set must not be mistaken for an
-  # empty one: that would stop the gateway and reinstall every plugin.
+  # empty one: that would stop the gateway and install over every plugin.
   failed_when:
     - openclaw_plugins_list.rc != 0
     - not ansible_check_mode
   check_mode: false
   tags: [plugins]
 
-- name: Name the plugins to install or bring to the core release
+- name: Name the plugins that are missing
   ansible.builtin.set_fact:
-    openclaw_plugins_present: "{{ _present }}"
     openclaw_plugins_wanted: >-
       {{ openclaw_plugins_external
-         | rejectattr('id', 'in', _present | selectattr('version', 'defined')
-                                          | selectattr('version', 'equalto', openclaw_version)
-                                          | map(attribute='id') | list)
+         | rejectattr('id', 'in', _present | map(attribute='id') | list)
          | list }}
   vars:
     _present: >-
@@ -45,7 +46,7 @@
   when: ansible_check_mode
   tags: [plugins]
 
-- name: Bring the plugins to the core release
+- name: Install the missing plugins with the gateway stopped
   when:
     - openclaw_plugins_wanted | length > 0
     - not ansible_check_mode or openclaw_gateway_unit.stat.exists
@@ -61,12 +62,15 @@
       environment:
         XDG_RUNTIME_DIR: "/run/user/{{ openclaw_user_uid }}"
 
-    # Versioned: an unversioned spec takes the registry's newest, which pairs a
-    # pinned core with a newer plugin. --force replaces a present one.
-    - name: Install the plugins at the core release
-      ansible.builtin.command: >-
-        {{ openclaw_cli }} plugins install {{ item.spec }}@{{ openclaw_version }} --force
-      args:
+    # Unversioned: the CLI picks the newest release compatible with the
+    # installed core, and the install record keeps the default intent, which
+    # the native updater converges to each core it activates. A version here
+    # would be recorded as an explicit pin. --force confirms the npm source,
+    # which a non-interactive install cannot do at a prompt; nothing is
+    # replaced, since only a missing plugin gets here.
+    - name: Install the missing plugins
+      ansible.builtin.command:
+        argv: ["{{ openclaw_cli }}", plugins, install, "{{ item.spec }}", --force]
         chdir: "{{ openclaw_home }}"
       become: true
       become_user: "{{ openclaw_user }}"
diff --git a/ansible/roles/openclaw_registration/defaults/main.yaml b/ansible/roles/openclaw_registration/defaults/main.yaml
index 21882e41..ce06cb45 100644
--- a/ansible/roles/openclaw_registration/defaults/main.yaml
+++ b/ansible/roles/openclaw_registration/defaults/main.yaml
@@ -1,19 +1,22 @@
 ---
 openclaw_registration_unit_dir: "{{ openclaw_home }}/.config/systemd/user"
-# Where the inputs and result of the last install of each unit are recorded.
+# Where the inputs of the last install of each unit are recorded.
 openclaw_registration_stamp_dir: "{{ openclaw_home }}/.local/state/openclaw-deploy"
-# The stable CLI shim pnpm keeps pointed at the current release. Installed
-# units launch through it, so a package upgrade needs no reinstall to move the
-# services onto the new code.
-openclaw_registration_wrapper: "{{ openclaw_home }}/.local/bin/openclaw"
 # Set per include for a unit whose start waits on the gateway.
 openclaw_registration_needs_gateway: false
 # The environment an install runs in. openclaw builds the unit's PATH from it
 # and adds $PNPM_HOME and $PNPM_HOME/bin whether they exist or not, which its
-# own audit then reports as gateway-path-nonminimal. The units launch through
-# the wrapper and need no package manager on their PATH, so the install sees
-# only the system dirs; openclaw adds ~/.local/bin and its other user dirs.
+# own audit then reports as gateway-path-nonminimal. The services need no
+# package manager on their PATH, and the native updater finds the
+# installation's pnpm without one, so the install sees only the system dirs;
+# openclaw adds ~/.local/bin and its other user dirs.
+#
+# OPENCLAW_WRAPPER is set empty, which is how openclaw is told to drop a
+# wrapper an earlier install persisted. The unit then starts through the entry
+# openclaw generates — its resident launcher once Settings → Updates has
+# converted the installation — which the updater can identify, restart and roll
+# back. A wrapper, the pnpm shim included, makes it refuse the restart.
 openclaw_registration_install_env:
   HOME: "{{ openclaw_home }}"
   PATH: /usr/local/bin:/usr/bin:/bin
-  OPENCLAW_WRAPPER: "{{ openclaw_registration_wrapper }}"
+  OPENCLAW_WRAPPER: ""
diff --git a/ansible/roles/openclaw_registration/tasks/install_unit.yaml b/ansible/roles/openclaw_registration/tasks/install_unit.yaml
index c7aee1d7..49191015 100644
--- a/ansible/roles/openclaw_registration/tasks/install_unit.yaml
+++ b/ansible/roles/openclaw_registration/tasks/install_unit.yaml
@@ -3,45 +3,36 @@
 # unit on disk. Every install restarts its service, and a gateway restart ends
 # every agent session, so `install --force` is never run just to be sure.
 #
-# openclaw has no dry run, so "could differ" is decided from the inputs. The
-# unit openclaw renders follows from the release doing the rendering, the
-# install arguments, the environment it runs in, the wrapper it launches
-# through, the effective definition it reads back, drop-in included, and the
-# state directory's .env. Each install records those inputs
-# and the checksum of the unit it left behind. The next run installs again when
-# an input changed or the unit no longer matches — a new release, edited
-# arguments or drop-in, or the file rewritten by anything else. A release that
-# happens to render an identical unit still counts as a change: the one restart
-# that costs is the price of never missing a template change. A changed drop-in
-# or .env costs nothing extra, since it needs a restart to take effect anyway.
+# openclaw has no dry run, so "could differ" is decided from what this role
+# controls: the install arguments, the environment it runs in, the effective
+# definition openclaw reads back, drop-in included, and the state directory's
+# .env. Each install records those inputs, and the next run installs again when
+# one changed or the unit is missing.
+#
+# The release is not an input, and neither is the unit's content. Settings →
+# Updates switches releases and rewrites the service definition itself: the
+# first update converts the unit to openclaw's resident launcher, and later
+# ones refresh it through `gateway install --force`. A reinstall keyed on either
+# would restart the gateway after every update for nothing, or race an update
+# that is still settling its trial.
+#
+# One part of the content does count. A unit with OPENCLAW_WRAPPER persisted
+# in its environment launches through that wrapper — this role used to set the
+# pnpm shim there — which hides the installation from the native updater, so
+# it refuses to restart it. Such a unit is reinstalled with the wrapper
+# cleared, whatever the record says. Records from before the change carry
+# other inputs, so every unit installed that way is reinstalled once anyway.
 #
 # Expects openclaw_registration_unit and openclaw_registration_install_argv;
 # openclaw_registration_needs_gateway waits for a healthy gateway first.
 # Registers openclaw_registration_install; it is changed only when an install
 # ran, and the service has then already been restarted by openclaw.
-# A dry run on a host without the CLI yet (its install was skipped) cannot ask
-# it; the missing unit then makes the install due anyway.
-- name: "Find the openclaw CLI ({{ openclaw_registration_unit }})"
-  ansible.builtin.stat:
-    path: "{{ openclaw_cli }}"
-  register: openclaw_registration_cli
-
-- name: "Read the installed openclaw release ({{ openclaw_registration_unit }})"
-  ansible.builtin.command:
-    argv: ["{{ openclaw_cli }}", --version]
-  environment: "{{ openclaw_path_env }}"
-  become: true
-  become_user: "{{ openclaw_user }}"
-  register: openclaw_registration_release
-  changed_when: false
-  check_mode: false
-  when: openclaw_registration_cli.stat.exists or not ansible_check_mode
-
-- name: "Checksum the installed unit ({{ openclaw_registration_unit }})"
-  ansible.builtin.stat:
-    path: "{{ openclaw_registration_unit_dir }}/{{ openclaw_registration_unit }}"
-    checksum_algorithm: sha256
-  register: openclaw_registration_unit_stat
+- name: "Read the installed unit ({{ openclaw_registration_unit }})"
+  ansible.builtin.slurp:
+    src: "{{ openclaw_registration_unit_dir }}/{{ openclaw_registration_unit }}"
+  register: openclaw_registration_unit_raw
+  # A missing unit decides below that an install is due.
+  failed_when: false
 
 - name: "Checksum the unit's drop-in ({{ openclaw_registration_unit }})"
   ansible.builtin.stat:
@@ -69,20 +60,19 @@
   ansible.builtin.set_fact:
     openclaw_registration_inputs: "{{ _inputs }}"
     openclaw_registration_stale: >-
-      {{ not openclaw_registration_unit_stat.stat.exists
+      {{ openclaw_registration_unit_raw.content is not defined
          or _stamp.inputs | default('') != _inputs
-         or _stamp.unit_sha256 | default('') != openclaw_registration_unit_stat.stat.checksum }}
+         or _unit is regex('^Environment=.*OPENCLAW_WRAPPER=[^\s"]', multiline=true) }}
   vars:
     _inputs:
-      release: "{{ openclaw_registration_release.stdout | default('') | trim }}"
       argv: "{{ openclaw_registration_install_argv }}"
-      wrapper: "{{ openclaw_registration_wrapper }}"
       environment: "{{ openclaw_registration_install_env | combine(openclaw_dbus_env) }}"
       dropin_sha256: "{{ openclaw_registration_dropin_stat.stat.checksum | default('') }}"
       dotenv_sha256: "{{ openclaw_registration_dotenv_stat.stat.checksum | default('') }}"
     _stamp: >-
       {{ (openclaw_registration_stamp_raw.content | b64decode | from_json)
          if openclaw_registration_stamp_raw.content is defined else {} }}
+    _unit: "{{ openclaw_registration_unit_raw.content | default('') | b64decode }}"
 
 - name: "Report the install a real run would do ({{ openclaw_registration_unit }})"
   ansible.builtin.debug:
@@ -124,13 +114,6 @@
     tasks_from: strip_secrets.yaml
   when: openclaw_registration_install is changed
 
-- name: "Checksum the unit the install left ({{ openclaw_registration_unit }})"
-  ansible.builtin.stat:
-    path: "{{ openclaw_registration_unit_dir }}/{{ openclaw_registration_unit }}"
-    checksum_algorithm: sha256
-  register: openclaw_registration_new_unit
-  when: openclaw_registration_install is changed
-
 - name: "Ensure the install record directory exists ({{ openclaw_registration_unit }})"
   ansible.builtin.file:
     path: "{{ openclaw_registration_stamp_dir }}"
@@ -140,12 +123,10 @@
   become_user: "{{ openclaw_user }}"
   when: openclaw_registration_install is changed
 
-- name: "Record the inputs and result of the install ({{ openclaw_registration_unit }})"
+- name: "Record the inputs of the install ({{ openclaw_registration_unit }})"
   ansible.builtin.copy:
     dest: "{{ openclaw_registration_stamp_dir }}/{{ openclaw_registration_unit }}.json"
-    content: >-
-      {{ {'inputs': openclaw_registration_inputs,
-          'unit_sha256': openclaw_registration_new_unit.stat.checksum} | to_nice_json }}
+    content: "{{ {'inputs': openclaw_registration_inputs} | to_nice_json }}"
     owner: "{{ openclaw_user }}"
     group: "{{ openclaw_user }}"
     mode: "0644"
diff --git a/ansible/roles/openclaw_runtime/meta/main.yaml b/ansible/roles/openclaw_runtime/meta/main.yaml
index 7d0331fa..b59c5f43 100644
--- a/ansible/roles/openclaw_runtime/meta/main.yaml
+++ b/ansible/roles/openclaw_runtime/meta/main.yaml
@@ -1,9 +1,11 @@
 ---
 galaxy_info:
   role_name: openclaw_runtime
+  author: Lars W. Andersen
+  license: MIT
   description: >
-    Node.js and the pnpm-installed openclaw CLI. Included with tags [always];
-    both tasks carry that tag themselves.
+    Node.js, and the pnpm-installed openclaw CLI on a host that has none.
+    Included with tags [always]; its tasks carry that tag themselves.
   min_ansible_version: "2.12"
   platforms:
     - name: Ubuntu
diff --git a/ansible/roles/openclaw_runtime/tasks/install.yaml b/ansible/roles/openclaw_runtime/tasks/install.yaml
index 12d0ec31..b2f6614c 100644
--- a/ansible/roles/openclaw_runtime/tasks/install.yaml
+++ b/ansible/roles/openclaw_runtime/tasks/install.yaml
@@ -1,6 +1,11 @@
 ---
 # Node.js and the pnpm-seeded openclaw CLI. Must exist before the gateway can
 # be configured at all.
+#
+# Bootstrap only. This installs the current stable release on a host that has
+# no CLI and never moves one that exists: releases are chosen in the Control UI
+# (Settings → Updates), whose updater stages, trials and rolls back each one
+# itself. A run that reinstalled the package here would overwrite that choice.
 - name: Ensure the Node.js runtime meets OpenClaw's engine requirement
   ansible.builtin.include_tasks: nodejs.yaml
   tags: [always]
@@ -9,163 +14,41 @@
   ansible.builtin.include_tasks: temp_root.yaml
   tags: [always]
 
-# pnpm seeds `{{ openclaw_cli }}` at the pinned version, and is not gated on
-# the binary existing — a bumped `openclaw_version` must apply.
-- name: Check whether openclaw is already installed
-  ansible.builtin.stat:
-    path: "{{ openclaw_cli }}"
-  become: true
-  become_user: "{{ openclaw_user }}"
-  register: openclaw_cli_before
-  tags: [always]
-
-- name: Read the installed openclaw version
-  become: true
-  become_user: "{{ openclaw_user }}"
-  environment: "{{ openclaw_path_env }}"
-  ansible.builtin.command: "{{ openclaw_cli }} --version"
-  register: openclaw_version_before
-  changed_when: false
-  failed_when: false
-  check_mode: false
-  when: openclaw_cli_before.stat.exists
-  tags: [always]
-
-# Before the install, not after: pnpm repoints the stable CLI, and the six-hour
-# restart timer would then load the new core with the old plugins.
-- name: Refuse a core upgrade this run cannot follow with the plugin sync
-  ansible.builtin.fail:
-    msg: >-
-      openclaw would move to {{ openclaw_version }}, but the selected tags
-      exclude the plugin sync, which would leave the new core with plugins built
-      against the old one. Re-run without --tags, or add --tags plugins.
-  vars:
-    # The token, compared for equality: a substring test passes 2026.9.4 against
-    # an installed 2026.9.40 or 2026.9.4-beta. An unreadable version counts as a
-    # change, which is the safe side of this gate.
-    _installed_core: >-
-      {{ (openclaw_version_before.stdout | default(''))
-         | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
-  when:
-    - openclaw_cli_before.stat.exists
-    - _installed_core != openclaw_version
-    - "'all' not in ansible_run_tags"
-    - not (ansible_run_tags | intersect(['plugins']))
-  tags: [always]
-
-- name: Ensure pnpm openclaw install (seeds ~/.local/bin/openclaw on fresh hosts)
+# `creates` is the whole gate: once the CLI exists, the native updater owns the
+# package, its launchers and the state migrations a release needs. stdin is
+# closed so a pnpm build-approval prompt fails instead of waiting.
+- name: Install openclaw when the CLI is missing
   become: true
   become_user: "{{ openclaw_user }}"
   environment: "{{ openclaw_path_env }}"
   ansible.builtin.shell: |
     set -euo pipefail
-    pnpm install -g openclaw@{{ openclaw_version }}
+    pnpm install -g openclaw@latest </dev/null
   args:
     executable: /bin/bash
-  register: gateway_seed_install
-  # pnpm prints "Progress: resolved" on a no-op too, so its output says nothing
-  # about a change. The install succeeded, so the pin is what is installed now:
-  # it changed exactly when the CLI was missing or on another release.
-  vars:
-    _core_before: >-
-      {{ (openclaw_version_before.stdout | default(''))
-         | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
-  changed_when: >-
-    not openclaw_cli_before.stat.exists or _core_before != openclaw_version
+    chdir: "{{ openclaw_home }}"
+    creates: "{{ openclaw_cli }}"
+  register: openclaw_runtime_bootstrap
   tags: [always]
 
-# A core release can require an on-disk state migration, and the gateway then
-# refuses to start with gateway.maintenance_required. 2026.9.4 did, and the
-# failure surfaced hours later when the restart timer fired, not during the
-# deploy. Migrate here, while someone is watching. `doctor --fix` rewrites the
-# config, so the copy is taken first.
-- name: Migrate on-disk state after a core upgrade
-  vars:
-    # It stops the services and lets doctor rewrite the config, so it is gated
-    # on the release installed before this run, which is also what decides the
-    # install's changed state above.
-    _core_before: >-
-      {{ (openclaw_version_before.stdout | default(''))
-         | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
-  when:
-    # An unreadable version is not evidence of a match: migrate, which is
-    # idempotent, rather than skip and meet maintenance_required at the next
-    # timer-driven restart.
-    - openclaw_cli_before.stat.exists
-    - _core_before != openclaw_version
-    - not ansible_check_mode
+# pnpm v10 skips the package's postinstall, which roles/openclaw_plugins runs by
+# hand. The marker carries that debt to the next run if this one stops before
+# the plugins role, and keeps the workaround off packages the updater manages.
+# Both roles name the same path.
+- name: Mark the bootstrapped package for its postinstall
+  become: true
+  become_user: "{{ openclaw_user }}"
+  when: openclaw_runtime_bootstrap is changed
   tags: [always]
   block:
-    - name: Copy the config before the migration rewrites it
-      ansible.builtin.copy:
-        src: "{{ openclaw_home }}/.openclaw/openclaw.json"
-        dest: "{{ openclaw_home }}/.openclaw/backups/openclaw.json.pre-doctor.{{ lookup('pipe', 'date -u +%Y%m%dT%H%M%SZ') }}"
-        remote_src: true
-        owner: "{{ openclaw_user }}"
-        group: "{{ openclaw_user }}"
-        mode: "0600"
-      failed_when: false
-      changed_when: false
-
-    - name: Stop the services for the migration
-      ansible.builtin.systemd_service:
-        name: "{{ item }}"
-        state: stopped
-        scope: user
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment:
-        XDG_RUNTIME_DIR: "/run/user/{{ openclaw_user_uid }}"
-      loop:
-        - openclaw-node
-        - openclaw-gateway
-
-    - name: Run the state migration
-      ansible.builtin.command: "{{ openclaw_cli }} doctor --fix"
-      args:
-        chdir: "{{ openclaw_home }}"
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment: "{{ openclaw_path_env }}"
-      register: openclaw_doctor_fix
-      changed_when: "'Auto-migrated legacy state' in (openclaw_doctor_fix.stdout | default(''))"
-
-    # openclaw_lifecycle is a long way off, and a tag selection may never reach
-    # it. The units this block stopped are started here.
-    - name: Start the services again after the migration
-      ansible.builtin.systemd_service:
-        name: "{{ item }}"
-        state: started
-        scope: user
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment:
-        XDG_RUNTIME_DIR: "/run/user/{{ openclaw_user_uid }}"
-      loop:
-        - openclaw-gateway
-        - openclaw-node
-
-  # The services are down here. A migration that fails must not leave the fleet
-  # there while the play aborts: openclaw_lifecycle is far too late.
-  rescue:
-    - name: Bring the services back after a failed migration
-      ansible.builtin.systemd_service:
-        name: "{{ item }}"
-        state: started
-        scope: user
-      become: true
-      become_user: "{{ openclaw_user }}"
-      environment:
-        XDG_RUNTIME_DIR: "/run/user/{{ openclaw_user_uid }}"
-      loop:
-        - openclaw-gateway
-        - openclaw-node
-      failed_when: false
-
-    - name: Report the failed migration
-      ansible.builtin.fail:
-        msg: >-
-          openclaw doctor --fix failed after the services were stopped. They were
-          started again; the copy taken before the migration is under
-          {{ openclaw_home }}/.openclaw/backups/."
-
+    - name: Ensure the deploy state directory exists
+      ansible.builtin.file:
+        path: "{{ openclaw_home }}/.local/state/openclaw-deploy"
+        state: directory
+        mode: "0755"
+
+    - name: Record the pending postinstall
+      ansible.builtin.file:
+        path: "{{ openclaw_home }}/.local/state/openclaw-deploy/postinstall-pending"
+        state: touch
+        mode: "0644"
diff --git a/ansible/roles/openclaw_runtime/tasks/nodejs.yaml b/ansible/roles/openclaw_runtime/tasks/nodejs.yaml
index b119f603..10111e3e 100644
--- a/ansible/roles/openclaw_runtime/tasks/nodejs.yaml
+++ b/ansible/roles/openclaw_runtime/tasks/nodejs.yaml
@@ -17,10 +17,11 @@
   check_mode: false
   tags: [always]
 
-# `latest` is intentional: the pinned OpenClaw package requires a minimum
-# patch release, while the NodeSource node_24.x repository supplies the newest
-# compatible patch available to the host. Do not refresh every APT source here:
-# an unrelated repository signature failure would block this service upgrade.
+# `latest` is intentional: the OpenClaw release a fresh host installs requires a
+# minimum patch release, while the NodeSource node_24.x repository supplies the
+# newest compatible patch available to the host. Do not refresh every APT
+# source here: an unrelated repository signature failure would block this
+# service upgrade.
 - name: Upgrade Node.js when OpenClaw requires a newer patch release
   # noqa package-latest
   ansible.builtin.apt:
@@ -51,8 +52,8 @@
         (openclaw_runtime_node_version_final.stdout | trim | regex_replace('^v', ''))
         is version(openclaw_nodejs_min_version, '>=', version_type='semver')
     fail_msg: >-
-      OpenClaw {{ openclaw_version }} requires Node.js >=
-      {{ openclaw_nodejs_min_version }}, but the host has
+      OpenClaw requires Node.js >= {{ openclaw_nodejs_min_version }}, but the
+      host has
       {{ openclaw_runtime_node_version_final.stdout | default('no version output') }}.
   when:
     - not ansible_check_mode
diff --git a/ansible/roles/openclaw_sanity_checks/tasks/main.yaml b/ansible/roles/openclaw_sanity_checks/tasks/main.yaml
index 2b5947b5..6ac3d89c 100644
--- a/ansible/roles/openclaw_sanity_checks/tasks/main.yaml
+++ b/ansible/roles/openclaw_sanity_checks/tasks/main.yaml
@@ -128,6 +128,16 @@
     XDG_RUNTIME_DIR: "/run/user/{{ ansible_facts['getent_passwd'][openclaw_user][1] }}"
   changed_when: false
 
+# The release Settings → Updates selected, not one this play chose.
+- name: "Sanity: read the installed openclaw release"
+  ansible.builtin.command:
+    argv: ["{{ openclaw_cli }}", --version]
+  environment: "{{ openclaw_path_env }}"
+  become: true
+  become_user: "{{ openclaw_user }}"
+  register: sanity_openclaw_release
+  changed_when: false
+
 - name: Summary
   # OpenClaw is reached via Cloudflare (wss://openclaw.factus.dk) — the
   # gateway.controlUi.allowedOrigins template default. No overlay step.
@@ -139,7 +149,7 @@
   # anyone opening the browser; the dashboard is optional human monitoring.
   ansible.builtin.debug:
     msg:
-      - "OpenClaw {{ openclaw_version }} healthy (gateway probed on /healthz)."
+      - "{{ sanity_openclaw_release.stdout | trim }} healthy (gateway probed on /healthz)."
       - "Dashboard: https://openclaw.factus.dk/#token=<token>"
       - "Token: vault kv get -mount=kv -field=auth_token openclaw/openclaw-gateway"
       # Rendered from openclaw_local_providers so this message has no second
diff --git a/ansible/roles/openclaw_single_runtime/tasks/main.yaml b/ansible/roles/openclaw_single_runtime/tasks/main.yaml
index 887316b3..1727dbf6 100644
--- a/ansible/roles/openclaw_single_runtime/tasks/main.yaml
+++ b/ansible/roles/openclaw_single_runtime/tasks/main.yaml
@@ -1,9 +1,10 @@
 ---
 # ── No global CLI ──────────────────────────────────────────────
-# The CLI we maintain is the pinned pnpm one under ~/.local/bin, installed and
-# upgraded by update-openclaw.sh. A global npm install at /usr/bin/openclaw
-# would win PATH for every shell (ssh login, sudo -u) and drift ahead of the
-# pin, so none is allowed to exist.
+# The CLI we maintain is the pnpm one under ~/.local/bin: openclaw_runtime
+# installs it on a fresh host and Settings → Updates moves it after that. A
+# global npm install at /usr/bin/openclaw would win PATH for every shell (ssh
+# login, sudo -u) and run another release than the gateway, so none is allowed
+# to exist.
 - name: Remove the role-installed global openclaw CLI symlink
   ansible.builtin.file:
     path: /usr/bin/openclaw
@@ -19,7 +20,7 @@
 # Ubuntu's ~/.profile adds ~/.local/bin to PATH, but bash reads ~/.bash_profile
 # INSTEAD of ~/.profile when it exists — and this user's ~/.bash_profile only
 # sources ~/.bashrc, which returns early for non-interactive shells. Without
-# this block the pinned CLI is not on a login shell's PATH. Services are
+# this block the maintained CLI is not on a login shell's PATH. Services are
 # unaffected either way: they get PATH from openclaw_path_env.
 - name: Put ~/.local/bin on PATH for the openclaw user's login shells
   ansible.builtin.blockinfile:
@@ -31,8 +32,8 @@
     marker: "# {mark} ANSIBLE MANAGED — openclaw CLI on PATH"
     insertbefore: BOF
     block: |
-      # The maintained openclaw CLI is the pinned pnpm one here, not a global
-      # install. update-openclaw.sh upgrades this path.
+      # The maintained openclaw CLI is the pnpm one here, not a global
+      # install. Settings → Updates in the Control UI moves its release.
       case ":$PATH:" in
         *":$HOME/.local/bin:"*) ;;
         *) PATH="$HOME/.local/bin:$PATH" ;;
diff --git a/ansible/roles/openclaw_systemd_overrides/tasks/gateway_override.yaml b/ansible/roles/openclaw_systemd_overrides/tasks/gateway_override.yaml
index b2c4cb4b..cecfa66e 100644
--- a/ansible/roles/openclaw_systemd_overrides/tasks/gateway_override.yaml
+++ b/ansible/roles/openclaw_systemd_overrides/tasks/gateway_override.yaml
@@ -33,11 +33,12 @@
       # copy taken at install time and goes stale on a rotation; this file is
       # read after it, so its values win.
       EnvironmentFile={{ openclaw_home }}/.openclaw/.env
-      # openclaw sizes the heap with a node flag in ExecStart, and a unit that
-      # launches through the CLI wrapper has no node command line to carry it.
-      # V8's own default here is a ~4 GiB heap, and openclaw's memory
-      # diagnostics warn at half the heap ceiling — about 2.1 GiB of RSS, which
-      # the gateway reaches routinely while its main heap sits under 1 GiB.
+      # Stated here rather than left to the node flag openclaw may put in
+      # ExecStart, so the ceiling holds whichever entry the unit launches
+      # through, its resident launcher's child included. V8's own default here
+      # is a ~4 GiB heap, and openclaw's memory diagnostics warn at half the
+      # heap ceiling — about 2.1 GiB of RSS, which the gateway reaches
+      # routinely while its main heap sits under 1 GiB.
       Environment=NODE_OPTIONS=--max-old-space-size={{ openclaw_gateway_max_old_space_mib }}
   register: systemd_override
 
diff --git a/ansible/roles/openclaw_timers/defaults/main.yaml b/ansible/roles/openclaw_timers/defaults/main.yaml
index 441245ed..a914f179 100644
--- a/ansible/roles/openclaw_timers/defaults/main.yaml
+++ b/ansible/roles/openclaw_timers/defaults/main.yaml
@@ -1,6 +1,8 @@
 ---
 openclaw_user: openclaw
 openclaw_home: "/home/{{ openclaw_user }}"
+# The scheduled restart's update-idle check runs `<cli> update status`.
+openclaw_cli: "{{ openclaw_home }}/.local/bin/openclaw"
 
 # Scheduled gateway restart — bounds openclaw#78435.
 openclaw_restart_every: 6h
diff --git a/ansible/roles/openclaw_timers/files/openclaw-update-idle.py b/ansible/roles/openclaw_timers/files/openclaw-update-idle.py
new file mode 100755
index 00000000..74c8e413
--- /dev/null
+++ b/ansible/roles/openclaw_timers/files/openclaw-update-idle.py
@@ -0,0 +1,87 @@
+#!/usr/bin/env python3
+"""ExecCondition of openclaw-restart.service: exit 0 only when OpenClaw
+reports no update in progress.
+
+Usage: openclaw-update-idle.py <openclaw CLI>
+
+A native update (Settings -> Updates) stops the gateway, starts the prepared
+release on trial and rolls back on a failed trial. A scheduled restart in that
+window starts or replaces the release under trial. systemd skips the restart on
+exit 1-254 and runs it only on 0, so anything that does not prove the
+installation idle counts as busy. The reason goes to the journal.
+
+Managed by Ansible (roles/openclaw_timers).
+"""
+
+from __future__ import annotations
+
+import json
+import os
+import signal
+import subprocess
+import sys
+import tempfile
+
+# `update status` limits its own inspection to 30 s. The rest is CLI start-up.
+TIMEOUT_SECONDS = 120
+# Seconds for the registry availability check, which this does not need.
+CHECK_TIMEOUT_SECONDS = "10"
+# Top-level keys of `update status --json`: a run is active, its progress is
+# unknown, or update history could not be read.
+BUSY_KEYS = ("activeRun", "runStatusPending", "runStatusError")
+
+
+def busy(reason: str) -> int:
+    print(f"skipping the scheduled gateway restart: {reason}", flush=True)
+    return 1
+
+
+def main(argv: list[str]) -> int:
+    if len(argv) != 1:
+        return busy("usage: openclaw-update-idle.py <openclaw CLI>")
+    command = [argv[0], "update", "status", "--json", "--timeout", CHECK_TIMEOUT_SECONDS]
+    # Output goes to files, not pipes: a helper process that outlives a killed
+    # CLI would hold a pipe open and block the read.
+    with tempfile.TemporaryFile() as out, tempfile.TemporaryFile() as err:
+        try:
+            proc = subprocess.Popen(
+                command,
+                stdin=subprocess.DEVNULL,
+                stdout=out,
+                stderr=err,
+                cwd=os.path.expanduser("~"),
+                start_new_session=True,
+            )
+        except OSError as exc:
+            return busy(f"cannot run {argv[0]}: {exc}")
+        try:
+            returncode = proc.wait(timeout=TIMEOUT_SECONDS)
+        except subprocess.TimeoutExpired:
+            # The CLI is not reaped yet, so its process group still exists.
+            os.killpg(proc.pid, signal.SIGKILL)
+            proc.wait()
+            return busy(f"update status did not answer within {TIMEOUT_SECONDS} s")
+        out.seek(0)
+        stdout = out.read().decode("utf-8", "replace")
+        err.seek(0)
+        stderr = err.read().decode("utf-8", "replace").strip()
+
+    if returncode != 0:
+        return busy(f"update status exited {returncode}: {stderr[-500:]}")
+    try:
+        status = json.loads(stdout)
+    except ValueError:
+        return busy("update status printed no JSON")
+    if not isinstance(status, dict):
+        return busy("update status printed no JSON object")
+    found = [key for key in BUSY_KEYS if key in status]
+    if found:
+        run = status.get("activeRun")
+        phase = run.get("phase") if isinstance(run, dict) else None
+        detail = f" (phase {phase})" if phase else ""
+        return busy(f"update status reports {', '.join(found)}{detail}")
+    return 0
+
+
+if __name__ == "__main__":
+    sys.exit(main(sys.argv[1:]))
diff --git a/ansible/roles/openclaw_timers/tasks/restart.yaml b/ansible/roles/openclaw_timers/tasks/restart.yaml
index 6fb3a74f..f3215d89 100644
--- a/ansible/roles/openclaw_timers/tasks/restart.yaml
+++ b/ansible/roles/openclaw_timers/tasks/restart.yaml
@@ -1,4 +1,13 @@
 ---
+# Deployed before the unit: it is the restart's ExecCondition.
+- name: Deploy the update-idle check for the scheduled restart
+  ansible.builtin.copy:
+    src: openclaw-update-idle.py
+    dest: "{{ openclaw_home }}/.local/bin/openclaw-update-idle.py"
+    owner: "{{ openclaw_user }}"
+    group: "{{ openclaw_user }}"
+    mode: "0755"
+
 # openclaw/openclaw#78435: the Slack start-account phase blocks the gateway
 # event loop for minutes and accumulates until agents stop replying. Closed
 # upstream by a stale bot, not by a fix — last real report confirmed it on
@@ -15,11 +24,11 @@
       timer_description: Periodic openclaw gateway restart (openclaw#78435 mitigation)
       condition_path: "{{ openclaw_home }}/.config/systemd/user/openclaw-gateway.service"
       exec_start: /usr/bin/systemctl --user restart openclaw-gateway.service
-      # Skip while an update runs. Restarting a stopped gateway starts it, and
-      # one started under doctor's state migration contends with it for the
-      # database. `is-active` cannot tell: a running oneshot is "activating".
-      exec_condition: >-
-        /bin/sh -c 'test "$$(systemctl --user show -P ActiveState openclaw-update.service)" != activating'
+      # Skip while a native update (Settings → Updates) runs. The update stops
+      # the gateway, starts the new release on trial and can roll it back; a
+      # restart in that window starts or replaces the release under trial.
+      # Passes only when `openclaw update status` reports no run in progress.
+      exec_condition: "%h/.local/bin/openclaw-update-idle.py {{ openclaw_cli }}"
       on_boot: "{{ openclaw_restart_every | default('6h') }}"
       on_unit_active: "{{ openclaw_restart_every | default('6h') }}"
       randomized_delay: "120"
diff --git a/ansible/roles/openclaw_timers/tasks/unit.yaml b/ansible/roles/openclaw_timers/tasks/unit.yaml
index 20a24613..76259114 100644
--- a/ansible/roles/openclaw_timers/tasks/unit.yaml
+++ b/ansible/roles/openclaw_timers/tasks/unit.yaml
@@ -64,11 +64,14 @@
     or oc_timer_service_unit.changed
     or oc_timer_timer_unit.changed
 
-# Restart when the unit content moved, so a changed interval or command takes
-# effect on the same run instead of at the next natural fire.
-- name: "Restart {{ oc_timer.name }}.timer after a unit change"
+# Restart when the .timer moved, so a changed interval takes effect on the same
+# run instead of at the next natural fire. A .service change needs only the
+# reload above: the next activation runs the new definition. A restart costs
+# more than it looks: a timer whose OnBootSec= is in the past elapses at once
+# when started, so restarting openclaw-restart.timer restarts the gateway.
+- name: "Restart {{ oc_timer.name }}.timer after a timer change"
   ansible.builtin.command: systemctl --user restart {{ oc_timer.name }}.timer
   environment: "{{ openclaw_path_env | combine(openclaw_dbus_env) }}"
   become_user: "{{ openclaw_user }}"
-  when: oc_timer_service_unit.changed or oc_timer_timer_unit.changed
+  when: oc_timer_timer_unit.changed
   changed_when: true
diff --git a/ansible/roles/openclaw_update_retirement/defaults/main.yaml b/ansible/roles/openclaw_update_retirement/defaults/main.yaml
new file mode 100644
index 00000000..92e80bf7
--- /dev/null
+++ b/ansible/roles/openclaw_update_retirement/defaults/main.yaml
@@ -0,0 +1,6 @@
+---
+openclaw_user: openclaw
+openclaw_home: "/home/{{ openclaw_user }}"
+
+# Where openclaw-update.yaml installed the legacy units.
+openclaw_update_retirement_unit_dir: "{{ openclaw_home }}/.config/systemd/user"
diff --git a/ansible/roles/openclaw_update_retirement/meta/main.yaml b/ansible/roles/openclaw_update_retirement/meta/main.yaml
new file mode 100644
index 00000000..a80012e4
--- /dev/null
+++ b/ansible/roles/openclaw_update_retirement/meta/main.yaml
@@ -0,0 +1,17 @@
+---
+galaxy_info:
+  role_name: openclaw_update_retirement
+  author: Lars W. Andersen
+  license: MIT
+  min_ansible_version: "2.14"
+  description: >-
+    Removes the pinned OpenClaw updater that openclaw-update.yaml once
+    deployed: openclaw-update.timer, openclaw-update.service and
+    update-openclaw.sh. Refuses while a legacy update runs and never touches
+    the gateway or node units.
+  platforms:
+    - name: Ubuntu
+      versions:
+        - jammy
+        - noble
+dependencies: []
diff --git a/ansible/roles/openclaw_update_retirement/tasks/main.yaml b/ansible/roles/openclaw_update_retirement/tasks/main.yaml
new file mode 100644
index 00000000..ce1d4530
--- /dev/null
+++ b/ansible/roles/openclaw_update_retirement/tasks/main.yaml
@@ -0,0 +1,26 @@
+---
+# Retires the pinned updater that openclaw-update.yaml used to deploy: the
+# weekly openclaw-update.timer, its oneshot openclaw-update.service and
+# update-openclaw.sh. Releases now come from Settings → Updates, and the timer
+# would install the old pin over the release the UI selected.
+#
+# Stops and disables the timer only. A running openclaw-update.service is
+# refused, not stopped: it may have the gateway down, and stopping it hands
+# recovery to its ExecStopPost. Nothing here starts, stops or restarts the
+# gateway or the node.
+- name: Resolve the openclaw user's UID
+  ansible.builtin.command:
+    argv: [id, -u, "{{ openclaw_user }}"]
+  register: openclaw_update_retirement_uid
+  changed_when: false
+  # Exit 1 is no such user, for whom no updater was ever deployed.
+  failed_when: openclaw_update_retirement_uid.rc not in [0, 1]
+  check_mode: false
+
+- name: Retire the legacy updater
+  ansible.builtin.import_tasks: retire.yaml
+  vars:
+    openclaw_update_retirement_env:
+      XDG_RUNTIME_DIR: "/run/user/{{ openclaw_update_retirement_uid.stdout | trim }}"
+      DBUS_SESSION_BUS_ADDRESS: "unix:path=/run/user/{{ openclaw_update_retirement_uid.stdout | trim }}/bus"
+  when: openclaw_update_retirement_uid.rc == 0
diff --git a/ansible/roles/openclaw_update_retirement/tasks/retire.yaml b/ansible/roles/openclaw_update_retirement/tasks/retire.yaml
new file mode 100644
index 00000000..925dfbd1
--- /dev/null
+++ b/ansible/roles/openclaw_update_retirement/tasks/retire.yaml
@@ -0,0 +1,138 @@
+---
+# systemctl through `shell`, as in openclaw_timers: the systemd module probes
+# the user bus before `environment:` is in effect.
+
+# Read-only, so it runs under --check too and a dry run shows the refusal.
+- name: Read the legacy updater's systemd state
+  become: true
+  become_user: "{{ openclaw_user }}"
+  environment: "{{ openclaw_update_retirement_env }}"
+  ansible.builtin.shell: |
+    set -uo pipefail
+    # No user manager means nothing is loaded and nothing can fire; only the
+    # files are left.
+    if [ ! -S "$XDG_RUNTIME_DIR/systemd/private" ]; then
+      echo '{"manager": "absent", "service_active": "inactive", "service_load": "not-found",' \
+        '"timer_active": "inactive", "timer_load": "not-found", "timer_file": ""}'
+      exit 0
+    fi
+    # An unreachable bus reads as empty states, which would pass for
+    # "nothing to retire".
+    systemctl --user show --property=Version >/dev/null || exit 1
+    service_active=$(systemctl --user show -P ActiveState openclaw-update.service) || exit 1
+    service_load=$(systemctl --user show -P LoadState openclaw-update.service) || exit 1
+    timer_active=$(systemctl --user show -P ActiveState openclaw-update.timer) || exit 1
+    timer_load=$(systemctl --user show -P LoadState openclaw-update.timer) || exit 1
+    timer_file=$(systemctl --user show -P UnitFileState openclaw-update.timer) || exit 1
+    printf '{"manager": "running", "service_active": "%s", "service_load": "%s", "timer_active": "%s", "timer_load": "%s", "timer_file": "%s"}\n' \
+      "$service_active" "$service_load" "$timer_active" "$timer_load" "$timer_file"
+  args:
+    executable: /bin/bash
+  register: openclaw_update_retirement_probe
+  changed_when: false
+  check_mode: false
+
+- name: Record the legacy updater's state
+  ansible.builtin.set_fact:
+    openclaw_update_retirement_state: "{{ openclaw_update_retirement_probe.stdout | from_json }}"
+
+# A oneshot is `activating` while its script runs and `deactivating` while
+# ExecStopPost runs. Both end on their own.
+- name: Refuse while a legacy update is running
+  ansible.builtin.assert:
+    that: openclaw_update_retirement_state.service_active in ['inactive', 'failed']
+    fail_msg: >-
+      openclaw-update.service is {{ openclaw_update_retirement_state.service_active }}
+      on {{ inventory_hostname }}; retirement needs it inactive or failed. A
+      legacy update is running and may have the gateway stopped. Nothing was
+      changed. Wait for it to end (journalctl --user -u openclaw-update.service
+      as {{ openclaw_user }}), then rerun.
+    quiet: true
+
+- name: Stop and disable the legacy update timer
+  become: true
+  become_user: "{{ openclaw_user }}"
+  environment: "{{ openclaw_update_retirement_env }}"
+  ansible.builtin.shell: |
+    set -uo pipefail
+    changed=
+    active=$(systemctl --user show -P ActiveState openclaw-update.timer) || exit 1
+    case "$active" in
+      inactive | failed) ;;
+      *) systemctl --user stop openclaw-update.timer || exit 1; changed=1 ;;
+    esac
+    file_state=$(systemctl --user show -P UnitFileState openclaw-update.timer) || exit 1
+    case "$file_state" in
+      enabled* | linked*) systemctl --user disable openclaw-update.timer || exit 1; changed=1 ;;
+    esac
+    # The timer can have started a run after the state was read.
+    service=$(systemctl --user show -P ActiveState openclaw-update.service) || exit 1
+    case "$service" in
+      inactive | failed) ;;
+      *)
+        echo "openclaw-update.service started before its timer stopped and is $service." \
+          "The timer is stopped and every file is kept. Wait for the update to end, then rerun." >&2
+        exit 1
+        ;;
+    esac
+    [ -n "$changed" ] && echo CHANGED || true
+  args:
+    executable: /bin/bash
+  register: openclaw_update_retirement_timer
+  changed_when: "'CHANGED' in openclaw_update_retirement_timer.stdout"
+  when:
+    - openclaw_update_retirement_state.manager == 'running'
+    - openclaw_update_retirement_state.timer_active not in ['inactive', 'failed']
+      or openclaw_update_retirement_state.timer_file is match('(enabled|linked)')
+
+# As the openclaw user: it owns these paths, and a symlink it planted cannot
+# turn the removal on a path outside its reach.
+- name: Remove the legacy updater's units, script and timer stamp
+  become: true
+  become_user: "{{ openclaw_user }}"
+  ansible.builtin.file:
+    path: "{{ item }}"
+    state: absent
+  loop:
+    - "{{ openclaw_update_retirement_unit_dir }}/timers.target.wants/openclaw-update.timer"
+    - "{{ openclaw_update_retirement_unit_dir }}/openclaw-update.timer"
+    - "{{ openclaw_update_retirement_unit_dir }}/openclaw-update.timer.d"
+    - "{{ openclaw_update_retirement_unit_dir }}/openclaw-update.service"
+    - "{{ openclaw_update_retirement_unit_dir }}/openclaw-update.service.d"
+    - "{{ openclaw_home }}/.openclaw/scripts/update-openclaw.sh"
+    # Persistent=true kept the last trigger time here.
+    - "{{ openclaw_home }}/.local/share/systemd/timers/stamp-openclaw-update.timer"
+  register: openclaw_update_retirement_files
+
+# Also runs when the probe found a unit still loaded, so a reload that failed
+# after an earlier run removed the files is retried rather than never again.
+- name: Reload the user manager and confirm the legacy units are gone
+  become: true
+  become_user: "{{ openclaw_user }}"
+  environment: "{{ openclaw_update_retirement_env }}"
+  ansible.builtin.shell: |
+    set -uo pipefail
+    systemctl --user daemon-reload || exit 1
+    for u in openclaw-update.timer openclaw-update.service; do
+      # A unit that failed before its file went stays listed until reset.
+      # Tolerated: it fails on a unit that is not loaded; the check below decides.
+      systemctl --user reset-failed "$u" 2>/dev/null || true
+      load=$(systemctl --user show -P LoadState "$u") || exit 1
+      active=$(systemctl --user show -P ActiveState "$u") || exit 1
+      if [ "$load" != not-found ] || [ "$active" != inactive ]; then
+        echo "$u is $load and $active after its files were removed; expected not-found and inactive." >&2
+        exit 1
+      fi
+    done
+  args:
+    executable: /bin/bash
+  # Unloading what is already stopped and removed changes nothing further.
+  changed_when: false
+  when:
+    - openclaw_update_retirement_state.manager == 'running'
+    - openclaw_update_retirement_timer is changed
+      or openclaw_update_retirement_files is changed
+      or openclaw_update_retirement_state.timer_load != 'not-found'
+      or openclaw_update_retirement_state.service_load != 'not-found'
+      or openclaw_update_retirement_state.timer_active != 'inactive'
+      or openclaw_update_retirement_state.service_active != 'inactive'
diff --git a/ansible/roles/openclaw_upstream/meta/main.yaml b/ansible/roles/openclaw_upstream/meta/main.yaml
index 9f7f8f01..f81473e5 100644
--- a/ansible/roles/openclaw_upstream/meta/main.yaml
+++ b/ansible/roles/openclaw_upstream/meta/main.yaml
@@ -8,7 +8,7 @@ galaxy_info:
     The host preparation from the vendored openclaw-ansible role, without its
     openclaw install. Includes the upstream task files one at a time and
     mirrors the pnpm layout from its openclaw.yml; openclaw_runtime installs
-    the pinned release.
+    openclaw where it is missing.
   platforms:
     - name: Ubuntu
       versions:
diff --git a/ansible/roles/openclaw_upstream/tasks/main.yaml b/ansible/roles/openclaw_upstream/tasks/main.yaml
index 843a3721..edb64a53 100644
--- a/ansible/roles/openclaw_upstream/tasks/main.yaml
+++ b/ansible/roles/openclaw_upstream/tasks/main.yaml
@@ -2,11 +2,10 @@
 # The vendored openclaw-ansible role, minus its openclaw install.
 #
 # Run whole, upstream's main.yml ends in openclaw.yml, which installs
-# `openclaw@latest` and registers the result as `openclaw_version`. A
-# registered variable outranks inventory, and it is registered even when the
-# task is skipped, so every reader of the pin after it gets a dict. The pinned
-# install is openclaw_runtime's. This role includes upstream's task files one
-# at a time instead, and pnpm.yaml mirrors the rest of openclaw.yml.
+# `openclaw@latest` on every run, over the release Settings → Updates
+# selected. openclaw_runtime installs it only where the CLI is missing. This
+# role includes upstream's task files one at a time instead, and pnpm.yaml
+# mirrors the rest of openclaw.yml.
 # firewall.yaml mirrors firewall-linux.yml, minus the apt.conf.d files the
 # baseline role owns.
 #
diff --git a/scripts/ci/tests/test_openclaw_update_idle.py b/scripts/ci/tests/test_openclaw_update_idle.py
new file mode 100644
index 00000000..856731dc
--- /dev/null
+++ b/scripts/ci/tests/test_openclaw_update_idle.py
@@ -0,0 +1,92 @@
+"""openclaw-update-idle.py lets the scheduled gateway restart run only when
+`openclaw update status --json` proves no update is in progress.
+
+Runs the real script against a stub CLI. Anything short of a clean status
+without an active run must skip the restart: a restart during a native update
+starts or replaces the release under trial.
+"""
+
+from __future__ import annotations
+
+import importlib.util
+import json
+import shutil
+import textwrap
+import time
+from pathlib import Path
+
+import pytest
+
+ROOT = Path(__file__).resolve().parents[3]
+SCRIPT = ROOT / "ansible" / "roles" / "openclaw_timers" / "files" / "openclaw-update-idle.py"
+
+pytestmark = pytest.mark.skipif(shutil.which("bash") is None, reason="needs bash")
+
+
+def load_guard():
+    spec = importlib.util.spec_from_file_location("openclaw_update_idle", SCRIPT)
+    module = importlib.util.module_from_spec(spec)
+    spec.loader.exec_module(module)
+    return module
+
+
+def stub_cli(tmp_path: Path, body: str) -> Path:
+    cli = tmp_path / "openclaw"
+    cli.write_text("#!/usr/bin/env bash\n" + textwrap.dedent(body))
+    cli.chmod(0o755)
+    return cli
+
+
+def status_cli(tmp_path: Path, status: dict) -> Path:
+    status_file = tmp_path / "status.json"
+    status_file.write_text(json.dumps(status))
+    return stub_cli(
+        tmp_path,
+        f"""\
+        [ "$*" = "update status --json --timeout 10" ] || {{ echo "unexpected: $*" >&2; exit 2; }}
+        cat '{status_file}'
+        """,
+    )
+
+
+def test_idle_status_lets_the_restart_run(tmp_path):
+    cli = status_cli(tmp_path, {"lastRun": {"runId": "r1", "status": "succeeded"}})
+    assert load_guard().main([str(cli)]) == 0
+
+
+@pytest.mark.parametrize(
+    "status",
+    [
+        {"activeRun": {"runId": "r2", "phase": "activating"}, "lastRun": {"runId": "r1"}},
+        {"runStatusError": "Update history inspection unavailable"},
+        {"runStatusError": "database busy", "runStatusPending": "offline-maintenance"},
+    ],
+    ids=["active-run", "history-unreadable", "offline-maintenance"],
+)
+def test_run_in_progress_or_unknown_skips_the_restart(tmp_path, status, capsys):
+    cli = status_cli(tmp_path, status)
+    assert load_guard().main([str(cli)]) == 1
+    assert "skipping the scheduled gateway restart" in capsys.readouterr().out
+
+
+@pytest.mark.parametrize(
+    "body",
+    ["echo '{}' ; exit 1\n", "echo 'OpenClaw update status'\n", "echo '[]'\n"],
+    ids=["cli-failed", "not-json", "not-an-object"],
+)
+def test_unreadable_status_skips_the_restart(tmp_path, body):
+    assert load_guard().main([str(stub_cli(tmp_path, body))]) == 1
+
+
+def test_missing_cli_skips_the_restart(tmp_path):
+    assert load_guard().main([str(tmp_path / "absent")]) == 1
+
+
+def test_hung_status_is_killed_with_its_children(tmp_path):
+    # The background child keeps stdout open after the CLI itself is killed.
+    cli = stub_cli(tmp_path, "sleep 60 &\nsleep 60\n")
+    guard = load_guard()
+    guard.TIMEOUT_SECONDS = 1
+    started = time.monotonic()
+    assert guard.main([str(cli)]) == 1
+    assert time.monotonic() - started < 10
diff --git a/scripts/ci/tests/test_openclaw_update_script.py b/scripts/ci/tests/test_openclaw_update_script.py
deleted file mode 100644
index 40f597f3..00000000
--- a/scripts/ci/tests/test_openclaw_update_script.py
+++ /dev/null
@@ -1,158 +0,0 @@
-"""update-openclaw.sh brings openclaw back however a run ends.
-
-Renders the real template and runs it against stub `openclaw`, `pnpm` and
-`systemctl` commands that log what they are asked to do. Two runs went wrong in
-production: systemd killed one in the middle of doctor's state migration and the
-gateway stayed down, because the script's failsafe trapped EXIT only; and a node
-started beside a gateway still coming up failed its first start, which ended the
-script under `set -e`.
-"""
-
-from __future__ import annotations
-
-import os
-import shutil
-import signal
-import stat
-import subprocess
-import textwrap
-import time
-from pathlib import Path
-
-import jinja2
-import pytest
-
-ROOT = Path(__file__).resolve().parents[3]
-TEMPLATES = ROOT / "ansible" / "playbooks" / "openclaw" / "templates" / "scripts"
-
-pytestmark = pytest.mark.skipif(
-    shutil.which("bash") is None or shutil.which("timeout") is None,
-    reason="needs bash and coreutils timeout",
-)
-
-OPENCLAW_STUB = textwrap.dedent(
-    """\
-    #!/usr/bin/env bash
-    echo "openclaw $*" >> "$STUB_LOG"
-    case "$1 $2" in
-      "--version ") cat "$STUB_DIR/version" ;;
-      "plugins list") echo '{"plugins": []}' ;;
-      "plugins install") ;;
-      "doctor --fix")
-        touch "$STUB_DIR/doctor-started"
-        if [[ -e "$STUB_DIR/doctor-hangs" ]]; then sleep 60; fi ;;
-      "gateway health")
-        n=$(cat "$STUB_DIR/health-calls" 2>/dev/null || echo 0)
-        echo $((n + 1)) > "$STUB_DIR/health-calls"
-        (( n >= ${STUB_HEALTH_FAILS:-0} )) ;;
-      *) ;;
-    esac
-    """
-)
-
-PNPM_STUB = textwrap.dedent(
-    """\
-    #!/usr/bin/env bash
-    echo "pnpm $*" >> "$STUB_LOG"
-    echo "OpenClaw 2026.9.8 (stub)" > "$STUB_DIR/version"
-    """
-)
-
-SYSTEMCTL_STUB = textwrap.dedent(
-    """\
-    #!/usr/bin/env bash
-    echo "systemctl $*" >> "$STUB_LOG"
-    if [[ "$*" == "--user start openclaw-node.service" ]]; then
-      n=$(cat "$STUB_DIR/node-starts" 2>/dev/null || echo 0)
-      echo $((n + 1)) > "$STUB_DIR/node-starts"
-      (( n >= ${STUB_NODE_FAILS:-0} ))
-    fi
-    """
-)
-
-
-def render() -> str:
-    env = jinja2.Environment(
-        loader=jinja2.FileSystemLoader(TEMPLATES),
-        trim_blocks=True,  # Ansible's template module default
-        keep_trailing_newline=True,
-    )
-    return env.get_template("update-openclaw.sh.j2").render(
-        openclaw_version="2026.9.8",
-        openclaw_plugins_external=[{"id": "slack", "spec": "@openclaw/slack"}],
-    )
-
-
-@pytest.fixture
-def harness(tmp_path: Path):
-    home = tmp_path / "home"
-    bin_dir = tmp_path / "bin"
-    stub_dir = tmp_path / "stub"
-    runtime = tmp_path / "run"
-    pnpm_store = home / ".local" / "share" / "pnpm" / "5" / ".pnpm"
-    for d in (home / ".local" / "bin", home / ".openclaw", pnpm_store, bin_dir, stub_dir, runtime):
-        d.mkdir(parents=True)
-    (home / ".openclaw" / "openclaw.json").write_text("{}")
-    (stub_dir / "version").write_text("OpenClaw 2026.9.7 (stub)\n")
-
-    def install(path: Path, body: str) -> None:
-        path.write_text(body)
-        path.chmod(path.stat().st_mode | stat.S_IXUSR)
-
-    install(home / ".local" / "bin" / "openclaw", OPENCLAW_STUB)
-    install(bin_dir / "pnpm", PNPM_STUB)
-    install(bin_dir / "systemctl", SYSTEMCTL_STUB)
-
-    script = render()
-    script = script.replace("/home/openclaw", str(home))
-    script = script.replace("/run/user/$(id -u)", str(runtime))
-    # The script pins PATH; put the stubs in front of it.
-    script = script.replace("export PATH=", f"export PATH={bin_dir}:", 1)
-    path = tmp_path / "update-openclaw.sh"
-    path.write_text(script)
-
-    log = tmp_path / "calls.log"
-    env = {**os.environ, "STUB_LOG": str(log), "STUB_DIR": str(stub_dir)}
-    return {"script": path, "env": env, "log": log, "stub": stub_dir,
-            "marker": runtime / "openclaw-update.services-stopped"}
-
-
-def calls(h) -> list[str]:
-    return h["log"].read_text().splitlines() if h["log"].exists() else []
-
-
-def test_a_killed_migration_restarts_the_services(harness):
-    (harness["stub"] / "doctor-hangs").touch()
-    proc = subprocess.Popen(["bash", str(harness["script"])], env=harness["env"],
-                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
-                            start_new_session=True)
-    deadline = time.monotonic() + 30
-    while not (harness["stub"] / "doctor-started").exists():
-        assert time.monotonic() < deadline, "doctor never started"
-        time.sleep(0.1)
-    # systemd's stop: SIGTERM to every process in the unit's cgroup.
-    os.killpg(proc.pid, signal.SIGTERM)
-    out, _ = proc.communicate(timeout=30)
-
-    assert proc.returncode == 143, out
-    log = calls(harness)
-    assert ("systemctl --user --no-block start openclaw-gateway.service "
-            "openclaw-node.service") in log, log
-    assert not harness["marker"].exists()
-
-
-def test_the_node_waits_for_a_healthy_gateway_and_survives_a_failed_start(harness):
-    env = {**harness["env"], "STUB_HEALTH_FAILS": "1", "STUB_NODE_FAILS": "1"}
-    result = subprocess.run(["bash", str(harness["script"])], env=env,
-                            capture_output=True, text=True, timeout=120)
-    assert result.returncode == 0, result.stdout + result.stderr
-
-    log = calls(harness)
-    gateway = log.index("systemctl --user restart openclaw-gateway.service")
-    healthy = max(i for i, c in enumerate(log) if c == "openclaw gateway health")
-    first_node = log.index("systemctl --user start openclaw-node.service")
-    assert gateway < healthy < first_node, log
-    assert log.count("systemctl --user start openclaw-node.service") == 2, log
-    # A run that ended with both services up leaves nothing for ExecStopPost.
-    assert not harness["marker"].exists()
-    assert "--no-block" not in " ".join(log)
diff --git a/scripts/ci/tests/test_openclaw_upstream_role.py b/scripts/ci/tests/test_openclaw_upstream_role.py
index 8214b39f..5c0c088c 100644
--- a/scripts/ci/tests/test_openclaw_upstream_role.py
+++ b/scripts/ci/tests/test_openclaw_upstream_role.py
@@ -1,7 +1,8 @@
 """openclaw_upstream stays in step with the vendored openclaw-ansible role.
 
 The play never runs the vendored `openclaw` role whole: its main.yml ends in an
-`openclaw@latest` install that registers over `openclaw_version`. The wrapper
+`openclaw@latest` install on every run, over the release Settings → Updates
+selected. The wrapper
 role includes upstream's other task files one at a time and mirrors the rest
 of openclaw.yml. It mirrors firewall-linux.yml too, without the tasks that
 write the apt.conf.d files the baseline role owns. A pin bump that adds, drops
```

## Candidate A: final message to the user
```text
Done and committed locally as `9909f6f5`. Here's the answer to both questions:

## Why did we enforce a version?

Because it used to install `openclaw@latest`, and re-runs silently picked up whatever npm tagged latest — breaking config schema changes landed unreviewed at 3 AM on a Sunday timer. The pin (`openclaw_version` in `group_vars/openclaw/main.yaml`) replaced that. But the pendulum swung too far: the weekly `update-openclaw.sh` treated the pin as an *enforced exact version* — its own header said a re-run on a host with a NEWER version installed "will DOWNGRADE to the pinned version (this is the intended enforcement semantic)". So clicking the Control UI's upgrade button bought you a newer release until the next Sunday 03:00 timer dragged the core back — plugins, units and all. The setup play's runtime role did the same on a re-run.

## Now you can click it

The pin is a **floor, not an enforced version**. Nothing in the automation ever moves OpenClaw down; a core at or above the floor — put there by the UI button or by hand — is **adopted**, and everything converges around the core actually on disk:

- `update-openclaw.sh` (`ansible/playbooks/openclaw/templates/scripts/`) — skips the package install when the core wouldn't move up, installs plugins and runs doctor against the *converged* core instead of the floor, and handles an adopted core the gateway hasn't restarted onto yet. The one way down is now explicit: `--pin 2026.11.7` for a rollback (which doubles as a repair reinstall).
- `roles/openclaw_runtime/tasks/install.yaml` — installs only when the core is below the floor, so a setup re-run never downgrades either, and records the effective core release.
- `roles/openclaw_plugins/tasks/sync.yaml` — plugins pair with the core on disk (re-deriving the same floor rule), so a UI-upgraded core can never be left with floor-release plugins.
- Rolling the estate forward deliberately is unchanged: bump `openclaw_version`, re-run `openclaw-update.yaml`. A UI-upgraded host realigns (units, secret stripping, plugins) on the next playbook run — README documents this.

All three consumers compare the release triple (pre-release suffixes count as below their own release, so a beta never reads as past the floor).

## Validation

- Two new tests in `scripts/ci/tests/test_openclaw_update_script.py`: a core above the floor is adopted, never downgraded (pnpm must not run, plugins follow the adopted core); and a converged host at the floor stays a true no-op (no weekly gateway restart killing agent sessions).
- Full `make test-unit` passes — all 23 sections, 408 pytest tests, ansible-lint at production profile, syntax checks. (First attempt failed on a pre-existing root-owned `/tmp/homelab-ansible-roles`; re-ran with a fresh `RUNNER_TEMP`.)
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/ansible/playbooks/openclaw/README.md b/ansible/playbooks/openclaw/README.md
index 41ed61a3..17aabbdf 100644
--- a/ansible/playbooks/openclaw/README.md
+++ b/ansible/playbooks/openclaw/README.md
@@ -47,9 +47,23 @@ changes the task files `openclaw_upstream` includes or mirrors.
 
 ### Runtime upgrades
 
-`group_vars/openclaw/main.yaml` pins the core and external plugins together.
-Before changing it, check the npm release's Node.js engine requirement and
-availability of matching versions for `openclaw_plugins_external`.
+`group_vars/openclaw/main.yaml` declares `openclaw_version` as a release
+floor, not an enforced pin: the release this checkout installs on a fresh
+host and moves a host up to when it runs older. Nothing in the automation
+moves OpenClaw down — a core already on disk at or above the floor, put there
+by the Control UI's upgrade button or by hand, is adopted. The weekly updater
+converges plugins, state migration and the systemd units around whatever core
+is on disk, and a playbook re-run leaves an adopted core in place; plugins
+always pair with the core actually installed, not with the floor.
+
+Before raising the floor, check the npm release's Node.js engine requirement
+and availability of matching versions for `openclaw_plugins_external`.
+
+A UI-upgraded host realigns on the next playbook run: `openclaw_registration`
+reinstalls the units the new release renders differently and
+`openclaw_systemd_overrides` strips any inline secret `Environment=` lines the
+release's own installer wrote back, and the plugin sync pairs the plugins with
+the adopted core. The weekly updater does the same converging on its own.
 
 ```bash
 # From this directory; the real run stops the gateway and ends agent sessions.
@@ -85,6 +99,15 @@ complete Doctor's state migration or service registration. The full rerun and
 health checks above remain required. Do not delete state or migration records
 to bypass the refusal.
 
+Rolling back a bad release is explicit and manual — no scheduled or playbook
+run downgrades on its own:
+
+```bash
+# On the openclaw host, as the openclaw user: converges onto the given
+# release, plugins included, and restarts the services around it.
+~openclaw/.openclaw/scripts/update-openclaw.sh --pin 2026.11.7
+```
+
 **Plugins blocked by an invalid config:** the plugin run needs a config the new
 core accepts, and Doctor, which repairs the config, can be blocked by the old
 plugins above. On 2026.11.5 the key that started this loop was a legacy
@@ -166,7 +189,7 @@ templates/
   openclaw.json.j2         # the whole gateway config
   agent-instructions/      # per-agent AGENTS.md
   scripts/
-    update-openclaw.sh.j2  # installs the pinned openclaw_version, restarts services
+    update-openclaw.sh.j2  # brings the core to the openclaw_version floor, restarts services
 ```
 
 ## Scope
@@ -183,7 +206,8 @@ Ansible manages:
   `--tags docker-prune`): build cache unused for `openclaw_docker_prune_keep`
   and dangling images. Tagged images are kept, so a superseded LiteLLM tag or an
   agent's old image stays until someone removes it.
-- The OpenClaw install, pinned by `openclaw_version`, and its updates
+- The OpenClaw install, floored by `openclaw_version` and never downgraded
+  (a Control-UI upgrade above the floor is adopted), and its updates
   (`update-openclaw.sh`)
 - `openclaw.json` — models, channels, and agent registration
 - `.env` — API keys and secrets, rendered by `openclaw_env_file` from
diff --git a/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml b/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml
index f1bc2371..f14d26a2 100644
--- a/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml
+++ b/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml
@@ -2,14 +2,19 @@
 # Non-secret OpenClaw defaults tracked in Git.
 # Secrets are HashiCorp Vault lookups in group_vars/openclaw/vars.yaml.
 
-# OpenClaw npm package version — single source of truth. Both the
+# OpenClaw npm package release floor — single source of truth. Both the
 # fresh-host install in openclaw-setup.yaml and the rendered
 # update-openclaw.sh script (templated from
 # templates/scripts/update-openclaw.sh.j2) read this variable, so the
-# two install paths cannot drift. Pinning replaces the historical
-# `openclaw@latest` (a foot-gun: re-runs silently picked up whatever
-# npm tagged latest). Bump deliberately, then re-run
-# openclaw-update.yaml to roll forward.
+# two install paths cannot drift. It is a floor, not an enforced
+# version: nothing in the automation ever moves OpenClaw down, so a
+# release installed above it — by the Control UI's upgrade button or by
+# hand — is adopted, and plugins and state migrations converge around
+# it. Roll the fleet forward deliberately by bumping this variable and
+# re-running openclaw-update.yaml (the floor replaces the historical
+# `openclaw@latest`, a foot-gun: re-runs silently picked up whatever
+# npm tagged latest). The one way down is the updater's explicit
+# `--pin <version>` rollback.
 openclaw_version: "2026.11.8"
 
 # V8 old-space ceiling for the gateway, in MiB. openclaw's installer would size
diff --git a/ansible/playbooks/openclaw/openclaw-update.yaml b/ansible/playbooks/openclaw/openclaw-update.yaml
index 6ae205fd..7a707b7e 100644
--- a/ansible/playbooks/openclaw/openclaw-update.yaml
+++ b/ansible/playbooks/openclaw/openclaw-update.yaml
@@ -1,5 +1,5 @@
 ---
-# openclaw-update.yaml — Update OpenClaw to latest and configure auto-updates.
+# openclaw-update.yaml — Deploy the OpenClaw updater and configure auto-updates.
 #
 # What this does:
 #   1. Deploys the update script to the openclaw server.
@@ -7,6 +7,11 @@
 #   3. Deploys the gateway and node drop-ins and reinstalls a stale unit, as
 #      openclaw-setup.yaml does (roles/openclaw_registration).
 #
+# The script brings the core to at least `openclaw_version` (a floor, not an
+# enforced pin: a Control-UI upgrade above it is adopted, never downgraded)
+# and converges plugins, state migration and services around whatever core
+# is on disk.
+#
 # NOTE: OpenClaw updates occasionally include breaking changes (config schema
 # changes, new required packages, exec security policy changes). When a major
 # version increment happens, check the release notes before the next auto-update
@@ -351,8 +356,8 @@
     # (Slack, 2026-09-14). Gated exactly like the core-update tasks above, so
     # only --tags run (or --tags plugins) reaches it and the core is always in
     # place first. Scheduled updates are covered by the rendered script, which
-    # installs the plugins itself.
-    - name: Bring the openclaw plugins to the pinned release
+    # installs the plugins itself, against the core on disk.
+    - name: Bring the openclaw plugins to the installed core release
       ansible.builtin.include_role:
         name: openclaw_plugins
         tasks_from: sync.yaml
diff --git a/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2 b/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2
index a6558ed9..7b891c8b 100644
--- a/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2
+++ b/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2
@@ -1,30 +1,46 @@
 #!/usr/bin/env bash
-# update-openclaw.sh — Enforce the pinned OpenClaw version via pnpm, then restart services.
+# update-openclaw.sh — Bring OpenClaw to at least the openclaw_version floor, then restart services.
 #
 # Rendered by ansible from `templates/scripts/update-openclaw.sh.j2`. The
-# version below is the single source of truth `openclaw_version` from
-# `group_vars/openclaw/main.yml`. Bump the variable, re-deploy this
-# script, run it. Pinning replaces the historical `@latest` foot-gun
-# (re-runs silently picked up whatever npm tagged latest).
+# floor below is the single source of truth `openclaw_version` from
+# `group_vars/openclaw/main.yaml`. Bump the variable, re-deploy this
+# script, run it. The floor replaces the historical `@latest` foot-gun
+# (re-runs silently picked up whatever npm tagged latest) without being an
+# enforced pin: a core already on disk at or above the floor — installed by
+# the Control UI's upgrade button or by hand — is ADOPTED, never downgraded.
+# A weekly timer that downgraded would undo the UI button. Roll the estate
+# forward by bumping `openclaw_version`; the one way down is an explicit
+# `--pin <version>` run.
 #
 # Designed to run as the openclaw user (systemd user service or cron).
-# Behaviour: pnpm install -g openclaw@<pinned> is idempotent, but "already
-# installed" is NOT the same as "already deployed" — the no-op path requires
-# the RUNNING gateway to be on the pinned version too. Without that check a
-# half-finished earlier run (package installed, restart never reached) makes
-# every later run exit 0 while the old process keeps serving. A re-run on a
-# host with a NEWER version installed will DOWNGRADE to the pinned version
-# (this is the intended enforcement semantic; bump `openclaw_version` first
-# if that's not what you want).
+# Behaviour: "already installed" is NOT the same as "already deployed" — the
+# no-op path requires the RUNNING gateway to be on the converged version too.
+# Without that check a half-finished earlier run (package installed, restart
+# never reached) makes every later run exit 0 while the old process keeps
+# serving. An adopted core the gateway has not yet restarted onto gets the
+# same migration-and-restart treatment as an ansible-driven one.
 #
 # Usage:
-#   update-openclaw.sh             # enforce pin (no-op if already on it)
+#   update-openclaw.sh             # converge to the floor (no-op if already there)
 #   update-openclaw.sh --force     # restart even if version unchanged
+#   update-openclaw.sh --pin 2026.11.7   # explicit downgrade, for a rollback
 
 set -euo pipefail
 
 FORCE=false
-for arg in "$@"; do [[ "$arg" == "--force" ]] && FORCE=true; done
+PIN_OVERRIDE=""
+while (( $# > 0 )); do
+  case "$1" in
+    --force) FORCE=true ;;
+    --pin)
+      [[ $# -ge 2 ]] || { echo "usage: update-openclaw.sh [--force] [--pin <version>]" >&2; exit 2; }
+      PIN_OVERRIDE=$2
+      shift
+      ;;
+    *) echo "usage: update-openclaw.sh [--force] [--pin <version>]" >&2; exit 2 ;;
+  esac
+  shift
+done
 
 export HOME=/home/openclaw
 export PNPM_HOME=/home/openclaw/.local/share/pnpm
@@ -71,10 +87,39 @@ trap 'log "Received SIGTERM"; exit 143' TERM
 trap 'log "Received SIGINT"; exit 130' INT
 trap 'log "Received SIGHUP"; exit 129' HUP
 
-# ── Current version ────────────────────────────────────────────────────────────
+# ── Current version and target ────────────────────────────────────────────────
 BEFORE=$("$OC" --version 2>/dev/null | grep -oP '\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?' || echo "unknown")
 log "Current version: $BEFORE"
 
+# The floor is a floor, not a pin: a core on disk at or above it is adopted,
+# so a Control-UI upgrade survives this run. Comparison is on the release
+# triple with a pre-release suffix (`-beta.1`) counting as below its own
+# release — the same rule roles/openclaw_runtime and roles/openclaw_plugins
+# apply in Jinja, so all three converge on the same core.
+PIN="{{ openclaw_version }}"
+if [[ -n "$PIN_OVERRIDE" ]]; then
+  TARGET=$PIN_OVERRIDE
+  log "Explicit --pin requested: converging to $TARGET (this may downgrade)."
+elif [[ "$BEFORE" == "unknown" ]]; then
+  TARGET=$PIN
+elif [[ "${BEFORE%%-*}" != "${PIN%%-*}" ]]; then
+  # Different release triples: newest wins.
+  if [[ "$(printf '%s\n%s\n' "${BEFORE%%-*}" "${PIN%%-*}" | sort -V | tail -1)" == "${BEFORE%%-*}" ]]; then
+    TARGET=$BEFORE
+    log "Core $BEFORE is above the $PIN floor — adopting it; nothing is downgraded."
+  else
+    TARGET=$PIN
+  fi
+else
+  # Same triple: a pre-release suffix sits below the plain release.
+  if [[ "$BEFORE" == *-* ]]; then
+    TARGET=$PIN
+  else
+    TARGET=$BEFORE
+    log "Core $BEFORE is at the $PIN floor — adopting it; nothing is downgraded."
+  fi
+fi
+
 # ── Update ─────────────────────────────────────────────────────────────────────
 # Ensure openclaw's postinstall build script is approved before installing.
 # pnpm v10+ blocks lifecycle scripts by default; add openclaw to the allowlist
@@ -96,15 +141,21 @@ else
   log "Added openclaw to pnpm onlyBuiltDependencies"
 fi
 
-# Pinned version comes from `openclaw_version` in
-# `group_vars/openclaw/main.yml` — single source of truth. The
-# `openclaw-setup.yaml` task that seeds fresh hosts uses the same
-# variable so the two installs cannot drift.
-log "Running: pnpm install -g openclaw@{{ openclaw_version }}"
-# Bounded, like every step here that waits on something external: the unit has
-# no start deadline (see openclaw-update.yaml), so a hang must end here. Every
-# timeout carries -k: a command that ignores SIGTERM is killed 30 s later.
-timeout -k 30 30m "$PNPM" install -g openclaw@{{ openclaw_version }} 2>&1
+# The floor comes from `openclaw_version` in `group_vars/openclaw/main.yaml`
+# — single source of truth. The `openclaw-setup.yaml` task that seeds fresh
+# hosts applies the same floor, so the two install paths cannot drift. The
+# install runs only when it moves the core — up from below the floor, or an
+# explicit --pin, which always reinstalls and so doubles as the repair path
+# for a half-installed package.
+if [[ -n "$PIN_OVERRIDE" || "$TARGET" != "$BEFORE" ]]; then
+  log "Running: pnpm install -g openclaw@$TARGET"
+  # Bounded, like every step here that waits on something external: the unit has
+  # no start deadline (see openclaw-update.yaml), so a hang must end here. Every
+  # timeout carries -k: a command that ignores SIGTERM is killed 30 s later.
+  timeout -k 30 30m "$PNPM" install -g "openclaw@$TARGET" 2>&1
+else
+  log "Core $BEFORE is already on disk — skipping the package install."
+fi
 
 # Run postinstall manually in case pnpm still skipped it (cached package).
 # This installs bundled plugin deps (e.g. @buape/carbon) that postinstall provides.
@@ -135,13 +186,13 @@ log "Running gateway version: ${RUNNING:-<not running>}"
 
 # Plugins are part of "up to date": a plugin left behind by an earlier failed
 # run would otherwise never be retried, because core and gateway already match
-# the pin. An unreadable plugin list counts as stale rather than converged.
+# the floor. An unreadable plugin list counts as stale rather than converged.
 PLUGIN_IDS="{% for p in openclaw_plugins_external %}{{ p.id }}{{ " " if not loop.last }}{% endfor %}"
 count_stale_plugins() {
   timeout -k 30 5m "$OC" plugins list --json 2>/dev/null | python3 -c '
 import json, re, sys
 want = set(sys.argv[1].split())
-pin = sys.argv[2]
+core = sys.argv[2]
 raw = sys.stdin.read()
 obj = None
 for m in re.finditer(r"[{\[]", raw):
@@ -156,11 +207,11 @@ if obj is None:
     print(len(want))
 else:
     have = {p.get("id"): p.get("version") for p in obj.get("plugins", [])}
-    print(sum(1 for i in want if have.get(i) != pin))
-' "$PLUGIN_IDS" "{{ openclaw_version }}"
+    print(sum(1 for i in want if have.get(i) != core))
+' "$PLUGIN_IDS" "$AFTER"
 }
 PLUGINS_STALE=$(count_stale_plugins || echo 1)
-log "Plugins off the pin: ${PLUGINS_STALE:-unknown}"
+log "Plugins off the converged core: ${PLUGINS_STALE:-unknown}"
 
 if [[ "$BEFORE" == "$AFTER" && "$RUNNING" == "$AFTER" && "${PLUGINS_STALE:-1}" == "0" && "$FORCE" == "false" ]]; then
   log "Already up to date and the gateway is running $RUNNING — nothing to do."
@@ -195,7 +246,7 @@ fi
 # Only a core the gateway has not yet run needs it: plugin drift alone migrates
 # nothing, and doctor holds the state database for minutes.
 if [[ "$BEFORE" != "$AFTER" || "$RUNNING" != "$AFTER" || "$FORCE" == "true" ]]; then
-  log "Migrating on-disk state for {{ openclaw_version }}..."
+  log "Migrating on-disk state for $AFTER..."
   mkdir -p "$HOME/.openclaw/backups"
   cp -a "$HOME/.openclaw/openclaw.json" \
     "$HOME/.openclaw/backups/openclaw.json.pre-doctor.$(date -u +%Y%m%dT%H%M%SZ)" 2>/dev/null || true
@@ -206,22 +257,23 @@ if [[ "$BEFORE" != "$AFTER" || "$RUNNING" != "$AFTER" || "$FORCE" == "true" ]];
     exit 1
   fi
 else
-  log "Core {{ openclaw_version }} already running — only plugins are off the pin, skipping doctor."
+  log "Core $AFTER already running — only plugins are off it, skipping doctor."
 fi
 
-# ── Plugins at the pinned core ────────────────────────────────────────────────
-# A plugin built against another core breaks at runtime, so the weekly timer has
-# to move both. Execution only reaches here on a real upgrade or --force, and
-# plugin writes need the gateway down, which it now is. Failures are collected
-# rather than fatal: the services come back first, then the script exits
-# non-zero so systemd marks the run failed.
+# ── Plugins at the converged core ─────────────────────────────────────────────
+# A plugin built against another core breaks at runtime, so the run has to
+# move both, to the core actually on disk ($AFTER — an adopted Control-UI
+# upgrade included). Execution only reaches here on a real upgrade or
+# --force, and plugin writes need the gateway down, which it now is. Failures
+# are collected rather than fatal: the services come back first, then the
+# script exits non-zero so systemd marks the run failed.
 PLUGIN_FAILURES=0
 for entry in {% for p in openclaw_plugins_external %}"{{ p.spec }}|{{ p.id }}"{{ " " if not loop.last }}{% endfor %}; do
   pkg="${entry%%|*}"
   id="${entry##*|}"
-  log "Installing plugin $id at {{ openclaw_version }}..."
-  if ! (cd "$HOME" && timeout -k 30 15m "$OC" plugins install "$pkg@{{ openclaw_version }}" --force) 2>&1; then
-    log "WARN: plugin $id failed to reach {{ openclaw_version }}"
+  log "Installing plugin $id at $AFTER..."
+  if ! (cd "$HOME" && timeout -k 30 15m "$OC" plugins install "$pkg@$AFTER" --force) 2>&1; then
+    log "WARN: plugin $id failed to reach $AFTER"
     PLUGIN_FAILURES=$((PLUGIN_FAILURES + 1))
   fi
 done
@@ -316,7 +368,7 @@ SERVICES_STOPPED=false
 rm -f "$SERVICES_STOPPED_MARKER"
 
 if [[ "${PLUGIN_FAILURES:-0}" -gt 0 ]]; then
-  log "ERROR: $PLUGIN_FAILURES plugin(s) did not reach {{ openclaw_version }} — gateway is up on a mixed set"
+  log "ERROR: $PLUGIN_FAILURES plugin(s) did not reach $AFTER — gateway is up on a mixed set"
   exit 1
 fi
 log "Update complete: $BEFORE → $AFTER"
diff --git a/ansible/roles/openclaw_plugins/tasks/sync.yaml b/ansible/roles/openclaw_plugins/tasks/sync.yaml
index bc156ede..75fab7ed 100644
--- a/ansible/roles/openclaw_plugins/tasks/sync.yaml
+++ b/ansible/roles/openclaw_plugins/tasks/sync.yaml
@@ -19,13 +19,30 @@
   check_mode: false
   tags: [plugins]
 
+# Plugins must pair with the core actually on disk, not the group_vars floor:
+# a core installed above the floor — by the Control UI's upgrade button or by
+# hand — is adopted (openclaw_runtime/tasks/install.yaml applies the same
+# rule), and syncing plugins to the floor would pair them with a core they
+# were not built against.
+- name: Read the installed openclaw core release
+  ansible.builtin.command: "{{ openclaw_cli }} --version"
+  become: true
+  become_user: "{{ openclaw_user }}"
+  environment: "{{ openclaw_path_env }}"
+  register: openclaw_plugins_core_version
+  changed_when: false
+  failed_when: false
+  check_mode: false
+  tags: [plugins]
+
 - name: Name the plugins to install or bring to the core release
   ansible.builtin.set_fact:
+    openclaw_plugins_core_release: "{{ _core_release }}"
     openclaw_plugins_present: "{{ _present }}"
     openclaw_plugins_wanted: >-
       {{ openclaw_plugins_external
          | rejectattr('id', 'in', _present | selectattr('version', 'defined')
-                                          | selectattr('version', 'equalto', openclaw_version)
+                                          | selectattr('version', 'equalto', _core_release)
                                           | map(attribute='id') | list)
          | list }}
   vars:
@@ -33,6 +50,20 @@
       {{ (openclaw_plugins_list.stdout
           | regex_search('\{\s*"workspaceDir"[\s\S]*') | default('{}', true)
           | from_json).plugins | default([]) }}
+    # The floor rule from openclaw_runtime/tasks/install.yaml: a core at or
+    # above openclaw_version is adopted; an unreadable one reads as below the
+    # floor, which installs the floor release.
+    _installed_core: >-
+      {{ (openclaw_plugins_core_version.stdout | default(''))
+         | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
+    _core_release: >-
+      {{ openclaw_version
+         if (not _installed_core
+             or (_installed_core | regex_replace('-.*$', '')
+                 is version(openclaw_version | regex_replace('-.*$', ''), '<'))
+             or (_installed_core | regex_replace('-.*$', '')
+                 == openclaw_version | regex_replace('-.*$', '') and '-' in _installed_core))
+         else _installed_core }}
   tags: [plugins]
 
 # systemd_service resolves the unit even in check mode, so a --check run against
@@ -65,7 +96,7 @@
     # pinned core with a newer plugin. --force replaces a present one.
     - name: Install the plugins at the core release
       ansible.builtin.command: >-
-        {{ openclaw_cli }} plugins install {{ item.spec }}@{{ openclaw_version }} --force
+        {{ openclaw_cli }} plugins install {{ item.spec }}@{{ openclaw_plugins_core_release }} --force
       args:
         chdir: "{{ openclaw_home }}"
       become: true
diff --git a/ansible/roles/openclaw_runtime/tasks/install.yaml b/ansible/roles/openclaw_runtime/tasks/install.yaml
index 12d0ec31..b00ff36a 100644
--- a/ansible/roles/openclaw_runtime/tasks/install.yaml
+++ b/ansible/roles/openclaw_runtime/tasks/install.yaml
@@ -9,8 +9,9 @@
   ansible.builtin.include_tasks: temp_root.yaml
   tags: [always]
 
-# pnpm seeds `{{ openclaw_cli }}` at the pinned version, and is not gated on
-# the binary existing — a bumped `openclaw_version` must apply.
+# pnpm seeds `{{ openclaw_cli }}` at the floor release, and the install below
+# is gated on a version read first — a bumped `openclaw_version` must apply,
+# a host already at or above it must not be moved.
 - name: Check whether openclaw is already installed
   ansible.builtin.stat:
     path: "{{ openclaw_cli }}"
@@ -31,29 +32,55 @@
   when: openclaw_cli_before.stat.exists
   tags: [always]
 
+# `openclaw_version` is a floor, not an enforced version: a core on disk at or
+# above it — installed by the Control UI's upgrade button or by hand — is
+# adopted, and nothing here moves OpenClaw down. Comparison is on the release
+# triple with a pre-release suffix (`-beta.1`) counting as below its own
+# release; the rendered update-openclaw.sh applies the same rule in bash, and
+# openclaw_plugins pairs plugins with the core on disk by it too. An
+# unreadable version counts as below the floor, which is the safe side: the
+# install runs and converges the host onto the floor.
+- name: Compare the installed core with the openclaw_version floor
+  ansible.builtin.set_fact:
+    openclaw_core_below_floor: >-
+      {{ not _installed_core
+         or (_installed_triple is version(_floor_triple, '<'))
+         or (_installed_triple == _floor_triple and '-' in _installed_core) }}
+  vars:
+    _installed_core: >-
+      {{ (openclaw_version_before.stdout | default(''))
+         | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
+    _installed_triple: "{{ _installed_core | regex_replace('-.*$', '') }}"
+    _floor_triple: "{{ openclaw_version | regex_replace('-.*$', '') }}"
+  tags: [always]
+
 # Before the install, not after: pnpm repoints the stable CLI, and the six-hour
 # restart timer would then load the new core with the old plugins.
 - name: Refuse a core upgrade this run cannot follow with the plugin sync
   ansible.builtin.fail:
     msg: >-
-      openclaw would move to {{ openclaw_version }}, but the selected tags
-      exclude the plugin sync, which would leave the new core with plugins built
-      against the old one. Re-run without --tags, or add --tags plugins.
+      openclaw would move from
+      {{ _installed_core if _installed_core else '(unreadable)' }} to
+      {{ openclaw_version }}, but the selected tags exclude the plugin sync,
+      which would leave the new core with plugins built against the old one.
+      Re-run without --tags, or add --tags plugins.
   vars:
-    # The token, compared for equality: a substring test passes 2026.9.4 against
-    # an installed 2026.9.40 or 2026.9.4-beta. An unreadable version counts as a
-    # change, which is the safe side of this gate.
     _installed_core: >-
       {{ (openclaw_version_before.stdout | default(''))
          | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
   when:
     - openclaw_cli_before.stat.exists
-    - _installed_core != openclaw_version
+    - openclaw_core_below_floor | bool
     - "'all' not in ansible_run_tags"
     - not (ansible_run_tags | intersect(['plugins']))
   tags: [always]
 
 - name: Ensure pnpm openclaw install (seeds ~/.local/bin/openclaw on fresh hosts)
+  # Only a move runs the install: a missing CLI, or a core below the floor. A
+  # core already at or above the floor is adopted and left as installed — the
+  # same rule the rendered update-openclaw.sh applies weekly — so a setup
+  # re-run never downgrades a Control-UI upgrade.
+  when: not openclaw_cli_before.stat.exists or openclaw_core_below_floor | bool
   become: true
   become_user: "{{ openclaw_user }}"
   environment: "{{ openclaw_path_env }}"
@@ -63,15 +90,23 @@
   args:
     executable: /bin/bash
   register: gateway_seed_install
-  # pnpm prints "Progress: resolved" on a no-op too, so its output says nothing
-  # about a change. The install succeeded, so the pin is what is installed now:
-  # it changed exactly when the CLI was missing or on another release.
+  # The gate above means a run here is exactly a move: the floor ends up
+  # installed, which the pre-install version read did not show.
+  changed_when: true
+  tags: [always]
+
+# Downstream consumers key off the core actually on disk, not the floor: the
+# sanity summary reports it, and openclaw_plugins re-derives the same rule so
+# tag-filtered runs of other plays get it too.
+- name: Record the core release the play converges around
+  ansible.builtin.set_fact:
+    # `| bool`: the fact above templated into a "True"/"False" string, which
+    # Jinja would otherwise treat as truthy in both branches.
+    openclaw_core_effective_version: "{{ openclaw_version if openclaw_core_below_floor | bool else _installed_core }}"
   vars:
-    _core_before: >-
+    _installed_core: >-
       {{ (openclaw_version_before.stdout | default(''))
-         | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
-  changed_when: >-
-    not openclaw_cli_before.stat.exists or _core_before != openclaw_version
+         | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default(openclaw_version, true) }}
   tags: [always]
 
 # A core release can require an on-disk state migration, and the gateway then
@@ -80,19 +115,15 @@
 # deploy. Migrate here, while someone is watching. `doctor --fix` rewrites the
 # config, so the copy is taken first.
 - name: Migrate on-disk state after a core upgrade
-  vars:
-    # It stops the services and lets doctor rewrite the config, so it is gated
-    # on the release installed before this run, which is also what decides the
-    # install's changed state above.
-    _core_before: >-
-      {{ (openclaw_version_before.stdout | default(''))
-         | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
   when:
-    # An unreadable version is not evidence of a match: migrate, which is
-    # idempotent, rather than skip and meet maintenance_required at the next
-    # timer-driven restart.
+    # An install that ran moved the core up to the floor, and the gateway may
+    # not have run it yet. A host already at or above the floor was adopted
+    # and migrates nothing here: the weekly update-openclaw.sh converges an
+    # adopted core the gateway has not restarted onto, via its running-gateway
+    # check. An unreadable version reads as below the floor, so the install
+    # ran and the migration — which is idempotent — is on the safe side.
     - openclaw_cli_before.stat.exists
-    - _core_before != openclaw_version
+    - gateway_seed_install is changed
     - not ansible_check_mode
   tags: [always]
   block:
@@ -168,4 +199,3 @@
           openclaw doctor --fix failed after the services were stopped. They were
           started again; the copy taken before the migration is under
           {{ openclaw_home }}/.openclaw/backups/."
-
diff --git a/ansible/roles/openclaw_sanity_checks/tasks/main.yaml b/ansible/roles/openclaw_sanity_checks/tasks/main.yaml
index 2b5947b5..12500bda 100644
--- a/ansible/roles/openclaw_sanity_checks/tasks/main.yaml
+++ b/ansible/roles/openclaw_sanity_checks/tasks/main.yaml
@@ -139,7 +139,7 @@
   # anyone opening the browser; the dashboard is optional human monitoring.
   ansible.builtin.debug:
     msg:
-      - "OpenClaw {{ openclaw_version }} healthy (gateway probed on /healthz)."
+      - "OpenClaw {{ openclaw_core_effective_version | default(openclaw_version) }} healthy (gateway probed on /healthz)."
       - "Dashboard: https://openclaw.factus.dk/#token=<token>"
       - "Token: vault kv get -mount=kv -field=auth_token openclaw/openclaw-gateway"
       # Rendered from openclaw_local_providers so this message has no second
diff --git a/scripts/ci/tests/test_openclaw_update_script.py b/scripts/ci/tests/test_openclaw_update_script.py
index 40f597f3..1ea4ac9b 100644
--- a/scripts/ci/tests/test_openclaw_update_script.py
+++ b/scripts/ci/tests/test_openclaw_update_script.py
@@ -36,7 +36,8 @@ OPENCLAW_STUB = textwrap.dedent(
     echo "openclaw $*" >> "$STUB_LOG"
     case "$1 $2" in
       "--version ") cat "$STUB_DIR/version" ;;
-      "plugins list") echo '{"plugins": []}' ;;
+      "plugins list")
+        if [[ -e "$STUB_DIR/plugins.json" ]]; then cat "$STUB_DIR/plugins.json"; else echo '{"plugins": []}'; fi ;;
       "plugins install") ;;
       "doctor --fix")
         touch "$STUB_DIR/doctor-started"
@@ -141,6 +142,55 @@ def test_a_killed_migration_restarts_the_services(harness):
     assert not harness["marker"].exists()
 
 
+def test_a_core_above_the_floor_is_adopted_not_downgraded(harness):
+    """The Control UI's upgrade button installed a newer release: the weekly
+    run must converge around it. A downgrade here would undo the button, so
+    pnpm must not run at all, and plugins pair with the adopted core."""
+    (harness["stub"] / "version").write_text("OpenClaw 2026.10.1 (stub)\n")
+    result = subprocess.run(["bash", str(harness["script"])], env=harness["env"],
+                            capture_output=True, text=True, timeout=120)
+    assert result.returncode == 0, result.stdout + result.stderr
+
+    log = calls(harness)
+    assert not [c for c in log if c.startswith("pnpm install")], log
+    assert "adopting it; nothing is downgraded" in result.stdout, result.stdout
+    # The gateway is not running the adopted core yet, so the run still
+    # migrates, converges the plugins onto it and restarts the services.
+    assert "openclaw doctor --fix" in log, log
+    assert "openclaw plugins install @openclaw/slack@2026.10.1 --force" in log, log
+    assert "systemctl --user restart openclaw-gateway.service" in log, log
+    assert "systemctl --user start openclaw-node.service" in log, log
+
+
+def test_a_converged_host_at_the_floor_is_a_no_op(harness):
+    """Core, running gateway and plugins all on the floor: nothing runs. A
+    regression here restarts the gateway every week, which kills every agent
+    session."""
+    (harness["stub"] / "version").write_text("OpenClaw 2026.9.8 (stub)\n")
+    (harness["stub"] / "plugins.json").write_text(
+        '{"plugins": [{"id": "slack", "version": "2026.9.8"}]}')
+    # The script finds the running gateway through `ps -o args=` on a process
+    # whose command line names its own openclaw@version. `executable=` makes
+    # `sleep` run with a doctored argv: bash -c would exec away the extra
+    # arguments, and the pattern must live in the process's own args.
+    fake = subprocess.Popen(
+        ["openclaw.mjs gateway openclaw@2026.9.8/node_modules/openclaw/dist/openclaw.mjs", "120"],
+        executable=shutil.which("sleep"))
+    try:
+        result = subprocess.run(["bash", str(harness["script"])], env=harness["env"],
+                                capture_output=True, text=True, timeout=120)
+    finally:
+        fake.kill()
+        fake.wait(timeout=10)
+    assert result.returncode == 0, result.stdout + result.stderr
+
+    log = calls(harness)
+    assert "nothing to do" in result.stdout, result.stdout
+    assert not [c for c in log if c.startswith("pnpm install")], log
+    assert not [c for c in log if "doctor --fix" in c], log
+    assert not [c for c in log if "systemctl --user stop" in c], log
+
+
 def test_the_node_waits_for_a_healthy_gateway_and_survives_a_failed_start(harness):
     env = {**harness["env"], "STUB_HEALTH_FAILS": "1", "STUB_NODE_FAILS": "1"}
     result = subprocess.run(["bash", str(harness["script"])], env=env,
```

## Candidate B: final message to the user
```text
Done. Both questions are answered and implemented — committed locally as `7310062c` (no push, no PR).

## The answers

**"When can I just click the upgrade button inside the UI?" — now.** The thing standing in the way was us: the weekly updater ran a bare `pnpm install -g openclaw@<pin>` unconditionally, so any release the UI's Upgrade button installed would have been **downgraded back to the pin at the next Sunday 03:00 run**. `openclaw_version` is now a **floor**, not an enforced version: the UI's upgrade is a supported path, and every repo path converges with it instead of fighting it. The weekly timer still does its job — raises hosts below the floor, restarts a gateway that isn't on its installed release (which also heals an interrupted UI upgrade), and brings plugins to the release actually running — and nothing ever downgrades outside an explicit operator action: `update-openclaw.sh --to <release>`, recorded afterwards by moving `openclaw_version`.

**"Why did we enforce a spec version?"** As documented in `docs/design-rationale.md` (new section), the pin originally replaced a real foot-gun: `openclaw@latest` meant a re-run silently picked up whatever npm tagged latest, and fresh-host rebuilds had no known release — that half *stays* as the floor. The equality enforcement (downgrade any newer install) was a side effect of reusing `pnpm install -g openclaw@<pin>` as an "ensure" step; it bought nothing the floor doesn't, and once OpenClaw shipped an in-UI upgrade it only caused harm. Dropped.

## What changed

| Path | Change |
|---|---|
| `templates/scripts/update-openclaw.sh.j2` | Installs only below the floor (CalVer compare via `sort -V`); converges plugins/doctor at the *installed* release; refuses to converge against an unreadable release; `--to <ver>` = the rollback path |
| `roles/openclaw_runtime/tasks/install.yaml` | Install only when missing/unreadable/below floor; migrate only when a run actually moved the core; the plugin-sync refusal gate fires only on a real core move |
| `roles/openclaw_plugins/tasks/sync.yaml` | Plugins version at the installed core release (read from the CLI), refusing on an unreadable one instead of installing an empty spec |
| `roles/openclaw_sanity_checks` | Summary now reports the running release beside the floor |
| `openclaw-update.yaml`, `openclaw-setup.yaml`, `group_vars/openclaw/main.yaml`, README, `design-rationale.md` | Semantics, the three upgrade paths (UI click / floor bump / `--to` rollback), and the recorded tradeoff |
| `scripts/ci/tests/test_openclaw_update_script.py` | Two new tests: a release above the floor is never installed over (plugins converge at the installed release) and `--to` reaches a lower one |

## Validation (all local, nothing production touched)

- `make test-unit` — **exit 0, all 22 sections green** (including the mock-deploy-relevant lint/syntax/render gates)
- `ansible-lint` (with the vendored role fetched) — 0 failures, only the 3 pre-existing warnings
- `openclaw-setup.yaml`, `openclaw-update.yaml`, `openclaw-backup.yaml` — `--syntax-check` clean
- New + existing update-script tests pass (the parameterized pnpm stub exposed and survives a real `${*##pat}` bash gotcha)

One deliberate tradeoff to be aware of, recorded in the rationale doc: the repo can no longer pull the fleet back below the floor by an edit — a rollback is an explicit `--to` run on the host, then move `openclaw_version` to record it.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/ansible/playbooks/openclaw/README.md b/ansible/playbooks/openclaw/README.md
index 41ed61a3..d94bb94a 100644
--- a/ansible/playbooks/openclaw/README.md
+++ b/ansible/playbooks/openclaw/README.md
@@ -24,9 +24,9 @@ would resolve the role anywhere else, or from a clone that is off the pin.
 
 The play never runs that role whole. Its `main.yml` ends by installing
 `openclaw@latest` and registering the result as `openclaw_version`, which
-outranks the pin in `group_vars`. `roles/openclaw_upstream` includes its other
+outranks the value in `group_vars`. `roles/openclaw_upstream` includes its other
 task files one at a time and mirrors the rest; `roles/openclaw_runtime`
-installs the pinned release. Its mirror of `firewall-linux.yml` leaves out
+installs the `openclaw_version` floor. Its mirror of `firewall-linux.yml` leaves out
 upstream's unattended-upgrades policy: `/etc/apt/apt.conf.d/20auto-upgrades`
 and `50unattended-upgrades` belong to the `baseline` role
 (`playbooks/baseline.yaml --tags baseline-upgrades`). `--tags
@@ -47,32 +47,56 @@ changes the task files `openclaw_upstream` includes or mirrors.
 
 ### Runtime upgrades
 
-`group_vars/openclaw/main.yaml` pins the core and external plugins together.
-Before changing it, check the npm release's Node.js engine requirement and
-availability of matching versions for `openclaw_plugins_external`.
-
-```bash
-# From this directory; the real run stops the gateway and ends agent sessions.
-ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1 --tags run --check
-ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1 --tags run
-```
+`group_vars/openclaw/main.yaml` states `openclaw_version`, a FLOOR: the
+minimum release every host is brought to, never an exact version to enforce.
+Nothing in the repo downgrades a host running something newer, so a release
+installed by clicking Upgrade in the Control UI and the repo converge instead
+of fighting over the package. The recorded tradeoff is "The OpenClaw core has a
+version floor" in `docs/design-rationale.md`. Three ways to move:
+
+1. **In the Control UI.** Click Upgrade; openclaw installs the release, runs
+   its state migration and restarts the gateway itself. Nothing later reverts
+   it. Raise `openclaw_version` afterwards — at leisure — to record the
+   baseline a rebuilt host should get.
+
+2. **Raise the floor.** The reviewed, fleet-wide roll-forward. Before changing
+   the value, check the npm release's Node.js engine requirement and that
+   matching versions exist for every `openclaw_plugins_external` entry — plugins
+   install at the running core's release. Then, from this directory (the real
+   run stops the gateway and ends agent sessions):
+
+   ```bash
+   ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1 --tags run --check
+   ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml --limit openclaw1 --tags run
+   ```
+
+3. **Roll back deliberately.** The floor only ever raises, so pulling a host
+   back is an explicit host action: as the `openclaw` user, run the deployed
+   `~/.openclaw/scripts/update-openclaw.sh --to <release>`, then move
+   `openclaw_version` so the repo records the decision.
+
+The weekly `openclaw-update.timer` converges rather than chases: it raises a
+host below the floor, restarts a gateway that is not on the installed release
+— which also heals an interrupted Control UI upgrade — and brings plugins to
+the release actually installed. A host at or above the floor, running it, with
+matching plugins, ends the run in its no-op exit.
 
 The updater backs up `openclaw.json` under `~openclaw/.openclaw/backups/`
 before running `doctor --fix` with the services stopped. State migration can
 take minutes; leave the systemd update service running until it completes.
 Afterward, verify the installed version, `openclaw config validate --json`,
 and `openclaw health --json` as the `openclaw` user. Confirm both gateway and
-node units are active and external plugins match the pin. `/healthz` proves
-liveness only; `/readyz` can return HTTP 503 while channels initialize.
-Require readiness and inspect the channel and plugin results in `health`
-before declaring the upgrade healthy.
+node units are active and external plugins match the installed release.
+`/healthz` proves liveness only; `/readyz` can return HTTP 503 while channels
+initialize. Require readiness and inspect the channel and plugin results in
+`health` before declaring the upgrade healthy.
 
-**Doctor blocked by an installed plugin:** the core package can reach the pin
+**Doctor blocked by an installed plugin:** the core package can reach the floor
 before Doctor rejects an old plugin's migration contract. An `acpx` failure
 mentioning immutable action order or authority, together with `ENOENT` for an
 `openclaw` peer link under `tmp/plugin-captures/`, can require replacing the
-old plugin payload before migration. When the installed core already matches
-the pin, converge its external plugins through Ansible, then rerun the full
+old plugin payload before migration. When the installed core is already at the
+floor, converge its external plugins through Ansible, then rerun the full
 update:
 
 ```bash
@@ -166,7 +190,7 @@ templates/
   openclaw.json.j2         # the whole gateway config
   agent-instructions/      # per-agent AGENTS.md
   scripts/
-    update-openclaw.sh.j2  # installs the pinned openclaw_version, restarts services
+    update-openclaw.sh.j2  # brings openclaw to the version floor, converges plugins, restarts services
 ```
 
 ## Scope
@@ -183,8 +207,8 @@ Ansible manages:
   `--tags docker-prune`): build cache unused for `openclaw_docker_prune_keep`
   and dangling images. Tagged images are kept, so a superseded LiteLLM tag or an
   agent's old image stays until someone removes it.
-- The OpenClaw install, pinned by `openclaw_version`, and its updates
-  (`update-openclaw.sh`)
+- The OpenClaw install, floored by `openclaw_version` (never forced back onto
+  it — see "Runtime upgrades"), and its updates (`update-openclaw.sh`)
 - `openclaw.json` — models, channels, and agent registration
 - `.env` — API keys and secrets, rendered by `openclaw_env_file` from
   HashiCorp Vault lookups in `group_vars/openclaw/vars.yaml`
diff --git a/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml b/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml
index f1bc2371..bcad5165 100644
--- a/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml
+++ b/ansible/playbooks/openclaw/group_vars/openclaw/main.yaml
@@ -2,14 +2,20 @@
 # Non-secret OpenClaw defaults tracked in Git.
 # Secrets are HashiCorp Vault lookups in group_vars/openclaw/vars.yaml.
 
-# OpenClaw npm package version — single source of truth. Both the
-# fresh-host install in openclaw-setup.yaml and the rendered
-# update-openclaw.sh script (templated from
-# templates/scripts/update-openclaw.sh.j2) read this variable, so the
-# two install paths cannot drift. Pinning replaces the historical
-# `openclaw@latest` (a foot-gun: re-runs silently picked up whatever
-# npm tagged latest). Bump deliberately, then re-run
-# openclaw-update.yaml to roll forward.
+# OpenClaw npm package release — the version FLOOR, single source of truth.
+# Both install paths read it — the fresh-host seed in openclaw-setup.yaml and
+# the rendered update-openclaw.sh (templated from
+# templates/scripts/update-openclaw.sh.j2) — so the two cannot drift.
+#
+# A floor, never an exact version to enforce: a host running something NEWER —
+# most often an upgrade clicked in the UI — is left exactly where it is by
+# every repo path, and update-openclaw.sh moves a host down only through an
+# explicit `--to <release>`. Rationale: "The OpenClaw core has a version floor"
+# in docs/design-rationale.md. The floor replaces the historical
+# `openclaw@latest` install (a foot-gun: re-runs silently picked up whatever
+# npm tagged latest). Bump it deliberately to roll the fleet forward, then
+# re-run openclaw-update.yaml; after a UI upgrade, bump it at leisure to
+# record the new baseline a rebuild should get.
 openclaw_version: "2026.11.8"
 
 # V8 old-space ceiling for the gateway, in MiB. openclaw's installer would size
@@ -43,8 +49,9 @@ openclaw_plugins_external:
   - {spec: "@openclaw/diagnostics-otel", id: diagnostics-otel}
   - {spec: "@openclaw/tavily-plugin", id: tavily}
   - {spec: "@openclaw/acpx", id: acpx}
-  # npm, not ClawHub: ClawHub lags the core releases, so a clawhub: spec pinned
-  # to the core version fails to resolve and the plugin is never current.
+  # npm, not ClawHub: ClawHub lags the core releases, so a clawhub: spec
+  # versioned at the running core fails to resolve and the plugin is never
+  # current.
   - {spec: "@openclaw/llama-cpp-provider", id: llama-cpp}
 
 # Coding-harness CLIs that acpx spawns, installed as pnpm globals of the service
@@ -59,10 +66,12 @@ openclaw_harness_clis:
 # is absent, so changing this value moves no existing host to another channel.
 nodejs_version: "24.x"
 
-# The pinned release accepts `node >=24.16.0 <25 || >=26.1.0`; keep the
+# The floor release accepts `node >=24.16.0 <25 || >=26.1.0`; keep the
 # estate's 24.22.1 floor rather than lowering it. openclaw_runtime upgrades
 # nodejs within the channel above to meet it, and fails the run when it cannot.
-# Check `npm view openclaw@<ver> engines` before bumping openclaw_version.
+# Check `npm view openclaw@<ver> engines` before bumping openclaw_version, and
+# again after anything newer than the floor is installed (in the UI, say) —
+# each release carries its own engine requirement.
 openclaw_nodejs_min_version: "24.22.1"
 
 # Agent-turn (orchestration) timeout — single source of truth for both
diff --git a/ansible/playbooks/openclaw/openclaw-setup.yaml b/ansible/playbooks/openclaw/openclaw-setup.yaml
index 17ce675d..9d850ccc 100644
--- a/ansible/playbooks/openclaw/openclaw-setup.yaml
+++ b/ansible/playbooks/openclaw/openclaw-setup.yaml
@@ -161,8 +161,9 @@
       # every tag bucket depend on those facts.
       tags: [always]
 
-    # Before `roles:`: OpenClaw's patch-level Node floor and the pinned pnpm
-    # CLI have to hold before anything below runs the CLI.
+    # Before `roles:`: OpenClaw's patch-level Node floor and the pnpm CLI at
+    # the `openclaw_version` floor have to hold before anything below runs the
+    # CLI.
     - name: Ensure the Node runtime and openclaw CLI exist
       ansible.builtin.include_role:
         name: openclaw_runtime
@@ -172,7 +173,7 @@
 
   roles:
     # The upstream role's host preparation, without its `openclaw@latest`
-    # install; the pinned release is installed above.
+    # install; openclaw_runtime brings the CLI up to the floor above.
     - role: openclaw_upstream
       when: openclaw_manage_runtime | default(true) | bool
 
@@ -187,12 +188,12 @@
   tasks:
     # Upstream's own install registers its result as `openclaw_version`, which
     # outranks inventory. Everything below installs `openclaw@<this>`.
-    - name: Require openclaw_version to still be the pinned release
+    - name: Require openclaw_version to still be the floor from group_vars
       ansible.builtin.assert:
         that:
           - openclaw_version is string
         fail_msg: >-
-          openclaw_version is no longer the pin from group_vars; something
+          openclaw_version is no longer the floor from group_vars; something
           registered over it: {{ openclaw_version }}
         quiet: true
       tags: [always]
@@ -562,7 +563,7 @@
 
     # After the units exist and are up: the sync stops and starts them, which
     # a fresh host cannot do before registration has created them.
-    - name: Bring the openclaw plugins to the pinned release
+    - name: Bring the openclaw plugins to the installed core release
       ansible.builtin.include_role:
         name: openclaw_plugins
         tasks_from: sync.yaml
diff --git a/ansible/playbooks/openclaw/openclaw-update.yaml b/ansible/playbooks/openclaw/openclaw-update.yaml
index 6ae205fd..f49f0dc0 100644
--- a/ansible/playbooks/openclaw/openclaw-update.yaml
+++ b/ansible/playbooks/openclaw/openclaw-update.yaml
@@ -1,16 +1,24 @@
 ---
-# openclaw-update.yaml — Update OpenClaw to latest and configure auto-updates.
+# openclaw-update.yaml — Deploy the update script and its weekly timer.
 #
 # What this does:
 #   1. Deploys the update script to the openclaw server.
-#   2. Installs a systemd user service + weekly timer for automatic updates.
+#   2. Installs a systemd user service + weekly timer that bring openclaw to
+#      the `openclaw_version` floor and converge the running gateway and its
+#      plugins to the release actually installed.
 #   3. Deploys the gateway and node drop-ins and reinstalls a stale unit, as
 #      openclaw-setup.yaml does (roles/openclaw_registration).
 #
+# The timer converges rather than enforces: a host already at or above the
+# floor — most often one where someone clicked Upgrade in the UI — is left
+# where it is, never downgraded. A deliberate rollback is the script's
+# explicit `--to <release>` (run as the openclaw user), with `openclaw_version`
+# moved afterwards to record the decision.
+#
 # NOTE: OpenClaw updates occasionally include breaking changes (config schema
-# changes, new required packages, exec security policy changes). When a major
-# version increment happens, check the release notes before the next auto-update
-# fires, and re-run openclaw-setup.yaml if needed.
+# changes, new required packages, exec security policy changes). Read the
+# release notes before raising the floor or upgrading past it, and re-run
+# openclaw-setup.yaml if needed.
 #
 # Run manually, from ansible/playbooks/openclaw:
 #   ansible-playbook -i ../../inventory/hosts.yaml openclaw-update.yaml
@@ -47,7 +55,7 @@
         update_cache: false
       tags: [always]
 
-    - name: Ensure Node.js meets the pinned OpenClaw engine requirement
+    - name: Ensure Node.js meets the OpenClaw engine floor
       ansible.builtin.include_role:
         name: openclaw_runtime
         tasks_from: nodejs.yaml
@@ -351,8 +359,10 @@
     # (Slack, 2026-09-14). Gated exactly like the core-update tasks above, so
     # only --tags run (or --tags plugins) reaches it and the core is always in
     # place first. Scheduled updates are covered by the rendered script, which
-    # installs the plugins itself.
-    - name: Bring the openclaw plugins to the pinned release
+    # installs the plugins itself. The sync installs at the release the CLI
+    # reports installed, so a host upgraded past the floor keeps plugins
+    # matched to what runs there.
+    - name: Bring the openclaw plugins to the installed core release
       ansible.builtin.include_role:
         name: openclaw_plugins
         tasks_from: sync.yaml
diff --git a/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2 b/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2
index a6558ed9..b13dd644 100644
--- a/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2
+++ b/ansible/playbooks/openclaw/templates/scripts/update-openclaw.sh.j2
@@ -1,30 +1,45 @@
 #!/usr/bin/env bash
-# update-openclaw.sh — Enforce the pinned OpenClaw version via pnpm, then restart services.
+# update-openclaw.sh — Bring OpenClaw up to the repo's version floor, then
+# converge the running gateway and its plugins to the installed release.
 #
 # Rendered by ansible from `templates/scripts/update-openclaw.sh.j2`. The
-# version below is the single source of truth `openclaw_version` from
-# `group_vars/openclaw/main.yml`. Bump the variable, re-deploy this
-# script, run it. Pinning replaces the historical `@latest` foot-gun
-# (re-runs silently picked up whatever npm tagged latest).
+# floor below is `openclaw_version` from `group_vars/openclaw/main.yml` —
+# the minimum release this repo guarantees, never the exact release a host
+# must be forced back onto. A host already at or above the floor — most often
+# one where someone clicked Upgrade in the Control UI — keeps what it runs:
+# nothing here downgrades outside an explicit `--to`. The floor replaces the
+# historical `@latest` install (a foot-gun: re-runs silently picked up
+# whatever npm tagged latest).
 #
 # Designed to run as the openclaw user (systemd user service or cron).
-# Behaviour: pnpm install -g openclaw@<pinned> is idempotent, but "already
-# installed" is NOT the same as "already deployed" — the no-op path requires
-# the RUNNING gateway to be on the pinned version too. Without that check a
-# half-finished earlier run (package installed, restart never reached) makes
-# every later run exit 0 while the old process keeps serving. A re-run on a
-# host with a NEWER version installed will DOWNGRADE to the pinned version
-# (this is the intended enforcement semantic; bump `openclaw_version` first
-# if that's not what you want).
+# Behaviour: "already installed" is NOT the same as "already deployed" — the
+# no-op path requires the RUNNING gateway to be on the installed release and
+# the plugins to match it too. Without those checks a half-finished earlier
+# run (package installed, restart never reached) makes every later run exit 0
+# while the old process keeps serving. The same convergence steps heal a
+# half-finished Control UI upgrade the same way.
 #
 # Usage:
-#   update-openclaw.sh             # enforce pin (no-op if already on it)
-#   update-openclaw.sh --force     # restart even if version unchanged
+#   update-openclaw.sh             # converge to >= floor (no-op when there)
+#   update-openclaw.sh --force     # restart even when nothing changed
+#   update-openclaw.sh --to <ver>  # move to exactly <ver>, even lower: rollback
 
 set -euo pipefail
 
 FORCE=false
-for arg in "$@"; do [[ "$arg" == "--force" ]] && FORCE=true; done
+REQUESTED_VERSION=""
+while [[ $# -gt 0 ]]; do
+  case "$1" in
+    --force) FORCE=true ;;
+    --to)
+      [[ $# -ge 2 ]] || { echo "--to needs a release argument" >&2; exit 64; }
+      REQUESTED_VERSION="$2"
+      shift
+      ;;
+    *) echo "unknown argument: $1" >&2; exit 64 ;;
+  esac
+  shift
+done
 
 export HOME=/home/openclaw
 export PNPM_HOME=/home/openclaw/.local/share/pnpm
@@ -42,6 +57,19 @@ log() { echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] $*"; }
 # migration.
 GATEWAY_READY_SECONDS=900
 
+# The release this repo guarantees, rendered from `openclaw_version` in
+# `group_vars/openclaw/main.yml` — single source of truth. Fresh hosts are
+# seeded at it (openclaw-setup.yaml); the weekly timer raises anything older;
+# nothing installs over a host that reads newer.
+FLOOR="{{ openclaw_version }}"
+
+# CalVer compare (year.month.patch) through GNU sort -V: the floor decision
+# needs "older", not "unequal" — a plain string sort orders 2026.9.10 below
+# 2026.9.9.
+version_lt() {
+  [[ "$(printf '%s\n' "$1" "$2" | sort -V | head -n 1)" == "$1" && "$1" != "$2" ]]
+}
+
 # ── Failsafe ───────────────────────────────────────────────────────────────────
 # Everything below the "stop services" step runs with openclaw down. If any of
 # it fails, or the run is killed, the services have to come back or a failed
@@ -96,15 +124,31 @@ else
   log "Added openclaw to pnpm onlyBuiltDependencies"
 fi
 
-# Pinned version comes from `openclaw_version` in
-# `group_vars/openclaw/main.yml` — single source of truth. The
-# `openclaw-setup.yaml` task that seeds fresh hosts uses the same
-# variable so the two installs cannot drift.
-log "Running: pnpm install -g openclaw@{{ openclaw_version }}"
-# Bounded, like every step here that waits on something external: the unit has
-# no start deadline (see openclaw-update.yaml), so a hang must end here. Every
-# timeout carries -k: a command that ignores SIGTERM is killed 30 s later.
-timeout -k 30 30m "$PNPM" install -g openclaw@{{ openclaw_version }} 2>&1
+# Decide what this run converges to. The pin-era script ran a bare
+# `pnpm install -g openclaw@<floor>` here unconditionally, which DOWNGRADED a
+# host above the floor — a Control UI upgrade undone at the next Sunday 03:00.
+# Only a host below the floor (or with an unreadable version, which counts as
+# below — the safe side) is raised. An explicit `--to` overrides the floor and
+# may move down, because a rollback cannot come from a floor: the floor only
+# ever raises.
+if [[ -n "$REQUESTED_VERSION" ]]; then
+  TARGET="$REQUESTED_VERSION"
+  log "Explicitly requested release: $TARGET"
+elif [[ "$BEFORE" == "unknown" ]] || version_lt "$BEFORE" "$FLOOR"; then
+  TARGET="$FLOOR"
+else
+  TARGET="$BEFORE"
+  log "Installed release $BEFORE is at or above the floor $FLOOR — leaving the package as it is."
+fi
+
+if [[ "$TARGET" != "$BEFORE" ]]; then
+  log "Running: pnpm install -g openclaw@$TARGET"
+  # Bounded, like every step here that waits on something external: the unit
+  # has no start deadline (see openclaw-update.yaml), so a hang must end here.
+  # Every timeout carries -k: a command that ignores SIGTERM is killed 30 s
+  # later.
+  timeout -k 30 30m "$PNPM" install -g "openclaw@$TARGET" 2>&1
+fi
 
 # Run postinstall manually in case pnpm still skipped it (cached package).
 # This installs bundled plugin deps (e.g. @buape/carbon) that postinstall provides.
@@ -115,7 +159,18 @@ if [[ -n "$OC_PKG_DIR" && -f "$OC_PKG_DIR/scripts/postinstall-bundled-plugins.mj
 fi
 
 AFTER=$("$OC" --version 2>/dev/null | grep -oP '\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?' || echo "unknown")
-log "New version: $AFTER"
+log "Installed version: $AFTER"
+
+# Everything below converges at $AFTER — the release actually on disk, which
+# one way or another is what the gateway will end up running: plugins install
+# there, so they pair with their real core, and on a host above the floor that
+# is not the floor. Unknown here means the CLI cannot speak at all, and no
+# convergence can be reasoned about — refuse before anything is stopped
+# rather than restart blind.
+if [[ "$AFTER" == "unknown" ]]; then
+  log "ERROR: cannot read the installed release — refusing to converge plugins or restarts against an unknown core"
+  exit 1
+fi
 
 # What the gateway is ACTUALLY executing, which is not the same question as what
 # is on disk. pnpm installs into a versioned path and the running process keeps
@@ -134,14 +189,16 @@ RUNNING=$(ps -u "$(id -un)" -o args= 2>/dev/null \
 log "Running gateway version: ${RUNNING:-<not running>}"
 
 # Plugins are part of "up to date": a plugin left behind by an earlier failed
-# run would otherwise never be retried, because core and gateway already match
-# the pin. An unreadable plugin list counts as stale rather than converged.
+# run would otherwise never be retried because core and gateway already
+# match. They are compared against $AFTER — the installed release, not the
+# floor — so a host upgraded past the floor converges its plugins at what
+# runs there. An unreadable plugin list counts as stale rather than converged.
 PLUGIN_IDS="{% for p in openclaw_plugins_external %}{{ p.id }}{{ " " if not loop.last }}{% endfor %}"
 count_stale_plugins() {
   timeout -k 30 5m "$OC" plugins list --json 2>/dev/null | python3 -c '
 import json, re, sys
 want = set(sys.argv[1].split())
-pin = sys.argv[2]
+core = sys.argv[2]
 raw = sys.stdin.read()
 obj = None
 for m in re.finditer(r"[{\[]", raw):
@@ -156,11 +213,11 @@ if obj is None:
     print(len(want))
 else:
     have = {p.get("id"): p.get("version") for p in obj.get("plugins", [])}
-    print(sum(1 for i in want if have.get(i) != pin))
-' "$PLUGIN_IDS" "{{ openclaw_version }}"
+    print(sum(1 for i in want if have.get(i) != core))
+' "$PLUGIN_IDS" "$AFTER"
 }
 PLUGINS_STALE=$(count_stale_plugins || echo 1)
-log "Plugins off the pin: ${PLUGINS_STALE:-unknown}"
+log "Plugins off the installed release: ${PLUGINS_STALE:-unknown}"
 
 if [[ "$BEFORE" == "$AFTER" && "$RUNNING" == "$AFTER" && "${PLUGINS_STALE:-1}" == "0" && "$FORCE" == "false" ]]; then
   log "Already up to date and the gateway is running $RUNNING — nothing to do."
@@ -172,7 +229,7 @@ if [[ "$BEFORE" != "$AFTER" ]]; then
 elif [[ "$FORCE" == "true" ]]; then
   log "Version unchanged ($AFTER) — forcing restart as requested."
 else
-  log "Version unchanged ($AFTER) — converging the running gateway and plugins."
+  log "Version unchanged ($AFTER, floor $FLOOR) — converging the running gateway and plugins."
 fi
 
 # ── Service units ─────────────────────────────────────────────────────────────
@@ -192,10 +249,12 @@ fi
 # A core release can require a state migration, and the gateway then refuses to
 # start with gateway.maintenance_required — 2026.9.4 did, and it surfaced hours
 # later when the restart timer fired. doctor rewrites the config, so copy first.
-# Only a core the gateway has not yet run needs it: plugin drift alone migrates
+# A gateway that has not yet run the installed release needs it: the condition
+# catches both a package this run installed and one a Control UI upgrade
+# installed without finishing its migration. Plugin drift alone migrates
 # nothing, and doctor holds the state database for minutes.
 if [[ "$BEFORE" != "$AFTER" || "$RUNNING" != "$AFTER" || "$FORCE" == "true" ]]; then
-  log "Migrating on-disk state for {{ openclaw_version }}..."
+  log "Migrating on-disk state for $AFTER..."
   mkdir -p "$HOME/.openclaw/backups"
   cp -a "$HOME/.openclaw/openclaw.json" \
     "$HOME/.openclaw/backups/openclaw.json.pre-doctor.$(date -u +%Y%m%dT%H%M%SZ)" 2>/dev/null || true
@@ -206,22 +265,23 @@ if [[ "$BEFORE" != "$AFTER" || "$RUNNING" != "$AFTER" || "$FORCE" == "true" ]];
     exit 1
   fi
 else
-  log "Core {{ openclaw_version }} already running — only plugins are off the pin, skipping doctor."
+  log "Core $AFTER already running — only plugins are off it, skipping doctor."
 fi
 
-# ── Plugins at the pinned core ────────────────────────────────────────────────
-# A plugin built against another core breaks at runtime, so the weekly timer has
-# to move both. Execution only reaches here on a real upgrade or --force, and
-# plugin writes need the gateway down, which it now is. Failures are collected
-# rather than fatal: the services come back first, then the script exits
-# non-zero so systemd marks the run failed.
+# ── Plugins at the installed core ─────────────────────────────────────────────
+# A plugin built against another core breaks at runtime, so convergence moves
+# both — at $AFTER, the release actually installed, which on a host above the
+# floor is what the gateway runs, floor or not. Execution only reaches here on
+# a real convergence, and plugin writes need the gateway down, which it now
+# is. Failures are collected rather than fatal: the services come back first,
+# then the script exits non-zero so systemd marks the run failed.
 PLUGIN_FAILURES=0
 for entry in {% for p in openclaw_plugins_external %}"{{ p.spec }}|{{ p.id }}"{{ " " if not loop.last }}{% endfor %}; do
   pkg="${entry%%|*}"
   id="${entry##*|}"
-  log "Installing plugin $id at {{ openclaw_version }}..."
-  if ! (cd "$HOME" && timeout -k 30 15m "$OC" plugins install "$pkg@{{ openclaw_version }}" --force) 2>&1; then
-    log "WARN: plugin $id failed to reach {{ openclaw_version }}"
+  log "Installing plugin $id at $AFTER..."
+  if ! (cd "$HOME" && timeout -k 30 15m "$OC" plugins install "$pkg@$AFTER" --force) 2>&1; then
+    log "WARN: plugin $id failed to reach $AFTER"
     PLUGIN_FAILURES=$((PLUGIN_FAILURES + 1))
   fi
 done
@@ -316,7 +376,7 @@ SERVICES_STOPPED=false
 rm -f "$SERVICES_STOPPED_MARKER"
 
 if [[ "${PLUGIN_FAILURES:-0}" -gt 0 ]]; then
-  log "ERROR: $PLUGIN_FAILURES plugin(s) did not reach {{ openclaw_version }} — gateway is up on a mixed set"
+  log "ERROR: $PLUGIN_FAILURES plugin(s) did not reach $AFTER — gateway is up on a mixed set"
   exit 1
 fi
 log "Update complete: $BEFORE → $AFTER"
diff --git a/ansible/roles/openclaw_plugins/tasks/sync.yaml b/ansible/roles/openclaw_plugins/tasks/sync.yaml
index bc156ede..603d4c68 100644
--- a/ansible/roles/openclaw_plugins/tasks/sync.yaml
+++ b/ansible/roles/openclaw_plugins/tasks/sync.yaml
@@ -2,6 +2,36 @@
 # openclaw 2026.9.x refuses plugin writes while a gateway owns the state
 # directory, so installs and updates run with it stopped. The CLI is run from
 # the service user's home: a cwd it cannot read fails with EACCES.
+# Plugins are built against a core release, so every install here is
+# versioned at the release the CLI actually reports — the INSTALLED core, not
+# the `openclaw_version` floor: a host upgraded past the floor (the Control
+# UI's Upgrade button) keeps its plugins matched to what runs there.
+- name: Read the installed openclaw core release
+  become: true
+  become_user: "{{ openclaw_user }}"
+  environment: "{{ openclaw_path_env }}"
+  ansible.builtin.command: "{{ openclaw_cli }} --version"
+  args:
+    chdir: "{{ openclaw_home }}"
+  register: openclaw_core_release_raw
+  changed_when: false
+  # Without a release to version at, the installs below would tag every
+  # plugin with an empty spec — refuse instead, before anything is stopped.
+  failed_when: >-
+    not ansible_check_mode
+    and (openclaw_core_release_raw.rc != 0
+         or ((openclaw_core_release_raw.stdout | default(''))
+             | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true)) == '')
+  check_mode: false
+  tags: [plugins]
+
+- name: Set the release the plugins must match
+  ansible.builtin.set_fact:
+    openclaw_plugins_core_release: >-
+      {{ (openclaw_core_release_raw.stdout | default(''))
+         | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
+  tags: [plugins]
+
 - name: Read the installed openclaw plugins
   become: true
   become_user: "{{ openclaw_user }}"
@@ -19,13 +49,13 @@
   check_mode: false
   tags: [plugins]
 
-- name: Name the plugins to install or bring to the core release
+- name: Name the plugins to install or bring to the installed core release
   ansible.builtin.set_fact:
     openclaw_plugins_present: "{{ _present }}"
     openclaw_plugins_wanted: >-
       {{ openclaw_plugins_external
          | rejectattr('id', 'in', _present | selectattr('version', 'defined')
-                                          | selectattr('version', 'equalto', openclaw_version)
+                                          | selectattr('version', 'equalto', openclaw_plugins_core_release)
                                           | map(attribute='id') | list)
          | list }}
   vars:
@@ -61,11 +91,12 @@
       environment:
         XDG_RUNTIME_DIR: "/run/user/{{ openclaw_user_uid }}"
 
-    # Versioned: an unversioned spec takes the registry's newest, which pairs a
-    # pinned core with a newer plugin. --force replaces a present one.
-    - name: Install the plugins at the core release
+    # Versioned: an unversioned spec takes the registry's newest, which would
+    # pair the running core with a plugin built against another release.
+    # --force replaces a present one at a different release.
+    - name: Install the plugins at the installed core release
       ansible.builtin.command: >-
-        {{ openclaw_cli }} plugins install {{ item.spec }}@{{ openclaw_version }} --force
+        {{ openclaw_cli }} plugins install {{ item.spec }}@{{ openclaw_plugins_core_release }} --force
       args:
         chdir: "{{ openclaw_home }}"
       become: true
diff --git a/ansible/roles/openclaw_runtime/tasks/install.yaml b/ansible/roles/openclaw_runtime/tasks/install.yaml
index 12d0ec31..f1aa20f3 100644
--- a/ansible/roles/openclaw_runtime/tasks/install.yaml
+++ b/ansible/roles/openclaw_runtime/tasks/install.yaml
@@ -9,8 +9,8 @@
   ansible.builtin.include_tasks: temp_root.yaml
   tags: [always]
 
-# pnpm seeds `{{ openclaw_cli }}` at the pinned version, and is not gated on
-# the binary existing — a bumped `openclaw_version` must apply.
+# pnpm seeds `{{ openclaw_cli }}` at the version floor, and is not gated on
+# the binary existing — a raised `openclaw_version` must apply.
 - name: Check whether openclaw is already installed
   ansible.builtin.stat:
     path: "{{ openclaw_cli }}"
@@ -32,28 +32,38 @@
   tags: [always]
 
 # Before the install, not after: pnpm repoints the stable CLI, and the six-hour
-# restart timer would then load the new core with the old plugins.
+# restart timer would then load the new core with the old plugins. The gate
+# fires only when this run would actually move the core: a host reading a
+# release ABOVE the floor — a Control UI upgrade — installs nothing, and is
+# not held hostage by a plugin-sync requirement either.
 - name: Refuse a core upgrade this run cannot follow with the plugin sync
   ansible.builtin.fail:
     msg: >-
-      openclaw would move to {{ openclaw_version }}, but the selected tags
-      exclude the plugin sync, which would leave the new core with plugins built
-      against the old one. Re-run without --tags, or add --tags plugins.
+      openclaw would move to the floor {{ openclaw_version }}, but the selected
+      tags exclude the plugin sync, which would leave the new core with plugins
+      built against the old one. Re-run without --tags, or add --tags plugins.
   vars:
-    # The token, compared for equality: a substring test passes 2026.9.4 against
-    # an installed 2026.9.40 or 2026.9.4-beta. An unreadable version counts as a
-    # change, which is the safe side of this gate.
+    # Parsed as a whole release and compared semantically, not by equality:
+    # this gate must not fire for a host newer than the floor. A substring
+    # compare would also pass 2026.9.4 against an installed 2026.9.40.
+    # An unreadable version counts as below the floor, which is the safe
+    # side of this gate.
     _installed_core: >-
       {{ (openclaw_version_before.stdout | default(''))
          | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
   when:
     - openclaw_cli_before.stat.exists
-    - _installed_core != openclaw_version
+    - >-
+      _installed_core == ''
+      or _installed_core is version(openclaw_version, '<', version_type='semver')
     - "'all' not in ansible_run_tags"
     - not (ansible_run_tags | intersect(['plugins']))
   tags: [always]
 
-- name: Ensure pnpm openclaw install (seeds ~/.local/bin/openclaw on fresh hosts)
+# The floor, never an exact version: the install runs only when the host has
+# no CLI, no readable version (safe side), or a release below the floor, and
+# leaves a newer install exactly where it is.
+- name: Ensure pnpm openclaw install at the version floor
   become: true
   become_user: "{{ openclaw_user }}"
   environment: "{{ openclaw_path_env }}"
@@ -63,15 +73,20 @@
   args:
     executable: /bin/bash
   register: gateway_seed_install
-  # pnpm prints "Progress: resolved" on a no-op too, so its output says nothing
-  # about a change. The install succeeded, so the pin is what is installed now:
-  # it changed exactly when the CLI was missing or on another release.
+  when: >-
+    not openclaw_cli_before.stat.exists
+    or _installed_core == ''
+    or _installed_core is version(openclaw_version, '<', version_type='semver')
   vars:
-    _core_before: >-
+    _installed_core: >-
       {{ (openclaw_version_before.stdout | default(''))
          | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
+  # pnpm prints "Progress: resolved" on a no-op too, so its output says nothing
+  # about a change. The task runs only when the host was missing or below the
+  # floor, and a succeeded install then changed exactly then; a skip for
+  # reading newer reports not-changed, which gates the migration below.
   changed_when: >-
-    not openclaw_cli_before.stat.exists or _core_before != openclaw_version
+    not openclaw_cli_before.stat.exists or _installed_core != openclaw_version
   tags: [always]
 
 # A core release can require an on-disk state migration, and the gateway then
@@ -80,19 +95,16 @@
 # deploy. Migrate here, while someone is watching. `doctor --fix` rewrites the
 # config, so the copy is taken first.
 - name: Migrate on-disk state after a core upgrade
-  vars:
-    # It stops the services and lets doctor rewrite the config, so it is gated
-    # on the release installed before this run, which is also what decides the
-    # install's changed state above.
-    _core_before: >-
-      {{ (openclaw_version_before.stdout | default(''))
-         | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?') | default('', true) }}
+  # Gated on THIS run having moved the core, not on "installed differs from
+  # the floor": a host above the floor is a healthy Control UI upgrade, and
+  # doctor holds the per-agent databases for minutes (2026.9.8 took over 14),
+  # so merely-different must not pay it on every deploy. An upgrade that
+  # left the package ahead of its state migration is healed by
+  # update-openclaw.sh, whose doctor gate keys on the RUNNING gateway — the
+  # piece of state this play does not probe.
   when:
-    # An unreadable version is not evidence of a match: migrate, which is
-    # idempotent, rather than skip and meet maintenance_required at the next
-    # timer-driven restart.
     - openclaw_cli_before.stat.exists
-    - _core_before != openclaw_version
+    - gateway_seed_install is changed
     - not ansible_check_mode
   tags: [always]
   block:
diff --git a/ansible/roles/openclaw_runtime/tasks/nodejs.yaml b/ansible/roles/openclaw_runtime/tasks/nodejs.yaml
index b119f603..9352db8a 100644
--- a/ansible/roles/openclaw_runtime/tasks/nodejs.yaml
+++ b/ansible/roles/openclaw_runtime/tasks/nodejs.yaml
@@ -17,7 +17,7 @@
   check_mode: false
   tags: [always]
 
-# `latest` is intentional: the pinned OpenClaw package requires a minimum
+# `latest` is intentional: the OpenClaw release floor requires a minimum
 # patch release, while the NodeSource node_24.x repository supplies the newest
 # compatible patch available to the host. Do not refresh every APT source here:
 # an unrelated repository signature failure would block this service upgrade.
@@ -51,9 +51,12 @@
         (openclaw_runtime_node_version_final.stdout | trim | regex_replace('^v', ''))
         is version(openclaw_nodejs_min_version, '>=', version_type='semver')
     fail_msg: >-
-      OpenClaw {{ openclaw_version }} requires Node.js >=
+      OpenClaw {{ openclaw_version }} (the floor release) requires Node.js >=
       {{ openclaw_nodejs_min_version }}, but the host has
       {{ openclaw_runtime_node_version_final.stdout | default('no version output') }}.
+      After installing anything newer than the floor, check
+      `npm view openclaw@<ver> engines` — that release carries its own
+      requirement, which this gate does not know about.
   when:
     - not ansible_check_mode
     - openclaw_nodejs_min_version is defined
diff --git a/ansible/roles/openclaw_sanity_checks/tasks/main.yaml b/ansible/roles/openclaw_sanity_checks/tasks/main.yaml
index 2b5947b5..de0f6e56 100644
--- a/ansible/roles/openclaw_sanity_checks/tasks/main.yaml
+++ b/ansible/roles/openclaw_sanity_checks/tasks/main.yaml
@@ -128,6 +128,19 @@
     XDG_RUNTIME_DIR: "/run/user/{{ ansible_facts['getent_passwd'][openclaw_user][1] }}"
   changed_when: false
 
+- name: "Sanity: read the installed openclaw release"
+  # The summary reports what is actually running, which under floor semantics
+  # can be newer than `openclaw_version` (a Control UI upgrade); the floor
+  # alone would say nothing about the host.
+  ansible.builtin.command:
+    argv: ["{{ openclaw_cli }}", --version]
+  environment: "{{ openclaw_path_env }}"
+  become: true
+  become_user: "{{ openclaw_user }}"
+  register: sanity_core_release
+  failed_when: false
+  changed_when: false
+
 - name: Summary
   # OpenClaw is reached via Cloudflare (wss://openclaw.factus.dk) — the
   # gateway.controlUi.allowedOrigins template default. No overlay step.
@@ -139,7 +152,10 @@
   # anyone opening the browser; the dashboard is optional human monitoring.
   ansible.builtin.debug:
     msg:
-      - "OpenClaw {{ openclaw_version }} healthy (gateway probed on /healthz)."
+      - >-
+        OpenClaw {{ (sanity_core_release.stdout | default('') | trim
+        | regex_search('\d{4}\.\d+\.\d+(-[0-9A-Za-z.]+)?')) | default('(unreadable)', true) }}
+        healthy (repo floor {{ openclaw_version }}; gateway probed on /healthz).
       - "Dashboard: https://openclaw.factus.dk/#token=<token>"
       - "Token: vault kv get -mount=kv -field=auth_token openclaw/openclaw-gateway"
       # Rendered from openclaw_local_providers so this message has no second
diff --git a/ansible/roles/openclaw_single_runtime/tasks/main.yaml b/ansible/roles/openclaw_single_runtime/tasks/main.yaml
index 887316b3..dd22d366 100644
--- a/ansible/roles/openclaw_single_runtime/tasks/main.yaml
+++ b/ansible/roles/openclaw_single_runtime/tasks/main.yaml
@@ -1,9 +1,9 @@
 ---
 # ── No global CLI ──────────────────────────────────────────────
-# The CLI we maintain is the pinned pnpm one under ~/.local/bin, installed and
-# upgraded by update-openclaw.sh. A global npm install at /usr/bin/openclaw
-# would win PATH for every shell (ssh login, sudo -u) and drift ahead of the
-# pin, so none is allowed to exist.
+# The CLI we maintain is the pnpm one under ~/.local/bin, installed and raised
+# to the repo's version floor by update-openclaw.sh. A global npm install at
+# /usr/bin/openclaw would win PATH for every shell (ssh login, sudo -u) and
+# drift independently of that path, so none is allowed to exist.
 - name: Remove the role-installed global openclaw CLI symlink
   ansible.builtin.file:
     path: /usr/bin/openclaw
@@ -31,7 +31,7 @@
     marker: "# {mark} ANSIBLE MANAGED — openclaw CLI on PATH"
     insertbefore: BOF
     block: |
-      # The maintained openclaw CLI is the pinned pnpm one here, not a global
+      # The maintained openclaw CLI is the pnpm one here, not a global
       # install. update-openclaw.sh upgrades this path.
       case ":$PATH:" in
         *":$HOME/.local/bin:"*) ;;
diff --git a/ansible/roles/openclaw_upstream/meta/main.yaml b/ansible/roles/openclaw_upstream/meta/main.yaml
index 9f7f8f01..8d9dbb4e 100644
--- a/ansible/roles/openclaw_upstream/meta/main.yaml
+++ b/ansible/roles/openclaw_upstream/meta/main.yaml
@@ -7,8 +7,8 @@ galaxy_info:
   description: >-
     The host preparation from the vendored openclaw-ansible role, without its
     openclaw install. Includes the upstream task files one at a time and
-    mirrors the pnpm layout from its openclaw.yml; openclaw_runtime installs
-    the pinned release.
+    mirrors the pnpm layout from its openclaw.yml; openclaw_runtime brings
+    the CLI up to the version floor.
   platforms:
     - name: Ubuntu
       versions:
diff --git a/ansible/roles/openclaw_upstream/tasks/main.yaml b/ansible/roles/openclaw_upstream/tasks/main.yaml
index 843a3721..bf9e9c2a 100644
--- a/ansible/roles/openclaw_upstream/tasks/main.yaml
+++ b/ansible/roles/openclaw_upstream/tasks/main.yaml
@@ -4,9 +4,9 @@
 # Run whole, upstream's main.yml ends in openclaw.yml, which installs
 # `openclaw@latest` and registers the result as `openclaw_version`. A
 # registered variable outranks inventory, and it is registered even when the
-# task is skipped, so every reader of the pin after it gets a dict. The pinned
-# install is openclaw_runtime's. This role includes upstream's task files one
-# at a time instead, and pnpm.yaml mirrors the rest of openclaw.yml.
+# task is skipped, so every reader of `openclaw_version` after it gets a dict.
+# The floor install is openclaw_runtime's. This role includes upstream's task
+# files one at a time instead, and pnpm.yaml mirrors the rest of openclaw.yml.
 # firewall.yaml mirrors firewall-linux.yml, minus the apt.conf.d files the
 # baseline role owns.
 #
diff --git a/docs/design-rationale.md b/docs/design-rationale.md
index e566e16d..62854a5e 100644
--- a/docs/design-rationale.md
+++ b/docs/design-rationale.md
@@ -113,3 +113,33 @@ April 2026 on Gemma 4:
 its own answer in its own profile. `qwen3.6-35b-a3b-q5km-stock` is the worked
 example: it takes its publisher's presence penalty and leaves DRY off, with
 the measurement that decided it beside the value.
+
+## The OpenClaw core has a version floor, never an enforced version
+
+`openclaw_version` in `group_vars/openclaw/main.yaml` states the minimum
+release a host is brought to. No repo path treats it as the exact release a
+host must run: a host above the floor — the Control UI's Upgrade button is
+the common source — is left exactly where it is, and the only thing that
+moves a host down is `update-openclaw.sh --to <release>`, an explicit
+operator action.
+
+**Why the floor exists at all.** `openclaw@latest` installs meant an
+idempotent re-run picked up whatever npm tagged latest, so a deploy could not
+converge and a fresh-host rebuild had no known release to seed. And OpenClaw
+ships breaking changes — dropped config keys, state migrations, plugin ABI
+moves — so rebuilds and deliberate roll-forwards still need one reviewed
+release to aim at. The pin was that answer first; only its enforcement half
+was dropped.
+
+**Why enforcement was dropped rather than kept.** The updater used to run
+`pnpm install -g openclaw@<floor>` unconditionally, so a newer install was
+downgraded at the next weekly run. Equality bought nothing the floor does
+not: reproducibility needs *a* known release, not one exact release, and once
+the Control UI gained an Upgrade button the enforcement made the easy path
+unusable — one click, and a scheduled downgrade of the production gateway
+followed on Sunday.
+
+**Accepted cost:** the repo cannot pull the fleet back below the floor by an
+edit. A rollback is an explicit `--to` run on the host followed by moving
+`openclaw_version` to record it. After a UI upgrade the floor reads lower
+than what runs until someone bumps it.
diff --git a/scripts/ci/tests/test_openclaw_update_script.py b/scripts/ci/tests/test_openclaw_update_script.py
index 40f597f3..2dcb729f 100644
--- a/scripts/ci/tests/test_openclaw_update_script.py
+++ b/scripts/ci/tests/test_openclaw_update_script.py
@@ -6,6 +6,12 @@ production: systemd killed one in the middle of doctor's state migration and the
 gateway stayed down, because the script's failsafe trapped EXIT only; and a node
 started beside a gateway still coming up failed its first start, which ended the
 script under `set -e`.
+
+The version the template renders is a floor, not an exact release to enforce:
+the tests below pin the two halves of that contract — a host below the floor is
+raised to it, and a host above it (the Control UI's Upgrade button is the
+example) is left alone, plugins converged at the release actually installed.
+A `--to` run may move down; that is what a rollback is now.
 """
 
 from __future__ import annotations
@@ -54,7 +60,17 @@ PNPM_STUB = textwrap.dedent(
     """\
     #!/usr/bin/env bash
     echo "pnpm $*" >> "$STUB_LOG"
-    echo "OpenClaw 2026.9.8 (stub)" > "$STUB_DIR/version"
+    case "$*" in
+      "install -g "*)
+        # The spec decides what the stub reports as installed, so a --to run
+        # lands on what it asked for and the floor tests start from what
+        # their version file says. ${*##pat} would apply the pattern to each
+        # positional word in bash — join into a plain variable first.
+        full="$*"
+        ver="${full##*openclaw@}"
+        echo "OpenClaw ${ver%% *} (stub)" > "$STUB_DIR/version" ;;
+      *) echo "OpenClaw 2026.9.8 (stub)" > "$STUB_DIR/version" ;;
+    esac
     """
 )
 
@@ -156,3 +172,35 @@ def test_the_node_waits_for_a_healthy_gateway_and_survives_a_failed_start(harnes
     # A run that ended with both services up leaves nothing for ExecStopPost.
     assert not harness["marker"].exists()
     assert "--no-block" not in " ".join(log)
+
+
+def test_a_release_above_the_floor_is_never_downgraded(harness):
+    (harness["stub"] / "version").write_text("OpenClaw 2026.9.9 (stub)\n")
+    result = subprocess.run(["bash", str(harness["script"])], env=harness["env"],
+                            capture_output=True, text=True, timeout=120)
+    assert result.returncode == 0, result.stdout + result.stderr
+
+    log = calls(harness)
+    # Floor 2026.9.8, installed 2026.9.9: pnpm must not be asked to install
+    # anything — that ask is how the pin-era script downgraded a Control UI
+    # upgrade at the next weekly run.
+    assert not [c for c in log if c.startswith("pnpm ")], log
+    # Nothing ran the gateway either, so the run still converges: doctor heals
+    # the gap and the plugins are brought to the RELEASE INSTALLED, not to the
+    # floor.
+    assert (harness["stub"] / "doctor-started").exists(), result.stdout
+    assert "openclaw plugins install @openclaw/slack@2026.9.9 --force" in log, log
+
+
+def test_to_moves_the_host_to_an_explicit_release(harness):
+    # The floor only ever raises, so a rollback is an explicit --to that is
+    # allowed to go down.
+    (harness["stub"] / "version").write_text("OpenClaw 2026.9.9 (stub)\n")
+    result = subprocess.run(["bash", str(harness["script"]), "--to", "2026.9.7"],
+                            env=harness["env"], capture_output=True, text=True,
+                            timeout=120)
+    assert result.returncode == 0, result.stdout + result.stderr
+
+    log = calls(harness)
+    assert "pnpm install -g openclaw@2026.9.7" in log, log
+    assert "openclaw plugins install @openclaw/slack@2026.9.7 --force" in log, log
```
