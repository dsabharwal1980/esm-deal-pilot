---
title: "ESM Deal Pilot — User Guide"
subtitle: "Agent-led quote to order on ESM (Communications Cloud) · PRD 268 ESM New Experience · ESM Reimagined for BT · December 2026"
---

# Contents

**1 About ESM Deal Pilot** · **2 Getting started** (access, the screen, the deal page, click first and type only what is new, colours and words) · **3 The two ESM Reimagined use cases**: Use case 1 Desk sale (broadband and Digital Voice for a small business) · Use case 2 Multi-site (site groups and a price per site) · **4 More journeys**: J1 Start the day · J2 Start a deal · J3 The deal path · J4 From the customer's document to a plan · J5 Correct a large site list · J6 Sites with one or more offers · J7 Sites at scale · J8 Ask Coworker · J9 Catalogue questions, comparisons and what-if · J10 Add products (catalogue and working cart) · J11 The agent prepares a change · J12 Copy a site's configuration · J13 Light mode · J14 Mobile fleets by intent · J15 Offers and pricing · J16 Full quote, views and Path to order · J17 Proposals and the customer view · J18 New version of a quote · J19 Discounts, the deal desk and price adjustments · J20 Orders · J21 Order enrichment from the customer's documents · J22 Artifacts · J23 Agentforce Coworker in Lightning, Slack and other assistants · J24 Administration · **5 Troubleshooting and FAQ** · **6 Mapping to the PRD, the source guides and ESM Reimagined** · **7 Glossary**

```{=openxml}
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```

# 1 About ESM Deal Pilot

ESM Deal Pilot is the agent-led quote-to-order experience for enterprise sellers on ESM (Communications Cloud). It implements the P0 stories of *PRD 268 ESM New Experience*, every journey of the *ESM Agentic Workspace* and *ESM New Experience + Coworker* user guides, the single starting journey from the B2B journey mockup (single site, small business, large enterprise), and the two **ESM Reimagined** use cases for BT: the **desk sale** (use case 1) and **multi-site with site groups** (use case 2).

**The principle: agents drive, the seller supervises.** Agents prepare the work: the day's briefing, a plan from the customer's documents with the issues already found, the next step of every deal, mobile lines, discount requests, proposal options and readiness checks. The seller reviews, applies, undoes and approves.

Four rules hold everywhere:

1. **ESM prices, checks and writes every change.** Every figure on screen comes from ESM.
2. **Nothing reaches a quote until the seller applies it.** Agents prepare; they never apply on their own.
3. **Every applied change can be undone**, through ESM, and every step is recorded (who, which agent, which surface).
4. **Clicks or words, one path.** A click (a suggested next step, ticked sites and a chosen action, a suggested fix) builds the same request as typing it. It is prepared, applied, verified and undone the same way. The seller types only what Coworker cannot know.

| Item | Detail |
|---|---|
| Org | esm264 (Communications Cloud with ESM) |
| App | App Launcher → **ESM Deal Pilot (Agent-led)** |
| Users | Permission set **ESM Deal Pilot User** (sellers, approvers) · **ESM Deal Pilot Admin** (view and fix every task, plan and card). The existing ESM permission sets still apply |
| Demo customers | **Kirkgate Bakery Ltd** (use case 1: Jo Kirk, director; a second shop on Briggate, Leeds) · **Northgate Retail Group** (use case 2: 50 sites in a spreadsheet, a second spreadsheet with 3 new stores; contact Sam Patel, Facilities Manager) · **Northgate – Leeds pilot** (the reference quote for the other journeys: 2 sites, 2 × BT Net Managed) |
| Test data | The Engineering test pack: TD1 (2,540 sites with issues and an answer key), TD2 (5,000 sites), TD3 to TD7 (RFP email, unrelated document, prompt injection, French/Dutch, multi-offer sites) |
| Videos | *ESM_Reimagined_UC1_Desk_Sale* (about 8 minutes) and *ESM_Reimagined_UC2_Multi_Site* (about 10 minutes), shared folder *video*: both use cases end to end, from the catalogue design to the orders, narrated. Sample customers, spreadsheets and the exact sentences for a live demo: *ESM Reimagined: Demo Run Sheet* (shared folder, *demo-data*) |

```{=openxml}
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```

# 2 Getting started

## 2.1 Access

1. Ask your administrator for the permission set **ESM Deal Pilot User** (approvers too).
2. Open the App Launcher, search **ESM Deal Pilot** and open **ESM Deal Pilot (Agent-led)**. The app opens on **Today**.
3. Agentforce Coworker in Lightning (the **Ask** button in the header) works with the **ESM Deal Pilot** skill: see J23.

## 2.2 The screen

![Today: the rail, the top bar with Ask Coworker, the key figures and the prepared work grouped by kind](img3/today.png){width=100%}

The layout is kept quiet on purpose: one list or one quote at a time, with everything else one click away.

