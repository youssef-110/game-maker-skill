## Builds the parts of the demo street and its car as one .glb, from code only:
##   blender -b --factory-startup -P street_kit.py -- out.glb [preview.png]
## Each part is its own mesh named after its job. Material names are read by street.gd.
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix
A = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = {}
COL = {"paint": (.95, .62, .03), "paint2": (.62, .62, .58), "dark": (.03, .03, .035), "steel": (.32, .33, .35), "glass": (.02, .04, .05), "red": (1, .05, .02), "cyan": (.2, .8, 1), "rubber": (.02, .02, .02),
	"concrete": (.45, .44, .42), "metal": (.3, .24, .2), "white": (.85, .85, .8), "amber": (1, .6, .15), "wall": (.4, .36, .33)}
def mat(n):
	if n not in MATS:
		m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
		b.inputs["Base Color"].default_value = (*COL[n], 1); b.inputs["Roughness"].default_value = .5
		if n in ("red", "cyan", "amber"): b.inputs["Emission Color"].default_value = (*COL[n], 1); b.inputs["Emission Strength"].default_value = 3
		MATS[n] = m
	return MATS[n]

class Part:
	"""Collects pieces with material and own bevel, joins them to one mesh."""
	def __init__(s, name): s.name = name; s.obs = []
	def mesh(s, verts, faces, m, bevel=0.0, seg=2, xf=None):
		me = bpy.data.meshes.new(s.name); me.from_pydata([Vector(v) for v in verts], [], faces); me.update()
		o = bpy.data.objects.new(s.name, me); bpy.context.collection.objects.link(o); me.materials.append(mat(m))
		if xf: me.transform(xf)
		bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		if bevel > 0: bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > .45], offset=bevel, segments=seg, profile=.6, affect="EDGES", clamp_overlap=True)
		bm.to_mesh(me); bm.free(); s.obs.append(o); return o
	def box(s, c, size, m, bevel=0.0, rot=(0, 0, 0), taper=1.0, seg=2):
		x, y, z = [v / 2 for v in size]; t = taper
		v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x * t, -y * t, z), (x * t, -y * t, z), (x * t, y * t, z), (-x * t, y * t, z)]
		f = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
		r = Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
		return s.mesh(v, f, m, bevel, seg, Matrix.Translation(c) @ r)
	def tube(s, a, b, r, m, n=12, r2=None, cap=True, inner=0.0):
		a, b = Vector(a), Vector(b); d = b - a; q = d.to_track_quat("Z", "Y").to_matrix().to_4x4(); r2 = r if r2 is None else r2; v = []; f = []
		for k, (z, rr) in enumerate(((0, r), (d.length, r2))):
			for i in range(n): t = i / n * math.tau; v.append((math.cos(t) * rr, math.sin(t) * rr, z))
		for i in range(n): j = (i + 1) % n; f.append((i, j, n + j, n + i))
		if inner > 0:
			for z, rr in ((d.length, r2 * inner), (0, r * inner)):
				for i in range(n): t = i / n * math.tau; v.append((math.cos(t) * rr, math.sin(t) * rr, z))
			for i in range(n):
				j = (i + 1) % n; f += [(n + i, n + j, 2 * n + j, 2 * n + i), (2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i), (3 * n + i, 3 * n + j, j, i)]
		elif cap: f += [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
		return s.mesh(v, f, m, 0, 1, Matrix.Translation(a) @ q)
	def loft(s, rings, m, bevel=0.0, seg=2, cap=True):
		"""rings: lists of points with equal length, one after the other"""
		n = len(rings[0]); v = [p for r in rings for p in r]; f = []
		for k in range(len(rings) - 1):
			for i in range(n): j = (i + 1) % n; f.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
		if cap: f += [tuple(reversed(range(n))), tuple(range((len(rings) - 1) * n, len(rings) * n))]
		return s.mesh(v, f, m, bevel, seg)
	def both(s, fn):
		"""the same pieces left and right"""
		for side in (-1, 1): fn(side)
	def done(s, smooth=35):
		bpy.ops.object.select_all(action="DESELECT")
		for o in s.obs: o.select_set(True)
		bpy.context.view_layer.objects.active = s.obs[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = s.name; o.data.name = s.name
		bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth))
		return o

