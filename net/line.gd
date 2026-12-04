class_name Line
extends RefCounted
## How packets get from one computer to another. They may get lost, come twice or in the wrong order, Match copes with all of it.
## This one is plain UDP. Others: Relay (through a server in between), Wire (in memory, for tests).

const PORT := 41337
const MOST := 8192                ## Bytes. Nobody sends more than that.

var error := ""                   ## Why nothing goes any more, for people.
var host := ""                    ## A guest: the address of the host. Packets to "" go there.
var port := 0
var _udp: PacketPeerUDP


## Wait for guests.
static func serve(port_ := PORT) -> Line:
	var l := Line.new()
	l.port = port_
	l._udp = PacketPeerUDP.new()
	l._udp.set_broadcast_enabled(true)
	if l._udp.bind(port_, "*", 1 << 18) != OK:
		l.error = "Port %d is in use. Is a game already open on this computer?" % port_
	return l


## Go to a host: a name or an address, with or without ":port". Without one it can only shout.
static func reach(where: String) -> Line:
	var l := Line.new()
	if where:
		var a := split(where)
		var ip := IP.resolve_hostname(a[0], IP.TYPE_ANY if ":" in a[0] else IP.TYPE_IPV4)      # Also writes ::1 the way packets have it.
		if ip == "":
			l.error = "There is no computer called %s" % a[0]
			return l
		l.host = spell(ip, a[1])
	l._udp = PacketPeerUDP.new()
	l._udp.set_broadcast_enabled(true)
	if l._udp.bind(0, "*", 1 << 18) != OK:
		l.error = "The network can't be used"
	return l


static func split(where: String) -> Array:
	where = where.strip_edges()
	if where.begins_with("["):                    # [fe80::1]:41337
		return [where.get_slice("]", 0).substr(1), int(where.get_slice("]:", 1)) if "]:" in where else PORT]
	if where.count(":") == 1 and where.get_slice(":", 1).is_valid_int():
		return [where.get_slice(":", 0), clampi(int(where.get_slice(":", 1)), 1, 65535)]
	return [where, PORT]


static func spell(ip: String, port_: int) -> String:
	return "[%s]:%d" % [ip, port_] if ":" in ip else "%s:%d" % [ip, port_]


func send(to: String, b: PackedByteArray) -> void:
	if not _udp: return
	var a := split(to if to else host)
	_udp.set_dest_address(a[0], a[1])
	_udp.put_packet(b)


## To everybody in the same network.
func shout(b: PackedByteArray, port_ := PORT) -> void:
	if not _udp: return
	_udp.set_dest_address("255.255.255.255", port_)
	_udp.put_packet(b)


## What has come in: [[from, bytes], ...]
func poll(_now := 0) -> Array:
	var out := []
	while _udp and _udp.get_available_packet_count() > 0 and out.size() < 400:
		var b := _udp.get_packet()
		if _udp.get_packet_error() != OK or b.size() > MOST: continue
		var ip := _udp.get_packet_ip()
		if ip.begins_with("::ffff:"): ip = ip.substr(7)      # IPv4 on a socket for both.
		elif ip.begins_with("0:0:0:0:0:ffff:"): ip = ip.substr(15)
		out.append([spell(ip, _udp.get_packet_port()), b])
	return out


func close() -> void:
	if _udp: _udp.close()
	_udp = null
