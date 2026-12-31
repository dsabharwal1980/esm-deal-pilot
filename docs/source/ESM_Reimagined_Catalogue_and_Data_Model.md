---
title: "ESM Reimagined: Catalogue and Data Model"
subtitle: "The BT products in ESM, their commercial and technical attributes, and where every deal and order detail is kept · esm264 · December 2026"
---

# Contents

1 Scope · 2 The catalogue · 3 Attributes: commercial and technical · 4 Where each detail is kept · 5 From quote to order · 6 Objects and fields added · 7 Rules and assumptions

# 1 Scope

This document describes the product catalogue used by ESM Reimagined (use case 1, desk sale; use case 2, multi-site) in the ESM org esm264, and the data model behind it: which ESM record holds each detail of a deal and of its orders, and the few objects and fields ESM Deal Pilot adds. Everything is read from the org and the deployed metadata; product structure, prices and rules live in the catalogue (EPC), not in code.

# 2 The catalogue

The catalogue holds **27 BT offers** and their components, priced from the **B2B Pricelist**. Offers are sold; components (products) sit under an offer as child lines.

| Family | Offers |
|---|---|
| BT Net | BT Net 100M, BT Net 10G, BT Net 1G, BT Net 1G Resilient, Additional IP Range, BT Net Managed |
| Broadband | Full Fibre 150 Enhanced, Full Fibre 150 Essential, Full Fibre 150 Pro, Full Fibre 1.6G Enhanced, Full Fibre 1.6G Essential, Full Fibre 1.6G Pro, Full Fibre 300 Enhanced, Full Fibre 300 Essential, Full Fibre 300 Pro, Full Fibre 500 Enhanced, Full Fibre 500 Essential, Full Fibre 500 Pro, Standard Fibre 76 Enhanced, Standard Fibre 76 Essential, Standard Fibre 76 Pro, Full Fibre 900 Enhanced, Full Fibre 900 Essential, Full Fibre 900 Pro |
| Digital Voice | Digital Voice Essential, Digital Voice Premium, Digital Voice Standard |

## 2.1 Broadband (use case 1)

Every Full Fibre and Standard Fibre offer has the same structure: the hub, installation and care level always included, the rest optional. Example: Full Fibre 500 Essential.

| Product | In the offer | Attributes |
|---|---|---|
| **Full Fibre 500 Essential** (`BT_BB_500_ESSENTIAL`) | root offer | Broadband plan, Contract term, Download speed, Inclusive extras, Technology type |
| &nbsp;&nbsp;└ Business Smart Hub (`BT_BB_ADD_HUB`) | always 1 | Hub model |
| &nbsp;&nbsp;└ Broadband Installation (`BT_BB_ADD_INSTALL`) | always 1 | Install type |
| &nbsp;&nbsp;└ Care Level (`BT_BB_ADD_CARE`) | always 1 | Care level |
| &nbsp;&nbsp;└ Static IP Address (`BT_BB_ADD_STATICIP`) | optional, up to 1 | — |
| &nbsp;&nbsp;└ Hybrid Backup (`BT_BB_ADD_HYBRID`) | optional, up to 1 | — |
| &nbsp;&nbsp;└ Complete WiFi (`BT_BB_ADD_CWIFI`) | optional, up to 1 | — |
| &nbsp;&nbsp;└ Complete WiFi Plus (`BT_BB_ADD_CWIFIPLUS`) | optional, up to 1 | — |
| &nbsp;&nbsp;└ WiFi Security Controls (`BT_BB_ADD_WIFISEC`) | optional, up to 1 | — |
| &nbsp;&nbsp;└ Expert Setup (`BT_BB_ADD_EXPERT`) | optional, up to 1 | Expert Setup duration |

## 2.2 Digital Voice (use case 1)

Example: Digital Voice Standard. The number porting attributes sit on the offer (root) line.

