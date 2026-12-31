"""Video, use case 1 (current app): the desk sale of broadband and Digital Voice for Kirkgate Bakery, with the catalogue design behind it,
one-click steps, the change under the Next box, order enrichment from the customer's documents, Order details and the orders."""
import re, subprocess, sys, os
sys.path.insert(0, '/workspace/Atlas/video')
from rec_lib import *
from designer import *
from flow_lib import *
from flow2 import *
NAME = 'uc1n'
DOCS = '/workspace/Atlas/tmp/up'

def meal_reprice_done(qid, tmax=480):
    mark('LAPSE_START'); t0 = time.time()
    while time.time() - t0 < tmax:
        out = subprocess.run("cd /workspace/Atlas/nx && echo \"Map<String,Object> s = EsmNx_Desk.st(EsmNx_Desk.rec('%s')); System.debug('|L left ' + EsmNx.listOf(EsmNx.mapOf(s.get('mealReprice')).get('todo')).size());\" > /tmp/mr.apex && sf apex run -f /tmp/mr.apex -o YOUR-ORG-ALIAS 2>&1 | grep -a 'L left'" % qid, shell=True, capture_output=True, text=True).stdout
        m = re.search(r'left (\d+)', out)
        if m and m.group(1) == '0': break
        time.sleep(15)
    mark('LAPSE_END')

