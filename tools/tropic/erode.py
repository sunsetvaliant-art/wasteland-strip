"""0.2.102: landscape-evolution kernels for the tropical island (numba).
- fastscape(): stream-power fluvial incision (implicit, Braun & Willett 2013) with uplift, hillslope diffusion and
  depression filling (priority flood), on a coarse grid: dendritic valleys and sharp ridges like real ranges.
- droplets(): particle hydraulic erosion on the fine grid for the gullies, scree and fans the coarse pass can't hold.
- thermal(): talus slumping on slopes over the angle of repose.
- flow(): receivers and drainage area (m^2) for river tracing."""
import math
import numpy as np
from numba import njit

DI = np.array([-1, -1, -1, 0, 0, 1, 1, 1], np.int64)
DJ = np.array([-1, 0, 1, -1, 1, -1, 0, 1], np.int64)
DD = np.array([1.41421356, 1.0, 1.41421356, 1.0, 1.0, 1.41421356, 1.0, 1.41421356])


@njit(cache=True)
def _heap_push(hk, hv, n, key, val):
    i = n
    hk[i] = key; hv[i] = val
    while i > 0:
        p = (i - 1) >> 1
        if hk[p] <= hk[i]: break
        hk[p], hk[i] = hk[i], hk[p]
        hv[p], hv[i] = hv[i], hv[p]
        i = p
    return n + 1


@njit(cache=True)
def _heap_pop(hk, hv, n):
    k = hk[0]; v = hv[0]
    n -= 1
    hk[0] = hk[n]; hv[0] = hv[n]
    i = 0
    while True:
        l = 2 * i + 1; r = l + 1; s = i
        if l < n and hk[l] < hk[s]: s = l
        if r < n and hk[r] < hk[s]: s = r
        if s == i: break
        hk[s], hk[i] = hk[i], hk[s]
        hv[s], hv[i] = hv[i], hv[s]
        i = s
    return k, v, n


@njit(cache=True)
def fill(h, base, eps):
    """priority flood from the base-level cells (base = True: sea / outlet); returns filled heights and the order cells
    were reached (lowest first: every cell's receiver comes before it)"""
    H, W = h.shape
    N = H * W
    f = h.copy()
    done = np.zeros(N, np.bool_)
    hk = np.empty(N, np.float64); hv = np.empty(N, np.int64)
    n = 0
    order = np.empty(N, np.int64); no = 0
    for i in range(H):
        for j in range(W):
            if base[i, j] or i == 0 or j == 0 or i == H - 1 or j == W - 1:
                c = i * W + j
                done[c] = True
                n = _heap_push(hk, hv, n, f[i, j], c)
    while n > 0:
        k, c, n = _heap_pop(hk, hv, n)
        order[no] = c; no += 1
        i = c // W; j = c % W
        for d in range(8):
            a = i + DI[d]; b = j + DJ[d]
            if a < 0 or b < 0 or a >= H or b >= W: continue
            cc = a * W + b
            if done[cc]: continue
            done[cc] = True
            if f[a, b] <= k + eps: f[a, b] = k + eps
            n = _heap_push(hk, hv, n, f[a, b], cc)
    return f, order[:no]


@njit(cache=True)
def receivers(f, base, dx):
    H, W = f.shape
    rcv = np.empty(H * W, np.int64)
    dist = np.ones(H * W)
    for i in range(H):
        for j in range(W):
            c = i * W + j
            rcv[c] = c
            if base[i, j]: continue
            best = 0.0
            for d in range(8):
                a = i + DI[d]; b = j + DJ[d]
                if a < 0 or b < 0 or a >= H or b >= W: continue
                s = (f[i, j] - f[a, b]) / (DD[d] * dx)
                if s > best:
                    best = s; rcv[c] = a * W + b; dist[c] = DD[d] * dx
    return rcv, dist


@njit(cache=True)
def area(order, rcv, cell, rain):
    """drainage area (m^2, weighted by rain) accumulated down the receivers, highest cells first"""
    N = order.shape[0]
    A = rain.ravel() * cell
    for k in range(N - 1, -1, -1):
        c = order[k]
        r = rcv[c]
        if r != c: A[r] += A[c]
    return A


