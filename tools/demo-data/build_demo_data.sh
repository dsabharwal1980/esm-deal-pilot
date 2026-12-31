#!/bin/bash
# Builds every ESM Reimagined demo file into ./demo-data
set -e
cd "$(dirname "$0")"; rm -rf demo-data; mkdir demo-data; cd demo-data
python3 - <<'PY0'
import openpyxl, random
random.seed(7)
towns=[('Leeds','LS1'),('York','YO1'),('Sheffield','S1'),('Bradford','BD1'),('Hull','HU1'),('Harrogate','HG1'),('Wakefield','WF1'),('Huddersfield','HD1'),('Doncaster','DN1'),('Halifax','HX1'),('Newcastle upon Tyne','NE1'),('Durham','DH1'),('Sunderland','SR1'),('Middlesbrough','TS1'),('Manchester','M1'),('Liverpool','L1'),('Preston','PR1'),('Chester','CH1'),('Lancaster','LA1'),('Carlisle','CA1'),('Nottingham','NG1'),('Derby','DE1'),('Leicester','LE1'),('Lincoln','LN1')]
streets=['High Street','Market Street','Station Road','King Street','Church Street','Bridge Street','Queen Street','Park Row','Victoria Road','Albion Street']
rows=[]
offices=[('Leeds Head Office','Leeds','LS1'),('York Regional Office','York','YO1'),('Manchester Regional Office','Manchester','M1'),('Newcastle Regional Office','Newcastle upon Tyne','NE1'),('Nottingham Regional Office','Nottingham','NG1'),('Sheffield Regional Office','Sheffield','S1')]
for n,t,pc in offices: rows.append((n,f'{random.randint(1,90)} {random.choice(streets)}',t,f'{pc} {random.randint(1,9)}{random.choice("ABDEFGHJ")}{random.choice("LNPQRSTUW")}','Regional office','BT Net Managed'))
for i,(t,pc) in enumerate(towns*2):
    if len(rows)>=46: break
    rows.append((f'Northgate {t} {"" if i<len(towns) else "Retail Park "}Store'.replace('  ',' '),f'{random.randint(1,200)} {random.choice(streets)}',t,f'{pc} {random.randint(1,9)}{random.choice("ABDEFGHJ")}{random.choice("LNPQRSTUW")}','Store','BT Net Managed'))
for t,pc in [('Wakefield','WF2'),('Doncaster','DN2'),('Warrington','WA1'),('Castleford','WF10')]:
    rows.append((f'{t} Distribution Centre',f'Unit {random.randint(1,30)} {random.choice(["Calder Park","Ironbridge Way","Omega Boulevard","Glasshoughton Way"])}',t,f'{pc} {random.randint(1,9)}{random.choice("ABDEFGHJ")}{random.choice("LNPQRSTUW")}','Warehouse','BT Net 1G'))
