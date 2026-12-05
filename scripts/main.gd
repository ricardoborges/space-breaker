extends Node2D
## Neon Breaker — jogo de quebrar blocos com tema futurista.
## Toda a lógica e o desenho ficam aqui; camadas filhas (fundo, efeitos aditivos, HUD)
## são desenhadas por callbacks deste script.

const W := 720.0
const BASE_H := 1280.0       # altura de referência (9:16); em telas mais altas cresce
var H := BASE_H
const SIDE := 14.0
var TOP := 128.0             # parede superior (abaixo do HUD) — ajustada ao notch
const COLS := 8
const BRICK_GAP := 6.0
const BRICK_H := 31.0
var BRICK_TOP := 200.0
var PADDLE_Y := 1100.0       # ancorada no rodapé
const PADDLE_H := 22.0
const PADDLE_DRAW_H := 30.0
const PADDLE_W_BASE := 140.0
const PADDLE_STEP := 70.0          # crescimento por power-up de expansão (+50% do tamanho inicial)
const PADDLE_SHRINK_STEP := 28.0   # encolhimento por caveira
const EXPAND_MAX := 4              # 140 + 4 x 70 = 420 px = 3x o tamanho inicial
const EXPAND_MIN := -2
const PADDLE_GROW_SPEED := 110.0   # px/s — anima o crescimento
const BALL_R := 12.0
const BALL_SPEED_BASE := 600.0
const BALL_SPEED_MAX := 1050.0
const MAX_BALLS := 12
var SHIELD_Y := 1180.0
const POWERUP_CHANCE := 0.27
const POWERUP_FALL := 250.0
const POWERUP_SIZE := 54.0
const POWERUP_TIME := 12.0
const MAGNET_TIME := 15.0
const LASER_RATES := [0.42, 0.32, 0.26]
const LASER_SPEED := 1200.0
const PERM_RATE := 0.38            # cadência do canhão permanente
const PLASMA_RATE := 0.62          # canhão de plasma: tiro pesado, mais lento
const PLASMA_SPEED := 860.0
const PLASMA_PIERCE := 3           # blocos que um tiro de plasma atravessa
const PLASMA_BOSS_MULT := 3.0      # dano do plasma em naves/chefe (x tiro de laser)
const HIT_GRACE := 1.6             # invulnerabilidade depois de perder um poder ao ser atingido
const ARMOR_LASER_CHIPS := 4       # tiros de laser para tirar 1 de vida do blindado
const ENEMY_R := 15.0
const KEY_SPEED := 900.0
const TRAIL_LEN := 10
const TAP_SLOP := 24.0

enum State { TITLE, READY, PLAYING, LEVEL_CLEAR, GAME_OVER, PAUSED }

# Letras = blocos coloridos (1 acerto), S = pedra (3), A = blindado (8, resiste a laser),
# # = metal indestrutível
const BRICK_TYPES := {
	"b": {"tex": "brick_blue", "hp": 1, "color": Color("2f6bff"), "fx": "blue"},
	"c": {"tex": "brick_cyan", "hp": 1, "color": Color("1fb6ff"), "fx": "blue"},
	"p": {"tex": "brick_purple", "hp": 1, "color": Color("9d4edd"), "fx": "blue"},
	"g": {"tex": "brick_green", "hp": 1, "color": Color("2dc653"), "fx": "blue"},
	"t": {"tex": "brick_teal", "hp": 1, "color": Color("14b8a6"), "fx": "blue"},
	"v": {"tex": "brick_violet", "hp": 1, "color": Color("7b2cbf"), "fx": "blue"},
	"l": {"tex": "brick_lime", "hp": 1, "color": Color("70e000"), "fx": "blue"},
	"y": {"tex": "brick_yellow", "hp": 1, "color": Color("ffc300"), "fx": "orange"},
	"o": {"tex": "brick_orange", "hp": 1, "color": Color("ff8500"), "fx": "orange"},
	"r": {"tex": "brick_red", "hp": 1, "color": Color("ef233c"), "fx": "orange"},
	"s": {"tex": "brick_scarlet", "hp": 1, "color": Color("ff5400"), "fx": "orange"},
	"k": {"tex": "brick_crimson", "hp": 1, "color": Color("d00000"), "fx": "orange"},
	"S": {"tex": "brick_stone1", "hp": 3, "color": Color("ff7b00"), "fx": "orange"},
	"A": {"tex": "armor_0", "hp": 8, "color": Color("8ea8ff"), "fx": "orange"},
	"#": {"tex": "brick_metal", "hp": -1, "color": Color("adb5bd"), "fx": "blue"},
}
const STONE_STAGES := ["brick_stone3", "brick_stone2", "brick_stone1"]  # índice = hp - 1
const ARMOR_STAGES := ["armor_0", "armor_1", "armor_2", "armor_3"]

const LEVELS := [
	[  # 1
		"bbbbbbbb",
		"cccccccc",
		"pppppppp",
		"bbbbbbbb",
		"cccccccc",
		"tttttttt",
		"gggggggg",
		"llllllll",
	],
	[  # 2
		"rrrrrrrr",
		"oooooooo",
		"...yy...",
		"..oyyo..",
		".oooooo.",
		"rrrrrrrr",
		"kkkkkkkk",
	],
	[  # 3
		"pppppppp",
		"vvvvvvvv",
		"pppppppp",
		"v.v..v.v",
		"bbbbbbbb",
		"c.cSSc.c",
		"tttttttt",
	],
	[  # 4
		"gggggggg",
		"llllllll",
		"...yy...",
		"..oyyo..",
		".roooor.",
		"rrSSSSrr",
		".kkkkkk.",
		"..k..k..",
	],
	[  # 5
		"yyyyyyyy",
		"yoyoyoyo",
		"gggggggg",
		"lSllllSl",
		"tttttttt",
		"cSccccSc",
		"bbbbbbbb",
		".pppppp.",
	],
	[  # 6
		"kkkkkkkk",
		"ksksksks",
		"bbbbbbbb",
		"#cccccc#",
		"tttttttt",
		"g#gggg#g",
		"llllllll",
		"yyyyyyyy",
	],
	[  # 7
		"tttttttt",
		"tctctctc",
		"S.S..S.S",
		"rrrrrrrr",
		"oSooooSo",
		"yyyyyyyy",
		"SyS..SyS",
		"kkkkkkkk",
	],
	[  # 8
		"vvvvvvvv",
		"vpvpvpvp",
		"...SS...",
		"..SrrS..",
		".SryyrS.",
		"SrybbyrS",
		".SryyrS.",
		"..SrrS..",
		"...bb...",
	],
	[  # 9
		"llllllll",
		"lglglglg",
		"#cccccc#",
		"#tSSSSt#",
		"#tggggt#",
		"#......#",
		"#.yyyy.#",
		"#.oooo.#",
		"#A....A#",
	],
	[  # 10
		"ssssssss",
		"sysysysy",
		"vvvvvvvv",
		"p#pppp#p",
		"pSppppSp",
		"bbbbbbbb",
		"A..AA..A",
		"cccccccc",
	],
	[  # 11
		"bbbbbbbb",
		"bcbcbcbc",
		"#yyyyyy#",
		"#SAAAAS#",
		"#oooooo#",
		"#rSSSSr#",
		"#kkkkkk#",
		"#......#",
		"##.SS.##",
	],
	[  # 12
		"rrrrrrrr",
		"rorororo",
		"bpbpbpbp",
		"pbpbpbpb",
		"S.S.S.S.",
		".S.S.S.S",
		"oyoyoyoy",
		"AA....AA",
	],
	[  # 13
		"pppppppp",
		"pvpvpvpv",
		"SSSSSSSS",
		"rrrrrrrr",
		"kAkkkkAk",
		"oooooooo",
		"ySyyyySy",
		"........",
		"ss.ss.ss",
	],
	[  # 14
		"gggggggg",
		"glglglgl",
		"gggggggg",
		"lSlSlSlS",
		"SlSlSlSl",
		"tttttttt",
		"#A#..#A#",
		"cccccccc",
		"bbbbbbbb",
	],
	[  # 15
		"yyyyyyyy",
		"yoyoyoyo",
		"rrrrrrrr",
		"#SSSSSS#",
		"kkkkkkkk",
		"#oAooAo#",
		"yyyyyyyy",
		"#SSSSSS#",
		"ssssssss",
	],
	[  # 16
		"kkkkkkkk",
		"ksksksks",
		"A.A..A.A",
		"cccccccc",
		"S#SSSS#S",
		"bbbbbbbb",
		"vvvvvvvv",
		"pAppppAp",
	],
	[  # 17
		"tttttttt",
		"tctctctc",
		"SSS..SSS",
		"SAS..SAS",
		"SSS..SSS",
		"pppppppp",
		"vvAvvAvv",
		"bbbbbbbb",
		"#..##..#",
	],
	[  # 18
		"vvvvvvvv",
		"vpvpvpvp",
		"S#....#S",
		"SAyyyyAS",
		".AorroA.",
		".AorroA.",
		"SAyyyyAS",
		"S#....#S",
	],
	[  # 19
		"llllllll",
		"lglglglg",
		"S.S.S.S.",
		"cAcAcAcA",
		".S.S.S.S",
		"AtAtAtAt",
		"S.S.S.S.",
		"gggggggg",
		"##....##",
	],
	[  # 20
		"ssssssss",
		"sysysysy",
		"#S#SS#S#",
		"AyyyyyyA",
		"AoSooSoA",
		"AyyyyyyA",
		"#S#..#S#",
		"rrrrrrrr",
		"SSSSSSSS",
	],
	[  # 21
		"bbbbbbbb",
		"bcbcbcbc",
		"AAAAAAAA",
		"AvvvvvvA",
		"AvSSSSvA",
		"AvvvvvvA",
		"A......A",
		"..cccc..",
	],
	[  # 22
		"rrrrrrrr",
		"rorororo",
		"A.A.A.A.",
		".S.S.S.S",
		"rArArArA",
		"SoSoSoSo",
		"yAyAyAyA",
		"SSSSSSSS",
		"kkkkkkkk",
	],
	[  # 23
		"pppppppp",
		"pvpvpvpv",
		"..SAAS..",
		".SAyyAS.",
		"SAyrryAS",
		"AyrkkryA",
		"SAyrryAS",
		".SAyyAS.",
		"..SAAS..",
		"#......#",
	],
	[  # 24
		"gggggggg",
		"glglglgl",
		"AAAAAAAA",
		"SSSSSSSS",
		"bbbbbbbb",
		"cccccccc",
		"SSSSSSSS",
		"tttttttt",
		"A#A..A#A",
	],
	[  # 25
		"yyyyyyyy",
		"yoyoyoyo",
		"SASASASA",
		"ASASASAS",
		"pppppppp",
		"#vvvvvv#",
		"SASASASA",
		"bbbbbbbb",
		"#..AA..#",
	],
	[  # 26
		"kkkkkkkk",
		"ksksksks",
		"..AAAA..",
		".AppppA.",
		"ApSvvSpA",
		"ApvbbvpA",
		"ApSvvSpA",
		".AppppA.",
		"..AAAA..",
	],
	[  # 27
		"tttttttt",
		"tctctctc",
		"SASAASAS",
		"AcSccScA",
		"cttttttc",
		"AgSggSgA",
		"AAA..AAA",
		"SSSSSSSS",
		"llllllll",
	],
	[  # 28
		"vvvvvvvv",
		"vpvpvpvp",
		"AAAAAAAA",
		"A#SSSS#A",
		"SAooooAS",
		"SSSSSSSS",
		"rAkrrkAr",
		"SSSSSSSS",
		"kkkkkkkk",
	],
	[  # 29
		"llllllll",
		"lglglglg",
		"SSSSSSSS",
		"AAAAAAAA",
		"SbSbSbSb",
		"bASbbSAb",
		"cScScScS",
		"SAcSScAS",
		"SSSSSSSS",
		"#.#..#.#",
	],
	[  # 30
		"ssssssss",
		"sysysysy",
		"S#AAAA#S",
		"ASSSSSSA",
		"AkSkkSkA",
		"ASrrrrSA",
		"SAoyyoAS",
		"ASSSSSSA",
		"#SAAAAS#",
		"..S##S..",
	],
]

const POWERUPS := {
	"expand": {"tex": "pu_expand", "color": Color("ffc300"), "weight": 4},
	"gun": {"tex": "pu_gun", "color": Color("ffb000"), "weight": 2},  # canhão perene (a partir do nível 4)
	"multi": {"tex": "pu_multi", "color": Color("4cc9f0"), "weight": 3},
	"slow": {"tex": "pu_slow", "color": Color("48cae4"), "weight": 2},
	"laser": {"tex": "pu_laser", "color": Color("ff2e63"), "weight": 3},
	"plasma": {"tex": "pu_plasma", "color": Color("b14dff"), "weight": 2},  # canhão de plasma (a partir do nível 2)
	"fire": {"tex": "pu_fire", "color": Color("ff9f1c"), "weight": 2},
	"shield": {"tex": "pu_shield", "color": Color("4895ef"), "weight": 2},
	"magnet": {"tex": "pu_magnet", "color": Color("ff4d6d"), "weight": 3},
	"life": {"tex": "pu_life", "color": Color("38b000"), "weight": 0},  # só pelo item de vida da fase
	"speed": {"tex": "pu_speed", "color": Color("ffd23f"), "weight": 2},
	"skull": {"tex": "pu_skull", "color": Color("e63946"), "weight": 3},
	"chaos": {"tex": "pu_chaos", "color": Color("ff3b3b"), "weight": 2},  # negativo: bola descontrolada
	"numb": {"tex": "pu_numb", "color": Color("ff5a7a"), "weight": 2},    # negativo: raquete congelada
	"mystery": {"tex": "pu_mystery", "color": Color("4cc9f0"), "weight": 1},
}
const TIMER_MAX := {"slow": POWERUP_TIME, "laser": POWERUP_TIME, "plasma": 9.0, "fire": POWERUP_TIME * 0.7, "magnet": MAGNET_TIME, "speed": 10.0, "chaos": 7.0, "numb": 6.0}
# poderes de cada jogador (no multijogador cada raquete tem os seus); os demais timers são da partida
const PLAYER_TIMERS := ["laser", "plasma", "magnet", "numb"]
const SPEED_MULT := 1.4            # turbo: bola mais rápida (e pontos em dobro)
const MAX_LIVES := 5              # vidas = continues
const BALLS_PER_LIFE := 3         # bolas extras a cada vida
const LASER_BOLTS := ["bolt_blue", "bolt_purple", "bolt_red"]

var state: State = State.TITLE
var prev_state: State = State.READY
var score := 0
var best := 0
var best_rush := 0            # recorde do modo só chefes
var boss_rush := false
var lives := 3                 # continues: ao acabar as bolas, gasta uma e recomeça a fase
var balls_left := BALLS_PER_LIFE  # bolas da vida atual (perder a bola gasta uma)
var level := 0
var combo := 0
var reach := 0                 # etapa mais longe alcançada na campanha (level * 2 + 1 se chefe)

var bricks: Array = []     # {rect, hp, max_hp, type, flash, spawn, chip}
var balls: Array = []      # {pos, vel, trail, stuck, off, speed}
var powerups: Array = []   # {pos, kind, t}
var bolts: Array = []      # {pos, tex}
var enemies: Array = []    # {pos, vel, t}
var portals: Array = []    # {pos, t, spawned}
var flashes: Array = []    # {tex, pos, size, life, max_life, rot}
var anims: Array = []      # {frames, pos, size, life, max_life, rot, vel}
var particles: Array = []  # {pos, vel, life, max_life, color, size}
var popups: Array = []     # {pos, text, life, color}

var timers := {"slow": 0.0, "fire": 0.0, "speed": 0.0, "chaos": 0.0}  # efeitos da partida (bola)
# Estado de poder de cada jogador (índice = raquete). Upgrades e downgrades valem só para quem pegou.
#  laser: nível do laser temporário (0-3) · perm: canhão permanente · expand: degraus da raquete
#  w: largura atual (anima) · cd/pcd: recarga do laser/plasma · inv: invulnerável após perder um poder
const PP_NEW := {"laser": 0, "perm": false, "expand": 0, "w": PADDLE_W_BASE, "cd": 0.0, "pcd": 0.0, "inv": 0.0,
	"t": {"laser": 0.0, "plasma": 0.0, "magnet": 0.0, "numb": 0.0}}
