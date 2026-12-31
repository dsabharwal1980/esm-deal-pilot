"""End-to-end flow: every layer, two entry paths (A: an agent identifies the work; B: the seller types an utterance)."""
import math
src = open('/workspace/Atlas/guide/diag2.py').read()
exec(src[:src.index('def poly(')] if 'def poly(' in src else src)   # helpers: font, wrap, box, band, head, legend, arrow, colours
from PIL import Image, ImageDraw
W, H = 2400, 1960
im = Image.new('RGB', (W, H), 'white'); d = ImageDraw.Draw(im)
head(d, W, 'End to end: what each layer does when a Deal Agent finds the work (A) and when the seller types (B)')
AMB = (245, 158, 11); AMBL = (254, 243, 199)
def num(x, y, n, col):
    d.ellipse([x - 19, y - 19, x + 19, y + 19], fill=col, outline='white', width=3)
    f = font(17, True); tw = d.textlength(n, font=f); d.text((x - tw / 2, y - 11), n, font=f, fill='white')
# bands
Y = [110, 330, 520, 800, 1000, 1220]; HB = [200, 170, 260, 180, 200, 300]
names = ['1  Experience layer (channels): where people ask and decide', '2  API gateway (Deal Pilot API): one secure way in', '3  Orchestration layer (Meta Harness): decides who does what', '4  Agent layer (Deal Agents): prepare the work', '5  Action execution layer (ESM Harness Engine): one change, safely', '6  System of record (ESM)']
for y, h, n in zip(Y, HB, names): band(d, y, h, n, W)
L, R = 250, W - 250   # inner area between the two tracks
# 1 surfaces
bw = (R - L - 60) / 4
for i, (t, b, c, bc) in enumerate([
    ('ESM Deal Pilot app', 'Today (prepared work by category) · quote header and tabs · Review plan · Approvals · Ask Coworker (⌘K)', NEW, NEWB),
    ('Agentforce Coworker (Lightning)', 'Skill ESM Deal Pilot hands ESM requests to the ESM Harness Assistant, an Agentforce Employee Agent (11 actions EsmHX_*)', VIOL, VIO),
    ('External assistants (MCP)', 'Server ESM Deal Pilot: 15 tools = invocable actions EsmNxT_*', VIOL, VIO),
    ('Slack #deal-desk', 'Approval and decision cards; buttons open the exact card (ESM_Slack_Webhook / Bot)', VIOL, VIO)]):
    box(d, L + i * (bw + 20), Y[0] + 40, bw, 150, t, b, c, bc)
# 2 admission
box(d, L, Y[1] + 40, R - L, 115, 'Deal Pilot API  /services/apexrest/esmnx/v1  (EsmNxApi)', 'One entry for every channel: runs as the person (user mode), routes ask · prepare · apply · undo · plan · pricing · approvals · journey, returns the same shapes everywhere; live changes go back as EsmNx_Change__e events', NEW, NEWB)
# 3 meta harness
mw = (R - L - 100) / 6
for i, (t, b) in enumerate([
    ('Task', 'EsmNx_Task__c: one per request (Ask, Change, DocumentPlan, Fleet, Decision, Version); process steps + cursor; revision'),
    ('Understand', 'Coordinator.ask: navigate · document · fleet · version · bulk price removals · discountIntent (value, charge, offer, reason) · otherwise the harness planner'),
    ('Registry guard', 'ESM_Harness_Capability__mdt + EsmNx_Registry.require: only registered, versioned capabilities, allowed on this surface'),
    ('Delegate', 'Turn + Delegation: which specialist, its scope (goal, allowed capabilities), expected result'),
    ('Write intent', 'EsmNx_Write_Intent__c: operation key (a second Apply never writes twice), payload hash, harness run'),
    ('Card · outcome', 'Interaction card (plan / discount approval, counter) · Write outcome (applied, mismatch, undone) · ordered process advanced by trigger EsmNx_HarnessRun')]):
    box(d, L + i * (mw + 20), Y[2] + 40, mw, 210, t, b, NEW, NEWB, tf=font(19, True), bf=font(15))
# 4 specialists
box(d, L, Y[3] + 40, R - L, 130, 'Briefing · Quote Planning · Site list correction · Deal path · Proposals · Fleet · Deal Desk · Validation · Order Readiness · Start a deal / Versions',
    'Each prepares work within its scope and returns it to the Meta Harness; none applies anything. Examples: Briefing reads quotes at 05:30 and names prepared workflows; Quote Planning reads a document into plan rows with issues and fixes; Deal Desk works out margin from ESM costs and a risk summary (prompt template EsmNx_Deal_Risk).', NEW, NEWB, tf=font(19, True), bf=font(16))
# 5 engine
box(d, L, Y[4] + 40, (R - L) * 0.62, 150, 'ESM Harness Engine: ground → try (preview, priced by ESM) → apply → verify → undo',
    '75 capabilities in the registry, 30 adapters (EsmHA_*, EsmNxA_*). Every run is an ESM_Harness_Run__c with its checks, preview, read-back and undo.', OLD, OLDB)
