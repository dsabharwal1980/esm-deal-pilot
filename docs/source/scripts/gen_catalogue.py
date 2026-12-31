"""Builds the ESM Reimagined Catalogue and Data Model document from the org extracts (products, child items, attribute assignments)
and the deployed metadata (fields added to Quote, Premises and Quote Member)."""
import json, collections, re, glob, html, os

T = '/workspace/Atlas/tmp'
META = '/workspace/Atlas/nx/force-app/main/default/objects'
prods = json.load(open(f'{T}/prods.json'))['result']['records']
pci = json.load(open(f'{T}/pci.json'))['result']['records']
aa = json.load(open(f'{T}/aa.json'))['result']['records']

code_of = {p['Id']: p['ProductCode'] for p in prods}
name_of = {p['ProductCode']: p['Name'] for p in prods}
kids = collections.defaultdict(list)
for r in pci:
    kids[r['vlocity_cmt__ParentProductId__r']['ProductCode']].append(r)
attrs_of = collections.defaultdict(list)       # product code -> [(category, code, label, type)]
cat_attrs = collections.defaultdict(lambda: collections.defaultdict(set))   # category -> attr -> products
label_of = {}
for r in aa:
    pc = code_of.get(r['vlocity_cmt__ObjectId__c'])
    if not pc: continue
    cat = (r.get('vlocity_cmt__AttributeCategoryId__r') or {}).get('Name', '')
    a = r['vlocity_cmt__AttributeId__r']['vlocity_cmt__Code__c']; label_of[a] = r['vlocity_cmt__AttributeId__r']['Name']
    attrs_of[pc].append((cat, a, label_of[a], r.get('vlocity_cmt__ValueDataType__c') or ''))
    cat_attrs[cat][a].add(pc)

def tag(x, t):
    m = re.search(rf'<{t}>(.*?)</{t}>', x, re.S); return html.unescape(m.group(1).strip()) if m else ''

def qty(r):
    lo, hi = int(r['vlocity_cmt__MinQuantity__c'] or 0), int(r['vlocity_cmt__MaxQuantity__c'] or 0)
    return 'always 1' if lo == hi == 1 else (f'optional, up to {hi}' if lo == 0 else f'{lo} to {hi}')

def tree(root):
    rows = [f'| **{name_of.get(root, root)}** (`{root}`) | root offer | {", ".join(sorted({a[2] for a in attrs_of[root]})) or "—"} |']
    for r in kids.get(root, []):
        c = r['vlocity_cmt__ChildProductId__r']['ProductCode']
        rows.append(f'| &nbsp;&nbsp;└ {name_of.get(c, r["vlocity_cmt__ChildProductId__r"]["Name"])} (`{c}`) | {qty(r)} | {", ".join(sorted({a[2] for a in attrs_of[c]})) or "—"} |')
    return '\n'.join(['| Product | In the offer | Attributes |', '|---|---|---|'] + rows)

offers = sorted([p['ProductCode'] for p in prods if p['vlocity_cmt__SpecificationType__c'] == 'Offer'])
fam = collections.defaultdict(list)
for p in prods:
    if p['vlocity_cmt__SpecificationType__c'] == 'Offer': fam[p.get('Family') or 'Other'].append(p)