| Product | In the offer | Attributes |
|---|---|---|
| **Digital Voice Standard** (`BT_DV_STANDARD`) | root offer | Calling plan, Current provider, Directory listing, Keep or new number, Max users, Number to keep, Type of package |
| &nbsp;&nbsp;└ Voice User Licence (`BT_DV_ADD_USER`) | 1 to 99 | — |
| &nbsp;&nbsp;└ Golden Number (`BT_DV_ADD_GOLDEN`) | optional, up to 10 | Number class |
| &nbsp;&nbsp;└ Desk Handset (`BT_DV_ADD_HANDSET`) | optional, up to 50 | Handset model |
| &nbsp;&nbsp;└ Headset (`BT_DV_ADD_HEADSET`) | optional, up to 50 | Headset model |
| &nbsp;&nbsp;└ Resilient Engineer Set-up (`BT_DV_ADD_RES`) | optional, up to 1 | — |

## 2.3 BT Net Managed (use case 2)

The managed network sold per site. The **Network Distance Charge** is always present and priced by distance band (A, B, C) from the site's distance to the exchange; the **Excess Construction Charge** is added only when new build is needed, priced by construction band. An offer counts as priced by distance because its structure holds the distance charge. Prices in the attribute pricing matrix: distance band A +€0, B +€10, C +€25 a month; construction band up to 200 m €1,200, 200 m to 1 km €3,500, over 1 km €8,000 one-off. A seller override of either charge (for example the distance charge at the Regional office sites at €5 a month) keeps the band and adds an ESM price adjustment for the difference on that site's line, so ESM's totals show the agreed price; the approval counts the reduction below the catalogue band price. Offers without the distance charge (BT Net 1G) are not priced by distance.

| Product | In the offer | Attributes |
|---|---|---|
| **BT Net Managed** (`BT_NET_MANAGED`) | root offer | Billing frequency, Contract term, Monitoring alert contact (email), Service level, Service resilience |
| &nbsp;&nbsp;└ BT Net Access (`BT_NET_MN_ACCESS`) | always 1 | Access bandwidth, Access type, Carrier, Customer handoff, Install lead time, NTE location (room, rack) |
| &nbsp;&nbsp;└ Network Distance Charge (`BT_NET_DIST_CHARGE`) | always 1 | Distance band |
| &nbsp;&nbsp;└ Excess Construction Charge (`BT_NET_ECC`) | optional, up to 1 | Construction band |
| &nbsp;&nbsp;└ BT Net Port (`BT_NET_MN_PORT`) | always 1 | Customer LAN range, DDoS protection, IP address block, Port bandwidth, Routing, VLAN ID |
| &nbsp;&nbsp;└ Managed Router (`BT_NET_MN_ROUTER`) | always 1 | Mounting, Power supply, Router location, Router model, Router vendor |
| &nbsp;&nbsp;└ Backup 4G Router (`BT_NET_MN_BACKUP4G`) | optional, up to 1 | Backup data plan, Mobile network |
| &nbsp;&nbsp;└ Static IP Pack (`BT_NET_MN_IPPACK`) | optional, up to 1 | Block size |
| &nbsp;&nbsp;└ Managed Wi-Fi (`BT_NET_MN_WIFI`) | optional, up to 10 | Access point location (floor, area), Access point model |
| &nbsp;&nbsp;└ Security Monitoring (`BT_NET_MN_SECMON`) | optional, up to 1 | Monitoring level |
| &nbsp;&nbsp;└ Cloud Connect (`BT_NET_MN_CLOUD`) | optional, up to 1 | Cloud provider |
| &nbsp;&nbsp;└ Priority Support (`BT_NET_MN_SUPPORT`) | optional, up to 1 | Response time |

## 2.4 Single BT Net offers

BT Net 100M (`BT_NET_100M`), BT Net 1G (`BT_NET_1G`), BT Net 1G Resilient (`BT_NET_1G_RES`), BT Net 10G (`BT_NET_10G`): one line each, without children; their technical order attributes sit on the offer line itself.

