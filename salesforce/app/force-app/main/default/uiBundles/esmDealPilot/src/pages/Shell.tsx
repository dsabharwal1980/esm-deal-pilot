import { BUILD_ID } from '@/buildId';
import { useEffect, useRef, useState, type ReactNode } from 'react';
import { CalendarCheck, ChevronDown, ChevronRight, ExternalLink, FilePlus2, FileText, Gavel, Library, LogOut, Moon, PanelRightClose, Rocket, Search, Settings, ShieldCheck, Sparkles, Sun, X } from 'lucide-react';
import type { Me } from '@/api/harness';
import { harness } from '@/api/harness';
import { nx } from '@/api/nx';

/**
 * The frame of ESM Deal Pilot, kept quiet on purpose (inspired by BT Catalog Studio): a slim labelled rail on the left, one white top bar
 * with search and a single "Ask Coworker" pill, and the page. The Coworker opens as a drawer on the right only when asked for; the
 * page's own library (quotes, sites, saved views, artifacts) opens as a panel from the rail instead of taking a permanent column.
 */

// the signed-in person, read once per page load
let mePromise: Promise<Me> | null = null;
function useMe() {
  const [me, setMe] = useState<Me | null>(null);
  useEffect(() => { (mePromise ??= harness.me()).then(setMe).catch(() => undefined); }, []);
  return me;
}

/** Light or dark, remembered on this device; follows the device setting until the person chooses. */
type Look = 'light' | 'dark';
function initialLook(): Look {
  const saved = localStorage.getItem('esmWorkspaceLook');
  return saved === 'dark' || saved === 'light' ? saved : window.matchMedia?.('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
}
function useLook(): [Look, (l: Look) => void] {
  const [look, setLook] = useState<Look>(initialLook);
  useEffect(() => { document.documentElement.classList.toggle('dark', look === 'dark'); }, [look]);
  return [look, (l) => { localStorage.setItem('esmWorkspaceLook', l); setLook(l); }];
}

/** The app runs on the org's app domain; settings and sign out live on the org's own domain. */
function orgUrl(path: string) {
  const h = window.location.hostname.replace(/--c\.(.*)my\.salesforce\.app$/, '.$1my.salesforce.com');
  return `https://${h}${path}`;
}
const orgName = () => window.location.hostname.split(/--|\./)[0] || 'org';
const nav = (to: string) => window.dispatchEvent(new CustomEvent('dp-nav', { detail: to }));

export type RailKey = 'today' | 'quotes' | 'startdeal' | 'newdoc' | 'approvals' | 'library';

/** The rail: where you are, and every place one click away. */
export function AppRail({ active, library }: { active: RailKey; library?: boolean }) {
  const [approvals, setApprovals] = useState(0);
  useEffect(() => {   // what waits for a decision: refreshed on navigation, every 20 seconds and when the window regains focus, so a decision clears the badge
    const load = () => Promise.all([nx.approvals(), nx.quoteApprovals()]).then(([a, q]) => setApprovals(a.length + q.length)).catch(() => undefined);
    load(); const t = window.setInterval(load, 20000); window.addEventListener('focus', load);
    return () => { window.clearInterval(t); window.removeEventListener('focus', load); };
  }, [active]);
  const [quotesOpen, setQuotesOpen] = useState(false);
  const [libOpen, setLibOpen] = useState(false);
  useEffect(() => { const h = (e: Event) => setLibOpen(!!(e as CustomEvent<boolean>).detail); window.addEventListener('dp-library-state', h); return () => window.removeEventListener('dp-library-state', h); }, []);
  const items: { key: RailKey; label: string; icon: typeof CalendarCheck; badge?: number; on: () => void; hidden?: boolean }[] = [
    { key: 'today', label: 'Today', icon: CalendarCheck, on: () => nav('today') },
    { key: 'quotes', label: 'Quotes', icon: FileText, on: () => setQuotesOpen((o) => !o) },
    { key: 'startdeal', label: 'New deal', icon: Rocket, on: () => nav('startdeal') },
    { key: 'newdoc', label: 'Documents', icon: FilePlus2, on: () => nav('newdoc') },
    { key: 'approvals', label: 'Approvals', icon: Gavel, badge: approvals, on: () => nav('approvals') },
    { key: 'library', label: 'Library', icon: Library, on: () => window.dispatchEvent(new Event('dp-library-toggle')), hidden: !library },
  ];
  return (
    <>
      <aside className="flex w-[76px] shrink-0 flex-col items-center gap-1 bg-navy py-3 text-white">
        <button onClick={() => nav('today')} title="ESM Deal Pilot" className="mb-3 inline-flex size-10 items-center justify-center rounded-lg bg-white text-sm font-bold text-navy">DP</button>
        {items.filter((i) => !i.hidden).map((i) => {
          const on = (i.key === 'quotes' && quotesOpen) || (i.key === 'library' ? libOpen : !quotesOpen && !libOpen && i.key === active);
          return (
            <button key={i.key} onClick={i.on} aria-label={i.label}
              className={`relative grid w-[64px] justify-items-center gap-1 rounded-lg py-2 text-[11px] font-medium transition ${on ? 'bg-white text-navy' : 'text-white/80 hover:bg-white/10 hover:text-white'}`}>
              <i.icon className="size-5" />{i.label}
              {!!i.badge && <span className="absolute right-2 top-1 min-w-4 rounded-full bg-amber-400 px-1 text-[10px] font-bold leading-4 text-navy">{i.badge}</span>}
            </button>);
        })}
        <div className="mt-auto"><RailUser /></div>
      </aside>
      {quotesOpen && <QuotesPanel onClose={() => setQuotesOpen(false)} />}
    </>
  );
}

/** Quotes, from the rail: search, then the list grouped by customer (counts as in a catalogue tree). */
function QuotesPanel({ onClose }: { onClose: () => void }) {
  const [search, setSearch] = useState('');
  const [quotes, setQuotes] = useState<{ id: string; name: string; account?: string }[] | null>(null);
  useEffect(() => { const t = setTimeout(() => harness.quotes(search).then(setQuotes).catch(() => setQuotes([])), 200); return () => clearTimeout(t); }, [search]);
  useEffect(() => { const k = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); }; window.addEventListener('keydown', k); return () => window.removeEventListener('keydown', k); }, []);
  const groups = new Map<string, { id: string; name: string }[]>();
  (quotes ?? []).forEach((q) => { const a = q.account || 'No customer'; groups.set(a, [...(groups.get(a) ?? []), q]); });
  return (
    <Flyout title="Quotes" onClose={onClose}>
      <label className="relative block"><Search className="absolute left-2.5 top-2.5 size-4 text-gray-400" />
        <input autoFocus value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Search names and numbers" className="w-full rounded-lg border border-gray-200 bg-page py-2 pl-8 pr-2 text-sm outline-none focus:border-ink" /></label>
      {quotes === null && <p className="px-1 text-xs text-ink-2">Loading…</p>}
      {quotes?.length === 0 && <p className="px-1 text-xs text-ink-2">No quote found.</p>}
      <div className="grid gap-3">
        {[...groups.entries()].map(([acc, qs]) => (
          <div key={acc} className="grid gap-0.5">
            <p className="flex justify-between px-2 text-[11px] font-semibold uppercase tracking-wide text-ink-2"><span className="truncate">{acc}</span><span>{qs.length}</span></p>
            {qs.map((q) => <button key={q.id} onClick={() => { onClose(); nav('quote:' + q.id); }} className="truncate rounded-md px-2 py-1.5 text-left text-sm hover:bg-page">{q.name}</button>)}
          </div>))}
      </div>
    </Flyout>
  );
}

