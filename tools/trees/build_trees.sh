#!/bin/bash
# 0.2.78: regenerate the Australian trees end to end: textures, Blender models, bake into assets/veg/<key>.res
# (the glbs only pass through the project to be baked; their own texture copies are not kept)
set -e
cd "$(dirname "$0")/../.."
G=${GODOT:-/home/claude/godot/Godot_v4.7.2-stable_linux.x86_64}
T=/tmp/tree_tex; O=/tmp/trees_out
python3 tools/trees/make_tree_tex.py $T
(cd /tmp && python3 "$OLDPWD/tools/trees/gen_trees.py" $T $O) | grep TREE
mkdir -p assets/veg/gen/tex
cp $T/*.png assets/veg/gen/tex/
cp $O/*.glb assets/veg/gen/
timeout 900 $G --headless --path . --editor --quit > /dev/null 2>&1 || true
VEG_ONLY=gen timeout 900 $G --headless --path . --script res://tools/bake_veg.gd 2>&1 | grep -E "parts|SCRIPT ERROR|  gen "
[ -n "$KEEP_GLB" ] || find assets/veg/gen -maxdepth 1 -type f ! -name '*.gd' -delete
[ -n "$KEEP_GLB" ] || rm -rf .godot/imported/*gum_[0-9]* .godot/imported/paperbark_[0-9]*
echo "trees baked"
