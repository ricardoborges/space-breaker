extends RefCounted
## Chefe das fases múltiplas de 3.
## Um núcleo que se move, cria barreiras e ataca a raquete com projéteis.
## O núcleo pode ser atingido desde o início; destruir as torretas rende pontos e power-ups.
## A cada terço de vida perdido ele cria barreiras e fica mais agressivo.

const DEFS := [
	{"name": "NÚCLEO ORBITAL", "p": "b0", "w": 230.0, "rx": 96.0, "ry": 90.0,
		"tur": Vector2(148, 16), "tur_w": 116.0, "tur_r": 34.0,
		"proj": "b0_proj_0", "col": Color(1.0, 0.4, 0.15)},
	{"name": "NAVE-MÃE XEL'THAR", "p": "b1", "w": 300.0, "rx": 128.0, "ry": 68.0,
		"tur": Vector2(166, 34), "tur_w": 92.0, "tur_r": 32.0,
		"proj": "b1_proj_0", "col": Color(1.0, 0.3, 0.75)},
	{"name": "CRUZADOR XEL'THAR", "p": "b2", "w": 340.0, "rx": 152.0, "ry": 54.0,
		"tur": Vector2(184, 22), "tur_w": 90.0, "tur_r": 30.0,
		"proj": "b2_proj_2", "col": Color(1.0, 0.25, 0.85)},
]

const PROJ_R := 13.0
const INTRO_TIME := 10.0     # entrada cinematográfica antes da luta

var g  # nó principal (main.gd)
var d: Dictionary
var idx := 0
var loop := 0
var tier := 1

var pos := Vector2.ZERO
var target := Vector2.ZERO
var core_hp := 1.0
var core_max := 1.0
var turrets: Array = []      # {off, hp, max, flash, fire_t}
var stage := 0
var t := 0.0
var intro := 0.0
var intro_t := 0.0
var cine_step := 0
var cine_shot := 0.0
var flash := 0.0

var move_cd := 2.0
var shot_cd := 2.5
var next_turret := 0
var diff := 0                # dificuldade: 0 no primeiro chefe, cresce a cada luta
var brick_cd := 12.0
var dying := 0.0
var boom_cd := 0.0
var done := false
var introduced := false     # já começou a luta (alerta só na entrada)
var projs: Array = []        # {pos, vel, t}


var quick := false           # nova tentativa: entrada curta, sem a cena de 10 s


func _init(game, boss_tier: int, retry := false) -> void:
	quick = retry
	g = game
	tier = boss_tier
	idx = (tier - 1) % DEFS.size()
	loop = (tier - 1) / DEFS.size()
	d = DEFS[idx]
	diff = tier - 1
	core_max = 6.0 if diff == 0 else 10.0 + 4.0 * diff
	core_hp = core_max
	_build_turrets()
	pos = Vector2(g.W / 2.0, g.TOP - 220.0)
	target = Vector2(g.W / 2.0, _home_y())


func _build_turrets() -> void:
	turrets.clear()
	var hp := 2.0 if diff == 0 else 3.0 + diff + stage
	var off: Vector2 = d.tur
	for sx in [-1.0, 1.0]:
		turrets.append({"off": Vector2(off.x * sx, off.y), "hp": hp, "max": hp, "flash": 0.0, "fire_t": 0.0})


# ---------------------------------------------------------------- geometria

func _home_y() -> float:
	return g.TOP + 70.0 + d.ry


func _y_range() -> Vector2:
	var lo := _home_y()
	var hi := minf(lo + 120.0 + stage * 40.0, g.PADDLE_Y - 470.0)
	return Vector2(lo, maxf(lo, hi))


func _half_extent() -> float:
	var off: Vector2 = d.tur
	return off.x + d.tur_r


func _alive_turrets() -> Array:
	return turrets.filter(func(tu): return tu.hp > 0.0)


func _solid() -> bool:
	return not done and dying <= 0.0 and intro >= 1.0


