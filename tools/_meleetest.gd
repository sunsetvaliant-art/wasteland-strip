extends Node
## test (0.2.119): a zombie stood in front of you; each weapon's swings (and pitch up / level / down): what the edge
## meets. Prints the part, and how high the edge went past the body.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 120: await get_tree().process_frame
	var p: Player = main.player
	var m: Melee = p.melee
	var dist := float(OS.get_environment("MT_D")) if OS.get_environment("MT_D") != "" else 1.4
	var weps := (OS.get_environment("MT_W") if OS.get_environment("MT_W") != "" else "fists,knife,crowbar,machete,bat,hatchet,sledge").split(",")
	for wid in weps:
		for aim_at in (OS.get_environment("MT_AIM") if OS.get_environment("MT_AIM") != "" else "Face,Spine2,Hips,LeftLeg").split(","):
			for sw in 3:
				# a fresh zombie each time, stood still facing you
				var z := NPC.new()
				z.kind = "zombie"
				main.add_child(z)
				p.yaw = 0.0
				p.body_yaw = 0.0
				var fwd := Vector3(0, 0, -1)
				z.global_position = p.global_position + fwd * dist
				z.rotation.y = p.yaw
				z.hp = 1e6
				await get_tree().process_frame
				z.set_physics_process(false)
				for i in 10: await get_tree().process_frame
				for it in ["knife", "crowbar", "machete", "bat", "hatchet", "sledge"]:
					while p.inv.count(it) > 0: p.inv.take(it, 1)
				p.inv.equip["primary"] = Items.fresh(wid, 1) if wid != "fists" else null
				m.slot_weapon = "primary" if wid != "fists" else ""
				# the crosshair on that bone: turn the camera at it (a few goes: the camera swings round off the shoulder)
				for it2 in 24:
					var cam := p.active_camera().global_position
					var tp: Vector3 = (z.rig.bone_pos("Head") + z.rig.bone_pos("HeadTop_End")) * 0.5 if aim_at == "Face" else z.rig.bone_pos(aim_at)
					var d: Vector3 = (tp - cam).normalized()
					p.pitch = asin(clampf(d.y, -1.0, 1.0))
					p.yaw = atan2(-d.x, -d.z)
					for i in 3: await get_tree().process_frame
				var pitch := p.pitch
				m.weapon = m._pick()
				m._show_weapon()
				m._swing_n = sw
				m.debug_on = true
				var w: Dictionary = Melee.WEAPONS[m.weapon]
				m.start_swing(w)
				var hp0 := z.hp
				m.last_part = ""
				var trace := []
				while m.swing >= 0.0:
					await get_tree().process_frame
					if OS.get_environment("MT_TRACE") != "" and m.swing >= 0.0:
						var pts: PackedVector3Array = m._edge_points()
						var q: Vector3 = pts[pts.size() - 1] - p.global_position
						trace.append("%.2f:f%.2f,l%.2f,y%.2f" % [m.swing / float(w.time), q.dot(fwd), q.dot(fwd.cross(Vector3.UP)), q.y])
				if trace.size(): print("MT trace ", " ".join(trace))
				if m.debug_off.size() > 3: print("MT   crosshair on ", m.debug_off[3])
				var hitp := ""
				var ys := []
				for e in m.debug_edges:
					ys.append(snappedf((e[1] as Vector3).y - p.global_position.y, 0.05))
					if str(e[2]) != "": hitp = str(e[2])
				var fmax := -9.0
				var lat := []
				for e in m.debug_edges:
					var q: Vector3 = (e[1] as Vector3) - p.global_position
					fmax = maxf(fmax, q.dot(fwd))
					lat.append(snappedf(q.dot(fwd.cross(Vector3.UP)), 0.05))
				var ch: Vector3 = z.rig.bone_pos("Spine2") - p.global_position
				if OS.get_environment("MT_V") != "": print("MT   edge reaches %.2f m forward (lateral %s..%s); zombie chest at %.2f fwd, y %.2f; body_yaw %.2f yaw %.2f" % [fmax, lat.min() if lat.size() else 0, lat.max() if lat.size() else 0, ch.dot(fwd), ch.y, p.body_yaw, p.yaw])
				var y_lo = ys.min() if ys.size() else 0
				var y_hi = ys.max() if ys.size() else 0
				print("MT %-8s aim %-6s pitch %+.2f swing %d clip %s: hit %-10s dmg %5.0f  edge y %s..%s" % [m.weapon, aim_at, pitch, sw, m._body_clip, hitp if hitp != "" else (("x" + m.last_part) if hp0 - z.hp > 0 else "miss"), hp0 - z.hp if is_instance_valid(z) else -1.0, y_lo, y_hi])
				if is_instance_valid(z): z.queue_free()
				m.cool = 0.0
				for i in 10: await get_tree().process_frame
	var keys := Melee.ARCS.keys()
	keys.sort()
	for k in keys: print("MT ARC \"%s\": [%.2f, %.2f]," % [k, Melee.ARCS[k][0], Melee.ARCS[k][1]])
	get_tree().quit()
