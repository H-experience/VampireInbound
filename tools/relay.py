#!/usr/bin/env python3
"""Connects players who can't reach each other directly: hosts get a code, guests join with it, packets go through here.
Also finds an opponent for a 1v1 (quick match) and keeps the ladder of those matches. Nothing else is kept and nothing
is read. Only Python 3.9+ is needed.   python3 tools/relay.py [port] [address] [ladder file]
Without a ladder file the ladder lives only as long as the server runs. In the file: a hash of each player's key, the
name and the rating. No addresses.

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

The ladder: 1v1 quick matches between players who said who they are, from two internet addresses, change the rating.
         me KEY NAME                 -> me RATING GAMES WINS RANK CHANGE NAME    RANK 0: no match yet. KEY: 32 hex digits,
                                        taken NAME                               the player's secret. NAME is someone
                                                                                 else's: the ladder keeps the old one
                                        top                                      after "me" and whenever it changes:
                                        RATING GAMES WINS NAME                   the ten best, one a line
         found ...                   -> foe RATING          the opponent's rating comes after "found"
         lead/follow ... rated       the match counts
         result CODE KEY win|loss    on any line, also that of the game. Both say it: when they agree it counts, when
                                     they don't it doesn't, when only one says it in WAIT seconds that counts.

The list of public games:
         info BUILD PUBLIC FREE PLACES ON NAME   from a host, whenever that changes; PUBLIC 0 takes the game off the list
         list BUILD          -> games            the public games of this build, one a line after the first:
                                CODE FREE PLACES ON NAME
"""
import asyncio, base64, hashlib, json, os, secrets, struct, sys, time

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
START = 1000           # Rating of a new player.
WAIT = 60              # Seconds after one result for the other one.
TOP = 10
NAMED = 20             # Letters in a name on the ladder.
PLAYERS = 100000
rooms, by_ip = {}, {}
ladder = {}            # Hash of a key: {"n": name, "r": rating, "g": games, "w": wins, "d": last change}
duels = {}             # Code: Duel, while its result may come.
ladder_file = ""
ONE_ADDRESS = os.environ.get("VAMPIRE_LADDER_TEST") == "1"      # Tests: games on one computer count too.
watchers = {}          # Peer: Seek, also those who only look how many are searching.
newer = {}             # Version: addresses that used it. Who has an older one is told so.


class Room:
    def __init__(self, duel=False):
        self.secret, self.host, self.guests, self.next, self.left, self.duel = secrets.token_hex(8), None, {}, 1, time.monotonic(), duel
        self.info = None       # Listed for everybody: [build, free, places, on, name], since when
        self.since = time.monotonic()


class Duel:
    def __init__(self, a, b):
        self.a, self.b, self.said, self.first, self.made = a, b, {}, 0.0, time.monotonic()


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
        self.who = ""          # Hash of the key, see "me".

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
    if word[0] == "result" and len(word) == 4: return result(word[1], word[2], word[3])
    if word[0] == "info" and p.room and p.room.host is p: return info(p.room, word)
    if p.room is not None: return
    if word[0] in ("watch", "seek", "stop", "yes", "no"): return quick(p, word)
    if word[0] == "me" and len(word) >= 3: return me(p, word[1], word[2:])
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
            for x, y, me_, other, nation in ((a, b, p, q, n[0]), (b, a, q, p, n[1])):
                x.state, x.mate, x.nation, x.yes, x.until = "ask", y, nation, False, now + ASK
                me_.send(f"found {nation} {y.name}")
                if other.who: me_.send(f"foe {entry(other.who)['r']}")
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
    rated = pa.who and pb.who and pa.who != pb.who and (pa.ip != pb.ip or ONE_ADDRESS)
    if rated: duels[c] = Duel(pa.who, pb.who)
    pa.send(f"lead {c} {room.secret} {a.nation}" + (" rated" if rated else ""))
    pb.send(f"follow {c} {b.nation}" + (" rated" if rated else ""))


# ---------------------------------------------------------------- the ladder

def hashed(key):
    return hashlib.sha256(key.encode()).hexdigest()[:24] if len(key) == 32 and all(c in "0123456789abcdef" for c in key) else ""