wb=openpyxl.Workbook(); ws=wb.active; ws.title='Sites'
ws.append(['Site','Address','Town','Postcode','Set-up','What they need'])
for r in rows: ws.append(r)
wb.save('Northgate_Retail_Group_sites.xlsx'); print(len(rows)); print(rows[:2], rows[-1])
PY0
python3 - <<'PY1'
import openpyxl
wb=openpyxl.Workbook(); ws=wb.active; ws.title='New sites'
ws.append(['Site','Address','Town','Postcode','Set-up','What they need'])
for r in [('Northgate Harrogate Victoria Store','14 Station Parade','Harrogate','HG1 1UF','Store','BT Net Managed'),('Northgate York Monks Cross Store','22 Monks Cross Drive','York','YO1 7HH','Store','BT Net Managed'),('Northgate Hull Princes Quay Store','5 Princes Dock Street','Hull','HU1 2PQ','Store','BT Net Managed')]: ws.append(r)
wb.save('Northgate_new_stores_Feb.xlsx'); print('ok')
PY1
python3 - <<'PY2'
import pandas as pd, shutil
cols=['Site','Address','Town','Postcode','Set-up','What they need']
shutil.copy('./Northgate_Retail_Group_sites.xlsx','UC2-A_Northgate_Retail_Group_50_sites.xlsx')
shutil.copy('./Northgate_new_stores_Feb.xlsx','UC2-B_Northgate_3_new_stores.xlsx')
dental=[
 ['Aire Valley Dental Head Office','2 Park Square East','Leeds','LS1 2NE','Head office','BT Net Managed'],
 ['Headingley Dental Practice','61 North Lane','Leeds','LS6 3HU','Practice','BT Net Managed'],
 ['Chapel Allerton Dental Practice','14 Harrogate Road','Leeds','LS7 4LA','Practice','BT Net Managed'],
 ['Shipley Dental Practice','8 Kirkgate','Shipley','BD18 3QN','Practice','BT Net Managed'],
 ['Keighley Dental Practice','27 Cavendish Street','Keighley','BD21 3RB','Practice','BT Net Managed'],
 ['Ilkley Dental Practice','5 The Grove','Ilkley','LS29 9EE','Practice','BT Net Managed'],
 ['Harrogate Dental Practice','33 Station Parade','Harrogate','HG1 1TT','Practice','BT Net Managed'],
 ['Aire Valley Dental Laboratory','Unit 4, Cross Green Industrial Estate','Leeds','LS9 0SG','Laboratory','BT Net 1G'],
]
pd.DataFrame(dental,columns=cols).to_excel('UC2-C_Aire_Valley_Dental_8_sites.xlsx',sheet_name='Sites',index=False)
leisure=[
 ['Pennine Leisure Sheffield Central','3 Wharf Street','Sheffield','S2 5SY','Club','BT Net Managed'],
 ['Pennine Leisure Hillsborough','120 Middlewood Road','Sheffield','S6 4HA','Club','BT Net Managed'],
 ['Pennine Leisure Ecclesall','410 Ecclesall Road','Leeds','S11 8PX','Club','BT Net Managed'],
 ['Pennine Leisure Rotherham','22 Effingham Street','Rotherham','S65 1AJ','Club','BT Net Managed'],
 ['Pennine Leisure Barnsley','15 Peel Street','Barnsley','','Club','BT Net Managed'],
 ['Pennine Leisure Doncaster','48 Hall Gate','Doncaster','DN1 3PB','Club','BT Net Managed'],
 ['Pennine Leisure Doncaster','48 Hall Gate','Doncaster','DN1 3PB','Club','BT Net Managed'],
 ['Pennine Leisure Huddersfield','6 Queensgate','Huddersfield','HD1 2SP','Club','BT Net Managed'],
 ['Pennine Leisure Halifax','30 Commercial Street','Halifax','HX1 1TA','Club','BT Net Managed'],
 ['Pennine Leisure Wakefield','11 Westgate','Wakefield','WF1 1JY','Club','BT Net Managed'],
 ['Pennine Leisure Head Office','3 Wharf Street, 2nd floor','Sheffield','S2 5SY','Head office','BT Net 1G'],
 ['Pennine Leisure Distribution','Unit 9, Parkway Industrial Estate','Sheffield','S9 3FT','Warehouse','BT Net 1G'],
]
pd.DataFrame(leisure,columns=cols).to_excel('UC2-D_Pennine_Leisure_12_sites_with_errors.xlsx',sheet_name='Sites',index=False)
for f in ['UC2-A_Northgate_Retail_Group_50_sites','UC2-B_Northgate_3_new_stores','UC2-C_Aire_Valley_Dental_8_sites','UC2-D_Pennine_Leisure_12_sites_with_errors']:
    pd.read_excel(f+'.xlsx').to_csv(f+'.csv',index=False)
