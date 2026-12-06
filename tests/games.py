"""The list of public games in tools/relay.py: who is on it, who isn't, and the count the main menu shows.
python3 tests/games.py        Starts its own relay."""
import asyncio, base64, os, struct, sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))
import relay

PORT = 41395
fails = 0


def check(ok, what):
    global fails
    print(("  ok    " if ok else "  FAIL  ") + what)
    fails += not ok


class Client:
    async def open(self):
        self.r, self.w = await asyncio.open_connection("127.0.0.1", PORT)
        key = base64.b64encode(os.urandom(16)).decode()
        self.w.write(f"GET / HTTP/1.1\r\nHost: x\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n".encode())
        await self.r.readuntil(b"\r\n\r\n")
        self.got = []
        self.task = asyncio.create_task(self._read())
        return self

    def say(self, t):
        d, mask = t.encode(), os.urandom(4)
        d = bytes(b ^ mask[i % 4] for i, b in enumerate(d))
        self.w.write(bytes([0x81, 0x80 | len(d)]) + mask + d)

    async def _read(self):
        try:
            while True:
                a, b = await self.r.readexactly(2)
                n = b & 127
                if n == 126: n = struct.unpack(">H", await self.r.readexactly(2))[0]
                d = await self.r.readexactly(n)
                if a & 15 == 1: self.got.append(d.decode())
        except (asyncio.IncompleteReadError, ConnectionError):
            pass

    async def word(self, start, secs=6.0):
        """The first message since the last call that begins so."""
        for _ in range(int(secs * 20)):
            for i, m in enumerate(self.got):
                if m.startswith(start):
                    del self.got[:i + 1]
                    return m
            await asyncio.sleep(0.05)
        return ""

    def close(self):
        self.task.cancel()
        self.w.close()


async def listed(c, build="B7"):
    c.got.clear()
    c.say(f"list {build}")
    return (await c.word("games", 3)).split("\n")[1:]


async def main():
    server = await asyncio.start_server(relay.player, "127.0.0.1", PORT)
    h, look = await Client().open(), await Client().open()
    h.say("host")
    code = (await h.word("code")).split()[1]
    check(await listed(look) == [], "a new game is not on the list before its host says so")
    h.say("info B7 1 1 2 0 Anna Bell")
    await asyncio.sleep(0.2)
    check(await listed(look) == [f"{code} 1 2 0 Anna Bell"], "a public game is listed with its places and host")
    check(await listed(look, "B8") == [], "other builds don't see it")
    look.say("watch B7 0.13.0")
    m = await look.word("open", 3)
    check(m == "open 1", "watchers of the build hear how many games wait: " + m)
    h.say("info B7 1 1 2 1 Anna Bell")
    await asyncio.sleep(0.2)
    check(await listed(look) == [f"{code} 1 2 1 Anna Bell"], "a battle under way stays on the list, marked")
    check(relay.waiting("B7") == 0, "but doesn't count as waiting")
    g = await Client().open()
    g.say(f"join {code}")
    check(await g.word("ok", 3) == "ok", "the code from the list lets a guest in")
    g.say("info B7 1 5 8 0 Mallory")
    await asyncio.sleep(0.2)
    check(await listed(look) == [f"{code} 1 2 1 Anna Bell"], "a guest can't change what the list says")
    h.say("info B7 1 9 99 0 Anna")
    await asyncio.sleep(0.2)
    check(await listed(look) == [f"{code} 8 8 0 Anna"], "places are kept between 0 and 8")
    h.say("info B7 1 x 2 0 Anna")
    await asyncio.sleep(0.2)
    check(await listed(look) == [], "nonsense takes it off the list")
    h.say("info B7 1 1 2 0 Anna")
    await asyncio.sleep(0.2)
    h.say("info 0 0 0 0 0")
    await asyncio.sleep(0.2)
    check(await listed(look) == [], "a private game is not listed")
    h.say("info B7 1 1 2 0 Anna")
    h2 = await Client().open()
    h2.say("host")
    code2 = (await h2.word("code")).split()[1]
    h2.say("info B7 1 0 4 0 Bob")
    await asyncio.sleep(0.2)
    check(await listed(look) == [f"{code} 1 2 0 Anna", f"{code2} 0 4 0 Bob"], "games with free places come first")
    h.close()
    await asyncio.sleep(0.3)
    check(await listed(look) == [f"{code2} 0 4 0 Bob"], "a game whose host is gone leaves the list")
    q = relay.Room(True)
    relay.rooms["QQQQQ"] = q
    q.host = h2
    relay.info(q, "info B7 1 1 2 0 Duel".split())
    check(q.info is None, "quick matches are never listed")
    for x in (look, g, h2): x.close()
    server.close()
    print("All good" if not fails else f"{fails} failed")

asyncio.run(main())
sys.exit(1 if fails else 0)
