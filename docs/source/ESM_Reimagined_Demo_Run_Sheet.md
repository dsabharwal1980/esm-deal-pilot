---
title: "ESM Reimagined: Demo Run Sheet"
subtitle: "Sample customers, files and the exact clicks and sentences to run use case 1 and use case 2 · December 2026"
---

# Before you start

**One click or review.** The Next box has one button, **Ask Coworker**. When its suggestion is sent unchanged and the step has nothing to choose and no price in it (add the site, request approval, send the contract, record the signature, complete the checkout, plan installation), Coworker does it in that click, with **Undo** on the result. The basket, prices, documents and anything you reword wait for you to review and **Apply**.

| Item | What to know |
|---|---|
| Where | The **ESM Deal Pilot** app on esm264 (App Launcher › ESM Deal Pilot) |
| Sample files | In the *demo-data* folder (and the zip *ESM_Reimagined_Demo_Data.zip*): the use case 1 workbook and its two order enrichment documents; for use case 2 four site lists (A to D) and three order enrichment documents for each. Every spreadsheet also comes as a CSV. *00_README_Demo_Files.md* says which file goes with which step. |
| Customers | All demo customers are already in Salesforce with a director or owner contact (email, mobile, date of birth) and a billing address, so nothing about them needs typing |
| Simulated | The BT services (line check, distance, booking, e-signature, credit, switching, customer messages) are simulated and marked *simulated* on screen. The line check result depends on the postcode (table below). |
| The pattern | Every change is **prepared** by Coworker, **applied** by you (Apply), **verified** by ESM and recorded; **Undo** reverses it. Click first, type only what is new: when the Next box already shows a suggestion, just click **Ask Coworker**. |
| Demo accounts | All demo customers are set up as active ESM accounts, so a quote can be created for each |
| Starting point (31 December) | The demo quotes from earlier runs were removed: every demo customer starts with no ESM Reimagined quote. *Northgate – store upgrades* is empty, ready for the store upgrades demo; Northgate keeps its 26 installed services and Briggate Florist its 2 |
| Running a scenario again | Start a **new deal** with a **new opportunity name** each time (for example add "(2)"). Earlier demo quotes can stay; they do not get in the way. |

| Postcode starts with | Simulated line check |
|---|---|
| LS (Leeds) | Full Fibre at a gold address, up to 1.6 Gbps |
| BD (Bradford) | Full Fibre at a gold address **with a working FTTP line** (takeover) |
| YO (York) | Full Fibre in the area, **not a gold address** (Full Fibre blocked; a working SoGEA line) |
| M (Manchester) | **Standard Fibre (SoGEA) only**, up to 76 Mbps |
| Any other | Full Fibre at a gold address, up to 500 Mbps |

# Sample files

| File | Use it for |
|---|---|
| UC1_Desk_Sale_Demo_Customers_and_Script.xlsx | Use case 1: six customers (sheet *Customers*), every step and sentence (sheet *Steps and what to type*), the line check by postcode |
| UC1_Desk_Sale_Demo_Customers.csv, UC1_Desk_Sale_Steps_and_Sentences.csv | The same, as CSV |
| ENRICH-UC1_Kirkgate_site_survey.xlsx, ENRICH-UC1_Kirkgate_number_porting.xlsx | UC1-A step 11, order enrichment: the shop's contact, access and AiR; the number to keep and current provider (no site column: a desk sale has one site) |
| UC2-A_Northgate_Retail_Group_50_sites.xlsx | Use case 2 main demo: 50 sites in 3 set-ups (40 stores, 6 regional offices, 4 warehouses); all 50 rows are ready |
| UC2-B_Northgate_3_new_stores.xlsx | UC2-A step 13, "forwards and backwards": three more stores weeks later; only these are added |
| UC2-C_Aire_Valley_Dental_8_sites.xlsx | A short multi-site demo (the first phase, 3-10 sites): head office, 6 practices, a laboratory |
| UC2-D_Pennine_Leisure_12_sites_with_errors.xlsx | Correcting a customer's list: a town that does not match its postcode (Ecclesall, *Leeds* with S11), a missing postcode (Barnsley), a duplicate row (Doncaster) |
| ENRICH-UC2-A_Northgate_site_contacts / _group_standards / _network_details | Order enrichment for the 50-site quote: contact per site; standards per site group (access, parking, power, hazards, NTE, handoff, VLAN, router, alert contact); LAN range per site and Leeds Head Office's own overrides |
| ENRICH-UC2-B_…, ENRICH-UC2-C_…, ENRICH-UC2-D_… | The same three documents for the 3 new stores, Aire Valley Dental and Pennine Leisure |

