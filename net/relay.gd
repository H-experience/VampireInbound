class_name Relay
extends Line
## A line through a server in between, see tools/relay.py. The host gets a short code and guests join with it, whatever their
## routers think of it. Also the only way for the browser version. A host listens on the direct line at the same time.

const SETTING := "application/config/relay"      ## wss://..., empty if there is none.
const ENV := "VAMPIRE_RELAY"                      ## Tests and the lab use another one, or none if it is empty.

var code := ""                   ## What guests have to type.
var info := ""                   ## The host: what the public list says about the game, see tools/relay.py. Empty: not listed.
var _told := ""                  ## The info the server has.
var near: Line                   ## The host: the direct line.
var url := ""
var _ws: WebSocketPeer
var _hosting := false
var _secret := ""
var _asked := false
var _again := 0                  ## When to connect once more.
var _later: Array[String] = []   ## Words for the server that wait for the line.
var _tries := 0


static func where() -> String:
	if OS.has_environment(ENV): return OS.get_environment(ENV)
	return str(ProjectSettings.get_setting(SETTING, ""))


## Is this a code and not an address?
static func is_code(s: String) -> bool:
	s = s.strip_edges().to_upper()
	if s.length() != 5: return false
	for c in s:
		if not c in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789": return false
	return true


static func hosting(near_: Line, url_ := where()) -> Relay:
	var l := Relay.new()
	l.near = near_
	l._hosting = true
	l.url = url_
	if near_: l.error = near_.error
	return l


## The host of a quick match: the server has made the game and knows the secret.
static func leading(code_: String, secret: String, url_ := where()) -> Relay:
	var l := hosting(null, url_)
	l.code = code_
	l._secret = secret
	return l


static func joining(code_: String, url_ := where()) -> Relay:
	var l := Relay.new()
	l.code = code_.strip_edges().to_upper()
	l.host = "code " + l.code
	l.url = url_
	return l


func _connect() -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 18
	_ws.outbound_buffer_size = 1 << 18
	_asked = false
	if _ws.connect_to_url(url) != OK: _ws = null


func send(to: String, b: PackedByteArray) -> void:
	if _hosting and not to.begins_with("r"):
		if near: near.send(to, b)
		return
	if not _ws or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN or not _asked or _ws.get_current_outbound_buffered_amount() > 1 << 16: return
	if _hosting:
		var id := int(to.substr(1))
		var out := PackedByteArray([id >> 8, id & 255])
		out.append_array(b)
		_ws.send(out)
	else: _ws.send(b)


func shout(b: PackedByteArray, port_ := PORT) -> void:
	if near: near.shout(b, port_)


func poll(now := 0) -> Array:
	var out := near.poll(now) if near else []
	if not _ws:
		if url and now >= _again:
			_again = now + mini(1000 << mini(_tries, 4), 15000)
			_tries += 1
			_connect()
		return out
	_ws.poll()
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and not _asked:
		_asked = true
		_told = ""
		_ws.send_text(("host %s %s" % [code, _secret] if code else "host") if _hosting else "join " + code)
	if _asked and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		for t in _later: _ws.send_text(t)
		_later.clear()
	if _hosting and _asked and code and _told != info and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_told = info
		_ws.send_text("info " + (info if info else "0 0 0 0 0"))
	while _ws.get_available_packet_count() > 0 and out.size() < 400:      # The last words also count when the line is closed already.
		var b := _ws.get_packet()
		if _ws.was_string_packet(): _word(b.get_string_from_utf8())
		elif b.size() > MOST: continue
		elif not _hosting: out.append([host, b])
		elif b.size() > 2: out.append(["r%d" % (b[0] << 8 | b[1]), b.slice(2)])
	if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED: _ws = null
	return out


func _word(t: String) -> void:
	_tries = 0
	if t.begins_with("code ") and _hosting:
		code = t.get_slice(" ", 1)
		_secret = t.get_slice(" ", 2)
	elif t == "no":
		if _hosting: url = ""      # Then only directly.
		else: error = "There is no game with the code %s" % code


## A line for the server itself, see tools/relay.py: at once, or as soon as the line is there.
func say(t: String) -> void:
	if _ws and _asked and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN: _ws.send_text(t)
	elif _later.size() < 8: _later.append(t)


func close() -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		for t in _later: _ws.send_text(t)
	if near: near.close()
	if _ws:
		_ws.poll()
		_ws.close()
	_ws = null
	url = ""
