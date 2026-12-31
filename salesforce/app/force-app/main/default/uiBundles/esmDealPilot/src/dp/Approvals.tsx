import { useEffect, useState } from 'react';
import { ArrowLeft, Bot, Check, Gavel, Loader2, MessageSquareReply, ShieldAlert, X } from 'lucide-react';
import { nx, type Approval, type QuoteApproval, type Review } from '@/api/nx';
import { fmtMoney } from '@/lib/currency';

/** The deal desk (ES-7.2, 7.5): approval cards with margin, risk and justification; approve, reject or counter-propose, recorded on the exact discount. */
export default function Approvals({ initial, initialDecision, onBack, onOpenQuote, onAsk }: { initial?: string; initialDecision?: string; onBack: () => void; onOpenQuote: (id: string) => void; onAsk?: (quoteId: string, text: string) => void }) {
  const [list, setList] = useState<Approval[] | null>(null);
  const [quotes, setQuotes] = useState<QuoteApproval[] | null>(null);
  const [qsel, setQsel] = useState<string | undefined>();
  const [qmode, setQmode] = useState<'approve' | 'reject' | undefined>();
  const [qnote, setQnote] = useState('');
  const [sel, setSel] = useState<string | undefined>(initial);
  const [review, setReview] = useState<Review | null>(null);
  const [mode, setMode] = useState<string | undefined>(initialDecision);
  const [comment, setComment] = useState('');
  const [counter, setCounter] = useState('');
  const [busy, setBusy] = useState(false);
  const [done, setDone] = useState('');
  const [error, setError] = useState('');
  const load = () => Promise.all([nx.approvals(), nx.quoteApprovals()]).then(([l, q]) => { setList(l); setQuotes(q); if (q[0] && !sel) setQsel(q[0].quoteId); else if (!sel && l[0]) setSel(l[0].discountId); }).catch((e) => setError(String(e.message ?? e)));
  useEffect(() => { load(); }, []);
  useEffect(() => { if (!sel) return; setReview(null); setDone(''); nx.review(sel).then(setReview).catch((e) => setError(String(e.message ?? e))); }, [sel]);
  const decide = async (d: 'Approve' | 'Reject' | 'Counter') => {
    setBusy(true); setError('');
    try { await nx.decide(sel!, d, comment || undefined, d === 'Counter' ? Number(counter) : undefined); setDone(d === 'Approve' ? 'Approved. The seller can apply it; the quote is repriced by ESM.' : d === 'Reject' ? 'Rejected. The seller sees your reason.' : `Counter-proposal sent: ${counter}%. It comes back to the seller to accept or decline.`); setMode(undefined); setComment(''); setCounter(''); load(); }
    catch (e: any) { setError(String(e.message ?? e)); } finally { setBusy(false); }
  };
  const m = review?.margin;
  const pct = (n?: number) => (n == null ? '—' : `${n}%`);
  const money = (n?: number) => (n == null ? '—' : fmtMoney(n));
  return (
    <div className="mx-auto grid w-full max-w-6xl gap-4 pb-16 pt-4">
      <button onClick={onBack} className="inline-flex items-center gap-1 justify-self-start text-xs text-brand hover:underline"><ArrowLeft className="size-3.5" />Back</button>
      {(quotes ?? []).length > 0 && (<section aria-label="Quotes waiting for approval" className="grid gap-3">
        <header><p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-ink-2">Quote approvals</p><h1 className="text-2xl font-bold text-ink">Quotes waiting for your approval</h1>
          <p className="text-sm text-ink-2">The level follows the largest reason: the reduction below the catalogue price, the number of sites and the monthly total. Your decision is applied on the quote, with your reason, and recorded.</p></header>
        <div className="grid gap-4 lg:grid-cols-[300px_minmax(0,1fr)]">
          <ul className="grid content-start gap-2">{quotes!.map((a) => (
            <li key={a.quoteId}><button onClick={() => { setQsel(a.quoteId); setSel(undefined); setQmode(undefined); }} className={`w-full rounded-xl border bg-white px-3 py-2 text-left ${qsel === a.quoteId ? 'border-brand ring-2 ring-tile' : 'border-gray-200 hover:border-brand'}`}>
              <span className="block font-semibold">{a.customer}</span><span className="block text-xs text-ink-2">{a.quoteName}</span>
              <span className="mt-1 inline-block rounded-full bg-amber-50 px-2 text-[11px] font-semibold text-amber-800">{a.role}</span><span className="block text-xs text-ink-2">from {a.requestedBy ?? 'the seller'}</span></button></li>))}
          </ul>
          {(() => { const a = (quotes ?? []).find((x) => x.quoteId === qsel); if (!a) return null; return (
            <section className="grid content-start gap-4 rounded-2xl border border-gray-200 bg-white p-5 shadow-sm">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div><h2 className="text-xl font-bold text-ink">{a.customer}</h2><p className="text-sm text-ink-2"><button className="text-brand hover:underline" onClick={() => onOpenQuote(a.quoteId)}>{a.quoteName}</button> · from {a.requestedBy ?? 'the seller'}{a.since ? `, ${new Date(a.since).toLocaleString()}` : ''}</p></div>
                <span className="rounded-full bg-amber-50 px-3 py-1 text-xs font-semibold text-amber-800">Needs {a.role}</span>
              </div>
              <div className="grid gap-3 sm:grid-cols-3">
                {[['Level', a.role], ['Monthly total', money(a.monthly)], ['Sites', String(a.sites ?? '—')]].map(([l, v]) => (
                  <div key={l} className="rounded-xl bg-page p-3"><p className="text-[11px] font-semibold uppercase text-ink-2">{l}</p><p className="font-bold text-ink">{v}</p></div>))}
              </div>
              <div className="rounded-xl border border-gray-200 p-3 text-sm"><p className="font-semibold">Why it needs approval</p><ul className="mt-1 list-disc pl-5">{(a.reasons ?? []).map((r) => <li key={r}>{r}</li>)}</ul></div>
              {(a.overrides ?? []).length > 0 && <div className="rounded-xl border border-gray-200 p-3 text-sm"><p className="font-semibold">Seller overrides</p>
                <ul className="mt-1 grid gap-1">{a.overrides!.map((o, i) => <li key={i}><b>{o.label}</b>: {money(o.list)} → {money(o.value)}{o.pct ? ` (${o.pct}% below the catalogue)` : ''}{o.reason ? ` · reason: ${o.reason}` : ''}</li>)}</ul></div>}
              {a.note && <p className="rounded-xl border border-gray-200 p-3 text-sm"><b>Seller's note:</b> {a.note}</p>}
              <div className="grid gap-2">
                {qmode && <textarea value={qnote} onChange={(e) => setQnote(e.target.value)} rows={2} placeholder={qmode === 'approve' ? 'Your reason (recorded with the approval)' : 'Why (the seller sees this)'} className="rounded-lg border border-gray-300 p-2 text-sm" aria-label="Your reason" />}
                <div className="flex flex-wrap gap-2">{qmode ? (<>
                  <button disabled={!qnote.trim()} onClick={() => onAsk?.(a.quoteId, `${qmode === 'approve' ? 'Approve' : 'Reject'} the quote: ${qnote.trim()}`)} className="inline-flex items-center gap-1 rounded-full bg-brand px-4 py-1.5 text-sm font-semibold text-white disabled:opacity-50">Confirm: {qmode}</button>
                  <button onClick={() => setQmode(undefined)} className="rounded-full border border-gray-300 px-4 py-1.5 text-sm">Cancel</button></>) : (<>
                  <button onClick={() => setQmode('approve')} className="inline-flex items-center gap-1 rounded-full bg-green-700 px-4 py-1.5 text-sm font-semibold text-white"><Check className="size-4" />Approve</button>
                  <button onClick={() => setQmode('reject')} className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-4 py-1.5 text-sm"><X className="size-4" />Reject</button></>)}
                </div>
                <p className="text-xs text-ink-2">Confirming records the decision on the quote straight away (it can be undone there).</p>
              </div>
            </section>); })()}
        </div>
      </section>)}
      <header><p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-ink-2">Deal desk</p><h1 className="text-2xl font-bold text-ink">Discounts waiting for your decision</h1>
        <p className="text-sm text-ink-2">Nothing is repriced until you approve. Your decision is recorded against this exact discount, in ESM's approval history.</p></header>
      {error && <p className="rounded-lg border border-red-200 bg-red-50 p-2 text-sm text-red-800">{error}</p>}
      <div className="grid gap-4 lg:grid-cols-[300px_minmax(0,1fr)]">
        <ul className="grid content-start gap-2">
          {list === null && <li className="text-ink-2"><Loader2 className="mr-2 inline size-4 animate-spin" />Loading…</li>}
          {list?.length === 0 && <li className="rounded-xl border border-gray-200 bg-white p-3 text-ink-2">Nothing is waiting for you.</li>}
          {list?.map((a) => (
            <li key={a.discountId}><button onClick={() => { setSel(a.discountId); setQsel(undefined); }} className={`w-full rounded-xl border bg-white px-3 py-2 text-left ${sel === a.discountId ? 'border-brand ring-2 ring-tile' : 'border-gray-200 hover:border-brand'}`}>
              <span className="block font-semibold">{a.name}</span><span className="block text-xs text-ink-2">{a.customer} · {a.quoteName}</span>
              <span className="block text-xs text-ink-2">from {a.requestedBy}</span>{a.counterMatch && <span className="mt-1 inline-block rounded-full bg-green-50 px-2 text-[11px] font-semibold text-green-700">{a.counterMatch}</span>}</button></li>
          ))}
        </ul>
        {sel && !qsel && (
          <section className="grid content-start gap-4 rounded-2xl border border-gray-200 bg-white p-5 shadow-sm">
            {!review ? <p className="text-ink-2"><Loader2 className="mr-2 inline size-4 animate-spin" />The Deal Desk Agent is working out margin and risk…</p> : (<>
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div><h2 className="text-xl font-bold text-ink">{review.name}</h2><p className="text-sm text-ink-2">{review.customer} · <button className="text-brand hover:underline" onClick={() => onOpenQuote(review.quoteId)}>{review.quoteName}</button> · from {review.requestedBy}</p></div>
                <span className={`rounded-full px-3 py-1 text-xs font-semibold ${review.belowThreshold ? 'bg-red-50 text-red-700' : 'bg-green-50 text-green-700'}`}>{review.belowThreshold ? 'Below margin threshold' : 'Within margin threshold'}</span>
              </div>
              <div className="grid gap-3 sm:grid-cols-4">
                {[['Discount', review.discount.label], ['Takes off', `${money(m?.takesOff)} a month`], ['Margin', `${pct(m?.marginBefore)} → ${pct(m?.marginAfter)}`], ['Threshold', pct(review.threshold)]].map(([l, v]) => (
                  <div key={l} className="rounded-xl bg-page p-3"><p className="text-[11px] font-semibold uppercase text-ink-2">{l}</p><p className="font-bold text-ink">{v}</p></div>))}
              </div>
              <p className="rounded-xl border border-gray-200 p-3 text-sm"><b>Seller's reason:</b> {(review.reason ?? '').replace(/\[esm-held[^\]]*\]/g, '').trim() || 'No reason given'}</p>
              <div className="grid gap-2 rounded-xl border border-violet-200 bg-violet-50/60 p-3">
                <p className="flex items-center gap-2 text-sm font-semibold text-violet-900"><Bot className="size-4" />Risk summary (Deal Desk Agent)</p>
                <p className="text-sm text-ink">{review.summary}</p>
                <ul className="grid gap-1 text-sm">{review.risks.map((r) => <li key={r.label} className="flex items-start gap-2"><ShieldAlert className={`mt-0.5 size-4 shrink-0 ${r.level === 'high' ? 'text-red-600' : r.level === 'medium' ? 'text-amber-600' : 'text-green-600'}`} /><span><b>{r.label}:</b> {r.text}</span></li>)}</ul>
                <p className="text-xs text-violet-900">{review.recommendation}. You decide.</p>
              </div>
              {done ? <p className="rounded-xl bg-green-50 p-3 font-medium text-green-800">{done}</p> : (
                <div className="grid gap-2">
                  {mode === 'Counter' && <label className="grid gap-1 text-sm">The discount you would approve (%)<input type="number" value={counter} onChange={(e) => setCounter(e.target.value)} className="w-32 rounded-lg border border-gray-300 px-2 py-1.5" /></label>}
                  {mode && <textarea value={comment} onChange={(e) => setComment(e.target.value)} rows={2} placeholder={mode === 'Approve' ? 'Comment (optional)' : 'Why (the seller sees this)'} className="rounded-lg border border-gray-300 p-2 text-sm" />}
                  <div className="flex flex-wrap gap-2">
                    {mode ? (<>
                      <button disabled={busy || (mode !== 'Approve' && !comment && mode !== 'Counter') || (mode === 'Counter' && !counter)} onClick={() => decide(mode as any)} className="inline-flex items-center gap-1 rounded-full bg-brand px-4 py-1.5 text-sm font-semibold text-white disabled:opacity-50">{busy && <Loader2 className="size-4 animate-spin" />}Confirm: {mode === 'Counter' ? 'counter-propose' : mode.toLowerCase()}</button>
                      <button onClick={() => setMode(undefined)} className="rounded-full border border-gray-300 px-4 py-1.5 text-sm">Cancel</button></>) : (<>
                      <button onClick={() => setMode('Approve')} className="inline-flex items-center gap-1 rounded-full bg-green-700 px-4 py-1.5 text-sm font-semibold text-white"><Check className="size-4" />Approve</button>
                      <button onClick={() => setMode('Counter')} className="inline-flex items-center gap-1 rounded-full border border-brand px-4 py-1.5 text-sm font-semibold text-brand"><MessageSquareReply className="size-4" />Counter-propose</button>
                      <button onClick={() => setMode('Reject')} className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-4 py-1.5 text-sm"><X className="size-4" />Reject</button></>)}
                  </div>
                </div>)}
            </>)}
          </section>
        )}
        {!sel && !qsel && list && list.length > 0 && <p className="text-ink-2"><Gavel className="mr-2 inline size-4" />Choose a discount.</p>}
      </div>
    </div>
  );
}
