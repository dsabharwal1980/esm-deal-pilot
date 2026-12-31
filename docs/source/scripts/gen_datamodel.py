"""Generates the 'Data model changes' section of the architecture document from the deployed metadata (single source of truth)."""
import re, os, glob, html, json
ROOT = '/workspace/Atlas/nx/force-app/main/default'
def tag(x, t):
    m = re.search(rf'<{t}>(.*?)</{t}>', x, re.S); return html.unescape(m.group(1).strip()) if m else ''
OBJ = {
 'EsmNx_Desk__c': ('New', 'Custom object', 'The deal state per quote that ESM has no place for: desk sale basket and meal deal choice, contract (ID, version, signer, PDF, fingerprint), checkout (AiR, appointment, billing, credit), line check and distance per site, overrides, the quote approval and its history, sub-order references and the latest customer messages per site.'),
 'Quote': ('Extended', 'Standard object (1 field)', 'Customer Order Reference (BT-AGT…-1), set when the contract is sent; on the contract, the orders and the messages.'),
 'vlocity_cmt__Premises__c': ('Extended', 'ESM object (6 fields)', 'Installation details per site (location, hazards and access, access hours, landlord consent, parking, power near the hub), from checkout, planning and order enrichment; the order member links the same Premises.'),
 'vlocity_cmt__QuoteMember__c': ('Extended', 'ESM object (2 fields)', 'Site Group (BT\'s label: sites managed together, each with its own lines and price) and the site\'s sub-order reference.'),
 'EsmNx_Task__c': ('New', 'Custom object', 'One record per request (Ask, Change, DocumentPlan, Fleet, Decision, Version): status, progress, the ordered process (steps, cursor), the exact revision approved.'),
 'EsmNx_Turn__c': ('New', 'Custom object (master-detail to Task)', 'Each decision on a task: understand, delegate, approve; capability, action and reason code.'),
 'EsmNx_Delegation__c': ('New', 'Custom object (master-detail to Turn)', 'A Deal Agent asked to do part of a task, with its scope (context package), expected outcome and result.'),
 'EsmNx_Write_Intent__c': ('New', 'Custom object', 'Every change an agent or seller prepares: operation key (idempotency), payload and hash, the ESM harness run, who prepared it.'),
 'EsmNx_Write_Outcome__c': ('New', 'Custom object', 'The verified result of a write intent (applied, mismatch, undone) with evidence; upserted on the intent key.'),
 'EsmNx_Interaction_Card__c': ('New', 'Custom object', 'Questions and approvals of the exact version (plan approval, discount approval, counter-proposal) on any channel (app, Slack).'),
 'EsmNx_Plan_Row__c': ('New', 'Custom object (master-detail to Task)', 'Plan staging for customer documents: one row per site with match status, confidence, offer(s), issue, suggested fix and decision. Nothing reaches the quote until the plan is applied.'),
 'EsmNx_Enrichment_Row__c': ('New', 'Custom object', 'Order enrichment read from customer files (porting forms, SIM lists) per subscriber line.'),
 'EsmNx_Change__e': ('New', 'Platform event', 'Live change notifications to the UI (quote, task, intent, kind).'),
 'EsmNx_Setting__mdt': ('New', 'Custom metadata type', 'Settings of ESM Deal Pilot (one record: Default).'),
 'ESM_Harness_Capability__mdt': ('Extended', 'Custom metadata type', 'The capability registry of the ESM Harness Engine, with four fields for versioned contracts.'),
}
PURPOSE = {
 'EsmNx_Task__c.Brief__c': 'Request details and the ordered process (JSON)', 'EsmNx_Task__c.Idempotency_Key__c': 'Request key so a repeated request does not start twice',
 'EsmNx_Task__c.Context_Revision__c': 'Revision of the plan; Apply must match the version the seller reviewed', 'EsmNx_Task__c.Kind__c': 'Ask, Change, DocumentPlan, Fleet, Decision, Version',
 'EsmNx_Write_Intent__c.Operation_Key__c': 'Unique key per change; a second Apply returns "already applied"', 'EsmNx_Write_Intent__c.Harness_Run__c': 'The ESM harness run that prices, applies and undoes it',
 'EsmNx_Write_Outcome__c.Intent_Key__c': 'Upsert key (one outcome per intent)', 'EsmNx_Interaction_Card__c.Version__c': 'Exact version approved',
 'EsmNx_Plan_Row__c.Offer__c': 'One or more root offers, separated by "; "', 'EsmNx_Plan_Row__c.Issue__c': 'Issue type (for example Postcode badly formatted, Not a site request)',
 'EsmNx_Plan_Row__c.Fix__c': 'Suggested fix (JSON of field values)', 'EsmNx_Plan_Row__c.Fix_Label__c': 'Suggested fix in words', 'EsmNx_Plan_Row__c.Fix_Confidence__c': 'Confidence of the suggested fix (0–100)',
 'EsmNx_Plan_Row__c.Match_Status__c': 'Matched, New site, Needs input, Duplicate, Created', 'EsmNx_Plan_Row__c.Decision__c': 'Pending, Accepted, Edited, Rejected',
 'EsmNx_Plan_Row__c.Group__c': 'Group (site type) the site is created in', 'EsmNx_Plan_Row__c.Raw__c': 'The original row as read from the document',
 'EsmNx_Setting__mdt.Adaptive_Journey__c': 'Deal path on/off', 'EsmNx_Setting__mdt.Journey_Small_Max__c': 'Most sites for a small business deal (20)',
 'ESM_Harness_Capability__mdt.Contract_Version__c': 'Version of the capability contract', 'ESM_Harness_Capability__mdt.Surfaces__c': 'Surfaces allowed to use it (App, MCP, Coworker, All)',
 'ESM_Harness_Capability__mdt.Side_Effects__c': 'What it changes, in words (for example "Removes discounts; undoable")', 'ESM_Harness_Capability__mdt.Output_Schema__c': 'Shape of what it returns',
}
def ftype(x):
    t = tag(x, 'type')
    if t in ('Text',): return f'Text({tag(x,"length")})'
    if t in ('LongTextArea', 'TextArea'): return f'Long text({tag(x,"length") or "32768"})' if t == 'LongTextArea' else 'Text area(255)'
    if t in ('Number', 'Percent', 'Currency'): return f'{t}({tag(x,"precision")},{tag(x,"scale")})'
    if t == 'Lookup': return f'Lookup → {tag(x,"referenceTo")}'
    if t == 'MasterDetail': return f'Master-detail → {tag(x,"referenceTo")}'
    if t == 'Picklist': return 'Picklist'
    return t or 'Text'
