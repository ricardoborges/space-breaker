extends RefCounted
## Naves inimigas: entram voando pelo topo, patrulham abaixo dos blocos e atiram na raquete.
## Regra de ouro: só existe UM tiro inimigo na tela por vez (dá para desviar sempre).

# w = largura desenhada; hp = acertos da bola; cd = intervalo entre tiros da nave;
# aim = mira na raquete (senão atira reto para baixo); move = padrão de voo
const TYPES := {
	"skirmisher": {"tex": "ship_skirmisher", "w": 70.0, "hp": 1.0, "spd": 150.0, "shot": "shot_orange", "cd": 3.2, "aim": false, "pts": 150, "boom": "boom_orange", "move": "sway"},
	"interceptor": {"tex": "ship_interceptor", "w": 72.0, "hp": 1.0, "spd": 175.0, "shot": "shot_purple", "cd": 2.8, "aim": false, "pts": 150, "boom": "boom_purple", "move": "sway"},
	"drone": {"tex": "ship_drone", "w": 56.0, "hp": 1.0, "spd": 120.0, "shot": "shot_orb", "cd": 3.4, "aim": true, "pts": 120, "boom": "boom_orange", "move": "orbit"},
	"hunter": {"tex": "ship_hunter", "w": 72.0, "hp": 2.0, "spd": 210.0, "shot": "shot_orange", "cd": 2.6, "aim": true, "pts": 250, "boom": "boom_red", "move": "track"},
	"tank": {"tex": "ship_tank", "w": 84.0, "hp": 3.0, "spd": 80.0, "shot": "shot_blue", "cd": 3.2, "aim": false, "pts": 300, "boom": "boom_orange", "move": "sway"},
	"sentinel": {"tex": "ship_sentinel", "w": 70.0, "hp": 2.0, "spd": 110.0, "shot": "shot_blue", "cd": 3.0, "aim": true, "pts": 300, "boom": "boom_blue", "move": "orbit", "shield": true},
	"bomber": {"tex": "ship_bomber", "w": 84.0, "hp": 2.0, "spd": 100.0, "shot": "mine", "cd": 3.6, "aim": false, "pts": 300, "boom": "boom_orange", "move": "sway"},
	"corvette": {"tex": "ship_corvette", "w": 90.0, "hp": 4.0, "spd": 130.0, "shot": "shot_blue", "cd": 2.4, "aim": true, "pts": 500, "boom": "boom_red", "move": "strafe"},
}
# tipo liberado a partir do nível (índice 0 = nível 1)
const UNLOCK := [["skirmisher", 0], ["interceptor", 1], ["drone", 2], ["hunter", 4],
	["tank", 7], ["sentinel", 10], ["bomber", 13], ["corvette", 17]]
const MINE_SPEED := 170.0
const SHOT_R := 9.0
const MINE_R := 16.0

var g                      # nó principal do jogo
var level := -1
var quota := 0             # naves desta fase
var spawned := 0
var ships: Array = []      # {kind, pos, target, anchor, hp, t, flash, fire_t, shield_t, phase, dead}
var shot := {}             # o único tiro inimigo: {pos, vel, tex, mine, t}
var spawn_cd := 0.0
var global_cd := 0.0


func _init(game) -> void:
	g = game


## Naves por fase: 1, 2, 3 nas primeiras e depois cresce devagar até 8.
static func quota_for(lv: int) -> int:
	if lv < 3:
		return lv + 1
	return mini(3 + (lv - 2) / 4, 8)


## Quantas podem estar na tela ao mesmo tempo.
static func concurrent_for(lv: int) -> int:
	return mini(quota_for(lv), 1 if lv == 0 else (2 if lv < 9 else 3))


## lv < 0 = sem naves (chefe).
func reset(lv: int) -> void:
	level = lv
	ships.clear()
	shot = {}
	spawned = 0
	quota = quota_for(lv) if lv >= 0 else 0
	if g.mp:
		quota *= 2  # multijogador: o dobro de naves (e uma a mais na tela)
	spawn_cd = 4.0
	global_cd = 2.5


func on_life_lost() -> void:
	shot = {}
	global_cd = 2.5
	for s in ships:
		s.fire_t = maxf(s.fire_t, 1.5)


## Fim da fase: todas explodem (sem pontos).
func clear_all() -> void:
	for s in ships:
		_explode(s)
	ships.clear()
	shot = {}
	quota = 0


func remaining() -> int:
	return quota - spawned + ships.size()


# ---------------------------------------------------------------- zona de voo