var pp: Array = [PP_NEW.duplicate(true), PP_NEW.duplicate(true)]
var shield := false
var enemy_cd := 0.0
var in_boss := false           # luta de chefe depois de cada 3 fases
var life_taken := {}           # fases em que o jogador já pegou o item de vida
var life_cd := 0.0
var life_offered := false
var autoplay := false          # depuração: raquete segue a bola (godot -- --autoplay)
var boss = null                # chefe ativo (scripts/boss.gd) nas fases múltiplas de 3
const BossScript := preload("res://scripts/boss.gd")
const ShipsScript := preload("res://scripts/ships.gd")
var ships = ShipsScript.new(self)  # naves inimigas das fases normais

var paddle_x := W / 2.0
var paddle2_x := W / 2.0       # raquete do convidado (multijogador)
var mp := false                # partida em rede local ativa
const NetScript := preload("res://scripts/net.gd")
var net                        # nó de rede (filho "Net")
var brick_uid := 0
var fx_mute := false           # convidado: silencia efeitos gerados localmente
var toast := ""                # aviso na tela inicial (ex.: conexão perdida)
var toast_t := 0.0
var shake := 0.0
var time := 0.0
var base_offset := Vector2.ZERO
var safe_top := 0.0
var safe_bottom := 0.0

var touching := false
var pressed_btn := ""        # botão de menu sob o dedo (destaque)
var menu_screen := "main"    # tela do menu inicial: main | scores | options | credits
var top_scores: Array = []   # 5 melhores pontuações
var last_rank := -1          # posição da última pontuação registrada (destaque no placar)
var opt := {"music": true, "sfx": true, "vibe": true, "music_vol": 0.8, "sfx_vol": 1.0, "lang": ""}
const I18n := preload("res://scripts/i18n.gd")
var lang := "pt"               # idioma ativo (opt.lang vazio = idioma do sistema)


## Tradução: a chave é o texto em português.
func T(s: String) -> String:
	return I18n.tr_str(s, lang)


func _apply_lang() -> void:
	lang = opt.lang if opt.lang in I18n.LANGS else I18n.detect()
	for arg in OS.get_cmdline_user_args():  # depuração: --lang=en
		if arg.begins_with("--lang="):
			lang = arg.trim_prefix("--lang=")
var active_slider := ""      # slider de volume sendo arrastado
var menu_tex: Texture2D
var font_wide: Font
var touch_moved := 0.0

var tex: Dictionary = {}
var bg_tex: Texture2D
var glow_tex: Texture2D
var font: Font
var font_bold: Font

var bg_layer: Node2D
var fx_layer: Node2D
var hud_layer: Node2D

var sfx: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var player_idx := 0
var music_player: AudioStreamPlayer

const MUSIC_PATH := "res://assets/music/music.mp3"
const BOSS_MUSIC_PATH := "res://assets/music/boss.mp3"
const BOSS_MUSIC_START := 58.0   # o dubstep entra em 1:08 = fim dos 10 s de entrada do chefe
const BOSS_MUSIC_FADE := 4.0     # fade do silêncio até o volume configurado
var music_streams := {}
var music_cur := "main"
var music_fade := 1.0
const MUSIC_DB := -9.0
# ajuste de volume por efeito (sons muito frequentes ficam mais baixos)
const SFX_DB := {"boss_shot": -8.0, "boss_shield": -4.0, "laser": -9.0, "wall": -6.0, "paddle": -3.0, "hit": -3.0, "metal": -4.0, "magnet": -3.0}


func _ready() -> void:
	randomize()
	_load_assets()
	_build_layers()
	_load_best()
	_apply_lang()
	_build_sounds()
	_apply_options()
	net = NetScript.new()
	net.name = "Net"
	net.g = self
	add_child(net)
	_new_game()
	state = State.READY if autoplay else State.TITLE
	for arg in OS.get_cmdline_user_args():  # depuração: --host / --join=IP
		if arg == "--host":
			net.host_game()
			menu_screen = "lan_wait"
			state = State.TITLE
		elif arg.begins_with("--join="):
			state = State.TITLE
			_menu_action("join:" + arg.trim_prefix("--join="))


# ================================================================ assets e camadas

func _load_assets() -> void:
	var dir := DirAccess.open("res://assets/sprites")
	for f in dir.get_files():
		var file := f.trim_suffix(".import")
		if file.ends_with(".png") and not tex.has(file.get_basename()):
			tex[file.get_basename()] = load("res://assets/sprites/" + file)
	for sub in ["boss", "ships"]:
		var bdir := DirAccess.open("res://assets/sprites/" + sub)
		for f in bdir.get_files():
			var file := f.trim_suffix(".import")
			if file.ends_with(".png") and not tex.has(file.get_basename()):
				tex[file.get_basename()] = load("res://assets/sprites/%s/%s" % [sub, file])
	bg_tex = load("res://assets/background.png")
	menu_tex = load("res://assets/menu.png")

	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.3, Color(1, 1, 1, 0.45))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	glow_tex = gt

	var ff: FontFile = load("res://assets/fonts/Orbitron.ttf")
	ff.fallbacks = [ThemeDB.fallback_font]
	var wght := TextServerManager.get_primary_interface().name_to_tag("wght")
	var fv := FontVariation.new()
	fv.base_font = ff
	fv.variation_opentype = {wght: 600}
	font = fv
	var fb := FontVariation.new()
	fb.base_font = ff
	fb.variation_opentype = {wght: 900}
	font_bold = fb
	var fw := FontVariation.new()
	fw.base_font = ff
	fw.variation_opentype = {wght: 700}
	fw.spacing_glyph = 7
	font_wide = fw


func _build_layers() -> void:
	bg_layer = Node2D.new()
	bg_layer.z_index = -10
	bg_layer.draw.connect(_draw_bg)
	add_child(bg_layer)

	fx_layer = Node2D.new()
	fx_layer.z_index = 5
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx_layer.material = mat
	fx_layer.draw.connect(_draw_fx)
	add_child(fx_layer)

	hud_layer = Node2D.new()
	hud_layer.z_index = 10
	hud_layer.draw.connect(_draw_hud)
	add_child(hud_layer)


# ================================================================ estado do jogo

## rush: modo só chefes (enfrenta os chefes em sequência, sem as fases de blocos).
## mode: -1 mantém o modo atual, 0 = campanha, 1 = só chefes.
## from_stage: etapa onde começar (0 = fase 1; ver _stage()), usada por "continuar".
func _new_game(mode := -1, from_stage := 0) -> void:
	if mode >= 0:
		boss_rush = mode == 1
	score = 0
	lives = 3
	balls_left = BALLS_PER_LIFE
	pp = [PP_NEW.duplicate(true), PP_NEW.duplicate(true)]
	level = from_stage / 2
	in_boss = from_stage % 2 == 1
	life_taken.clear()
	# depuração: godot -- --level=3 começa direto num nível
	for arg in OS.get_cmdline_user_args():
		if arg == "--autoplay":
			autoplay = true
		if arg == "--boss":
			in_boss = true
		if arg.begins_with("--level="):
			level = maxi(0, arg.trim_prefix("--level=").to_int() - 1)
		if arg == "--rush":
			boss_rush = true
	if boss_rush:
		in_boss = true
		level = 2  # chefe 1 = (level + 1) / 3
	_load_level()


## Etapa atual da campanha: cada fase vale 2 (a fase e o chefe que pode vir depois dela).
func _stage() -> int:
	return level * 2 + (1 if in_boss else 0)


## Guarda a etapa mais longe alcançada (só campanha solo; fora modo chefes, rede e depuração).
func _track_progress() -> void:
	if mp or boss_rush or autoplay or _stage() <= reach:
		return
	reach = _stage()
	_save_best()


func _is_boss_level() -> bool:
	return in_boss


## Próxima etapa: depois das fases 3, 6, 9... vem o chefe; depois do chefe, a fase seguinte.
func _advance() -> void:
	if boss_rush:
		in_boss = true
		level += 3  # próximo chefe
	elif not in_boss and (level + 1) % 3 == 0:
		in_boss = true
	else:
		in_boss = false
		level += 1
	_load_level()


func _life_key() -> String:
	return ("B%d" if in_boss else "L%d") % level


## keep_powers: o laser ativo acompanha o jogador para a próxima fase (não ao recomeçar).
func _load_level(keep_powers := true, retry := false) -> void:
	bricks.clear()
	var keep: Array = pp.duplicate(true)
	if not retry:
		_track_progress()
	if autoplay:
		print("load nivel %d chefe=%s vidas=%d" % [level + 1, in_boss, lives])
	var old_boss = boss
	boss = null
	ships.reset(-1 if _is_boss_level() else level)
	life_offered = false
	life_cd = randf_range(15.0, 30.0)
	if _is_boss_level():
		boss = BossScript.new(self, (level + 1) / 3, retry)
		if retry:
			boss.carry_over(old_boss)  # o chefe não se regenera quando o jogador perde uma vida
		if not retry:
			music_cur = ""  # força recomeçar a trilha do chefe em sincronia com a entrada
			_play("boss_alarm")
		_reset_ball()
		if keep_powers:
			_restore_powers(keep)
		return
	var layout: Array = LEVELS[level % LEVELS.size()]
	var bw := (W - 2.0 * SIDE - (COLS + 1) * BRICK_GAP) / COLS
	for row in layout.size():
		var line: String = layout[row]
		for col in COLS:
			var c := line[col]
			if not BRICK_TYPES.has(c):
				continue
			var hp: int = BRICK_TYPES[c].hp
			var rect := Rect2(
				SIDE + BRICK_GAP + col * (bw + BRICK_GAP),
				BRICK_TOP + row * (BRICK_H + BRICK_GAP),
				bw, BRICK_H)
			bricks.append({
				"id": _brick_id(), "rect": rect, "hp": hp, "max_hp": hp, "type": c, "flash": 0.0,
				"spawn": -(row * 0.07 + col * 0.03), "chip": 0,
			})
	_reset_ball()
	if keep_powers:
		_restore_powers(keep)
	if mp:
		net.send_level(level, in_boss, boss_rush, keep_powers, retry)


func _reset_ball() -> void:
	balls = [_new_ball(Vector2(paddle_x, PADDLE_Y - BALL_R - 1.0), Vector2.ZERO)]
	if mp:
		# uma bola presa em cada raquete; cada jogador lança a sua
		balls = []
		for who in [0, 1]:
			var b := _new_ball(Vector2(_px(who), PADDLE_Y - BALL_R), Vector2.ZERO)
			b.stuck = true
			b.hold = true
			b.owner = who
			b.speed = _ball_speed()
			balls.append(b)
	powerups.clear()
	bolts.clear()
	enemies.clear()
	portals.clear()
	ships.on_life_lost()
	for k in timers:
		timers[k] = 0.0
	for p in pp:  # o tamanho da raquete e o canhão só se perdem junto com a bola (ou levando hits)
		p.laser = 0
		p.perm = false
		p.expand = 0
		p.inv = 0.0
		for k in p.t:
			p.t[k] = 0.0
	shield = false
	combo = 0
	enemy_cd = _enemy_interval() + 5.0
	state = State.READY


## Poderes que passam para a próxima fase: laser (com o tempo que resta), plasma, canhão e raquete.
func _restore_powers(keep: Array) -> void:
	for i in pp.size():
		var p: Dictionary = pp[i]
		var k: Dictionary = keep[i]
		p.laser = k.laser
		p.perm = k.perm
		p.expand = k.expand
		p.t.laser = k.t.laser
		p.t.plasma = k.t.plasma


func _has_weapon(who: int) -> bool:
	var p: Dictionary = pp[who]
	return p.laser > 0 or p.perm or p.t.plasma > 0.0


func _new_ball(pos: Vector2, vel: Vector2) -> Dictionary:
	return {"pos": pos, "vel": vel, "trail": [], "stuck": false, "off": 0.0, "speed": 0.0, "owner": 0, "hold": false}


func _ball_speed() -> float:
	return minf(BALL_SPEED_BASE * (1.0 + 0.025 * level), BALL_SPEED_MAX)  # sobe aos poucos até o nível 30


func _launch(who := 0) -> void:
	if boss != null and boss.intro < 1.0:
		return  # aguardando a entrada do chefe
	if mp:
		state = State.PLAYING
		_release_stuck(who)
		_offer_boss_weapon()
		return
	var dir := Vector2(randf_range(-0.4, 0.4), -1.0).normalized()
	balls[0].vel = dir * _ball_speed()
	state = State.PLAYING
	_play("launch")
	_offer_boss_weapon()


## Contra um chefe sem laser, o chefe "derruba" um item de laser — pegar ou não é escolha do jogador.
func _offer_boss_weapon() -> void:
	if boss == null or _paddle_ids().any(_has_weapon) or powerups.any(func(p): return p.kind == "laser"):
		return
	var at := Vector2(clampf(paddle_x + randf_range(-160, 160), 80.0, W - 80.0), boss.pos.y + 80.0)
	powerups.append({"pos": at, "kind": "laser", "t": 0.0})
	_popup(at + Vector2(0, -30), T("ARMA BÔNUS!"), POWERUPS.laser.color)
	_anim("ring", at, 120.0, 0.5)


# ================================================================ input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var p := st.position - base_offset
		if st.pressed:
			touching = true
			touch_moved = 0.0
			pressed_btn = _button_at(p)
			if pressed_btn.begins_with("vol_"):
				active_slider = pressed_btn
				_set_slider(active_slider, p)
		else:
			touching = false
			if active_slider != "":
				if active_slider == "vol_sfx":
					_play("break")
				active_slider = ""
				pressed_btn = ""
				_save_best()
			elif state == State.PAUSED or state == State.GAME_OVER or state == State.TITLE:
				# menus: só reagem a toques nos botões
				var id := _button_at(p)
				if id != "" and id == pressed_btn:
					_menu_action(id)
				pressed_btn = ""
			elif touch_moved < TAP_SLOP and p.y < TOP and (state == State.PLAYING or state == State.READY):
				_toggle_pause()
			else:
				_on_tap()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		touch_moved += sd.relative.length()
		if active_slider != "":
			_set_slider(active_slider, sd.position - base_offset)
			return
		if state == State.PLAYING or state == State.READY:
			_move_my_paddle(sd.relative.x * (0.45 if pp[_me()].t.numb > 0.0 else 1.4))
	elif event.is_action_pressed("ui_accept"):
		_on_tap()
	elif event.is_action_pressed("ui_cancel"):
		if state == State.TITLE:
			menu_screen = "main"
		else:
			_toggle_pause()


func _on_tap(who := 0) -> void:
	if _mp_client():
		net.c_action.rpc_id(1, "tap")
		return
	match state:
		State.TITLE:
			if menu_screen == "main":
				_menu_action("continue" if reach > 0 else "play")
		State.READY:
			_launch(who)
		State.PLAYING:
			_release_stuck(who)
		State.PAUSED:
			state = prev_state
		State.LEVEL_CLEAR:
			_advance()
		State.GAME_OVER:
			_new_game()


