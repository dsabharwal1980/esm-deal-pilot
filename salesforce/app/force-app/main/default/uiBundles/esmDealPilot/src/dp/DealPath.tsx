import { useEffect, useState } from 'react';
import { Building, Building2, Check, ChevronDown, Send, Smartphone, Sparkles, Store, TrendingUp } from 'lucide-react';
import { nx, type Journey, type JourneyStep } from '@/api/nx';

/**
 * One deal path for every deal: single site, small business or large enterprise. The same eight steps, with the ones that do not apply
 * to this deal skipped automatically (and the reason said). The type comes from the deal; the seller can change it, and when the deal
 * grows past its type the path offers the bigger workflow (it never switches on its own). Each step opens the screen where it is done.
 */
const TYPES: { key: 'single' | 'small' | 'large' | 'mobile'; label: string; icon: typeof Store; text: string }[] = [
  { key: 'single', label: 'Single site', icon: Store, text: 'One address: plan, add-ons, order' },
  { key: 'small', label: 'Small business', icon: Building, text: 'A handful of sites, light approvals' },
  { key: 'large', label: 'Large enterprise', icon: Building2, text: 'Documents, Groups, versions, approvals' },
  { key: 'mobile', label: 'Mobile fleet', icon: Smartphone, text: 'Subscribers by plan, no addresses to check' } ];
/** done in one click when the suggestion is sent unchanged */
export const ONE_CLICK = new Set(['Record_Desk_Signature', 'Request_Quote_Approval', 'Plan_Site_Installation', 'Complete_Desk_Checkout', 'Send_Desk_Contract']);
const keyOf = (quoteId: string) => `dp-journey-${quoteId}`;
export const rememberDealType = (quoteId: string, type: string) => { try { localStorage.setItem(keyOf(quoteId), type); } catch { /* private mode */ } };

