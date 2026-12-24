# syntax=docker/dockerfile:1

FROM ghcr.io/linuxserver/baseimage-selkies:ubuntunoble

# set version label
ARG BUILD_DATE
ARG VERSION
ARG ORCASLICER_VERSION
LABEL build_version="Linuxserver.io version:- ${VERSION} Build-date:- ${BUILD_DATE}"
LABEL maintainer="thelamer"

# title
ENV TITLE=OrcaSlicer \
    SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    NO_GAMEPAD=true \
    # Let the base image restart the app when it exits
    RESTART_APP=true \
    # Not needed by OrcaSlicer, and both give a visitor an easy way to root
    DISABLE_SUDO=true \
    SELKIES_COMMAND_ENABLED=false \
    SELKIES_UI_SIDEBAR_SHOW_APPS=false \
    # GPU-agnostic defaults (render node is detected at runtime)
    vblank_mode=0 \
    # Prevent WebKit2GTK crashes in Docker (Devices dialog)
    WEBKIT_DISABLE_DMABUF_RENDERER=1 \
    WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 \
    # Memory management for OpenGL stability
    MALLOC_TRIM_THRESHOLD_=131072 \
    MALLOC_MMAP_THRESHOLD_=131072 \
    # Reduce Mesa shader cache memory pressure
    MESA_SHADER_CACHE_MAX_SIZE=512M

# github_token is optional, it only avoids the rate limit for anonymous API requests.
# Separate step, so the programs downloaded below cannot read it.
RUN --mount=type=secret,id=github_token,env=GITHUB_TOKEN \
  case "${ORCASLICER_VERSION:-latest}" in \
    latest) RELEASE="latest" ;; \
    nightly) RELEASE="tags/nightly-builds" ;; \
    *) RELEASE="tags/${ORCASLICER_VERSION}" ;; \
  esac && \
  curl -fsSL ${GITHUB_TOKEN:+-H "Authorization: Bearer ${GITHUB_TOKEN}"} \
    "https://api.github.com/repos/OrcaSlicer/OrcaSlicer/releases/${RELEASE}" \
    -o /tmp/release.json

