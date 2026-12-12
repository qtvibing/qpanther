#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

what=${1:-real}
shift || true

gen=()
name=real
if [[ $what == plant:* ]]; then
  IFS=: read -r _ s1 off <<<"$what"
  name=plant_${s1}_$off
  gen=(--plant "$s1" --plant-offset "$off")
fi

out=build/$name
mkdir -p "$out"
python3 tools/gen_tables.py --out "$out/tables.zig" "${gen[@]}"

zig build-exe -O ReleaseFast -mcpu=native -femit-bin="$out/qpanther" "$@" \
  --dep tables -Mroot=src/main.zig -Mtables="$out/tables.zig"
echo "$out/qpanther"