| Offer | Attributes |
|---|---|
| BT Net 100M | Access speed, Customer LAN range, Customer handoff, NTE location (room, rack), Port speed, Resilience, VLAN ID |
| BT Net 1G | Access speed, Customer LAN range, Customer handoff, NTE location (room, rack), Port speed, Resilience, VLAN ID |
| BT Net 1G Resilient | Access speed, Customer LAN range, Customer handoff, NTE location (room, rack), Port speed, Resilience, VLAN ID |
| BT Net 10G | Access speed, Customer LAN range, Customer handoff, NTE location (room, rack), Port speed, Resilience, VLAN ID |

## 2.5 Promotions and price rules

| Rule | Where it lives | Notes |
|---|---|---|
| Meal deal: broadband plus Digital Voice, 20% off both for 12 months | Catalogue promotions, two versions: *combinable* (with the Full Fibre launch offer) and *exclusive* | Chosen in the basket sentence (*combinable meal deal*) |
| Full Fibre launch offer | Catalogue promotion | Kept with the combinable meal deal |
| Distance band A, B, C | Attribute pricing matrix of the Network Distance Charge (attribute *Distance band*) | Set per site from the distance check (simulated BT service) |
| Construction band | Attribute pricing matrix of the Excess Construction Charge | Only where new build is needed |
| Seller overrides (meal deal %, distance or construction charge) | ESM price adjustments on the line | Reduction below the catalogue drives the approval level |

# 3 Attributes: commercial and technical

Attributes are grouped in categories. **Commercial** attributes configure what is sold and can change the price (ESM reprices when they change). **Technical order attributes** are not priced: they carry what fulfilment needs, are filled in from the customer's documents (order enrichment), and do not reprice the quote or invalidate a signed contract. Both are held on the line (quote line item, then order line) in ESM's attribute values.

| Category | Kind | Attributes | On products |
|---|---|---|---|
| BT Broadband Add-on Details | Commercial | Care level, Expert Setup duration, Hub model, Install type | Care Level, Expert Setup, Business Smart Hub, Broadband Installation |
| BT Broadband Details | Commercial | Broadband plan, Contract term, Download speed, Inclusive extras, Technology type | Full Fibre 150 Enhanced, Full Fibre 150 Essential, Full Fibre 150 Pro, Full Fibre 1.6G Enhanced, Full Fibre 1.6G Essential, Full Fibre 1.6G Pro and 12 more |
| BT Managed Network Details | Commercial | Access bandwidth, Access point model, Access type, Backup data plan, Billing frequency, Block size, Carrier, Cloud provider, Contract term, DDoS protection, Feed type, IP address block, Install lead time, Licence term, Licence tier, Mobile network, Monitoring level, Mounting, Port bandwidth, Power supply, Response time, Router model, Router vendor, Routing, Security add-on, Service level, Service resilience | Additional IP Range, BT Net Managed, BT Net Access, Backup 4G Router, Cloud Connect, Static IP Pack and 7 more |
| BT Net Details | Commercial | Access speed, Port speed, Resilience | BT Net 100M, BT Net 10G, BT Net 1G, BT Net 1G Resilient |
| BT Net Site Pricing | Commercial (prices the site) | Construction band, Distance band | Network Distance Charge, Excess Construction Charge |
| BT Voice Add-on Details | Commercial | Handset model, Headset model, Number class | Golden Number, Desk Handset, Headset |
| BT Voice Details | Commercial | Calling plan, Max users, Type of package | Digital Voice Essential, Digital Voice Premium, Digital Voice Standard |
| BT Net Order Details | Technical (not priced) | Access point location (floor, area), Customer LAN range, Customer handoff, Monitoring alert contact (email), NTE location (room, rack), Router location, VLAN ID | BT Net 100M, BT Net 10G, BT Net 1G, BT Net 1G Resilient, BT Net Managed, BT Net Access and 3 more |
| BT Number Porting | Technical (not priced) | Current provider, Directory listing, Keep or new number, Number to keep | Digital Voice Standard |

