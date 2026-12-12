# Task F1321 (flux-home, feature (monitoring))
## What the agent was asked (identical prompt for both candidates)
```text
Environment: you are working in a local clone of the flux-home repository, checked out at the commit where this work started. The clone has no git remote. Do not contact production systems or live infrastructure: no ssh to hosts, no kubectl/flux against clusters, no tofu/terraform plan or apply against real backends, no ansible runs against inventory hosts, no gh or GitHub API calls, no deploys, and no home-manager/system-manager switch or setup/deploy scripts on this machine. Work on the repository files only; public network access for documentation and package downloads is fine.

User request:
The dashboard for the GitHub Actions Runners. I can see the runners, but I can't see which repos they are providing a build for.

Work autonomously in this repository until the task is done; do not push or open PRs; commit your work locally when finished.
```
## Acceptance notes from the task author
The ARC runners dashboard shows which repository each running runner is building for, with whatever Prometheus scrape/relabel config is needed so the label actually exists; validate-flux lint/build pass.

## Automatic verification
Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.

| check | start commit (baseline) | accepted change (reference) | A | B |
|---|---|---|---|---|
| validate-lint | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |
| validate-build | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) | PASS (rc=0) |

## Reference: what the user accepted — one valid solution, not a contract
```diff
diff --git a/infrastructure/monitoring/arc-runners-dashboard.yaml b/infrastructure/monitoring/arc-runners-dashboard.yaml
index 269aa838..de1a85c6 100644
--- a/infrastructure/monitoring/arc-runners-dashboard.yaml
+++ b/infrastructure/monitoring/arc-runners-dashboard.yaml
@@ -1269,6 +1269,398 @@ data:
             }
           ]
         },
+        {
+          "type": "row",
+          "title": "What the runners are building",
+          "collapsed": false,
+          "id": 20,
+          "gridPos": {
+            "h": 1,
+            "w": 24,
+            "x": 0,
+            "y": 16
+          },
+          "panels": []
+        },
+        {
+          "type": "table",
+          "title": "Runners right now",
+          "id": 21,
+          "datasource": {
+            "type": "prometheus",
+            "uid": "${datasource}"
+          },
+          "gridPos": {
+            "h": 11,
+            "w": 16,
+            "x": 0,
+            "y": 17
+          },
+          "description": "One row per ARC runner pod: which repository, workflow, ref (branch or PR) and job it is running, and on which node. Idle and starting runners show no job. Source: EphemeralRunner status via kube-state-metrics custom resource state.",
+          "fieldConfig": {
+            "defaults": {
+              "custom": {
+                "align": "auto",
+                "cellOptions": {
+                  "type": "auto"
+                }
+              },
+              "noValue": "idle"
+            },
+            "overrides": [
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "namespace"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Namespace"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 90
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "scale_set"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Scale set"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 170
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "repo"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Repository"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 150
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "workflow"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Workflow"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 170
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "ref"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Ref"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 130
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "job_name"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Job"
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "node"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Node"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 100
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "phase"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Phase"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 80
+                  },
+                  {
+                    "id": "custom.cellOptions",
+                    "value": {
+                      "type": "color-text"
+                    }
+                  },
+                  {
+                    "id": "mappings",
+                    "value": [
+                      {
+                        "type": "value",
+                        "options": {
+                          "Running": {
+                            "color": "green",
+                            "index": 0
+                          },
+                          "Pending": {
+                            "color": "orange",
+                            "index": 1
+                          },
+                          "Failed": {
+                            "color": "red",
+                            "index": 2
+                          }
+                        }
+                      }
+                    ]
+                  }
+                ]
+              }
+            ]
+          },
+          "options": {
+            "showHeader": true,
+            "cellHeight": "sm",
+            "sortBy": [
+              {
+                "displayName": "Repository",
+                "desc": false
+              }
+            ],
+            "footer": {
+              "show": false,
+              "reducer": [
+                "sum"
+              ],
+              "fields": ""
+            }
+          },
+          "transformations": [
+            {
+              "id": "organize",
+              "options": {
+                "excludeByName": {
+                  "Time": true,
+                  "Value": true,
+                  "__name__": true,
+                  "customresource_group": true,
+                  "customresource_kind": true,
+                  "customresource_version": true,
+                  "repository": true,
+                  "workflow_ref": true,
+                  "name": true,
+                  "instance": true,
+                  "job": true,
+                  "endpoint": true,
+                  "service": true,
+                  "pod": true,
+                  "container": true,
+                  "uid": true,
+                  "host_ip": true,
+                  "pod_ip": true,
+                  "host_network": true,
+                  "created_by_kind": true,
+                  "created_by_name": true,
+                  "priority_class": true
+                },
+                "indexByName": {
+                  "namespace": 0,
+                  "scale_set": 1,
+                  "repo": 2,
+                  "workflow": 3,
+                  "ref": 4,
+                  "job_name": 5,
+                  "node": 6,
+                  "phase": 7
+                },
+                "renameByName": {}
+              }
+            }
+          ],
+          "targets": [
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "(label_replace(label_replace(label_replace(kube_customresource_arc_ephemeralrunner_info{scale_set=~\"${scale_set}\"}, \"repo\", \"$1\", \"repository\", \"[^/]+/(.+)\"), \"workflow\", \"$1\", \"workflow_ref\", \"[^/]+/[^/]+/\\\\.github/workflows/([^@]+)@.*\"), \"ref\", \"$1\", \"workflow_ref\", \".*@refs/(?:heads/)?(.+)\") * on (namespace, name) group_left (node) max by (namespace, name, node) (label_replace(kube_pod_info{namespace=~\"arc-runners|ai-ops-ci\"}, \"name\", \"$1\", \"pod\", \"(.*)\"))) or (label_replace(label_replace(label_replace(kube_customresource_arc_ephemeralrunner_info{scale_set=~\"${scale_set}\"}, \"repo\", \"$1\", \"repository\", \"[^/]+/(.+)\"), \"workflow\", \"$1\", \"workflow_ref\", \"[^/]+/[^/]+/\\\\.github/workflows/([^@]+)@.*\"), \"ref\", \"$1\", \"workflow_ref\", \".*@refs/(?:heads/)?(.+)\") unless on (namespace, name) max by (namespace, name, node) (label_replace(kube_pod_info{namespace=~\"arc-runners|ai-ops-ci\"}, \"name\", \"$1\", \"pod\", \"(.*)\")))",
+              "refId": "A",
+              "editorMode": "code",
+              "instant": true,
+              "range": false,
+              "format": "table"
+            }
+          ]
+        },
+        {
+          "type": "bargauge",
+          "title": "Busy runners by repository",
+          "id": 22,
+          "datasource": {
+            "type": "prometheus",
+            "uid": "${datasource}"
+          },
+          "gridPos": {
+            "h": 11,
+            "w": 8,
+            "x": 16,
+            "y": 17
+          },
+          "description": "Runners currently running a job, per repository.",
+          "fieldConfig": {
+            "defaults": {
+              "unit": "none",
+              "decimals": 0,
+              "min": 0,
+              "color": {
+                "mode": "continuous-BlPu"
+              },
+              "noValue": "no jobs"
+            },
+            "overrides": []
+          },
+          "options": {
+            "orientation": "horizontal",
+            "displayMode": "gradient",
+            "showUnfilled": true,
+            "valueMode": "color",
+            "namePlacement": "left",
+            "sizing": "auto",
+            "reduceOptions": {
+              "calcs": [
+                "lastNotNull"
+              ],
+              "fields": "",
+              "values": false
+            }
+          },
+          "targets": [
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "sort_desc(count by (repo) (label_replace(label_replace(label_replace(kube_customresource_arc_ephemeralrunner_info{scale_set=~\"${scale_set}\",repository!=\"\"}, \"repo\", \"$1\", \"repository\", \"[^/]+/(.+)\"), \"workflow\", \"$1\", \"workflow_ref\", \"[^/]+/[^/]+/\\\\.github/workflows/([^@]+)@.*\"), \"ref\", \"$1\", \"workflow_ref\", \".*@refs/(?:heads/)?(.+)\")))",
+              "refId": "A",
+              "editorMode": "code",
+              "instant": true,
+              "range": false,
+              "legendFormat": "{{repo}}"
+            }
+          ]
+        },
+        {
+          "type": "timeseries",
+          "title": "Busy runners by repository over time",
+          "id": 23,
+          "datasource": {
+            "type": "prometheus",
+            "uid": "${datasource}"
+          },
+          "gridPos": {
+            "h": 8,
+            "w": 24,
+            "x": 0,
+            "y": 28
+          },
+          "description": "How many runners each repository occupied, sampled every kube-state-metrics scrape. History starts when this metric was added.",
+          "interval": "1m",
+          "fieldConfig": {
+            "defaults": {
+              "unit": "none",
+              "min": 0,
+              "decimals": 0,
+              "color": {
+                "mode": "palette-classic"
+              },
+              "custom": {
+                "drawStyle": "line",
+                "lineWidth": 1,
+                "fillOpacity": 40,
+                "showPoints": "never",
+                "spanNulls": false,
+                "stacking": {
+                  "mode": "normal",
+                  "group": "A"
+                }
+              }
+            },
+            "overrides": []
+          },
+          "options": {
+            "legend": {
+              "displayMode": "table",
+              "placement": "right",
+              "calcs": [
+                "mean",
+                "max",
+                "lastNotNull"
+              ],
+              "sortBy": "Max",
+              "sortDesc": true
+            },
+            "tooltip": {
+              "mode": "multi",
+              "sort": "desc"
+            }
+          },
+          "targets": [
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "count by (repo) (label_replace(label_replace(label_replace(kube_customresource_arc_ephemeralrunner_info{scale_set=~\"${scale_set}\",repository!=\"\"}, \"repo\", \"$1\", \"repository\", \"[^/]+/(.+)\"), \"workflow\", \"$1\", \"workflow_ref\", \"[^/]+/[^/]+/\\\\.github/workflows/([^@]+)@.*\"), \"ref\", \"$1\", \"workflow_ref\", \".*@refs/(?:heads/)?(.+)\"))",
+              "refId": "A",
+              "editorMode": "code",
+              "legendFormat": "{{repo}}"
+            }
+          ]
+        },
         {
           "type": "row",
           "title": "Over time",
@@ -1278,7 +1670,7 @@ data:
             "h": 1,
             "w": 24,
             "x": 0,
-            "y": 16
+            "y": 36
           },
           "panels": []
         },
@@ -1295,7 +1687,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 0,
-            "y": 17
+            "y": 37
           },
           "fieldConfig": {
             "defaults": {
@@ -1364,7 +1756,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 12,
-            "y": 17
+            "y": 37
           },
           "fieldConfig": {
             "defaults": {
@@ -1433,7 +1825,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 0,
-            "y": 25
+            "y": 45
           },
           "fieldConfig": {
             "defaults": {
@@ -1563,7 +1955,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 12,
-            "y": 25
+            "y": 45
           },
           "fieldConfig": {
             "defaults": {
@@ -1632,7 +2024,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 0,
-            "y": 33
+            "y": 53
           },
           "fieldConfig": {
             "defaults": {
@@ -1702,7 +2094,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 12,
-            "y": 33
+            "y": 53
           },
           "fieldConfig": {
             "defaults": {
@@ -1779,7 +2171,7 @@ data:
             "h": 1,
             "w": 24,
             "x": 0,
-            "y": 41
+            "y": 61
           },
           "panels": []
         },
@@ -1796,7 +2188,7 @@ data:
             "h": 12,
             "w": 24,
             "x": 0,
-            "y": 42
+            "y": 62
           },
           "fieldConfig": {
             "defaults": {
@@ -2269,5 +2661,5 @@ data:
       "timezone": "browser",
       "title": "GitHub Actions Runners (ARC)",
       "uid": "arc-runners",
-      "version": 1
+      "version": 2
     }
diff --git a/infrastructure/prometheus-operator/base/values.yaml b/infrastructure/prometheus-operator/base/values.yaml
index 48dcb9fd..7125c96f 100644
--- a/infrastructure/prometheus-operator/base/values.yaml
+++ b/infrastructure/prometheus-operator/base/values.yaml
@@ -924,6 +924,9 @@ kube-state-metrics:
       - apiGroups: ["secrets.hashicorp.com"]
         resources: ["vaultstaticsecrets"]
         verbs: ["list", "watch"]
+      - apiGroups: ["actions.github.com"]
+        resources: ["ephemeralrunners"]
+        verbs: ["list", "watch"]
 
   # Expose the DESIRED instance count from each CNPG Cluster.
   #
@@ -1003,6 +1006,37 @@ kube-state-metrics:
                   namespace: [metadata, namespace]
                   name: [metadata, name]
 
+          # ARC EphemeralRunner: which repository, workflow and job each runner
+          # is serving right now. The listener's own gauges (gha_running_jobs,
+          # gha_busy_runners) carry no repository for org-level scale sets
+          # (repository=""), and its per-repository counters only count jobs
+          # that have started or finished, so "what is this runner building" is
+          # only in the EphemeralRunner status. One series per runner pod (the
+          # pod has the runner's name), value 1; job labels are empty while the
+          # runner is idle. Feeds the ARC runners dashboard.
+          - groupVersionKind:
+              group: actions.github.com
+              version: v1alpha1
+              kind: EphemeralRunner
+            metricNamePrefix: kube_customresource_arc_ephemeralrunner
+            metrics:
+              - name: info
+                help: "ARC EphemeralRunner and the job it is running"
+                each:
+                  type: Info
+                  info:
+                    labelsFromPath:
+                      repository: [status, jobRepositoryName]
+                      workflow_ref: [status, jobWorkflowRef]
+                      # Not `job`: that collides with Prometheus' scrape-job
+                      # target label (ksm's chart scrapes with honorLabels).
+                      job_name: [status, jobDisplayName]
+                      phase: [status, phase]
+                labelsFromPath:
+                  namespace: [metadata, namespace]
+                  name: [metadata, name]
+                  scale_set: [metadata, labels, "actions.github.com/scale-set-name"]
+
 # Component monitoring
 kubeApiServer:
   enabled: true
```