## Botões dos menus: [{id, label, icon, primary, rect, toggle?}]
func _menu_buttons() -> Array:
	var out: Array = []
	match state:
		State.TITLE:
			match menu_screen:
				"main":
					var y0 := H * 0.47
					var defs := [["rush", T("MODO CHEFES"), "crown"], ["lan", T("MULTIJOGADOR"), "wifi"], ["scores", T("PLACAR"), "trophy"],
						["options", T("OPÇÕES"), "gear"], ["credits", T("CRÉDITOS"), "info"], ["quit", T("SAIR"), "power"]]
					var step := 70.0
					var bh := 60.0
					if reach > 0:
						# progresso salvo: CONTINUAR em destaque e "novo jogo" (fase 1) na lista
						out.append(_continue_btn(Rect2(150, y0, 420, 92)))
						defs.push_front(["play", T("NOVO JOGO"), "restart"])
						step = 64.0
						bh = 56.0
					else:
						out.append(_btn("play", T("JOGAR"), "play", true, Rect2(150, y0, 420, 92)))
					for i in defs.size():
						out.append(_btn(defs[i][0], defs[i][1], defs[i][2], false, Rect2(175, y0 + 104 + i * step, 370, bh)))
				"lan":
					var py := _panel_top()
					out.append(_btn("host", T("CRIAR PARTIDA"), "play", true, Rect2(130, py + 96, 460, 80)))
					var ips: Array = net.hosts.keys()
					for i in mini(ips.size(), 3):
						var hn: String = net.hosts[ips[i]].name
						out.append(_btn("join:" + ips[i], "%s · %s" % [T("ENTRAR"), hn], "wifi", false, Rect2(130, py + 250 + i * 76, 460, 64)))
					out.append(_btn("back", T("VOLTAR"), "back", true, Rect2(210, py + 500, 300, 76)))
				"lan_wait", "lan_join":
					out.append(_btn("cancel", T("CANCELAR"), "back", true, Rect2(210, _panel_top() + 400, 300, 76)))
				"options":
					var py := _panel_top()
					var bm := _btn("opt_music", T("MÚSICA"), "", false, Rect2(130, py + 100, 460, 70))
					bm.toggle = opt.music
					out.append(bm)
					var vm := _btn("vol_music", "", "", false, Rect2(130, py + 176, 460, 54))
					vm.slider = opt.music_vol
					out.append(vm)
					var bs := _btn("opt_sfx", T("EFEITOS"), "", false, Rect2(130, py + 246, 460, 70))
					bs.toggle = opt.sfx
					out.append(bs)
					var vs := _btn("vol_sfx", "", "", false, Rect2(130, py + 322, 460, 54))
					vs.slider = opt.sfx_vol
					out.append(vs)
					var bv := _btn("opt_vibe", T("VIBRAÇÃO"), "", false, Rect2(130, py + 392, 460, 70))
					bv.toggle = opt.vibe
					out.append(bv)
					out.append(_btn("lang", "%s: %s" % [T("IDIOMA"), I18n.LANG_NAMES[lang]], "", false, Rect2(130, py + 468, 460, 64)))
					out.append(_btn("back", T("VOLTAR"), "back", true, Rect2(210, py + 556, 300, 76)))
				_:
					out.append(_btn("back", T("VOLTAR"), "back", true, Rect2(210, _panel_top() + 400, 300, 76)))
		State.PAUSED:
			var y0 := H * 0.42
			out.append(_btn("resume", T("CONTINUAR"), "play", true, Rect2(130, y0, 460, 84)))
			out.append(_btn("restart", T("REINICIAR NÍVEL"), "restart", false, Rect2(130, y0 + 104, 460, 76)))
			out.append(_btn("menu", T("MENU PRINCIPAL"), "home", false, Rect2(130, y0 + 200, 460, 76)))
			var bm := _btn("opt_music", T("MÚSICA"), "", false, Rect2(130, y0 + 310, 460, 70))
			bm.toggle = opt.music
			out.append(bm)
			var bs := _btn("opt_sfx", T("EFEITOS"), "", false, Rect2(130, y0 + 394, 460, 70))
			bs.toggle = opt.sfx
			out.append(bs)
		State.GAME_OVER:
			var y0 := H * 0.5
			if reach > 0 and not mp and not boss_rush:
				# campanha solo: retomar da etapa mais longe em vez de voltar à fase 1
				out.append(_continue_btn(Rect2(130, y0, 460, 92)))
				out.append(_btn("new", T("NOVO JOGO"), "restart", false, Rect2(130, y0 + 112, 460, 76)))
				out.append(_btn("menu", T("MENU PRINCIPAL"), "home", false, Rect2(130, y0 + 208, 460, 76)))
			else:
				out.append(_btn("new", T("JOGAR DE NOVO"), "restart", true, Rect2(130, y0, 460, 84)))
				out.append(_btn("menu", T("MENU PRINCIPAL"), "home", false, Rect2(130, y0 + 104, 460, 76)))
	return out


## Botão "continuar" com a etapa salva embaixo (NÍVEL 12 / CHEFE 04).
func _continue_btn(rect: Rect2) -> Dictionary:
	var b := _btn("continue", T("CONTINUAR"), "play", true, rect)
	if reach % 2 == 1:
		b.sub = "%s %02d" % [T("CHEFE"), (reach / 2 + 1) / 3]
	else:
		b.sub = "%s %02d" % [T("NÍVEL"), reach / 2 + 1]
	return b


func _panel_top() -> float:
	return H * 0.30 + safe_top * 0.5


func _slider_track(r: Rect2) -> Rect2:
	return Rect2(r.position.x + 64, r.get_center().y - 5, r.size.x - 160, 10)


func _set_slider(id: String, p: Vector2) -> void:
	for b in _menu_buttons():
		if b.id == id:
			var tr := _slider_track(b.rect)
			var v := clampf((p.x - tr.position.x) / tr.size.x, 0.0, 1.0)
			opt["music_vol" if id == "vol_music" else "sfx_vol"] = snappedf(v, 0.05)
			return


func _vol_db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(v)


func _btn(id: String, label: String, icon: String, primary: bool, rect: Rect2) -> Dictionary:
	return {"id": id, "label": label, "icon": icon, "primary": primary, "rect": rect}


func _button_at(p: Vector2) -> String:
	for b in _menu_buttons():
		if (b.rect as Rect2).grow(6.0).has_point(p):
			return b.id
	return ""


func _menu_action(id: String) -> void:
	_play("paddle")
	if id.begins_with("join:"):
		net.stop_search()
		net.join(id.trim_prefix("join:"))
		menu_screen = "lan_join"
		return
	match id:
		"play", "rush":
			_new_game(1 if id == "rush" else 0)
			state = State.READY
			_play("power")
		"continue":
			_new_game(0, reach)
			state = State.READY
			_play("power")
		"scores", "options", "credits":
			menu_screen = id
		"lan":
			menu_screen = "lan"
			net.start_search()
		"host":
			net.stop_search()
			if net.host_game():
				menu_screen = "lan_wait"
		"cancel":
			net.leave()
			menu_screen = "lan"
			net.start_search()
		"back":
			net.stop_search()
			menu_screen = "main"
		"quit":
			_save_best()
			get_tree().quit()
		"lang":
			opt.lang = I18n.LANGS[(I18n.LANGS.find(lang) + 1) % I18n.LANGS.size()]
			_apply_lang()
			_save_best()
		"opt_music", "opt_sfx", "opt_vibe":
			var key := id.trim_prefix("opt_")
			opt[key] = not opt[key]
			_apply_options()
			_save_best()
		"resume":
			if _mp_client():
				net.c_action.rpc_id(1, "pause")
			else:
				state = prev_state
		"restart":
			if _mp_client():
				net.c_action.rpc_id(1, "restart")
			else:
				_load_level()
		"new":
			if _mp_client():
				net.c_action.rpc_id(1, "new")
			else:
				_new_game()
		"menu":
			if mp:
				_mp_end(false)
				return
			if state == State.PAUSED:
				_record_score()
			_save_best()
			_new_game(0)
			menu_screen = "main"
			state = State.TITLE


func _toggle_pause() -> void:
	if _mp_client():
		net.c_action.rpc_id(1, "pause")
		return
	if state == State.PAUSED:
		state = prev_state
	elif state == State.PLAYING or state == State.READY:
		prev_state = state
		state = State.PAUSED


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if state == State.TITLE:
				if menu_screen != "main":
					menu_screen = "main"
				else:
					get_tree().quit()
			elif state == State.GAME_OVER:
				_menu_action("menu")
			else:
				_toggle_pause()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if state == State.PLAYING and not autoplay and not mp:
				prev_state = state
				state = State.PAUSED


func _clamp_paddle() -> void:
	paddle_x = clampf(paddle_x, SIDE + _pw(0) / 2.0, W - SIDE - _pw(0) / 2.0)
	paddle2_x = clampf(paddle2_x, SIDE + _pw(1) / 2.0, W - SIDE - _pw(1) / 2.0)


## Largura da raquete de cada jogador.
func _pw(who: int) -> float:
	return pp[who].w


# ================================================================ multijogador (rede local)

func _mp_client() -> bool:
	return mp and net.role == "client"


func _paddle_ids() -> Array:
	return [0, 1] if mp else [0]


func _px(who: int) -> float:
	return paddle2_x if who == 1 else paddle_x


## Índice da raquete controlada neste aparelho.
func _me() -> int:
	return 1 if _mp_client() else 0


func _move_my_paddle(dx: float) -> void:
	if _me() == 1:
		paddle2_x += dx
	else:
		paddle_x += dx
	_clamp_paddle()


## Alvo dos inimigos: no multijogador alterna entre as raquetes a cada 4 s.
func _aim_x() -> float:
	if not mp:
		return paddle_x
	return paddle_x if int(time / 4.0) % 2 == 0 else paddle2_x


func _circle_hits_paddles(c: Vector2, r: float) -> bool:
	return _paddle_at(c, r) >= 0


## Raquete atingida por um círculo (-1 = nenhuma).
func _paddle_at(c: Vector2, r: float) -> int:
	for who in _paddle_ids():
		if _circle_hits_rect(c, r, _paddle_rect(who)):
			return who
	return -1


## Raquetes dentro da faixa horizontal [x0, x1] (raio do chefe).
func _paddles_in_x(x0: float, x1: float) -> Array:
	var hit: Array = []
	for who in _paddle_ids():
		var pr := _paddle_rect(who)
		if pr.position.x < x1 and pr.end.x > x0:
			hit.append(who)
	return hit


func _brick_id() -> int:
	brick_uid += 1
	return brick_uid


## Conexão estabelecida (nos dois lados).
func _mp_begin() -> void:
	mp = true
	menu_screen = "main"
	net.stop_search()
	paddle_x = W * 0.35
	paddle2_x = W * 0.65
	if net.role == "host":
		_new_game(0)
		state = State.READY
	_play("power")


## Fim da partida em rede (saída ou conexão perdida).
func _mp_end(lost: bool) -> void:
	mp = false
	net.leave()
	_new_game(0)
	menu_screen = "main"
	state = State.TITLE
	if lost:
		toast = T("CONEXÃO PERDIDA")
		toast_t = 4.0


## Servidor: ações vindas do convidado.
func _remote_action(what: String) -> void:
	match what:
		"tap":
			_on_tap(1)
		"pause":
			_toggle_pause()
		"restart":
			if state == State.PAUSED:
				_load_level()
		"new":
			if state == State.GAME_OVER:
				_new_game()


const BRICK_CODES := "bcpgtvlyorskSA#"


## Servidor: estado completo para o convidado desenhar.
func _make_snapshot() -> Dictionary:
	var br := PackedFloat32Array()
	for b in bricks:
		var rc: Rect2 = b.rect
		br.append_array([b.id, BRICK_CODES.find(b.type), b.hp, b.max_hp, rc.position.x, rc.position.y, rc.size.x])
	var ba: Array = []
	for b in balls:
		ba.append([b.pos, b.stuck, b.owner])
	return {"s": state, "sc": score, "lv": lives, "bl": balls_left, "l": level, "ib": in_boss,
		"px": paddle_x, "p2": paddle2_x, "tm": timers, "pp": _pack_pp(), "sh": shield, "co": combo, "sk": shake, "br": br, "ba": ba,
		"pu": powerups, "bo": bolts, "en": enemies, "po": portals,
		"sp": _obj_state(ships), "bs": _obj_state(boss) if boss != null else {}}


## Poderes de cada jogador em formato compacto (o pacote de estado já passa do MTU).
func _pack_pp() -> Array:
	var out: Array = []
	for p in pp:
		out.append([p.laser, p.perm, p.expand, p.w, p.inv, p.t.laser, p.t.plasma, p.t.magnet, p.t.numb])
	return out


func _unpack_pp(a: Array) -> void:
	for i in mini(a.size(), pp.size()):
		var r: Array = a[i]
		var p: Dictionary = pp[i]
		p.laser = r[0]
		p.perm = r[1]
		p.expand = r[2]
		p.w = r[3]
		p.inv = r[4]
		p.t.laser = r[5]
		p.t.plasma = r[6]
		p.t.magnet = r[7]
		p.t.numb = r[8]


func _obj_state(o) -> Dictionary:
	var d := {}
	for prop in o.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and prop.name != "g" and prop.name != "d":
			var v = o.get(prop.name)
			if typeof(v) != TYPE_OBJECT:
				d[prop.name] = v
	return d


## Convidado: aplica o estado recebido.
func _apply_snapshot(d: Dictionary) -> void:
	state = d.s
	score = d.sc
	lives = d.lv
	balls_left = d.bl
	level = d.l
	in_boss = d.ib
	paddle_x = d.px
	timers = d.tm
	_unpack_pp(d.pp)
	shield = d.sh
	combo = d.co
	shake = maxf(shake, d.sk)
	# blocos: mantém os existentes (animações) e atualiza vida; cria os novos
	var old := {}
	for b in bricks:
		old[int(b.id)] = b
	var nb: Array = []
	var br: PackedFloat32Array = d.br
	for i in range(0, br.size(), 7):
		var id := int(br[i])
		var hp := int(br[i + 2])
		var b: Dictionary = old.get(id, {})
		if b.is_empty():
			var t := BRICK_CODES[int(br[i + 1])]
			b = {"id": id, "rect": Rect2(br[i + 4], br[i + 5], br[i + 6], BRICK_H), "hp": hp, "max_hp": int(br[i + 3]),
				"type": t, "flash": 1.0, "spawn": 0.0, "chip": 0}
		elif hp < int(b.hp):
			b.flash = 1.0
		b.hp = hp
		nb.append(b)
	bricks = nb
	# bolas (o rastro é montado localmente)
	var nballs: Array = []
	var ba: Array = d.ba
	for i in ba.size():
		var rec: Array = ba[i]
		var b := _new_ball(rec[0], Vector2.ZERO)
		b.stuck = rec[1]
		b.owner = rec[2]
		if i < balls.size() and not b.stuck:
			b.trail = balls[i].trail
			b.trail.push_front(b.pos)
			if b.trail.size() > TRAIL_LEN:
				b.trail.pop_back()
		nballs.append(b)
	balls = nballs
	powerups = d.pu
	bolts = d.bo
	enemies = d.en
	portals = d.po
	_obj_apply(ships, d.sp)
	if boss != null and not d.bs.is_empty():
		_obj_apply(boss, d.bs)


func _obj_apply(o, d: Dictionary) -> void:
	for k in d:
		o.set(k, d[k])


## Convidado: monta a fase localmente (mesmo layout, mesmos ids de blocos).
func _net_load_level(lv: int, ib: bool, rush: bool, keep: bool, retry: bool) -> void:
	level = lv
	in_boss = ib
	boss_rush = rush
	fx_mute = true
	_load_level(keep, retry)
	fx_mute = false


## Convidado: reproduz um efeito gerado no servidor.
func _net_fx(e: Array) -> void:
	match e[0]:
		"anim": _anim(e[1], e[2], e[3], e[4], e[5], e[6])
		"flash": _flash(e[1], e[2], e[3], e[4], e[5])
		"popup": _popup(e[1], e[2], e[3])
		"parts": _spawn_particles(e[1], e[2], e[3], e[4])
		"play": _play(e[1], e[2])
		"vibe":
			if opt.vibe:
				Input.vibrate_handheld(120)


## Convidado: só desenha o estado recebido e envia a própria raquete.
func _client_frame(delta: float) -> void:
	if state == State.PLAYING or state == State.READY:
		var axis := Input.get_axis("ui_left", "ui_right")
		if axis != 0.0:
			_move_my_paddle(axis * KEY_SPEED * delta * (0.35 if pp[_me()].t.numb > 0.0 else 1.0))
		if autoplay:
			for bl in balls:
				if bl.owner == 1 and bl.stuck and fmod(time, 1.5) < delta:
					net.c_action.rpc_id(1, "tap")
			var low := -1.0
			for bl in balls:
				if bl.pos.y > low:
					low = bl.pos.y
					paddle2_x = move_toward(paddle2_x, bl.pos.x, 900.0 * delta)
			_clamp_paddle()
	elif autoplay and state == State.LEVEL_CLEAR and fmod(time, 2.0) < delta:
		net.c_action.rpc_id(1, "tap")
	net.c_input.rpc_id(1, paddle2_x)


