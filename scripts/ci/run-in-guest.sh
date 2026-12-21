#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 3 || ! $3 =~ ^[a-f0-9]{40}$ ]]; then
    printf 'Usage: bash %s CHECKOUT PYTHON_VENV FULL_COMMIT_SHA\n' "$0" >&2
    exit 2
fi

checkout=$(realpath "$1")
venv=$(realpath "$2")
revision=$3
test "$(git -C "$checkout" rev-parse HEAD)" = "$revision"
python_minor=$(/usr/bin/python3 -I -S -c 'import sys; print(f"python{sys.version_info.major}.{sys.version_info.minor}")')
packages="$venv/lib/$python_minor/site-packages"
test -f "$venv/pyvenv.cfg" && test -d "$packages"
[[ "$(realpath "$packages")" == "$venv/"* ]]

stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
git -C "$checkout" archive "$revision" | tar -xf - -C "$stage"

printf 'TokenSqueeze test revision %s\n' "$revision"
bwrap --unshare-all --new-session --die-with-parent --cap-drop ALL --clearenv \
    --ro-bind /usr /usr --ro-bind-try /lib /lib --ro-bind-try /lib64 /lib64 \
    --proc /proc --dev /dev --tmpfs /tmp \
    --ro-bind "$stage" /src --ro-bind "$packages" /dependencies \
    --chdir /src --setenv PATH /usr/bin:/bin --setenv HOME /tmp --setenv LANG C.UTF-8 \
    /usr/bin/python3 -I -S -B - <<'PY'
import os
from pathlib import Path
import runpy
import socket
import sys

if {name for _, name in socket.if_nameindex()} != {'lo'}:
    raise SystemExit('The test process must have only loopback networking')
if Path('/workspace').exists() or Path('/var/run/docker.sock').exists():
    raise SystemExit('The test process can see a host workspace or Docker socket')
if not os.statvfs('/src').f_flag & os.ST_RDONLY:
    raise SystemExit('The public source snapshot must be mounted read-only')
sys.path.append('/dependencies')
print('Isolation preflight passed. Loopback and read-only source verified.', flush=True)
runpy.run_path('/src/scripts/ci/run-offline-tests.py', run_name='__main__')
PY