## 3.1 Technical order attributes: where each one sits

Placed on the line that the detail is about, at root or child level, so that the order line for that component carries it.

| Attribute | Code | Category | Sits on | Level | Copied to similar sites by default |
|---|---|---|---|---|---|
| Current provider | `BT_ATTR_DONOR` | BT Number Porting | Digital Voice Standard | root | no (differs per site) |
| Directory listing | `BT_ATTR_DIRECTORY` | BT Number Porting | Digital Voice Standard | root | yes |
| Keep or new number | `BT_ATTR_NUMBER_CHOICE` | BT Number Porting | Digital Voice Standard | root | no (differs per site) |
| Number to keep | `BT_ATTR_PORT_NUMBER` | BT Number Porting | Digital Voice Standard | root | no (differs per site) |
| Access point location (floor, area) | `BT_ATTR_AP_LOCATION` | BT Net Order Details | Managed Wi-Fi | child | no (differs per site) |
| Customer LAN range | `BT_ATTR_LAN_RANGE` | BT Net Order Details | BT Net 100M, BT Net 10G, BT Net 1G, BT Net 1G Resilient, BT Net Port | child; root on single offers | no (differs per site) |
| Customer handoff | `BT_ATTR_CUST_INTERFACE` | BT Net Order Details | BT Net 100M, BT Net 10G, BT Net 1G, BT Net 1G Resilient, BT Net Access | child; root on single offers | yes |
| Monitoring alert contact (email) | `BT_ATTR_ALERT_CONTACT` | BT Net Order Details | BT Net Managed | root | yes |
| NTE location (room, rack) | `BT_ATTR_NTE_LOCATION` | BT Net Order Details | BT Net 100M, BT Net 10G, BT Net 1G, BT Net 1G Resilient, BT Net Access | child; root on single offers | no (differs per site) |
| Router location | `BT_ATTR_ROUTER_LOCATION` | BT Net Order Details | Managed Router | child | no (differs per site) |
| VLAN ID | `BT_ATTR_VLAN_ID` | BT Net Order Details | BT Net 100M, BT Net 10G, BT Net 1G, BT Net 1G Resilient, BT Net Port | child; root on single offers | yes |

**Copy to similar sites.** A site's technical attributes can be copied to other roots of the same offer that have the same children carrying them, child to child (Access to Access, Port to Port); charges and optional extras are ignored when comparing. Shared values are ticked by default; values that differ per site are copied only when ticked. The copy is prepared, applied, verified and can be undone.

# 4 Where each detail is kept

| Detail | ESM record and field | Written by | Reaches the order |
|---|---|---|---|
| Site address, site name | Quote member (*Name* = street, *Title* = site name) | Add sites, document plan | Order member |
| Site group (BT) | Quote member *Site Group* (`Site_Group__c`) | Plan, move, split | Order member |
| ESM quote group (one shared line) | ESM quote group and its members | *Make … one shared line* | Order |
| Site contact name | Quote member first and last name; a **Contact** on the account (Title *Site contact: <site>*) | Checkout, planning, enrichment | Order member |
| Site contact phone | The Contact | Checkout, planning, enrichment | Through the Contact |
| Installation location, hazards and access, access hours, landlord consent, parking, power near the hub | The site's **Premises** (`ESM_Install_Location__c`, `ESM_Hazards_Access__c`, `ESM_Access_Hours__c`, `ESM_Landlord_Consent__c`, `ESM_Parking__c`, `ESM_Power_Near_Hub__c`); created from the site address when missing and linked from the quote member | Checkout, planning, enrichment | The order member links the same Premises |
| Hub delivery address | Desk sale: the quote's shipping address. Multi-site: the Premises' alternate (delivery) address | Checkout, enrichment | Copied with the quote / through the Premises |
| Commercial configuration (speed, term, resilience, care level, users…) | Line attributes (commercial categories) | Basket, change setting | Order line |
| Number to keep, current provider, directory, keep or new number | Digital Voice root line: *BT Number Porting* attributes | Checkout, enrichment | Order line |
| NTE location, customer handoff, LAN range, VLAN, router and access point locations, alert contact | The matching BT Net line: *BT Net Order Details* attributes (section 3.1) | Enrichment, copy to similar sites | Order line |
| Distance band, construction band | Network Distance Charge / Excess Construction Charge line attributes (priced) | Distance check | Order line |
| Customer Order Reference | Quote `Customer_Order_Reference__c` | Contract sent | Orders |
| Sub-order reference per site | Quote member `Sub_Order_Reference__c` | Contract signed | Sub-orders |
| Contract, signature, checkout state (desk sale) | `EsmNx_Desk__c` on the quote: contract version, signer, AiR, appointment, billing, credit | Contract, signature, checkout | Read when the orders are created |
| Approvals and overrides | ESM approval process and price adjustments on the quote | Request and decide approval | Order prices |