export default function DealPath({ quoteId, refreshKey, onGo }: { quoteId: string; refreshKey: number; onGo: (screen: string, step: JourneyStep) => void }) {
  const [j, setJ] = useState<Journey | null>(null);
  const [as, setAs] = useState<string | undefined>(() => { try { return localStorage.getItem(keyOf(quoteId)) ?? undefined; } catch { return undefined; } });
  const [pick, setPick] = useState(false);
  const [kept, setKept] = useState(false);
  const [next, setNext] = useState('');
  const [nextKey, setNextKey] = useState<string | null>(null);
  useEffect(() => { nx.journey(quoteId, as).then(setJ).catch(() => setJ(null)); }, [quoteId, refreshKey, as]);
  /* ESM applies and verifies in the background: the path looks again every 20 seconds, so it moves on once a change is verified */
  useEffect(() => { const t = setInterval(() => { if (document.visibilityState === 'visible') nx.journey(quoteId, as).then(setJ).catch(() => {}); }, 20000); return () => clearInterval(t); }, [quoteId, as]);
  if (!j || !j.enabled || !j.steps) return null;
  const choose = (t: string) => { rememberDealType(quoteId, t); setAs(t); setPick(false); setKept(false); };
  const shown = j.steps.filter((s) => s.state !== 'skipped');
  const skipped = j.steps.filter((s) => s.state === 'skipped');
  const T = j.type === 'desk' ? { key: 'desk', label: 'Desk sale', icon: Store, text: '' } : j.type === 'multisite' ? { key: 'multisite', label: 'Multi-site', icon: Building2, text: '' } : TYPES.find((t) => t.key === j.type) ?? TYPES[1];
  // the step whose suggestion is shown: the one the seller clicked, else the current one
  // the suggestion follows the deal: a new step, or the same step with a new suggestion (contract sent, then signed)
  // a step offers either a suggestion (an action from the registry, or words) or a hint when only the seller knows the answer
  const has = (s: (typeof shown)[number]) => !!(s.ask || s.placeholder);
  const sig = (s: (typeof shown)[number]) => `${s.key}|${s.ask ?? s.placeholder}`;
  const focus = shown.find((s) => s.key === nextKey?.split('|')[0] && has(s)) ?? shown.find((s) => s.state === 'current' && has(s));
  if (focus && nextKey !== sig(focus)) { setNextKey(sig(focus)); setNext(focus.ask ?? ''); }
  /* the suggestion asked unchanged: its exact action, prepared directly (nothing to interpret); edited words go to Coworker.
     Steps with nothing to choose and no money or customer involved are done in one click (prepared, checked, applied; Undo on the result);
     sending the contract too (Undo withdraws it); the basket, prices and documents still wait for review. */
  const oneClick = (!!focus?.prepare && ONE_CLICK.has(String((focus.prepare as { capability?: string }).capability)) && next.trim() === (focus?.ask ?? '').trim()) || (focus?.key === 'site' && !focus.ask);
  const send = () => {
    const t = next.trim(); if (!t) return;
    if (focus?.prepare && t === (focus.ask ?? '').trim()) window.dispatchEvent(new CustomEvent('dp-prepare', { detail: { ...focus.prepare, label: t, auto: oneClick } }));
    // the site typed on the Site step: added in one click (the address is checked; Undo on the result)
    else if (focus?.key === 'site' && !focus.ask) window.dispatchEvent(new CustomEvent('dp-ask-auto', { detail: { text: t, capabilities: ['Add_Sites'] } }));
    else window.dispatchEvent(new CustomEvent('dp-ask', { detail: t }));
  };
  return (
    <section className="grid gap-2 rounded-xl border border-gray-200 bg-white p-3">
      <div className="flex flex-wrap items-center gap-2">
        <span className="text-[11px] font-semibold uppercase tracking-[0.18em] text-ink-2">Deal path</span>
        <div className="relative">
          <button onClick={() => setPick(!pick)} className="inline-flex items-center gap-1.5 rounded-full bg-tile px-3 py-1 text-xs font-semibold text-navy"><T.icon className="size-3.5" />{j.typeLabel}{[j.sites ? `${j.sites.toLocaleString()} site${j.sites === 1 ? '' : 's'}` : '', (j as any).subscribers ? `${(j as any).subscribers.toLocaleString()} subscriber${(j as any).subscribers === 1 ? '' : 's'}` : ''].filter(Boolean).map((x) => ` · ${x}`).join('') || (j.sites != null ? ' · 0 sites' : '')}<ChevronDown className="size-3.5" /></button>
          {pick && (
            <div className="absolute left-0 top-8 z-30 grid w-72 gap-1 rounded-xl border border-gray-200 bg-white p-2 shadow-xl">
              <p className="px-2 text-[11px] text-ink-2">Set from the deal size{j.detectedLabel ? ` (this deal looks like ${j.detectedLabel.toLowerCase()})` : ''}. Choose another workflow if it fits better.</p>
              {TYPES.map((t) => (
                <button key={t.key} onClick={() => choose(t.key)} className={`flex items-start gap-2 rounded-lg px-2 py-1.5 text-left hover:bg-page ${t.key === j.type ? 'bg-page' : ''}`}>
                  <t.icon className="mt-0.5 size-4 text-brand" /><span><b className="text-sm text-ink">{t.label}</b><span className="block text-[11px] text-ink-2">{t.text}</span></span>{t.key === j.type && <Check className="ml-auto size-4 text-green-700" />}</button>))}
            </div>)}
        </div>
      </div>
      {j.grow && !kept && (
        <div className="flex flex-wrap items-center gap-2 rounded-xl border border-violet-200 bg-violet-50 px-3 py-2 text-sm text-violet-950">
          <TrendingUp className="size-4" /><span className="min-w-0 flex-1"><b>{j.grow.text.split('. ')[0]}.</b> {j.grow.text.split('. ').slice(1).join('. ')}</span>
          <button onClick={() => choose(j.grow!.to)} className="rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white">Switch to {j.grow.toLabel.toLowerCase()}</button>
          <button onClick={() => setKept(true)} className="rounded-full border border-violet-300 bg-white px-3 py-1 text-xs">Keep the current one</button>
        </div>)}
      <ol className="flex w-full overflow-x-auto rounded-xl border border-gray-200">
        {shown.map((s, i) => (
          <li key={s.key} className={`min-w-[120px] flex-1 ${i ? 'border-l border-gray-200' : ''}`}>
            <button onClick={() => { if (has(s)) { setNextKey(sig(s)); setNext(s.ask ?? ''); } else onGo(s.screen, s); }} title={s.hint}
              className={`grid h-full w-full gap-0.5 px-3 py-2 text-left ${s.state === 'current' ? 'bg-navy text-white' : s.state === 'done' ? 'bg-green-50/60 text-ink hover:bg-green-50' : 'text-ink hover:bg-page'}`}>
              <span className="flex items-center gap-1.5 text-sm font-semibold">
                <span className={`inline-flex size-5 items-center justify-center rounded-full text-[11px] font-bold ${s.state === 'current' ? 'bg-white text-navy' : s.state === 'done' ? 'bg-green-600 text-white' : 'bg-tile text-navy'}`}>{s.state === 'done' ? <Check className="size-3" /> : i + 1}</span>{s.label}</span>
              <span className={`truncate text-[11px] ${s.state === 'current' ? 'text-white/80' : 'text-ink-2'}`}>{s.hint}</span>
            </button>
          </li>))}
      </ol>
      {focus && (
        <form className="flex flex-wrap items-center gap-2 rounded-xl border border-violet-200 bg-violet-50/60 px-3 py-2" onSubmit={(e) => { e.preventDefault(); send(); }}>
          <Sparkles className="size-4 text-violet-700" /><span className="text-xs font-semibold text-violet-900">Next: {focus.label}</span>
          <input className="min-w-64 flex-1 rounded-md border border-violet-200 bg-white px-2 py-1.5 text-sm text-ink" value={next} onChange={(e) => setNext(e.target.value)} placeholder={focus.placeholder ?? ""} aria-label="Ask Coworker" />
          <button type="submit" className="inline-flex items-center gap-1.5 rounded-full bg-brand px-3 py-1.5 text-xs font-semibold text-white"><Send className="size-3.5" />Ask Coworker</button>
          <span className="w-full text-[11px] text-violet-900/80">{oneClick && focus.key === 'site' ? 'Coworker adds the site through ESM, with its address checked; Undo is on the result.' : oneClick ? 'Coworker does it through ESM, checked and recorded; Undo is on the result.' : 'Coworker prepares it through ESM; it waits below for you to review and apply.'}</span>
        </form>)}
      {j.fit && (j.type === 'desk' || j.type === 'multisite') && <p className="text-[11px] text-ink-2">{j.fit}</p>}
      {skipped.length > 0 && <p className="text-[11px] text-ink-2">Skipped for this deal: {skipped.map((s) => `${s.label} (${s.why})`).join(' · ')}. They come back on their own if the deal changes.</p>}
    </section>
  );
}
