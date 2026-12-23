# Gymnopédie No. 1 (Erik Satie, 1888, publiek domein) als 16-bit (SNES-achtige) chiptune.
# Bron: Mutopia Project, ftp/SatieE/gymnopedie_1 (CC0, Evin Robertson).
# Maken: lilypond -dno-print-pages gymnopedie_1.ly  -> gymnopedie_1.midi
#        python3 gymnopedie_chiptune.py gymnopedie_1.midi gym.wav
#        ffmpeg -i gym.wav -c:a libvorbis -q:a 5 assets/music/gymnopedie.ogg
# Melodie: zachte "bel" (pulse 12,5% + sinus, vibrato), akkoorden: warme pad van twee
# licht ontstemde pulsgolven met trage aanzet, bas: 4-bit driehoek. Stereo-echo en galm.
import sys, mido, numpy as np
SR = 32000
mid = mido.MidiFile(sys.argv[1])
notes = []
on = {}
t = 0.0
for msg in mid:
    t += msg.time
    if msg.type == 'note_on' and msg.velocity > 0:
        on.setdefault((msg.channel, msg.note), []).append((t, msg.velocity))
    elif msg.type in ('note_off', 'note_on'):
        k = (msg.channel, msg.note)
        if on.get(k):
            s, v = on[k].pop(0)
            notes.append((s, t, msg.note, v, msg.channel))
total = max(n[1] for n in notes) + 4.0
print("noten", len(notes), "duur", round(total, 1))
L = np.zeros(int(total * SR) + SR)
R = np.zeros_like(L)

def osc(kind, f, n, det=0.0):
    tt = np.arange(n) / SR
    vib = 1.0 + 0.005 * np.sin(2 * np.pi * 4.8 * tt) * np.clip(tt * 1.5 - 0.4, 0, 1)
    ph = np.cumsum(f * (1.0 + det) * vib / SR) % 1.0
    if kind == "bell":
        return 0.55 * np.where(ph < 0.125, 1.0, -0.14) + 0.6 * np.sin(2 * np.pi * ph)
    if kind == "pad":
        return np.where(ph < 0.5, 0.5, -0.5) * 0.6 + 0.4 * (2 * ph - 1) * 0.5
    tri = 4 * np.abs(ph - 0.5) - 1
    return np.round(tri * 8) / 8

# Rol per noot. Rechterhand (kanaal 0): de akkoorden zijn telkens 2+ noten met dezelfde lengte
# op dezelfde aanslag; alles wat daar niet bij hoort is melodie. Linkerhand: laag = bas, rest = akkoord.
from collections import defaultdict, Counter
role = {}
groups = defaultdict(list)
for i, n in enumerate(notes):
    if n[4] == 0:
        groups[round(n[0], 3)].append(i)
    else:
        role[i] = "bass" if n[2] < 50 else "pad"
for k, idx in groups.items():
    durs = Counter(round(notes[i][1] - notes[i][0], 2) for i in idx)
    for i in idx:
        d = round(notes[i][1] - notes[i][0], 2)
        role[i] = "pad" if durs[d] >= 2 else "mel"
print("melodie", sum(1 for r in role.values() if r == "mel"))
for i, (s, e, p, v, ch) in enumerate(notes):
    f = 440.0 * 2 ** ((p - 69) / 12)
    dur = max(e - s, 0.1)
    if role[i] == "mel":     # melodie
        rel, n = 0.9, None
        n = int((dur + rel) * SR); tt = np.arange(n) / SR
        w = osc("bell", f, n)
        env = np.minimum(tt / 0.01, 1.0) * (0.45 + 0.55 * np.exp(-tt * 2.2))
        env = np.where(tt < dur, env, env * np.exp(-(tt - dur) / 0.35))
        amp, pan = 0.2, 0.0
    elif role[i] == "pad":   # akkoorden
        rel = 0.8
        n = int((dur + rel) * SR); tt = np.arange(n) / SR
        w = 0.5 * (osc("pad", f, n, 0.003) + osc("pad", f, n, -0.003))
        env = np.minimum(tt / 0.12, 1.0)
        env = np.where(tt < dur, env, np.exp(-(tt - dur) / 0.3))
        amp, pan = 0.07, (0.35 if p % 2 else -0.35)
    else:           # bas
        rel = 0.5
        n = int((dur + rel) * SR); tt = np.arange(n) / SR
        w = osc("tri", f, n)
        env = np.minimum(tt / 0.006, 1.0) * (0.6 + 0.4 * np.exp(-tt * 1.5))
        env = np.where(tt < dur, env, env * np.exp(-(tt - dur) / 0.2))
        amp, pan = 0.3, 0.0
    sig = w * env * amp * (0.6 + v / 320.0)
    i0 = int(s * SR)
    L[i0:i0 + n] += sig * (1.0 - pan) * 0.8
    R[i0:i0 + n] += sig * (1.0 + pan) * 0.8

def smooth(x):
    return np.convolve(x, np.ones(4) / 4, mode="same")
L, R = smooth(L), smooth(R)
# Ping-pong-echo (stippel-achtig, 3/8 van een tel) en een korte galm
wl, wr = np.zeros_like(L), np.zeros_like(R)
for k, (d, g) in enumerate([(0.32, 0.3), (0.64, 0.2), (0.96, 0.13), (1.28, 0.08)]):
    di = int(d * SR)
    src_l, src_r = (R, L) if k % 2 == 0 else (L, R)
    wl[di:] += src_l[:-di] * g
    wr[di:] += src_r[:-di] * g
for d, g in [(0.047, 0.22), (0.071, 0.18), (0.113, 0.14), (0.151, 0.1)]:
    di = int(d * SR)
    wl[di:] += L[:-di] * g
    wr[di:] += R[:-di] * g
L, R = L + wl, R + wr
m = max(np.max(np.abs(L)), np.max(np.abs(R))) * 1.1
L, R = L / m, R / m
L, R = np.round(L * 4096) / 4096, np.round(R * 4096) / 4096
import wave as wv
pcm = np.empty(len(L) * 2, dtype=np.int16)
pcm[0::2] = (L * 32767).astype(np.int16)
pcm[1::2] = (R * 32767).astype(np.int16)
with wv.open(sys.argv[2], "wb") as f:
    f.setnchannels(2); f.setsampwidth(2); f.setframerate(SR); f.writeframes(pcm.tobytes())
