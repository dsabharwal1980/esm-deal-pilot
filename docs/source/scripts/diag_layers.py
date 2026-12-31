"""The six layers in plain words: one page, four columns (plain name, what it does, what it is made of, the bank branch analogy)."""
import sys
sys.argv = ['x']
exec(open('diag2.py').read().split('# 2 ----------')[0].split('# 1 ----------')[0])   # helpers and colours only
from PIL import Image, ImageDraw
def box(d, x, y, w, h, title, body, fill, border, tf=None, bf=None):
    d.rounded_rectangle([x,y,x+w,y+h], 14, fill=fill, outline=border, width=3)
    yy=y+12
    if title:
        for l in wrap(d, title, tf, w-26): d.text((x+13,yy), l, font=tf, fill=INK); yy+=34
        yy+=4
    for l in wrap(d, body, bf, w-26): d.text((x+13,yy), l, font=bf, fill=INK); yy+=30

W, H = 2200, 1720
im = Image.new('RGB', (W, H), 'white'); d = ImageDraw.Draw(im)
head(d, W, 'ESM Deal Pilot: the six layers in plain words')
cols = [(40, 430, 'Layer'), (490, 560, 'What it does (functional)'), (1070, 640, 'What it is made of (technical)'), (1730, 430, 'Like a bank branch')]
y0 = 104
for x, w, t in cols: d.text((x + 6, y0), t, font=font(22, True), fill=MUT)
rows = [
 ('1 · Screens and assistants', 'Experience layer', 'Where people ask and decide: the ESM Deal Pilot app, Agentforce Coworker, Slack, other AI assistants. Shows the next step, the prepared change, Apply, Undo.',
  'React app (UI bundle esmDealPilot) in Lightning; Coworker skill + ESM Harness Assistant; MCP server with 15 tools; Slack cards. No business logic.', 'The branch counter and the banking app, where the customer asks and signs', VIOL, VIO),
 ('2 · Front door', 'Deal Pilot API (/esmnx/v1)', 'One entrance for every screen and assistant. Checks who is asking, takes the request in a fixed format and passes it in. The same answer whichever screen asked.',
  'One Apex REST class, EsmNxApi: a fixed list of requests (ask, prepare, apply, undo, today, journey, sites, desk…). Runs as the signed-in person.', 'The reception desk: checks your ID, takes your form, sends it to the right person', NEW, NEWB),
 ('3 · Coordinator', 'Meta Harness (orchestration)', 'Decides what should happen and in which order: opens a job ticket, picks the specialist and the action, checks the action is allowed, asks for approval, runs multi-step jobs, makes sure nothing is done twice.',
  'Apex EsmNx_Coordinator, EsmNx_Registry, EsmNx_Journal; records Task, Turn, Delegation, Write Intent (operation key), Write Outcome, Interaction Card; trigger EsmNx_HarnessRun.', 'The case manager: opens a case file, assigns the adviser, gets sign-off, keeps the file', NEW, NEWB),
 ('4 · Specialists', 'Deal Agents', 'Experts that prepare the work, each in its own field: read a customer document into a plan, work out the deal path and the next step, build a basket, group sites, plan installation, read order details.',
  'Apex services: EsmNx_Planning, EsmNx_Journey, EsmNx_Desk, EsmNx_Sites, EsmNxA_Enrich, EsmNx_DealDesk…; staging Plan Row; deal state EsmNx_Desk__c.', 'The specialist advisers (mortgages, business accounts) who prepare the paperwork', NEW, NEWB),
 ('5 · Safe executor', 'ESM Harness Engine (execution)', 'The only layer that changes ESM. Every change follows the same five steps: check the inputs, let ESM price a preview, apply when the seller says so, read the result back, keep what is needed to undo.',
  'Apex EsmHarness + 30 adapters (EsmHA_*, EsmNxA_*); 75 registered actions (ESM_Harness_Capability__mdt); every change is an ESM_Harness_Run__c; its own small API /esmharness/v1.', 'The teller: the only one who posts to accounts, always by the same procedure, and can reverse a posting', OLD, OLDB),
 ('6 · System of record', 'ESM (Communications Cloud)', 'Holds the truth: quotes, sites, lines, prices, discounts, approvals, orders. Prices and checks everything.',
  'vlocity_cmt objects; integration procedures, cart API, invocable actions, approval process, pricing matrix, Create Final Orders.', 'The core banking ledger', ESM, ESMB),
]
y = y0 + 44; RH = 250
for name, formal, func, tech, bank, fill, border in rows:
    d.rounded_rectangle([20, y, W - 20, y + RH - 26], 18, fill=GREY, outline=GREYB, width=2)
    box(d, 40, y + 16, 430, RH - 58, name, formal, fill, border, font(27, True), font(22))
    box(d, 490, y + 16, 560, RH - 58, '', func, 'white', GREYB, font(4), font(22))
    box(d, 1070, y + 16, 640, RH - 58, '', tech, 'white', GREYB, font(4), font(22))
    box(d, 1730, y + 16, 430, RH - 58, '', bank, 'white', GREYB, font(4), font(22))
    if name[0] != '6': arrow(d, 255, y + RH - 40, 255, y + RH + 14, MUT, 5)
    y += RH
d.text((40, H - 46), 'A request goes down the layers; the answer comes back up. Only layer 5 changes ESM, and only when the seller has said Apply (or the step has nothing to choose).', font=font(19), fill=MUT)
im.save('img2/layers_plain.png'); print(im.size)
