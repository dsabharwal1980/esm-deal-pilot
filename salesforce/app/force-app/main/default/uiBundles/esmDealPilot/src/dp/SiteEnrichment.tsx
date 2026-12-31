import { useRef, useState } from 'react';
import { Check, FileUp, Loader2, RotateCcw, Trash2, Undo2, X } from 'lucide-react';
import { harness } from '@/api/harness';

/** Order enrichment for desk and multi-site quotes: the customer's documents read into a prepared change per site and detail;
 * the seller reviews it, changes a value or leaves it out, adds another document, then applies or discards. Nothing is written before Apply. */
type Change = { key: string; siteId: string; site: string; attr: string; label: string; current?: string | null; proposed?: string | null; source?: string; others?: string[]; fromDocument?: string | null; excluded?: boolean };
type Unmatched = { document: string; row: number; site?: string; reason: string };
type Preview = { title?: string; facts?: string[]; changes?: Change[]; same?: Change[]; excluded?: Change[]; unmatched?: Unmatched[]; documents?: string[]; ignoredColumns?: string[] };
type Doc = { fileName: string; rows: Record<string, unknown>[] };
/** the server stores a large change compactly: sites and distinct values listed once; per change [site, attribute, current, proposed, source, others, from document, left out] (-1 = none) */
type Compact = { rows?: number[][]; siteIds?: string[]; siteNames?: string[]; values?: string[]; attrs?: string[]; labels?: Record<string, string>; sources?: string[] };
function expand(p: (Preview & Compact) | null): Preview | null {
  if (!p || !p.rows) return p;
  const changes: Change[] = [], excluded: Change[] = [];
  const v = (i: number) => (i < 0 ? null : p.values?.[i] ?? null);
  for (const [s, a, cur, prop, si, oth, fd, out] of p.rows) {
    const siteId = p.siteIds?.[s] ?? '', attr = p.attrs?.[a] ?? '';
    const c: Change = { key: `${siteId}|${attr}`, siteId, site: p.siteNames?.[s] ?? siteId, attr, label: p.labels?.[attr] ?? attr, current: v(cur), proposed: v(prop), source: si >= 0 ? p.sources?.[si] : undefined, others: v(oth)?.split('; ') ?? [], fromDocument: v(fd), excluded: out === 1 };
    (out === 1 ? excluded : changes).push(c);
  }
  return { ...p, changes, excluded };
}

