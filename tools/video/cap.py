"""cap.py "<title>" "<text>"  -> a caption bar at the bottom of the page (kept until replaced). No arguments hides it."""
import json, subprocess, sys
t = sys.argv[1] if len(sys.argv) > 1 else ''
x = sys.argv[2] if len(sys.argv) > 2 else ''
js = """() => { let c=document.getElementById('dp-cap');
 if(!c){ c=document.createElement('div'); c.id='dp-cap';
   c.style.cssText='position:fixed;left:50%;bottom:92px;transform:translateX(-50%);z-index:99999;max-width:880px;width:max-content;background:rgba(32,18,63,.93);color:#fff;padding:12px 18px;border-radius:14px;font:14px/1.45 "Figtree Variable",Figtree,system-ui,sans-serif;box-shadow:0 8px 30px rgba(0,0,0,.25);pointer-events:none';
   document.body.appendChild(c); }
 const t=__T__, x=__X__;
 if(!t && !x){ c.style.display='none'; return 0; }
 c.style.display='block'; c.innerHTML='';
 const a=document.createElement('div'); a.style.cssText='font-weight:700;font-size:15px;margin-bottom:2px'; a.textContent=t;
 const b=document.createElement('div'); b.style.opacity='.92'; b.textContent=x; c.appendChild(a); c.appendChild(b); return 1; }""".replace("__T__", json.dumps(t)).replace("__X__", json.dumps(x))
if __import__('os').environ.get('SHOW_CAP'): subprocess.run(['playwright-cli', 'eval', js], capture_output=True, text=True)
import time as _t
import os as _os
with open(_os.environ.get('CAPLOG', '/workspace/Atlas/video/caplog.txt'), 'a') as _f: _f.write(f"{int(_t.time() * 1000)}|{t}\n")
