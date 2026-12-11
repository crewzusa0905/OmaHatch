#!/bin/bash
# Builds a pre-baked Omarchy Linux disk.img for Underlay (zero first-boot
# download, instant account provisioning).
#
#   dist/build-omarchy-image.sh [-k Image] [-i builder.img] [-p PKGDIR]
#                               [-o target/omarchy-disk.img] [-s 24g] [-l LOG]
#
# Defaults to target/upstream-resources/builder/{Image.lzfse,builder.img} when
# -k or -i is omitted.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
size="${SIZE:-32g}"
kernel=""
initrd="$root/target/upstream-resources/builder/builder.img"
pkgs=""
out="$root/target/omarchy-disk.img"
log=""

while getopts k:i:p:o:s:l: o; do
    case $o in
        k) kernel=$OPTARG ;;
        i) initrd=$OPTARG ;;
        p) pkgs=$OPTARG ;;
        o) out=$OPTARG ;;
        s) size=$OPTARG ;;
        l) log=$OPTARG ;;
        *) echo "Usage: $0 [-k Image] [-i builder.img] -p PKGDIR [-o disk.img] [-s 24g] [-l LOG]" >&2; exit 2 ;;
    esac
done

: "${pkgs:?-p PKGDIR (directory holding linux-underlay, underlay-agent and underlay-guest packages)}"
[[ -f $initrd ]] || { echo "no builder initramfs at $initrd (pass -i)" >&2; exit 1; }

tmp_kernel=""
cleanup() {
    [[ -n $tmp_kernel ]] && rm -f "$tmp_kernel" || true
}
trap cleanup EXIT

if [[ -z $kernel ]]; then
    packed="$root/target/upstream-resources/builder/Image.lzfse"
    [[ -f $packed ]] || { echo "no kernel Image given (-k) and no $packed found" >&2; exit 1; }
    tmp_kernel=$(mktemp "${TMPDIR:-/tmp}/underlay-kernel.XXXXXX")
    python3 - "$packed" "$tmp_kernel" <<'PY'
import ctypes, ctypes.util, struct, sys
src_path, dst_path = sys.argv[1], sys.argv[2]
lib = ctypes.CDLL(ctypes.util.find_library("compression"))
COMPRESSION_LZFSE = 0x801
data = open(src_path, "rb").read()
assert data[:8] == b"ULIMAGE1", "not a ULIMAGE1 LZFSE file"
raw_size = struct.unpack("<Q", data[8:16])[0]
src = data[16:]
dst = ctypes.create_string_buffer(raw_size)
lib.compression_decode_buffer.restype = ctypes.c_size_t
lib.compression_decode_buffer.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_int]
n = lib.compression_decode_buffer(dst, raw_size, src, len(src), None, COMPRESSION_LZFSE)
assert n == raw_size, f"decoded {n} != {raw_size}"
open(dst_path, "wb").write(dst.raw)
PY
    kernel="$tmp_kernel"
fi

# 3584 MiB leaves comfortable headroom on an 8 GB Mac while giving pacman/zstd plenty of RAM.
export MEM="${MEM:-3584}"
export CPUS="${CPUS:-4}"

args=(-k "$kernel" -i "$initrd" -p "$pkgs" -o "$out" -s "$size" -c "$root/guest/image/omarchy")
[[ -n $log ]] && args+=(-l "$log")

"$root/dist/build-image.sh" "${args[@]}"