## Normal de colisão de um círculo (centro p, raio r) contra uma elipse; ZERO se não colide.
func _ellipse_normal(p: Vector2, c: Vector2, radii: Vector2, r: float) -> Vector2:
	var dd := p - c
	var e := radii + Vector2(r, r)
	var q := (dd.x * dd.x) / (e.x * e.x) + (dd.y * dd.y) / (e.y * e.y)
	if q >= 1.0:
		return Vector2.ZERO
	var n := Vector2(dd.x / (e.x * e.x), dd.y / (e.y * e.y))
	return n.normalized() if n.length() > 0.00001 else Vector2.UP


func _ellipse_surface(p: Vector2, c: Vector2, radii: Vector2, r: float) -> Vector2:
	var dd := p - c
	if dd.length() < 0.01:
		dd = Vector2(0, -1)
	var e := radii + Vector2(r + 1.0, r + 1.0)
	var q := sqrt((dd.x * dd.x) / (e.x * e.x) + (dd.y * dd.y) / (e.y * e.y))
	return c + dd / q


# ---------------------------------------------------------------- atualização

## Roda sempre (inclusive em READY): animação, entrada em cena e movimento.
func tick(delta: float) -> void:
	t += delta
	flash = maxf(0.0, flash - delta * 5.0)
	for tu in turrets:
		tu.flash = maxf(0.0, tu.flash - delta * 5.0)
		tu.fire_t = maxf(0.0, tu.fire_t - delta)
	if intro < 1.0:
		_cinematic(delta)
		return
	if intro_t < INTRO_TIME + 2.0:
		intro_t += delta
	if dying > 0.0 or done:
		return
	var follow := 2.2 + stage * 0.6
	pos = pos.lerp(target, 1.0 - exp(-follow * delta))


## 10 s de tensão: desce, varre a tela disparando e ruge.
## Nada aqui fere o jogador; a bola só pode ser lançada no fim.
func _cinematic(delta: float) -> void:
	if quick:
		# nova tentativa: só desce até a posição e a luta recomeça
		intro_t += delta
		var kq := 1.0 - pow(1.0 - minf(intro_t / 1.6, 1.0), 3.0)
		pos = Vector2(g.W / 2.0, lerpf(g.TOP - 240.0, _home_y(), kq))
		target = pos
		if intro_t >= 1.6:
			intro = 1.0
			intro_t = INTRO_TIME + 2.0  # sem "LUTE!"
		return
	intro_t += delta
	intro = minf(1.0, intro_t / INTRO_TIME)
	var home := Vector2(g.W / 2.0, _home_y())
	var he := _half_extent()
	if intro_t < 2.2:
		var k := 1.0 - pow(1.0 - intro_t / 2.2, 3.0)
		pos = Vector2(g.W / 2.0, lerpf(g.TOP - 240.0, home.y, k))
		target = pos
		return
	if cine_step == 0:
		cine_step = 1
		g.shake = maxf(g.shake, 6.0)
		g._anim("ring", pos, 240.0, 0.45)
	elif cine_step == 1 and intro_t >= 3.4:
		cine_step = 2
		target = Vector2(g.SIDE + he, home.y + 30.0)
	elif cine_step == 2 and intro_t >= 4.6:
		cine_step = 3
		target = Vector2(g.W - g.SIDE - he, home.y + 50.0)
	elif cine_step == 3 and intro_t >= 5.8:
		cine_step = 4
		target = home
	elif cine_step == 4 and intro_t >= 8.6:
		cine_step = 5
		flash = 1.0
		g.shake = 18.0
		g._anim("ring", pos, 420.0, 0.6)
		g._anim("impact", pos, 300.0, 0.5)
		g._spawn_particles(pos, d.col, 40, 600.0)
		g._play("boss_alarm")
	# disparos de demonstração durante a varredura (sem projéteis)
	if intro_t >= 3.4 and intro_t < 6.4:
		cine_shot -= delta
		if cine_shot <= 0.0:
			cine_shot = 0.3
			next_turret = (next_turret + 1) % turrets.size()
			var tu: Dictionary = turrets[next_turret]
			tu.fire_t = 0.4
			var off: Vector2 = tu.off
			g._flash("muzzle", pos + off + Vector2(0, 12), 60.0, 0.12, false)
			g._play("boss_shot")
	if intro_t >= 6.6 and intro_t < 8.6:
		g.shake = maxf(g.shake, 1.0 + 4.0 * clampf((intro_t - 6.6) / 2.0, 0.0, 1.0))
	pos = pos.lerp(target, 1.0 - exp(-3.0 * delta))
	if intro >= 1.0:
		target = pos