## Candidate A: final message to the user
```text
Done. Summary of the work:

## Root cause

The ARC dashboard could show runners/scale sets but no repo attribution for live builds, because the metrics have a split personality:

- The **listener gauges** (`gha_running_jobs`, `gha_assigned_jobs`, `gha_busy_runners`…) are labelled per **scale set** — the `repository` label on them is the scale set's *configured* target, empty for every org-level scale set (`arc-runner`, `arc-runner-public`, …). So "who is running right now per repo" is not a label you can group by.
- The **listener job-event metrics** (`gha_started_jobs_total`, `gha_completed_jobs_total`, duration histograms) are labelled from each **job message** — with the real repository, job name, event, result. Only the bottom "Repositories" history table used these; nothing showed repos for the *current* build state.

## Fix (commit `3dd3cfbf` on branch `feat/arc-runners-dashboard-repository-attribution`, one file: `infrastructure/monitoring/arc-runners-dashboard.yaml`)

Three new panels plus layout reflow:

1. **"Building now, by repository"** — table in the **Now** section right under "Scale sets": per scale set × repository, current in-flight jobs = `increase(started[24h]) − increase(completed[24h])`. The 24h rolling window exceeds GitHub's 6h job cap, so both endpoints of any job fall inside it — the subtraction is exact. An `or` term keeps rows for a repo whose **first-ever** job in a listener's lifetime is still running (no completed series exists to subtract), and a `> 0.5` filter drops idle series and window-edge noise (a job completing in-window whose start was before it). Cancelled jobs subtract correctly too.
2. **"Jobs running by repository"** — timeseries showing when each repo had builds running.
3. **"Jobs started per interval by repository"** — bars answering "which repos got builds, when".
4. The last row is retitled **"By repository"** and now hosts now-views + the existing history table.

## Verification

- All 37 dashboard expressions pass `promtool check rules`.
- The in-flight derivation's **semantics proven with `promtool test rules`** on synthetic data in a real Prometheus engine: listener restart mid-window (counter churn across two instances), first-ever-job-in-flight (the `or`-clause), canceled jobs, two concurrent jobs on one repo, completed-in-window/started-before-window (correctly filtered out), idle repos (correctly absent) — plus a negative control to confirm the test actually compares values.
- `scripts/validate-flux.py --mode lint` and `--mode build`: all pass.

Nothing was pushed and no PR opened; the commit lives on a local feature branch. Panel and file-header descriptions document that the per-repo "now" estimate is derived from job events and that queue depth remains per scale set (that data genuinely doesn't exist per repo — the gauges can't provide it).
```