RUN \
  echo "**** add icon ****" && \
  curl -fo \
    /usr/share/selkies/www/icon.png \
    https://raw.githubusercontent.com/linuxserver/docker-templates/master/linuxserver.io/img/orcaslicer-logo.png && \
  echo "**** update base packages ****" && \
  apt-get update && \
  # The base ships its own patched Xvfb, the Ubuntu one breaks the desktop on GPU hosts
  apt-mark hold xvfb && \
  DEBIAN_FRONTEND=noninteractive \
  apt-get -o Dpkg::Options::=--force-confold upgrade -y && \
  Xvfb -help 2>&1 | grep -q vfbdevice && \
  echo "**** install GPU packages (Intel, AMD, Nvidia) ****" && \
  DEBIAN_FRONTEND=noninteractive \
  apt-get install --no-install-recommends -y \
    # Intel GPU drivers
    intel-media-va-driver \
    i965-va-driver \
    # AMD GPU drivers (RADV/RadeonSI)
    libdrm-amdgpu1 \
    mesa-vulkan-drivers \
    # Common Mesa/VA-API packages (Intel + AMD)
    vainfo \
    libva2 \
    libva-drm2 \
    libva-x11-2 \
    libvdpau-va-gl1 \
    mesa-va-drivers \
    libgl1-mesa-dri \
    libglx-mesa0 \
    libegl-mesa0 \
    mesa-utils \
    # Vulkan support
    vulkan-tools \
    libvulkan1 \
    # USB/device enumeration (Devices dialog)
    libudev1 \
    libusb-1.0-0 \
    # OrcaSlicer pulls libmspack at startup
    libmspack0 && \
  echo "**** install Mozilla Firefox from official repo ****" && \
  install -d -m 0755 /etc/apt/keyrings && \
  curl -fsSL https://packages.mozilla.org/apt/repo-signing-key.gpg | gpg --dearmor -o /etc/apt/keyrings/packages.mozilla.org.gpg && \
  echo "deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.gpg] https://packages.mozilla.org/apt mozilla main" > /etc/apt/sources.list.d/mozilla.list && \
  echo 'Package: *\nPin: origin packages.mozilla.org\nPin-Priority: 1000' > /etc/apt/preferences.d/mozilla && \
  apt-get update && \
  DEBIAN_FRONTEND=noninteractive \
  apt-get install --no-install-recommends -y \
    firefox \
    gstreamer1.0-alsa \
    gstreamer1.0-gl \
    gstreamer1.0-gtk3 \
    gstreamer1.0-libav \
    gstreamer1.0-plugins-bad \
    gstreamer1.0-plugins-base \
    gstreamer1.0-plugins-good \
    gstreamer1.0-plugins-ugly \
    gstreamer1.0-pulseaudio \
    gstreamer1.0-tools \
    gstreamer1.0-x \
    libgstreamer-plugins-bad1.0 \
    libwebkit2gtk-4.1-0 && \
  echo "**** install orcaslicer from appimage ****" && \
  echo "Installing OrcaSlicer version: $(jq -r '.tag_name' /tmp/release.json)" && \
  echo "Available assets:" && \
  jq -r '.assets[].name' /tmp/release.json && \
  DOWNLOAD_URL=$(jq -r '.assets[] | select(.name | contains("Ubuntu2404") or contains("Ubuntu24.04")) | select(.name | contains("AppImage")) | .browser_download_url' /tmp/release.json | grep -v aarch64 | head -1) && \
  if [ -z "$DOWNLOAD_URL" ]; then \
    echo "Trying fallback: Linux AppImage..." && \
    DOWNLOAD_URL=$(jq -r '.assets[] | select(.name | contains("Linux")) | select(.name | contains("AppImage")) | .browser_download_url' /tmp/release.json | grep -v aarch64 | head -1); \
  fi && \
  if [ -z "$DOWNLOAD_URL" ]; then \
    echo "ERROR: Could not find download URL for Linux AppImage" && exit 1; \
  fi && \
  echo "Download URL: ${DOWNLOAD_URL}" && \
  cd /tmp && \
  curl -fo \
    /tmp/orca.app -L \
    "${DOWNLOAD_URL}" && \
  chmod +x /tmp/orca.app && \
  ./orca.app --appimage-extract && \
  mv squashfs-root /opt/orcaslicer && \
  # Newer AppImages unpack with folders only root can open
  find /opt/orcaslicer -type d -exec chmod 755 {} + && \
  echo "**** check that orcaslicer starts as the app user ****" && \
  sudo -u abc /opt/orcaslicer/AppRun --help > /dev/null && \
  localedef -i en_GB -f UTF-8 en_GB.UTF-8 && \
  printf "Linuxserver.io version: ${VERSION}\nBuild-date: ${BUILD_DATE}" > /build_version && \
  echo "**** cleanup ****" && \
  apt-get autoclean && \
  rm -rf \
    /config/.cache \
    /config/.launchpadlib \
    /var/lib/apt/lists/* \
    /var/tmp/* \
    /tmp/*

# add local files
COPY /root /

# make scripts executable
RUN chmod +x /usr/local/bin/orcaslicer-wrapper && \
    chmod +x /etc/s6-overlay/s6-rc.d/init-intel-gpu/run

# Fixes for the base image. The greps stop the build when a new base image no longer matches.
# 1. xclip hangs when the clipboard owner is busy, and selkies never ends it. Selkies has to wait
#    longer than the timeout, otherwise it logs a traceback every time.
# 2. Port 8082 listens on all addresses and skips the login, nginx only needs it on localhost.
# 3. A password with a space was cut after the first word, one with a dash in front did not work.
# 4. xterm does not use the clipboard that selkies shares with the browser.
RUN cd /lsiopy/lib/python3*/site-packages/selkies && \
  sed -i 's/"xclip", "-selection", "clipboard", "-o"/"timeout", "5", &/; s/communicate(), timeout=[13])/communicate(), timeout=6)/' input_handler.py && \
  grep -q '"timeout", "5", "xclip"' input_handler.py && \
  grep -q 'communicate(), timeout=6)' input_handler.py && \
  sed -i '/ws_async.serve(/,/self.port/s/"0.0.0.0"/"127.0.0.1"/' selkies.py && \
  grep -q '^ *"127.0.0.1",$' selkies.py && \
  sed -i 's/openssl passwd -apr1 ${PASSWORD}/printf %s "${PASSWORD}" | openssl passwd -apr1 -stdin/' /etc/s6-overlay/s6-rc.d/init-nginx/run && \
  grep -q '"${PASSWORD}" | openssl passwd -apr1 -stdin' /etc/s6-overlay/s6-rc.d/init-nginx/run && \
  echo 'XTerm*selectToClipboard: true' >> /etc/X11/app-defaults/XTerm

# ports and volumes
EXPOSE 3001
VOLUME /config
