extends Node
## Multijogador em rede local (2 jogadores).
## Quem cria a partida é o servidor: roda toda a simulação e envia o estado ~60x/s.
## O convidado só envia a posição da raquete e os toques; recebe estado + eventos de efeitos.
## Descoberta: o servidor anuncia por broadcast UDP; o convidado escuta e lista as partidas.

const DISCOVERY_PORT := 47810
const GAME_PORT := 47811
const MAGIC := "SPACEBREAKER/1"
const BEACON_EVERY := 0.5
const HOST_TIMEOUT := 3.0

var g                          # nó principal do jogo
var role := ""                 # "" | "host" | "client"
var connected := false
var hosts := {}                # ip -> {name, seen}
var fx_out: Array = []         # eventos de efeito a enviar neste quadro (servidor)
var failed := false
var _beacon: PacketPeerUDP
var _listener: PacketPeerUDP
var _beacon_t := 0.0
var _clock := 0.0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	# encerrar a conexão dentro do próprio sinal do ENet derruba o jogo: adia para o fim do quadro
	multiplayer.peer_disconnected.connect(func(_id): _lost.call_deferred())
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): failed = true; leave.call_deferred())
	multiplayer.server_disconnected.connect(func(): _lost.call_deferred())


# ---------------------------------------------------------------- lobby

func host_game() -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(GAME_PORT, 1) != OK:
		return false
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	role = "host"
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true)
	_beacon.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_beacon_t = 0.0
	return true


func join(ip: String) -> bool:
	leave()
	failed = false
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, GAME_PORT) != OK:
		failed = true
		return false
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	role = "client"
	return true


func start_search() -> void:
	stop_search()
	hosts.clear()
	_listener = PacketPeerUDP.new()
	_listener.bind(DISCOVERY_PORT)


func stop_search() -> void:
	if _listener != null:
		_listener.close()
		_listener = null


func leave() -> void:
	if _beacon != null:
		_beacon.close()
		_beacon = null
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = ""
	connected = false
	fx_out.clear()


## IPv4 da rede local (para mostrar na tela de espera).
static func local_ip() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10."):
			return a
		if a.begins_with("172."):
			var second := a.split(".")[1].to_int()
			if second >= 16 and second <= 31:
				return a
	return "?"


static func device_name() -> String:
	var n := OS.get_model_name()
	if n == "" or n == "GenericDevice":
		n = OS.get_name()
	return n.substr(0, 18)


func _process(delta: float) -> void:
	_clock += delta
	if _beacon != null and role == "host" and not connected:
		_beacon_t -= delta
		if _beacon_t <= 0.0:
			_beacon_t = BEACON_EVERY
			var msg := JSON.stringify({"m": MAGIC, "n": device_name()})
			_beacon.put_packet(msg.to_utf8_buffer())
	if _listener != null:
		while _listener.get_available_packet_count() > 0:
			var pkt := _listener.get_packet()
			var ip := _listener.get_packet_ip()
			var data = JSON.parse_string(pkt.get_string_from_utf8())
			if data is Dictionary and data.get("m", "") == MAGIC:
				hosts[ip] = {"name": str(data.get("n", ip)), "seen": _clock}
		for ip in hosts.keys():
			if _clock - hosts[ip].seen > HOST_TIMEOUT:
				hosts.erase(ip)


func _on_peer_connected(_id: int) -> void:
	if role == "host":
		connected = true
		if _beacon != null:
			_beacon.close()
			_beacon = null
		g._mp_begin()


func _on_connected() -> void:
	connected = true
	g._mp_begin()


func _lost() -> void:
	if role == "":
		return
	leave()
	g._mp_end(true)


# ---------------------------------------------------------------- envio (servidor)

func send_frame() -> void:
	if role != "host" or not connected:
		return
	h_snap.rpc(g._make_snapshot())
	if not fx_out.is_empty():
		h_fx.rpc(fx_out)
		fx_out = []


func send_level(lv: int, in_boss: bool, rush: bool, keep: bool, retry: bool) -> void:
	if role == "host" and connected:
		h_level.rpc(lv, in_boss, rush, keep, retry)


# ---------------------------------------------------------------- RPCs

## convidado → servidor: posição da raquete (todo quadro)
@rpc("any_peer", "call_remote", "unreliable_ordered")
func c_input(px: float) -> void:
	if role == "host":
		g.paddle2_x = px
		g._clamp_paddle()


## convidado → servidor: toque, pausa, reiniciar...
@rpc("any_peer", "call_remote", "reliable")
func c_action(what: String) -> void:
	if role == "host":
		g._remote_action(what)


## servidor → convidado: estado do jogo
@rpc("authority", "call_remote", "unreliable_ordered")
func h_snap(d: Dictionary) -> void:
	if role == "client":
		g._apply_snapshot(d)


## servidor → convidado: carregar fase (blocos e chefe são montados localmente)
@rpc("authority", "call_remote", "reliable")
func h_level(lv: int, in_boss: bool, rush: bool, keep: bool, retry: bool) -> void:
	if role == "client":
		g._net_load_level(lv, in_boss, rush, keep, retry)


## servidor → convidado: efeitos (sons, partículas, textos)
@rpc("authority", "call_remote", "reliable")
func h_fx(events: Array) -> void:
	if role == "client":
		for e in events:
			g._net_fx(e)
