/** ESM Deal Pilot: the agent-led layer (Today, document plans, fleet, deal desk, readiness, activity) through /esmnx/v1. */
import { harnessFetch } from './harness';

const NX = '/services/apexrest/esmnx/v1';
async function call<T>(method: 'GET' | 'POST', path: string, body?: unknown): Promise<T> {
  const f = await harnessFetch();
  const res = await f(NX + path, { method, headers: { Accept: 'application/json', 'Content-Type': 'application/json' }, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let json: any = null;
  try { json = text ? JSON.parse(text) : null; } catch { throw new Error('ESM Deal Pilot could not read the answer.'); }
  if (!res.ok || (json?.error && Object.keys(json).length === 1)) throw new Error(json?.error ?? (Array.isArray(json) ? json[0]?.message : null) ?? `Request failed (${res.status})`);
  return json as T;
}
const q = (o: Record<string, unknown>) => Object.entries(o).filter(([, v]) => v !== undefined && v !== null && v !== '').map(([k, v]) => `${k}=${encodeURIComponent(String(v))}`).join('&');
export const key = () => (globalThis.crypto?.randomUUID?.() ?? `${Date.now()}-${Math.random()}`);

export type Tile = { key: string; title: string; count: number; detail: string };
export type TodayQuote = { id: string; name: string; account?: string; status?: string; reason: string; sites: number; access: number; noOffer: number; lines: number; pending: number; ready: boolean; monthly?: number; expires?: string; modified?: string; prepared: number };
export type Prepared = { kind: 'change' | 'plan' | 'process' | 'counter' | 'card'; runId?: string; taskId?: string; cardId?: string; quoteId?: string; quoteName?: string; title: string; detail?: string; status?: string; by?: string; when?: string; category?: string; workflow?: string; capability?: string };
export type QuoteApproval = { quoteId: string; quoteName: string; quoteNumber?: string; customer?: string; role: string; status: string; reasons?: string[]; overrides?: { label?: string; list?: number; value?: number; pct?: number; reason?: string; by?: string }[]; monthly?: number; sites?: number; requestedBy?: string; since?: string; note?: string };
export type Approval = { discountId: string; name: string; quoteId: string; quoteName: string; customer?: string; reason?: string; requestedBy?: string; since?: string; counterMatch?: string };
export type Today = { greeting: string; lead: string; tiles: Tile[]; prepared: Prepared[]; approvals: Approval[]; quotes: TodayQuote[]; currency?: string };
export type ProcessStep = { label: string; capability: string; state: string; runId?: string; note?: string; auto?: boolean };
export type TaskStatus = { taskId: string; name: string; kind: string; title: string; status: string; progress?: number; progressText?: string; quoteId?: string; quoteName?: string; steps: ProcessStep[]; mode?: string; error?: string };
export type Suggestion = { label: string; value: string | null; confidence?: number };
export type PlanRow = { id: string; row: number; site?: string; street?: string; city?: string; postcode?: string; group?: string; requested?: string; status: string; locationConfidence?: number;
  suggestions: Suggestion[]; offer?: string; offerConfidence?: number; offerSuggestions: Suggestion[]; decision: string; note?: string; created?: boolean;
  issue?: string; fixLabel?: string; fixConfidence?: number; fix?: Record<string, string> };
export type PlanSummary = { extracted: number; matched: number; newSites: number; needsInput: number; duplicates: number; created: number; rejected: number; accepted: number; pending: number;
  groups: { group: string; offer?: string; sites: number }[]; cities: string[]; issues?: PlanIssue[]; document?: { notSiteRequest: boolean; why: string } | null };
export type JourneyStep = { key: string; no: number; label: string; state: 'done' | 'current' | 'todo' | 'skipped'; why?: string; hint?: string; screen: string; ask?: string | null; /** the exact action behind the suggestion */ prepare?: { capability: string; inputs: Record<string, unknown>; kind?: string }; /** a hint when only the seller knows the answer */ placeholder?: string | null };
export type Journey = { enabled: boolean; type?: 'single' | 'small' | 'large' | 'mobile' | 'desk' | 'multisite'; typeLabel?: string; detected?: string; detectedLabel?: string; sites?: number; steps?: JourneyStep[]; current?: string; fit?: string;
  grow?: { to: string; toLabel: string; sites: number; text: string } };
export type ProposalOption = { id: string; letter: string; name: string; status?: string; monthly: number; oneTime: number; sites: number; lines: number; discounts: number; current: boolean; sent: boolean; lowest: boolean; marginPct?: number | null };
export type Proposals = { options: ProposalOption[]; base: string; view: 'seller' | 'customer'; note: string };
export type PricingDiscount = { id: string; name: string; status: string; charge: 'recurring' | 'oneTime'; label?: string; appliesTo?: unknown; applied: boolean };
export type PricingAdjustment = { id: string; lineId: string; offer?: string; site?: string; charge: 'recurring' | 'oneTime'; method: string; value: number; label: string };
export type Pricing = { discounts: PricingDiscount[]; adjustments: PricingAdjustment[]; summary: { discounts: number; recurringDiscounts: number; oneTimeDiscounts: number; waitingApproval: number; approvedNotApplied: number; adjustments: number; recurringAdjustments: number; oneTimeAdjustments: number } };
export type PlanIssue = { issue: string; rows: number; fixable: number; confidence?: number; needsCustomer?: boolean; hint?: string };
export type PlanPage = { rows: PlanRow[]; total: number; page: number; size: number; summary: PlanSummary; task: TaskStatus };
export type DeskAddon = { productId: string; name: string; code: string; min?: number; max?: number; defaultQty?: number; monthly?: number; oneTime?: number };
export type DeskOffer = { id: string; name: string; code: string; family: 'Broadband' | 'Digital Voice'; tech?: string; speed?: number; tier?: string; monthly?: number; oneTime?: number; available: boolean; reason?: string; addons: DeskAddon[] };
export type DeskLine = { id: string; productId: string; name: string; code?: string; quantity?: number; lineNumber?: string; monthly?: number; oneTime?: number; monthlyList?: number; adjustments?: { value: number; promotion?: string }[]; children?: DeskLine[] };
export type DeskLines = { roots: DeskLine[]; monthly: number; oneTime: number; monthlyList?: number; count: number };
export type DeskQual = { workingLine?: { type: string; ref: string; status?: string } | null; scenario: string; label: string; fttp: boolean; gold: boolean; sogea: boolean; maxSpeed: number; workingLines: number; site?: string; postcode?: string };
export type DeskDeal = { code: string; name: string; mode: 'promotion' | 'adjustment'; note?: string; pct?: number };
export type DeskContract = { status: 'None' | 'Sent' | 'Signed' | 'Expired' | 'Out of date' | 'Superseded'; id?: string; sentAt?: string; validUntil?: string; signedAt?: string; contactName?: string; contactEmail?: string; channel?: string; contactPhone?: string; documentId?: string; documentUrl?: string;
  lines?: DeskLine[]; history?: { id: string; status: string; sentAt?: string; signedAt?: string }[] };
export type Desk = { journey?: string | null; switching?: { provider: string; contractEnd?: string; monthsLeft?: number; etc?: number; credit?: number; noticeDays?: number } | null; takeover?: { type: string; ref: string; installType?: string } | null; quote: { id: string; name: string; number: string; status: string; account?: string }; employees?: number | null; crd?: string | null; variant: 'exclusive' | 'combinable';
  sites: { id: string; name: string; street?: string; city?: string; postcode?: string }[]; siteId?: string; qual?: DeskQual | null; scenarios: { key: string; label: string }[];
  catalogue: DeskOffer[]; cartId?: string | null; basket?: DeskLines | null; onQuote?: DeskLines | null;
  mealDeal: { eligible: boolean; hasBroadband: boolean; hasVoice: boolean; variant: string; applied?: DeskDeal | null; launch?: DeskDeal | null; endsOn?: string };
  masterRef?: string; config?: Record<string, string>; overrides?: Record<string, Override>; approval?: { status: string; reasons: string[]; role?: string; history?: { status: string; at: string; by: string; note?: string }[] }; contract: DeskContract; stage: string; blockers: string[]; checkout?: DeskCheckout };
export type DeskCheckout = { delivery?: Record<string, string>; billing?: { address?: string; method?: string; ddBy?: string; ddStatus?: string }; director?: { name?: string; dob?: string };
  appointments?: Record<string, { slot: string; ref: string; bookedAt?: string; source?: string }>; credit?: { status: string; note?: string; score?: number; ref?: string; at?: string; source?: string };
  kcis?: { at: string; type: string; text: string; channel: string }[]; opportunityClosed?: string; opportunityNote?: string; needs: { openreach: boolean; expert: boolean }; slots: string[];
  contacts: { id: string; name: string; email?: string; phone?: string; title?: string }[]; offers: { code: string; name: string; valid: boolean; endsOn?: string }[];
  orders: { productRefs: { product: string; ref: string }[]; orders: { id: string; number: string; status: string; primary: boolean }[]; kcis: { type: string; text: string }[] } };
export type Risk = { label: string; level: 'low' | 'medium' | 'high'; text: string };
export type Review = { discountId: string; name: string; quoteId: string; quoteName: string; customer?: string; reason?: string; requestedBy?: string; status?: string;
  discount: { label: string; percent?: number; amount?: number; charge?: string }; margin: { monthlyBefore: number; monthlyAfter: number; takesOff: number; marginBefore?: number; marginAfter?: number };
  threshold: number; belowThreshold: boolean; risks: Risk[]; summary: string; recommendation: string };
export type CheckItem = { label: string; detail?: string; count?: number; severity?: string; fix?: { ask?: string; screen?: string; filter?: unknown } };
export type Readiness = { ready: boolean; blocking: CheckItem[]; open: CheckItem[]; done: CheckItem[]; willCreate: { master: number; suborders?: number; forLocations?: number }; headline: string };
export type ActivityItem = { taskId?: string; taskKind?: string; kind: 'change' | 'decision' | 'process'; title: string; status: string; by?: string; via?: string; when?: string; runId?: string; trace?: string; detail?: string; key?: string };
export type Card = { id: string; type: string; title: string; quoteId?: string; quoteName?: string; counter?: number; comment?: string; discountId?: string; when?: string; status?: string; decision?: string; approver?: string; body?: any };
export type DealStart = { situation: 'prospect' | 'choose' | 'renewal' | 'existing' | 'new_business'; title: string; why?: string; path?: string; accountId?: string; customer?: string; assets?: number; ending?: number;
  openQuotes?: { id: string; name: string; status: string }[]; opportunities?: { id: string; name: string; stage: string }[]; options?: { label: string; value: string; detail?: string }[]; installedBase?: any };
export type EnrichmentRow = { Id: string; Member_Ref__c?: string; Subscriber__c?: string; Billing_Id__c?: string; Customer_Request_Date__c?: string; Number_Type__c?: string; MSISDN__c?: string; SIM_Type__c?: string; Donor_Operator__c?: string; Missing_Fields__c?: string; Source__c?: string; Status__c?: string };
export type SubscriberRow = { id: string; name: string; group?: string; groupId?: string; plan?: string; msisdn?: string; sim?: string; numberType?: string; donor?: string; missing?: string; createdDate?: string };
export type SubscriberPlan = { groupId: string; group: string; plan?: string | null; count: number; monthly: number; oneTime: number; perLine?: number };
export type ODField0 = { label: string; value?: string | null; where?: string };
export type ODField = ODField0 & { attr?: string };
export type OrderDetailsView = { sites: { id: string; name: string; address?: string; premises?: string | null; group?: string | null; fields: ODField[]; missing: string[] }[];
  lines: { id: string; product: string; code?: string; root?: string | null; rootId?: string; siteId?: string | null; site?: string | null; attributes: ODField[]; where: string }[]; orderLines: { id: string; product: string; order: string; attributes: ODField[]; where: string }[];
  orders: { number: string; status?: string; shipping?: string | null }[]; shipping?: string | null };
export type MemberCounts = { sites: number; subscribers: number; subscriberGroups?: string[]; features?: { deskSale: boolean; siteGroups: boolean } };
export type Subscribers = MemberCounts & { total: number; rows: SubscriberRow[]; plans: SubscriberPlan[]; ungrouped: number; enriched: number };
export type Enrichment = { rows: EnrichmentRow[]; count: number; missing: number; esim: number; subscribers: number; link?: string };

export const nx = {
  today: () => call<Today>('GET', '/today'),
  quotes: (tile: string) => call<{ quotes: TodayQuote[] }>('GET', `/quotes?${q({ tile })}`).then((r) => r.quotes),
  task: (id: string) => call<TaskStatus>('GET', `/task?id=${id}`),
  retry: (taskId: string, answers?: Record<string, unknown>) => call<TaskStatus>('POST', '/process/retry', { taskId, answers }),
  undoProcess: (taskId: string) => call<TaskStatus>('POST', '/process/undo', { taskId }),
  planStart: (b: { quoteId?: string | null; customer?: string; fileName?: string; rows?: unknown[]; text?: string }) => call<TaskStatus>('POST', '/plan/start', { ...b, requestKey: key() }),
  plan: (p: { taskId: string; page?: number; size?: number; status?: string; group?: string; city?: string; search?: string; maxConfidence?: number; decision?: string; issue?: string }) => call<PlanPage>('GET', `/plan?${q(p)}`),
  planConfirm: (taskId: string) => call<{ summary: PlanSummary }>('POST', '/plan/confirm', { taskId }),
  pricing: (quoteId: string) => call<Pricing>('GET', `/pricing?${q({ quoteId })}`),
  removeAdjustments: (b: { quoteId: string; ids?: string[]; charge?: string; offer?: string; sites?: string }) => call<any>('POST', '/price/removeadjustments', b),
  removeDiscounts: (b: { quoteId: string; discounts?: string; charge?: string; status?: string }) => call<any>('POST', '/price/removediscounts', b),
  applyAllApproved: (quoteId: string) => call<TaskStatus>('POST', '/discount/applyapproved', { quoteId }),
  journey: (quoteId: string, as?: string) => call<Journey>('GET', `/journey?${q({ quoteId, as })}`),
  proposals: (quoteId: string, view?: 'seller' | 'customer') => call<Proposals>('GET', `/proposals?${q({ quoteId, view })}`),
  presentProposal: (quoteId: string, optionId: string, view?: string) => call<Proposals & { reply?: string }>('POST', '/proposals/present', { quoteId, optionId, view }),
  newVersion: (quoteId: string, name?: string) => call<any>('POST', '/version', { quoteId, name }),
  planFix: (taskId: string, b: { issue?: string; rowIds?: string[]; minConfidence?: number }) => call<{ fixed: number; summary: PlanSummary }>('POST', '/plan/fix', { taskId, ...b }),
  planUpdate: (taskId: string, rows: Record<string, unknown>[]) => call<{ summary: PlanSummary }>('POST', '/plan/update', { taskId, rows }),
  planAdd: (taskId: string, row: Record<string, unknown>) => call<{ summary: PlanSummary }>('POST', '/plan/add', { taskId, ...row }),
  planDecideAll: (taskId: string, decision: 'Accepted' | 'Rejected', filter: Record<string, unknown>) => call<{ decided: number; heldBack: number; summary: PlanSummary }>('POST', '/plan/decideall', { taskId, decision, ...filter }),
  planRematch: (taskId: string, rowIds: string[]) => call<{ summary: PlanSummary }>('POST', '/plan/rematch', { taskId, rowIds }),
  planApply: (taskId: string, version?: number, customer?: string) => call<TaskStatus>('POST', '/plan/apply', { taskId, version, customer }),
  planUndo: (taskId: string) => call<TaskStatus>('POST', '/plan/undo', { taskId }),
  fleet: (quoteId: string, plans: string, names?: string) => call<any>('POST', '/fleet', { quoteId, plans, names }),
  approvals: () => call<{ approvals: Approval[] }>('GET', '/approvals').then((r) => r.approvals),
  quoteApprovals: () => call<{ quoteApprovals?: QuoteApproval[] }>('GET', '/approvals').then((r) => r.quoteApprovals ?? []),
  review: (discountId: string) => call<Review>('GET', `/review?discountId=${discountId}`),
  decide: (discountId: string, decision: 'Approve' | 'Reject' | 'Counter', comments?: string, counterValue?: number) => call<{ ok: boolean; cardId: string }>('POST', '/discount/decide', { discountId, decision, comments, counterValue, requestKey: key() }),
  answerCounter: (cardId: string, accept: boolean) => call<any>('POST', '/discount/counter', { cardId, accept }),
  applyApproved: (quoteId: string, discountId: string) => call<TaskStatus>('POST', '/discount/applyapproved', { quoteId, discountId, requestKey: key() }),
  readiness: (quoteId: string) => call<Readiness>('GET', `/readiness?quoteId=${quoteId}`),
  activity: (quoteId: string) => call<{ items: ActivityItem[] }>('GET', `/activity?quoteId=${quoteId}`).then((r) => r.items),
  cards: (quoteId?: string) => call<{ cards: Card[] }>('GET', `/cards?${q({ quoteId })}`).then((r) => r.cards),
  card: (id: string) => call<Card>('GET', `/card?id=${id}`),
  dismiss: (id: string) => call<{ ok: boolean }>('POST', '/card/dismiss', { id }),
  startDeal: (b: { customer?: string; accountId?: string }) => call<DealStart>('POST', '/startdeal', b),
  enrichment: (quoteId: string) => call<Enrichment>('GET', `/enrichment?quoteId=${quoteId}`),
  subscribers: (quoteId: string, search = '', group = '') => call<Subscribers>('GET', `/subscribers?quoteId=${quoteId}&search=${encodeURIComponent(search)}&group=${encodeURIComponent(group)}`),
  desk: (quoteId: string) => call<Desk>('GET', `/desk?quoteId=${quoteId}`),
  version: () => call<{ build?: string | null }>('GET', '/version'),
  orderDetails: (quoteId: string) => call<OrderDetailsView>('GET', `/orderdetails?quoteId=${quoteId}`),
  deskBlockers: (quoteId: string) => call<{ blockers: string[] }>('GET', `/desk/blockers?quoteId=${quoteId}`),
  deskPost: (sub: string, body: Record<string, unknown>) => call<Desk>('POST', `/desk/${sub}`, { ...body, requestKey: key() }),
  sites: (quoteId: string) => call<SitesView>('GET', `/sites?quoteId=${quoteId}`),
  /** a quote by its order reference, a site's sub-order reference or a product sub-order reference */
  references: (q: string) => call<{ rows: RefRow[] }>('GET', `/references?q=${encodeURIComponent(q)}`).then((r) => r.rows),
  sitesPost: (sub: string, body: Record<string, unknown>) => call<any>('POST', `/sites/${sub}`, { ...body, requestKey: key() }),
  memberCounts: (quoteId: string) => call<MemberCounts>('GET', `/membercounts?quoteId=${quoteId}`),
  captureEnrichment: (quoteId: string, fileName: string, rows: unknown[]) => call<Enrichment>('POST', '/enrichment/capture', { quoteId, fileName, rows }),
  saveEnrichment: (rows: Partial<EnrichmentRow>[]) => call<Enrichment>('POST', '/enrichment/save', { rows }),
  prep: () => call<any>('POST', '/prep', {}),
  me: () => call<any>('GET', '/me'),
};

/** Multi-site (ESM Reimagined use case 2): site groups for membership; every site keeps its own lines and prices. */
export type SiteLine = { id: string; productId: string; name: string; code?: string; monthly: number; oneTime: number };
export type SiteDistance = { km: number; newBuildMetres: number; band: string; construction?: string | null; source?: string; checkedAt?: string; applied?: string };
export type RefRow = { id: string; name: string; account?: string; kind: string; ref: string; site?: string; siteId?: string; master?: string };
export type SiteRow = { line?: { label?: string; fttp?: boolean; maxSpeed?: number; workingLine?: { type: string; ref: string } | null } | null; broadband?: boolean; billingAccount?: string | null; subRef?: string | null; messages?: { at: string; type: string; text: string }[] | null; id: string; name: string; street?: string; city?: string; postcode?: string; groupId?: string | null; groupName?: string | null; esmGroup?: string | null; lines: SiteLine[];
  monthly: number; oneTime: number; distance?: SiteDistance | null; band?: string; bandMonthly?: number; construction?: string | null; constructionOneTime?: number; pricedBy?: string;
  override?: boolean; plan?: Record<string, string> | null; date?: { type: string; slot: string; ref: string; source?: string } | null; missing: string[] };
export type SiteGroupRow = { id: string; name: string; sites: number; products: { productId: string; name: string; sites: number; all: boolean }[] };
export type Override = { label: string; list?: number; value: number; pct?: number; reason?: string; by?: string; at?: string };
export type SharedGroupRow = { id: string; name: string; sites: number; sharedLines: number; products: string[] };
export type SitesView = { groups: SiteGroupRow[]; sharedGroups?: SharedGroupRow[]; overrides?: Record<string, Override>; sites: SiteRow[]; monthly: number; oneTime: number; groupLevelLines: number; catalogue: { distance: boolean; distanceBands?: { band: string; price: number }[]; constructionBands?: { band: string; price: number }[] }; offers: { id: string; name: string }[]; /** offers priced per site by distance (from the catalogue structure) */ distanceOffers?: string[];
  approval: { status: string; reasons: string[]; rules: string; history?: { status: string; at: string; by: string; note?: string }[] }; slots: string[]; activationDate: string;
  changes: { id: string; title: string; status: string; when: string; by: string; undo?: string | null }[] };
