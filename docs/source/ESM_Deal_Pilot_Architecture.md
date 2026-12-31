---
title: "ESM Deal Pilot — Functional and Technical Architecture"
subtitle: "Meta Harness, Deal Agents, ESM Harness Engine and ESM as the source of truth · PRD 268 ESM New Experience · ESM Reimagined for BT · 31 December 2026"
---

# Contents

**Start here: the six layers in plain words** · **1** Purpose and scope · **2** Architecture principles · **3** Context and channels · **4** Functional architecture · **5** Technical architecture (experience, Apex, metadata, MCP tools, agents, UX layer) · **6** Orchestration layer and action execution layer · **7** Key flows (end to end · document to quote · one or more root offers · the deal path and the Next box · proposals and versions · deal desk · fleet · Coworker and MCP · Slack · discounts and price adjustments · **ESM Reimagined**: desk sale · site groups and distance pricing · approvals by level and bid governance · contract, references and planning · order enrichment and technical attributes · orders) · **8** Data model · **9** Deal Pilot API reference · **10** Security, reliability and determinism · **11** Performance and scale · **12** Configuration · **13** Deployment, testing and operations · **14** Building blocks by layer · **15** Known limits and deferred decisions

**What changed since the 23 December edition.** The two ESM Reimagined use cases for BT were added end to end: the **desk sale** (use case 1: broadband and Digital Voice for a small business) and **multi-site with site groups and a price per site** (use case 2: 50 sites, distance and construction pricing). With them came the deal path's **Next box** with one-click steps, the change shown **under the Next box** with Review and Undo in place, approvals by level with bid governance, one contract per quote with order references, installation planning, order enrichment from customer documents onto ESM records and technical line attributes, copy to similar sites, and orders with a sub-order per site. The registry grew from 54 to 75 capabilities, the MCP server from 13 to 15 tools, and the data model gained one object (`EsmNx_Desk__c`) and nine additive fields on Quote, Premises and quote member (section 8.1).

```{=openxml}
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```

# Start here: the six layers in plain words

The rest of this document uses the formal names of the layers (*Deal Pilot API*, *Meta Harness*, *ESM Harness Engine*). Two words make them hard to follow: **API** and **harness** are each used for more than one thing. This section gives every layer one plain name, says what it does for the seller (functional) and what it is built from (technical), and follows one real request through all six.

## Two words explained first

**"API".** An API is simply *a fixed list of requests that one program accepts from another*, like the numbered forms a bank accepts at its counter. Three different things in this document are called an API, and only the first is a layer of its own:

| Called | What it really is | Who uses it | Plain name in this document |
|---|---|---|---|
| **Deal Pilot API** (`/esmnx/v1`) | The one entrance into ESM Deal Pilot's server: ask, prepare, apply, undo, today, deal path, sites… | The app, Coworker's tools, MCP assistants, Slack buttons | **Front door** (layer 2) |
| **ESM Harness Engine API** (`/esmharness/v1`) | A small side entrance of the executor, used by the app's change cards to show a change's status, Apply and Undo | The app only | Part of the **safe executor** (layer 5) |
| **ESM's own APIs** (cart API, integration procedures, invocable actions) | How ESM lets other code price a cart, add sites, create orders | Only the safe executor | Part of **ESM** (layer 6) |

**"Harness".** In AI applications a harness is *the controlled frame an agent works inside*: it decides what the agent may do and checks what it did. ESM Deal Pilot has **two** of them, at two levels, and they are easy to tell apart by the question each answers:

| Formal name | Plain name | The question it answers | Unit of work |
|---|---|---|---|
| **Meta Harness** | **Coordinator** (layer 3) | *What* should happen, *who* does it, *in which order*, and may it run? | A job: one request, possibly many steps |
| **ESM Harness Engine** | **Safe executor** (layer 5) | *How* is this one change made in ESM correctly, checked and undoable? | One change on one quote |

The coordinator never touches ESM; the executor never decides what to change. Everything else called "harness" in names (`EsmHarness`, `ESM_Harness_Run__c`, `ESM_Harness_Capability__mdt`, the *ESM Harness Assistant* in Coworker) belongs to the safe executor.

## The six layers on one page

![The six layers in plain words: what each does, what it is made of, and the bank branch it is like](img2/layers_plain.png){width=100%}

A useful picture is a **bank branch**. The customer talks to the counter or the app (1). The reception desk checks their ID and takes the form (2). A case manager opens a file and assigns the right adviser (3). The adviser prepares the paperwork (4). Only the teller posts to accounts, always by the same procedure, and can reverse a posting (5). The ledger holds the truth (6).

## Each layer, functionally and technically

| Layer 1 · Screens and assistants | Formal name: *Experience layer* |
|----------------|------------------------------------------------------------|
| Does | Where the seller and the approver work: the deal page with its deal path and Next box, the change under the Next box with Apply and Undo, Approvals, Today. Also Agentforce Coworker, Slack approval cards and other AI assistants. It shows and collects decisions; it decides nothing. |
| Built from | A React app (UI bundle `esmDealPilot`) inside Lightning; the Coworker skill *ESM Deal Pilot* and the ESM Harness Assistant (an Agentforce agent with 11 actions); an MCP server with 15 tools; Slack Block Kit cards. All of them call layer 2. No figures are computed here. |
| Never | Holds business rules or changes a quote. |

| Layer 2 · Front door | Formal name: *Deal Pilot API* |
|----------------|------------------------------------------------------------|
| Does | One way in for every screen and assistant. Whoever asks (the app, Coworker, a Slack button, an MCP assistant), the request is checked the same way and gets the same answer. |
| Built from | One Apex REST class, `EsmNxApi`, at `/services/apexrest/esmnx/v1`, with a fixed list of routes (section 9). It runs as the signed-in person (their permissions, user mode) and passes the request to layer 3, or to a specialist for reads. |
| Never | Decides what to do. |

| Layer 3 · Coordinator | Formal name: *Meta Harness* |
|----------------|------------------------------------------------------------|
| Does | The case manager of every request. It opens a job, works out what is being asked, picks the specialist and the action, checks the action is on the approved list, asks for approval when needed, runs multi-step jobs in order (a document plan, a 50-site build), resumes them after an interruption, and makes sure a change is never applied twice. |
| Built from | Apex `EsmNx_Coordinator` (routing, prepare, apply, undo, processes), `EsmNx_Registry` (the approved list), `EsmNx_Journal` (page actions); records `EsmNx_Task__c` (the job), `EsmNx_Turn__c` (each decision), `EsmNx_Delegation__c` (which specialist, with which scope), `EsmNx_Write_Intent__c` (each change, with its operation key), `EsmNx_Write_Outcome__c` (the checked result), `EsmNx_Interaction_Card__c` (questions and approvals); trigger `EsmNx_HarnessRun` moves a job on when the executor finishes a step. |
| Never | Talks to ESM directly. |

