"""Video, use case 2 (current app): Northgate Retail Group, 50 sites. Catalogue behind distance pricing, the customer's spreadsheet into a plan,
site groups (Part 2), distance and new build with the worked-out list, override, approval, contract, planning per group, order enrichment from
three documents, Order details, copy to similar sites, billing per site group, orders and Activity."""
import re, subprocess, sys, os, json
sys.path.insert(0, '/workspace/Atlas/video')
from rec_lib import *
from designer import *
from flow_lib import *
from flow2 import *
from flow2 import _box
NAME = 'uc2n'
DOCS = '/workspace/Atlas/tmp/up'
XLSX = f'{DOCS}/UC2-A_Northgate_Retail_Group_50_sites.xlsx'

def has_fresh():
    return '"yes"' in pw('eval', "() => document.getElementById('q-fresh') ? 'yes' : 'no'")

def apply_any(prep_cap=None, t=600):
    """a prepared change (under the Next box, or in the list): caption, Apply, wait until ESM has applied and verified it"""
    mark('LAPSE_START')
    t0 = time.time()
    while time.time() - t0 < t:
        f = fresh_text(); pg = text_on_page()
        if re.search('One question first', pg):
            review(); js_click_in('One question first', r'\(\d+ sites?\)|One line per site'); time.sleep(4); continue
        if (re.search(r'What to do next', f) and not re.search(r'ESM is (pricing|preparing) it', f)) or (not f and re.search(r'What to do next', pg)): break
        time.sleep(3)
    mark('LAPSE_END'); time.sleep(1)
    if has_fresh(): pw('eval', "() => { document.getElementById('q-fresh').scrollIntoView({block:'center'}); return 'ok'; }")
    else: review()
    time.sleep(1)
    if prep_cap: cap(*prep_cap); time.sleep(6)
    n = applied_count()
    if has_fresh() and re.search(r'What to do next', fresh_text()):
        apply_fresh(t=t)
    else:
        callout(by_button('^Apply$'), 'Click: Apply', 2, 'below'); js_click_in('Just prepared', '^Apply$'); mark('LAPSE_START')
        t0 = time.time()
        while time.time() - t0 < t and applied_count() <= n: time.sleep(4)
        mark('LAPSE_END')
    time.sleep(2)

def undo_fresh(fallback_pat, t=300):
    if has_fresh() and re.search(r'Undo', fresh_text()):
        fresh_button('Undo', 'Click: Undo (right where it was applied)'); mark('LAPSE_START')
        t0 = time.time()
        while time.time() - t0 < t and not re.search(r'Undone', fresh_text()): time.sleep(4)
        mark('LAPSE_END')
    else:
        deal(); mark('LAPSE_START'); undo_and_wait(fallback_pat, t); mark('LAPSE_END')
    time.sleep(2)

def distance_done(qid, tmax=1500):
    mark('LAPSE_START'); t0 = time.time()
    while time.time() - t0 < tmax:
        out = subprocess.run("cd /workspace/Atlas/nx && echo \"Integer d = 0; for (Object o : (List<Object>) EsmNx_Journey.path('%s', null).get('steps')) { Map<String, Object> m = (Map<String, Object>) o; if (m.get('key') == 'distance' && m.get('state') != 'done') d = 1; } System.debug('|L left ' + (EsmNxA_SiteGroups.remaining('%s') + d + EsmNx_Sites.sweepOld('%s')));\" > /tmp/rem.apex && sf apex run -f /tmp/rem.apex -o YOUR-ORG-ALIAS 2>&1 | grep -a 'L left'" % (qid, qid, qid), shell=True, capture_output=True, text=True).stdout
        m = re.search(r'left (\d+)', out)
        if m and m.group(1) == '0': break
        time.sleep(20)
    mark('LAPSE_END')

def next_box():
    return path_text() or ''