TECH = {'BT Number Porting', 'BT Net Order Details'}
PRICED = {'BT Net Site Pricing'}
out = []
w = out.append
w('---\ntitle: "ESM Reimagined: Catalogue and Data Model"\nsubtitle: "The BT products in ESM, their commercial and technical attributes, and where every deal and order detail is kept · esm264 · December 2026"\n---\n')
w('# Contents\n\n1 Scope · 2 The catalogue · 3 Attributes: commercial and technical · 4 Where each detail is kept · 5 From quote to order · 6 Objects and fields added · 7 Rules and assumptions\n')
w('# 1 Scope\n\nThis document describes the product catalogue used by ESM Reimagined (use case 1, desk sale; use case 2, multi-site) in the ESM org esm264, and the data model behind it: which ESM record holds each detail of a deal and of its orders, and the few objects and fields ESM Deal Pilot adds. Everything is read from the org and the deployed metadata; product structure, prices and rules live in the catalogue (EPC), not in code.\n')
w('# 2 The catalogue\n')
w(f'The catalogue holds **{len(offers)} BT offers** and their components, priced from the **B2B Pricelist**. Offers are sold; components (products) sit under an offer as child lines.\n')
w('| Family | Offers |\n|---|---|')
for f in sorted(fam):
    w(f'| {f} | {", ".join(p["Name"] for p in sorted(fam[f], key=lambda x: x["ProductCode"]))} |')
w('')
w('## 2.1 Broadband (use case 1)\n\nEvery Full Fibre and Standard Fibre offer has the same structure: the hub, installation and care level always included, the rest optional. Example: Full Fibre 500 Essential.\n')
w(tree('BT_BB_500_ESSENTIAL')); w('')
w('## 2.2 Digital Voice (use case 1)\n\nExample: Digital Voice Standard. The number porting attributes sit on the offer (root) line.\n')
w(tree('BT_DV_STANDARD')); w('')
w('## 2.3 BT Net Managed (use case 2)\n\nThe managed network sold per site. The **Network Distance Charge** is always present and priced by distance band (A, B, C) from the site\'s distance to the exchange; the **Excess Construction Charge** is added only when new build is needed, priced by construction band. An offer counts as priced by distance because its structure holds the distance charge. Prices in the attribute pricing matrix: distance band A +€0, B +€10, C +€25 a month; construction band up to 200 m €1,200, 200 m to 1 km €3,500, over 1 km €8,000 one-off. A seller override of either charge (for example the distance charge at the Regional office sites at €5 a month) keeps the band and adds an ESM price adjustment for the difference on that site\'s line, so ESM\'s totals show the agreed price; the approval counts the reduction below the catalogue band price. Offers without the distance charge (BT Net 1G) are not priced by distance.\n')
w(tree('BT_NET_MANAGED')); w('')
w('## 2.4 Single BT Net offers\n\n' + ', '.join(f'{name_of[c]} (`{c}`)' for c in ['BT_NET_100M', 'BT_NET_1G', 'BT_NET_1G_RES', 'BT_NET_10G']) + ': one line each, without children; their technical order attributes sit on the offer line itself.\n')
w('| Offer | Attributes |\n|---|---|')
for c in ['BT_NET_100M', 'BT_NET_1G', 'BT_NET_1G_RES', 'BT_NET_10G']:
    w(f'| {name_of[c]} | {", ".join(sorted({a[2] for a in attrs_of[c]}))} |')
w('')
w('## 2.5 Promotions and price rules\n\n| Rule | Where it lives | Notes |\n|---|---|---|\n| Meal deal: broadband plus Digital Voice, 20% off both for 12 months | Catalogue promotions, two versions: *combinable* (with the Full Fibre launch offer) and *exclusive* | Chosen in the basket sentence (*combinable meal deal*) |\n| Full Fibre launch offer | Catalogue promotion | Kept with the combinable meal deal |\n| Distance band A, B, C | Attribute pricing matrix of the Network Distance Charge (attribute *Distance band*) | Set per site from the distance check (simulated BT service) |\n| Construction band | Attribute pricing matrix of the Excess Construction Charge | Only where new build is needed |\n| Seller overrides (meal deal %, distance or construction charge) | ESM price adjustments on the line | Reduction below the catalogue drives the approval level |\n')