print('ok')
PY2
python3 - <<'PY3'
import pandas as pd
cust=[
 ['UC1-A','New provide, Full Fibre (gold address)','Kirkgate Bakery Ltd','Jo Kirk (Director)','jo.kirk@kirkgatebakery.example','07700 900123','1979-04-02','Kirkgate Bakery – Briggate shop','Briggate shop, 12 Briggate, Leeds LS1 6HB','Full Fibre at a gold address, up to 1.6 Gbps'],
 ['UC1-B','New provide, Full Fibre up to 500, exclusive meal deal','Headingley Physio Ltd','Tom Hartley (Director)','tom@headingleyphysio.example','07700 900611','1982-11-21','Headingley Physio – Harrogate clinic','Harrogate clinic, 18 Otley Road, Harrogate HG1 2RD','Full Fibre at a gold address, up to 500 Mbps'],
 ['UC1-C','Not a gold address: Full Fibre blocked','Shambles Bookshop Ltd','Ella Ward (Owner)','ella@shamblesbooks.example','07700 900622','1988-02-17','Shambles Bookshop – York shop','York shop, 11 The Shambles, York YO1 7LZ','Full Fibre in the area, but not a gold address (a working SoGEA line)'],
 ['UC1-D','Standard Fibre only (SoGEA)','Ancoats Coffee Co Ltd','Marcus Reid (Director)','marcus@ancoatscoffee.example','07700 900633','1990-07-08','Ancoats Coffee – Blossom Street','Blossom Street cafe, 40 Blossom Street, Manchester M4 6BF','Standard Fibre only (SoGEA), up to 76 Mbps'],
 ['UC1-E','Working line takeover + winback from Vodafone','Little Germany Print Ltd','Aisha Khan (Director)','aisha@littlegermanyprint.example','07700 900644','1985-05-30','Little Germany Print – Peckover Street','Print studio, 9 Peckover Street, Bradford BD1 5BD','Full Fibre at a gold address, with a working FTTP line (takeover)'],
 ['UC1-F','Existing customer (2 installed services)','Briggate Florist Ltd','Priya Shah (Owner)','priya@briggateflorist.example','07700 900321','1984-06-03','Briggate Florist – Headrow shop','Headrow shop, 30 The Headrow, Leeds LS1 8EQ','Full Fibre at a gold address, up to 1.6 Gbps'],
]
c=pd.DataFrame(cust,columns=['Scenario','What it shows','Customer (type in New deal)','Contact (signer, director)','Email','Mobile','Date of birth (on the contact)','Opportunity name (type)','Site to type in the Next box','Line check result (simulated)'])
steps=[
 ['UC1-A',1,'Dashboard','Click New deal › Single site; type the customer; Work it out › Start the quote › New opportunity (type the name) › Create quote','Kirkgate Bakery'],
 ['UC1-A',2,'Site step','Type in the Next box, then Ask Coworker › Apply','Add the site: Briggate shop, 12 Briggate, Leeds LS1 6HB'],
 ['UC1-A',3,'Basket step','Type in the Next box, then Ask Coworker › Apply','Full Fibre 500 Essential with static IP, Digital Voice Standard for 3 users, combinable meal deal, activation 20 January 2027'],
 ['UC1-A',4,'Coworker box','Seller override (needs Sales Manager); Apply','Make the meal deal 25% because a competitor offers that'],
 ['UC1-A',5,'Approval step','Next box suggests the request: Ask Coworker › Apply','(nothing to type)'],
 ['UC1-A',6,'Coworker box','The approver decides; Apply','Approve the quote: it matches the competitor offer'],
 ['UC1-A',7,'Contract step','Next box suggests Send the contract (Jo Kirk, SMS): Ask Coworker › Apply','(nothing to type)'],
 ['UC1-A',8,'Contract step','Next box suggests Record the customer signature: Ask Coworker › Apply','(nothing to type)'],
 ['UC1-A',9,'Details and checkout','Next box suggests Complete the checkout: Ask Coworker › Apply (director, date of birth, slot, Direct Debit, AiR filled in)','(nothing to type)'],
 ['UC1-A',10,'Coworker box','Show the details in place','Show the contract details'],
 ['UC1-B',1,'Dashboard','As UC1-A step 1','Headingley Physio'],
 ['UC1-B',2,'Site step','Next box','Add the site: Harrogate clinic, 18 Otley Road, Harrogate HG1 2RD'],
 ['UC1-B',3,'Basket step','Next box (the exclusive meal deal replaces the launch offer)','Full Fibre 500 Essential, Digital Voice Essential for 2 users, exclusive meal deal, activation 3 February 2027'],
 ['UC1-B',4,'Contract › Checkout','Follow the Next box: send (email), signature, checkout','(nothing to type)'],
 ['UC1-C',1,'Dashboard','As UC1-A step 1','Shambles Bookshop'],
 ['UC1-C',2,'Site step','Next box','Add the site: York shop, 11 The Shambles, York YO1 7LZ'],
 ['UC1-C',3,'Basket step','Ask for Full Fibre first: ESM shows it cannot go on a non-gold address','Full Fibre 300 Essential, Digital Voice Essential for 1 user'],
 ['UC1-C',4,'Basket step','Then the offer the line can take','Standard Fibre 76 Essential, Digital Voice Essential for 1 user, combinable meal deal'],
 ['UC1-D',1,'Dashboard','As UC1-A step 1','Ancoats Coffee'],
 ['UC1-D',2,'Site step','Next box','Add the site: Blossom Street cafe, 40 Blossom Street, Manchester M4 6BF'],
 ['UC1-D',3,'Basket step','Only Standard Fibre is offered','Standard Fibre 76 Enhanced with Complete WiFi, Digital Voice Standard for 4 users, exclusive meal deal'],
 ['UC1-E',1,'Dashboard','As UC1-A step 1','Little Germany Print'],
 ['UC1-E',2,'Site step','Next box','Add the site: Print studio, 9 Peckover Street, Bradford BD1 5BD'],
 ['UC1-E',3,'Working line step','Click the Working line step; Next box suggests Take over the working line: Ask Coworker › Apply','(nothing to type)'],
 ['UC1-E',4,'Coworker box','Winback: only the seller knows it; Apply','Winback from Vodafone: contract ends 30 March 2027, they pay 40 a month'],
 ['UC1-E',5,'Basket step','Next box','Full Fibre 900 Essential, Digital Voice Standard for 2 users, combinable meal deal'],
 ['UC1-E',6,'Contract › Checkout','Follow the Next box (no Openreach slot for a taken-over line)','(nothing to type)'],
 ['UC1-F',1,'Dashboard','As UC1-A step 1 (Start a deal says Existing customer)','Briggate Florist'],
 ['UC1-F',2,'Existing services step','Click it; Next box suggests Installed products at the customer: Ask Coworker','(nothing to type)'],
 ['UC1-F',3,'Site step','Next box','Add the site: Headrow shop, 30 The Headrow, Leeds LS1 8EQ'],
 ['UC1-F',4,'Basket step','Billing comes from the existing account','Full Fibre 300 Essential, Digital Voice Essential for 1 user, combinable meal deal'],
]
s=pd.DataFrame(steps,columns=['Scenario','Step','Where','What to do','What to type (copy and paste)'])
pc=pd.DataFrame([['LS','Full Fibre at a gold address, up to 1.6 Gbps'],['BD','Full Fibre, gold, with a working FTTP line (takeover)'],['YO','Full Fibre in the area, not a gold address (working SoGEA line)'],['M','Standard Fibre (SoGEA) only, up to 76 Mbps'],['Any other','Full Fibre at a gold address, up to 500 Mbps']],columns=['Postcode starts with','Simulated line check'])
with pd.ExcelWriter('UC1_Desk_Sale_Demo_Customers_and_Script.xlsx') as w:
    c.to_excel(w,sheet_name='Customers',index=False); s.to_excel(w,sheet_name='Steps and what to type',index=False); pc.to_excel(w,sheet_name='Line check by postcode',index=False)
