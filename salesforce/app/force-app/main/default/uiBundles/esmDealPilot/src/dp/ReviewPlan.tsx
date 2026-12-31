import { harness } from '@/api/harness';
import { useEffect, useRef, useState } from 'react';
import { ArrowLeft, Check, CheckCheck, ExternalLink, Loader2, Plus, RotateCcw, Search, Sparkles, Undo2, X } from 'lucide-react';
import { nx, type PlanPage, type PlanRow, type TaskStatus } from '@/api/nx';
import IssuesPanel from './IssuesPanel';

/**
 * The Review Plan (ES-2.3, 2.4, 2.15, 2.16): a working canvas over what the Quote Planning Agent read from the customer's document.
 * Progress while it reads; a sticky summary; exceptions first; paged, searchable, filterable; top-3 suggestions with confidence;
 * edit and add rows in place (only edited rows are matched again); bulk accept; Apply plan (this exact version) and Undo.
 */
const STATUS_STYLE: Record<string, string> = { 'Needs input': 'bg-amber-100 text-amber-900', Matched: 'bg-green-50 text-green-700', 'New site': 'bg-blue-50 text-brand', Duplicate: 'bg-gray-100 text-gray-600', Rejected: 'bg-red-50 text-red-700', Created: 'bg-green-100 text-green-800' };
const offers = (v?: string) => (v ? v.split(';').map((x) => x.trim()).filter(Boolean) : []);
const conf = (n?: number) => (n == null ? null : <span className={`rounded px-1 text-[10px] font-semibold tabular-nums ${n >= 85 ? 'bg-green-50 text-green-700' : n >= 60 ? 'bg-amber-50 text-amber-800' : 'bg-red-50 text-red-700'}`}>{Math.round(n)}%</span>);

