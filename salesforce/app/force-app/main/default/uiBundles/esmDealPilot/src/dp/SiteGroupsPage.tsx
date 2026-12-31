import { useEffect, useMemo, useState } from 'react';
import { AlertTriangle, ArrowRightLeft, CalendarDays, Check, ClipboardList, Layers, Loader2, LogOut, MapPin, Plus, Ruler, Scissors, ShieldCheck, Trash2, Users } from 'lucide-react';
import { nx, type SiteRow, type SitesView } from '@/api/nx';
import { btn } from '@/cart/ui';

/**
 * Site groups (ESM Reimagined use case 2, 3-10 sites designed for 50). A site group is a way to identify and manage sites together:
 * every site keeps its own products, configuration and price (no group-level lines). From this page, in any order:
 *   - group sites, move sites into, out of and between groups (optionally giving them the group's set-up), split a group;
 *   - add or remove a product on a group's sites or on chosen sites;
 *   - check the sites' distance (simulated network service): band A/B/C on the network part, one-off charge when new build is needed.
 */
export default function SiteGroupsPage({ quoteId, money, onChanged }: { quoteId: string; money: (n?: number) => string; onChanged?: () => void }) {
  const [v, setV] = useState<SitesView | null>(null);
  const [busy, setBusy] = useState('');
  const [err, setErr] = useState<string | null>(null);
  const [note, setNote] = useState<string | null>(null);
  const [sel, setSel] = useState<Set<string>>(new Set());
  const [filter, setFilter] = useState<string>('all');
  const load = async () => { try { setV(await nx.sites(quoteId)); } catch (e: any) { setErr(String(e.message ?? e)); } };
  useEffect(() => { load(); }, [quoteId]);

  const run = async (label: string, sub: string, body: Record<string, unknown>, done?: (r: any) => string | null) => {
    setBusy(label); setErr(null); setNote(null);
    try {
      const r = await nx.sitesPost(sub, { quoteId, ...body });
      setNote(done ? done(r) : null);
      if (sub === 'removeproduct') {
        // ESM removes the lines in the background: read the sites again until the product has gone from them
        const ids = new Set<string>((body.memberIds as string[] | undefined) ?? (v?.sites.filter((s) => s.groupId === body.groupId).map((s) => s.id) ?? []));
        for (let i = 0; i < 12; i++) {
          setBusy('ESM is removing the lines…');
          const nv = await nx.sites(quoteId); setV(nv);
          if (!nv.sites.some((s) => ids.has(s.id) && s.lines.some((l) => l.productId === body.productId))) break;
          await new Promise((res) => setTimeout(res, 4000));
        }
      } else await load();
      onChanged?.(); return r;
    } catch (e: any) { setErr(String(e.message ?? e)); return null; } finally { setBusy(''); }
  };
  const checkDistance = async (memberIds: string[]) => {
    setBusy('Checking distance to the exchange…'); setErr(null); setNote(null);
    try {
      await nx.sitesPost('distance', { quoteId, memberIds });
      const notes: string[] = [];
      for (let i = 0; i < 60; i++) {
        const st: any = await nx.sitesPost('distancestep', { quoteId });
        if (st?.site) { const s = v?.sites.find((x) => x.id === st.site); notes.push(`${s?.name ?? 'Site'}: ${st.note}`); setBusy(`Checking distance: ${notes.length} of ${memberIds.length} sites…`); }
        if (st?.done) break;
      }
      setNote(notes.join('\n')); await load(); onChanged?.();
    } catch (e: any) { setErr(String(e.message ?? e)); } finally { setBusy(''); }
  };

  if (!v) return <p className="flex items-center gap-2 p-4 text-ink-2">{err ? <><AlertTriangle className="size-4 text-red-600" />{err}</> : <><Loader2 className="size-4 animate-spin" />Opening the sites…</>}</p>;
  const shown = v.sites.filter((s) => filter === 'all' || (filter === 'none' ? !s.groupId : s.groupId === filter));
  const chosen = v.sites.filter((s) => sel.has(s.id));
  const toggle = (id: string) => setSel((p) => { const n = new Set(p); n.has(id) ? n.delete(id) : n.add(id); return n; });
  const allShown = shown.length > 0 && shown.every((s) => sel.has(s.id));
  const clear = () => setSel(new Set());

  return (
    <section className="grid gap-4 text-sm">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <h2 className="text-lg font-semibold text-ink">Site groups</h2>
          <p className="text-ink-2">Groups identify sites you manage together. Each site keeps its own products and price, for example its distance band.</p>
        </div>
        <div className="flex items-center gap-4">
          {busy && <span className="flex items-center gap-2 text-ink-2"><Loader2 className="size-4 animate-spin" />{busy}</span>}
          <div className="text-right"><div className="text-lg font-semibold tabular-nums text-ink">{money(v.monthly)}<span className="text-xs font-normal text-ink-2"> a month</span></div><div className="text-xs tabular-nums text-ink-2">{money(v.oneTime)} one-off · {v.sites.length} sites</div></div>
        </div>
      </div>
      {err && <div className="flex items-start gap-2 rounded border border-red-200 bg-red-50 p-3 text-red-800"><AlertTriangle className="mt-0.5 size-4 shrink-0" />{err}</div>}
      {note && <div className="flex items-start gap-2 whitespace-pre-line rounded border border-green-200 bg-green-50 p-3 text-green-900"><Check className="mt-0.5 size-4 shrink-0" /><span>{note}</span></div>}
      {v.groupLevelLines > 0 && <div className="flex items-start gap-2 rounded border border-amber-200 bg-amber-50 p-3 text-amber-900"><AlertTriangle className="mt-0.5 size-4 shrink-0" />This quote also has {v.groupLevelLines} product(s) at group level. Site groups here work with products on each site.</div>}

      <Approval v={v} busy={!!busy} run={run} />
      <Changes v={v} busy={!!busy} run={run} />
      <Groups v={v} money={money} busy={!!busy} run={run} filter={filter} setFilter={setFilter} onSelect={(ids) => setSel(new Set(ids))} onDistance={checkDistance} />

      <div className="rounded-lg border border-gray-200 bg-white">
        <div className="flex flex-wrap items-center justify-between gap-2 border-b border-gray-200 px-3 py-2">
          <label className="flex items-center gap-2 font-medium text-ink"><input type="checkbox" checked={allShown} onChange={() => setSel(allShown ? new Set() : new Set(shown.map((s) => s.id)))} />
            {filter === 'all' ? 'All sites' : filter === 'none' ? 'Sites without a group' : v.groups.find((g) => g.id === filter)?.name} ({shown.length})</label>
          <span className="text-xs text-ink-2">{sel.size ? `${sel.size} chosen` : 'Choose sites to group, move, split, add a product or check distance'}</span>
        </div>
        {chosen.length > 0 && <Actions v={v} chosen={chosen} busy={!!busy} run={run} clear={clear} onDistance={checkDistance} />}
        <table className="w-full text-left">
          <thead className="bg-gray-50 text-xs text-ink-2"><tr><th className="w-8 px-3 py-2" /><th className="px-2 py-2">Site</th><th className="px-2 py-2">Group</th><th className="px-2 py-2">Products</th><th className="px-2 py-2">Distance</th><th className="px-2 py-2">Ready to order</th><th className="px-2 py-2 text-right">Monthly</th><th className="px-3 py-2 text-right">One-off</th></tr></thead>
          <tbody>{shown.map((s) => <SiteRowView key={s.id} s={s} money={money} on={sel.has(s.id)} toggle={() => toggle(s.id)} />)}</tbody>
        </table>
        {shown.length === 0 && <p className="p-4 text-ink-2">No sites here.</p>}
      </div>
    </section>
  );
}