func _zone() -> Rect2:
	var lowest: float = g.BRICK_TOP
	for b in g.bricks:
		lowest = maxf(lowest, b.rect.end.y)
	var y_max: float = g.PADDLE_Y - 380.0
	var y_min := clampf(lowest + 60.0, g.TOP + 120.0, y_max - 40.0)
	return Rect2(g.SIDE + 60.0, y_min, g.W - 2.0 * g.SIDE - 120.0, y_max - y_min)


func _random_point() -> Vector2:
	var z := _zone()
	return Vector2(randf_range(z.position.x, z.end.x), randf_range(z.position.y, z.end.y))


# ---------------------------------------------------------------- atualização

func update(delta: float) -> void:
	if quota <= 0:
		return
	spawn_cd -= delta
	global_cd -= delta
	var conc := mini(concurrent_for(level) + (1 if g.mp else 0), quota)
	if spawned < quota and ships.size() < conc and spawn_cd <= 0.0:
		_spawn()
		spawn_cd = randf_range(5.0, 8.0) - minf(level * 0.08, 2.0)
	for s in ships:
		_move(s, delta)
	_try_fire()
	_update_shot(delta)
	ships = ships.filter(func(s): return not s.has("dead"))


func _pick_kind() -> String:
	var pool: Array = []
	for u in UNLOCK:
		if level >= u[1]:
			pool.append(u[0])
	# a nave mais nova aparece com mais frequência na fase em que estreia
	if pool.size() > 1 and level == UNLOCK[pool.size() - 1][1] and randf() < 0.5:
		return pool[-1]
	return pool[randi() % pool.size()]


func _spawn() -> void:
	var kind := _pick_kind()
	var info: Dictionary = TYPES[kind]
	var target := _random_point()
	var start := Vector2(clampf(target.x + randf_range(-120.0, 120.0), 80.0, g.W - 80.0), g.TOP - 70.0)
	ships.append({"kind": kind, "pos": start, "target": target, "anchor": target, "hp": info.hp,
		"t": 0.0, "flash": 0.0, "fire_t": randf_range(1.2, 2.2), "shield_t": 0.0,
		"phase": randf() * TAU, "entering": true})
	spawned += 1
	g._play("warp", 1.3)


func _move(s: Dictionary, delta: float) -> void:
	var info: Dictionary = TYPES[s.kind]
	s.t += delta
	s.flash = maxf(0.0, s.flash - delta * 5.0)
	s.fire_t -= delta
	if info.get("shield", false):
		s.shield_t = fmod(s.t, 5.5)  # escudo ativo nos últimos 1,6 s de cada ciclo
	var spd: float = info.spd
	if s.entering:
		# entrada: mergulha até o ponto de patrulha
		s.pos = s.pos.move_toward(s.target, maxf(spd, 160.0) * 1.8 * delta)
		if s.pos.distance_to(s.target) < 4.0:
			s.entering = false
		return
	var z := _zone()
	match info.move:
		"sway":
			if s.pos.distance_to(s.target) < 6.0:
				s.target = _random_point()
			s.pos = s.pos.move_toward(s.target, spd * delta)
			s.pos.x += sin(s.t * 3.0 + s.phase) * 30.0 * delta
		"track":
			s.target = Vector2(clampf(g._aim_x() + sin(s.t * 1.3 + s.phase) * 90.0, z.position.x, z.end.x), z.position.y + z.size.y * 0.4)
			s.pos = s.pos.move_toward(s.target, spd * delta)
		"orbit":
			if s.anchor.distance_to(s.target) < 6.0:
				s.target = _random_point()
			s.anchor = s.anchor.move_toward(s.target, spd * 0.5 * delta)
			var a: float = s.t * 2.2 + s.phase
			s.pos = s.anchor + Vector2(cos(a) * 70.0, sin(a) * 28.0)
		"strafe":
			if s.pos.distance_to(s.target) < 6.0:
				var left: bool = s.pos.x > g.W / 2.0
				s.target = Vector2(z.position.x + 20.0 if left else z.end.x - 20.0, randf_range(z.position.y, z.end.y))
			s.pos = s.pos.move_toward(s.target, spd * delta)
	s.pos.x = clampf(s.pos.x, g.SIDE + 40.0, g.W - g.SIDE - 40.0)


func _shielded(s: Dictionary) -> bool:
	return TYPES[s.kind].get("shield", false) and s.shield_t > 3.9 and not s.entering


