extends Node
## Multiplayer-verbinding (autoload "Net"): praat via WebSocket met de relayserver (map server/).
##
## De host maakt een kamer en krijgt een code van 4 letters; de ander komt binnen met die code.
## Daarna gaan alle berichten (JSON) via de server naar de andere speler. De server rekent niets
## uit: elke speler is de baas over zijn eigen drone (positie, schoten, treffers op de ander).

signal status(text: String)
signal room_made(code: String)
signal peer_joined(info: Dictionary)
signal joined(info: Dictionary)
signal message(msg: Dictionary)
signal peer_left
signal failed(text: String)

## Standaardserver (na het online zetten op Render invullen in het multiplayer-scherm).
const DEFAULT_URL := "wss://final-frequency-relay.onrender.com"

var url := DEFAULT_URL
var ws: WebSocketPeer
var connected := false
var is_host := false
var code := ""
## Info van de andere speler (naam, drone-onderdelen).
var peer_info: Dictionary = {}
var in_room := false
## Gemeten heen-en-terug tijd (ms).
var ping_ms := 0
var _pending: Array = []
var _was_open := false
var _ping_t := 0.0
var _connect_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load("user://multiplayer.cfg") == OK:
		url = String(cfg.get_value("mp", "url", DEFAULT_URL))


func save_url(u: String) -> void:
	url = u.strip_edges()
	var cfg := ConfigFile.new()
	cfg.set_value("mp", "url", url)
	cfg.save("user://multiplayer.cfg")


## Verbinden (als dat nog niet zo is) en dan het eerste bericht sturen.
func _ensure(first: Dictionary) -> void:
	_pending.append(first)
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_flush()
		return
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		return
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size = 1 << 18
	ws.outbound_buffer_size = 1 << 18
	var err := ws.connect_to_url(url)
	_connect_t = 0.0
	_was_open = false
	if err != OK:
		failed.emit("Can't reach the server (%s)" % url)
		ws = null
		return
	status.emit("Connecting to the server… (a sleeping free server can take up to a minute)")


func host(info: Dictionary) -> void:
	is_host = true
	in_room = false
	_ensure({t = "host", info = info})


func join(c: String, info: Dictionary) -> void:
	is_host = false
	in_room = false
	_ensure({t = "join", code = c.to_upper().strip_edges(), info = info})


func leave() -> void:
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify({t = "leave"}))
	in_room = false
	code = ""
	peer_info = {}


func close() -> void:
	leave()
	if ws != null:
		ws.close()
	ws = null
	connected = false


func send(msg: Dictionary) -> void:
	if ws == null or ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	ws.send_text(JSON.stringify(msg))


func _flush() -> void:
	for m: Dictionary in _pending:
		ws.send_text(JSON.stringify(m))
	_pending.clear()


func _process(dt: float) -> void:
	if ws == null:
		return
	ws.poll()
	var st := ws.get_ready_state()
	match st:
		WebSocketPeer.STATE_CONNECTING:
			_connect_t += dt
			if _connect_t > 75.0:
				failed.emit("The server doesn't answer. Check the server address.")
				ws.close()
				ws = null
		WebSocketPeer.STATE_OPEN:
			if not _was_open:
				_was_open = true
				connected = true
				status.emit("Connected")
				_flush()
			while ws.get_available_packet_count() > 0:
				var txt := ws.get_packet().get_string_from_utf8()
				var v: Variant = JSON.parse_string(txt)
				if v is Dictionary:
					_handle(v)
			_ping_t -= dt
			if _ping_t <= 0.0:
				_ping_t = 2.0
				send({t = "ping", c = Time.get_ticks_msec()})
		WebSocketPeer.STATE_CLOSED:
			var was := connected
			connected = false
			ws = null
			if was and in_room:
				in_room = false
				peer_left.emit()
			if was:
				status.emit("Disconnected from the server")
			else:
				failed.emit("Can't connect to the server (%s)" % url)


func _handle(m: Dictionary) -> void:
	match String(m.get("t", "")):
		"room":
			code = String(m.code)
			in_room = true
			room_made.emit(code)
		"joined":
			code = String(m.code)
			in_room = true
			peer_info = m.get("info", {})
			joined.emit(peer_info)
		"peer_joined":
			peer_info = m.get("info", {})
			peer_joined.emit(peer_info)
		"peer_left":
			peer_left.emit()
		"error":
			failed.emit(String(m.get("msg", "Server error")))
		"pong":
			ping_ms = Time.get_ticks_msec() - int(m.get("c", 0))
		_:
			message.emit(m)
