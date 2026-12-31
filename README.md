# ESM Deal Pilot (Agent-led) · ESM Reimagined

An agent-led quote-to-order experience for enterprise sellers on **ESM (Salesforce Communications Cloud)**: agents prepare the work, ESM prices, checks and writes every change, and the seller supervises (apply, undo, approve). It implements the P0 stories of *PRD 268 ESM New Experience* and the two **ESM Reimagined** use cases built for BT:

- **Use case 1 · Desk sale:** broadband and Digital Voice for a small business, from New deal to the order in one conversation (line check, basket from the catalogue, meal deal, approval by level, contract, checkout, order enrichment from the customer's documents, orders).
- **Use case 2 · Multi-site:** a customer's 50-site spreadsheet into a priced quote with **site groups** (a label on each site, each site its own lines and price) and **distance pricing** (network distance and excess construction charges from the catalogue's attribute pricing matrix), site group changes with undo, overrides, approval and bid governance, one contract, installation planning per group, order enrichment onto ESM records and technical line attributes, copy to similar sites, billing per site group, and a sub-order per site.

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
