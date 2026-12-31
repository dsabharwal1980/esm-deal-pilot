import { useEffect, useMemo, useState } from 'react';
import { BadgePercent, CheckCheck, ChevronDown, ChevronUp, Loader2, Plus, SlidersHorizontal, Trash2 } from 'lucide-react';
import { harness } from '@/api/harness';
import { nx, type Pricing } from '@/api/nx';

/**
 * Discounts and price adjustments on the quote, in one place:
 *  - one or more discounts, each on one-time or recurring charges, with status (draft, waiting for approval, approved, applied);
 *  - every manual price adjustment on the line items (offer, site, one-time or recurring, method and value);
 *  - bulk removal: tick several (or all) and remove them in one go, or remove all on one-time / recurring charges; large removals run in
 *    ESM steps of 200; one Undo puts everything back;
 *  - add a price adjustment or a discount on one-time, recurring or both charges; apply every approved discount in one go.
 * Every action is prepared and priced by ESM and waits for the seller to apply it.
 */
type Charge = 'recurring' | 'oneTime' | 'both';
const chargeWord = (c: string) => (c === 'oneTime' ? 'one-time' : 'recurring');
const pill = (c: string) => `rounded-full px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wide ${c === 'oneTime' ? 'bg-amber-50 text-amber-800' : 'bg-blue-50 text-brand'}`;