# ================================================================ loop

func _process(delta: float) -> void:
	time += delta
	var vp := get_viewport_rect().size
	_update_layout(vp)
	shake = maxf(0.0, shake - delta * 30.0)
	var sh := Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) if shake > 0.0 else Vector2.ZERO
	position = base_offset + sh
	_update_music(delta)

	_update_fx(delta)
	toast_t = maxf(0.0, toast_t - delta)
	if boss != null and not _mp_client():
		boss.tick(delta)
	for b in bricks:
		b.flash = maxf(0.0, b.flash - delta * 6.0)
		b.spawn = minf(1.0, b.spawn + delta * 2.2)
	if _mp_client():
		_client_frame(delta)
		queue_redraw()
		bg_layer.queue_redraw()
		fx_layer.queue_redraw()
		hud_layer.queue_redraw()
		return

	if autoplay and state == State.LEVEL_CLEAR and fmod(time, 2.0) < delta:
		_advance()
	if autoplay and (state == State.PLAYING or state == State.READY):
		if state == State.READY and fmod(time, 1.5) < delta:
			_launch()
		elif mp and fmod(time, 1.5) < delta:
			_release_stuck(0)
		var low: float = -1.0
		for bl in balls:
			if bl.pos.y > low and bl.vel.y >= 0.0:
				low = bl.pos.y
				paddle_x = move_toward(paddle_x, bl.pos.x + 20.0 * sin(time), 900.0 * delta)
	if state == State.PLAYING or state == State.READY:
		var axis := Input.get_axis("ui_left", "ui_right")
		if axis != 0.0:
			paddle_x += axis * KEY_SPEED * delta * (0.35 if pp[0].t.numb > 0.0 else 1.0)
		_update_paddle_size(delta)

	if state == State.READY:
		if mp:
			for b in balls:
				b.pos = Vector2(_px(b.owner) + b.off, PADDLE_Y - BALL_R)
		else:
			balls[0].pos = Vector2(paddle_x, PADDLE_Y - BALL_R - 1.0)
			balls[0].trail.clear()
	elif state == State.PLAYING:
		for k in timers:
			timers[k] = maxf(0.0, timers[k] - delta)
		for who in _paddle_ids():
			var p: Dictionary = pp[who]
			for k in p.t:
				p.t[k] = maxf(0.0, p.t[k] - delta)
			p.inv = maxf(0.0, p.inv - delta)
			if p.t.laser <= 0.0:
				p.laser = 0  # acabou o laser temporário (o canhão permanente continua)
			if p.t.magnet <= 0.0:
				_release_stuck(who, false)
		var ball_dt := delta * (0.6 if timers.slow > 0.0 else 1.0) * (SPEED_MULT if timers.speed > 0.0 else 1.0) * (1.6 if timers.chaos > 0.0 else 1.0)
		_update_balls(ball_dt)
		_update_powerups(delta)
		_update_life_item(delta)
		_update_lasers(delta)
		_update_enemies(delta)
		if state == State.PLAYING:
			ships.update(delta)
		if boss != null and state == State.PLAYING:
			boss.update(delta)
		_check_clear()
	if mp:
		net.send_frame()

	queue_redraw()
	bg_layer.queue_redraw()
	fx_layer.queue_redraw()
	hud_layer.queue_redraw()


## Troca a trilha com fade: música do chefe durante a luta, principal no resto.
func _update_music(delta: float) -> void:
	var want := "boss" if boss != null and not boss.done and state != State.TITLE and state != State.GAME_OVER else "main"
	if not music_streams.has(want):
		want = music_cur
	if want == "boss" and music_cur != "boss":
		# entrada do chefe: troca imediata, começando 10 s antes do drop e subindo do silêncio
		music_cur = "boss"
		music_fade = 0.0
		music_player.stream = music_streams.boss
		music_player.play(BOSS_MUSIC_START)
		music_player.stream_paused = not opt.music
	elif want != music_cur:
		music_fade = move_toward(music_fade, 0.0, delta * 2.0)
		if music_fade <= 0.0:
			music_cur = want
			music_player.stream = music_streams[want]
			music_player.play()
			music_player.stream_paused = not opt.music
	else:
		music_fade = move_toward(music_fade, 1.0, delta / (BOSS_MUSIC_FADE if music_cur == "boss" else 0.8))
	if music_player.playing:
		var target_db := MUSIC_DB + _vol_db(opt.music_vol) - (14.0 if state == State.PAUSED else 0.0)
		target_db += linear_to_db(maxf(music_fade, 0.001))
		music_player.volume_db = target_db


## Ajusta o layout à tela: largura fixa (720), altura acompanha o aparelho.
## HUD preso no topo (abaixo do notch), raquete/escudo/vidas presos no rodapé.
func _update_layout(vp: Vector2) -> void:
	var new_h := maxf(BASE_H, vp.y)
	var st := 0.0
	var sb := 0.0
	if OS.has_feature("mobile"):
		var win := Vector2(DisplayServer.window_get_size())
		var safe := DisplayServer.get_display_safe_area()
		if win.y > 0.0:
			var k := vp.y / win.y
			st = maxf(0.0, safe.position.y * k)
			sb = maxf(0.0, (win.y - safe.end.y) * k)
	base_offset = Vector2(floorf((vp.x - W) / 2.0), floorf((vp.y - new_h) / 2.0))
	if new_h == H and st == safe_top and sb == safe_bottom:
		return
	var dy_paddle := (new_h - sb - 180.0) - PADDLE_Y
	H = new_h
	safe_top = st
	safe_bottom = sb
	TOP = 128.0 + safe_top
	BRICK_TOP = TOP + 72.0
	PADDLE_Y = H - safe_bottom - 180.0
	SHIELD_Y = PADDLE_Y + 80.0
	# mantém bolas presas acompanhando a raquete
	for b in balls:
		if b.stuck or state == State.READY:
			b.pos.y += dy_paddle


func _update_paddle_size(delta: float) -> void:
	# expansão em degraus, perene até perder a bola; a largura anima devagar
	for p in pp:
		var target_w: float = PADDLE_W_BASE + p.expand * (PADDLE_STEP if p.expand > 0 else PADDLE_SHRINK_STEP)
		p.w = move_toward(p.w, target_w, PADDLE_GROW_SPEED * delta)
	_clamp_paddle()


func _update_balls(delta: float) -> void:
	for ball in balls:
		if ball.stuck:
			ball.pos = Vector2(_px(ball.owner) + ball.off, PADDLE_Y - BALL_R)
			ball.trail.clear()
			continue
		var dist: float = ball.vel.length() * delta
		var steps := maxi(1, ceili(dist / (BALL_R * 0.5)))
		var dt := delta / steps
		for i in steps:
			ball.pos += ball.vel * dt
			_collide_walls(ball)
			_collide_paddle(ball)
			if ball.stuck:
				break
			_collide_shield(ball)
			_collide_enemies(ball)
			if ships.collide_ball(ball):
				continue
			if boss != null and boss.collide_ball(ball):
				continue
			if _collide_bricks(ball):
				break
		ball.trail.push_front(ball.pos)
		if ball.trail.size() > TRAIL_LEN:
			ball.trail.pop_back()

	balls = balls.filter(func(b): return b.pos.y < H + BALL_R * 2.0)
	if balls.is_empty():
		_lose_life()


func _check_clear() -> void:
	if state != State.PLAYING:
		return
	if boss != null:
		if not boss.done:
			return
	elif bricks.any(func(b): return b.hp > 0):
		return
	state = State.LEVEL_CLEAR
	ships.clear_all()
	enemies.clear()
	portals.clear()
	var bonus := 250 * lives
	score += bonus
	_popup(Vector2(W / 2.0, H * 0.5), T("BÔNUS +%d") % bonus, Color("ffd166"))
	_save_best()
	_play("clear")
	for i in 6:
		_anim("impact", Vector2(randf_range(120, 600), randf_range(260, 620)), 200.0, 0.7)


func _collide_walls(ball: Dictionary) -> void:
	if ball.pos.x < SIDE + BALL_R:
		ball.pos.x = SIDE + BALL_R
		ball.vel.x = absf(ball.vel.x)
		_play("wall")
	elif ball.pos.x > W - SIDE - BALL_R:
		ball.pos.x = W - SIDE - BALL_R
		ball.vel.x = -absf(ball.vel.x)
		_play("wall")
	if ball.pos.y < TOP + BALL_R:
		ball.pos.y = TOP + BALL_R
		ball.vel.y = absf(ball.vel.y)
		_play("wall")


func _collide_paddle(ball: Dictionary) -> void:
	if ball.vel.y <= 0.0:
		return
	var who := -1
	for w in _paddle_ids():
		if _circle_hits_rect(ball.pos, BALL_R, _paddle_rect(w)):
			who = w
			break
	if who < 0:
		return
	if ball.pos.y > PADDLE_Y + PADDLE_H * 0.5:
		return
	var px := _px(who)
	ball.owner = who
	combo = 0
	var speed := minf(ball.vel.length() * 1.015, BALL_SPEED_MAX)
	if pp[who].t.magnet > 0.0:
		# ímã (de quem rebateu): a bola gruda até o jogador soltar o dedo
		ball.stuck = true
		ball.speed = speed
		ball.off = clampf(ball.pos.x - px, -_pw(who) / 2.0 + BALL_R, _pw(who) / 2.0 - BALL_R)
		ball.vel = Vector2.ZERO
		ball.pos = Vector2(px + ball.off, PADDLE_Y - BALL_R)
		_anim("ring", ball.pos, 50.0, 0.3)
		_play("magnet")
		return
	ball.vel = _paddle_bounce_dir(ball.pos.x, who) * speed
	ball.pos.y = PADDLE_Y - BALL_R
	_flash("fx_spark_blue", Vector2(ball.pos.x, PADDLE_Y), 70.0, 0.25)
	_play("paddle")


func _paddle_bounce_dir(x: float, who := 0) -> Vector2:
	var offset := clampf((x - _px(who)) / (_pw(who) / 2.0), -1.0, 1.0)
	var angle := offset * deg_to_rad(62.0)
	return Vector2(sin(angle), -cos(angle))


## who = -1 solta todas; with_hold = false mantém as bolas iniciais do multijogador presas.
func _release_stuck(who := -1, with_hold := true) -> void:
	var any := false
	for ball in balls:
		if ball.stuck and (who < 0 or ball.owner == who) and (with_hold or not ball.hold):
			ball.stuck = false
			ball.hold = false
			var speed: float = ball.speed if ball.speed > 0.0 else _ball_speed()
			ball.vel = _paddle_bounce_dir(ball.pos.x, ball.owner) * speed
			if ball.off == 0.0 and ball.vel.x == 0.0:
				ball.vel = Vector2(randf_range(-0.4, 0.4), -1.0).normalized() * speed
			any = true
	if any:
		_play("launch")


func _collide_shield(ball: Dictionary) -> void:
	if not shield or ball.vel.y <= 0.0 or ball.pos.y + BALL_R < SHIELD_Y:
		return
	ball.pos.y = SHIELD_Y - BALL_R
	ball.vel.y = -absf(ball.vel.y)
	shield = false
	shake = 6.0
	_anim("dome_hit", Vector2(W / 2.0, SHIELD_Y), 0.0, 0.6, Vector2(W - 2 * SIDE, 90))
	_play("shield")


func _collide_bricks(ball: Dictionary) -> bool:
	for brick in bricks:
		var rect: Rect2 = brick.rect
		if not _circle_hits_rect(ball.pos, BALL_R, rect):
			continue
		# bola de fogo atravessa blocos comuns (blindados e metal ainda rebatem)
		if timers.fire > 0.0 and brick.hp > 0 and brick.type != "A":
			_hit_brick(brick, "fire")
			return true
		var c := rect.get_center()
		var ox := (rect.size.x / 2.0 + BALL_R) - absf(ball.pos.x - c.x)
		var oy := (rect.size.y / 2.0 + BALL_R) - absf(ball.pos.y - c.y)
		if ox < oy:
			var sx := signf(ball.pos.x - c.x)
			ball.pos.x += ox * sx
			ball.vel.x = absf(ball.vel.x) * sx
		else:
			var sy := signf(ball.pos.y - c.y)
			ball.pos.y += oy * sy
			ball.vel.y = absf(ball.vel.y) * sy
		_fix_angle(ball)
		_hit_brick(brick, "fire" if timers.fire > 0.0 else "ball")
		return true
	return false


func _fix_angle(ball: Dictionary) -> void:
	var speed: float = ball.vel.length()
	var min_vy := speed * 0.3
	if absf(ball.vel.y) < min_vy:
		var sy := signf(ball.vel.y) if ball.vel.y != 0.0 else 1.0
		ball.vel.y = min_vy * sy
		ball.vel = ball.vel.normalized() * speed


func _hit_brick(brick: Dictionary, source: String) -> void:
	brick.flash = 1.0
	var rect: Rect2 = brick.rect
	var center := rect.get_center()
	var info: Dictionary = BRICK_TYPES[brick.type]
	if brick.hp < 0:
		_anim("impact", center, 55.0, 0.2)
		_play("metal")
		return

	var dmg := 1
	if brick.type == "A":
		if source == "laser":
			# blindado: laser só arranha a blindagem
			brick.chip += 1
			if brick.chip < ARMOR_LASER_CHIPS:
				brick.flash = 0.4
				_anim("impact", center + Vector2(randf_range(-20, 20), 10), 36.0, 0.15)
				_play("metal", 1.3)
				return
			brick.chip = 0
		elif source == "fire":
			dmg = 2
		elif source == "plasma":
			dmg = 3
	elif source == "fire" or source == "plasma":
		dmg = brick.hp
	brick.hp -= dmg

	if brick.hp > 0:
		_anim("impact", center, 70.0 if brick.type != "A" else 90.0, 0.25)
		_spawn_particles(center, info.color, 6, 160.0)
		_play("metal" if brick.type == "A" else "hit")
		if brick.type == "A":
			shake = maxf(shake, 2.0)
		return

	combo += 1
	var mult := 1 + combo / 4
	var base_pts: int = 150 if brick.type == "A" else 10 * brick.max_hp
	var pts: int = base_pts * mult * (2 if timers.speed > 0.0 else 1)
	score += pts
	_popup(center, "+%d" % pts if mult == 1 else "+%d x%d" % [pts, mult], info.color.lightened(0.4))
	match brick.type:
		"A":
			_anim("expl_l", center, 190.0, 0.6)
			shake = maxf(shake, 9.0)
			_play("boom")
		"S":
			_anim("expl_m", center, 140.0, 0.5)
			shake = maxf(shake, 5.0)
		_:
			if info.fx == "orange":
				_anim("expl_s", center, 100.0, 0.4)
			else:
				_anim("impact", center, 115.0, 0.4)
			shake = maxf(shake, 3.0)
	_spawn_particles(center, info.color, 18, 380.0)
	bricks.erase(brick)
	_play("break", 1.0 + 0.04 * mini(combo, 12))
	if randf() < POWERUP_CHANCE:
		powerups.append({"pos": center, "kind": _random_powerup(false), "t": 0.0})


func _random_powerup(exclude_special: bool) -> String:
	var total := 0
	for k in POWERUPS:
		if not _powerup_allowed(k, exclude_special):
			continue
		total += POWERUPS[k].weight
	var r := randi() % total
	for k in POWERUPS:
		if not _powerup_allowed(k, exclude_special):
			continue
		r -= POWERUPS[k].weight
		if r < 0:
			return k
	return "expand"


func _powerup_allowed(k: String, exclude_special: bool) -> bool:
	if exclude_special and (k == "mystery" or k == "skull" or k == "chaos" or k == "numb"):
		return false
	if k == "gun" and (level < 3 or _paddle_ids().all(func(w): return pp[w].perm)):  # canhão perene só a partir do nível 4
		return false
	if k == "plasma" and level < 1:  # canhão de plasma a partir do nível 2
		return false
	if k == "expand" and _paddle_ids().all(func(w): return pp[w].expand >= EXPAND_MAX):
		return false
	return true