c.to_csv('UC1_Desk_Sale_Demo_Customers.csv',index=False); s.to_csv('UC1_Desk_Sale_Steps_and_Sentences.csv',index=False)
print('ok')
PY3
python3 - <<'PY4'
import pandas as pd
# UC1 Kirkgate: one site, no site column
k=[{'Site contact':'Jo Kirk','Contact phone':'07700 900123','Hazards':'Two steps at the front door; flour store at the back','Floor':'Ground floor, back office','Access hours':'Mon-Sat 06:00-15:00','Landlord consent':'Needed - landlord Briggate Estates','Parking':'Loading bay on Briggate, 30 minutes','Power near the hub':'Yes, socket by the counter'}]
pd.DataFrame(k).to_excel('ENRICH-UC1_Kirkgate_site_survey.xlsx',index=False)
p=[{'Number to keep':'0113 496 0777','Current provider':'Vodafone','Directory':'Listed'}]
pd.DataFrame(p).to_excel('ENRICH-UC1_Kirkgate_number_porting.xlsx',index=False)
print('ok')
PY4
python3 - <<'PY5'
import pandas as pd, itertools
FIRST=['Jo','Ben','Ann','Sam','Priya','Tom','Grace','Omar','Ella','Liam','Mia','Noah','Ava','Ravi','Zoe','Kai','Isla','Leo','Amara','Finn','Ruby','Jack','Lily','Hugo','Nina','Owen','Esme','Theo','Maya','Alfie']
LAST=['Walker','Wright','Moore','Lewis','Clarke','Turner','Hughes','Patel','Green','Hall','Wood','Ahmed','Hill','Shaw','Khan','Cooper','Ward','Bell','Murphy','Price','Bennett','Reid','Fox','Grant','Owen','Kerr','Pope','Webb','Lane','Cross']
STD={
 'Store':dict(access='Mon-Sat 06:00-22:00, Sun 09:00-17:00',parking='Customer car park, bays at the rear',power='Yes, double socket in the stock room',hazards='Deliveries 05:00-07:00: use the side door; sign in at customer services',nte='Stock room, comms cabinet',handoff='1000BASE-T (RJ45)',vlan='110',router='Stock room, comms cabinet',inst='Stock room'),
 'Regional office':dict(access='Mon-Fri 07:00-19:00',parking='Staff car park',power='Yes, UPS-backed sockets in the comms room',hazards='Sign in at reception; escort required in the comms room',nte='Comms room, rack A',handoff='1000BASE-LX (SFP)',vlan='200',router='Comms room, rack A',inst='Comms room, ground floor'),
 'Warehouse':dict(access='24/7, gatehouse on site',parking='Visitor bays by the gatehouse',power='Yes, in the transport office',hazards='Forklift traffic: hi-vis and safety boots required; report to the gatehouse',nte='Transport office, wall cabinet',handoff='1000BASE-T (RJ45)',vlan='300',router='Transport office, wall cabinet',inst='Transport office'),
 'Head office':dict(access='Mon-Fri 08:00-18:00',parking='Visitor parking at the front',power='Yes, UPS-backed sockets in the server room',hazards='Sign in at reception; server room access with facilities only',nte='Server room, rack 1',handoff='1000BASE-LX (SFP)',vlan='200',router='Server room, rack 1',inst='Server room'),
 'Practice':dict(access='Mon-Fri 08:00-18:00, Sat 09:00-13:00 (avoid clinic hours where possible)',parking='Patient car park, two bays reserved for contractors',power='Yes, socket behind reception',hazards='Clinical areas: do not enter surgeries; X-ray room warning lights',nte='Back office behind reception',handoff='1000BASE-T (RJ45)',vlan='120',router='Back office behind reception',inst='Back office'),
 'Laboratory':dict(access='Mon-Fri 07:00-17:00',parking='Loading bay, 30 minutes',power='Yes, in the plant room',hazards='Chemical store on site: follow the lab induction; no food or drink',nte='Plant room, wall cabinet',handoff='1000BASE-T (RJ45)',vlan='130',router='Plant room, wall cabinet',inst='Plant room'),
 'Club':dict(access='Mon-Sun 06:00-22:00; quieter 10:00-16:00',parking='Member car park; contractors use the rear bays',power='Yes, socket in the reception office',hazards='Pool plant room chemicals; wet floors near the changing rooms',nte='Reception office, comms cabinet',handoff='1000BASE-T (RJ45)',vlan='140',router='Reception office, comms cabinet',inst='Reception office'),
}
ALERT={'Northgate':'it-alerts@northgate-retail.example','Aire':'it@airevalleydental.example','Pennine':'it-alerts@pennineleisure.example'}
SETS=[('UC2-A','Northgate_Retail_Group_50_sites','Northgate',20),('UC2-B','Northgate_3_new_stores','Northgate',21),('UC2-C','Aire_Valley_Dental_8_sites','Aire',30),('UC2-D','Pennine_Leisure_12_sites_with_errors','Pennine',40)]
names=itertools.cycle([(f,l) for l in LAST for f in FIRST][::7])
phone=itertools.count(100)
out=[]
for code,stem,cust,net in SETS:
    src=pd.read_csv(f'{code}_{stem}.csv')
    short=stem.split('_')[0]+('_'+stem.split('_')[1] if cust!='Northgate' else '')
    tag=f'ENRICH-{code}_{ {"Northgate":"Northgate","Aire":"Aire_Valley_Dental","Pennine":"Pennine_Leisure"}[cust] }'.replace(' ','')
    # 1 site contacts (every site; postcode may be missing in UC2-D, matched by site name)
    rows=[]
    for _,r in src.iterrows():
        f,l=next(names); g=r['Set-up']
        rows.append({'Site':r['Site'],'Postcode':'' if pd.isna(r['Postcode']) else r['Postcode'],'Site contact':f'{f} {l}','Contact phone':f'07700 900{next(phone):03d}','Installation location':STD[g]['inst']})
    contacts=pd.DataFrame(rows)
    # 2 group standards
    grp=pd.DataFrame([{'Site group':g,'Access hours':STD[g]['access'],'Parking':STD[g]['parking'],'Power near the hub':STD[g]['power'],'Hazards and access':STD[g]['hazards'],
        'NTE location':STD[g]['nte'],'Customer handoff':STD[g]['handoff'],'VLAN ID':STD[g]['vlan'],'Router location':STD[g]['router'],'Monitoring alert contact':ALERT[cust]} for g in src['Set-up'].unique()])
    # 3 network details: each site's own LAN range; a few overrides
    nrows=[]
    for i,(_,r) in enumerate(src.iterrows()):
        nrows.append({'Site':r['Site'],'Postcode':'' if pd.isna(r['Postcode']) else r['Postcode'],'Customer LAN range':f'10.{net}.{i+1}.0/24','NTE location':'','VLAN ID':'','Installation location':'','Access point location (floor, area)':''})
    nd=pd.DataFrame(nrows)
    first=src.iloc[0]['Site']
    nd.loc[nd['Site']==first,['NTE location','VLAN ID','Installation location','Access point location (floor, area)']]=[ 'Comms room, 2nd floor, rack C' if cust=='Northgate' else STD[src.iloc[0]['Set-up']]['nte']+' (rear wall)', str(int(STD[src.iloc[0]['Set-up']]['vlan'])+10), 'Comms room, 2nd floor' if cust=='Northgate' else '', '2nd floor, open-plan office' if cust=='Northgate' else 'Ground floor, reception']
    if len(src)>1:
        second=src.iloc[1]['Site']; nd.loc[nd['Site']==second,'Access point location (floor, area)']='Ground floor, reception'
    for kind,df,sheet in [('site_contacts',contacts,'Site contacts'),('group_standards',grp,'Site group standards'),('network_details',nd,'Network details')]:
        fn=f'{tag}_{kind}'
        with pd.ExcelWriter(fn+'.xlsx') as w: df.to_excel(w,index=False,sheet_name=sheet)
        df.to_csv(fn+'.csv',index=False); out.append((fn,len(df)))
