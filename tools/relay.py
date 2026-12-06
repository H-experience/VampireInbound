#!/usr/bin/env python3
"""Connects players who can't reach each other directly: hosts get a code, guests join with it, packets go through here.
Also finds an opponent for a 1v1 (quick match). Nothing is kept and nothing is read, nothing is written to disk.
Only Python 3.9+ is needed.   python3 tools/relay.py [port] [address]

It speaks plain WebSocket. For the browser version put something in front that does TLS, for example Caddy:
    relay.example.org {
        reverse_proxy 127.0.0.1:41338
    }
and start it with the address 127.0.0.1. net/relay.gd is the other end.

Text:    host            -> code ABCDE secret        a new game
         host ABCDE secret                           the same game again after the line broke
         join ABCDE      -> ok | no
Bytes:   guest to host   the host gets two bytes with the number of the guest in front
         host to guest   the same two bytes say who gets it

Quick match, on a line of its own:
         watch BUILD VERSION                     -> count SEARCHING PLAYING [NEWER]   every few seconds
         seek BUILD VERSION usa|russia|any NAME  -> found NATION NAME    an opponent, answer within ASK seconds:
         yes | no                                -> lead CODE SECRET NATION    host the game with this code, as above
                                                    follow CODE NATION         join it
                                                    back      the other one said no, you are waiting again
                                                    out       you didn't answer and are no longer waiting
         stop                                    no longer waiting
Only the same BUILD plays together. Who wants a side gets it if the other wants the other one or any; otherwise the server draws.
Watchers also hear   open N   how many public games of their build wait for players.

The list of public games:
         info BUILD PUBLIC FREE PLACES ON NAME   from a host, whenever that changes; PUBLIC 0 takes the game off the list
         list BUILD          -> games            the public games of this build, one a line after the first:
                                CODE FREE PLACES ON NAME
"""
import asyncio, base64, hashlib, secrets, struct, sys, time

LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"      # Without those that look alike.
BIG = 8192             # Bytes in a message.
ROOMS = 300
GUESTS = 16
PER_IP = 24
RATE = 400             # Messages a second from one player.
KEEP = 120             # Seconds a game waits for its host.
ASK = 20               # Seconds to say yes to an opponent.
SEEKERS = 2000
LISTED = 40            # Games in one answer to "list".
rooms, by_ip = {}, {}
watchers = {}          # Peer: Seek, also those who only look how many are searching.
newer = {}             # Version: addresses that used it. Who has an older one is told so.


class Room:
    def __init__(self, duel=False):
        self.secret, self.host, self.guests, self.next, self.left, self.duel = secrets.token_hex(8), None, {}, 1, time.monotonic(), duel
        self.info = None       # Listed for everybody: [build, free, places, on, name], since when
        self.since = time.monotonic()


class Seek:
    def __init__(self, build, version):
        self.build, self.version, self.side, self.name, self.since = build, version, "any", "", 0.0
        self.state = ""        # "" only watches, "wait", "ask": an opponent was found
        self.mate, self.nation, self.yes, self.until = None, "", False, 0.0


def version(v):
    return tuple(int(x) for x in v.split(".")) if v and all(x.isdigit() for x in v.split(".")) and v.count(".") == 2 else None


def name(words):
    return "".join(c for c in " ".join(words) if c.isprintable())[:28].strip() or "Admiral"


def code():
    c = ""
    while not c or c in rooms: c = "".join(secrets.choice(LETTERS) for _ in range(5))
    return c


