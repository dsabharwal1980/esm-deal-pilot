import { useEffect, useRef, useState } from 'react';
import { CheckCircle2, ChevronDown, ChevronRight, CircleAlert, FilePlus2, Loader2, MoreHorizontal, Plus, Scale, Sparkles, Copy } from 'lucide-react';
import type { CheckItem, Readiness } from '@/api/nx';

export type QuoteTab = 'quote' | 'desk' | 'groups' | 'sites' | 'subscribers' | 'offers' | 'pricing' | 'proposals' | 'orders' | 'activity';
export const TABS: { key: QuoteTab; label: string }[] = [
  { key: 'quote', label: 'Quote' }, { key: 'desk', label: 'Desk sale' }, { key: 'groups', label: 'Site groups' }, { key: 'sites', label: 'Sites' }, { key: 'subscribers', label: 'Subscribers' }, { key: 'offers', label: 'Offers and pricing' },
  { key: 'proposals', label: 'Proposals' }, { key: 'orders', label: 'Orders' }, { key: 'activity', label: 'Activity' } ];

/**
 * The top of a quote, in one calm block: where you are, the quote's status (the Validation Agent's Path to order, the one place it is
 * shown), the few actions that matter, the key figures, and the tabs. Everything else lives inside a tab.
 */
/** Sites when the quote has locations, Subscribers when it has mobile lines, both when it has both, and one combined start when it has neither. */
export function tabsFor(members?: { sites: number; subscribers: number; features?: { deskSale: boolean; siteGroups: boolean } } | null) {
  // the desk sale (broadband + Digital Voice on one site) is offered for single-site quotes without mobile lines
  // site groups (use case 2) when the quote has two or more sites
  // both can be switched off in ESM Deal Pilot settings (Desk_Sale__c, Site_Groups__c)
  const desk = (t: { key: QuoteTab }) => (t.key !== 'desk' || (!!members && members.features?.deskSale !== false && members.sites <= 1 && members.subscribers === 0)) && (t.key !== 'groups' || (!!members && members.features?.siteGroups !== false && members.sites >= 2));
  if (!members) return TABS.filter((t) => t.key !== 'subscribers' && t.key !== 'desk' && t.key !== 'groups');
  const { sites, subscribers } = members;
  if (!sites && !subscribers) return TABS.filter((t) => t.key !== 'subscribers').filter(desk).map((t) => (t.key === 'sites' ? { ...t, label: 'Sites and subscribers' } : t));
  // one site and no mobile lines: the site is part of the quote itself, so there is no Sites tab to visit
  return TABS.filter(desk).filter((t) => (t.key === 'sites' ? sites > 1 || (sites === 1 && subscribers > 0) : t.key === 'subscribers' ? subscribers > 0 : true));
}