def car():
	"""Low wedge coupe, seen mostly from behind. Length along Y, front at +Y, 4.7 x 2.1 x 1.1 m."""
	p = Part("car")
	def ring(y, w, z0, z1, wt, zs):      # one slice: half width at the shoulder, floor, top, half width at the top, shoulder height
		lo = min(.16, (zs - z0) * .45)
		return [(-w * .86, y, z0), (w * .86, y, z0), (w, y, z0 + lo), (w, y, zs), (wt, y, z1), (-wt, y, z1), (-w, y, zs), (-w, y, z0 + lo)]
	p.loft([ring(-2.12, .84, .36, .80, .74, .72), ring(-1.75, .90, .28, .86, .74, .76), ring(-.9, .88, .24, .84, .72, .72), ring(.3, .86, .24, .74, .72, .66), ring(1.3, .88, .24, .64, .70, .56), ring(2.1, .84, .28, .50, .66, .44), ring(2.45, .74, .30, .40, .6, .37)], "paint", .035)
	def fender(s):      # swollen arches, each its own panel with a gap to the body
		for y, l, w, h in ((-1.42, .78, .34, .92), (1.42, .72, .28, .74)):
			r = []
			for k in range(7):
				t = k / 6; u = math.sin(t * math.pi) ** .55; yy = y - l + 2 * l * t
				r.append([(s * .74, yy, .30), (s * (.80 + w * (.55 + .45 * u)), yy, .32), (s * (.80 + w * (.6 + .4 * u)), yy, .42 + (h - .5) * u * .7), (s * (.78 + w * .45), yy, .5 + (h - .5) * u), (s * .72, yy, .5 + (h - .5) * u * .96)])
			p.loft(r, "paint" if s > 0 or y > 0 else "paint2", .022)
		p.box((s * .985, 0, .30), (.16, 1.5, .10), "dark", .015); p.box((s * 1.03, -.1, .42), (.03, 1.2, .10), "dark", .008)      # skirt, side blade
		p.box((s * .93, -.55, .62), (.12, .62, .22), "dark", .03, (0, 0, s * -.12)); 
		for k in range(4): p.box((s * .985, -.78 + k * .15, .62), (.05, .025, .18), "steel", .004, (.5, 0, 0))      # side intake
		p.box((s * .90, .52, .95), (.24, .10, .10), "paint", .025); p.tube((s * .72, .50, .84), (s * .86, .52, .93), .018, "dark", 8)      # mirror
	p.both(fender)
	# cabin: dark glass wedge with a painted spine and pillars
	def cab(y, w, z): return [(-w, y, .70), (w, y, .70), (w * .74, y, z), (-w * .74, y, z)]
	p.loft([cab(-1.0, .60, .80), cab(-.55, .66, 1.05), cab(-.05, .68, 1.14), cab(.35, .67, 1.09), cab(1.15, .60, .68)], "glass", .03)
	p.loft([[(-w, y, z - .02), (w, y, z - .02), (w * .8, y, z + .035), (-w * .8, y, z + .035)] for y, w, z in ((-1.05, .12, .82), (-.55, .13, 1.06), (-.05, .15, 1.15), (.35, .17, 1.10))], "paint", .012)
	def pillar(s): p.loft([[(s * (x - .045), y, z), (s * (x + .045), y, z - .03), (s * (x + .045), y, z + .02), (s * (x - .045), y, z + .05)] for y, x, z in ((-1.25, .60, .80), (-.55, .54, 1.03), (-.05, .54, 1.13), (.35, .53, 1.08), (1.1, .56, .70))], "paint", .012)
	p.both(pillar)
	# engine cover with louvres, sunk between the arches
	p.box((0, -1.45, .845), (1.02, .86, .06), "dark", .012, (.03, 0, 0))
	for k in range(8): p.box((0, -1.08 - k * .098, .895), (.92, .055, .022), "steel", .005, (.42, 0, 0))
	p.box((0, -1.45, .905), (.07, .84, .05), "dark", .01, (.03, 0, 0)); 
	for k in range(5): p.box((0, -1.12 - k * .055, .938), (.035, .03, .014), "red")      # small brake light in the spine
	# tail: black band with the light bar, bumper, diffuser
	p.box((0, -2.13, .66), (1.72, .10, .22), "dark", .02); p.box((0, -2.10, .80), (1.86, .20, .045), "dark", .012, (-.10, 0, 0)); p.box((0, -2.18, .815), (1.80, .10, .018), "paint", .005, (-.2, 0, 0))
	def tail(s):
		for k in range(12): p.box((s * (.055 + k * .036), -2.187, .655), (.020, .02, .075), "red", .003)
		o = [(.56, .60), (.86, .575), (.90, .66), (.84, .735), (.56, .72)]      # frame of the main light
		for (x1, z1), (x2, z2) in zip(o, o[1:] + o[:1]): p.tube((s * x1, -2.19, z1), (s * x2, -2.19, z2), .012, "red", 6)
		p.box((s * .71, -2.18, .66), (.20, .015, .05), "red", .004); p.box((s * .72, -2.17, .655), (.32, .02, .12), "dark", .01)
		p.box((s * .80, -2.12, .46), (.30, .22, .16), "paint" if s > 0 else "paint2", .03); p.box((s * .80, -2.24, .46), (.18, .02, .06), "dark", .008)
		p.box((s * .98, -1.98, .36), (.10, .5, .06), "paint", .015)
		p.tube((s * .33, -1.9, .40), (s * .33, -2.27, .40), .135, "steel", 28, .125, inner=.86); p.tube((s * .33, -1.95, .40), (s * .33, -2.20, .40), .10, "dark", 20)      # exhaust
		p.tube((s * .33, -2.205, .40), (s * .33, -2.225, .40), .098, "cyan", 28, inner=.86)
		for k in range(10): t = k / 10 * math.tau; p.box((s * .33 + math.cos(t) * .05, -2.21, .40 + math.sin(t) * .05), (.008, .012, .075), "steel", 0, (0, -t + math.pi / 2, 0))
		for k in range(3): p.box((s * (.14 + k * .20), -2.10, .24), (.018, .42, .15), "dark", .005)
		p.tube((s * .42, -2.13, .52), (s * .56, -2.0, .50), .014, "steel", 8); p.box((s * .52, -1.66, .895), (.05, .05, .03), "steel", .008)
	p.both(tail)
	p.box((0, -2.10, .40), (.26, .16, .15), "dark", .015); p.box((0, -2.195, .42), (.22, .012, .09), "white", .004); p.box((0, -2.02, .27), (1.7, .5, .05), "dark", .012, (-.14, 0, 0))
	# wing on two stands
	p.loft([[(x, -2.02, .985 + e), (x, -1.80, .955 + e), (x, -1.80, .975 + e), (x, -2.02, 1.012 + e)] for x, e in ((-.98, -.02), (-.6, .02), (.6, .02), (.98, -.02))], "dark", .006)
	def stand(s): p.box((s * .62, -1.86, .90), (.03, .16, .16), "steel", .006, (.25, 0, 0)); p.box((s * .985, -1.91, .96), (.025, .28, .12), "paint", .01)
	p.both(stand)
	# wheels
	def wheel(s):
		for y, r, w in ((-1.42, .35, .30), (1.42, .33, .24)):
			x = s * .93; p.tube((x - w / 2, y, r), (x + w / 2, y, r), r, "rubber", 40); f = x + s * (w / 2 + .004)
			p.tube((f, y, r), (f + s * .012, y, r), r * .76, "steel", 36, inner=.9); p.tube((f, y, r), (f + s * .015, y, r), r * .70, "cyan", 36, inner=.965)
			for k in range(9): t = k / 9 * math.tau; p.box((f + s * .006, y + math.cos(t) * r * .38, r + math.sin(t) * r * .38), (.02, r * .72, .04), "steel", .006, (t, 0, 0))
	p.both(wheel)
	# bolts, hatch lines, an aerial: small things at a human scale
	random.seed(3)
	for s in (-1, 1):
		for k in range(7): p.tube((s * (.94 + .02 * (k % 2)), -2.0 + k * .17, .80 + .10 * math.sin(k / 6 * math.pi)), (s * (.95 + .02 * (k % 2)), -2.0 + k * .17, .825 + .10 * math.sin(k / 6 * math.pi)), .011, "steel", 6)
		p.box((s * .36, 1.55, .605), (.34, .40, .02), "dark", .006, (-.13, 0, 0)); p.box((s * .60, 2.40, .40), (.26, .05, .035), "white", .006)
	p.tube((-.70, -1.05, .88), (-.74, -1.16, 1.42), .006, "dark", 6, .003); p.box((.55, -1.10, .90), (.14, .10, .04), "dark", .01)
	return p.done()

