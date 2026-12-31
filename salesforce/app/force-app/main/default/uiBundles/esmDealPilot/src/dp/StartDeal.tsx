import { useState } from 'react';
import { Building, Building2, FileText, Loader2, RefreshCcw, Rocket, Search, Sparkles, Store, X } from 'lucide-react';
import { rememberDealType } from './DealPath';
import { nx, type DealStart } from '@/api/nx';
import NewDealPanel from '@/steps/NewDealPanel';

/** One "Start a deal" (ES-2.9): works out whether this is a prospect, an existing customer or a renewal, says why, and opens the right start. */
export default function StartDeal({ open, onClose, onCreated, onOpenQuote, onFromDocument }: { open: boolean; onClose: () => void; onCreated: (quoteId: string, size?: string | null) => void; onOpenQuote: (id: string) => void; onFromDocument: () => void }) {
  const [customer, setCustomer] = useState('');
  const [res, setRes] = useState<DealStart | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [form, setForm] = useState(false);
  const [size, setSize] = useState<'single' | 'small' | 'large' | null>(null);
  if (!open) return null;
  const detect = async (b: { customer?: string; accountId?: string }) => {
    setBusy(true); setError('');
    try { setRes(await nx.startDeal(b)); } catch (e: any) { setError(String(e.message ?? e)); } finally { setBusy(false); }
  };
  const tone: Record<string, string> = { renewal: 'bg-amber-50 text-amber-900 border-amber-200', existing: 'bg-blue-50 text-blue-900 border-blue-200', new_business: 'bg-green-50 text-green-900 border-green-200', prospect: 'bg-gray-50 text-gray-800 border-gray-200' };
  const ib = res?.installedBase as { rows?: Record<string, string>[]; title?: string } | undefined;
  return (<>
    <div className="fixed inset-0 z-50 flex items-start justify-center overflow-y-auto bg-navy/40 p-6 pt-16" onClick={onClose}>
      <div className="grid w-full max-w-2xl gap-4 rounded-2xl bg-white p-5 shadow-2xl" onClick={(e) => e.stopPropagation()}>
        <div className="flex items-start justify-between"><div><p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-ink-2">Start a deal</p>
          <h2 className="text-xl font-bold text-ink">Who is it for?</h2><p className="text-sm text-ink-2">One start for every deal: the agent works out whether it is new business, a customer with services, or a renewal.</p></div>
          <button onClick={onClose} aria-label="Close"><X className="size-5 text-ink-2" /></button></div>
        <div className="grid gap-2">
          <p className="text-sm font-semibold text-ink">How big is this deal?</p>
          <div className="grid gap-2 sm:grid-cols-3">
            {([['single', 'Single site', Store, 'One address: plan, add-ons, order. Fewest steps.'], ['small', 'Small business', Building, 'A handful of sites. Groups and approvals only if needed.'],
              ['large', 'Large enterprise', Building2, 'A site list, RFP or email. The agent reads it and flags what to fix.']] as const).map(([k, l, I, t]) => (
              <button key={k} type="button" onClick={() => { if (k === 'large') { onClose(); onFromDocument(); return; } setSize(k); }}
                className={`grid gap-1 rounded-xl border p-3 text-left hover:border-brand ${size === k ? 'border-brand bg-blue-50/50 ring-2 ring-tile' : 'border-gray-200'}`}>
                <span className="flex items-center gap-2 font-semibold text-ink"><I className="size-4 text-brand" />{l}{k === 'large' && <FileText className="ml-auto size-3.5 text-ink-2" />}</span>
                <span className="text-[11px] text-ink-2">{t}</span></button>))}
          </div>
          <p className="text-[11px] text-ink-2">The deal path adapts to the deal and offers a bigger workflow if it grows. You can skip this and just name the customer.</p>
        </div>
        <form className="flex gap-2" onSubmit={(e) => { e.preventDefault(); if (customer.trim()) detect({ customer: customer.trim() }); }}>
          <label className="relative flex-1"><Search className="absolute left-3 top-2.5 size-4 text-gray-400" /><input autoFocus aria-label="Customer name" value={customer} onChange={(e) => setCustomer(e.target.value)} placeholder="Customer name" className="w-full rounded-full border border-gray-300 py-2 pl-9 pr-3" /></label>
          <button disabled={busy} className="inline-flex items-center gap-2 rounded-full bg-brand px-4 font-semibold text-white">{busy ? <Loader2 className="size-4 animate-spin" /> : <Sparkles className="size-4" />}Work it out</button>
        </form>
        <button onClick={() => { onClose(); onFromDocument(); }} className="justify-self-start text-xs text-brand hover:underline">Or start from the customer's document (RFP, site list, email)</button>
        {error && <p className="rounded-lg border border-red-200 bg-red-50 p-2 text-sm text-red-800">{error}</p>}
        {res && res.situation === 'choose' && (<ul className="grid gap-1">{res.options?.map((o) => <li key={o.value}><button onClick={() => detect({ accountId: o.value })} className="flex w-full items-center gap-2 rounded-lg border border-gray-200 px-3 py-2 text-left hover:border-brand"><Building2 className="size-4 text-brand" />{o.label}<span className="text-xs text-ink-2">{o.detail}</span></button></li>)}</ul>)}
        {res && res.situation !== 'choose' && (
          <div className={`grid gap-3 rounded-xl border p-4 ${tone[res.situation] ?? ''}`}>
            <p className="flex items-center gap-2 font-bold">{res.situation === 'renewal' ? <RefreshCcw className="size-4" /> : <Rocket className="size-4" />}{res.title}</p>
            <p className="text-sm">{res.why}</p>
            {(res.openQuotes?.length ?? 0) > 0 && <div className="text-sm"><b>Open quotes:</b> {res.openQuotes!.map((q) => <button key={q.id} onClick={() => { onClose(); onOpenQuote(q.id); }} className="mr-2 text-brand hover:underline">{q.name}</button>)}</div>}
            {ib?.rows?.length ? <details className="text-sm"><summary className="cursor-pointer font-medium">{ib.title}</summary>
              <table className="mt-2 w-full text-xs"><thead><tr className="text-left text-ink-2"><th>Site</th><th>Product</th><th>Contract</th><th>Count</th><th>Ends</th></tr></thead>
                <tbody>{ib.rows.slice(0, 10).map((r, i) => <tr key={i} className="border-t border-black/5"><td>{r.Site}</td><td>{r.Product}</td><td>{r.Contract}</td><td>{r.Count}</td><td>{r.Ends}</td></tr>)}</tbody></table></details> : null}
            {res.situation !== 'prospect' && <button onClick={() => setForm(true)} className="justify-self-start rounded-full bg-brand px-4 py-1.5 text-sm font-semibold text-white">{res.situation === 'renewal' ? 'Start the renewal quote' : 'Start the quote'}</button>}
          </div>
        )}
      </div>
    </div>
      <NewDealPanel open={form} prefill={{ accountName: res?.customer, opportunityName: res?.opportunities?.[0]?.name }} onClose={() => setForm(false)} onCreated={(id) => { if (size) rememberDealType(id, size); setForm(false); onClose(); onCreated(id, size); }} />
  </>);
}
