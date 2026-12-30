#!/usr/bin/env bash
# =====================================================================
#  Start QuPath with the shared default preferences and PyTorch settings.
#  Linux replacement for the Windows start script (.bat).
#  Started automatically by the JupyterLab QuPath proxy.
#  All variables are set here (like `set` in the .bat), not in the image ENV.
# =====================================================================
set -uo pipefail

# ---- Paths (like QUPATH_DIR / QUPATH_EXE / PREF_XML in the .bat) ----
QUPATH_DIR=/opt/QuPath
QUPATH_BIN="${QUPATH_DIR}/bin/QuPath"
PREFS_DIR=/opt/qupath-prefs
JAVA_BIN="${JAVA_HOME:-/usr}/bin/java"
BASE_PYTHON=/opt/conda/bin/python

# ---- Prefs node (like PREF_NODE in the .bat) ----
# Read from QuPath.cfg, where the Dockerfile wrote -Dqupath.prefs.name
PREF_NODE="$(grep -oh 'qupath.prefs.name=[^ ]*' "${QUPATH_DIR}"/lib/app/*.cfg 2>/dev/null | head -n1 | cut -d= -f2)"
PREF_NODE="${PREF_NODE:-qupath-0.7}"

# ---- Preference import mode ----
#   once   = import on the user's first start; later user changes are kept
#   always = re-apply prefs.xml on every start (like the Windows script)
#   never  = skip the import
IMPORT_MODE=once
# Bump to push an updated prefs.xml to all users, even in "once" mode
PREFS_REVISION=1
STATE_DIR="${HOME}/.local/state/qupath"
MARKER="${STATE_DIR}/prefs-imported-${PREF_NODE}-r${PREFS_REVISION}"

# ---- PyTorch for QuPath's Deep Java Library (DJL) ----
# Like PYTORCH_VERSION / PYTORCH_FLAVOR / PYTORCH_LIBRARY_PATH in the .bat,
# read from the torch installed in the base env (no need to edit here).
# importlib.metadata / find_spec do not import torch, so this is fast.
# LD_LIBRARY_PATH is deliberately NOT changed: it would be inherited by the
# Cellpose subprocess and make it load the base env's torch libraries.
PYTORCH_VERSION="" PYTORCH_FLAVOR="" PYTORCH_LIBRARY_PATH=""
read -r PYTORCH_VERSION PYTORCH_FLAVOR PYTORCH_LIBRARY_PATH < <(
    "${BASE_PYTHON}" -c "import importlib.metadata as m, importlib.util as u, os
v, _, f = m.version('torch').partition('+')
print(v, f or 'cpu', os.path.join(os.path.dirname(u.find_spec('torch').origin), 'lib'))" 2>/dev/null
)
if [ -n "${PYTORCH_LIBRARY_PATH}" ] && [ -d "${PYTORCH_LIBRARY_PATH}" ]; then
    export PYTORCH_VERSION PYTORCH_FLAVOR PYTORCH_LIBRARY_PATH
else
    echo "WARNING: torch not found in the base env; QuPath's DJL/PyTorch features won't work." >&2
    unset PYTORCH_VERSION PYTORCH_FLAVOR PYTORCH_LIBRARY_PATH
fi

# DJL cache (like ENGINE_CACHE_DIR in the .bat); in the user's home,
# because /opt/QuPath is read-only for users
export ENGINE_CACHE_DIR="${HOME}/.djl.ai"

# ---- Parallelism (.bat used a fixed 16) ----
# Uses the container's CPU limit (Kubernetes/cgroups), not all host CPUs
cpu_limit() {
    local quota period
    if [ -r /sys/fs/cgroup/cpu.max ]; then                      # cgroup v2
        read -r quota period < /sys/fs/cgroup/cpu.max
    elif [ -r /sys/fs/cgroup/cpu/cpu.cfs_quota_us ]; then       # cgroup v1
        quota="$(cat /sys/fs/cgroup/cpu/cpu.cfs_quota_us)"
        period="$(cat /sys/fs/cgroup/cpu/cpu.cfs_period_us)"
    fi
    if [[ "${quota:-max}" =~ ^[0-9]+$ ]] && [ "${quota}" -gt 0 ]; then
        echo $(( (quota + period - 1) / period ))               # round up
    else
        nproc
    fi
}
THREADS="$(cpu_limit)"
[ "${THREADS}" -gt "$(nproc)" ] && THREADS="$(nproc)"
[ "${THREADS}" -lt 1 ] && THREADS=1

# ---- Import preferences for the current user ----
# On failure: warn, but still start QuPath with the user's existing settings
import_prefs() {
    local tmp
    if ! "${JAVA_BIN}" -version >/dev/null 2>&1; then
        echo "WARNING: Java not found at ${JAVA_BIN}; skipping preference import." >&2
        return
    fi
    tmp="$(mktemp --suffix=.xml)"
    # Fill in this user's values
    sed -e "s|@HOME@|${HOME}|g" -e "s|@USER@|$(id -un)|g" \
        "${PREFS_DIR}/prefs.xml" > "${tmp}"

    if "${JAVA_BIN}" -Djava.util.prefs.systemRoot="${HOME}/.java" \
            -cp "${PREFS_DIR}" ImportJavaPrefs "${tmp}"; then
        mkdir -p "${STATE_DIR}" && touch "${MARKER}"
    else
        echo "WARNING: Failed to import QuPath preferences (check prefs.xml)." >&2
    fi
    rm -f "${tmp}"
}

case "${IMPORT_MODE}" in
    always) echo "Importing QuPath preferences..."; import_prefs ;;
    once)   [ -f "${MARKER}" ] || { echo "Importing QuPath preferences (first start)..."; import_prefs; } ;;
    never)  ;;
    *)      echo "WARNING: unknown IMPORT_MODE=${IMPORT_MODE}; skipping import." >&2 ;;
esac

# Folders referenced in prefs.xml (QuPath user directory, model folder)
mkdir -p "${HOME}/QuPath/models/instanseg"

# ---- JVM options (like the -D... options after the .exe in the .bat) ----
# -Dqupath.prefs.name is already in QuPath.cfg.
# systemRoot avoids warnings about /etc/.java not being writable.
export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:-} \
-Djava.net.useSystemProxies=true \
-Djava.util.concurrent.ForkJoinPool.common.parallelism=${THREADS} \
-Dqupath.parallelism=${THREADS} \
-Djava.util.prefs.systemRoot=${HOME}/.java"

echo "Starting QuPath (node ${PREF_NODE}, torch ${PYTORCH_VERSION:-none}/${PYTORCH_FLAVOR:-none}, ${THREADS} threads)..."
exec "${QUPATH_BIN}" "$@"