## IA do chefe: só durante o jogo ativo.
func update(delta: float) -> void:
	if done:
		return
	if dying > 0.0:
		_update_dying(delta)
		return
	if intro < 1.0:
		return
	introduced = true
	var aggr := (0.7 + 0.15 * minf(diff, 4)) * (1.0 + 0.25 * stage)

	_update_move(delta)
	shot_cd -= delta * aggr
	if shot_cd <= 0.0:
		_shoot()
	brick_cd -= delta
	if brick_cd <= 0.0:
		brick_cd = 15.0 - stage * 2.0
		if g.bricks.size() < 3:
			_spawn_barrier()
	_update_projs(delta)


func _update_move(delta: float) -> void:
	move_cd -= delta
	if move_cd > 0.0:
		return
	move_cd = randf_range(2.2, 3.6) - stage * 0.5
	var he := _half_extent()
	var yr := _y_range()
	target = Vector2(randf_range(g.SIDE + he, g.W - g.SIDE - he), randf_range(yr.x, yr.y))


func _shoot() -> void:
	var alive := _alive_turrets()
	var aim := Vector2(g._aim_x() + randf_range(-50.0, 50.0), g.PADDLE_Y)
	var spd := 180.0 if diff == 0 else 210.0 + 30.0 * minf(diff, 5) + 35.0 * stage
	if alive.is_empty():
		# sem torretas: disparo direto do centro
		shot_cd = 4.0 if diff == 0 else maxf(1.8, 3.0 - 0.2 * diff)
		var o := pos + Vector2(0, d.ry * 0.6)
		_fire(o, (aim - o).normalized() * spd)
		return
	shot_cd = 3.5 if diff == 0 else maxf(1.4, 2.6 - 0.2 * diff)
	next_turret = (next_turret + 1) % alive.size()
	var tu: Dictionary = alive[next_turret]
	tu.fire_t = 0.4
	var off: Vector2 = tu.off
	var o := pos + off + Vector2(0, 12)
	var dir := (aim - o).normalized()
	_fire(o, dir * spd)
	if stage >= 2 and diff >= 1:
		_fire(o, dir.rotated(0.28) * spd)
		_fire(o, dir.rotated(-0.28) * spd)


func _fire(at: Vector2, vel: Vector2) -> void:
	projs.append({"pos": at, "vel": vel, "t": 0.0})
	g._flash("muzzle", at, 50.0, 0.12, false)
	g._play("boss_shot")


func _update_projs(delta: float) -> void:
	var keep: Array = []
	for p in projs:
		p.pos += p.vel * delta
		p.t += delta
		var pp: Vector2 = p.pos
		var who: int = g._paddle_at(pp, PROJ_R * 0.8)
		if who >= 0:
			g._anim("expl_m", pp, 150.0, 0.5)
			if g._player_hit(who):  # perde um poder antes de perder a bola
				return
			continue  # o tiro se desfaz na raquete
		var shot := false
		for ball in g.balls:
			if ball.pos.distance_to(pp) < g.BALL_R + PROJ_R:
				shot = true
				break
		if shot:
			g.score += 25
			g._anim("impact", pp, 70.0, 0.25)
			g._play("hit", 0.7)
			continue
		if pp.y < g.H + 40.0 and pp.x > -40.0 and pp.x < g.W + 40.0:
			keep.append(p)
	projs = keep


