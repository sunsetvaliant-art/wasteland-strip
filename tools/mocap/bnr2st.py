#!/usr/bin/env python3
"""0.2.147: a Bandai Namco Research motion (BVH, CC BY-NC 4.0) re-expressed on the 100STYLE skeleton (T-pose rest,
Y up, +Z forward, +X the left), so it goes through the same pipeline (bvh_loop.py, bvh2glb.py, st_bonemap.tres).

Bandai's rest pose isn't a pose (every bone lies along its local +X), so its rotations can't be copied across. Instead
each target bone is aimed: its rest direction onto where the source bone points this frame (joint to child, world
space), and its twist from a second direction: the knee and elbow hinges from the limb's bend, the pelvis and chest
from the hips' / shoulders' line, the rest (head, hands, feet) carried by the source bone's own rotation from a
reference frame where that direction is known.

usage: bnr2st.py IN.bvh OUT.bvh TEMPLATE.bvh       (TEMPLATE: any 100STYLE take, for its hierarchy)
"""
import sys, numpy as np
from scipy.spatial.transform import Rotation as Rot


def parse(path):
    txt = open(path).read()
    head, motion = txt.split("MOTION")
    toks = head.split()
    joints, stack, i = [], [], 0
    cur = None
    while i < len(toks):
        t = toks[i]
        if t in ("ROOT", "JOINT"):
            j = {"name": toks[i + 1], "parent": stack[-1] if stack else -1, "ch": [], "off": None, "end": None}
            joints.append(j); cur = len(joints) - 1; i += 2
        elif t == "End":
            # End Site { OFFSET x y z }
            k = toks.index("OFFSET", i)
            joints[stack[-1]]["end"] = np.array([float(x) for x in toks[k + 1:k + 4]])
            i = toks.index("}", k) + 1
        elif t == "{":
            stack.append(cur); i += 1
        elif t == "}":
            stack.pop(); cur = stack[-1] if stack else None; i += 1
        elif t == "OFFSET":
            joints[cur]["off"] = np.array([float(x) for x in toks[i + 1:i + 4]]); i += 4
        elif t == "CHANNELS":
            n = int(toks[i + 1]); joints[cur]["ch"] = toks[i + 2:i + 2 + n]; i += 2 + n
        else:
            i += 1
    lines = motion.strip().splitlines()
    nf = int(lines[0].split()[1]); ft = float(lines[1].split()[2])
    data = np.array([[float(x) for x in l.split()] for l in lines[2:2 + nf]])
    return joints, data, ft


def fk(joints, data):
    """world rotation (F,3,3) and position (F,3) for each joint, and end sites"""
    F = data.shape[0]
    W = {}; P = {}; E = {}
    col = 0
    cols = []
    for j in joints:
        cols.append(col); col += len(j["ch"])
    for ji, j in enumerate(joints):
        c0 = cols[ji]
        R = np.repeat(np.eye(3)[None], F, 0)
        t = np.repeat(j["off"][None], F, 0).astype(float)
        for k, ch in enumerate(j["ch"]):
            v = data[:, c0 + k]
            if ch.endswith("position"):
                t[:, "XYZ".index(ch[0])] = v
            else:
                R = R @ Rot.from_euler(ch[0].lower(), v[:, None], degrees=True).as_matrix()
        if j["parent"] < 0:
            W[ji] = R; P[ji] = t
        else:
            pw = W[j["parent"]]
            P[ji] = P[j["parent"]] + np.einsum("fij,fj->fi", pw, t)
            W[ji] = pw @ R
        if j["end"] is not None:
            ev = j["end"]
            if np.linalg.norm(ev) < 1e-6:
                # (Bandai's end sites are at the joint: the bone carries on the way its own offset came, 10 cm)
                ev = j["off"] / max(np.linalg.norm(j["off"]), 1e-9) * 10.0
            E[ji] = P[ji] + np.einsum("fij,j->fi", W[ji], ev)
    return W, P, E


def nrm(v):
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(n, 1e-9)


