extends RefCounted
## Chefe das fases múltiplas de 3.
## Um núcleo que se move, ergue escudos, cria barreiras e ataca a raquete.
## O núcleo é blindado enquanto houver torretas: destrua as torretas para expô-lo.
## A cada terço de vida perdido ele repara as torretas e fica mais agressivo.

const DEFS := [
	{"name": "NÚCLEO ORBITAL", "p": "b0", "w": 230.0, "rx": 96.0, "ry": 90.0,
		"tur": Vector2(148, 16), "tur_w": 116.0, "tur_r": 34.0,
		"proj": "b0_proj_0", "hex": "b0_shit_0", "col": Color(1.0, 0.4, 0.15), "shield_col": Color(0.3, 0.6, 1.0)},
	{"name": "NAVE-MÃE XEL'THAR", "p": "b1", "w": 300.0, "rx": 128.0, "ry": 68.0,
		"tur": Vector2(166, 34), "tur_w": 92.0, "tur_r": 32.0,
		"proj": "b1_proj_0", "hex": "b1_aux_1", "col": Color(1.0, 0.3, 0.75), "shield_col": Color(0.6, 0.35, 1.0)},
	{"name": "CRUZADOR XEL'THAR", "p": "b2", "w": 340.0, "rx": 152.0, "ry": 54.0,
		"tur": Vector2(184, 22), "tur_w": 90.0, "tur_r": 30.0,
		"proj": "b2_proj_2", "hex": "b1_aux_1", "col": Color(1.0, 0.25, 0.85), "shield_col": Color(0.65, 0.3, 1.0)},
]

const PROJ_R := 13.0
const BEAM_HALF := 24.0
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
var armor_msg_cd := 0.0

var move_cd := 2.0
var shot_cd := 2.5
var next_turret := 0
var beam_cd := 7.0
var diff := 0                # dificuldade: 0 no primeiro chefe, cresce a cada luta
var charge_time := 1.2       # tempo de carga do raio (aviso para o jogador)
var beam_phase := ""         # "" | aim | charge | fire
var beam_t := 0.0
var beam_x := 0.0
var beam_hit := false
var shield_cd := 6.0
var shield_t := 0.0
var shield_in := 0.0
var shield_flash := 0.0
var brick_cd := 12.0
var warp_phase := ""         # "" | out | in
var warp_t := 0.0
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
	charge_time = maxf(1.2, 1.9 - 0.25 * diff)
	beam_cd = maxf(7.0, 12.0 - 1.5 * diff)
	shield_cd = 8.0 - minf(diff, 2)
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


func _shield_radii() -> Vector2:
	return Vector2(_half_extent() + 14.0, d.ry + 44.0)


func _alive_turrets() -> Array:
	return turrets.filter(func(tu): return tu.hp > 0.0)


func armored() -> bool:
	return not _alive_turrets().is_empty()


func _visible() -> float:
	if warp_phase == "out":
		return 1.0 - warp_t / 0.35
	if warp_phase == "in":
		return warp_t / 0.35
	return 1.0


func _solid() -> bool:
	return not done and dying <= 0.0 and intro >= 1.0 and _visible() > 0.5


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
	shield_flash = maxf(0.0, shield_flash - delta * 4.0)
	shield_in = minf(1.0, shield_in + delta * 4.0)
	armor_msg_cd -= delta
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
	if beam_phase == "aim":
		follow = 6.0
	pos = pos.lerp(target, 1.0 - exp(-follow * delta))


