#!/usr/bin/env bash
set -eo pipefail

fail() {
  printf '%s\n' "$*" >&2
  exit 1
}

repo_root=$(git rev-parse --show-toplevel) || fail "Run this script inside a Git repository."
cd -- "$repo_root"
[[ ! -L input && -d input ]] || fail "input must be a directory, not a symlink."
[[ ! -L input/paths.nul && -f input/paths.nul ]] || fail "Missing regular input/paths.nul manifest."

names=()
paths=()
while true; do
  name=
  if ! IFS= read -r -d '' name; then
    [[ -z $name ]] || fail "Invalid paths.nul: unterminated filename."
    break
  fi
  IFS= read -r -d '' path || fail "Invalid paths.nul: missing NUL-terminated path."
  case "$name" in
    *.txt) ;;
    *) fail "Invalid manifest filename: $name" ;;
  esac
  case "$name" in
    */*|*\\*) fail "Unsafe manifest filename: $name" ;;
  esac
  case "$path" in
    ""|/*|*/|*//*|*\\*) fail "Unsafe destination path: $path" ;;
  esac
  case "${path%%/*}" in
    .[gG][iI][tT]|[iI][nN][pP][uU][tT]|[oO][uU][tT][pP][uU][tT])
      fail "Protected destination path: $path" ;;
  esac
  remaining=$path
  while true; do
    part=${remaining%%/*}
    case "$part" in
      ""|.|..|*:*|*.) fail "Unsafe destination component: $part" ;;
    esac
    [[ $part != *" " ]] || fail "Unsafe destination component: $part"
    [[ $remaining == */* ]] || break
    remaining=${remaining#*/}
  done
  for ((i = 0; i < ${#names[@]}; i++)); do
    [[ ${names[i]} != "$name" && ${paths[i]} != "$path" ]] ||
      fail "Duplicate manifest filename or destination: $name => $path"
    [[ ${paths[i]} != "$path/"* && $path != "${paths[i]}/"* ]] ||
      fail "Conflicting file and directory destinations: ${paths[i]} and $path"
  done
  names+=("$name")
  paths+=("$path")
done < input/paths.nul

sources=()
destinations=()
shopt -s nullglob dotglob
for source in input/*; do
  [[ $source != input/paths.nul ]] || continue
  [[ ! -L $source ]] || fail "Refusing to import a symlink: $source"
  [[ -f $source ]] || continue
  name=${source#input/}
  destination=
  for ((i = 0; i < ${#names[@]}; i++)); do
    if [[ ${names[i]} == "$name" ]]; then
      destination=${paths[i]}
      break
    fi
  done
  [[ -n $destination ]] || fail "No manifest mapping for input file: $name"
  remaining=$destination
  current=.
  while true; do
    part=${remaining%%/*}
    current=$current/$part
    [[ ! -L $current ]] || fail "Refusing to import through a symlink: $current"
    if [[ $remaining == */* ]]; then
      [[ ! -e $current || -d $current ]] || fail "Parent is not a directory: $current"
      remaining=${remaining#*/}
    else
      [[ ! -e $current || -f $current ]] || fail "Destination is not a file: $current"
      break
    fi
  done
  sources+=("$source")
  destinations+=("$destination")
done

for ((i = 0; i < ${#sources[@]}; i++)); do
  destination=${destinations[i]}
  parent=.
  [[ $destination != */* ]] || parent=${destination%/*}
  mkdir -p -- "$parent"
  cp -- "${sources[i]}" "./$destination"
done
printf 'Imported %s file(s) from %s/input\n' "${#sources[@]}" "$repo_root"
