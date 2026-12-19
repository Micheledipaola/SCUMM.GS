#!/bin/bash
# build_scumm.sh - builds the disk for the SCUMM interpreter on the IIGS.
#
# Usage:  ./build_scumm.sh [folder holding the .LFL files]
#
# What lands on the disk is the interpreter plus the game's own original
# files, renamed L00.LFL...L53.LFL because ProDOS wants a name to start
# with a letter. Nothing else: no pre-converted rooms, the IIGS does the
# decompression itself.
set -e
cd "$(dirname "$0")"
ROOT="$PWD"

SRC="${1:-data}"
MERLIN32="${MERLIN32:-/Users/Michele/EMU/IIGS/Merlin32/Merlin32}"
MERLIN_HOME="$(cd "$(dirname "$MERLIN32")" && pwd)"
CADIUS="${CADIUS:-$ROOT/tools/bin/cadius}"
# Merlin32 1.2 treats CR in *.Macs.s as part of the opcode, so MAC never
# matches. Give it a Unix-LF copy of the toolkit macros.
MACRO_DIR="$ROOT/macros"
mkdir -p "$MACRO_DIR"
python3 - "$MERLIN_HOME/Library" "$MACRO_DIR" <<'PY'
import sys
from pathlib import Path
src, dst = Path(sys.argv[1]), Path(sys.argv[2])
for p in src.glob('*.Macs.s'):
    (dst / p.name).write_bytes(p.read_bytes().replace(b'\r\n', b'\n').replace(b'\r', b'\n'))
PY
mkdir -p "$MACRO_DIR/4"
for m in Util Locator Mem Misc Event Qd Sound QdAux Window Menu Ctl Line Dialog Std List; do
  cp "$MACRO_DIR/${m}.Macs.s" "$MACRO_DIR/4/${m}.Macs"
done

if [ ! -f src/fontdata.s ]; then
  echo "==> font: the one drawn for this project"
  cp src/font_orig.s src/fontdata.s
else
  echo "==> font: src/fontdata.s"
fi

