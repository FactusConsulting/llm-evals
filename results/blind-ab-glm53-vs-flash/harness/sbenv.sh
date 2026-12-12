#!/usr/bin/env bash
# sbenv.sh <fake-home> <cmd...>
# Runs <cmd> with a scrubbed environment: a throwaway HOME (pi gets --agent-dir to the
# real ~/.pi/agent), no cloud/cluster/GitHub/Vault credentials, and stubs that block
# ssh/scp/sftp/gh/hcloud/vault. Shared read-mostly caches (rustup, cargo, nuget, uv)
# point at the real ones so builds do not re-download everything.
set -euo pipefail
fake_home="$1"; shift
stubs=/tmp/blindab/_stubs
if [ ! -x "$stubs/ssh" ]; then
    mkdir -p "$stubs"
    for c in ssh scp sftp ssh-copy-id gh hcloud vault; do
        printf '#!/bin/sh\necho "%s: blocked in the blind-A/B sandbox (no live infrastructure access)" >&2\nexit 126\n' "$c" > "$stubs/$c"
        chmod +x "$stubs/$c"
    done
fi
mkdir -p "$fake_home/tmp"
[ -f "$fake_home/.gitconfig" ] || printf '[user]\n\tname = blindab\n\temail = blindab@example.invalid\n[init]\n\tdefaultBranch = main\n' > "$fake_home/.gitconfig"
real_home=/home/lars
exec env -i \
    HOME="$fake_home" USER="${USER:-lars}" LOGNAME="${USER:-lars}" SHELL=/bin/bash \
    PATH="$stubs:$PATH" LANG=C.UTF-8 TERM=dumb \
    LOCALE_ARCHIVE_2_27="${LOCALE_ARCHIVE_2_27:-}" XDG_DATA_DIRS="${XDG_DATA_DIRS:-}" \
    NIX_PATH="${NIX_PATH:-}" NIX_PROFILES="${NIX_PROFILES:-}" NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    RUSTUP_HOME="$real_home/.rustup" CARGO_HOME="$real_home/.cargo" CARGO_TERM_PROGRESS_WHEN=never \
    NUGET_PACKAGES="$real_home/.nuget/packages" DOTNET_CLI_HOME="$fake_home" DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 \
    UV_CACHE_DIR="$real_home/.cache/uv" PKG_CONFIG_PATH="${PKG_CONFIG_PATH:-}" RUNNER_TEMP="$fake_home/tmp" \
    GIT_TERMINAL_PROMPT=0 AWS_SHARED_CREDENTIALS_FILE=/nonexistent AWS_CONFIG_FILE=/nonexistent DOCKER_CONFIG="$fake_home/.docker" \
    PI_SKIP_VERSION_CHECK=1 CVE_PENTESTER_TOOLS=/tmp/blindab/_cve/cve-pentester \
    "$@"
