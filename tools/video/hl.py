"""hl.py click "<text regex>" [wait]   -> highlight the button/link whose text matches, then click it
   hl.py mark "<placeholder or label regex>" [secs]  -> highlight an input/select (then type into it with playwright-cli)
   hl.py markcss "<css selector>" [secs]
The highlight is an amber outline with a "Click" / "Type" label, so a viewer sees what the seller is doing."""
import json, os, subprocess, sys, time
mode, pat = sys.argv[1], sys.argv[2]
wait = float(sys.argv[3]) if len(sys.argv) > 3 else (1.3 if mode == 'click' else 1.4)
js = """() => {
 const mode = __MODE__, pat = __PAT__, ms = __MS__, nth = __NTH__;
 const re = new RegExp(pat, 'i'); const norm = (e) => (e.innerText || e.value || e.getAttribute('aria-label') || '').replace(/\\s+/g, ' ').trim();
 let el = null;
 if (mode === 'click') el = [...document.querySelectorAll('button,a,[role=button],[role=tab],label,input[type=checkbox]')].filter(e => e.offsetParent !== null && re.test(norm(e)))[nth];
 else if (mode === 'mark') el = [...document.querySelectorAll('input,select,textarea')].filter(e => e.offsetParent !== null && (re.test(e.placeholder || '') || re.test(e.getAttribute('aria-label') || '') || re.test(e.value || '') || re.test((e.closest('label')?.innerText) || '')))[0];
 else if (mode === 'row') el = [...document.querySelectorAll('tr')].filter(t => t.offsetParent !== null && re.test(t.innerText.replace(/\s+/g, ' ')))[0]?.querySelector('input[type=checkbox]');
 else el = document.querySelector(pat);
 if (!el) return 'NOT FOUND';
 el.scrollIntoView({ block: 'center', inline: 'nearest' });
 const r = el.getBoundingClientRect();
 document.querySelectorAll('.dp-hl').forEach(x => x.remove());
 const box = document.createElement('div'); box.className = 'dp-hl';
 box.style.cssText = `position:fixed;left:${r.left - 6}px;top:${r.top - 6}px;width:${r.width + 12}px;height:${r.height + 12}px;border:3px solid #f59e0b;border-radius:12px;box-shadow:0 0 0 6px rgba(245,158,11,.30),0 6px 20px rgba(0,0,0,.18);z-index:100000;pointer-events:none;transition:box-shadow .3s`;
 const tag = document.createElement('div'); tag.className = 'dp-hl'; tag.textContent = mode === 'click' || mode === 'row' ? 'Click' : 'Type';
 const top = r.top > 40 ? r.top - 34 : r.bottom + 10;
 tag.style.cssText = `position:fixed;left:${Math.max(8, r.left)}px;top:${top}px;background:#f59e0b;color:#20123f;font:700 13px/1 Figtree Variable,Figtree,system-ui,sans-serif;padding:6px 10px;border-radius:999px;z-index:100001;pointer-events:none;box-shadow:0 4px 12px rgba(0,0,0,.2)`;
 document.body.appendChild(box); document.body.appendChild(tag);
 let on = true; const t = setInterval(() => { box.style.boxShadow = (on = !on) ? '0 0 0 10px rgba(245,158,11,.18),0 6px 20px rgba(0,0,0,.18)' : '0 0 0 4px rgba(245,158,11,.40),0 6px 20px rgba(0,0,0,.18)'; }, 350);
 setTimeout(() => { if (mode === 'click' || mode === 'row') el.click(); }, ms);
 setTimeout(() => { clearInterval(t); box.remove(); tag.remove(); }, ms + 700);
 return 'ok: ' + norm(el).slice(0, 50);
}""".replace('__MODE__', json.dumps(mode)).replace('__PAT__', json.dumps(pat)).replace('__MS__', str(int(wait * 1000))).replace('__NTH__', os.environ.get('NTH', '0'))
r = subprocess.run(['playwright-cli', 'eval', js], capture_output=True, text=True)
out = [l for l in r.stdout.splitlines() if l.strip().startswith('"')]
print(f'[{mode} {pat}]', out[0] if out else r.stdout[:120].replace('\n', ' '))
time.sleep(wait + 0.4)