/** A panel that slides out next to the rail. */
export function Flyout({ title, onClose, children }: { title: string; onClose: () => void; children: ReactNode }) {
  return (
    <div className="fixed inset-0 z-40" onMouseDown={onClose}>
      <div onMouseDown={(e) => e.stopPropagation()} className="absolute bottom-0 left-[76px] top-0 flex w-80 flex-col border-r border-gray-200 bg-white shadow-2xl">
        <div className="flex items-center justify-between border-b border-gray-100 px-4 py-3"><b className="text-sm text-ink">{title}</b>
          <button onClick={onClose} aria-label="Close" className="rounded p-1 text-ink-2 hover:bg-page"><X className="size-4" /></button></div>
        <div className="grid min-h-0 flex-1 content-start gap-3 overflow-y-auto p-3 [&_*]:min-w-0">{children}</div>
      </div>
    </div>
  );
}

/** The top bar: where you are, search, the org, and one way to ask. */
export function TopBar({ title, subtitle }: { title?: string; subtitle?: string }) {
  const [search, setSearch] = useState('');
  const [found, setFound] = useState<{ id: string; name: string; account?: string }[] | null>(null);
  const [focus, setFocus] = useState(false);
  const box = useRef<HTMLInputElement>(null);
  /* an order or sub-order reference (BT-AGT…, AGT…) finds its quote; anything else searches quote names */
  const isRef = (t: string) => /^(BT-?)?AGT\d/i.test(t.trim());
  useEffect(() => {
    if (!search.trim()) { setFound(null); return; }
    const t = setTimeout(() => (isRef(search)
      ? nx.references(search).then((rows) => setFound(rows.map((r) => ({ id: r.id, name: `${r.kind} ${r.ref}${r.site ? ' · ' + r.site : ''}`, account: `${r.name}${r.master && r.master !== r.ref ? ' · part of ' + r.master : ''}` }))))
      : harness.quotes(search).then(setFound)).catch(() => setFound([])), 200);
    return () => clearTimeout(t);
  }, [search]);
  useEffect(() => {
    const k = (e: KeyboardEvent) => {
      const typing = /INPUT|TEXTAREA|SELECT/.test((e.target as HTMLElement)?.tagName ?? '');
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); window.dispatchEvent(new Event('esm-assistant-toggle')); }
      else if (e.key === '/' && !typing) { e.preventDefault(); box.current?.focus(); }
    };
    window.addEventListener('keydown', k); return () => window.removeEventListener('keydown', k);
  }, []);
  const [open, setOpen] = useState(false);
  useEffect(() => { const h = (e: Event) => setOpen(!!(e as CustomEvent<boolean>).detail); window.addEventListener('esm-assistant-state', h); return () => window.removeEventListener('esm-assistant-state', h); }, []);
  return (
    <>
    <NewVersion />
    <header className="flex items-center gap-4 border-b border-gray-200 bg-white px-5 py-2.5">
      <div className="grid min-w-0 leading-tight">
        <span className="truncate text-sm font-semibold text-ink">{title ?? 'ESM Deal Pilot'}</span>
        {subtitle && <span className="truncate text-[11px] text-ink-2">{subtitle}</span>}
      </div>
      <div className="relative ml-2 hidden max-w-xl flex-1 md:block">
        <Search className="absolute left-3 top-2.5 size-4 text-gray-400" />
        <input ref={box} value={search} onChange={(e) => setSearch(e.target.value)} onFocus={() => setFocus(true)} onBlur={() => setTimeout(() => setFocus(false), 150)}
          onKeyDown={(e) => { if (e.key === 'Enter' && found?.[0]) { nav('quote:' + found[0].id); setSearch(''); box.current?.blur(); } if (e.key === 'Escape') { setSearch(''); box.current?.blur(); } }}
          placeholder="Search quotes, customers, numbers and order references" className="w-full rounded-lg border border-gray-200 bg-page py-2 pl-9 pr-9 text-sm outline-none focus:border-ink focus:bg-white" />
        <kbd className="absolute right-2.5 top-2 rounded border border-gray-200 bg-white px-1.5 text-[11px] text-ink-2">/</kbd>
        {focus && found && (
          <ul className="absolute left-0 right-0 top-11 z-50 grid max-h-80 gap-0.5 overflow-y-auto rounded-lg border border-gray-200 bg-white p-1.5 shadow-xl">
            {found.length === 0 && <li className="px-2 py-1.5 text-xs text-ink-2">{isRef(search) ? 'No order or sub-order with that reference.' : 'No quote found.'}</li>}
            {found.slice(0, 10).map((q) => (
              <li key={q.id}><button onMouseDown={() => { nav('quote:' + q.id); setSearch(''); }} className="w-full rounded px-2 py-1.5 text-left hover:bg-page">
                <span className="block truncate text-sm font-medium">{q.name}</span>{q.account && <span className="block truncate text-[11px] text-ink-2">{q.account}</span>}</button></li>))}
          </ul>)}
      </div>
      <div className="ml-auto flex items-center gap-2">
        <span className="hidden rounded-md border border-gray-200 px-2 py-1 text-[11px] text-ink-2 lg:inline">{orgName()} · live</span>
        <button onClick={() => window.dispatchEvent(new Event(open ? 'esm-assistant-toggle' : 'esm-ask-general'))}
          className={`inline-flex items-center gap-2 rounded-full px-4 py-2 text-sm font-semibold ${open ? 'border border-gray-300 bg-white text-ink' : 'bg-navy text-white hover:opacity-90'}`}>
          {open ? <PanelRightClose className="size-4" /> : <Sparkles className="size-4" />}{open ? 'Hide Coworker' : 'Ask Coworker'}
          {!open && <kbd className="rounded bg-white/15 px-1.5 text-[10px] font-normal">⌘K</kbd>}
        </button>
      </div>
    </header>
    </>
  );
}

