from PIL import Image, ImageDraw, ImageFont
import glob, os
os.makedirs('img2', exist_ok=True)
def font(sz, bold=False):
    for p in (['/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'] if bold else ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf']) + glob.glob('/usr/share/fonts/**/*.ttf', recursive=True):
        try: return ImageFont.truetype(p, sz)
        except Exception: pass
    return ImageFont.load_default()
NAVY=(12,35,64); NEW=(212,237,218); NEWB=(46,132,74); OLD=(215,235,251); OLDB=(11,92,171); ESM=(246,211,107); ESMB=(168,120,0); INK=(16,32,51); MUT=(93,113,144)
VIO=(138,63,240); VIOL=(236,225,253); GREY=(244,247,251); GREYB=(200,210,225); RED=(182,5,84); REDL=(249,217,229)
def wrap(d, text, f, w):
    out=[]
    for para in text.split('\n'):
        line=''
        for word in para.split(' '):
            t=(line+' '+word).strip()
            if d.textlength(t, font=f) <= w: line=t
            else: out.append(line); line=word
        out.append(line)
    return out
def box(d, x, y, w, h, title, body, fill, border, tf=None, bf=None):
    d.rounded_rectangle([x,y,x+w,y+h], 14, fill=fill, outline=border, width=3)
    tf=tf or font(21,True); bf=bf or font(16)
    yy=y+10
    for l in wrap(d, title, tf, w-26): d.text((x+13,yy), l, font=tf, fill=INK); yy+=26
    yy+=6
    for l in wrap(d, body, bf, w-26): d.text((x+13,yy), l, font=bf, fill=INK); yy+=21
def band(d, y, h, label, W):
    d.rounded_rectangle([20,y,W-20,y+h], 18, fill=GREY, outline=GREYB, width=2)
    d.text((36,y+8), label, font=font(19,True), fill=MUT)
def head(d, W, text):
    d.rectangle([0,0,W,84],fill=NAVY); d.text((30,22),text,font=font(30,True),fill='white')
def legend(d, W, H, extra=None):
    x=40; y=H-46
    for c,b,t in [(NEW,NEWB,'Deal Pilot: app, API gateway, orchestration, agents'),(VIOL,VIO,'Experience: Agentforce, Slack, MCP'),(OLD,OLDB,'Action execution (ESM Harness Engine)'),(ESM,ESMB,'System of record (ESM)')]+(extra or []):
        d.rounded_rectangle([x,y,x+26,y+26],6,fill=c,outline=b,width=2); d.text((x+36,y+2),t,font=font(16),fill=INK); x+=36+d.textlength(t,font=font(16))+40
def arrow(d, x1, y1, x2, y2, color=MUT, w=4, label=None):
    d.line([x1,y1,x2,y2], fill=color, width=w)
    import math
    a=math.atan2(y2-y1, x2-x1); L=16
    d.polygon([(x2,y2),(x2-L*math.cos(a-0.45),y2-L*math.sin(a-0.45)),(x2-L*math.cos(a+0.45),y2-L*math.sin(a+0.45))], fill=color)
    if label:
        f=font(15); tw=d.textlength(label,font=f); mx=(x1+x2)/2; my=(y1+y2)/2
        d.rectangle([mx-tw/2-4,my-11,mx+tw/2+4,my+10], fill='white'); d.text((mx-tw/2,my-9), label, font=f, fill=INK)

# 1 ---------- functional architecture
W,H=1900,1620; im=Image.new('RGB',(W,H),'white'); d=ImageDraw.Draw(im)
head(d,W,'ESM Deal Pilot: functional architecture by layer (agents prepare, the seller decides)')
band(d,100,200,'1  Experience layer (channels): where people ask and decide',W)
for i,(t,b) in enumerate([('ESM Deal Pilot app','Today · Start a deal · Deal path · Review Plan with issues · Sites → Offers Summary → Orders · Proposals · Approvals · Path to order'),
    ('Agentforce Coworker','Lightning Ask · the ESM Deal Pilot skill hands ESM requests to the ESM Harness Assistant (Agentforce Employee Agent)'),('Slack / Teams','Deal-desk approval cards (#deal-desk) · Teams card contract (stub)'),('External assistants (MCP)','ESM Deal Pilot tool server: 13 governed tools')]):
    box(d,40+i*462,140,440,148,t,b,NEW if i==0 else VIOL,NEWB if i==0 else VIO)
band(d,320,170,'2  API gateway (Deal Pilot API): one secure way in, the same checks for every channel (runs as the person)',W)
box(d,40,358,1820,118,'Deal Pilot API (/esmnx/v1)','ask · prepare · apply · undo · discard · today · journey · plan (start, fix, update, apply, undo) · proposals · version · fleet · deal desk · readiness · enrichment · activity · registry · ESM harness pass-through',NEW,NEWB)
band(d,510,300,'3  Orchestration layer (Meta Harness): decides who does what, guards every change, gets approvals, resumes',W)
for i,(t,b) in enumerate([('Tasks & turns','Every request is a task; every decision a turn (understand, delegate, approve)'),('Write intents','Operation key per change: a retry never writes twice; verified outcome recorded'),('Interaction cards','Questions and approvals of the exact version (plan, discount, counter-proposal)'),('Ordered processes','Plans, fleets, decisions: fixed steps, gated, resumable, undone in reverse'),('Capability registry','Versioned contracts; unknown capabilities refused (determinism guard)')]):
    box(d,40+i*366,550,350,245,t,b,NEW,NEWB)
band(d,830,330,'4  Agent layer (Deal Agents): prepare the work (nothing is applied without the seller)',W)
ag=[('Briefing','Today tiles, reasons, overnight prep'),('Quote Planning','Document → plan, matching by meaning, multi-offer'),('Site list correction','Issue per row, fix + confidence, bulk fix'),('Deal path','Single / small / large, skips with reasons'),('Proposals','Options = ESM versions, customer view'),
    ('Fleet','N × plan → lines, groups, offers'),('Deal Desk','Margin, AI risk, approve / counter'),('Validation','Path to order after every change'),('Order Readiness','Preview, enrichment, eSIM'),('Start a deal / Versions','Prospect · existing · renewal · ESM Create Version')]
for i,(t,b) in enumerate(ag):
    box(d,40+(i%5)*366,870+(i//5)*140,350,128,t,b,NEW,NEWB,font(18,True),font(15))
band(d,1190,300,'5  Action execution layer (ESM Harness Engine): one change, safely  ·  6  System of record (ESM)',W)
box(d,40,1230,880,240,'ESM Harness Engine','75 registered capabilities: ground → try (priced by ESM) → apply → verify → undo; document reading; working carts; eligibility; discounts; final orders. Runs as the person.',OLD,OLDB)
box(d,940,1230,920,240,'ESM (Communications Cloud)','Pricing, rules, eligibility, quote members and groups (one or more root offers per location or group), working cart, Create Version (ESM_createQuoteVersion), discount approval process, final orders and suborders',ESM,ESMB)
legend(d,W,H); im.save('img2/arch_functional.png')

# 2 ---------- technical building blocks
W,H=1900,1900; im=Image.new('RGB',(W,H),'white'); d=ImageDraw.Draw(im)
head(d,W,'ESM Deal Pilot: technical building blocks by layer')
rows=[
 ('Experience layer: the ESM Deal Pilot app (React UI Bundle esmDealPilot)',[('Deal Pilot screens','Shell, Today, New deal, Deal path with the Next box (one click or review), the change under the Next box, Desk sale, Site group summary, Review Plan, Approvals, Order enrichment and Order details, Details, Activity',NEW,NEWB),('Workspace components','Answers, prepared-change cards, persona views, artifacts, design canvas, working cart, Add products',NEW,NEWB),('ESM step screens','Sites, Offers Summary, Orders, Final Orders, Create Enterprise Quote',NEW,NEWB)]),
 ('Experience layer: Agentforce, Slack, MCP',[('ESM Harness Assistant (Agentforce Employee Agent) + Coworker skill ESM Deal Pilot','11 actions EsmHX_*; the skill routes ESM requests to the agent',VIOL,VIO),('MCP server ESM Deal Pilot','15 tools = 15 invocable actions (EsmNxT_*)',VIOL,VIO),('Slack #deal-desk','Approval cards through ESM_Slack_Webhook / ESM_Slack_Bot',VIOL,VIO)]),
 ('API gateway (Deal Pilot API) and orchestration layer (Meta Harness)',[('EsmNxApi  (REST /esmnx/v1)','One API gateway for app, MCP and Slack links',NEW,NEWB),('EsmNx_Coordinator · EsmNx · EsmNx_Registry','Tasks, intents, processes, resume, registry guard, versions',NEW,NEWB),('Trigger EsmNx_HarnessRun','ESM run status → intent status → next process step',NEW,NEWB)]),
 ('Agent layer: Deal Agents (Apex services)',[('Planning · PlanJob · PlanIssues','Document → plan (chunked, async), matching, issues, bulk fixes, multi-offer',NEW,NEWB),('Journey · Proposals · Briefing · Validation','Deal path, options, Today, Path to order',NEW,NEWB),('Desk · DeskCheckout · Sites · SiteGroups · Enrich · References','Desk sale (UC-1), site groups and distance (UC-2), approvals by level, contract, planning, order enrichment, order references; also DealDesk, Orders, DealStarter, Fleet',NEW,NEWB)]),
 ('Memory and context: Meta Harness records (custom objects and metadata)',[('Task · Turn · Delegation · Write Intent · Write Outcome · Interaction Card','Meta Harness records (audit and resume)',NEW,NEWB),('Plan Row · Enrichment Row · EsmNx_Desk__c · EsmNx_Change__e','Plan staging; the deal\'s state per quote (basket, contract, checkout, distance, approval, messages); live change events',NEW,NEWB),('EsmNx_Setting__mdt · ESM_Harness_Capability__mdt','Settings (deal path, limits, margin); capability registry with versioned contracts',NEW,NEWB)]),
 ('Action execution layer (ESM Harness Engine)',[('EsmHarness · EsmHarnessEsm · ESM_Harness_Run__c','Registry, runs, ground → try → apply → verify → undo; the single wrapper around ESM',OLD,OLDB),('Adapters EsmHA_* · EsmNxA_*','30 adapters behind 75 capabilities (quotes, sites, site groups, offers, distance, overrides, approvals, contract, checkout, enrichment, orders, fleets, versions)',OLD,OLDB),('EsmHarnessApi · EsmHarnessSettings','Engine API and settings (assistant link address)',OLD,OLDB)]),
 ('System of record: ESM (vlocity_cmt)',[('Quote, members, groups, lines, discounts','One or more root offers per location / subscriber / group',ESM,ESMB),('Integration procedures','ESM_createQuoteVersion, create_NewGroupAssignMembers, document engine',ESM,ESMB),('Approvals, prices and orders','ESM_Custom_Discount_Approval; attribute pricing matrix (distance, construction); Create Final Orders (a sub-order per site)',ESM,ESMB)])]
y=104
for label, items in rows:
    band(d,y,236,label,W)
    for i,(t,b,c,bc) in enumerate(items): box(d,40+i*610,y+40,590,182,t,b,c,bc,font(19,True),font(16))
    y+=250
legend(d,W,H); im.save('img2/arch_technical.png')

# 3 ---------- life of a change
W,H=1900,1120; im=Image.new('RGB',(W,H),'white'); d=ImageDraw.Draw(im)
head(d,W,'The life of a change: prepared by an agent, priced by ESM, applied only by the seller')
lanes=['Seller (experience)','API gateway + Meta Harness','Deal Agent','ESM Harness Engine','ESM (system of record)']
lx=[180,560,940,1320,1700]
for x,l in zip(lx,lanes):
    d.rounded_rectangle([x-170,100,x+170,150],12,fill=NAVY); f=font(18,True); d.text((x-d.textlength(l,font=f)/2,114),l,font=f,fill='white')
    d.line([x,150,x,1040],fill=GREYB,width=3)
steps=[(0,1,'"8% off for a 36-month commitment"',190),(1,1,'task + turn; registry check (capability known?)',250),(1,2,'delegate with scope: prepare only',310),(2,3,'prepare Draft_Discount',370),(3,4,'price it (no write)',430),(4,3,'priced preview',490),
       (3,1,'run Previewed → write intent (operation key)',550),(1,0,'card: money before / after',610),(0,1,'Apply (this exact version)',690),(1,3,'apply (idempotent: second apply = no write)',750),(3,4,'write + verify read-back',810),(4,3,'verified',870),(3,1,'outcome recorded; approval card → deal desk (app + Slack)',930),(1,0,'Applied · Undo',990)]
for a,b,t,y in steps:
    if a==b:
        d.rounded_rectangle([lx[a]-200,y-18,lx[a]+200,y+18],10,fill=VIOL,outline=VIO,width=2); f=font(15); d.text((lx[a]-d.textlength(t,font=f)/2,y-9),t,font=f,fill=INK)
    else:
        arrow(d,lx[a],y,lx[b]+(-12 if b>a else 12),y,NEWB if a<b else OLDB,4,t)
im.save('img2/life_of_change.png')

# 4 ---------- document to quote
W,H=1900,720; im=Image.new('RGB',(W,H),'white'); d=ImageDraw.Draw(im)
head(d,W,'From the customer\'s document to a priced quote (site list correction at scale)')
st=[('1  Read','Sheet, CSV, PDF, Word or email. Columns recognised by heading; prose read by the ESM document engine. 200 rows per background job, chained (up to 5,000 rows). Progress and partial results.',NEW,NEWB),
    ('2  Match','Sites already on the quote (name, title, postcode + street). Offers by meaning: abbreviations, plurals, typos, synonyms; one or more root offers per site ("BT Net 1G + Business Internet Essential").',NEW,NEWB),
    ('3  Find issues','Postcode format / missing / invalid · town missing or not matching the postcode (learnt from the document, then postcode area) · street missing · service unclear / not in catalogue / none asked · duplicates.',NEW,NEWB),
    ('4  Suggest fixes','Fix + confidence where the document or postcode tells us (98% postcode format; 85-96% town; offer score). Nothing guessed for missing streets, postcodes or unknown services.',NEW,NEWB),
    ('5  Seller reviews','Issues cards: See the N rows · Apply N fixes · Ask customer about N (list + draft email) · Accept all suggestions ≥ 85%. Row edits, add rows, accept / reject. Nothing written yet.',NEW,NEWB),
    ('6  Apply this version','Seller approves this exact plan version. Fixed ESM steps: create quote (if new) → sites per group (400 a step) → each offer per group. Undo in reverse.',NEW,NEWB)]
for i,(t,b,c,bc) in enumerate(st):
    x=40+(i%3)*620; y=110+(i//3)*260
    box(d,x,y,590,220,t,b,c,bc,font(22,True),font(17))
    if i%3<2: arrow(d,x+592,y+110,x+618,y+110,MUT,5)
arrow(d,1280+295,332,40+295,368,MUT,4)
d.rounded_rectangle([40,640,1860,692],12,fill=ESM,outline=ESMB,width=2)
d.text((56,654),'ESM creates and prices everything (sites, groups, offers, settings, discounts). Measured: 2,540 rows read in 120-136 s; 5,000 rows in 247 s; 260 fixes applied in about 22 s; 2,540 / 2,540 rows right against the answer key.',font=font(16),fill=INK)
im.save('img2/document_to_quote.png')

# 5 ---------- deal path
W,H=1900,1060; im=Image.new('RGB',(W,H),'white'); d=ImageDraw.Draw(im)
head(d,W,'One deal path for every deal: same eight steps, skipped automatically when they do not apply')
types=[('Single site','1 site · labels: Your site → Plans → Add-ons and price → Order',['Intake','Configure','Proposals','Order'],{'Groups':'one site, one Group','Negotiate':'no negotiation unless you ask','Approvals':'inside policy','Serviceability':'no exceptions (if all checked)'}),
       ('Small business','2-20 sites (setting) · Groups count as done when every site has its offer',['Intake','Groups','Configure','Proposals','Order'],{'Negotiate':'no discount yet','Approvals':'inside policy','Serviceability':'no exceptions (if all checked)'}),
       ('Large enterprise','21+ sites, or a document with no sites yet · every step can apply',['Intake','Serviceability','Groups','Configure','Proposals','Negotiate','Approvals','Order'],{'Approvals':'only if nothing waits for approval'})]
for r,(t,sub,shown,sk) in enumerate(types):
    y=110+r*290
    d.rounded_rectangle([30,y,1870,y+260],16,fill=GREY,outline=GREYB,width=2)
    d.text((50,y+14),t,font=font(24,True),fill=NAVY); d.text((50,y+48),sub,font=font(16),fill=MUT)
    allsteps=['Intake','Serviceability','Groups','Configure','Proposals','Negotiate','Approvals','Order']
    x=50
    for s in allsteps:
        on=s in shown; w=212
        d.rounded_rectangle([x,y+86,x+w-10,y+150],12,fill=(NEW if on else 'white'),outline=(NEWB if on else GREYB),width=3)
        f=font(18,True); d.text((x+(w-10)/2-d.textlength(s,font=f)/2,y+106),s,font=f,fill=(INK if on else (170,180,195)))
        if not on and s in sk:
            for k,l in enumerate(wrap(d,'skipped: '+sk[s],font(13),w-20)): d.text((x+6,y+156+k*16),l,font=font(13),fill=MUT)
        x+=w+1
d.rounded_rectangle([30,990,1870,1040],12,fill=VIOL,outline=VIO,width=2)
d.text((48,1004),'The type comes from the deal; the seller can change it. When the deal grows past its type, the path offers the bigger workflow (never switches on its own). Setting "Adaptive Deal Path" turns it off.',font=font(16),fill=INK)
im.save('img2/deal_path.png')

# 6 ---------- data model
W,H=1900,1100; im=Image.new('RGB',(W,H),'white'); d=ImageDraw.Draw(im)
head(d,W,'Data model: Meta Harness records, plan staging and the ESM objects they point to')
BH=150
B={'task':(60,150,'EsmNx_Task__c','Kind (Ask, Change, DocumentPlan, Fleet, Decision, Version) · status · progress · process (steps, cursor) · revision (exact version)',NEW,NEWB),
   'turn':(60,370,'EsmNx_Turn__c','Stage (understand, delegate, approve) · capability · result · reason code',NEW,NEWB),
   'del':(60,590,'EsmNx_Delegation__c','Deal Agent · scope (goal, allowed) · expected result · status',NEW,NEWB),
   'intent':(700,150,'EsmNx_Write_Intent__c','Operation key (idempotency) · capability · payload hash · harness run · prepared by (agent / seller) · status',NEW,NEWB),
   'out':(700,370,'EsmNx_Write_Outcome__c','Intent key · status (applied, mismatch, undone) · evidence',NEW,NEWB),
   'card':(700,590,'EsmNx_Interaction_Card__c','Type (question, plan approval, discount approval, counter-proposal) · decision · exact version · channel',NEW,NEWB),
   'row':(1340,150,'EsmNx_Plan_Row__c','Site, street, town, postcode, group · requested service · one or more root offers · match status · confidence · issue · suggested fix · fix confidence · decision',NEW,NEWB),
   'run':(1340,390,'ESM_Harness_Run__c (ESM Harness Engine)','Capability · status (Preparing, Previewed, Applying, Verified, Undone…) · preview · undo data',OLD,OLDB),
   'quote':(1340,610,'Quote + vlocity_cmt members, groups, lines, discounts (ESM)','Members (location / subscriber), groups, root and child lines, discounts: what ESM prices and writes',ESM,ESMB)}
for k,(x,y,t,b,c,bc) in B.items(): box(d,x,y,520,BH+(20 if k in ('row','quote') else 0),t,b,c,bc,font(19,True),font(15))
def poly(pts,label=None,lp=None):
    for a,b2 in zip(pts,pts[1:-1]): d.line([a,b2],fill=MUT,width=3)
    arrow(d,*pts[-2],*pts[-1],MUT,3)
    if label:
        f=font(15); x,y=lp; tw=d.textlength(label,font=f); d.rectangle([x-4,y-2,x+tw+4,y+18],fill='white'); d.text((x,y),label,font=f,fill=INK)
poly([(320,300),(320,368)],'1 : n',(330,325)); poly([(320,520),(320,588)],'1 : n',(330,545))
poly([(580,225),(698,225)],'1 : n',(610,200)); poly([(960,300),(960,368)],'1 : 1',(970,325))
poly([(580,270),(640,270),(640,665),(698,665)],'1 : n',(645,450))
poly([(320,150),(320,120),(1600,120),(1600,148)],'1 : n (document plans)',(900,100))
poly([(1220,250),(1290,250),(1290,465),(1338,465)],'run',(1296,340))
poly([(1600,540),(1600,608)],'writes through ESM',(1610,565))
box(d,60,830,1160,150,'Settings and registry','EsmNx_Setting__mdt: margin threshold, seller authority, page size, max document rows, Slack channel, tiles, Adaptive Deal Path, Small Business Max Sites · ESM_Harness_Capability__mdt: versioned capability contracts (kind, inputs, steps, surfaces, side effects)',NEW,NEWB,font(19,True),font(15))
legend(d,W,H); im.save('img2/data_model.png')
print('ok')
