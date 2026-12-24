#!/bin/sh
# Compiles the units with the options of Arti Studio, and runs the tests without a screen.
# ARTI_STUDIO is the folder of the sources of Arti Studio, when it is not next to this one.
# Set FPC to the compiler to choose another one.
set -e
cd "$(dirname "$0")/.."
ARTI_STUDIO=${ARTI_STUDIO:-$(cd .. && pwd)/arti-studio}
if [ ! -f "$ARTI_STUDIO/src/vcl/Vcl.Controls.pas" ]; then
  echo "There is no Arti Studio in $ARTI_STUDIO. Set ARTI_STUDIO." >&2
  exit 1
fi
PACKAGE_PATHS="-dVCL_HEADLESS -Fusrc -Fu$ARTI_STUDIO/src/vcl
  -Fu$ARTI_STUDIO/src/vcl/lnet -Fi$ARTI_STUDIO/src/vcl/lnet"
. scripts/fpc.sh
OUT=build/tests
rm -rf "$OUT"
mkdir -p "$OUT"
# Names of units of the VCL would replace them.
for file in src/*.pas; do
  name=$(basename "$file" .pas)
  if ls "$ARTI_STUDIO/src/vcl" | grep -iqE "^(Vcl\.)?$name\.pas$"; then
    echo "$name is a unit of the VCL." >&2
    exit 1
  fi
done
compile -v0e -gl "-FU$OUT" "-FE$OUT" tests/CompatTests.dpr
"$OUT/CompatTests"