for o in out: print(o)
PY5
python3 - <<'PY6'
import pandas as pd, glob
FIRST=['Jo','Ben','Ann','Sam','Priya','Tom','Grace','Omar','Ella','Liam','Mia','Noah','Ava','Ravi','Zoe','Kai','Isla','Leo','Amara','Finn','Ruby','Jack','Lily','Hugo','Nina','Owen','Esme','Theo','Maya','Alfie']
LAST=['Walker','Wright','Moore','Lewis','Clarke','Turner','Hughes','Patel','Green','Hall','Wood','Ahmed','Hill','Shaw','Khan','Cooper','Ward','Bell','Murphy','Price','Bennett','Reid','Fox','Grant','Owen','Kerr','Pope','Webb','Lane','Cross']
k=0
for f in sorted(glob.glob('ENRICH-UC2-*_*.xlsx')):
    df=pd.read_excel(f,dtype=str).fillna('')
    if f.endswith('site_contacts.xlsx'):
        for i in df.index: df.at[i,'Site contact']=f'{FIRST[k%30]} {LAST[(k*7+3)%30]}'; k+=1
    for c in df.columns:
        df[c]=df[c].str.replace(r'^(\d+)\.0$',r'\1',regex=True)
    sheet=pd.ExcelFile(f).sheet_names[0]
    with pd.ExcelWriter(f) as w: df.to_excel(w,index=False,sheet_name=sheet)
    df.to_csv(f.replace('.xlsx','.csv'),index=False)