type Run = (label: string, sub: string, body: Record<string, unknown>, done?: (r: any) => string | null) => Promise<any>;

function Groups({ v, money, busy, run, filter, setFilter, onSelect, onDistance }: { v: SitesView; money: (n?: number) => string; busy: boolean; run: Run; filter: string; setFilter: (f: string) => void; onSelect: (ids: string[]) => void; onDistance: (ids: string[]) => void }) {
  const [adding, setAdding] = useState<Record<string, string>>({});
  const loose = v.sites.filter((s) => !s.groupId);
  const sum = (ids: SiteRow[]) => ids.reduce((a, s) => a + (s.monthly || 0), 0);
  return (
    <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
      {v.groups.map((g) => {
        const members = v.sites.filter((s) => s.groupId === g.id);
        const prices = members.map((s) => s.monthly);
        const differ = new Set(prices).size > 1;
        return (
          <div key={g.id} className={'grid gap-2 rounded-lg border bg-white p-3 ' + (filter === g.id ? 'border-violet-700 ring-1 ring-violet-700' : 'border-gray-200')}>
            <div className="flex items-start justify-between gap-2">
              <button className="text-left" onClick={() => setFilter(filter === g.id ? 'all' : g.id)}>
                <div className="flex items-center gap-1.5 font-semibold text-ink"><Layers className="size-4 text-violet-700" />{g.name}</div>
                <div className="text-xs text-ink-2">{g.sites} site{g.sites === 1 ? '' : 's'} · {money(sum(members))} a month{differ ? ' · prices differ by site' : ''}</div>
              </button>
              {members.length ? <button className={GHOST} disabled={busy} onClick={() => onSelect(members.map((s) => s.id))}>Choose sites</button>
                : <button className={GHOST} disabled={busy} onClick={() => run(`Removing ${g.name}…`, 'removegroup', { groupId: g.id }, () => `Empty group ${g.name} removed.`)}><Trash2 className="size-3.5" />Remove empty group</button>}
            </div>
            <div className="flex flex-wrap gap-1">
              {g.products.length === 0 && <span className="text-xs text-ink-2">No products yet</span>}
              {g.products.map((p) => (
                <span key={p.productId} className={'flex items-center gap-1 rounded-full px-2 py-0.5 text-xs ' + (p.all ? 'bg-violet-50 text-violet-900' : 'bg-amber-50 text-amber-900')} title={p.all ? 'On every site of the group' : `On ${p.sites} of ${g.sites} sites`}>
                  {p.name}{!p.all && ` (${p.sites}/${g.sites})`}
                  <button disabled={busy} title={`Remove ${p.name} from the group's sites`} onClick={() => run(`Removing ${p.name} from ${g.name}…`, 'removeproduct', { groupId: g.id, productId: p.productId }, (r) => `${p.name} removed from ${r?.removed ?? ''} site(s) of ${g.name}.`)}><Trash2 className="size-3" /></button>
                </span>))}
            </div>
            <div className="flex flex-wrap items-center gap-2">
              <select className="min-w-0 flex-1 rounded border border-gray-300 px-2 py-1 text-xs" value={adding[g.id] ?? ''} onChange={(e) => setAdding({ ...adding, [g.id]: e.target.value })}>
                <option value="">Add a product to every site…</option>
                {v.offers.map((o) => <option key={o.id} value={o.id}>{o.name}</option>)}
              </select>
              <button className={btn.neutral} disabled={busy || !adding[g.id]} onClick={() => { const o = v.offers.find((x) => x.id === adding[g.id]); run(`Adding ${o?.name} to ${g.name}…`, 'addproduct', { groupId: g.id, productId: adding[g.id] }, (r) => `${o?.name} added to ${r?.sites ?? ''} site(s) of ${g.name}, each as its own line.`); }}><Plus className="size-3.5" />Add</button>
              {v.catalogue.distance && <button className={GHOST} disabled={busy || !members.length} onClick={() => onDistance(members.map((s) => s.id))}><Ruler className="size-3.5" />Distance</button>}
            </div>
          </div>);
      })}
      <button onClick={() => setFilter(filter === 'none' ? 'all' : 'none')} className={'grid content-start gap-1 rounded-lg border border-dashed p-3 text-left ' + (filter === 'none' ? 'border-violet-700' : 'border-gray-300')}>
        <div className="flex items-center gap-1.5 font-semibold text-ink"><MapPin className="size-4 text-ink-2" />Sites without a group</div>
        <div className="text-xs text-ink-2">{loose.length} site{loose.length === 1 ? '' : 's'}. Choose sites below and make a new group, or move them into one.</div>
      </button>
    </div>
  );
}