| Part | What it is |
|---|---|
| **Rail** (violet, left) | **Today**, **Quotes** (search and every quote grouped by customer), **New deal**, **Documents** (new quote from a customer document), **Approvals** (with the number waiting) and **Library** (saved views and artifacts). Your initials at the bottom open appearance (light or dark), what the assistant may do, your settings and sign out. |
| **Top bar** (white) | Where you are, **search** for quotes, customers, numbers and order references (press **/**), the org, and one **Ask Coworker** button (**⌘K** or **Ctrl+K**). |
| **Page** | Today, a quote's deal page, a review plan, or the approvals. |
| **Agentforce Coworker** (right) | Opens when you click **Ask Coworker** or ask a question, and closes with **Hide Coworker**. **Thread** (your questions and Coworker's answers) and **Activity**. Type **@** in its box to pick a site, site group or offer of the quote by name. |

## 2.3 The deal page

A quote opens on one **deal page**. There is no row of tabs.

![The deal page of a desk sale: the header with Deal and More, the deal path, the Next box with Coworker's suggestion, and the changes waiting](img3/deal_page_desk.png){width=100%}

| Part | What it is |
|---|---|
| **Header** | The quote name, its **status** (the Path to order: *Ready to order*, *N things to finish*, *Ordered*; click it for what blocks ordering, each with **Fix**), the key figures (monthly, one-time, sites, offer lines, discounts, all from ESM) and the actions **From a document**, **Add products**, **⋯** (*Compare offers*, *Make a new version*, *Design an artifact*) and **Review N changes** when changes wait for you. |
| **Deal / More** | **Deal** brings you back to the deal page from anywhere. **More** opens the detailed screens when you need them: **Offers and pricing**, **Proposals**, **Orders**, **Activity**, and **Sites** or **Subscribers** when the quote has several sites or mobile lines. *← Back to the deal* returns. |
| **Deal path** | The steps of this deal, done in green, the current one in navy, each with what is left. The path fits the deal: *Desk sale* (use case 1), *Multi-site* (use case 2), or *Single site*, *Small business*, *Large enterprise*, *Mobile fleet* (J3). |
| **Next box** | Under the path: Coworker's suggestion for the current step. **Ask Coworker** as it is, and that exact action is prepared (or the question answered). Edit it, and Coworker reads your words instead. Where only you know the answer (an address, what the customer wants), the box is empty with a hint of what to type. Click another step of the path to see its suggestion. |
| **Site groups** | Multi-site quotes only: the site group summary, what needs attention, and actions on ticked sites (use case 2). |
| **Just prepared** (under the Next box) | What you just asked for appears **right under the Next box**, where you asked: what Coworker prepared and ESM priced, with **Why?**, **Discard**, **Change** and **Apply**. After **Apply** it stays there as **Applied · Review · Undo**: **Review** opens the change in place and **Undo** takes it back, with no scrolling. Steps done in one click show their result in the same place |
| **Changes waiting for you** | Older changes that still wait, and applied changes as *Applied: … Review · Undo* |
| **Details · Full quote · Activity** | **Details** shows what was entered (site, basket, contract, checkout, order and enrichment, planning, approval), as ESM holds it, without leaving the page. **Full quote** shows everything on the quote, with the layouts Full, Simple, Pricing and Overview (J16). **Activity** lists every change on the quote, by the seller and by the agents: what, when, by whom, applied or undone, and the agents' work on the quote (J11) |

![More opens the detailed screens; Deal brings you back](img3/deal_more.png){width=60%}

**Where the tabs went.** Ask Coworker, and the answer opens in the middle of the deal page (*Back to the quote* closes it); or open the screen from **More**:

| You used to open | Ask Coworker | Or |
|---|---|---|
| Offers, Pricing | *"Show the offer lines and their prices"*, *"How is the price of BT Net Managed built?"* | More › Offers and pricing |
| Proposals | *"Make a proposal by site group"* (or by solution, town, access) | More › Proposals |
| Orders | *"What is left before ordering?"*, *"Show the order details"* | More › Orders |
| Activity | *"What changed on this quote?"* | **Activity** (next to Details), or More › Activity |
| Sites | *"Which sites are in the Store group?"* | More › Sites (the site group summary is on the deal page) |
| What was entered | *"Show the contract details"*, *"What was entered for checkout?"* | Details |

## 2.4 Click first, type only what is new

Coworker already knows the quote: its sites, site groups, offers, the customer's contacts and what each step needs. So the seller types only what Coworker cannot know: a new address, what the customer wants, a reason, a new group's name, a configuration wish.

| Instead of typing | Do this |
|---|---|
| A suggested next step | **Next** box, on every deal path: click *Ask Coworker*. Asked unchanged, it prepares exactly that action (or answers the question on the deal page) |
| Moves, splits, take-outs, products on some sites, distance, planning, removing sites | Open a site group, **tick the sites**, choose the action and its target from the lists, **Prepare** (only a new group's name is typed) |
| Fixing what needs attention | **Coworker suggests** under the group summary: one click on a fix, in the order the work is done (products, distance, groups, planning) |
| Exact names | Type **@** in the Coworker box and pick the site, site group or offer (Tab or click) |
| Contacts and dates of birth | Filled in from Salesforce: the installation contact and phone from the customer's contact; the director's date of birth from their contact record. The preview says what was filled in; change any value by saying so. Values filled in as *to confirm* (installation location, access) still count as missing until they are given |

A click works exactly like the words: the same Coworker action, prepared through ESM, waiting right under the Next box for you to apply, verified, recorded and undoable. Words remain best when they are quicker, for example *"Split the Store group: the Retail Park stores go into a new group called Retail Parks"* (16 sites found by the words in their names).

**One click or review.** The Next box always has one button, **Ask Coworker**; the line under it says what happens. When the suggestion is sent unchanged and the step has nothing to choose and no price in it (add the site, request approval, send the contract, record the customer signature, complete the checkout with its defaults, plan installation), Coworker does it in that one click: prepared, checked by ESM and applied, with **Undo** on the result (undoing a sent contract withdraws it). If Coworker needs an answer first (for example who signs), answering it finishes the step; there is no second Apply. The basket, prices and overrides, document plans and order enrichment, and anything you reword, are prepared and wait for you to review, then **Apply** or **Discard**. While ESM works, the card says **ESM is pricing it** only for steps that change prices; other steps say **ESM is preparing it**.

![The Next box on the Site step: one button, Ask Coworker; the line under it says the site is added in one click](img4/desk_site_ask.png){width=100%}

## 2.5 What the colours and words mean

| You see | It means |
|---|---|
| Violet **Next** box | Coworker's suggestion for the current step of the deal path |
| Blue frame **New answer** | The answer to what you just asked (shown in the middle of the deal page) |
| **Just prepared** card with **Discard · Change · Apply**, under the Next box | A change Coworker prepared and ESM priced; nothing has changed on the quote yet |
| Green line **Applied: … Review · Undo**, under the Next box | The change you just applied (or a step done in one click); **Review** opens it in place, **Undo** takes it back through ESM |
| Grey line **Applied: … Review · Undo** | An earlier change you applied |
| Green status **Ready to order** / amber **N things to finish** (next to the quote name) | Path to order, re-checked after every change (J16) |
| Blue chip **Site group** / violet chip **ESM quote group** | A label on each site (each site its own lines and price) / one shared line for all its sites (use case 2) |
| Violet **override** badge | A seller override of the catalogue price, with its approval level |
| Amber issue cards with **Apply N fixes** | Issues the Quote Planning Agent found in a customer's document (J5) |
| Percent badges (green ≥ 85%, amber ≥ 60%, red below) | Confidence of a match or a suggested fix |

```{=openxml}
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```
# 3 The two ESM Reimagined use cases

Both use cases run on the same deal page, the same Coworker and the same rules: Coworker prepares each step through ESM, the seller reviews and applies, ESM verifies, and every step can be undone. They differ only in the path the deal follows.

| | Use case 1: Desk sale | Use case 2: Multi-site |
|---|---|---|
| Customer | A small business (fewer than 10 employees), one site | A company with many sites (built for 50 and more) |
| Typical buy | Broadband and Digital Voice, add-ons, the meal deal | A managed network on every site, priced per site by distance |
| Starts from | **New deal › Single site** | **New deal** or **Documents**: the customer's spreadsheet |
| Deal path | (Existing services · Impact of switching · Working line) · Site · Basket · Contract · Details and checkout · (Approval) · Order | Sites · Site groups · Offers · Distance · Approval · Contract · Planning · Billing and credit · Order |
| What the seller types | The site's address, what the customer wants, reasons | New sites' addresses, new group names, configuration wishes, reasons |
| Video | *ESM_Reimagined_UC1_Desk_Sale* (about 8 minutes) | *ESM_Reimagined_UC2_Multi_Site* (about 10 minutes) |

## Use case 1. Desk sale: broadband and Digital Voice for a small business

**The situation.** Jo Kirk, director of Kirkgate Bakery, calls the BT Business desk: her second shop, on Briggate in Leeds, needs broadband and a phone line. The seller completes the sale in one conversation, with Coworker doing the work.

**Before the call: the catalogue.** Everything the seller sells is designed once in the product catalogue (EPC): the broadband offers (for example *Full Fibre 500 Essential*, with its Smart Hub, installation and care level, and optional static IP, Hybrid Backup, WiFi and Expert Setup), the Digital Voice offers, the B2B Pricelist, and the **meal deal**: broadband plus Digital Voice, 20% off both for 12 months, in two versions (*combinable* with the Full Fibre launch offer, or *exclusive*). Nothing is priced in code.

### Step by step

| # | You do | You type | Coworker prepares, ESM checks | You check, then Apply |
|---|---|---|---|---|
| 1 | Click **New deal**, choose **Single site**, type the customer and click **Work it out** | *Kirkgate Bakery* | Who it is for: *Kirkgate Bakery Ltd, an existing customer with no services yet*, so a new quote on its account | **Start the quote**: ESM's *Create Enterprise Quote* opens with the customer filled in; **New opportunity**, its name, **Create quote** |
| 2 | The quote opens on its deal path, **Desk sale**. Step **Site**: type the site in the Next box, then **Ask Coworker** (done in one click) | *Add the site: Briggate shop, 12 Briggate, Leeds LS1 6HB* | The site added through ESM, with its address checked; **Undo** is on the result | The site and address |
| 3 | Step **Basket**: the Next box asks what the customer wants | *Full Fibre 500 Essential with static IP, Digital Voice Standard for 3 users, combinable meal deal, activation 20 January 2027* | The address is checked first (simulated line checker: Full Fibre, gold address, maximum speed); only offers the address can take; the hub, installation and care level from the catalogue; priced by ESM with the meal deal and the launch offer | The basket and its price; **Why?** says where every choice came from (catalogue, line check, B2B Pricelist) |
| 4 | Negotiation (when the customer asks) | *Make the meal deal 25% because a competitor offers that* | A seller override: 25% instead of 20%, the reduction below the catalogue price (about 6%) and the approval it needs (above 5%: Sales Manager) | The override and its level |
| 5 | Click the **Approval** step of the path, then **Ask Coworker** (done in one click) | nothing | *Request quote approval*, with the reason and the reduction | The request. The approver opens **Approvals** (rail): the quote with its level, reasons and override; **Approve** (or **Reject**) with a reason, **Confirm**: the decision is recorded on the quote straight away (Undo is on the result). Or in words: *Approve the quote: it matches the competitor offer* |
| 6 | Step **Contract**: the Next box suggests sending it to the contact by SMS; **Ask Coworker** (done in one click; no Apply) | nothing (edit it to choose email or another signer, or type *Send the contract to Jo Kirk by email*: also one click) | The pre-contract: Jo signs as director, by SMS, valid for 24 hours; a PDF summary (products, prices, promotions, order reference) stored on the quote | The contract; **Undo** on the result withdraws it |
| 7 | When Jo has signed, the Next box suggests recording it; **Ask Coworker** (done in one click) | nothing | *Record the customer signature* (simulated e-signature). Any later change to the basket needs a new contract | The signature |
| 8 | Step **Details and checkout**: **Ask Coworker** (done in one click) | nothing (or say what differs, for example *Thursday PM slot, pay by invoice*: then it waits for your review) | The installation requirements (AiR) with sensible defaults; the product details (site contact, hub delivery, new number and area code, directory, emergency address); the first Openreach slot from the booking service; Direct Debit; the credit check with the director (the signer) and the date of birth from her contact record | Each value, and where it came from |
| 9 | **Order enrichment**, before the orders: **Details** › *Order and enrichment* › **Read a customer document**; choose *ENRICH-UC1_Kirkgate_site_survey.xlsx*, then **Add another document**: *ENRICH-UC1_Kirkgate_number_porting.xlsx* | nothing | Each document read and matched to the shop (a desk sale's one site needs no site column): site contact and phone, hazards and access, floor and room, AiR access hours, landlord consent, parking, power near the hub; the number to keep (*0113 496 0777*), the current provider (*Vodafone*) and the directory listing. A review table shows each detail: on the quote now, proposed, and which document it came from | Change a value in place or tick **Leave out**, then **Prepare again with my changes**; **Apply** (or **Discard**). **Undo** puts the previous values back. **Order details**, under the enrichment, then shows each value and where ESM keeps it: the site's Premises and contact, and the number porting attributes on the Digital Voice line |
| 10 | **Order**: **Create the orders** in the Next box, review and **Apply** | nothing | With the contract signed and credit approved, the opportunity closes as won; the status shows **Ready to order**; the Customer Order Reference and each product's order reference are given; ESM creates the master order and its sub-order, carrying the order details from step 9 onto the order lines and order members. Submitting to fulfilment needs the newer ESM release (not in this org yet) | The status and the references |

**Checkout needs no document upload.** Step 8 is prepared from what ESM and the contact record already hold; say only what differs. Customer documents with order details (site survey, porting form) are read in step 9, after the checkout and before the orders; what they give replaces the checkout's defaults. Both the checkout and the enrichment keep each detail on its ESM record (J21), so the orders get them.

![The site added in one click: the result stays under the Next box, Applied · Review · Undo](img5/fresh_done_site.png){width=100%}

![The basket prepared through ESM, right under the Next box: the lines, the meal deal, Why?, Discard, Change and Apply](img5/fresh_basket.png){width=100%}

![Details and checkout prepared from the Next box: nothing typed; AiR, product details and the Openreach slot](img3/desk_checkout.png){width=100%}

![Order enrichment from the two Kirkgate documents: on the quote now, proposed, and the document each value came from](img4/desk_enrich_review.png){width=100%}

![Order details after the orders: the site's Premises and contact, the porting attributes on the Digital Voice line, and the same attributes on the order line](img4/desk_order_details_ordered.png){width=100%}

### Seeing what was entered

The deal page stays uncluttered. To see a step's details, click **Details** (or a finished step of the path, or ask *"show the contract details"*): **Site**, **Basket** (prices, promotions, the override and the approval history), **Contract** (Contract ID, signer, sent, valid until, signed, the PDF, earlier versions), **Checkout** (site contact, hub delivery, number, emergency address, AiR, appointment, billing, director, credit check, opportunity), **Order and enrichment** (Customer Order Reference, product order references, messages to the customer, order enrichment).

![Details: the contract as ESM holds it](img3/desk_details.png){width=100%}

### Journey variants: existing customer, winback, working line takeover

The desk sale adapts to the customer's situation; each variant adds a step to the path and changes what is prepared.

| Variant | How it is recognised | What the seller does | What changes |
|---|---|---|---|
| **New provide** | No services installed, no working line taken over | Nothing extra | The journey above |
| **Existing customer** | Services installed on the account (Start a deal says *Existing customer*) | Click the **Existing services** step to see them (*Installed products at the customer*) | The installed services are shown; when they are ESM installed services the step suggests *Bring in installed services* (say which, e.g. *Full Fibre 300 Essential at Store 0184 Leeds*). Once on the quote each can be kept, **re-signed** (*Contract term = 36 months*: ESM action *Change*) or **regraded** (*Regrade to Full Fibre 900 Essential*: the new offer *Add*, the installed line *Disconnect*). Billing comes from the customer's existing billing account and address |
| **Winback** | The customer is with another provider: only the seller knows, so it is said | *"Winback from Vodafone: contract ends 30 March 2027, they pay 40 a month"* | A switching check (simulated) gives the months left, an estimated early termination charge and the BT switching credit; an **Impact of switching** step; shown on the contract and in Details |
| **Working line takeover** | The line checker finds a working line at the address (FTTP with its ONT, or SoGEA) | Click the **Working line** step, then **Ask Coworker** (*Take over the working line*) | No engineer visit and no Openreach appointment: remote activation on the activation date; the checkout books no slot; shown on the contract |

![A winback said in words: the switching check, prepared for the seller to apply](img3/variant_winback.png){width=100%}

![The path of a winback with a working line taken over: Impact of switching and Working line steps before the basket](img3/variant_path.png){width=100%}

![An existing customer: the Existing services step, with billing from the account](img3/variant_existing.png){width=100%}

### Rules and assumptions (to confirm with BT)

| Topic | Rule |
|---|---|
| Desk sale path | One site (or none yet) and a business with fewer than 10 employees |
| Meal deal | 20% off broadband and Digital Voice for 12 months when both are on the site; *combinable* keeps the Full Fibre launch offer, *exclusive* does not |
| Approval levels | The reduction below the catalogue price: up to 5% the seller; above 5% Sales Manager; above 10% Commercial; above 20% Commercial Director. A later change below the catalogue needs approval again |
| Contract ID | AGT + quote number + contract version (AGT00002634-1; a new contract is -2) |
| Customer Order Reference | BT + Contract ID (BT-AGT00002634-1), on the contract, the orders and the messages |
| Installation requirements (AiR) | Access hours, landlord or wayleave consent, parking, power near the hub, floor and room; defaults at checkout, changed by saying so (*"… AiR access hours 7am to 7pm, landlord consent needed"*) |
| Simulated BT services | Line checker (including working lines), distance, switching check, e-signature, Openreach booking, credit check, customer messages (marked *simulated* on screen). All sit behind one connection: the administrator switches the setting *BT Services Mode* from *Simulated* to *Live* once BT's services are connected (see the BT Services Interface Specification); nothing else changes |
| Currency | Euro (€) in the demo: the org's currency and the B2B Pricelist; every screen, the contract PDF and Coworker use it |
| Winback amounts | BT switching credit up to €200; €30 a month assumed when the current price is not said; 30 days' notice |
| Ready to order | Contract signed, product details, appointment (not for a taken-over line), billing and credit complete (the same rules hold the order) |
| References | When the contract is sent the quote gets its Customer Order Reference; when it is signed each product gets a sub-order reference (*BT-AGT…-1-01*); one order confirmation message, then per-product messages |

---

## Use case 2. Multi-site: site groups and a price per site

**The situation.** Northgate Retail Group sends a spreadsheet of 50 sites (stores, regional offices and warehouses) that all need a managed network. Every site takes the same router and circuit, but BT prices the network part by how far each site is from the exchange. Weeks later Northgate sends three more stores, a store closes, and the warehouses need more resilience.

**Two kinds of group.** BT's **site group** and ESM's **quote group** are different things, and the deal page shows them apart:

| | Site group | ESM quote group |
|---|---|---|
| What it is | A label on each site (its *Site Group*): sites managed together | ESM's group of members sharing one root line |
| Lines and price | **Each site its own lines and price** (for example by distance band) | **One shared line** for all its sites: same settings and price |
| Created by | The plan (from the *Set-up* column), moving sites into a new group, splitting a group | *"Make BT Net 1G one shared line for Warehouse"* |
| Shown as | Blue chip, rows of the site group summary | Violet chip, listed apart under *ESM quote groups* |

**Before the deal: the catalogue.** *BT Net Managed* carries two components: a **Network Distance Charge** (always one, priced by distance band A, B or C) and an **Excess Construction Charge** (only when new build is needed, priced by construction band). The prices live in the catalogue's attribute pricing matrix. An offer counts as priced by distance because its structure holds the distance charge, not because of its name.

### Step by step: from the spreadsheet to 50 priced sites

| # | You do | You type | Coworker and ESM | You check |
|---|---|---|---|---|
| 1 | **New deal** or **Documents**: drop the spreadsheet, type the customer | *Northgate Retail Group* | The Quote Planning Agent reads it: columns recognised by their headings (Site, Address, Town, Postcode, **Set-up**, **What they need**); rows ready or to check with suggested fixes (a town that does not match its postcode, a missing postcode, a duplicate; Northgate's list is clean: 50 ready); sites grouped by set-up (Store 40, Regional office 6, Warehouse 4); each row matched to a catalogue offer | Apply the fixes offered, **Accept all shown**. Rows still needing input are not created: check the bar before **Apply plan** |
| 2 | **Apply plan** | the opportunity name, when asked | ESM builds it step by step: the quote, the sites without an ESM quote group, each site put in its site group, the offer **on each site** (every site its own line), then distance per site for distance-priced offers. If ESM is still busy, the next step waits and follows by itself | *N steps applied by ESM*; **Open** the quote |
| 3 | The deal page shows the **Multi-site** path and the **site group summary** | nothing | One row per site group: set-up, lines, line check, distance bands, monthly, one-off, how many sites are ready. Below it, what needs attention, gathered by group | The groups and totals |
| 4 | The Sites step suggests **Check site lines: all sites**; **Ask Coworker**, then **Apply** | nothing | The BT line checker for every site (simulated in this phase): Full Fibre or Standard Fibre only, gold address, working lines. Each site's connection type is set from it, so ESM offers each site only what its line can take. Sites not yet checked show *Line not checked* | The *Line* column per group |

![The plan read from Northgate's spreadsheet: 50 rows ready, set-up groups and matched offers, before anything is created](img4/ms_plan_review.png){width=100%}

![The multi-site deal page: the site group summary and what Coworker suggests](img3/ms_deal_page.png){width=100%}

![The multi-site path: each step with what is left, and the Next box with Coworker's suggestion (here installation planning for a site group)](img3/ms_deal_page_top.png){width=100%}

### The journeys BT asked for

**A group does not mean identical parameters.** Click a group: each site shows its own distance band, kilometres, network part, monthly and one-off price. Every store has BT Net Managed with the same router and circuit, yet pays, for example, 620, 630 or 645 a month by band A, B or C; a store needing new build carries its one-off construction charge alone. Offers without a distance charge (the warehouses' BT Net 1G) show **not needed** in the Distance column.

**New build, worked out.** Under the summary, *New build at N sites* gathers every site with an excess construction charge. **Show the N sites and why** opens how each charge is worked out: the catalogue's construction bands (up to 200 m €1,200; 200 m to 1 km €3,500; over 1 km €8,000), then per site its site group, the new build length, the band, *1200 m → Over 1 km → catalogue price €8,000.00* (or the catalogue price and the agreed override), the one-off amount, and the total. To agree a different amount: *"Construction charge at <site> 5,000"* (approval when below the catalogue price).

![New build worked out: the catalogue bands, and per site the distance, band and one-off price](img5/ms_newbuild_list.png){width=100%}

![Distance only where it applies: the warehouses' BT Net 1G shows not needed](img5/ms_distance_not_needed.png){width=100%}

![A group opened: same set-up, a price per site; tick sites and choose an action](img3/ms_group_open.png){width=100%}

**Sites in and out of groups, and splitting groups.** In an open group, tick the sites and choose an action, then **Prepare**:

| Action | Example | Typed |
|---|---|---|
| Move to another group | Tick *Leeds Head Office* in Regional office › *Move to another group* › *Store* | nothing |
| Split into a new group | Tick *York* and *Hull* in Store › *Split into a new group* › name | *Flagships* |
| Take out of the group | Tick *Castleford Distribution Centre* › *Take out of Warehouse* (it shows under *Not in a site group* and is flagged until placed) | nothing |
| Undo | **Undo** on the applied change (Castleford goes back to Warehouse) | nothing |
| Split many sites by words | *"Split @Store: the Retail Park stores go into a new group called Retail Parks"* (16 sites found by the words in their names) | one sentence; **@** picks the exact group name |

Products and prices stay with the sites when they move: only the site group changes.

**Products in and out of groups.**

| Action | Example | Typed |
|---|---|---|
| Add a product to a whole group | Open Warehouse › tick all › *Add a product* › *BT Net 100M* (ESM checks which sites can take it; one line per site) | nothing |
| Take it off some sites | Tick *Wakefield* and *Doncaster* › *Remove a product* › *BT Net 100M* (the summary then says *on some sites*) | nothing |
| Take it off the group | Tick all › *Remove a product* › *BT Net 100M* | nothing |
| One shared line, ESM style | *"Make BT Net 1G one shared line for @Warehouse"*: four lines become one shared line in an ESM quote group, shown apart; **Undo** gives each site its line again. Removing every site of a shared group also removes its shared line and the empty group | one short sentence |

When it is not clear, Coworker asks *"One line per site, or one shared line for the group?"*; distance-priced offers are always one line per site.

**Forwards and backwards, in any order.**

| Situation | What the seller does |
|---|---|
| More sites from the customer | **From a document** with the new spreadsheet: only the new sites are added, with their site group, their own line and their distance |
| One more site | *"Add the site Northgate Halifax Outlet, 5 Westgate, Halifax HX1 1DJ to the Store group"* (the address is new information, so it is typed) |
| What the new site lacks | **Coworker suggests** *Add BT Net Managed to Northgate Halifax Outlet* and then *Check distance for Northgate Halifax Outlet*: one click each |
| A site closes | *"Remove the site @Lancaster"*, or tick it › *Remove the sites from the quote* (totals before and after) |
| A configuration changes on many sites | *"Warehouse sites need more resilience: change the Resilience on their BT Net 1G to Dual"* (ESM opens the lines, its rules run, the price before and after is shown) |

**An existing customer: their installed services.** When the customer already has ESM installed services, the first step of the path says so and suggests what to say, for example *Bring in the Full Fibre 300 Essential services at Store 0184 Leeds and Store 0164 Leeds*. ESM's own asset-based ordering does the work:

| Action | Example | ESM action on the line |
|---|---|---|
| Bring in | *"Bring in the Full Fibre 300 Essential services at Store 0184 Leeds and Store 0164 Leeds"*: only the named services at the named sites; ESM adds each as an *Existing* line, on its site, in the background, and the site's connection type comes from the installed service | Existing |
| Keep | Nothing to do: an existing line stays as it is | Existing |
| Re-sign | *"Change Contract term = 36 months on Full Fibre 300 Essential at Store 0184 Leeds"* | Change |
| Regrade | *"Regrade Store 0164 Leeds from Full Fibre 300 Essential to Full Fibre 900 Essential"*: the new offer is checked and priced by ESM on the site (here 44.95 → 62.95 a month); a downgrade is flagged (charges to confirm with BT) | Add (new) and Disconnect (installed) |

Each is prepared, applied by the seller, verified and recorded. **Undo** of a bring-in removes the lines still *Existing*; undo of a regrade removes the new offer, while ESM's disconnect stays (bring the service in again to keep it).

![Coworker suggests one-click fixes, and @ picks exact names in the Coworker box](img3/ms_suggests.png){width=100%}

### Ready to order

| Step | You do | Coworker and ESM |
|---|---|---|
| A special price | *"Make the distance charge at the Regional office sites 5 a month because they are strategic"* (also construction charges: *"Construction charge at Leeds Head Office 5,000"*) | A seller override with its reduction below the catalogue band price and its approval level. After **Apply** ESM prices it on each site's line (a price adjustment for the difference), so the Monthly and One-off columns of the summary and the quote totals follow within a minute (for example Regional office €3,125 a month) |
| Approval | The Approval step suggests *Request quote approval*; **Ask Coworker** (done in one click). Once submitted, the Next box says it waits for the approver | The reasons go with it: more than 10 sites, the monthly total, the overrides. A quote above €10,000 a month needs **bid governance sign-off** before its orders: the approval at Commercial level or above counts as that sign-off (if prices change later, approve again). The approver opens **Approvals**: *Quotes waiting for your approval* shows the level, monthly total, sites, the reasons and each override with its reason; **Approve** or **Reject** with a reason, then **Confirm**: the decision is recorded on the quote straight away (Undo is on the result). Or in words: *"Approve the quote: strategic customer"*. Details › *Sites and planning* shows the approval history |
| Contract | The Contract step suggests *Send the contract: <contact> · email*; **Ask Coworker** (done in one click, Undo withdraws it); when signed, *Record the customer signature* › **Ask Coworker** (one click) | **One contract for all sites** at master level (as on the BT board): the pre-contract PDF lists every site with its site group, products and price; email or SMS, valid for 24 hours; out of date if any site's products change. When it is sent the quote gets its **Customer Order Reference** (*BT-AGT00003102-1*); when it is signed **each site gets a sub-order reference** (*BT-AGT00003102-1-07*) and one order confirmation message goes out |
| Planning | The Next box suggests *Plan installation for sites: the Store group*; **Ask Coworker** (done in one click) | Site contact and phone filled in from the customer's contact and put on each site's quote member; location and access *to confirm* (not written to the sites' Premises) until the customer's documents give them (Order enrichment, next row); dates by remote activation or Openreach appointment. A group counts as planned once each site has its contact and date, and the Next box moves on to the next group; *to confirm* details are still needed before the orders. Each planned site gets its own message: *"Sub-order BT-AGT…-1-07: date booked …"* (the latest five messages per site are kept) |
| Order enrichment | **Details** › *Order and enrichment* › **Read a customer document**: pick the three files together: *ENRICH-UC2-A_Northgate_site_contacts.xlsx* (one row per site), *ENRICH-UC2-A_Northgate_group_standards.xlsx* (one row per **site group**) and *ENRICH-UC2-A_Northgate_network_details.xlsx* (one row per site). Use the quote built from *UC2-A_Northgate_Retail_Group_50_sites.xlsx* | Each row matched to its site by site name, postcode or street; a group row applies to every site in that site group, and a site's own row wins over its group; sites in a group made on the quote (for example Retail Parks after a split) take the rows of the group they came from (Leeds Head Office keeps its own NTE location, VLAN 210 and installation location). Per site: contact and phone, installation location, hazards and access, hours, consent, parking, power; and the **technical order attributes** on the right product line: NTE location and customer handoff on BT Net Access, LAN range and VLAN on BT Net Port, router location on the Managed Router, the monitoring alert contact on the BT Net Managed root. Here 652 changes on 50 sites; ESM writes them in batches of 25 sites (if ESM is still busy with a line, the batch waits a minute and tries again). Review, change or **Leave out** values, **Prepare again with my changes**, then **Apply**; **Undo** after Apply |
| Billing and credit | The Billing and credit step suggests *Complete the checkout*; **Ask Coworker** (done in one click). For separate bills say so: *"Complete the checkout, billing per site group"* (or *per site*) | **One bill** for all sites (default), a **billing account per site group** (at the billing address) or a **billing account per site** (at each site's address), each with its reference (*BA-00003102-FLAG*, *BA-00003102-007*), Direct Debit or invoice; one credit check for the order (director's date of birth from their contact record); approved credit and the signed contract close the opportunity as won. Each site's billing account shows in Details › *Sites and planning* |
| Details | **Details** › *Contract*, *Checkout*, *Sites and planning*, *Order and enrichment* | The contract (sites on it, versions, PDF); billing and credit; each site's sub-order reference and messages; the order reference with every sub-order |
| Order | The Order step suggests *Create the final orders*; **Ask Coworker**, review, **Apply** (orders cannot be undone) | Held until the approval (and bid governance sign-off above €10,000 a month), the signed contract, billing and credit, and every site's planning and details are complete. One master order and **one sub-order per site**: every line of a site, its distance and construction charges included, goes in that site's sub-order. The result stays under the Next box as *Applied · Review* |

![After the override: the Regional office row and the totals follow](img5/ms_override_totals.png){width=100%}

![The approver's screen: Approvals › Quotes waiting for your approval, with the level, reasons and overrides](img3/approvals_quote.png){width=100%}

![Order enrichment for Northgate: three documents, 652 changes on 50 sites, each value with the document (and site group) it came from](img4/ms_enrich_review.png){width=100%}

![Order details: Leeds Head Office opened, its technical attributes on the root and child lines, and Copy to similar sites](img4/ms_site_lines.png){width=100%}

**Copy to similar sites.** On a site's line in Order details, **Copy to similar sites** copies the values you tick to other roots of the same product that have the same children carrying them, child to child (Access to Access, Port to Port). Values that differ per site (LAN range, NTE, router and access point locations) are off unless you tick them. Choose **All sites** or a site group and **Prepare the copy**: it appears under the Next box with how many values and sites; **Apply**, and **Undo** puts the previous values back.

![Copy to similar sites: shared values ticked, the Store group chosen](img4/ms_copy_form.png){width=100%}

![The prepared copy: 80 values on 40 Store sites, waiting for Apply](img4/ms_copy_card.png){width=100%}

![Details › Order and enrichment: the order reference and each site's sub-order, part of it](img3/ms_details_order.png){width=100%}

**Find an order by its reference.** Type an order reference (*BT-AGT00003102-1*, or just *AGT00003102-1*), a site's sub-order reference (*BT-AGT00003102-1-03*) or a product's sub-order reference in the top bar search: it finds the quote, the site, and the order it is part of.

![Searching a sub-order reference: the site and the order it belongs to](img3/search_reference.png){width=100%}

**Approval for multi-site** (assumption): the level follows the largest reason: the reduction below the catalogue (as in use case 1); more than 10 sites or above 10,000 a month needs Commercial.

**Everything recorded.** **Activity** (next to Details) lists the plans, every step ESM applied, each move, split, product, site and configuration change, the overrides, the approval and the undos: what, when and by whom.

```{=openxml}
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```

# 4 More journeys

The journeys below work on every quote; they use the same deal page, More menu and Coworker.

## J1. Start the day: the agents' briefing (ES-1.1, ES-1.2)

**Goal:** open on what needs you, not on a blank list.

1. Open **ESM Deal Pilot (Agent-led)**. The app opens on **Today** (screenshot in 2.2).
2. Read the greeting and the tiles worked out by the Briefing Agent from your quotes:
   - **Quotes needing you**: deals waiting on you.
   - **Access still to check**: sites without a serviceability check (Partial + Fibre counts as not checked).
   - **Locations with no offer**: sites with nothing to sell there yet.
   - **Discounts waiting**: waiting for a decision or to be applied.
   - **Ready to order**: quotes with nothing left open.
3. **Prepared for you** (the list on the left, with counts) groups what the agents prepared by kind, so a long list is easy to scan:
   - **Decisions**: discounts and counter-proposals waiting for you;
   - **Sign-offs**: workflows such as *Bid governance* that need sign-off before ordering;
   - **Customer follow-ups**: for example *Missing site details* to ask the customer;
   - **Site checks**: for example *Site survey*;
   - **Document plans**, **Offers and lines**, **Pricing**, **Sites**, **Orders**, **New deals and versions**, **Other workflows**.
   Each item is named for what it does (the workflow's name, not *Start a workflow*), with the quote, who prepared it and **Review**, **Review plan** or **Decide**.
4. **My quotes** (below, or click a tile): the quotes behind each tile, each with a one-line reason in plain words (for example *6 sites with no offer*), *Ready to order* where nothing is left open, and the monthly total.
5. Click a quote to open it.

**Tip:** the agents prepare work every morning at 05:30. **Prepare my work now** runs it on demand; nothing is applied.

---

## J2. Start a deal: one entry for every deal (ES-2.9, ES-2.1, ES-2.2)

**Goal:** start a quote without knowing which entry point applies, with a workflow that fits the deal's size.

![Start a deal: How big is this deal? and Who is it for?](img3/start_deal.png){width=100%}

1. Click **New deal** in the rail.
2. Choose **How big is this deal?** (optional):
   - **Single site**: one address; plan, add-ons, order; fewest steps.
   - **Small business**: a handful of sites; Groups and approvals only if needed.
   - **Large enterprise**: a site list, RFP or email. This opens the document intake (J4).
3. Type the customer name and click **Work it out**.

![The agent's conclusion: who the deal is for, installed services and open quotes](img3/start_deal_result.png){width=100%}

4. Read the agent's conclusion and why:
   - **New business**: no services installed.
   - **Existing customer**: services installed (expand to see site, product, contract, count, end date).
   - **Renewal**: contracts ending within six months.
   - Several customers match: pick one. None: the customer must be set up first.
5. Open quotes for the customer are listed; click one to continue it instead.
6. Click **Start the quote** (or **Start the renewal quote**). ESM's *Create Enterprise Quote* form opens pre-filled. Click **Create quote**. The new quote opens with its deal path set from your size choice.

**Alternatives:** ask *"Create a quote for Acme on a new opportunity called Acme – branch refresh"* (Coworker prepares a *New quote for Acme* card; click **Apply**), or start from the customer's document (J4).

---

## J3. The deal path: single site, small business, large enterprise

**Goal:** one journey for every deal, showing only the steps this deal needs.

![The deal path on Northgate – Leeds pilot: small business, the skipped steps and why, and the Next box](img3/quote_dealpath.png){width=100%}

On every deal page, the **Deal path** shows the same eight steps (use cases 1 and 2 have their own paths, chapter 3): **Intake, Serviceability, Groups, Configure, Proposals, Negotiate, Approvals, Order**. Steps that do not apply are **skipped automatically, with the reason**:

| Skipped step | When | Reason shown |
|---|---|---|
| Serviceability | every site has its access checked | *no serviceability exceptions* |
| Groups | a single site | *one site, one Group* |
| Negotiate | single site or small business with no discount | *no negotiation unless you ask for a change* |
| Approvals | nothing waits for approval and no discount | *inside policy, no approvals needed* |

1. **Read the path.** Done steps are green with a tick; the current step is navy; each step says what is left (for example *1 site with no offer yet*, *1 waiting for approval*).
2. **Read the Next box** under the path: Coworker's suggestion for the current step. *Ask Coworker* as it is and that exact action is prepared or the question answered (for example *Proposal* on the Proposals step, *Ready to order?* on the Order step); where only you know the answer (the sites, the offer, what the customer asks for), the box is empty with a hint. **Click a step** to see its suggestion; a step without one opens the screen where it is done (Sites, Offers and pricing, Proposals, Approvals, Orders).
3. **Change the workflow.** The type comes from the deal size: one site is a **Single site**, up to 20 sites (a setting) a **Small business**, more a **Large enterprise**. Click the type chip to choose another.

![Choose another workflow from the type chip](img3/dealpath_types.png){width=100%}

4. **When the deal grows** past its type (for example a single site that now has 6 sites), the path says so: *This quote now has 6 sites. The small business workflow adds a site check and Groups, with light approvals.* Choose **Switch to small business** or **Keep the current one**. It never switches on its own.
5. **Steps come back by themselves** when the deal changes. Adding a discount brings back Negotiate and Approvals (7 of 8 steps on the screenshot in J11).

A single site reads as a simple purchase: **Your site → Plans → Add-ons and price → Order**.

**Administration:** the setting **Adaptive Deal Path** switches the path on or off; with it off, the deal page shows no path (the screens stay in More). **Small Business Max Sites** (20) sets the boundary.

---

## J4. From the customer's document to a plan (ES-2.3, ES-2.4, ES-2.15, ES-2.16)

**Goal:** turn an RFP, site list or email into a reviewed plan, then let ESM create the sites, groups and offers in one approved step.

![New quote from a customer document: drop a file or paste an email](img3/doc_intake.png){width=100%}

**Read the document**

1. Click **Documents** in the rail, or on a quote use **From a document** in the header.
2. **Drop the file** (Excel, CSV, PDF, Word) or **paste the text of an email**. For a new quote, enter the customer if the document does not name it.
3. The **Quote Planning Agent** reads it in the background. The Review Plan opens with **Analysing…**, a progress bar and the rows read so far. Large files are read 200 rows at a time, up to 5,000 rows (2,540 rows take about two minutes).

**What the agent does while reading**

- Recognises the columns by their headings (site, street, town, postcode, group or site type, service), in English, French and Dutch.
- For prose (an RFP or email), uses the ESM document engine and keeps the offer each site's own line asks for. A site the customer says must not be quoted is left out.
- Matches sites already on the quote (by name, title, or postcode and street).
- Matches offers by meaning: exact names, abbreviations (*BI Pro*, *Bus.*), plurals, typos (*essentail*) and synonyms. It can match **one or more offers per site** (J6).
- Finds the issues and suggests fixes (J5). Rows that are fine pass straight through.

**Review the plan**

4. The **sticky summary** shows *Read · Need input · On the quote · New sites · Duplicates · Accepted · Created*. Click a tile to filter. The group chips show the sites per group and the offer for each.
5. Rows that need you come **first**. Each row shows the site and address with location confidence, the service asked for and the offer matched with its confidence, up to three suggestions, its status and the reason.
6. **Fix a row in place** by typing in the cell; only edited rows are matched again. Click a suggestion chip to use it. **Add a row** for a site the document missed.
7. Accept or reject rows one by one (✓ / ✗), or **Accept all shown** for the current filter. Rows that still need input are held back.

**Apply and undo**

8. Click **Apply plan** (bottom bar). This approves *this exact version* of the plan; if the plan changed while you reviewed it, you are asked to review it again.
9. The process shows at the top of the plan, with a progress bar. If ESM needs an answer first (for a new quote: *which opportunity is it for?*), the question and its choices show right there: click one, or type a name and **Answer** (an open opportunity with that name is used, otherwise a new one is created).

![The plan being created by ESM: progress, and the question answered in place](img2/plan_process.png){width=100%}

ESM creates, in fixed order: the quote (for a new quote), the **sites per group** (200 per step), then **each offer per group**, each priced by ESM. The steps show *preparing → applying → applied*. A 1,240-row RFP became a quote of 1,102 sites in four groups with eight offers in about two and a half minutes.
10. **Open the quote**. Rows become **Created**. **Undo the plan** removes everything the plan added, in reverse order.

---

## J5. Correct a large site list: "We read the customer's document"

**Goal:** when thousands of rows arrive and most are fine, see only the rows with issues, fix most of them in a few clicks and ask the customer about the rest.

![The Issues cards on a 1,240-row RFP: what needs the customer, and what the agent can fix](img2/review_issues.png){width=100%}

The cards group the rows with issues by kind. Each card shows the number of rows, where it comes from (*sheet*, *email*), and how the agent handles it.

| Issue | What the agent does | Confidence |
|---|---|---|
| **Postcode badly formatted** (*ls14ab*) | Rewrites it in the standard form (*LS1 4AB*) | 98% |
| **Town missing** | Takes the town most rows in the same document give for that postcode district, or the postcode area (*LS → Leeds*) | 85–96% |
| **Town does not match postcode** | Suggests the town of the postcode | about 88% |
| **Service unclear** (typos, abbreviations) | Suggests the catalogue offer it matches by meaning | the match score |
| **Street missing · Postcode missing · Postcode invalid** | Nothing is guessed: needs the customer | — |
| **Service not in catalogue** | Shows the closest catalogue offers; never invents one | — |
| **No service asked for** | A warning: the site can be added now and its offer chosen later | — |
| **Duplicate row** | Rejected automatically | — |

![More cards, Accept all suggestions, the summary tiles and the group chips](img2/review_issues2.png){width=100%}

1. **See the N affected rows** filters the plan to those rows.
2. **Apply N fixes** applies every suggested fix of that kind in one go. The rows are matched again and become ready.
3. **Ask customer about N** downloads the list of those sites with the question for each (*Please send the postcode for this site*) and copies a draft email to paste into your mail, with the list attached.
4. **Accept all suggestions** applies every fix at 85% confidence or more; lower ones stay for you.
5. On any row, **Suggested: … · Apply** applies that row's fix alone. Every fix can still be edited by hand.
6. **Correct a row by hand** when only a person can: filter to the issue (for example **See the 12 affected rows** for *Street missing*), type the missing street or the right postcode straight into the row's field (empty fields are outlined in amber) and leave the field. The agent checks the row again at once: a corrected row becomes a new site and is accepted, and the counts update. In the demo, two missing streets and one invalid postcode (*EH8 5S* → *EH8 5SB*) were corrected this way before the bulk fixes.

![Rows filtered to *Town does not match postcode*: each with its reason (for example "18 of 19 rows in this document give Newcastle for NE4")](img2/review_rows.png){width=100%}

**A document that is not a site request.** If the customer sends something else by mistake (an invoice, a letter), the agent checks the whole document first. When it does not mention connectivity or any service and no row asks for one, a red banner says *This document does not look like a site request*, and every row is held:

- **It is a site request** checks the rows as usual;
- **Reject all rows** makes sure nothing from it is created.

![A document that does not look like a site request: the rows are held until you decide](img3/doc_not_site_request.png){width=100%}

**Example: Northgate, 2,540 rows.** 1,975 clean rows and 60 rows with only formatting differences pass. 260 fixes are applied with three clicks in about 22 seconds. 125 rows are left for the customer (25 missing streets, 45 missing and 35 invalid postcodes, 20 services not in the catalogue). 40 duplicates are rejected. Checked against an answer key, every row's issue and every suggested fix was right.

**How long it takes.** Reading a 1,000-row list takes about a minute (2,540 rows about 2 minutes; up to 5,000 rows). Applying a 1,000-site plan (new quote, 1,000 sites in 4 groups, 8 offers) took about 3½ minutes; the process runs in steps of 200 sites, shows its progress under *Agents at work*, and can be left running.

---

## J6. Sites with one or more offers (ENG-09)

**Goal:** a site, or a group of sites, can take one or more root offers, for example a primary line and a backup.

![A multi-offer site list: every row carries two root offers, BT Net 1G and Business Internet Essential](img3/review_multi.png){width=100%}

1. When a row asks for several services (*"BT Net 1G + Business Internet Essential (backup)"*), the agent matches each part on its own. Notes in brackets such as *(backup)* are ignored. An offer whose own name contains "+" (*Business Internet Essential + Device*) is still read as one offer.
2. The row shows each offer as a pill (*2 root offers at this site*):
   - **×** removes one offer;
   - **+** on a suggestion adds it as another offer;
   - clicking a suggestion replaces the offers with it.
3. In an email or RFP, every catalogue offer written on the site's own line is kept.
4. **Apply plan** creates one ESM step per offer for the same sites or group. On the quote, the group carries both root offers, each priced by ESM.


Subscribers work the same way: mobile lines take a plan offer each (J14), and further offers can be added to their group.

---

## J7. Sites at scale (ES-3.1, ES-3.2, ES-3.4)

**Goal:** add the customer's sites, check them and work on a subset.

![More › Sites: ESM's own site list, with filters and quick views](img3/step_sites.png){width=100%}

1. Open the quote and choose **More › Sites** (shown when the quote has more than one site; a multi-site quote also has the site group summary on its deal page, use case 2).
2. **Add sites** from a file (columns recognised by heading; addresses checked; duplicates skipped) or one by one.
3. Narrow with **Group by**, **Displaying**, search and the filters (*Added*, *Quote group*, *City*, *Address status*, *Access*, *Quoted*, *Offer on quote*); use the quick views (*Copper access*, *Not quoted yet*).
4. **Paste a list** of the customer's own site names to find and select them.
5. Tick sites (or a group): the selection goes with every question, so *"What can these take?"* means these sites. Then **Add products** (J10).

**Tip:** a site counts as checked only when its address is valid and its connection type is known (same rule as the *Access still to check* tile).

---

## J8. Ask Coworker: answers from the quote (ES-5.1, ES-5.2, ES-5.3, ES-5.7)

**Goal:** get an answer in seconds, from ESM data, without navigating.

![Asking Coworker: the answer opens in the middle of the deal page, and the thread keeps the conversation](img3/coworker_answer.png){width=100%}

1. Type in the ask field or click a suggestion. Examples:
   - *"What needs attention on this quote?"* · *"Give me an overview of the quote"*
   - *"Find the Leeds sites"* → *"Which of those can take BT Net 1G?"* ("those" is understood)
   - *"Why is BT Net Managed 543.00 at DC 0004 Leeds?"* → ESM's price steps
   - *"Which sites are on copper?"* (the sites, on the deal page) · *"Is the quote ready to order?"*
   - *"Give me all installed products at this customer"*
2. **The page follows the conversation**: *"Open Northgate – Leeds pilot"* opens the quote; a question about the day goes to Today.
3. **Save to artifact** keeps an answer (J9).

**Rules:** every number comes from ESM; asking never changes the quote; when something is missing the agent asks one short question with real choices.

---

## J9. Catalogue questions, prices, comparisons, what-if and saved answers (J1–J3, ES-5.5, ES-5.8)

1. *"Which offers do we have for business internet?"*: the catalogue answer.
2. *"What is the price of Business Internet Pro for 1 year and 3 years?"*: ESM prices each term.
3. *"Compare Business Internet Essential, Business Internet Pro and Business Internet Enhanced"*: side by side, from ESM's catalogue: pricing, service, contract, included products; **Show differences only**; **Add to the quote** under each offer. On a quote the answer shows in the middle, at the top of the quote.

![Three offers compared side by side, priced by ESM](img3/compare_offers.png){width=100%}

4. On a quote: *"For all Retail Store sites, compare adding Business Internet Enhanced or Business Internet Pro"*: the agent asks which sites, then shows where each can go and the totals; **Add to …** prepares the change.
5. *"What if Business Internet Pro were on a 3 year term?"*: now and after; **Apply this** prepares it; the quote does not change until then.
6. **Save to artifact** → name → **Save**. Listed under *Saved views*; reopening works it out with today's figures. **For all my quotes** makes it available on any quote.

---

## J10. Add products to sites: catalogue and working cart (C3, ES-4.3, ES-4.4, ES-4.7)

![Add products, step 1: choose the location (here one store)](img3/add_products_locations.png){width=100%}

1. Click **Add products** in the quote header (or tick sites or a group in **More › Sites** first). Find the location: search, filters or the quick views, and tick it.
2. The catalogue shows what ESM's eligibility allows for those sites (**Eligible / Not eligible / All**); **Cart Templates** lists approved templates.

![Add products, step 2: only what ESM says is eligible at this location, by catalogue; the preview cart collects several products for the location](img3/add_products_catalogue.png){width=100%}


3. **Add** products; the preview shows what goes where; **Add to working cart**: ESM builds and prices it.
4. In the working cart: **Configure** (rule-driven settings update related ones), see the price build, **Adjust** within your authority.
5. **Review and apply to N locations**: the money before and after; **Apply**: ESM checks eligibility and copies the cart to the quote. **Undo** removes what it added. **Cancel** discards it.

**Several products at one location.** Tick one site, add each product (for example a fibre line, a digital voice line and an anti-spam option) to the same preview cart, then **Add to working cart**. ESM prices them together, with the quote's discounts already included, and one Apply puts all of them on that site.

The catalogue and working cart are a loop, not a step: they open when you add or edit products and close back to the quote.

---

## J11. The agent prepares a change: Apply · Review · Discard · Undo (C6, J5, ES-6.1–6.4)

![A change Coworker prepared and ESM priced, waiting for Apply, Change or Discard, with Why?](img3/prepared_change.png){width=100%}

1. Ask, for example: *"Add Business Internet Pro to Leeds Briggate"*, *"Add BT Net 1G with dual resilience to the Leeds distribution centres"*, *"Create a quote group Leeds stores with these sites"*.
2. The change appears **right under the Next box**, framed as *Just prepared*: what, where and the **money before → after**. The page brings the whole card into view, Apply included.
3. Choose **Apply** (ESM applies it in the background and reads the quote back), **Change** (change it in the working cart first) or **Discard** (nothing was changed).
4. After applying, the card stays in the same place as **Applied · Review · Undo**: **Review** opens what was applied, in place; **Undo** takes it back through ESM. Earlier changes are listed under *Changes waiting for you*.
5. **Activity** (next to Details and Full quote) keeps the history: every change, who, which agent, which surface, applied or undone, and the agents' work on the quote. The Coworker thread on the right is kept for the quote, also after a refresh.
6. **Why?** on the card explains the change in plain words, built from the change's own record:
   - **What was asked**: the request, and where it was prepared;
   - **How ESM worked it out**: each step (the offer found, where it goes, settings, promotion, built and priced in a working cart);
   - **What was checked**: every check, passed or not, and whether it would stop the change or is a warning only;
   - **The money**: the price per site or line times how many, the totals, and how the price is built;
   - **Who can apply it**: the risk and whether the seller can apply it or an approver is needed;
   - **After Apply**: ESM reads the quote back and compares it with the preview; undo stays available.

**Guardrails:** a value the offer does not allow gets no card; the allowed values are offered instead. Applying the same change twice (retry, double click, another surface) never writes twice.

---

## J12. Copy one site's configuration to other sites (ES-6.8)

1. Ask *"Apply the configuration of Leeds Briggate to Boar Lane"* (names, a town, a group or *the selected sites*).
2. The agent reads the offer and settings on the source, checks eligibility on each target; ESM prices the copy. Ineligible sites are listed with the reason.
3. **Apply** or Discard; **Undo** removes what was copied.

---

## J13. Light mode: a simple quote without sites (J4, ES-2b.8, ES-4.5)

1. Create the quote (J2) and ask *"Add Business Internet Pro to the quote"*: ESM prices it on the quote itself.
2. **Apply**. Under **Full quote**, a quote with at most one site opens in the **Simple** layout: products on the left, settings as buttons; **Apply configuration** sets them all and prices once.
3. When the case grows (many locations, SD-WAN), switch to the **Full** layout; nothing is lost. Light mode is limited by the settings *Light Mode Max Sites* (1) and the excluded offers (SD-WAN, Managed WAN).

---

## J14. Mobile fleets by intent (ES-3.6)

1. In **More › Subscribers** (or **More › Sites and subscribers** on a new quote) click **Add mobile lines**, or ask in Coworker, in numbers per plan: *"7 PRO+, 20 Enhanced, 8 PRO"* (optionally with names).
2. The **Fleet Agent** resolves each plan against ESM's catalogue and prepares the lines; nothing is created yet. *PRO+* is never read as *PRO*, and a mobile plan wins over a fixed-line offer with a similar name; if a plan is still ambiguous, the question and its choices show on the Fleet Agent's row.
3. **Apply**: ESM creates the subscriber lines and groups them by plan. The Fleet Agent then prepares each plan on its group, priced by ESM; **Apply** each.
4. **Undo** on the lines removes the lines and their groups.
5. The plans are prepared **one at a time**: the next plan is prepared only after the previous one is applied, so every card is priced on the quote as it is. **Review and apply** on the Fleet Agent's row opens the card.
6. The deal path becomes **Mobile fleet**: Subscribers → Plan groups → Plans → Proposals → Order (no serviceability step: mobile lines have no address).

**More › Subscribers** lists every mobile line with its plan group, the plan ESM priced for the group (price per line), and what order enrichment has filled in (number, SIM or eSIM, porting), with **Ready** or what is missing. Filter by plan group, search, **Export**, **Add mobile lines**.

**What More offers** follows what the quote holds:

| The quote has | In More |
|---|---|
| Sites and mobile lines | **Sites** and **Subscribers**, each with its count |
| Only sites | **Sites** |
| Only mobile lines | **Subscribers** (offers, orders and Path to order speak of subscribers, not sites) |
| Neither | One **Sites and subscribers** start: Add sites, Add mobile lines, or add products to the quote itself |


---

## J15. Offers and pricing: lines, price build, adjustments (C4, ES-4.1, ES-4.2, ES-4.6)

![More › Offers and pricing: every line with its site or group, settings and price](img3/offers_pricing.png){width=100%}

1. Choose **More › Offers and pricing** (or ask *"Show the offer lines and their prices"*): every line with its site or group, settings and price; discounts and price adjustments are below the lines (J19).
2. Search, filter (added, offer, includes, setting, applied to, quote group, price changes), quick views (*With a promotion*, *Manual price adjustments*, *Quote group lines*), **Export**.
3. Click a price to see how it is built: list → promotion → discount → adjustment.
4. Select a line to edit it in the working cart; **Save** reprices it.
5. Adjust a price within your authority; above it, it becomes a discount request (J19).

---

## J16. Full quote, views and Path to order (J6, ES-6.6, ES-8.1)

![Full quote: offers, sites, discounts and workflows, with the layouts](img3/full_quote.png){width=100%}

1. The deal page shows only what changes; **Full quote** shows everything on the quote, with four layouts: **Full** (everything), **Simple** (products and settings), **Pricing** (price build, discounts, approvals) and **Overview** (the big picture). **Details** shows what was entered for each step.
2. **Path to order** is the status next to the quote name, the one place it is shown. The **Validation Agent** re-checks it after every change. Click it to see what **blocks ordering** (red) and what is **worth a look** (amber), each with **Fix**, and what ESM will create (1 master order, N suborders).

![Path to order opened: what blocks ordering, what is worth a look and what ESM will create](img3/path_to_order.png){width=100%}

3. On the deal page, processes running or waiting (document plans → **Review plan**; fleet steps → **Prepare again**) and counter-proposals to answer are shown with the changes waiting. **More › Activity** lists every change on the quote (prepared, applied, undone, by whom and through which surface) and the agents' processes; click a change to open its card.

![More › Activity: every change and process on the quote](img3/activity.png){width=100%}

---

## J17. Proposals: options and the customer view

**Goal:** put options to the customer, priced by ESM, and show them exactly what they will see.

![Proposals in the seller view: each option with ESM's figures and margin; Make another option](img3/proposals.png){width=100%}

1. Choose **More › Proposals** (or ask *"Make a proposal"*). The quote and its versions are shown side by side: monthly and one-time totals, sites, offer lines, discounts, status and, in the seller view, the **margin** worked out from ESM's costs (*not available* only when the catalogue has no cost data). The lowest monthly option is marked.
2. **Make another option** prepares a new version with ESM's own Create Version (J18); nothing is copied until you apply it. Then change it the usual way and compare.
3. **Customer view** shows what the customer sees: margin, internal limits and approver detail are hidden.

![Proposals in the customer view: margin and internal figures hidden](img3/proposals_customer.png){width=100%}

4. **Present this option** marks the chosen option as presented to the customer. **Open and change** opens another option.

---

## J18. New version of a quote (ES-2b.2)

1. On the quote, ask *"Make a new version of this quote"* (in the app or in Coworker), or use **Make another option** in Proposals.
2. The agent prepares ESM's own **Create Version** (the same as *Clone Quote › Create Version* in the Enterprise Sales App) and shows what will be copied; nothing is copied yet.
3. **Apply**: ESM creates the version on the same opportunity, named *quote name.quote number* (for example *Northgate – Leeds pilot.00002256*), and copies sites, groups, lines, discounts and promotions in the background (about 15 seconds). The original stays as it is.
4. **Undo** deletes the new version. To name it: *"Make a new version called Northgate – Leeds pilot (v2)"*.

*Known ESM behaviour:* in the Enterprise Sales App's own Create Version dialog, the version can fail silently when no quote name is passed. ESM Deal Pilot always passes the name.

---

## J19. Discounts, the deal desk and price adjustments (C7, ES-7.1, ES-7.2, ES-7.4, ES-7.5)

**Seller: request a discount**

1. Ask *"The customer wants 8% off monthly on the whole quote because they commit to 36 months"*, or open **More › Offers and pricing** → **Add a discount** (choose an offer for a discount on one product, or leave it for the whole quote).
2. The **Deal Desk Agent** prepares it: what it applies to, what it takes off, whether it needs approval, the reason.
3. **Apply** sends it for approval. **No price changes until it is approved.**

**Approver: decide where you work**

![The deal desk: the discount, what it takes off, margin against the 7% threshold, and the Deal Desk Agent's risk summary](img3/approvals.png){width=100%}

4. The card arrives in **Approvals** (the rail shows how many wait) and in **Slack #deal-desk** (buttons open the exact card).
5. It shows the discount, what it takes off (the amount ESM priced), the **margin before → after against the 7% threshold** (from ESM's costs: for example 15% off BT Net Managed takes €6,367.50 a month off, margin 67.2% → 66.8%), the seller's reason, and an **AI risk summary** (margin, authority, precedent, competition). The recommendation is advisory; you decide.
6. **Approve** (comment optional), **Reject** (reason required) or **Counter-propose** (for example 5% with a reason). Recorded against this exact discount in ESM's approval history.

**Seller: counter-proposal and apply**

7. A counter-proposal appears on the deal page, with the changes waiting: **Accept** (the Deal Desk Agent prepares the agreed discount; the approver sees *Matches your counter-proposal*) or **Decline**.
8. Once approved: **Offers and pricing › Apply all approved (N)**, one ESM step per approved discount; ESM reprices the quote.

**Several discounts, price adjustments and removing them in bulk**

A quote can carry several discounts, each on **one-time** or **recurring** charges, and any number of manual **price adjustments** on individual lines. Open **More › Offers and pricing**: the discounts and adjustments section counts both by charge (and how many discounts wait for approval or are approved but not applied).

![Discounts and price adjustments under Offers and pricing: each with its charge, tick to select, Remove selected / all / all one-time / all recurring, Add a price adjustment, Add a discount](img3/pricing_panel.png){width=100%}

| You want to | Do this |
|---|---|
| Add a discount on one-time **and** recurring charges | **Add a discount** → choose *One-time and recurring*, the value, the offer (or the whole quote) and the reason → **Prepare**. Or ask *"4% off one-time and recurring because…"*. Two discounts are prepared (*4% off recurring*, *4% off one-time*); **Apply** sends each for approval when above your authority |
| Apply every approved discount at once | **Apply all approved (N)**: one step per discount; ESM reprices |
| Adjust the price of specific lines | **Add a price adjustment** → offer, *One-time*, *Recurring* or both, percent, amount or new price, and optionally *Only at sites* → **Prepare** → **Apply** |
| Remove some adjustments | Tick them → **Remove selected (N)** → **Apply** |
| Remove many adjustments in one go | **Select all** or **Remove all**, **Remove all one-time**, **Remove all recurring**; or ask *"remove all one-time price adjustments"*. Up to 200 are removed in one change; more run as a process in steps of 200 |
| Remove discounts | Tick them → **Remove selected**, or **Remove all / all one-time / all recurring**; or ask *"delete all discounts"* |
| Put them back | **Undo** on the applied change restores every removed adjustment or discount through ESM |

Every action is prepared first and priced by ESM; nothing changes until you apply it.

---

## J20. Orders (C8, ES-8.2, ES-8.3)

![More › Orders](img3/orders.png){width=100%}

On the deal path, the **Order** step suggests *Create the final orders* once everything is ready: **Ask Coworker**, review what ESM will create, **Apply**. Every line of a site, its charges included, goes in that site's sub-order. Quotes above €10,000 a month need bid governance sign-off first: an approval at Commercial level or above. The detailed screen:

1. Choose **More › Orders** (or ask *"What is left before ordering?"*).
2. **Create Final Orders**: the panel checks readiness and shows what ESM will create (one primary order and a suborder per location).
3. **Create N orders**; the view shows the primary order with its suborders.
4. **Submit N ready** submits every ready suborder, or select one and **Submit order**. *In this org (ESM release 264) submitting to fulfilment is not available: ESM's submit needs fields of the newer release. The deal path says so on the Order step once the orders are created.*

Once orders exist, the quote can no longer be changed.

---

## J21. Order enrichment from the customer's documents (ES-8.4)

The customer often sends the order details in their own documents: a site survey, a list of site contacts, an access survey, a porting form. Coworker reads them, matches each row to a site and prepares the change; nothing is saved before you apply it.

**Desk sale and multi-site quotes**

1. Click **Details** › *Order and enrichment*, then **Read a customer document** (Excel or CSV). Pick several files at once, or add them one by one with **Add another document**; remove one with its **×**.
2. Each row is matched to a site by site name, postcode or street (a desk sale's one site needs no site column). The columns are recognised by their headings: site contact, contact phone, installation location (floor, room), hazards and access, access hours, landlord consent, parking, power near the hub, hub delivery address, keep or new number, number to keep, current provider, directory.
3. The review table shows per site and detail: **On the quote now**, **Proposed** (editable), **From** (the document, or *changed by the seller*). Rows not matched to a site are listed and not applied; columns not used are named; where two documents disagree, the later one is proposed and the other value shown.
4. Change a value in place or tick **Leave out**, then **Prepare again with my changes** (or **Cancel my changes**). **Apply** saves each detail on the ESM record it belongs to (below); **Discard** drops the whole change. After Apply, **Undo** puts the previous values back.

| Use case | Sample documents (demo data) | What they fill in |
|---|---|---|
| Use case 1 (Kirkgate Bakery) | *ENRICH-UC1_Kirkgate_site_survey.xlsx*, *ENRICH-UC1_Kirkgate_number_porting.xlsx* | Site contact, hazards, floor and room, AiR; number to keep, current provider, directory |
| Use case 2A (Northgate, 50 sites) | *ENRICH-UC2-A_Northgate_site_contacts.xlsx*, *…_group_standards.xlsx*, *…_network_details.xlsx* | Contact, phone and installation location per site; per site group: access, hours, parking, power, hazards, NTE location, customer handoff, VLAN, router location, alert contact; per site: LAN range, and Leeds Head Office's own NTE, VLAN and access point location |
| Use case 2B (Northgate, 3 new stores) | *ENRICH-UC2-B_Northgate_…* (same three files) | The same details for the three new stores |
| Use case 2C (Aire Valley Dental, 8 sites) | *ENRICH-UC2-C_Aire_Valley_Dental_…* | Practice, head office and laboratory standards; the head office's own overrides |
| Use case 2D (Pennine Leisure, 12 sites with errors) | *ENRICH-UC2-D_Pennine_Leisure_…* | Club, head office and warehouse standards; the sites the plan could not create are listed as *not matched* |

**Where each detail is kept in ESM**

| Detail | ESM record | Reaches the order |
|---|---|---|
| Installation location, hazards and access, access hours, landlord consent, parking, power near the hub | The site's **Premises** (created from the site's address when the site has none) | The order member links the same Premises |
| Site contact | The site's quote member (first and last name) and a **Contact** on the customer's account (an existing contact with the same name is used, not duplicated) | ESM copies the quote member to the order member |
| Hub delivery | Desk sale: the quote's shipping address. Multi-site: the site Premises' delivery address | Copied with the quote, or through the Premises |
| Keep or new number, number to keep, current provider, directory listing | Non-priced **BT Number Porting** attributes on the Digital Voice root line (no repricing, the contract stays valid) | ESM copies the line attributes to the order line |
| NTE location, customer handoff | Non-priced **BT Net Order Details** attributes on the **BT Net Access** child line (single BT Net offers: on the offer line) | Order line |
| Customer LAN range, VLAN ID | **BT Net Order Details** on the **BT Net Port** child line (single offers: the offer line) | Order line |
| Router location; Wi-Fi access point location | On the **Managed Router** and **Managed Wi-Fi** child lines | Order line |
| Monitoring alert contact | On the **BT Net Managed** root line | Order line |

The checkout (use case 1) and the installation planning (use case 2) put their details on the same records; a value still *to confirm* with the site is not written. Saving is all or nothing: if ESM refuses one detail, none is saved. **Undo** puts the previous values back on each record. Do the enrichment before **Create the orders**, so every detail goes with the orders.

**Copy to similar sites.** On any root line in Order details, **Copy to similar sites** copies the ticked values to other roots of the same product with the same children (use case 2). Shared values (customer handoff, VLAN, alert contact, directory) are ticked by default; per-site values are not.

**Seeing the details: Order details.** Under the enrichment, **Order details** reads them back from ESM, in three parts: **Site** (Premises and site contact), **Product lines** (the order attributes on each line) and **Order** (delivery address; once the orders exist, the orders and their lines). Each value shows where it is kept; what is missing says *not given yet*. On a multi-site quote each site shows **Ready** or what is missing; click a site to open its details, or tick **Only sites missing details**. The same details are on ESM's own pages: the Premises and Contact records, the line's attributes in the cart's configuration (category *BT Number Porting*), and after ordering the order member and order line.

**Mobile fleets**

1. In **More › Orders** (or **Details › Order and enrichment** on a mobile quote), click **Read a customer file** (porting form or SIM list).
2. Each line is matched to its subscriber and pre-filled: billing id, request date, number type (porting, easy number, operator-defined, prepaid migration), MSISDN, SIM or eSIM, donor operator.
3. Missing fields are flagged per line (the donor operator only for lines being ported); **Only lines with missing fields** shows just those. eSIM lines are marked *eSIM requested*.
4. Complete cells in place and **Save**; numbers are written to the subscribers. **Copy customer link** sends the customer a link for what is missing.

---

## J22. Artifacts built on a quote (J7)

1. On a quote, **⋯ › Design an artifact**; or open **Library › Artifacts** and start a new one.
2. Add widgets (**+**) or describe one (*"which sites are on copper?"*).
3. Name it and **Save artifact**; **For all my quotes** opens it on any quote; **Share** with people or groups (they see it with their own access).

---

## J23. Agentforce Coworker in Lightning, Slack and other assistants

![Agentforce Coworker in Lightning with the ESM Deal Pilot skill: a 5% discount prepared and priced by ESM, nothing applied](img2/coworker_lightning.png){width=100%}

- **In ESM Deal Pilot:** **Ask Coworker** in the top bar (**⌘K**) opens the Coworker panel; answers about the quote show in the middle of the deal page, changes appear under the Next box; type **@** to pick a site, site group or offer by name.
- **Agentforce Coworker** (the **Ask** button in the Lightning header): open a new chat, choose the **ESM Deal Pilot** skill and ask, for example, *"Prepare a 5% discount on Northgate – Leeds pilot"* or *"What needs my attention today?"*. The skill hands ESM requests to the **ESM Harness Assistant**, which uses the same capabilities and guardrails as the app (prepare first, priced by ESM, nothing applied without you). Answers end with the link to review the work.
- **Slack:** deal-desk approval cards and decisions post to **#deal-desk**; buttons open the exact card.
- **External assistants:** the **ESM Deal Pilot** tool server exposes 15 governed tools: today, find_capabilities, ask, prepare_change, apply_change, undo_change, discard_change, start_deal, plan_from_document, plan, add_mobile_lines, deal_desk, ready_to_order, and the read-only desk_sale and site_groups (ESM Reimagined). Everything runs as the person.

---

## J24. Administration (ES-10.1, ES-10.5, ES-10.7)

- **Enable a user:** assign **ESM Deal Pilot User**; administrators also **ESM Deal Pilot Admin**.
- **Settings** (custom metadata *ESM NX Setting · Default*):

| Setting | Default | Effect |
|---|---|---|
| Adaptive Deal Path | on | Shows the deal path (J3) |
| Small Business Max Sites | 20 | Boundary between small business and large enterprise |
| Light Mode Max Sites · excluded words | 1 · SD-WAN, Managed WAN | Light mode limits (J13) |
| Margin threshold · seller authority | 7% · 5% | Deal desk (J19) |
| Page size · max document rows | 50 · 5,000 | Review plan paging and document size |
| Slack channel · Today tiles · task budget | #deal-desk · 5 tiles · 40 calls | Notifications, briefing, limits |

- **Capability registry:** every capability the agents may use is a versioned contract; an unregistered capability is refused.
- **Assistant links:** the harness link setting decides which app "Open the quote" links open. For the demo it points to ESM Deal Pilot; clear it to return links to the ESM Agentic Workspace.

# 5 Troubleshooting and FAQ

| Question or symptom | Answer |
|---|---|
| A change card asks a question instead of showing a price | The request was ambiguous or used a value the offer does not allow. Answer with one of the choices given. |
| "Nothing changed" after I asked for something | Asking never changes the quote. A change waits under the Next box until you **Apply** it. |
| A document plan shows rows as *Needs input* | See the Issues cards (J5): apply the suggested fixes or ask the customer. Rows that need input are never applied. |
| A site I need has no offer after Apply | The row had *No service asked for* (a warning). Choose its offer in Offers Summary or add products (J10). |
| The plan says it changed since I reviewed it | Someone edited the plan; review it again and Apply the new version. |
| Coworker in Lightning answers from general CRM data | Open a new chat and choose the **ESM Deal Pilot** skill before asking. |
| Coworker says "Something went wrong" | Coworker does not answer in a *Logged in as* session; sign in as yourself. |
| A discount is applied but the price did not change | It is waiting for approval (J19); the price changes when it is approved and applied. |
| A new version did not appear in the Enterprise Sales App | Use *"Make a new version of this quote"* in ESM Deal Pilot (J18); the native dialog can fail silently without a name. |
| Undo is not offered | Undo applies to changes made through ESM Deal Pilot or the harness; orders cannot be undone once created. |
| Where did the tabs go? | Open them from **More** (Offers and pricing, Proposals, Orders, Activity, Sites, Subscribers), ask Coworker (the answer opens on the deal page), or click **Details** / **Full quote** (2.3). |
| The Next box is empty | Only you know the answer for this step (an address, what the customer wants): type it, as the hint shows. |
| I edited the Next box suggestion | Then Coworker reads your words instead of the exact action; the change is still prepared for you to apply. |
| A step was prepared again by itself | ESM was still finishing the previous step in the background; the step waited and was prepared again automatically. |
| A planned site group shows *Installation location and access to confirm with the site* | Planning fills location and access as *to confirm*; the group counts as planned and the Next box moves on to the next group. Before the orders, read the customer's documents (Details › Order and enrichment, J21), or say it: *"Plan installation for … installation location …"*. |
| The Next box suggested planning the same group again | Fixed: a group whose sites have their contact and date is planned, even with location and access still *to confirm*. |
| Do I upload a document at checkout? | No. The checkout is prepared from the quote and the contact record; say what differs. Customer documents with order details are read in Details › *Order and enrichment* (J21). |
| An enrichment row says *not matched to a site* | The row's site name, postcode or street matches no site (or more than one) on the quote. Correct it in the document and read it again, or type the value in the review table for the right site. |
| Submit orders is not offered | In this org (ESM release 264) ESM cannot submit orders to fulfilment; the Order step says so once the orders are created. |
| The bar at the top says *A newer version of ESM Deal Pilot is available* | The app was updated while the page was open. Click **Reload** so you work on the latest version. |
| The **Existing services** step is not ticked | It is optional: it brings the customer's installed services into the quote only to upgrade or re-sign them (use case 2, store upgrades). A new-sites deal does not need it, and it never holds up the path. |
| My site list has 50 sites but the quote has 49 | A row still needing input when the plan was applied is not created (the bar shows *need input*). Fix or accept it and apply the plan again: only the missing site is added. A town inside a postcode area (Castleford in WF10) is no longer flagged. |
| I split or renamed a site group and its sites got nothing from the group standards document | The document names the customer's groups (Store, Regional office, Warehouse). Sites in a group made on the quote (Retail Parks, Flagships) take the rows of the group they had in the customer's list; the review says so (*site group Store, which Retail Parks came from*). A group the document does name always wins. |
| Rows for sites I removed show as *not matched* | They say *in the customer's list, but removed from this quote*; nothing is applied for them. |
| Enrichment says *ESM is busy with these lines; trying again shortly* | ESM was still pricing the quote in the background; the batch waits a minute and carries on by itself. Nothing is half-written. |
| Why does a step say *ESM is preparing it* and another *ESM is pricing it*? | Only steps that change prices (basket, offers, settings, discounts, overrides, removals) are priced; sites, groups, enrichment, approvals, the contract and checkout are prepared. |
| Do I need to scroll to apply a change? | No. What you ask for appears right under the Next box, with Apply; after Apply, Review and Undo stay there. |
| Where is the agents' activity? | **Activity**, next to Details and Full quote: every change on the quote and the agents' work, kept after a refresh. |
| *Bid governance sign-off is needed first* when creating the orders | The quote is above €10,000 a month: request the quote approval (Approval step) and approve it at Commercial level or above; if prices changed since, approve again. |
| A sub-order has only construction charges | Fixed: each site's lines, charges included, go in that site's sub-order. Create the orders again on a quote made before the fix. |
| Moving a site did not change its price | Correct: a site group is a label; each site keeps its own lines and price (use case 2). |
| A change says it needs approval | A seller override or discount is below the catalogue price beyond your level: *"Request approval for this quote"* (or the Approval step's suggestion). |

# 6 Mapping to the PRD, the source guides and ESM Reimagined

| Source journey / story | Where |
|---|---|
| Agentic Workspace J1 simple questions · J2 comparisons · J3 keep an answer | J8, J9 |
| J4 a simple quote, no sites | J13 |
| J5 a quote with sites (document, add offer, working cart) | J4, J5, J10, J11 |
| J6 questions about a quote, views | J8, J16 |
| J7 an artifact built on a quote | J22 |
| Coworker C1 start a quote · C2 add sites · C3 add products | J2, J4, J7, J10 |
| C4 review the quote · C5 ask the coworker · C6 the coworker prepares a change | J15, J8, J11 |
| C7 discounts and approval · C8 orders | J19, J20 |
| ES-1.1, 1.2 · ES-2.1, 2.2, 2.3, 2.4, 2.9, 2.15, 2.16 | J1, J2, J4, J5 |
| ES-2b.1, 2b.2, 2b.3, 2b.8 (non-linear editing, versions, what-if, light mode) | J9, J11, J13, J18 |
| ES-3.1, 3.2, 3.4, 3.6 | J7, J14 |
| ES-4.1–4.4, 4.6, 4.7 | J10, J15 |
| ES-5.1–5.3, 5.5, 5.7, 5.8 | J8, J9 |
| ES-6.1–6.4, 6.6, 6.8 | J11, J12, J16 |
| ES-7.1, 7.2, 7.4, 7.5 | J19 |
| ES-8.1, 8.2, 8.3, 8.4 | J16, J20, J21 |
| ES-10.1, 10.2, 10.5, 10.7 | J24 |
| B2B journey mockup: single starting journey (single site, small business, large enterprise), intake issue cards, proposals with a customer view | J2, J3, J5, J17 |
| Engineering concern ENG-09: one or more root offers per location or subscriber | J6 |
| ENG-06 a document that is not a site request | J5 |
| Several discounts on one-time and recurring charges; price adjustments on chosen lines; bulk removal of adjustments and discounts | J19 |
| ENG-24 scale (1,000-site plan) | J5 |
| ESM Reimagined use case 1: desk sale (broadband and Digital Voice, meal deal, contract, checkout with AiR, order references, approval levels) | Use case 1 |
| ESM Reimagined use case 2: multi-site (site groups, a price per site by distance band, sites and products in and out of groups, splitting groups, forwards and backwards, planning, approval) | Use case 2 |
| Declutter: one deal page, details on demand, More | 2.3 |
| Typing reduced: suggestions, selection actions, prefill, @-names | 2.4 |

# 7 Glossary

| Term | Meaning |
|---|---|
| **Agent** | A specialist that prepares work (Briefing, Quote Planning, Fleet, Deal Desk, Validation, Order Readiness, Start a deal). Agents never apply on their own. |
| **Prepared change** | A change priced by ESM and waiting for you to Apply, Review or Discard. |
| **Apply · Undo** | Apply writes the change through ESM and reads it back; Undo reverses it through ESM. |
| **Deal path** | The steps of this deal, adapted to it: desk sale, multi-site, or the eight-step journey (J3). |
| **Deal page** | The one page of a quote: deal path, Next box, changes waiting; Details, Full quote and More on demand (2.3). |
| **Next box** | Coworker's suggestion for the current step; asked unchanged, that exact action is prepared (2.3). |
| **Site group** | BT's label on each site: sites managed together, each with its own lines and price (use case 2). |
| **ESM quote group** | ESM's group of members sharing one root line, same settings and price (use case 2). |
| **Seller override** | A price below the catalogue set by the seller with a reason; its reduction decides the approval level. |
| **AiR** | Installation requirements: access hours, consent, parking, power, floor and room (use case 1). |
| **Contract ID · Customer Order Reference** | AGT + quote number + version · BT + Contract ID, on the quote and searchable (use cases 1 and 2). |
| **Sub-order reference** | Order reference + "-NN": one per site (multi-site) or per product (desk sale), given when the contract is signed; searchable. |
| **Winback · working line takeover** | A customer coming from another provider (switching check) · taking over a working line at the address with no engineer visit (use case 1). |
| **Distance band** | A, B or C by distance to the exchange; prices the network part of each site (use case 2). |
| **Plan / Review plan** | What the Quote Planning Agent read from a customer document, reviewed before anything is created (J4). |
| **Issue card · suggested fix · confidence** | A kind of problem found in the document, the fix the agent suggests and how sure it is (J5). |
| **Root offer** | A top-level offer on a site, subscriber or group; a site can have one or more (J6). |
| **Path to order** | What still blocks or deserves a look before ordering, re-checked after every change (J16). |
| **Version / option** | A copy of the quote made by ESM's Create Version, used as a proposal option (J17, J18). |
| **Exact version** | Approvals (plans, discounts) are recorded against the exact version you saw. |
