# Replace base image with your prefereed-base image

FROM jupyterhub/base

USER root:root

# =====================================================================
#  TOOL VERSIONS: edit here, or override with --build-arg NAME=value
# =====================================================================

# ---- Java (python-javabridge / Bio-Formats in CellProfiler) ----
ARG JAVA_VERSION=21

# ---- CellProfiler environment (conda env "cellprofiler") ----
ARG CP_PYTHON_VERSION=3.9
ARG CELLPROFILER_VERSION=4.2.8

# ---- CellProfiler plugins ----
# Branch or tag of CellProfiler-plugins (e.g. master, or a release tag)
ARG CP_PLUGINS_REF=master
# Plugin extras
ARG CP_PLUGINS_EXTRAS=cellpose,stardist,omnipose

# ---- Cellpose ----
ARG CELLPOSE_VERSION=3.1.1.2

# ---- PyTorch  ----
# CUDA build options: cu118 | cu121 | cu124 | cpu
ARG TORCH_VERSION=2.7.1
ARG TORCHVISION_VERSION=0.22.1
ARG TORCH_CUDA=cu128

# ---- Python build tooling and pinned packages ----
ARG PIP_VERSION=26.0
ARG SETUPTOOLS_VERSION=80.9.0
ARG JPYPE_VERSION=1.4.1
ARG WXPYTHON_VERSION=4.2.0

# ---- OMERO / zeroc-ice (needed by ezomero → omero-py) ----
# Check available files: https://github.com/glencoesoftware/zeroc-ice-py-linux-x86_64/releases
ARG ZEROC_ICE_VERSION=3.6.5
ARG ZEROC_ICE_RELEASE=20240202
ARG ZEROC_ICE_WHEEL=zeroc_ice-${ZEROC_ICE_VERSION}-cp39-cp39-manylinux_2_28_x86_64.whl
ARG DEBIAN_FRONTEND=noninteractive


LABEL org.opencontainers.image.version="base-${VERSION}_cellprofiler-${CELLPROFILER_VERSION}_cellpose-${CELLPOSE_VERSION}"

# ------------------------------------------------------------
# System packages
# ------------------------------------------------------------
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates curl wget git openssh-client \
        xvfb xauth \
        libgl1 libegl1 libglu1-mesa libglut3.12 \
        libglib2.0-0t64 libgtk-3-0t64 libwebkit2gtk-4.1-0 libnotify4 libsdl2-2.0-0 \
        libpulse-mainloop-glib0 libnss3 libasound2t64 libsm6 \
        libxcb-cursor0 libxcb-xinerama0 libxkbcommon-x11-0 qt5dxcb-plugin \
        libxml2 libblosc1 libmysqlclient21 \
        openjdk-${JAVA_VERSION}-jre-headless \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------
# Set PATH and ENV
# - torch pip wheels bundle the CUDA runtime.
# - CP_PYTHON / CP_PIP: shortcuts to the CellProfiler env,
#   used instead of `conda run -n cellprofiler ...`
# -----------------------------------------------------------
ENV JAVA_HOME=/usr/lib/jvm/java-${JAVA_VERSION}-openjdk-amd64 \
    PATH=/opt/conda/bin:$PATH \
    CP_PYTHON=/opt/conda/envs/cellprofiler/bin/python \
    CP_PIP=/opt/conda/envs/cellprofiler/bin/pip

# --------------------------------------------------------------
# CellProfiler Environment (Python 3.9)
# --------------------------------------------------------------
RUN conda create -n cellprofiler -y -c conda-forge \
        python=${CP_PYTHON_VERSION} \
        "wxpython=${WXPYTHON_VERSION}" python-javabridge typing_extensions \
        mysqlclient jupyterlab_widgets ipywidgets ipykernel && \
    conda clean -afy

# --------------------------------------------------------------
# Pinned pip + PyTorch
# --------------------------------------------------------------
RUN ${CP_PYTHON} -m pip install --no-cache-dir pip==${PIP_VERSION} wheel && \
    ${CP_PIP} install --no-cache-dir \
        torch==${TORCH_VERSION} torchvision==${TORCHVISION_VERSION} \
        --index-url https://download.pytorch.org/whl/${TORCH_CUDA}

