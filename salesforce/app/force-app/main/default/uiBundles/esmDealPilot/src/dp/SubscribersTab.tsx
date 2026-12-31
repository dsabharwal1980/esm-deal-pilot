import { useEffect, useState } from 'react';
import { Download, Loader2, Plus, Search, Smartphone, X } from 'lucide-react';
import { nx, type Subscribers, type SubscriberPlan } from '@/api/nx';

/**
 * Subscribers tab (ES-3.6): the quote's mobile lines, grouped by plan. Each plan group shows the offer ESM priced for it; each line
 * shows what order enrichment has filled in (number, SIM or eSIM, porting). New lines are asked for in numbers per plan, and the
 * Fleet Agent prepares them; nothing is created until the seller applies.
 */
export default function SubscribersTab({ quoteId, refreshKey, money, onAsk, onEnrich }: {
  quoteId: string; refreshKey: number; money: (n?: number) => string; onAsk: (text: string) => void; onEnrich: () => void;
}) {
  const [data, setData] = useState<Subscribers | null>(null);
  const [error, setError] = useState('');
  const [q, setQ] = useState('');
  const [group, setGroup] = useState('');
  const [adding, setAdding] = useState(false);
  const [ask, setAsk] = useState('');
  useEffect(() => {
    const t = setTimeout(() => { nx.subscribers(quoteId, q.trim(), group).then(setData).catch((e) => setError(String(e.message ?? e))); }, 200);
    return () => clearTimeout(t);
  }, [quoteId, refreshKey, q, group]);
  useEffect(() => { if (data && data.subscribers === 0 && !q && !group) setAdding(true); }, [data?.subscribers]);
  const plans = data?.plans ?? [];
  const monthly = plans.reduce((s, p) => s + (p.monthly ?? 0), 0);
  const noPlan = plans.filter((p) => !p.plan);
  const exportCsv = () => {
    const rows = [['Subscriber', 'Plan group', 'Plan', 'Number', 'SIM', 'Number type', 'Missing'], ...(data?.rows ?? []).map((r) => [r.name, r.group ?? '', r.plan ?? '', r.msisdn ?? '', r.sim ?? '', r.numberType ?? '', r.missing ?? ''])];
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([rows.map((r) => r.map((c) => `"${String(c).replace(/"/g, '""')}"`).join(',')).join('\n')], { type: 'text/csv' }));
    a.download = 'subscribers.csv'; a.click();
  };
  const submit = () => { if (!ask.trim()) return; onAsk(/line|sim|mobile|subscriber/i.test(ask) ? ask.trim() : `${ask.trim()} mobile lines`); setAsk(''); setAdding(false); };
  if (error) return <p className="rounded-lg border border-red-200 bg-red-50 p-3 text-red-800">{error}</p>;
  if (!data) return <p className="flex items-center gap-2 text-ink-2"><Loader2 className="size-4 animate-spin" />Loading the quote's subscribers…</p>;
  const addBox = (
    <div className="grid gap-2 rounded-xl border border-violet-200 bg-violet-50/60 p-3">
      <p className="text-sm text-ink">Say how many lines of each plan, for example <span className="font-medium">7 PRO+, 20 Enhanced, 8 PRO</span>. The Fleet Agent prepares them; ESM creates the lines and prices each plan when you apply.</p>
      <div className="flex gap-2">
        <input autoFocus value={ask} onChange={(e) => setAsk(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && submit()} placeholder="7 PRO+, 20 Enhanced, 8 PRO"
          className="min-w-0 flex-1 rounded-lg border border-gray-300 bg-white px-3 py-1.5 text-sm" />
        <button onClick={submit} className="rounded-lg bg-brand px-3 py-1.5 text-sm font-semibold text-white">Prepare lines</button>
        <button onClick={() => setAdding(false)} aria-label="Close" className="rounded p-1.5 text-ink-2 hover:bg-white"><X className="size-4" /></button>
      </div>
    </div>);
  return (
    <div className="grid gap-4 text-sm">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <h2 className="flex items-center gap-2 text-base font-semibold text-ink"><Smartphone className="size-4 text-brand" />Subscribers <span className="font-normal text-ink-2">· {data.subscribers.toLocaleString()} mobile lines in {plans.length} plan group{plans.length === 1 ? '' : 's'}</span></h2>
          <p className="text-xs text-ink-2">Lines are grouped by plan; the plan is priced by ESM on the group. Numbers, SIM or eSIM and porting come from order enrichment.</p>
        </div>
        <div className="flex gap-2">
          <button onClick={exportCsv} className="inline-flex items-center gap-1.5 rounded-lg border border-gray-300 bg-white px-3 py-1.5 text-sm"><Download className="size-4" />Export</button>
          <button onClick={() => setAdding(true)} className="inline-flex items-center gap-1.5 rounded-lg bg-brand px-3 py-1.5 text-sm font-semibold text-white"><Plus className="size-4" />Add mobile lines</button>
        </div>
      </div>
      {adding && addBox}
      <div className="grid gap-2 sm:grid-cols-2 lg:grid-cols-4">
        {[['Mobile lines', data.subscribers.toLocaleString()], ['Plan groups', String(plans.length)], ['Monthly for the plans', money(monthly)], ['Numbers filled in', `${data.enriched} of ${data.subscribers}`]].map(([l, v]) => (
          <div key={l} className="rounded-xl border border-gray-200 bg-white px-3 py-2"><div className="text-xs text-ink-2">{l}</div><div className="text-base font-semibold tabular-nums text-ink">{v}</div></div>))}
      </div>
      {noPlan.length > 0 && <p className="rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-amber-900">{noPlan.map((p) => p.group).join(', ')} {noPlan.length === 1 ? 'has' : 'have'} no plan yet: ask for the plan on the group, or check the Fleet Agent's steps on the Quote tab.</p>}
      <div className="flex flex-wrap gap-2">
        <button onClick={() => setGroup('')} className={`rounded-full border px-3 py-1 text-xs ${!group ? 'border-navy bg-navy text-white' : 'border-gray-300 bg-white text-ink'}`}>All plans · {data.subscribers}</button>
        {plans.map((p: SubscriberPlan) => (
          <button key={p.groupId} onClick={() => setGroup(group === p.groupId ? '' : p.groupId)} title={p.plan ?? 'No plan yet'}
            className={`rounded-full border px-3 py-1 text-xs ${group === p.groupId ? 'border-navy bg-navy text-white' : 'border-gray-300 bg-white text-ink'}`}>
            {p.group} · {p.count}{p.plan ? ` · ${money(p.perLine)} a line` : ' · no plan'}</button>))}
        {data.ungrouped > 0 && <button onClick={() => setGroup(group === 'none' ? '' : 'none')} className={`rounded-full border px-3 py-1 text-xs ${group === 'none' ? 'border-navy bg-navy text-white' : 'border-amber-300 bg-amber-50 text-amber-900'}`}>Not in a group · {data.ungrouped}</button>}
      </div>
      <div className="flex items-center gap-2 rounded-lg border border-gray-300 bg-white px-3 py-1.5">
        <Search className="size-4 text-ink-2" /><input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Find a subscriber: name, plan group, plan or number" className="min-w-0 flex-1 bg-transparent outline-none" />
      </div>
      <div className="overflow-x-auto rounded-xl border border-gray-200 bg-white">
        <table className="w-full text-left text-sm">
          <thead className="bg-page text-xs text-ink-2"><tr>{['Subscriber', 'Plan group', 'Plan', 'Number', 'SIM', 'Number type', 'Ready to order'].map((h) => <th key={h} className="whitespace-nowrap px-3 py-2 font-medium">{h}</th>)}</tr></thead>
          <tbody className="divide-y divide-gray-100">
            {data.rows.map((r) => (
              <tr key={r.id}>
                <td className="px-3 py-2 font-medium text-ink">{r.name}</td>
                <td className="px-3 py-2">{r.group ?? <span className="text-amber-800">Not in a group</span>}</td>
                <td className="px-3 py-2">{r.plan ?? <span className="text-ink-2">No plan yet</span>}</td>
                <td className="px-3 py-2 font-mono text-xs">{r.msisdn ?? <span className="font-sans text-ink-2">To enrich</span>}</td>
                <td className="px-3 py-2">{r.sim ?? '—'}</td>
                <td className="px-3 py-2">{r.numberType ?? '—'}</td>
                <td className="px-3 py-2">{r.msisdn && !r.missing ? <span className="rounded-full bg-green-50 px-2 py-0.5 text-xs font-semibold text-green-800">Ready</span>
                  : <button onClick={onEnrich} className="rounded-full bg-amber-50 px-2 py-0.5 text-xs font-semibold text-amber-900 hover:underline">{r.missing ? `Missing: ${r.missing}` : 'Enrich before ordering'}</button>}</td>
              </tr>))}
            {data.rows.length === 0 && <tr><td colSpan={7} className="px-3 py-6 text-center text-ink-2">No subscriber matches.</td></tr>}
          </tbody>
        </table>
      </div>
      {data.total > data.rows.length && <p className="text-xs text-ink-2">Showing {data.rows.length} of {data.total.toLocaleString()}; search or pick a plan group to narrow the list.</p>}
    </div>
  );
}

/** A quote with neither sites nor subscribers: one start for both, and a reminder that products can be sold on the quote itself. */
export function MembersStart({ onAddSites, onAddLines, onAddProducts }: { onAddSites: () => void; onAddLines: () => void; onAddProducts: () => void }) {
  return (
    <div className="grid gap-4 rounded-2xl border border-dashed border-gray-300 bg-white p-6 text-sm">
      <div><h2 className="text-base font-semibold text-ink">Who or where is this deal for?</h2>
        <p className="text-ink-2">This quote has no sites and no mobile lines yet. Add what the deal needs; the tabs follow: Sites for locations, Subscribers for mobile lines, or both.</p></div>
      <div className="grid gap-3 sm:grid-cols-2">
        <button onClick={onAddSites} className="grid gap-1 rounded-xl border border-gray-200 p-4 text-left hover:border-brand hover:bg-violet-50/40">
          <span className="font-semibold text-ink">Add sites</span><span className="text-xs text-ink-2">Addresses for connectivity, from a site list, an RFP or one by one. ESM checks every address.</span></button>
        <button onClick={onAddLines} className="grid gap-1 rounded-xl border border-gray-200 p-4 text-left hover:border-brand hover:bg-violet-50/40">
          <span className="font-semibold text-ink">Add mobile lines</span><span className="text-xs text-ink-2">Subscribers by plan, for example 7 PRO+, 20 Enhanced. The Fleet Agent prepares the lines and plans.</span></button>
      </div>
      <p className="text-xs text-ink-2">No sites or lines needed? <button onClick={onAddProducts} className="font-medium text-brand hover:underline">Add products to the quote itself</button>.</p>
    </div>
  );
}