/** The person at the bottom of the rail: appearance, what the assistant may do, Salesforce settings, sign out. */
/** a newer build of the app has been deployed since this tab opened: offer a reload, so nobody works on an old version */
function NewVersion() {
  const [newer, setNewer] = useState(false);
  useEffect(() => {
    if (BUILD_ID === 'dev') return;
    const check = () => nx.version().then((v) => { if (v.build && v.build !== BUILD_ID) setNewer(true); }).catch(() => undefined);
    check(); const t = window.setInterval(check, 120000); window.addEventListener('focus', check);
    return () => { window.clearInterval(t); window.removeEventListener('focus', check); };
  }, []);
  if (!newer) return null;
  return (<div className="flex items-center justify-center gap-3 bg-amber-100 px-4 py-1.5 text-sm text-amber-950" role="status">
    <span>A newer version of ESM Deal Pilot is available.</span>
    <button onClick={() => window.location.reload()} className="rounded-full bg-amber-900 px-3 py-0.5 text-xs font-semibold text-white">Reload</button>
  </div>);
}
function RailUser() {
  const me = useMe();
  const [open, setOpen] = useState(false);
  const [modeOpen, setModeOpen] = useState(false);
  const [look, setLook] = useLook();
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    const close = (e: MouseEvent) => { if (!ref.current?.contains(e.target as Node)) setOpen(false); };
    document.addEventListener('mousedown', close);
    return () => document.removeEventListener('mousedown', close);
  }, [open]);
  return (
    <div ref={ref} className="relative">
      <button onClick={() => setOpen(!open)} title={me ? `${me.name} · settings` : 'Settings'} className="inline-flex size-10 items-center justify-center rounded-full bg-white/15 text-xs font-semibold text-white ring-1 ring-white/30 hover:bg-white/25">
        {me?.initials ?? <Settings className="size-4" />}</button>
      {open && me && (
        <div className="absolute bottom-0 left-14 z-50 grid w-72 grid-cols-[minmax(0,1fr)] gap-1 rounded-lg border border-gray-200 bg-white p-1.5 text-sm text-ink shadow-xl [&_*]:min-w-0">
          <div className="px-2 pb-1.5 pt-2"><p className="truncate font-semibold">{me.name}</p><p className="truncate text-xs text-ink-2">{me.title} · {me.email}</p></div>
          <div className="grid grid-cols-2 gap-1 rounded-lg bg-page p-1">
            {(['light', 'dark'] as const).map((l) => (
              <button key={l} onClick={() => setLook(l)} className={`inline-flex items-center justify-center gap-1.5 rounded-md py-1.5 ${look === l ? 'bg-white font-semibold shadow-sm' : 'text-ink-2'}`}>
                {l === 'light' ? <Sun className="size-4" /> : <Moon className="size-4" />}{l === 'light' ? 'Light' : 'Dark'}</button>))}
          </div>
          <button onClick={() => setModeOpen(!modeOpen)} className="flex items-center gap-2 rounded px-2 py-1.5 text-left text-xs hover:bg-page">
            <ShieldCheck className="size-4 shrink-0 text-green-600" /><span className="flex-1">Assistant: {me.mode}</span>{modeOpen ? <ChevronDown className="size-3.5" /> : <ChevronRight className="size-3.5" />}</button>
          {modeOpen && (
            <div className="grid gap-1 px-2 pb-1 text-xs" title="Your admin sets this">
              <p className={me.mode === 'Suggest' ? 'font-semibold text-brand' : 'text-gray-400'}>{me.mode === 'Suggest' ? '● ' : '○ '}Suggest: you apply every change</p>
              <p className={me.mode !== 'Suggest' ? 'font-semibold text-brand' : 'text-gray-400'}>{me.mode !== 'Suggest' ? '● ' : '○ '}Act within limits: small changes applied for you</p>
            </div>)}
          <a href={orgUrl('/lightning/settings/personal/PersonalInformation/home')} target="_blank" rel="noreferrer" className="flex items-center gap-2 rounded px-2 py-1.5 hover:bg-page">
            <Settings className="size-4 shrink-0 text-ink-2" /><span className="flex-1">My settings</span><ExternalLink className="size-3.5 text-gray-400" /></a>
          <a href={orgUrl('/secur/logout.jsp')} target="_top" className="flex items-center gap-2 rounded px-2 py-1.5 text-red-700 hover:bg-red-50"><LogOut className="size-4 shrink-0" />Sign out</a>
        </div>)}
    </div>
  );
}

