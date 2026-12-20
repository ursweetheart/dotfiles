#!/usr/bin/env python3
"""Usage: vibrance.py OUTPUT STRENGTH   (1.0 = normal). Sets the output's CTM property.

Laptop screen (eDP-1) defaults, recorded 2026-12-20 before any change:
  CTM 1 0 0 / 0 1 0 / 0 0 1, Gamma 1.0:1.0:1.0, Brightness 1.0,
  Broadcast RGB Automatic, Colorspace Default
Restore them with:  vibrance.py eDP-1 1.0

`xrandr --set CTM` misplaces the values on this machine, hence the direct Xlib call.
"""
import re, subprocess, sys
from ctypes import CDLL, POINTER, byref, c_int, c_long, c_ulong, c_void_p, c_char_p

output, s = sys.argv[1], float(sys.argv[2])
assert 0 <= s <= 2, "strength must be between 0 and 2"
luma = (0.2126, 0.7152, 0.0722)
want = [(1 - s) * luma[c] + (s if r == c else 0) for r in range(3) for c in range(3)]
words = []
for x in want:  # S31.32 sign-magnitude, low word first
    v = int(round(abs(x) * 2**32)) | ((x < 0) << 63)
    words += [v & 0xffffffff, v >> 32]

q = subprocess.run(["xrandr", "--verbose"], capture_output=True, text=True, check=True).stdout
xid = int(re.search(rf"^{re.escape(output)} connected.*?Identifier: (0x[0-9a-f]+)", q, re.M | re.S)[1], 16)

X, R = CDLL("libX11.so.6"), CDLL("libXrandr.so.2")
X.XOpenDisplay.restype = c_void_p
X.XInternAtom.argtypes = [c_void_p, c_char_p, c_int]; X.XInternAtom.restype = c_ulong
X.XSync.argtypes = [c_void_p, c_int]
R.XRRChangeOutputProperty.argtypes = [c_void_p, c_ulong, c_ulong, c_ulong, c_int, c_int, c_void_p, c_int]
R.XRRGetOutputProperty.argtypes = [c_void_p, c_ulong, c_ulong, c_long, c_long, c_int, c_int, c_ulong,
    POINTER(c_ulong), POINTER(c_int), POINTER(c_ulong), POINTER(c_ulong), POINTER(POINTER(c_long))]
d = X.XOpenDisplay(None)
atom = X.XInternAtom(d, b"CTM", 1)
assert d and atom, "no X display or no CTM support"
R.XRRChangeOutputProperty(d, xid, atom, 19, 32, 0, (c_long * 18)(*words), 18)  # 19 = XA_INTEGER
X.XSync(d, 0)

t, f, n, left, data = c_ulong(), c_int(), c_ulong(), c_ulong(), POINTER(c_long)()
R.XRRGetOutputProperty(d, xid, atom, 0, 100, 0, 0, 0, byref(t), byref(f), byref(n), byref(left), byref(data))
assert [data[i] & 0xffffffff for i in range(n.value)] == words, "readback does not match"
print(output, "strength", s, "matrix", [round(x, 3) for x in want])