func _lose_life() -> void:
	if autoplay:  # depuração: invencível
		if boss != null:
			boss.on_life_lost()
		_reset_ball()
		return
	# perdeu a bola (caiu ou foi atingido): gasta uma bola extra
	balls_left -= 1
	shake = 14.0
	if opt.vibe:
		Input.vibrate_handheld(120)
	if mp:
		net.fx_out.append(["vibe"])
	_play("lose")
	_anim("expl_l", Vector2(paddle_x, PADDLE_Y), 260.0, 0.7)
	if boss != null:
		boss.on_life_lost()
	if balls_left > 0:
		# continua a mesma fase, com os blocos que restam
		_reset_ball()
		_popup(Vector2(W / 2.0, H * 0.5), T("BOLA PERDIDA"), Color("ff8fa3"))
		return
	# acabaram as bolas: gasta uma vida (continue) e recomeça a fase
	lives -= 1
	if lives <= 0:
		state = State.GAME_OVER
		enemies.clear()
		portals.clear()
		_record_score()
		return
	balls_left = BALLS_PER_LIFE
	_load_level(false, true)
	_popup(Vector2(W / 2.0, H * 0.45), T("-1 VIDA · FASE REINICIADA"), Color("ffd166"))


## Jogador atingido por inimigo (tiro, raio ou plasma): primeiro perde um poder (regressivo)
## e fica alguns instantes invulnerável; só perde a bola quando não tem mais poder nenhum.
## Retorna true se perdeu a bola.
func _player_hit(who: int) -> bool:
	var p: Dictionary = pp[who]
	if p.inv > 0.0:
		return false
	var lost := _downgrade(who)
	if lost == "":
		_lose_life()
		return true
	p.inv = HIT_GRACE
	shake = maxf(shake, 9.0)
	if opt.vibe and who == _me():
		Input.vibrate_handheld(80)
	if mp and who == 1:
		net.fx_out.append(["vibe"])
	_anim("expl_m", Vector2(_px(who), PADDLE_Y), 150.0, 0.45)
	_popup(Vector2(_px(who), PADDLE_Y - 60), lost, Color("ff8fa3"))
	_play("lose", 1.5)
	return false


## Tira o poder mais forte do jogador, um degrau por hit:
## plasma → laser temporário (um nível por vez) → canhão permanente → raquete expandida.
## Retorna o aviso a mostrar, ou "" se não havia poder para perder.
func _downgrade(who: int) -> String:
	var p: Dictionary = pp[who]
	if p.t.plasma > 0.0:
		p.t.plasma = 0.0
		return T("PLASMA PERDIDO")
	if p.laser > 0:
		var base := 1 if p.perm else 0
		p.laser -= 1
		if p.laser <= base:
			p.laser = 0
			p.t.laser = 0.0
			return T("CANHÃO PERMANENTE") if p.perm else T("LASER PERDIDO")
		return [T("LASER"), T("LASER"), T("LASER DUPLO+"), T("LASER TRIPLO")][p.laser]
	if p.perm:
		p.perm = false
		return T("CANHÃO PERDIDO")
	if p.expand > 0:
		p.expand -= 1
		return T("RAQUETE MENOR")
	return ""


# ================================================================ power-ups

## Uma vez por fase desce um item de vida (no máximo 1 vida pega por fase).
func _update_life_item(delta: float) -> void:
	if life_offered or life_taken.has(_life_key()) or lives >= MAX_LIVES:
		return
	life_cd -= delta
	if life_cd > 0.0:
		return
	life_offered = true
	var at := Vector2(randf_range(90.0, W - 90.0), TOP + 40.0)
	powerups.append({"pos": at, "kind": "life", "t": 0.0})
	_anim("plus", at, 90.0, 0.6)


func _update_powerups(delta: float) -> void:
	var keep: Array = []
	for p in powerups:
		p.pos.y += POWERUP_FALL * delta
		p.t += delta
		var r := Rect2(p.pos - Vector2.ONE * POWERUP_SIZE * 0.4, Vector2.ONE * POWERUP_SIZE * 0.8)
		var who := -1
		for w in _paddle_ids():
			if _paddle_rect(w).grow(4.0).intersects(r):
				who = w
				break
		if who >= 0:
			_apply_powerup(p.kind, p.pos, who)
		elif p.pos.y < H + POWERUP_SIZE:
			keep.append(p)
	powerups = keep


func _apply_powerup(kind: String, at: Vector2, who := 0) -> void:
	if kind == "mystery":
		kind = _random_powerup(true)
	var col: Color = POWERUPS[kind].color
	var me: Dictionary = pp[who]  # upgrades e downgrades valem só para quem pegou
	var above := Vector2(_px(who), PADDLE_Y - 50)
	_anim("ring", Vector2(at.x, PADDLE_Y), 110.0, 0.35)
	score += 25
	match kind:
		"expand":
			me.expand = mini(me.expand + 1, EXPAND_MAX)
			var mult: float = (PADDLE_W_BASE + maxi(me.expand, 0) * PADDLE_STEP) / PADDLE_W_BASE
			_popup(at, (T("RAQUETE %sx") % String.num(mult, 1)) + (T(" (MÁX)") if me.expand >= EXPAND_MAX else "") if me.expand > 0 else T("EXPANDIR"), col)
			_anim("chevron", above, 56.0, 0.7, Vector2.ZERO, Vector2(0, -90))
		"skull":
			me.expand = maxi(me.expand - 1, EXPAND_MIN)
			_popup(at, T("ENCOLHER"), col)
			_anim("expl_s", at, 90.0, 0.4)
			_play("lose", 1.6)
			return
		"speed":
			timers.speed = TIMER_MAX.speed
			timers.slow = 0.0
			_popup(at, T("TURBO! PONTOS x2"), col)
			_anim("expl_s", above, 90.0, 0.35)
		"chaos":
			timers.chaos = TIMER_MAX.chaos
			timers.slow = 0.0
			_popup(at, T("BOLA DESCONTROLADA!"), col)
			_anim("expl_s", above, 90.0, 0.35)
			_play("lose", 1.4)
			return
		"numb":
			me.t.numb = TIMER_MAX.numb
			_popup(at, T("RAQUETE CONGELADA!"), col)
			_anim("freeze", above, 120.0, 0.6)
			_play("lose", 1.8)
			return
		"slow":
			timers.slow = TIMER_MAX.slow
			timers.speed = 0.0
			timers.chaos = 0.0
			_popup(at, T("CÂMERA LENTA"), col)
			_anim("freeze", above, 120.0, 0.6)
		"gun":
			me.perm = true
			_popup(at, T("CANHÃO PERMANENTE"), col)
			_anim("expl_s", above, 80.0, 0.35)
		"laser":
			# com o canhão permanente o primeiro laser já vem duplo (como antes)
			me.laser = mini(maxi(me.laser, 1 if me.perm else 0) + 1, 3)
			me.t.laser = TIMER_MAX.laser
			var names := ["", T("LASER"), T("LASER DUPLO+"), T("LASER TRIPLO")]
			_popup(at, names[me.laser], col)
			_anim("expl_s", above, 70.0, 0.3)
		"plasma":
			me.t.plasma = TIMER_MAX.plasma
			me.pcd = 0.0
			_popup(at, T("CANHÃO DE PLASMA"), col)
			_anim("expl_m", above, 120.0, 0.4)
		"fire":
			timers.fire = TIMER_MAX.fire
			_popup(at, T("BOLA DE FOGO"), col)
			_anim("expl_m", above, 110.0, 0.4)
		"magnet":
			me.t.magnet = TIMER_MAX.magnet
			_popup(at, T("ÍMÃ"), col)
			_anim("ring", above, 140.0, 0.5)
		"shield":
			shield = true
			_popup(at, T("ESCUDO"), col)
			_anim("dome", Vector2(W / 2.0, SHIELD_Y), 0.0, 0.6, Vector2(W - 2 * SIDE, 90))
		"life":
			lives = mini(lives + 1, MAX_LIVES)
			life_taken[_life_key()] = true
			_popup(at, T("+1 VIDA"), col)
			_anim("plus", above, 110.0, 0.7)
		"multi":
			var extra: Array = []
			for b in balls:
				var v: Vector2 = b.vel if not b.stuck else Vector2(0, -1) * maxf(b.speed, _ball_speed())
				for a in [-0.35, 0.35]:
					if balls.size() + extra.size() >= MAX_BALLS:
						break
					var nb := _new_ball(b.pos + Vector2(0, -2), v.rotated(a))
					nb.owner = b.owner
					extra.append(nb)
				_anim("mball", b.pos, 90.0, 0.45)
			balls.append_array(extra)
			_popup(at, T("MULTIBOLA"), col)
	_play("power")


func _update_lasers(delta: float) -> void:
	var fired := false
	for who in _paddle_ids():
		var p: Dictionary = pp[who]
		var x := _px(who)
		# laser temporário (azul/roxo/vermelho por nível) ou canhão permanente (verde com halo dourado)
		p.cd -= delta
		if (p.laser > 0 or p.perm) and p.cd <= 0.0:
			var dx := _pw(who) / 2.0 - 16.0
			var guns := [-dx, dx]
			var tex_name := "bolt_green"
			var kind := "perm"
			if p.laser > 0:
				p.cd = LASER_RATES[p.laser - 1]
				tex_name = LASER_BOLTS[p.laser - 1]
				kind = "laser"
				if p.laser >= 3:
					guns.append(0.0)
			else:
				p.cd = PERM_RATE
			for gx in guns:
				var at := Vector2(x + gx, PADDLE_Y - 6)
				bolts.append({"pos": at, "tex": tex_name, "k": kind})
				_flash("muzzle" if kind == "laser" else "fx_spark_orange", at + Vector2(0, -6), 44.0, 0.1, false)
			fired = true
		# canhão de plasma: esfera pesada no centro da raquete, atravessa blocos
		p.pcd -= delta
		if p.t.plasma > 0.0 and p.pcd <= 0.0:
			p.pcd = PLASMA_RATE
			var at := Vector2(x, PADDLE_Y - 16)
			bolts.append({"pos": at, "tex": "plasma", "k": "plasma", "n": PLASMA_PIERCE})
			_anim("ring", at, 70.0, 0.2)
			_play("laser", 0.55)
	if fired:
		_play("laser")
	var keep: Array = []
	for bolt in bolts:
		if bolt.get("k", "") == "plasma":
			if _move_plasma(bolt, delta):
				keep.append(bolt)
			continue
		bolt.pos.y -= LASER_SPEED * delta
		var r := Rect2(bolt.pos - Vector2(4, 16), Vector2(8, 32))
		var hit := false
		for e in enemies:
			if r.grow(ENEMY_R).has_point(e.pos):
				_kill_enemy(e)
				hit = true
				break
		if not hit and ships.laser_hit(r):
			hit = true
		if not hit and boss != null and boss.laser_hit(r):
			hit = true
		if not hit:
			for brick in bricks:
				if r.intersects(brick.rect):
					_hit_brick(brick, "laser")
					hit = true
					break
		if hit:
			_anim("impact", bolt.pos, 44.0, 0.15)
		elif bolt.pos.y > TOP:
			keep.append(bolt)
	bolts = keep
	enemies = enemies.filter(func(e): return not e.has("dead"))


## Tiro de plasma: dano alto, destrói inimigos no caminho e atravessa até PLASMA_PIERCE blocos.
## Para no metal, em blocos que sobrevivem ao impacto e em naves/chefe. Retorna false quando acaba.
func _move_plasma(bolt: Dictionary, delta: float) -> bool:
	bolt.pos.y -= PLASMA_SPEED * delta
	var r := Rect2(bolt.pos - Vector2(14, 14), Vector2(28, 28))
	for e in enemies:
		if not e.has("dead") and r.grow(ENEMY_R).has_point(e.pos):
			_kill_enemy(e)
	if ships.laser_hit(r, PLASMA_BOSS_MULT) or (boss != null and boss.laser_hit(r, PLASMA_BOSS_MULT)):
		_anim("expl_m", bolt.pos, 110.0, 0.35)
		return false
	for brick in bricks.duplicate():
		if not r.intersects(brick.rect):
			continue
		_hit_brick(brick, "plasma")
		if bricks.has(brick):  # metal ou blindado que aguentou: o plasma se desfaz
			_anim("expl_m", bolt.pos, 110.0, 0.35)
			return false
		bolt.n -= 1
		if bolt.n <= 0:
			_anim("expl_m", bolt.pos, 110.0, 0.35)
			return false
	return bolt.pos.y > TOP


# ================================================================ inimigos

func _enemy_interval() -> float:
	return maxf(9.0, 18.0 - level * 0.3) + randf_range(-2.0, 2.0)


func _update_enemies(delta: float) -> void:
	# inimigos aparecem a partir do nível 2, saindo de portais
	if level >= 9 and boss == null:
		enemy_cd -= delta
		var max_enemies := 1 if level < 20 else 2
		if enemy_cd <= 0.0 and enemies.size() + portals.size() < max_enemies:
			enemy_cd = _enemy_interval()
			var lowest := BRICK_TOP
			for b in bricks:
				lowest = maxf(lowest, b.rect.end.y)
			var y := minf(lowest + randf_range(50.0, 130.0), PADDLE_Y - 340.0)
			portals.append({"pos": Vector2(randf_range(90.0, W - 90.0), y), "t": 0.0, "spawned": false})
			_play("warp")

	for p in portals:
		p.t += delta
		if p.t >= 0.55 and not p.spawned:
			p.spawned = true
			var spd := 150.0 + 12.0 * level
			enemies.append({"pos": p.pos, "vel": Vector2(randf_range(-90, 90), spd), "t": 0.0})
	portals = portals.filter(func(p): return p.t < 1.1)

	for e in enemies:
		e.t += delta
		# persegue levemente a raquete
		e.vel.x = clampf(e.vel.x + signf(_aim_x() - e.pos.x) * 70.0 * delta, -160.0, 160.0)
		e.pos += e.vel * delta
		if e.pos.x < SIDE + ENEMY_R or e.pos.x > W - SIDE - ENEMY_R:
			e.vel.x = -e.vel.x
			e.pos.x = clampf(e.pos.x, SIDE + ENEMY_R, W - SIDE - ENEMY_R)
		var hit_who := _paddle_at(e.pos, ENEMY_R * 0.85)
		if hit_who >= 0:
			e.dead = true
			_anim("expl_l", e.pos, 220.0, 0.6)
			if _player_hit(hit_who):
				return
	enemies = enemies.filter(func(e): return not e.has("dead") and e.pos.y < H + 40.0)


func _collide_enemies(ball: Dictionary) -> void:
	for e in enemies:
		if e.has("dead"):
			continue
		var d: Vector2 = ball.pos - e.pos
		if d.length() < BALL_R + ENEMY_R:
			var n := d.normalized() if d.length() > 0.01 else Vector2.UP
			ball.vel = ball.vel.bounce(n) if ball.vel.dot(n) < 0.0 else ball.vel
			_fix_angle(ball)
			_kill_enemy(e)
	enemies = enemies.filter(func(e): return not e.has("dead"))


func _kill_enemy(e: Dictionary) -> void:
	e.dead = true
	score += 100
	_popup(e.pos, "+100", Color("ff4d9d"))
	_anim("expl_m", e.pos, 130.0, 0.5)
	shake = maxf(shake, 5.0)
	_play("boom", 1.3)


# ================================================================ efeitos

func _flash(tex_name: String, at: Vector2, size: float, life: float, rotate := true) -> void:
	if fx_mute:
		return
	if mp and net.role == "host":
		net.fx_out.append(["flash", tex_name, at, size, life, rotate])
	flashes.append({"tex": tex_name, "pos": at, "size": size, "life": life, "max_life": life,
		"rot": randf() * TAU if rotate else 0.0})


## Animação por quadros (prefix_0, prefix_1, ...). size = largura; ou box para tamanho exato.
func _anim(prefix: String, at: Vector2, size: float, life: float, box := Vector2.ZERO, vel := Vector2.ZERO) -> void:
	if fx_mute:
		return
	if mp and net.role == "host":
		net.fx_out.append(["anim", prefix, at, size, life, box, vel])
	var frames: Array = []
	var i := 0
	while tex.has("%s_%d" % [prefix, i]):
		frames.append("%s_%d" % [prefix, i])
		i += 1
	if frames.is_empty():
		return
	anims.append({"frames": frames, "pos": at, "size": size, "box": box, "life": life,
		"max_life": life, "vel": vel})


