# ESM Deal Pilot (Agent-led) · ESM Reimagined

An agent-led quote-to-order experience for enterprise sellers on **ESM (Salesforce Communications Cloud)**: agents prepare the work, ESM prices, checks and writes every change, and the seller supervises (apply, undo, approve). It implements the P0 stories of *PRD 268 ESM New Experience* and the two **ESM Reimagined** use cases built for BT:

- **Use case 1 · Desk sale:** broadband and Digital Voice for a small business, from New deal to the order in one conversation (line check, basket from the catalogue, meal deal, approval by level, contract, checkout, order enrichment from the customer's documents, orders).
- **Use case 2 · Multi-site:** a customer's 50-site spreadsheet into a priced quote with **site groups** (a label on each site, each site its own lines and price) and **distance pricing** (network distance and excess construction charges from the catalogue's attribute pricing matrix), site group changes with undo, overrides, approval and bid governance, one contract, installation planning per group, order enrichment onto ESM records and technical line attributes, copy to similar sites, billing per site group, and a sub-order per site.

## References

Everything below opens directly on GitHub. Videos: **View** plays in the browser (GitHub's viewer); **Download** saves the MP4.

### Videos

| Video | Length | What it shows | Links |
|---|---|---|---|
| Use case 1 · The desk sale | about 8 min | Kirkgate Bakery: catalogue design, New deal, site and basket, meal deal override and approval, contract and signature, checkout, order enrichment from two documents, orders, Activity | [View](https://github.com/dsabharwal1980/esm-deal-pilot/blob/main/videos/ESM_Reimagined_UC1_Desk_Sale.mp4) · [Download](https://github.com/dsabharwal1980/esm-deal-pilot/raw/main/videos/ESM_Reimagined_UC1_Desk_Sale.mp4) |
| Use case 2 · Multi-site | about 10 min | Northgate Retail Group, 50 sites: distance pricing in the catalogue, the spreadsheet into a plan, site groups (move, split, take out, undo), new build worked out, override and approval, contract, planning per group, enrichment from three documents, copy to similar sites, billing per site group, 50 sub-orders, Activity | [View](https://github.com/dsabharwal1980/esm-deal-pilot/blob/main/videos/ESM_Reimagined_UC2_Multi_Site.mp4) · [Download](https://github.com/dsabharwal1980/esm-deal-pilot/raw/main/videos/ESM_Reimagined_UC2_Multi_Site.mp4) |

### Documents

| Document | What it is for | PDF | Word |
|---|---|---|---|
| **User Guide** | How to use ESM Deal Pilot: the deal page, both use cases step by step, every journey, troubleshooting | [PDF](https://github.com/dsabharwal1980/esm-deal-pilot/blob/main/docs/ESM_Deal_Pilot_User_Guide.pdf) | [Word](https://github.com/dsabharwal1980/esm-deal-pilot/raw/main/docs/ESM_Deal_Pilot_User_Guide.docx) |
| **Functional and Technical Architecture** | The six layers (start with *Start here: the six layers in plain words*), key flows, data model, API, security, performance, limits | [PDF](https://github.com/dsabharwal1980/esm-deal-pilot/blob/main/docs/ESM_Deal_Pilot_Architecture.pdf) | [Word](https://github.com/dsabharwal1980/esm-deal-pilot/raw/main/docs/ESM_Deal_Pilot_Architecture.docx) |
| **Catalogue and Data Model** | The product catalogue (offers, components, attributes, prices, promotions), where each detail is kept in ESM, from quote to order, objects and fields added | [PDF](https://github.com/dsabharwal1980/esm-deal-pilot/blob/main/docs/ESM_Reimagined_Catalogue_and_Data_Model.pdf) | [Word](https://github.com/dsabharwal1980/esm-deal-pilot/raw/main/docs/ESM_Reimagined_Catalogue_and_Data_Model.docx) |
| Demo Run Sheet | The exact clicks and sentences for a live demo of both use cases | [PDF](https://github.com/dsabharwal1980/esm-deal-pilot/blob/main/docs/ESM_Reimagined_Demo_Run_Sheet.pdf) | [Word](https://github.com/dsabharwal1980/esm-deal-pilot/raw/main/docs/ESM_Reimagined_Demo_Run_Sheet.docx) |
| UC-2 Step by Step | Every click, sentence and file for the 50-site use case | [PDF](https://github.com/dsabharwal1980/esm-deal-pilot/blob/main/docs/ESM_Reimagined_UC2_Step_by_Step.pdf) | [Word](https://github.com/dsabharwal1980/esm-deal-pilot/raw/main/docs/ESM_Reimagined_UC2_Step_by_Step.docx) |

### Demo data and code

| Item | Link |
|---|---|
| Demo data (site lists and customer documents) | [demo-data/](https://github.com/dsabharwal1980/esm-deal-pilot/tree/main/demo-data) |
| Salesforce code (server, app, harness engine, workflows) | [salesforce/](https://github.com/dsabharwal1980/esm-deal-pilot/tree/main/salesforce) |
| Document sources, diagrams and build scripts | [docs/source/](https://github.com/dsabharwal1980/esm-deal-pilot/tree/main/docs/source) |

## What is in this repository

| Folder | Contents |
|---|---|
| [`videos/`](videos) | Narrated walk-throughs of both use cases, recorded on the live org: [`ESM_Reimagined_UC1_Desk_Sale.mp4`](videos/ESM_Reimagined_UC1_Desk_Sale.mp4) (about 8 min) and [`ESM_Reimagined_UC2_Multi_Site.mp4`](videos/ESM_Reimagined_UC2_Multi_Site.mp4) (about 10 min) |
| [`docs/`](docs) | **User Guide**, **Functional and Technical Architecture**, **Catalogue and Data Model**, **Demo Run Sheet** and **UC-2 Step by Step**, each as Word and PDF |
| [`docs/source/`](docs/source) | The Markdown sources, screenshots and diagrams of the documents, and the scripts that build them (pandoc + LibreOffice) and generate the data model and catalogue sections from the metadata |
| [`demo-data/`](demo-data) | The demo customers, site lists (UC2-A 50 sites, UC2-B 3 new stores, UC2-C 8 sites, UC2-D a list with errors) and the customers' order enrichment documents, as Excel and CSV; see `00_README_Demo_Files.md` |
| [`salesforce/deal-pilot/`](salesforce/deal-pilot) | ESM Deal Pilot server: Apex (Deal Pilot API, Meta Harness, Deal Agents, adapters, MCP tool actions, tests), objects and fields, settings, capability records, permission sets |
| [`salesforce/app/`](salesforce/app) | The React UI bundle `esmDealPilot` (source; `npm install && npm run build`), the Lightning app, the MCP server definition and agent bundles. Also the earlier `esmAgenticWorkspace` and `esmWorkingCartCoworker` bundles it grew from |
| [`salesforce/harness-engine/`](salesforce/harness-engine) | The ESM Harness Engine as deployed: the governed ground → try → apply → verify → undo engine, its adapters (`EsmHA_*`), the Coworker actions (`EsmHX_*`), the run object, the registry type and all 75 capability records |
| [`salesforce/workflows/`](salesforce/workflows) | `EsmWorkflows` (workflows and bid governance) |
| [`tools/`](tools) | UI build and deploy script, the demo data generator, and the scripts that record and narrate the videos |

## Architecture in one picture

![Functional architecture by layer](docs/source/img2/arch_functional.png)

Six layers: the experience (app, Agentforce Coworker, Slack, MCP assistants) → one **Deal Pilot API** (`/esmnx/v1`, runs as the person) → the **Meta Harness** (tasks, turns, delegations, write intents with operation keys, approvals, ordered processes) → **Deal Agents** (briefing, quote planning, deal path, desk sale, site groups, approvals, enrichment, …) → the **ESM Harness Engine** (75 registered capabilities) → **ESM**, the system of record. Details in [`docs/ESM_Deal_Pilot_Architecture.pdf`](docs/ESM_Deal_Pilot_Architecture.pdf).

## Deploying

Requirements: an org with ESM (Communications Cloud, `vlocity_cmt`) release 264 or later and Salesforce CLI. Order: `salesforce/harness-engine`, then `salesforce/workflows`, then `salesforce/deal-pilot`, then the app (build the UI bundle first: see `tools/deploy_ui.sh`). Deploy with `RunSpecifiedTests` and the test classes named in the architecture document (section 13). The catalogue (offers, components, attribute pricing matrix, promotions) is described in the Catalogue and Data Model document; BT's services are simulated behind one connection (`EsmNx_BtServices`, setting *BT Services Mode*). Submitting orders to fulfilment needs ESM release 266.

Scripts under `tools/` use placeholders (`YOUR-ORG`, `YOUR-ORG-ALIAS`) for the org; replace them with your own.

## Status and limits

Built and run end to end in a Salesforce demo org (ESM release 264), December 2026. Simulated BT services, approval levels, the bid governance threshold and the distance and construction prices are assumptions to confirm with BT. The demo customers, addresses and contacts are fictional. Known limits are listed in section 15 of the architecture document.