export default function QuoteHeader({ name, account, stage, money, totals, lines, readiness, tab, counts, waiting, onTab, onFix, onHome, onAddProducts, onFromDocument, onCompare, onNewVersion, onDesign, onReviewChanges, members }: {
  name?: string; account?: string; stage?: string; money: (n?: number) => string; totals?: { monthly?: number; oneTime?: number; sites?: number; discounts?: number }; lines?: number;
  readiness: Readiness | null; tab: QuoteTab; counts: Partial<Record<QuoteTab, number | string>>; waiting: number;
  onTab: (t: QuoteTab) => void; onFix: (f: CheckItem['fix']) => void; onHome: () => void; onAddProducts: () => void; onFromDocument: () => void; onCompare?: () => void; onNewVersion: () => void; onDesign: () => void; onReviewChanges: () => void;
  /** what the quote contains: the tabs and key figures follow (Sites, Subscribers, both, or one start when it has neither) */
  members?: { sites: number; subscribers: number; features?: { deskSale: boolean; siteGroups: boolean } } | null;
}) {
  const [statusOpen, setStatusOpen] = useState(false);
  const [more, setMore] = useState(false);
  const moreRef = useRef<HTMLDivElement>(null);
  useEffect(() => { if (!more) return; const c = (e: MouseEvent) => { if (!moreRef.current?.contains(e.target as Node)) setMore(false); }; document.addEventListener('mousedown', c); return () => document.removeEventListener('mousedown', c); }, [more]);
  const ordered = stage === 'ordered';
  const figure = (label: string, value: string) => (
    <div className="grid gap-0.5 px-4 first:pl-0"><span className="text-[11px] text-ink-2">{label}</span><span className="text-base font-semibold tabular-nums text-ink">{value}</span></div>);
  return (
    <div className="grid gap-4">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div className="grid min-w-0 gap-1">
          <p className="flex items-center gap-1 text-xs text-ink-2">
            <button onClick={onHome} className="hover:text-ink hover:underline">Today</button><ChevronRight className="size-3" />
            <span className="truncate">{account ?? 'Quote'}</span></p>
          <div className="flex flex-wrap items-center gap-2">
            <h1 className="truncate text-lg font-semibold text-ink">{name ?? 'Loading the quote…'}</h1>
            <div className="relative">
              <button onClick={() => setStatusOpen(!statusOpen)} title="Path to order: checked by the Validation Agent on every change"
                className={`inline-flex items-center gap-1.5 rounded-md border px-2 py-0.5 text-xs font-medium ${ordered ? 'border-gray-300 bg-white text-ink' : !readiness ? 'border-gray-200 bg-white text-ink-2' : readiness.ready ? 'border-green-200 bg-green-50 text-green-800' : 'border-amber-200 bg-amber-50 text-amber-900'}`}>
                {!readiness ? <Loader2 className="size-3.5 animate-spin" /> : readiness.ready || ordered ? <CheckCircle2 className="size-3.5" /> : <CircleAlert className="size-3.5" />}
                {ordered ? 'Ordered' : readiness?.headline ?? 'Checking…'}<ChevronDown className="size-3" /></button>
              {statusOpen && readiness && (
                <div className="absolute left-0 top-8 z-30 grid w-[420px] max-w-[90vw] gap-2 rounded-xl border border-gray-200 bg-white p-3 text-sm shadow-xl">
                  <p className="text-xs text-ink-2">Checked from ESM's own rules after every change. ESM will create <b>1 master order</b>{readiness.willCreate.suborders ? <> and <b>{readiness.willCreate.suborders} suborders</b></> : null}{readiness.willCreate.forLocations ? ` for ${readiness.willCreate.forLocations} locations` : ''}.</p>
                  {[...readiness.blocking.map((b) => ({ ...b, block: true })), ...readiness.open.map((b) => ({ ...b, block: false }))].map((it, i) => (
                    <div key={i} className="flex items-start gap-2"><span className={`mt-1.5 size-2 shrink-0 rounded-full ${it.block ? 'bg-red-500' : 'bg-amber-500'}`} />
                      <span className="min-w-0 flex-1"><b>{it.label}</b>{it.detail ? ` · ${it.detail}` : ''}{it.block ? <span className="ml-1 text-xs text-red-700">blocks ordering</span> : null}</span>
                      {it.fix && <button onClick={() => { setStatusOpen(false); onFix(it.fix); }} className="shrink-0 text-xs font-medium text-brand hover:underline">Fix</button>}</div>))}
                  {readiness.done.length > 0 && <p className="text-xs text-green-700">Done: {readiness.done.map((d) => d.label).join(' · ')}</p>}
                </div>)}
            </div>
          </div>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          {!ordered && <button onClick={onFromDocument} className="inline-flex items-center gap-1.5 rounded-lg border border-gray-300 bg-white px-3 py-1.5 text-sm hover:bg-page"><FilePlus2 className="size-4" />From a document</button>}
          {!ordered && <button onClick={onAddProducts} className="inline-flex items-center gap-1.5 rounded-lg border border-gray-300 bg-white px-3 py-1.5 text-sm hover:bg-page"><Plus className="size-4" />Add products</button>}
          <div ref={moreRef} className="relative">
            <button onClick={() => setMore(!more)} aria-label="More actions" className="inline-flex items-center rounded-lg border border-gray-300 bg-white px-2 py-1.5 hover:bg-page"><MoreHorizontal className="size-4" /></button>
            {more && (
              <div className="absolute right-0 top-10 z-30 grid w-60 gap-0.5 rounded-lg border border-gray-200 bg-white p-1.5 text-sm shadow-xl">
                {onCompare && !ordered && <button onClick={() => { setMore(false); onCompare(); }} className="flex items-center gap-2 rounded px-2 py-1.5 text-left hover:bg-page"><Scale className="size-4 text-ink-2" />Compare offers</button>}
                <button onClick={() => { setMore(false); onNewVersion(); }} className="flex items-center gap-2 rounded px-2 py-1.5 text-left hover:bg-page"><Copy className="size-4 text-ink-2" />Make a new version</button>
                <button onClick={() => { setMore(false); onDesign(); }} className="flex items-center gap-2 rounded px-2 py-1.5 text-left hover:bg-page"><Sparkles className="size-4 text-ink-2" />Design an artifact</button>
              </div>)}
          </div>
          {waiting > 0 && <button onClick={onReviewChanges} className="inline-flex items-center gap-1.5 rounded-lg bg-navy px-3 py-1.5 text-sm font-semibold text-white hover:opacity-90">Review {waiting} change{waiting === 1 ? '' : 's'}</button>}
        </div>
      </div>
      <div className="flex flex-wrap divide-x divide-gray-200 rounded-xl border border-gray-200 bg-white px-4 py-2.5">
        {figure('Monthly', money(totals?.monthly))}{figure('One-time', money(totals?.oneTime))}
        {!members ? figure('Sites', (totals?.sites ?? 0).toLocaleString()) : (<>{members.sites > 0 && figure('Sites', members.sites.toLocaleString())}{members.subscribers > 0 && figure('Subscribers', members.subscribers.toLocaleString())}{members.sites === 0 && members.subscribers === 0 && figure('Sites and subscribers', '0')}</>)}{figure('Offer lines', (lines ?? 0).toLocaleString())}{figure('Discounts', String(totals?.discounts ?? 0))}
      </div>
      <QuoteNav tab={tab} counts={counts} onTab={onTab} list={tabsFor(members).filter((t) => t.key !== 'quote')} />
    </div>
  );
}

