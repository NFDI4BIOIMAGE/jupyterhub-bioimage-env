FROM jupyterhub/base

ENV LD_LIBRARY_PATH=/usr/lib:$LD_LIBRARY_PATH 
USER root:root

# =====================================================================
#  TOOL VERSIONS: edit here, or override with --build-arg NAME=value
# =====================================================================

# ---- Java ----
ARG JAVA_VERSION=21

# ---- Cellpose (own conda env, Python 3.10) ----
ARG CELLPOSE_PYTHON_VERSION=3.10
ARG CELLPOSE_VERSION=3.1.1.2

# ---- PyTorch for the Cellpose env + QupPath base env ----
# CUDA build options: cu118 | cu121 | cu124 | cpu
ARG TORCH_VERSION=2.7.1
ARG TORCHVISION_VERSION=0.22.1
ARG TORCH_CUDA=cu128

# ---- SAMAPI server (base env, requires Python >= 3.12) ----
ARG SAMAPI_VERSION=0.7.1
# ---- QuPath ----
ARG QUPATH_VERSION=0.7.0
# Preferences node: must match <node name="..."> in config/qupath/prefs.xml
ARG QUPATH_PREFS_NAME=qupath-0.7
# ---- QuPath extensions ----
ARG QP_CELLPOSE_EXT_VERSION=0.10.2
ARG QP_CELLPOSE_EXT_TAG=v${QP_CELLPOSE_EXT_VERSION}-code
ARG QP_STARDIST_EXT_VERSION=0.6.0
ARG QP_OMERO_EXT_VERSION=0.2.6
ARG OMERO_JAVA_VERSION=5.6.18
ARG OMERO_ICE_VERSION=ice36
ARG QP_SAM_EXT_VERSION=0.9.1
# ---- SAMAPI server (base env, Python 3.12) ----
ARG SAMAPI_VERSION=0.7.1

# Build-time only 
ARG DEBIAN_FRONTEND=noninteractive

LABEL org.opencontainers.image.version="base-${VERSION}_qupath-${QUPATH_VERSION}_cellpose-${CELLPOSE_VERSION}_samapi-${SAMAPI_VERSION}"

# ------------------------------------------------------------
# System packages
# ------------------------------------------------------------
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates curl wget git unzip xz-utils openssh-client \
        xvfb xauth \
        libgl1 libegl1 libglu1-mesa \
        libglib2.0-0t64 libgtk-3-0t64 libnotify4 libsdl2-2.0-0 \
        libpulse-mainloop-glib0 libnss3 libasound2t64 libsm6 \
        libxcb-cursor0 libxcb-xinerama0 libxkbcommon-x11-0 qt5dxcb-plugin \
        libxtst6 libxxf86vm1 libxi6 libxrender1 libxrandr2 \
        fontconfig fonts-dejavu-core \
        libblosc1 libmysqlclient21 \
        openjdk-${JAVA_VERSION}-jre-headless \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------
# Set PATH and ENV
# (CUDA toolkit paths removed: torch wheels bundle the CUDA runtime.
#  Only the host NVIDIA driver + `docker run --gpus all` are needed.)
# -----------------------------------------------------------
ENV JAVA_HOME=/usr/lib/jvm/java-${JAVA_VERSION}-openjdk-amd64
ENV PATH=/opt/conda/bin:$PATH

