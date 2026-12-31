import { useEffect, useState } from 'react';
import { StepQuestion } from './ReviewPlan';
import { Bot, CheckCircle2, ChevronDown, ChevronUp, CircleAlert, Gavel, LayoutDashboard, ListOrdered, Loader2, MapPin, Package, RotateCcw, Undo2 } from 'lucide-react';
import { nx, type ActivityItem, type Card, type CheckItem, type Readiness } from '@/api/nx';

export type Step = 'quote' | 'sites' | 'summary' | 'orders';
/** The journey in one hold: Sites → Offers Summary → Orders (the catalogue and working cart are a loop, not a step), with Path to order beside it. */
export function StepBand({ step, onStep, sites, lines, ordered, readiness, onFix }: { step: Step; onStep: (s: Step) => void; sites?: number; lines?: number; ordered?: boolean; readiness: Readiness | null; onFix: (f: CheckItem['fix']) => void }) {
  const [open, setOpen] = useState(false);
  const steps: { key: Step; n?: number; label: string; icon: typeof MapPin; count?: string }[] = [
    { key: 'quote', label: 'Quote', icon: LayoutDashboard },
    { key: 'sites', n: 1, label: 'Sites', icon: MapPin, count: sites == null ? undefined : sites.toLocaleString() },
    { key: 'summary', n: 2, label: 'Offers Summary', icon: ListOrdered, count: lines == null ? undefined : lines.toLocaleString() },
    { key: 'orders', n: 3, label: 'Orders', icon: Package, count: ordered ? 'created' : undefined } ];
  return (
    <div className="grid gap-2">
      <div className="grid gap-2">
        <nav className="flex w-full overflow-hidden rounded-xl border border-gray-200 bg-white shadow-sm">
          {steps.map((s, i) => (
            <button key={s.key} onClick={() => onStep(s.key)} className={`flex flex-1 items-center justify-center gap-2 px-3 py-2.5 text-sm ${i ? 'border-l border-gray-200' : ''} ${step === s.key ? 'bg-navy font-semibold text-white' : 'text-ink hover:bg-page'}`}>
              {s.n ? <span className={`inline-flex size-5 items-center justify-center rounded-full text-[11px] font-bold ${step === s.key ? 'bg-white text-navy' : 'bg-tile text-navy'}`}>{s.n}</span> : <s.icon className="size-4" />}
              {s.label}{s.count && <span className={`text-xs ${step === s.key ? 'text-white/70' : 'text-ink-2'}`}>({s.count})</span>}</button>))}
        </nav>
        <button onClick={() => setOpen(!open)} title="Path to order: checked by the Validation Agent on every change"
          className={`flex items-center gap-2 justify-self-start rounded-xl border px-3 py-1.5 text-sm font-semibold ${!readiness ? 'border-gray-200 bg-white text-ink-2' : readiness.ready ? 'border-green-300 bg-green-50 text-green-800' : 'border-amber-300 bg-note/40 text-amber-900'}`}>
          {!readiness ? <Loader2 className="size-4 animate-spin" /> : readiness.ready ? <CheckCircle2 className="size-4" /> : <CircleAlert className="size-4" />}
          {readiness?.headline ?? 'Checking the quote…'}{open ? <ChevronUp className="size-4" /> : <ChevronDown className="size-4" />}</button>
      </div>
      {open && readiness && (
        <div className="grid gap-2 rounded-xl border border-gray-200 bg-white p-3 text-sm">
          <p className="text-xs text-ink-2">Checked from ESM's own rules after every change. ESM will create <b>1 master order</b>{readiness.willCreate.suborders ? <> and <b>{readiness.willCreate.suborders} suborders</b></> : null}{readiness.willCreate.forLocations ? ` for ${readiness.willCreate.forLocations} locations` : ''}.</p>
          {[...readiness.blocking.map((b) => ({ ...b, block: true })), ...readiness.open.map((b) => ({ ...b, block: false }))].map((it, i) => (
            <div key={i} className="flex items-start gap-2"><span className={`mt-1 size-2 shrink-0 rounded-full ${it.block ? 'bg-red-500' : 'bg-amber-500'}`} />
              <span className="min-w-0 flex-1"><b>{it.label}</b>{it.detail ? ` · ${it.detail}` : ''}{it.block ? <span className="ml-1 text-xs text-red-700">blocks ordering</span> : null}</span>
              {it.fix && <button onClick={() => onFix(it.fix)} className="shrink-0 text-xs font-medium text-brand hover:underline">Fix</button>}</div>))}
          {readiness.done.length > 0 && <p className="text-xs text-green-700">Done: {readiness.done.map((d) => d.label).join(' · ')}</p>}
        </div>
      )}
    </div>
  );
}