export default function SiteEnrichment({ quoteId, onChanged }: { quoteId: string; onChanged?: () => void }) {
  const [docs, setDocs] = useState<Doc[]>([]);
  const [runId, setRunId] = useState<string | null>(null);
  const [preview, setPreview] = useState<Preview | null>(null);
  const [edits, setEdits] = useState<Record<string, string>>({});   // what was prepared with
  const [draft, setDraft] = useState<Record<string, string>>({});   // the seller's changes not yet prepared
  const [applied, setApplied] = useState<{ runId: string; title: string } | null>(null);
  const [busy, setBusy] = useState('');
  const [error, setError] = useState('');
  const input = useRef<HTMLInputElement>(null);

  const prepare = async (nextDocs: Doc[], nextEdits: Record<string, string>) => {
    setBusy('Coworker is matching the details to the sites…'); setError('');
    try {
      if (runId) await harness.discard(quoteId, runId).catch(() => undefined);
      setRunId(null); setPreview(null);
      if (!nextDocs.length && !Object.keys(nextEdits).length) { setDocs([]); setEdits({}); setDraft({}); return; }
      let a = await harness.prepare(quoteId, 'Enrich_Order', { documents: nextDocs, edits: nextEdits });
      // ESM prepares it in the background: wait for it (up to two minutes)
      for (let i = 0; i < 40 && a.result?.runId && a.result.status === 'Preparing'; i++) { await new Promise((r) => setTimeout(r, 3000)); a = await harness.run(a.result.runId); }
      if (a.result?.status === 'Preparing') throw new Error('ESM is still preparing it; try again in a moment.');
      if (['Failed', 'Blocked'].includes(a.result?.status ?? '')) throw new Error(a.result?.message ?? 'The details could not be prepared.');
      setRunId(a.result?.runId ?? null); setPreview(expand((a.result?.summary ?? null) as Preview & Compact));
      setDocs(nextDocs); setEdits(nextEdits); setDraft({});
    } catch (e: any) { setError(String(e.message ?? e)); } finally { setBusy(''); }
  };
  const read = async (files: File[]) => {
    setBusy('Reading the document…'); setError('');
    try {
      const XLSX = await import('xlsx');
      const more: Doc[] = [];
      for (const f of files) {
        const wb = XLSX.read(await f.arrayBuffer(), { type: 'array', cellDates: true });
        const rows = XLSX.utils.sheet_to_json<Record<string, unknown>>(wb.Sheets[wb.SheetNames[0]], { defval: '', raw: false });
        more.push({ fileName: f.name, rows });
      }
      const next = [...docs.filter((d) => !more.some((m) => m.fileName === d.fileName)), ...more];
      setApplied(null);
      await prepare(next, edits);
    } catch (e: any) { setError(String(e.message ?? e)); setBusy(''); }
  };
  const apply = async () => {
    if (!runId) return;
    setBusy('Saving the details…'); setError('');
    try {
      let a = await harness.apply(quoteId, runId);
      // ESM applies it in the background: wait until it is saved and read back
      for (let i = 0; i < 40 && a.result?.runId && a.result.status === 'Applying'; i++) { await new Promise((r) => setTimeout(r, 3000)); a = await harness.run(a.result.runId); }
      if (['Failed', 'Mismatch'].includes(a.result?.status ?? '')) throw new Error(a.result?.message ?? 'The details could not be saved.');
      setApplied({ runId, title: preview?.title ?? 'Order enrichment' });
      setRunId(null); setPreview(null); setDocs([]); setEdits({}); setDraft({});
      onChanged?.();
    } catch (e: any) { setError(String(e.message ?? e)); } finally { setBusy(''); }
  };
  const discard = async () => { setBusy('Discarding…'); try { if (runId) await harness.discard(quoteId, runId); } catch { /* already gone */ } setRunId(null); setPreview(null); setDocs([]); setEdits({}); setDraft({}); setBusy(''); };
  const undo = async () => {
    if (!applied) return;
    setBusy('Undoing…'); setError('');
    try { await harness.undo(quoteId, applied.runId); setApplied(null); onChanged?.(); } catch (e: any) { setError(String(e.message ?? e)); } finally { setBusy(''); }
  };

  const value = (c: Change) => draft[c.key] ?? (c.excluded ? '' : c.proposed ?? '');
  const dirty = Object.keys(draft).length > 0;
  const rows = [...(preview?.changes ?? []), ...(preview?.excluded ?? [])];
  const bySite = rows.reduce<Record<string, Change[]>>((m, c) => { (m[c.site] ??= []).push(c); return m; }, {});
  const btn = 'inline-flex items-center gap-1 rounded-full border border-gray-300 px-3 py-1 text-xs font-medium disabled:opacity-50';

  return (
    <section id="q-enrichment" className="grid gap-3 rounded-2xl border border-gray-200 bg-white p-4 shadow-sm">
      <div className="flex flex-wrap items-start justify-between gap-2">
        <div><h3 className="font-bold text-ink">Order enrichment</h3>
          <p className="text-xs text-ink-2">Read the customer's documents (site contacts, access and hazards, installation location, AiR, number to keep). Coworker matches each row to a site and prepares the details; you review, change or leave out values, then apply. Nothing is saved before Apply, and Apply can be undone.</p></div>
        <div className="flex flex-wrap gap-2">
          <button disabled={!!busy} onClick={() => input.current?.click()} className={btn}>{busy ? <Loader2 className="size-3.5 animate-spin" /> : <FileUp className="size-3.5" />}{docs.length ? 'Add another document' : 'Read a customer document'}</button>
        </div>
        <input ref={input} type="file" multiple accept=".xlsx,.xls,.csv" className="hidden" onChange={(e) => { const picked = Array.from(e.target.files ?? []); e.target.value = ''; if (picked.length) read(picked); }} />
      </div>
      {busy && <p className="text-xs text-ink-2"><Loader2 className="mr-1 inline size-3.5 animate-spin" />{busy}</p>}
      {error && <p className="rounded bg-red-50 p-2 text-xs text-red-800">{error}</p>}
      {applied && !preview && <div className="flex flex-wrap items-center justify-between gap-2 rounded-lg bg-green-50 p-2 text-xs text-green-800"><span><Check className="mr-1 inline size-3.5" />Applied: {applied.title}. The details are on the sites and recorded.</span>
        <button disabled={!!busy} onClick={undo} className={btn + ' bg-white'}><Undo2 className="size-3.5" />Undo</button></div>}
      {!preview && !applied && !busy && <p className="text-xs text-ink-2">No document read yet. Each document can name sites by site name, postcode or address; a desk sale's one site needs no site column.</p>}
      {preview && (<>
        <div className="flex flex-wrap items-center gap-2">{docs.map((d) => (
          <span key={d.fileName} className="inline-flex items-center gap-1 rounded-full bg-page px-2 py-0.5 text-xs">{d.fileName} · {d.rows.length} rows
            <button aria-label={`Remove ${d.fileName}`} disabled={!!busy} onClick={() => prepare(docs.filter((x) => x.fileName !== d.fileName), edits)}><X className="size-3" /></button></span>))}</div>
        <div><p className="text-sm font-semibold text-ink">{preview.title}</p><ul className="mt-1 grid gap-0.5 text-xs text-ink-2">{(preview.facts ?? []).map((f, i) => <li key={i}>{f}</li>)}</ul></div>
        {Object.keys(bySite).length > 0 && <div className="max-h-96 overflow-auto rounded border border-gray-200">
          <table className="w-full text-left text-xs">
            <thead className="sticky top-0 bg-gray-50 text-ink-2"><tr><th className="p-1.5">Site</th><th className="p-1.5">Detail</th><th className="p-1.5">On the quote now</th><th className="p-1.5">Proposed (change it here)</th><th className="p-1.5">From</th><th className="p-1.5">Leave out</th></tr></thead>
            <tbody>{Object.entries(bySite).map(([site, cs]) => cs.map((c, i) => {
              const out = draft[c.key] === '' || (c.excluded && draft[c.key] === undefined);
              return (
                <tr key={c.key} className={'border-t border-gray-100 ' + (out ? 'text-ink-2 line-through' : '')}>
                  <td className="p-1.5 font-medium">{i === 0 ? site : ''}</td><td className="p-1.5">{c.label}</td>
                  <td className="p-1.5">{c.current || <span className="text-amber-800">not set</span>}</td>
                  <td className="p-1.5"><input aria-label={`${site} ${c.label}`} value={value(c)} disabled={out} onChange={(e) => setDraft({ ...draft, [c.key]: e.target.value === '' ? ' ' : e.target.value })}
                    className={'w-full rounded border px-1 py-0.5 ' + (draft[c.key] !== undefined && !out ? 'border-brand bg-tile' : 'border-gray-200')} /></td>
                  <td className="p-1.5">{c.source}{(c.others ?? []).length > 0 && <span className="block text-amber-800">also: {(c.others ?? []).join('; ')}</span>}{c.fromDocument && <span className="block text-ink-2">document said: {c.fromDocument}</span>}</td>
                  <td className="p-1.5"><input type="checkbox" checked={out} onChange={(e) => { const d = { ...draft }; if (e.target.checked) d[c.key] = ''; else if (c.excluded) d[c.key] = c.proposed ?? ' '; else delete d[c.key]; setDraft(d); }} aria-label={`Leave out ${site} ${c.label}`} /></td>
                </tr>);
            }))}</tbody>
          </table></div>}
        {(preview.unmatched ?? []).length > 0 && <div className="rounded border border-amber-200 bg-amber-50 p-2 text-xs text-amber-900"><p className="font-semibold">Not matched to a site (not applied)</p>
          <ul>{(preview.unmatched ?? []).map((u, i) => <li key={i}>{u.document}, row {u.row}{u.site ? ` (${u.site})` : ''}: {u.reason}</li>)}</ul></div>}
        {(preview.ignoredColumns ?? []).length > 0 && <p className="text-[11px] text-ink-2">Columns not used: {(preview.ignoredColumns ?? []).join(', ')}</p>}
        <div className="flex flex-wrap gap-2">
          {dirty ? <button disabled={!!busy} onClick={() => { const next = { ...edits }; for (const [k, v] of Object.entries(draft)) next[k] = v.trim(); prepare(docs, next); }} className="inline-flex items-center gap-1 rounded-full bg-brand px-4 py-1.5 text-sm font-semibold text-white disabled:opacity-50"><RotateCcw className="size-4" />Prepare again with my changes</button>
            : <button disabled={!!busy || !runId || !(preview.changes ?? []).length} onClick={apply} className="inline-flex items-center gap-1 rounded-full bg-brand px-4 py-1.5 text-sm font-semibold text-white disabled:opacity-50"><Check className="size-4" />Apply</button>}
          {dirty && <button disabled={!!busy} onClick={() => setDraft({})} className={btn}>Cancel my changes</button>}
          <button disabled={!!busy} onClick={discard} className={btn}><Trash2 className="size-3.5" />Discard</button>
        </div>
      </>)}
    </section>
  );
}
