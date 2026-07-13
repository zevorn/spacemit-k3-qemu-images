#!/bin/sh
set -eu

linux_url=https://github.com/spacemit-com/linux-6.18.git
linux_commit=0ffac20d9ef93c572b649037213bbe20ef59a714
opensbi_url=https://github.com/spacemit-com/opensbi.git
opensbi_commit=e5fc30394ac18263fa045dcaef52f86f180ed512
buildroot_url=https://github.com/spacemit-com/buildroot.git
buildroot_commit=06a303b332a7216c6ca9360dd7c7f52a3fb8b1da
cross_compile=riscv64-unknown-linux-gnu-
jobs="${JOBS:-1}"

export SOURCE_DATE_EPOCH=1779807738
export KBUILD_BUILD_TIMESTAMP=2026-05-26T15:02:18Z
export KBUILD_BUILD_USER=spacemit
export KBUILD_BUILD_HOST=k3-sdk-v1.0.2
export KBUILD_BUILD_VERSION=1

clone_at()
{
    url="$1"
    commit="$2"
    destination="$3"

    git init -q "${destination}"
    git -C "${destination}" remote add origin "${url}"
    git -C "${destination}" fetch -q --depth=1 origin "${commit}"
    git -C "${destination}" checkout -q --detach FETCH_HEAD
    test "$(git -C "${destination}" rev-parse HEAD)" = "${commit}"
    test -z "$(git -C "${destination}" status --porcelain)"
}

mkdir -p /work/src /work/dl
clone_at "${linux_url}" "${linux_commit}" /work/src/linux
clone_at "${opensbi_url}" "${opensbi_commit}" /work/src/opensbi
clone_at "${buildroot_url}" "${buildroot_commit}" /work/src/buildroot

git -C /work/src/opensbi apply \
    /recipe/patches/opensbi/0001-sbi-guard-spacemit-platform-code.patch
install -m 0644 /recipe/configs/opensbi-qemu_defconfig \
    /work/src/opensbi/platform/generic/configs/qemu_defconfig
git -C /work/src/opensbi diff --check

make -C /work/src/linux O=/work/linux-out ARCH=riscv \
    CROSS_COMPILE="${cross_compile}" k3_defconfig
/work/src/linux/scripts/config --file /work/linux-out/.config \
    --set-str INITRAMFS_SOURCE ""
make -C /work/src/linux O=/work/linux-out ARCH=riscv \
    CROSS_COMPILE="${cross_compile}" olddefconfig
make -C /work/src/linux O=/work/linux-out ARCH=riscv \
    CROSS_COMPILE="${cross_compile}" -j"${jobs}" Image

make -C /work/src/opensbi O=/work/opensbi-out \
    CROSS_COMPILE="${cross_compile}" PLATFORM=generic \
    PLATFORM_DEFCONFIG=qemu_defconfig -j"${jobs}" \
    /work/opensbi-out/platform/generic/firmware/fw_dynamic.bin

make -C /work/src/buildroot O=/work/buildroot-out \
    BR2_DEFCONFIG=/recipe/configs/k3-qemu-initramfs_defconfig defconfig
make -C /work/src/buildroot O=/work/buildroot-out \
    BR2_DL_DIR=/work/dl -j"${jobs}"

dtc -I dts -O dtb -o /dist/k3-pico-itx-qemu.dtb \
    /recipe/dts/k3-pico-itx-qemu.dts
install -m 0644 /work/linux-out/arch/riscv/boot/Image /dist/Image
install -m 0644 \
    /work/opensbi-out/platform/generic/firmware/fw_dynamic.bin \
    /dist/fw_dynamic.bin
install -m 0644 /work/buildroot-out/images/rootfs.cpio.gz \
    /dist/k3-qemu-initramfs.cpio.gz

cd /dist
sha256sum Image fw_dynamic.bin k3-qemu-initramfs.cpio.gz \
    k3-pico-itx-qemu.dtb >SHA256SUMS