print(pd.read_csv('ENRICH-UC2-A_Northgate_site_contacts.csv',dtype=str).head(4).to_string()); print(pd.read_csv('ENRICH-UC2-A_Northgate_network_details.csv',dtype=str).fillna('').head(2).to_string())
PY6
python3 - <<'PY7'
import pandas as pd, glob
FIRST=['Jo','Ben','Ann','Sam','Priya','Tom','Grace','Omar','Ella','Liam','Mia','Noah','Ava','Ravi','Zoe','Kai','Isla','Leo','Amara','Finn','Ruby','Jack','Lily','Hugo','Nina','Owen','Esme','Theo','Maya','Alfie']
LAST=['Walker','Wright','Moore','Lewis','Clarke','Turner','Hughes','Patel','Green','Hall','Wood','Ahmed','Hill','Shaw','Khan','Cooper','Ward','Bell','Murphy','Price','Bennett','Reid','Fox','Grant','Doyle','Kerr','Pope','Webb','Lane','Cross']
used=set(); k=0
for f in sorted(glob.glob('ENRICH-UC2-*_site_contacts.xlsx')):
    df=pd.read_excel(f,dtype=str).fillna('')
    for i in df.index:
        while True:
            n=f'{FIRST[k%30]} {LAST[(k*7+k//30)%30]}'; k+=1
            if n not in used: used.add(n); break
        df.at[i,'Site contact']=n
    with pd.ExcelWriter(f) as w: df.to_excel(w,index=False,sheet_name='Site contacts')
    df.to_csv(f.replace('.xlsx','.csv'),index=False)
    print(f, df['Site contact'].nunique(), len(df))
