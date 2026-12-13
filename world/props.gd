class_name Props
## Placeholder props built from primitives, cartoon-coloured and inked. Each returns a
## Node3D whose origin is where it is held (for hand props) or where it stands (for
## floor props). Meshy models replace these later; the names and origins stay.

const WOOD := Color("6b4428")
const WOOD_DARK := Color("43281a")
const IRON := Color("4a4c52")
const BRASS := Color("b08d4c")
const ROPE := Color("a08a5a")


## A torch held by the grip; the flame sits at local +Y 0.55. `light` adds a real light.
static func torch(light := true) -> Node3D:
	var t := Node3D.new()
	t.name = "Torch"
	Look.part(t, Look.cyl(0.035, 0.03, 0.6), WOOD, Vector3(0, 0.2, 0))
	Look.part(t, Look.cyl(0.06, 0.045, 0.14), ROPE, Vector3(0, 0.47, 0))
	var f := MeshInstance3D.new()
	f.name = "Flame"
	var q := QuadMesh.new()
	q.size = Vector2(0.44, 0.68)
	f.mesh = q
	f.material_override = Look.flame()
	f.position = Vector3(0, 0.79, 0)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(f)
	if light:
		var l := OmniLight3D.new()
		l.name = "Light"
		l.light_color = Color(1.0, 0.7, 0.45)
		l.light_energy = 1.4
		l.omni_range = 7.5
		l.omni_attenuation = 1.3
		l.position = Vector3(0, 0.8, 0)
		l.add_to_group(&"flicker")
		t.add_child(l)
	Look.bake(t, "torch", 0.008)
	f.material_overlay = null
	return t


## A wall sconce: an iron bracket with a torch in it. Faces +Z out of the wall.
static func sconce() -> Node3D:
	var s := Node3D.new()
	Look.part(s, Look.box(Vector3(0.14, 0.3, 0.06)), IRON, Vector3(0, 0, -0.03))
	Look.part(s, Look.box(Vector3(0.05, 0.05, 0.3)), IRON, Vector3(0, -0.08, 0.12))
	var t := torch(true)
	t.position = Vector3(0, -0.25, 0.26)
	t.rotation = Vector3(deg_to_rad(18), 0, 0)
	s.add_child(t)
	return s


static func club() -> Node3D:
	var c := Node3D.new()
	c.name = "Club"
	Look.part(c, Look.cyl(0.03, 0.03, 0.4), WOOD_DARK, Vector3(0, 0.1, 0))
	Look.part(c, Look.cyl(0.085, 0.045, 0.42), WOOD, Vector3(0, 0.48, 0))
	for i in 3:
		var a := TAU * i / 3.0
		Look.part(c, Look.cone(0.025, 0.08), IRON, Vector3(cos(a) * 0.08, 0.52 + i * 0.07, sin(a) * 0.08), Vector3(0, 0, -PI / 2).rotated(Vector3.UP, a))
	Look.bake(c, "club", 0.008)
	return c


static func mug() -> Node3D:
	var m := Node3D.new()
	m.name = "Mug"
	Look.part(m, Look.cyl(0.06, 0.055, 0.14), WOOD, Vector3(0, 0.07, 0))
	Look.part(m, Look.cyl(0.055, 0.055, 0.02), Color("e8d9a8"), Vector3(0, 0.145, 0))
	Look.part(m, Look.box(Vector3(0.02, 0.08, 0.05)), WOOD_DARK, Vector3(0.075, 0.07, 0))
	Look.bake(m, "mug", 0.006)
	return m


static func barrel(oil := false) -> Node3D:
	var b := Node3D.new()
	b.name = "OilBarrel" if oil else "Barrel"
	Look.part(b, Look.cyl(0.36, 0.36, 0.9, 12), Color("2f2a24") if oil else WOOD, Vector3(0, 0.45, 0))
	Look.part(b, Look.cyl(0.4, 0.4, 0.1, 12), IRON, Vector3(0, 0.2, 0))
	Look.part(b, Look.cyl(0.4, 0.4, 0.1, 12), IRON, Vector3(0, 0.7, 0))
	if oil:
		# a skull on it, so nobody can say they were not warned
		Look.part(b, Look.ball(0.11), Color("d9cfb4"), Vector3(0, 0.48, 0.36))
		Look.part(b, Look.ball(0.025), Color.BLACK, Vector3(-0.04, 0.5, 0.46))
		Look.part(b, Look.ball(0.025), Color.BLACK, Vector3(0.04, 0.5, 0.46))
	Look.bake(b, b.name)
	return b


static func crate() -> Node3D:
	var c := Node3D.new()
	c.name = "Crate"
	Look.part(c, Look.box(Vector3(0.75, 0.75, 0.75)), Color("7d5a36"), Vector3(0, 0.375, 0))
	Look.part(c, Look.box(Vector3(0.78, 0.1, 0.78)), WOOD_DARK, Vector3(0, 0.7, 0))
	Look.part(c, Look.box(Vector3(0.78, 0.1, 0.78)), WOOD_DARK, Vector3(0, 0.05, 0))
	Look.bake(c, "crate")
	return c