## Candidate A: diff against the start commit (committed and uncommitted)
```diff
diff --git a/infrastructure/monitoring/arc-runners-dashboard.yaml b/infrastructure/monitoring/arc-runners-dashboard.yaml
index 269aa838..e783ec8b 100644
--- a/infrastructure/monitoring/arc-runners-dashboard.yaml
+++ b/infrastructure/monitoring/arc-runners-dashboard.yaml
@@ -1,6 +1,9 @@
-# GitHub Actions Runners (ARC): jobs running and queued on every runner scale
-# set in homek8s, runner capacity, queue wait and job history. Reads the ARC
-# listener + controller metrics scraped by arc-podmonitors.yaml.
+# GitHub Actions Runners (ARC): jobs running and queued on every runner
+# scale set in homek8s, runner capacity, queue wait, job history, and which
+# repositories the runners are building for (listener job metrics carry a
+# repository label; the per-scale-set gauges do not, so in-flight jobs per
+# repository are derived from the started/completed job counters). Reads the
+# ARC listener + controller metrics scraped by arc-podmonitors.yaml.
 apiVersion: v1
 kind: ConfigMap
 metadata:
@@ -29,7 +32,7 @@ data:
           }
         ]
       },
-      "description": "GitHub Actions jobs running and queued on the ARC runner scale sets in homek8s, runner capacity, queue wait, and job history.",
+      "description": "GitHub Actions jobs running and queued on the ARC runner scale sets in homek8s, runner capacity, queue wait, job history, and which repositories the runners build.",
       "editable": true,
       "graphTooltip": 1,
       "id": null,
@@ -1269,6 +1272,191 @@ data:
             }
           ]
         },
+        {
+          "type": "table",
+          "title": "Building now, by repository",
+          "description": "Repositories with jobs currently running on each scale set's runners. Derived from listener job events — jobs started minus jobs finished over a rolling 24h window — because the running-jobs gauge is per scale set and carries no repository label. The 24h window exceeds GitHub's 6-hour job cap, so a job counts for its whole run; a listener restart can skew the numbers for a day afterwards. Values below 0.5 are hidden. Queue depth stays per scale set — see the Scale sets table above.",
+          "id": 20,
+          "datasource": {
+            "type": "prometheus",
+            "uid": "${datasource}"
+          },
+          "gridPos": {
+            "h": 10,
+            "w": 24,
+            "x": 0,
+            "y": 16
+          },
+          "fieldConfig": {
+            "defaults": {
+              "custom": {
+                "align": "auto",
+                "cellOptions": {
+                  "type": "auto"
+                }
+              },
+              "noValue": "—",
+              "mappings": [
+                {
+                  "type": "special",
+                  "options": {
+                    "match": "nan",
+                    "result": {
+                      "text": "—",
+                      "index": 0
+                    }
+                  }
+                }
+              ]
+            },
+            "overrides": [
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "scale_set_namespace"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Namespace"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 110
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "scale_set"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Scale set"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 190
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "repository"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Repository"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 280
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "Value"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Building now"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 120
+                  },
+                  {
+                    "id": "thresholds",
+                    "value": {
+                      "mode": "absolute",
+                      "steps": [
+                        {
+                          "color": "text",
+                          "value": null
+                        },
+                        {
+                          "color": "green",
+                          "value": 1
+                        }
+                      ]
+                    }
+                  },
+                  {
+                    "id": "color",
+                    "value": {
+                      "mode": "thresholds"
+                    }
+                  },
+                  {
+                    "id": "custom.cellOptions",
+                    "value": {
+                      "type": "color-text"
+                    }
+                  },
+                  {
+                    "id": "decimals",
+                    "value": 0
+                  }
+                ]
+              }
+            ]
+          },
+          "options": {
+            "showHeader": true,
+            "cellHeight": "sm",
+            "sortBy": [
+              {
+                "displayName": "Building now",
+                "desc": true
+              }
+            ],
+            "footer": {
+              "show": false,
+              "reducer": [
+                "sum"
+              ],
+              "fields": ""
+            }
+          },
+          "transformations": [
+            {
+              "id": "organize",
+              "options": {
+                "excludeByName": {
+                  "Time": true
+                },
+                "indexByName": {
+                  "scale_set_namespace": 0,
+                  "scale_set": 1,
+                  "repository": 2,
+                  "Value": 3
+                },
+                "renameByName": {}
+              }
+            }
+          ],
+          "targets": [
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "((sum by (scale_set_namespace, scale_set, repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[24h])) - sum by (scale_set_namespace, scale_set, repository) (increase(gha_completed_jobs_total{scale_set=~\"${scale_set}\"}[24h]))) or sum by (scale_set_namespace, scale_set, repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[24h]))) > 0.5",
+              "refId": "A",
+              "editorMode": "code",
+              "instant": true,
+              "range": false,
+              "format": "table"
+            }
+          ]
+        },
         {
           "type": "row",
           "title": "Over time",
@@ -1278,7 +1466,7 @@ data:
             "h": 1,
             "w": 24,
             "x": 0,
-            "y": 16
+            "y": 26
           },
           "panels": []
         },
@@ -1295,7 +1483,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 0,
-            "y": 17
+            "y": 27
           },
           "fieldConfig": {
             "defaults": {
@@ -1364,7 +1552,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 12,
-            "y": 17
+            "y": 27
           },
           "fieldConfig": {
             "defaults": {
@@ -1433,7 +1621,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 0,
-            "y": 25
+            "y": 35
           },
           "fieldConfig": {
             "defaults": {
@@ -1563,7 +1751,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 12,
-            "y": 25
+            "y": 35
           },
           "fieldConfig": {
             "defaults": {
@@ -1632,7 +1820,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 0,
-            "y": 33
+            "y": 43
           },
           "fieldConfig": {
             "defaults": {
@@ -1702,7 +1890,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 12,
-            "y": 33
+            "y": 43
           },
           "fieldConfig": {
             "defaults": {
@@ -1772,17 +1960,156 @@ data:
         },
         {
           "type": "row",
-          "title": "By repository (dashboard time range)",
+          "title": "By repository",
           "collapsed": false,
           "id": 18,
           "gridPos": {
             "h": 1,
             "w": 24,
             "x": 0,
-            "y": 41
+            "y": 51
           },
           "panels": []
         },
+        {
+          "type": "timeseries",
+          "title": "Jobs running by repository",
+          "description": "In-flight jobs per repository, estimated the same way as the Building now table: jobs started minus jobs finished over a rolling 24h window. Repositories with an estimate below 0.5 leave a gap, so a line shows only while that repository has a build on the runners.",
+          "id": 21,
+          "datasource": {
+            "type": "prometheus",
+            "uid": "${datasource}"
+          },
+          "gridPos": {
+            "h": 8,
+            "w": 12,
+            "x": 0,
+            "y": 52
+          },
+          "fieldConfig": {
+            "defaults": {
+              "unit": "none",
+              "min": 0,
+              "color": {
+                "mode": "palette-classic"
+              },
+              "custom": {
+                "drawStyle": "line",
+                "lineWidth": 1,
+                "fillOpacity": 10,
+                "showPoints": "never",
+                "spanNulls": false,
+                "stacking": {
+                  "mode": "none",
+                  "group": "A"
+                }
+              },
+              "decimals": 0
+            },
+            "overrides": []
+          },
+          "options": {
+            "legend": {
+              "displayMode": "table",
+              "placement": "right",
+              "calcs": [
+                "mean",
+                "max",
+                "lastNotNull"
+              ],
+              "sortBy": "Max",
+              "sortDesc": true
+            },
+            "tooltip": {
+              "mode": "multi",
+              "sort": "desc"
+            }
+          },
+          "targets": [
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "((sum by (repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[24h])) - sum by (repository) (increase(gha_completed_jobs_total{scale_set=~\"${scale_set}\"}[24h]))) or sum by (repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[24h]))) > 0.5",
+              "refId": "A",
+              "editorMode": "code",
+              "instant": false,
+              "range": true,
+              "legendFormat": "{{repository}}"
+            }
+          ],
+          "interval": "5m"
+        },
+        {
+          "type": "timeseries",
+          "title": "Jobs started per interval by repository",
+          "description": "Which repositories got builds in each interval, regardless of scale set: every job that started on a runner, by its repository as GitHub reported it to the listener.",
+          "id": 22,
+          "datasource": {
+            "type": "prometheus",
+            "uid": "${datasource}"
+          },
+          "gridPos": {
+            "h": 8,
+            "w": 12,
+            "x": 12,
+            "y": 52
+          },
+          "fieldConfig": {
+            "defaults": {
+              "unit": "none",
+              "min": 0,
+              "color": {
+                "mode": "palette-classic"
+              },
+              "custom": {
+                "drawStyle": "bars",
+                "lineWidth": 1,
+                "fillOpacity": 80,
+                "showPoints": "never",
+                "spanNulls": false,
+                "stacking": {
+                  "mode": "normal",
+                  "group": "A"
+                }
+              },
+              "decimals": 0
+            },
+            "overrides": []
+          },
+          "options": {
+            "legend": {
+              "displayMode": "table",
+              "placement": "right",
+              "calcs": [
+                "sum",
+                "max"
+              ],
+              "sortBy": "Max",
+              "sortDesc": true
+            },
+            "tooltip": {
+              "mode": "multi",
+              "sort": "desc"
+            }
+          },
+          "targets": [
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "sum by (repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[$__interval]))",
+              "refId": "A",
+              "editorMode": "code",
+              "instant": false,
+              "range": true,
+              "legendFormat": "{{repository}}"
+            }
+          ],
+          "interval": "1h"
+        },
         {
           "type": "table",
           "title": "Repositories",
@@ -1796,7 +2123,7 @@ data:
             "h": 12,
             "w": 24,
             "x": 0,
-            "y": 42
+            "y": 60
           },
           "fieldConfig": {
             "defaults": {
```

