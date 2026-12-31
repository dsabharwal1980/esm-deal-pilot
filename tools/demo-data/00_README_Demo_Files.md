# ESM Reimagined demo files: which file for which step

Every spreadsheet comes as .xlsx and .csv (same content). The demo run sheet has the exact clicks and sentences.

## Use case 1: desk sale (Kirkgate Bakery and variants)

| File | When to use it | Where in the app |
|---|---|---|
| UC1_Desk_Sale_Demo_Customers_and_Script.xlsx | Before the demo: the six customers (UC1-A to UC1-F), every step and sentence, the line check by postcode | Read it; nothing to upload |
| UC1_Desk_Sale_Demo_Customers.csv, UC1_Desk_Sale_Steps_and_Sentences.csv | The same as CSV | |
| ENRICH-UC1_Kirkgate_site_survey.xlsx | UC1-A, after checkout and before the orders: site contact and phone, hazards, floor and room, access hours, landlord consent, parking, power near the hub | Details › Order and enrichment › Read a customer document |
| ENRICH-UC1_Kirkgate_number_porting.xlsx | The same step: number to keep (0113 496 0777), current provider (Vodafone), directory listing | Add another document (or pick both files together) |

## Use case 2: multi-site with site groups

| Demo | Site list (to build the quote) | Order enrichment (after planning, before the orders) |
|---|---|---|
| A · Northgate Retail Group, 50 sites (main demo) | UC2-A_Northgate_Retail_Group_50_sites.xlsx: 40 stores, 6 regional offices, 4 warehouses; all 50 rows ready | ENRICH-UC2-A_Northgate_site_contacts, _group_standards, _network_details |
| B · Northgate, 3 new stores (forwards and backwards) | UC2-B_Northgate_3_new_stores.xlsx: upload to the same Northgate quote; only the 3 stores are added | ENRICH-UC2-B_Northgate_site_contacts, _group_standards, _network_details |
| C · Aire Valley Dental Group, 8 sites (short demo) | UC2-C_Aire_Valley_Dental_8_sites.xlsx: head office, 6 practices, a laboratory; all 8 ready | ENRICH-UC2-C_Aire_Valley_Dental_site_contacts, _group_standards, _network_details |
| D · Pennine Leisure Clubs, 12 sites with errors | UC2-D_Pennine_Leisure_12_sites_with_errors.xlsx: Ecclesall written as Leeds (S11), Barnsley without a postcode, Doncaster listed twice | ENRICH-UC2-D_Pennine_Leisure_site_contacts, _group_standards, _network_details (rows for sites not on the quote show as not matched) |

Site lists: New deal › From a document (or Documents), Choose a file. Enrichment: Details › Order and enrichment › Read a customer document, pick the three files together.

## What the three enrichment documents hold (use case 2)

| Document | One row per | Columns | Saved in ESM on |
|---|---|---|---|
| _site_contacts | Site (by name, postcode as a fallback) | Site contact, contact phone, installation location | Quote member and a Contact on the account; the site's Premises |
| _group_standards | Site group (Store, Regional office, Warehouse, Practice, Club…; for Northgate also Flagships and Retail Parks, the groups made in Part 2 of the UC-2 guide) | Access hours, parking, power near the hub, hazards and access; NTE location, customer handoff, VLAN ID, router location, monitoring alert contact | Premises for the site details; the product lines for the technical attributes |
| _network_details | Site | Customer LAN range for every site; the first site of each list also has its own NTE location, VLAN, installation location and access point location (they win over its group's standard) | BT Net Port (LAN range, VLAN), BT Net Access (NTE), Managed Wi-Fi (access point); Premises (installation location) |

Where each technical attribute sits: monitoring alert contact on the BT Net Managed root; NTE location and customer handoff on BT Net Access; LAN range and VLAN on BT Net Port; router location on the Managed Router; access point location on Managed Wi-Fi. On the single BT Net offers (100M, 1G, 1G Resilient, 10G) they sit on the offer line itself.

After applying, open Order details on the first site of the list and use Copy to similar sites to copy its shared values (handoff, VLAN, alert contact) to a site group.

Contact names in the site contact files are unique across all four lists.
