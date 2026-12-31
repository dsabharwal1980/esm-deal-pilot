"""Helpers for the converged flow: the deal path's Next box, Coworker asks, prepared changes (review, apply, undo)."""
import re, json, time
from rec_lib import *

def js_click_in(text_pat, btn_pat, nth=0):
    """click a visible button (matching btn_pat) inside the nearest block whose text matches text_pat"""
    js = ("() => { const re=new RegExp(%r,'i'), rb=new RegExp(%r,'i'); const bs=[...document.querySelectorAll('button')].filter(b=>b.offsetParent!==null && !b.disabled && rb.test((b.innerText||b.title||'').trim()));"
          " for (const b of bs) { let p=b; for (let i=0;i<8 && p;i++) { p=p.parentElement; if (p && re.test((p.innerText||'').slice(0,600))) break; } if (p && re.test((p.innerText||'').slice(0,600))) { b.scrollIntoView({block:'center'}); const r=b.getBoundingClientRect(); return JSON.stringify([r.x+r.width/2, r.y+r.height/2]); } } return 'no'; }") % (text_pat, btn_pat)
    out = pw('eval', js)
    m = re.search(r'\[([\d.]+),([\d.]+)\]', out.replace('\\', ''))
    if not m: print('NOT FOUND', text_pat, btn_pat, flush=True); return False
    x, y = float(m.group(1)), float(m.group(2))
    pw('mousemove', str(int(x)), str(int(y))); time.sleep(0.6); pw('mousedown'); pw('mouseup'); time.sleep(0.8)
    return True

def path_text(text=None):
    """the suggestion in the deal path's Next box; optionally replaced by what the seller types"""
    if text is None:
        return pw('eval', "() => { const f=[...document.querySelectorAll('form')].find(f=>/Next:/.test(f.innerText||'')); return f ? f.querySelector('input').value : ''; }")
    lines = snapshot().splitlines()
    for i, l in enumerate(lines):
        if 'Next:' in l:
            for l2 in lines[i:i + 8]:
                if 'textbox' in l2:
                    r = re.search(r'ref=([a-z0-9]+)', l2).group(1)
                    pw('click', r); pw('fill', r, ''); pw('type', text); return True
    print('NO NEXT BOX', flush=True); return False

def path_ask():
    js_click_in('Next:', '^Ask Coworker$')

def wait_prepared(t=300):
    """Coworker has prepared the change (or asked a question)"""
    return wait_for(r'Just prepared|Review \d+ change|needs your answer|One question first', t, 4)

def review():
    if not re.search(r'What to do next', text_on_page()): click('^Review \\d+ change', 1.0)
    time.sleep(2); scroll_to('Just prepared', -100)

def apply_change(done_pat=r'Applied: ', t=420):
    review(); js_click_in('Just prepared', '^Apply$'); mark('LAPSE_START')
    ok = wait_for(done_pat, t, 5); mark('LAPSE_END'); return ok

def coworker(text):
    """ask Coworker in the side panel (shown as typed)"""
    pw('eval', "() => { window.dispatchEvent(new CustomEvent('dp-ask', { detail: %s })); return 'ok'; }" % json.dumps(text))

def click_row(first_cell):
    """click a table row by its first cell (shown as a mouse click)"""
    js = "() => { const tr=[...document.querySelectorAll('tr')].find(t=>t.offsetParent!==null && t.cells[0] && t.cells[0].innerText.trim()===%s); if(!tr) return 'no'; tr.scrollIntoView({block:'center'}); const r=tr.cells[0].getBoundingClientRect(); return JSON.stringify([r.x+20, r.y+r.height/2]); }" % json.dumps(first_cell)
    m = re.search(r'\[([\d.]+),([\d.]+)\]', pw('eval', js).replace('\\', ''))
    if not m: print('NO ROW', first_cell, flush=True); return False
    pw('mousemove', str(int(float(m.group(1)))), str(int(float(m.group(2))))); time.sleep(0.6); pw('mousedown'); pw('mouseup'); time.sleep(0.8); return True

