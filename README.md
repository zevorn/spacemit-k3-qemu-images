# SpacemiT K3 QEMU boot artifacts

This repository publishes reproducible boot artifacts for QEMU's
`k3-pico-itx` machine. The artifacts are built from the pinned SpacemiT K3
Buildroot SDK v1.0.2 sources and are intended for QEMU functional tests.
They are not complete board images and are not intended for flashing to
hardware.

Two boot chains are covered:

```text
QEMU reset vector -> OpenSBI fw_dynamic.bin -> Linux Image -> initramfs
QEMU reset vector -> OpenSBI fw_dynamic.bin -> U-Boot -> SD -> Linux
```

The first path lets QEMU load the kernel, initramfs, and external device tree
directly. The second path enters U-Boot proper in supervisor mode and makes
U-Boot load the kernel, device tree, and initramfs from a modeled K3 SDHCI
controller. OpenSBI provides the SBI runtime for both paths.

Neither path emulates the K3 BootROM, bootinfo parser, U-Boot SPL, or LPDDR
training. QEMU provides initialized RAM and starts generic OpenSBI directly.
The U-Boot artifact is U-Boot proper only; the recipe carries two narrow
runtime patches for fixed input clocks and SDHCI completion at the timeout
boundary.

## Release files

Each release contains:

- `Image`: Linux built with the SDK `k3_defconfig`, with its bundled hardware
  rootfs disabled in favor of the separate test initramfs
- `fw_dynamic.bin`: OpenSBI firmware built with the minimal generic config
- `k3-qemu-initramfs.cpio.gz`: minimal Buildroot/BusyBox initramfs
- `k3-pico-itx-qemu.dtb`: device tree for QEMU's Linux-first K3 subset
- `u-boot.bin`: K3 U-Boot proper, built without SPL
- `k3-pico-itx-qemu-uboot.dtb`: device tree used while U-Boot is running
- `k3-pico-itx-qemu-linux-sd.dtb`: Linux device tree with the modeled SDHCI
- `k3-qemu-sd.raw.xz`: compressed 128 MiB GPT SD image containing the Linux
  kernel, device tree, initramfs, and deterministic U-Boot environment
- `SHA256SUMS`: hashes consumed by the QEMU functional test

Exact source commits, toolchain hashes, and the build environment are recorded
in [SOURCES.md](SOURCES.md).

## Published release

The artifacts for the U-Boot and SD boot path are published in the
[`sdk-v1.0.2-qemu2` release](https://github.com/zevorn/spacemit-k3-qemu-images/releases/tag/sdk-v1.0.2-qemu2).
Download all release assets and verify them against the published manifest
before use:

```sh
gh release download sdk-v1.0.2-qemu2 \
    --repo zevorn/spacemit-k3-qemu-images \
    --dir k3-qemu2
(cd k3-qemu2 && sha256sum -c SHA256SUMS)
```

## Rebuild

Docker with `linux/amd64` support is required because the official SpacemiT
toolchain is an x86-64 Linux archive.

```sh
./scripts/build.sh
```

The script uses a disposable Docker volume so Linux can also be built on
case-insensitive hosts. It defaults to one build job for reliable amd64
emulation; set `JOBS` explicitly to build Linux in parallel. OpenSBI and
U-Boot are kept serial for stable binary layout, and the vendor Buildroot
snapshot is kept serial to avoid host-tool regeneration races. Final files
are written to `dist/`.

## Run Linux directly

```sh
qemu-system-riscv64 \
    -machine k3-pico-itx \
    -bios fw_dynamic.bin \
    -kernel Image \
    -initrd k3-qemu-initramfs.cpio.gz \
    -dtb k3-pico-itx-qemu.dtb \
    -append 'earlycon=uart8250,mmio32,0xd4017000,115200 console=ttyS0,115200 rdinit=/init' \
    -nographic -no-reboot
```

A successful boot prints `K3-QEMU: Linux boot successful` after all eight
X100 harts are online.

## Run Linux through U-Boot and SD

Decompress the SD image, then run U-Boot proper as OpenSBI's next stage:

```sh
xz -dk k3-qemu-sd.raw.xz

qemu-system-riscv64 \
    -machine k3-pico-itx \
    -bios fw_dynamic.bin \
    -kernel u-boot.bin \
    -dtb k3-pico-itx-qemu-uboot.dtb \
    -drive file=k3-qemu-sd.raw,if=sd,format=raw,snapshot=on \
    -nographic -no-reboot
```

U-Boot imports `env_k3.txt` from the SD boot partition, then loads the Linux
kernel, Linux device tree, and initramfs from the same partition. A successful
run prints `K3-QEMU: Starting kernel from SD` before Linux, followed by
`K3_LINUX_MVP_PASS` from the initramfs.