func _popup(at: Vector2, text: String, color: Color) -> void:
	if fx_mute:
		return
	if mp and net.role == "host":
		net.fx_out.append(["popup", at, text, color])
	popups.append({"pos": at, "text": text, "life": 1.0, "color": color})


func _spawn_particles(at: Vector2, color: Color, count: int, speed: float) -> void:
	if fx_mute:
		return
	if mp and net.role == "host":
		net.fx_out.append(["parts", at, color, count, speed])
	for i in count:
		var life := randf_range(0.35, 0.9)
		particles.append({
			"pos": at,
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(speed * 0.25, speed),
			"life": life, "max_life": life, "color": color,
			"size": randf_range(6.0, 16.0),
		})


func _update_fx(delta: float) -> void:
	for p in particles:
		p.life -= delta
		p.vel *= 0.97
		p.vel.y += 500.0 * delta
		p.pos += p.vel * delta
	particles = particles.filter(func(p): return p.life > 0.0)
	for f in flashes:
		f.life -= delta
	flashes = flashes.filter(func(f): return f.life > 0.0)
	for a in anims:
		a.life -= delta
		a.pos += a.vel * delta
	anims = anims.filter(func(a): return a.life > 0.0)
	for p in popups:
		p.life -= delta * 1.1
		p.pos.y -= 60.0 * delta
	popups = popups.filter(func(p): return p.life > 0.0)


# ================================================================ utilidades

func _paddle_rect(who := 0) -> Rect2:
	return Rect2(_px(who) - _pw(who) / 2.0, PADDLE_Y, _pw(who), PADDLE_H)


func _circle_hits_rect(p: Vector2, r: float, rect: Rect2) -> bool:
	var closest := Vector2(
		clampf(p.x, rect.position.x, rect.end.x),
		clampf(p.y, rect.position.y, rect.end.y))
	return p.distance_squared_to(closest) <= r * r


func _brick_tex(brick: Dictionary) -> Texture2D:
	match brick.type:
		"S":
			return tex[STONE_STAGES[clampi(brick.hp - 1, 0, 2)]]
		"A":
			var dmg: float = 1.0 - float(brick.hp) / brick.max_hp
			return tex[ARMOR_STAGES[clampi(int(dmg * 4.0), 0, 3)]]
	return tex[BRICK_TYPES[brick.type].tex]


func _paddle_tex(who := 0) -> Texture2D:
	var p: Dictionary = pp[who]
	if p.t.plasma > 0.0:
		return tex.paddle_purple
	if p.laser > 0:
		return tex.paddle_red
	if timers.fire > 0.0:
		return tex.paddle_orange
	if p.perm or p.expand > 0:
		return tex.paddle_gold
	if timers.slow > 0.0:
		return tex.paddle_purple
	return tex.paddle_silver


func _ball_tex() -> Texture2D:
	if timers.fire > 0.0:
		return tex.ball_fire
	if timers.slow > 0.0:
		return tex.ball_energy
	return tex.ball_glass


func _ball_color() -> Color:
	if timers.fire > 0.0:
		return Color("ff7b00")
	if timers.slow > 0.0:
		return Color("4895ef")
	return Color("4cc9f0")


func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") == OK:
		best = cfg.get_value("score", "best", 0)
		best_rush = cfg.get_value("score", "best_rush", 0)
		top_scores = cfg.get_value("score", "top", [])
		reach = cfg.get_value("progress", "stage", 0)
		for k in opt:
			opt[k] = cfg.get_value("options", k, opt[k])


## Salva recorde, placar e opções.
func _save_best() -> void:
	if boss_rush:
		best_rush = maxi(best_rush, score)
	else:
		best = maxi(best, score)
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", best)
	cfg.set_value("score", "best_rush", best_rush)
	cfg.set_value("score", "top", top_scores)
	cfg.set_value("progress", "stage", reach)
	for k in opt:
		cfg.set_value("options", k, opt[k])
	cfg.save("user://save.cfg")


func _cur_best() -> int:
	return best_rush if boss_rush else best


func _record_score() -> void:
	last_rank = -1
	if score > 0 and not boss_rush:
		top_scores.append(score)
		top_scores.sort()
		top_scores.reverse()
		top_scores = top_scores.slice(0, 5)
		last_rank = top_scores.find(score)
	_save_best()


func _apply_options() -> void:
	if music_player and music_player.stream:
		music_player.stream_paused = not opt.music


# ================================================================ som (sintetizado)

func _build_sounds() -> void:
	sfx = {
		"paddle": _tone(330.0, 0.08, 0.35, "sweep_up"),
		"wall": _tone(220.0, 0.04, 0.18, "square"),
		"hit": _tone(660.0, 0.05, 0.25, "square"),
		"metal": _tone(1400.0, 0.1, 0.18, "square"),
		"break": _tone(880.0, 0.12, 0.3, "sweep_down"),
		"boom": _tone(160.0, 0.35, 0.45, "sweep_down"),
		"power": _tone(520.0, 0.3, 0.35, "sweep_up"),
		"launch": _tone(300.0, 0.15, 0.3, "sweep_up"),
		"lose": _tone(380.0, 0.6, 0.4, "sweep_down"),
		"clear": _tone(440.0, 0.8, 0.35, "sweep_up"),
		"laser": _tone(1600.0, 0.08, 0.15, "sweep_down"),
		"shield": _tone(260.0, 0.35, 0.35, "sweep_up"),
		"magnet": _tone(180.0, 0.12, 0.35, "square"),
		"warp": _tone(120.0, 0.5, 0.3, "sweep_up"),
		"boss_alarm": _tone(300.0, 0.8, 0.4, "square"),
		"boss_charge": _tone(150.0, 1.2, 0.35, "sweep_up"),
		"boss_beam": _tone(90.0, 0.9, 0.45, "sweep_down"),
		"boss_shot": _tone(500.0, 0.12, 0.25, "sweep_down"),
		"boss_shield": _tone(220.0, 0.5, 0.3, "sweep_up"),
		"boss_explode": _tone(70.0, 1.5, 0.5, "sweep_down"),
	}
	# áudio gerado pela ElevenLabs (tools/generate_audio.py) substitui o sintetizado
	for k in sfx.keys():
		var path := "res://assets/audio/sfx/%s.ogg" % k
		if ResourceLoader.exists(path):
			sfx[k] = load(path)
	for i in 16:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		players.append(pl)

	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	for k in ["main", "boss"]:
		var path: String = MUSIC_PATH if k == "main" else BOSS_MUSIC_PATH
		if ResourceLoader.exists(path):
			var music: AudioStream = load(path)
			if music is AudioStreamMP3:
				(music as AudioStreamMP3).loop = true
				if k == "boss":
					(music as AudioStreamMP3).loop_offset = BOSS_MUSIC_START
			music_streams[k] = music
	if music_streams.has("main"):
		music_player.stream = music_streams.main
		music_player.volume_db = MUSIC_DB
		music_player.play()


