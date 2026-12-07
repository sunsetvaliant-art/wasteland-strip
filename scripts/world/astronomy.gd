class_name Astronomy
extends RefCounted
## 0.2.129: where the sun, the moon and the stars really are, from Sky3D's TimeOfDay (TokisanGames / J. Cuéllar, MIT;
## after Paul Schlyter's "How to compute planetary positions", stjarnhimlen.se/comp/ppcomp.html): for the world's
## latitude and longitude, its clock (AEST) and the game's date. The sun crosses north of you in winter and right
## overhead (or a touch south) in a Magnetic Island summer; the moon rises about 50 minutes later each day, waxing
## and waning; the southern sky turns about the south celestial pole (the Southern Cross by the Milky Way).
## Directions are the game's: +x east, +y up, -z north.

const UTC := 10.0                      # AEST
const RAD_HOUR := PI / 12.0

## the world's place on the globe (radians): Magnetic Island, the Tweed (Murwillumbah), and Kinsale Island (made up:
## put in the far north Queensland tropics)
static func place() -> Vector2:
	if WorldDef.magnetic(): return Vector2(deg_to_rad(-19.14), deg_to_rad(146.83))
	if WorldDef.tropic(): return Vector2(deg_to_rad(-16.5), deg_to_rad(145.6))
	return Vector2(deg_to_rad(-28.33), deg_to_rad(153.4))

## days since 2000 Jan 0.0 UT (Schlyter's d), for a date and a local clock time
static func d_of(year: int, month: int, day: int, hours: float) -> float:
	var leap_term: int = int(7 * int((year + int((month + 9) / 12))) / 4)
	var century_term: int = int(3 * int((int((year + int((month - 9) / 7))) / 100) + 1) / 4)
	var month_term: int = int(275 * month / 9)
	var ts: int = 367 * year - leap_term - century_term + month_term + day - 730515
	return ts + (hours - UTC) / 24.0

static func _rev(v: float) -> float:
	return v - floorf(v / 360.0) * 360.0

## -> {"sun": Vector3, "moon": Vector3, "phase": 0 new .. 0.5 full .. 1 new, "lit": 0..1 of the disc lit,
##     "lst": local sidereal time (radians), "lat": latitude}
static func compute(year: int, month: int, day: int, hours: float, where := Vector2.INF) -> Dictionary:
	var pl := place() if where == Vector2.INF else where
	var lat := pl.x; var lon := pl.y
	var d := d_of(year, month, day, hours)
	var ecl := deg_to_rad(23.4393 - 3.563e-7 * d)
	# ---- the sun
	var w := 282.9404 + 4.70935e-5 * d
	var e := 0.016709 - 1.151e-9 * d
	var M := _rev(356.0470 + 0.9856002585 * d)
	var Mr := deg_to_rad(M)
	var E := deg_to_rad(M + rad_to_deg(e * sin(Mr) * (1.0 + e * cos(Mr))))
	var xv := cos(E) - e
	var yv := sin(E) * sqrt(1.0 - e * e)
	var v := atan2(yv, xv)
	var lon_sun := fposmod(v + deg_to_rad(w), TAU)
	var xs := cos(lon_sun); var ys := sin(lon_sun)
	var ra_s := atan2(ys * cos(ecl), xs)
	var dec_s := atan2(ys * sin(ecl), sqrt(xs * xs + (ys * cos(ecl)) * (ys * cos(ecl))))
	var L := fposmod(deg_to_rad(w + M), TAU)
	var lst := L + PI + (hours - UTC) * RAD_HOUR + lon
	var sun := _to_world(lst - ra_s, dec_s, lat)
	# ---- the moon (no perturbations: close enough to watch)
	var N := deg_to_rad(_rev(125.1228 - 0.0529538083 * d))
	var inc := deg_to_rad(5.1454)
	var wm := deg_to_rad(_rev(318.0634 + 0.1643573223 * d))
	var a := 60.2666
	var em := 0.0549
	var Mm := _rev(115.3654 + 13.0649929509 * d)
	var Mmr := deg_to_rad(Mm)
	var Em := deg_to_rad(Mm + rad_to_deg(em * sin(Mmr) * (1.0 + em * cos(Mmr))))
	var xm := a * (cos(Em) - em)
	var ym := a * sqrt(1.0 - em * em) * sin(Em)
	var vm := atan2(ym, xm)
	var rm := sqrt(xm * xm + ym * ym)
	var l := vm + wm
	var xe := rm * (cos(N) * cos(l) - sin(N) * sin(l) * cos(inc))
	var ye := rm * (sin(N) * cos(l) + cos(N) * sin(l) * cos(inc))
	var ze := rm * (sin(l) * sin(inc))
	var lonm := atan2(ye, xe)
	var latm := atan2(ze, sqrt(xe * xe + ye * ye))
	var xh := cos(lonm) * cos(latm); var yh := sin(lonm) * cos(latm); var zh := sin(latm)
	var xq := xh; var yq := yh * cos(ecl) - zh * sin(ecl); var zq := yh * sin(ecl) + zh * cos(ecl)
	var ra_m := atan2(yq, xq)
	var dec_m := atan2(zq, sqrt(xq * xq + yq * yq))
	var moon := _to_world(lst - ra_m, dec_m, lat)
	# the phase: the moon's elongation from the sun along the ecliptic
	var elong := fposmod(lonm - lon_sun, TAU)
	var phase := elong / TAU
	var lit := (1.0 - cos(elong)) * 0.5
	return {"sun": sun, "moon": moon, "phase": phase, "lit": lit, "lst": lst, "lat": lat}

## hour angle and declination -> the game's direction (+x east, +y up, -z north)
static func _to_world(ha: float, dec: float, lat: float) -> Vector3:
	var x := cos(ha) * cos(dec)       # toward the meridian on the equator
	var y := sin(ha) * cos(dec)       # toward the west
	var z := sin(dec)                 # toward the north celestial pole
	var north := -x * sin(lat) + z * cos(lat)
	var up := x * cos(lat) + z * sin(lat)
	var east := -y
	return Vector3(east, up, -north).normalized()

## the basis that turns a direction in the game's sky into the equatorial frame (x: RA 0 on the equator, z: the north
## celestial pole), for drawing a star map that turns with the sky
static func sky_to_equatorial(lst: float, lat: float) -> Basis:
	# the equatorial frame's axes, in the game's: the celestial pole, the meridian point on the equator, west
	var pole := Vector3(0.0, sin(lat), -cos(lat))
	var mer := Vector3(0.0, cos(lat), sin(lat))
	var west := Vector3(-1.0, 0.0, 0.0)
	# RA 0 is at hour angle LST (hour angles run west from the meridian)
	var x0 := mer * cos(lst) + west * sin(lst)
	var y0 := pole.cross(x0)
	return Basis(x0, y0, pole).transposed()
