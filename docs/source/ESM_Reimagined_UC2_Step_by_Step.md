---
title: "ESM Reimagined · Use case 2: Multi-site, step by step"
subtitle: "Northgate Retail Group, 50 sites: every click, sentence and file, in order, with what you should see · ESM Deal Pilot on esm264 · December 2026"
---

# Before you start

**The story.** Northgate Retail Group sends a spreadsheet of 50 sites (40 stores, 6 regional offices, 4 warehouses) that all need BT Net Managed. Each site gets its own line and its own price (distance band A, B or C). Later the customer sends site contacts, site standards and network details for the order.

**Where.** App Launcher › **ESM Deal Pilot** (esm264). Sign in as yourself (not *Logged in as*).

**The files.** All files are in the shared folder *esm-deal-pilot/demo-data* (also in *ESM_Reimagined_Demo_Data.zip*). Save these four to your computer first:

| # | File | Used in step | What it is |
|---|---|---|---|
| 1 | **UC2-A_Northgate_Retail_Group_50_sites.xlsx** | Step 1 | The customer's site list: 50 sites with their set-up (Store, Regional office, Warehouse) |
| 2 | **ENRICH-UC2-A_Northgate_site_contacts.xlsx** | Step 16 | One row per site: site contact, phone, installation location |
| 3 | **ENRICH-UC2-A_Northgate_group_standards.xlsx** | Step 16 | One row per site group: access, parking, power, hazards, NTE location, customer handoff, VLAN, router location, alert contact. Rows for **Store**, **Regional office**, **Warehouse**, and for the two groups made in Part 2, **Flagships** and **Retail Parks** |
| 4 | **ENRICH-UC2-A_Northgate_network_details.xlsx** | Step 16 | One row per site: the customer LAN range; Leeds Head Office also has its own NTE location, VLAN, installation location and access point location |

Optional, for the extra demos at the end: *UC2-B_Northgate_3_new_stores.xlsx* (and its three ENRICH-UC2-B files), *UC2-C_Aire_Valley_Dental_8_sites.xlsx*, *UC2-D_Pennine_Leisure_12_sites_with_errors.xlsx*.

**Three rules that keep it simple.**

| Rule | Why |
|---|---|
| Use the **Next box** on the deal path and click **Ask Coworker** without changing its words | It prepares exactly the right action. Simple steps (approval request, contract, signature, planning, checkout) are then done in one click; the rest wait for you to **Apply** |
| Do the steps **in this order** | Each step needs the one before (for example enrichment after planning, orders last) |
| Do Part 2 (steps 7 to 10) **before** order enrichment (Part 5), and use the group names **exactly** as written (*Flagships*, *Retail Parks*) | The customer's group standards file has rows for these two groups, so their sites get their own standards in step 16. Part 2 is optional: without it, those two rows are simply listed as not matched |

**Starting point.** No Northgate demo quote is open. Use a **new opportunity name** every time you run the demo (for example add your initials or "(2)").

# Part 1 · Build the quote from the customer's spreadsheet (about 5 minutes)

