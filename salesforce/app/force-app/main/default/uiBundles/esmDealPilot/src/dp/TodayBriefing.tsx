import { useEffect, useMemo, useState } from 'react';
import { ArrowRight, BadgePercent, CircleCheck, ClipboardCheck, FileSpreadsheet, Gavel, Layers, Loader2, MapPinned, MessageSquareText, Package, PackageCheck, RefreshCw, Rocket, ShieldAlert, Sparkles, Wand2, Workflow } from 'lucide-react';
import { nx, type Prepared, type Today, type TodayQuote } from '@/api/nx';
import { currencyCode } from '@/lib/currency';

/**
 * Today (ES-1.1, 1.2), kept calm: a short greeting, the key figures, then one list at a time. The tree on the left groups what the agents
 * prepared by kind of work (sign-offs, customer follow-ups, site checks, pricing, document plans…) and the seller's quotes by what they
 * need, each with its count; the right shows the chosen list. Every workflow is named for what it does, not "Start a workflow".
 */
const TILE_ICONS: Record<string, typeof Sparkles> = { needing: Sparkles, access: ShieldAlert, nooffer: MapPinned, discounts: Gavel, ready: PackageCheck };
const CATEGORIES: { key: string; icon: typeof Sparkles; hint: string }[] = [
  { key: 'Decisions', icon: Gavel, hint: 'Discounts and counter-proposals waiting for you' },
  { key: 'Sign-offs', icon: ClipboardCheck, hint: 'Workflows that need sign-off before ordering' },
  { key: 'Customer follow-ups', icon: MessageSquareText, hint: 'Details to ask the customer for' },
  { key: 'Site checks', icon: MapPinned, hint: 'Surveys and access checks' },
  { key: 'Document plans', icon: FileSpreadsheet, hint: 'Plans read from customer documents, ready to review' },
  { key: 'Offers and lines', icon: Layers, hint: 'Offers to add or change' },
  { key: 'Pricing', icon: BadgePercent, hint: 'Discounts and price adjustments' },
  { key: 'Sites', icon: MapPinned, hint: 'Sites and groups' },
  { key: 'Orders', icon: Package, hint: 'Orders to create' },
  { key: 'New deals and versions', icon: Rocket, hint: 'New quotes and versions' },
  { key: 'Other workflows', icon: Workflow, hint: 'Other workflows prepared for you' } ];
const catOf = (p: Prepared) => p.category ?? (p.kind === 'plan' ? 'Document plans' : p.kind === 'counter' || p.kind === 'card' ? 'Decisions' : 'Offers and lines');
type Item = Prepared & { approval?: boolean };