def callout(field_js, label, secs=3.5, where='above'):
    """a 'Type here' bubble and ring on an input. field_js: JS expression returning the element"""
    js = """() => { const el = (%s); if (!el) return 'no'; el.scrollIntoView({block:'center'}); const r = el.getBoundingClientRect();
      const ring = document.createElement('div'); ring.className='dp-callout'; Object.assign(ring.style, {position:'fixed', left:(r.left-4)+'px', top:(r.top-4)+'px', width:(r.width+8)+'px', height:(r.height+8)+'px', border:'3px solid #f59e0b', borderRadius:'10px', zIndex:99998, pointerEvents:'none', boxShadow:'0 0 0 4px rgba(245,158,11,.25)'});
      const tip = document.createElement('div'); tip.className='dp-callout'; tip.textContent = %s;
      Object.assign(tip.style, {position:'fixed', left:Math.max(8, r.left)+'px', top:(%s)+'px', background:'#f59e0b', color:'#111', font:'600 14px system-ui', padding:'6px 10px', borderRadius:'8px', zIndex:99999, pointerEvents:'none', boxShadow:'0 4px 12px rgba(0,0,0,.2)'});
      document.body.append(ring, tip); setTimeout(() => { ring.remove(); tip.remove(); }, %d); return 'ok'; }""" % (field_js, json.dumps(label), "r.top-38" if where == 'above' else "r.bottom+8", int(secs * 1000))
    pw('eval', js); time.sleep(0.4)

def by_label(rx):
    return "[...document.querySelectorAll('input,textarea')].find(e=>e.offsetParent!==null && new RegExp(%s,'i').test((e.getAttribute('aria-label')||'')+' '+(e.placeholder||'')))" % json.dumps(rx)

NEXT_BOX = "[...document.querySelectorAll('form')].find(f=>/Next:/.test(f.innerText||''))?.querySelector('input')"
def by_button(rx):
    return "[...document.querySelectorAll('button')].find(b=>b.offsetParent!==null && new RegExp(%s,'i').test((b.innerText||'').trim()))" % json.dumps(rx)

def applied_count():
    return text_on_page().count('Applied:')

def ask_apply(text, prep_cap=None, t=420):
    """Coworker prepares it (answering a site question with its suggestion), the seller applies it; ESM verifies"""
    coworker(text); mark('LAPSE_START')
    wait_for(r'What to do next|One question first', t, 4)
    if re.search('One question first', text_on_page()):
        review(); js_click_in('One question first', r'\(\d+ sites?\)'); wait_for(r'What to do next: check', t, 4)
    mark('LAPSE_END'); review(); time.sleep(1)
    if prep_cap: cap(*prep_cap); time.sleep(6)
    n = applied_count()
    callout(by_button('^Apply$'), 'Click: Apply', 2, 'below')
    js_click_in('Just prepared', '^Apply$'); mark('LAPSE_START')
    t0 = time.time()
    while time.time() - t0 < t and applied_count() <= n: time.sleep(4)
    mark('LAPSE_END'); time.sleep(2)

def sites_tab():
    """back on the deal page, at the site group summary"""
    pw('eval', "() => { const b=[...document.querySelectorAll('button')].find(b=>b.offsetParent!==null && /^(Deal|← Back to the deal)$/.test((b.innerText||'').trim())); if (b) b.click(); return 'ok'; }")
    time.sleep(6)
    pw('eval', "() => { const e=document.querySelector('[aria-label=\"Site groups\"]'); if (e) e.scrollIntoView({block:'start'}); return 'ok'; }")
    time.sleep(2)

def undo_change(title_pat):
    """Undo on the applied change whose own row mentions title_pat"""
    js = ("() => { const re=new RegExp(%s,'i'); for (const b of [...document.querySelectorAll('button')].filter(b=>b.offsetParent!==null && (b.innerText||'').trim()==='Undo')) {"
          " let p=b.parentElement; while (p && !/Applied:/.test(p.innerText||'')) p=p.parentElement; if (p && re.test(p.innerText||'')) { b.scrollIntoView({block:'center'}); const r=b.getBoundingClientRect(); return JSON.stringify([r.x+r.width/2, r.y+r.height/2]); } } return 'no'; }") % json.dumps(title_pat)
    m = re.search(r'\[([\d.]+),([\d.]+)\]', pw('eval', js).replace('\\', ''))
    if not m: print('NO UNDO', title_pat, flush=True); return False
    pw('mousemove', str(int(float(m.group(1)))), str(int(float(m.group(2))))); time.sleep(0.6); pw('mousedown'); pw('mouseup'); time.sleep(0.8); return True

