#!/bin/sh
#
# Check that the structs in unit-wasm.h have the same layout as the
# structs that FreeUnit writes into the module's memory.
#
# The host fills struct nxt_wasm_request_s (src/wasm/nxt_wasm.h in
# FreeUnit) in its own ABI: x86_64, i386, aarch64, and so on.  The guest
# reads it as struct luw_req in the wasm32 ABI.  The two headers are
# separate copies, so a change to either one breaks the other with no
# build error.  This script compiles both headers against one table of
# offsets, field widths and sizes: the guest for wasm32, the host for
# each target in HOST_TARGETS.
#
# Usage: tools/check-layout.sh [path/to/nxt_wasm.h]
#
# Without an argument only the guest header is checked.  Needs clang;
# no sysroot, because the check uses -ffreestanding.

set -eu

top=$(cd "$(dirname "$0")/.." && pwd)
host_hdr=${1:-}
CLANG=${CLANG:-clang}
HOST_TARGETS=${HOST_TARGETS:-"x86_64-linux-gnu i386-linux-gnu aarch64-linux-gnu armv7-linux-gnueabihf"}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# guest-struct  host-struct  guest-field  host-field  offset  width
# A field of "-" means sizeof the struct, given in the offset column.
# The width of a flexible array member "x[0]" is the size of one element.
# Every member is listed, padding too: a narrower field followed by new
# padding keeps all offsets and the struct size, but not the width.
cat > "$tmp/layout" <<'EOF'
luw_hdr_field nxt_wasm_http_field_s name_off name_off 0 4
luw_hdr_field nxt_wasm_http_field_s name_len name_len 4 4
luw_hdr_field nxt_wasm_http_field_s value_off value_off 8 4
luw_hdr_field nxt_wasm_http_field_s value_len value_len 12 4
luw_hdr_field nxt_wasm_http_field_s - - 16 -
luw_req nxt_wasm_request_s method_off method_off 0 4
luw_req nxt_wasm_request_s method_len method_len 4 4
luw_req nxt_wasm_request_s version_off version_off 8 4
luw_req nxt_wasm_request_s version_len version_len 12 4
luw_req nxt_wasm_request_s path_off path_off 16 4
luw_req nxt_wasm_request_s path_len path_len 20 4
luw_req nxt_wasm_request_s query_off query_off 24 4
luw_req nxt_wasm_request_s query_len query_len 28 4
luw_req nxt_wasm_request_s remote_off remote_off 32 4
luw_req nxt_wasm_request_s remote_len remote_len 36 4
luw_req nxt_wasm_request_s local_addr_off local_addr_off 40 4
luw_req nxt_wasm_request_s local_addr_len local_addr_len 44 4
luw_req nxt_wasm_request_s local_port_off local_port_off 48 4
luw_req nxt_wasm_request_s local_port_len local_port_len 52 4
luw_req nxt_wasm_request_s server_name_off server_name_off 56 4
luw_req nxt_wasm_request_s server_name_len server_name_len 60 4
luw_req nxt_wasm_request_s content_len content_len 64 8
luw_req nxt_wasm_request_s total_content_sent total_content_sent 72 8
luw_req nxt_wasm_request_s content_sent content_sent 80 4
luw_req nxt_wasm_request_s content_off content_off 84 4
luw_req nxt_wasm_request_s request_size request_size 88 4
luw_req nxt_wasm_request_s nr_fields nfields 92 4
luw_req nxt_wasm_request_s tls tls 96 4
luw_req nxt_wasm_request_s __pad __pad 100 4
luw_req nxt_wasm_request_s fields[0] fields[0] 104 16
luw_req nxt_wasm_request_s - - 104 -
luw_resp nxt_wasm_response_s size size 0 4
luw_resp nxt_wasm_response_s data[0] data[0] 4 1
luw_resp_hdr nxt_wasm_response_fields_s nr_fields nfields 0 4
luw_resp_hdr nxt_wasm_response_fields_s fields[0] fields[0] 4 16
luw_resp nxt_wasm_response_s - - 4 -
luw_resp_hdr nxt_wasm_response_fields_s - - 4 -
EOF

# $1: column of the struct name, $2: column of the field name
asserts() {
	awk -v s="$1" -v f="$2" '{
		if ($f == "-") {
			printf "_Static_assert(sizeof(struct %s) == %s, \"sizeof(struct %s)\");\n", $s, $5, $s
			next
		}
		m = $f
		sub(/\[0\]$/, "", m)
		printf "_Static_assert(offsetof(struct %s, %s) == %s, \"struct %s: %s offset\");\n", $s, m, $5, $s, m
		printf "_Static_assert(sizeof(((struct %s *) 0)->%s) == %s, \"struct %s: %s width\");\n", $s, $f, $6, $s, m
	}' "$tmp/layout"
}

{
	echo '#include <stddef.h>'
	echo '#include <unit/unit-wasm.h>'
	asserts 1 3
} > "$tmp/guest.c"

$CLANG --target=wasm32-unknown-unknown -ffreestanding -fsyntax-only \
	-I"$top/src/c/include" "$tmp/guest.c"
echo "guest unit-wasm.h (wasm32): ok"

[ -n "$host_hdr" ] || exit 0

{
	echo '#include <stddef.h>'
	echo '#include <stdint.h>'
	echo 'typedef struct nxt_wasm_http_field_s nxt_wasm_http_field_t;'
	for s in nxt_wasm_http_field_s nxt_wasm_request_s \
		 nxt_wasm_response_s nxt_wasm_response_fields_s
	do
		out=$(sed -n "/^struct $s {/,/^};/p" "$host_hdr")
		if [ -z "$out" ]; then
			echo "struct $s not found in $host_hdr" >&2
			exit 1
		fi
		printf '%s\n' "$out"
	done
	asserts 2 4
} > "$tmp/host.c"

for t in $HOST_TARGETS; do
	$CLANG --target="$t" -ffreestanding -fsyntax-only "$tmp/host.c"
	echo "host nxt_wasm.h ($t): ok"
done