def entry(who):
    return ladder.setdefault(who, {"n": "Admiral", "r": START, "g": 0, "w": 0, "d": 0})


def clean(words):
    return " ".join("".join(c for c in " ".join(words) if c.isprintable()).split())[:NAMED].strip()


def me(p, key, words):
    """Who this player is. A name somebody else has on the ladder stays theirs."""
    who = hashed(key)
    if not who or who not in ladder and len(ladder) >= PLAYERS: return
    p.who = who
    x = entry(who)
    n = clean(words)
    if n and n != x["n"]:
        if any(o["n"].casefold() == n.casefold() for h, o in ladder.items() if h != who and o["g"]): p.send(f"taken {n}")
        else:
            x["n"] = n
            if x["g"]: save()
    tell_me(p)
    p.send(board())


def rank(who):
    x = ladder.get(who)
    if not x or not x["g"]: return 0
    return 1 + sum(1 for o in ladder.values() if o["g"] and (o["r"], o["g"]) > (x["r"], x["g"]))


def tell_me(p):
    x = entry(p.who)
    p.send(f"me {x['r']} {x['g']} {x['w']} {rank(p.who)} {x['d']} {x['n']}")


def board():
    best = sorted((o for o in ladder.values() if o["g"]), key=lambda o: (-o["r"], -o["g"]))[:TOP]
    return "\n".join(["top"] + [f"{o['r']} {o['g']} {o['w']} {o['n']}" for o in best])


def result(c, key, said):
    d, who = duels.get(c), hashed(key)
    if not d or who not in (d.a, d.b) or said not in ("win", "loss") or who in d.said: return
    d.said[who] = said
    d.first = d.first or time.monotonic()
    if len(d.said) == 2: settle(c)


def settle(c):
    """The duel is over: both agree, or only one has said anything in time."""
    d = duels.pop(c)
    a, b = d.said.get(d.a), d.said.get(d.b)
    if a and b and a == b: return      # Both say they won, or both lost: nobody knows.
    won = d.a if a == "win" or b == "loss" else d.b
    lost = d.b if won == d.a else d.a
    x, y = entry(won), entry(lost)
    e = 1 / (1 + 10 ** ((y["r"] - x["r"]) / 400))
    gx, gy = round((40 if x["g"] < 10 else 20) * (1 - e)), round((40 if y["g"] < 10 else 20) * (1 - e))
    x["r"], x["g"], x["w"], x["d"] = x["r"] + gx, x["g"] + 1, x["w"] + 1, gx
    y["r"], y["g"], y["d"] = y["r"] - gy, y["g"] + 1, -gy
    for n in (x, y):
        if not n["n"] or any(o is not n and o["g"] and o["n"].casefold() == n["n"].casefold() for o in ladder.values()):
            n["n"] = "Admiral " + str(1000 + int(next(h for h, o in ladder.items() if o is n)[:6], 16) % 9000)
    save()
    b = board()
    for p in watchers:
        if p.who in (won, lost): tell_me(p)
        p.send(b)


def load():
    global ladder
    try:
        with open(ladder_file) as f: got = json.load(f)
        ladder = {h: {"n": clean([str(o["n"])]), "r": int(o["r"]), "g": int(o["g"]), "w": int(o["w"]), "d": int(o.get("d", 0))} for h, o in got.items()}
    except FileNotFoundError: pass


def save():
    if not ladder_file: return
    half = ladder_file + ".new"
    with open(half, "w") as f: json.dump({h: o for h, o in ladder.items() if o["g"]}, f)
    os.replace(half, ladder_file)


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
    for c in [c for c, d in duels.items() if d.first and now - d.first > WAIT]: settle(c)
    for c in [c for c, d in duels.items() if not d.first and now - d.made > 4 * 3600]: duels.pop(c)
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
    global ladder_file
    port, at = int(sys.argv[1]) if len(sys.argv) > 1 else 41338, sys.argv[2] if len(sys.argv) > 2 else "0.0.0.0"
    ladder_file = sys.argv[3] if len(sys.argv) > 3 else ""
    if ladder_file: load()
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