def traffic(name, l, w, h, van):
	p = Part(name); z = .45
	if van: p.loft([[(-w / 2, y, .3), (w / 2, y, .3), (w / 2, y, a * .55), (w / 2 * .9, y, a), (-w / 2 * .9, y, a), (-w / 2, y, a * .55)] for y, a in ((-l / 2, h), (l * .25, h), (l * .36, h * .62), (l / 2, h * .5))], "paint2", .06)
	else:
		p.loft([[(-w / 2, y, .28), (w / 2, y, .28), (w / 2, y, a * .7), (w / 2 * .92, y, a), (-w / 2 * .92, y, a), (-w / 2, y, a * .7)] for y, a in ((-l / 2, .78), (-l * .35, .92), (l * .2, .88), (l / 2, .66))], "paint2", .05)
		p.loft([[(-w * a, y, .8), (w * a, y, .8), (w * a * .8, y, b), (-w * a * .8, y, b)] for y, a, b in ((-l * .36, .43, .92), (-l * .2, .44, h), (l * .06, .44, h), (l * .24, .42, .9))], "glass", .03)
	if van: p.box((0, -l / 2 - .005, h * .68), (w * .74, .03, h * .3), "glass", .02)
	for s in (-1, 1):
		p.box((s * w * .39, -l / 2 - .01, .72), (w * .17, .05, .10 if not van else .3), "red", .012); p.box((s * w * .36, l / 2 - .01, .56), (w * .2, .06, .1), "white", .012)
		for y in (-l * .3, l * .3): p.tube((s * (w / 2 - .22), y, .32), (s * (w / 2 + .01), y, .32), .32, "rubber", 24); p.tube((s * (w / 2 + .0), y, .32), (s * (w / 2 + .02), y, .32), .2, "steel", 18)
	p.box((0, -l / 2 - .02, .42), (w * .96, .1, .16), "dark", .02); p.box((0, -l / 2 - .03, .60), (.4, .02, .1), "white", .004)
	return p.done()