w('# 3 Attributes: commercial and technical\n')
w('Attributes are grouped in categories. **Commercial** attributes configure what is sold and can change the price (ESM reprices when they change). **Technical order attributes** are not priced: they carry what fulfilment needs, are filled in from the customer\'s documents (order enrichment), and do not reprice the quote or invalidate a signed contract. Both are held on the line (quote line item, then order line) in ESM\'s attribute values.\n')
w('| Category | Kind | Attributes | On products |\n|---|---|---|---|')
for cat in sorted(cat_attrs, key=lambda c: (c in TECH, c)):
    kind = 'Technical (not priced)' if cat in TECH else ('Commercial (prices the site)' if cat in PRICED else 'Commercial')
    names = ', '.join(sorted(label_of[a] for a in cat_attrs[cat]))
    ps = sorted({p for s in cat_attrs[cat].values() for p in s})
    shown = ', '.join(name_of.get(p, p) for p in ps[:6]) + (f' and {len(ps) - 6} more' if len(ps) > 6 else '')
    w(f'| {cat} | {kind} | {names} | {shown} |')
w('')
w('## 3.1 Technical order attributes: where each one sits\n\nPlaced on the line that the detail is about, at root or child level, so that the order line for that component carries it.\n')
w('| Attribute | Code | Category | Sits on | Level | Copied to similar sites by default |\n|---|---|---|---|---|---|')
SHARED = {'BT_ATTR_CUST_INTERFACE', 'BT_ATTR_VLAN_ID', 'BT_ATTR_ALERT_CONTACT', 'BT_ATTR_DIRECTORY'}
ROOTS = set(offers)
for cat in ['BT Number Porting', 'BT Net Order Details']:
    for a in sorted(cat_attrs[cat], key=lambda x: label_of[x]):
        ps = sorted(cat_attrs[cat][a])
        lvl = 'root' if all(p in ROOTS for p in ps) else ('child' if not any(p in ROOTS for p in ps) else 'child; root on single offers')
        w(f'| {label_of[a]} | `{a}` | {cat} | {", ".join(name_of.get(p, p) for p in ps)} | {lvl} | {"yes" if a in SHARED else "no (differs per site)"} |')
w('')
w('**Copy to similar sites.** A site\'s technical attributes can be copied to other roots of the same offer that have the same children carrying them, child to child (Access to Access, Port to Port); charges and optional extras are ignored when comparing. Shared values are ticked by default; values that differ per site are copied only when ticked. The copy is prepared, applied, verified and can be undone.\n')

w('# 4 Where each detail is kept\n')
w('| Detail | ESM record and field | Written by | Reaches the order |\n|---|---|---|---|')
for r in [
    ('Site address, site name', 'Quote member (*Name* = street, *Title* = site name)', 'Add sites, document plan', 'Order member'),
    ('Site group (BT)', 'Quote member *Site Group* (`Site_Group__c`)', 'Plan, move, split', 'Order member'),
    ('ESM quote group (one shared line)', 'ESM quote group and its members', '*Make … one shared line*', 'Order'),
    ('Site contact name', 'Quote member first and last name; a **Contact** on the account (Title *Site contact: <site>*)', 'Checkout, planning, enrichment', 'Order member'),
    ('Site contact phone', 'The Contact', 'Checkout, planning, enrichment', 'Through the Contact'),
    ('Installation location, hazards and access, access hours, landlord consent, parking, power near the hub', 'The site\'s **Premises** (`ESM_Install_Location__c`, `ESM_Hazards_Access__c`, `ESM_Access_Hours__c`, `ESM_Landlord_Consent__c`, `ESM_Parking__c`, `ESM_Power_Near_Hub__c`); created from the site address when missing and linked from the quote member', 'Checkout, planning, enrichment', 'The order member links the same Premises'),
    ('Hub delivery address', 'Desk sale: the quote\'s shipping address. Multi-site: the Premises\' alternate (delivery) address', 'Checkout, enrichment', 'Copied with the quote / through the Premises'),
    ('Commercial configuration (speed, term, resilience, care level, users…)', 'Line attributes (commercial categories)', 'Basket, change setting', 'Order line'),
    ('Number to keep, current provider, directory, keep or new number', 'Digital Voice root line: *BT Number Porting* attributes', 'Checkout, enrichment', 'Order line'),
    ('NTE location, customer handoff, LAN range, VLAN, router and access point locations, alert contact', 'The matching BT Net line: *BT Net Order Details* attributes (section 3.1)', 'Enrichment, copy to similar sites', 'Order line'),
    ('Distance band, construction band', 'Network Distance Charge / Excess Construction Charge line attributes (priced)', 'Distance check', 'Order line'),
    ('Customer Order Reference', 'Quote `Customer_Order_Reference__c`', 'Contract sent', 'Orders'),
    ('Sub-order reference per site', 'Quote member `Sub_Order_Reference__c`', 'Contract signed', 'Sub-orders'),
    ('Contract, signature, checkout state (desk sale)', '`EsmNx_Desk__c` on the quote: contract version, signer, AiR, appointment, billing, credit', 'Contract, signature, checkout', 'Read when the orders are created'),
    ('Approvals and overrides', 'ESM approval process and price adjustments on the quote', 'Request and decide approval', 'Order prices'),
]:
    w('| ' + ' | '.join(r) + ' |')
