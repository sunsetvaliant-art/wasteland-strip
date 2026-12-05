class_name Prof
extends RefCounted
## 0.2.51: what a slow frame was spent on. The big per-frame jobs (building and road streaming, plants, NPCs, the
## sky...) are timed; when a frame takes over 33 ms the jobs that ran in it are kept (the last 24 such frames), and
## the slowest time each job has ever taken. F9 reports carry both ("spikes", "slowest"), so a stutter on the
## player's PC says where it came from.
static var cur := {}
static var worst := {}
static var spikes: Array = []
static var _last := 0
static var totals := {}         # 0.2.68: every job's time since start (the perf probe reads it)

static func t() -> int:
	return Time.get_ticks_usec()

static func add(job: String, t0: int) -> void:
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	cur[job] = float(cur.get(job, 0.0)) + ms
	totals[job] = float(totals.get(job, 0.0)) + ms
	if ms > float(worst.get(job, 0.0)): worst[job] = snappedf(ms, 0.1)

# 0.2.100: where the frame goes, measured: the whole frame, the game's scripts (process), physics, the renderer's own
# work on the processor, and the graphics card. Averaged over the last 120 frames (perf()), so a bug report and
# the F3 overlay say which of the computer's two halves is holding the frame rate back.
static var vp_rid := RID()
static var _ring: Array = []
static func perf() -> Dictionary:
	if _ring.is_empty(): return {}
	var n := float(_ring.size())
	var s := [0.0, 0.0, 0.0, 0.0, 0.0]
	var walls := []
	for r in _ring:
		for i in 5: s[i] += float(r[i])
		walls.append(float(r[0]))
	walls.sort()
	var d := {"frame_ms": snappedf(s[0] / n, 0.01), "process_ms": snappedf(s[1] / n, 0.01), "physics_ms": snappedf(s[2] / n, 0.01),
		"render_cpu_ms": snappedf(s[3] / n, 0.01), "gpu_ms": snappedf(s[4] / n, 0.01),
		"worst_1pc_ms": snappedf(float(walls[int(walls.size() * 0.99)]), 0.01), "frames": _ring.size()}
	d.cpu_ms = snappedf(d.process_ms + d.physics_ms + d.render_cpu_ms, 0.01)
	# 0.2.111: TIME_PROCESS is Godot's worst frame of the last second, not this frame's, so it overstated the scripts
	# (80 ms "scripts" in 38 ms frames); the graphics card's time against the whole frame says which half is waiting
	d.limit = "graphics card" if d.gpu_ms > d.frame_ms * 0.8 else "processor"
	return d

## once a frame, first thing (main)
static func frame() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0 if _last > 0 else 0.0
	_last = now
	if vp_rid.is_valid() and ms > 0.0:
		_ring.append([ms, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			RenderingServer.viewport_get_measured_render_time_cpu(vp_rid) + RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)])
		if _ring.size() > 120: _ring.pop_front()
	if ms > 33.0:
		var top := []
		for k in cur: top.append([k, snappedf(float(cur[k]), 0.1)])
		top.sort_custom(func(a, b): return a[1] > b[1])
		spikes.append({"ms": snappedf(ms, 0.1), "t": snappedf(now / 1e6, 0.1), "jobs": top.slice(0, 5)})
		if spikes.size() > 24: spikes.pop_front()
	cur.clear()