if not os.environ.get('SKIP_DESIGN'): console(20)
p = start_rec(NAME) if not os.environ.get('NOREC') else None
try:
    sleep(1)
    if not os.environ.get('SKIP_DESIGN'):
        cap('The catalogue behind distance pricing', 'Same network kit at every site, but the price depends on how far each site is from the exchange.'); sleep(5)
        open_item('Product', 'BT Net Managed', 20, 4)
        cap('BT Net Managed', 'The managed network offer every Northgate site takes.'); sleep(5)
        facet('Product Structure', 9); pw('mousemove', '700', '500'); pw('mousewheel', '0', '400'); sleep(2)
        cap('Two components for distance', 'Network Distance Charge (always one) and Excess Construction Charge (only when new build is needed).'); sleep(9)
        dashboard(); open_item('Product', 'Network Distance Charge', 20)
        facet('Attributes and Fields', 6); scroll_panel(900)
        cap('Priced by attribute', 'Distance band A, B or C on the distance charge; construction band on the construction charge.'); sleep(7)
        goto('https://YOUR-ORG.lightning.force.com/lightning/r/vlocity_cmt__CalculationMatrixVersion__c/a0rWs00000QJzrbIAD/view', 16)
        pw('eval', "() => window.scrollTo(0, document.body.scrollHeight)"); pw('mousemove', '440', '500'); pw('mousewheel', '0', '3000'); sleep(3)
        cap('The prices, in the pricing matrix', 'Band A +0, B +10, C +25 a month. New build: up to 200 m 1,200; 200 m to 1 km 3,500; over 1 km 8,000 one-off.'); sleep(9)
    START_Q = os.environ.get('START_Q')
    if not START_Q:
        # ================================================= Part 1: the spreadsheet into a plan
        goto(f'{APP}?newdoc=New%20quote%20from%20a%20customer%20document', 18)
        cap('Northgate Retail Group sends a spreadsheet', '50 sites: name, address, set-up (store, regional office, warehouse) and what each needs.'); sleep(6)
        r = ref_of('Customer \\(if the document')
        if r: pw('click', r); pw('type', 'Northgate Retail Group')
        sleep(1)
        click('^Choose a file$', 1.0); pw('upload', XLSX); mark('LAPSE_START'); wait_for('rows read', 240); mark('LAPSE_END'); sleep(3)
        cap('The Quote Planning Agent reads it', 'Columns recognised by their headings: 50 rows read, 50 ready, nothing to check. Castleford is in its own area, so it is not flagged.'); sleep(8)
        scroll_to('READ', -60)
        cap('Grouped by set-up, offers matched', 'Store 40, Regional office 6, Warehouse 4. Each row matched to a catalogue offer ESM can price.'); sleep(8)
        click('^Accept all shown$', 1.0); sleep(6)
        r = ref_of('Customer \\(for the new')
        if r: pw('click', r); pw('fill', r, ''); pw('type', 'Northgate Retail Group')
        cap('The seller approves this exact plan', 'Nothing is created until Apply plan: quote, sites by group, an offer on each site, then distance pricing.'); sleep(5)
        click('^Apply plan$', 1.2); wait_for('open opportunities|needs your answer|Which opportunity', 120); sleep(2)
        cap('One question first', 'Which opportunity? Coworker asks instead of guessing.'); sleep(5)
        r = ref_of('Or type the answer')
        if r: pw('click', r); pw('type', 'Northgate 50 Sites Network 2027'); click('^Answer$', 1.0)
        else: js_click_text(r'^A new opportunity', 'below', 'Click: A new opportunity'); sleep(2); js_click_text(r'Northgate', 'below', 'Click: the suggested name')
        cap('ESM builds it, step by step', 'The quote, 50 sites in 3 site groups, an offer on each site, distance per site: each step prepared, applied and verified.')
        mark('LAPSE_START'); wait_for(r'steps applied by ESM', 1800, 10); mark('LAPSE_END'); sleep(4)
        cap('Every step applied by ESM', 'If ESM is busy, the next step waits and follows by itself.'); sleep(5)
        js_click_text(r'^Open Northgate Retail Group', 'below', 'Click: open the quote'); sleep(14)
    else:
        goto(f'{APP}?quoteId={START_Q}', 18)
    qid = re.search(r'quoteId=(0Q0\w{15})', pw('eval', '() => location.href')).group(1)
    print('QUOTE', qid, flush=True)
    distance_done(qid)
    goto(f'{APP}?quoteId={qid}', 16); top(); sleep(2)
    cap('One deal page, one Next box', 'The multi-site deal path: sites, groups, distance, approval, contract, planning, billing, order. Details, Full quote and Activity open on demand.'); sleep(8)
    sites_tab()
    cap('50 sites on one screen', 'One row per site group: lines, distance, monthly and one-off, sites ready. 50 of 50 sites on the quote.'); sleep(9)
    # line check
    top(); sleep(1)
    expect_box(r'line')
    cap('Each site\'s line, checked', 'The Next box suggests the line check for all sites. Ask Coworker: it is prepared right under the Next box.')
    prepared()
    apply_any(('Line check for 50 sites', 'Full Fibre or Standard Fibre, gold address, working lines; each site\'s connection type is set (simulated in this phase).'))
    sites_tab(); cap('The Line column', 'Every group shows its line check, for example 40/40 checked.'); sleep(6)
    # per-site prices, distance, new build
    click_row('Store'); sleep(4)
    cap('A group, yet a price per site', 'BT Net Managed at every store, but each store its own distance band (A, B or C), kilometres and price.'); sleep(10)
    click_row('Store'); sleep(2)
    el = by_button(r'^Show the \d+ sites and why$')
    callout(el, 'Click: the new-build sites and why', 2.5, 'below'); mouse_on(el, 2.5)
    cap('New build: worked out, site by site', 'Each site\'s distance from the network, its construction band from the catalogue and the one-off price, with the total. Nothing hidden in a number.'); sleep(11)
    mouse_on(by_button(r'^Hide the sites$'), 1)
    sites_tab()
    cap('Distance only where it applies', 'Warehouses take BT Net 1G, which has no distance charge: the column says "not needed".'); sleep(7)
    # ================================================= Part 2: site groups
    cap('Part 2 · Site groups: tick, pick, prepare', 'Leeds Head Office joins the stores. Tick it, Move to another group, Store. No typing.'); sleep(3)
    open_group('Regional office')
    tick('Leeds Head Office'); choose('Action', 'Move to another group'); choose('Target group', 'Store', 'Pick: the group')
    callout("[...document.querySelectorAll('[aria-label=\"Act on the selected sites\"] button')].find(e=>e.offsetParent!==null)", 'Click: Prepare', 1.6, 'below')
    mouse_on("[...document.querySelectorAll('[aria-label=\"Act on the selected sites\"] button')].find(e=>e.offsetParent!==null && !e.disabled)", 1.0)
    apply_any(('Prepared: move 1 site to Store', 'Leeds keeps its own products and price. Applied, it shows Review and Undo in place.'))
    sites_tab(); cap('Store 41, Regional office 5', 'No price changed.'); sleep(6)
    open_group('Store')
    tick('Northgate York Store', 'Northgate Hull Store'); choose('Action', 'Split into a new group'); type_into('New group name', 'Flagships')
    mouse_on("[...document.querySelectorAll('[aria-label=\"Act on the selected sites\"] button')].find(e=>e.offsetParent!==null && !e.disabled)", 1.0)
    apply_any(('Prepared: a new site group, Flagships', 'Only the new name is typed. Two sites move; their lines and prices stay with them.'))
    sites_tab(); cap('A new site group: Flagships', 'The customer\'s standards file has a row for it, used later in order enrichment.'); sleep(6)
    cap('When words are quicker: say it', 'Sixteen Retail Park stores: one sentence beats sixteen ticks. @ picks the exact group name.'); sleep(3)
    say_at(['Split ', ('@sto', ''), ': the Retail Park stores go into a new group called Retail Parks'], first=True)
    apply_any(('Prepared: split Store', '16 sites move to a new site group, Retail Parks; products and prices stay.'))
    sites_tab(); cap('Five site groups', 'Store, Retail Parks, Flagships, Regional office, Warehouse. Nothing was re-priced.'); sleep(7)
    open_group('Warehouse')
    tick('Castleford Distribution Centre'); choose('Action', 'Take out of Warehouse')
    mouse_on("[...document.querySelectorAll('[aria-label=\"Act on the selected sites\"] button')].find(e=>e.offsetParent!==null && !e.disabled)", 1.0)
    apply_any(('Prepared: take a site out of its group', 'Castleford leaves Warehouse; its BT Net 1G stays with it.'))
    cap('Changed your mind? Undo', 'Undo is right on the result, through ESM: Castleford goes back to Warehouse.')
    undo_fresh('Take|out of')
    sites_tab(); sleep(5)
    # ================================================= Part 3: override and approval
    top(); sleep(1)
    cap('Part 3 · A special price for the regional offices', 'The seller overrides the distance charge with the reason: new information, so it is said.'); sleep(3)
    say('Make the distance charge at the Regional office sites 5 a month because they are strategic', first=True)
    apply_any(('Prepared: distance charge override', 'Below the catalogue band price, with the reason and the approval it needs.'))
    sleep(40); sites_tab()
    cap('The totals follow', 'Each Regional office site\'s distance charge is now 5 a month on ESM\'s lines, and the group\'s monthly total drops with it.'); sleep(8)
    top(); sleep(2)
    expect_box(r'approval')
    cap('Request approval, in one click', 'The Approval step suggests it. Ask Coworker: requested with the reasons (more than 10 sites, the monthly total, the override).')
    one_click(done=r'Applied'); sleep(3)
    approve_as_approver('strategic customer',
        ('The approver\'s screen', 'Approvals: the level the quote needs, and why: more than 10 sites, the monthly total and the override with the seller\'s reason.'),
        ('The approver decides', 'Approve with a reason. Confirming applies the decision on the quote in one go.'),
        ('Approved', 'Recorded with who, when and why. It also counts as the bid governance sign-off for orders over €10,000 a month.'))
    goto(f'{APP}?quoteId={qid}', 16); top(); sleep(2)
    # ================================================= Part 4: contract and planning
    expect_box(r'contract')
    cap('Part 4 · One contract for all sites, in one click', 'Sent to the customer\'s signer; Undo would withdraw it. The Customer Order Reference is set.')
    one_click(done=r'Applied'); sleep(4)
    expect_box(r'signature')
    cap('Signed, in one click', 'Recording the signature gives each site its own sub-order reference.')
    one_click(done=r'Applied'); sleep(4)
    expect_box(r'[Pp]lan')
    cap('Installation planning, one group at a time', 'The Next box suggests the next site group; each is one click: a contact and a date per site.')
    for i in range(7):
        nb = _box()
        if not re.search(r'[Pp]lan', nb): break
        one_click(done=r'Applied', tip='Click: Ask Coworker (plan this group)'); sleep(2)
    top(); sleep(2)
    # ================================================= Part 5: order enrichment
    cap('Part 5 · Order details from three customer documents', 'Site contacts, site group standards and network details: read together, not typed.'); sleep(4)
    open_details('Order and enrichment')
    read_documents([f'{DOCS}/ENRICH-UC2-A_Northgate_site_contacts.xlsx', f'{DOCS}/ENRICH-UC2-A_Northgate_group_standards.xlsx', f'{DOCS}/ENRICH-UC2-A_Northgate_network_details.xlsx'])
    cap('The review: about 650 changes on 50 sites', 'Each value: on the quote now, proposed, and the document and site group it came from. Flagships and Retail Parks get their own standards rows.'); sleep(11)
    apply_enrichment()
    cap('Applied through ESM, in batches', '50 sites in batches of 25; if ESM is busy it tries again by itself. Undo is on the result.'); sleep(5)
    order_details_scroll('Leeds Head Office')
    cap('Order details: Leeds Head Office', 'Site contact and location; on the lines: alert contact on BT Net Managed, NTE location on BT Net Access, LAN range and VLAN on BT Net Port.'); sleep(10)
    # ================================================= Part 6: copy to similar sites
    el = "[...document.querySelectorAll('section[aria-label=\"Order details\"] button')].find(b=>b.offsetParent!==null && /Copy to similar sites/.test(b.innerText||''))"
    callout(el, 'Click: Copy to similar sites', 2.2, 'below'); mouse_on(el, 1.5)
    pw('eval', "() => { const s=[...document.querySelectorAll('section[aria-label=\"Order details\"] select')].find(x=>x.offsetParent!==null && [...x.options].some(o=>o.text==='Site group: Store')); if(!s) return 'no'; const set=Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype,'value').set; set.call(s,'Store'); s.dispatchEvent(new Event('change',{bubbles:true})); return 'ok'; }"); sleep(1)
    cap('Part 6 · Copy to similar sites', 'Leeds Head Office\'s alert contact, handoff and VLAN, to every store: the shared values are ticked, the per-site ones are not.'); sleep(6)
    js_click_text(r'^Prepare the copy$', 'below', 'Click: Prepare the copy')
    apply_any(('Prepared: copy order details', 'Child line to child line, on the stores with the same set-up; verified, with Undo.'))
    sleep(3)
    # ================================================= Part 7: billing and orders
    top(); sleep(2)
    cap('Part 7 · Billing per site group', 'For one bill it is one click. Here the seller asks for a bill per site group: typed, prepared, applied.')
    expect_box(r'checkout')
    prepared('Complete the checkout, billing per site group')
    apply_any(('Prepared: checkout, a bill per site group', 'A billing account per site group, credit approved; the opportunity closes as won.'))
    top(); sleep(2)
    expect_box(r'orders')
    cap('Create the orders', 'The Order step suggests it. It waits for review, because it cannot be undone. The approval counts as bid governance sign-off.')
    prepared()
    apply_any(('Prepared: the final orders', 'One master order and a sub-order per site, every line with its site.'), t=1500)
    open_details('Order and enrichment'); sleep(2)
    cap('The orders carry the details', 'A sub-order per site with its reference, the technical attributes on the order lines. Submitting to fulfilment needs the newer ESM release.'); sleep(10)
    # ================================================= everything else
    top(); sleep(2)
    show('Make a proposal by site group', ('"Make a proposal by site group"', 'The quote priced by site group, ready to download: answers open on the deal page.'))
    back_to_deal(); top(); sleep(2)
    activity()
    cap('Activity: everything recorded', 'The plan, every group change, the override, the approval, contract, planning, enrichment, the copy and the orders: what, when, by whom, applied or undone.'); sleep(10)
finally:
    if p: stop_rec(NAME, p)
print('done')