function Actions({ v, chosen, busy, run, clear, onDistance }: { v: SitesView; chosen: SiteRow[]; busy: boolean; run: Run; clear: () => void; onDistance: (ids: string[]) => void }) {
  const ids = chosen.map((s) => s.id);
  const [to, setTo] = useState('');
  const [setup, setSetup] = useState(true);
  const [name, setName] = useState('');
  const [prod, setProd] = useState('');
  const groupsOf = useMemo(() => new Set(chosen.map((s) => s.groupId ?? '')), [chosen]);
  const oneGroup = groupsOf.size === 1 && !groupsOf.has('') ? [...groupsOf][0] : null;
  const canSplit = !!oneGroup && chosen.length < (v.groups.find((g) => g.id === oneGroup)?.sites ?? 0);
  const label = `${chosen.length} site${chosen.length === 1 ? '' : 's'}`;
  const product = (sub: 'addproduct' | 'removeproduct') => {
    const o = v.offers.find((x) => x.id === prod);
    return run(`${sub === 'addproduct' ? 'Adding' : 'Removing'} ${o?.name}…`, sub, { memberIds: ids, productId: prod },
      (r) => sub === 'addproduct' ? `${o?.name} added to ${label}.` : `${o?.name} removed from ${r?.removed ?? ''} site(s).`);
  };
  return (
    <div className="grid gap-2 border-b border-gray-200 bg-violet-50/40 px-3 py-2">
      <div className="flex flex-wrap items-center gap-2">
        <ArrowRightLeft className="size-4 text-violet-800" />
        <span className="font-medium text-ink">Move {label}</span>
        <select className="rounded border border-gray-300 px-2 py-1 text-xs" value={to} onChange={(e) => setTo(e.target.value)}>
          <option value="">Choose a group…</option>
          {v.groups.map((g) => <option key={g.id} value={g.id}>{g.name}</option>)}
        </select>
        <label className="flex items-center gap-1 text-xs text-ink-2"><input type="checkbox" checked={setup} onChange={(e) => setSetup(e.target.checked)} />and add the group's products they don't have</label>
        <button className={btn.brand} disabled={busy || !to} onClick={async () => {
          const g = v.groups.find((x) => x.id === to);
          // ESM adds one product per request: repeat while the moved sites still miss products every other site of the group has
          let r = await run(`Moving ${label} to ${g?.name}…`, 'move', { memberIds: ids, toGroupId: to, takeSetup: setup }, () => `${label} moved to ${g?.name}.`);
          for (let i = 0; i < 5 && r && setup; i++) {
            const missing = (r as SitesView).groups?.find((x) => x.id === to)?.products.some((p) => !p.all);
            if (!missing) break;
            r = await run(`Giving the moved sites ${g?.name}'s set-up…`, 'move', { memberIds: ids, toGroupId: to, takeSetup: true }, () => `${label} moved to ${g?.name} with the group's set-up.`);
          }
          clear();
        }}>Move</button>
        {chosen.some((s) => s.groupId) && <button className={GHOST} disabled={busy} onClick={async () => { await run(`Taking ${label} out of their group…`, 'move', { memberIds: ids, toGroupId: '' }, () => `${label} taken out of their group; their products stay on each site.`); clear(); }}><LogOut className="size-3.5" />Out of group</button>}
      </div>
      <div className="flex flex-wrap items-center gap-2">
        <Users className="size-4 text-violet-800" />
        <input className="w-44 rounded border border-gray-300 px-2 py-1 text-xs" placeholder="New group name" value={name} onChange={(e) => setName(e.target.value)} />
        {canSplit
          ? <button className={btn.neutral} disabled={busy} onClick={async () => { const src = v.groups.find((g) => g.id === oneGroup); await run(`Splitting ${src?.name}…`, 'split', { groupId: oneGroup, memberIds: ids, name }, () => `${src?.name} split: ${label} now form ${name || src?.name + ' (2)'}.`); setName(''); clear(); }}><Scissors className="size-3.5" />Split into a new group</button>
          : <button className={btn.neutral} disabled={busy || !name.trim()} onClick={async () => { await run(`Creating ${name}…`, 'group', { memberIds: ids, name }, () => `Group ${name} created with ${label}.`); setName(''); clear(); }}><Plus className="size-3.5" />New group with these sites</button>}
        <span className="mx-1 h-4 w-px bg-gray-300" />
        <select className="rounded border border-gray-300 px-2 py-1 text-xs" value={prod} onChange={(e) => setProd(e.target.value)}>
          <option value="">Product…</option>
          {v.offers.map((o) => <option key={o.id} value={o.id}>{o.name}</option>)}
        </select>
        <button className={btn.neutral} disabled={busy || !prod} onClick={() => product('addproduct')}><Plus className="size-3.5" />Add</button>
        <button className={GHOST} disabled={busy || !prod || !chosen.some((s) => s.lines.some((l) => l.productId === prod))} onClick={() => product('removeproduct')}><Trash2 className="size-3.5" />Remove</button>
        {v.catalogue.distance && <><span className="mx-1 h-4 w-px bg-gray-300" /><button className={GHOST} disabled={busy} onClick={() => onDistance(ids)}><Ruler className="size-3.5" />Check distance</button></>}
        <button className={GHOST} onClick={clear}>Clear</button>
      </div>
      <Planning v={v} chosen={chosen} busy={busy} run={run} />
    </div>
  );
}