/**
 * The page, with the Coworker drawer on the right (closed until asked for; the choice is kept) and the page's library as a panel from
 * the rail. `left` is the library; `right` is the Coworker.
 */
export function ThreePanels({ left, center, right, wide, openRight, ownScroll }: { left: ReactNode; center: ReactNode; right: ReactNode; wide?: boolean; openRight?: number; /** the middle scrolls itself (the design canvas); otherwise the middle scrolls */ ownScroll?: boolean }) {
  const [rightOpen, setRightOpen] = useState<boolean>(() => { try { return localStorage.getItem('dp.coworkerOpen') === '1'; } catch { return false; } });
  const setOpen = (v: boolean) => { setRightOpen(v); try { localStorage.setItem('dp.coworkerOpen', v ? '1' : '0'); } catch { /* private mode */ } };
  const rightOpenRef = useRef(rightOpen); rightOpenRef.current = rightOpen;
  useEffect(() => { const t = () => setOpen(!rightOpenRef.current); window.addEventListener('esm-assistant-toggle', t); return () => window.removeEventListener('esm-assistant-toggle', t); }, []);
  // "Ask Coworker": the drawer opens (if it was closed) and its box is ready
  useEffect(() => {
    const g = () => { const was = rightOpenRef.current; setOpen(true); setTimeout(() => window.dispatchEvent(new Event('esm-ask-general-focus')), was ? 0 : 350); };
    window.addEventListener('esm-ask-general', g); return () => window.removeEventListener('esm-ask-general', g);
  }, []);
  useEffect(() => { window.dispatchEvent(new CustomEvent('esm-assistant-state', { detail: !wide && rightOpen })); }, [rightOpen, wide]);
  useEffect(() => { window.dispatchEvent(new CustomEvent('esm-layout', { detail: { wide: !!wide, designing: !!ownScroll } })); return () => { window.dispatchEvent(new CustomEvent('esm-layout', { detail: { wide: false, designing: false } })); }; }, [wide, ownScroll]);
  // it opens again only when the person asks for it (openRight changes when they choose to ask the assistant)
  useEffect(() => { if (openRight) setOpen(true); }, [openRight]);
  // the library (quotes, sites, saved views, artifacts) opens from the rail
  const [lib, setLib] = useState(false);
  useEffect(() => { const t = () => setLib((o) => !o); window.addEventListener('dp-library-toggle', t); return () => window.removeEventListener('dp-library-toggle', t); }, []);
  useEffect(() => { window.dispatchEvent(new CustomEvent('dp-library-state', { detail: lib })); }, [lib]);
  useEffect(() => () => { window.dispatchEvent(new CustomEvent('dp-library-state', { detail: false })); }, []);
  const cols = wide || !rightOpen ? 'lg:grid-cols-[minmax(0,1fr)]' : 'lg:grid-cols-[minmax(0,1fr)_380px]';
  return (
    <div className={`grid min-h-0 flex-1 grid-cols-1 overflow-x-hidden ${cols} lg:overflow-hidden`}>
      {lib && <Flyout title="Library" onClose={() => setLib(false)}>{left}</Flyout>}
      <section data-full={!wide && !rightOpen ? 'true' : 'false'} className={`group/center min-h-0 min-w-0 bg-page px-6 py-5 ${ownScroll ? 'lg:overflow-hidden' : 'lg:overflow-y-auto'}`}>{center}</section>
      {!wide && rightOpen && (
        <aside className="relative flex min-h-0 min-w-0 flex-col overflow-hidden border-l border-gray-200 bg-white [&_*]:min-w-0">
          <button aria-label="Hide the assistant" title="Hide Coworker" onClick={() => setOpen(false)}
            className="absolute right-3 top-3 z-10 hidden items-center rounded-md p-1.5 text-ink-2 hover:bg-page lg:inline-flex"><X className="size-4" /></button>
          {right}
        </aside>
      )}
    </div>
  );
}

/** The library panel: the page's own list (the quote, or My day) and its Artifacts, as two tabs. */
export function RailPanel({ first, artifacts, firstLabel, focusArtifacts }: { first: ReactNode; artifacts: ReactNode; firstLabel: string; focusArtifacts?: boolean }) {
  const [tab, setTab] = useState<'first' | 'artifacts'>('first');
  useEffect(() => { if (focusArtifacts) setTab('artifacts'); }, [focusArtifacts]);
  return (
    <div className="grid min-w-0 gap-3">
      <div className="grid grid-cols-2 gap-1 rounded-lg bg-page p-1 text-xs">
        {([['first', firstLabel], ['artifacts', 'Artifacts']] as const).map(([k, l]) => (
          <button key={k} onClick={() => setTab(k)} className={`rounded-md py-1.5 ${tab === k ? 'bg-white font-semibold text-ink shadow-sm' : 'text-ink-2'}`}>{l}</button>))}
      </div>
      <div className="min-w-0">{tab === 'first' ? first : artifacts}</div>
    </div>
  );
}