def undo_and_wait(title_pat, t=300):
    """Undo the applied change and wait until the quote says it is undone (its Undo button gone); tries the click again if needed"""
    left = ("() => { const re=new RegExp(%s,'i'); return [...document.querySelectorAll('button')].filter(b=>b.offsetParent!==null && (b.innerText||'').trim()==='Undo').some(b=>{ let p=b.parentElement; while (p && !/Applied:/.test(p.innerText||'')) p=p.parentElement; return p && re.test(p.innerText||''); }) ? 'left' : 'gone'; }") % json.dumps(title_pat)
    for attempt in range(3):
        if not undo_change(title_pat): return False
        t0 = time.time()
        while time.time() - t0 < t / 3:
            time.sleep(5)
            if '"gone"' in pw('eval', left): return True
        print('UNDO AGAIN', title_pat, flush=True)
    return False

def more(item):
    """open the More menu and choose an item (Offers and pricing, Proposals, Orders, Activity, Sites)"""
    pw('eval', "() => { const b=[...document.querySelectorAll('nav[aria-label=\"Quote screens\"] button')].find(b=>/^More/.test((b.innerText||'').trim())); if (b) { b.scrollIntoView({block:'center'}); b.click(); } return 'ok'; }")
    time.sleep(1.5)
    pw('eval', "() => { const b=[...document.querySelectorAll('[role=menuitem]')].find(b=>(b.innerText||'').trim().startsWith(%s)); if (b) b.click(); return 'ok'; }" % json.dumps(item))
    time.sleep(2)

def more_open():
    pw('eval', """() => { const b=[...document.querySelectorAll('nav[aria-label="Quote screens"] button')].find(b=>/^More/.test((b.innerText||'').trim())); if (b) { b.scrollIntoView({block:'center'}); b.click(); } return 'ok'; }""")
    time.sleep(1.5)

def more_pick(item):
    pw('eval', "() => { const b=[...document.querySelectorAll('[role=menuitem]')].find(b=>(b.innerText||'').trim().startsWith(%s)); if (b) b.click(); return 'ok'; }" % json.dumps(item))
    time.sleep(2)

def say(text, first=False, hold=1.6):
    """the seller types a request in the Coworker box (visible), then sends it"""
    r = None
    for l in snapshot().splitlines():
        if 'textbox "Ask Agentforce Coworker"' in l or 'textbox "Ask or Search' in l:
            m = re.search(r'ref=([a-z0-9]+)', l)
            if m: r = m.group(1)
    if first: callout("[...document.querySelectorAll('textarea,input')].find(e=>e.offsetParent!==null && /Coworker/i.test((e.getAttribute('aria-label')||'')+(e.placeholder||'')))", 'Type here: ask Coworker in plain words', 3, 'above')
    if r: pw('click', r); pw('fill', r, ''); pw('type', text); time.sleep(hold); pw('fill', r, '')
    coworker(text)

def ask_apply_typed(text, prep_cap=None, first=False, t=420):
    say(text, first)
    mark('LAPSE_START')
    wait_for(r'What to do next|One question first', t, 4)
    if re.search('One question first', text_on_page()):
        review(); js_click_in('One question first', r'\(\d+ sites?\)|One line per site'); wait_for(r'What to do next: check', t, 4)
    mark('LAPSE_END'); review(); time.sleep(1)
    if prep_cap: cap(*prep_cap); time.sleep(6)
    n = applied_count()
    callout(by_button('^Apply$'), 'Click: Apply', 2, 'below')
    js_click_in('Just prepared', '^Apply$'); mark('LAPSE_START')
    t0 = time.time()
    while time.time() - t0 < t and applied_count() <= n: time.sleep(4)
    mark('LAPSE_END'); time.sleep(2)

def show(text, cap_args, wait=25, first=False):
    """a question that only reads: the answer opens in the middle of the deal page"""
    back_to_deal()
    say(text, first); mark('LAPSE_START'); wait_for(r'New answer', wait + 30, 3); mark('LAPSE_END'); time.sleep(2)
    pw('eval', "() => { const e=document.getElementById('q-answer'); if (e) e.scrollIntoView({block:'start'}); return 'ok'; }")
    cap(*cap_args); time.sleep(8)

def back_to_deal():
    pw('eval', "() => { const b=[...document.querySelectorAll('button')].find(b=>b.offsetParent!==null && /^(Back to the quote|Deal|← Back to the deal)$/.test((b.innerText||'').trim())); if (b) b.click(); return 'ok'; }")
    time.sleep(3)

