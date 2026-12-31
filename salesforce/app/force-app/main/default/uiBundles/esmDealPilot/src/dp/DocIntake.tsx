import { useEffect, useRef, useState } from 'react';
import { FileUp, Loader2, Mail, Sparkles, X } from 'lucide-react';
import { readFile } from '@/api/readFile';
import { nx } from '@/api/nx';

/** Start from what the customer sent (ES-2.3): drop a site list, RFP or email; the Quote Planning Agent reads it into a plan to review. */
export default function DocIntake({ quoteId, onStarted, onClose }: { quoteId: string | null; onStarted: (taskId: string) => void; onClose?: () => void }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [paste, setPaste] = useState('');
  const [customer, setCustomer] = useState('');
  const [over, setOver] = useState(false);
  const input = useRef<HTMLInputElement>(null);
  // Escape closes it, like the other panels
  useEffect(() => { if (!onClose) return; const h = (e: KeyboardEvent) => { if (e.key === 'Escape' && !busy) onClose(); }; window.addEventListener('keydown', h); return () => window.removeEventListener('keydown', h); }, [onClose, busy]);
  const start = async (b: { fileName?: string; rows?: unknown[]; text?: string }) => {
    setBusy(true); setError('');
    try { const t = await nx.planStart({ quoteId, customer: customer || undefined, ...b }); onStarted(t.taskId); }
    catch (e: any) { setError(String(e.message ?? e)); } finally { setBusy(false); }
  };
  const take = async (f: File) => {
    setBusy(true); setError('');
    try {
      const r = await readFile(f);
      if (r.kind === 'rows') await start({ fileName: f.name, rows: r.rows.map((x) => ({ name: x.name, street: [x.street, x.street2].filter(Boolean).join(', '), town: x.town, postcode: x.postcode, type: x.type,
        service: [x.service, x.bandwidth, x.resilience, x.term].filter(Boolean).join(' '), source: x.source })) });
      else await start({ fileName: f.name, text: r.text });
    } catch (e: any) { setError(String(e.message ?? e)); setBusy(false); }
  };
  return (
    <section className="grid gap-4 rounded-2xl border border-gray-200 bg-white p-5 shadow-sm">
      <div className="relative grid gap-1">
        {onClose && <button onClick={onClose} disabled={busy} aria-label="Close" title="Close" className="absolute right-0 top-0 inline-flex items-center gap-1 rounded-full border border-gray-300 px-2.5 py-1 text-xs font-medium text-ink-2 hover:bg-page disabled:opacity-50"><X className="size-3.5" />Close</button>}
        <h2 className="flex items-center gap-2 pr-20 text-lg font-bold text-ink"><Sparkles className="size-5 text-cowork" />{quoteId ? 'Add from a customer document' : 'New quote from a customer document'}</h2>
        <p className="text-sm text-ink-2">Drop the RFP, site list (Excel, CSV), Word tender, PDF, or paste the customer's email. The Quote Planning Agent reads it into a plan of sites, groups and offers. You review it; nothing is created until you apply it.</p>
      </div>
      {!quoteId && <label className="grid gap-1 text-xs font-medium text-ink-2">Customer (if the document does not say)
        <input value={customer} onChange={(e) => setCustomer(e.target.value)} placeholder="For example Northgate Retail Group" className="rounded-lg border border-gray-300 px-3 py-2 text-sm" /></label>}
      <div onDragOver={(e) => { e.preventDefault(); setOver(true); }} onDragLeave={() => setOver(false)} onDrop={(e) => { e.preventDefault(); setOver(false); const f = e.dataTransfer.files?.[0]; if (f) take(f); }}
        className={`grid justify-items-center gap-2 rounded-xl border-2 border-dashed px-4 py-8 text-center ${over ? 'border-cowork bg-violet-50' : 'border-tile bg-page'}`}>
        {busy ? <Loader2 className="size-6 animate-spin text-cowork" /> : <FileUp className="size-6 text-brand" />}
        <p className="font-medium text-ink">{busy ? 'Reading the document…' : 'Drop the file here'}</p>
        <button disabled={busy} onClick={() => input.current?.click()} className="rounded-full bg-brand px-4 py-1.5 text-sm font-semibold text-white hover:bg-brand-dark disabled:opacity-60">Choose a file</button>
        <input ref={input} type="file" accept=".xlsx,.xls,.csv,.pdf,.docx,.txt" className="hidden" onChange={(e) => { const f = e.target.files?.[0]; if (f) take(f); e.target.value = ''; }} />
      </div>
      <details className="rounded-lg border border-gray-200 px-3 py-2">
        <summary className="flex cursor-pointer items-center gap-2 text-sm font-medium text-ink"><Mail className="size-4 text-brand" />Or paste the text of an email</summary>
        <textarea value={paste} onChange={(e) => setPaste(e.target.value)} rows={6} className="mt-2 w-full rounded-lg border border-gray-300 p-2 text-sm" placeholder="Paste the customer's email or RFP text" />
        <button disabled={busy || !paste.trim()} onClick={() => start({ fileName: 'Pasted email', text: paste })} className="mt-2 rounded-full bg-brand px-4 py-1.5 text-sm font-semibold text-white disabled:opacity-50">Read it into a plan</button>
      </details>
      {error && <p className="rounded-lg border border-red-200 bg-red-50 p-2 text-sm text-red-800">{error}</p>}
    </section>
  );
}