def kit():
	r = []
	def P(n, fn): p = Part(n); fn(p); r.append(p.done())
	# windows: wall side at y = 0, looking to -Y, origin at the middle of the sill line
	def win(w, h, nx, ny):
		def f(p):
			t = .07; d = .14
			for s in (-1, 1): p.box((s * (w / 2), -.02, h / 2), (t, d, h + t), "metal", .01)
			p.box((0, -.02, h), (w + t, d, t), "metal", .01); p.box((0, -.08, -.02), (w + .28, .30, .09), "concrete", .018); p.box((0, -.05, h + .14), (w + .34, .16, .20), "concrete", .02)
			for i in range(1, nx): p.box((-w / 2 + w * i / nx, .0, h / 2), (.035, .06, h), "metal", .005)
			for i in range(1, ny): p.box((0, .0, h * i / ny), (w, .06, .035), "metal", .005)
		return f
	P("window_a", win(1.5, 1.9, 2, 3)); P("window_b", win(2.3, 1.8, 4, 3))
	def ac(p):
		p.box((0, -.34, .32), (.86, .42, .60), "white", .03); p.tube((-.08, -.55, .32), (-.08, -.575, .32), .24, "dark", 24); 
		for k in range(5): p.tube((-.08, -.58, .32), (-.08, -.59, .32), .05 + k * .045, "steel", 24, inner=.94)
		for s in (-1, 1): p.box((s * .3, -.26, -.01), (.05, .5, .05), "metal", .006)
	P("ac", ac)
	def pipe(p):
		p.tube((0, -.12, 0), (0, -.12, 3.4), .06, "metal", 10); p.tube((0, -.12, 1.6), (0, -.12, 1.72), .085, "metal", 10); p.box((0, -.05, 1.66), (.2, .1, .05), "metal", .008)
	P("pipe", pipe)
	def escape(p):      # fire escape, one floor high
		p.box((0, -.62, .0), (3.4, 1.2, .05), "metal", .01)
		for k in range(16): p.box((-1.6 + k * .213, -.62, .03), (.03, 1.2, .03), "metal")
		for z in (.55, 1.05): p.box((0, -1.2, z), (3.4, .04, .04), "metal"); [p.box((s * 1.68, -.62, z), (.04, 1.2, .04), "metal") for s in (-1, 1)]
		for k in range(13): p.box((-1.68 + k * .28, -1.2, .52), (.022, .022, 1.05), "metal")
		for s in (-1, 1): p.box((.0, -.62 + s * .28, 1.72), (4.1, .05, .16), "metal", .006, (0, -.98 * .98, 0))
		for k in range(10): p.box((-1.05 + k * .232, -.62, .20 + k * .338), (.24, .54, .03), "metal")
	P("escape", escape)
	def cornice(p): p.box((0, -.12, .2), (4, .40, .22), "concrete", .04); p.box((0, -.05, -.05), (4, .22, .3), "concrete", .03); [p.box((-1.8 + k * .6, -.2, .02), (.16, .26, .2), "concrete", .03) for k in range(7)]
	P("cornice", cornice)
	def pillar(p): p.box((0, -.10, 1.7), (.5, .26, 3.4), "wall", .03)
	P("pillar", pillar)
	def shop(p):      # frame of a shop front, 4 m wide, glass comes from the engine
		for s in (-1, 1): p.box((s * 1.94, -.10, 1.6), (.16, .28, 3.2), "metal", .02)
		p.box((0, -.10, .22), (3.8, .24, .44), "concrete", .03); p.box((0, -.14, 2.86), (4.0, .34, .72), "dark", .03)
		for k in (1, 2, 3): p.box((-1.9 + k * .95, -.04, 1.5), (.06, .1, 2.2), "metal", .008)
		p.box((0, -.55, 2.46), (3.9, .9, .05), "metal", .01, (.22, 0, 0))
	P("shop", shop)
	def shutter(p):
		p.box((0, -.10, 2.86), (4.0, .34, .72), "metal", .03)
		for k in range(17): p.box((0, -.05, .08 + k * .15), (3.7, .07, .11), "metal", .03, seg=1)
		for s in (-1, 1): p.box((s * 1.92, -.10, 1.4), (.16, .2, 2.8), "metal", .02)
	P("shutter", shutter)
	def lamp(p):      # arm reaches to -Y, over the road
		p.tube((0, 0, 0), (0, 0, .9), .13, "metal", 14, .11); p.tube((0, 0, .9), (0, 0, 7.6), .085, "metal", 12, .06); last = (0, 0, 7.6)
		for k in range(1, 7): t = k / 6; q = (0, -2.4 * math.sin(t * 1.5), 7.6 + .75 * (1 - math.cos(t * 1.5))); p.tube(last, q, .05, "metal", 10); last = q
		p.box((0, -2.75, 8.27), (.34, .95, .14), "metal", .04); p.box((0, -2.78, 8.185), (.24, .72, .03), "amber", .006)
	P("lamp", lamp)
	def gantry(p):      # traffic lights over the whole road, 17 m
		for s in (-1, 1): p.tube((s * 8.6, 0, 0), (s * 8.6, 0, 7.0), .13, "metal", 12)
		for z in (6.3, 6.9): p.tube((-8.6, 0, z), (8.6, 0, z), .06, "metal", 8)
		for k in range(17): p.tube((-8.6 + k * 1.012, 0, 6.3 if k % 2 else 6.9), (-7.59 + k * 1.012, 0, 6.9 if k % 2 else 6.3), .028, "metal", 6)
		for x in (-5, 0, 5): p.box((x, .16, 6.2), (1.0, .26, 1.0), "dark", .05); p.box((x, .32, 6.2), (.86, .03, .86), "dark", .02); p.box((x, .5, 6.72), (1.0, .5, .04), "dark", .01)
	P("gantry", gantry)
	def bollard(p): p.tube((0, 0, 0), (0, 0, .85), .075, "dark", 14); p.tube((0, 0, .72), (0, 0, .78), .079, "amber", 14); p.tube((0, 0, .85), (0, 0, .88), .075, "dark", 14, .05)
	P("bollard", bollard)
	def sign_v(p): p.box((0, 0, 0), (.24, 1.24, 4.24), "dark", .03); [p.box((0, .78, z), (.06, .4, .06), "metal", .008) for z in (-1.6, 1.6)]
	P("sign_v", sign_v)
	def sign_h(p): p.box((0, -.14, 0), (3.4, .22, .94), "dark", .03)
	P("sign_h", sign_h)
	def bin_(p):
		p.box((0, 0, .62), (1.7, .95, 1.0), "metal", .04, taper=1.05); p.box((0, .05, 1.16), (1.8, 1.0, .08), "dark", .03, (.06, 0, 0)); [p.box((-.7 + k * .35, -.5, .6), (.05, .06, .9), "metal", .01) for k in range(5)]
	P("bin", bin_)
	def bags(p):
		random.seed(9)
		for k in range(4):
			bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=.3, location=(k * .42 - .6, random.uniform(-.1, .2), .24)); o = bpy.context.object; o.data.materials.append(mat("dark"))
			for v in o.data.vertices: v.co *= 1 + .13 * math.sin(v.co.x * 17 + k) * math.cos(v.co.y * 15) ; v.co.z *= .85
			p.obs.append(o); bpy.ops.object.transform_apply(location=True)
	P("bags", bags)
	def tank(p):
		p.tube((0, 0, 1.4), (0, 0, 4.0), 1.3, "metal", 24); p.tube((0, 0, 4.0), (0, 0, 4.7), 1.36, "metal", 24, .1)
		for k in range(4): t = k / 4 * math.tau + .4; p.box((math.cos(t) * 1.05, math.sin(t) * 1.05, .7), (.13, .13, 1.5), "metal", .01)
	P("tank", tank)
	return r