/** One deal page; the other screens are one click away in More (decluttered: no row of tabs). */
function QuoteNav({ tab, counts, onTab, list }: { tab: QuoteTab; counts: Partial<Record<QuoteTab, number | string>>; onTab: (t: QuoteTab) => void; list: { key: QuoteTab; label: string }[] }) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => { if (!open) return; const c = (e: MouseEvent) => { if (!ref.current?.contains(e.target as Node)) setOpen(false); }; document.addEventListener('mousedown', c); return () => document.removeEventListener('mousedown', c); }, [open]);
  const current = list.find((t) => t.key === tab);
  return (
    <nav className="flex items-center gap-2 border-b border-gray-200 pb-2" aria-label="Quote screens">
      <button onClick={() => onTab('quote')} className={`rounded-full px-3 py-1 text-sm ${tab === 'quote' ? 'bg-navy font-semibold text-white' : 'text-ink-2 hover:text-ink'}`}>{tab === 'quote' ? 'Deal' : '← Back to the deal'}</button>
      {current && <span className="rounded-full bg-page px-3 py-1 text-sm font-semibold text-ink">{current.label}</span>}
      <div ref={ref} className="relative ml-auto">
        <button onClick={() => setOpen(!open)} aria-expanded={open} className="inline-flex items-center gap-1 rounded-full border border-gray-300 bg-white px-3 py-1 text-sm text-ink hover:border-brand">More ▾</button>
        {open && (
          <div className="absolute right-0 z-30 mt-1 grid w-56 gap-0.5 rounded-xl border border-gray-200 bg-white p-1 shadow-lg" role="menu">
            {list.map((t) => (
              <button key={t.key} role="menuitem" onClick={() => { setOpen(false); onTab(t.key); }} className={`flex items-center justify-between rounded-lg px-3 py-1.5 text-left text-sm hover:bg-page ${tab === t.key ? 'font-semibold text-ink' : 'text-ink-2'}`}>
                {t.label}{counts[t.key] != null && counts[t.key] !== 0 && <span className="rounded-full bg-page px-1.5 text-[11px] text-ink-2">{counts[t.key]}</span>}</button>))}
          </div>)}
      </div>
    </nav>
  );
}
