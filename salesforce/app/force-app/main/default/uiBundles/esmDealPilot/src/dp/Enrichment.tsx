import { useEffect, useRef, useState } from 'react';
import { Copy, FileUp, Loader2, Save, Smartphone } from 'lucide-react';
import { nx, type Enrichment as E, type EnrichmentRow } from '@/api/nx';

/** Order enrichment (ES-8.4): billing id, request date, number type, MSISDN, SIM/eSIM, donor operator, pre-filled from the customer's files; missing fields per line. */
export default function Enrichment({ quoteId }: { quoteId: string }) {
  const [data, setData] = useState<E | null>(null);
  const [edits, setEdits] = useState<Record<string, Partial<EnrichmentRow>>>({});
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [copied, setCopied] = useState(false);
  const [onlyMissing, setOnlyMissing] = useState(false);
  useEffect(() => { if (data && !data.missing) setOnlyMissing(false); }, [data?.missing]);
  const input = useRef<HTMLInputElement>(null);
  const load = () => nx.enrichment(quoteId).then(setData).catch((e) => setError(String(e.message ?? e)));
  useEffect(() => { load(); }, [quoteId]);
  const upload = async (f: File) => {
    setBusy(true); setError('');
    try {
      const XLSX = await import('xlsx');
      const wb = XLSX.read(await f.arrayBuffer(), { type: 'array', cellDates: true });
      const rows = XLSX.utils.sheet_to_json(wb.Sheets[wb.SheetNames[0]], { defval: '', raw: false });
      setData(await nx.captureEnrichment(quoteId, f.name, rows));
    } catch (e: any) { setError(String(e.message ?? e)); } finally { setBusy(false); }
  };
  const save = async () => { setBusy(true); try { setData(await nx.saveEnrichment(Object.entries(edits).map(([Id, v]) => ({ Id, ...v })))); setEdits({}); } catch (e: any) { setError(String(e.message ?? e)); } finally { setBusy(false); } };
  const cell = (r: EnrichmentRow, f: keyof EnrichmentRow, opts?: string[]) => {
    const v = (edits[r.Id]?.[f] ?? r[f] ?? '') as string;
    const set = (x: string) => setEdits({ ...edits, [r.Id]: { ...edits[r.Id], [f]: x } });
    const cls = `w-full rounded border px-1 py-0.5 text-xs ${!v || v === 'Not set' ? 'border-amber-300 bg-amber-50' : 'border-transparent hover:border-gray-300'}`;
    return opts ? <select value={v} onChange={(e) => set(e.target.value)} className={cls}>{opts.map((o) => <option key={o}>{o}</option>)}</select>
      : <input value={v} type={f === 'Customer_Request_Date__c' ? 'date' : 'text'} onChange={(e) => set(e.target.value)} className={cls} />;
  };
  return (
    <section id="q-enrichment" className="grid gap-3 rounded-2xl border border-gray-200 bg-white p-4 shadow-sm">
      <div className="flex flex-wrap items-start justify-between gap-2">
        <div><h3 className="flex items-center gap-2 font-bold text-ink"><Smartphone className="size-4 text-brand" />Order enrichment</h3>
          <p className="text-xs text-ink-2">Pre-filled from the customer's porting forms and SIM lists: no line-by-line typing, no CSV round-trip. Missing fields are flagged per line.</p></div>
        <div className="flex gap-2">
          <button disabled={busy} onClick={() => input.current?.click()} className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-3 py-1 text-xs font-medium">{busy ? <Loader2 className="size-3.5 animate-spin" /> : <FileUp className="size-3.5" />}Read a customer file</button>
          {data?.link && <button onClick={() => { navigator.clipboard?.writeText(data.link!); setCopied(true); setTimeout(() => setCopied(false), 2000); }} className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-3 py-1 text-xs font-medium"><Copy className="size-3.5" />{copied ? 'Copied' : 'Copy customer link'}</button>}
          {Object.keys(edits).length > 0 && <button disabled={busy} onClick={save} className="inline-flex items-center gap-1 rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white"><Save className="size-3.5" />Save</button>}
        </div>
        <input ref={input} type="file" accept=".xlsx,.xls,.csv" className="hidden" onChange={(e) => { const f = e.target.files?.[0]; if (f) upload(f); e.target.value = ''; }} />
      </div>
      {error && <p className="rounded bg-red-50 p-2 text-xs text-red-800">{error}</p>}
      {data && data.count === 0 && <p className="text-xs text-ink-2">No enrichment data yet. Read the customer's porting form or SIM list, and each line is matched to its subscriber on the quote.</p>}
      {data && data.count > 0 && (<>
        <div className="flex flex-wrap items-center gap-3"><p className="text-xs text-ink-2"><b>{data.count}</b> lines · <b className={data.missing ? 'text-amber-800' : 'text-green-700'}>{data.missing}</b> with missing fields · <b>{data.esim}</b> eSIM profiles requested</p>{data.missing > 0 && <button onClick={() => setOnlyMissing(!onlyMissing)} className={`rounded-full border px-3 py-1 text-xs ${onlyMissing ? 'border-navy bg-navy text-white' : 'border-amber-300 bg-amber-50 text-amber-900'}`}>{onlyMissing ? 'Show all lines' : `Only lines with missing fields (${data.missing})`}</button>}</div>
        <div className="overflow-x-auto"><table className="w-full min-w-[900px] text-left text-xs">
          <thead className="text-ink-2"><tr><th className="p-1">Subscriber</th><th className="p-1">Billing id</th><th className="p-1">Request date</th><th className="p-1">Number type</th><th className="p-1">MSISDN</th><th className="p-1">SIM</th><th className="p-1">Donor operator</th><th className="p-1">Status</th></tr></thead>
          <tbody>{data.rows.filter((r) => !onlyMissing || r.Status__c === 'Needs input' || !!edits[r.Id]).map((r) => (
            <tr key={r.Id} className="border-t border-gray-100"><td className="p-1 font-medium">{r.Subscriber__c}</td><td className="p-1">{cell(r, 'Billing_Id__c')}</td><td className="p-1">{cell(r, 'Customer_Request_Date__c')}</td>
              <td className="p-1">{cell(r, 'Number_Type__c', ['Not set', 'Easy number', 'Defined by operator', 'Prepaid migration', 'MNP (porting)'])}</td><td className="p-1">{cell(r, 'MSISDN__c')}</td>
              <td className="p-1">{cell(r, 'SIM_Type__c', ['Not set', 'SIM', 'eSIM'])}</td><td className="p-1">{/porting/i.test(String(edits[r.Id]?.Number_Type__c ?? r.Number_Type__c ?? '')) ? cell(r, 'Donor_Operator__c') : <span className="text-ink-2">not ported</span>}</td>
              <td className="p-1"><span className={`rounded-full px-2 py-0.5 font-semibold ${r.Status__c === 'Needs input' ? 'bg-amber-100 text-amber-900' : 'bg-green-50 text-green-700'}`}>{r.Status__c}</span>{r.Missing_Fields__c && <span className="block text-[10px] text-ink-2">{r.Missing_Fields__c}</span>}</td></tr>))}</tbody>
        </table></div></>)}
    </section>
  );
}