@njit(cache=True)
def _spl(h, order, rcv, dist, A, K, m, dt, U, base):
    H, W = h.shape
    hv = h.ravel()
    Kv = K.ravel(); Uv = U.ravel(); bv = base.ravel()
    for k in range(order.shape[0]):
        c = order[k]
        if bv[c]: continue
        hv[c] += Uv[c] * dt
        r = rcv[c]
        if r == c: continue
        f = Kv[c] * dt * A[c] ** m / dist[c]
        hv[c] = (hv[c] + f * hv[r]) / (1.0 + f)


@njit(cache=True)
def _diffuse(h, kd, dt, dx, base):
    H, W = h.shape
    out = h.copy()
    c = kd * dt / (dx * dx)
    for i in range(1, H - 1):
        for j in range(1, W - 1):
            if base[i, j]: continue
            lap = h[i - 1, j] + h[i + 1, j] + h[i, j - 1] + h[i, j + 1] - 4.0 * h[i, j]
            out[i, j] = h[i, j] + c * lap
    return out


def fastscape(h, U, K, base, dx, iters, dt, m=0.45, kd=0.0, rain=None, log=None, jitter=0.0, seed=1, kd_steps=1):
    h = h.astype(np.float64).copy()
    if rain is None: rain = np.ones_like(h)
    rng = np.random.default_rng(seed)
    for it in range(iters):
        if jitter > 0 and it < iters - 40: h += np.where(base, 0.0, rng.standard_normal(h.shape) * jitter)       # (none at the end: it'd be left in)
        f, order = fill(h, base, 1e-4)
        h = f
        rcv, dist = receivers(h, base, dx)
        A = area(order, rcv, dx * dx, rain)
        _spl(h, order, rcv, dist, A, K, m, dt, U, base)
        for _k in range(kd_steps):
            if kd > 0: h = _diffuse(h, kd, dt, dx, base)
        if log and (it % 50 == 0 or it == iters - 1): log("  fastscape %d/%d max %.1f" % (it, iters, h.max()))
    return h


def flow(h, base, dx, rain=None):
    f, order = fill(h.astype(np.float64), base, 1e-5)
    rcv, dist = receivers(f, base, dx)
    if rain is None: rain = np.ones_like(f)
    A = area(order, rcv, dx * dx, rain)
    return f, rcv, A.reshape(h.shape), order


@njit(cache=True)
def _grad(h, x, y):
    H, W = h.shape
    i = int(y); j = int(x)
    if i < 0: i = 0
    if j < 0: j = 0
    if i > H - 2: i = H - 2
    if j > W - 2: j = W - 2
    u = x - j; v = y - i
    h00 = h[i, j]; h10 = h[i, j + 1]; h01 = h[i + 1, j]; h11 = h[i + 1, j + 1]
    gx = (h10 - h00) * (1 - v) + (h11 - h01) * v
    gy = (h01 - h00) * (1 - u) + (h11 - h10) * u
    hh = h00 * (1 - u) * (1 - v) + h10 * u * (1 - v) + h01 * (1 - u) * v + h11 * u * v
    return hh, gx, gy


