#!/bin/bash

set -xeu -o pipefail

MOD_NAME="npc_armor"
# CI sets these from build.yml, whose env block also keys the download cache.
SFALL_VERSION=${SFALL_VERSION:-4.5.2}
MPACK_VERSION=${MPACK_VERSION:-4.5.2}
DAT3_VERSION="v0.11.5"
DAT3_URL="https://github.com/BGforgeNet/dat3/releases/download/${DAT3_VERSION}/dat3"
EXTRA_DIR="$(realpath extra)"
BIN_DIR="$EXTRA_DIR/bin"
# Versioned names, so a version bump never runs a stale download.
DAT3="$BIN_DIR/dat3-$DAT3_VERSION"
# zlib level for every .dat: 6 packs in under half the time of 9, for archives about 1% larger.
DAT3_LEVEL=6
# Release archives, fetched only when missing; CI caches this directory.
DOWNLOADS_DIR="$EXTRA_DIR/downloads"
data_dir="$(realpath data)"
release_dir="$(realpath release)"
mods_dir="${release_dir}/mods"

# Download once, through a temporary name, so an interrupted download is never taken for a complete one.
function fetch() {
    local url="$1"
    local path="$2"
    if [[ ! -f "$path" ]]; then
        mkdir -p "$(dirname "$path")"
        wget -nv -O "$path.part" "$url"
        mv "$path.part" "$path"
    fi
}

fetch "$DAT3_URL" "$DAT3"
chmod +x "$DAT3"

# package filename
short_sha="$(git rev-parse --short HEAD)"
version="git$short_sha"
if [[ -n "${GITHUB_REF-}" ]]; then
    if echo "$GITHUB_REF" | grep "refs/tags"; then # tagged
        # shellcheck disable=SC2001 # we are fine with sed, thank you
        version="$(echo "$GITHUB_REF" | sed 's|refs\/tags\/||')"
    fi
fi
zip="${MOD_NAME}_${version}.zip"

# prepare
mkdir -p "$mods_dir"
cd "$data_dir"

mpack_archive="$DOWNLOADS_DIR/modderspack_$MPACK_VERSION.7z"
fetch "https://sourceforge.net/projects/sfall/files/Modders%20pack/modderspack_$MPACK_VERSION.7z/download" "$mpack_archive"
sfall_archive="$DOWNLOADS_DIR/sfall_$SFALL_VERSION.7z"
fetch "https://sourceforge.net/projects/sfall/files/sfall/sfall_$SFALL_VERSION.7z/download" "$sfall_archive"

# script and ini from modderspack
7zr e "$mpack_archive" mods/gl_npcarmor.int mods/npcarmor.ini
mv npcarmor.ini "$mods_dir/"
mkdir -p scripts
mv gl_npcarmor.int scripts/

# sfall
7zr e "$sfall_archive" ddraw.dll
mv ddraw.dll "$release_dir"/

# pack .dat
"$DAT3" a -c "$DAT3_LEVEL" -C "$data_dir" "$mods_dir/${MOD_NAME}.dat" '*'

cd "$release_dir"

# .dat files are already compressed: storing them is far faster, deflate gains nothing.
zip -r -n .dat "$zip" ./*
mv "$zip" ..
