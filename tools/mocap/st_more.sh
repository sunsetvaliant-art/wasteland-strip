#!/bin/bash
# 0.2.144: the second 100STYLE clip set (assets/characters/mocap/st_more.glb). Needs the takes in $1 (default /tmp/bvh2),
# named <Style>_<FW|FR|BW|ID>.bvh, from the per-file links on www.ianxmason.com/100style. Then (once) setup_mocap.gd and
# an import. Args per clip: take MIN_S MAX_S TURN MIN_SPD
set -e
D=${1:-/tmp/bvh2}; L=$(dirname "$0")/bvh_loop.py; mkdir -p "$D/loops"
r(){ MIN_SPD=$6 python3 -I "$L" "$D/$2.bvh" "$D/loops/$1.bvh" $3 $4 $5 0.01 | tail -1; }
r st_jog Rushed_FR 0.5 0.9 0.6 2.2
r st_back Neutral_BW 1.0 2.4 0.7 0.5
r st_swat_walk Swat_FW 0.9 1.8 1.0 0.8
r st_swat_run Swat_FR 0.6 1.6 0.8 1.3
r st_swat_idle Swat_ID 3 6 9 0
r st_zombie_walk Zombie_FW 1.0 2.4 1.0 0.4
r st_zombie_run Zombie_FR 0.6 1.4 1.3 1.0
r st_zombie_idle Zombie_ID 3 6 9 0
r st_drunk_walk Drunk_FW 1.0 2.4 1.3 0.7
r st_drunk_idle Drunk_ID 3 6 9 0
r st_drag_walk DragLeftLeg_FW 1.0 2.4 1.1 0.4
r st_limp_walk LimpLeft_FW 1.0 2.6 0.7 0.5
r st_limp_idle LimpLeft_ID 3 6 9 0
A=""; for f in "$D"/loops/*.bvh; do A="$A $(basename "$f" .bvh)=$f"; done
python3 "$(dirname "$0")/bvh2glb.py" "$(dirname "$0")/../../assets/characters/mocap/st_more.glb" 0.01 $A | tail -1