w('')
w('A value still *to confirm* with the site is never written to these records. Saving an enrichment is all or nothing, and **Undo** puts the previous values back on each record.\n')

w('# 5 From quote to order\n')
w('| Step | ESM records created or changed |\n|---|---|')
for r in [
    ('Start the deal', 'Opportunity and Enterprise Quote on the customer account'),
    ('Sites', 'Quote members (one per site), with Site Group; ESM checks the address'),
    ('Offers', 'Quote line items: one root per site (multi-site) with its child lines; ESM prices them from the B2B Pricelist, promotions and the attribute pricing matrix'),
    ('Line check and distance', 'Connection type and distance band on each site\'s lines (simulated BT services); ESM reprices'),
    ('Overrides and approval', 'An ESM price adjustment per overridden charge (the difference to the catalogue band price); approval request and decision on the quote, which also counts as bid governance sign-off above €10,000 a month'),
    ('Contract', 'Pre-contract PDF on the quote; Customer Order Reference; after signature, a sub-order reference per site'),
    ('Checkout and planning', 'Contact, Premises and quote member details (section 4); billing account(s); credit check; appointment'),
    ('Order enrichment', 'Premises fields, contacts, line attributes (number porting, BT Net order details), in batches of 25 sites'),
    ('Create the orders', 'A master order and a sub-order per site (ESM). Every child line takes its root\'s site (quote member) first, so all of a site\'s lines, distance and construction charges included, go in that site\'s sub-order. Order members copy the quote members and link the same Premises; order lines carry the line attributes'),
    ('Submit to fulfilment', 'Needs the newer ESM release (not in esm264): shown on the Order step'),
]:
    w('| ' + ' | '.join(r) + ' |')
w('')
w('Every change goes through the ESM Harness Engine: prepared and checked in an ESM working cart where prices are involved, applied by the seller (or in one click for steps with nothing to choose), read back and verified, recorded with Undo.\n')

w('# 6 Objects and fields added\n')
w('## 6.1 Fields on standard and ESM objects\n')
w('| Object | Field | Label | Type | Purpose |\n|---|---|---|---|---|')
PURPOSE = {'Site_Group__c': 'BT site group: sites managed together, each with its own lines and price', 'Sub_Order_Reference__c': 'Site\'s sub-order reference (BT-AGT…-1-07), given when the contract is signed',
           'Customer_Order_Reference__c': 'Customer Order Reference (BT-AGT…-1), given when the contract is sent'}
for o in ['Quote', 'vlocity_cmt__QuoteMember__c', 'vlocity_cmt__Premises__c']:
    for f in sorted(glob.glob(f'{META}/{o}/fields/*.field-meta.xml')):
        x = open(f).read(); fn = tag(x, 'fullName'); t = tag(x, 'type'); ln = tag(x, 'length')
        w(f'| {o} | `{fn}` | {tag(x, "label")} | {t}{"(" + ln + ")" if ln else ""} | {PURPOSE.get(fn, tag(x, "description") or tag(x, "inlineHelpText"))} |')