func _spawn_barrier() -> void:
	# uma fileira de blocos de pedra abaixo do chefe
	var bw: float = (g.W - 2.0 * g.SIDE - (g.COLS + 1) * g.BRICK_GAP) / g.COLS
	# abaixo da área por onde o chefe se move, para não sobrepor
	var y := minf(_y_range().y + d.ry + 46.0, g.PADDLE_Y - 380.0)
	var col_c := int((pos.x - g.SIDE) / (bw + g.BRICK_GAP))
	var hp := 1 if diff == 0 else clampi(stage + mini(diff, 1), 1, 3)
	var made := 0
	for col in range(col_c - 2, col_c + 2):
		if col < 0 or col >= g.COLS:
			continue
		var rect := Rect2(g.SIDE + g.BRICK_GAP + col * (bw + g.BRICK_GAP), y, bw, g.BRICK_H)
		if g.bricks.any(func(b): return b.rect.intersects(rect.grow(2.0))):
			continue
		g.bricks.append({"id": g._brick_id(), "rect": rect, "hp": hp, "max_hp": 3, "type": "S", "flash": 1.0,
			"spawn": -made * 0.08, "chip": 0})
		g._anim("ring", rect.get_center(), 90.0, 0.4)
		made += 1
	if made > 0:
		g._play("shield", 0.8)


## Nova tentativa após perder uma vida: o chefe mantém o dano já sofrido.
func carry_over(old) -> void:
	if old == null or old.done or old.dying > 0.0:
		return
	core_hp = old.core_hp
	stage = old.stage
	for i in mini(turrets.size(), old.turrets.size()):
		var ot: Dictionary = old.turrets[i]
		turrets[i].hp = ot.hp
		turrets[i].max = ot.max


func on_life_lost() -> void:
	projs.clear()
	shot_cd = 2.5


# ---------------------------------------------------------------- dano

## Colisão bola × chefe. Retorna true se rebateu.
func collide_ball(ball: Dictionary) -> bool:
	if not _solid():
		return false
	var bp: Vector2 = ball.pos
	for tu in turrets:
		if tu.hp <= 0.0:
			continue
		var off: Vector2 = tu.off
		var c := pos + off
		var dd := bp - c
		var rr: float = g.BALL_R + d.tur_r
		if dd.length() < rr:
			var n := dd.normalized() if dd.length() > 0.01 else Vector2.UP
			_bounce(ball, n, c + n * (rr + 1.0))
			_damage_turret(tu, 2.0 if g.timers.fire > 0.0 else 1.0, ball.pos)
			return true
	var radii := Vector2(d.rx, d.ry)
	var bn := _ellipse_normal(bp, pos, radii, g.BALL_R)
	if bn == Vector2.ZERO:
		return false
	_bounce(ball, bn, _ellipse_surface(bp, pos, radii, g.BALL_R))
	_damage_core(2.0 if g.timers.fire > 0.0 else 1.0, ball.pos)
	return true


func _bounce(ball: Dictionary, n: Vector2, to: Vector2) -> void:
	ball.pos = to
	var v: Vector2 = ball.vel
	if v.dot(n) < 0.0:
		ball.vel = v.bounce(n)
	g._fix_angle(ball)


## Tiro de laser da raquete (mult > 1 = plasma). Retorna true se o tiro foi absorvido.
func laser_hit(r: Rect2, mult := 1.0) -> bool:
	if not _solid():
		return false
	var p := r.get_center()
	for tu in turrets:
		if tu.hp > 0.0:
			var off: Vector2 = tu.off
			if p.distance_to(pos + off) < d.tur_r + 6.0:
				_damage_turret(tu, 0.5 * mult, p)
				return true
	if _ellipse_normal(p, pos, Vector2(d.rx, d.ry), 4.0) != Vector2.ZERO:
		_damage_core(0.35 * mult, p)
		return true
	return false