## 10 s de tensão: desce, ergue o escudo, varre a tela disparando, carrega e ruge.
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
	shield_t = maxf(0.0, shield_t - delta)
	var home := Vector2(g.W / 2.0, _home_y())
	var he := _half_extent()
	if intro_t < 2.2:
		var k := 1.0 - pow(1.0 - intro_t / 2.2, 3.0)
		pos = Vector2(g.W / 2.0, lerpf(g.TOP - 240.0, home.y, k))
		target = pos
		return
	if cine_step == 0:
		cine_step = 1
		shield_t = 1.4
		shield_in = 0.0
		g.shake = maxf(g.shake, 6.0)
		g._play("boss_shield")
	elif cine_step == 1 and intro_t >= 3.4:
		cine_step = 2
		target = Vector2(g.SIDE + he, home.y + 30.0)
	elif cine_step == 2 and intro_t >= 4.6:
		cine_step = 3
		target = Vector2(g.W - g.SIDE - he, home.y + 50.0)
	elif cine_step == 3 and intro_t >= 5.8:
		cine_step = 4
		target = home
	elif cine_step == 4 and intro_t >= 6.6:
		cine_step = 5
		beam_phase = "charge"
		beam_t = 0.0
		g._play("boss_charge")
	elif cine_step == 5 and intro_t >= 8.6:
		cine_step = 6
		beam_phase = ""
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
	if beam_phase == "charge":
		beam_t = minf(charge_time, beam_t + delta * charge_time / 2.0)
		beam_x = pos.x
		g.shake = maxf(g.shake, 1.0 + 6.0 * beam_t / charge_time)
	pos = pos.lerp(target, 1.0 - exp(-3.0 * delta))
	if intro >= 1.0:
		beam_phase = ""
		shield_t = 0.0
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

	_update_warp(delta)
	if warp_phase == "":
		_update_move(delta)
	_update_beam(delta, aggr)
	if shield_t > 0.0:
		shield_t -= delta
	elif beam_phase == "":
		shield_cd -= delta
		if shield_cd <= 0.0:
			_raise_shield(2.4 + stage * 0.6)
	if beam_phase == "" and warp_phase == "":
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
	if beam_phase != "" and beam_phase != "aim":
		target = pos
		return
	if beam_phase == "aim":
		var he := _half_extent()
		target.x = clampf(g._aim_x(), g.SIDE + he, g.W - g.SIDE - he)
		return
	move_cd -= delta
	if move_cd > 0.0:
		return
	move_cd = randf_range(2.2, 3.6) - stage * 0.5
	var he := _half_extent()
	var yr := _y_range()
	var nt := Vector2(randf_range(g.SIDE + he, g.W - g.SIDE - he), randf_range(yr.x, yr.y))
	if stage >= 2 and diff >= 1 and randf() < 0.35:
		# crítico: teleporta
		warp_phase = "out"
		warp_t = 0.0
		target = nt
		g._anim("warp", pos, 260.0, 0.5)
		g._play("warp", 0.8)
	else:
		target = nt


func _update_warp(delta: float) -> void:
	if warp_phase == "":
		return
	warp_t += delta
	if warp_t < 0.35:
		return
	if warp_phase == "out":
		pos = target
		warp_phase = "in"
		warp_t = 0.0
		g._anim("warp", pos, 260.0, 0.5)
	else:
		warp_phase = ""


func _update_beam(delta: float, aggr: float) -> void:
	match beam_phase:
		"":
			if warp_phase != "" or shield_t > 0.0:
				return
			if diff == 0:
				return  # primeiro chefe não usa o raio
			beam_cd -= delta * aggr
			if beam_cd <= 0.0:
				beam_phase = "aim"
				beam_t = 0.0
		"aim":
			beam_t += delta
			if beam_t >= 0.8:
				beam_phase = "charge"
				beam_t = 0.0
				beam_x = pos.x
				target = pos
				g._play("boss_charge")
		"charge":
			beam_t += delta
			beam_x = pos.x
			if beam_t >= charge_time:
				beam_phase = "fire"
				beam_t = 0.0
				beam_hit = false
				g.shake = maxf(g.shake, 9.0)
				g._play("boss_beam")
		"fire":
			beam_t += delta
			beam_x = pos.x
			g.shake = maxf(g.shake, 3.0)
			if not beam_hit:
				var hit: Array = g._paddles_in_x(beam_x - BEAM_HALF, beam_x + BEAM_HALF)
				if not hit.is_empty():
					beam_hit = true
					g._anim("expl_l", Vector2(beam_x, g.PADDLE_Y), 240.0, 0.6)
					for who in hit:
						if g._player_hit(who):  # perde um poder antes de perder a bola
							return
			if beam_t >= 0.9:
				beam_phase = ""
				beam_cd = maxf(6.5, randf_range(9.5, 12.0) - diff)