if not os.environ.get('SKIP_DESIGN'): console(20)
p = start_rec(NAME) if not os.environ.get('NOREC') else None
try:
    sleep(1)
    if not os.environ.get('SKIP_DESIGN'):
        cap('Before the call: BT\'s catalogue', 'Everything the seller sells is designed once in the product catalogue (EPC).'); sleep(5)
        open_item('Product', 'Full Fibre 500 Essential', 20)
        cap('An offer: Full Fibre 500 Essential', 'Offer, BT Broadband object type, active from 1 January 2026.'); sleep(6)
        facet('Product Structure', 8)
        cap('What comes with it', 'Smart Hub, installation and care level: one each, required. Static IP, Hybrid Backup, WiFi and Expert Setup: optional.'); sleep(9)
        facet('Attributes and Fields', 6); scroll_panel(700)
        cap('Attributes', 'Settings the seller chooses (contract term) and order details filled in later (number porting), each in its category.'); sleep(7)
        facet('Pricing', 7)
        cap('Its price', 'From the B2B Pricelist: a pricing element on the recurring monthly price.'); sleep(7)
        dashboard(); open_item('Promotion', 'exclusive', 20)
        cap('The meal deal, designed as a promotion', 'Broadband plus Digital Voice: 20% off both for 12 months. One version cannot be combined, one can.'); sleep(7)
        facet('Promotion Products', 7)
        cap('Which products it covers', 'All 18 broadband offers and the 3 Digital Voice offers.'); sleep(6)
        dashboard(); open_item('Time Plan', 'TPLAN-12', 18)
        cap('Time plan and time policy', '12 months, from the purchase date to the end of the plan.'); sleep(7)
    # ---------------------------------------------------------------- the call
    goto(APP, 18)
    cap('Monday morning on the BT Business desk', 'Jo Kirk, director of Kirkgate Bakery, calls: her second shop on Briggate in Leeds needs broadband and a phone line.'); sleep(6)
    callout(by_button('^New deal$'), 'Click: New deal', 3, 'below'); click('^New deal$', 1.2); sleep(3)
    cap('New deal: how big is this deal?', 'Single site, small business or large enterprise. One shop, so Single site: the fewest steps.'); sleep(5)
    callout(by_button('^Single site'), 'Click: Single site', 3, 'below'); click('^Single site', 1.2); sleep(2)
    callout(by_label('Customer name'), 'Type here: the customer', 3.5)
    r = ref_of('Customer name')
    if r: pw('click', r); pw('type', 'Kirkgate Bakery')
    sleep(1); click('^Work it out$', 1.2); wait_for('Start the quote', 60); sleep(2)
    cap('The agent works out who it is for', 'Kirkgate Bakery Ltd: an existing customer with no services yet, so a new quote on its account.'); sleep(6)
    callout(by_button('^Start the quote$'), 'Click: Start the quote', 2.5, 'below'); click('^Start the quote$', 1.2); sleep(5)
    cap('Create the quote', 'Customer filled in. A new opportunity for the Briggate shop; the quote takes its name.'); sleep(3)
    click('^New opportunity$', 1.0); sleep(1)
    callout(by_label('Opportunity name'), 'Type here: the opportunity name', 3.5)
    r = ref_of('Opportunity name')
    if r: pw('click', r); pw('fill', r, ''); pw('type', 'Kirkgate Bakery – Briggate shop')
    sleep(2); callout(by_button('^Create quote$'), 'Click: Create quote', 2.5); click('^Create quote$', 1.2); wait_for('DEAL PATH|Deal path', 90); sleep(6)
    cap('The deal path', 'One site, a business under 10 employees: the desk sale. Site, basket, contract, checkout, order. One Next box, one button: Ask Coworker.'); sleep(8)
    cap('Step 1: the site, in one click', 'The seller types the address in the Next box. Nothing to choose, so Coworker adds it through ESM in the same click, address checked.')
    one_click('Add the site: Briggate shop, 12 Briggate, Leeds LS1 6HB', done=r'Applied')
    cap('Applied, right where it was asked', 'The result stays under the Next box: Applied · Review · Undo. No scrolling to find it.'); sleep(7)
    cap('Step 2: the basket', 'What Jo wants is new information, so it is typed, in short. A basket has prices, so it waits for review.')
    prepared('Full Fibre 500 Essential with static IP, Digital Voice Standard for 3 users, combinable meal deal, activation 20 January 2027')
    cap('The basket, prepared through ESM', 'Line check first (Full Fibre, gold address; simulated). Offers, hub, installation and care level from the catalogue; priced by ESM. It appears right under the Next box.'); sleep(9)
    why_fresh()
    cap('Why this basket', 'Every choice says where it came from: the catalogue, the line check and the B2B Pricelist. Nothing is guessed.'); sleep(8)
    cap('The seller supervises: review, then apply', 'Nothing is on the quote until Apply. ESM writes it and reads it back.')
    apply_fresh(done=r'Applied')
    fresh_button('Review', 'Click: Review (in place)'); sleep(2)
    cap('The meal deal, worked out by ESM', 'Broadband and Digital Voice on one site: the meal deal applies, and Full Fibre keeps its launch offer. Review opens the change in place.'); sleep(9)
    fresh_button('Hide'); top(); sleep(2)
    # ---------------------------------------------------------------- price and approval
    cap('Jo asks for a better price', 'A competitor offers 25%. The seller tells Coworker, with the reason.'); sleep(3)
    ask_apply_typed('Make the meal deal 25% because a competitor offers that', first=True, prep_cap=('Meal deal 25%, prepared', 'About 6% below the catalogue price: above the seller\'s 5% authority, so it needs a Sales Manager.'))
    qid = re.search(r'quoteId=(0Q0\w{15})', pw('eval', '() => location.href'))
    if qid: meal_reprice_done(qid.group(1))
    top(); sleep(3)
    cap('Approval, by level', 'Up to 5% below the catalogue: the seller. Above 5%: Sales Manager; above 10%, more than 10 sites or over €10,000 a month: Commercial; above 20%: Commercial Director.'); sleep(7)
    step = "[...document.querySelectorAll('ol button')].find(b=>b.offsetParent!==null && /Approval/.test(b.innerText||''))"
    callout(step, 'Click: the Approval step', 2.5, 'below'); mouse_on(step, 1.5)
    expect_box(r'approval')
    cap('Request approval, in one click', 'The Approval step puts its suggestion in the Next box. Ask Coworker: requested with the reason and the reduction, recorded.')
    one_click(done=r'Applied')
    sleep(3)
    approve_as_approver('it matches the competitor offer',
        ('The approver\'s screen', 'Approvals: the quote needs the Sales Manager. Why: the meal deal at 25%, about 6% below the catalogue price, with the seller\'s reason.'),
        ('The Sales Manager decides', 'Approve, with a reason. Confirming applies the decision on the quote in one go; Undo is on the result.'),
        ('Approved by the Sales Manager', 'Recorded with who, when and why. Any later change below the catalogue needs approval again.'))
    top(); sleep(2)
    # ---------------------------------------------------------------- contract
    expect_box(r'contract')
    cap('The contract, sent in one click', 'Coworker suggests sending it to Jo by SMS. Sending is done in the same click; Undo withdraws it. A PDF of the pre-contract is stored on the quote.')
    one_click(done=r'Applied'); sleep(5)
    expect_box(r'signature')
    cap('Signed, in one click', 'Jo signs on her phone (simulated e-signature). Recording it is one click. Any later price change needs a new contract.')
    one_click(done=r'Applied'); sleep(5)
    # ---------------------------------------------------------------- checkout
    expect_box(r'checkout')
    cap('Checkout: nothing to type', 'Director: Jo, who signed; date of birth from her contact record; first Openreach slot; Direct Debit; installation requirements (AiR). Done in one click; Review shows every value.')
    one_click(done=r'Applied'); sleep(2)
    fresh_button('Review', 'Click: Review'); sleep(3)
    cap('Checkout, applied', 'Each value says where it came from. Credit approved and contract signed: the opportunity closes as won.'); sleep(9)
    fresh_button('Hide'); top(); sleep(2)
    # ---------------------------------------------------------------- order enrichment
    cap('Order details from the customer\'s documents', 'Jo emails a site survey and a number porting form. They are read into the order, not typed.'); sleep(4)
    open_details('Order and enrichment')
    read_documents([f'{DOCS}/ENRICH-UC1_Kirkgate_site_survey.xlsx', f'{DOCS}/ENRICH-UC1_Kirkgate_number_porting.xlsx'])
    cap('The review: what each document gives', 'One site, no site column needed. Each value: on the quote now, proposed, and the document it came from. Change a value or leave it out.'); sleep(9)
    apply_enrichment()
    order_details_scroll()
    cap('Order details: where ESM keeps each detail', 'Site details on the Premises, the contact on the site, the number to keep and the current provider on the Digital Voice line. This is what the order gets.'); sleep(10)
    # ---------------------------------------------------------------- orders
    top(); sleep(2)
    expect_box(r'orders')
    cap('Create the orders', 'The Order step suggests creating the final orders. It waits for review: it cannot be undone.')
    prepared(); sleep(2)
    apply_fresh(t=600, done=r'Applied'); sleep(4)
    open_details('Order and enrichment'); order_details_scroll(); sleep(2)
    cap('The orders carry the details', 'A master order and a sub-order. The porting details are on the order line, the site on the order member. Submitting to fulfilment needs the newer ESM release.'); sleep(10)
    # ---------------------------------------------------------------- everything else
    top(); sleep(2)
    cap('Ask instead of tabs', 'Prices, proposals and what changed: ask Coworker and the answer opens on the deal page.'); sleep(4)
    show('How is the price of Full Fibre 500 Essential built?', ('"How is the price of Full Fibre 500 Essential built?"', 'List price, launch offer, meal deal and the seller override, step by step.'))
    back_to_deal(); top(); sleep(2)
    open_details('Contract')
    cap('The details, when you want them', 'Contract ID, signer, sent, signed and the PDF; the Customer Order Reference. Details opens in place and closes again.'); sleep(8)
    activity()
    cap('Activity: everything recorded', 'Every change on the quote, by the seller and by the agents: what, when, by whom, applied or undone. One click from the deal page, kept after a refresh.'); sleep(9)
finally:
    if p: stop_rec(NAME, p)
print('done')