out = ['## 8.1 Data model changes (complete list)', '',
       'Generated from the deployed metadata. Each object is shown with the layer it belongs to (section 4). The capability registry of the ESM Harness Engine carries four fields for versioned contracts; nothing was removed or changed in type.', '',
       '**Changed since 23 December (ESM Reimagined):** one field on Quote (Customer Order Reference), six on the ESM Premises (installation details) and two on the ESM quote member (Site Group, Sub-Order Reference), all additive. No validation rules or triggers were added to standard or ESM objects; no field changed type. Quote, quote member, line, group, discount, cart and order records are still written only through ESM (integration procedures, cart APIs, the approval process) via the ESM Harness Engine; the Premises fields are written as user. Line attributes (technical order details, number porting) are values of catalogue attributes, not fields.', '',
       '### Summary', '', '| Object | Layer | Type | Records named | Purpose |', '|---|---|---|---|---|']
LAYER = {'EsmNx_Desk__c': 'Deal Agents (desk sale and site groups)', 'Quote': 'System of record (ESM), extended', 'vlocity_cmt__Premises__c': 'System of record (ESM), extended', 'vlocity_cmt__QuoteMember__c': 'System of record (ESM), extended', 'ESM_Harness_Capability__mdt': 'ESM Harness Engine (registry)', 'EsmNx_Plan_Row__c': 'Deal Agents (Quote Planning)', 'EsmNx_Enrichment_Row__c': 'Deal Agents (Order Readiness)', 'EsmNx_Change__e': 'Deal Pilot API (live events)', 'EsmNx_Setting__mdt': 'Settings'}
objs = sorted(glob.glob(f'{ROOT}/objects/*'))
detail = []
for od in objs:
    o = os.path.basename(od)
    st, ty, purpose = OBJ.get(o, ('New', 'Custom object', ''))
    meta = open(f'{od}/{o}.object-meta.xml').read() if os.path.exists(f'{od}/{o}.object-meta.xml') else ''
    nm = re.search(r'<nameField>(.*?)</nameField>', meta, re.S)
    named = (tag(nm.group(1), 'displayFormat') or tag(nm.group(1), 'type')) if nm else ('—' if o.endswith(('__mdt', '__e')) else '')
    out.append(f'| `{o}` | {LAYER.get(o, "Meta Harness")} | {ty} | {named or "—"} | {purpose} |')
    rows = []
    for ff in sorted(glob.glob(f'{od}/fields/*.field-meta.xml')):
        x = open(ff).read(); fn = tag(x, 'fullName')
        req = 'yes' if tag(x, 'required') == 'true' or tag(x, 'type') == 'MasterDetail' else ''
        rows.append(f'| `{fn}` | {tag(x,"label")} | {ftype(x)} | {req} | {PURPOSE.get(o+"."+fn, tag(x,"description") or tag(x,"inlineHelpText") or "")} |')
    detail.append((o, st, rows))
