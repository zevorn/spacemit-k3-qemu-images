#!/bin/sh
set -eu

root_dir="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
dist_dir="${1:-${root_dir}/dist}"
image="spacemit-k3-qemu-builder:v1.0.2-qemu2"
volume="spacemit-k3-qemu-build-$$"
jobs="${JOBS:-1}"

cleanup()
{
    docker volume rm -f "${volume}" >/dev/null 2>&1 || true
}
trap cleanup EXIT HUP INT TERM

mkdir -p "${dist_dir}"
docker build --platform linux/amd64 -t "${image}" "${root_dir}"
docker volume create "${volume}" >/dev/null
docker run --rm --platform linux/amd64 \
    -e JOBS="${jobs}" \
    -v "${volume}:/work" \
    -v "${root_dir}:/recipe:ro" \
    -v "${dist_dir}:/dist" \
    "${image}" /recipe/scripts/build-in-container.sh
