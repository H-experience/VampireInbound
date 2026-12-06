extends Node
## Holds the connection to other players, whichever scene is open, and keeps it alive while something loads.

const FILE := "user://net.cfg"

var link: Match                  ## Null: alone.
var name_ := ""                  ## What others call this player.
var last := ""                   ## The last address.
var public := true               ## Hosted games go on the public list of the server, see Lobby.
enum Door {SHUT, TRYING, OPEN, STUCK}
var door := Door.SHUT            ## Has the router been asked to let others in?
var outside := ""                ## The address on the internet.
var _router: UPNP
var _thread: Thread
static var keep := true          ## Off: nothing is written to disk.


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var c := ConfigFile.new()
	if c.load(FILE) == OK:
		name_ = Orders.text(c.get_value("me", "name", ""), 20)
		last = Orders.text(c.get_value("me", "last", ""), 80)
		public = c.get_value("me", "public", true) == true
	if not name_: name_ = "Admiral %d" % randi_range(100, 999)


func save() -> void:
	if not keep or not Sfx.keep: return
	var c := ConfigFile.new()
	c.load(FILE)
	c.set_value("me", "name", name_)
	c.set_value("me", "last", last)
	c.set_value("me", "public", public)
	if link and not link.hosting:      # To get the fleet back after a crash.
		c.set_value("seat", "token", link._token)
		c.set_value("seat", "host", link.line.host)
		c.set_value("seat", "time", int(Time.get_unix_time_from_system()))
	c.save(FILE)


## The key to a seat in a battle at this address that was left without saying goodbye.
func old_token(host: String) -> String:
	var c := ConfigFile.new()
	if c.load(FILE) != OK or c.get_value("seat", "host", "") != host or Time.get_unix_time_from_system() - float(c.get_value("seat", "time", 0)) > 7200.0: return ""
	return Orders.text(c.get_value("seat", "token", ""), 16)


func _process(_d: float) -> void:
	if link: link.poll(Time.get_ticks_msec())


## Asks the router to let packets for the game through. Only when the host presses the button, and undone when the game is closed.
func open_door() -> void:
	if door == Door.TRYING or door == Door.OPEN: return
	_join_thread()
	door = Door.TRYING
	_thread = Thread.new()
	_thread.start(func() -> void:
		var u := UPNP.new()
		var ok := u.discover(2500, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() != null and u.get_gateway().is_valid_gateway()
		ok = ok and u.add_port_mapping(Line.PORT, Line.PORT, "Vampire Inbound", "UDP", 6 * 3600) == UPNP.UPNP_RESULT_SUCCESS
		_opened.call_deferred(u if ok else null, u.query_external_address() if ok else ""))


func _opened(u: UPNP, ip: String) -> void:
	_join_thread()
	_router = u
	outside = ip
	door = Door.OPEN if u and ip else Door.STUCK
	if not link: _shut_door()


func _shut_door() -> void:
	if _router: _router.delete_port_mapping(Line.PORT, "UDP")
	_router = null
	if door != Door.TRYING: door = Door.SHUT


func _join_thread() -> void:
	if _thread: _thread.wait_to_finish()
	_thread = null


func door_text() -> String:
	match door:
		Door.TRYING: return "Asking your router..."
		Door.OPEN: return "Over the internet others join %s" % outside
		Door.STUCK: return "Your router said no. Forward UDP port %d to this computer there" % Line.PORT
	return "Over the internet your router has to let others in."


func leave() -> void:
	if link: link.close()
	link = null
	_shut_door()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		leave()
		if what == NOTIFICATION_EXIT_TREE: _join_thread()
