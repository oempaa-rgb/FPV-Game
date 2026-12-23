# Clair de Lune (Debussy, publiek domein) als 8/16-bit chiptune voor de Dojo.
# Bron: Mutopia Project, ftp/DebussyC/L75/debussy_Ste_Bergamesq_Clair (CC0, Keith OHara).
# Maken: lilypond -dno-print-pages debussy_Ste_Bergamesq_Clair.ly  -> .midi
#        python3 clair_de_lune_chiptune.py debussy_Ste_Bergamesq_Clair.midi cdl.wav
#        ffmpeg -i cdl.wav -c:a libvorbis -q:a 4 assets/music/dojo_clair.ogg
# Hoog = pulse 25% (melodie), midden = pulse 50% (akkoorden), laag = 4-bit driehoek (bas).
import sys, mido, numpy as np
SR = 32000
mid = mido.MidiFile(sys.argv[1])
notes = []  # (start, end, pitch, vel, track)
on = {}
# Itereren over de MidiFile geeft tijden in seconden (met alle tempowisselingen)
t = 0.0
for msg in mid:
    t += msg.time
    if msg.type == 'note_on' and msg.velocity > 0:
        on[(msg.channel, msg.note)] = (t, msg.velocity)
    elif msg.type in ('note_off', 'note_on'):
        k = (msg.channel, msg.note)
        if k in on:
            s, v = on.pop(k)
            notes.append((s, t, msg.note, v, msg.channel))
total = max(n[1] for n in notes) + 3.0
print("noten", len(notes), "duur", round(total, 1))
out = np.zeros(int(total * SR) + SR, dtype=np.float64)

def wave(kind, f, n, phase0=0.0):
    tt = np.arange(n) / SR
    vib = 1.0 + 0.004 * np.sin(2 * np.pi * 5.2 * tt) * np.clip(tt * 2.0 - 0.3, 0, 1)
    ph = (np.cumsum(f * vib / SR) + phase0) % 1.0
    if kind == "pulse25":
        return np.where(ph < 0.25, 1.0, -1.0) * 0.8
    if kind == "pulse50":
        return np.where(ph < 0.5, 1.0, -1.0) * 0.6
    # driehoek met 4-bit trapjes (NES-achtig)
    tri = 4 * np.abs(ph - 0.5) - 1
    return np.round(tri * 8) / 8

for (s, e, p, v, ch) in notes:
    f = 440.0 * 2 ** ((p - 69) / 12)
    dur = max(e - s, 0.08)
    rel = 0.35
    n = int((dur + rel) * SR)
    if p >= 72:
        kind, amp = "pulse25", 0.16
    elif p >= 55:
        kind, amp = "pulse50", 0.09
    else:
        kind, amp = "tri", 0.26
    w = wave(kind, f, n)
    tt = np.arange(n) / SR
    env = np.minimum(tt / 0.008, 1.0) * (0.55 + 0.45 * np.exp(-tt * 3.0))
    held = tt < dur
    env = np.where(held, env, env * np.exp(-(tt - dur) / 0.12))
    i0 = int(s * SR)
    out[i0:i0 + n] += w * env * amp * (0.5 + v / 254.0)

# zachte "dojo-galm": een paar echo's + lichte lowpass
k = np.ones(3) / 3
out = np.convolve(out, k, mode="same")
wet = np.zeros_like(out)
for d, g in [(0.23, 0.28), (0.37, 0.2), (0.61, 0.13), (0.89, 0.08)]:
    di = int(d * SR)
    wet[di:] += out[:-di] * g
out = out + wet
out /= np.max(np.abs(out)) * 1.12
# 12-bit-achtige kwantisatie voor het 16-bit-gevoel
out = np.round(out * 2048) / 2048
import wave as wv
pcm = (out * 32767).astype(np.int16)
with wv.open(sys.argv[2], "wb") as f:
    f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes(pcm.tobytes())
