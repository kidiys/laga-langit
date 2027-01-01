extends Node3D

const RX := 48.0
const RZ := 28.0
const GX := 40.0
const NAMA := ["Pelontar", "Penjaga", "Penghalau", "Pemburu Kilat"]
const POSISI := [[0, Vector3(8, 9, 0)], [0, Vector3(12, 12, -12)], [0, Vector3(12, 12, 12)], [1, Vector3(36, 11, 0)], [2, Vector3(20, 10, -8)], [2, Vector3(20, 10, 8)], [3, Vector3(4, 18, 0)]]
const CINCIN := [Vector2(8, -5), Vector2(14, 5)] # x = tinggi, y = z
const WARNA := [Color("c0392b"), Color("2471a3")]

var unit := []
var aku := {}
var bola: Node3D
var ganggu := []
var emas: Node3D
var pemegang = null
var laju := Vector3.ZERO
var tujuan_emas := Vector3.ZERO
var skor := [0, 0]
var waktu := 180.0
var jeda := 0.0
var muncul_emas := 20.0
var yaw := -PI / 2
var kamera := Camera3D.new()
var hud := Label.new()
var di_hp := OS.has_feature("mobile") or OS.has_feature("web_android")
var jari := {}
var bantuan: Label
const TOMBOL := {
	"MAJU": Rect2(150, 430, 110, 90), "MUNDUR": Rect2(150, 620, 110, 90),
	"KIRI": Rect2(30, 525, 110, 90), "KANAN": Rect2(270, 525, 110, 90),
	"NAIK": Rect2(1140, 430, 120, 100), "TURUN": Rect2(1140, 590, 120, 100),
	"AKSI": Rect2(990, 525, 130, 110), "ROLE": Rect2(1140, 20, 120, 70),
}