# --------------------------------------------------------------
# Python packages (Cellpose, OMERO, BIA tools, jpype, setuptools)
# --------------------------------------------------------------
RUN ${CP_PIP} install --no-cache-dir \
        https://github.com/glencoesoftware/zeroc-ice-py-linux-x86_64/releases/download/${ZEROC_ICE_RELEASE}/${ZEROC_ICE_WHEEL} && \
    ${CP_PIP} install --no-cache-dir \
        numpy centrosome "cellpose[gui]==${CELLPOSE_VERSION}" \
        ezomero bia-bob stackview pyclesperanto \
        jpype1==${JPYPE_VERSION} \
        setuptools==${SETUPTOOLS_VERSION}

# --------------------------------------------------------------
# CellProfiler 
# --------------------------------------------------------------
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        build-essential pkg-config libmysqlclient-dev && \
    git clone --depth 1 --branch v${CELLPROFILER_VERSION} \
        https://github.com/CellProfiler/CellProfiler.git /tmp/CellProfiler && \
    ${CP_PIP} install --no-cache-dir --no-build-isolation /tmp/CellProfiler && \
    apt-get purge -y --auto-remove build-essential pkg-config libmysqlclient-dev && \
    rm -rf /var/lib/apt/lists/* /tmp/CellProfiler

# --------------------------------------------------------------
# CellProfiler plugins
# --------------------------------------------------------------
WORKDIR /opt/CellProfiler-plugins
RUN --mount=type=bind,source=config,target=/tmp/config \
    git clone --depth 1 --branch ${CP_PLUGINS_REF} \
        https://github.com/CellProfiler/CellProfiler-plugins.git . && \
    rm -rf .git && \
    ${CP_PIP} install --no-cache-dir -e ".[${CP_PLUGINS_EXTRAS}]" && \
    rm -f \
        active_plugins/runvista2d.py \
        active_plugins/runilastik.py \
        active_plugins/runimagejscript.py \
        unmaintained_plugins/CellProfiler3/runimagej.py \
        unmaintained_plugins/CellProfiler4_autoconverted/runimagej.py && \
    ${CP_PYTHON} /tmp/config/patch_runcellpose.py

# --------------------------------------------------------------
# Sanity check: fails the build early if something is broken
# --------------------------------------------------------------
RUN ${CP_PYTHON} -c "import wx, javabridge, cellprofiler_core, cellpose, torch; \
print('wx', wx.__version__, '| torch', torch.__version__)" && \
    { ${CP_PIP} check || true; } && \
    ${CP_PIP} show cellpose | grep -i '^version' && \
    find /opt/conda -type d -name "__pycache__" -prune -exec rm -rf {} +

# --------------------------------------------------------------
# Download Cellpose models
# --------------------------------------------------------------
RUN --mount=type=bind,source=config,target=/tmp/config \
    ${CP_PYTHON} /tmp/config/download_cellpose_models.py && \
    rm -rf /root/.cache/pip

# --------------------------------------------------------------
# Jupyter kernel for the CellProfiler env
# --------------------------------------------------------------
RUN ${CP_PYTHON} -m ipykernel install \
        --name cellprofiler \
        --display-name "Python CellProfiler_v4"

# --------------------------------------------------------------
# Config files
# --------------------------------------------------------------
COPY ./config/CellProfilerLocal.cfg /tmp/

# ----------------------------------------------------------------
# JupyterLab proxies
# ----------------------------------------------------------------
RUN --mount=type=bind,source=proxies,target=/tmp/proxies,rw \
    python -m pip install --no-cache-dir \
        "notebook>=5" \
        /tmp/proxies/jupyter_cellprofiler_proxy \
        /tmp/proxies/jupyter_cellpose_proxy && \
    rm -rf /root/.cache

WORKDIR /usr/local/src
