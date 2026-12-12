"""The quick match of tools/relay.py: who plays whom, and what happens when somebody says no or isn't there.
python3 tests/quick.py        Starts its own relay with short waits."""
import asyncio, base64, os, struct, sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))
import relay

relay.ASK = 2
PORT = 41397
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


async def main():
    server = await asyncio.start_server(relay.player, "127.0.0.1", PORT)
    ticks = asyncio.create_task(loop())
    a, b, c, d = [await Client().open() for _ in range(4)]

    a.say("seek B1 0.12.0 usa Anna")
    m = await a.word("count")
    check(m.startswith("count 1"), "one searches: " + m)
    c.say("seek B2 0.11.0 russia Carl")
    check(await c.word("count") == "count 1 0", "another version is counted on its own")
    b.say("seek B1 0.12.0 usa Ben")
    fa, fb = await a.word("found", 1.0), await b.word("found", 1.0)
    check({fa.split()[1], fb.split()[1]} == {"usa", "russia"} and fa.endswith("Ben") and fb.endswith("Anna"), f"both want the USA: they meet at once, the server draws: {fa!r} {fb!r}")
    check(await c.word("found", 0.5) == "", "never with another version")
    a.say("yes")
    b.say("no")
    check(await a.word("back") == "back", "Ben says no: Anna waits again")
    b.say("seek B1 0.12.0 russia Ben")
    fa, fb = await a.word("found"), await b.word("found")
    check(fa == "found usa Ben" and fb == "found russia Anna", "Ben comes back for the other side")
    a.say("yes")
    b.say("yes")
    la, lb = await a.word("lead"), await b.word("follow")
    check(la.startswith("lead ") and lb.startswith("follow "), f"both yes: {la!r} {lb!r}")
    code, secret = la.split()[1], la.split()[2]
    check(lb.split()[1] == code and la.split()[3] == "usa" and lb.split()[2] == "russia", "same code, the sides they wanted")
    check(relay.rooms[code].duel and relay.rooms[code].secret == secret, "the room is ready for its host")

    d.say("seek B2 0.11.0 any Dora")
    fc, fd = await c.word("found"), await d.word("found")
    check(fc == "found russia Dora" and fd == "found usa Carl", "any side takes the other one")
    c.say("yes")
    check(await c.word("back", 4) == "back", "Dora doesn't answer: Carl waits again")
    check(await d.word("out") == "out" and relay.watchers[next(p for p in relay.watchers if relay.watchers[p].name == "Dora")].state == "", "and Dora is out")

    e = await Client().open()
    e.say("seek B2 0.11.0 any Emil")
    check(await c.word("found") == "found russia Emil", "Carl gets the next one")
    e.close()
    check(await c.word("back") == "back", "who closes the game is gone, the other waits again")
    c.say("stop")
    await asyncio.sleep(0.3)
    check(sum(s.state == "wait" for s in relay.watchers.values()) == 0, "stop: nobody waits")

    f, g = await Client().open(), await Client().open()
    f.say("watch B3 0.13.0")
    g.say("watch B3 0.13.0")
    await asyncio.sleep(0.2)
    check(await c.word("count 0 0 0.13.0", 1.5) == "", "one address alone doesn't make a newer version")
    relay.newer["0.13.0"].add("10.0.0.2")      # Here everybody comes from the same one.
    c.got.clear()
    f.got.clear()
    m = await c.word("count", 4)
    check(m.endswith(" 0.13.0"), "an older version hears of the newer one: " + m)
    m = await f.word("count", 4)
    check(len(m.split()) == 3, "the newest doesn't: " + m)
    for x in (a, b, c, d, f, g): x.close()

    await ladder()
    ticks.cancel()
    server.close()
    print("All good" if not fails else f"{fails} failed")


