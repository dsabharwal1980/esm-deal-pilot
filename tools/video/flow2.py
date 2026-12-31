"""Helpers for the current app: one-click steps from the Next box, the change under the Next box (Apply, then Applied · Review · Undo),
the approver's one-click decision, documents read into order enrichment, Order details and Activity."""
import json, re, time
from rec_lib import *
from flow_lib import *

def fresh_text():
    return pw('eval', "() => { const e=document.getElementById('q-fresh'); return e ? e.innerText : ''; }")

def one_click(text=None, done=r'Applied: ', t=300, tip='Click: Ask Coworker (done in one click)'):
    """a step with nothing to choose: Coworker does it in the same click; the result shows under the Next box with Review and Undo"""
    wait_idle()
    before = fresh_text()
    if text: callout(NEXT_BOX, 'Type here', 3); path_text(text)
    else: callout(NEXT_BOX, 'Coworker\'s suggestion: just ask', 2.5)
    asked = _box()
    print('ONE_CLICK', asked[:80], flush=True)
    callout(by_button('^Ask Coworker$'), tip, 2.2, 'below'); path_ask(); mark('LAPSE_START')
    t0 = time.time()
    while time.time() - t0 < t:                               # its own card: not the previous step's
        f = fresh_text()
        if f and f != before:
            if re.search(r'What to do next', f): break        # it asked for review after all
            if re.search(done, f) and not re.search(r'Applying|Undoing|preparing it|working on it', f): break
        time.sleep(3)
    t1 = time.time()
    while time.time() - t1 < 90 and asked and _box() == asked and not re.search(r'What to do next', fresh_text()): time.sleep(3)   # the Next box moves on
    mark('LAPSE_END'); time.sleep(1.5)

def _box():
    out = pw('eval', "() => { const f=[...document.querySelectorAll('form')].find(f=>/Next:/.test(f.innerText||'')); return f ? f.querySelector('input').value : ''; }")
    m = re.search(r'### Result\s*\n"(.*)"', out)
    return m.group(1) if m else ''

def wait_idle(t=240):
    """nothing still applying on the deal page (a click now would act on the step before)"""
    t0 = time.time()
    while time.time() - t0 < t and re.search(r'Applying through ESM|ESM is (pricing|preparing) it|Undoing', text_on_page()): time.sleep(3)

def prepared(text=None, t=420, tip='Click: Ask Coworker'):
    """a step that waits for review: Coworker prepares it; it appears right under the Next box"""
    wait_idle()
    if text: callout(NEXT_BOX, 'Type here: in plain words', 3.5); path_text(text)
    else: callout(NEXT_BOX, 'Coworker\'s suggestion: just ask', 2.5)
    callout(by_button('^Ask Coworker$'), tip, 2.2, 'below'); path_ask(); mark('LAPSE_START')
    t0 = time.time()
    while time.time() - t0 < t:
        f = fresh_text()
        if re.search(r'What to do next|answer the question', f) and not re.search(r'ESM is (pricing|preparing) it', f): break
        time.sleep(3)
    mark('LAPSE_END'); time.sleep(1.5)

def apply_fresh(t=420, done=r'Applied'):
    """Apply on the change under the Next box; wait until ESM has applied and verified it (the line Applied · Review · Undo)"""
    el = "document.querySelector('#q-fresh') && [...document.querySelectorAll('#q-fresh button')].find(b=>b.offsetParent!==null && (b.innerText||'').trim()==='Apply')"
    callout(el, 'Click: Apply', 2.2, 'below'); mouse_on(el, 1.0); mark('LAPSE_START')
    t0 = time.time()
    while time.time() - t0 < t:
        f = fresh_text()
        if re.search(done, f) and not re.search(r'Applying|What to do next', f): break
        time.sleep(4)
    mark('LAPSE_END'); time.sleep(1.5)

def fresh_button(label, tip=None, wait=1.5):
    el = "[...document.querySelectorAll('#q-fresh button')].find(b=>b.offsetParent!==null && (b.innerText||'').trim()===%s)" % json.dumps(label)
    if tip: callout(el, tip, 2.0, 'below')
    return mouse_on(el, wait)

def why_fresh():
    el = "[...document.querySelectorAll('#q-fresh button, #q-fresh summary')].find(b=>b.offsetParent!==null && /^Why/.test((b.innerText||'').trim()))"
    callout(el, 'Click: Why?', 2, 'below'); mouse_on(el, 1.5)

