import { Fragment, useEffect, useMemo, useState } from 'react';
import { AlertTriangle, ChevronLeft, ChevronRight, Layers, Loader2, Send, ShieldCheck, Sparkles } from 'lucide-react';
import { nx, type SiteRow, type SitesView } from '@/api/nx';

/**
 * Multi-site at a glance (ESM Reimagined use case 2, built for 50 sites and more): one row per site group, then only the sites
 * that need attention. Changes are asked of Coworker in plain words ("move Park Row to South West", "check distance for the North group"):
 * Coworker prepares them through ESM and they wait under Changes for the seller to apply, verify or undo. Nothing here writes directly.
 */
const ask = (t: string) => window.dispatchEvent(new CustomEvent('dp-ask', { detail: t }));
/** a click builds the request: the same Coworker action as the typed words, with exact inputs; it is prepared through ESM and waits for the seller to apply */
export const prepare = (capability: string, inputs: Record<string, unknown>, label: string) => window.dispatchEvent(new CustomEvent('dp-prepare', { detail: { capability, inputs, label } }));
/** the group's usual product: the one most of its sites have (at least half), so a site without products can be given it in one click */
const groupOffer = (g: { sites: number; products: { name: string; sites: number }[] }) => {
  const top = [...g.products].sort((a, b) => b.sites - a.sites)[0];
  return top && top.sites * 2 >= g.sites ? top.name : null;
};
const RANK = ['line', 'none', 'lack', 'dist', 'ecc', 'loose', 'plan', 'confirm'];
type Act = { capability: string; inputs: Record<string, unknown>; label: string };
type Issue = { site: SiteRow; label?: string; list?: SiteRow[]; what: string; fix: string; count: number; ids: string[]; act?: Act; groupAct?: Act; rank: number };