func _raise_shield(dur: float) -> void:
	shield_t = dur
	shield_in = 0.0
	shield_cd = randf_range(8.0, 10.0) + maxf(0.0, 2.0 - diff) - stage
	g._play("boss_shield")


func _shoot() -> void:
	var alive := _alive_turrets()
	var aim := Vector2(g._aim_x() + randf_range(-50.0, 50.0), g.PADDLE_Y)
	var spd := 180.0 if diff == 0 else 210.0 + 30.0 * minf(diff, 5) + 35.0 * stage
	if alive.is_empty():
		# núcleo exposto: disparo direto do centro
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
	# "cria escudos": uma fileira de blocos de pedra abaixo do chefe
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
	beam_phase = ""
	beam_cd = maxf(beam_cd, 5.0)
	shot_cd = 2.5
	shield_t = 0.0


# ---------------------------------------------------------------- dano

## Colisão bola × chefe. Retorna true se rebateu.
func collide_ball(ball: Dictionary) -> bool:
	if not _solid():
		return false
	var bp: Vector2 = ball.pos
	if shield_t > 0.0:
		var sr := _shield_radii() * (0.6 + 0.4 * shield_in)
		var sn := _ellipse_normal(bp, pos, sr, g.BALL_R)
		if sn != Vector2.ZERO:
			_bounce(ball, sn, _ellipse_surface(bp, pos, sr, g.BALL_R))
			shield_flash = 1.0
			g._anim("impact", ball.pos, 60.0, 0.2)
			g._play("shield", 1.4)
			return true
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
	if shield_t > 0.0 and _ellipse_normal(p, pos, _shield_radii(), 4.0) != Vector2.ZERO:
		shield_flash = 0.6
		return true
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
	if not armored():
		g._popup(pos + Vector2(0, -20), g.T("NÚCLEO EXPOSTO!"), d.col.lightened(0.3))
		flash = 1.0


func _damage_core(amount: float, at: Vector2) -> void:
	if armored():
		g._anim("impact", at, 55.0, 0.2)
		g._play("metal", 1.2)
		if armor_msg_cd <= 0.0:
			armor_msg_cd = 2.5
			g._popup(pos + Vector2(0, -30), g.T("BLINDADO! DESTRUA AS TORRETAS"), Color(0.6, 0.85, 1.0))
		return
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
	# se defende: repara as torretas, ergue o escudo e cria barreiras
	# (o primeiro chefe nunca repara as torretas)
	var repair := diff > 0
	if repair:
		_build_turrets()
	for tu in turrets:
		if not repair:
			break
		var off: Vector2 = tu.off
		g._anim("warp", pos + off, 140.0, 0.5)
	_raise_shield(2.5)
	_spawn_barrier()
	beam_cd = minf(beam_cd, 3.0)
	g.shake = maxf(g.shake, 12.0)
	g._popup(pos + Vector2(0, -40), (g.T("FASE %d — TORRETAS REPARADAS") if repair else g.T("FASE %d — ESCUDO ATIVADO")) % (stage + 1), Color("ff5d5d"))
	g._play("boss_alarm")


func _start_dying() -> void:
	dying = 2.4
	projs.clear()
	beam_phase = ""
	shield_t = 0.0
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
	if beam_phase == "charge":
		var n := _frames("charge")
		return [g.tex["%s_charge_%d" % [p, clampi(int(beam_t / charge_time * n), 0, n - 1)]], ref]
	if beam_phase == "fire":
		var n := _frames("attack")
		var i := clampi(int(beam_t / 0.25 * n), 0, n - 1)
		return [g.tex["%s_attack_%d" % [p, i]], ref]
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
	# ancorado no topo: quadros de ataque crescem para baixo (o raio)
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