def frame(a, b):
    """rotation matrices whose columns are a, b (made perpendicular to a), a x b"""
    a = nrm(a)
    bp = b - a * np.sum(a * b, -1, keepdims=True)
    # (a side direction along the bone itself: any perpendicular)
    bad = np.linalg.norm(bp, axis=-1) < 1e-4
    if np.any(bad):
        alt = np.cross(a, np.array([0.0, 0.0, 1.0]))
        alt2 = np.cross(a, np.array([1.0, 0.0, 0.0]))
        alt = np.where((np.linalg.norm(alt, axis=-1) < 1e-3)[..., None], alt2, alt)
        bp = np.where(bad[..., None], alt, bp)
    b = nrm(bp)
    c = np.cross(a, b)
    return np.stack([a, b, c], -1)


def aim(rest_a, rest_b, a, b):
    """world rotation taking the rest pair onto the live pair"""
    Fr = frame(np.asarray(rest_a, float)[None], np.asarray(rest_b, float)[None])[0]
    Fl = frame(a, b)
    return Fl @ Fr.T


def main():
    src, out, tpl = sys.argv[1:4]
    sj, sd, ft = parse(src)
    W, P, E = fk(sj, sd)
    S = {j["name"]: i for i, j in enumerate(sj)}
    F = sd.shape[0]
    p = lambda n: P[S[n]]
    hipL, hipR = p("UpperLeg_L"), p("UpperLeg_R")
    lat_h = nrm(hipL - hipR)
    lat_s = nrm(p("UpperArm_L") - p("UpperArm_R"))

    def carried(bone, ref_vec_at, ref_f):
        """a direction fixed in the source bone: known (ref_vec_at) at frame ref_f, carried by its rotation"""
        Wb = W[S[bone]]
        local = Wb[ref_f].T @ ref_vec_at
        return np.einsum("fij,j->fi", Wb, local)

    def hinge(a, b, c, rest_dir_side, fallback):
        """the hinge axis at b (a-b-c), its sign the rest's; straight limbs take the fallback"""
        n = np.cross(p(c) - p(b), p(a) - p(b))
        ln = np.linalg.norm(n, axis=-1)
        d1 = np.linalg.norm(p(c) - p(b), axis=-1) * np.linalg.norm(p(a) - p(b), axis=-1)
        s = ln / np.maximum(d1, 1e-9)          # sin of the bend
        n = nrm(n)
        fb = nrm(fallback)
        k = np.clip((s - 0.05) / 0.2, 0.0, 1.0)[:, None]
        # keep the sign of the fallback (which carries the rest's sense)
        n = n * np.sign(np.sum(n * fb, -1, keepdims=True) + 1e-9)
        return nrm(n * k + fb * (1.0 - k))

    R = {}
    up = np.array([0.0, 1.0, 0.0]); X = np.array([1.0, 0.0, 0.0]); Z = np.array([0.0, 0.0, 1.0])
    mid_h = (hipL + hipR) * 0.5
    R["Hips"] = aim(up, X, p("Spine") - mid_h, lat_h)
    top = aim(up, X, p("Neck") - p("Chest"), lat_s)
    rh = Rot.from_matrix(R["Hips"]); rt = Rot.from_matrix(top)
    for name, k in [("Chest", 0.3), ("Chest2", 0.55), ("Chest3", 0.8), ("Chest4", 1.0)]:
        # slerp hips -> top
        rel = (rh.inv() * rt).as_rotvec()
        R[name] = (rh * Rot.from_rotvec(rel * k)).as_matrix()
    R["Neck"] = aim(up, X, p("Head") - p("Neck"), lat_s)
    # the head: its side direction carried from the first frame (where it's the shoulders')
    head_end = E[S["Head"]]
    R["Head"] = aim(up, X, head_end - p("Head"), carried("Head", lat_s[0], 0))
    chest_up = nrm(p("Neck") - p("Chest"))
    for side, sx in (("L", 1.0), ("R", -1.0)):
        T = "Left" if side == "L" else "Right"
        R[T + "Collar"] = aim(X * sx, up, p("UpperArm_" + side) - p("Shoulder_" + side), chest_up)
        # elbow hinge: rest (T-pose, palms down, the forearm bending forward): -Y left, +Y right
        rest_h = np.array([0.0, -1.0, 0.0]) * sx
        # fallback: the chest's up turned to the rest's sense (straight arm hanging: any twist will do)
        fb = carried("UpperArm_" + side, chest_up[0] * -sx, 0)
        hn = hinge("UpperArm_" + side, "LowerArm_" + side, "Hand_" + side, rest_h, fb)
        R[T + "Shoulder"] = aim(X * sx, rest_h, p("LowerArm_" + side) - p("UpperArm_" + side), hn)
        # the forearm and hand: their twist from the palm (+Z in 100STYLE's rest: its standing takes have the forearms
        # and hands' +Z in toward the thighs), carried by the source hand from the first frame, where the palms face
        # the thighs. (The hinge would leave the forearm unturned: palms out like a waiter's.)
        palm = carried("Hand_" + side, -lat_h[0] * sx, 0)
        R[T + "Elbow"] = aim(X * sx, Z, p("Hand_" + side) - p("LowerArm_" + side), palm)
        hand_end = E.get(S["Hand_" + side])
        hd = (hand_end - p("Hand_" + side)) if hand_end is not None else (p("Hand_" + side) - p("LowerArm_" + side))
        R[T + "Wrist"] = aim(X * sx, Z, hd, palm)
        # knee hinge: rest (straight down, the shin bending back): +X both legs
        fbk = carried("UpperLeg_" + side, lat_h[0], 0)
        kn = hinge("UpperLeg_" + side, "LowerLeg_" + side, "Foot_" + side, X, fbk)
        R[T + "Hip"] = aim(-up, X, p("LowerLeg_" + side) - p("UpperLeg_" + side), kn)
        R[T + "Knee"] = aim(-up, X, p("Foot_" + side) - p("LowerLeg_" + side), kn)
        toe_rest = np.array([0.0, -9.699830, 19.151588]); toe_end_rest = np.array([0.0, -1.292898, 4.893873])
        foot_lat = carried("Foot_" + side, lat_h[0], 0)
        R[T + "Ankle"] = aim(toe_rest, X, p("Toes_" + side) - p("Foot_" + side), foot_lat)
        te = E.get(S["Toes_" + side])
        td = (te - p("Toes_" + side)) if te is not None else (p("Toes_" + side) - p("Foot_" + side))
        R[T + "Toe"] = aim(toe_end_rest, X, td, foot_lat)

    # write the template's hierarchy with these rotations
    tj, _, _ = parse(tpl)
    txt = open(tpl).read()
    head = txt.split("MOTION")[0]
    rows = []
    for f in range(F):
        row = []
        for ji, j in enumerate(tj):
            Rw = R[j["name"]][f]
            Rp = R[tj[j["parent"]]["name"]][f] if j["parent"] >= 0 else np.eye(3)
            L = Rp.T @ Rw
            order = "".join(c[0] for c in j["ch"] if c.endswith("rotation"))
            e = Rot.from_matrix(L).as_euler(order.upper(), degrees=True)
            if j["parent"] < 0:
                row += list(p("Hips")[f])
            row += list(e)
        rows.append(" ".join("%.5f" % v for v in row))
    with open(out, "w") as fo:
        fo.write(head + "MOTION\nFrames: %d\nFrame Time: %.7f\n" % (F, ft) + "\n".join(rows) + "\n")
    v = np.linalg.norm(np.diff(p("Hips")[:, [0, 2]], axis=0), axis=1) / ft / 100.0
    print("BNR2ST %s frames %d (%.2f s) hips speed p50 %.2f p90 %.2f m/s" % (out, F, F * ft, np.percentile(v, 50), np.percentile(v, 90)))


if __name__ == "__main__":
    main()