export default function GroupSummary({ quoteId, refreshKey, onGroup, money }: { quoteId: string; refreshKey: number; money: (n?: number) => string; onGroup: (memberIds: string[] | null, name: string) => void }) {
  const [v, setV] = useState<SitesView | null>(null);
  const [err, setErr] = useState('');
  const [page, setPage] = useState(0);
  const [allIssues, setAllIssues] = useState(false);
  const [openList, setOpenList] = useState(false);
  const [text, setText] = useState('');
  const [picked, setPicked] = useState<string | null>(null);
  useEffect(() => { nx.sites(quoteId).then(setV).catch((e) => setErr(String(e.message ?? e))); }, [quoteId, refreshKey]);

  /* what needs attention, gathered: the same issue on many sites of a group is one line with one fix for the whole group */
  const issues = useMemo<Issue[]>(() => {
    if (!v) return [];
    const raw: { site: SiteRow; kind: string; what: string; fix: string; groupFix?: string; act?: Act; groupAct?: Act }[] = [];
    const dist = v.distanceOffers ?? [];
    const net = (s: SiteRow) => s.lines.some((l) => dist.some((d) => l.name === d || l.name.startsWith(d + ' ')));   // offers priced by distance, from the catalogue structure
    const P = (capability: string, inputs: Record<string, unknown>, label: string): Act => ({ capability, inputs, label });
    for (const s of v.sites) {
      const g = v.groups.find((x) => x.id === s.groupId), grp = g ? `the ${g.name} group` : null;
      if (!s.lines.length) raw.push({ site: s, kind: 'none', what: 'No products yet', fix: g ? `Give ${s.name} the ${g.name} group's products` : `Which offer should ${s.name} have?`,
        act: g && groupOffer(g) ? P('Add_Offer_Each_Site', { offer: groupOffer(g)!, sites: s.name, lines: 'per site' }, `Add ${groupOffer(g)} to ${s.name}`) : undefined });
      else if (g) {
        const lack = g.products.filter((p) => !p.all && !s.lines.some((l) => l.productId === p.productId)).map((p) => p.name);
        if (lack.length) raw.push({ site: s, kind: 'lack:' + lack.join(','), what: `Lacks ${lack.join(', ')} that others in ${g.name} have`, fix: `Add ${lack[0]} to ${s.name}`, groupFix: `Add ${lack[0]} to every site of ${grp} that does not have it`,
          act: P('Add_Offer_Each_Site', { offer: lack[0], sites: s.name, lines: 'per site' }, `Add ${lack[0]} to ${s.name}`), groupAct: P('Add_Offer_Each_Site', { offer: lack[0], sites: `${grp}`, lines: 'per site' }, `Add ${lack[0]} to every site of ${grp} that does not have it`) });
      }
      if (v.catalogue.distance && net(s) && !s.distance) raw.push({ site: s, kind: 'dist', what: 'Distance not checked', fix: `Check distance for ${s.name}`, groupFix: `Check distance for ${grp}`,
        act: P('Check_Site_Distance', { sites: s.name }, `Check distance for ${s.name}`), groupAct: grp ? P('Check_Site_Distance', { sites: grp }, `Check distance for ${grp}`) : undefined });
      if (!s.line) raw.push({ site: s, kind: 'line', what: 'Line not checked', fix: `Check the line at ${s.name}`, groupFix: grp ? `Check the lines at ${grp}` : undefined,
        act: P('Check_Site_Lines', { sites: s.name }, `Check the line at ${s.name}`), groupAct: grp ? P('Check_Site_Lines', { sites: grp }, `Check the lines at ${grp}`) : undefined });
      if (!s.groupId && v.groups.length) raw.push({ site: s, kind: 'loose', what: 'Not in a site group', fix: `Move ${s.name} to ${v.groups[0].name}` });
      // planned already, with location and access left "to confirm": planning again changes nothing; the customer's document (order enrichment) confirms them
      const toConfirm = !!s.missing?.length && s.missing.every((m) => /to confirm|activation date/i.test(m)) && s.missing.some((m) => /to confirm/i.test(m));
      if (s.lines.length && toConfirm) raw.push({ site: s, kind: 'confirm', what: 'Installation location and access to confirm with the site', fix: 'details:order', groupFix: 'details:order' });
      else if (s.lines.length && s.missing?.length) raw.push({ site: s, kind: 'plan', what: 'Installation details missing', fix: `Plan installation for ${s.name}`, groupFix: `Plan installation for ${grp}`,
        act: P('Plan_Site_Installation', { sites: s.name }, `Plan installation for ${s.name}`), groupAct: grp ? P('Plan_Site_Installation', { sites: grp }, `Plan installation for ${grp}`) : undefined });
    }
    const out: Issue[] = [], seen = new Map<string, Issue>();
    for (const r of raw) {
      const k = r.groupFix ? `${r.site.groupId}|${r.kind}` : r.site.id + r.kind;
      const had = seen.get(k);
      if (had) { had.count++; had.ids.push(r.site.id); had.fix = r.groupFix ?? had.fix; had.act = r.groupAct ?? had.act; continue; }
      const i: Issue = { site: r.site, what: r.what, fix: r.fix, count: 1, ids: [r.site.id], act: r.act, rank: RANK.findIndex((x) => r.kind.startsWith(x)) };  seen.set(k, i); out.push(i);
    }
    // new build is a price from the catalogue, not something to fix: one line for all the sites that have it
    const ecc = v.sites.filter((s) => s.construction);
    if (ecc.length) out.push({ site: ecc[0], label: `New build at ${ecc.length} site${ecc.length === 1 ? '' : 's'}`, what: `${money(ecc.reduce((t, s) => t + (s.constructionOneTime ?? 0), 0))} one-off in excess construction charges, by construction band`,
      fix: 'list', list: ecc, count: ecc.length, ids: ecc.map((s) => s.id), rank: RANK.indexOf('ecc') });
    return out.sort((a, b) => a.rank - b.rank || b.count - a.count);   // in the order the work is done: products, distance, groups, planning
  }, [v]);

  if (err) return null;
  if (!v) return <p className="flex items-center gap-2 text-xs text-ink-2"><Loader2 className="size-3.5 animate-spin" />Reading the sites' groups and prices…</p>;
  if (v.sites.length < 2) return null;   // one site: nothing to group

  const per = 8, pages = Math.max(1, Math.ceil(v.groups.length / per));
  const rows = v.groups.slice(page * per, page * per + per);
  const distOffers = v.distanceOffers ?? [];
  const priced = (s: SiteRow) => s.lines.some((l) => distOffers.some((d) => l.name === d || l.name.startsWith(d + ' ')));   // only offers priced by distance need it
  const stat = (gid: string | null) => {
    const ss = v.sites.filter((s) => (s.groupId ?? null) === gid);
    const needs = ss.filter(priced);
    const bands = ss.reduce<Record<string, number>>((m, s) => { const b = s.band ?? s.distance?.band; if (b) m[b] = (m[b] ?? 0) + 1; return m; }, {});
    return { ss, monthly: ss.reduce((t, s) => t + (s.monthly ?? 0), 0), oneTime: ss.reduce((t, s) => t + (s.oneTime ?? 0), 0),
      checked: needs.filter((s) => s.distance).length, needs: needs.length, bands, ready: ss.filter((s) => s.lines.length && !(s.missing?.length)).length };
  };
  const loose = stat(null);
  const shown = allIssues ? issues : issues.slice(0, 5);
  const approved = /approved/i.test(v.approval?.status ?? '');
  const examples = [
    v.groups[0] && `Check distance for the ${v.groups[0].name} group`,
    v.groups[1] && v.sites.find((s) => s.groupId === v.groups[0]?.id) && `Move ${v.sites.find((s) => s.groupId === v.groups[0]?.id)!.name} to ${v.groups[1].name}`,
    v.groups[0] && v.offers[0] && `Add <offer> to the ${v.groups[0].name} group`,
    v.groups[0] && `Plan installation for the ${v.groups[0].name} group`,
  ].filter(Boolean) as string[];
  const send = (t: string) => { const x = t.trim(); if (x) { ask(x); setText(''); } };

  return (
    <section className="grid gap-3 rounded-md border border-gray-200 bg-white p-4 shadow-sm" aria-label="Site groups">
      <div className="flex flex-wrap items-center gap-x-4 gap-y-1">
        <h3 className="flex items-center gap-1.5 text-sm font-semibold text-gray-900"><Layers className="size-4 text-brand" />{v.sites.length} sites in {v.groups.length} site group{v.groups.length === 1 ? '' : 's'}</h3>
        <span className="text-xs text-gray-600 tabular-nums">{money(v.monthly)} a month · {money(v.oneTime)} one-off</span>
        <span className={'inline-flex items-center gap-1 rounded-full px-2 py-0.5 text-xs ' + (approved ? 'bg-green-50 text-green-800' : 'bg-amber-50 text-amber-900')}><ShieldCheck className="size-3" />{v.approval?.status ?? 'Approval not checked'}</span>
      </div>
      <p className="flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-gray-600">
        <span className="inline-flex items-center gap-1 rounded-full bg-blue-50 px-2 py-0.5 font-semibold text-brand">Site group</span>a label on each site: sites managed together, <b>each site its own lines and price</b>
        <span className="inline-flex items-center gap-1 rounded-full bg-violet-50 px-2 py-0.5 font-semibold text-violet-800">ESM quote group</span>one shared line for all its sites, same settings and price
      </p>

      <div className="overflow-auto rounded border border-gray-200">
        <table className="w-full text-left text-sm">
          <thead className="bg-gray-50 text-xs font-semibold text-gray-700">
            <tr><th className="p-2">Site group</th><th className="p-2 text-right">Sites</th><th className="p-2">Set-up</th><th className="p-2">Lines</th><th className="p-2">Distance</th><th className="p-2 text-right">Monthly</th><th className="p-2 text-right">One-off</th><th className="p-2 text-right">Ready</th></tr>
          </thead>
          <tbody>
            {rows.map((g) => { const s = stat(g.id); const on = picked === g.id; return (<Fragment key={g.id}>
              <tr onClick={() => { const n = on ? null : g.id; setPicked(n); onGroup(n ? s.ss.map((x) => x.id) : null, g.name); }} className={'cursor-pointer border-t border-gray-200 hover:bg-page ' + (on ? 'bg-blue-50' : '')} title="Show this group's sites below">
                <td className="p-2 font-medium">{g.name}</td>
                <td className="p-2 text-right tabular-nums">{g.sites}</td>
                <td className="p-2 text-xs text-gray-700">{g.products.filter((p) => p.sites * 2 >= g.sites).map((p) => (p.all ? p.name : `${p.name} (${p.sites}/${g.sites})`)).join(' + ') || <span className="text-gray-400">no common products</span>}{g.products.some((p) => p.sites * 2 < g.sites) && <span className="ml-1 text-amber-700">· {g.products.filter((p) => p.sites * 2 < g.sites).length} on some sites</span>}</td>
                <td className="p-2 text-xs text-gray-700">{s.ss.reduce((t, x) => t + x.lines.length, 0)} · one per site</td>
                <td className="p-2 text-xs">{s.needs === 0 ? <span className="text-gray-500" title="No offer in this group is priced by distance">not needed</span> : s.checked ? <>{s.checked}/{s.needs} checked · {Object.entries(s.bands).sort().map(([b, n]) => `${n}×${b}`).join(' ')}</> : <span className="text-gray-400">not checked</span>}</td>
                <td className="p-2 text-right tabular-nums">{money(s.monthly)}</td>
                <td className="p-2 text-right tabular-nums">{money(s.oneTime)}</td>
                <td className={'p-2 text-right tabular-nums ' + (s.ready === s.ss.length ? 'text-green-700' : 'text-amber-700')}>{s.ready}/{s.ss.length}</td>
              </tr>{on && <GroupSites sites={s.ss} priced={priced} money={money} group={g.name} groups={v.groups.map((x) => x.name)} offers={v.offers.map((o) => o.name)} />}</Fragment>); })}
            {loose.ss.length > 0 && page === pages - 1 && (
              <tr className="border-t border-gray-200 text-gray-600"><td className="p-2 italic">Not in a site group</td><td className="p-2 text-right tabular-nums">{loose.ss.length}</td><td className="p-2" /><td className="p-2 text-xs">{loose.ss.reduce((t, x) => t + x.lines.length, 0)} · one per site</td><td className="p-2" />
                <td className="p-2 text-right tabular-nums">{money(loose.monthly)}</td><td className="p-2 text-right tabular-nums">{money(loose.oneTime)}</td><td className="p-2 text-right tabular-nums">{loose.ready}/{loose.ss.length}</td></tr>)}
          </tbody>
        </table>
      </div>
      {pages > 1 && <div className="flex items-center gap-2 text-xs text-gray-600"><span>Groups {page * per + 1}–{Math.min(v.groups.length, page * per + per)} of {v.groups.length}</span>
        <button disabled={page === 0} onClick={() => setPage(page - 1)} className="rounded border border-gray-300 p-0.5 disabled:opacity-40"><ChevronLeft className="size-3.5" /></button>
        <button disabled={page >= pages - 1} onClick={() => setPage(page + 1)} className="rounded border border-gray-300 p-0.5 disabled:opacity-40"><ChevronRight className="size-3.5" /></button></div>}

      {(v.sharedGroups?.length ?? 0) > 0 && (
        <div className="grid gap-1 rounded border border-violet-100 bg-violet-50/40 p-2 text-xs">
          <p className="font-semibold text-violet-900">ESM quote groups · one shared line for all their sites</p>
          {v.sharedGroups!.map((g) => <p key={g.id} className="text-gray-700"><b>{g.name}</b>: {g.sites} site{g.sites === 1 ? '' : 's'} · {g.sharedLines} shared line{g.sharedLines === 1 ? '' : 's'}{g.products.length ? ` (${g.products.join(', ')})` : ''}: same settings and price for every site</p>)}
        </div>)}
      <div className="grid gap-1.5">
        <p className="flex items-center gap-1.5 text-xs font-semibold text-gray-800"><AlertTriangle className={'size-3.5 ' + (issues.length ? 'text-amber-600' : 'text-green-600')} />{issues.length ? 'Coworker suggests: ' : ''}{issues.length ? `${issues.length} thing${issues.length === 1 ? '' : 's'} to look at, on ${new Set(issues.flatMap((i) => i.ids)).size} of ${v.sites.length} sites` : 'Every site has its products, distance and installation details'}</p>
        {shown.map((i, n) => (
          <div key={n} className="flex flex-wrap items-center gap-2 rounded border border-amber-100 bg-amber-50/60 px-2 py-1 text-xs">
            {i.label ? <span className="font-medium text-gray-900">{i.label}</span> : i.count > 1 ? <span className="font-medium text-gray-900">{i.site.groupName ?? 'No group'}: {i.count} sites</span> : <><span className="font-medium text-gray-900">{i.site.name}</span><span className="text-gray-500">{i.site.groupName ?? 'no group'}</span></>}<span className="text-gray-800">{i.what}</span>
            {i.list ? <button onClick={() => setOpenList(!openList)} className="ml-auto inline-flex items-center gap-1 text-brand hover:underline">{openList ? 'Hide the sites' : `Show the ${i.count} sites and why`}</button>
              : i.act ? <button onClick={() => prepare(i.act!.capability, i.act!.inputs, i.act!.label)} className="ml-auto inline-flex items-center gap-1 rounded-full border border-brand/40 bg-white px-2 py-0.5 font-semibold text-brand hover:bg-brand-light" title="Coworker prepares this through ESM; you apply it"><Sparkles className="size-3" />{i.act.label}</button>
              : i.fix === 'details:order' ? <button onClick={() => window.dispatchEvent(new CustomEvent('dp-details', { detail: 'order' }))} className="ml-auto inline-flex items-center gap-1 rounded-full border border-brand/40 bg-white px-2 py-0.5 font-semibold text-brand hover:bg-brand-light" title="Read the customer's site contacts or access survey into these sites"><Sparkles className="size-3" />Add from the customer's document</button>
              : <button onClick={() => ask(i.fix)} className="ml-auto inline-flex items-center gap-1 text-brand hover:underline" title={i.fix}><Sparkles className="size-3" />{i.fix.length < 60 ? i.fix : 'Ask Coworker'}</button>}
            {i.list && openList && (
              <div className="w-full overflow-auto rounded border border-amber-100 bg-white">
                <div className="grid gap-1 px-2 pt-1.5 text-[11px] text-gray-700">
                  <p><b>How it is worked out.</b> Each of these sites is further from BT's network than the access reaches, so new cable has to be built. The distance check (simulated) gives the metres of new build. The metres put the site in a <b>construction band</b>, and the catalogue gives a <b>fixed one-off price per band</b> (it is not charged per metre). A price the seller agreed (an override) replaces the band price.</p>
                  {(v.catalogue.constructionBands ?? []).length > 0 && <p className="flex flex-wrap gap-1.5">Catalogue bands: {(v.catalogue.constructionBands ?? []).map((b) => <span key={b.band} className="rounded bg-orange-50 px-1.5 py-0.5 text-orange-900">{b.band}: {money(b.price)}</span>)}</p>}
                  <p>To agree a different amount: <i>"Construction charge at &lt;site&gt; 5,000"</i> (it needs approval below the catalogue price).</p>
                </div>
                <table className="mt-1 w-full text-left text-xs"><thead className="text-gray-600"><tr><th className="px-2 py-1">Site</th><th className="px-2 py-1">Site group</th><th className="px-2 py-1">New build</th><th className="px-2 py-1">Band</th><th className="px-2 py-1">Worked out</th><th className="px-2 py-1 text-right">One-off</th></tr></thead>
                  <tbody>{[...i.list].sort((a, b) => (b.constructionOneTime ?? 0) - (a.constructionOneTime ?? 0) || a.name.localeCompare(b.name)).map((x) => (
                    <tr key={x.id} className="border-t border-gray-100"><td className="px-2 py-1 font-medium text-gray-900">{x.name}</td><td className="px-2 py-1">{x.groupName ?? '—'}</td>
                      <td className="px-2 py-1">{x.distance?.newBuildMetres != null ? `${x.distance.newBuildMetres} m` : '—'}{x.distance?.km != null ? ` (${x.distance.km} km away)` : ''}</td><td className="px-2 py-1">{x.construction}</td>
                      <td className="px-2 py-1 text-gray-700">{(() => { const cat = (v.catalogue.constructionBands ?? []).find((b) => b.band === x.construction)?.price; const ov = v.overrides?.['ecc:' + x.id];
                        return ov ? <>{x.distance?.newBuildMetres ?? '?'} m → {x.construction} → catalogue {money(cat ?? ov.list)}; <span className="rounded bg-violet-50 px-1 text-violet-800">agreed {money(ov.value)}</span>{ov.reason ? ` (${ov.reason})` : ''}</>
                          : <>{x.distance?.newBuildMetres ?? '?'} m → {x.construction} → catalogue price {money(cat ?? x.constructionOneTime)}</>; })()}</td>
                      <td className="px-2 py-1 text-right tabular-nums">{money(x.constructionOneTime)}</td></tr>))}
                    <tr className="border-t border-gray-300 font-semibold"><td className="px-2 py-1" colSpan={5}>Total, {i.list.length} sites</td><td className="px-2 py-1 text-right tabular-nums">{money(i.list.reduce((t, x) => t + (x.constructionOneTime ?? 0), 0))}</td></tr></tbody></table>
              </div>)}
          </div>))}
        {issues.length > 5 && <button onClick={() => setAllIssues(!allIssues)} className="justify-self-start text-xs text-brand hover:underline">{allIssues ? 'Show fewer' : `Show all ${issues.length}`}</button>}
      </div>

      <form onSubmit={(e) => { e.preventDefault(); send(text); }} className="grid gap-1.5 rounded-lg border border-brand/30 bg-brand-light/40 p-2">
        <div className="flex gap-2">
          <input value={text} onChange={(e) => setText(e.target.value)} className="min-w-0 flex-1 rounded border border-gray-300 bg-white px-2 py-1.5 text-sm" placeholder="Change many sites at once: say it to Coworker" aria-label="Change many sites at once" />
          <button type="submit" disabled={!text.trim()} className="inline-flex items-center gap-1 rounded-lg bg-brand px-3 py-1.5 text-sm font-semibold text-white disabled:opacity-50"><Send className="size-3.5" />Ask Coworker</button>
        </div>
        <div className="flex flex-wrap gap-1.5">{examples.map((x) => <button type="button" key={x} onClick={() => setText(x)} className="rounded-full border border-gray-300 bg-white px-2 py-0.5 text-xs text-gray-700 hover:border-brand">{x}</button>)}</div>
        <p className="text-[11px] text-gray-500">Coworker prepares the change through ESM; it appears under the Next box for you to apply, and can be undone.</p>
      </form>
    </section>
  );
}

