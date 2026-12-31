import { useEffect, useState } from 'react';
import { Loader2 } from 'lucide-react';
import { api, type Context, type QuoteLineProduct, type ScopeParams } from '@/steps/api/esmCart';
import LocationsTab from '@/steps/LocationsTab';
import SummaryTab from '@/steps/SummaryTab';
import OrdersTab, { FinalOrdersPanel } from '@/steps/OrdersTab';
import { registerDiscounts } from '@/steps/Waterfall';
import Enrichment from './Enrichment';
import GroupSummary from './GroupSummary';
import type { Step } from './DealBand';

/** The three steps of the journey, on ESM's own screens: Sites (add, check, group, filter at scale), Offers Summary (lines, price build, discounts), Orders. */
export default function StepScreens({ quoteId, money, step, refreshKey, onAddProducts, onEditLine, onSelection, onDocument, onDiscounts, onStep, onChanged, preset }: {
  quoteId: string; money: (n?: number) => string; step: Exclude<Step, 'quote'>; refreshKey: number; onAddProducts: (s: ScopeParams) => void; onEditLine: (lineId: string, offer: string) => void;
  onSelection: (ids: string[], label: string) => void; onDocument: (f: File) => void; onDiscounts: () => void; onStep: (s: Step) => void; onChanged: () => void; preset?: { key: number; f: Record<string, unknown> } | null;
}) {
  const [ctx, setCtx] = useState<Context | null>(null);
  const [error, setError] = useState('');
  const [finalOpen, setFinalOpen] = useState(false);
  const [ordersKey, setOrdersKey] = useState(0);
  /* a group picked in the group summary filters the sites list below */
  const [groupPreset, setGroupPreset] = useState<{ key: number; f: Record<string, unknown> } | null>(null);
  useEffect(() => { setGroupPreset(null); }, [preset?.key]);
  useEffect(() => { api.context(quoteId).then((c) => { registerDiscounts((c.quoteAdjustments ?? []).filter((a) => a.kind === 'discount')); setCtx(c); }).catch((e) => setError(String(e.message ?? e))); }, [quoteId, refreshKey]);
  const fix = (f: 'summary' | 'discounts' | 'orders' | 'locations') => { if (f === 'discounts') onDiscounts(); else onStep(f === 'locations' ? 'sites' : f === 'summary' ? 'summary' : 'orders'); };
  if (error) return <p className="rounded-lg border border-red-200 bg-red-50 p-3 text-red-800">{error}</p>;
  if (!ctx) return <p className="flex items-center gap-2 text-ink-2"><Loader2 className="size-4 animate-spin" />Loading the quote's sites and lines…</p>;
  return (
    <div className="grid gap-4 text-sm">
      {step === 'sites' && <GroupSummary quoteId={quoteId} money={money} refreshKey={refreshKey} onGroup={(ids, name) => setGroupPreset({ key: Date.now(), f: ids ? { ids, idGroups: [], idsLabel: `Site group: ${name}` } : {} })} />}
      {step === 'sites' && <LocationsTab ctx={ctx} onAddProducts={onAddProducts} onChanged={onChanged} onPdf={onDocument} preset={(groupPreset ?? preset) ?? null}
        onSelection={(s) => { const n = s.memberIds.length, g = s.groupIds.length; onSelection(s.memberIds, n + g ? `${n ? `${n} site${n === 1 ? '' : 's'}` : ''}${n && g ? ' + ' : ''}${g ? `${g} group${g === 1 ? '' : 's'}` : ''}` : ''); }} />}
      {step === 'summary' && <SummaryTab key={refreshKey} ctx={ctx} onEdit={(p: QuoteLineProduct) => { const v = p.variants[0] as any; if (v?.lineId) onEditLine(v.lineId, p.name); }} />}
      {step === 'orders' && (<>
        <OrdersTab quoteId={quoteId} refreshKey={ordersKey} onOpenFinal={() => setFinalOpen(true)} onFix={fix} />
        <Enrichment quoteId={quoteId} />
        <FinalOrdersPanel open={finalOpen} onClose={() => setFinalOpen(false)} quoteId={quoteId} quoteName={ctx.quote.name} onFix={fix}
          onCreated={() => { setOrdersKey((k) => k + 1); onChanged(); }} />
      </>)}
    </div>
  );
}