const GHOST = 'inline-flex items-center justify-center gap-1.5 rounded px-2 py-1 text-xs font-medium text-brand hover:bg-gray-100 disabled:opacity-50';
const BAND: Record<string, string> = { A: 'bg-green-50 text-green-800', B: 'bg-amber-50 text-amber-800', C: 'bg-red-50 text-red-800' };
function SiteRowView({ s, money, on, toggle }: { s: SiteRow; money: (n?: number) => string; on: boolean; toggle: () => void }) {
  return (
    <tr className={'border-t border-gray-100 align-top ' + (on ? 'bg-violet-50/50' : '')}>
      <td className="px-3 py-2"><input type="checkbox" checked={on} onChange={toggle} /></td>
      <td className="px-2 py-2"><div className="font-medium text-ink">{s.name}</div><div className="text-xs text-ink-2">{[s.street, s.city, s.postcode].filter(Boolean).join(', ')}</div></td>
      <td className="px-2 py-2">{s.groupName ? <span className="rounded-full bg-violet-50 px-2 py-0.5 text-xs text-violet-900">{s.groupName}</span> : <span className="text-xs text-ink-2">None</span>}</td>
      <td className="px-2 py-2">{s.lines.length ? s.lines.map((l) => <div key={l.id} className="text-xs text-ink">{l.name} <span className="text-ink-2">{money(l.monthly)}</span></div>) : <span className="text-xs text-ink-2">No products</span>}</td>
      <td className="px-2 py-2 text-xs">
        {s.band ? <div className="grid gap-0.5">
          <span><span className={'rounded px-1.5 py-0.5 font-semibold ' + (BAND[s.band] ?? '')}>Band {s.band}</span>{(s.bandMonthly ?? 0) > 0 && <span className="ml-1 text-ink-2">+{money(s.bandMonthly)} a month</span>}</span>
          {s.construction && <span className="text-ink-2">New build {s.construction}: {money(s.constructionOneTime)} one-off</span>}
          {s.distance?.km != null && <span className="text-ink-2">{s.distance.km} km to the exchange</span>}
        </div> : s.distance?.km != null ? <span className="text-ink-2">{s.distance.km} km, band {s.distance.band} (not priced: {s.distance.applied ?? 'pending'})</span> : <span className="text-ink-2">Not checked</span>}
      </td>
      <td className="px-2 py-2 text-xs">
        {s.missing.length === 0 ? <span className="flex items-center gap-1 text-green-800"><Check className="size-3.5" />Ready</span> : <span className="text-amber-800">Needs {s.missing.join(', ')}</span>}
        {s.date && <div className="text-ink-2">{s.date.type === 'activation' ? 'Activation' : 'Appointment'} {s.date.slot}</div>}
      </td>
      <td className="px-2 py-2 text-right font-medium tabular-nums text-ink">{money(s.monthly)}</td>
      <td className="px-3 py-2 text-right tabular-nums text-ink-2">{money(s.oneTime)}</td>
    </tr>
  );
}