func _try_fire() -> void:
	if not shot.is_empty() or global_cd > 0.0 or g.state != g.State.PLAYING:
		return
	var ready: Array = ships.filter(func(s): return not s.entering and s.fire_t <= 0.0)
	if ready.is_empty():
		return
	var s: Dictionary = ready[randi() % ready.size()]
	var info: Dictionary = TYPES[s.kind]
	s.fire_t = info.cd * randf_range(1.0, 1.35)
	var w: float = info.w
	var o: Vector2 = s.pos + Vector2(0, w * 0.35)
	var mine: bool = info.shot == "mine"
	var dir := Vector2.DOWN
	if info.aim:
		dir = (Vector2(g._aim_x(), g.PADDLE_Y) - o).normalized()
		# limita a mira a ~35° da vertical: sempre dá para desviar
		var ang := clampf(dir.angle() - PI / 2.0, -0.6, 0.6)
		dir = Vector2.DOWN.rotated(ang)
	var spd := MINE_SPEED if mine else minf(290.0 + 5.0 * level, 430.0)
	shot = {"pos": o, "vel": dir * spd, "tex": info.shot, "mine": mine, "t": 0.0}
	g._flash("muzzle", o, 46.0, 0.12, false)
	g._play("boss_shot", 1.2)


func _update_shot(delta: float) -> void:
	if shot.is_empty():
		return
	shot.pos += shot.vel * delta
	shot.t += delta
	var pp: Vector2 = shot.pos
	var r := MINE_R if shot.mine else SHOT_R
	var who: int = g._paddle_at(pp, r * 0.8)
	if who >= 0:
		g._anim("expl_m", pp, 150.0, 0.5)
		shot = {}
		g._player_hit(who)  # perde um poder antes de perder a bola
		return
	for ball in g.balls:
		if ball.pos.distance_to(pp) < g.BALL_R + r:
			g.score += 25
			g._anim("impact", pp, 70.0, 0.25)
			g._play("hit", 0.7)
			_end_shot()
			return
	if pp.y > g.H + 30.0 or pp.x < -30.0 or pp.x > g.W + 30.0:
		_end_shot()


func _end_shot() -> void:
	shot = {}
	global_cd = randf_range(0.6, 1.2)


# ---------------------------------------------------------------- dano

func _radius(s: Dictionary) -> float:
	return TYPES[s.kind].w * 0.4


## Colisão bola × nave. Retorna true se rebateu.
func collide_ball(ball: Dictionary) -> bool:
	for s in ships:
		if s.has("dead") or s.pos.y < g.TOP:
			continue
		var d: Vector2 = ball.pos - s.pos
		var rr: float = g.BALL_R + _radius(s) + (10.0 if _shielded(s) else 0.0)
		if d.length() < rr:
			var n := d.normalized() if d.length() > 0.01 else Vector2.DOWN
			ball.pos = s.pos + n * (rr + 1.0)
			if ball.vel.dot(n) < 0.0:
				ball.vel = ball.vel.bounce(n)
			g._fix_angle(ball)
			if _shielded(s):
				g._anim("impact", ball.pos, 60.0, 0.2)
				g._play("shield", 1.4)
			else:
				_damage(s, 2.0 if g.timers.fire > 0.0 else 1.0)
			return true
	return false


## Tiro de laser da raquete (mult > 1 = plasma). Retorna true se acertou algo.
func laser_hit(r: Rect2, mult := 1.0) -> bool:
	if not shot.is_empty() and shot.mine and r.grow(MINE_R).has_point(shot.pos):
		g._anim("impact", shot.pos, 70.0, 0.25)
		_end_shot()
		return true
	for s in ships:
		if s.has("dead") or s.pos.y < g.TOP:
			continue
		if r.grow(_radius(s)).has_point(s.pos):
			if _shielded(s):
				g._anim("impact", r.get_center(), 50.0, 0.15)
			else:
				_damage(s, 0.5 * mult)
			return true
	return false


func _damage(s: Dictionary, amount: float) -> void:
	s.hp -= amount
	s.flash = 1.0
	if s.hp > 0.0:
		g.score += 20
		g._spawn_particles(s.pos, Color(1.0, 0.6, 0.2), 6, 180.0)
		g._play("metal")
		return
	s.dead = true
	var info: Dictionary = TYPES[s.kind]
	g.score += info.pts
	g._popup(s.pos, "+%d" % info.pts, Color("ffb347"))
	_explode(s)
	if randf() < 0.3:
		g.powerups.append({"pos": s.pos, "kind": g._random_powerup(false), "t": 0.0})