DISK="$ROOT/../SCUMM.2mg"
# Save games are SAVE0..SAVE9 next to the LFL files (MM/ or ZAK/).
# CREATEVOLUME wipes the volume, so pull them off first and put them back.
KEEP_SAVES="$ROOT/keep_saves"
preserve_saves() {
  local img="$1"
  [ -f "$img" ] || return 0
  command -v "$CADIUS" >/dev/null 2>&1 || return 0
  mkdir -p "$KEEP_SAVES/MM" "$KEEP_SAVES/ZAK"
  local tmp="$ROOT/.save_extract"
  rm -rf "$tmp"
  mkdir -p "$tmp"
  echo "==> keep saves from $(basename "$img")"
  local g slot
  for g in MM ZAK; do
    for slot in 0 1 2 3 4 5 6 7 8 9; do
      rm -rf "$tmp"/*
      if "$CADIUS" EXTRACTFILE "$img" "/SCUMM/$g/SAVE$slot" "$tmp" >/dev/null 2>&1; then
        # Cadius names the file SAVE0#xxxxxx; keep a plain SAVE0 for staging.
        local f
        f=$(find "$tmp" -maxdepth 1 -type f \( -name "SAVE$slot" -o -name "SAVE$slot#*" \) | head -1)
        if [ -n "$f" ]; then
          cp "$f" "$KEEP_SAVES/$g/SAVE$slot"
          echo "    $g/SAVE$slot"
        fi
      fi
    done
  done
  rm -rf "$tmp"
}

echo "==> 65816 assembly"
# Merlin32 v1.2: merlin32 [-V] <macro_folder> <source>
"$MERLIN32" -V "$MACRO_DIR" "$ROOT/src/scumm.s"

# Every disk we can lay hands on is searched, and the last one wins: so a
# disk played on the real machine, dropped into incoming/, beats whatever
# the last build left behind. Saved games live only inside the .2mg, so
# without that folder a new build always starts from nothing.
preserve_saves "$ROOT/build/SCUMM.2mg"
preserve_saves "$DISK"
shopt -s nullglob
for img in "$ROOT"/incoming/*.2mg "$ROOT"/incoming/*.po "$ROOT"/incoming/*.2MG; do
  preserve_saves "$img"
done
shopt -u nullglob

echo "==> disk"
rm -rf stage build/SCUMM.2mg
mkdir -p build      # a fresh clone has no build/, and cadius cannot create the image there
mkdir -p stage/MM
cp src/SCUMM stage/
shopt -s nullglob
for f in "$SRC"/[0-9][0-9].LFL "$SRC"/L[0-9][0-9].LFL; do
  n=$(basename "$f" .LFL)
  n=${n#L}
  cp "$f" "stage/MM/L$n.LFL"
done
shopt -u nullglob

if ! ls stage/MM/L??.LFL >/dev/null 2>&1; then
  echo "No .LFL files in $SRC" >&2
  exit 1
fi

ZAK="${ZAK:-/Users/Michele/EMU/IIGS/out/ZakEnh}"
if [ -d "$ZAK" ]; then
  echo "==> Zak: $ZAK"
  mkdir -p stage/ZAK
  for f in "$ZAK"/*; do
    n=$(basename "$f")
    [[ "$n" =~ ^L?([0-9][0-9])\.[Ll][Ff][Ll]$ ]] || continue
    cp "$f" "stage/ZAK/L${BASH_REMATCH[1]}.LFL"
  done
  # Costume 31 cel +104 side hat: clear the colour-1 bar under the brim
  # (blob over the glasses stems). Staged LFL only.
  echo "==> Zak: punch costume 31 hat stem-blob"
  python3 "$ROOT/tools/patch_zak_arm.py" stage/ZAK "$ZAK"
  # The game's own PCjr sound resources, run offline into DOC events.
  echo "==> Zak: sounds (ZMUS)"
  # A General MIDI arrangement of the main titles (sound 95), if one is at
  # music/ZAKTHEME.MID: not part of the repository, like the game's data.
  THEME=""
  if [ -f "$ROOT/music/ZAKTHEME.MID" ]; then
    echo "    main titles from music/ZAKTHEME.MID"
    THEME="--theme=95=$ROOT/music/ZAKTHEME.MID"
  fi
  # A recording of a fire (sound 80, the fire pit's crackle) in place of the
  # PCjr noise, if there is one at music/FIRE.mp3: not in the repository.
  FIRE=""
  if [ -f "$ROOT/music/FIRE.mp3" ]; then
    echo "    fire from music/FIRE.mp3"
    FIRE="--fire=80=$ROOT/music/FIRE.mp3"
  fi
  if [ -f "$ROOT/music/SNORE.mp3" ]; then
    echo "    snore from music/SNORE.mp3"
    FIRE="$FIRE --snore=81=$ROOT/music/SNORE.mp3"
  fi
  # The doors (10, 11) and the squirrel (93) were silenced: through the music's
  # softened noise they were a dull puff. Now they play the raw noise (RAW_NOISE).
  # The Amiga release's own samples, where its rooms are at hand (not in the
  # repository, like the rest of the game's data): ScummVM's player_v2a.cpp
  # says which sound is which. ZAK_AMIGA_SOUNDS chooses them.
  AMIGA=""
  ZAKAMIGA="${ZAKAMIGA:-$ROOT/private/data/ZakAmiga}"
  if [ -d "$ZAKAMIGA" ]; then
    echo "    Amiga samples from $ZAKAMIGA"
    AMIGA="--amiga=$ZAKAMIGA:${ZAK_AMIGA_SOUNDS:-all}"
  fi
  python3 "$ROOT/tools/zak_music.py" "$ZAK" stage/ZAK/ZMUS $THEME $FIRE $AMIGA | tail -1
  # The pipe hides zak_music.py's exit status: a missing ZMUS is the failure.
  [ -s stage/ZAK/ZMUS ] || { echo "zak_music.py failed: no stage/ZAK/ZMUS" >&2; exit 1; }
else
  echo "==> no Zak folder at $ZAK - the disk goes out with /MM alone." >&2
  echo "    Zak's files go in through ZAK=<folder>, not as the argument:" >&2
  echo "    the argument fills /MM." >&2
fi

echo "==> Amiga SFX (no music), GSFX banks"
AMIGA_2MG="${AMIGA_2MG:-$ROOT/../altri SCUMM/SCUMM-AMIGA.2mg}"
rm -f stage/MM/SFX stage/MM/SFXI stage/MM/SFX[0-9]
if [ -f "$AMIGA_2MG" ]; then
  python3 "$ROOT/tools/sfx_amiga.py" --from-2mg "$AMIGA_2MG" stage/MM/SFX
else
  if [ -f "$ROOT/cache_sfx/SFXI" ]; then
    echo "No Amiga disk at $AMIGA_2MG - using the SFX converted earlier (cache_sfx/)"
    cp "$ROOT"/cache_sfx/SFX* stage/MM/
  else
    echo "No Amiga disk at $AMIGA_2MG and no cache_sfx/ - SFX omitted" >&2
  fi
fi
# Whenever the SFX were produced, keep a copy for builds without the Amiga disk.
if [ -f stage/MM/SFXI ]; then
  mkdir -p "$ROOT/cache_sfx"
  cp stage/MM/SFX* "$ROOT/cache_sfx/"
fi

# Maniac's music, best source first: the NES scores (a ROM in rom/, or the
# ZMUS made from it earlier), then the Amiga scores (data-amiga), then the
# game's own PCjr score. MM_MUSIC=amiga skips the NES.
# The NES scores go through tools/nes_music.py, the model of the NES sound
# driver on the extra voices. MM_MUSIC=fourvoices uses the conversion of
# October 30 instead (tools/nes_four_voices.py): the four PCjr voices and
# sampled drums of Zak's player, plainer but without the chip's envelopes.
NES_TOOL=nes_music.py
[ "${MM_MUSIC:-nes}" = "fourvoices" ] && NES_TOOL=nes_four_voices.py
echo "==> Maniac: music"
rm -f stage/MM/MUSI stage/MM/MUS0 stage/MM/MUSQ stage/MM/ZMUS
NES_ROM="${NES_ROM:-$ROOT/rom/Maniac_Mansion_Italy.nes}"
mkdir -p "$ROOT/music" "$ROOT/cache_nes" "$ROOT/cache_mus"
[ -f "$ROOT/music/map.txt" ] || printf 'intro 58\namiga50 50\namiga58 58\n' > "$ROOT/music/map.txt"
if [ "${MM_MUSIC:-nes}" != "amiga" ] && [ -f "$NES_ROM" ]; then
  echo "    NES scores through tools/$NES_TOOL"
  python3 "$ROOT/tools/$NES_TOOL" "$NES_ROM" stage/MM/ZMUS "$SRC" | tail -1
  cp stage/MM/ZMUS "$ROOT/cache_nes/ZMUS"
elif [ "${MM_MUSIC:-nes}" != "amiga" ] && [ -f "$ROOT/cache_nes/ZMUS" ]; then
  cp "$ROOT/cache_nes/ZMUS" stage/MM/ZMUS
elif [ -d "$ROOT/data-amiga" ]; then
  python3 "$ROOT/tools/pack_music.py" --amiga-2mg "$ROOT/data-amiga" --map "$ROOT/music/map.txt" --out stage/MM/MUS | tail -3
  cp stage/MM/MUS[I0Q] "$ROOT/cache_mus/"
elif [ -f "$ROOT/cache_mus/MUSI" ]; then
  cp "$ROOT"/cache_mus/MUS* stage/MM/
else
  echo "no Amiga/NES music available - Maniac plays the PCjr score" >&2
  python3 "$ROOT/tools/zak_music.py" "$SRC" stage/MM/ZMUS --only 50,55,58,70 --plain | tail -1
fi

echo "==> Finder icon"
# Michele's icon, forks and all. The resource fork is what the Finder
# really draws from, so it travels beside the data fork, and the line in
# _FileInformation.txt is the one Cadius wrote when the icon came off
# his disk - type, version and the Finder info bytes included.
if [ -f "$ROOT/icons/SCUMM" ]; then
  mkdir -p stage/Icons
  cp "$ROOT/icons/SCUMM" stage/Icons/SCUMM
  if [ -f "$ROOT/icons/SCUMM_ResourceFork.bin" ]; then
    cp "$ROOT/icons/SCUMM_ResourceFork.bin" stage/Icons/SCUMM_ResourceFork.bin
  fi
  if [ -f "$ROOT/icons/SCUMM.info" ]; then
    cp "$ROOT/icons/SCUMM.info" stage/Icons/_FileInformation.txt
  else
    echo "SCUMM=Type(CA),AuxType(0000),VersionCreate(70),MinVersion(BE),Access(E3)" \
      > stage/Icons/_FileInformation.txt
  fi
else
  echo "    no icons/SCUMM here - the disk goes out without it"
fi

# Put saved games back into the staged folders (MM and/or ZAK).
restored=0
for g in MM ZAK; do
  [ -d "$KEEP_SAVES/$g" ] || continue
  [ -d "stage/$g" ] || continue
  shopt -s nullglob
  for f in "$KEEP_SAVES/$g"/SAVE[0-9]; do
    cp "$f" "stage/$g/"
    restored=$((restored + 1))
  done
  shopt -u nullglob
done
if [ "$restored" -gt 0 ]; then
  echo "==> restore $restored save(s) onto the new disk"
fi

# Which build this is: date and time, the commit, and a + when the sources
# differ from it. It names a copy of the image (build/SCUMM-<id>.2mg) and
# goes on the disk as a text file, BUILD, so a disk renamed later still says.
# Italian time, where the disks are tried (BUILD_TZ to change it).
BUILD_ID="$(TZ="${BUILD_TZ:-Europe/Rome}" date +%Y%m%d-%H%M)-$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo nogit)"
git -C "$ROOT" diff --quiet HEAD -- src tools build_scumm.sh 2>/dev/null || BUILD_ID="$BUILD_ID+"
echo "==> build $BUILD_ID"
printf 'SCUMM.GS build %s\r' "$BUILD_ID" > stage/BUILD
{
  echo "SCUMM=Type(B3),AuxType(0000),VersionCreate(70),MinVersion(BE),Access(E3)"
  echo "BUILD=Type(04),AuxType(0000),VersionCreate(70),MinVersion(BE),Access(E3)"
} > stage/_FileInformation.txt
for f in stage/MM/L??.LFL stage/MM/SFX* stage/MM/MUS* stage/MM/ZMUS stage/MM/SAVE[0-9]; do
  [ -f "$f" ] || continue
  echo "$(basename "$f")=Type(06),AuxType(0000),VersionCreate(70),MinVersion(BE),Access(E3)"
done > stage/MM/_FileInformation.txt
if [ -d stage/ZAK ]; then
  for f in stage/ZAK/L??.LFL stage/ZAK/ZMUS stage/ZAK/SAVE[0-9]; do
    [ -f "$f" ] || continue
    echo "$(basename "$f")=Type(06),AuxType(0000),VersionCreate(70),MinVersion(BE),Access(E3)"
  done > stage/ZAK/_FileInformation.txt
fi

if command -v "$CADIUS" >/dev/null 2>&1; then
  "$CADIUS" CREATEVOLUME build/SCUMM.2mg SCUMM 3200KB >/dev/null
  "$CADIUS" CREATEVOLUME "$DISK" SCUMM 3200KB >/dev/null
  "$CADIUS" ADDFOLDER "$DISK" /SCUMM/ ./stage >/dev/null
  # Same contents in build/ so a GS that mounts that image is not empty.
  "$CADIUS" ADDFOLDER build/SCUMM.2mg /SCUMM/ ./stage >/dev/null
  "$CADIUS" CATALOG "$DISK" | tail -3
else
  echo "==> cadius not in PATH, packing with tools/make_2mg.py"
  python3 tools/make_2mg.py "$DISK" stage
fi

cp "$DISK" "build/SCUMM-$BUILD_ID.2mg"
chmod a+rw "$DISK" build/SCUMM.2mg "build/SCUMM-$BUILD_ID.2mg"   # not read-only wherever it lands

echo
echo "Done: $DISK"
echo "      build/SCUMM-$BUILD_ID.2mg"