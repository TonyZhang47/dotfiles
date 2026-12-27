#!/usr/bin/env bash
# Cap leftover user slices so background jobs cannot grow without a limit.
set -euo pipefail

uid=$(id -u)
root="/sys/fs/cgroup/user.slice/user-${uid}.slice/user@${uid}.service"
skip='^(app\.slice|session\.slice|memory-guard\.slice|_memory\.slice|init\.scope)$'

for dir in "$root"/*; do
    [[ -d "$dir" ]] || continue
    name=$(basename "$dir")
    [[ "$name" =~ $skip ]] && continue
    [[ -w "$dir/memory.max" ]] || continue
    echo 8589934592 >"$dir/memory.max" || true
    echo 7516192768 >"$dir/memory.high" || true
    echo 1073741824 >"$dir/memory.swap.max" || true
done
