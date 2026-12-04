#!/usr/bin/env python3
"""Connects players who can't reach each other directly: hosts get a code, guests join with it, packets go through here.
Nothing is kept and nothing is read. Only Python 3.9+ is needed.   python3 tools/relay.py [port] [address]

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
"""
import asyncio, base64, hashlib, secrets, struct, sys, time

LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"      # Without those that look alike.
BIG = 8192             # Bytes in a message.
ROOMS = 300
GUESTS = 16
PER_IP = 24
RATE = 400             # Messages a second from one player.
KEEP = 120             # Seconds a game waits for its host.
rooms, by_ip = {}, {}


class Room:
    def __init__(self):
        self.secret, self.host, self.guests, self.next, self.left = secrets.token_hex(8), None, {}, 1, time.monotonic()


class Peer:
    def __init__(self, r, w):
        self.r, self.w, self.room, self.code, self.id, self.n, self.sec = r, w, None, "", 0, 0, 0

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
    if p.room is not None or not word: return
    if word[0] == "host":
        room = rooms.get(word[1]) if len(word) == 3 else None
        if room and secrets.compare_digest(room.secret.encode(), word[2].encode()):
            p.code = word[1]
            if room.host: room.host.w.close()
        elif len(rooms) < ROOMS:
            room = Room()
            while not p.code or p.code in rooms: p.code = "".join(secrets.choice(LETTERS) for _ in range(5))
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


async def player(r, w):
    ip, p = "", Peer(r, w)
    try:
        ip = await hello(r, w)
        if not ip or by_ip.get(ip, 0) >= PER_IP: return
        by_ip[ip] = by_ip.get(ip, 0) + 1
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
        while True:
            await asyncio.sleep(20)
            for c in [c for c, x in rooms.items() if not x.host and time.monotonic() - x.left > KEEP]:
                for g in list(rooms.pop(c).guests.values()): g.w.close()

if __name__ == "__main__":
    try: asyncio.run(main())
    except KeyboardInterrupt: pass