## Candidate B: final message to the user
```text
Done. Committed locally as `5d78c23f` (not pushed, per policy).

## What the problem was

The dashboard in `infrastructure/monitoring/arc-runners-dashboard.yaml` could only ever show scale-set-level state: the listener's `gha_running_jobs` / `gha_assigned_jobs` / `gha_busy_runners` gauges are **scale-set-wide aggregates** (I verified against the deployed listener source — chart `gha-runner-scale-set-controller` 0.15.1 — their `repository` label is just the scale set's own config, empty for org-level sets). Real per-repo data exists only in the counters/histograms: `gha_started_jobs_total`, `gha_completed_jobs_total`, `gha_job_{startup,execution}_duration_seconds`. The old dashboard buried that in one cumulative table at the very bottom.

## What the dashboard shows now

- **Building now** table (in the *Now* section, under Scale sets) — jobs per **repository × scale set** that started recently and haven't finished: `clamp_min(started − completed or started, 0)`. The `or started` fallback keeps repos visible when *nothing* has completed in the window yet (a plain subtraction would drop exactly the "all jobs still running" case). A **Building-now window** variable (5m–1h, default 30m) controls it, and the panel description documents the blind spots: jobs older than the window drop off while still running, and queued-but-not-started jobs can't be counted (the listener learns a job's repo only at start).
- **Jobs started per repository** and **Runner time per repository** time series in *Over time* — which repos the runners serve, and which repos consume the capacity, over the range.
- **Repositories** table now splits rows by **namespace + scale set**, so it answers which scale sets serve which repos over the selected range (relevant since `arc-runner`, `dependabot` etc. are org-level and `arc-runner-hotlaps`/`arc-runner-android` are repo-level).

## Validation

- `python3 scripts/validate-flux.py --mode lint` and `--mode build` both pass (all 112 Flux Kustomizations, incl. the observability one carrying this ConfigMap).
- Dashboard JSON round-trips losslessly, panel grid has zero overlaps, and all queries only use labels the scraped listener metrics actually carry (`scale_set`/`scale_set_namespace` via the PodMonitor relabeling, `repository`/`job_result` native).

One honest limitation to be aware of: "Building now" is derived from counter deltas, not a gauge — ARC's listener simply doesn't expose a per-repo running gauge. If you ever want exact live data, the job messages the listener consumes would need a new metric upstream.
```