# Use case 1: desk sale (broadband and Digital Voice)

## UC1-A · The main demo: Kirkgate Bakery, new provide (about 10 minutes)

Jo Kirk, director of Kirkgate Bakery Ltd, calls: her second shop on Briggate in Leeds needs broadband and a phone line.

| # | Where | Do | Type (copy and paste) |
|---|---|---|---|
| 1 | Today | **New deal** › **Single site** › type the customer › **Work it out** › **Start the quote** › **New opportunity** › name › **Create quote** | *Kirkgate Bakery* · opportunity *Kirkgate Bakery – Briggate shop* |
| 2 | Site step (Next box) | Type, **Ask Coworker** (added in one click; Undo on the result) | Add the site: Briggate shop, 12 Briggate, Leeds LS1 6HB |
| 3 | Basket step (Next box) | Type, **Ask Coworker**; the basket appears right under the Next box: review *Why this basket*, **Apply** (then **Review** and **Undo** stay in the same place) | Full Fibre 500 Essential with static IP, Digital Voice Standard for 3 users, combinable meal deal, activation 20 January 2027 |
| 4 | Coworker box | A better price; it needs the Sales Manager. **Apply** | Make the meal deal 25% because a competitor offers that |
| 5 | Approval step | The Next box suggests the request: **Ask Coworker** (one click; Undo on the result) | nothing |
| 6 | Coworker box | The approver decides (here the same person). **Apply** | Approve the quote: it matches the competitor offer |
| 7 | Contract step | The Next box suggests *Send the contract: Jo Kirk · sms*: **Ask Coworker** (sent in one click, no Apply; Undo withdraws it) | nothing |
| 8 | Contract step | *Record the customer signature*: **Ask Coworker** (one click) | nothing |
| 9 | Details and checkout | *Complete the checkout*: **Ask Coworker** (one click; director, date of birth, first slot, Direct Debit, AiR all filled in; Undo on the result) | nothing |
| 10 | Coworker box | The details, in place; also click **Details** › Contract, Checkout, Order and enrichment | Show the contract details |
| 11 | Details › *Order and enrichment* | **Read a customer document** › *ENRICH-UC1_Kirkgate_site_survey.xlsx*; **Add another document** › *ENRICH-UC1_Kirkgate_number_porting.xlsx*. Review (7 changes on Briggate shop); change a value or tick **Leave out** › **Prepare again with my changes**; **Apply** (then **Undo** to show it, and **Apply** again). **Order details** below shows each value and where it is kept (Premises, contact, the porting attributes on the Digital Voice line) | nothing |
| 12 | Order step (Next box) | *Create the final orders*: **Ask Coworker** › **Apply**. Order details now also shows the orders and the porting attributes on the order line | nothing |
| 13 | Under the deal path | **Activity**: every change on the quote, by you and by the agents | nothing |

**Checkout:** no document to upload; step 9 is prepared from the quote and the contact record. Customer documents with order details are read in step 11 (order enrichment).

**What to point out:** the line check (Full Fibre, gold address) before any offer; the meal deal on both products and the launch offer kept (combinable); the approval level by the reduction; the Contract ID (AGT…) and Customer Order Reference (BT-AGT…); ready to order and the opportunity closed won.

## UC1-B to UC1-F · Variants (2 to 5 minutes each)