const PLAN_FIELDS: { key: string; label: string; required?: boolean }[] = [
  { key: 'siteContact', label: 'Site contact', required: true }, { key: 'sitePhone', label: 'Site contact phone', required: true },
  { key: 'altContact', label: 'Alternate site contact' }, { key: 'altPhone', label: 'Alternate phone' },
  { key: 'installLocation', label: 'Installation location', required: true }, { key: 'hazards', label: 'Hazards and access', required: true },
  { key: 'projectInfo', label: 'Project information' }, { key: 'visitNotes', label: 'Site visit notes' }, { key: 'specialArrangements', label: 'Special arrangements' } ];
/** Installation planning (stage 8a) and the activation date or Openreach appointment (stage 8), for the chosen sites at once; each site can be changed on its own. */
function Planning({ v, chosen, busy, run }: { v: SitesView; chosen: SiteRow[]; busy: boolean; run: Run }) {
  const ids = chosen.map((s) => s.id);
  const one = chosen.length === 1 ? chosen[0] : null;
  const [open, setOpen] = useState(false);
  const [plan, setPlan] = useState<Record<string, string>>({});
  const [type, setType] = useState<'activation' | 'appointment'>('activation');
  const [slot, setSlot] = useState('');
  useEffect(() => { setPlan(one?.plan ?? {}); }, [one?.id]);
  const label = `${chosen.length} site${chosen.length === 1 ? '' : 's'}`;
  return (
    <div className="grid gap-2">
      <div className="flex flex-wrap items-center gap-2">
        <ClipboardList className="size-4 text-violet-800" />
        <button className={GHOST} onClick={() => setOpen(!open)}>{open ? 'Hide installation planning' : `Installation planning for ${label}`}</button>
        <span className="mx-1 h-4 w-px bg-gray-300" />
        <CalendarDays className="size-4 text-violet-800" />
        <select className="rounded border border-gray-300 px-2 py-1 text-xs" value={type} onChange={(e) => setType(e.target.value as any)}>
          <option value="activation">Remote activation ({new Date(v.activationDate).toLocaleDateString()}, average lead time)</option>
          <option value="appointment">Openreach appointment</option>
        </select>
        {type === 'appointment' && <select className="rounded border border-gray-300 px-2 py-1 text-xs" value={slot} onChange={(e) => setSlot(e.target.value)}><option value="">Choose a slot…</option>{v.slots.map((x) => <option key={x}>{x}</option>)}</select>}
        <button className={btn.neutral} disabled={busy || (type === 'appointment' && !slot)} onClick={() => run(`Booking dates for ${label}…`, 'date', { memberIds: ids, type, slot }, () => `Dates booked for ${label}.`)}>Book date</button>
      </div>
      {open && (
        <div className="grid gap-2 rounded border border-gray-200 bg-white p-3">
          <p className="text-xs text-ink-2">{one ? `Details for ${one.name}.` : `The same details go on each of the ${label}; empty fields keep what each site already has.`} Fields marked * are needed before the site's order can go.</p>
          <div className="grid gap-2 sm:grid-cols-2 lg:grid-cols-3">
            {PLAN_FIELDS.map((f) => <label key={f.key} className="grid gap-1 text-xs text-ink-2">{f.label}{f.required ? ' *' : ''}<input className="rounded border border-gray-300 px-2 py-1 text-sm text-ink" value={plan[f.key] ?? ''} onChange={(e) => setPlan({ ...plan, [f.key]: e.target.value })} /></label>)}
          </div>
          <button className={btn.brand + ' w-fit'} disabled={busy || !Object.values(plan).some((x) => x)} onClick={() => run(`Saving installation details for ${label}…`, 'install', { memberIds: ids, plan }, () => `Installation details saved for ${label}.`)}>Save for {label}</button>
        </div>)}
    </div>
  );
}
function Approval({ v, busy, run }: { v: SitesView; busy: boolean; run: Run }) {
  const a = v.approval;
  const ok = a.status === 'Auto-approved' || a.status === 'Approved by Commercial';
  const tone = ok ? 'border-green-200 bg-green-50 text-green-900' : a.status.startsWith('Rejected') ? 'border-red-200 bg-red-50 text-red-900' : 'border-amber-200 bg-amber-50 text-amber-900';
  const ready = v.sites.filter((s) => s.missing.length === 0).length;
  return (
    <div className={'flex flex-wrap items-center justify-between gap-2 rounded border p-3 ' + tone}>
      <div className="flex items-start gap-2"><ShieldCheck className="mt-0.5 size-4 shrink-0" />
        <div><div className="font-medium">Quote approval: {a.status}{a.reasons.length ? ` (${a.reasons.join(', ')})` : ''}</div>
          <div className="text-xs opacity-80">{a.rules}. {ready} of {v.sites.length} sites ready to order.</div></div></div>
      {!ok && <div className="flex gap-2">
        {a.status !== 'Submitted to Commercial' && <button className={btn.neutral} disabled={busy} onClick={() => run('Sending to Commercial…', 'approval', { action: 'request' }, () => 'Sent to Commercial for approval.')}>Send to Commercial</button>}
        {a.status === 'Submitted to Commercial' && <><button className={btn.brand} disabled={busy} onClick={() => run('Recording the decision…', 'approval', { action: 'approve' }, () => 'Approved by Commercial.')}>Commercial approves (simulated)</button>
          <button className={btn.neutral} disabled={busy} onClick={() => run('Recording the decision…', 'approval', { action: 'reject' }, () => 'Rejected by Commercial.')}>Reject</button></>}
      </div>}
    </div>);
}