static func table() -> Node3D:
	var t := Node3D.new()
	t.name = "Table"
	Look.part(t, Look.box(Vector3(1.6, 0.1, 0.9)), WOOD, Vector3(0, 0.8, 0))
	for x in [-0.7, 0.7]:
		for z in [-0.35, 0.35]:
			Look.part(t, Look.box(Vector3(0.1, 0.8, 0.1)), WOOD_DARK, Vector3(x, 0.4, z))
	Look.bake(t, "table")
	return t


static func hay_bale() -> Node3D:
	var h := Node3D.new()
	Look.part(h, Look.box(Vector3(0.9, 0.5, 0.6)), Color("c49a45"), Vector3(0, 0.25, 0))
	Look.part(h, Look.box(Vector3(0.92, 0.04, 0.62)), Color("7a5a2a"), Vector3(0, 0.3, 0))
	Look.bake(h, "hay")
	return h


## A chicken. Carried under the arm by its middle; on the floor it stands on its feet.
static func chicken() -> Node3D:
	var c := Node3D.new()
	c.name = "Chicken"
	Look.part(c, Look.ball(0.16, 0.26), Color("f1ead8"), Vector3(0, 0.22, 0))
	Look.part(c, Look.ball(0.08), Color("f1ead8"), Vector3(0, 0.38, -0.12))
	Look.part(c, Look.cone(0.03, 0.07), Color("e8a33a"), Vector3(0, 0.37, -0.21), Vector3(-PI / 2, 0, 0))
	Look.part(c, Look.box(Vector3(0.025, 0.07, 0.08)), Color("c8322c"), Vector3(0, 0.47, -0.12))
	Look.part(c, Look.ball(0.018), Color.BLACK, Vector3(-0.06, 0.4, -0.17))
	Look.part(c, Look.ball(0.018), Color.BLACK, Vector3(0.06, 0.4, -0.17))
	Look.part(c, Look.cone(0.09, 0.14), Color("e4dcc4"), Vector3(0, 0.3, 0.17), Vector3(-PI / 3, 0, 0))
	for x in [-0.05, 0.05]:
		Look.part(c, Look.cyl(0.012, 0.012, 0.12, 5), Color("e8a33a"), Vector3(x, 0.06, 0))
	Look.bake(c, "chicken", 0.008)
	return c


## Treasure: a pile of coins that catches the light.
static func gold() -> Node3D:
	var g := Node3D.new()
	g.name = "Gold"
	for i in 7:
		var a := i * 2.4
		var r := 0.05 + i * 0.025
		Look.part(g, Look.cyl(0.07, 0.07, 0.02, 10), Color("e0b23c"), Vector3(cos(a) * r, 0.01 + (6 - i) * 0.018, sin(a) * r), Vector3(randf() * 0.3, 0, randf() * 0.3), 0.25)
	Look.bake(g, "", 0.006)
	return g


## Something you cannot walk through: a round post `radius` wide and `height` tall.
static func solid(radius: float, height: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = DungeonView.SCENERY_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position.y = height * 0.5
	body.add_child(cs)
	return body


## A stone pillar, 3 m tall and 0.5 m in radius, standing on its origin. Scale it to fit.
static func pillar(stone: Color) -> Node3D:
	var p := Node3D.new()
	p.name = "Pillar"
	Look.part(p, Look.box(Vector3(1.15, 0.28, 1.15)), stone.darkened(0.25), Vector3(0, 0.14, 0))
	Look.part(p, Look.cyl(0.46, 0.55, 2.3, 9), stone, Vector3(0, 1.4, 0))
	for i in 3:
		Look.part(p, Look.cyl(0.58, 0.58, 0.07, 9), stone.darkened(0.15), Vector3(0, 0.6 + i * 0.7, 0))
	Look.part(p, Look.box(Vector3(1.25, 0.3, 1.25)), stone.lightened(0.05), Vector3(0, 2.85, 0))
	Look.bake(p, "pillar%s" % stone.to_html(false), 0.01)
	return p


## A clay urn, 0.8 m tall: smash it for what is inside.
static func urn() -> Node3D:
	var u := Node3D.new()
	u.name = "Urn"
	var clay := Color("a8643c")
	Look.part(u, Look.ball(0.34, 0.62), clay, Vector3(0, 0.3, 0))
	Look.part(u, Look.cyl(0.14, 0.2, 0.2, 8), clay.darkened(0.1), Vector3(0, 0.66, 0))
	Look.part(u, Look.cyl(0.19, 0.14, 0.06, 8), clay.lightened(0.12), Vector3(0, 0.77, 0))
	Look.part(u, Look.cyl(0.345, 0.345, 0.05, 10), Color("e0b23c"), Vector3(0, 0.32, 0), Vector3.ZERO, 0.2)
	Look.bake(u, "urn", 0.008)
	return u