func _tone(freq: float, dur: float, vol: float, kind: String) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var f := freq
		if kind == "sweep_up":
			f = freq * (1.0 + t * 1.5)
		elif kind == "sweep_down":
			f = freq * (1.0 - t * 0.6)
		phase += TAU * f / rate
		var s := sin(phase) * 0.7 + sin(phase * 2.0) * 0.3
		if kind == "square" or kind == "sweep_down":
			s = 0.55 if sin(phase) >= 0.0 else -0.55
		var env := pow(1.0 - t, 1.6) * minf(1.0, i / 60.0)
		data.encode_s16(i * 2, int(clampf(s * env * vol, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _play(snd: String, pitch := 1.0) -> void:
	if fx_mute:
		return
	if mp and net.role == "host":
		net.fx_out.append(["play", snd, pitch])
	if not opt.sfx:
		return
	var pl := players[player_idx]
	player_idx = (player_idx + 1) % players.size()
	pl.stream = sfx[snd]
	pl.pitch_scale = pitch * randf_range(0.97, 1.03)
	pl.volume_db = SFX_DB.get(snd, 0.0) + _vol_db(opt.sfx_vol)
	pl.play()


# ================================================================ desenho

func _draw_3slice(ci: CanvasItem, t: Texture2D, rect: Rect2, cap_frac: float, mod := Color.WHITE) -> void:
	var ts := t.get_size()
	var cap_src := ts.x * cap_frac
	var cap_dst := minf(cap_src * rect.size.y / ts.y, rect.size.x / 2.0)
	ci.draw_texture_rect_region(t, Rect2(rect.position, Vector2(cap_dst, rect.size.y)),
		Rect2(0, 0, cap_src, ts.y), mod)
	ci.draw_texture_rect_region(t, Rect2(rect.position.x + cap_dst, rect.position.y, rect.size.x - 2.0 * cap_dst, rect.size.y),
		Rect2(cap_src, 0, ts.x - 2.0 * cap_src, ts.y), mod)
	ci.draw_texture_rect_region(t, Rect2(rect.end.x - cap_dst, rect.position.y, cap_dst, rect.size.y),
		Rect2(ts.x - cap_src, 0, cap_src, ts.y), mod)


func _draw_centered(ci: CanvasItem, t: Texture2D, at: Vector2, width: float, mod := Color.WHITE) -> void:
	var ts := t.get_size()
	var sz := Vector2(width, width * ts.y / ts.x)
	ci.draw_texture_rect(t, Rect2(at - sz / 2.0, sz), false, mod)


func _draw_bg() -> void:
	var vp := get_viewport_rect().size
	if state == State.TITLE:
		var mts := menu_tex.get_size()
		var ms := maxf(vp.x / mts.x, vp.y / mts.y) * (1.03 + 0.01 * sin(time * 0.3))
		var msz := mts * ms
		bg_layer.draw_texture_rect(menu_tex, Rect2(-base_offset + (vp - msz) / 2.0, msz), false)
		return
	var ts := bg_tex.get_size()
	var s := maxf(vp.x / ts.x, vp.y / ts.y) * 1.06
	var sz := ts * s
	var par := Vector2((W / 2.0 - paddle_x) * 0.03 + sin(time * 0.07) * 6.0, cos(time * 0.05) * 6.0)
	var pos := -base_offset + (vp - sz) / 2.0 + par
	bg_layer.draw_texture_rect(bg_tex, Rect2(pos, sz), false, Color(0.75, 0.75, 0.8))  # escurecido p/ contraste


func _draw() -> void:
	if state == State.TITLE:
		return
	# blocos (com animação de entrada)
	for b in bricks:
		var t := clampf(b.spawn, 0.0, 1.0)
		if t <= 0.0:
			continue
		var e := 1.0 - pow(1.0 - t, 3.0)
		var rect: Rect2 = b.rect
		rect.position.y -= (1.0 - e) * 80.0
		draw_texture_rect(_brick_tex(b), rect, false, Color(1, 1, 1, e))
	if boss != null:
		boss.draw(self)

	# escudo
	if shield:
		var pulse := 0.8 + 0.2 * sin(time * 6.0)
		_draw_3slice(self, tex.barrier, Rect2(SIDE, SHIELD_Y - 10, W - 2 * SIDE, 22), 0.22, Color(1, 1, 1, pulse))

	# power-ups caindo
	for p in powerups:
		var info: Dictionary = POWERUPS[p.kind]
		var s := POWERUP_SIZE * (1.0 + 0.06 * sin(p.t * 8.0))
		draw_texture_rect(tex[info.tex], Rect2(p.pos - Vector2.ONE * s / 2.0, Vector2.ONE * s), false)

	# inimigos
	for e in enemies:
		var es := ENEMY_R * 2.5 * (1.0 + 0.08 * sin(e.t * 12.0))
		draw_set_transform(e.pos, e.t * 4.0, Vector2.ONE)
		draw_texture_rect(tex.ball_plasma, Rect2(-Vector2.ONE * es / 2.0, Vector2.ONE * es), false, Color(1.0, 0.6, 0.7))
		draw_set_transform(Vector2.ZERO)
	ships.draw(self)

	# raquete
	for who in _paddle_ids():
		var pr := Rect2(_px(who) - _pw(who) / 2.0, PADDLE_Y + PADDLE_H / 2.0 - PADDLE_DRAW_H / 2.0, _pw(who), PADDLE_DRAW_H)
		var tint := Color(0.55, 1.0, 0.7) if who == 1 else Color.WHITE
		if pp[who].inv > 0.0 and int(time * 14.0) % 2 == 0:
			tint.a = 0.35  # pisca enquanto está invulnerável depois de perder um poder
		_draw_3slice(self, _paddle_tex(who), pr, 0.2, tint)
		if mp:
			var lbl := "P%d" % (who + 1)
			if who == _me():
				lbl += " · " + T("VOCÊ")
			draw_string(font_bold, Vector2(_px(who) - 100.0, PADDLE_Y + 46.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 200, 14, Color(tint, 0.85))

	# bolas
	var bt := _ball_tex()
	var bs := BALL_R * 2.3
	for ball in balls:
		draw_texture_rect(bt, Rect2(ball.pos - Vector2.ONE * bs / 2.0, Vector2.ONE * bs), false)


func _draw_fx() -> void:
	var ci := fx_layer
	if state == State.TITLE:
		return
	# paredes neon
	var neon := Color(0.25, 0.75, 1.0)
	var pts := PackedVector2Array([Vector2(SIDE - 2, H), Vector2(SIDE - 2, TOP - 2), Vector2(W - SIDE + 2, TOP - 2), Vector2(W - SIDE + 2, H)])
	ci.draw_polyline(pts, Color(neon, 0.06), 16.0)
	ci.draw_polyline(pts, Color(neon, 0.15), 7.0)
	ci.draw_polyline(pts, Color(neon, 0.9), 2.0)

	# brilho dos blocos atingidos
	for b in bricks:
		if b.flash > 0.0:
			ci.draw_texture_rect(_brick_tex(b), b.rect, false, Color(1, 1, 1, b.flash * 0.8))

	# portais de inimigos
	for p in portals:
		var k: float = p.t / 1.1
		var frame := clampi(int(k * 6.0), 0, 3)
		var a := 1.0 - maxf(0.0, (k - 0.6) / 0.4)
		ci.draw_set_transform(p.pos, -p.t * 5.0, Vector2.ONE)
		var wt: Texture2D = tex["warp_%d" % frame]
		var ws := 110.0 * (0.5 + 0.5 * minf(1.0, k * 2.0))
		ci.draw_texture_rect(wt, Rect2(-Vector2.ONE * ws / 2.0, Vector2.ONE * ws), false, Color(1, 1, 1, a))
	ci.draw_set_transform(Vector2.ZERO)

	# aura dos inimigos
	for e in enemies:
		var pulse := 0.5 + 0.2 * sin(e.t * 10.0)
		var gs := ENEMY_R * 7.0
		ci.draw_texture_rect(glow_tex, Rect2(e.pos - Vector2.ONE * gs / 2.0, Vector2.ONE * gs), false, Color(1.0, 0.15, 0.5, pulse))
		ci.draw_texture_rect(glow_tex, Rect2(e.pos - Vector2(gs * 0.25, gs * 0.9), Vector2(gs * 0.5, gs * 0.9)), false, Color(0.8, 0.1, 0.6, 0.35))

	ships.draw_fx(ci)
	if boss != null:
		boss.draw_fx(ci)

	# aura dos power-ups
	for p in powerups:
		var c: Color = POWERUPS[p.kind].color
		var gs := POWERUP_SIZE * 2.2
		ci.draw_texture_rect(glow_tex, Rect2(p.pos - Vector2.ONE * gs / 2.0, Vector2.ONE * gs), false, Color(c, 0.45))

	# escudo: cúpula hexagonal de energia
	if shield:
		var a := 0.22 + 0.06 * sin(time * 3.0)
		ci.draw_texture_rect(tex.dome_4, Rect2(SIDE, SHIELD_Y - 60, W - 2 * SIDE, 70), false, Color(1, 1, 1, a))
		ci.draw_texture_rect(glow_tex, Rect2(SIDE, SHIELD_Y - 40, W - 2 * SIDE, 80), false, Color(0.3, 0.6, 1.0, 0.3))

	# brilho sob a raquete
	for who in _paddle_ids():
		var p: Dictionary = pp[who]
		var gc := Color(0.3, 0.7, 1.0) if who == 0 else Color(0.3, 1.0, 0.55)
		if p.t.plasma > 0.0:
			gc = Color(0.7, 0.3, 1.0)
		elif p.laser > 0:
			gc = Color(1.0, 0.2, 0.3)
		elif p.perm:
			gc = Color(1.0, 0.8, 0.25)
		elif p.t.magnet > 0.0:
			gc = Color(1.0, 0.3, 0.45)
		var w := _pw(who)
		ci.draw_texture_rect(glow_tex, Rect2(_px(who) - w * 0.8, PADDLE_Y - 30, w * 1.6, 80), false, Color(gc, 0.35))
		# campo magnético: anéis pulsando sobre a raquete
		if p.t.magnet > 0.0:
			for i in 3:
				var k := fmod(time * 1.2 + i / 3.0, 1.0)
				var rw := w * (0.5 + 0.7 * k)
				ci.draw_texture_rect(tex.ring_3, Rect2(_px(who) - rw / 2.0, PADDLE_Y - 8 - rw * 0.12, rw, rw * 0.24), false, Color(1.0, 0.4, 0.55, 0.5 * (1.0 - k)))

	# tiros (animação alternando quadros)
	var frame_ab := "a" if int(time * 20.0) % 2 == 0 else "b"
	for bolt in bolts:
		var kind: String = bolt.get("k", "laser")
		if kind == "plasma":
			# esfera de plasma girando, com aura violeta e rastro
			var ps := 46.0 * (1.0 + 0.1 * sin(time * 30.0))
			ci.draw_texture_rect(glow_tex, Rect2(bolt.pos - Vector2(55, 40), Vector2(110, 140)), false, Color(0.65, 0.25, 1.0, 0.55))
			ci.draw_set_transform(bolt.pos, time * 9.0, Vector2.ONE)
			ci.draw_texture_rect(tex.ball_plasma, Rect2(-Vector2.ONE * ps / 2.0, Vector2.ONE * ps), false)
			ci.draw_set_transform(Vector2.ZERO)
			continue
		var bt: Texture2D = tex["%s_%s" % [bolt.tex, frame_ab]]
		if kind == "perm":
			# canhão permanente: raio verde com halo dourado, mais grosso que o laser temporário
			ci.draw_texture_rect(glow_tex, Rect2(bolt.pos - Vector2(22, 34), Vector2(44, 68)), false, Color(1.0, 0.78, 0.2, 0.6))
			ci.draw_texture_rect(bt, Rect2(bolt.pos - Vector2(14, 28), Vector2(28, 56)), false)
		else:
			ci.draw_texture_rect(bt, Rect2(bolt.pos - Vector2(11, 26), Vector2(22, 50)), false)

	# rastro e aura das bolas
	var bc := _ball_color()
	for ball in balls:
		var n: int = ball.trail.size()
		for i in n:
			var k := 1.0 - float(i) / TRAIL_LEN
			var s := BALL_R * 2.6 * k
			ci.draw_texture_rect(glow_tex, Rect2(ball.trail[i] - Vector2.ONE * s / 2.0, Vector2.ONE * s), false, Color(bc, 0.5 * k))
		var gs := BALL_R * 6.0
		var ball_glow := Color(1.0, 0.35, 0.5) if ball.stuck else bc
		ci.draw_texture_rect(glow_tex, Rect2(ball.pos - Vector2.ONE * gs / 2.0, Vector2.ONE * gs), false, Color(ball_glow, 0.4))

	# partículas
	for p in particles:
		var a: float = p.life / p.max_life
		var s: float = p.size * (0.5 + a * 0.5)
		ci.draw_texture_rect(glow_tex, Rect2(p.pos - Vector2.ONE * s / 2.0, Vector2.ONE * s), false, Color(p.color, a))

	# flashes simples
	for f in flashes:
		var k: float = 1.0 - f.life / f.max_life
		var s: float = f.size * (0.4 + 0.8 * (1.0 - pow(1.0 - k, 3.0)))
		ci.draw_set_transform(f.pos, f.rot, Vector2.ONE)
		ci.draw_texture_rect(tex[f.tex], Rect2(-Vector2.ONE * s / 2.0, Vector2.ONE * s), false, Color(1, 1, 1, 1.0 - k))
	ci.draw_set_transform(Vector2.ZERO)

	# animações por quadros
	for a in anims:
		var k: float = 1.0 - a.life / a.max_life
		var n: int = a.frames.size()
		var t: Texture2D = tex[a.frames[clampi(int(k * n), 0, n - 1)]]
		var alpha := 1.0 - maxf(0.0, (k - 0.7) / 0.3)
		if a.box != Vector2.ZERO:
			# caixa ancorada pela base (cúpulas do escudo)
			ci.draw_texture_rect(t, Rect2(a.pos - Vector2(a.box.x / 2.0, a.box.y), a.box), false, Color(1, 1, 1, alpha))
		else:
			_draw_centered(ci, t, a.pos, a.size, Color(1, 1, 1, alpha))


func _draw_hud() -> void:
	var ci := hud_layer
	if state == State.TITLE:
		_draw_title()
		return
	var dim := Color(0.55, 0.8, 1.0, 0.75)
	var bright := Color(0.85, 0.95, 1.0)

	# barra superior
	ci.draw_set_transform(Vector2(0, safe_top))  # barra superior abaixo do notch
	var bar := Rect2(SIDE - 4, 26, W - 2 * SIDE + 8, 74)
	_draw_3slice(ci, tex.hud_bar, bar, 0.12)
	ci.draw_string(font, Vector2(44, 70), T("SCORE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, dim)
	ci.draw_string(font_bold, Vector2(130, 72), "%06d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, bright)
	if in_boss:
		ci.draw_string(font, Vector2(W - 210, 70), T("CHEFE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1.0, 0.45, 0.4, 0.9))
		ci.draw_string(font_bold, Vector2(W - 120, 72), "%02d" % ((level + 1) / 3), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1.0, 0.7, 0.6))
	else:
		ci.draw_string(font, Vector2(W - 210, 70), T("NÍVEL"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, dim)
		ci.draw_string(font_bold, Vector2(W - 120, 72), "%02d" % (level + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, bright)
	var cx := W / 2.0
	ci.draw_circle(Vector2(cx, 61), 25, Color(0.1, 0.3, 0.6, 0.35))
	ci.draw_arc(Vector2(cx, 61), 25, 0, TAU, 40, Color(0.4, 0.8, 1.0, 0.8), 2.0, true)
	ci.draw_rect(Rect2(cx - 9, 50, 6, 22), bright)
	ci.draw_rect(Rect2(cx + 3, 50, 6, 22), bright)
	ci.draw_string(font, Vector2(0, 118), T("RECORDE %06d") % maxi(_cur_best(), score), HORIZONTAL_ALIGNMENT_CENTER, W, 13, Color(dim, 0.6))
	ci.draw_set_transform(Vector2.ZERO)
	if boss != null:
		boss.draw_hud(ci, state == State.READY)

	# bolas extras e vidas (canto inferior esquerdo)
	var hy := H - safe_bottom - 64
	for i in BALLS_PER_LIFE:
		var mod := Color.WHITE if i < balls_left else Color(1, 1, 1, 0.18)
		ci.draw_texture_rect(tex.ball_silver, Rect2(SIDE + 14 + i * 34, hy, 28, 28), false, mod)
	var hx := SIDE + 14 + BALLS_PER_LIFE * 34 + 18
	ci.draw_rect(Rect2(hx - 10, hy + 2, 2, 24), Color(0.5, 0.8, 1.0, 0.3))
	for i in lives:
		_draw_heart(ci, Vector2(hx + 13 + i * 30, hy + 15), 12.0)

	# power-ups ativos (canto inferior direito)
	var x := W - SIDE - 14 - 44
	var items: Array = []  # [icon, fração da barra (-1 = sem barra), rótulo]
	var mine: Dictionary = pp[_me()]  # no multijogador cada aparelho mostra os poderes do seu jogador
	if mine.expand != 0:
		var icon := "expand" if mine.expand > 0 else "skull"
		items.append([icon, -1.0, "%+d" % mine.expand])
	for k in TIMER_MAX:
		var left: float = mine.t[k] if k in PLAYER_TIMERS else timers.get(k, 0.0)
		if left > 0.0:
			var label := "x%d" % mine.laser if k == "laser" else ""
			items.append([k, left / TIMER_MAX[k], label])
	if mine.perm:
		items.append(["gun", -1.0, ""])
	if shield:
		items.append(["shield", -1.0, ""])
	for it in items:
		var info: Dictionary = POWERUPS[it[0]]
		ci.draw_texture_rect(tex[info.tex], Rect2(x, H - safe_bottom - 72, 44, 44), false)
		if it[1] >= 0.0:
			ci.draw_rect(Rect2(x + 2, H - safe_bottom - 24, 40, 4), Color(1, 1, 1, 0.15))
			ci.draw_rect(Rect2(x + 2, H - safe_bottom - 24, 40 * clampf(it[1], 0.0, 1.0), 4), info.color)
		if it[2] != "":
			ci.draw_string_outline(font_bold, Vector2(x, H - safe_bottom - 72), it[2], HORIZONTAL_ALIGNMENT_RIGHT, 48, 14, 4, Color(0, 0, 0, 0.8))
			ci.draw_string(font_bold, Vector2(x, H - safe_bottom - 72), it[2], HORIZONTAL_ALIGNMENT_RIGHT, 48, 14, Color.WHITE)
		x -= 52

	# dica do ímã
	if state == State.PLAYING and balls.any(func(b): return b.stuck):
		var a := 0.6 + 0.4 * sin(time * 6.0)
		ci.draw_string(font, Vector2(0, PADDLE_Y + 70), T("SOLTE PARA LANÇAR"), HORIZONTAL_ALIGNMENT_CENTER, W, 16, Color(1.0, 0.6, 0.7, a))

	# combo
	if combo >= 4 and state == State.PLAYING:
		var mult := 1 + combo / 4
		var a := 0.7 + 0.3 * sin(time * 10.0)
		ci.draw_string_outline(font_bold, Vector2(0, TOP + 42.0), "COMBO x%d" % mult, HORIZONTAL_ALIGNMENT_CENTER, W, 26, 6, Color(1, 0.5, 0.1, 0.4 * a))
		ci.draw_string(font_bold, Vector2(0, TOP + 42.0), "COMBO x%d" % mult, HORIZONTAL_ALIGNMENT_CENTER, W, 26, Color(1, 0.85, 0.3, a))

	# textos flutuantes
	for p in popups:
		var a: float = clampf(p.life * 1.5, 0.0, 1.0)
		var fs := 20 if p.text.length() <= 18 else 16
		var pp := Vector2(clampf(p.pos.x, 200.0, W - 200.0) - 200.0, p.pos.y)
		ci.draw_string_outline(font_bold, pp, p.text, HORIZONTAL_ALIGNMENT_CENTER, 400, fs, 5, Color(0, 0, 0, 0.6 * a))
		ci.draw_string(font_bold, pp, p.text, HORIZONTAL_ALIGNMENT_CENTER, 400, fs, Color(p.color, a))

	match state:
		State.READY:
			if boss == null or boss.intro >= 1.0:
				_banner(T("TOQUE PARA LANÇAR"), T("arraste para mover a raquete"))
		State.PAUSED:
			var where := T("chefe %02d") % ((level + 1) / 3) if in_boss else T("nível %02d") % (level + 1)
			_draw_menu(T("PAUSADO"), "%s  •  %s" % [where, T("pontos %06d") % score])
		State.LEVEL_CLEAR:
			if boss_rush:
				_banner(T("CHEFE DERROTADO"), T("toque para o chefe %02d") % ((level + 1) / 3 + 1))
			elif in_boss:
				_banner(T("CHEFE DERROTADO"), T("toque para o nível %02d") % (level + 2))
			elif (level + 1) % 3 == 0:
				_banner(T("NÍVEL COMPLETO"), T("toque para enfrentar o chefe"))
			else:
				_banner(T("NÍVEL COMPLETO"), T("toque para o próximo"))
		State.GAME_OVER:
			var sub := T("NOVO RECORDE!  %06d") % score if score >= _cur_best() and score > 0 else T("pontos %06d") % score
			_draw_menu(T("FIM DE JOGO"), sub)


func _draw_heart(ci: CanvasItem, c: Vector2, r: float) -> void:
	var col := Color(1.0, 0.25, 0.4)
	ci.draw_texture_rect(glow_tex, Rect2(c - Vector2.ONE * r * 2.4, Vector2.ONE * r * 4.8), false, Color(1.0, 0.2, 0.35, 0.35))
	ci.draw_circle(c + Vector2(-r * 0.48, -r * 0.25), r * 0.55, col)
	ci.draw_circle(c + Vector2(r * 0.48, -r * 0.25), r * 0.55, col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.0, -r * 0.05), c + Vector2(r * 1.0, -r * 0.05), c + Vector2(0, r * 0.95)]), col)
	ci.draw_circle(c + Vector2(-r * 0.5, -r * 0.4), r * 0.18, Color(1, 0.8, 0.85, 0.8))


func _draw_title() -> void:
	var ci := hud_layer
	if menu_screen == "main":
		_draw_logo(ci, H * 0.30 + safe_top * 0.5)
	else:
		_draw_logo(ci, H * 0.12 + 40.0 + safe_top * 0.5, true)
	match menu_screen:
		"scores":
			var r := _draw_panel(ci, T("PLACAR"))
			if top_scores.is_empty():
				ci.draw_string(font, Vector2(r.position.x, r.position.y + 150), T("Nenhuma partida ainda"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Color(0.6, 0.8, 1.0, 0.8))
			for i in top_scores.size():
				var y := r.position.y + 110 + i * 46
				var hl := i == last_rank
				var col := Color(1.0, 0.75, 0.35) if hl else Color(0.85, 0.95, 1.0)
				if hl:
					ci.draw_rect(Rect2(r.position.x + 30, y - 32, r.size.x - 60, 42), Color(1.0, 0.5, 0.1, 0.15))
				ci.draw_string(font_bold, Vector2(r.position.x + 60, y), T("%dº") % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, col)
				ci.draw_string(font_bold, Vector2(r.position.x, y), "%06d" % top_scores[i], HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 60, 26, col)
			if best_rush > 0:
				ci.draw_string(font, Vector2(r.position.x, r.position.y + 110 + 5 * 46 + 20), T("MODO CHEFES  %06d") % best_rush, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color(1.0, 0.6, 0.5, 0.9))
		"options":
			_draw_panel(ci, T("OPÇÕES"), 556.0)
		"lan":
			var r := _draw_panel(ci, T("MULTIJOGADOR"), 480.0)
			ci.draw_string(font, Vector2(r.position.x, r.position.y + 218), T("Mesma rede Wi-Fi"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 17, Color(0.6, 0.8, 1.0, 0.8))
			if net.hosts.is_empty():
				var dots := ".".repeat(1 + int(time * 2.0) % 3)
				ci.draw_string(font, Vector2(r.position.x, r.position.y + 300), T("PROCURANDO PARTIDAS") + dots, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 19, Color(0.85, 0.95, 1.0, 0.6 + 0.3 * sin(time * 4.0)))
		"lan_wait", "lan_join":
			var r := _draw_panel(ci, T("MULTIJOGADOR"))
			var lines: Array = []
			if menu_screen == "lan_wait":
				var dots := ".".repeat(1 + int(time * 2.0) % 3)
				lines = [[T("AGUARDANDO JOGADOR") + dots, 22, Color(0.85, 0.95, 1.0)],
					[T("SEU IP: %s") % net.local_ip(), 18, Color(1.0, 0.75, 0.35)],
					[net.device_name(), 16, Color(0.6, 0.8, 1.0, 0.8)],
					[T("No outro aparelho: MULTIJOGADOR"), 15, Color(0.6, 0.8, 1.0, 0.8)]]
			elif net.failed:
				lines = [[T("FALHA AO CONECTAR"), 22, Color(1.0, 0.45, 0.4)]]
			else:
				lines = [[T("CONECTANDO") + ".".repeat(1 + int(time * 2.0) % 3), 22, Color(0.85, 0.95, 1.0)]]
			for i in lines.size():
				var l: Array = lines[i]
				ci.draw_string(font_bold if i == 0 else font, Vector2(r.position.x, r.position.y + 130 + i * 50), l[0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, l[1], l[2])
		"credits":
			var r := _draw_panel(ci, T("CRÉDITOS"))
			var lines := [
				["SPACE BREAKER", font_bold, 24, Color(1.0, 0.7, 0.3)],
				["Engine: Godot 4.7", font, 18, Color(0.85, 0.95, 1.0)],
				[T("Efeitos sonoros: ElevenLabs"), font, 18, Color(0.85, 0.95, 1.0)],
				[T("Fonte: Orbitron (SIL OFL)"), font, 18, Color(0.85, 0.95, 1.0)],
				[T("Arte: assets do projeto"), font, 18, Color(0.85, 0.95, 1.0)],
				[T("Obrigado por jogar!"), font_bold, 20, Color(0.4, 0.85, 1.0)],
			]
			for i in lines.size():
				var l: Array = lines[i]
				ci.draw_string(l[1], Vector2(r.position.x, r.position.y + 110 + i * 44), l[0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, l[2], l[3])
	for b in _menu_buttons():
		_draw_button(ci, b)
	if toast_t > 0.0:
		var ta := minf(1.0, toast_t)
		ci.draw_rect(Rect2(0, H * 0.43 - 40, W, 56), Color(0.4, 0.0, 0.05, 0.6 * ta))
		ci.draw_string(font_bold, Vector2(0, H * 0.43), toast, HORIZONTAL_ALIGNMENT_CENTER, W, 22, Color(1.0, 0.6, 0.55, ta))
	if menu_screen == "main" and (best > 0 or best_rush > 0):
		var rec := T("RECORDE %06d") % best
		if best_rush > 0:
			rec += T("   •   CHEFES %06d") % best_rush
		ci.draw_string(font, Vector2(0, H - safe_bottom - 36), rec, HORIZONTAL_ALIGNMENT_CENTER, W, 16, Color(0.55, 0.8, 1.0, 0.8))


## Logo: cúpula neon, blocos, bola com rastro e título em duas cores.
func _draw_logo(ci: CanvasItem, base_y: float, compact := false) -> void:
	var cx := W / 2.0
	var icon_y := base_y - 105.0
	var pulse := 0.85 + 0.15 * sin(time * 2.5)
	if compact:
		_draw_logo_title(ci, base_y, cx, pulse)
		return
	# cúpula
	for wdt in [[14.0, 0.07], [6.0, 0.18], [2.0, 0.9]]:
		ci.draw_arc(Vector2(cx, icon_y + 10), 170, PI, TAU, 64, Color(0.3, 0.7, 1.0, wdt[1] * pulse), wdt[0], true)
	# blocos (3 fileiras)
	var rows := [["brick_cyan", 3, -1.0], ["brick_purple", 4, 0.0], ["brick_orange", 3, 1.0]]
	var bw := 62.0
	var bh := 22.0
	for ri in rows.size():
		var row: Array = rows[ri]
		var n: int = row[1]
		var y := icon_y - 120 + ri * (bh + 6)
		var x0 := cx - (n * (bw + 6) - 6) / 2.0 - 20.0
		for i in n:
			ci.draw_texture_rect(tex[row[0]], Rect2(x0 + i * (bw + 6), y, bw, bh), false)
	# bola com rastro
	var bp := Vector2(cx + 40, icon_y - 40)
	for i in 14:
		var k := float(i) / 14.0
		var tp := bp + Vector2(-110, 70) * k
		ci.draw_circle(tp, 9.0 * (1.0 - k), Color(0.3, 0.75, 1.0, 0.35 * (1.0 - k)))
	ci.draw_texture_rect(tex.ball_glass, Rect2(bp - Vector2(16, 16), Vector2(32, 32)), false)
	ci.draw_texture_rect(tex.debris_blue, Rect2(bp + Vector2(18, -36), Vector2(80, 36)), false)
	_draw_logo_title(ci, base_y, cx, pulse)


func _draw_logo_title(ci: CanvasItem, base_y: float, cx: float, pulse: float) -> void:
	# título em itálico (transformação com inclinação)
	ci.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2(0, base_y)))
	ci.draw_string_outline(font_bold, Vector2(0, 0), "SPACE", HORIZONTAL_ALIGNMENT_CENTER, W, 92, 10, Color(0.05, 0.1, 0.25, 0.9))
	ci.draw_string(font_bold, Vector2(0, 0), "SPACE", HORIZONTAL_ALIGNMENT_CENTER, W, 92, Color(0.82, 0.88, 0.96))
	ci.draw_string_outline(font_bold, Vector2(0, 88), "BREAKER", HORIZONTAL_ALIGNMENT_CENTER, W, 84, 16, Color(1.0, 0.45, 0.05, 0.35 * pulse))
	ci.draw_string_outline(font_bold, Vector2(0, 88), "BREAKER", HORIZONTAL_ALIGNMENT_CENTER, W, 84, 5, Color(0.35, 0.1, 0.0, 0.9))
	ci.draw_string(font_bold, Vector2(0, 88), "BREAKER", HORIZONTAL_ALIGNMENT_CENTER, W, 84, Color(1.0, 0.62, 0.2))
	ci.draw_set_transform(Vector2.ZERO)
	# linha e slogan
	var ly := base_y + 112
	ci.draw_line(Vector2(cx - 230, ly), Vector2(cx + 230, ly), Color(0.3, 0.7, 1.0, 0.25), 6.0)
	ci.draw_line(Vector2(cx - 230, ly), Vector2(cx + 230, ly), Color(0.5, 0.85, 1.0, 0.9), 1.5)
	ci.draw_string(font_wide, Vector2(0, ly + 38), "BREAK • SHOOT • UPGRADE", HORIZONTAL_ALIGNMENT_CENTER, W, 18, Color(0.45, 0.8, 1.0))


func _chamfer_poly(r: Rect2, c: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(r.position.x + c, r.position.y), Vector2(r.end.x - c, r.position.y),
		Vector2(r.end.x, r.position.y + c), Vector2(r.end.x, r.end.y - c),
		Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y),
		Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c)])


func _draw_neon_shape(ci: CanvasItem, pts: PackedVector2Array, fill_top: Color, fill_bottom: Color, line: Color, glow := 1.0) -> void:
	var cols := PackedColorArray()
	var y0 := pts[0].y
	var y1 := pts[4].y
	for p in pts:
		cols.append(fill_top.lerp(fill_bottom, (p.y - y0) / maxf(1.0, y1 - y0)))
	ci.draw_polygon(pts, cols)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, Color(line, 0.10 * glow), 12.0, true)
	ci.draw_polyline(closed, Color(line, 0.25 * glow), 5.0, true)
	ci.draw_polyline(closed, line, 2.0, true)


func _draw_button(ci: CanvasItem, b: Dictionary) -> void:
	var r: Rect2 = b.rect
	var hot: bool = touching and pressed_btn == b.id
	var primary: bool = b.primary
	var line := Color(1.0, 0.55, 0.15) if primary else Color(0.3, 0.75, 1.0)
	var top := Color(0.22, 0.09, 0.02, 0.92) if primary else Color(0.04, 0.12, 0.26, 0.9)
	var bottom := Color(0.06, 0.02, 0.0, 0.92) if primary else Color(0.01, 0.03, 0.09, 0.9)
	if hot:
		top = top.lightened(0.25)
		bottom = bottom.lightened(0.15)
	var pulse := (0.85 + 0.15 * sin(time * 3.0)) if primary else 1.0
	_draw_neon_shape(ci, _chamfer_poly(r, r.size.y * 0.28), top, bottom, line, (1.6 if hot else 1.0) * pulse)
	var size := 34 if primary else 26
	var label_col := Color(1.0, 0.88, 0.7) if primary else Color(0.88, 0.95, 1.0)
	var icon: String = b.icon
	var cy := r.get_center().y
	if b.has("slider"):
		var v: float = b.slider
		var tr := _slider_track(r)
		_draw_icon(ci, "speaker", Vector2(r.position.x + 36, cy), Color(0.5, 0.85, 1.0))
		ci.draw_rect(tr, Color(0.15, 0.2, 0.3, 0.9))
		ci.draw_rect(Rect2(tr.position, Vector2(tr.size.x * v, tr.size.y)), Color(0.15, 0.65, 1.0))
		var kx := tr.position.x + tr.size.x * v
		var active: bool = active_slider == b.id
		ci.draw_circle(Vector2(kx, cy), 20.0 if active else 16.0, Color(0.3, 0.75, 1.0, 0.3))
		ci.draw_circle(Vector2(kx, cy), 11.0, Color.WHITE)
		ci.draw_string(font_bold, Vector2(r.end.x - 86, cy + 8), "%d%%" % roundi(v * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 66, 20, Color(0.85, 0.95, 1.0))
		return
	if b.has("toggle"):
		# opção liga/desliga: rótulo à esquerda, chave à direita
		ci.draw_string(font_bold, Vector2(r.position.x + 36, cy + 9), b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, label_col)
		var on: bool = b.toggle
		var sw := Rect2(r.end.x - 120, cy - 16, 76, 32)
		ci.draw_rect(sw, Color(0.1, 0.6, 1.0, 0.85) if on else Color(0.2, 0.25, 0.35, 0.9))
		ci.draw_rect(Rect2(sw.position.x + (44 if on else 4), sw.position.y + 4, 28, 24), Color.WHITE)
		ci.draw_string(font, Vector2(sw.position.x - 70, cy + 7), "ON" if on else "OFF", HORIZONTAL_ALIGNMENT_RIGHT, 60, 16, Color(0.7, 0.9, 1.0, 0.8))
		return
	var text_w := font_bold.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var icon_w := 0.0 if icon == "" else 46.0
	var x := r.get_center().x - (text_w + icon_w) / 2.0
	if b.has("sub"):
		# linha menor embaixo do rótulo (ex.: fase do "continuar")
		cy -= 12.0
		ci.draw_string(font, Vector2(r.position.x, cy + 44), b.sub, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, label_col * Color(1, 1, 1, 0.8))
	if icon != "":
		_draw_icon(ci, icon, Vector2(x + 16, cy), line.lightened(0.3))
	ci.draw_string(font_bold, Vector2(x + icon_w, cy + size * 0.36), b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, label_col)


func _draw_icon(ci: CanvasItem, icon: String, c: Vector2, col: Color) -> void:
	match icon:
		"play":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -15), c + Vector2(15, 0), c + Vector2(-11, 15)]), col)
		"wifi":
			for i in 3:
				ci.draw_arc(c + Vector2(0, 10), 6.0 + i * 7.0, -PI * 0.78, -PI * 0.22, 12, col, 3.0, true)
			ci.draw_circle(c + Vector2(0, 10), 3.0, col)
		"crown":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-14, 10), c + Vector2(-14, -10), c + Vector2(-7, -1), c + Vector2(0, -14), c + Vector2(7, -1), c + Vector2(14, -10), c + Vector2(14, 10)]), col)
		"trophy":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -14), c + Vector2(11, -14), c + Vector2(7, 2), c + Vector2(-7, 2)]), col)
			ci.draw_arc(c + Vector2(-11, -7), 6, PI * 0.5, PI * 1.5, 12, col, 2.5)
			ci.draw_arc(c + Vector2(11, -7), 6, -PI * 0.5, PI * 0.5, 12, col, 2.5)
			ci.draw_rect(Rect2(c + Vector2(-2, 2), Vector2(4, 7)), col)
			ci.draw_rect(Rect2(c + Vector2(-9, 9), Vector2(18, 5)), col)
		"gear":
			for i in 8:
				var a := i * TAU / 8.0
				var d := Vector2.from_angle(a)
				ci.draw_line(c + d * 9, c + d * 15, col, 6.0)
			ci.draw_circle(c, 11, col)
			ci.draw_circle(c, 5, Color(0.03, 0.08, 0.18))
		"info":
			ci.draw_arc(c, 14, 0, TAU, 32, col, 2.5, true)
			ci.draw_circle(c + Vector2(0, -7), 2.2, col)
			ci.draw_line(c + Vector2(0, -2), c + Vector2(0, 8), col, 3.0)
		"power":
			ci.draw_arc(c, 13, -PI * 0.5 + 0.7, PI * 1.5 - 0.7, 32, col, 3.0, true)
			ci.draw_line(c + Vector2(0, -16), c + Vector2(0, -3), col, 3.0)
		"back":
			ci.draw_polyline(PackedVector2Array([c + Vector2(6, -12), c + Vector2(-6, 0), c + Vector2(6, 12)]), col, 4.0, true)
		"restart":
			ci.draw_arc(c, 12, -PI * 0.35, PI * 1.45, 32, col, 3.0, true)
			var tip := c + Vector2.from_angle(-PI * 0.35) * 12
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -4), tip + Vector2(5, -6), tip + Vector2(1, 6)]), col)
		"speaker":
			ci.draw_rect(Rect2(c + Vector2(-12, -5), Vector2(7, 10)), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -5), c + Vector2(4, -13), c + Vector2(4, 13), c + Vector2(-6, 5)]), col)
			ci.draw_arc(c + Vector2(4, 0), 8, -0.9, 0.9, 10, col, 2.0)
		"home":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -15), c + Vector2(15, -1), c + Vector2(-15, -1)]), col)
			ci.draw_rect(Rect2(c + Vector2(-10, -1), Vector2(20, 14)), col)
			ci.draw_rect(Rect2(c + Vector2(-3, 5), Vector2(6, 8)), Color(0.03, 0.08, 0.18))


