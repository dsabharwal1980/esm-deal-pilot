"""assemble_v.py <name>: video from frames in <name>/, captions in caplog_<name>.txt, narration in narr_<name>.py (N = [(caption title, voice text, card title or None, card subtitle)])."""
import glob, os, re, subprocess, json, wave, array, hashlib, sys, importlib
from PIL import Image, ImageDraw, ImageFont
V = '/workspace/Atlas/video'; sys.path.insert(0, V)
name = sys.argv[1]; mod = importlib.import_module(f'narr_{name}')
FF = subprocess.run(['python3', '-c', 'import imageio_ffmpeg as i;print(i.get_ffmpeg_exe())'], capture_output=True, text=True).stdout.strip()
RATE = 22050; D = f'{V}/voice/{name}'; os.makedirs(D, exist_ok=True)
M = f'{V}/voice/en_GB-jenny_dioco-medium.onnx'
def slug(s): return re.sub(r'[^a-z0-9]+', '_', s.lower())[:60]
lens = {}
for title, text, *_ in [('intro', mod.INTRO, None, None)] + mod.N:
    f = f'{D}/{slug(title)}.wav'
    if not os.path.exists(f) or os.path.getmtime(f) < os.path.getmtime(f'{V}/narr_{name}.py'):
        subprocess.run(['python3', '-m', 'piper', '-m', M, '-f', f, '--sentence-silence', '0.12', '--length-scale', '0.86'], input=text, text=True, capture_output=True, check=True)
    w = wave.open(f); lens[slug(title)] = w.getnframes() / w.getframerate(); w.close()
log = [(int(l.split('|')[0]), l.split('|', 1)[1].strip()) for l in open(f'{V}/caplog_{name}.txt') if '|' in l]
voice_of = {t: (t, c, sub) for t, _, c, sub in mod.N}
lapses = []; st = None
for t, k in log:
    if k == 'LAPSE_START': st = t
    elif k == 'LAPSE_END' and st: lapses.append((st, t)); st = None
anchors = [(t, k) for t, k in log if k in voice_of]
seen = set(); anchors = [(t, k) for t, k in anchors if not (k in seen or seen.add(k))]
FB = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'; FR = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
os.makedirs(f'{V}/cards/{name}', exist_ok=True)
def card(path, title, sub):
    im = Image.new('RGB', (1280, 720), (91, 33, 182)); d = ImageDraw.Draw(im)
    d.rounded_rectangle([96, 300, 156, 360], 12, fill=(255, 255, 255)); d.text((108, 316), 'DP', font=ImageFont.truetype(FB, 24), fill=(91, 33, 182))
    d.text((180, 296), title, font=ImageFont.truetype(FB, 40), fill=(255, 255, 255)); d.text((182, 352), sub or '', font=ImageFont.truetype(FR, 22), fill=(230, 222, 250))
    im.save(path)
entries, voice = [], []; t_out = 0.0; audio_end = 0.0
def add(f, d):
    global t_out
    entries.append((f, d)); t_out += d
def speak(key):
    global audio_end
    s = max(t_out, audio_end); voice.append((s, f'{D}/{key}.wav')); audio_end = s + lens[key] + 0.15
def hold_until(f, t):
    if t > t_out + 0.05: add(f, t - t_out)
c0 = f'{V}/cards/{name}/c0.png'; card(c0, mod.TITLE, mod.SUB); add(c0, 0.4); speak('intro'); hold_until(c0, audio_end + 0.3)
def ms(f): return int(re.search(r'f_(\d+)\.png', f).group(1))
frames = sorted((f for f in glob.glob(f'{V}/{name}/f_*.png') if os.path.getsize(f) > 1000), key=ms)
prev, hold, last = None, 0.0, c0; ci = 0
for j, f in enumerate(frames):
    t = ms(f)
    while anchors and anchors[0][0] <= t:
        k = anchors.pop(0)[1]; _, ct, cs = voice_of[k]
        hold_until(last, audio_end - 0.2)
        if ct:
            ci += 1; cp = f'{V}/cards/{name}/c{ci}.png'; card(cp, ct, cs); hold_until(last, audio_end + 0.2); add(cp, 2.0)
        speak(slug(k))
    nxt = ms(frames[j + 1]) if j + 1 < len(frames) else t + 1000
    d = max(0.05, min((nxt - t) / 1000.0, 1.2))
    if any(a <= t <= b for a, b in lapses):
        if j % 5: continue
        d = 0.1
    small = Image.open(f).convert('RGB').resize((320, 180))
    amber = sum(1 for r, g, b in small.getdata() if r > 200 and 120 < g < 178 and b < 60) > 20
    if amber: d = max(d, 0.45)
    elif audio_end <= t_out: d = min(d / 2.5, 0.45)
    h = hashlib.md5(Image.open(f).convert('L').resize((80, 45)).tobytes()).hexdigest()
    if h == prev and audio_end <= t_out:
        if hold >= 0.8: continue
        hold += d
    else: hold = 0.0
    prev = h; add(f, d); last = f
while anchors:
    k = anchors.pop(0)[1]; hold_until(last, audio_end - 0.2); speak(slug(k))
hold_until(last, audio_end + 0.5); add(c0, 2.0)
buf = array.array('h', [0]) * int(t_out * RATE + RATE)
for start, wf in voice:
    w = wave.open(wf); a = array.array('h', w.readframes(w.getnframes())); w.close(); o = int(start * RATE)
    buf[o:o + len(a)] = a[:max(0, len(buf) - o)]
w = wave.open(f'{D}/track.wav', 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(buf.tobytes()); w.close()
lst = f'{V}/list_{name}.txt'
with open(lst, 'w') as fh:
    for f, d in entries: fh.write(f"file '{f}'\nduration {d:.3f}\n")
    fh.write(f"file '{entries[-1][0]}'\n")
out = f'{V}/{mod.OUT}'
r = subprocess.run([FF, '-y', '-f', 'concat', '-safe', '0', '-i', lst, '-i', f'{D}/track.wav', '-vf', 'crop=1280:684:0:36,fps=15,format=yuv420p',
                    '-c:v', 'libx264', '-preset', 'medium', '-crf', '22', '-c:a', 'aac', '-b:a', '128k', '-shortest', '-movflags', '+faststart', out], capture_output=True, text=True)
print('video', round(t_out), 's · clips', len(voice), '·', r.returncode, r.stderr[-300:] if r.returncode else '', out)