## Camada normal: corpo, torretas e aviso do raio.
func draw(ci: CanvasItem) -> void:
	if done:
		return
	var a := _visible()
	var mod := Color(1, 1, 1, a)
	if dying > 0.0:
		var f := 0.6 + 0.4 * sin(t * 40.0)
		mod = Color(1.0, f, f, a)
	for tu in turrets:
		if tu.hp > 0.0:
			_draw_turret(ci, tu, mod)
		else:
			_draw_turret(ci, tu, Color(0.25, 0.2, 0.22, 0.7 * a))
	_draw_body(ci, mod)


## Camada aditiva: brilhos, escudo, raio e projéteis.
func draw_fx(ci: CanvasItem) -> void:
	if done:
		return
	var a := _visible()
	var col: Color = d.col
	# núcleo exposto pulsando
	if not armored() and dying <= 0.0:
		var pulse := 0.45 + 0.25 * sin(t * 8.0)
		var gs: float = d.ry * 3.2
		ci.draw_texture_rect(g.glow_tex, Rect2(pos - Vector2.ONE * gs / 2.0, Vector2.ONE * gs), false, Color(col, pulse * a))
	# lampejo de dano
	if flash > 0.0:
		_draw_body(ci, Color(1, 1, 1, flash * 0.7 * a))
	for tu in turrets:
		if tu.hp > 0.0 and tu.flash > 0.0:
			_draw_turret(ci, tu, Color(1, 1, 1, tu.flash * 0.8 * a))

	# escudo hexagonal
	if shield_t > 0.0:
		var sr := _shield_radii() * (0.6 + 0.4 * shield_in)
		var fade := minf(1.0, shield_t * 2.0)
		var sc: Color = d.shield_col
		var al := (0.35 + 0.1 * sin(t * 6.0) + shield_flash * 0.5) * fade * a
		ci.draw_texture_rect(g.glow_tex, Rect2(pos - sr * 1.25, sr * 2.5), false, Color(sc, al * 0.6))
		ci.draw_texture_rect(g.tex[d.hex], Rect2(pos - sr, sr * 2.0), false, Color(1, 1, 1, al * 1.3))
		var pts := PackedVector2Array()
		for i in 49:
			var ang := TAU * i / 48.0
			pts.append(pos + Vector2(cos(ang) * sr.x, sin(ang) * sr.y))
		ci.draw_polyline(pts, Color(sc, al * 0.5), 9.0, true)
		ci.draw_polyline(pts, Color(sc.lightened(0.5), al * 1.4), 2.5, true)

	# raio: mira, carga e disparo
	var y0: float = pos.y + d.ry * 0.5
	if beam_phase == "aim" or beam_phase == "charge":
		var k := beam_t / charge_time if beam_phase == "charge" else 0.0
		var flick := 0.5 + 0.5 * sin(t * 40.0)
		ci.draw_rect(Rect2(pos.x - 1.5, y0, 3.0, g.H - y0), Color(col, (0.12 + 0.3 * k) * flick))
		var gs := 40.0 + 110.0 * k
		ci.draw_texture_rect(g.glow_tex, Rect2(Vector2(pos.x, y0) - Vector2.ONE * gs / 2.0, Vector2.ONE * gs), false, Color(col, 0.4 + 0.5 * k))
		if beam_phase == "charge":
			ci.draw_rect(Rect2(pos.x - BEAM_HALF, y0, BEAM_HALF * 2.0, g.H - y0), Color(col, 0.05 + 0.08 * k))
	elif beam_phase == "fire":
		var w := BEAM_HALF * (1.0 + 0.15 * sin(t * 50.0)) * minf(1.0, beam_t * 8.0) * minf(1.0, (0.9 - beam_t) * 6.0)
		var h: float = g.H - y0
		ci.draw_texture_rect(g.glow_tex, Rect2(beam_x - w * 3.0, y0, w * 6.0, h), false, Color(col, 0.45))
		ci.draw_rect(Rect2(beam_x - w, y0, w * 2.0, h), Color(col, 0.75))
		ci.draw_rect(Rect2(beam_x - w * 0.4, y0, w * 0.8, h), Color(1, 0.95, 0.9, 0.9))
		var bt: Texture2D = g.tex["b1_aux_3"]
		var bs := Vector2(w * 6.0, w * 8.0)
		ci.draw_texture_rect(bt, Rect2(Vector2(beam_x, g.PADDLE_Y + 20.0) - Vector2(bs.x / 2.0, bs.y), bs), false, Color(col.lightened(0.3), 0.9))
		var gs := 140.0
		ci.draw_texture_rect(g.glow_tex, Rect2(Vector2(beam_x, y0) - Vector2.ONE * gs / 2.0, Vector2.ONE * gs), false, Color(1, 0.9, 0.8, 0.8))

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


