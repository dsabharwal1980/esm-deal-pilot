import { useEffect, useState } from 'react';
import { ChevronDown, ChevronRight, Copy, Loader2, MapPin, Truck } from 'lucide-react';
import { nx, type ODField, type OrderDetailsView } from '@/api/nx';

const SHARED = new Set(['custInterface', 'vlanId', 'alertContact', 'directory']);
const prepare = (capability: string, inputs: Record<string, unknown>, label: string) => window.dispatchEvent(new CustomEvent('dp-prepare', { detail: { capability, inputs, label } }));

/** a site's product lines, root first and its children under it, each with the technical attributes it carries; a root can be copied to similar sites */
function SiteLines({ v, siteId, site, multi }: { v: OrderDetailsView; siteId: string; site: string; multi: boolean }) {
  const mine = v.lines.filter((l) => l.siteId === siteId || (!multi && !l.siteId));
  const roots = [...new Set(mine.map((l) => l.rootId ?? l.id))];
  const [copyFrom, setCopyFrom] = useState<string | null>(null);
  const [picked, setPicked] = useState<Record<string, boolean>>({});
  const [target, setTarget] = useState('');
  const groups = [...new Set(v.sites.map((s) => s.group).filter(Boolean))] as string[];
  if (!mine.length) return null;
  return (<div className="mt-1 grid gap-1">
    <p className="text-xs font-semibold text-ink">Product lines: technical attributes</p>
    {roots.map((r) => { const fam = mine.filter((l) => (l.rootId ?? l.id) === r); const attrs = fam.flatMap((l) => l.attributes.map((a) => ({ ...a, product: l.product })));
      const root = fam.find((l) => !l.root) ?? fam[0];
      return (<div key={r} className="rounded border border-gray-100 px-2 py-1">
        <div className="flex flex-wrap items-center gap-2"><span className="text-xs font-semibold text-ink">{root.root ?? root.product}</span>
          {multi && <button onClick={() => { setCopyFrom(copyFrom === r ? null : r); setPicked(Object.fromEntries(attrs.filter((a) => a.attr).map((a) => [a.attr!, SHARED.has(a.attr!)]))); setTarget(groups.includes(v.sites.find((x) => x.id === siteId)?.group ?? '') ? v.sites.find((x) => x.id === siteId)!.group! : 'all'); }}
            className="ml-auto inline-flex items-center gap-1 rounded-full border border-brand/40 bg-white px-2 py-0.5 text-[11px] font-semibold text-brand"><Copy className="size-3" />Copy to similar sites</button>}</div>
        {fam.map((l) => <div key={l.id} className={l.root ? 'pl-3' : ''}>{l.root && <p className="text-[11px] text-ink-2">{l.product}</p>}<dl>{l.attributes.map((a, i) => <Val key={i} f={{ ...a, where: l.root ? 'Child line' : 'Root line' }} />)}</dl></div>)}
        {copyFrom === r && (<div className="mt-1 grid gap-1 rounded bg-page p-2 text-xs">
          <p className="text-ink-2">Copy from {site} to other {root.root ?? root.product} roots with the same children (child to child). Values that differ per site are off unless you tick them.</p>
          <div className="flex flex-wrap gap-x-3 gap-y-1">{[...new Map(attrs.filter((a) => a.attr).map((a) => [a.attr!, a])).values()].map((a) => (
            <label key={a.attr} className="flex items-center gap-1"><input type="checkbox" checked={!!picked[a.attr!]} onChange={(e) => setPicked({ ...picked, [a.attr!]: e.target.checked })} />{a.label}{a.value ? `: ${a.value}` : ' (not given)'}</label>))}</div>
          <label className="flex items-center gap-2">To <select value={target} onChange={(e) => setTarget(e.target.value)} className="rounded border border-gray-300 px-1 py-0.5">
            <option value="all">All sites</option>{groups.map((g) => <option key={g} value={g}>Site group: {g}</option>)}</select></label>
          <div className="flex gap-2"><button disabled={!Object.values(picked).some(Boolean)} onClick={() => { const labels = attrs.filter((a) => a.attr && picked[a.attr]).map((a) => a.label); prepare('Copy_Order_Details', { source: site, attributes: [...new Set(labels)].join(', '), target }, `Copy order details from ${site} to ${target === 'all' ? 'all sites' : target}`); setCopyFrom(null); }}
            className="rounded-full bg-brand px-3 py-1 font-semibold text-white disabled:opacity-50">Prepare the copy</button><button onClick={() => setCopyFrom(null)} className="rounded-full border border-gray-300 px-3 py-1">Cancel</button></div>
          <p className="text-[11px] text-ink-2">It is prepared for you to review on the quote, then Apply; Undo puts the previous values back.</p>
        </div>)}
      </div>); })}
  </div>);
}

/**
 * The order details as ESM holds them, read back from where each one is kept: the site (its Premises and the site contact on the quote member),
 * the product lines (their non-commercial attributes) and the order (delivery address; after ordering, the order lines). What is shown is what the order gets.
 */