@njit(cache=True)
def droplets(h, n, seed, dx, hard, minh=0.5, inertia=0.05, cap=4.0, erode=0.3, depo=0.3, evap=0.015, life=90, rad=2,
             gravity=4.0, maxstep=0.0):
    """Hans Beyer's particle erosion, in cells (heights in metres, dx metres a cell). hard: 0..1 resistance per cell.
    Droplets start only on ground over minh (not at sea)."""
    np.random.seed(seed)
    H, W = h.shape
    # brush weights
    ws = []
    for a in range(-rad, rad + 1):
        for b in range(-rad, rad + 1):
            d = math.sqrt(a * a + b * b)
            if d <= rad: ws.append((a, b, rad - d))
    nb = len(ws)
    bi = np.empty(nb, np.int64); bj = np.empty(nb, np.int64); bw = np.empty(nb)
    t = 0.0
    for k in range(nb):
        bi[k] = ws[k][0]; bj[k] = ws[k][1]; bw[k] = ws[k][2]; t += ws[k][2]
    bw /= t
    for _ in range(n):
        x = np.random.random() * (W - 3) + 1
        y = np.random.random() * (H - 3) + 1
        if h[int(y), int(x)] < minh: continue
        dxv = 0.0; dyv = 0.0; sp = 1.0; water = 1.0; sed = 0.0
        for _s in range(life):
            ci = int(y); cj = int(x)
            u = x - cj; v = y - ci
            hh, gx, gy = _grad(h, x, y)
            dxv = dxv * inertia - gx * (1 - inertia)
            dyv = dyv * inertia - gy * (1 - inertia)
            l = math.sqrt(dxv * dxv + dyv * dyv)
            if l < 1e-9: break
            dxv /= l; dyv /= l
            x += dxv; y += dyv
            if x < 1 or y < 1 or x >= W - 2 or y >= H - 2: break
            nh, _a, _b = _grad(h, x, y)
            dh = nh - hh
            if nh < 0.0:
                # reached the sea: drop everything (a delta / fan at the mouth)
                dep = sed * 0.5
                h[ci, cj] += dep * (1 - u) * (1 - v); h[ci, cj + 1] += dep * u * (1 - v)
                h[ci + 1, cj] += dep * (1 - u) * v; h[ci + 1, cj + 1] += dep * u * v
                break
            c = max(-dh / dx, 0.01) * sp * water * cap
            if sed > c or dh > 0:
                dep = min(dh, sed) if dh > 0 else (sed - c) * depo
                sed -= dep
                h[ci, cj] += dep * (1 - u) * (1 - v); h[ci, cj + 1] += dep * u * (1 - v)
                h[ci + 1, cj] += dep * (1 - u) * v; h[ci + 1, cj + 1] += dep * u * v
            else:
                er = min((c - sed) * erode * (1.0 - 0.85 * hard[ci, cj]), -dh)
                if maxstep > 0 and er > maxstep: er = maxstep
                for k in range(nb):
                    a = ci + bi[k]; b = cj + bj[k]
                    if a < 0 or b < 0 or a >= H or b >= W: continue
                    w = er * bw[k]
                    if h[a, b] < w: w = h[a, b] if h[a, b] > 0 else 0.0
                    h[a, b] -= w
                    sed += w
            sp = math.sqrt(max(sp * sp + dh / dx * gravity * -1.0, 0.0)) if dh < 0 else max(sp * 0.9, 0.2)
            water *= (1 - evap)
    return h


@njit(cache=True)
def thermal(h, iters, talus, rate, minh):
    """slump material from cells steeper than talus (rise per cell) to their neighbours"""
    H, W = h.shape
    for _ in range(iters):
        for i in range(1, H - 1):
            for j in range(1, W - 1):
                if h[i, j] < minh: continue
                dmax = 0.0; tot = 0.0
                for d in range(8):
                    dd = h[i, j] - h[i + DI[d], j + DJ[d]]
                    lim = talus * DD[d]
                    if dd > lim:
                        tot += dd - lim
                        if dd - lim > dmax: dmax = dd - lim
                if tot <= 0: continue
                mv = rate * dmax * 0.5
                for d in range(8):
                    dd = h[i, j] - h[i + DI[d], j + DJ[d]]
                    lim = talus * DD[d]
                    if dd > lim:
                        q = mv * (dd - lim) / tot
                        h[i + DI[d], j + DJ[d]] += q
                        h[i, j] -= q
    return h