w('')
w('Nothing else is added to standard or ESM objects: no triggers, validation rules or changes of type. Quote, quote member, line, group, discount, cart and order records are written only through ESM.\n')
w('## 6.2 Objects of ESM Deal Pilot\n')
w('| Object | Purpose |\n|---|---|')
for r in [
    ('`ESM_Harness_Capability__mdt`', 'The capability registry: each action (add sites, basket, enrichment, copy order details…) with its ESM steps, inputs, checks, policy and undo'),
    ('`ESM_Harness_Check__mdt`', 'Checks run before a change, after it is tried in a working cart, and after it is applied'),
    ('`ESM_Harness_Run__c`', 'One change requested through the harness: who asked and from where, the preview, checks, what was applied (step by step, for Undo) and the verification'),
    ('`ESM_Harness_Setting__mdt`', 'Org settings of the harness: authority, limits, address format, currency'),
    ('`ESM_Harness_Learned_Rule__c`', 'What the harness learned from people\'s answers (for example a phrase that names a site group)'),
    ('`EsmNx_Task__c`, `EsmNx_Turn__c`, `EsmNx_Delegation__c`', 'The orchestration layer: one task per request, its decisions and the work handed to the deal agents'),
    ('`EsmNx_Write_Intent__c`, `EsmNx_Write_Outcome__c`', 'Every prepared change with its idempotency key, and its verified outcome'),
    ('`EsmNx_Interaction_Card__c`', 'Questions and approvals of the exact version, on any channel'),
    ('`EsmNx_Plan_Row__c`', 'Document plans: one row per site read from the customer\'s document, with match, issue, suggested fix and decision; nothing reaches the quote until applied'),
    ('`EsmNx_Enrichment_Row__c`', 'Mobile fleet enrichment rows (porting forms, SIM lists) per subscriber'),
    ('`EsmNx_Desk__c`', 'Desk sale state per quote: company size, simulated availability, the basket\'s working cart, meal deal choice, contract and checkout'),
    ('`EsmNx_Setting__mdt`', 'Settings of ESM Deal Pilot (deal path, thresholds)'),
    ('`EsmNx_Change__e`', 'Live change notifications to the app'),
]:
    w('| ' + ' | '.join(r) + ' |')
w('')
w('# 7 Rules and assumptions\n\n| Rule | Source |\n|---|---|\n| Full Fibre only at a gold address; Standard Fibre (SoGEA) otherwise | Simulated BT line checker, by postcode in the demo |\n| A site group never means identical prices: each site has its own lines and price | BT requirement (use case 2) |\n| Distance-priced offers are always one line per site | Catalogue structure (Network Distance Charge) |\n| Technical order attributes do not reprice and do not invalidate a signed contract | Not priced; written as line attribute values |\n| A town is checked against its postcode only with evidence (other rows of the document, or another area\'s main town) | Planner rule: a postcode area holds many towns |\n| Submitting orders to fulfilment needs the newer ESM release | esm264 limitation |\n| Approval by the reduction below the catalogue: up to 5% the seller, above 5% Sales Manager, above 10% Commercial (also more than 10 sites or above €10,000 a month), above 20% Commercial Director | Assumption, to confirm with BT |\n| Orders above €10,000 a month need bid governance sign-off: a valid quote approval at Commercial level or above | Assumption, to confirm with BT |\n| A site is planned once it has its contact and date; installation location and access stay *to confirm* until the customer\'s documents give them, and are needed before the orders | Deal path rule |\n| Each site keeps its latest five customer messages (sub-order created, planned, date booked…) | The quote\'s state record has a size limit |\n')
open('/workspace/Atlas/guide/ESM_Reimagined_Catalogue_and_Data_Model.md', 'w').write('\n'.join(out))
print('written', len(out))