out += ['', f'**Totals:** {len(detail)} objects or types, {sum(len(r) for o,s,r in detail)} fields.', '']
for o, st, rows in detail:
    out += [f'### `{o}` · {LAYER.get(o, "Meta Harness")}', '', '| Field (API name) | Label | Type | Required | Purpose |', '|---|---|---|---|---|'] + rows + ['']
# metadata records
out += ['### Metadata records', '', '| Record | Kind | Content |', '|---|---|---|']
for f in sorted(glob.glob(f'{ROOT}/customMetadata/*.md-meta.xml')):
    n = os.path.basename(f).replace('.md-meta.xml', ''); x = open(f).read()
    if n.startswith('ESM_Harness_Capability.'):
        desc = re.search(r'<field>Description__c</field><value[^>]*>(.*?)</value>', x, re.S)
        kind = re.search(r'<field>Kind__c</field><value[^>]*>(.*?)</value>', x, re.S)
        out.append(f'| `{n}` | Capability ({kind.group(1) if kind else ""}) | {html.unescape(desc.group(1)).strip()[:220] if desc else ""} |')
    else:
        vals = re.findall(r'<field>(.*?)</field><value[^>]*>(.*?)</value>', x, re.S)
        out.append(f'| `{n}` | Settings record | ' + '; '.join(f'{k.replace("__c","").replace("_"," ")} = {html.unescape(v)}' for k, v in vals) + ' |')
out += ['| `ESM_Harness_Setting.Default` (ESM Harness Engine) | Demo value | Workspace URL set to ESM Deal Pilot so assistant links open it; clear it after the demo to return links to the ESM Agentic Workspace |', '',
        '### Access (permission sets)', '', '| Permission set | Grants |', '|---|---|',
        '| ESM Deal Pilot User | Read/create/edit on the ESM Deal Pilot objects above (field-level access to every field), the app, and the Apex entry points; sellers and approvers |',
        '| ESM Deal Pilot Admin | View all / modify all on the same objects, to see and fix every task, plan and card |', '',
        '### Retention and volumes', '', '| Object | Expected volume | Note |', '|---|---|---|',
        '| Plan rows | Up to 5,000 per document plan | Kept with the plan for audit; delete old plans with their task (master-detail cascade) |',
        '| Tasks, turns, delegations | A few per request | Audit and resume; turns and delegations cascade with the task |',
        '| Write intents and outcomes | One each per prepared change | Audit of every write and its verified result |',
        '| Interaction cards | One per question or approval | Exact-version decisions, Slack thread reference |',
        '| Deal state (EsmNx_Desk__c) | One per quote | One long text of at most 131,072 characters; each site keeps its latest five customer messages so 50+ site quotes fit |', '']
open('/workspace/Atlas/guide/datamodel_section.md', 'w').write('\n'.join(out))
print('\n'.join(out[:30]))