# -----------------------------------------------------------
# Cellpose GUI (conda env "cellpose", Python 3.10)
# -----------------------------------------------------------
RUN conda create -n cellpose -y python=${CELLPOSE_PYTHON_VERSION} && \
    conda run -n cellpose pip install --no-cache-dir \
        torch==${TORCH_VERSION} torchvision==${TORCHVISION_VERSION} \
        --index-url https://download.pytorch.org/whl/${TORCH_CUDA} && \
    conda run -n cellpose pip install --no-cache-dir \
        "cellpose[gui]==${CELLPOSE_VERSION}" && \
    conda clean -afy && \
    rm -rf /root/.cache /tmp/*

# -----------------------------------------------------------
# QuPath
# - Download, extract and delete in ONE layer (no leftover archive)
# - --no-same-owner gives root ownership (no separate chown layer)
# - The prefs node name is added to QuPath.cfg, so QuPath always uses
#   this node, even when started without start_qupath.sh
# -----------------------------------------------------------
WORKDIR /opt
RUN wget -q https://github.com/qupath/qupath/releases/download/v${QUPATH_VERSION}/QuPath-v${QUPATH_VERSION}-Linux.tar.xz && \
    tar -xf QuPath-v${QUPATH_VERSION}-Linux.tar.xz --no-same-owner && \
    rm QuPath-v${QUPATH_VERSION}-Linux.tar.xz && \
    chmod a+x /opt/QuPath/bin/QuPath && \
    \
    CFG="$(find /opt/QuPath/lib/app -maxdepth 1 -name '*.cfg' | head -n 1)" && \
    sed -i "/^\[JavaOptions\]/a java-options=-Dqupath.prefs.name=${QUPATH_PREFS_NAME}" "${CFG}" && \
    grep -q "qupath.prefs.name=${QUPATH_PREFS_NAME}" "${CFG}"

# -----------------------------------------------------------
# QuPath extensions (Cellpose, StarDist, OMERO + OMERO Java libs)
# -----------------------------------------------------------
WORKDIR /opt/QuPath/lib/app/extensions
RUN wget -q https://github.com/BIOP/qupath-extension-cellpose/releases/download/${QP_CELLPOSE_EXT_TAG}/qupath-extension-cellpose-${QP_CELLPOSE_EXT_VERSION}.zip && \
    unzip -q qupath-extension-cellpose-${QP_CELLPOSE_EXT_VERSION}.zip && \
    rm qupath-extension-cellpose-${QP_CELLPOSE_EXT_VERSION}.zip && \
    wget -q https://github.com/qupath/qupath-extension-stardist/releases/download/v${QP_STARDIST_EXT_VERSION}/qupath-extension-stardist-${QP_STARDIST_EXT_VERSION}.jar && \
    wget -q https://github.com/qupath/qupath-extension-omero/releases/download/v${QP_OMERO_EXT_VERSION}/qupath-extension-omero-${QP_OMERO_EXT_VERSION}.jar && \
    wget -q https://github.com/ome/openmicroscopy/releases/download/v${OMERO_JAVA_VERSION}/OMERO.java-${OMERO_JAVA_VERSION}-${OMERO_ICE_VERSION}.zip && \
    unzip -q OMERO.java-${OMERO_JAVA_VERSION}-${OMERO_ICE_VERSION}.zip && \
    rm OMERO.java-${OMERO_JAVA_VERSION}-${OMERO_ICE_VERSION}.zip

# -----------------------------------------------------------
# QuPath extension SAM
# -----------------------------------------------------------
RUN wget -q https://github.com/ksugar/qupath-extension-sam/releases/download/v${QP_SAM_EXT_VERSION}/qupath-extension-sam-${QP_SAM_EXT_VERSION}-all.jar

# -----------------------------------------------------------
# SAMAPI server (base env, Python 3.12, as required by samapi >= 0.7)
# -----------------------------------------------------------
RUN python -c "import sys; assert sys.version_info >= (3, 12), f'samapi needs Python >= 3.12, found {sys.version}'" && \
    python -m pip install --no-cache-dir \
        torch==${TORCH_VERSION} torchvision==${TORCHVISION_VERSION} \
        --index-url https://download.pytorch.org/whl/${TORCH_CUDA} && \
    python -m pip install --no-cache-dir \
        "git+https://github.com/ksugar/samapi.git@v${SAMAPI_VERSION}" && \
    { python -m pip check || true; } && \
    rm -rf /root/.cache /tmp/*

# -----------------------------------------------------------
# Jupyter kernel for the Cellpose env
# -----------------------------------------------------------
RUN conda run -n cellpose pip install --no-cache-dir ipykernel && \
    conda run -n cellpose python -m ipykernel install \
        --name cellpose --display-name "Python Cellpose_v3" && \
    conda clean -afy && \
    rm -rf /root/.cache /tmp/* && \
    find /opt/conda -type d -name "__pycache__" -prune -exec rm -rf {} +

# -----------------------------------------------------------
# QuPath preferences
# 1. Compile ImportJavaPrefs.java with a temporary JDK
#    (installed and purged in this layer, so it adds no size;
#    the JRE stays because it was installed explicitly above)
# 2. Store the compiled class + prefs.xml template in /opt/qupath-prefs
# 3. Test-import into a throwaway folder: fails the build if
#    prefs.xml or the importer is broken.
#    Java writes user prefs to <userRoot>/.java/.userPrefs
# Source files are bind-mounted, not stored in a layer.
# User preferences are NOT written here: start_qupath.sh writes them
# into each user's home when QuPath is started.
# -----------------------------------------------------------
RUN --mount=type=bind,source=config/qupath,target=/tmp/qupath \
    apt-get update && \
    apt-get install -y --no-install-recommends openjdk-${JAVA_VERSION}-jdk-headless && \
    mkdir -p /opt/qupath-prefs && \
    javac --release ${JAVA_VERSION} -d /opt/qupath-prefs /tmp/qupath/ImportJavaPrefs.java && \
    cp /tmp/qupath/prefs.xml /opt/qupath-prefs/prefs.xml && \
    apt-get purge -y --auto-remove openjdk-${JAVA_VERSION}-jdk-headless && \
    rm -rf /var/lib/apt/lists/* && \
    \
    mkdir -p /tmp/prefs-test && \
    java -Djava.util.prefs.userRoot=/tmp/prefs-test \
         -Djava.util.prefs.systemRoot=/tmp/prefs-test \
         -cp /opt/qupath-prefs ImportJavaPrefs /opt/qupath-prefs/prefs.xml && \
    grep -rq "cellposePythonPath" /tmp/prefs-test/.java/.userPrefs && \
    echo "QuPath preference import test OK" && \
    rm -rf /tmp/prefs-test && \
    chmod -R a+rX /opt/qupath-prefs

# -----------------------------------------------------------
# Config files
# - start_qupath.sh: QuPath launcher (replaces the Windows .bat),
#   started by the QuPath proxy
# -----------------------------------------------------------
COPY ./config/script.groovy /opt/
COPY --chmod=755 ./config/sam_manager.sh /usr/local/bin/sam_manager.sh
COPY --chmod=755 ./config/qupath/start_qupath.sh /usr/local/bin/start_qupath.sh

# ----------------------------------------------------------------
# JupyterLab proxies
# ----------------------------------------------------------------
RUN --mount=type=bind,source=proxies,target=/tmp/proxies,rw \
    python -m pip install --no-cache-dir \
        "notebook>=5" \
        /tmp/proxies/jupyter_cellpose_proxy \
        /tmp/proxies/jupyter_qupath_proxy \
        /tmp/proxies/jupyter_sam_proxy && \
    rm -rf /root/.cache

WORKDIR /usr/local/src