/** Agents at work on this quote: processes running or waiting (document plan, fleet), counter-proposals to answer, and the Activity trail. */
export function AgentsAtWork({ quoteId, refreshKey, onAnswer, onChanged, onOpenPlan, full }: { full?: boolean; quoteId: string; refreshKey: number; onAnswer: (a: any) => void; onOpenPlan: (taskId: string) => void; onChanged: () => void }) {
  const [items, setItems] = useState<ActivityItem[]>([]);
  const [cards, setCards] = useState<Card[]>([]);
  const [show, setShow] = useState(!!full);
  useEffect(() => setShow(!!full), [full]);
  const [busy, setBusy] = useState(false);
  const load = () => { nx.activity(quoteId).then(setItems).catch(() => undefined); nx.cards(quoteId).then(setCards).catch(() => undefined); };
  useEffect(() => { load(); }, [quoteId, refreshKey]);
  const running = items.filter((i) => i.kind === 'process' && (i.status === 'Running' || i.status === 'Waiting'));
  useEffect(() => { if (!running.length) return; const t = setTimeout(load, 5000); return () => clearTimeout(t); }, [items]);
  const counters = cards.filter((c) => c.type === 'Counter_Proposal');
  const act = async (fn: () => Promise<unknown>) => { setBusy(true); try { const r = await fn(); if (r && (r as any).result) onAnswer(r); load(); onChanged(); } finally { setBusy(false); } };
  if (!running.length && !counters.length && !items.length) return null;
  const taskOf = (trace?: string) => trace;
  return (
    <div className="grid gap-2">
      {counters.map((c) => (
        <div key={c.id} className="flex flex-wrap items-center gap-3 rounded-xl border border-violet-300 bg-violet-50 px-3 py-2 text-sm">
          <Gavel className="size-4 text-violet-800" /><span className="min-w-0 flex-1"><b>{c.title}</b>{c.comment ? ` · ${c.comment}` : ''}<span className="block text-xs text-violet-900">The deal desk counter-proposed. Accept and the Deal Desk Agent prepares it for you to apply.</span></span>
          <button disabled={busy} onClick={() => act(() => nx.answerCounter(c.id, true))} className="rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white">Accept</button>
          <button disabled={busy} onClick={() => act(() => nx.answerCounter(c.id, false))} className="rounded-full border border-gray-300 bg-white px-3 py-1 text-xs">Decline</button>
        </div>))}
      {running.map((p, i) => (
        <div key={i} className="flex flex-wrap items-center gap-3 rounded-xl border border-tile bg-white px-3 py-2 text-sm">
          <Bot className="size-4 text-cowork" /><span className="min-w-0 flex-1"><b>{p.title}</b><span className="block text-xs text-ink-2">{p.status === 'Running' ? <Loader2 className="mr-1 inline size-3 animate-spin" /> : null}{p.detail}</span></span>
          {p.taskKind === 'DocumentPlan' && p.taskId && <button onClick={() => onOpenPlan(p.taskId!)} className="rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white">Review plan</button>}
          {p.taskKind !== 'DocumentPlan' && p.taskId && p.status === 'Waiting' && /answer|blocked|failed/i.test(p.detail ?? '') && <button disabled={busy} onClick={() => act(() => nx.retry(p.taskId!))} className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-3 py-1 text-xs"><RotateCcw className="size-3" />Prepare again</button>}
          {p.trace && <span className="text-[11px] text-ink-2">{taskOf(p.trace)}</span>}
          {p.taskKind !== 'DocumentPlan' && p.taskId && p.status === 'Waiting' && /waiting for you to apply/i.test(p.detail ?? '') && <ReviewStep taskId={p.taskId} nonce={items} onOpen={onAnswer} />}
          {p.taskKind !== 'DocumentPlan' && p.taskId && p.status === 'Waiting' && /answer/i.test(p.detail ?? '') && <div className="basis-full"><ProcessQuestion taskId={p.taskId} nonce={items} onAnswer={(input, value) => act(() => nx.retry(p.taskId!, { [input]: value }))} /></div>}
        </div>))}
      {items.length > 0 && !full && <button onClick={() => setShow(!show)} className="justify-self-start text-xs text-brand hover:underline">{show ? 'Hide' : 'Show'} the agents' activity on this quote ({items.length})</button>}
      {show && (
        <ul className="grid gap-1 rounded-xl border border-gray-200 bg-white p-3 text-xs">{items.map((it, i) => (
          <li key={i} className="flex flex-wrap gap-2"><span className="font-semibold">{it.title}</span><span className="text-ink-2">{it.status}</span><span className="text-ink-2">· {it.by}{it.via ? ` via ${it.via}` : ''}</span>
            <span className="ml-auto text-ink-2">{it.when ? new Date(it.when).toLocaleString() : ''}{it.trace ? ` · ${it.trace}` : ''}</span></li>))}</ul>)}
    </div>
  );
}
export { RotateCcw, Undo2 };

/** A process step (for example the Fleet Agent asking which plan "PRO" is) that waits for the seller: the question and its choices, right on the row. */
function ProcessQuestion({ taskId, nonce, onAnswer }: { taskId: string; nonce: unknown; onAnswer: (input: string, value: unknown) => void }) {
  const [st, setSt] = useState<{ runId: string; label: string } | null>(null);
  useEffect(() => { nx.task(taskId).then((t: any) => { const q = (t.steps ?? []).find((x: any) => x.state === 'question' && x.runId); setSt(q ? { runId: q.runId, label: q.label } : null); }).catch(() => setSt(null)); }, [taskId, nonce]);
  if (st) return <StepQuestion key={st.runId} runId={st.runId} label={st.label} onAnswer={onAnswer} />;
  return null;
}

/** A process step prepared and priced by ESM that waits for the seller's Apply: opens its card (money before and after, Apply or Discard). */
function ReviewStep({ taskId, nonce, onOpen }: { taskId: string; nonce: unknown; onOpen: (a: any) => void }) {
  const [runId, setRunId] = useState<string | null>(null);
  useEffect(() => { nx.task(taskId).then((t: any) => { const s = (t.steps ?? []).find((x: any) => x.state === 'ready' && x.runId); setRunId(s?.runId ?? null); }).catch(() => setRunId(null)); }, [taskId, nonce]);
  if (!runId) return null;
  return <button onClick={() => { void onOpen; window.dispatchEvent(new CustomEvent('dp-open-run', { detail: runId })); }} className="rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white">Review and apply</button>;
}
