"""Helpers for the catalogue designer (Vlocity Product Console) in the recording."""
import sys, time
sys.path.insert(0, '/workspace/Atlas/video')
from rec_lib import *
CONSOLE = 'https://YOUR-ORG.lightning.force.com/lightning/n/vlocity_cmt__VlocityIndustryConsole'
ROW = {'Product': (372, 286), 'Promotion': (372, 323), 'Time Plan': (787, 396), 'Time Policy': (787, 432), 'Attribute': (372, 618), 'Price List': (787, 286)}
def at(x, y): pw('mousemove', str(x), str(y)); pw('mousedown'); pw('mouseup')
def console(settle=18): goto(CONSOLE, settle)
def open_item(kind, text, settle=20, row=1):
    """search from the dashboard and open the first result"""
    at(*ROW[kind]); sleep(5)
    at(233, 236); pw('type', text); press('Enter'); sleep(6)
    at(48, int(388 + (row - 1) * 28.7)); sleep(settle)
def refof(kind, name):
    import re
    for l in snapshot().splitlines():
        if f'{kind} "{name}"' in l:
            m = re.search(r'ref=([a-z0-9]+)', l)
            if m: return m.group(1)
    return None
def facet(name, wait=6):
    r = refof('link', name)
    if r: pw('click', r)
    else: print('NO FACET', name, flush=True)
    sleep(wait)
def dashboard():
    r = refof('tab', 'Dashboard')
    if r: pw('click', r)
    sleep(3)
def scroll_panel(dy):
    pw('eval', "() => { const els=[...document.querySelectorAll('iframe')]; return els.length; }")
    pw('mousemove', '700', '500'); pw('mousewheel', '0', str(dy)); sleep(1.5)