# ------------------------------------------------------------ click first, type only what's new
def mouse_on(expr, wait=0.8):
    """move the mouse to an element (JS expression) and click it, so the click shows in the video"""
    js = "() => { const e=(%s); if(!e) return 'no'; e.scrollIntoView({block:'center'}); const r=e.getBoundingClientRect(); return JSON.stringify([r.x+r.width/2, r.y+r.height/2]); }" % expr
    m = re.search(r'\[([\d.]+),([\d.]+)\]', pw('eval', js).replace('\\', ''))
    if not m: print('NOT ON PAGE', expr[:80], flush=True); return False
    pw('mousemove', str(int(float(m.group(1)))), str(int(float(m.group(2))))); time.sleep(0.5); pw('mousedown'); pw('mouseup'); time.sleep(wait); return True

def open_group(name):
    """on the deal page, open a site group's sites (if not open already)"""
    sites_tab()
    st = pw('eval', "() => { const tr=[...document.querySelectorAll('tr')].find(t=>t.offsetParent!==null && t.cells[0] && t.cells[0].innerText.trim()===%s); if(!tr) return 'none'; const n=tr.nextElementSibling; return n && /Tick sites|selected/.test(n.innerText||'') ? 'open' : 'shut'; }" % json.dumps(name))
    if '"shut"' in st: click_row(name); time.sleep(3)

def tick(*sites):
    for s in sites:
        for _ in range(4):   # a long group shows 8 sites first: show more until the site is there
            if '"yes"' in pw('eval', "() => document.querySelector('input[aria-label=%s]') ? 'yes' : 'no'" % json.dumps('Select ' + s)): break
            mouse_on("[...document.querySelectorAll('[aria-label=\"Site groups\"] button')].find(b=>b.offsetParent!==null && /^Show \\d+ more/.test((b.innerText||'').trim()))", 1.2)
        for _ in range(3):   # make sure the box is really ticked (a click while the list re-renders can be lost)
            mouse_on("document.querySelector('input[aria-label=%s]')" % json.dumps('Select ' + s), 0.6)
            if '"yes"' in pw('eval', "() => { const e=document.querySelector('input[aria-label=%s]'); return e && e.checked ? 'yes' : 'no'; }" % json.dumps('Select ' + s)): break
            print('RETICK', s, flush=True); time.sleep(1.5)

def tick_all():
    mouse_on("[...document.querySelectorAll('input[aria-label=\"Select all sites shown\"]')].find(e=>e.offsetParent!==null)", 0.6)

def choose(aria, text, tip=None):
    """pick from a list in the action bar (shown with a callout)"""
    el = "[...document.querySelectorAll('select[aria-label=%s]')].find(e=>e.offsetParent!==null)" % json.dumps(aria)
    callout(el, tip or ('Choose: ' + text), 1.8, 'above')
    pw('eval', "() => { const s=(%s); const o=[...s.options].find(o=>o.text.trim()===%s || o.value===%s); const set=Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype,'value').set; set.call(s,o.value); s.dispatchEvent(new Event('change',{bubbles:true})); return o.value; }" % (el, json.dumps(text), json.dumps(text)))
    time.sleep(1.2)

def type_into(label, text):
    for l in snapshot().splitlines():
        if f'textbox "{label}"' in l:
            r = re.search(r'ref=([a-z0-9]+)', l).group(1); pw('click', r); pw('fill', r, ''); pw('type', text); time.sleep(0.6); return True
    print('NO FIELD', label, flush=True); return False

def apply_prepared(prep_cap=None, t=420):
    """Coworker prepared it (a site question answered with its suggestion); the seller reviews and applies; ESM verifies"""
    mark('LAPSE_START')
    wait_for(r'What to do next|One question first', t, 4)
    if re.search('One question first', text_on_page()):
        review(); js_click_in('One question first', r'\(\d+ sites?\)|One line per site'); wait_for(r'What to do next: check', t, 4)
    mark('LAPSE_END'); review(); time.sleep(1)
    if prep_cap: cap(*prep_cap); time.sleep(6)
    n = applied_count()
    callout(by_button('^Apply$'), 'Click: Apply', 2, 'below')
    js_click_in('Just prepared', '^Apply$'); mark('LAPSE_START')
    t0 = time.time()
    while time.time() - t0 < t and applied_count() <= n: time.sleep(4)
    mark('LAPSE_END'); time.sleep(2)

