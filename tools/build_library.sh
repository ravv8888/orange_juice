#!/bin/sh
# Rebuilds src/library.abc.z, the ActionScript 3 class library, from a checkout
# of Ruffle. Needs Java and Python 3.
#   sh tools/build_library.sh path/to/ruffle
# The uncompressed playerglobal.abc it leaves behind serves asc.jar's -import.
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
ruffle=$(cd "${1:?usage: build_library.sh path/to/ruffle}" && pwd)
out=$(mktemp -d)
cp -r "$ruffle/core/src/avm2/globals" "$out/globals"
globals="$out/globals"
# Two changes to Ruffle's files: ConvolutionFilter.clone() has misspelt names,
# and DisplacementMapFilter.clone() fails without a map or a point.
sed -i 's/this\.matrixull/this.matrix/; s/this\.preserveAlpharue/this.preserveAlpha/; s/this\.clamprue/this.clamp/' "$globals/flash/filters/ConvolutionFilter.as"
sed -i 's/this\.mapBitmap\.clone()/this.mapBitmap/; s/this\.mapPoint\.clone()/this.mapPoint ? this.mapPoint.clone() : null/' "$globals/flash/filters/DisplacementMapFilter.as"
# The file dialogs are Gander's own.
cp "$here/tools/as3/FileReference.as" "$here/tools/as3/FileReferenceList.as" "$globals/flash/net/"
java -classpath "$ruffle/tools/asc/asc.jar" macromedia.asc.embedding.ScriptCompiler \
  -optimize -builtin -apiversioning -version 9 -outdir "$out" -out library \
  "$globals/Toplevel.as" "$globals/globals.as"
python3 -c 'import sys, zlib; open(sys.argv[2], "wb").write(zlib.compress(open(sys.argv[1], "rb").read(), 9))' "$out/library.abc" "$here/src/library.abc.z"
mv "$out/library.abc" "$here/playerglobal.abc"
rm -r "$out"
ls -l "$here/src/library.abc.z" "$here/playerglobal.abc"