func _explode(s: Dictionary) -> void:
	var info: Dictionary = TYPES[s.kind]
	g._flash(info.boom, s.pos, info.w * 1.6, 0.45)
	g._anim("expl_m", s.pos, info.w * 1.8, 0.5)
	g._spawn_particles(s.pos, Color(1.0, 0.55, 0.2), 16, 320.0)
	g.shake = maxf(g.shake, 6.0)
	g._play("boom", 1.2)


# ---------------------------------------------------------------- desenho

func _size(s: Dictionary) -> Vector2:
	var t: Texture2D = g.tex[TYPES[s.kind].tex]
	var w: float = TYPES[s.kind].w
	return Vector2(w, w * t.get_height() / t.get_width())


func draw(ci: CanvasItem) -> void:
	for s in ships:
		var t: Texture2D = g.tex[TYPES[s.kind].tex]
		var sz := _size(s)
		var bank := clampf((s.target.x - s.pos.x) / 400.0, -0.25, 0.25)
		# o sprite aponta para cima: gira 180° para mergulhar em direção ao jogador
		ci.draw_set_transform(s.pos, PI + bank, Vector2.ONE)
		var mod := Color(1, 1, 1, clampf((s.pos.y - g.TOP + 70.0) / 70.0, 0.0, 1.0))
		ci.draw_texture_rect(t, Rect2(-sz / 2.0, sz), false, mod)
		ci.draw_set_transform(Vector2.ZERO)
	if not shot.is_empty():
		var st: Texture2D = g.tex[shot.tex]
		if shot.mine:
			ci.draw_set_transform(shot.pos, shot.t * 3.0, Vector2.ONE)
			ci.draw_texture_rect(st, Rect2(-Vector2.ONE * MINE_R * 1.4, Vector2.ONE * MINE_R * 2.8), false)
		elif shot.tex == "shot_orb":
			ci.draw_set_transform(shot.pos, 0.0, Vector2.ONE)
			ci.draw_texture_rect(st, Rect2(-Vector2.ONE * 15.0, Vector2.ONE * 30.0), false)
		else:
			# os projéteis do sheet apontam para a direita
			ci.draw_set_transform(shot.pos, shot.vel.angle(), Vector2.ONE)
			var L := 46.0
			var h := L * st.get_height() / st.get_width()
			ci.draw_texture_rect(st, Rect2(Vector2(-L * 0.75, -h / 2.0), Vector2(L, h)), false)
		ci.draw_set_transform(Vector2.ZERO)


func draw_fx(ci: CanvasItem) -> void:
	for s in ships:
		var info: Dictionary = TYPES[s.kind]
		var w: float = info.w
		var a := clampf((s.pos.y - g.TOP + 70.0) / 70.0, 0.0, 1.0)
		# chama dos motores (acima da nave, que está de cabeça para baixo)
		var flick := 0.55 + 0.25 * sin(s.t * 30.0 + s.phase)
		ci.draw_texture_rect(g.glow_tex, Rect2(s.pos + Vector2(-w * 0.3, -w * 0.75), Vector2(w * 0.6, w * 0.6)), false, Color(1.0, 0.55, 0.15, flick * a))
		if s.flash > 0.0:
			var t: Texture2D = g.tex[info.tex]
			var sz := _size(s)
			ci.draw_set_transform(s.pos, PI, Vector2.ONE)
			ci.draw_texture_rect(t, Rect2(-sz / 2.0, sz), false, Color(1, 1, 1, s.flash * 0.9))
			ci.draw_set_transform(Vector2.ZERO)
		if _shielded(s):
			var r := _radius(s) + 12.0
			var p := 0.6 + 0.3 * sin(s.t * 12.0)
			ci.draw_texture_rect(g.glow_tex, Rect2(s.pos - Vector2.ONE * r * 1.6, Vector2.ONE * r * 3.2), false, Color(0.3, 0.6, 1.0, 0.35 * p))
			ci.draw_arc(s.pos, r, 0.0, TAU, 40, Color(0.5, 0.85, 1.0, p), 3.0, true)
	if not shot.is_empty():
		var c := Color(1.0, 0.35, 0.2) if shot.mine else Color(1.0, 0.5, 0.3)
		match shot.tex:
			"shot_blue": c = Color(0.3, 0.7, 1.0)
			"shot_purple", "shot_orb": c = Color(0.9, 0.3, 1.0)
		ci.draw_texture_rect(g.glow_tex, Rect2(shot.pos - Vector2.ONE * 34.0, Vector2.ONE * 68.0), false, Color(c, 0.7))
