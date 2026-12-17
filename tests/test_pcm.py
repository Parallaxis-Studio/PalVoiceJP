"""Exercise the native PCM renderer with deterministic signals. No device needed."""
import ctypes as c
import math
from pathlib import Path

dll = c.CDLL(str(Path(__file__).resolve().parents[1] / "work/pcm.dll"))
render = dll.test_pcm
render.argtypes = [c.POINTER(c.c_int16), c.POINTER(c.c_int16), c.c_uint, c.c_uint, c.c_uint]
render.restype = None

for freq in (150, 271, 523, 960):
    n = 32000
    src = (c.c_int16 * n)(*(round(24000 * math.sin(math.tau * freq * i / n)) for i in range(n)))
    out = (c.c_int16 * n)()
    original = bytes(src)
    for gain in (0, 250, 500, 1000):
        render(out, src, n, gain, gain)
        assert bytes(src) == original
        if gain == 1000:
            assert bytes(out) == original
        if gain == 0:
            assert not any(out)
        scale = math.sqrt(sum(x*x for x in out) / sum(x*x for x in src))
        assert abs(scale - gain * .001) < .0002

src = (c.c_int16 * 640)(*([32767, -32768] * 320))
out = (c.c_int16 * 640)()
for a, b in [(0, 1000), (1000, 0), (1000, 500)]:
    render(out, src, 640, a, b)
    assert all(abs(x - y * b * .001) <= .51 for x, y in zip(out[159:], src[159:]))
    assert all(abs(abs(x) - abs(y)) < 210 for x, y in zip(out, out[1:]))
print("PASS native volume, mute, unity, immutable source, ramp")
