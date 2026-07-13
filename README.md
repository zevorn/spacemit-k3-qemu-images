# SpacemiT K3 QEMU boot artifacts

This repository publishes reproducible boot artifacts for QEMU's
`k3-pico-itx` machine. The artifacts are built from the pinned SpacemiT K3
Buildroot SDK v1.0.2 sources and are intended for QEMU functional tests.
They are not complete board images and are not intended for flashing to
hardware.

The tested boot chain is deliberately small:

```text
QEMU reset vector -> OpenSBI fw_dynamic.bin -> Linux Image -> initramfs
```

U-Boot is not part of this path. QEMU loads the kernel, initramfs, and
external device tree directly, while OpenSBI provides the SBI runtime used by
Linux.

## Release files

Each release contains:

- `Image`: Linux built with the SDK `k3_defconfig`, with its bundled hardware
  rootfs disabled in favor of the separate test initramfs
- `fw_dynamic.bin`: OpenSBI firmware built with the minimal generic config
- `k3-qemu-initramfs.cpio.gz`: minimal Buildroot/BusyBox initramfs
- `k3-pico-itx-qemu.dtb`: device tree for QEMU's Linux-first K3 subset
- `SHA256SUMS`: hashes consumed by the QEMU functional test

Exact source commits, toolchain hashes, and the build environment are recorded
in [SOURCES.md](SOURCES.md).

## Rebuild

Docker with `linux/amd64` support is required because the official SpacemiT
toolchain is an x86-64 Linux archive.

```sh
./scripts/build.sh
```

The script uses a disposable Docker volume so Linux can also be built on
case-insensitive hosts. It defaults to one build job for reliable amd64
emulation; set `JOBS` explicitly to enable parallel builds. Final files are
written to `dist/`.

## Run with QEMU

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