export default function ReviewPlan({ taskId, onBack, onOpenQuote }: { taskId: string; onBack: () => void; onOpenQuote: (id: string) => void }) {
  const [page, setPage] = useState<PlanPage | null>(null);
  const [task, setTask] = useState<TaskStatus | null>(null);
  const [f, setF] = useState<{ page: number; status?: string; group?: string; city?: string; search?: string; maxConfidence?: number; issue?: string }>({ page: 1 });
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [adding, setAdding] = useState(false);
  const [customer, setCustomer] = useState('');
  const [draft, setDraft] = useState<Record<string, string>>({});
  const seq = useRef(0);
  const load = () => { const n = ++seq.current; return nx.plan({ taskId, size: 50, ...f }).then((p) => { if (n === seq.current) { setPage(p); setTask(p.task); } }).catch((e) => setError(String(e.message ?? e))); };
  useEffect(() => { load(); }, [taskId, JSON.stringify(f)]);
  // the agent reads in the background: progress and partial results until it is done; then the apply process is followed
  useEffect(() => {
    if (!task) return;
    const reading = task.status === 'Running' && task.kind === 'DocumentPlan' && !(task.steps?.length);
    const applying = (task.steps?.length ?? 0) > 0 && (task.status === 'Running' || task.status === 'Waiting') && task.steps.some((s) => ['preparing', 'applying', 'waiting'].includes(s.state));
    if (!reading && !applying) return;
    const t = setTimeout(() => (reading ? load() : nx.task(taskId).then((s) => { setTask(s); if (s.status === 'Done' || s.status === 'Cancelled') load(); })), 3000);
    return () => clearTimeout(t);
  }, [task]);
  const act = async (fn: () => Promise<unknown>) => { setBusy(true); setError(''); try { await fn(); await load(); } catch (e: any) { setError(String(e.message ?? e)); } finally { setBusy(false); } };
  const upd = (r: PlanRow, patch: Record<string, unknown>) => act(() => nx.planUpdate(taskId, [{ id: r.id, ...patch }]));
  const s = page?.summary;
  const reading = task?.status === 'Running' && !(task?.steps?.length);
  const applied = (task?.steps?.length ?? 0) > 0;
  const chip = (label: string, n: number | undefined, status?: string, tone = 'bg-white') => (
    <button onClick={() => setF({ page: 1, status })} className={`grid rounded-xl border px-3 py-2 text-left ${f.status === status ? 'border-brand ring-2 ring-tile' : 'border-gray-200'} ${tone}`}>
      <span className="text-[11px] font-semibold uppercase tracking-wide text-ink-2">{label}</span><span className="text-xl font-bold tabular-nums text-ink">{(n ?? 0).toLocaleString()}</span></button>
  );
  return (
    <div className="mx-auto grid w-full max-w-6xl gap-4 pb-28 pt-4">
      <button onClick={onBack} className="inline-flex items-center gap-1 justify-self-start text-xs text-brand hover:underline"><ArrowLeft className="size-3.5" />Back</button>
      <header className="grid gap-1">
        <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-ink-2">Review plan · Quote Planning Agent</p>
        <h1 className="text-lg font-semibold text-ink">{task?.title ?? 'Customer document'}{task?.quoteName ? <span className="text-ink-2"> → {task.quoteName}</span> : null}</h1>
        <p className="text-sm text-ink-2">Exceptions first. Accept, edit or reject rows; nothing is created on the quote until you apply this plan.</p>
      </header>
      {applied && task && (
        <div className="grid gap-3 rounded-xl border border-gray-200 bg-white p-4">
          <div className="flex flex-wrap items-center gap-3">
            <p className="font-semibold text-ink">{task.status === 'Done' ? 'Created by ESM' : task.status === 'Cancelled' ? 'Undone' : 'ESM is creating the plan'}</p>
            <span className="text-xs text-ink-2">{task.progressText}</span>
            <span className="ml-auto text-xs tabular-nums text-ink-2">{task.steps.filter((x) => x.state === 'applied').length} of {task.steps.length} steps</span>
          </div>
          <div className="h-1.5 overflow-hidden rounded-full bg-page"><div className="h-full rounded-full bg-brand transition-all" style={{ width: `${Math.round(100 * task.steps.filter((x) => x.state === 'applied').length / Math.max(1, task.steps.length))}%` }} /></div>
          {task.steps.filter((st) => st.state === 'question' && st.runId).slice(0, 1).map((st) => <StepQuestion key={st.runId} runId={st.runId!} label={st.label} onAnswer={(input, value) => act(() => nx.retry(taskId, { [input]: value }).then(setTask))} />)}
          <ol className="grid max-h-56 gap-1 overflow-y-auto text-sm">{task.steps.map((st, i) => (
            <li key={i} className="flex items-center gap-2"><span className={`size-2 shrink-0 rounded-full ${st.state === 'applied' ? 'bg-green-600' : st.state === 'undone' ? 'bg-gray-400' : ['question', 'blocked', 'failed'].includes(st.state) ? 'bg-amber-500' : 'bg-cowork animate-pulse'}`} />
              {st.label}<span className="text-xs text-ink-2">· {st.state}{st.note ? ` (${st.note})` : ''}</span>
              {['blocked', 'failed'].includes(st.state) && <button onClick={() => act(() => nx.retry(taskId).then(setTask))} className="ml-auto inline-flex items-center gap-1 text-xs text-brand hover:underline"><RotateCcw className="size-3" />Prepare again</button>}</li>))}</ol>
          <div className="flex flex-wrap gap-2">
            {task.quoteId && <button onClick={() => onOpenQuote(task.quoteId!)} className="inline-flex items-center gap-1 rounded-full bg-brand px-3 py-1.5 text-xs font-semibold text-white"><ExternalLink className="size-3.5" />Open {task.quoteName ?? 'the quote'}</button>}
            {task.mode !== 'undo' && task.status !== 'Cancelled' && <button disabled={busy} onClick={() => act(() => nx.planUndo(taskId).then(setTask))} className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-3 py-1.5 text-xs font-medium"><Undo2 className="size-3.5" />Undo the plan</button>}
          </div>
        </div>
      )}
      {reading && (
        <div className="grid gap-2 rounded-xl border border-violet-200 bg-violet-50 p-4">
          <p className="flex items-center gap-2 font-semibold text-violet-900"><Loader2 className="size-4 animate-spin" />Analysing… {task?.progressText}</p>
          <div className="h-2 overflow-hidden rounded-full bg-white"><div className="h-full bg-cowork transition-all" style={{ width: `${task?.progress ?? 5}%` }} /></div>
          <p className="text-xs text-violet-900/80">Rows already read are shown below as they arrive.</p>
        </div>
      )}
      {!reading && <IssuesPanel taskId={taskId} fileName={task?.title} summary={s} activeIssue={f.issue} disabled={applied}
        onShow={(issue) => setF({ page: 1, issue })} onChanged={(msg) => { setError(msg ?? ''); load(); }} />}
      <div className="sticky top-0 z-10 grid grid-cols-3 gap-2 bg-page/95 py-2 backdrop-blur sm:grid-cols-7">
        {chip('Read', s?.extracted)}
        {chip('Need input', s?.needsInput, 'Needs input', 'bg-note/30')}
        {chip('On the quote', s?.matched, 'Matched')}
        {chip('New sites', s?.newSites, 'New site')}
        {chip('Duplicates', s?.duplicates, 'Duplicate')}
        {chip('Accepted', s?.accepted)}
        {chip('Created', s?.created, 'Created', 'bg-green-50')}
      </div>
      {s && s.groups.length > 0 && (
        <div className="flex flex-wrap gap-2 text-xs">{s.groups.slice(0, 12).map((g, i) => (
          <button key={i} onClick={() => setF({ page: 1, group: g.group === 'No group' ? undefined : g.group })} className="rounded-full border border-tile bg-white px-2.5 py-1 hover:border-brand">
            <b>{g.group}</b> · {g.sites} site{g.sites === 1 ? '' : 's'}{g.offer ? ` · ${g.offer}` : ' · no offer yet'}</button>))}</div>
      )}
      <div className="flex flex-wrap items-end gap-2 rounded-xl border border-gray-200 bg-white p-3">
        <label className="relative"><Search className="absolute left-2 top-2 size-4 text-gray-400" />
          <input placeholder="Search site, street, postcode, offer" defaultValue={f.search} onKeyDown={(e) => { if (e.key === 'Enter') setF({ ...f, page: 1, search: (e.target as HTMLInputElement).value || undefined }); }} className="w-64 rounded-lg border border-gray-300 py-1.5 pl-8 pr-2 text-sm" /></label>
        <select value={f.city ?? ''} onChange={(e) => setF({ ...f, page: 1, city: e.target.value || undefined })} className="rounded-lg border border-gray-300 px-2 py-1.5 text-sm"><option value="">All cities</option>{s?.cities.map((c) => <option key={c}>{c}</option>)}</select>
        <select value={f.maxConfidence ?? ''} onChange={(e) => setF({ ...f, page: 1, maxConfidence: e.target.value ? Number(e.target.value) : undefined })} className="rounded-lg border border-gray-300 px-2 py-1.5 text-sm">
          <option value="">Any confidence</option><option value="60">Below 60%</option><option value="85">Below 85%</option></select>
        {f.issue && <span className="rounded-full bg-note/40 px-2 py-1 text-xs font-semibold text-ink">Showing: {f.issue}</span>}
        {(f.status || f.group || f.city || f.search || f.maxConfidence || f.issue) && <button onClick={() => setF({ page: 1 })} className="text-xs text-ink-2 hover:underline">Clear filters</button>}
        <span className="ml-auto flex gap-2">
          <button disabled={busy || applied} onClick={() => act(async () => { const r = await nx.planDecideAll(taskId, 'Accepted', f); setError(r.heldBack ? `${r.decided} accepted; ${r.heldBack} still need your input and were left as they are.` : ''); })} className="inline-flex items-center gap-1 rounded-full bg-brand px-3 py-1.5 text-xs font-semibold text-white disabled:opacity-50"><CheckCheck className="size-3.5" />Accept all shown</button>
          <button disabled={busy || applied} onClick={() => act(() => nx.planDecideAll(taskId, 'Rejected', f))} className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-3 py-1.5 text-xs font-medium disabled:opacity-50"><X className="size-3.5" />Reject all shown</button>
          <button disabled={busy || applied} onClick={() => setAdding(true)} className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-3 py-1.5 text-xs font-medium disabled:opacity-50"><Plus className="size-3.5" />Add a row</button>
        </span>
      </div>
      {error && <p className="rounded-lg border border-amber-200 bg-amber-50 p-2 text-sm text-amber-900">{error}</p>}
      {adding && (
        <div className="grid gap-2 rounded-xl border border-brand bg-blue-50/40 p-3 sm:grid-cols-7">
          {['site', 'street', 'city', 'postcode', 'group', 'requested'].map((k) => <input key={k} placeholder={k === 'requested' ? 'service asked for' : k} onChange={(e) => setDraft({ ...draft, [k]: e.target.value })} className="rounded border border-gray-300 px-2 py-1.5 text-sm" />)}
          <span className="flex gap-2"><button onClick={() => act(async () => { await nx.planAdd(taskId, draft); setAdding(false); setDraft({}); })} className="rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white">Add</button><button onClick={() => setAdding(false)} className="text-xs">Cancel</button></span>
        </div>
      )}
      <div className="overflow-x-auto rounded-xl border border-gray-200 bg-white shadow-sm">
        <table className="w-full min-w-[960px] text-left text-sm">
          <thead className="bg-page text-xs font-semibold text-ink-2"><tr><th className="p-2">#</th><th className="p-2">Site</th><th className="p-2">Address</th><th className="p-2">Group</th><th className="p-2">Offer</th><th className="p-2">Status</th><th className="p-2 text-right">Decision</th></tr></thead>
          <tbody>
            {!page && <tr><td colSpan={7} className="p-4 text-ink-2"><Loader2 className="mr-2 inline size-4 animate-spin" />Loading the plan…</td></tr>}
            {page?.rows.map((r) => (
              <tr key={r.id} className={`border-t border-gray-100 align-top ${r.decision === 'Rejected' ? 'opacity-50' : ''}`}>
                <td className="p-2 text-xs text-ink-2">{r.row}</td>
                <td className="p-2"><Edit value={r.site} onSave={(v) => upd(r, { site: v })} disabled={applied} />{r.suggestions.length > 0 && (
                  <div className="mt-1 flex flex-wrap gap-1">{r.suggestions.map((sg) => <button key={String(sg.value)} onClick={() => upd(r, { useSite: sg.value, decision: 'Edited' })} className="rounded-full bg-blue-50 px-2 py-0.5 text-[11px] text-brand hover:bg-blue-100">Use {sg.label} {conf(sg.confidence)}</button>)}</div>)}</td>
                <td className="p-2"><div className="grid gap-0.5"><Edit value={r.street} placeholder="street" onSave={(v) => upd(r, { street: v })} disabled={applied} />
                  <span className="flex gap-1"><Edit value={r.city} placeholder="city" onSave={(v) => upd(r, { city: v })} disabled={applied} /><Edit value={r.postcode} placeholder="postcode" onSave={(v) => upd(r, { postcode: v })} disabled={applied} /></span>{conf(r.locationConfidence)}</div></td>
                <td className="p-2"><Edit value={r.group} placeholder="group" onSave={(v) => upd(r, { group: v })} disabled={applied} /></td>
                <td className="p-2"><div className="grid gap-1">{r.requested && <span className="text-[11px] text-ink-2">Asked: {r.requested}</span>}
                  {offers(r.offer).length ? <div className="flex flex-wrap items-center gap-1">{offers(r.offer).map((o) => (
                    <span key={o} className="inline-flex items-center gap-1 rounded-full bg-blue-50 px-2 py-0.5 text-xs font-medium text-navy">{o}
                      {!applied && offers(r.offer).length > 1 && <button title="Remove this offer" onClick={() => upd(r, { offer: offers(r.offer).filter((x) => x !== o).join('; ') })} className="text-ink-2 hover:text-red-700">×</button>}</span>))}
                    {conf(r.offerConfidence)}{offers(r.offer).length > 1 && <span className="text-[10px] text-ink-2">{offers(r.offer).length} root offers at this site</span>}</div>
                    : <span className="text-amber-800">No offer chosen</span>}
                  {!applied && r.offerSuggestions.length > 0 && <div className="flex flex-wrap gap-1">{r.offerSuggestions.filter((o) => o.label !== r.offer).map((o) => (
                    <span key={o.label} className="inline-flex items-center overflow-hidden rounded-full bg-violet-50 text-[11px] text-violet-900">
                      <button title="Use this offer" onClick={() => upd(r, { offer: o.label })} className="px-2 py-0.5 hover:bg-violet-100">{o.label.split('; ').join(' + ')} {conf(o.confidence)}</button>
                      {r.offer && !offers(r.offer).some((x) => offers(o.label).includes(x)) && <button title="Add as another offer at this site" onClick={() => upd(r, { offer: [...offers(r.offer), ...offers(o.label)].join('; ') })} className="border-l border-violet-200 px-1.5 py-0.5 font-bold hover:bg-violet-100">+</button>}</span>))}</div>}</div></td>
                <td className="p-2"><span className={`rounded-full px-2 py-0.5 text-[11px] font-semibold ${STATUS_STYLE[r.status] ?? 'bg-gray-100'}`}>{r.status}</span>
                  {r.issue && r.issue !== 'Duplicate row' && <span className="ml-1 rounded-full bg-note/40 px-2 py-0.5 text-[11px] font-semibold text-ink">{r.issue}</span>}
                  {r.note && <p className="mt-1 max-w-[240px] text-[11px] text-ink-2">{r.note}</p>}
                  {!applied && r.fixLabel && <button disabled={busy} onClick={() => act(() => nx.planFix(taskId, { rowIds: [r.id] }))} className="mt-1 inline-flex items-center gap-1 rounded-full bg-violet-50 px-2 py-0.5 text-[11px] text-violet-900 hover:bg-violet-100">Suggested: {r.fixLabel.replace(/^Use /, '')} {conf(r.fixConfidence)} · Apply</button>}</td>
                <td className="p-2 text-right">{applied ? <span className="text-xs text-ink-2">{r.decision}</span> : (
                  <span className="inline-flex gap-1">
                    <button title="Accept" disabled={busy || r.status === 'Needs input'} onClick={() => upd(r, { decision: 'Accepted' })} className={`rounded-full p-1.5 ${r.decision === 'Accepted' || r.decision === 'Edited' ? 'bg-green-600 text-white' : 'border border-gray-300 text-green-700'} disabled:opacity-40`}><Check className="size-3.5" /></button>
                    <button title="Reject" disabled={busy} onClick={() => upd(r, { decision: 'Rejected' })} className={`rounded-full p-1.5 ${r.decision === 'Rejected' ? 'bg-red-600 text-white' : 'border border-gray-300 text-red-700'}`}><X className="size-3.5" /></button>
                  </span>)}</td>
              </tr>
            ))}
            {page && page.rows.length === 0 && <tr><td colSpan={7} className="p-4 text-ink-2">No rows match.</td></tr>}
          </tbody>
        </table>
      </div>
      {page && page.total > page.size && (
        <div className="flex items-center justify-end gap-2 text-sm">
          <span className="text-ink-2">{(page.page - 1) * page.size + 1}–{Math.min(page.total, page.page * page.size)} of {page.total.toLocaleString()}</span>
          <button disabled={page.page <= 1} onClick={() => setF({ ...f, page: page.page - 1 })} className="rounded border border-gray-300 px-2 py-1 disabled:opacity-40">Previous</button>
          <button disabled={page.page * page.size >= page.total} onClick={() => setF({ ...f, page: page.page + 1 })} className="rounded border border-gray-300 px-2 py-1 disabled:opacity-40">Next</button>
        </div>
      )}
      {!applied && page && (
        <div className="fixed inset-x-0 bottom-0 z-20 border-t border-gray-200 bg-white/95 px-6 py-3 shadow-[0_-4px_16px_rgba(12,35,64,0.08)] backdrop-blur">
          <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-3">
            <Sparkles className="size-4 text-cowork" />
            <span className="text-sm text-ink"><b>{s?.accepted ?? 0}</b> accepted · <b>{s?.needsInput ?? 0}</b> need input · {s?.pending ?? 0} not decided. Only accepted rows that are ready are created; you can undo it.</span>
            {!task?.quoteId && <input value={customer} onChange={(e) => setCustomer(e.target.value)} placeholder="Customer (for the new quote)" className="rounded-lg border border-gray-300 px-2 py-1.5 text-sm" />}
            <button disabled={busy || reading || !(s?.accepted)} onClick={() => act(async () => { const t = await nx.planApply(taskId, undefined, customer || undefined); setTask(t); })}
              className="ml-auto inline-flex items-center gap-2 rounded-full bg-brand px-5 py-2 text-sm font-semibold text-white hover:bg-brand-dark disabled:opacity-50">{busy ? <Loader2 className="size-4 animate-spin" /> : <Check className="size-4" />}Apply plan</button>
          </div>
        </div>
      )}
    </div>
  );
}

function Edit({ value, placeholder, onSave, disabled }: { value?: string; placeholder?: string; onSave: (v: string) => void; disabled?: boolean }) {
  const [v, setV] = useState(value ?? '');
  useEffect(() => setV(value ?? ''), [value]);
  if (disabled) return <span>{value ?? '—'}</span>;
  return <input value={v} placeholder={placeholder} onChange={(e) => setV(e.target.value)} onBlur={() => { if (v !== (value ?? '')) onSave(v); }} onKeyDown={(e) => { if (e.key === 'Enter') (e.target as HTMLInputElement).blur(); }}
    className={`w-full min-w-0 rounded border px-1.5 py-0.5 text-sm ${v ? 'border-transparent hover:border-gray-300' : 'border-amber-300 bg-amber-50'} focus:border-brand`} />;
}

/** A step that needs an answer before ESM can prepare it (for example which opportunity the new quote is for): the question and its choices, answered here. */
export function StepQuestion({ runId, label, onAnswer }: { runId: string; label: string; onAnswer: (input: string, value: unknown) => void }) {
  const [q, setQ] = useState<{ prompt: string; input: string; options: { label: string; value: unknown }[] } | null>(null);
  const [typed, setTyped] = useState('');
  useEffect(() => { harness.run(runId).then((a) => { const x = a.result?.questions?.[0] as any; if (x) setQ({ prompt: x.prompt, input: x.typed?.input ?? x.input, options: (x.options ?? []).filter((o: any) => o.value !== null) }); }).catch(() => undefined); }, [runId]);
  if (!q) return null;
  return (
    <div className="grid gap-2 rounded-lg border border-amber-200 bg-amber-50 p-3">
      <p className="text-sm text-amber-950"><b>{label}:</b> {q.prompt}</p>
      <div className="flex flex-wrap gap-2">
        {q.options.slice(0, 8).map((o) => <button key={String(o.value)} onClick={() => onAnswer(q.input, o.value)} className="rounded-full border border-amber-300 bg-white px-3 py-1 text-xs font-medium hover:border-brand">{o.label}</button>)}
        <form onSubmit={(e) => { e.preventDefault(); if (typed.trim()) onAnswer(q.input, typed.trim()); }} className="flex gap-1">
          <input value={typed} onChange={(e) => setTyped(e.target.value)} placeholder="Or type the answer" className="rounded-full border border-amber-300 bg-white px-3 py-1 text-xs" />
          <button className="rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white">Answer</button></form>
      </div>
    </div>
  );
}
