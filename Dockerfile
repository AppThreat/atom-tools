ARG SYSBASE=quay.io/almalinuxorg/10-base
FROM ${SYSBASE} AS system-build

LABEL maintainer="appthreat" \
      org.opencontainers.image.authors="Team AppThreat <cloud@appthreat.com>" \
      org.opencontainers.image.source="https://github.com/appthreat/atom-tools" \
      org.opencontainers.image.url="https://github.com/appthreat/atom-tools" \
      org.opencontainers.image.version="latest" \
      org.opencontainers.image.vendor="AppThreat" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.title="atom-tools" \
      org.opencontainers.image.description="Collection of tools for use with AppThreat/atom, including Android apk analysis." \
      org.opencontainers.docker.cmd="docker run --rm -it -v /tmp:/tmp -v $(pwd):/app:rw -w /app -t ghcr.io/appthreat/atom-tools"

RUN mkdir -p /mnt/sys-root; \
    dnf install --installroot /mnt/sys-root glibc-minimal-langpack microdnf java-25-openjdk-headless findutils which tar gzip zip unzip sudo nodejs24 nodejs24-npm nodejs24-devel \
    bzip2 python3 python3-devel python3-pip \
    --releasever 10 --setopt install_weak_deps=false --nodocs -y; \
    dnf --installroot /mnt/sys-root clean all;
RUN rm -rf /mnt/sys-root/var/cache/dnf /mnt/sys-root/var/log/dnf* /mnt/sys-root/var/lib/dnf /mnt/sys-root/var/log/yum.*; \
    /bin/date +%Y%m%d_%H%M > /mnt/sys-root/etc/BUILDTIME ;  \
    echo '%_install_langs C.utf8' > /mnt/sys-root/etc/rpm/macros.image-language-conf; \
    echo 'LANG="C.utf8"' >  /mnt/sys-root/etc/locale.conf; \
    echo 'container' > /mnt/sys-root/etc/dnf/vars/infra; \
    rm -f /mnt/sys-root/etc/machine-id; \
    touch /mnt/sys-root/etc/machine-id; \
    touch /mnt/sys-root/etc/resolv.conf; \
    touch /mnt/sys-root/etc/hostname; \
    touch /mnt/sys-root/etc/.pwd.lock; \
    chmod 600 /mnt/sys-root/etc/.pwd.lock; \
    rm -rf /mnt/sys-root/usr/share/locale/en* /mnt/sys-root/boot /mnt/sys-root/dev/null /mnt/sys-root/var/log/hawkey.log ; \
    echo '0.0 0 0.0' > /mnt/sys-root/etc/adjtime; \
    echo '0' >> /mnt/sys-root/etc/adjtime; \
    echo 'UTC' >> /mnt/sys-root/etc/adjtime; \
    mkdir -p /mnt/sys-root/run/lock; \
    cd /mnt/sys-root/etc ; \
    ln -s ../usr/share/zoneinfo/UTC localtime

FROM scratch

COPY --link --from=system-build /mnt/sys-root/ /

ENV ANDROID_HOME=/opt/android-sdk-linux \
    PYTHONUNBUFFERED=1 \
    PYTHONIOENCODING="utf-8"