| Layer 4 · Specialists | Formal name: *Deal Agents* |
|----------------|------------------------------------------------------------|
| Does | The experts who prepare the work, each in its own field: Quote Planning (a customer's document into a plan), Deal path (the next step), Desk sale (basket, contract, checkout), Site groups (moves, splits, distance), Approvals (the level and reasons), Order enrichment (customer documents into order details), Deal Desk, Proposals, Fleet, Briefing. |
| Built from | Apex services under the coordinator: `EsmNx_Planning`, `EsmNx_PlanIssues`, `EsmNx_Journey`, `EsmNx_NextStep`, `EsmNx_Desk`, `EsmNx_Sites`, `EsmNx_DealDesk`, `EsmNx_Briefing`…; their working records: `EsmNx_Plan_Row__c` (plan staging) and `EsmNx_Desk__c` (the deal's state per quote). When a specialist needs ESM to change, it hands an action to layer 5 through the coordinator. |
| Never | Applies a priced change on its own; the seller applies. |

| Layer 5 · Safe executor | Formal name: *ESM Harness Engine* |
|----------------|------------------------------------------------------------|
| Does | The only layer that changes ESM, and always in the same five steps: **check** the inputs against the quote, let ESM **price a preview** (nothing written yet), **apply** when the seller says so, **read the result back** from ESM and compare it with the preview, and keep what is needed to **undo**. |
| Built from | Apex `EsmHarness` with 30 adapters (`EsmHA_*` for ESM's standard steps, `EsmNxA_*` for Deal Pilot's); 75 registered actions (`ESM_Harness_Capability__mdt`, each with its steps, inputs and undo); every change is one `ESM_Harness_Run__c` record (status Preparing → Previewed → Applying → Verified, or Undone); background jobs for large changes; its small API `/esmharness/v1` for the app's change cards. It calls ESM's integration procedures, cart API and invocable actions. |
| Never | Chooses what to change, or the order of several changes. |

| Layer 6 · System of record | Formal name: *ESM*, Communications Cloud |
|----------------|------------------------------------------------------------|
| Does | Holds the truth: quotes, sites, lines, prices, discounts, approvals, orders. Every price and eligibility check comes from here. |
| Built from | The `vlocity_cmt` objects and ESM's own logic: B2B Pricelist, promotions, attribute pricing matrix, integration procedures, cart API, approval process, Create Final Orders. |
| Never | Is bypassed: nothing writes quotes, lines or orders except through ESM. |

## One request through the six layers

The seller types in the Coworker box: *"Make the distance charge at the Regional office sites 5 a month because they are strategic"*.

| # | Layer | What happens (functional) | What runs (technical) |
|---|---|---|---|
| 1 | Screens | The seller sends the sentence | The app posts it with the quote's id |
| 2 | Front door | Checks who is asking; passes it in | `POST /esmnx/v1/ask` → `EsmNxApi`, as the seller |
| 3 | Coordinator | Opens a job; understands it as *override a site charge*; checks the action is allowed | `EsmNx_Task__c`, `EsmNx_Turn__c`; capability `Override_Site_Charge` found and checked by `EsmNx_Registry`; `EsmNx_Write_Intent__c` with an operation key |
| 4 | Specialist | The site groups specialist finds the six Regional office sites, their distance lines, the catalogue band price, the reduction and the approval it needs | `EsmNxA_Overrides`, `EsmNx_Sites` (the sites, bands and approval levels) |
| 5 | Safe executor | Checks the inputs; ESM prices the preview; nothing is written | `ESM_Harness_Run__c` → *Previewed*, with the money before and after |
| 1 | Screens | The change appears under the Next box: what, where, the money, the approval it needs. The seller clicks **Apply** | The card reads the run; `POST /esmnx/v1/apply` |
| 3 | Coordinator | Confirms this exact change, once | The operation key: a second click would not write again |
| 5 → 6 | Safe executor → ESM | Writes the override on each site's line in ESM, reads it back, keeps the undo | Price adjustments through ESM's cart action; run → *Verified* |
| 3 | Coordinator | Records the result; the job is done | Trigger `EsmNx_HarnessRun` → `EsmNx_Write_Outcome__c` *Applied* |
| 1 | Screens | *Applied · Review · Undo* stays under the Next box; the Regional office total drops; Activity lists the change | Live refresh event `EsmNx_Change__e` |

**When an agent starts the work instead.** The flow is the same from layer 3 down; only the start differs. The deal path's Next box (layer 4, *Deal path* specialist) suggests *Request quote approval*; the seller clicks **Ask Coworker** once; because the step has nothing to choose, layers 3 and 5 prepare, check and apply it in that one click, and Undo stays on the result.

## Which name to use

| Plain name | Formal name in this document | In the code |
|---|---|---|
| Screens and assistants | Experience layer | `esmDealPilot` UI bundle, Coworker skill and ESM Harness Assistant, MCP server, Slack cards |
| Front door | Deal Pilot API (API gateway) | `EsmNxApi`, `/esmnx/v1` |
| Coordinator | Meta Harness (orchestration layer) | `EsmNx_Coordinator`, `EsmNx_Registry`, `EsmNx_Journal`, `EsmNx_Task__c` and related records |
| Specialists | Deal Agents (agent layer) | `EsmNx_*` services, `EsmNx_Plan_Row__c`, `EsmNx_Desk__c` |
| Safe executor | ESM Harness Engine (action execution layer) | `EsmHarness`, `EsmHA_*` and `EsmNxA_*` adapters, `ESM_Harness_Run__c`, `ESM_Harness_Capability__mdt`, `/esmharness/v1` |
| System of record | ESM | `vlocity_cmt` objects and ESM's procedures and APIs |

```{=openxml}
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```

# 1 Purpose and scope

This document describes the functional and technical architecture of **ESM Deal Pilot (Agent-led)**, the agent-led quote-to-order application for enterprise sellers on ESM (Communications Cloud) in the esm264 org. It covers each layer and its components, how a request flows from a seller or an assistant to ESM and back, how the guardrails are enforced, and what was measured.

**In scope:** the P0 stories of *PRD 268 ESM New Experience*; every journey of the *ESM Agentic Workspace* guide (J1–J7) and the *ESM New Experience + Coworker* guide (C1–C8); the single starting journey and intake ideas from the B2B journey mockup (single site, small business, large enterprise, issue cards, proposals with a customer view); the Engineering concerns traced in the Engineering test pack; and the two **ESM Reimagined** use cases for BT: the desk sale (UC-1) and multi-site with site groups (UC-2), with their variants (existing customer, winback, working line takeover, installed services, more sites later).

**Out of scope (deferred by decision):** parent/child account hierarchy (ENG-11), a recommendations API (ENG-21), moving document plans onto the 266 staging objects (ENG-25), and submitting orders to fulfilment in esm264 (needs ESM release 266). See section 15.

# 2 Architecture principles

| # | Principle | How it shows in the build |
|---|---|---|
| 1 | Agents drive, the seller supervises | Agents prepare (briefing, plans, fixes, fleets, discounts, baskets, planning, enrichment); the seller applies. Steps with nothing to choose and no price in them are done in the seller's one click (principle 9) |
| 2 | ESM is the source of truth | Every price, eligibility check, write and verification is done by ESM (integration procedures, carts, attribute pricing matrix, approval process, Create Version, final orders). No figure is computed outside ESM |
| 3 | Prepare → review → apply → verify → undo | Every write goes through the ESM harness lifecycle; undo reverses through ESM |
| 4 | One capability, every surface | The app, Agentforce Coworker, MCP tools and Slack links use one Deal Pilot API and the same registry and guardrails |
| 5 | Determinism over improvisation | A versioned capability registry; unregistered capabilities are refused; ordered processes with fixed steps; matching rules that are explainable (reason + confidence) |
| 6 | Runs as the person | All reads and writes run in user mode with the person's permissions; agents act on behalf of the seller, never above them |
| 7 | Additive and switchable | New behaviour sits on top of the existing journey and can be switched off by settings (deal path, desk sale, site groups, BT services mode) |
| 8 | Everything recorded | Tasks, turns, delegations, write intents, outcomes, interaction cards and harness runs give a full audit trail, the quote's Activity, and resume after interruption |
| 9 | Click first, type only what is new | A suggested next step, ticked sites with a chosen action, or a suggested fix builds the same request as words. Asked unchanged, a step with nothing to choose (add the site, request approval, send the contract, record the signature, checkout with defaults, plan installation) is prepared, checked and applied in one click, with Undo on the result; anything priced or reworded waits for review |

# 3 Context and channels

| Surface | Users | How it connects |
|---|---|---|
| ESM Deal Pilot app (React UI Bundle in Lightning, app `ESM_Deal_Pilot`) | Sellers, approvers, admins | Apex REST Deal Pilot API `/esmnx/v1` and the ESM Harness Engine API `/esmharness/v1` |
| Agentforce Coworker (Lightning Ask, the app's Coworker panel) | Sellers | Skill *ESM Deal Pilot* → ESM Harness Assistant → harness actions (same engine) |
| External assistants | Any approved MCP client | MCP server *ESM Deal Pilot*: 15 tools = 15 invocable Apex actions → Deal Pilot API |
| Slack (#deal-desk) | Approvers | Block Kit approval cards via the org's ESM Slack named credentials; buttons open the exact card |
| Enterprise Sales App (native ESM) | Sellers | Unchanged; ESM Deal Pilot works on the same quotes |
| BT services (simulated in this phase) | — | Line checker, distance, switching check, e-signature, Openreach booking, credit check, customer messages behind one connection (`EsmNx_BtServices`); *BT Services Mode* switches from Simulated to Live |

# 4 Functional architecture

![Functional architecture by layer: Channels, Deal Pilot API, Meta Harness, Deal Agents, ESM Harness Engine, ESM](img2/arch_functional.png){width=100%}

ESM Deal Pilot follows the usual layering of an AI-native application (explained in plain words, with one request followed through every layer, in *Start here* at the front of this document). Each layer carries the common industry name, with the ESM Deal Pilot component that implements it in brackets.

| Layer | What it does | What it never does |
|---|---|---|
| 1 Experience layer (channels): where people ask and decide | The ESM Deal Pilot app, Agentforce Coworker (through the ESM Harness Assistant, an Agentforce Employee Agent), Slack #deal-desk and external MCP assistants. Present the work and collect decisions | Hold business logic or change a quote |
| 2 API gateway (Deal Pilot API): one secure way in | One API (`/esmnx/v1`) for every channel: runs as the person, routes the request, returns the same shapes everywhere | Decide what to do |
| 3 Orchestration layer (Meta Harness): decides who does what | Records each request as a task, understands it, picks the Deal Agent and the capability, checks the registry, writes an intent with an operation key, asks for approvals (cards), runs multi-step processes in order and resumes them | Talk to ESM directly |
| 4 Agent layer (Deal Agents): prepare the work | Briefing, Quote Planning, Site list correction, Deal path, Proposals, Fleet, Deal Desk, Validation, Order Readiness, Start a deal / Versions, and for ESM Reimagined: Desk sale, Site groups and distance, Approvals by level, Contract and references, Installation planning, Order enrichment | Apply anything priced or ambiguous; the seller applies |
| 5 Action execution layer (ESM Harness Engine): executes one change safely | Runs one registered capability against ESM: ground → try (priced by ESM) → apply → verify → undo. 75 capabilities, 30 adapters; every run is an `ESM_Harness_Run__c` | Choose what to change or sequence several changes |
| 6 System of record (ESM) | Communications Cloud (vlocity_cmt): quotes, members, groups, carts, prices (B2B Pricelist, promotions, attribute pricing matrix), discounts, approval process, orders; its integration procedures, cart API and invocable actions | (It is the source of truth) |

**Cross-cutting concerns** (they run through the layers):

| Concern | Where it lives | What it guarantees |
|---|---|---|
| Trust and governance | Capability registry, write intents with operation keys, approval cards, the seller's authority and approval levels, ESM's approval process, user mode everywhere | Only registered actions run, as the person, never twice; nothing priced is applied without the seller; approvals are for the exact version |
| Memory and context | Task, Turn and Delegation records, plan rows, the deal state per quote (`EsmNx_Desk__c`), harness runs, the Coworker thread kept per quote | Every request can be resumed, explained and audited; agents work within a declared scope |
| Observability | Activity on the quote, write outcomes, run read-back, live change events | What happened, by whom, with which result, is visible on the quote |

**Agents and what they do**

| Agent / service | Prepares | Never does |
|---|---|---|
| Briefing | Today tiles, reasons per quote, overnight preparation (05:30) | Apply anything |
| Quote Planning | A plan from a document: sites, site groups from the *Set-up* column, offers (one or more per site), matching, confidence | Write to the quote before the seller applies the plan |
| Site list correction | Issue per row, suggested fix with confidence, bulk fixes, customer questions | Guess missing streets, postcodes or unknown services |
| Deal path | Deal type and its path (desk sale, multi-site, single site, small business, large enterprise, mobile fleet), each step's state and the **Next box** suggestion | Switch workflow on its own |
| Desk sale (UC-1) | Line check, basket from the catalogue, meal deal, overrides, contract, checkout with defaults, variants (existing customer, winback, working line) | Price outside ESM |
| Site groups and distance (UC-2) | Moves, splits, take-outs, products on some sites, one shared line; line check and distance per site; distance and construction overrides; *Coworker suggests* fixes | Change a price when only the site group changes |
| Approvals by level | The level a quote needs (reduction below the catalogue, sites, monthly total), the request with its reasons, the approver's one-go decision | Decide on the approver's behalf |
| Contract and planning | One contract per quote with Customer Order Reference; sub-order references per site at signature; installation contact and date per site | Send a contract for prices that changed |
| Order enrichment | Rows from customer documents matched to sites, onto ESM records and technical line attributes; copy to similar sites | Save before the seller applies |
| Proposals | Options as ESM versions with ESM figures, seller / customer views | Compute prices outside ESM |
| Fleet | N subscriber lines per plan, groups, plan offers per group | Create lines before Apply |
| Deal Desk | Discount with margin vs threshold, AI risk summary, counter-proposals | Decide on the approver's behalf |
| Validation and Order Readiness | Path to order after every change; order preview (master + a sub-order per site); bid governance | Create orders without the seller |
| Start a deal / Versions | Prospect · existing · renewal; new version through ESM Create Version | Copy data outside ESM |

# 5 Technical architecture

![Technical building blocks by layer](img2/arch_technical.png){width=100%}

## 5.1 Experience (React UI Bundle esmDealPilot)

| Component | Purpose |
|---|---|
| Shell (AppRail, TopBar, ThreePanels, Flyout) | Violet labelled rail (Today, Quotes grouped by customer, New deal, Documents, Approvals with count, Library), white top bar with search (quotes, customers, numbers and order references, **/**) and one **Ask Coworker** button (⌘K); the Coworker panel is a drawer closed until asked for |
| TodayBriefing, MyDay | Key figures; prepared work by category with counts; my quotes |
| StartDeal / NewDealPanel | *How big is this deal?* (single site, small business, large enterprise), situation detection, pre-filled Create Enterprise Quote |
| **DealPath** | The deal page's path (desk sale, multi-site, single site, small business, large enterprise, mobile fleet), each step with what is left, and the **Next box** with one button, *Ask Coworker*. Asked unchanged, a one-click step (`ONE_CLICK`: request approval, send the contract, record the signature, complete the checkout, plan installation; add the site on the Site step) is prepared and applied in the same click; otherwise it is prepared for review |
| **FreshChange / FreshDone** | The change just asked for, shown **right under the Next box**: *Just prepared* with Why?, Discard, Change, Apply; after Apply *Applied · Review · Undo* in the same place (Review opens it in place). The page scrolls the whole card into view (`lib/scroll.showWhole`); a change that leaves the waiting list once applied (orders) is read on its own so its result stays |
| **DeskPage, DealDetails** | Desk sale step screens; **Details** (site, basket, contract, checkout, sites and planning, order and enrichment, approval history), as ESM holds them |
| **GroupSummary, SiteGroupsPage** | The site group summary (set-up, lines, line check, distance bands or *not needed*, monthly, one-off, sites ready), *Coworker suggests* (collapsed to the main fixes), *New build at N sites* with the worked-out list (catalogue bands; per site distance, band, price or agreed override; total), tick sites and choose an action (move, split, take out, add or remove a product, distance, planning, remove sites) |
| **Enrichment, OrderDetails** | Order enrichment from customer documents (review table: on the quote now, proposed, from which document and site group; change or leave out; apply; undo); **Order details** per site (Premises and contact, technical attributes on root and child lines, the orders), **Copy to similar sites** |
| Approvals | Discount approvals (deal desk) and **quote approvals** (level, monthly total, sites, reasons, overrides with their reasons; Approve or Reject with a reason, Confirm: applied in one go) |
| **Activity** | Every change on the quote, by the seller and by the agents (what, when, by whom, applied or undone), on demand next to Details and Full quote; the agents' activity moved here from the deal page |
| AssistantPanel | The Coworker thread (kept per quote in the browser, last 60 entries, so it survives a refresh) and Activity; **@** picks a site, site group or offer by name |
| DocIntake, ReviewPlan, IssuesPanel | Document intake, the plan canvas, issue cards, per-row fixes, multi-offer pills, the apply process with progress and the step question answered in place |
| PricingPanel, ProposalsPanel, WhyPanel, answers, cards, views, working cart, Add products | As in the 23 December edition: discounts and adjustments by charge; options side by side; Why? built from the change's own record; persona views; ESM step screens (Sites, Offers Summary, Orders, Final Orders, Create Enterprise Quote) |

## 5.2 Apex (server)

| Class | Layer | Responsibility |
|---|---|---|
| `EsmNxApi` | API gateway | Deal Pilot API (REST `/esmnx/v1/*`), routing, error shapes |
| `EsmNx`, `EsmNx_Coordinator`, `EsmNx_Registry`, trigger `EsmNx_HarnessRun` | Orchestration (Meta Harness) | Records (task, turn, delegation, intent, outcome, card, change events, settings); ask routing; prepare / apply / undo / discard with intents; ordered processes and resume; registry guard |
| `EsmNx_Journal` | Orchestration (Meta Harness) | The record of every change made from the desk sale and site group pages (`/desk/*`, `/sites/*`): a request key makes a repeated click a no-op; each change is a write intent shown in Activity; what is needed to undo it is kept; feature switches |
| `EsmNx_Planning`, `EsmNx_PlanJob`, `EsmNx_PlanIssues` | Agents (Quote Planning, Site list correction) | Reading (structured and prose, chunked async), matching, issues and fixes, apply as an ordered process; a town inside its postcode's area is not flagged without evidence |
| `EsmNx_Journey`, `EsmNx_NextStep` | Agents (Deal path) | Deal type and its path, step states from the quote's facts, the Next box action for each step |
| `EsmNx_Desk`, `EsmNx_DeskCheckout`, `EsmNxA_Desk`, `EsmNxA_Journeys`, `EsmNxA_Installed` | Agents + adapters (desk sale) | Basket, line check, meal deal, contract, signature, checkout (AiR, appointment, billing, credit), variants (winback, working line takeover), installed services (bring in, re-sign, regrade) |
| `EsmNx_Sites`, `EsmNxA_SiteGroups`, `EsmNx_DistanceBatch`, `EsmNxA_Lines`, `EsmNxA_Overrides` | Agents + adapters (site groups) | The sites view (groups, bands, prices, catalogue bands), moves and splits, products per site, line check, distance pricing one site per transaction, distance and construction overrides as ESM price adjustments, quote approval by level |
| `EsmNx_References` | Agents (contract and orders) | Customer Order Reference, sub-order references per site, customer messages per site (latest five kept), search by reference |
| `EsmNxA_Enrich`, `EsmNxA_CopyDetails` | Adapters (order enrichment) | Read documents into a per-site preview (site rows, site group rows, the group a split group came from), write Premises, contacts and technical attributes in batches of 25 sites, verify, undo; copy shared values to similar roots child to child |
| `EsmNx_BtServices` | Agents (BT services) | One connection for every simulated BT service; *BT Services Mode* switches to live |
| `EsmNx_Briefing`, `EsmNx_BriefingNightly`, `EsmNx_Proposals`, `EsmNx_DealDesk`, `EsmNx_Slack`, `EsmNx_Validation`, `EsmNx_Orders`, `EsmNx_DealStarter`, `EsmNx_Subscribers` | Agents | As in the 23 December edition |
| `EsmNxA_Price`, `EsmNxA_Fleet`, `EsmNxA_Quote` | Adapters | Discounts and adjustments; fleet lines; Create Version, installed base |
| `EsmNxT_*` (15) + `EsmNxT` | Experience (MCP) | Invocable actions behind the MCP tools |
| `EsmHarness`, `EsmHarnessApi`, `EsmHarnessEsm`, `EsmHA_*`, `EsmHX_*`, `ESM_Harness_Run__c` | Action execution | Governed execution (section 6.2) and the ESM Harness Assistant's actions |
| `EsmHA_Order` | Action execution (adapter) | Final orders: every child line takes its root's site first, so a site's lines (distance and construction charges included) go in that site's sub-order |
| `EsmHA_Manage` | Action execution (adapter) | Remove sites, lines, groups; removing every site of a shared ESM quote group also removes its shared line and the empty group |
| `EsmWorkflows` | Action execution | Workflows and bid governance: a valid quote approval at Commercial level or above counts as sign-off |

## 5.3 Metadata and configuration

| Item | Layer | Purpose |
|---|---|---|
| Objects Task, Turn, Delegation, Write Intent, Write Outcome, Interaction Card, Plan Row, Enrichment Row; platform event `EsmNx_Change__e` | Orchestration, Agents | Meta Harness records, plan staging, live updates |
| Object `EsmNx_Desk__c` | Agents | The deal state per quote (section 8) |
| Fields on Quote (1), Premises (6), quote member (2) | System of record (extended) | Customer Order Reference; installation details; Site Group and sub-order reference |
| `EsmNx_Setting__mdt` (Default) | Settings | Section 12 |
| `ESM_Harness_Capability__mdt`: 75 records | Action execution (registry) | Section 8.1 |
| Catalogue (EPC): broadband and Digital Voice offers, BT Net Managed with Network Distance Charge and Excess Construction Charge, attribute pricing matrix, meal deal promotions, time plan and policy, technical order attribute categories | System of record | Described in *ESM Reimagined: Catalogue and Data Model* |
| Prompt templates `EsmNx_Deal_Risk`, `ESM_Parse_Site_Document` | Agents | Risk summary; reading prose documents |
| MCP server `EsmDealPilot` (15 tools), Coworker skill *ESM Deal Pilot* | Experience | External assistants and Coworker |
| Permission sets ESM Deal Pilot User / Admin | Access | Section 8.1 |
| App `ESM_Deal_Pilot` (UI Bundle `c__esmDealPilot`) | Experience | The application |

## 5.4 MCP server and tools

The MCP server *ESM Deal Pilot* (`EsmDealPilot`) exposes ESM Deal Pilot to Agentforce Coworker and approved external assistants. Each tool is an invocable Apex action (`EsmNxT_*`) that calls the same Deal Pilot API as the app, as the signed-in person, so the guardrails are the same: prepare first, priced by ESM, nothing priced applied without the person, idempotent apply.

| Tool | Apex action | Route | Reads / writes |
|---|---|---|---|
| today | `EsmNxT_Today` | GET today, quotes | Read |
| find_capabilities | `EsmNxT_Capabilities` | GET registry | Read |
| ask | `EsmNxT_Ask` | POST ask | Read, or prepares |
| prepare_change | `EsmNxT_Prepare` | POST prepare | Prepares |
| apply_change | `EsmNxT_Apply` | POST apply | Writes through ESM, only when the person asks |
| undo_change | `EsmNxT_Undo` | POST undo | Writes through ESM |
| discard_change | `EsmNxT_Discard` | POST discard | — |
| start_deal | `EsmNxT_StartDeal` | POST startdeal | Read |
| plan_from_document | `EsmNxT_PlanFromDocument` | POST plan/start | Prepares |
| plan | `EsmNxT_Plan` | GET plan · POST plan/apply | Read, or writes on apply |
| add_mobile_lines | `EsmNxT_Fleet` | POST fleet | Prepares |
| deal_desk | `EsmNxT_DealDesk` | GET approvals, review · POST discount/decide | Read, or decision |
| ready_to_order | `EsmNxT_Readiness` | GET readiness | Read |
| **desk_sale** | `EsmNxT_DeskSale` | GET desk | Read: the desk sale's basket, contract and checkout state (UC-1) |
| **site_groups** | `EsmNxT_SiteGroups` | GET sites | Read: site groups, bands, prices and what needs attention (UC-2) |

## 5.5 Agents

The **ESM Harness Assistant** is an Agentforce Employee Agent: the agent Agentforce Coworker hands every ESM request to. Planner `ESM_Harness_Assistant_v4`, 11 actions (`EsmHX_*`: my_day, find_capabilities, read_quote, compare_options, prepare_change, apply_change, undo_change, discard_change, change_status, plan_from_document, prepare_my_work), each calling the ESM Harness Engine or the Deal Pilot API. The Coworker skill *ESM Deal Pilot* routes ESM requests to it. **Deal Agents** are Apex services under the Meta Harness (section 4); every one works through the same registry, intents and approvals whichever channel the request came from. No new Agentforce agent was created for ESM Reimagined: the desk sale and site group capabilities are in the same registry, so Coworker and MCP reach them through the existing actions.

## 5.6 UX layer: the ESM Deal Pilot app

| Aspect | What was built |
|---|---|
| App | Lightning app `ESM_Deal_Pilot` hosting the UI bundle `esmDealPilot`; opens on Today |
| Technology | React + TypeScript, Tailwind CSS with the app's design tokens, Lucide icons, Vite build; deployed as a Salesforce UI bundle (API 69) |
| Screens | Today · Quote (the deal page: header, Deal / More, deal path and Next box, the change under the Next box, site groups, Details · Full quote · Activity) · Review plan · Documents · Approvals · New deal |
| Design | Figtree 13 px, ink #20123F, violet #5B21B6; one accent action per view; amber, green and red only for status; light and dark |
| Currency | The org currency (EUR, locale English (Ireland)) via `currencyCode()`; every screen, the contract PDF and Coworker use it |
| Live data | `nx.ts` → `/esmnx/v1` · `harness.ts` → `/esmharness/v1` · `esmCart.ts`, `quoteSetup.ts` → ESM cart and quote setup services. No figure is computed in the browser |
| Events | `dp-ask`, `dp-ask-auto` (typed site, one click), `dp-prepare` (an exact action, `auto` for one click), `dp-nav`, Coworker drawer events, `EsmNx_Change__e` for live refresh; a build check asks to reload when a newer version is deployed |

# 6 Orchestration layer (Meta Harness) and action execution layer (ESM Harness Engine)

Both are "harnesses", at different levels. The **Meta Harness** decides what should happen and in which order for a whole request; the **ESM Harness Engine** makes one change in ESM safely. The orchestrator never writes to ESM itself; the engine never decides what to change.

| | Meta Harness (orchestration) | ESM Harness Engine (action execution) |
|---|---|---|
| Question it answers | What does the person want, who should do it, may it run, does it need approval, what comes next? | How is this one change made in ESM correctly, and how is it undone? |
| Unit of work | A task: one request, possibly many steps (a 50-site plan has 12) | A run: one capability on one quote |
| Main steps | Understand → Deal Agent and capability → registry check → intent (operation key) → card / approval → advance the process → outcome | Ground → try (ESM prices the preview) → apply → verify (read back from ESM) → undo |
| Guarantees | Only registered capabilities; a second Apply never writes twice; approvals of the exact version; processes resume; full audit | Nothing written before Apply; money before and after from ESM; result checked against ESM; every change undoable (orders excepted) |
| Records | Task, Turn, Delegation, Write Intent, Write Outcome, Interaction Card | `ESM_Harness_Run__c` with preview, read-back and undo data |

![The life of a change: prepared by an agent, priced by ESM, applied by the seller](img2/life_of_change.png){width=100%}

## 6.1 Inside the Meta Harness

It follows the Common Meta Harness concept: task → turn → delegation → write intent → interaction card → write outcome. A step is prepared through the engine (async TryJob); when the run reaches *Previewed* (or *Question*) the trigger `EsmNx_HarnessRun` updates the intent and calls the coordinator; auto steps are applied and, on *Verified*, the cursor moves to the next step; *Question*, *Blocked* or *Failed* stop the process with **Prepare again** offered. The task row is locked while a process advances, so two ESM status changes arriving together are handled one at a time.

## 6.2 Inside the ESM Harness Engine (what was added)

| Feature | How it works | Why |
|---|---|---|
| Statuses shown to the seller | Previewed, Question, Preparing, Applying, Verified, Mismatch, Undoing, Undone, Failed; *ESM is pricing it* only for capabilities that change prices (`PRICED`), *ESM is preparing it* otherwise | Say what ESM is doing, not more |
| One click | The app prepares the exact action and, when it is previewed without a question or a stale check, applies it (`applyWhenReady`); the harness still grounds, checks, verifies and records it | Steps with nothing to choose need no second click |
| Large changes in batches | A step can run `each` over items, `perJob` per transaction (enrichment: 25 sites per batch; distance: one site per transaction), chaining an ApplyJob per batch (`ContinueLaterException`) | Stay within ESM's per-transaction limits at 50+ sites |
| Busy lines | `UNABLE_TO_LOCK_ROW` during a batch: up to 5 tries, the job re-enqueued after a minute; the seller sees *ESM is busy with these lines; trying again shortly* | ESM repricing in the background must not fail a seller's change |
| Undo | Each apply step names its undo; undo runs in reverse through ESM | Reversible by design |

# 7 Key flows

## 7.0 End to end: every layer, two ways in

![End-to-end flow by layer; path A when a Deal Agent finds the work, path B when the seller types or clicks](img2/e2e_flow.png){width=100%}

**A · A Deal Agent finds the work** (the Briefing Agent at 05:30, the Quote Planning Agent while reading a document, the Validation Agent after any change, the deal path's Next box): the coordinator records a task, checks the registry, writes an intent; the engine grounds and prices it as a prepared change. **B · The seller types or clicks**: in the app, Coworker or an MCP assistant. A click (Next box, ticked sites, a suggested fix) builds the same request as the words. The coordinator understands it in a fixed order (navigation → document → fleet → version → bulk price removals → discount intent → otherwise the harness planner), the registry allows it on this surface, the Deal Agent does its part, ESM prices it and the change appears under the Next box for Apply, or is applied in the same click when it is a one-click step.

## 7.1 From the customer's document to a priced quote

![Document to quote: read, match, find issues, suggest fixes, seller reviews, apply this version](img2/document_to_quote.png){width=100%}

**Reading.** Sheets and CSV are sent as rows; columns are recognised by heading (English, French, Dutch), including *Set-up* (the site group) and *What they need*. Prose (RFP, email, PDF, Word) goes to the ESM document engine. Reading runs in background jobs of 200 rows, up to 5,000 rows. **Matching** sites by name or postcode and street; offers by meaning (abbreviations written out, synonyms, small typos; auto-match at 0.75 with a 0.10 lead). **Issues** per row with a suggested fix and confidence (postcode format or missing, town learnt from the document, service unclear or not in the catalogue, duplicates rejected); a town is checked against its postcode only with evidence, so a town inside the postcode's area (Castleford, WF10) is not flagged. A document that does not read as a site request is held until the seller confirms (ENG-06).

**Apply** the exact plan version (revision check). The Meta Harness builds an ordered process: Start_Deal (new quote) → Add_Sites per group in steps of 200 (each site put in its site group, no ESM quote group) → Add_Offer_Each_Site (every site its own line; distance-priced offers are always one line per site) → distance per site in the background. Rows still needing input are not created; reading the document again adds only the missing sites.

## 7.2 One or more root offers per site (ENG-09)

A plan row holds one or more offers (separated by ";"); a request is split on "+", "&", ";" and "plus" when the whole request is not one catalogue offer; each offer becomes its own step for the same sites at Apply. Unchanged since 23 December.

## 7.3 The deal path and the Next box

`EsmNx_Journey.path` reads the quote's facts and returns the deal type, its steps with their state and what is left, and for the current step a **Next** action (`EsmNx_NextStep`: an exact capability with inputs, or a hint of what to type). Paths:

| Path | Steps |
|---|---|
| Desk sale (one site, fewer than 10 employees) | (Existing services · Impact of switching · Working line) · Site · Basket · (Approval) · Contract · Details and checkout · Order |
| Multi-site | (Existing services) · Sites · Site groups · Offers · Distance · Approval · Contract · Planning · Billing and credit · Order |
| Single site, small business, large enterprise, mobile fleet | As in the 23 December edition |

Step states come from data: for example *Planning* is done when every site with lines has its contact and date (installation location and access may still be *to confirm*: they come from the customer's documents and are required before the orders); *Order* is offered once approval (and bid governance), contract, billing and credit and every site's details are complete. Asked unchanged, a one-click step is done in the same click; the result shows under the Next box and the Next box moves on to the next suggestion.

## 7.4 Proposals and versions · 7.5 Deal desk · 7.6 Fleet · 7.7 Coworker and MCP · 7.8 Slack · 7.9 Discounts and price adjustments

Unchanged in design since the 23 December edition: options are the quote and its ESM versions with ESM figures (margin from ESM costs, never shown as zero); versions use ESM's `ESM_createQuoteVersion` with the source quote's name; discount requests go through `Draft_Discount` and ESM's approval process `ESM_Custom_Discount_Approval` with the deal desk card (margin vs 7% threshold, seller authority 5%, precedent, AI risk summary from `EsmNx_Deal_Risk`, counter-proposals); fleets resolve plans and create subscriber lines per plan group; Coworker hands ESM requests to the ESM Harness Assistant; MCP tools call the Deal Pilot API; Slack cards post through `ESM_Slack_Webhook` and `ESM_Slack_Bot`; discounts and manual price adjustments are listed by charge and removed in bulk (up to 200 per change, more as a process), with one Undo restoring them.

## 7.10 Desk sale (ESM Reimagined use case 1)

| Step | What runs | ESM |
|---|---|---|
| New deal › Single site | `EsmNx_DealStarter`: existing customer with no services → a new quote on its account | Create Enterprise Quote (`B2BCmexCreateQuoteInvocable`) |
| Site | `Add_Sites` in one click (`dp-ask-auto`, expected capability Add_Sites) | Member creation, `ESM_AddressValidation` |
| Basket | `Build_Desk_Basket`: the BT line checker first (Full Fibre only at a gold address), offers the line can take, required children from the catalogue structure, the meal deal (combinable or exclusive) | Working cart, B2B Pricelist, promotions; meal deal repriced in small steps |
| Override and approval | `Override_Meal_Deal` (the reduction below the catalogue sets the level), `Request_Quote_Approval`, `Decide_Quote_Approval` | Price on ESM's lines; the decision recorded on the quote |
| Contract | `Send_Desk_Contract` (one click; Undo withdraws it): Contract ID AGT + quote number + version, PDF stored on the quote, Customer Order Reference BT-AGT…; out of date when prices change | — |
| Signature | `Record_Desk_Signature` (simulated e-signature): sub-order references per product | — |
| Checkout | `Complete_Desk_Checkout` (one click with defaults): AiR, product details, first Openreach slot, Direct Debit, credit check with the director's date of birth from the contact; opportunity closed as won | Premises, quote member, line attributes |
| Order details | `Enrich_Order` from the site survey and porting form (section 7.14) | Premises, Contact, number porting attributes |
| Orders | `Create_Orders` (reviewed; cannot be undone) | `b2bExpress_SalesOrder`: master order and its sub-order |

Variants: existing customer (installed services: `Bring_In_Installed_Services`, re-sign as ESM *Change*, `Regrade_Installed_Service` as *Add* + *Disconnect*), winback (`Record_Winback`: switching check, early termination estimate, BT switching credit) and working line takeover (`Take_Over_Working_Line`: remote activation, no Openreach slot).

![The basket prepared through ESM, under the Next box](img5/fresh_basket.png){width=100%}

## 7.11 Site groups and distance pricing (ESM Reimagined use case 2)

**Two kinds of group.** BT's *site group* is a label on each quote member (`Site_Group__c`): sites managed together, each with its own lines and price. ESM's *quote group* shares one root line for all its members. The deal page shows them apart. Moves, splits and take-outs (`Move_Sites_To_Group`, `Split_Site_Group`) change only the label, so no price changes; *Make … one shared line* (`Change_Line_Sharing`) uses an ESM quote group, and removing every site of it also removes the shared line and the empty group.

**Distance pricing.** BT Net Managed carries a Network Distance Charge (always one; distance band A, B or C) and an Excess Construction Charge (only when new build is needed; construction band). `Check_Site_Distance` asks the BT distance service (simulated) per site and sets the band attributes; ESM prices them from the attribute pricing matrix (A +€0, B +€10, C +€25 a month; up to 200 m €1,200, 200 m to 1 km €3,500, over 1 km €8,000 one-off). Distance runs one site per transaction in the background (`EsmNx_DistanceBatch`), because an ESM edit of a site's product uses most of a transaction's queries. Offers without the distance charge are *not needed*. The summary lists *New build at N sites* with how each charge is worked out.

**Overrides.** `Override_Site_Charge` keeps the band and adds an ESM price adjustment for the difference on the site's line, so ESM's totals show the agreed price; the approval counts the reduction below the catalogue band price (distance and construction adjustments are not counted as discounts).

![New build worked out site by site](img5/ms_newbuild_list.png){width=100%}

## 7.12 Approvals by level and bid governance

The level follows the largest reason: the reduction below the catalogue (up to 5% the seller, above 5% Sales Manager, above 10% Commercial, above 20% Commercial Director), more than 10 sites or above €10,000 a month (Commercial). `Request_Quote_Approval` sends the reasons and overrides; the approver decides in **Approvals** (or in words) and the decision (`Decide_Quote_Approval`) is applied in one go and recorded with who, when and why; a later change below the catalogue needs approval again. **Bid governance:** orders above €10,000 a month need sign-off; `EsmWorkflows.governance` accepts a valid, approved quote approval at level 2 (Commercial) or above.

## 7.13 Contract, references and installation planning

One contract per quote at master level, listing every site with its site group, products and price; email or SMS, valid 24 hours. When sent, the quote gets its Customer Order Reference (`Quote.Customer_Order_Reference__c`); when signed, each site gets a sub-order reference (`QuoteMember.Sub_Order_Reference__c`, BT-AGT…-1-07) and one order confirmation message. `Plan_Site_Installation` fills the site contact and phone from the customer's contact on each site's quote member, books the date (remote activation or Openreach appointment), and leaves installation location and access *to confirm* (not written to the Premises). Each site keeps its latest five customer messages in the deal state.

## 7.14 Order enrichment and technical attributes

`Enrich_Order` reads the customer's documents (Excel or CSV) in the Order enrichment panel. Rows are matched to sites by site name, postcode or street; a site group row applies to every site of that group, a site's own row wins, and sites in a group made on the quote take the rows of the group they came from (from the plan rows). The preview shows per site and detail the value on the quote now, the proposed value and its document; the seller changes values or leaves them out, then applies. Apply writes, all or nothing per batch of 25 sites: Premises fields (installation location, hazards and access, hours, consent, parking, power), the site contact (quote member and a Contact on the account), and **technical order attributes** as values of catalogue attributes on the right line: NTE location and customer handoff on BT Net Access, LAN range and VLAN on BT Net Port, router location on the Managed Router, access point location on Managed Wi-Fi, the monitoring alert contact on the BT Net Managed root, and number porting on the Digital Voice root. Technical attributes do not reprice and do not invalidate a signed contract. Undo restores the previous values. `Copy_Order_Details` copies ticked values from one root to other roots of the same product with the same children, child to child, for all sites or a site group.

## 7.15 Orders

`Create_Orders` first links every child line to its root's site (`EsmHA_Order.linkChildrenToSites`), then calls ESM's `b2bExpress_SalesOrder`: one master order and a sub-order per site, each with all of its site's lines. Order members copy the quote members and link the same Premises; order lines carry the line attributes. Submitting to fulfilment needs ESM release 266 (the Order step says so).

# 8 Data model

![Data model: Meta Harness records, plan staging and the ESM objects they point to](img2/data_model.png){width=100%}

<!-- DM-START -->
## 8.1 Data model changes (complete list)

Generated from the deployed metadata. Each object is shown with the layer it belongs to (section 4). The capability registry of the ESM Harness Engine carries four fields for versioned contracts; nothing was removed or changed in type.

**Changed since 23 December (ESM Reimagined):** one field on Quote (Customer Order Reference), six on the ESM Premises (installation details) and two on the ESM quote member (Site Group, Sub-Order Reference), all additive. No validation rules or triggers were added to standard or ESM objects; no field changed type. Quote, quote member, line, group, discount, cart and order records are still written only through ESM (integration procedures, cart APIs, the approval process) via the ESM Harness Engine; the Premises fields are written as user. Line attributes (technical order details, number porting) are values of catalogue attributes, not fields.

### Summary

| Object | Layer | Type | Records named | Purpose |
|---|---|---|---|---|
| `ESM_Harness_Capability__mdt` | ESM Harness Engine (registry) | Custom metadata type | — | The capability registry of the ESM Harness Engine, with four fields for versioned contracts. |
| `EsmNx_Change__e` | Deal Pilot API (live events) | Platform event | — | Live change notifications to the UI (quote, task, intent, kind). |
| `EsmNx_Delegation__c` | Meta Harness | Custom object (master-detail to Turn) | DLG-{000000} | A Deal Agent asked to do part of a task, with its scope (context package), expected outcome and result. |
| `EsmNx_Desk__c` | Deal Agents (desk sale and site groups) | Custom object | DSK-{0000000} | The deal state per quote that ESM has no place for: desk sale basket and meal deal choice, contract (ID, version, signer, PDF, fingerprint), checkout (AiR, appointment, billing, credit), line check and distance per site, overrides, the quote approval and its history, sub-order references and the latest customer messages per site. |
| `EsmNx_Enrichment_Row__c` | Deal Agents (Order Readiness) | Custom object | ENR-{0000000} | Order enrichment read from customer files (porting forms, SIM lists) per subscriber line. |
| `EsmNx_Interaction_Card__c` | Meta Harness | Custom object | CRD-{000000} | Questions and approvals of the exact version (plan approval, discount approval, counter-proposal) on any channel (app, Slack). |
| `EsmNx_Plan_Row__c` | Deal Agents (Quote Planning) | Custom object (master-detail to Task) | ROW-{0000000} | Plan staging for customer documents: one row per site with match status, confidence, offer(s), issue, suggested fix and decision. Nothing reaches the quote until the plan is applied. |
| `EsmNx_Setting__mdt` | Settings | Custom metadata type | — | Settings of ESM Deal Pilot (one record: Default). |
| `EsmNx_Task__c` | Meta Harness | Custom object | TSK-{000000} | One record per request (Ask, Change, DocumentPlan, Fleet, Decision, Version): status, progress, the ordered process (steps, cursor), the exact revision approved. |
| `EsmNx_Turn__c` | Meta Harness | Custom object (master-detail to Task) | TRN-{000000} | Each decision on a task: understand, delegate, approve; capability, action and reason code. |
| `EsmNx_Write_Intent__c` | Meta Harness | Custom object | WI-{000000} | Every change an agent or seller prepares: operation key (idempotency), payload and hash, the ESM harness run, who prepared it. |
| `EsmNx_Write_Outcome__c` | Meta Harness | Custom object | OUT-{000000} | The verified result of a write intent (applied, mismatch, undone) with evidence; upserted on the intent key. |
| `Quote` | System of record (ESM), extended | Standard object (1 field) | — | Customer Order Reference (BT-AGT…-1), set when the contract is sent; on the contract, the orders and the messages. |
| `vlocity_cmt__Premises__c` | System of record (ESM), extended | ESM object (6 fields) | — | Installation details per site (location, hazards and access, access hours, landlord consent, parking, power near the hub), from checkout, planning and order enrichment; the order member links the same Premises. |
| `vlocity_cmt__QuoteMember__c` | System of record (ESM), extended | ESM object (2 fields) | — | Site Group (BT's label: sites managed together, each with its own lines and price) and the site's sub-order reference. |

**Totals:** 15 objects or types, 138 fields.

### `ESM_Harness_Capability__mdt` · ESM Harness Engine (registry)

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Contract_Version__c` | Contract Version | Number(6,1) |  | Version of the capability contract |
| `Output_Schema__c` | Output Schema | Long text(32768) |  | Shape of what it returns |
| `Side_Effects__c` | Side Effects | Text(255) |  | What it changes, in words (for example "Removes discounts; undoable") |
| `Surfaces__c` | Surfaces | Text(255) |  | Surfaces allowed to use it (App, MCP, Coworker, All) |

### `EsmNx_Change__e` · Deal Pilot API (live events)

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Intent_Id__c` | Intent Id | Text(18) |  |  |
| `Kind__c` | Kind | Text(40) |  |  |
| `Quote_Id__c` | Quote Id | Text(18) |  |  |
| `Task_Id__c` | Task Id | Text(18) |  |  |

### `EsmNx_Delegation__c` · Meta Harness

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Attempt__c` | Attempt | Number(18,0) |  |  |
| `Context_Package__c` | Context Package | Long text(131072) |  |  |
| `Outcome_Spec__c` | Outcome Spec | Long text(32768) |  |  |
| `Result__c` | Result | Long text(131072) |  |  |
| `Specialist__c` | Specialist | Text(80) |  |  |
| `Status__c` | Status | Picklist |  |  |
| `Turn__c` | Turn | Master-detail → EsmNx_Turn__c | yes |  |

### `EsmNx_Desk__c` · Deal Agents (desk sale and site groups)

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Approval_Status__c` | Approval Status | Text(120) |  | The quote's approval status (for example Submitted to Commercial Director), kept with the approval in State so the Approvals screen can list quotes waiting for a decision. |
| `Quote__c` | Quote | Lookup → Quote |  |  |
| `State__c` | State | Long text(131072) |  |  |

### `EsmNx_Enrichment_Row__c` · Deal Agents (Order Readiness)

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Billing_Id__c` | Billing Id | Text(80) |  |  |
| `Customer_Request_Date__c` | Customer Request Date | Date |  |  |
| `Donor_Operator__c` | Donor Operator | Text(120) |  |  |
| `Link_Token__c` | Link Token | Text(80) |  |  |
| `MSISDN__c` | MSISDN | Text(40) |  |  |
| `Member_Ref__c` | Member Ref | Text(80) |  |  |
| `Missing_Fields__c` | Missing Fields | Text(255) |  |  |
| `Number_Type__c` | Number Type | Picklist |  |  |
| `Quote__c` | Quote | Lookup → Quote |  |  |
| `SIM_Type__c` | SIM Type | Picklist |  |  |
| `Source__c` | Source | Text(255) |  |  |
| `Status__c` | Status | Picklist |  |  |
| `Subscriber__c` | Subscriber | Text(255) |  |  |

### `EsmNx_Interaction_Card__c` · Meta Harness

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Approver__c` | Approver | Lookup → User |  |  |
| `Body__c` | Body | Long text(131072) |  |  |
| `Channel__c` | Channel | Picklist |  |  |
| `Choices__c` | Choices | Long text(32768) |  |  |
| `Counter_Value__c` | Counter Value | Number(10,2) |  |  |
| `Decided_At__c` | Decided At | DateTime |  |  |
| `Decision_Comment__c` | Decision Comment | Text(255) |  |  |
| `Decision__c` | Decision | Picklist |  |  |
| `Discount_Ref__c` | Discount Ref | Text(80) |  |  |
| `Quote__c` | Quote | Lookup → Quote |  |  |
| `Requested_By__c` | Requested By | Lookup → User |  |  |
| `Requested_Identity__c` | Requested Identity | Text(80) |  |  |
| `Slack_Ts__c` | Slack Ts | Text(80) |  |  |
| `Status__c` | Status | Picklist |  |  |
| `Task__c` | Task | Lookup → EsmNx_Task__c |  |  |
| `Title__c` | Title | Text(255) |  |  |
| `Type__c` | Type | Picklist |  |  |
| `Version__c` | Version | Number(18,0) |  | Exact version approved |
| `Write_Intent__c` | Write Intent | Lookup → EsmNx_Write_Intent__c |  |  |

### `EsmNx_Plan_Row__c` · Deal Agents (Quote Planning)

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `City__c` | City | Text(120) |  |  |
| `Created_Record_Id__c` | Created Record Id | Text(80) |  |  |
| `Decision__c` | Decision | Picklist |  | Pending, Accepted, Edited, Rejected |
| `Fix_Confidence__c` | Suggested Fix Confidence | Number(5,0) |  | Confidence of the suggested fix (0–100) |
| `Fix_Label__c` | Suggested Fix Label | Text(255) |  | Suggested fix in words |
| `Fix__c` | Suggested Fix | Long text(4000) |  | Suggested fix (JSON of field values) |
| `Group__c` | Group | Text(120) |  | Group (site type) the site is created in |
| `Issue__c` | Issue | Text(80) |  | Issue type (for example Postcode badly formatted, Not a site request) |
| `Location_Confidence__c` | Location Confidence | Number(5,0) |  |  |
| `Match_Status__c` | Match Status | Picklist |  | Matched, New site, Needs input, Duplicate, Created |
| `Matched_Ref__c` | Matched Ref | Text(80) |  |  |
| `Note__c` | Note | Text(255) |  |  |
| `Offer_Confidence__c` | Offer Confidence | Number(5,0) |  |  |
| `Offer_Suggestions__c` | Offer Suggestions | Long text(32768) |  |  |
| `Offer__c` | Offer | Text(255) |  | One or more root offers, separated by "; " |
| `Postcode__c` | Postcode | Text(40) |  |  |
| `Raw__c` | Raw | Long text(32768) |  | The original row as read from the document |
| `Requested_Service__c` | Requested Service | Text(255) |  |  |
| `Row_No__c` | Row No | Number(18,0) |  |  |
| `Site_Name__c` | Site Name | Text(255) |  |  |
| `Street__c` | Street | Text(255) |  |  |
| `Suggestions__c` | Suggestions | Long text(32768) |  |  |
| `Task__c` | Task | Master-detail → EsmNx_Task__c | yes |  |

### `EsmNx_Setting__mdt` · Settings

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Adaptive_Journey__c` | Adaptive Deal Path | Checkbox |  | Deal path on/off |
| `BT_Services_Mode__c` | BT Services Mode | Text(20) |  | Simulated (default) or Live: Live calls the BT services through the named credential BT_Services (see the BT Services Interface Specification). |
| `Budget_Calls__c` | Task Budget (calls) | Number(18,0) |  |  |
| `Desk_Sale__c` | Desk Sale (multi-product, use case 1) | Checkbox |  |  |
| `Journey_Small_Max__c` | Small Business Max Sites | Number(18,0) |  | Most sites for a small business deal (20) |
| `Light_Excluded_Words__c` | Light Mode Excluded Offer Words | Text(255) |  |  |
| `Light_Max_Sites__c` | Light Mode Max Sites | Number(18,0) |  |  |
| `Margin_Threshold__c` | Margin Threshold % | Number(5,2) |  |  |
| `Max_Doc_Rows__c` | Max Document Rows | Number(18,0) |  |  |
| `Page_Size__c` | Page Size | Number(18,0) |  |  |
| `Persona__c` | Persona | Text(80) |  |  |
| `Seller_Authority_Pct__c` | Seller Discount Authority % | Number(5,2) |  |  |
| `Site_Groups__c` | Site Groups (multi-site, use case 2) | Checkbox |  |  |
| `Slack_Channel__c` | Slack Channel | Text(255) |  |  |
| `Tiles__c` | Today Tiles | Text(255) |  |  |

### `EsmNx_Task__c` · Meta Harness

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Brief__c` | Brief | Long text(131072) |  | Request details and the ordered process (JSON) |
| `Budget_Calls__c` | Budget (calls) | Number(18,0) |  |  |
| `Calls_Used__c` | Calls Used | Number(18,0) |  |  |
| `Context_Revision__c` | Context Revision | Number(18,0) |  | Revision of the plan; Apply must match the version the seller reviewed |
| `Deadline__c` | Deadline | DateTime |  |  |
| `Error__c` | Error | Text(255) |  |  |
| `Idempotency_Key__c` | Idempotency Key | Text(255) |  | Request key so a repeated request does not start twice |
| `Kind__c` | Kind | Text(80) |  | Ask, Change, DocumentPlan, Fleet, Decision, Version |
| `Progress_Text__c` | Progress Text | Text(255) |  |  |
| `Progress__c` | Progress | Percent(5,2) |  |  |
| `Quote__c` | Quote | Lookup → Quote |  |  |
| `Result__c` | Result | Long text(131072) |  |  |
| `Seen__c` | Seen | Checkbox |  |  |
| `Specialist__c` | Specialist | Text(80) |  |  |
| `Status__c` | Status | Picklist |  |  |
| `Surface__c` | Surface | Picklist |  |  |
| `Title__c` | Title | Text(255) |  |  |

### `EsmNx_Turn__c` · Meta Harness

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Capability__c` | Capability | Text(80) |  |  |
| `Decided_Action__c` | Decided Action | Text(255) |  |  |
| `Detail__c` | Detail | Long text(32768) |  |  |
| `Phase__c` | Phase | Text(40) |  |  |
| `Reason_Code__c` | Reason Code | Text(80) |  |  |
| `Task__c` | Task | Master-detail → EsmNx_Task__c | yes |  |
| `Validation_Result__c` | Validation Result | Picklist |  |  |

### `EsmNx_Write_Intent__c` · Meta Harness

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Agent__c` | Agent | Text(80) |  |  |
| `Capability__c` | Capability | Text(80) |  |  |
| `Harness_Run__c` | Harness Run | Lookup → ESM_Harness_Run__c |  | The ESM harness run that prices, applies and undoes it |
| `Operation_Key__c` | Operation Key | Text(255) |  | Unique key per change; a second Apply returns "already applied" |
| `Payload_Hash__c` | Payload Hash | Text(64) |  |  |
| `Payload__c` | Payload | Long text(131072) |  |  |
| `Prepared_By__c` | Prepared By | Picklist |  |  |
| `Quote__c` | Quote | Lookup → Quote |  |  |
| `Status__c` | Status | Picklist |  |  |
| `Task__c` | Task | Lookup → EsmNx_Task__c |  |  |
| `Title__c` | Title | Text(255) |  |  |
| `Turn__c` | Turn | Lookup → EsmNx_Turn__c |  |  |

### `EsmNx_Write_Outcome__c` · Meta Harness

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Evidence__c` | Evidence | Long text(32768) |  |  |
| `External_Id__c` | External Id | Text(80) |  |  |
| `Intent_Key__c` | Intent Key | Text(255) |  | Upsert key (one outcome per intent) |
| `Status__c` | Status | Picklist |  |  |
| `Write_Intent__c` | Write Intent | Lookup → EsmNx_Write_Intent__c |  |  |

### `Quote` · System of record (ESM), extended

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Customer_Order_Reference__c` | Customer Order Reference | Text(60) |  | BT Customer Order Reference (BT + Contract ID), set when the contract is sent; searchable (ESM Deal Pilot). |

### `vlocity_cmt__Premises__c` · System of record (ESM), extended

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `ESM_Access_Hours__c` | Access hours | Text(255) |  | When the site can be visited (order enrichment, ESM Deal Pilot) |
| `ESM_Hazards_Access__c` | Hazards and access | Long text(1000) |  | Hazards and how to get in, for the engineer (order enrichment, ESM Deal Pilot) |
| `ESM_Install_Location__c` | Installation location | Text(255) |  | Where the equipment goes: floor and room (order enrichment, ESM Deal Pilot) |
| `ESM_Landlord_Consent__c` | Landlord consent | Text(255) |  | Landlord or wayleave consent (order enrichment, ESM Deal Pilot) |
| `ESM_Parking__c` | Parking | Text(255) |  | Parking for the engineer (order enrichment, ESM Deal Pilot) |
| `ESM_Power_Near_Hub__c` | Power near the hub | Text(255) |  | A power socket near where the hub goes (order enrichment, ESM Deal Pilot) |

### `vlocity_cmt__QuoteMember__c` · System of record (ESM), extended

| Field (API name) | Label | Type | Required | Purpose |
|---|---|---|---|---|
| `Site_Group__c` | Site Group | Text(120) |  | BT site group (ESM Reimagined use case 2): a label that gathers sites managed together. Each site keeps its own lines and price. Not the ESM quote group, which shares one line for all its members. |
| `Sub_Order_Reference__c` | Sub-order Reference | Text(60) |  | BT Customer Sub Order Reference for this site (part of the quote's Customer Order Reference), set when the contract is signed; searchable (ESM Deal Pilot). |

### Metadata records

| Record | Kind | Content |
|---|---|---|
| `ESM_Harness_Capability.Add_Component` | Capability () |  |
| `ESM_Harness_Capability.Add_Fleet_Lines` | Capability (Create) | Creates mobile lines (subscribers) on the quote from an intent such as "7 PRO+, 20 Enhanced, 8 PRO": N lines per plan, grouped by plan, placeholders enriched before ordering. Then each plan is prepared on its group, pric |
| `ESM_Harness_Capability.Add_Offer_Each_Site` | Capability (Change) | Multi-site: adds an offer to a set of sites, by default so that EVERY site gets its own line (each site priced on its own, needed for distance pricing). When the seller wants it, one shared line for the group instead (an |
| `ESM_Harness_Capability.Add_Offer_To_Sites` | Capability () |  |
| `ESM_Harness_Capability.Add_Sites` | Capability () |  |
| `ESM_Harness_Capability.Adjust_Price` | Capability () |  |
| `ESM_Harness_Capability.Bring_In_Installed_Services` | Capability (Change) | Existing customer: brings the customer's installed services (ESM installed assets) into the quote as Existing lines with ESM's asset-to-quote, each on its site, so they can be kept, re-signed (a new contract term with Ch |
| `ESM_Harness_Capability.Build_Desk_Basket` | Capability (Change) | Desk sale for a quote with ONE site and a small business (under 10 employees): builds broadband and Digital Voice from what the customer asked, with add-ons, phone users and the broadband + Digital Voice meal deal (20% o |
| `ESM_Harness_Capability.Change_Line_Sharing` | Capability (Change) | Multi-site: turns one shared line (ESM quote group: same settings and price for all its sites) into one line per site, so each site can be priced on its own, or the other way round when every site has the same settings a |
| `ESM_Harness_Capability.Change_Quantity` | Capability () |  |
| `ESM_Harness_Capability.Change_Setting` | Capability () |  |
| `ESM_Harness_Capability.Check_Site_Distance` | Capability (Change) | Multi-site: checks each site's distance to the exchange (distance service, simulated in this phase) and prices the network part per site by distance band A, B or C, plus a one-off excess construction charge where new bui |
| `ESM_Harness_Capability.Check_Site_Lines` | Capability (Change) | Runs the BT line checker for each chosen site (simulated in this phase): technology, maximum speed, gold address, working line; records it on each site and sets the site's connection type, so ESM offers only what each li |
| `ESM_Harness_Capability.Clone_Quote` | Capability (Change) | Makes a new version of this quote with ESM's own Create Version (the Enterprise Sales App's Clone Quote, Create Version): sites, groups, lines, discounts and promotions, on the same opportunity. The current quote stays a |
| `ESM_Harness_Capability.Complete_Desk_Checkout` | Capability (Change) | Desk sale: completes everything after the contract in one go (multi-site: billing once for all sites and one credit check for the order; product details and dates are planned per site), prepared from the account and the  |
| `ESM_Harness_Capability.Copy_Configuration` | Capability () |  |
| `ESM_Harness_Capability.Copy_Order_Details` | Capability (Change) | Copies a site's technical order attributes (non-priced: customer handoff, VLAN ID, monitoring alert contact, NTE, LAN range, router and access point locations, number details) from its root line and children to other roo |
| `ESM_Harness_Capability.Decide_Quote_Approval` | Capability (Change) | For the approver: approves or rejects the quote at the level it needs, with a note. Use for 'approve the quote' or 'reject the quote: the discount is too deep'. |
| `ESM_Harness_Capability.Enrich_Order` | Capability (Change) | Order enrichment for desk and multi-site quotes, from customer documents read in the Order enrichment panel (site contacts, installation location, hazards and access, AiR, hub delivery, number to keep, current provider,  |
| `ESM_Harness_Capability.Find_Sites` | Capability () |  |
| `ESM_Harness_Capability.Installed_Base` | Capability (Read) | Everything installed at the customer of this quote, grouped by site, product and contract, with counts, end dates and monthly totals ("give me all installed products at this customer"). |
| `ESM_Harness_Capability.Move_Sites_To_Group` | Capability (Change) | Multi-site: moves sites into a site group, between groups, or out of their group ('none'). A site group only identifies sites managed together; each site keeps its own products and price. Optionally the moved sites also  |
| `ESM_Harness_Capability.Override_Meal_Deal` | Capability (Change) | Desk sale: the seller changes the meal deal percentage (catalogue 20% off broadband and Digital Voice for 12 months), with a reason. A bigger reduction than the catalogue needs approval by level. Use for 'make the meal d |
| `ESM_Harness_Capability.Override_Site_Charge` | Capability (Change) | Multi-site: the seller sets the network distance charge (monthly) or the excess construction charge (one-off) of chosen sites to an amount, with a reason. The reduction below the catalogue price decides the approval leve |
| `ESM_Harness_Capability.Plan_Site_Installation` | Capability (Change) | Multi-site: installation planning for sites before ordering: site contact and phone, installation location, hazards and access, and the date (remote activation from the average lead time, or an Openreach appointment). Us |
| `ESM_Harness_Capability.Proposal` | Capability () |  |
| `ESM_Harness_Capability.Record_Desk_Signature` | Capability (Change) | Desk sale and multi-site: records that the customer signed the contract that was sent (simulated e-signature in this phase). Use for 'Jo has signed' or 'the customer signed the contract'. |
| `ESM_Harness_Capability.Record_Winback` | Capability (Change) | Desk sale: the customer is with another provider (winback). Runs the switching check (simulated in this phase): current provider, contract end, months left, estimated early termination charge and the BT switching credit; |
| `ESM_Harness_Capability.Regrade_Installed_Service` | Capability (Change) | Existing customer: replaces an installed service on some sites with another offer (an upgrade or downgrade): ESM adds the new offer on each site (eligibility, priced) and disconnects the installed line with its bulk disc |
| `ESM_Harness_Capability.Remove_Discounts` | Capability (Change) | Removes several discounts from the quote in one go: the ones named, every discount, only one-time or only recurring ones, or those with a status. ESM removes each one with its own steps; Undo puts them back. |
| `ESM_Harness_Capability.Remove_Lines` | Capability () |  |
| `ESM_Harness_Capability.Remove_Price_Adjustment` | Capability (Change) | Removes manual price adjustments on the quote's line items in one go: all of them, only one-time or only recurring ones, only on an offer or at some sites, or the ones chosen. ESM removes them and prices once; Undo appli |
| `ESM_Harness_Capability.Remove_Sites` | Capability () |  |
| `ESM_Harness_Capability.Request_Quote_Approval` | Capability (Change) | Asks for the approval the quote needs at its level (Sales Manager, Commercial or Commercial Director), with the reasons: seller overrides below the catalogue price, discounts, more than 10 sites or a high monthly total.  |
| `ESM_Harness_Capability.Send_Desk_Contract` | Capability (Change) | Desk sale and multi-site: sends the contract (pre-contract PDF stored on the quote; for multi-site one contract at master level covering every site, by site group) to the customer contact who signs, by email or SMS, vali |
| `ESM_Harness_Capability.Split_Site_Group` | Capability (Change) | Multi-site: splits a site group: the chosen sites of the group form a new site group; their products and prices stay with them. Use for 'split Exeter out of South West into its own group'. |
| `ESM_Harness_Capability.Take_Over_Working_Line` | Capability (Change) | Desk sale: takes over the working line the line checker found at the address (working line takeover): no engineer visit and no Openreach appointment; the service starts by remote activation on the activation date. Use fo |
| `ESM_Harness_Capability.What_If` | Capability () |  |
| `EsmNx_Setting.Default` | Settings record | Light Max Sites = 1; Light Excluded Words = SD-WAN,SDWAN,Managed WAN; Margin Threshold = 7; Seller Authority Pct = 5; Page Size = 50; Max Doc Rows = 5000; Slack Channel = #deal-desk; Tiles = needing,access,nooffer,discounts,ready; Persona = Account executive; Budget Calls = 40; Adaptive Journey = true; Journey Small Max = 20; Desk Sale = false; Site Groups = false |
| `ESM_Harness_Setting.Default` (ESM Harness Engine) | Demo value | Workspace URL set to ESM Deal Pilot so assistant links open it; clear it after the demo to return links to the ESM Agentic Workspace |

### Access (permission sets)

| Permission set | Grants |
|---|---|
| ESM Deal Pilot User | Read/create/edit on the ESM Deal Pilot objects above (field-level access to every field), the app, and the Apex entry points; sellers and approvers |
| ESM Deal Pilot Admin | View all / modify all on the same objects, to see and fix every task, plan and card |

### Retention and volumes

| Object | Expected volume | Note |
|---|---|---|
| Plan rows | Up to 5,000 per document plan | Kept with the plan for audit; delete old plans with their task (master-detail cascade) |
| Tasks, turns, delegations | A few per request | Audit and resume; turns and delegations cascade with the task |
| Write intents and outcomes | One each per prepared change | Audit of every write and its verified result |
| Interaction cards | One per question or approval | Exact-version decisions, Slack thread reference |
| Deal state (EsmNx_Desk__c) | One per quote | One long text of at most 131,072 characters; each site keeps its latest five customer messages so 50+ site quotes fit |

<!-- DM-END -->

## 8.2 Why each extension is required

ESM keeps every commercial fact (quotes, sites, groups, lines, discounts, adjustments, orders) in its own objects. ESM Deal Pilot adds the agent layer's own memory, and, for ESM Reimagined, a few fields where BT's process needs a value ESM has no field for.

| Addition | Why it is needed | What would break without it |
|---|---|---|
| `EsmNx_Task__c`, `EsmNx_Turn__c`, `EsmNx_Delegation__c` | One durable record per request, each decision explainable, agents within a declared scope | No resume, no audit, no answer to "why did the agent do that?" |
| `EsmNx_Write_Intent__c`, `EsmNx_Write_Outcome__c` | Idempotent Apply (operation key) and the verified result of each change; the quote's Activity | Double clicks could write twice; no proof ESM did what was approved |
| `EsmNx_Interaction_Card__c` | Questions and approvals of an exact version on any channel | Approvals could not follow the approver to Slack |
| `EsmNx_Plan_Row__c`, `EsmNx_Enrichment_Row__c` | Staging for documents and mobile order details before anything reaches the quote | Rows written unreviewed, or lost in the browser |
| `EsmNx_Desk__c` | The deal state ESM has no place for: basket choices, contract (ID, version, signer, PDF, fingerprint of the signed prices), checkout, line check and distance per site, overrides, the quote approval and its history, sub-order references and customer messages | The desk sale and multi-site steps could not show, check or undo their state; a contract could not be checked against later price changes |
| `Quote.Customer_Order_Reference__c` | BT's order reference on the quote, shown on the contract, orders and messages, and searchable | Search by order reference and messages would have no anchor |
| `QuoteMember.Site_Group__c` | BT's site group as a label, apart from ESM's quote groups (which share one line) | Site groups would force one shared line and one price per group |
| `QuoteMember.Sub_Order_Reference__c` | Each site's sub-order reference, given at signature | No per-site reference before the orders exist |
| Six Premises fields (`ESM_Install_Location__c`, `ESM_Hazards_Access__c`, `ESM_Access_Hours__c`, `ESM_Landlord_Consent__c`, `ESM_Parking__c`, `ESM_Power_Near_Hub__c`) | Installation details per site, kept on the Premises that the order member links | Installation details would not reach the orders |
| `EsmNx_Change__e`, `EsmNx_Setting__mdt`, four fields on `ESM_Harness_Capability__mdt`, trigger `EsmNx_HarnessRun` | Live updates; deployable settings and feature switches; versioned contracts per surface; processes moved on when ESM finishes a step | Stale screens; hard-coded limits; unsafe surfaces; polling |

**ESM and standard objects read and written (always through ESM, schema otherwise unchanged)**

| Object | Read | Written |
|---|---|---|
| Account, Contact, Opportunity | Customer, contacts (signer, director's date of birth), open opportunities | Opportunity on quote creation; closed as won at checkout; a site Contact from enrichment (existing one reused) |
| Quote | Header, totals, status, versions | Created and versioned by ESM; Customer Order Reference |
| Quote members and groups | Sites, site groups, groups, addresses | Sites (member creation, `ESM_AddressValidation`), Site Group label, sub-order reference, site contact; groups (`create_NewGroupAssignMembers`, `AddMem_ToQG`); removal (`ESM_BulkDeleteMembers`) |
| Premises | Installation details | Six installation fields (created from the site's address when missing) |
| Quote line items | Lines, prices, attributes, costs | Through the working cart and cart API; attributes (bands, technical order details, number porting) via `CpqCartUpdateProductAttributesInvocable`; price adjustments (`CpqCartApplyAdjustmentInvocable`); child lines linked to their root's site before ordering |
| Discounts, pricing adjustments | By line and charge | Through ESM's discount cart API, approval process and adjustment actions |
| Order | Master order and sub-orders | Created by `b2bExpress_SalesOrder` |
| `ESM_Harness_Run__c` | Every run | By the ESM Harness Engine |

# 9 Deal Pilot API reference (`/services/apexrest/esmnx/v1`)

| Method | Path | Purpose |
|---|---|---|
| GET | today · quotes · me · version | Briefing and quotes; current person; the deployed build (reload prompt) |
| GET | task?id= · plan?taskId=… | Task status and process (resume); review plan page |
| GET | journey?quoteId=&as= | The deal path, step states and the Next action |
| GET | desk?quoteId=… | Desk sale state (basket, contract, checkout, blockers) |
| GET | sites?quoteId=… | Sites view: groups, lines, bands, prices, catalogue bands, overrides, approval, what needs attention |
| GET | orderdetails?quoteId= · enrichment?quoteId= | Order details per site (Premises, contact, line attributes, orders); mobile enrichment |
| GET | references?q= | Find a quote, site or order by its order or sub-order reference |
| GET | proposals · approvals · review · readiness · pricing · subscribers · membercounts · registry · activity · cards · card | As in the 23 December edition (quote approvals added to approvals) |
| GET | h/<action> | ESM harness answers passed through |
| POST | ask · prepare · apply · undo · discard | Conversation and the change lifecycle (idempotent apply) |
| POST | desk/<step> | Desk sale steps (setup, qualify, add, addon, qty, attr, remove, variant, confirm, reopen, contract, sign, config, reset, checkout, book, credit), recorded by `EsmNx_Journal` |
| POST | sites/<step> | Site group steps (group, move, split, removegroup, addproduct, removeproduct, distance, install, date, approval, undo), recorded by `EsmNx_Journal` |
| POST | startdeal · version · fleet · prep · plan/* · discount/* · price/* · proposals/present · process/* · enrichment/* · card/dismiss | As in the 23 December edition |

The ESM Harness Engine API (`/esmharness/v1`) serves prepare, apply, undo, run status and the quote view (waiting and applied changes) used by the app's change cards.

# 10 Security, reliability and determinism

| Concern | Control |
|---|---|
| Acting beyond the person | Every query and DML in user mode; permission sets grant only the app's objects; agents act on behalf of the seller |
| Writes without consent | Prepare → Apply for anything priced, ambiguous or reworded; one-click only for registered steps with nothing to choose, asked unchanged, and still grounded, verified and undoable; plan approval of the exact revision; discount and quote approvals of the exact version |
| Duplicate or partial writes | Operation key per change; request keys on page actions (`EsmNx_Journal`); ordered processes; verify after apply; batches all or nothing; undo in reverse |
| Invented capabilities or values | Versioned registry; unregistered capabilities refused; disallowed values return the allowed choices; unknown services never invented |
| Prompt injection via documents | Document text is data, never instructions; reading produces plan rows or enrichment previews only; every write still needs Apply through the registry |
| Guessing data | Missing streets, postcodes and unknown services are flagged; values *to confirm* are never written to ESM records |
| Audit | Task, turn, delegation, intent, outcome and card records; harness runs; ESM approval history; Activity per quote |
| Resilience | Background jobs with progress; batches retried when ESM is busy; processes resume; Prepare again on blocked steps |
| Size limits | Deal state per quote at most 131,072 characters; per-site message history capped at five; Add_Sites in steps of 200 |

## 10.1 Fixes made since 23 December

| Issue | Fix |
|---|---|
| A town inside its postcode's area (Castleford, WF10) was flagged, so the plan created 49 of 50 sites | Area-only towns are accepted; a mismatch needs evidence (learnt from the document, or another area's main town) |
| Sites in a group made on the quote (split) got nothing from the customer's group standards | They take the rows of the group they came from (plan rows); the review says so |
| Enrichment failed when ESM was repricing the same lines | Batches of 25 sites; `UNABLE_TO_LOCK_ROW` retried up to five times after a minute |
| Removing every site of a shared group left an orphan shared line | The shared line and the empty group are removed with the sites |
| Orders needed bid governance even after approval | A valid approval at Commercial level or above counts as sign-off |
| Distance and construction overrides did not change the totals | The override is priced as an ESM price adjustment for the difference on the site's line |
| A sub-order held only construction charges | Child lines take their root's site before ordering, so each site's lines stay in its sub-order |
| *ESM is pricing it* was shown for steps that do not price | Shown only for capabilities that change prices |
| Sending the contract needed a second Apply | One click; Undo withdraws it |
| Prepared changes appeared at the bottom of the page (scrolling to Apply, Review, Undo) | The change shows under the Next box, framed, scrolled fully into view; Applied · Review · Undo in place; also after orders |
| The agents' activity cluttered the deal page and the Coworker thread was lost on refresh | Activity on demand next to Details; the thread kept per quote |
| Planning kept suggesting the same site group | A site is planned once it has its contact and date; *to confirm* details are required before orders, not for planning |
| Enrichment failed on a 50-site quote (*data value too large*) | Each site keeps its latest five messages; the per-site log no longer repeats the master reference |
| The currency showed $ after the org locale changed | Locale set back to English (Ireland), EUR; the app reads the org currency |

# 11 Performance and scale

| Measure | Result | Target |
|---|---|---|
| Today p95 (22–23 Dec) | about 1.0 s server time | ≤ 3 s |
| Review plan page / filter / search at 5,000 rows, p95 | about 0.1 s | ≤ 2 s |
| Read a 1,000-row · 2,540-row · 5,000-row document | 61 s · 118–136 s · 247 s | ≤ 5 min (1,000) |
| Detection accuracy vs answer key (2,540 rows) | 2,540 / 2,540 | — |
| Apply a 1,000-site plan (4 groups, steps of 200, 8 root offers) | 205 s, 17 / 17 steps | ≤ 10 min |
| Prepare a change on 55 sites | 4.3–6.7 s | ≤ 10 s |
| **UC-2 (30 Dec): apply the 50-site plan** (quote, 50 sites in 3 site groups, an offer on each site) | about 2¼ minutes, 12 steps | — |
| **UC-2: distance for 50 sites** (one site per transaction, background) | about 7 minutes after the plan | — |
| **UC-2: line check for 50 sites**, prepared and applied | about 1¼ minutes | — |
| **UC-2: read three customer documents** (about 650 values on 50 sites) | under a minute to the review | — |
| **UC-2: create the orders** (master + 50 sub-orders) | about 1 minute | — |
| Coworker hand-off (warm) | 2.0–5.1 s | ≤ 10 s |
| Browser time to content (warm) | Today 1.0–1.2 s; quote 1.9–2.1 s | ≤ 3 s |

Load from many sellers is to be measured in UAT with many users on a production-size org; nothing in the design serialises sellers against each other (every request reads and writes its own quote and task). Design for scale: chunked asynchronous reading; server-side paging; Add_Sites in steps of 200; distance one site per transaction; enrichment in batches of 25 sites; exceptions-first lists.

# 12 Configuration

| Setting (`EsmNx_Setting__mdt` · Default) | Default | Used by |
|---|---|---|
| Adaptive Deal Path | true | Deal path on/off |
| **Desk Sale** · **Site Groups** | true · true | Turn the desk sale and site group pages off without a deployment |
| **BT Services Mode** | Simulated | Simulated or Live BT services (line check, distance, switching, e-signature, booking, credit, messages) |
| Small Business Max Sites | 20 | Deal type boundary |
| Light Mode Max Sites · Excluded Words | 1 · SD-WAN, SDWAN, Managed WAN | Light mode |
| Margin Threshold · Seller Authority Pct | 7 · 5 | Deal desk; approval levels (5 / 10 / 20% below the catalogue; 10 sites; €10,000 a month) |
| Page Size · Max Doc Rows | 50 · 5,000 | Review plan |
| Slack Channel · Tiles · Budget Calls · Persona | #deal-desk · 5 tiles · 40 · Account executive | Notifications, Today, limits |
| Harness link address (`ESM_Harness_Setting`) | ESM Deal Pilot (demo) | Where assistant links open |
| Org currency locale | English (Ireland) · EUR | Every amount on screen, the contract PDF and Coworker |

# 13 Deployment, testing and operations

- **Projects:** Apex and metadata (`nx`, API 66; harness classes API 62); UI bundle and app (API 69).
- **Deploys** use RunSpecifiedTests: `EsmNxTest`, `EsmNx_SitesTest`, `EsmNxA_ReimaginedTest`, `EsmNx_FlowCoverageTest`, `EsmNxA_EnrichTest`, `EsmNxA_CopyDetailsTest`, `EsmNxA_GapsTest`, `EsmNx_DeskTest`, `EsmNx_DeskCheckoutTest`, `EsmNx_JournalTest`, `EsmNx_SubscribersTest`, `EsmHarnessTest`, `EsmWorkflowsTest`. Every deploy of 30–31 December passed its specified tests.
- **Live runs (30 Dec):** both use cases recorded end to end on fresh quotes (*ESM_Reimagined_UC1_Desk_Sale*, *ESM_Reimagined_UC2_Multi_Site*): UC-1 ten changes in order, orders created; UC-2 50 of 50 sites, site group changes and an undo, override, approval, contract, planning per group, enrichment of about 650 values, copy to similar sites, billing per site group, 50 sub-orders. Demo quotes removed afterwards.
- **Demo data:** *ESM_Reimagined_Demo_Data.zip* (site lists UC2-A to D, enrichment documents for each, UC-1 documents).
- **Operations:** nightly briefing at 05:30; the admin permission set sees every task, plan and card; failed background reads record the reason on the task; a reload prompt appears when a newer app build is deployed.

# 14 Building blocks by layer

| Layer | Building blocks |
|---|---|
| 1 Experience | ESM Deal Pilot app (Today, New deal, deal page with deal path, Next box and the change under it, desk sale, site group summary, Details, Full quote, Activity, Review plan, Approvals, Order enrichment and Order details, Proposals, Pricing, working cart; ESM step screens) · Agentforce Coworker with the ESM Harness Assistant and the skill *ESM Deal Pilot* · MCP server and 15 tools · Slack cards |
| 2 API gateway | `/esmnx/v1` (`EsmNxApi`), `/esmharness/v1` (`EsmHarnessApi`) |
| 3 Orchestration | Tasks, turns, delegations, write intents, write outcomes, interaction cards, ordered processes, registry guard, trigger on engine runs, `EsmNx_Journal` |
| 4 Deal Agents | Briefing, Quote Planning, Site list correction, Deal path and Next step, Desk sale, Site groups and distance, Approvals by level, Contract and references, Installation planning, Order enrichment, Proposals, Fleet, Deal Desk, Validation, Order Readiness, Start a deal / Versions, BT services; staging objects and the deal state; prompt templates |
| 5 Action execution | Registry of 75 capabilities (49 change, 2 create, 23 read, 1 start), 30 adapters, `ESM_Harness_Run__c`, ground → try → apply → verify → undo, batches and retries |
| 6 System of record | Integration procedures, cart API, invocable actions, approval process, attribute pricing matrix, catalogue (offers, components, promotions, technical attribute categories), ESM objects |

**Capabilities added since 23 December and their adapters**

| Adapter | Capabilities |
|---|---|
| `EsmNxA_Desk` | Build_Desk_Basket, Send_Desk_Contract, Record_Desk_Signature, Complete_Desk_Checkout |
| `EsmNxA_Journeys` · `EsmNxA_Installed` | Record_Winback, Take_Over_Working_Line · Bring_In_Installed_Services, Regrade_Installed_Service |
| `EsmNxA_SiteGroups` | Move_Sites_To_Group, Split_Site_Group, Add_Offer_Each_Site, Check_Site_Distance, Plan_Site_Installation, Change_Line_Sharing (with `EsmHA_*` for the ESM steps) |
| `EsmNxA_Lines` | Check_Site_Lines |
| `EsmNxA_Overrides` | Override_Site_Charge, Override_Meal_Deal, Request_Quote_Approval, Decide_Quote_Approval |
| `EsmNxA_Enrich` · `EsmNxA_CopyDetails` | Enrich_Order (also the detail steps of checkout and planning) · Copy_Order_Details |

**ESM assets used** (unchanged list, see the 23 December edition for detail): integration procedures `ESM_createQuoteVersion`, `create_NewGroupAssignMembers`, `AddMem_ToQG`, `ESM_BulkDeleteMembers`, `ESM_AddressValidation`, `AddQMQGToWC_CopyToEQ`, `CloneSalesQToWC_Discounts`, `CloneModifyTo_SalesQLIs`, `ESM_ExecuteBulkPriceLineItems`, `ESM_DeleteAppliedPromotions`, `ESM_DeleteCart`, `CPQ_GetPromotionsAppliedToCart`, `b2bExpress_SalesOrder`; invocable actions `B2BCmexCreateQuoteInvocable`, `CpqCartApplyAdjustmentInvocable`, `CpqCartDeleteItemInvocable`, `CpqCartUpdateProductAttributesInvocable`, `CpqCartGetOffersInvocable`, `ESMIntentQualifySites`; the cart API (`CpqAppHandler`); approval process `ESM_Custom_Discount_Approval`; named credentials `ESM_Slack_Webhook`, `ESM_Slack_Bot`.

# 15 Known limits and deferred decisions

| Item | Status | Decision / note |
|---|---|---|
| Submit orders to fulfilment | Needs ESM release 266 | ESM's submit in esm264 needs fields of the newer release; the Order step says so |
| Promotions in esm264 | ESM defect / release | An exact copy of a promotion that applies in release 266 fails in esm264; the meal deal (EPC promotions BT_MEALDEAL_EXCL / BT_MEALDEAL_COMB) is applied through ESM's promotion action, and when ESM refuses it the same percentage is applied as ESM price adjustments, marked so |
| BT services | Simulated | Line check, distance, switching, e-signature, booking, credit and messages are simulated behind one connection; switch *BT Services Mode* to Live once BT's services are connected (BT Services Interface Specification) |
| Approval levels, bid governance threshold, distance and construction prices | Assumptions | To confirm with BT |
| Deal state size | Designed limit | One record per quote (131,072 characters); per-site history capped; quotes far beyond 50 sites to be measured |
| ENG-11 Parent / child account hierarchy | Deferred by decision | Not in this build |
| ENG-21 Recommendations | Deferred by decision | Depends on a recommendations API (P1) |
| ENG-25 Second staging model | Deferred by decision | Document plans use `EsmNx_Plan_Row__c`; all writes go through the engine |
| ENG-06, ENG-09, ENG-17, ENG-24 | Resolved | As in the 23 December edition; load from many sellers to be measured in UAT |
| ESM Create Version dialog | ESM defect to raise | Can fail silently without a quote name; ESM Deal Pilot always passes it |
| Assistant links | Demo setting | Revert after the demo so links open the ESM Agentic Workspace |