/** The last changes on this page (recorded in the quote's Activity); membership changes and added products can be undone through ESM. */
function Changes({ v, busy, run }: { v: SitesView; busy: boolean; run: Run }) {
  const [open, setOpen] = useState(false);
  const cs = v.changes ?? [];
  if (!cs.length) return null;
  const last = cs[0];
  return (
    <div className="grid gap-1 rounded border border-gray-200 bg-white p-2 text-xs">
      <div className="flex flex-wrap items-center gap-2">
        <span className="text-ink-2">Last change:</span><span className="font-medium text-ink">{last.title}</span><span className="text-ink-2">{last.status} · {new Date(last.when).toLocaleString()}</span>
        {last.undo && <button className={GHOST} disabled={busy} title={last.undo} onClick={() => run('Undoing through ESM…', 'undo', { intentId: last.id }, () => `Undone: ${last.title}.`)}>Undo</button>}
        {cs.length > 1 && <button className={GHOST} onClick={() => setOpen(!open)}>{open ? 'Hide' : `Earlier changes (${cs.length - 1})`}</button>}
      </div>
      {open && <ul className="grid gap-0.5">{cs.slice(1).map((c) => <li key={c.id} className="flex flex-wrap items-center gap-2"><span className="text-ink">{c.title}</span><span className="text-ink-2">{c.status} · {c.by} · {new Date(c.when).toLocaleString()}</span>
        {c.undo && <button className={GHOST} disabled={busy} title={c.undo} onClick={() => run('Undoing through ESM…', 'undo', { intentId: c.id }, () => `Undone: ${c.title}.`)}>Undo</button>}</li>)}</ul>}
    </div>);
}