| Scenario | Customer to type | Site (Next box) | Then type or click | What it shows |
|---|---|---|---|---|
| UC1-B | Headingley Physio | Add the site: Harrogate clinic, 18 Otley Road, Harrogate HG1 2RD | Full Fibre 500 Essential, Digital Voice Essential for 2 users, exclusive meal deal, activation 3 February 2027 | The **exclusive** meal deal; Full Fibre up to 500 (basket about €54 a month) |
| UC1-C | Shambles Bookshop | Add the site: York shop, 11 The Shambles, York YO1 7LZ | *Full Fibre 300 Essential, Digital Voice Essential for 1 user, combinable meal deal, activation 3 February 2027*; Coworker answers *Full Fibre 300 Essential cannot be sold here: Full Fibre needs a gold address* and offers the Standard Fibre 76 options: click **Standard Fibre 76 Essential** | **Not a gold address**: Full Fibre cannot be placed; the path also shows the working SoGEA line at the address |
| UC1-D | Ancoats Coffee | Add the site: Blossom Street cafe, 40 Blossom Street, Manchester M4 6BF | Standard Fibre 76 Enhanced with Complete WiFi, Digital Voice Standard for 4 users, exclusive meal deal, activation 3 February 2027 | **Standard Fibre only**: only what the line can take is offered (about €50 a month) |
| UC1-E | Little Germany Print | Add the site: Print studio, 9 Peckover Street, Bradford BD1 5BD | Click the **Working line** step › **Ask Coworker** › **Apply**; then type *Winback from Vodafone: contract ends 30 March 2027, they pay 40 a month* › **Apply**; then *Full Fibre 900 Essential, Digital Voice Standard for 2 users, combinable meal deal, activation 3 February 2027* | **Working line takeover** (no engineer, no Openreach slot) and **winback** (months left, early termination charge, BT switching credit) |
| UC1-F | Briggate Florist | Add the site: Headrow shop, 30 The Headrow, Leeds LS1 8EQ | Click **Existing services** › **Ask Coworker**; then *Full Fibre 300 Essential, Digital Voice Essential for 1 user, combinable meal deal, activation 3 February 2027* | **Existing customer**: what they have; billing from their account |

Always say the **activation date** in the basket sentence: with fewer than 10 employees it is needed before the contract, and Coworker asks for it otherwise. After the basket, every variant continues like UC1-A from step 4 (override and approval, optional) or step 7 (contract, signature, checkout), each suggested in the Next box. All six were run live on 27 December.

# Use case 2: multi-site with site groups

## UC2-A · The main demo: Northgate Retail Group, 50 sites (about 15 minutes)

| # | Where | Do | Type |
|---|---|---|---|
| 1 | Top bar › **Documents** (or New deal › From a document) | Type the customer, **Choose a file**: *UC2-A_Northgate_Retail_Group_50_sites.xlsx* | *Northgate Retail Group* |
| 2 | The plan | 50 rows ready, nothing to check: **Accept all shown** (if the bar shows rows that *need input*, fix them first: those rows are not created) | nothing |
| 3 | The plan | **Apply plan**; answer *Which opportunity?*: choose **New opportunity** and type its name | *Northgate 50 Sites Network 2027* |
| 4 | Wait | ESM builds it step by step: quote, sites by site group, an offer on each site, distance per site (a few minutes; it carries on by itself). **Open** the quote | nothing |
| 5 | Sites step (Next box) | *Check the line at each site: all sites*: **Ask Coworker** › **Apply**. The *Line* column fills in | nothing |
| 6 | Site group summary | Click **Store**: each store its own price (band A, B, C), construction charges where needed. Under the summary, *New build at N sites* › **Show the N sites and why**: per site the distance, the band and the catalogue price, with the total. Warehouses show *not needed* in the Distance column | nothing |
| 7 | Regional office group | Tick *Leeds Head Office* › Action *Move to another group* › *Store* › **Prepare** › **Apply** | nothing |
| 8 | Store group | Tick *Northgate York Store* and *Northgate Hull Store* › *Split into a new group* › name › **Prepare** › **Apply** | *Flagships* |
| 9 | Warehouse group | Tick *Castleford Distribution Centre* › *Take out of Warehouse* › **Apply**; then **Undo** it from the deal page | nothing |
| 10 | Coworker box | Split by words (type *@sto* and pick *Store*) | Split @Store: the Retail Park stores go into a new group called Retail Parks |
| 11 | Warehouse group | Tick all › *Add a product* › *BT Net 100M* › **Apply**; tick *Wakefield* and *Doncaster Distribution Centre* › *Remove a product* › *BT Net 100M* › **Apply** | nothing |
| 12 | Coworker box | One shared line, then **Undo** it | Make BT Net 1G one shared line for @Warehouse |
| 13 | Documents | Upload *UC2-B_Northgate_3_new_stores.xlsx* for the same quote: only the 3 new stores are added | nothing |
| 14 | Coworker box | A new site | Add the site Northgate Halifax Outlet, 5 Westgate, Halifax HX1 1DJ to the Store group |
| 15 | Coworker suggests | Click *Add BT Net Managed to Northgate Halifax Outlet*, then *Check distance for Northgate Halifax Outlet* | nothing |
| 16 | Coworker box | A site closes | Remove the site @Lancaster |
| 17 | Coworker box | A configuration on many sites | Warehouse sites need more resilience: change the Resilience on their BT Net 1G to Dual |
| 18 | Coworker box | Answers instead of tabs (any of them) | Show the offer lines and their prices · How is the price of BT Net Managed built? · Make a proposal by site group · What is left before ordering? · What changed on this quote? |
| 19 | Coworker box | A special price; after **Apply** the Regional office row and the totals follow within a minute | Make the distance charge at the Regional office sites 5 a month because they are strategic |
| 20 | Approval step | *Request quote approval*: **Ask Coworker** (one click) | nothing |
| 21 | Coworker box | The Commercial Director decides | Approve the quote: strategic customer |