def prepare_click(prep_cap=None):
    """the Prepare button of the action bar: the same Coworker action as words, with exact inputs"""
    callout("[...document.querySelectorAll('[aria-label=\"Act on the selected sites\"] button')].find(e=>e.offsetParent!==null)", 'Click: Prepare', 1.6, 'below')
    mouse_on("[...document.querySelectorAll('[aria-label=\"Act on the selected sites\"] button')].find(e=>e.offsetParent!==null && !e.disabled)", 1.0)
    apply_prepared(prep_cap)

def suggestion(label_rx, prep_cap=None, tip='Click: Coworker\'s suggestion'):
    """one click on a fix Coworker suggests in the group summary"""
    el = "[...document.querySelectorAll('[aria-label=\"Site groups\"] button')].find(b=>b.offsetParent!==null && new RegExp(%s,'i').test((b.innerText||'').trim()))" % json.dumps(label_rx)
    callout(el, tip, 2.2, 'above'); mouse_on(el, 1.0)
    apply_prepared(prep_cap)

def say_at(parts, first=False, hold=1.4):
    """type in the Coworker box, picking names with @ (('@ware', ...) parts), then send with Enter"""
    r = None
    for l in snapshot().splitlines():
        if 'textbox "Ask Agentforce Coworker"' in l:
            m = re.search(r'ref=([a-z0-9]+)', l)
            if m: r = m.group(1)
    if not r: print('NO BOX', flush=True); return
    if first: callout("document.querySelector('input[aria-label=\"Ask Agentforce Coworker\"]')", 'Type here: @ picks a name from this quote', 3, 'above')
    pw('click', r); pw('fill', r, '')
    for p_ in parts:
        if isinstance(p_, tuple):
            pw('type', p_[0]); time.sleep(1.6)
            callout("document.querySelector('[aria-label=\"Names on this quote\"]')", 'Tab or click: the exact name', 1.6, 'above'); time.sleep(0.6)
            pw('press', 'Tab'); time.sleep(0.6)
        else:
            pw('type', p_)
    time.sleep(hold); pw('press', 'Enter')

def ask_at(parts, prep_cap=None, first=False):
    say_at(parts, first); apply_prepared(prep_cap)

IMG = '/workspace/Atlas/guide/img3'
def still(name, full=False):
    """a clean screenshot for the guide: captions and callouts hidden for a moment"""
    os.makedirs(IMG, exist_ok=True)
    pw('eval', "() => { document.querySelectorAll('#dp-cap,.dp-callout').forEach(e=>{e.dataset.v=e.style.visibility; e.style.visibility='hidden'}); return 'ok'; }")
    time.sleep(0.4)
    a = ['screenshot', f'--filename={IMG}/{name}.png'] + (['--full-page'] if full else [])
    pw(*a)
    pw('eval', "() => { document.querySelectorAll('#dp-cap,.dp-callout').forEach(e=>{e.style.visibility=e.dataset.v||''}); return 'ok'; }")

def js_click_text(btn_rx, where='below', tip=None):
    """click a visible button whose text matches btn_rx (with an optional callout first)"""
    el = "[...document.querySelectorAll('button')].find(b=>b.offsetParent!==null && new RegExp(%s,'i').test((b.innerText||'').trim()))" % json.dumps(btn_rx)
    if tip: callout(el, tip, 2.2, where)
    return mouse_on(el, 1.0)

def approver_screen(reason, screen_cap, decide_cap, approved_cap):
    """the approver's side: Approvals in the rail, the quote's approval (level, reasons, overrides), approve with a reason, applied on the quote"""
    js_click_text(r'^(\d+\s*)?Approvals(\s*\d+)?$', 'below', 'Click: Approvals (the approver\'s screen)'); time.sleep(6)
    top(); cap(*screen_cap); time.sleep(9)
    js_click_text(r'^Approve$', 'below', 'Click: Approve'); time.sleep(1.5)
    typ('Your reason', reason); time.sleep(1)
    cap(*decide_cap); time.sleep(4)
    js_click_text(r'^Confirm: approve$', 'below', 'Click: Confirm')
    apply_prepared(approved_cap); time.sleep(2)

def details_tab(tab):
    pw('eval', "() => { const b=[...document.querySelectorAll('button')].find(b=>b.offsetParent!==null && /^Details$/.test((b.innerText||'').trim())); if(b) b.click(); return 'ok'; }"); time.sleep(3)
    js_click_in('Details', '^' + tab + '$'); time.sleep(5)
    pw('eval', "() => { const e=document.getElementById('q-details'); if(e) e.scrollIntoView({block:'start'}); return 'ok'; }"); time.sleep(2)