## Painel das subtelas do menu. Retorna o retângulo útil.
func _draw_panel(ci: CanvasItem, title: String, height := 370.0) -> Rect2:
	var r := Rect2(90, _panel_top(), W - 180, height)
	_draw_neon_shape(ci, _chamfer_poly(r, 30), Color(0.03, 0.08, 0.2, 0.92), Color(0.01, 0.02, 0.07, 0.92), Color(0.3, 0.75, 1.0))
	ci.draw_string(font_bold, Vector2(r.position.x, r.position.y + 56), title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 32, Color(0.9, 0.97, 1.0))
	ci.draw_line(Vector2(r.position.x + 60, r.position.y + 74), Vector2(r.end.x - 60, r.position.y + 74), Color(0.3, 0.75, 1.0, 0.5), 1.5)
	return r


func _draw_menu(title: String, sub: String) -> void:
	var ci := hud_layer
	ci.draw_rect(Rect2(-base_offset, get_viewport_rect().size), Color(0, 0, 0.05, 0.6))
	var y := (H * 0.42 if state == State.PAUSED else H * 0.5) - 110.0
	var pulse := 0.85 + 0.15 * sin(time * 4.0)
	ci.draw_string_outline(font_bold, Vector2(0, y), title, HORIZONTAL_ALIGNMENT_CENTER, W, 48, 12, Color(0.3, 0.7, 1.0, 0.3 * pulse))
	ci.draw_string(font_bold, Vector2(0, y), title, HORIZONTAL_ALIGNMENT_CENTER, W, 48, Color(0.9, 0.97, 1.0, pulse))
	ci.draw_string(font, Vector2(0, y + 44), sub, HORIZONTAL_ALIGNMENT_CENTER, W, 18, Color(0.6, 0.85, 1.0, 0.85))
	for b in _menu_buttons():
		_draw_button(ci, b)


func _banner(title: String, sub: String) -> void:
	var ci := hud_layer
	var y := H * 0.61
	_draw_3slice(ci, tex.hud_bar, Rect2(30, y - 75, W - 60, 140), 0.12, Color(1, 1, 1, 0.95))
	var pulse := 0.8 + 0.2 * sin(time * 4.0)
	ci.draw_string_outline(font_bold, Vector2(0, y), title, HORIZONTAL_ALIGNMENT_CENTER, W, 38, 10, Color(0.3, 0.7, 1.0, 0.3 * pulse))
	ci.draw_string(font_bold, Vector2(0, y), title, HORIZONTAL_ALIGNMENT_CENTER, W, 38, Color(0.9, 0.97, 1.0, pulse))
	ci.draw_string(font, Vector2(0, y + 40), sub, HORIZONTAL_ALIGNMENT_CENTER, W, 18, Color(0.6, 0.85, 1.0, 0.8))