def approve_as_approver(reason, screen_cap, decide_cap, done_cap):
    """Approvals in the rail: the quote with its level, reasons and overrides; Approve with a reason, Confirm. The decision is applied on the quote in one go."""
    js_click_text(r'^(\d+\s*)?Approvals(\s*\d+)?$', 'below', 'Click: Approvals (the approver\'s screen)'); time.sleep(7)
    top(); cap(*screen_cap); time.sleep(9)
    js_click_text(r'^Approve$', 'below', 'Click: Approve'); time.sleep(1.5)
    typ('Your reason', reason); time.sleep(1)
    cap(*decide_cap); time.sleep(4)
    js_click_text(r'^Confirm', 'below', 'Click: Confirm'); mark('LAPSE_START')
    wait_for(r'Approved by|Applied: .*(approv|decision)', 300, 4); mark('LAPSE_END'); time.sleep(3)
    cap(*done_cap); time.sleep(7)

def open_details(section):
    pw('eval', "() => { const b=[...document.querySelectorAll('button')].find(b=>b.offsetParent!==null && /^(Details|Hide details)$/.test((b.innerText||'').trim())); if(b && /^Details$/.test(b.innerText.trim())) b.click(); return 'ok'; }"); time.sleep(3)
    js_click_in('Details', '^' + section + '$'); time.sleep(5)
    pw('eval', "() => { const e=document.getElementById('q-details'); if(e) e.scrollIntoView({block:'start'}); return 'ok'; }"); time.sleep(2)

def read_documents(paths, t=300):
    """Order enrichment: Read a customer document, the files picked together, the review table"""
    btn = "[...document.querySelectorAll('#q-enrichment button')].find(b=>b.offsetParent!==null && /Read a customer document|Add another document/.test(b.innerText||''))"
    pw('eval', "() => { const e=document.getElementById('q-enrichment'); if(e) e.scrollIntoView({block:'start'}); return 'ok'; }"); time.sleep(1.5)
    callout(btn, 'Click: Read a customer document (pick the files together)', 3, 'below'); time.sleep(1)
    pw('run-code', "async page => { await page.locator('#q-enrichment input[type=file]').setInputFiles(%s); return 'ok'; }" % json.dumps(paths))
    mark('LAPSE_START'); wait_for(r'Order enrichment: \d+ change', t, 4); mark('LAPSE_END'); time.sleep(2)
    pw('eval', "() => { const e=[...document.querySelectorAll('#q-enrichment *')].find(x=>/^Order enrichment: \\d+ change/.test((x.innerText||'').trim())); if(e) e.scrollIntoView({block:'start'}); return 'ok'; }"); time.sleep(1)

def apply_enrichment(t=900):
    el = "[...document.querySelectorAll('#q-enrichment button')].find(b=>b.offsetParent!==null && (b.innerText||'').trim()==='Apply')"
    callout(el, 'Click: Apply', 2.2, 'below'); mouse_on(el, 1.0); mark('LAPSE_START')
    wait_for(r'Applied[^\n]*(enrichment|order details)|Undo', t, 6)
    t0 = time.time()
    while time.time() - t0 < t and re.search(r'Applying through ESM', pw('eval', "() => (document.getElementById('q-enrichment')||{}).innerText||''")): time.sleep(6)
    mark('LAPSE_END'); time.sleep(2)

def order_details_scroll(site=None):
    pw('eval', "() => { const e=document.querySelector('section[aria-label=\"Order details\"]'); if(e) e.scrollIntoView({block:'start'}); return 'ok'; }"); time.sleep(1.5)
    if site:
        el = "[...document.querySelectorAll('section[aria-label=\"Order details\"] button')].find(b=>b.offsetParent!==null && (b.innerText||'').trim().startsWith(%s))" % json.dumps(site)
        callout(el, 'Click: the site', 1.8, 'below'); mouse_on(el, 2.5)
        pw('eval', "() => { const s=document.querySelector('section[aria-label=\"Order details\"]'); const e=[...s.querySelectorAll('*')].find(x=>/^Product lines: technical attributes$/.test((x.innerText||'').trim())); if(e) e.scrollIntoView({block:'start'}); return 'ok'; }"); time.sleep(1.5)

def activity():
    js_click_text(r'^Activity$', 'below', 'Click: Activity'); time.sleep(5); top(); time.sleep(1)

def deal():
    pw('eval', "() => { const b=[...document.querySelectorAll('button')].find(b=>b.offsetParent!==null && /^Deal$/.test((b.innerText||'').trim())); if (b) b.click(); return 'ok'; }"); time.sleep(4); top()

def wait_orders(t=600):
    mark('LAPSE_START'); wait_for(r'Order \d{8}', t, 6); mark('LAPSE_END')

def expect_box(pat, t=180):
    """wait until the Next box suggests the expected step (so a click never acts on the step before)"""
    t0 = time.time()
    while time.time() - t0 < t:
        if re.search(pat, _box(), re.I): return True
        time.sleep(3)
    print('BOX NOT', pat, '->', _box()[:80], flush=True); return False