obs = [car(), traffic("sedan", 4.4, 1.85, 1.38, False), traffic("van", 5.2, 2.0, 2.3, True)] + kit()
for o in obs: print(o.name, len(o.data.polygons), [m.name for m in o.data.materials])
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=A[0], export_format="GLB", use_selection=True, export_yup=True, export_texcoords=False, export_materials="EXPORT", export_animations=False)
if len(A) > 1:      # pictures to look at: car from behind and front, then all parts
	import os
	sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 1100; sc.render.resolution_y = 620
	w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.35, .4, .48, 1)
	l = bpy.data.lights.new("s", "SUN"); l.energy = 3; lo = bpy.data.objects.new("s", l); lo.rotation_euler = (.7, .3, .4); sc.collection.objects.link(lo)
	c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co
	x = 0
	for o in obs[1:]: x += max(o.dimensions.x, 1) / 2 + .8; o.location = (x, 20, 0); x += max(o.dimensions.x, 1) / 2 + .8
	def shot(n, a, b, lens): co.location = a; co.rotation_euler = (Vector(b) - Vector(a)).to_track_quat("-Z", "Y").to_euler(); c.lens = lens; sc.render.filepath = A[1].replace(".png", f"_{n}.png"); bpy.ops.render.render(write_still=True)
	shot("back", (0, -6.2, 2.1), (0, 0, .55), 50); shot("quarter", (3.9, -4.4, 1.7), (0, -.3, .5), 45); shot("front", (-3.6, 5.4, 1.6), (0, 0, .5), 45); shot("kit", (x * .5, -20, 9), (x * .5, 20, 3), 26)