func _damage_turret(tu: Dictionary, amount: float, at: Vector2) -> void:
	tu.hp -= amount
	tu.flash = 1.0
	var off: Vector2 = tu.off
	var c := pos + off
	if tu.hp > 0.0:
		g.score += 20
		g._anim("impact", at, 70.0, 0.25)
		g._spawn_particles(at, Color(1.0, 0.6, 0.2), 6, 180.0)
		g._play("metal")
		return
	g.score += 300
	g._popup(c, g.T("TORRETA +300"), Color("ffb347"))
	g._anim("expl_l", c, 200.0, 0.6)
	g._spawn_particles(c, Color(1.0, 0.5, 0.15), 24, 420.0)
	g.shake = maxf(g.shake, 10.0)
	g._play("boom")
	# recompensa: power-up caindo da torreta
	g.powerups.append({"pos": c, "kind": g._random_powerup(true), "t": 0.0})


func _damage_core(amount: float, at: Vector2) -> void:
	core_hp -= amount
	flash = 1.0
	g.score += 50
	g._anim("expl_s", at, 90.0, 0.35)
	g._spawn_particles(at, d.col, 10, 260.0)
	g.shake = maxf(g.shake, 4.0)
	g._play("hit", 0.8)
	if core_hp <= 0.0:
		_start_dying()
		return
	var new_stage := 0
	if core_hp <= core_max / 3.0:
		new_stage = 2
	elif core_hp <= core_max * 2.0 / 3.0:
		new_stage = 1
	if new_stage > stage:
		stage = new_stage
		_on_stage_up()


func _on_stage_up() -> void:
	_spawn_barrier()
	g.shake = maxf(g.shake, 12.0)
	g._popup(pos + Vector2(0, -40), g.T("FASE %d") % (stage + 1), Color("ff5d5d"))
	g._play("boss_alarm")


func _start_dying() -> void:
	dying = 2.4
	projs.clear()
	g._play("boss_explode")


func _update_dying(delta: float) -> void:
	dying -= delta
	boom_cd -= delta
	pos += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 2.0
	g.shake = maxf(g.shake, 6.0)
	if boom_cd <= 0.0:
		boom_cd = 0.11
		var a := randf() * TAU
		var p := pos + Vector2(cos(a) * d.rx, sin(a) * d.ry) * randf_range(0.2, 1.0)
		g._anim("expl_m" if randf() < 0.6 else "expl_l", p, randf_range(110.0, 190.0), 0.5)
		g._spawn_particles(p, d.col, 8, 300.0)
	if dying > 0.0:
		return
	done = true
	if g.autoplay:
		print("boss %d derrotado em %.1fs" % [tier, t])
	var bonus := 2500 * tier
	g.score += bonus
	g.lives = mini(g.lives + 1, g.MAX_LIVES)
	g._popup(pos, g.T("CHEFE DESTRUÍDO +%d") % bonus, Color("ffd166"))
	g._popup(pos + Vector2(0, 44), g.T("+1 VIDA"), Color("7dffb0"))
	g._anim("expl_l", pos, 460.0, 1.0)
	g._anim(d.p + "_expl", pos, 360.0, 1.1)
	g._spawn_particles(pos, d.col, 60, 700.0)
	g._spawn_particles(pos, Color(1, 0.9, 0.6), 40, 500.0)
	g.shake = 22.0
	for b in g.bricks:
		g._anim("expl_m", b.rect.get_center(), 120.0, 0.5)
	g.bricks.clear()


# ---------------------------------------------------------------- desenho

func _frames(row: String) -> int:
	var n := 0
	while g.tex.has("%s_%s_%d" % [d.p, row, n]):
		n += 1
	return n


func _body_tex() -> Array:
	## [textura, largura de referência (px do sheet) para escala]
	var p: String = d.p
	var ref: float = g.tex[p + "_idle_0"].get_width()
	if stage > 0 or dying > 0.0:
		var dt: Texture2D = g.tex["%s_dmg_%d" % [p, 2 if dying > 0.0 else stage]]
		return [dt, float(g.tex[p + "_dmg_0"].get_width())]
	var n := _frames("idle")
	return [g.tex["%s_idle_%d" % [p, int(t * 10.0) % n]], ref]