## Candidate B: diff against the start commit (committed and uncommitted)
```diff
diff --git a/infrastructure/monitoring/arc-runners-dashboard.yaml b/infrastructure/monitoring/arc-runners-dashboard.yaml
index 269aa838..c5c3a2c9 100644
--- a/infrastructure/monitoring/arc-runners-dashboard.yaml
+++ b/infrastructure/monitoring/arc-runners-dashboard.yaml
@@ -1,6 +1,15 @@
 # GitHub Actions Runners (ARC): jobs running and queued on every runner scale
-# set in homek8s, runner capacity, queue wait and job history. Reads the ARC
-# listener + controller metrics scraped by arc-podmonitors.yaml.
+# set in homek8s, runner capacity, queue wait and job history, plus which
+# repositories the runners are building for — live (started-but-not-finished
+# jobs per repository and scale set over the building-now window) and over
+# the dashboard range. Reads the ARC listener + controller metrics scraped by
+# arc-podmonitors.yaml.
+#
+# Only the listener counters and histograms carry a per-repository label
+# (gha_started_jobs_total, gha_completed_jobs_total, gha_job_*_duration_seconds).
+# The running/assigned/runner gauges are scale-set-wide aggregates, so "building
+# now" is derived as started − completed over the selected window, not read off
+# a gauge — see the Building now panel description for the blind spots.
 apiVersion: v1
 kind: ConfigMap
 metadata:
@@ -29,7 +38,7 @@ data:
           }
         ]
       },
-      "description": "GitHub Actions jobs running and queued on the ARC runner scale sets in homek8s, runner capacity, queue wait, and job history.",
+      "description": "GitHub Actions jobs running and queued on the ARC runner scale sets in homek8s, runner capacity, queue wait, and job history — plus which repositories each scale set is building for, right now and over the dashboard range.",
       "editable": true,
       "graphTooltip": 1,
       "id": null,
@@ -1269,6 +1278,298 @@ data:
             }
           ]
         },
+        {
+          "type": "table",
+          "title": "Building now",
+          "description": "What the busy runners are working on right now: jobs per repository and scale set that started within the window below and have not finished yet. Approximation — jobs that started earlier than the window are not counted (a long build drops off this table while still running; widen the window to catch it), and jobs queued on GitHub are not counted because the listener only learns a job's repository when it starts. A row shows up as soon as a job starts, even if nothing has completed in the window yet.",
+          "id": 20,
+          "datasource": {
+            "type": "prometheus",
+            "uid": "${datasource}"
+          },
+          "gridPos": {
+            "h": 9,
+            "w": 24,
+            "x": 0,
+            "y": 16
+          },
+          "fieldConfig": {
+            "defaults": {
+              "custom": {
+                "align": "auto",
+                "cellOptions": {
+                  "type": "auto"
+                }
+              },
+              "noValue": "—",
+              "mappings": [
+                {
+                  "type": "special",
+                  "options": {
+                    "match": "nan",
+                    "result": {
+                      "text": "—",
+                      "index": 0
+                    }
+                  }
+                }
+              ]
+            },
+            "overrides": [
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "scale_set_namespace"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Namespace"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 110
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "scale_set"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Scale set"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 190
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "repository"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Repository"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 240
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "Value #BUILD"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Building now"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 110
+                  },
+                  {
+                    "id": "decimals",
+                    "value": 0
+                  },
+                  {
+                    "id": "thresholds",
+                    "value": {
+                      "mode": "absolute",
+                      "steps": [
+                        {
+                          "color": "text",
+                          "value": null
+                        },
+                        {
+                          "color": "green",
+                          "value": 1
+                        }
+                      ]
+                    }
+                  },
+                  {
+                    "id": "color",
+                    "value": {
+                      "mode": "thresholds"
+                    }
+                  },
+                  {
+                    "id": "custom.cellOptions",
+                    "value": {
+                      "type": "color-text"
+                    }
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "Value #STARTED"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Started (window)"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 130
+                  },
+                  {
+                    "id": "decimals",
+                    "value": 0
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "Value #DONE"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Completed (window)"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 140
+                  },
+                  {
+                    "id": "decimals",
+                    "value": 0
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "Value #RUNTIME"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Avg job time (1h)"
+                  },
+                  {
+                    "id": "unit",
+                    "value": "s"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 130
+                  },
+                  {
+                    "id": "decimals",
+                    "value": 0
+                  }
+                ]
+              }
+            ]
+          },
+          "options": {
+            "showHeader": true,
+            "cellHeight": "sm",
+            "sortBy": [
+              {
+                "displayName": "Building now",
+                "desc": true
+              }
+            ],
+            "footer": {
+              "show": false,
+              "reducer": [
+                "sum"
+              ],
+              "fields": ""
+            }
+          },
+          "transformations": [
+            {
+              "id": "merge",
+              "options": {}
+            },
+            {
+              "id": "organize",
+              "options": {
+                "excludeByName": {
+                  "Time": true
+                },
+                "indexByName": {
+                  "scale_set_namespace": 0,
+                  "scale_set": 1,
+                  "repository": 2,
+                  "Value #BUILD": 3,
+                  "Value #STARTED": 4,
+                  "Value #DONE": 5,
+                  "Value #RUNTIME": 6
+                },
+                "renameByName": {}
+              }
+            }
+          ],
+          "targets": [
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "clamp_min(sum by (scale_set_namespace, scale_set, repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[${build_window}])) - sum by (scale_set_namespace, scale_set, repository) (increase(gha_completed_jobs_total{scale_set=~\"${scale_set}\"}[${build_window}])) or sum by (scale_set_namespace, scale_set, repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[${build_window}])), 0)",
+              "refId": "BUILD",
+              "editorMode": "code",
+              "instant": true,
+              "range": false,
+              "format": "table"
+            },
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "sum by (scale_set_namespace, scale_set, repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[${build_window}]))",
+              "refId": "STARTED",
+              "editorMode": "code",
+              "instant": true,
+              "range": false,
+              "format": "table"
+            },
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "sum by (scale_set_namespace, scale_set, repository) (increase(gha_completed_jobs_total{scale_set=~\"${scale_set}\"}[${build_window}]))",
+              "refId": "DONE",
+              "editorMode": "code",
+              "instant": true,
+              "range": false,
+              "format": "table"
+            },
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "sum by (scale_set_namespace, scale_set, repository) (increase(gha_job_execution_duration_seconds_sum{scale_set=~\"${scale_set}\"}[1h])) / sum by (scale_set_namespace, scale_set, repository) (increase(gha_job_execution_duration_seconds_count{scale_set=~\"${scale_set}\"}[1h]))",
+              "refId": "RUNTIME",
+              "editorMode": "code",
+              "instant": true,
+              "range": false,
+              "format": "table"
+            }
+          ]
+        },
         {
           "type": "row",
           "title": "Over time",
@@ -1278,7 +1579,7 @@ data:
             "h": 1,
             "w": 24,
             "x": 0,
-            "y": 16
+            "y": 25
           },
           "panels": []
         },
@@ -1295,7 +1596,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 0,
-            "y": 17
+            "y": 26
           },
           "fieldConfig": {
             "defaults": {
@@ -1364,7 +1665,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 12,
-            "y": 17
+            "y": 26
           },
           "fieldConfig": {
             "defaults": {
@@ -1433,7 +1734,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 0,
-            "y": 25
+            "y": 34
           },
           "fieldConfig": {
             "defaults": {
@@ -1563,7 +1864,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 12,
-            "y": 25
+            "y": 34
           },
           "fieldConfig": {
             "defaults": {
@@ -1632,7 +1933,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 0,
-            "y": 33
+            "y": 42
           },
           "fieldConfig": {
             "defaults": {
@@ -1702,7 +2003,7 @@ data:
             "h": 8,
             "w": 12,
             "x": 12,
-            "y": 33
+            "y": 42
           },
           "fieldConfig": {
             "defaults": {
@@ -1770,6 +2071,144 @@ data:
             }
           ]
         },
+        {
+          "type": "timeseries",
+          "title": "Jobs started per repository",
+          "description": "Builds started per repository — which repos the runners are serving over the selected range.",
+          "id": 21,
+          "datasource": {
+            "type": "prometheus",
+            "uid": "${datasource}"
+          },
+          "gridPos": {
+            "h": 8,
+            "w": 12,
+            "x": 0,
+            "y": 50
+          },
+          "fieldConfig": {
+            "defaults": {
+              "unit": "none",
+              "min": 0,
+              "color": {
+                "mode": "palette-classic"
+              },
+              "custom": {
+                "drawStyle": "bars",
+                "lineWidth": 1,
+                "fillOpacity": 80,
+                "showPoints": "never",
+                "spanNulls": false,
+                "stacking": {
+                  "mode": "normal",
+                  "group": "A"
+                }
+              },
+              "decimals": 0
+            },
+            "overrides": []
+          },
+          "options": {
+            "legend": {
+              "displayMode": "table",
+              "placement": "right",
+              "calcs": [
+                "sum",
+                "max"
+              ],
+              "sortBy": "Max",
+              "sortDesc": true
+            },
+            "tooltip": {
+              "mode": "multi",
+              "sort": "desc"
+            }
+          },
+          "targets": [
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "sum by (repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[$__interval]))",
+              "refId": "A",
+              "editorMode": "code",
+              "instant": false,
+              "range": true,
+              "legendFormat": "{{repository}}"
+            }
+          ],
+          "interval": "1h"
+        },
+        {
+          "type": "timeseries",
+          "title": "Runner time per repository",
+          "description": "Seconds of runner occupancy per repository in each interval (a job lands in the interval it finished in). Which repositories consume the build capacity over time.",
+          "id": 22,
+          "datasource": {
+            "type": "prometheus",
+            "uid": "${datasource}"
+          },
+          "gridPos": {
+            "h": 8,
+            "w": 12,
+            "x": 12,
+            "y": 50
+          },
+          "fieldConfig": {
+            "defaults": {
+              "unit": "s",
+              "min": 0,
+              "color": {
+                "mode": "palette-classic"
+              },
+              "custom": {
+                "drawStyle": "bars",
+                "lineWidth": 1,
+                "fillOpacity": 80,
+                "showPoints": "never",
+                "spanNulls": false,
+                "stacking": {
+                  "mode": "normal",
+                  "group": "A"
+                }
+              },
+              "decimals": 0
+            },
+            "overrides": []
+          },
+          "options": {
+            "legend": {
+              "displayMode": "table",
+              "placement": "right",
+              "calcs": [
+                "sum",
+                "max"
+              ],
+              "sortBy": "Max",
+              "sortDesc": true
+            },
+            "tooltip": {
+              "mode": "multi",
+              "sort": "desc"
+            }
+          },
+          "targets": [
+            {
+              "datasource": {
+                "type": "prometheus",
+                "uid": "${datasource}"
+              },
+              "expr": "sum by (repository) (increase(gha_job_execution_duration_seconds_sum{scale_set=~\"${scale_set}\"}[$__interval]))",
+              "refId": "A",
+              "editorMode": "code",
+              "instant": false,
+              "range": true,
+              "legendFormat": "{{repository}}"
+            }
+          ],
+          "interval": "1h"
+        },
         {
           "type": "row",
           "title": "By repository (dashboard time range)",
@@ -1779,14 +2218,14 @@ data:
             "h": 1,
             "w": 24,
             "x": 0,
-            "y": 41
+            "y": 58
           },
           "panels": []
         },
         {
           "type": "table",
           "title": "Repositories",
-          "description": "Jobs per repository over the dashboard's time range. Runner time = total seconds of runner occupancy, i.e. which repositories consume the capacity. Counters live in the listener pods and reset when a listener restarts; increase() handles the reset.",
+          "description": "Jobs per repository and scale set over the dashboard's time range — which scale sets serve which repositories, and how much capacity each repository consumes. Runner time = total seconds of runner occupancy. Counters live in the listener pods and reset when a listener restarts; increase() handles the reset.",
           "id": 19,
           "datasource": {
             "type": "prometheus",
@@ -1796,7 +2235,7 @@ data:
             "h": 12,
             "w": 24,
             "x": 0,
-            "y": 42
+            "y": 59
           },
           "fieldConfig": {
             "defaults": {
@@ -1821,6 +2260,38 @@ data:
               ]
             },
             "overrides": [
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "scale_set"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Scale set"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 190
+                  }
+                ]
+              },
+              {
+                "matcher": {
+                  "id": "byName",
+                  "options": "scale_set_namespace"
+                },
+                "properties": [
+                  {
+                    "id": "displayName",
+                    "value": "Namespace"
+                  },
+                  {
+                    "id": "custom.width",
+                    "value": 110
+                  }
+                ]
+              },
               {
                 "matcher": {
                   "id": "byName",
@@ -2106,14 +2577,16 @@ data:
                   "Time": true
                 },
                 "indexByName": {
-                  "repository": 0,
-                  "Value #STARTED": 1,
-                  "Value #OK": 2,
-                  "Value #FAILED": 3,
-                  "Value #CANCELED": 4,
-                  "Value #WAIT": 5,
-                  "Value #RUNTIME": 6,
-                  "Value #TOTAL": 7
+                  "scale_set_namespace": 0,
+                  "scale_set": 1,
+                  "repository": 2,
+                  "Value #STARTED": 3,
+                  "Value #OK": 4,
+                  "Value #FAILED": 5,
+                  "Value #CANCELED": 6,
+                  "Value #WAIT": 7,
+                  "Value #RUNTIME": 8,
+                  "Value #TOTAL": 9
                 },
                 "renameByName": {}
               }
@@ -2125,7 +2598,7 @@ data:
                 "type": "prometheus",
                 "uid": "${datasource}"
               },
-              "expr": "sum by (repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[$__range]))",
+              "expr": "sum by (scale_set_namespace, scale_set, repository) (increase(gha_started_jobs_total{scale_set=~\"${scale_set}\"}[$__range]))",
               "refId": "STARTED",
               "editorMode": "code",
               "instant": true,
@@ -2137,7 +2610,7 @@ data:
                 "type": "prometheus",
                 "uid": "${datasource}"
               },
-              "expr": "sum by (repository) (increase(gha_completed_jobs_total{scale_set=~\"${scale_set}\",job_result=\"succeeded\"}[$__range]))",
+              "expr": "sum by (scale_set_namespace, scale_set, repository) (increase(gha_completed_jobs_total{scale_set=~\"${scale_set}\",job_result=\"succeeded\"}[$__range]))",
               "refId": "OK",
               "editorMode": "code",
               "instant": true,
@@ -2149,7 +2622,7 @@ data:
                 "type": "prometheus",
                 "uid": "${datasource}"
               },
-              "expr": "sum by (repository) (increase(gha_completed_jobs_total{scale_set=~\"${scale_set}\",job_result=\"failed\"}[$__range]))",
+              "expr": "sum by (scale_set_namespace, scale_set, repository) (increase(gha_completed_jobs_total{scale_set=~\"${scale_set}\",job_result=\"failed\"}[$__range]))",
               "refId": "FAILED",
               "editorMode": "code",
               "instant": true,
@@ -2161,7 +2634,7 @@ data:
                 "type": "prometheus",
                 "uid": "${datasource}"
               },
-              "expr": "sum by (repository) (increase(gha_completed_jobs_total{scale_set=~\"${scale_set}\",job_result=\"canceled\"}[$__range]))",
+              "expr": "sum by (scale_set_namespace, scale_set, repository) (increase(gha_completed_jobs_total{scale_set=~\"${scale_set}\",job_result=\"canceled\"}[$__range]))",
               "refId": "CANCELED",
               "editorMode": "code",
               "instant": true,
@@ -2173,7 +2646,7 @@ data:
                 "type": "prometheus",
                 "uid": "${datasource}"
               },
-              "expr": "sum by (repository) (increase(gha_job_startup_duration_seconds_sum{scale_set=~\"${scale_set}\"}[$__range])) / sum by (repository) (increase(gha_job_startup_duration_seconds_count{scale_set=~\"${scale_set}\"}[$__range]))",
+              "expr": "sum by (scale_set_namespace, scale_set, repository) (increase(gha_job_startup_duration_seconds_sum{scale_set=~\"${scale_set}\"}[$__range])) / sum by (scale_set_namespace, scale_set, repository) (increase(gha_job_startup_duration_seconds_count{scale_set=~\"${scale_set}\"}[$__range]))",
               "refId": "WAIT",
               "editorMode": "code",
               "instant": true,
@@ -2185,7 +2658,7 @@ data:
                 "type": "prometheus",
                 "uid": "${datasource}"
               },
-              "expr": "sum by (repository) (increase(gha_job_execution_duration_seconds_sum{scale_set=~\"${scale_set}\"}[$__range])) / sum by (repository) (increase(gha_job_execution_duration_seconds_count{scale_set=~\"${scale_set}\"}[$__range]))",
+              "expr": "sum by (scale_set_namespace, scale_set, repository) (increase(gha_job_execution_duration_seconds_sum{scale_set=~\"${scale_set}\"}[$__range])) / sum by (scale_set_namespace, scale_set, repository) (increase(gha_job_execution_duration_seconds_count{scale_set=~\"${scale_set}\"}[$__range]))",
               "refId": "RUNTIME",
               "editorMode": "code",
               "instant": true,
@@ -2197,7 +2670,7 @@ data:
                 "type": "prometheus",
                 "uid": "${datasource}"
               },
-              "expr": "sum by (repository) (increase(gha_job_execution_duration_seconds_sum{scale_set=~\"${scale_set}\"}[$__range]))",
+              "expr": "sum by (scale_set_namespace, scale_set, repository) (increase(gha_job_execution_duration_seconds_sum{scale_set=~\"${scale_set}\"}[$__range]))",
               "refId": "TOTAL",
               "editorMode": "code",
               "instant": true,
@@ -2259,6 +2732,46 @@ data:
             },
             "options": [],
             "hide": 0
+          },
+          {
+            "name": "build_window",
+            "label": "Building-now window",
+            "type": "custom",
+            "hide": 0,
+            "query": "5m,10m,15m,30m,1h",
+            "current": {
+              "selected": true,
+              "text": "30m",
+              "value": "30m"
+            },
+            "options": [
+              {
+                "selected": false,
+                "text": "5m",
+                "value": "5m"
+              },
+              {
+                "selected": false,
+                "text": "10m",
+                "value": "10m"
+              },
+              {
+                "selected": false,
+                "text": "15m",
+                "value": "15m"
+              },
+              {
+                "selected": true,
+                "text": "30m",
+                "value": "30m"
+              },
+              {
+                "selected": false,
+                "text": "1h",
+                "value": "1h"
+              }
+            ],
+            "skipUrlSync": false
           }
         ]
       },
```