box(d, L + (R - L) * 0.64, Y[4] + 40, (R - L) * 0.36, 150, 'Statuses that move the process', 'Preparing → Previewed (or Question / Blocked) → Applying → Verified (or Mismatch) → Undone. The trigger tells the Meta Harness; auto steps apply on their own, seller steps wait for Apply.', OLD, OLDB, bf=font(15))
# 6 ESM
ew = (R - L - 60) / 4
for i, (t, b) in enumerate([
    ('Integration procedures', 'ESM_createQuoteVersion · create_NewGroupAssignMembers · AddMem_ToQG · ESM_BulkDeleteMembers · ESM_AddressValidation · AddQMQGToWC_CopyToEQ · CloneSalesQToWC_Discounts · CloneModifyTo_SalesQLIs · ESM_ExecuteBulkPriceLineItems · ESM_DeleteAppliedPromotions · ESM_DeleteCart · CPQ_GetPromotionsAppliedToCart · b2bExpress_SalesOrder'),
    ('Cart API (CpqAppHandler)', 'getCartsItems · postCartsItems · putCartsItems · getCartsProducts · getCartLineItemPrices · priceCart · postCartsPromoItems · getCartsDiscounts · postCartsDiscounts · deleteCartDiscount · deleteAdjustment · searchSalesConfigTemplate · applySalesConfigTemplate · startAsyncJob'),
    ('Invocable actions', 'vlocity_cmt CpqCartApplyAdjustmentInvocable · CpqCartDeleteItemInvocable · CpqCartUpdateProductAttributesInvocable · CpqCartGetOffersInvocable'),
    ('Approvals, templates, data', 'Approval process ESM_Custom_Discount_Approval (queue ESM_Discount_Approvals) · prompt template ESM_Parse_Site_Document · Quote, QuoteLineItem, vlocity_cmt quote members, groups, discounts, pricing adjustments, orders')]):
    box(d, L + i * (ew + 20), Y[5] + 40, ew, 250, t, b, ESM, ESMB, tf=font(19, True), bf=font(15))
# track A (left) and B (right)
ax, bx = 120, W - 120
d.text((40, Y[0] + 8 + 40), 'A  A Deal Agent', font=font(20, True), fill=VIO); d.text((40, Y[0] + 36 + 40), 'finds the work', font=font(20, True), fill=VIO)
d.text((W - 210, Y[0] + 48), 'B  The seller', font=font(20, True), fill=AMB); d.text((W - 210, Y[0] + 76), 'types', font=font(20, True), fill=AMB)
for (x, col) in [(ax, VIO), (bx, AMB)]:
    d.line([x, Y[0] + 120, x, Y[5] + 280], fill=col, width=6)
stopsA = [(Y[3] + 100, 'A1'), (Y[2] + 150, 'A2'), (Y[4] + 110, 'A3'), (Y[5] + 150, 'A4'), (Y[1] + 100, 'A5'), (Y[0] + 150, 'A6')]
stopsB = [(Y[0] + 150, 'B1'), (Y[1] + 100, 'B2'), (Y[2] + 110, 'B3'), (Y[3] + 100, 'B4'), (Y[4] + 110, 'B5'), (Y[5] + 150, 'B6'), (Y[2] + 200, 'B7'), (Y[0] + 190, 'B8')]
for y, n in stopsA: num(ax, y, n, VIO); d.line([ax + 20, y, L - 8, y], fill=VIO, width=3)
for y, n in stopsB: num(bx, y, n, AMB); d.line([R + 8, y, bx - 20, y], fill=AMB, width=3)
# layer labels drawn over the tracks
for y, n in zip(Y, names):
    f = font(19, True); tw = d.textlength(n, font=f); d.rectangle([30, y + 6, 40 + tw, y + 32], fill=GREY); d.text((36, y + 8), n, font=f, fill=MUT)
# step descriptions
ty = Y[5] + HB[5] + 30
d.rounded_rectangle([20, ty, W / 2 - 10, H - 70], 16, fill=VIOL, outline=VIO, width=2)
d.rounded_rectangle([W / 2 + 10, ty, W - 20, H - 70], 16, fill=AMBL, outline=AMB, width=2)
A = ['A1  A Deal Agent finds work: Briefing at 05:30 (for example a quote above the bid governance threshold), Quote Planning while reading a customer document, Validation after any change.',
     'A2  The Meta Harness records a task, checks the capability in the registry (Start_Workflow, Add_Offer_To_Sites…) and writes an intent with its operation key.',
     'A3  The ESM Harness Engine grounds and tries it: ESM prices it and the run waits as Previewed. Nothing is written to the quote.',
     'A4  ESM does the work behind the preview (for a document plan: groups, sites, offers through ESM procedures and the cart API).',
     'A5  The Deal Pilot API serves it to Today: prepared work by category (Sign-offs: Bid governance …) or a plan to review.',
     'A6  The seller opens it, reviews the money before and after, and applies or discards; undo stays available.']
B = ['B1  The seller types: "5% off all recurring charges on the whole quote because the customer moves all its sites" (app, Coworker or an MCP assistant).',
     'B2  The Deal Pilot API receives it as the person and opens a task.',
     'B3  The Meta Harness understands it deterministically (value 5, percent, recurring, whole quote, reason) and picks Draft_Discount; the registry allows it.',
     'B4  The Deal Desk Agent (a Deal Agent) is delegated: the seller authority (5%) decides whether approval is needed.',
     'B5  The ESM Harness Engine tries it: ESM prices the effect (EUR 23,765 a month across 8 lines) and the change waits as Previewed.',
     'B6  On Apply, ESM creates the discount and sends it to its approval process; after approval, Apply all approved runs one ESM step each and ESM reprices.',
     'B7  The trigger moves the intent to its outcome (Verified), records the card and the approver decision, and keeps undo.',
     'B8  The quote updates live: status, key figures, Pricing tab; the thread says what happened.']
fy = ty + 16
for col, items, x0 in [(VIO, A, 40), (AMB, B, W / 2 + 30)]:
    yy = fy
    for t in items:
        for l in wrap(d, t, font(17), W / 2 - 80): d.text((x0, yy), l, font=font(17), fill=INK); yy += 23
        yy += 6
legend(d, W, H)
im.save('img2/e2e_flow.png'); print(im.size)
