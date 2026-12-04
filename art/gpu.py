"""OpenGL compute shaders without a window, through EGL and ctypes, so no extra Python packages are needed."""
import ctypes as C, re
import numpy as np
E = C.CDLL("libEGL.so.1")
for n, r, a in (("eglGetProcAddress", C.c_void_p, [C.c_char_p]), ("eglInitialize", C.c_uint, [C.c_void_p, C.c_void_p, C.c_void_p]), ("eglBindAPI", C.c_uint, [C.c_uint]),
                ("eglChooseConfig", C.c_uint, [C.c_void_p] * 3 + [C.c_int, C.c_void_p]), ("eglCreateContext", C.c_void_p, [C.c_void_p] * 4), ("eglMakeCurrent", C.c_uint, [C.c_void_p] * 4)):
    f = getattr(E, n); f.restype = r; f.argtypes = a
def _ext(name, res, *args): return C.CFUNCTYPE(res, *args)(E.eglGetProcAddress(name))
_devs = (C.c_void_p * 16)(); _n = C.c_int()
_ext(b"eglQueryDevicesEXT", C.c_uint, C.c_int, C.c_void_p, C.c_void_p)(16, _devs, C.byref(_n))
_disp = _ext(b"eglGetPlatformDisplayEXT", C.c_void_p, C.c_uint, C.c_void_p, C.c_void_p)
for i in range(_n.value):
    D = _disp(0x313F, _devs[i], None)
    if not D or not E.eglInitialize(D, None, None): continue
    E.eglBindAPI(0x30A2); cfg = C.c_void_p(); k = C.c_int()
    E.eglChooseConfig(D, (C.c_int * 5)(0x3040, 0x0008, 0x3033, 0x0001, 0x3038), C.byref(cfg), 1, C.byref(k))
    ctx = E.eglCreateContext(D, cfg if k.value else None, None, (C.c_int * 5)(0x3098, 4, 0x30FB, 5, 0x3038))
    if ctx and E.eglMakeCurrent(D, None, None, ctx): break
else: raise SystemExit("no OpenGL 4.5 without a window here")
u, i32, f32, p, sz = C.c_uint, C.c_int, C.c_float, C.c_void_p, C.c_ssize_t
_sig = {"GetString": (C.c_char_p, u), "CreateShader": (u, u), "ShaderSource": (None, u, i32, p, p), "CompileShader": (None, u), "GetShaderiv": (None, u, u, p), "GetShaderInfoLog": (None, u, i32, p, p), "CreateProgram": (u,),
        "AttachShader": (None, u, u), "LinkProgram": (None, u), "UseProgram": (None, u), "GetUniformLocation": (i32, u, C.c_char_p), "Uniform1i": (None, i32, i32), "Uniform1f": (None, i32, f32), "Uniform3f": (None, i32, f32, f32, f32), "Uniform2f": (None, i32, f32, f32),
        "Uniform4fv": (None, i32, i32, p), "DispatchCompute": (None, u, u, u), "MemoryBarrier": (None, u), "CreateTextures": (None, u, i32, p), "TextureStorage3D": (None, u, i32, u, i32, i32, i32), "TextureStorage2D": (None, u, i32, u, i32, i32),
        "TextureParameteri": (None, u, u, i32), "BindTextureUnit": (None, u, u), "BindImageTexture": (None, u, u, i32, C.c_ubyte, i32, u, u), "ClearTexImage": (None, u, i32, u, u, p), "GetTextureImage": (None, u, i32, u, u, i32, p),
        "CreateBuffers": (None, i32, p), "NamedBufferStorage": (None, u, sz, p, u), "BindBufferBase": (None, u, u, u), "DeleteTextures": (None, i32, p), "DeleteBuffers": (None, i32, p), "GetError": (u,)}
class G: pass
for n, (r, *a) in _sig.items(): setattr(G, n, C.CFUNCTYPE(r, *a)(E.eglGetProcAddress(b"gl" + n.encode())))
FMT = {"rgba16f": (0x881A, 0x1908, 4), "rgba32f": (0x8814, 0x1908, 4), "r16f": (0x822D, 0x1903, 1), "r32f": (0x822E, 0x1903, 1), "rg16f": (0x822F, 0x8227, 2), "r32i": (0x8235, 0x8D94, 1)}


