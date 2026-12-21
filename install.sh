#!/usr/bin/env bash
# Link each skills/<name> into omp's user skill directory. Safe to run again.
set -euo pipefail

src=$(cd "$(dirname "${BASH_SOURCE[0]}")/skills" && pwd)
dest=${OMP_SKILLS_DIR:-$HOME/.omp/agent/skills}
mkdir -p "$dest"

# Drop links to skills this repo no longer has (renamed or removed).
for link in "$dest"/*; do
	[[ -L $link && ! -e $link && $(readlink "$link") == "$src"/* ]] || continue
	rm "$link"
	echo "removed ${link##*/} (no longer in $src)"
done

for dir in "$src"/*/; do
	dir=${dir%/}
	name=${dir##*/}
	target=$dest/$name
	if [[ -L $target ]]; then
		[[ $(readlink "$target") == "$dir" ]] && { echo "ok      $name"; continue; }
		ln -sfn "$dir" "$target"
		echo "updated $name -> $dir"
	elif [[ -e $target ]]; then
		echo "skipped $name: $target exists and is not a symlink" >&2
	else
		ln -s "$dir" "$target"
		echo "linked  $name -> $dir"
	fi
done

for tool in jq git tern; do
	command -v "$tool" >/dev/null 2>&1 || echo "warning: $tool not found (needed by session)" >&2
done
command -v gh >/dev/null 2>&1 || echo "note: gh not found (session pr/cleanup use it)" >&2
