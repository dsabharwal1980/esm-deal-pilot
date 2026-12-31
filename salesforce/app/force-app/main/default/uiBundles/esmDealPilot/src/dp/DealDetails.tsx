import { useEffect, useState } from 'react';
import { FileText, Loader2, X } from 'lucide-react';
import { nx, type Desk, type Override, type SitesView } from '@/api/nx';
import Enrichment from './Enrichment';
import SiteEnrichment from './SiteEnrichment';
import OrderDetails from './OrderDetails';

/**
 * What was entered, on demand: the deal page stays uncluttered, and the seller opens the details when needed (from a deal path step,
 * the Details button, or by asking Coworker "show the contract details"). Read only; changes are asked of Coworker.
 */
export type DetailSection = 'basket' | 'contract' | 'checkout' | 'order' | 'planning' | 'site';
const LABEL: Record<DetailSection, string> = { site: 'Site', basket: 'Basket', contract: 'Contract', checkout: 'Checkout', order: 'Order and enrichment', planning: 'Sites and planning' };
const fmt = (d?: string) => (d ? new Date(d).toLocaleString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' }) : '');
const Row = ({ k, v }: { k: string; v?: React.ReactNode }) => (v == null || v === '' ? null : <div className="grid grid-cols-[11rem_minmax(0,1fr)] gap-2 border-t border-gray-100 py-1.5 text-sm"><dt className="text-ink-2">{k}</dt><dd className="text-ink">{v}</dd></div>);

function Overrides({ ov, approval, money }: { ov?: Record<string, Override>; approval?: { status: string; reasons?: string[]; history?: { status: string; at: string; by: string; note?: string }[] }; money: (n?: number) => string }) {
  const list = Object.values(ov ?? {});
  return (<dl>
    <Row k="Approval" v={approval ? `${approval.status}${approval.reasons?.length ? ': ' + approval.reasons.join('; ') : ''}` : undefined} />
    {list.map((o, i) => <Row key={i} k={approval && !/^(Approved|Auto)/.test(approval.status) ? 'Seller override (requested, pending approval)' : 'Seller override'} v={`${o.label}: ${o.label.startsWith('meal deal') ? o.value + '%' : money(o.value)}${o.list != null ? ` instead of ${o.label.startsWith('meal deal') ? o.list + '%' : money(o.list)}` : ''}${o.pct ? ` (${o.pct}% below the catalogue price)` : ''}${o.reason ? ` · ${o.reason}` : ''}${o.by ? ` · ${o.by}` : ''}`} />)}
    <Row k="Approval history" v={(approval?.history ?? []).map((h) => `${h.status} by ${h.by}, ${fmt(h.at)}${h.note ? ' (' + h.note + ')' : ''}`).join(' · ')} />
  </dl>);
}

export default function DealDetails({ quoteId, multiSite, section, money, onSection, onClose, refreshKey }: {
  quoteId: string; multiSite: boolean; section: DetailSection; refreshKey?: number; money: (n?: number) => string; onSection: (s: DetailSection) => void; onClose: () => void;
}) {
  const [desk, setDesk] = useState<Desk | null>(null);
  const [sites, setSites] = useState<SitesView | null>(null);
  const [err, setErr] = useState('');
  const [tick, setTick] = useState(0);
  const reload = () => setTick((t) => t + 1);
  useEffect(() => {
    setErr('');
    if (multiSite) nx.sites(quoteId).then(setSites).catch((e) => setErr(String(e.message ?? e)));
    // contract, billing and credit: the same record for a desk sale and a multi-site quote (one contract for all sites)
    nx.desk(quoteId).then(setDesk).catch((e) => { if (!multiSite) setErr(String(e.message ?? e)); });
  }, [quoteId, multiSite, refreshKey, section, tick]);
  const tabs: DetailSection[] = multiSite ? ['planning', 'contract', 'checkout', 'order'] : ['site', 'basket', 'contract', 'checkout', 'order'];
  const s = tabs.includes(section) ? section : tabs[0];
  const c = desk?.checkout, k = desk?.contract, cfg = desk?.config ?? {};
  const site = desk?.sites?.find((x) => x.id === desk.siteId) ?? desk?.sites?.[0];

  return (
    <section id="q-details" className="grid scroll-mt-4 gap-2 rounded-xl border border-gray-200 bg-white p-4 shadow-sm" aria-label="Details">
      <div className="flex flex-wrap items-center gap-2">
        <FileText className="size-4 text-brand" /><h2 className="text-sm font-semibold text-ink">Details</h2>
        <div className="flex flex-wrap gap-1">{tabs.map((t) => <button key={t} onClick={() => onSection(t)} className={'rounded-full px-2.5 py-0.5 text-xs ' + (t === s ? 'bg-navy text-white' : 'bg-page text-ink-2 hover:text-ink')}>{LABEL[t]}</button>)}</div>
        <button onClick={onClose} className="ml-auto rounded p-1 text-ink-2 hover:bg-page" aria-label="Close details"><X className="size-4" /></button>
      </div>
      <p className="text-xs text-ink-2">What was entered, as ESM holds it. To change anything, tell Coworker; it prepares the change for you to apply.</p>
      {err && <p className="rounded bg-red-50 p-2 text-sm text-red-800">{err}</p>}
      {!err && !desk && !sites && <p className="flex items-center gap-2 text-sm text-ink-2"><Loader2 className="size-4 animate-spin" />Reading the details…</p>}

      {desk && s === 'site' && (<dl>
        <Row k="Site" v={site ? `${site.name}${site.street ? ', ' + site.street : ''}${site.city ? ', ' + site.city : ''} ${site.postcode ?? ''}` : 'Not added yet'} />
        <Row k="What the line can take" v={desk.qual ? `${desk.qual.label}${desk.qual.maxSpeed ? `, up to ${desk.qual.maxSpeed >= 1000 ? desk.qual.maxSpeed / 1000 + ' Gbps' : desk.qual.maxSpeed + ' Mbps'}` : ''} (line checker, simulated)` : 'Checked when the basket is prepared'} />
        <Row k="Company size" v={desk.employees != null ? `${desk.employees} employees` : undefined} />
        <Row k="Working line" v={desk.qual?.workingLine ? `${desk.qual.workingLine.type} line ${desk.qual.workingLine.ref}${desk.takeover ? ' · taken over (no engineer visit)' : ' · new line unless taken over'}` : undefined} />
        <Row k="Switching (winback)" v={desk.switching ? `From ${desk.switching.provider}${desk.switching.contractEnd ? `, contract ends ${desk.switching.contractEnd}` : ''} · termination charge estimate ${money(desk.switching.etc)} · BT switching credit ${money(desk.switching.credit)}` : undefined} />
        <Row k="Activation date" v={desk.crd ? new Date(desk.crd).toLocaleDateString('en-GB', { day: 'numeric', month: 'long', year: 'numeric' }) : undefined} />
      </dl>)}

      {desk && s === 'basket' && (desk.onQuote?.roots?.length ? (<div className="grid gap-2">
        {desk.onQuote.roots.map((r) => (
          <div key={r.id} className="rounded-lg border border-gray-200 p-2 text-sm">
            <div className="flex justify-between gap-2"><b>{r.name}{r.quantity && r.quantity > 1 ? ` × ${r.quantity}` : ''}</b><span className="tabular-nums">{money(r.monthly)} a month{r.oneTime ? ` · ${money(r.oneTime)} one-off` : ''}</span></div>
            {r.monthlyList != null && r.monthlyList !== r.monthly && <p className="text-xs text-ink-2">List {money(r.monthlyList)}{(r.adjustments ?? []).map((a, i) => <span key={i}> · {a.value}%{a.promotion ? ` ${a.promotion}` : ''}</span>)}</p>}
            {(r.children ?? []).length > 0 && <p className="mt-1 text-xs text-ink-2">With: {(r.children ?? []).map((ch) => `${ch.name}${ch.quantity && ch.quantity > 1 ? ' × ' + ch.quantity : ''}`).join(', ')}</p>}
          </div>))}
        <dl><Row k="Meal deal" v={desk.mealDeal.applied ? `${desk.mealDeal.applied.name}${desk.mealDeal.applied.pct ? ` (${desk.mealDeal.applied.pct}%)` : ''}${desk.mealDeal.endsOn ? `, until ${desk.mealDeal.endsOn}` : ''}` : desk.mealDeal.eligible ? 'Eligible, not applied' : 'Not eligible'} />
          <Row k="Launch offer" v={desk.mealDeal.launch ? desk.mealDeal.launch.name : undefined} />
          <Row k="Total" v={`${money(desk.onQuote.monthly)} a month · ${money(desk.onQuote.oneTime)} one-off${desk.approval && !/^(Approved|Auto)/.test(desk.approval.status) ? ' (requested price, pending approval)' : ''}`} /></dl>
        <Overrides ov={desk.overrides} approval={desk.approval} money={money} />
      </div>) : <p className="text-sm text-ink-2">No basket yet.</p>)}

      {desk && s === 'contract' && (<dl>
        <Row k="Status" v={k?.status === 'None' ? 'Not sent yet' : k?.status} />
        <Row k="Contract ID" v={k?.id} />
        <Row k="Signer" v={k?.contactName ? `${k.contactName}${k.channel ? ` (by ${k.channel.toUpperCase() === 'SMS' ? 'SMS' : k.channel})` : ''}` : undefined} />
        <Row k="Sent to" v={[k?.contactEmail, k?.contactPhone].filter(Boolean).join(' · ')} />
        <Row k="Sent" v={fmt(k?.sentAt)} /><Row k="Valid until" v={fmt(k?.validUntil)} /><Row k="Signed" v={fmt(k?.signedAt)} />
        <Row k="Pre-contract document" v={k?.documentUrl ? <a href={k.documentUrl} target="_blank" rel="noreferrer" className="text-brand hover:underline">Open the PDF</a> : undefined} />
        <Row k="Sites on the contract" v={(k as { sites?: { id: string }[] } | undefined)?.sites ? `${((k as { sites?: { id: string }[] }).sites ?? []).filter((x) => x.id !== 'quote').length} sites (one contract for all sites; the PDF lists each site by site group)` : undefined} />
        <Row k="Earlier versions" v={(k?.history ?? []).length ? (k!.history!).map((h) => `${h.id}: ${h.status}`).join(' · ') : undefined} />
      </dl>)}

      {desk && s === 'checkout' && (<dl>
        <Row k="Site contact" v={[cfg.siteContact, cfg.sitePhone].filter(Boolean).join(' · ')} />
        <Row k="Hub delivery" v={cfg.hubDelivery || c?.delivery?.address} />
        <Row k="Hazards and access" v={cfg.accessInfo} />
        <Row k="Phone number" v={[cfg.numberChoice, cfg.portNumber ? `number to keep ${cfg.portNumber}` : (cfg.areaCode ? `area code ${cfg.areaCode}` : ''), cfg.donor ? `current provider ${cfg.donor}` : '', cfg.directory].filter(Boolean).join(' · ')} />
        <Row k="Emergency address" v={cfg.emergencyAddress} />
        <Row k="Installation (AiR)" v={[cfg.airAccessHours && `access ${cfg.airAccessHours}`, cfg.airConsent && `landlord consent: ${cfg.airConsent}`, cfg.airParking && `parking: ${cfg.airParking}`, cfg.airPower && `power near the hub: ${cfg.airPower}`, cfg.airFloor && `floor/room: ${cfg.airFloor}`].filter(Boolean).join(' · ')} />
        {Object.entries(c?.appointments ?? {}).map(([kind, a]) => <Row key={kind} k={kind === 'openreach' ? 'Openreach appointment' : 'Appointment (' + kind + ')'} v={`${a.slot}${a.ref ? ` · ref ${a.ref}` : ''}`} />)}
        <Row k="Billing" v={[c?.billing?.method, c?.billing?.ddBy ? `mandate by the ${c.billing.ddBy}` : '', c?.billing?.ddStatus, c?.billing?.address].filter(Boolean).join(' · ')} />
        <Row k="Billing accounts" v={(c?.billing as { by?: string; accounts?: Record<string, { ref: string; name: string }> } | undefined)?.accounts ? `${(c!.billing as { by?: string }).by ?? ''}: ${Object.values((c!.billing as { accounts: Record<string, { ref: string; name: string }> }).accounts).length} account(s), e.g. ${Object.values((c!.billing as { accounts: Record<string, { ref: string; name: string }> }).accounts).slice(0, 3).map((a) => `${a.ref} (${a.name})`).join(', ')}` : undefined} />
        <Row k="Director" v={c?.director?.name ? `${c.director.name}${c.director.dob ? ' · date of birth on file' : ''}` : undefined} />
        <Row k="Credit check" v={c?.credit ? `${c.credit.status}${c.credit.ref ? ` · ref ${c.credit.ref}` : ''}${c.credit.at ? ` · ${fmt(c.credit.at)}` : ''}` : undefined} />
        <Row k="Opportunity" v={c?.opportunityClosed ? (/^\d{4}-\d\d-\d\d/.test(c.opportunityClosed) ? `Closed as won, ${fmt(c.opportunityClosed)}` : c.opportunityClosed) : undefined} />
      </dl>)}

      {s === 'order' && (<div className="grid gap-2">
        {desk && <dl>
          <Row k="Customer order reference" v={desk.masterRef ?? 'Given when the contract is sent; the sub-order references follow when it is signed'} />
          {(c?.orders?.productRefs ?? []).slice(0, 12).map((p) => <Row key={p.ref} k={p.product} v={`${p.ref} (part of ${desk.masterRef ?? '…'})`} />)}
          {(c?.orders?.productRefs ?? []).length > 12 && <Row k="More sub-orders" v={`${(c?.orders?.productRefs ?? []).length - 12} more, one per site (see Sites and planning)`} />}
          {(c?.orders?.orders ?? []).map((o) => <Row key={o.id} k={o.primary ? 'Master order' : 'Order'} v={`${o.number} · ${o.status}`} />)}
          <Row k="Messages to the customer" v={(c?.kcis ?? []).length ? <ul className="grid gap-0.5">{(c!.kcis!).map((m, i) => <li key={i}>{fmt(m.at)} · <b>{m.type}</b> by {m.channel}{(m as { text?: string }).text ? `: ${(m as { text?: string }).text}` : ''}</li>)}</ul> : undefined} />
        </dl>}
        {/* desk and multi-site: order details per site from the customer's documents (prepared, reviewed, applied); mobile fleets: porting forms and SIM lists per line */}
        {desk || sites ? <SiteEnrichment quoteId={quoteId} onChanged={reload} /> : <Enrichment quoteId={quoteId} />}
        {(desk || sites) && <OrderDetails quoteId={quoteId} multiSite={multiSite} refreshKey={tick + (refreshKey ?? 0)} />}
      </div>)}

      {sites && s === 'planning' && (<div className="grid gap-2 text-sm">
        <Overrides ov={sites.overrides} approval={sites.approval} money={money} />
        <div className="max-h-80 overflow-auto rounded border border-gray-200">
          <table className="w-full text-left text-xs">
            <thead className="sticky top-0 bg-gray-50 text-ink-2"><tr><th className="p-1.5">Site</th><th className="p-1.5">Site group</th><th className="p-1.5">Contact</th><th className="p-1.5">Installation location</th><th className="p-1.5">Date</th><th className="p-1.5">Line</th><th className="p-1.5">Billing account</th><th className="p-1.5">Sub-order</th><th className="p-1.5">Missing</th></tr></thead>
            <tbody>{sites.sites.map((x) => (
              <tr key={x.id} className="border-t border-gray-100"><td className="p-1.5 font-medium">{x.name}</td><td className="p-1.5">{x.groupName ?? '—'}</td>
                <td className="p-1.5">{[x.plan?.siteContact, x.plan?.sitePhone].filter(Boolean).join(' · ')}</td><td className="p-1.5">{x.plan?.installLocation}</td>
                <td className="p-1.5">{x.date ? `${x.date.type === 'appointment' ? 'Openreach ' : 'Activation '}${x.date.slot}` : ''}</td>
                <td className="p-1.5">{x.line ? `${x.line.fttp ? 'FTTP' : 'SoGEA'}${x.line.maxSpeed ? ' ' + x.line.maxSpeed + ' Mbps' : ''}${x.line.workingLine ? ' · working line' : ''}` : ''}</td>
                <td className="p-1.5">{x.billingAccount ?? ''}</td>
                <td className="p-1.5" title={(x.messages ?? []).map((m) => m.text).join('\n')}>{x.subRef ?? ''}{(x.messages ?? []).length > 0 && <span className="ml-1 text-ink-2">· {(x.messages ?? []).length} message{(x.messages ?? []).length === 1 ? '' : 's'}</span>}</td>
                <td className={'p-1.5 ' + (x.missing?.length ? 'text-amber-800' : 'text-green-700')}>{x.missing?.length ? x.missing.join(', ') : 'Ready'}</td></tr>))}</tbody>
          </table>
        </div>
      </div>)}
    </section>
  );
}