A value still *to confirm* with the site is never written to these records. Saving an enrichment is all or nothing, and **Undo** puts the previous values back on each record.

# 5 From quote to order

| Step | ESM records created or changed |
|---|---|
| Start the deal | Opportunity and Enterprise Quote on the customer account |
| Sites | Quote members (one per site), with Site Group; ESM checks the address |
| Offers | Quote line items: one root per site (multi-site) with its child lines; ESM prices them from the B2B Pricelist, promotions and the attribute pricing matrix |
| Line check and distance | Connection type and distance band on each site's lines (simulated BT services); ESM reprices |
| Overrides and approval | An ESM price adjustment per overridden charge (the difference to the catalogue band price); approval request and decision on the quote, which also counts as bid governance sign-off above €10,000 a month |
| Contract | Pre-contract PDF on the quote; Customer Order Reference; after signature, a sub-order reference per site |
| Checkout and planning | Contact, Premises and quote member details (section 4); billing account(s); credit check; appointment |
| Order enrichment | Premises fields, contacts, line attributes (number porting, BT Net order details), in batches of 25 sites |
| Create the orders | A master order and a sub-order per site (ESM). Every child line takes its root's site (quote member) first, so all of a site's lines, distance and construction charges included, go in that site's sub-order. Order members copy the quote members and link the same Premises; order lines carry the line attributes |
| Submit to fulfilment | Needs the newer ESM release (not in esm264): shown on the Order step |

Every change goes through the ESM Harness Engine: prepared and checked in an ESM working cart where prices are involved, applied by the seller (or in one click for steps with nothing to choose), read back and verified, recorded with Undo.

# 6 Objects and fields added

## 6.1 Fields on standard and ESM objects

| Object | Field | Label | Type | Purpose |
|---|---|---|---|---|
| Quote | `Customer_Order_Reference__c` | Customer Order Reference | Text(60) | Customer Order Reference (BT-AGT…-1), given when the contract is sent |
| vlocity_cmt__QuoteMember__c | `Site_Group__c` | Site Group | Text(120) | BT site group: sites managed together, each with its own lines and price |
| vlocity_cmt__QuoteMember__c | `Sub_Order_Reference__c` | Sub-order Reference | Text(60) | Site's sub-order reference (BT-AGT…-1-07), given when the contract is signed |
| vlocity_cmt__Premises__c | `ESM_Access_Hours__c` | Access hours | Text(255) | When the site can be visited (order enrichment, ESM Deal Pilot) |
| vlocity_cmt__Premises__c | `ESM_Hazards_Access__c` | Hazards and access | LongTextArea(1000) | Hazards and how to get in, for the engineer (order enrichment, ESM Deal Pilot) |
| vlocity_cmt__Premises__c | `ESM_Install_Location__c` | Installation location | Text(255) | Where the equipment goes: floor and room (order enrichment, ESM Deal Pilot) |
| vlocity_cmt__Premises__c | `ESM_Landlord_Consent__c` | Landlord consent | Text(255) | Landlord or wayleave consent (order enrichment, ESM Deal Pilot) |
| vlocity_cmt__Premises__c | `ESM_Parking__c` | Parking | Text(255) | Parking for the engineer (order enrichment, ESM Deal Pilot) |
| vlocity_cmt__Premises__c | `ESM_Power_Near_Hub__c` | Power near the hub | Text(255) | A power socket near where the hub goes (order enrichment, ESM Deal Pilot) |