## HUD: barra de vida, aviso do raio e alerta de entrada.
func draw_hud(ci: CanvasItem, intro_alert: bool) -> void:
	if done:
		return
	var col: Color = d.col
	var y: float = g.TOP + 10.0
	var x0: float = g.SIDE + 18.0
	var bw: float = g.W - 2.0 * g.SIDE - 36.0
	var locked := armored()
	ci.draw_string_outline(g.font_bold, Vector2(x0, y + 16.0), g.T(d.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.7))
	ci.draw_string(g.font_bold, Vector2(x0, y + 16.0), g.T(d.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col.lightened(0.35))
	var status: String = g.T("BLINDADO") if locked else g.T("VULNERÁVEL")
	var st_col := Color(0.6, 0.85, 1.0) if locked else Color(1.0, 0.85, 0.3, 0.7 + 0.3 * sin(t * 8.0))
	ci.draw_string(g.font, Vector2(x0, y + 16.0), status, HORIZONTAL_ALIGNMENT_RIGHT, bw, 13, st_col)
	# torretas restantes (losangos)
	var tx := x0 + bw - 130.0
	for i in turrets.size():
		var c := Vector2(tx + i * 18.0, y + 10.0)
		var dia := PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)])
		var alive: bool = turrets[i].hp > 0.0
		ci.draw_colored_polygon(dia, Color(1.0, 0.6, 0.2) if alive else Color(1, 1, 1, 0.15))
	var bar := Rect2(x0, y + 24.0, bw, 10.0)
	ci.draw_rect(bar.grow(2.0), Color(0, 0, 0, 0.55))
	var frac := clampf(core_hp / core_max, 0.0, 1.0)
	var fill := Color(0.45, 0.6, 0.8) if locked else col
	ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), fill)
	ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, 3.0)), Color(1, 1, 1, 0.35))
	for m in [1.0 / 3.0, 2.0 / 3.0]:
		ci.draw_rect(Rect2(bar.position.x + bar.size.x * m - 1.0, bar.position.y - 2.0, 2.0, bar.size.y + 4.0), Color(1, 1, 1, 0.5))
	ci.draw_rect(bar.grow(2.0), Color(col, 0.6), false, 1.5)

	# aviso do raio sobre a raquete
	if beam_phase == "aim" or beam_phase == "charge":
		var blink := 0.5 + 0.5 * sin(t * 18.0)
		var wt: Texture2D = g.tex["b1_aux_5"]
		var wx: float = beam_x if beam_phase == "charge" else pos.x
		ci.draw_texture_rect(wt, Rect2(Vector2(wx - 30.0, g.PADDLE_Y - 130.0), Vector2(60, 57)), false, Color(1, 1, 1, 0.5 + 0.5 * blink))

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