async def ladder():
    """1v1s between players who said who they are, from two addresses, change the rating."""
    import tempfile, json
    relay.WAIT = 1
    keys = {n: os.urandom(16).hex() for n in ("Hanna", "Ivan", "Jo")}
    h, i = await Client().open(), await Client().open()
    h.say(f"me {keys['Hanna']} Hanna")
    i.say(f"me {keys['Ivan']} Ivan")
    m = await h.word("me ")
    check(m == "me 1000 0 0 0 0 Hanna", "a new player starts at 1000 without a rank: " + m)
    check(await h.word("top") == "top", "and the ladder is empty")

    async def duel(rated, said_h, said_i):
        h.say("seek B9 0.15.0 usa Hanna")
        i.say("seek B9 0.15.0 russia Ivan")
        await h.word("found")
        f = await h.word("foe")
        h.say("yes")
        i.say("yes")
        la, lb = await h.word("lead"), await i.word("follow")
        check(la.endswith(" rated") == rated and lb.endswith(" rated") == rated, f"rated {rated}: {la!r} {lb!r}, {f!r}")
        c = la.split()[1]
        if said_h: h.say(f"result {c} {keys['Hanna']} {said_h}")
        if said_i: i.say(f"result {c} {keys['Ivan']} {said_i}")
        return c

    await duel(False, "", "")
    check(not relay.duels, "from the same address nothing counts")
    for p in relay.watchers:
        if p.who == relay.hashed(keys["Ivan"]): p.ip = "10.9.9.9"
    h.got.clear()
    c = await duel(True, "win", "loss")
    m = await h.word("me ")
    check(m == "me 1020 1 1 1 20 Hanna", "both agree: Hanna wins 20 and leads: " + m)
    t = await h.word("top")
    check(t == "top\n1020 1 1 Hanna\n980 1 0 Ivan", "the ladder: " + repr(t))
    check(await i.word("me ") == "me 980 1 0 2 -20 Ivan", "Ivan hears his own")
    i.say(f"result {c} {keys['Ivan']} win")
    await asyncio.sleep(0.3)
    check(relay.ladder[relay.hashed(keys["Ivan"])]["r"] == 980, "a settled duel can't be reported again")
    await duel(True, "win", "win")
    await asyncio.sleep(0.3)
    check(relay.ladder[relay.hashed(keys["Hanna"])]["g"] == 1 and not relay.duels, "both say they won: it doesn't count")
    c = await duel(True, "", "")
    h.say(f"result {c} {os.urandom(16).hex()} win")
    await asyncio.sleep(0.3)
    check(not relay.duels[c].said, "a stranger's key can't report")
    i.say(f"result {c} {keys['Ivan']} win")
    await asyncio.sleep(1.8)
    check(relay.ladder[relay.hashed(keys["Ivan"])]["g"] == 2 and relay.ladder[relay.hashed(keys["Ivan"])]["w"] == 1, "only Ivan says something (Hanna closed the game): after a while it counts")
    j = await Client().open()
    j.say(f"me {keys['Jo']} hanna")
    check(await j.word("taken") == "taken hanna", "a name on the ladder is taken, also in other letters")
    check((await j.word("me ")).endswith(" Admiral"), "and the new player keeps the old one")
    h.got.clear()
    h.say(f"me {keys['Hanna']} Hanna the Second")
    check((await h.word("me ")).endswith(" Hanna the Second"), "a player can change the name")
    relay.ladder_file = os.path.join(tempfile.mkdtemp(), "ladder.json")
    relay.save()
    text = open(relay.ladder_file).read()
    before = dict(relay.ladder)
    relay.ladder = {}
    relay.load()
    check(len(relay.ladder) == 2 and all(relay.ladder[k] == before[k] for k in relay.ladder), "the ladder comes back from its file, only who played")
    check("10.9.9.9" not in text and "127.0.0.1" not in text and keys["Hanna"] not in text, "no addresses and no keys in it")
    relay.ladder_file = ""
    for x in (h, i, j): x.close()


async def loop():
    n = 0
    while True:
        await asyncio.sleep(0.25)
        n += 1
        relay.tick()
        if n % 4 == 0:
            cs = relay.counts()
            for p, s in list(relay.watchers.items()): relay.tell(p, s, cs)

asyncio.run(main())
sys.exit(1 if fails else 0)
