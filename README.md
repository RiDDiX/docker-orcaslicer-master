# RiDDiX/docker-orcaslicer

[![GitHub Stars](https://img.shields.io/github/stars/RiDDiX/docker-orcaslicer-master.svg?style=for-the-badge&logo=github)](https://github.com/RiDDiX/docker-orcaslicer-master)
[![GitHub Release](https://img.shields.io/github/release/RiDDiX/docker-orcaslicer-master.svg?style=for-the-badge&logo=github)](https://github.com/RiDDiX/docker-orcaslicer-master/releases)
[![GitHub Package](https://img.shields.io/badge/ghcr.io-RiDDiX%2Forcaslicer-blue?style=for-the-badge&logo=github)](https://github.com/RiDDiX/docker-orcaslicer-master/pkgs/container/orcaslicer)
[![Docker Build](https://img.shields.io/github/actions/workflow/status/RiDDiX/docker-orcaslicer-master/check-orcaslicer-release.yml?style=for-the-badge&logo=github-actions)](https://github.com/RiDDiX/docker-orcaslicer-master/actions)

> **Fork of [linuxserver/docker-orcaslicer](https://github.com/linuxserver/docker-orcaslicer)** with multi-GPU support (Intel, AMD, Nvidia), stability improvements, and automatic OrcaSlicer version updates.

[OrcaSlicer](https://github.com/SoftFever/OrcaSlicer) is an open source slicer for FDM printers. This Docker container provides a web-based GUI to run OrcaSlicer in your browser.

[![orcaslicer](https://raw.githubusercontent.com/linuxserver/docker-templates/master/linuxserver.io/img/orcaslicer-logo.png)](https://github.com/SoftFever/OrcaSlicer)

## Features (Fork Enhancements)

This fork adds the following improvements over the original linuxserver.io image:

- **Multi-GPU Support**: Automatic detection and configuration for Intel, AMD, and Nvidia GPUs — including multi-GPU systems
- **Smart Render Node Selection**: Auto-detects the correct Mesa-compatible render node on multi-GPU hosts (e.g. Nvidia discrete + AMD/Intel integrated)
- **Devices Dialog Fix**: Prevents WebKit2GTK DMA-BUF crashes when opening the Devices tab
- **Automatic Restart**: OrcaSlicer comes back within seconds after a crash
- **Automatic Updates**: GitHub Actions workflow that builds and tests new images when OrcaSlicer releases a new version

## Quick Start

### Docker Compose (Recommended)

```yaml
services:
  orcaslicer:
    image: ghcr.io/riddix/orcaslicer:latest
    container_name: orcaslicer
    environment:
      - PUID=1000
      - PGID=1000
      - TZ=Europe/Berlin
      # Web login (user abc), set PASSWORD='...' in a .env file next to this file
      - PASSWORD=${PASSWORD:?set PASSWORD in .env}
    volumes:
      - ./config:/config
    ports:
      - 3000:3000
      - 3001:3001
    # Remove these two lines if the host has no /dev/dri (no GPU)
    devices:
      - /dev/dri:/dev/dri
    shm_size: 2gb
    restart: unless-stopped
```

> **Note:** The container automatically detects your GPU and selects the correct render node. You do **not** need to set `DRINODE` manually unless you want to override auto-detection (see [Manual GPU Override](#manual-gpu-override)). Without a GPU, OrcaSlicer renders on the CPU.

### Docker CLI

```bash
docker run -d \
  --name=orcaslicer \
  -e PUID=1000 \
  -e PGID=1000 \
  -e TZ=Europe/Berlin \
  -e PASSWORD=choose-a-password \
  -p 3000:3000 \
  -p 3001:3001 \
  -v /path/to/config:/config \
  --device /dev/dri:/dev/dri \
  --shm-size=2g \
  --restart unless-stopped \
  ghcr.io/riddix/orcaslicer:latest
```

Leave out `--device` if the host has no `/dev/dri`.

## Access

Open https://yourhost:3001/ and accept the self-signed certificate. Log in as `abc` (or `CUSTOM_USER`) with your `PASSWORD`.

Port 3000 is plain HTTP and only for a reverse proxy that adds HTTPS. Opened directly from another computer it shows only an error.

> **Warning:** Without `PASSWORD` there is no login at all. Anyone who can reach these ports then controls the desktop and can read everything in `/config`, including saved printer logins. Do not expose the ports to the internet.

## GPU Acceleration

This container supports **Intel, AMD, and Nvidia GPUs** with automatic detection and optimized configuration.

### Supported GPUs

| Vendor | Driver | Auto-configured |
|--------|--------|-----------------|
| **Intel** | iris (Gen8+), crocus (older) | ✅ Mesa picks the driver |
| **AMD** | radeonsi (OpenGL), RADV (Vulkan) | ✅ Mesa picks the driver |
| **Nvidia** | Proprietary driver | ✅ Requires `nvidia-container-toolkit` on host |

### Pre-installed Drivers
- **Intel**: `intel-media-va-driver`, `i965-va-driver`
- **AMD**: `libdrm-amdgpu1`, `mesa-vulkan-drivers` (RADV)
- **Common**: Mesa OpenGL, VA-API, Vulkan tools

### Intel GPU Configuration

Works out of the box — the container auto-detects Intel GPUs.

```yaml
services:
  orcaslicer:
    image: ghcr.io/riddix/orcaslicer:latest
    devices:
      - /dev/dri:/dev/dri
    shm_size: 2gb
```

### AMD GPU Configuration

Works out of the box — the container auto-detects AMD GPUs (radeonsi).

```yaml
services:
  orcaslicer:
    image: ghcr.io/riddix/orcaslicer:latest
    devices:
      - /dev/dri:/dev/dri
      - /dev/kfd:/dev/kfd  # Optional: For ROCm/OpenCL
    shm_size: 2gb
    group_add:
      - video
      - render
```

### Nvidia GPU Configuration

**Host requirements:**
1. Install [nvidia-container-toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html) on the host
2. Configure the Docker runtime: `sudo nvidia-ctk runtime configure --runtime=docker`
3. Restart Docker: `sudo systemctl restart docker`

```yaml
services:
  orcaslicer:
    image: ghcr.io/riddix/orcaslicer:latest
    runtime: nvidia
    environment:
      - NVIDIA_VISIBLE_DEVICES=all
      - NVIDIA_DRIVER_CAPABILITIES=all
    devices:
      - /dev/dri:/dev/dri
    shm_size: 2gb
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu, utility, compute, graphics, display]
```

> **Multi-GPU hosts (e.g. Nvidia + Intel/AMD):** The container uses the Intel/AMD card. To use the Nvidia card, install `nvidia-container-toolkit` and set `GPU_VENDOR_OVERRIDE=nvidia`.

### Manual GPU Override

To use another card than the one chosen automatically, set its vendor:

```yaml
environment:
  - GPU_VENDOR_OVERRIDE=intel   # or: amd, nvidia
```

With two cards of the same vendor, set `DRINODE` instead.

### Troubleshooting GPU

| Issue | Solution |
|-------|----------|
| OrcaSlicer hangs on settings change | Increase `shm_size` to `4gb` |
| **Crash when clicking Devices** | Known upstream OrcaSlicer bug ([#10756](https://github.com/OrcaSlicer/OrcaSlicer/issues/10756)). Affects all Linux builds when a BambuLab account is signed in or a Klipper printer is configured. OrcaSlicer is restarted automatically after the crash. |
| Wrong GPU selected on multi-GPU host | Set `DRINODE=/dev/dri/renderD12X` to the correct render node (check `ls -la /dev/dri/by-path/` on host) |
| Nvidia: no GPU acceleration | Ensure `nvidia-container-toolkit` is installed and Docker is configured (see above) |
| Turn the GPU off | Remove `/dev/dri` from the container (and the Nvidia runtime, if used). `LIBGL_ALWAYS_SOFTWARE=1` is not enough, the video stream still uses the GPU. |

## Automatic Restart

When OrcaSlicer crashes or is closed, it is started again within seconds. Set `RESTART_APP=false` to turn this off.

If you edit `/config/.config/openbox/autostart` (on the host, as root), keep OrcaSlicer as the last line and without `&` at the end. Otherwise it is not restarted.

```bash
docker logs orcaslicer 2>&1 | grep Watchdog                # restarts
docker exec orcaslicer cat /tmp/orcaslicer-wrapper.log     # output of OrcaSlicer
```

## Memory Management

For complex STL files, OrcaSlicer may need significant RAM. To keep it from using all memory of the host, limit the container:

```yaml
services:
  orcaslicer:
    image: ghcr.io/riddix/orcaslicer:latest
    mem_limit: 16g           # Hard limit for container
    mem_reservation: 4g      # Soft limit (guaranteed minimum)
```

### Mesa/OpenGL Optimizations

The following environment variables are set by default to improve stability. The first three can be changed with `-e`:

```bash
# Reduce memory pressure
MESA_SHADER_CACHE_MAX_SIZE=512M      # Limit shader cache size
MALLOC_TRIM_THRESHOLD_=131072         # Keep returning free memory to the system
MALLOC_MMAP_THRESHOLD_=131072         # Keep using mmap for large allocations

# Prevent race conditions
mesa_glthread=false                   # Disable threaded GL
```

### Shared Memory (shm_size)

OrcaSlicer uses shared memory for OpenGL operations. The recommended minimum is `2gb`:

```yaml
shm_size: 2gb  # Minimum recommended
shm_size: 4gb  # For complex models or frequent settings changes
```

**Symptoms of insufficient shared memory:**
- Freezes when switching filaments
- Crashes during print preview generation
- Slow UI response when changing settings

### Manual Cache Cleanup

If you experience performance degradation, you can manually clear the shader cache:

```bash
docker exec orcaslicer sh -c 'rm -rf /config/.cache/mesa_shader_cache/*'
```

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `PUID` | `911` | User ID for file permissions. After a change, the settings in `/config` get the new owner at the next start. Files you saved elsewhere below `/config` need a `chown` on the host. |
| `PGID` | `911` | Group ID for file permissions |
| `TZ` | `Etc/UTC` | Timezone |
| `DRINODE` | auto-detected | GPU render node override (e.g., `/dev/dri/renderD128`). Auto-detected if not set. |
| `DRI_NODE` | same as `DRINODE` | GPU render node for the video stream (VA-API). Not set for Nvidia, which uses NVENC. |
| `GPU_VENDOR_OVERRIDE` | auto-detected | Force GPU vendor: `intel`, `amd`, or `nvidia` |
| `NVIDIA_VISIBLE_DEVICES` | - | Set to `all` when using Nvidia runtime |
| `NVIDIA_DRIVER_CAPABILITIES` | `all` | Driver parts the Nvidia runtime makes available |
| `WEBKIT_DISABLE_DMABUF_RENDERER` | `1` | Prevents WebKit2GTK DMA-BUF crash in Devices dialog |
| `PASSWORD` | - | Password for the web login. Without it there is no login. |
| `CUSTOM_USER` | `abc` | User name for the web login, only used together with `PASSWORD` |
| `RESTART_APP` | `true` | Start OrcaSlicer again when it exits |
| `DISABLE_SUDO` | `true` | Set to `false` to allow `sudo` in the desktop terminal and in custom init scripts |
| `SELKIES_COMMAND_ENABLED` | `false` | Set to `true` to let the browser start programs in the container |
| `SELKIES_UI_SIDEBAR_SHOW_APPS` | `false` | Apps section in the sidebar, needs `SELKIES_COMMAND_ENABLED=true` |
| `LC_ALL` | - | Locale of the desktop (e.g., `de_DE.UTF-8`). The language of OrcaSlicer is set inside OrcaSlicer, under Preferences. |

## Volumes

| Path | Description |
|------|-------------|
| `/config` | OrcaSlicer configuration and user data |

## Ports

| Port | Description |
|------|-------------|
| `3000` | HTTP, only for a reverse proxy that adds HTTPS |
| `3001` | HTTPS |

## Available Docker Tags

This image provides multiple tags for different OrcaSlicer release channels:

| Tag | Description |
|-----|-------------|
| `latest` | Latest stable OrcaSlicer release (recommended) |
| `nightly` | Latest nightly build |
| `v2.3.2`, `v2.4.0-beta`, etc. | Specific OrcaSlicer version |

### Pull Examples

```bash
# Latest stable release
docker pull ghcr.io/riddix/orcaslicer:latest

# Nightly build (may be unstable)
docker pull ghcr.io/riddix/orcaslicer:nightly

# Specific version
docker pull ghcr.io/riddix/orcaslicer:v2.3.2
```

## Building Locally

Needs the Docker buildx plugin (package `docker-buildx` on Ubuntu).

```bash
git clone https://github.com/RiDDiX/docker-orcaslicer-master.git
cd docker-orcaslicer-master

# Build latest stable (without --no-cache Docker may reuse an older OrcaSlicer)
docker build --pull --no-cache -t ghcr.io/riddix/orcaslicer:latest .

# Build specific version
docker build --build-arg ORCASLICER_VERSION=v2.5.0-beta -t ghcr.io/riddix/orcaslicer:v2.5.0-beta .

# Build nightly
docker build --pull --no-cache --build-arg ORCASLICER_VERSION=nightly -t ghcr.io/riddix/orcaslicer:nightly .

# Check that the image starts
bash tests/smoke.sh ghcr.io/riddix/orcaslicer:latest
```

## Automatic Updates

This repository uses GitHub Actions to automatically:

1. **Check for a new stable release every day** and build it
2. **Rebuild `latest` once a week** to pick up system updates, and `nightly` every day
3. **Start each image and test it** before it is pushed to GitHub Container Registry
4. **Create a GitHub release** for each stable version

### Manual Workflow Dispatch

You can manually trigger builds via GitHub Actions with different release types:

| Release Type | Description |
|--------------|-------------|
| `latest` | Build the latest stable release |
| `nightly` | Build the latest nightly |
| `custom` | Build a specific version (e.g., `v2.5.0-beta`). `latest` stays where it is. |

## Credits

- Original container by [LinuxServer.io](https://linuxserver.io)
- [OrcaSlicer](https://github.com/SoftFever/OrcaSlicer) by SoftFever
- Base image: [docker-baseimage-selkies](https://github.com/linuxserver/docker-baseimage-selkies)

## License

This project is licensed under the GPL-3.0 License - see the [LICENSE](LICENSE) file for details.

## Versions

- **24.12.26:** - Fix builds for OrcaSlicer 2.4.0 and newer, restart OrcaSlicer as the normal user after a crash, repair `/config` after a PUID change, Nvidia fixes, system updates, tested images. Removed: `ORCA_MEM_LIMIT_GB` (use `mem_limit`) and the `beta` tag. `sudo` and the Apps section are now off by default (see `DISABLE_SUDO` and `SELKIES_COMMAND_ENABLED`). Remove `MESA_LOADER_DRIVER_OVERRIDE=i965` if you set it, it turns the GPU off. Earlier versions could save files as root after a crash: if OrcaSlicer cannot save into one of your own folders, run `chown -R PUID:PGID` on it on the host once. Old crash files `/config/.config/OrcaSlicer/log/core.*` can be deleted.
- **22.03.26:** - Fix Devices dialog crash (WebKit2GTK DMA-BUF), add multi-GPU auto-detection, smart render node selection, USB device enumeration support
- **15.01.26:** - Fork: Add GPU optimizations, VA-API drivers, stability watchdog, and memory management
- **01.01.26:** - Add wayland init (upstream)
- **25.11.25:** - Update project repo name (upstream)
- **15.09.25:** - Rebase to Ubuntu Noble and Selkies (upstream)
