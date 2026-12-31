import { useEffect, useState } from 'react';
import { Copy, Eye, Loader2, Send, Star, X } from 'lucide-react';
import { nx, type Proposals } from '@/api/nx';

/**
 * Proposals: the options for the customer, side by side. Each option is a version of the quote made by ESM's own Create Version, so every
 * figure is ESM's. The seller view shows margin; the customer view hides margin and internal figures (what the customer would see).
 */
export default function ProposalsPanel({ quoteId, money, onClose, onPrepared, onOpenQuote }: { quoteId: string; money: (n: number) => string; onClose: () => void; onPrepared: (a: any) => void; onOpenQuote?: (id: string) => void }) {
  const [view, setView] = useState<'seller' | 'customer'>('seller');
  const [p, setP] = useState<Proposals | null>(null);
  const [busy, setBusy] = useState('');
  const [msg, setMsg] = useState('');
  const load = () => nx.proposals(quoteId, view).then(setP).catch((e) => setMsg(String(e.message ?? e)));
  useEffect(() => { load(); }, [quoteId, view]);
  const act = async (k: string, fn: () => Promise<any>) => { setBusy(k); setMsg(''); try { const r = await fn(); if (r?.reply) setMsg(r.reply); if (r?.options) setP(r); return r; } catch (e: any) { setMsg(String(e.message ?? e)); } finally { setBusy(''); } };
  const cu = view === 'customer';
  return (
    <section className="grid gap-3 rounded-2xl border border-gray-200 bg-white p-4 shadow-sm">
      <div className="flex flex-wrap items-start justify-between gap-2">
        <div><p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-ink-2">Proposals</p>
          <h2 className="text-lg font-bold text-ink">Options for the customer</h2>
          <p className="text-sm text-ink-2">{p?.note ?? 'Every figure is priced by ESM.'}</p></div>
        <div className="flex items-center gap-2">
          <div className="flex rounded-full border border-gray-300 p-0.5 text-xs">
            {(['seller', 'customer'] as const).map((v) => <button key={v} onClick={() => setView(v)} className={`rounded-full px-3 py-1 ${view === v ? 'bg-navy font-semibold text-white' : 'text-ink'}`}>{v === 'seller' ? 'Seller view' : 'Customer view'}</button>)}
          </div>
          <button onClick={onClose} aria-label="Close"><X className="size-5 text-ink-2" /></button>
        </div>
      </div>
      {cu && <p className="flex items-center gap-2 rounded-lg bg-page px-3 py-2 text-xs text-ink-2"><Eye className="size-4" />What the customer sees: margin, internal limits and approver detail are hidden.</p>}
      {!p ? <p className="text-sm text-ink-2"><Loader2 className="mr-2 inline size-4 animate-spin" />Reading the options…</p> : (
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
          {p.options.map((o) => (
            <div key={o.id} className={`grid min-w-0 grid-cols-[minmax(0,1fr)] gap-2 rounded-xl border p-3 ${o.current ? 'border-brand ring-2 ring-tile' : 'border-gray-200'}`}>
              <div className="flex items-center gap-2"><span className="inline-flex size-7 items-center justify-center rounded-full bg-navy text-sm font-bold text-white">{o.letter}</span>
                <span className="min-w-0 flex-1 truncate font-semibold text-ink" title={o.name}>{o.name}</span>
                {o.lowest && <span className="inline-flex items-center gap-1 rounded-full bg-green-50 px-2 py-0.5 text-[10px] font-semibold text-green-800"><Star className="size-3" />Lowest monthly</span>}</div>
              <p className="text-2xl font-bold tabular-nums text-ink">{money(o.monthly)}<span className="text-sm font-normal text-ink-2"> / month</span></p>
              <dl className="grid grid-cols-[minmax(0,1fr)_auto] gap-x-2 gap-y-0.5 text-xs">
                <dt className="text-ink-2">One-time</dt><dd className="text-right tabular-nums">{money(o.oneTime)}</dd>
                <dt className="text-ink-2">Sites</dt><dd className="text-right tabular-nums">{o.sites}</dd>
                <dt className="text-ink-2">Offer lines</dt><dd className="text-right tabular-nums">{o.lines}</dd>
                <dt className="text-ink-2">Discounts</dt><dd className="text-right tabular-nums">{o.discounts}</dd>
                {!cu && <><dt className="text-ink-2">Margin</dt><dd className="text-right tabular-nums">{o.marginPct == null ? 'not available' : `${o.marginPct}%`}</dd></>}
                <dt className="text-ink-2">Status</dt><dd className="text-right">{o.status}</dd>
              </dl>
              {!cu && <div className="flex flex-wrap gap-2 pt-1">
                {!o.current && onOpenQuote && <button onClick={() => onOpenQuote(o.id)} className="rounded-full border border-gray-300 px-3 py-1 text-xs">Open and change</button>}
                {o.sent ? <span className="rounded-full bg-green-50 px-3 py-1 text-xs font-semibold text-green-800">Presented</span>
                  : <button disabled={!!busy} onClick={() => act('send:' + o.id, () => nx.presentProposal(quoteId, o.id, view))} className="inline-flex items-center gap-1 rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white disabled:opacity-50">{busy === 'send:' + o.id ? <Loader2 className="size-3.5 animate-spin" /> : <Send className="size-3.5" />}Present this option</button>}
              </div>}
            </div>))}
          {!cu && (
            <button disabled={!!busy} onClick={async () => { const r = await act('new', () => nx.newVersion(quoteId)); if (r && !r.error) { onPrepared(r); setMsg('A new option is prepared with ESM\'s Create Version. Apply it above; it then appears here to change and compare.'); } }}
              className="grid place-items-center gap-1 rounded-xl border-2 border-dashed border-gray-300 p-4 text-sm text-ink-2 hover:border-brand hover:text-brand disabled:opacity-50">
              {busy === 'new' ? <Loader2 className="size-5 animate-spin" /> : <Copy className="size-5" />}<b>Make another option</b><span className="text-xs">A new version of this quote, by ESM</span></button>)}
        </div>)}
      {msg && <p className="rounded-lg border border-amber-200 bg-amber-50 p-2 text-sm text-amber-900">{msg}</p>}
    </section>
  );
}