@njit(cache=True)
def stamp(H, W, x0, z0, dx, seg, reach):
    """Corridors along line segments. seg rows: ax, az, bx, bz, va, vb, wa, wb (a value and a half-width at each end).
    For every cell within (half-width + reach) of a segment: the distance to the nearest segment, the value and the
    half-width interpolated there, and which segment. Cells nearer to one segment's edge than another's win."""
    dist = np.full((H, W), 1e9, np.float32)
    val = np.zeros((H, W), np.float32)
    hw = np.zeros((H, W), np.float32)
    sid = np.full((H, W), -1, np.int32)
    for k in range(seg.shape[0]):
        ax, az, bx, bz, va, vb, wa, wb = seg[k, 0], seg[k, 1], seg[k, 2], seg[k, 3], seg[k, 4], seg[k, 5], seg[k, 6], seg[k, 7]
        r = max(wa, wb) + reach
        i0 = int((min(az, bz) - r - z0) / dx) - 1; i1 = int((max(az, bz) + r - z0) / dx) + 2
        j0 = int((min(ax, bx) - r - x0) / dx) - 1; j1 = int((max(ax, bx) + r - x0) / dx) + 2
        if i0 < 0: i0 = 0
        if j0 < 0: j0 = 0
        if i1 > H: i1 = H
        if j1 > W: j1 = W
        ex = bx - ax; ez = bz - az
        l2 = ex * ex + ez * ez
        for i in range(i0, i1):
            pz = z0 + (i + 0.5) * dx
            for j in range(j0, j1):
                px = x0 + (j + 0.5) * dx
                t = 0.0
                if l2 > 1e-9:
                    t = ((px - ax) * ex + (pz - az) * ez) / l2
                    if t < 0: t = 0.0
                    if t > 1: t = 1.0
                qx = ax + t * ex - px; qz = az + t * ez - pz
                d = math.sqrt(qx * qx + qz * qz)
                w = wa + (wb - wa) * t
                if d - w < dist[i, j] - hw[i, j] or sid[i, j] < 0:
                    if d <= w + reach:
                        dist[i, j] = d; val[i, j] = va + (vb - va) * t; hw[i, j] = w; sid[i, j] = k
    return dist, val, hw, sid


@njit(cache=True)
def astar(cost_h, slope, block, bridge_ok, river, roadbonus, si, sj, ti, tj, dx, gmax):
    """Road finding on the coarse grid: 16 directions (knight moves for gentler angles). A step costs its length,
    more the steeper it climbs (hard past gmax), more across steep side slopes (earthworks), a lot to cross a river
    (a bridge), nothing through the sea or a blocked cell; less along a road already laid (roadbonus < 1)."""
    H, W = cost_h.shape
    N = H * W
    DI16 = np.array([-1, -1, -1, 0, 0, 1, 1, 1, -2, -2, -1, -1, 1, 1, 2, 2], np.int64)
    DJ16 = np.array([-1, 0, 1, -1, 1, -1, 0, 1, -1, 1, -2, 2, -2, 2, -1, 1], np.int64)
    g = np.full(N, 1e30); prev = np.full(N, -1, np.int64); done = np.zeros(N, np.bool_)
    hk = np.empty(N * 16, np.float64); hv = np.empty(N * 16, np.int64); n = 0
    s = si * W + sj; t = ti * W + tj
    g[s] = 0.0
    n = _heap_push(hk, hv, n, 0.0, s)
    while n > 0:
        k, c, n = _heap_pop(hk, hv, n)
        if done[c]: continue
        done[c] = True
        if c == t: break
        i = c // W; j = c % W
        for d in range(16):
            a = i + DI16[d]; b = j + DJ16[d]
            if a < 1 or b < 1 or a >= H - 1 or b >= W - 1: continue
            cc = a * W + b
            if done[cc] or block[a, b]: continue
            L = math.sqrt(float(DI16[d] * DI16[d] + DJ16[d] * DJ16[d])) * dx
            # knight moves: both cells passed through must be passable too
            if d >= 8:
                mi = i + DI16[d] // 2 if abs(DI16[d]) == 2 else i
                mj = j + DJ16[d] // 2 if abs(DJ16[d]) == 2 else j
                if block[mi, mj]: continue
            gr = abs(cost_h[a, b] - cost_h[i, j]) / L
            cst = L * (1.0 + 14.0 * gr * gr + 2.2 * slope[a, b])
            if gr > gmax * 1.5: continue                 # too steep for any road: wind round
            if gr > gmax: cst += L * 900.0 * (gr - gmax) * (gr - gmax) + L * 6.0
            if river[a, b]:
                if not bridge_ok[a, b]: continue
                cst += L * 25.0 + (350.0 if not river[i, j] else 0.0)
            cst *= roadbonus[a, b]
            ng = g[c] + cst
            if ng < g[cc]:
                g[cc] = ng; prev[cc] = c
                hx = math.sqrt(float((a - ti) * (a - ti) + (b - tj) * (b - tj))) * dx
                n = _heap_push(hk, hv, n, ng + hx, cc)
    path = []
    c = t
    while c != -1:
        path.append(c)
        c = prev[c]
    return path[::-1]