| Step | Where | Do exactly this | Type | You should see |
|---|---|---|---|---|
| 1 | Left rail › **Documents** (or **New deal** › *From a document*) | In *Customer*, type the customer. Click **Choose a file** and pick file 1 | *Northgate Retail Group* | *Reading the document…*, then the plan |
| 2 | The plan (*We read the customer's document*) | Check the counters, then click **Accept all shown** | nothing | **50** rows read · **50** ready · **0** things to check. Groups: Store 40, Regional office 6, Warehouse 4, each with *BT Net Managed* or *BT Net 1G* |
| 3 | The bar at the bottom | Click **Apply plan**. When asked *Which opportunity?*, click **A new opportunity**, then the suggested name (or type your own) | *Northgate 50 Sites Network 2027* (optional) | The steps run one by one: *1 of 12 steps … 12 of 12 steps* (2 to 4 minutes; leave the page open) |
| 4 | The finished plan | Click the quote's name (*Northgate Retail Group – UC2-A_Northgate_Retail_Group_50_sites*) to open it | nothing | The deal page: **Multi-site** deal path, *50 sites*, the site group summary (Store 40, Regional office 6, Warehouse 4) with monthly and one-off totals |
| 5 | Deal path › **Next** box (*Check the line at each site: all sites*) | Click **Ask Coworker**, then **Apply** on the prepared change | nothing | The *Line* column fills in per group (for example *40/40 checked*) |
| 6 | Site group summary | Click the **Store** row to open it; then, under the summary, *New build at N sites* › **Show the N sites and why** | nothing | Each store with its own distance band (A, B or C), kilometres and price; one-off construction charges only where needed. The new-build list shows per site the distance, the construction band and the catalogue price, with the total. Warehouses show *not needed* in the Distance column |

![Step 2: the plan, 50 rows ready, before anything is created](img4/ms_plan_review.png){width=100%}

![Step 4: the multi-site deal page](img4/ms_deal_page.png){width=100%}

# Part 2 · Site groups (about 4 minutes)

Open a group, **tick** the sites, choose the action, **Prepare**, then **Apply** on the prepared change: it appears right under the Next box, so there is nothing to scroll for. After Apply it stays there as *Applied · Review · Undo*. Do these four steps as written; they are what the enrichment files in Part 5 expect. Do not make a shared line here (*one shared line for the group*): it is not part of this demo.

| Step | Do exactly this | Type | You should see |
|---|---|---|---|
| 7 | Open **Regional office** › tick *Leeds Head Office* › Action *Move to another group* › *Store* › **Prepare** › **Apply** | nothing | Regional office 5, Store 41; Leeds Head Office keeps its own line and price |
| 8 | Open **Store** › tick *Northgate York Store* and *Northgate Hull Store* › *Split into a new group* › type the name › **Prepare** › **Apply** | *Flagships* | A new group **Flagships** (2) |
| 9 | In the Coworker box on the right, type (use **@** to pick *Store*), then **Apply** | *Split @Store: the Retail Park stores go into a new group called Retail Parks* | A new group **Retail Parks** (16) |
| 10 | Open **Warehouse** › tick *Castleford Distribution Centre* › *Take out of Warehouse* › **Apply**; then **Undo** it | nothing | Castleford under *Not in a site group*, then back in Warehouse |

![A site group opened: each site its own price; tick sites and choose an action](img3/ms_group_open.png){width=100%}

# Part 3 · Special price and approval (about 3 minutes)

| Step | Where | Do exactly this | Type | You should see |
|---|---|---|---|---|
| 11 | Coworker box | Type, then **Apply** | *Make the distance charge at the Regional office sites 5 a month because they are strategic* | A seller override with its reduction and the approval it needs. After Apply, each Regional office site's distance charge is 5 a month on ESM's lines, and the Regional office row of the summary drops (for example to €3,125 a month) within a minute |
| 12 | Deal path › **Approval** step, Next box (*Request quote approval*) | **Ask Coworker** (one click) | nothing | *Waiting for approval*, with the reasons (more than 10 sites, the monthly total, the override) |
| 13 | Left rail › **Approvals** (as the approver), or the Coworker box | Open the quote › **Approve** › reason › **Confirm**; or type the sentence | *Approve the quote: strategic customer* | The quote is approved; the deal path moves to **Contract** |

![The approver's screen: the level, the reasons and the overrides](img3/approvals_quote.png){width=100%}

# Part 4 · Contract and installation planning (about 3 minutes)

| Step | Where | Do exactly this | Type | You should see |
|---|---|---|---|---|
| 14 | **Contract** step, Next box (*Send the contract: Sam Patel · email*) | **Ask Coworker** (sent in one click; Undo withdraws it). Then the Next box says *Record the customer signature*: **Ask Coworker** again | nothing | One contract for all sites; the **Customer Order Reference** (*BT-AGT…-1*); after the signature, a sub-order reference per site (*BT-AGT…-1-07*) |
| 15 | **Planning** step, Next box (*Plan installation for sites: the Store group*) | **Ask Coworker** (one click). The Next box then suggests the next group (Retail Parks, Store, Warehouse, Flagships, Regional office): repeat until every group is planned | nothing | Each site gets its contact and a date. Location and access show as *to confirm* until step 16; a group counts as planned without them, so the Next box moves on |

# Part 5 · Order enrichment from the customer's three documents (about 3 minutes)

| Step | Where | Do exactly this | Type | You should see |
|---|---|---|---|---|
| 16 | **Details** (under the deal path) › **Order and enrichment** › **Read a customer document** | In the file window, select **files 2, 3 and 4 together** (hold Ctrl or Cmd) and open them | nothing | The three files listed. *Order enrichment: about 650 changes on 50 sites*. A table: site, detail, on the quote now, proposed, and the file (and site group) each value came from. After Part 2: the Flagships get VLAN **150** and the Retail Parks VLAN **115** from their own rows; Leeds Head Office (now in Store) gets the Store standards plus its own NTE location, VLAN 210 and installation location |
| 17 | The review | Read the lines at the top, then click **Apply** | nothing | *Applying through ESM…* for a minute or two (50 sites in batches of 25). If ESM is still busy: *trying again shortly*; it carries on by itself. Then **Applied** with **Undo** |
| 18 | **Order details** (below the enrichment) | Click **Leeds Head Office** | nothing | Site contact, phone, installation location *Comms room, 2nd floor*, hazards, hours, parking, power. **Product lines**: alert contact on the BT Net Managed root; NTE location *rack C* and handoff on BT Net Access; LAN range and VLAN **210** on BT Net Port; router location on Managed Router |

**What the review lines mean.**

| Line | Meaning |
|---|---|
| *… already as on the quote* | Values that are the same: nothing to do |
| *2 rows not matched: no site group with this name on this quote* | You skipped Part 2: the *Flagships* and *Retail Parks* rows have no group to go to. Nothing is wrong |
| *…: not in the documents, so the sites take the rows of the site group each had in the customer's list* | You made a group with another name than in the file: its sites get the standards of the group they came from (for example Store) |
| *N values differ between documents* | Two files give different values; the later file wins and the other is shown in the table |
| *Not matched … in the customer's list, but removed from this quote* | Rows for sites you removed: nothing is applied for them |

![Step 16: the review of the three documents](img4/ms_enrich_review.png){width=100%}

![Step 18: Leeds Head Office in Order details, its technical attributes on the root and child lines](img4/ms_site_lines.png){width=100%}

# Part 6 · Copy to similar sites (optional, about 1 minute)

| Step | Where | Do exactly this | You should see |
|---|---|---|---|
| 19 | Order details › Leeds Head Office › **BT Net Managed** › **Copy to similar sites** | Leave the ticked values as they are (*alert contact*, *customer handoff*, *VLAN ID*). **To**: *Site group: Store*. Click **Prepare the copy** | A prepared change: *Copy order details from Leeds Head Office: N values on N sites*. With Part 2 the Store group has 23 other stores (about 46 values); without Part 2, 40 stores (80 values) |
| 20 | The prepared change | **Apply**; then **Undo** to show it can be reversed | Applied and verified; Undo puts the previous values back |

![Step 19: Copy to similar sites](img4/ms_copy_form.png){width=100%}

![The prepared copy, waiting for Apply](img4/ms_copy_card.png){width=100%}

# Part 7 · Billing, credit and orders (about 3 minutes)

| Step | Where | Do exactly this | Type | You should see |
|---|---|---|---|---|
| 21 | **Billing and credit** step, Next box (*Complete the checkout*) | For one bill: **Ask Coworker** (one click). For a bill per site group: replace the words, **Ask Coworker**, then **Apply** | *Complete the checkout, billing per site group* (optional) | Billing account(s), credit approved, the opportunity closed as won |
| 22 | **Order** step, Next box (*Create the final orders*) | **Ask Coworker**, then **Apply** | nothing | One master order and a sub-order per site. Order details now also shows the orders, and the technical attributes on the order lines. Quotes above €10,000 a month need bid governance sign-off: the Commercial (or Commercial Director) approval from step 13 counts as that sign-off |
| 23 | Top bar search | Type a sub-order reference from Details | the reference (for example *BT-AGT…-1-07*) | The site and the order it belongs to |
| 24 | Under the deal path | Click **Activity** | nothing | Every change on the quote, by you and by the agents: what, when, by whom, applied or undone (kept after a refresh) |

Submitting the orders to fulfilment needs the newer ESM release; the Order step says so.

![Details › Order and enrichment: the order reference and each site's sub-order](img3/ms_details_order.png){width=100%}

# Extra demos (optional)

| Demo | Files | Do exactly this | You should see |
|---|---|---|---|
| **B** · 3 new stores, weeks later | *UC2-B_Northgate_3_new_stores.xlsx*; then *ENRICH-UC2-B_Northgate_site_contacts / _group_standards / _network_details.xlsx* | On the Northgate quote from Part 1: **From a document** › the UC2-B file › **Accept all shown** › **Apply plan**. Then step 16 with the three ENRICH-UC2-B files | Only the 3 new stores are added, each with its group, line and distance; then their details |
| **C** · Aire Valley Dental, 8 sites | *UC2-C_Aire_Valley_Dental_8_sites.xlsx*; then the three *ENRICH-UC2-C_Aire_Valley_Dental_…* files | Steps 1 to 5 with customer *Aire Valley Dental Group*; then steps 12 to 18 | 8 rows ready; contact *Dr Helen Booth*; the head office keeps its own NTE location and VLAN |
| **D** · Pennine Leisure, a list with errors | *UC2-D_Pennine_Leisure_12_sites_with_errors.xlsx* | Steps 1 and 2 with customer *Pennine Leisure Clubs Ltd* | 12 rows: 9 ready and 2 to check (Barnsley has no postcode: *Ask customer about 1*; Ecclesall is written *Leeds* with S11: suggested *Sheffield*); the duplicate Doncaster row is rejected. Barnsley is not created until it has a postcode |
| **Store upgrades** · installed services | none | Search *store upgrades*, open **Northgate – store upgrades**. Type *Bring in the Full Fibre 300 Essential services at Store 0184 Leeds and Store 0164 Leeds* › **Apply**; then *Regrade Store 0164 Leeds from Full Fibre 300 Essential to Full Fibre 900 Essential* › **Apply** | The installed services as *Existing* lines; the regrade as *Add* and *Disconnect* (44.95 → 62.95 a month) |

# If something looks different

| You see | Do this |
|---|---|
| A shared line is on the quote (*one shared line for …*) | Ask *Make the BT Net 1G lines one line per site for @Warehouse* (or **Undo** the change that made it). Removing all the sites of a shared group now also removes its shared line |
| The plan shows rows that *need input* | Fix them (the suggested fix or **Accept all suggestions**) before **Apply plan**; rows that still need input are not created |
| The quote has fewer than 50 sites | A row needed input when the plan was applied. Read file 1 again with **From a document** and apply: only the missing site is added |
| *ESM is preparing it* or *ESM is pricing it* for a while | ESM is working in the background; the step continues by itself |
| The Next box suggests *Send the contract* again after it was signed | Prices changed after signing (for example an override in step 11 done late): the contract must show the new prices. **Ask Coworker** to send it, then record the signature again. Do step 11 before step 14 to avoid this |
| *Bid governance sign-off is needed first* | The quote approval (step 13) is missing or out of date: request and approve it again |
| A prepared change says *Out of date* | The quote changed after it was prepared: **Prepare again** |
| Some sites show *Missing: …* in Order details after step 17 | The documents have no value for that detail at those sites. Type it in the review table (step 16) for those sites, or use **Copy to similar sites** (step 19) |
| You want to run it again | Ask for the demo quotes to be removed, or simply start again at step 1 with a new opportunity name |