func _draw_body(ci: CanvasItem, mod: Color) -> void:
	var bt: Array = _body_tex()
	var tx: Texture2D = bt[0]
	var s: float = d.w / bt[1]
	var sz: Vector2 = tx.get_size() * s
	var ref_h: float = g.tex[d.p + "_idle_0"].get_height() * d.w / g.tex[d.p + "_idle_0"].get_width()
	var top := pos.y - ref_h / 2.0
	if bt[1] != float(g.tex[d.p + "_idle_0"].get_width()):
		top = pos.y - sz.y / 2.0
	var bob := sin(t * 2.0) * 4.0
	ci.draw_texture_rect(tx, Rect2(pos.x - sz.x / 2.0, top + bob, sz.x, sz.y), false, mod)


func _draw_turret(ci: CanvasItem, tu: Dictionary, mod: Color) -> void:
	var n := _frames("turret")
	var k: float = tu.fire_t / 0.4
	var tx: Texture2D = g.tex["%s_turret_%d" % [d.p, clampi(int(k * (n - 1) + 0.5), 0, n - 1)]]
	var sz: Vector2 = tx.get_size() * (d.tur_w / tx.get_width())
	var off: Vector2 = tu.off
	var bob := sin(t * 2.0) * 4.0
	ci.draw_set_transform(pos + off + Vector2(0, bob), 0.0, Vector2(signf(off.x), 1.0))
	ci.draw_texture_rect(tx, Rect2(-sz / 2.0, sz), false, mod)
	ci.draw_set_transform(Vector2.ZERO)


## Camada normal: corpo e torretas.
func draw(ci: CanvasItem) -> void:
	if done:
		return
	var mod := Color.WHITE
	if dying > 0.0:
		var f := 0.6 + 0.4 * sin(t * 40.0)
		mod = Color(1.0, f, f, 1.0)
	for tu in turrets:
		if tu.hp > 0.0:
			_draw_turret(ci, tu, mod)
		else:
			_draw_turret(ci, tu, Color(0.25, 0.2, 0.22, 0.7))
	_draw_body(ci, mod)


## Camada aditiva: brilhos e projéteis.
func draw_fx(ci: CanvasItem) -> void:
	if done:
		return
	var col: Color = d.col
	# brilho do núcleo vulnerável
	if dying <= 0.0:
		var pulse := 0.35 + 0.2 * sin(t * 8.0)
		var gs: float = d.ry * 3.2
		ci.draw_texture_rect(g.glow_tex, Rect2(pos - Vector2.ONE * gs / 2.0, Vector2.ONE * gs), false, Color(col, pulse))
	# lampejo de dano
	if flash > 0.0:
		_draw_body(ci, Color(1, 1, 1, flash * 0.7))
	for tu in turrets:
		if tu.hp > 0.0 and tu.flash > 0.0:
			_draw_turret(ci, tu, Color(1, 1, 1, tu.flash * 0.8))

	# projéteis
	var pt: Texture2D = g.tex[d.proj]
	for p in projs:
		var pp: Vector2 = p.pos
		var gs := PROJ_R * 6.0
		ci.draw_texture_rect(g.glow_tex, Rect2(pp - Vector2.ONE * gs / 2.0, Vector2.ONE * gs), false, Color(col, 0.7))
		ci.draw_set_transform(pp, p.t * 6.0, Vector2.ONE)
		var s := PROJ_R * 3.4
		ci.draw_texture_rect(pt, Rect2(-Vector2.ONE * s / 2.0, Vector2.ONE * s), false)
		ci.draw_set_transform(Vector2.ZERO)