func benda(mesh: Mesh, warna: Color, pos: Vector3, induk: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = warna
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	(induk if induk else self).add_child(m)
	return m

func bulat(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	return s

func tabung(atas: float, bawah: float, tinggi: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = atas
	c.bottom_radius = bawah
	c.height = tinggi
	return c

func penyihir(warna: Color) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var sapu := benda(tabung(0.08, 0.08, 2.8), Color("8d5524"), Vector3.ZERO, n)
	sapu.rotation.x = PI / 2
	var ijuk := benda(tabung(0.1, 0.4, 0.9), Color("d4a855"), Vector3(0, 0, 1.7), n)
	ijuk.rotation.x = -PI / 2
	benda(tabung(0.15, 0.55, 1.2), warna, Vector3(0, 0.65, 0.1), n)
	benda(bulat(0.34), Color("f1c27d"), Vector3(0, 1.55, 0), n)
	benda(tabung(0.0, 0.42, 0.6), warna.darkened(0.4), Vector3(0, 2.05, 0), n)
	return n

func bangun_stadion() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("7fb3e6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.6)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var matahari := DirectionalLight3D.new()
	matahari.rotation_degrees = Vector3(-50, 30, 0)
	add_child(matahari)
	var tanah := benda(tabung(1, 1, 1), Color("2e7d46"), Vector3(0, -0.5, 0))
	tanah.scale = Vector3(RX + 8, 1, RZ + 8)
	for i in 16:
		var a := TAU * i / 16
		var p := Vector3(cos(a) * (RX + 5), 0, sin(a) * (RZ + 5))
		var w: Color = [Color("c0392b"), Color("2471a3"), Color("b7950b"), Color("1e8449")][i % 4]
		benda(tabung(2, 2.5, 16), Color("a1887f"), p + Vector3(0, 8, 0))
		benda(tabung(0.0, 3, 5), w, p + Vector3(0, 18.5, 0))
	for sisi in [-1, 1]:
		for c in CINCIN:
			var t := TorusMesh.new()
			t.inner_radius = 2.2
			t.outer_radius = 2.6
			var cincin := benda(t, Color("f4d03f"), Vector3(GX * sisi, c.x, c.y))
			cincin.rotation.z = PI / 2
			benda(tabung(0.2, 0.2, c.x - 2.4), Color("f4d03f"), Vector3(GX * sisi, (c.x - 2.4) / 2, c.y))

func _ready() -> void:
	bangun_stadion()
	for tim in 2:
		for p in POSISI:
			var rumah: Vector3 = p[1]
			rumah.x *= -1 if tim == 0 else 1
			var n := penyihir(WARNA[tim])
			n.position = rumah
			unit.append({"node": n, "tim": tim, "peran": p[0], "rumah": rumah, "pingsan": 0.0})
	aku = unit[0]
	benda(bulat(0.35), Color.WHITE, Vector3(0, 3.0, 0), aku.node)
	bola = benda(bulat(0.6), Color("e67e22"), Vector3(0, 10, 0))
	for z in [-10, 10]:
		ganggu.append({"node": benda(bulat(0.7), Color("212121"), Vector3(0, 12, z)), "laju": Vector3.ZERO, "tahan": 5.0})
	emas = benda(bulat(0.3), Color("ffd700"), Vector3(0, 20, 0))
	emas.visible = false
	add_child(kamera)
	kamera.fov = 75
	var lapis := CanvasLayer.new()
	add_child(lapis)
	hud.position = Vector2(20, 12)
	hud.add_theme_font_size_override("font_size", 24)
	lapis.add_child(hud)
	bantuan = Label.new()
	bantuan.text = "KONTROL (H: sembunyikan)\nW / S : maju / mundur\nA / D : belok\nSpasi / Shift : naik / turun\nF : lempar / pukul\n1-4 : ganti role\nR : main ulang"
	bantuan.position = Vector2(20, 500)
	bantuan.add_theme_font_size_override("font_size", 22)
	bantuan.visible = not di_hp
	lapis.add_child(bantuan)
	if di_hp:
		for t in TOMBOL:
			var kotak := Button.new()
			kotak.text = t
			kotak.position = TOMBOL[t].position
			kotak.size = TOMBOL[t].size
			kotak.mouse_filter = Control.MOUSE_FILTER_IGNORE
			kotak.modulate.a = 0.7
			lapis.add_child(kotak)

func batasi(p: Vector3) -> Vector3:
	var e := Vector2(p.x / RX, p.z / RZ)
	if e.length() > 1.0:
		e = e.normalized()
	return Vector3(e.x * RX, clampf(p.y, 1.0, 24.0), e.y * RZ)

func ke_gawang(tim: int, dari: Vector3) -> Vector3:
	var x := GX if tim == 0 else -GX
	var c: Vector2 = CINCIN[0] if dari.z < 0 else CINCIN[1]
	return Vector3(x, c.x, c.y)

func lempar(u: Dictionary, arah: Vector3) -> void:
	pemegang = null
	laju = arah.normalized() * 34
	jeda = 0.35

func pukul(u: Dictionary) -> void:
	for g in ganggu:
		if g.node.position.distance_to(u.node.position) < 4.5:
			for l in unit:
				if l.tim != u.tim and l.peran != 2:
					g.laju = (l.node.position - g.node.position).normalized() * 30
					g.tahan = 1.5
					if randf() < 0.3:
						break

func ganti_role(pilih: int) -> void:
	for u in unit:
		if u.tim == 0 and u.peran == pilih:
			aku.node.get_child(aku.node.get_child_count() - 1).reparent(u.node, false)
			aku = u
			return

func aksi() -> void:
	if is_same(pemegang, aku):
		var depan := Vector3(-sin(yaw), 0, -cos(yaw))
		var sasaran: Vector3 = ke_gawang(0, aku.node.position) - aku.node.position
		lempar(aku, sasaran if depan.angle_to(sasaran) < 0.8 else depan + Vector3(0, 0.15, 0))
	elif aku.peran == 2:
		pukul(aku)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_R:
		get_tree().reload_current_scene()
	elif event.keycode == KEY_H:
		bantuan.visible = not bantuan.visible
	elif event.keycode == KEY_F:
		aksi()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
		ganti_role(event.keycode - KEY_1)

func _input(event: InputEvent) -> void:
	if not di_hp:
		return
	if event is InputEventScreenTouch:
		if not event.pressed:
			jari.erase(event.index)
			return
		if waktu <= 0:
			get_tree().reload_current_scene()
			return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		var nama := ""
		for t in TOMBOL:
			if TOMBOL[t].has_point(event.position):
				nama = t
		jari[event.index] = nama
		if event is InputEventScreenTouch and nama == "AKSI":
			aksi()
		elif event is InputEventScreenTouch and nama == "ROLE":
			ganti_role((aku.peran + 1) % 4)

func tombol(k: Key) -> float:
	var sentuh := {KEY_W: "MAJU", KEY_S: "MUNDUR", KEY_A: "KIRI", KEY_D: "KANAN", KEY_SPACE: "NAIK", KEY_SHIFT: "TURUN"}
	return 1.0 if Input.is_physical_key_pressed(k) or sentuh[k] in jari.values() else 0.0

func _process(delta: float) -> void:
	if waktu <= 0:
		hud.text = "SELESAI  Merah %d - %d Biru   (R / ketuk: main lagi)" % skor
		return
	waktu -= delta
	jeda -= delta
	muncul_emas -= delta
	emas.visible = muncul_emas <= 0
	for u in unit:
		var n: Node3D = u.node
		u.pingsan -= delta
		if u.pingsan > 0:
			continue
		if is_same(u, aku):
			yaw += (tombol(KEY_A) - tombol(KEY_D)) * 2.2 * delta
			var arah := Vector3(-sin(yaw), 0, -cos(yaw)) * (tombol(KEY_W) - tombol(KEY_S) * 0.5)
			arah.y = tombol(KEY_SPACE) - tombol(KEY_SHIFT)
			n.position = batasi(n.position + arah * 18 * delta)
			n.rotation.y = yaw
			continue
		var target: Vector3 = u.rumah
		if u.peran == 0:
			if is_same(pemegang, u):
				target = ke_gawang(u.tim, n.position)
				if n.position.distance_to(target) < 14:
					lempar(u, target - n.position + Vector3(randf_range(-2, 2), randf_range(-2, 3), randf_range(-2, 2)))
			elif pemegang == null or pemegang.tim != u.tim:
				target = bola.position
			else:
				target = pemegang.node.position + Vector3(6 if u.tim == 0 else -6, 0, u.rumah.z)
		elif u.peran == 1:
			target.z = clampf(bola.position.z, -6, 6)
			target.y = clampf(bola.position.y, 7, 15)
			if is_same(pemegang, u):
				lempar(u, Vector3(-u.rumah.x, 2, randf_range(-15, 15)))
		elif u.peran == 2:
			target = ganggu[0 if u.rumah.z < 0 else 1].node.position
			if n.position.distance_to(target) < 3:
				pukul(u)
		elif emas.visible:
			target = emas.position
		var beda: Vector3 = target - n.position
		if beda.length() > 0.5:
			n.position = batasi(n.position + beda.normalized() * (11 if u.peran != 3 else 13) * delta)
			n.rotation.y = atan2(-beda.x, -beda.z)

	if pemegang == null:
		var lama := bola.position
		laju.y -= 6 * delta
		laju *= 1.0 - 0.5 * delta
		bola.position = batasi(bola.position + laju * delta)
		if bola.position.y <= 1.0:
			laju.y = abs(laju.y) * 0.6
		for sisi in [-1, 1]:
			var x: float = GX * sisi
			if (lama.x - x) * (bola.position.x - x) < 0:
				for c in CINCIN:
					if Vector2(bola.position.y - c.x, bola.position.z - c.y).length() < 2.2:
						skor[0 if sisi > 0 else 1] += 10
						bola.position = Vector3(0, 10, 0)
						laju = Vector3.ZERO
		if jeda <= 0:
			for u in unit:
				if u.peran <= 1 and u.pingsan <= 0 and u.node.position.distance_to(bola.position) < 2.2:
					pemegang = u
					jeda = 0.8
					break
	else:
		bola.position = pemegang.node.position + Vector3(0, 0.6, 0) - pemegang.node.basis.z * 1.3
		if jeda <= 0:
			for u in unit:
				if u.tim != pemegang.tim and u.peran == 0 and u.pingsan <= 0 and u.node.position.distance_to(pemegang.node.position) < 2.0:
					pemegang = u
					jeda = 1.2
					break

	for g in ganggu:
		g.tahan -= delta
		var gn: Node3D = g.node
		if g.tahan <= 0:
			var dekat: Vector3 = unit[0].node.position
			for u in unit:
				if u.peran != 2 and gn.position.distance_to(u.node.position) < gn.position.distance_to(dekat):
					dekat = u.node.position
			g.laju = g.laju.lerp((dekat - gn.position).normalized() * 12, delta)
		gn.position = batasi(gn.position + g.laju * delta)
		for u in unit:
			if u.peran != 2 and u.pingsan <= 0 and gn.position.distance_to(u.node.position) < 1.5:
				u.pingsan = 1.5
				g.tahan = 4.0
				g.laju = Vector3(randf_range(-15, 15), 5, randf_range(-15, 15))
				if is_same(pemegang, u):
					pemegang = null
					laju = Vector3.ZERO

	if emas.visible:
		if emas.position.distance_to(tujuan_emas) < 2:
			tujuan_emas = batasi(Vector3(randf_range(-RX, RX), randf_range(4, 22), randf_range(-RZ, RZ)))
		emas.position = emas.position.move_toward(tujuan_emas, 14 * delta)
		for u in unit:
			if u.peran == 3 and u.node.position.distance_to(emas.position) < 1.8:
				skor[u.tim] += 30
				muncul_emas = 30.0
				emas.visible = false
				break

	var depan := Vector3(-sin(yaw), 0, -cos(yaw))
	kamera.position = aku.node.position - depan * 9 + Vector3(0, 4.5, 0)
	kamera.look_at(aku.node.position + depan * 5)
	hud.text = "Merah %d - %d Biru | Waktu %d | Kamu: %s%s" % [skor[0], skor[1], ceili(waktu), NAMA[aku.peran], " (PEGANG BOLA)" if is_same(pemegang, aku) else ""]