ENV PATH=${PATH}:/usr/local/bin/:/root/.local/bin:${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/tools:${ANDROID_HOME}/tools/bin:${ANDROID_HOME}/platform-tools:

# The Android command line tools stay at 22.0. From 23.0 sdkmanager hands over
# to a native `android` binary that has no linux arm64 build.
#
# AlmaLinux 10's default nodejs package is Node 22, and cdxgen 13 needs Node 24
# or newer. The nodejs24 packages install the commands as node-24, npm-24 and
# npx-24, so the unversioned names are linked into /usr/local/bin.
RUN microdnf install -y make gcc g++ ncurses nodejs24 nodejs24-npm nodejs24-devel \
    && ln -sf /usr/bin/node-24 /usr/local/bin/node \
    && ln -sf /usr/bin/npm-24 /usr/local/bin/npm \
    && ln -sf /usr/bin/npx-24 /usr/local/bin/npx \
    && node --version \
    && alternatives --install /usr/bin/python3 python /usr/bin/python3.12 1 \
    && python3 --version \
    && python3 -m pip install --upgrade pip \
    && python3 -m pip install setuptools --upgrade \
    && mkdir -p ${ANDROID_HOME}/cmdline-tools \
    && curl -L https://dl.google.com/android/repository/commandlinetools-linux-15859902_latest.zip -o ${ANDROID_HOME}/cmdline-tools/android_tools.zip \
    && unzip ${ANDROID_HOME}/cmdline-tools/android_tools.zip -d ${ANDROID_HOME}/cmdline-tools/ \
    && rm ${ANDROID_HOME}/cmdline-tools/android_tools.zip \
    && mv ${ANDROID_HOME}/cmdline-tools/cmdline-tools ${ANDROID_HOME}/cmdline-tools/latest \
    && yes | /opt/android-sdk-linux/cmdline-tools/latest/bin/sdkmanager --licenses --sdk_root=/opt/android-sdk-linux \
    && /opt/android-sdk-linux/cmdline-tools/latest/bin/sdkmanager 'platform-tools' --sdk_root=/opt/android-sdk-linux \
    && /opt/android-sdk-linux/cmdline-tools/latest/bin/sdkmanager 'platforms;android-37.2' --sdk_root=/opt/android-sdk-linux \
    && /opt/android-sdk-linux/cmdline-tools/latest/bin/sdkmanager 'build-tools;37.0.0' --sdk_root=/opt/android-sdk-linux

# atom, its language parsers and cdxgen come from npm. Bump these to move to a
# newer release; cdxgen depends on matching atom and atom-parsetools versions.
ARG ATOM_VERSION=4.0.9
ARG ATOM_PARSETOOLS_VERSION=2.0.7
ARG CDXGEN_VERSION=13.11.0
COPY . /opt/atom-tools
RUN npm install -g "@appthreat/atom@${ATOM_VERSION}" \
    "@appthreat/atom-parsetools@${ATOM_PARSETOOLS_VERSION}" \
    "@cdxgen/cdxgen@${CDXGEN_VERSION}" --omit=dev \
    && atom --help \
    && astgen --version \
    && python3 -m pip install --no-cache-dir "blint[extended]" \
    && blint --help \
    && python3 -m pip install --no-cache-dir /opt/atom-tools \
    && chmod a-w -R /opt \
    && npm cache clean --force \
    && microdnf clean all \
    && rm -rf /root/.npm /root/.cache /tmp/* /var/cache/dnf /var/tmp/*

# Analyzer binaries that produce the reports consumed by the convert command.
# rusi analyses Rust projects, golem analyses Go projects and kosi analyses
# Kotlin/JVM projects. They are published per platform in the cdxgen-plugins-bin
# GitHub releases together with a .sha256 sidecar, which is downloaded and
# verified before the binary is installed. kosi publishes native binaries only
# for linux amd64/arm64; every other architecture takes the kosi-portable.jar
# fallback, installed as a `kosi` wrapper that runs the jar through the JDK
# this image already carries (the same invocation shape cdxgen itself uses).
# Bump CDXGEN_PLUGINS_BIN_VERSION to move to a newer release.
ARG CDXGEN_PLUGINS_BIN_VERSION=4.6.0
ARG TARGETARCH
RUN set -eux; \
    arch="${TARGETARCH:-$(uname -m)}"; \
    case "${arch}" in \
        x86_64|amd64) arch="amd64" ;; \
        aarch64|arm64) arch="arm64" ;; \
        armv7l|armv6l|arm) arch="arm" ;; \
        ppc64le) arch="ppc64le" ;; \
        riscv64) arch="riscv64" ;; \
        *) echo >&2 "unsupported architecture for analyzer binaries: ${arch}"; exit 1 ;; \
    esac; \
    workdir="$(mktemp -d)"; \
    cd "${workdir}"; \
    base_url="https://github.com/cdxgen/cdxgen-plugins-bin/releases/download/v${CDXGEN_PLUGINS_BIN_VERSION}"; \
    fetch() { \
        curl -fsSL --retry 3 -o "${1}" "${base_url}/${1}"; \
        curl -fsSL --retry 3 -o "${1}.sha256" "${base_url}/${1}.sha256"; \
    }; \
    verify() { \
        expected="$(cut -d " " -f1 "${1}.sha256")"; \
        actual="$(sha256sum "${1}" | cut -d " " -f1)"; \
        echo "${1}: expected ${expected} got ${actual}"; \
        if [ "${expected}" != "${actual}" ]; then \
            echo >&2 "sha256 mismatch for ${1}"; exit 1; \
        fi; \
    }; \
    for tool in rusi golem; do \
        asset="${tool}-linux-${arch}"; \
        fetch "${asset}"; verify "${asset}"; \
        install -m 0755 "${asset}" "/usr/local/bin/${tool}"; \
        "/usr/local/bin/${tool}" --help > /dev/null; \
    done; \
    case "${arch}" in \
        amd64|arm64) \
            asset="kosi-linux-${arch}"; \
            fetch "${asset}"; verify "${asset}"; \
            install -m 0755 "${asset}" /usr/local/bin/kosi; \
            ;; \
        *) \
            asset="kosi-portable.jar"; \
            fetch "${asset}"; verify "${asset}"; \
            mkdir -p /usr/local/lib/kosi; \
            install -m 0644 "${asset}" /usr/local/lib/kosi/kosi-portable.jar; \
            printf '#!/bin/sh\nexec java -Djava.awt.headless=true -jar /usr/local/lib/kosi/kosi-portable.jar "$@"\n' \
                > /usr/local/bin/kosi; \
            chmod 0755 /usr/local/bin/kosi; \
            ;; \
    esac; \
    /usr/local/bin/kosi --help > /dev/null; \
    cd /; \
    rm -rf "${workdir}"

ENTRYPOINT [ "atom-tools" ]