## HUD: barra de vida e alerta de entrada.
func draw_hud(ci: CanvasItem, intro_alert: bool) -> void:
	if done:
		return
	var col: Color = d.col
	var y: float = g.TOP + 10.0
	var x0: float = g.SIDE + 18.0
	var bw: float = g.W - 2.0 * g.SIDE - 36.0
	ci.draw_string_outline(g.font_bold, Vector2(x0, y + 16.0), g.T(d.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.7))
	ci.draw_string(g.font_bold, Vector2(x0, y + 16.0), g.T(d.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col.lightened(0.35))
	# torretas restantes (losangos)
	var tx := x0 + bw - (turrets.size() - 1) * 18.0 - 8.0
	for i in turrets.size():
		var c := Vector2(tx + i * 18.0, y + 10.0)
		var dia := PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)])
		var alive: bool = turrets[i].hp > 0.0
		ci.draw_colored_polygon(dia, Color(1.0, 0.6, 0.2) if alive else Color(1, 1, 1, 0.15))
	var bar := Rect2(x0, y + 24.0, bw, 10.0)
	ci.draw_rect(bar.grow(2.0), Color(0, 0, 0, 0.55))
	var frac := clampf(core_hp / core_max, 0.0, 1.0)
	ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), col)
	ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, 3.0)), Color(1, 1, 1, 0.35))
	for m in [1.0 / 3.0, 2.0 / 3.0]:
		ci.draw_rect(Rect2(bar.position.x + bar.size.x * m - 1.0, bar.position.y - 2.0, 2.0, bar.size.y + 4.0), Color(1, 1, 1, 0.5))
	ci.draw_rect(bar.grow(2.0), Color(col, 0.6), false, 1.5)

	# alerta de entrada / contagem
	if intro_alert and intro >= 1.0 and intro_t < INTRO_TIME + 1.2 and not introduced:
		var k := (intro_t - INTRO_TIME) / 1.2
		ci.draw_string_outline(g.font_bold, Vector2(0, g.H * 0.45 + 20.0), g.T("LUTE!"), HORIZONTAL_ALIGNMENT_CENTER, g.W, 64, 10, Color(0, 0, 0, 0.7 * (1.0 - k)))
		ci.draw_string(g.font_bold, Vector2(0, g.H * 0.45 + 20.0), g.T("LUTE!"), HORIZONTAL_ALIGNMENT_CENTER, g.W, 64, Color(1.0, 0.85, 0.3, 1.0 - k))
	if intro_alert and intro < 1.0 and not quick:
		var a := 0.6 + 0.4 * sin(t * 6.0)
		var yy: float = g.H * 0.45
		ci.draw_rect(Rect2(0, yy - 46.0, g.W, 92.0), Color(0.5, 0.0, 0.05, 0.35 * a))
		ci.draw_rect(Rect2(0, yy - 46.0, g.W, 2.0), Color(1.0, 0.2, 0.2, a))
		ci.draw_rect(Rect2(0, yy + 44.0, g.W, 2.0), Color(1.0, 0.2, 0.2, a))
		ci.draw_string_outline(g.font_bold, Vector2(0, yy - 6.0), g.T("⚠  ALERTA: CHEFE  ⚠"), HORIZONTAL_ALIGNMENT_CENTER, g.W, 30, 6, Color(0, 0, 0, 0.7))
		ci.draw_string(g.font_bold, Vector2(0, yy - 6.0), g.T("⚠  ALERTA: CHEFE  ⚠"), HORIZONTAL_ALIGNMENT_CENTER, g.W, 30, Color(1.0, 0.3, 0.3, a))
		ci.draw_string(g.font_wide, Vector2(0, yy + 30.0), g.T(d.name), HORIZONTAL_ALIGNMENT_CENTER, g.W, 20, Color(1, 0.85, 0.8))
		var left := INTRO_TIME - intro_t
		if left <= 3.0:
			var num := str(ceili(left))
			var fr := left - floorf(left)
			var sz := int(70 + 40 * fr)
			ci.draw_string_outline(g.font_bold, Vector2(0, yy + 150.0), num, HORIZONTAL_ALIGNMENT_CENTER, g.W, sz, 10, Color(0, 0, 0, 0.7))
			ci.draw_string(g.font_bold, Vector2(0, yy + 150.0), num, HORIZONTAL_ALIGNMENT_CENTER, g.W, sz, Color(1.0, 0.35, 0.3, 0.4 + 0.6 * fr))
		else:
			ci.draw_string(g.font, Vector2(0, yy + 110.0), g.T("PREPARE-SE"), HORIZONTAL_ALIGNMENT_CENTER, g.W, 18, Color(1, 0.7, 0.7, a))