const Val = ({ f }: { f: ODField }) => (
  <div className="grid grid-cols-[11rem_minmax(0,1fr)_8rem] gap-2 border-t border-gray-100 py-1 text-sm">
    <dt className="text-ink-2">{f.label}</dt><dd className={f.value ? 'text-ink' : 'text-amber-800'}>{f.value || 'not given yet'}</dd><dd className="text-right text-[11px] text-ink-2">{f.where}</dd>
  </div>);

export default function OrderDetails({ quoteId, multiSite, refreshKey }: { quoteId: string; multiSite: boolean; refreshKey?: number }) {
  const [v, setV] = useState<OrderDetailsView | null>(null);
  const [err, setErr] = useState('');
  const [open, setOpen] = useState<string | null>(null);
  const [onlyMissing, setOnlyMissing] = useState(false);
  useEffect(() => { nx.orderDetails(quoteId).then((d) => { setV(d); if (!multiSite && d.sites.length) setOpen(d.sites[0].id); }).catch((e) => setErr(String(e.message ?? e))); }, [quoteId, refreshKey, multiSite]);
  if (err) return <p className="rounded bg-red-50 p-2 text-xs text-red-800">{err}</p>;
  if (!v) return <p className="flex items-center gap-2 text-xs text-ink-2"><Loader2 className="size-3.5 animate-spin" />Reading the order details from ESM…</p>;
  const sites = onlyMissing ? v.sites.filter((s) => s.missing.length) : v.sites;
  const missingCount = v.sites.filter((s) => s.missing.length).length;
  return (
    <section className="grid gap-3 rounded-2xl border border-gray-200 bg-white p-4 shadow-sm" aria-label="Order details">
      <div><h3 className="font-bold text-ink">Order details</h3>
        <p className="text-xs text-ink-2">As ESM holds them, from where each is kept: the site's Premises and contact, the product lines' order attributes, and the order. This is what the order gets.</p></div>

      <div className="grid gap-1">
        <div className="flex flex-wrap items-center gap-2"><MapPin className="size-4 text-brand" /><span className="text-sm font-semibold text-ink">Site{multiSite ? 's' : ''}</span>
          {multiSite && <span className="text-xs text-ink-2">{v.sites.length - missingCount} of {v.sites.length} ready</span>}
          {multiSite && missingCount > 0 && <label className="ml-auto flex items-center gap-1 text-xs text-ink-2"><input type="checkbox" checked={onlyMissing} onChange={(e) => setOnlyMissing(e.target.checked)} />Only sites missing details</label>}</div>
        <div className={multiSite ? 'max-h-96 overflow-auto rounded border border-gray-200' : ''}>
          {sites.map((s) => (
            <div key={s.id} className={multiSite ? 'border-t border-gray-100 first:border-t-0' : ''}>
              {multiSite && <button onClick={() => setOpen(open === s.id ? null : s.id)} className="flex w-full items-center gap-2 px-2 py-1.5 text-left text-sm hover:bg-page">
                {open === s.id ? <ChevronDown className="size-3.5" /> : <ChevronRight className="size-3.5" />}<b className="text-ink">{s.name}</b><span className="text-xs text-ink-2">{s.address}</span>
                <span className={'ml-auto text-xs ' + (s.missing.length ? 'text-amber-800' : 'text-green-700')}>{s.missing.length ? 'Missing: ' + s.missing.join(', ') : 'Ready'}</span></button>}
              {(open === s.id || !multiSite) && <dl className={multiSite ? 'px-3 pb-2' : ''}>
                {!multiSite && <p className="text-xs text-ink-2">{s.name}{s.address ? ` · ${s.address}` : ''}{s.premises ? ` · Premises ${s.premises}` : ''}</p>}
                {s.fields.map((f, i) => <Val key={i} f={f} />)}
                <SiteLines v={v} siteId={s.id} site={s.name} multi={multiSite} /></dl>}
            </div>))}
          {!sites.length && <p className="p-2 text-xs text-ink-2">No sites{onlyMissing ? ' missing details' : ''}.</p>}
        </div>
      </div>


      <div className="grid gap-1">
        <div className="flex items-center gap-2"><Truck className="size-4 text-brand" /><span className="text-sm font-semibold text-ink">Order</span></div>
        <dl><Val f={{ label: 'Delivery address', value: v.shipping, where: 'Quote shipping' }} />
          {v.orders.map((o) => <Val key={o.number} f={{ label: `Order ${o.number}`, value: `${o.status ?? ''}${o.shipping ? ' · delivery ' + o.shipping : ''}`, where: 'Order' }} />)}</dl>
        {v.orderLines.map((l) => (
          <dl key={l.id} className="rounded border border-gray-100 px-2 py-1"><p className="text-xs font-semibold text-ink">{l.product} · order {l.order}</p>
            {l.attributes.map((a, i) => <Val key={i} f={{ ...a, where: l.where }} />)}</dl>))}
        {!v.orders.length && <p className="text-xs text-ink-2">No orders yet: when they are created, the details above go with them and show here from the order.</p>}
      </div>
    </section>);
}