PY7
python3 - <<'PYG'
# Part 2 support: the groups the demo creates on the quote (Flagships, Retail Parks) have their own standards in the customer's document
import pandas as pd
f='ENRICH-UC2-A_Northgate_group_standards.xlsx'
df=pd.read_excel(f,dtype=str).fillna('')
alert=df['Monitoring alert contact'].iloc[0]
extra=[
 {'Site group':'Flagships','Access hours':'Mon-Sat 07:00-22:00, Sun 10:00-16:00','Parking':'Service yard at the rear: book with the store manager','Power near the hub':'Yes, UPS-backed sockets in the comms room','Hazards and access':'High footfall: work before opening; sign in at customer services','NTE location':'Comms room, first floor','Customer handoff':'1000BASE-LX (SFP)','VLAN ID':'150','Router location':'Comms room, first floor, rack 1','Monitoring alert contact':alert},
 {'Site group':'Retail Parks','Access hours':'Mon-Sat 08:00-20:00, Sun 10:00-16:00','Parking':'Retail park car park: contractor bays by the service road','Power near the hub':'Yes, double socket in the stock room','Hazards and access':'Deliveries 06:00-08:00 via the service road; sign in at customer services','NTE location':'Stock room, comms cabinet','Customer handoff':'1000BASE-T (RJ45)','VLAN ID':'115','Router location':'Stock room, comms cabinet','Monitoring alert contact':alert},
]
df=pd.concat([df,pd.DataFrame(extra)],ignore_index=True)[df.columns]
with pd.ExcelWriter(f) as w: df.to_excel(w,index=False,sheet_name='Site group standards')
df.to_csv(f.replace('.xlsx','.csv'),index=False)
print(df[['Site group','VLAN ID']].to_string())
PYG
rm -f Northgate_Retail_Group_sites.xlsx Northgate_new_stores_Feb.xlsx
cp ../00_README_Demo_Files.md .
cp /workspace/Atlas/guide/ESM_Reimagined_Demo_Run_Sheet.md . 2>/dev/null || true
ls