## UC2-A continued · From contract to order (about 5 minutes)

| # | Where | Do | Type |
|---|---|---|---|
| 22 | Contract step | *Send the contract: Sam Patel · email*: **Ask Coworker** (sent in one click; one contract for all sites; the quote gets its order reference) | nothing |
| 23 | Contract step | *Record the customer signature*: **Ask Coworker** (one click; a sub-order reference per site) | nothing |
| 24 | Planning step | *Plan installation for sites: the Store group* (and the other groups): **Ask Coworker** (one click) | nothing |
| 25 | Billing and credit step | Click the step; replace the suggestion in the Next box, **Ask Coworker** › **Apply** (also *per site*, or leave it for one bill) | Complete the checkout, billing per site group |
| 26 | Details | **Details** › *Order and enrichment* (order and sub-order references), *Sites and planning* (line, billing account, sub-order, messages) | nothing |
| 26a | Details › *Order and enrichment* | **Read a customer document** › pick the three files together: *ENRICH-UC2-A_Northgate_site_contacts.xlsx*, *ENRICH-UC2-A_Northgate_group_standards.xlsx*, *ENRICH-UC2-A_Northgate_network_details.xlsx*. The review shows about 650 changes on 50 sites, each with the document (and site group) it came from. If you split groups earlier (Retail Parks, Flagships), their sites take the Store rows, and the review says so; rows for sites you removed show as *removed from this quote*. **Apply** (ESM writes them in batches, a minute or two) | nothing |
| 26b | Order details | Open **Leeds Head Office**: its own NTE location (rack C), VLAN 210 and installation location win over the Regional office standard; the technical attributes sit on the root (alert contact) and the child lines (Access: NTE, handoff; Port: LAN range, VLAN; Router: location) | nothing |
| 26c | Order details › Leeds Head Office › **Copy to similar sites** | Leave the shared values ticked (alert contact, handoff, VLAN), **To**: *Site group: Store*, **Prepare the copy** (80 values on 40 sites) › **Apply**; then **Undo** to show it | nothing |
| 27 | Top bar search | Type a sub-order reference from Details (for example *BT-AGT…-1-07*) or the order reference | the reference |
| 28 | Order step | *Create the final orders*: **Ask Coworker** › **Apply** (it cannot be undone). One master order and a sub-order per site, each with all of its site's lines. The approval from step 21 counts as bid governance sign-off (above €10,000 a month) | nothing |
| 29 | Under the deal path | **Activity**: every change on the quote, by you and by the agents, kept after a refresh | nothing |

## UC2 · Existing customer: installed services (store upgrades, about 4 minutes)

Northgate already has 26 Full Fibre services installed in ESM. Use the quote **Northgate – store upgrades** (search *store upgrades*), or create a new Northgate deal.

| # | Where | Do | Type |
|---|---|---|---|
| 1 | Next box | It says the customer has 26 installed services and what to say. Type, **Ask Coworker** › **Apply**; ESM brings them in, in the background (about a minute) | Bring in the Full Fibre 300 Essential services at Store 0184 Leeds and Store 0164 Leeds |
| 2 | Coworker box | The line check for both stores | Check the lines at all sites |
| 3 | Coworker box | **Re-sign** one store: ESM action *Change* | Change the Contract term on the Full Fibre 300 Essential at Store 0184 Leeds to 36 months |
| 4 | Coworker box | **Regrade** the other: new offer *Add* (44.95 → 62.95), installed line *Disconnect* | Regrade Store 0164 Leeds from Full Fibre 300 Essential to Full Fibre 900 Essential |
| 5 | Coworker box | Each line with its action (Existing, Change, Add, Disconnect) | Show the offer lines and their prices |