class Peer:
    def __init__(self, r, w):
        self.r, self.w, self.room, self.code, self.id, self.n, self.sec, self.ip = r, w, None, "", 0, 0, 0, ""

    def send(self, data):
        if self.w.is_closing() or self.w.transport.get_write_buffer_size() > 1 << 18: return      # Too slow: packets may get lost.
        op = 1 if isinstance(data, str) else 2
        if op == 1: data = data.encode()
        n = len(data)
        self.w.write(bytes([0x80 | op]) + (bytes([n]) if n < 126 else b"\x7e" + struct.pack(">H", n)) + data)

    async def message(self):
        """The next one, or None at the end."""
        out, kind = b"", 0
        while True:
            a, b = await asyncio.wait_for(self.r.readexactly(2), 60)
            op, n = a & 15, b & 127
            if n == 126: n = struct.unpack(">H", await self.r.readexactly(2))[0]
            elif n == 127: return None
            if not b & 128 or n > BIG or len(out) + n > BIG: return None
            mask = await self.r.readexactly(4)
            d = await self.r.readexactly(n)
            d = (int.from_bytes(d, "big") ^ int.from_bytes((mask * (n // 4 + 1))[:n], "big")).to_bytes(n, "big") if n else b""
            now = int(time.monotonic())
            self.n = self.n + 1 if now == self.sec else 1
            self.sec = now
            if op == 8 or self.n > RATE: return None
            if op == 9: self.w.write(bytes([0x8A, n]) + d) if n < 126 else None
            if op > 2: continue
            kind = op or kind
            out += d
            if a & 128: return out.decode("utf8", "replace") if kind == 1 else out


async def hello(r, w):
    head = await asyncio.wait_for(r.readuntil(b"\r\n\r\n"), 10)
    h = {k.strip().lower(): v.strip() for k, _, v in (l.partition(":") for l in head.decode("latin1").split("\r\n")[1:])}
    key = h.get("sec-websocket-key")
    if not key:
        w.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nConnection: close\r\n\r\nVampire Inbound relay\n")
        return None
    ok = base64.b64encode(hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()
    w.write(f"HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: {ok}\r\n\r\n".encode())
    ip = w.get_extra_info("peername")[0]
    return h.get("x-forwarded-for", ip).split(",")[-1].strip() if ip in ("127.0.0.1", "::1") else ip


def text(p, t):
    word = t.split()
    if not word: return
    if word[0] == "info" and p.room and p.room.host is p: return info(p.room, word)
    if p.room is not None: return
    if word[0] in ("watch", "seek", "stop", "yes", "no"): return quick(p, word)
    if word[0] == "list" and len(word) == 2: return p.send(games(word[1][:24]))
    if word[0] == "host":
        room = rooms.get(word[1]) if len(word) == 3 else None
        if room and secrets.compare_digest(room.secret.encode(), word[2].encode()):
            p.code = word[1]
            if room.host: room.host.w.close()
        elif len(rooms) < ROOMS:
            room = Room()
            p.code = code()
            rooms[p.code] = room
        else: return p.send("no")
        p.room, room.host = room, p
        p.send(f"code {p.code} {room.secret}")
    elif word[0] == "join":
        room = rooms.get(word[1].upper()) if len(word) == 2 else None
        if not room or len(room.guests) >= GUESTS:
            p.send("no")
            p.room = False          # One guess for each connection, and a moment so that the answer arrives.
            return asyncio.get_running_loop().call_later(1, p.w.close)
        p.room, p.id = room, room.next
        room.next = room.next % 65535 + 1
        room.guests[p.id] = p
        p.send("ok")


def info(room, word):
    """What a host says about its game. Only a public one that isn't a quick match goes on the list."""
    if room.duel or len(word) < 6 or not all(x.isdigit() for x in word[2:6]) or word[2] != "1":
        room.info = None
        return
    places = min(int(word[4]), 8)
    room.info = [word[1][:24], min(int(word[3]), places), places, word[5] != "0", name(word[6:])]


def games(build):
    """The public games of one build whose host is there: those with free places first, then the oldest."""
    out = [(c, r.info) for c, r in rooms.items() if r.info and r.host and r.info[0] == build]
    out.sort(key=lambda x: (x[1][3] or not x[1][1], rooms[x[0]].since))
    return "\n".join(["games"] + [f"{c} {i[1]} {i[2]} {int(i[3])} {i[4]}" for c, i in out[:LISTED]])


def waiting(build):
    """Public games of this build with a free place and no battle under way."""
    return sum(1 for r in rooms.values() if r.info and r.host and r.info[0] == build and r.info[1] and not r.info[3])


def quick(p, word):
    s = watchers.get(p)
    if word[0] in ("watch", "seek") and len(word) >= 3:
        if not s:
            if len(watchers) >= SEEKERS: return
            s = watchers[p] = Seek(word[1][:24], word[2][:16])
        s.build, s.version = word[1][:24], word[2][:16]
        if version(s.version) and (s.version in newer or len(newer) < 50) and len(newer.setdefault(s.version, set())) < 10: newer[s.version].add(p.ip)
        if word[0] == "seek" and len(word) >= 4 and s.state == "":
            s.side = word[3] if word[3] in ("usa", "russia") else "any"
            s.name, s.state, s.since = name(word[4:]), "wait", time.monotonic()
            pair()
        tell(p, s)
    elif not s: return
    elif word[0] == "stop":
        if s.state == "ask": again(s.mate)
        s.state = ""
    elif word[0] == "no" and s.state == "ask":
        s.state = ""
        again(s.mate)
    elif word[0] == "yes" and s.state == "ask":
        s.yes = True
        if s.mate.yes: start(s, s.mate)


def again(s):
    """Its opponent is gone: it waits again, in front of those who came later."""
    s.state, s.mate, s.yes = "wait", None, False
    me = next((p for p, x in watchers.items() if x is s), None)
    if me: me.send("back")
    pair()


def fits(a, b, now):
    """The nations of a and b if they can play together, else None. Wishes count when they don't collide, else the server draws."""
    if a.build != b.build: return None
    other = lambda x: "russia" if x == "usa" else "usa"
    if a.side != b.side:
        if a.side == "any": return other(b.side), b.side
        if b.side == "any": return a.side, other(a.side)
        return a.side, b.side
    x = secrets.choice(("usa", "russia"))
    return x, other(x)


def pair():
    now = time.monotonic()
    line = sorted(((p, s) for p, s in watchers.items() if s.state == "wait"), key=lambda x: x[1].since)
    for i, (p, a) in enumerate(line):
        if a.state != "wait": continue
        for q, b in line[i + 1:]:
            if b.state != "wait": continue
            n = fits(a, b, now)
            if not n: continue
            for x, y, me, nation in ((a, b, p, n[0]), (b, a, q, n[1])):
                x.state, x.mate, x.nation, x.yes, x.until = "ask", y, nation, False, now + ASK
                me.send(f"found {nation} {y.name}")
            break


def start(a, b):
    """Both said yes. Who waited longer hosts."""
    if b.since < a.since: a, b = b, a
    pa = next((p for p, x in watchers.items() if x is a), None)
    pb = next((p for p, x in watchers.items() if x is b), None)
    if len(rooms) >= ROOMS or not pa or not pb:
        return
    c, room = code(), Room(True)
    rooms[c] = room
    for s in (a, b): s.state, s.mate, s.yes = "", None, False
    pa.send(f"lead {c} {room.secret} {a.nation}")
    pb.send(f"follow {c} {b.nation}")


def counts():
    """Searching by build, playing a 1v1, and the newest version that at least two addresses use."""
    look = {}
    for x in watchers.values():
        if x.state in ("wait", "ask"): look[x.build] = look.get(x.build, 0) + 1
    play = sum(2 for r in rooms.values() if r.duel and r.host and r.guests)
    best = max((v for v, ips in newer.items() if len(ips) >= 2), key=version, default="")
    return look, play, best


def tell(p, s, c=None):
    """How many there are, and whether there is a newer version than this one."""
    look, play, best = c or counts()
    mine = version(s.version)
    p.send(f"count {look.get(s.build, 0)} {play}" + (f" {best}" if mine and best and version(best) > mine else ""))
    p.send(f"open {waiting(s.build)}")


def tick():
    """Every second: who didn't answer is out, and the others look for opponents."""
    now = time.monotonic()
    for p, s in list(watchers.items()):
        if s.state == "ask" and now > s.until and not s.yes:
            m = s.mate
            s.state = ""
            p.send("out")
            if m.state == "ask" and m.yes: again(m)
    pair()


async def player(r, w):
    ip, p = "", Peer(r, w)
    try:
        ip = await hello(r, w)
        if not ip or by_ip.get(ip, 0) >= PER_IP: return
        by_ip[ip] = by_ip.get(ip, 0) + 1
        p.ip = ip
        while (m := await p.message()) is not None:
            if isinstance(m, str): text(p, m)
            elif p.room and p.room.host is p:
                g = p.room.guests.get(int.from_bytes(m[:2], "big"))
                if g: g.send(m[2:])
            elif p.room and p.room.host: p.room.host.send(p.id.to_bytes(2, "big") + m)
            await w.drain()
    except (asyncio.IncompleteReadError, asyncio.TimeoutError, asyncio.LimitOverrunError, ConnectionError, ValueError):
        pass
    finally:
        s = watchers.pop(p, None)
        if s and s.state == "ask": again(s.mate)
        if p.room:
            if p.room.host is p: p.room.host, p.room.left = None, time.monotonic()
            p.room.guests.pop(p.id, None)
        if by_ip.get(ip):
            by_ip[ip] -= 1
            if not by_ip[ip]: del by_ip[ip]
        w.close()


async def main():
    port, at = int(sys.argv[1]) if len(sys.argv) > 1 else 41338, sys.argv[2] if len(sys.argv) > 2 else "0.0.0.0"
    async with await asyncio.start_server(player, at, port, limit=1 << 16):
        print(f"Relay on {at}:{port}", flush=True)
        n = 0
        while True:
            await asyncio.sleep(1)
            n += 1
            tick()
            if n % 3 == 0:
                c = counts()
                for p, s in list(watchers.items()): tell(p, s, c)
            if n % 20 == 0:
                for c in [c for c, x in rooms.items() if not x.host and time.monotonic() - x.left > KEEP]:
                    for g in list(rooms.pop(c).guests.values()): g.w.close()

if __name__ == "__main__":
    try: asyncio.run(main())
    except KeyboardInterrupt: pass
