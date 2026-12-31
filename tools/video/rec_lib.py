"""Recording helpers: captions, highlighted clicks and typing, waits on what the page shows."""
import os, re, subprocess, sys, time
V = '/workspace/Atlas/video'
APP = 'https://YOUR-ORG--c.my.salesforce.app/app/c__ESM_Deal_Pilot'

def pw(*a, timeout=60):
    return subprocess.run(['playwright-cli', *a], capture_output=True, text=True, timeout=timeout).stdout

def cap(title, text=''):
    subprocess.run(['python3', f'{V}/cap.py', title, text], env=os.environ)
    print('CAP', title, flush=True)

def mark(k): subprocess.run(['python3', f'{V}/mark.py', k], env=os.environ)

def click(pat, wait=1.3, nth=0):
    env = dict(os.environ, NTH=str(nth))
    r = subprocess.run(['python3', f'{V}/hl.py', 'click', pat, str(wait)], capture_output=True, text=True, env=env).stdout.strip()
    print(r, flush=True)
    return 'NOT FOUND' not in r

def snapshot(): return pw('snapshot')

def ref_of(pattern):
    """ref of a textbox whose name or placeholder matches"""
    lines = snapshot().splitlines()
    rx = re.compile(pattern, re.I)
    for i, l in enumerate(lines):
        if 'textbox' in l:
            m = re.search(r'ref=([a-z0-9]+)', l)
            ctx = l + (lines[i + 1] if i + 1 < len(lines) else '')
            if m and rx.search(ctx): return m.group(1)
    return None

def typ(pattern, text, hl_secs=1.2):
    """highlight an input (Type), then fill it"""
    subprocess.run(['python3', f'{V}/hl.py', 'mark', pattern, str(hl_secs)], capture_output=True, text=True)
    r = ref_of(pattern)
    if not r: print('NO INPUT', pattern, flush=True); return False
    # type it so the viewer sees it appear
    pw('click', r); pw('fill', r, '')
    pw('type', text)
    return True

def press(k): pw('press', k)

def goto(url, settle=14):
    pw('goto', url, timeout=90); time.sleep(settle)

def text_on_page():
    return pw("eval", "() => document.body.innerText", timeout=60).replace("\\n", "\n")

def wait_for(pattern, timeout=180, every=4):
    rx = re.compile(pattern, re.I); t0 = time.time()
    while time.time() - t0 < timeout:
        if rx.search(text_on_page()): return True
        time.sleep(every)
    print('TIMEOUT waiting for', pattern, flush=True); return False

def scroll_to(text_pat, offset=-120):
    js = "() => { const re = new RegExp(%r, 'i'); const el = [...document.querySelectorAll('h1,h2,h3,section,div,p,span,button')].find(e => e.offsetParent !== null && re.test((e.innerText||'').slice(0,200)) && e.children.length < 40); if (el) { el.scrollIntoView({block:'start'}); window.scrollBy(0, %d); return 'ok'; } return 'no'; }" % (text_pat, offset)
    pw('eval', js)

def top(): pw('eval', '() => window.scrollTo(0,0)')

def sleep(s): time.sleep(s)

def start_rec(name):
    d = f'{V}/{name}'
    subprocess.run(['rm', '-rf', d]); os.makedirs(d)
    open(f'{V}/caplog_{name}.txt', 'w').close()
    os.environ['CAPLOG'] = f'{V}/caplog_{name}.txt'
    return subprocess.Popen(['bash', f'{V}/rec.sh', d])

def stop_rec(name, p):
    open(f'{V}/{name}/STOP', 'w').close(); p.wait(timeout=30)