export default function TodayBriefing({ onOpenQuote, onOpenRun, onOpenPlan, onApprovals, onPrepare, preparing }: {
  onOpenQuote: (id: string, ask?: string) => void; onOpenRun: (quoteId: string, runId: string) => void; onOpenPlan: (taskId: string) => void; onApprovals: () => void; onPrepare: () => void; preparing?: boolean;
}) {
  const [today, setToday] = useState<Today | null>(null);
  const [sel, setSel] = useState<string>('');   // 'p:<category>' | 'p:All' | 'q:<tile>'
  const [list, setList] = useState<TodayQuote[] | null>(null);
  const [error, setError] = useState('');
  const load = () => nx.today().then((t) => { setToday(t); setList(t.quotes); }).catch((e) => setError(String(e.message ?? e)));
  useEffect(() => { load(); }, []);
  useEffect(() => { if (!preparing && today) load(); }, [preparing]);
  const items: Item[] = useMemo(() => !today ? [] : [
    ...today.approvals.map((a) => ({ kind: 'card' as const, approval: true, title: `Your decision: ${a.name}`, quoteId: a.quoteId, quoteName: a.customer ?? a.quoteName, by: a.requestedBy, detail: a.counterMatch ?? (a.reason ?? '').replace(/\[esm-held[^\]]*\]/g, '').trim(), category: 'Decisions' })),
    ...today.prepared ], [today]);
  const counts = useMemo(() => { const m = new Map<string, number>(); items.forEach((i) => m.set(catOf(i), (m.get(catOf(i)) ?? 0) + 1)); return m; }, [items]);
  useEffect(() => { if (today && !sel) setSel(items.length ? 'p:All' : 'q:needing'); }, [today]);
  const pickTile = (k: string) => {
    if (k === 'discounts' && today?.approvals.length) return onApprovals();
    setSel('q:' + k); setList(null);
    nx.quotes(k).then(setList).catch((e) => setError(String(e.message ?? e)));
  };
  const money = (n?: number) => (n ? new Intl.NumberFormat(undefined, { style: 'currency', currency: today?.currency || currencyCode(), maximumFractionDigits: 0 }).format(n) + '/mo' : '');
  const open = (p: Item) => {
    if (p.approval) return onApprovals();
    if (p.kind === 'plan' && p.taskId) return onOpenPlan(p.taskId);
    if (p.kind === 'change' && p.quoteId && p.runId) return onOpenRun(p.quoteId, p.runId);
    if (p.quoteId) return onOpenQuote(p.quoteId);
  };
  if (error) return <p className="rounded-lg border border-red-200 bg-red-50 p-3 text-red-800">{error}</p>;
  if (!today) return <p className="flex items-center gap-2 text-ink-2"><Loader2 className="size-4 animate-spin" />The Briefing Agent is reading your quotes…</p>;
  const cats = CATEGORIES.filter((c) => counts.get(c.key));
  const shownCats = sel === 'p:All' ? cats : cats.filter((c) => 'p:' + c.key === sel);
  const tile = sel.startsWith('q:') ? today.tiles.find((t) => 'q:' + t.key === sel) : undefined;
  const treeBtn = (key: string, label: string, n: number, Icon?: typeof Sparkles) => (
    <button key={key} onClick={() => (key.startsWith('q:') ? pickTile(key.slice(2)) : setSel(key))}
      className={`flex w-full min-w-0 items-center gap-2 rounded-md px-2.5 py-1.5 text-left text-sm ${sel === key ? 'bg-navy font-medium text-white' : 'text-ink hover:bg-page'}`}>
      {Icon && <Icon className={`size-4 shrink-0 ${sel === key ? 'text-white' : 'text-ink-2'}`} />}<span className="min-w-0 flex-1 truncate">{label}</span>
      <span className={`text-xs tabular-nums ${sel === key ? 'text-white/80' : 'text-ink-2'}`}>{n.toLocaleString()}</span></button>);
  return (
    <section className="grid gap-5" aria-label="Today">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div className="min-w-0">
          <p className="text-xs text-ink-2">{new Date().toLocaleDateString(undefined, { weekday: 'long', day: 'numeric', month: 'long' })}</p>
          <h1 className="text-lg font-semibold text-ink">{today.greeting} {today.lead}</h1>
          <p className="text-sm text-ink-2">Your agents read your quotes overnight and prepared what they could. Nothing changes until you apply it.</p>
        </div>
        <div className="flex gap-2">
          <button onClick={load} title="Refresh" className="inline-flex items-center gap-1.5 rounded-lg border border-gray-300 bg-white px-3 py-2 text-sm hover:bg-page"><RefreshCw className="size-4" />Refresh</button>
          <button onClick={onPrepare} disabled={preparing} className="inline-flex items-center gap-1.5 rounded-lg bg-navy px-3 py-2 text-sm font-semibold text-white disabled:opacity-60">
            {preparing ? <Loader2 className="size-4 animate-spin" /> : <Wand2 className="size-4" />}{preparing ? 'Agents are preparing…' : 'Prepare my work now'}</button>
        </div>
      </div>

      <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 xl:grid-cols-5">
        {today.tiles.map((t) => { const I = TILE_ICONS[t.key] ?? Sparkles; const on = sel === 'q:' + t.key; return (
          <button key={t.key} onClick={() => pickTile(t.key)} title={t.detail}
            className={`grid gap-1 rounded-xl border bg-white px-4 py-3 text-left transition hover:border-ink ${on ? 'border-ink ring-1 ring-ink' : 'border-gray-200'}`}>
            <span className="flex items-center gap-1.5 text-xs font-medium text-ink-2"><I className="size-3.5" />{t.title}</span>
            <span className="text-xl font-semibold tabular-nums text-ink">{t.count.toLocaleString()}</span>
            <span className="line-clamp-1 text-[11px] text-ink-2">{t.detail}</span>
          </button>); })}
      </div>

      <div className="grid gap-4 lg:grid-cols-[240px_minmax(0,1fr)]">
        <nav className="grid min-w-0 grid-cols-[minmax(0,1fr)] content-start gap-3 self-start overflow-hidden rounded-xl border border-gray-200 bg-white p-2">
          <div className="grid gap-0.5">
            <p className="px-2.5 pb-1 pt-1 text-[11px] font-semibold uppercase tracking-wide text-ink-2">Prepared for you</p>
            {treeBtn('p:All', 'All prepared work', items.length, Sparkles)}
            {cats.map((c) => treeBtn('p:' + c.key, c.key, counts.get(c.key) ?? 0, c.icon))}
          </div>
          <div className="grid gap-0.5 border-t border-gray-100 pt-2">
            <p className="px-2.5 pb-1 text-[11px] font-semibold uppercase tracking-wide text-ink-2">My quotes</p>
            {today.tiles.filter((t) => t.key !== 'discounts').map((t) => treeBtn('q:' + t.key, t.title, t.count, TILE_ICONS[t.key]))}
          </div>
        </nav>

        <div className="grid min-w-0 content-start gap-4">
          {sel.startsWith('p:') && (items.length === 0
            ? <p className="flex items-center gap-2 rounded-xl border border-gray-200 bg-white px-4 py-3 text-ink-2"><CircleCheck className="size-4 text-green-700" />Nothing prepared right now. Prepare my work now asks the agents to look again.</p>
            : shownCats.map((c) => (
              <div key={c.key} className="grid gap-1.5">
                <div className="flex items-baseline gap-2"><h2 className="text-sm font-semibold text-ink">{c.key}</h2><span className="text-xs text-ink-2">{counts.get(c.key)} · {c.hint}</span></div>
                <ul className="divide-y divide-gray-100 overflow-hidden rounded-xl border border-gray-200 bg-white">
                  {items.filter((i) => catOf(i) === c.key).map((p, n) => (
                    <li key={n}><button onClick={() => open(p)} className="flex w-full items-center gap-3 px-4 py-2.5 text-left hover:bg-page">
                      <c.icon className="size-4 shrink-0 text-ink-2" />
                      <span className="min-w-0 flex-1"><span className="block truncate text-sm font-medium text-ink">{p.title}</span>
                        <span className="block truncate text-xs text-ink-2">{p.detail}</span></span>
                      {p.quoteName && <span className="hidden max-w-[220px] shrink-0 truncate rounded-md bg-page px-2 py-0.5 text-[11px] text-ink-2 md:inline">{p.quoteName}</span>}
                      <span className="hidden w-24 shrink-0 truncate text-right text-[11px] text-ink-2 sm:inline">{p.by}</span>
                      <span className="shrink-0 rounded-md border border-gray-300 px-2 py-0.5 text-[11px] font-medium text-ink">{p.approval ? 'Decide' : p.kind === 'plan' ? 'Review plan' : p.kind === 'change' ? 'Review' : 'Open'}</span>
                    </button></li>))}
                </ul>
              </div>)))}
          {sel.startsWith('q:') && (
            <div className="grid gap-1.5">
              <div className="flex items-baseline gap-2"><h2 className="text-sm font-semibold text-ink">{tile?.title ?? 'My quotes'}</h2><span className="text-xs text-ink-2">{tile?.detail}</span></div>
              {list === null ? <p className="flex items-center gap-2 text-ink-2"><Loader2 className="size-4 animate-spin" />Narrowing your quotes…</p>
                : list.length === 0 ? <p className="flex items-center gap-2 rounded-xl border border-gray-200 bg-white px-4 py-3 text-ink-2"><CircleCheck className="size-4 text-green-700" />Nothing here.</p>
                : <ul className="divide-y divide-gray-100 overflow-hidden rounded-xl border border-gray-200 bg-white">
                  {list.map((q) => (
                    <li key={q.id}><button onClick={() => onOpenQuote(q.id)} className="flex w-full items-center gap-4 px-4 py-2.5 text-left hover:bg-page">
                      <span className="min-w-0 flex-1"><span className="block truncate text-sm font-medium text-ink">{q.name}{q.account ? <span className="font-normal text-ink-2"> · {q.account}</span> : ''}</span>
                        <span className="block truncate text-xs text-ink-2">{q.reason}</span></span>
                      {q.ready && <span className="shrink-0 rounded-md bg-green-50 px-2 py-0.5 text-[11px] font-medium text-green-700">Ready to order</span>}
                      <span className="w-24 shrink-0 text-right text-xs tabular-nums text-ink-2">{money(q.monthly)}</span>
                      <ArrowRight className="size-4 shrink-0 text-ink-2" /></button></li>))}
                </ul>}
            </div>)}
        </div>
      </div>
    </section>
  );
}