/** One group's sites, each with its own lines and price: the same router and circuit can cost differently by distance band. */
function GroupSites({ sites, priced, money, group, groups, offers }: { sites: SiteRow[]; priced: (s: SiteRow) => boolean; money: (n?: number) => string; group: string; groups: string[]; offers: string[] }) {
  const [n, setN] = useState(8);
  const [sel, setSel] = useState<string[]>([]);
  const [action, setAction] = useState('');
  const [target, setTarget] = useState('');
  const ms = sites.map((x) => x.monthly ?? 0), lo = Math.min(...ms), hi = Math.max(...ms);
  const kit = Array.from(new Set(sites.flatMap((x) => x.lines.map((l) => l.name)))).join(' + ');
  const chosen = sites.filter((x) => sel.includes(x.id)), names = chosen.map((x) => x.name).join(', ');
  const owned = Array.from(new Set(chosen.flatMap((x) => x.lines.map((l) => l.name))));
  const toggle = (id: string) => setSel((a) => (a.includes(id) ? a.filter((x) => x !== id) : [...a, id]));
  const who = chosen.length === 1 ? chosen[0].name : `${chosen.length} sites of ${group}`;
  /* exact inputs: the sites by name, the target picked from a list; only a new group's name is typed */
  const go = () => {
    if (!chosen.length) return;
    if (action === 'move' && target) prepare('Move_Sites_To_Group', { sites: names, group: target }, `Move ${who} to ${target}`);
    else if (action === 'out') prepare('Move_Sites_To_Group', { sites: names, group: 'none' }, `Take ${who} out of ${group}`);
    else if (action === 'split' && target.trim()) prepare('Split_Site_Group', { group, sites: names, name: target.trim() }, `Split ${who} into a new group ${target.trim()}`);
    else if (action === 'add' && target) prepare('Add_Offer_Each_Site', { offer: target, sites: names, lines: 'per site' }, `Add ${target} to ${who}`);
    else if (action === 'remove' && target) prepare('Remove_Lines', { offer: target, sites: names }, `Remove ${target} from ${who}`);
    else if (action === 'distance') prepare('Check_Site_Distance', { sites: names }, `Check distance for ${who}`);
    else if (action === 'drop') prepare('Remove_Sites', { sites: names }, `Remove ${who} from the quote`);
    else if (action === 'plan') prepare('Plan_Site_Installation', { sites: names }, `Plan installation for ${who}`);
    else return;
    setSel([]); setAction(''); setTarget('');
  };
  const needs = action === 'move' || action === 'split' || action === 'add' || action === 'remove';
  return (
    <tr className="border-t border-blue-100 bg-blue-50/40"><td colSpan={8} className="p-2">
      <p className="mb-1.5 text-xs text-gray-700">{sites.length} sites · {kit || 'no products yet'}{sites.length > 1 && hi > lo ? <> · <b>{money(lo)} to {money(hi)} a month per site</b>: same set-up, a price per site (distance band on the network part)</> : null}</p>
      <div className="mb-1.5 flex flex-wrap items-center gap-1.5 rounded border border-blue-200 bg-white p-1.5 text-xs" aria-label="Act on the selected sites">
        <span className="font-semibold text-gray-800">{chosen.length ? `${chosen.length} selected` : 'Tick sites to act on them'}</span>
        <select value={action} onChange={(e) => { setAction(e.target.value); setTarget(''); }} disabled={!chosen.length} aria-label="Action" className="rounded border border-gray-300 px-1 py-0.5 disabled:opacity-50">
          <option value="">Choose an action…</option><option value="move">Move to another group</option><option value="split">Split into a new group</option><option value="out">Take out of {group}</option>
          <option value="add">Add a product</option><option value="remove">Remove a product</option><option value="distance">Check distance</option><option value="plan">Plan installation</option><option value="drop">Remove the sites from the quote</option>
        </select>
        {action === 'move' && <select value={target} onChange={(e) => setTarget(e.target.value)} aria-label="Target group" className="rounded border border-gray-300 px-1 py-0.5"><option value="">Which group…</option>{groups.filter((x) => x !== group).map((x) => <option key={x}>{x}</option>)}</select>}
        {action === 'split' && <input value={target} onChange={(e) => setTarget(e.target.value)} placeholder="New group name" aria-label="New group name" className="w-36 rounded border border-gray-300 px-1 py-0.5" />}
        {action === 'add' && <select value={target} onChange={(e) => setTarget(e.target.value)} aria-label="Product to add" className="rounded border border-gray-300 px-1 py-0.5"><option value="">Which product…</option>{offers.map((x) => <option key={x}>{x}</option>)}</select>}
        {action === 'remove' && <select value={target} onChange={(e) => setTarget(e.target.value)} aria-label="Product to remove" className="rounded border border-gray-300 px-1 py-0.5"><option value="">Which product…</option>{owned.map((x) => <option key={x}>{x}</option>)}</select>}
        <button onClick={go} disabled={!chosen.length || !action || (needs && !target.trim())} className="inline-flex items-center gap-1 rounded bg-brand px-2 py-0.5 font-semibold text-white disabled:opacity-40"><Sparkles className="size-3" />Prepare</button>
        <span className="text-[11px] text-gray-500">Coworker prepares it through ESM; it appears under the Next box for you to apply, and can be undone.</span>
      </div>
      <table className="w-full text-left text-xs" aria-label="Sites of the group with their prices">
        <thead className="text-gray-600"><tr><th className="w-6 py-1"><input type="checkbox" aria-label="Select all sites shown" checked={sel.length > 0 && sites.slice(0, n).every((x) => sel.includes(x.id))} onChange={(e) => setSel(e.target.checked ? sites.slice(0, n).map((x) => x.id) : [])} /></th><th className="py-1 pr-2">Site</th><th className="py-1 pr-2">Town</th><th className="py-1 pr-2">Line</th><th className="py-1 pr-2">Distance</th><th className="py-1 pr-2 text-right">Network part</th><th className="py-1 pr-2 text-right">Monthly</th><th className="py-1 text-right">One-off</th></tr></thead>
        <tbody>{sites.slice(0, n).map((x) => { const b = x.band ?? x.distance?.band; return (
          <tr key={x.id} className={'border-t border-blue-100 ' + (sel.includes(x.id) ? 'bg-blue-100/60' : '')}>
            <td className="py-1"><input type="checkbox" aria-label={'Select ' + x.name} checked={sel.includes(x.id)} onChange={() => toggle(x.id)} /></td>
            <td className="py-1 pr-2 font-medium text-gray-900">{x.name}</td><td className="py-1 pr-2">{x.city}</td>
            <td className="py-1 pr-2">{x.line ? <span title={x.line.label}>{x.line.fttp ? 'FTTP' : 'SoGEA'}{x.line.maxSpeed ? ` ${x.line.maxSpeed >= 1000 ? x.line.maxSpeed / 1000 + 'G' : x.line.maxSpeed + 'M'}` : ''}{x.line.workingLine ? ' · working line' : ''}</span> : <span className="text-gray-400">{x.broadband ? 'not checked' : '—'}</span>}</td>
            <td className="py-1 pr-2">{b ? <span className={'rounded px-1.5 py-0.5 font-semibold ' + (b === 'A' ? 'bg-green-50 text-green-800' : b === 'B' ? 'bg-amber-50 text-amber-900' : 'bg-orange-50 text-orange-900')}>Band {b}</span> : <span className="text-gray-400" title={priced(x) ? undefined : 'Not priced by distance'}>{priced(x) ? 'not checked' : '—'}</span>}{x.distance?.km != null && <span className="ml-1 text-gray-500">{x.distance.km} km</span>}{x.construction && <span className="ml-1 text-orange-800">new build {x.construction}</span>}</td>
            <td className="py-1 pr-2 text-right tabular-nums">{x.bandMonthly ? '+' + money(x.bandMonthly) : b ? money(0) : ''}{x.override && <span className="ml-1 rounded bg-violet-50 px-1 text-[10px] font-semibold text-violet-800" title="Seller override of the catalogue price">override</span>}</td>
            <td className="py-1 pr-2 text-right font-semibold tabular-nums">{money(x.monthly)}</td><td className="py-1 text-right tabular-nums">{money(x.oneTime)}</td>
          </tr>); })}</tbody>
      </table>
      {sites.length > n && <button onClick={() => setN(n + 20)} className="mt-1 text-xs text-brand hover:underline">Show {Math.min(20, sites.length - n)} more of {sites.length - n}</button>}
    </td></tr>
  );
}