export default function PricingPanel({ quoteId, refreshKey, offers, onPrepared, defaultOpen }: { quoteId: string; refreshKey: number; offers: string[]; onPrepared: (a: any) => void; defaultOpen?: boolean }) {
  const [p, setP] = useState<Pricing | null>(null);
  const [open, setOpen] = useState(!!defaultOpen);
  const [selA, setSelA] = useState<Set<string>>(new Set());
  const [selD, setSelD] = useState<Set<string>>(new Set());
  const [busy, setBusy] = useState('');
  const [msg, setMsg] = useState('');
  const [form, setForm] = useState<null | 'adjust' | 'discount'>(null);
  const [f, setF] = useState<{ offer: string; value: string; method: string; charge: Charge; sites: string; reason: string }>({ offer: '', value: '', method: 'percent', charge: 'recurring', sites: '', reason: '' });
  const load = () => nx.pricing(quoteId).then((x) => { setP(x); if (x.discounts.length + x.adjustments.length > 0) setOpen((o) => o || false); }).catch(() => setP(null));
  useEffect(() => { load(); setSelA(new Set()); setSelD(new Set()); }, [quoteId, refreshKey]);
  const s = p?.summary;
  const act = async (k: string, fn: () => Promise<any>, done?: string) => {
    setBusy(k); setMsg('');
    try { const r = await fn(); if (r?.result || r?.kind) onPrepared(r); setMsg(r?.reply ?? done ?? 'Prepared: it waits for you to apply it.'); setSelA(new Set()); setSelD(new Set()); load(); }
    catch (e: any) { setMsg(String(e.message ?? e)); } finally { setBusy(''); }
  };
  const toggle = (set: Set<string>, id: string, upd: (x: Set<string>) => void) => { const n = new Set(set); n.has(id) ? n.delete(id) : n.add(id); upd(n); };
  const offerList = useMemo(() => Array.from(new Set(offers.filter(Boolean))), [offers]);
  const submit = () => {
    const charges: ('recurring' | 'oneTime')[] = f.charge === 'both' ? ['recurring', 'oneTime'] : [f.charge];
    const v = Number(f.value);
    if (!v) { setMsg('Give the value (for example -10 for 10% off, or 50 for an amount).'); return; }
    if (form === 'adjust') {
      if (!f.offer) { setMsg('Choose the offer to adjust.'); return; }
      return act('form', async () => { let last: any; for (const c of charges) { last = await harness.prepare(quoteId, 'Adjust_Price', { offer: f.offer, value: v, method: f.method, charge: c, sites: f.sites || undefined }); onPrepared(last); } setForm(null); return { reply: `Prepared: price adjustment on ${f.offer} (${f.charge === 'both' ? 'one-time and recurring' : chargeWord(f.charge)}). Apply it above; ESM prices it.` }; });
    }
    return act('form', async () => { let last: any; for (const c of charges) { last = await harness.prepare(quoteId, 'Draft_Discount', { value: Math.abs(v), method: f.method === 'amount' ? 'amount' : 'percent', charge: c, offer: f.offer || undefined, reason: f.reason || undefined }); onPrepared(last); } setForm(null); return { reply: `Prepared: discount (${f.charge === 'both' ? 'one-time and recurring' : chargeWord(f.charge)}). Apply it to send it for approval.` }; });
  };
  if (!p) return null;
  const total = p.discounts.length + p.adjustments.length;
  return (
    <section className="grid gap-2 rounded-2xl border border-gray-200 bg-white p-3 shadow-sm">
      <button onClick={() => setOpen(!open)} className="flex items-center gap-2 text-left">
        <BadgePercent className="size-4 text-brand" />
        <span className="font-semibold text-ink">Discounts and price adjustments</span>
        <span className="text-xs text-ink-2">{s?.discounts ?? 0} discount{s?.discounts === 1 ? '' : 's'} ({s?.recurringDiscounts ?? 0} recurring · {s?.oneTimeDiscounts ?? 0} one-time{s?.waitingApproval ? ` · ${s.waitingApproval} waiting for approval` : ''}{s?.approvedNotApplied ? ` · ${s.approvedNotApplied} approved, not applied` : ''}) · {s?.adjustments ?? 0} price adjustment{s?.adjustments === 1 ? '' : 's'} ({s?.recurringAdjustments ?? 0} recurring · {s?.oneTimeAdjustments ?? 0} one-time)</span>
        <span className="ml-auto">{open ? <ChevronUp className="size-4" /> : <ChevronDown className="size-4" />}</span>
      </button>
      {open && (
        <div className="grid gap-3">
          <div className="flex flex-wrap gap-2">
            <button onClick={() => setForm(form === 'adjust' ? null : 'adjust')} className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-3 py-1 text-xs"><SlidersHorizontal className="size-3.5" />Add a price adjustment</button>
            <button onClick={() => setForm(form === 'discount' ? null : 'discount')} className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-3 py-1 text-xs"><Plus className="size-3.5" />Add a discount</button>
            {!!s?.approvedNotApplied && <button disabled={!!busy} onClick={() => act('approved', () => nx.applyAllApproved(quoteId), 'Applying every approved discount; ESM reprices the quote.')} className="inline-flex items-center gap-1 rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white"><CheckCheck className="size-3.5" />Apply all approved ({s.approvedNotApplied})</button>}
          </div>
          {form && (
            <div className="grid gap-2 rounded-xl border border-brand bg-blue-50/40 p-3 sm:grid-cols-6">
              <select value={f.offer} onChange={(e) => setF({ ...f, offer: e.target.value })} className="rounded border border-gray-300 px-2 py-1.5 text-sm sm:col-span-2"><option value="">{form === 'adjust' ? 'Offer to adjust' : 'Whole quote (or choose an offer)'}</option>{offerList.map((o) => <option key={o}>{o}</option>)}</select>
              <select value={f.charge} onChange={(e) => setF({ ...f, charge: e.target.value as Charge })} className="rounded border border-gray-300 px-2 py-1.5 text-sm"><option value="recurring">Recurring</option><option value="oneTime">One-time</option><option value="both">One-time and recurring</option></select>
              <select value={f.method} onChange={(e) => setF({ ...f, method: e.target.value })} className="rounded border border-gray-300 px-2 py-1.5 text-sm"><option value="percent">Percent</option><option value="amount">Amount</option>{form === 'adjust' && <option value="override">New price</option>}</select>
              <input value={f.value} onChange={(e) => setF({ ...f, value: e.target.value })} placeholder={form === 'adjust' ? '-10 = 10% off' : '8 = 8% off'} className="rounded border border-gray-300 px-2 py-1.5 text-sm" />
              {form === 'adjust' ? <input value={f.sites} onChange={(e) => setF({ ...f, sites: e.target.value })} placeholder="Only at sites (optional)" className="rounded border border-gray-300 px-2 py-1.5 text-sm" />
                : <input value={f.reason} onChange={(e) => setF({ ...f, reason: e.target.value })} placeholder="Reason for the approver" className="rounded border border-gray-300 px-2 py-1.5 text-sm" />}
              <div className="flex gap-2 sm:col-span-6"><button disabled={!!busy} onClick={submit} className="rounded-full bg-brand px-4 py-1.5 text-xs font-semibold text-white">{busy === 'form' ? <Loader2 className="inline size-3.5 animate-spin" /> : null} Prepare</button><button onClick={() => setForm(null)} className="text-xs">Cancel</button>
                <span className="text-[11px] text-ink-2">ESM prices it; nothing changes until you apply it{form === 'discount' ? '; discounts above your authority go to the deal desk' : ''}.</span></div>
            </div>)}
          <div className="grid gap-1">
            <div className="flex flex-wrap items-center gap-2"><b className="text-sm text-ink">Discounts ({p.discounts.length})</b>
              {p.discounts.length > 0 && <>
                <button disabled={!!busy || selD.size === 0} onClick={() => act('d-sel', () => nx.removeDiscounts({ quoteId, discounts: p.discounts.filter((d) => selD.has(d.id)).map((d) => d.name).join(',') }))} className="inline-flex items-center gap-1 rounded-full border border-red-200 px-2.5 py-0.5 text-[11px] text-red-700 disabled:opacity-40"><Trash2 className="size-3" />Remove selected ({selD.size})</button>
                <button disabled={!!busy} onClick={() => act('d-all', () => nx.removeDiscounts({ quoteId, discounts: 'all' }))} className="rounded-full border border-gray-300 px-2.5 py-0.5 text-[11px]">Remove all</button>
                {!!s?.oneTimeDiscounts && <button disabled={!!busy} onClick={() => act('d-ot', () => nx.removeDiscounts({ quoteId, discounts: 'all', charge: 'oneTime' }))} className="rounded-full border border-gray-300 px-2.5 py-0.5 text-[11px]">Remove all one-time</button>}
                {!!s?.recurringDiscounts && <button disabled={!!busy} onClick={() => act('d-rec', () => nx.removeDiscounts({ quoteId, discounts: 'all', charge: 'recurring' }))} className="rounded-full border border-gray-300 px-2.5 py-0.5 text-[11px]">Remove all recurring</button>}</>}
            </div>
            {p.discounts.length === 0 ? <p className="text-xs text-ink-2">No discounts on this quote.</p> : (
              <table className="w-full text-left text-xs"><tbody>{p.discounts.map((d) => (
                <tr key={d.id} className="border-t border-gray-100"><td className="w-6 py-1"><input type="checkbox" checked={selD.has(d.id)} onChange={() => toggle(selD, d.id, setSelD)} /></td>
                  <td className="py-1 font-medium">{d.name}</td><td><span className={pill(d.charge)}>{chargeWord(d.charge)}</span></td><td className="text-ink-2">{d.label}</td>
                  <td>{d.status}{d.applied ? ' · applied' : ''}</td></tr>))}</tbody></table>)}
          </div>
          <div className="grid gap-1">
            <div className="flex flex-wrap items-center gap-2"><b className="text-sm text-ink">Price adjustments ({p.adjustments.length})</b>
              {p.adjustments.length > 0 && <>
                <label className="flex items-center gap-1 text-[11px]"><input type="checkbox" checked={selA.size === p.adjustments.length} onChange={() => setSelA(selA.size === p.adjustments.length ? new Set() : new Set(p.adjustments.map((a) => a.id)))} />Select all</label>
                <button disabled={!!busy || selA.size === 0} onClick={() => act('a-sel', () => nx.removeAdjustments({ quoteId, ids: Array.from(selA) }))} className="inline-flex items-center gap-1 rounded-full border border-red-200 px-2.5 py-0.5 text-[11px] text-red-700 disabled:opacity-40"><Trash2 className="size-3" />Remove selected ({selA.size})</button>
                <button disabled={!!busy} onClick={() => act('a-all', () => nx.removeAdjustments({ quoteId, charge: 'both' }))} className="rounded-full border border-gray-300 px-2.5 py-0.5 text-[11px]">Remove all</button>
                {!!s?.oneTimeAdjustments && <button disabled={!!busy} onClick={() => act('a-ot', () => nx.removeAdjustments({ quoteId, charge: 'oneTime' }))} className="rounded-full border border-gray-300 px-2.5 py-0.5 text-[11px]">Remove all one-time</button>}
                {!!s?.recurringAdjustments && <button disabled={!!busy} onClick={() => act('a-rec', () => nx.removeAdjustments({ quoteId, charge: 'recurring' }))} className="rounded-full border border-gray-300 px-2.5 py-0.5 text-[11px]">Remove all recurring</button>}</>}
            </div>
            {p.adjustments.length === 0 ? <p className="text-xs text-ink-2">No manual price adjustments on this quote.</p> : (
              <div className="max-h-64 overflow-y-auto"><table className="w-full text-left text-xs"><tbody>{p.adjustments.map((a) => (
                <tr key={a.id} className="border-t border-gray-100"><td className="w-6 py-1"><input type="checkbox" checked={selA.has(a.id)} onChange={() => toggle(selA, a.id, setSelA)} /></td>
                  <td className="py-1 font-medium">{a.offer}</td><td className="text-ink-2">{a.site}</td><td><span className={pill(a.charge)}>{chargeWord(a.charge)}</span></td><td>{a.label}</td></tr>))}</tbody></table></div>)}
          </div>
          {msg && <p className="rounded-lg border border-amber-200 bg-amber-50 p-2 text-xs text-amber-900">{msg}{busy ? '' : ''}</p>}
          {total > 0 && <p className="text-[11px] text-ink-2">Removals are prepared first and priced by ESM; large removals run in ESM steps of 200; Undo puts everything back. Ask it too: "remove all one-time price adjustments", "delete all discounts".</p>}
        </div>)}
    </section>
  );
}