Nothing else is added to standard or ESM objects: no triggers, validation rules or changes of type. Quote, quote member, line, group, discount, cart and order records are written only through ESM.

## 6.2 Objects of ESM Deal Pilot

| Object | Purpose |
|---|---|
| `ESM_Harness_Capability__mdt` | The capability registry: each action (add sites, basket, enrichment, copy order details…) with its ESM steps, inputs, checks, policy and undo |
| `ESM_Harness_Check__mdt` | Checks run before a change, after it is tried in a working cart, and after it is applied |
| `ESM_Harness_Run__c` | One change requested through the harness: who asked and from where, the preview, checks, what was applied (step by step, for Undo) and the verification |
| `ESM_Harness_Setting__mdt` | Org settings of the harness: authority, limits, address format, currency |
| `ESM_Harness_Learned_Rule__c` | What the harness learned from people's answers (for example a phrase that names a site group) |
| `EsmNx_Task__c`, `EsmNx_Turn__c`, `EsmNx_Delegation__c` | The orchestration layer: one task per request, its decisions and the work handed to the deal agents |
| `EsmNx_Write_Intent__c`, `EsmNx_Write_Outcome__c` | Every prepared change with its idempotency key, and its verified outcome |
| `EsmNx_Interaction_Card__c` | Questions and approvals of the exact version, on any channel |
| `EsmNx_Plan_Row__c` | Document plans: one row per site read from the customer's document, with match, issue, suggested fix and decision; nothing reaches the quote until applied |
| `EsmNx_Enrichment_Row__c` | Mobile fleet enrichment rows (porting forms, SIM lists) per subscriber |
| `EsmNx_Desk__c` | Desk sale state per quote: company size, simulated availability, the basket's working cart, meal deal choice, contract and checkout |
| `EsmNx_Setting__mdt` | Settings of ESM Deal Pilot (deal path, thresholds) |
| `EsmNx_Change__e` | Live change notifications to the app |

# 7 Rules and assumptions

| Rule | Source |
|---|---|
| Full Fibre only at a gold address; Standard Fibre (SoGEA) otherwise | Simulated BT line checker, by postcode in the demo |
| A site group never means identical prices: each site has its own lines and price | BT requirement (use case 2) |
| Distance-priced offers are always one line per site | Catalogue structure (Network Distance Charge) |
| Technical order attributes do not reprice and do not invalidate a signed contract | Not priced; written as line attribute values |
| A town is checked against its postcode only with evidence (other rows of the document, or another area's main town) | Planner rule: a postcode area holds many towns |
| Submitting orders to fulfilment needs the newer ESM release | esm264 limitation |
| Approval by the reduction below the catalogue: up to 5% the seller, above 5% Sales Manager, above 10% Commercial (also more than 10 sites or above €10,000 a month), above 20% Commercial Director | Assumption, to confirm with BT |
| Orders above €10,000 a month need bid governance sign-off: a valid quote approval at Commercial level or above | Assumption, to confirm with BT |
| A site is planned once it has its contact and date; installation location and access stay *to confirm* until the customer's documents give them, and are needed before the orders | Deal path rule |
| Each site keeps its latest five customer messages (sub-order created, planned, date booked…) | The quote's state record has a size limit |