class Tex:
    """A 3D or 2D texture that shaders can read with filtering and write."""
    def __init__(s, fmt, w, h, d=0):
        s.fmt, s.size = fmt, (w, h, d); t = u(); G.CreateTextures(0x806F if d else 0x0DE1, 1, C.byref(t)); s.id = t.value
        G.TextureStorage3D(s.id, 1, FMT[fmt][0], w, h, d) if d else G.TextureStorage2D(s.id, 1, FMT[fmt][0], w, h)
        f = 0x2600 if fmt == "r32i" else 0x2601
        for k, v in ((0x2801, f), (0x2800, f), (0x2802, 0x812F), (0x2803, 0x812F), (0x8072, 0x812F)): G.TextureParameteri(s.id, k, v)
        s.clear()

    def clear(s): G.ClearTexImage(s.id, 0, 0x8D94 if s.fmt == "r32i" else FMT[s.fmt][1], 0x1404 if s.fmt == "r32i" else 0x1406, None)

    def read(s):
        w, h, d = s.size; G.MemoryBarrier(0xFFFFFFFF)
        a = np.empty((max(d, 1), h, w, FMT[s.fmt][2]), np.int32 if s.fmt == "r32i" else np.float32)
        G.GetTextureImage(s.id, 0, FMT[s.fmt][1], 0x1404 if s.fmt == "r32i" else 0x1406, a.nbytes, a.ctypes.data)
        return a if d else a[0]

    def __del__(s): t = u(s.id); G.DeleteTextures(1, C.byref(t))


class Buf:
    def __init__(s, data):
        b = u(); G.CreateBuffers(1, C.byref(b)); s.id = b.value
        G.NamedBufferStorage(s.id, data.nbytes, data.ctypes.data, 0)

    def __del__(s): b = u(s.id); G.DeleteBuffers(1, C.byref(b))


class Shader:
    """name=tex is sampled, name=(tex, "w") or "rw" is written, a Buf goes to the next binding, everything else is a uniform."""
    def __init__(s, src):
        src = "#version 450\n" + src; sh = G.CreateShader(0x91B9); b = C.c_char_p(src.encode())
        G.ShaderSource(sh, 1, C.byref(b), None); G.CompileShader(sh); ok = i32(); G.GetShaderiv(sh, 0x8B81, C.byref(ok))
        if not ok.value:
            log = C.create_string_buffer(8000); G.GetShaderInfoLog(sh, 8000, None, log)
            raise SystemExit("\n".join(f"{i + 1}: {l}" for i, l in enumerate(src.split("\n"))) + "\n" + log.value.decode())
        s.p = G.CreateProgram(); G.AttachShader(s.p, sh); G.LinkProgram(s.p); s.loc = {}
        s.local = [int((re.search(rf"local_size_{a}\s*=\s*(\d+)", src) or [0, 1])[1]) for a in "xyz"]

    def __call__(s, over, **kw):
        G.UseProgram(s.p); t = im = bb = 0
        for k, v in kw.items():
            if k not in s.loc: s.loc[k] = G.GetUniformLocation(s.p, k.encode())
            l = s.loc[k]
            if isinstance(v, Buf): G.BindBufferBase(0x90D2, bb, v.id); bb += 1
            elif isinstance(v, Tex): G.BindTextureUnit(t, v.id); G.Uniform1i(l, t); t += 1
            elif isinstance(v, tuple) and isinstance(v[0], Tex):
                G.BindImageTexture(im, v[0].id, 0, 1, 0, 0x88BA if v[1] == "rw" else 0x88B9, FMT[v[0].fmt][0]); G.Uniform1i(l, im); im += 1
            elif isinstance(v, np.ndarray): v = v.astype(np.float32); G.Uniform4fv(l, v.size // 4, v.ctypes.data)
            elif isinstance(v, (int, np.integer)): G.Uniform1i(l, int(v))
            elif isinstance(v, (float, np.floating)): G.Uniform1f(l, float(v))
            elif len(v) == 2: G.Uniform2f(l, *map(float, v))
            else: G.Uniform3f(l, *map(float, v))
        G.DispatchCompute(*[-(-int(a) // b) for a, b in zip(tuple(over) + (1,) * (3 - len(over)), s.local)]); G.MemoryBarrier(0xFFFFFFFF)
        e = G.GetError()
        if e: raise SystemExit(f"OpenGL error {e:x} with {list(kw)}")