## UC2-C · A short multi-site demo: Aire Valley Dental Group, 8 sites (about 5 minutes)

| # | Do | Type |
|---|---|---|
| 1 | Documents › customer › file *UC2-C_Aire_Valley_Dental_8_sites.xlsx* › **Accept all shown** › **Apply plan** (new opportunity) | *Aire Valley Dental Group* · opportunity *Aire Valley Dental – practice network* |
| 2 | All 8 rows are ready (Shipley, Keighley and Ilkley are towns in their postcode areas, so nothing is flagged) | nothing |
| 3 | Follow the Next box: line check, then approval | nothing |
| 4 | Optionally move the laboratory into the Practice group, then **Undo**; or add a product to all practices | nothing |
| 5 | Contract, signature, planning and checkout from the Next box (contact: Dr Helen Booth) | nothing |
| 6 | Order enrichment: the three *ENRICH-UC2-C_Aire_Valley_Dental_…* files; then Copy to similar sites from the head office to the Practice group | nothing |

## UC2-D · Correcting a customer's list: Pennine Leisure Clubs, 12 sites (about 3 minutes)

Upload *UC2-D_Pennine_Leisure_12_sites_with_errors.xlsx* for the customer *Pennine Leisure Clubs*. The plan reads 12 rows: 9 ready and 2 things to check. **Postcode missing** (Barnsley): *Ask customer about 1*, nothing is guessed. **Town does not match postcode**: Ecclesall (*Leeds* with S11, the Sheffield postcode area), with a suggested fix to *Sheffield*. **Duplicate row** (Doncaster): rejected automatically. Then **Apply plan** (Barnsley stays out until the customer gives the postcode). In order enrichment with the *ENRICH-UC2-D_Pennine_Leisure_…* files, the rows for sites not on the quote (Barnsley, the duplicate) are listed as *not matched* and not applied.

# Who is who in the demo data

| Customer | Contact (signer) | Date of birth | Used in |
|---|---|---|---|
| Kirkgate Bakery Ltd | Jo Kirk, Director | 2 April 1979 | UC1-A |
| Headingley Physio Ltd | Tom Hartley, Director | 21 November 1982 | UC1-B |
| Shambles Bookshop Ltd | Ella Ward, Owner | 17 February 1988 | UC1-C |
| Ancoats Coffee Co Ltd | Marcus Reid, Director | 8 July 1990 | UC1-D |
| Little Germany Print Ltd | Aisha Khan, Director | 30 May 1985 | UC1-E |
| Briggate Florist Ltd | Priya Shah, Owner | 3 June 1984 | UC1-F (existing customer, 2 services) |
| Northgate Retail Group | Sam Patel, Facilities Manager | 14 September 1975 | UC2-A, UC2-B (26 installed services) |
| Aire Valley Dental Group | Dr Helen Booth, Practice Director | 12 March 1978 | UC2-C |
| Pennine Leisure Clubs Ltd | Gareth Lewis, Operations Director | 25 September 1980 | UC2-D |

# If something does not go as expected

| Situation | What to do |
|---|---|
| *ESM is busy* or a step waits | ESM is still working in the background (distance pricing, bring-in); the step follows by itself, or click **Prepare again**. Enrichment batches that meet a busy line wait a minute and carry on |
| The quote has fewer sites than the list | Rows that still *need input* when the plan is applied are not created: fix them and apply the plan again |
| A prepared change shows *Out of date* | The quote changed after it was prepared: **Prepare again** |
| Coworker asks a question | Answer it in the card (for example one line per site, or which opportunity) |
| Where is the change I asked for? | Right under the Next box, with **Apply**; after Apply it stays there as *Applied · Review · Undo* |
| *Bid governance sign-off is needed first* | Request and approve the quote approval again (steps 20 and 21): prices changed after it was approved |
| A typed sentence is understood differently | **Discard** and use the exact sentence from this sheet, or click the step and use the Next box suggestion |
| You want to show it again | New deal with a new opportunity name; the customers can be reused as often as needed |
