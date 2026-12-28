# syntax=docker/dockerfile:1
# ACT - Advanced Computer Tool : teljes ISO build egyetlen Dockerfile-ban.
# Nem kell hozza root, loop eszkoz vagy --privileged.
#
#   docker build --platform linux/amd64 --output type=local,dest=out .
#
ARG DEBIAN_SUITE=trixie
ARG LIMINE_VERSION=12.12.0

# ---------- 1. apfs-fuse (macOS APFS olvasas; nincs Debian csomagban) ----------
FROM debian:${DEBIAN_SUITE} AS apfs
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates git cmake g++ make libfuse3-dev zlib1g-dev libbz2-dev
RUN mkdir -p /out; \
    ( git clone --depth 1 --recursive --shallow-submodules https://github.com/sgan81/apfs-fuse.git /src \
      && cmake -S /src -B /build -DCMAKE_BUILD_TYPE=Release \
               -DCMAKE_CXX_FLAGS="-include cstdint" -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
      && cmake --build /build -j"$(nproc)" \
      && cp /build/apfs-fuse /build/apfsutil /out/ ) \
    || echo "FIGYELEM: az apfs-fuse nem fordult le, az ISO APFS tamogatas nelkul keszul."

# ---------- 2. A live rendszer gyokere ----------
FROM debian:${DEBIAN_SUITE} AS rootfs
ARG DEBIAN_SUITE
ENV DEBIAN_SUITE=${DEBIAN_SUITE} DEBIAN_FRONTEND=noninteractive
COPY packages/ /tmp/act-build/packages/
COPY scripts/setup-rootfs.sh /tmp/act-build/
RUN sed -i 's/\r$//' /tmp/act-build/setup-rootfs.sh /tmp/act-build/packages/*.list \
    && bash /tmp/act-build/setup-rootfs.sh packages
COPY overlay/ /tmp/act-build/overlay/
COPY --from=apfs /out/ /usr/local/bin/
RUN bash /tmp/act-build/setup-rootfs.sh configure

# ---------- 3. squashfs + Limine + ISO ----------
FROM debian:${DEBIAN_SUITE} AS builder
ARG LIMINE_VERSION
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl gcc make libc6-dev xorriso squashfs-tools
RUN curl -fL --retry 3 -o /tmp/limine.tar.gz \
        "https://github.com/Limine-Bootloader/Limine/releases/download/v${LIMINE_VERSION}/limine-binary.tar.gz" \
    && mkdir /limine \
    && tar -xzf /tmp/limine.tar.gz -C /limine --strip-components=1 \
    && make -C /limine
COPY scripts/mkiso.sh /tmp/mkiso.sh
RUN sed -i 's/\r$//' /tmp/mkiso.sh
# A rootfs-t csak becsatoljuk (nem masoljuk), igy kevesebb lemezhely kell a buildhez.
RUN --mount=type=bind,from=rootfs,source=/,target=/rootfs,rw bash /tmp/mkiso.sh

FROM scratch AS out
COPY --from=builder /out/ /
