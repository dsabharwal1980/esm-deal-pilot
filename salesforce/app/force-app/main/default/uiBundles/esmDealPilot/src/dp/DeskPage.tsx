import { useEffect, useMemo, useState } from 'react';
import { AlertTriangle, BadgePercent, Ban, Building2, Check, CheckCircle2, ChevronRight, FileSignature, Loader2, MapPin, Minus, Phone, Plus, RotateCcw, Send, ShoppingBasket, Trash2, Wifi, Wrench } from 'lucide-react';
import { nx, type Desk, type DeskLine, type DeskOffer } from '@/api/nx';
import { btn } from '@/cart/ui';

/**
 * Desk sale (ESM Reimagined use case 1): broadband and Digital Voice on one site for a 0-9 employee business, sold from one page.
 *   1 Commercials: address check (simulated), company size and activation date, products the address can take, add-ons, meal deal; confirm.
 *   2 Contract: send to the contact (24 hours), signed by the customer; any change to the basket needs a new contract.
 *   3 Configure: non-commercial details for broadband and Digital Voice (required before submit).
 *   4 Submit: what still holds the order; then the orders as usual.
 * ESM prices everything (B2B Pricelist); the meal deal is the EPC promotion.
 */
type Step = 'commercials' | 'contract' | 'configure' | 'checkout' | 'submit';
const STEPS: { key: Step; label: string }[] = [{ key: 'commercials', label: 'Commercials' }, { key: 'contract', label: 'Customer and contract' }, { key: 'configure', label: 'Configure' }, { key: 'checkout', label: 'Checkout' }, { key: 'submit', label: 'Submit' }];

export default function DeskPage({ quoteId, money, onChanged, onOrders }: { quoteId: string; money: (n?: number) => string; onChanged?: () => void; onOrders?: () => void }) {
  const [d, setD] = useState<Desk | null>(null);
  const [busy, setBusy] = useState('');
  const [err, setErr] = useState<string | null>(null);
  const [step, setStep] = useState<Step | null>(null);
  const load = async () => { try { const v = await nx.desk(quoteId); setD(v); setStep((s) => s ?? (v.stage as Step)); } catch (e: any) { setErr(String(e.message ?? e)); } };
  useEffect(() => { load(); }, [quoteId]);
  const run = async (label: string, sub: string, body: Record<string, unknown> = {}) => {
    setBusy(label); setErr(null);
    try {
      let v: any = await nx.deskPost(sub, { quoteId, ...body });
      // a basket change: ESM brings the meal deal in line in small steps, then the page is read again
      if (v?.next === 'mealdeal') {
        for (let i = 0; i < 12; i++) { setBusy('ESM is checking the meal deal and pricing the basket…'); const st: any = await nx.deskPost('mealdeal', { quoteId }); if (st?.done) break; }
        v = await nx.desk(quoteId);
      }
      setD(v); onChanged?.(); return v as Desk;
    }
    catch (e: any) { setErr(String(e.message ?? e)); return null; } finally { setBusy(''); }
  };
  if (!d) return <p className="flex items-center gap-2 p-4 text-ink-2">{err ? <><AlertTriangle className="size-4 text-red-600" />{err}</> : <><Loader2 className="size-4 animate-spin" />Opening the desk sale…</>}</p>;
  const cur = step ?? (d.stage as Step);
  const confirmed = (d.onQuote?.roots?.length ?? 0) > 0;
  const signed = d.contract?.status === 'Signed';
  const reach: Record<Step, boolean> = { commercials: true, contract: confirmed, configure: confirmed, checkout: confirmed, submit: confirmed };
  return (
    <section className="grid gap-4 text-sm">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <h2 className="text-lg font-semibold text-ink">Desk sale: broadband and Digital Voice</h2>
          <p className="text-ink-2">One site, 0-9 employees. Settle the commercials on this page, then the customer signs, then the details. {d.masterRef && <span className="ml-1 rounded bg-violet-50 px-1.5 py-0.5 font-mono text-xs text-violet-800">Order reference {d.masterRef}</span>}</p>
        </div>
        {busy && <span className="flex items-center gap-2 text-ink-2"><Loader2 className="size-4 animate-spin" />{busy}</span>}
      </div>
      <nav className="flex gap-1">
        {STEPS.map((s, i) => {
          const done = (s.key === 'commercials' && confirmed) || (s.key === 'contract' && signed) || (s.key === 'configure' && signed && d.blockers.filter((b) => b.startsWith('Missing')).length === 0) || (s.key === 'checkout' && confirmed && d.blockers.filter((b) => b.startsWith('Checkout') || b.startsWith('Credit')).length === 0);
          return (
            <button key={s.key} disabled={!reach[s.key]} onClick={() => setStep(s.key)}
              className={'flex flex-1 items-center justify-center gap-1.5 px-2 py-2 text-xs font-medium ' + (i === 0 ? 'rounded-l-full ' : '') + (i === STEPS.length - 1 ? 'rounded-r-full ' : '') +
                (cur === s.key ? 'bg-violet-800 text-white' : done ? 'bg-green-700 text-white' : reach[s.key] ? 'bg-gray-200 text-gray-800 hover:bg-gray-300' : 'bg-gray-100 text-gray-400')}>
              {done ? <Check className="size-3.5" /> : <span>{i + 1}.</span>}{s.label}
            </button>);
        })}
      </nav>
      {err && <div className="flex items-start gap-2 rounded border border-red-200 bg-red-50 p-3 text-red-800"><AlertTriangle className="mt-0.5 size-4 shrink-0" />{err}</div>}
      {cur === 'commercials' && <Commercials d={d} money={money} busy={!!busy} run={run} onNext={() => setStep('contract')} />}
      {cur === 'contract' && <Contract d={d} money={money} busy={!!busy} run={run} onNext={() => setStep('configure')} onBack={() => setStep('commercials')} />}
      {cur === 'configure' && <Configure d={d} busy={!!busy} run={run} onNext={() => setStep('checkout')} />}
      {cur === 'checkout' && <Checkout d={d} busy={!!busy} run={run} onNext={() => setStep('submit')} />}
      {cur === 'submit' && <Submit d={d} money={money} onOrders={onOrders} onStep={setStep} />}
    </section>
  );
}

type Run = (label: string, sub: string, body?: Record<string, unknown>) => Promise<Desk | null>;

/* ------------------------------------------------------------------ 1 commercials */
function Commercials({ d, money, busy, run, onNext }: { d: Desk; money: (n?: number) => string; busy: boolean; run: Run; onNext: () => void }) {
  const confirmed = (d.onQuote?.roots?.length ?? 0) > 0 && !d.cartId;
  const site = d.sites.find((s) => s.id === d.siteId);
  const [emp, setEmp] = useState<string>(d.employees == null ? '' : String(d.employees));
  const [crd, setCrd] = useState<string>(d.crd ?? '');
  useEffect(() => { setEmp(d.employees == null ? '' : String(d.employees)); setCrd(d.crd ?? ''); }, [d.employees, d.crd]);
  const bb = d.catalogue.filter((o) => o.family === 'Broadband');
  const dv = d.catalogue.filter((o) => o.family === 'Digital Voice');
  const basket = d.basket;
  const empN = emp === '' ? null : Number(emp);
  return (
    <div className="grid gap-4 lg:grid-cols-[1fr_380px]">
      <div className="grid content-start gap-4">
        {/* address and availability */}
        <Box icon={MapPin} title="Business address and service availability" note="Simulated check in this phase: technology, gold address and maximum speed. The BT line checker connects later.">
          {d.sites.length === 0 ? <p className="text-ink-2">Add the business address first (Sites tab).</p> : (
            <div className="grid gap-3">
              <div className="flex flex-wrap items-center gap-2">
                <select className="rounded border border-gray-300 px-2 py-1.5" value={d.siteId ?? ''} onChange={(e) => run('Choosing the site…', 'setup', { siteId: e.target.value })} disabled={busy || confirmed}>
                  {d.sites.map((s) => <option key={s.id} value={s.id}>{[s.name, s.street, s.city, s.postcode].filter(Boolean).filter((v, i, a) => a.indexOf(v) === i).join(', ')}</option>)}
                </select>
                <button className={btn.brand} disabled={busy || !site || confirmed} onClick={() => run('Checking availability…', 'qualify', { memberId: d.siteId })}>{d.qual ? 'Check again' : 'Check availability'}</button>
                {d.qual && <select title="Simulated result (for the demo)" className="rounded border border-dashed border-violet-300 px-2 py-1.5 text-xs text-violet-800" value={d.qual.scenario} disabled={busy || confirmed}
                  onChange={(e) => run('Checking availability…', 'qualify', { memberId: d.siteId, scenario: e.target.value })}>
                  {d.scenarios.map((s) => <option key={s.key} value={s.key}>Simulate: {s.label}</option>)}
                </select>}
              </div>
              {d.qual && (
                <div className="flex flex-wrap gap-2 text-xs">
                  <Chip ok={d.qual.fttp && d.qual.gold} text={d.qual.fttp ? (d.qual.gold ? 'Full Fibre (gold address)' : 'Full Fibre in the area, not a gold address') : 'No Full Fibre'} />
                  <Chip ok={d.qual.sogea} text={d.qual.sogea ? 'Standard Fibre (SoGEA)' : 'No Standard Fibre'} />
                  <Chip ok text={`Up to ${d.qual.maxSpeed >= 1000 ? d.qual.maxSpeed / 1000 + ' Gbps' : d.qual.maxSpeed + ' Mbps'}`} />
                  {d.qual.workingLines > 0 && <Chip ok text={`${d.qual.workingLines} working line found`} />}
                </div>
              )}
            </div>
          )}
        </Box>
        {/* company size and date */}
        <Box icon={Building2} title="Company size and activation date" note="The desk journey is for 0-9 employees. Below 10 employees the activation date is needed before the contract (PCI and annual price).">
          <div className="flex flex-wrap items-end gap-3">
            <label className="grid gap-1 text-xs text-ink-2">Employees<input type="number" min={0} className="w-28 rounded border border-gray-300 px-2 py-1.5 text-sm text-ink" value={emp} onChange={(e) => setEmp(e.target.value)} disabled={confirmed} /></label>
            <label className="grid gap-1 text-xs text-ink-2">Activation date<input type="date" className="rounded border border-gray-300 px-2 py-1.5 text-sm text-ink" value={crd} onChange={(e) => setCrd(e.target.value)} disabled={confirmed} /></label>
            <button className={btn.neutral} disabled={busy || confirmed || (String(d.employees ?? '') === emp && (d.crd ?? '') === crd)} onClick={() => run('Saving…', 'setup', { employees: emp === '' ? null : Number(emp), crd })}>Save</button>
            {empN != null && empN >= 10 && <span className="text-xs text-amber-700">10 or more employees: this is not a desk (0-9) sale.</span>}
          </div>
        </Box>
        {/* products */}
        {!confirmed && <Box icon={Wifi} title="Broadband" note="Only what this address can take can be added. Access first, then speed, then tier.">
          <OfferGrid offers={bb} money={money} busy={busy} inBasket={basket?.roots.map((r) => r.productId) ?? []} onAdd={(o) => run(`Adding ${o.name}…`, 'add', { offerId: o.id })} />
        </Box>}
        {!confirmed && <Box icon={Phone} title="Digital Voice" note="Priced separately; users, numbers and handsets are add-ons.">
          <OfferGrid offers={dv} money={money} busy={busy} inBasket={basket?.roots.map((r) => r.productId) ?? []} onAdd={(o) => run(`Adding ${o.name}…`, 'add', { offerId: o.id })} />
        </Box>}
      </div>
      {/* basket */}
      <div className="grid content-start gap-3">
        <MealDeal d={d} busy={busy} run={run} />
        <div className="grid gap-3 rounded-xl border border-gray-200 bg-white p-4">
          <h3 className="flex items-center gap-2 font-semibold text-ink"><ShoppingBasket className="size-4" />{confirmed ? 'On the site' : 'Basket'}</h3>
          {confirmed ? <Lines ls={d.onQuote!.roots} money={money} /> : !basket || basket.roots.length === 0 ? <p className="text-ink-2">Add broadband and Digital Voice. Both on this site gets 20% off both for 12 months.</p> : (
            <div className="grid gap-3">
              {basket.roots.map((r) => <BasketItem key={r.id} r={r} offer={d.catalogue.find((o) => o.id === r.productId)} money={money} busy={busy} run={run} />)}
            </div>
          )}
          <Totals ls={confirmed ? d.onQuote : basket} money={money} />
          {confirmed ? (
            <div className="flex flex-wrap gap-2">
              <button className={btn.brand} onClick={onNext}>Next: customer and contract<ChevronRight className="size-4" /></button>
              <button className={btn.neutral} disabled={busy} onClick={() => run('Opening the basket again…', 'reopen')}><RotateCcw className="size-4" />Change the commercials</button>
            </div>
          ) : (
            <button className={btn.brand} disabled={busy || !basket || basket.roots.length === 0} onClick={async () => { const v = await run('ESM is putting the basket on the site…', 'confirm'); if (v && (v.onQuote?.roots?.length ?? 0) > 0) onNext(); }}>
              <Check className="size-4" />Confirm the basket</button>
          )}
          {!confirmed && <p className="text-xs text-ink-2">Confirming puts the products on the site and creates the order reference. Changing them later needs a new contract.</p>}
        </div>
      </div>
    </div>
  );
}

function OfferGrid({ offers, money, busy, inBasket, onAdd }: { offers: DeskOffer[]; money: (n?: number) => string; busy: boolean; inBasket: string[]; onAdd: (o: DeskOffer) => void }) {
  // group: access (technology) then speed
  const groups = useMemo(() => {
    const m = new Map<string, DeskOffer[]>();
    const key = (o: DeskOffer) => o.family === 'Broadband' ? `${o.tech === 'FTTP' ? 'Full Fibre' : 'Standard Fibre'} ${o.speed && o.speed >= 1000 ? o.speed / 1000 + ' Gbps' : o.speed + ' Mbps'}` : 'Digital Voice';
    [...offers].sort((a, b) => (a.tech ?? '').localeCompare(b.tech ?? '') || (a.speed ?? 0) - (b.speed ?? 0) || (a.monthly ?? 0) - (b.monthly ?? 0)).forEach((o) => { const k = key(o); m.set(k, [...(m.get(k) ?? []), o]); });
    return [...m.entries()];
  }, [offers]);
  return (
    <div className="grid gap-2">
      {groups.map(([g, os]) => (
        <div key={g} className="grid gap-1.5">
          {groups.length > 1 && <p className="text-xs font-medium text-ink-2">{g}{!os.some((o) => o.available) && <span className="ml-2 inline-flex items-center gap-1 text-red-700"><Ban className="size-3" />{os[0].reason}</span>}</p>}
          <div className="grid gap-2 sm:grid-cols-3">
            {os.map((o) => {
              const has = inBasket.includes(o.id);
              return (
                <button key={o.id} disabled={busy || !o.available || has} onClick={() => onAdd(o)} title={o.available ? '' : o.reason}
                  className={'grid gap-0.5 rounded-lg border px-3 py-2 text-left ' + (has ? 'border-green-600 bg-green-50' : o.available ? 'border-gray-200 bg-white hover:border-violet-500' : 'cursor-not-allowed border-gray-100 bg-gray-50 text-gray-400')}>
                  <span className="font-medium">{o.tier}</span>
                  <span className="tabular-nums">{money(o.monthly)}<span className="text-xs text-ink-2"> a month</span>{o.oneTime ? <span className="text-xs text-ink-2"> · {money(o.oneTime)} one-time</span> : null}</span>
                  <span className="text-xs">{has ? <span className="text-green-700">In the basket</span> : o.available ? <span className="text-violet-700">Add</span> : <span className="inline-flex items-center gap-1"><Ban className="size-3" />Not available</span>}</span>
                </button>);
            })}
          </div>
        </div>
      ))}
    </div>
  );
}

const TERMS = ['24 months', '36 months', '60 months'];
function BasketItem({ r, offer, money, busy, run }: { r: DeskLine; offer?: DeskOffer; money: (n?: number) => string; busy: boolean; run: Run }) {
  const kids = r.children ?? [];
  const optional = (offer?.addons ?? []).filter((a) => !kids.some((k) => k.productId === a.productId));
  const isVoice = offer?.family === 'Digital Voice';
  return (
    <div className="grid gap-2 rounded-lg border border-gray-200 p-3">
      <div className="flex items-start justify-between gap-2">
        <div><p className="font-semibold">{r.name}</p><Price l={r} money={money} /></div>
        <button title="Remove" className="rounded p-1 text-gray-500 hover:bg-gray-100" disabled={busy} onClick={() => run(`Removing ${r.name}…`, 'remove', { lineId: r.id })}><Trash2 className="size-4" /></button>
      </div>
      {!isVoice && <label className="flex items-center gap-2 text-xs text-ink-2">Contract term
        <select className="rounded border border-gray-300 px-1.5 py-1 text-xs text-ink" disabled={busy} defaultValue="" onChange={(e) => e.target.value && run('Setting the contract term…', 'attr', { rootLineId: r.id, lineId: r.id, code: 'BT_ATTR_TERM', value: e.target.value })}>
          <option value="">as offered</option>{TERMS.map((t) => <option key={t}>{t}</option>)}
        </select></label>}
      <ul className="grid gap-1">
        {kids.map((k) => {
          const def = offer?.addons.find((a) => a.productId === k.productId);
          const req = (def?.min ?? 0) >= 1, many = (def?.max ?? 1) > 1;
          return (
            <li key={k.id} className="flex items-center justify-between gap-2 text-xs">
              <span className="flex items-center gap-1.5"><Wrench className="size-3 text-ink-2" />{k.name}{req && <span className="text-ink-2">(included)</span>}</span>
              <span className="flex items-center gap-1.5">
                {many && <>
                  <button className="rounded border border-gray-300 p-0.5" disabled={busy || (k.quantity ?? 1) <= Math.max(1, def?.min ?? 0)} onClick={() => run('Changing the quantity…', 'qty', { rootLineId: r.id, lineId: k.id, qty: (k.quantity ?? 1) - 1 })}><Minus className="size-3" /></button>
                  <span className="w-5 text-center tabular-nums">{k.quantity}</span>
                  <button className="rounded border border-gray-300 p-0.5" disabled={busy || (k.quantity ?? 1) >= (def?.max ?? 99)} onClick={() => run('Changing the quantity…', 'qty', { rootLineId: r.id, lineId: k.id, qty: (k.quantity ?? 1) + 1 })}><Plus className="size-3" /></button>
                </>}
                <Price l={k} money={money} small />
                {!req && <button title="Remove" className="rounded p-0.5 text-gray-500 hover:bg-gray-100" disabled={busy} onClick={() => run(`Removing ${k.name}…`, 'remove', { lineId: k.id })}><Trash2 className="size-3" /></button>}
              </span>
            </li>);
        })}
      </ul>
      {optional.length > 0 && (
        <div className="flex flex-wrap gap-1.5">
          {optional.map((a) => (
            <button key={a.productId} disabled={busy} onClick={() => run(`Adding ${a.name}…`, 'addon', { rootLineId: r.id, productId: a.productId })}
              className="inline-flex items-center gap-1 rounded-full border border-gray-300 px-2 py-0.5 text-xs hover:border-violet-500">
              <Plus className="size-3" />{a.name}{a.monthly ? ` ${money(a.monthly)}/m` : a.oneTime ? ` ${money(a.oneTime)}` : ''}
            </button>))}
        </div>
      )}
    </div>
  );
}

function MealDeal({ d, busy, run }: { d: Desk; busy: boolean; run: Run }) {
  const m = d.mealDeal; const applied = m.applied; const confirmed = (d.onQuote?.roots?.length ?? 0) > 0 && !d.cartId;
  return (
    <div className={'grid gap-2 rounded-xl border p-4 ' + (applied ? 'border-green-300 bg-green-50' : 'border-violet-200 bg-violet-50')}>
      <p className="flex items-center gap-2 font-semibold text-ink"><BadgePercent className="size-4" />Broadband + Digital Voice: 20% off both for 12 months</p>
      {applied ? <p className="text-green-800">Applied to both products{m.endsOn ? `, until ${new Date(m.endsOn).toLocaleDateString()}` : ''}.{applied.mode === 'adjustment' && <span className="block text-xs text-amber-800">ESM did not apply the promotion itself; the same 20% is on the lines as ESM price adjustments. {applied.note}</span>}</p>
        : <p className="text-ink-2">{m.hasBroadband && !m.hasVoice ? 'Add Digital Voice on this site to get it.' : m.hasVoice && !m.hasBroadband ? 'Add broadband on this site to get it.' : 'Applies when broadband and Digital Voice are both on this site.'}</p>}
      {m.launch && <p className="text-xs text-green-800">Also applied: Full Fibre 500 launch, 15% off the broadband{m.launch.mode === 'adjustment' ? ' (as an ESM price adjustment)' : ''}.</p>}
      <div className="flex items-center gap-1 text-xs">
        <span className="text-ink-2">Rule:</span>
        {(['exclusive', 'combinable'] as const).map((v) => (
          <button key={v} disabled={busy || confirmed} onClick={() => run('Changing the meal deal…', 'variant', { variant: v })}
            className={'rounded-full border px-2 py-0.5 ' + (m.variant === v ? 'border-violet-700 bg-violet-700 text-white' : 'border-gray-300 bg-white')}>
            {v === 'exclusive' ? 'Cannot be combined' : 'Can be combined'}</button>))}
      </div>
    </div>
  );
}

/* ------------------------------------------------------------------ 2 contract */
function Contract({ d, money, busy, run, onNext, onBack }: { d: Desk; money: (n?: number) => string; busy: boolean; run: Run; onNext: () => void; onBack: () => void }) {
  const c = d.contract;
  const [name, setName] = useState(c.contactName ?? ''); const [email, setEmail] = useState(c.contactEmail ?? ''); const [channel, setChannel] = useState<'email' | 'sms'>((c.channel as any) ?? 'email');
  const [phone, setPhone] = useState(c.contactPhone ?? '');
  const contacts = d.checkout?.contacts ?? [];
  const tone = c.status === 'Signed' ? 'bg-green-100 text-green-800' : c.status === 'Sent' ? 'bg-blue-100 text-blue-800' : c.status === 'None' ? 'bg-gray-100 text-gray-700' : 'bg-amber-100 text-amber-800';
  return (
    <div className="grid gap-4 lg:grid-cols-[1fr_380px]">
      <div className="grid content-start gap-4">
        <Box icon={FileSignature} title="Contract" note="Sent as soon as the commercials are settled. Valid 24 hours (can be sent again). The signed contract is kept with the quote.">
          <div className="flex flex-wrap items-center gap-2"><span className={'rounded-full px-2 py-0.5 text-xs font-medium ' + tone}>{c.status === 'None' ? 'Not sent' : c.status}</span>
            {c.validUntil && c.status === 'Sent' && <span className="text-xs text-ink-2">valid until {new Date(c.validUntil).toLocaleString()}</span>}
            {c.signedAt && <span className="text-xs text-ink-2">signed {new Date(c.signedAt).toLocaleString()}</span>}
            {c.id && <span className="font-mono text-xs text-ink-2">{c.id}</span>}</div>
          {c.status === 'Out of date' && <p className="text-amber-800">The basket changed after the contract was sent. Send a new contract.</p>}
          {c.status !== 'Signed' && (
            <div className="grid gap-2">
              {contacts.length > 0 && <label className="grid gap-1 text-xs text-ink-2">Choose the contact who signs
                <select className="rounded border border-gray-300 px-2 py-1.5 text-sm text-ink" value="" onChange={(e) => { const x = contacts.find((k) => k.id === e.target.value); if (x) { setName(x.name); setEmail(x.email ?? ''); setPhone(x.phone ?? ''); } }}>
                  <option value="">{contacts.length} contact{contacts.length === 1 ? '' : 's'} on the account…</option>{contacts.map((k) => <option key={k.id} value={k.id}>{k.name}{k.title ? `, ${k.title}` : ''}</option>)}</select></label>}
              <div className="grid gap-2 sm:grid-cols-[1fr_1fr_1fr_auto] sm:items-end">
                <label className="grid gap-1 text-xs text-ink-2">Contact who signs<input className="rounded border border-gray-300 px-2 py-1.5 text-sm text-ink" value={name} onChange={(e) => setName(e.target.value)} placeholder="Name" /></label>
                <label className="grid gap-1 text-xs text-ink-2">Email<input className="rounded border border-gray-300 px-2 py-1.5 text-sm text-ink" value={email} onChange={(e) => setEmail(e.target.value)} /></label>
                <label className="grid gap-1 text-xs text-ink-2">Mobile {channel === 'sms' ? '(required for SMS)' : '(optional)'}<input className="rounded border border-gray-300 px-2 py-1.5 text-sm text-ink" value={phone} onChange={(e) => setPhone(e.target.value)} /></label>
                <select className="rounded border border-gray-300 px-2 py-1.5" value={channel} onChange={(e) => setChannel(e.target.value as any)}><option value="email">Send by email</option><option value="sms">Send by SMS</option></select>
              </div>
              <button className={btn.brand + ' w-fit'} disabled={busy} onClick={() => run('Creating the pre-contract and sending it…', 'contract', { contactName: name, contactEmail: email, contactPhone: phone || undefined, channel })}><Send className="size-4" />{c.status === 'None' ? 'Send contract' : 'Send again'}</button>
            </div>
          )}
          {c.documentUrl && c.status !== 'Superseded' && <a className="flex w-fit items-center gap-1.5 text-xs text-violet-700 underline" href={c.documentUrl} target="_blank" rel="noreferrer"><FileSignature className="size-3.5" />Pre-contract document (PDF, stored on the quote)</a>}
          {c.status === 'Sent' && <p className="text-xs text-ink-2">Sent by {c.channel === 'sms' ? `SMS to ${c.contactPhone}` : `email to ${c.contactEmail}`}. The customer views, downloads and signs it.</p>}
          {c.status === 'Sent' && <button className={btn.neutral + ' w-fit'} disabled={busy} onClick={() => run('Recording the signature…', 'sign')}><FileSignature className="size-4" />Customer signed (simulated e-signature)</button>}
          {c.status === 'Signed' && <button className={btn.brand + ' w-fit'} onClick={onNext}>Next: configure<ChevronRight className="size-4" /></button>}
          {(c.history?.length ?? 0) > 0 && <details className="text-xs text-ink-2"><summary className="cursor-pointer">Earlier contracts ({c.history!.length})</summary>
            <ul className="mt-1 grid gap-0.5">{c.history!.map((h, i) => <li key={i}>{h.id}: {h.status}, sent {h.sentAt ? new Date(h.sentAt).toLocaleString() : '—'}{h.signedAt ? `, signed ${new Date(h.signedAt).toLocaleString()}` : ''}</li>)}</ul></details>}
        </Box>
      </div>
      <div className="grid content-start gap-3 rounded-xl border border-gray-200 bg-white p-4">
        <h3 className="font-semibold text-ink">What the contract shows</h3>
        <p className="text-xs text-ink-2">Order reference <span className="font-mono">{d.masterRef}</span>{d.crd ? ` · activation ${new Date(d.crd).toLocaleDateString()}` : ''}</p>
        <Lines ls={c.status !== 'None' && c.lines ? c.lines : d.onQuote?.roots ?? []} money={money} />
        <Totals ls={d.onQuote} money={money} />
        {d.mealDeal.applied && <p className="text-xs text-green-800">Meal deal: 20% off both products for 12 months{d.mealDeal.endsOn ? `, until ${new Date(d.mealDeal.endsOn).toLocaleDateString()}` : ''}.</p>}
        <button className={btn.neutral + ' w-fit'} onClick={onBack}>Back to the commercials</button>
      </div>
    </div>
  );
}

/* ------------------------------------------------------------------ 3 configure */
const FIELDS: { key: string; label: string; family: 'bb' | 'dv'; options?: string[]; optional?: boolean }[] = [
  { key: 'siteContact', label: 'Site contact', family: 'bb' }, { key: 'sitePhone', label: 'Site contact phone', family: 'bb' },
  { key: 'hubDelivery', label: 'Hub delivery address', family: 'bb' }, { key: 'accessInfo', label: 'Hazards and site access', family: 'bb' },
  { key: 'expertSetup', label: 'Expert Setup appointment (if ordered)', family: 'bb', optional: true },
  { key: 'numberChoice', label: 'Number', family: 'dv', options: ['Keep my number', 'New number'] }, { key: 'donor', label: 'Current provider (to keep the number)', family: 'dv', optional: true },
  { key: 'areaCode', label: 'Area code', family: 'dv' }, { key: 'directory', label: 'Directory listing', family: 'dv', options: ['Listed', 'Ex-directory'] },
  { key: 'emergencyAddress', label: 'Emergency services address', family: 'dv' } ];
function Configure({ d, busy, run, onNext }: { d: Desk; busy: boolean; run: Run; onNext: () => void }) {
  const [cfg, setCfg] = useState<Record<string, string>>((d.config as Record<string, string>) ?? {});
  const names = (d.onQuote?.roots ?? []).map((r) => r.name);
  const hasBB = names.some((n) => /Fibre/.test(n)), hasDV = names.some((n) => /Digital Voice/.test(n));
  const missing = d.blockers.filter((b) => b.startsWith('Missing'));
  return (
    <div className="grid gap-4">
      <p className="text-ink-2">Details that do not change the price. They can be captured now or later, and are needed before the order is submitted.</p>
      <div className="grid gap-4 md:grid-cols-2">
        {([['bb', 'Broadband', hasBB, Wifi], ['dv', 'Digital Voice', hasDV, Phone]] as const).filter((x) => x[2]).map(([fam, title, , Icon]) => (
          <Box key={fam} icon={Icon} title={title}>
            <div className="grid gap-2">
              {FIELDS.filter((f) => f.family === fam).map((f) => (
                <label key={f.key} className="grid gap-1 text-xs text-ink-2">{f.label}{f.optional ? ' (optional)' : ''}
                  {f.options ? <select className="rounded border border-gray-300 px-2 py-1.5 text-sm text-ink" value={cfg[f.key] ?? ''} onChange={(e) => setCfg({ ...cfg, [f.key]: e.target.value })}><option value="">Choose…</option>{f.options.map((o) => <option key={o}>{o}</option>)}</select>
                    : <input className="rounded border border-gray-300 px-2 py-1.5 text-sm text-ink" value={cfg[f.key] ?? ''} onChange={(e) => setCfg({ ...cfg, [f.key]: e.target.value })} />}
                </label>))}
            </div>
          </Box>))}
      </div>
      <div className="flex flex-wrap items-center gap-2">
        <button className={btn.brand} disabled={busy} onClick={() => run('Saving the details…', 'config', { config: cfg })}>Save details</button>
        <button className={btn.neutral} onClick={onNext}>Next: checkout<ChevronRight className="size-4" /></button>
        {missing.length > 0 ? <span className="text-xs text-amber-800">{missing.length} still needed before submit</span> : <span className="flex items-center gap-1 text-xs text-green-700"><CheckCircle2 className="size-3.5" />All details captured</span>}
      </div>
    </div>
  );
}

/* ------------------------------------------------------------------ 4 submit */
function Submit({ d, money, onOrders, onStep }: { d: Desk; money: (n?: number) => string; onOrders?: () => void; onStep: (s: Step) => void }) {
  const ok = d.blockers.length === 0;
  return (
    <div className="grid gap-3 rounded-xl border border-gray-200 bg-white p-4">
      <h3 className="font-semibold text-ink">{ok ? 'Ready to order' : 'Before the order can be submitted'}</h3>
      {ok ? <p className="text-ink-2">The contract is signed and matches the basket, and every detail is captured. One order reference ({d.masterRef}) with a sub-order per product.</p> : (
        <ul className="grid gap-1">{d.blockers.map((b) => (
          <li key={b} className="flex items-center gap-2"><AlertTriangle className="size-4 text-amber-600" /><span>{b}</span>
            <button className="text-xs text-violet-700 underline" onClick={() => onStep(b.startsWith('Missing') ? 'configure' : b.startsWith('Checkout') || b.startsWith('Credit') ? 'checkout' : b.includes('contract') || b.includes('sign') ? 'contract' : 'commercials')}>Go there</button></li>))}</ul>)}
      {d.checkout?.orders && <OrderRefs d={d} />}
      <Totals ls={d.onQuote} money={money} />
      <button className={btn.brand + ' w-fit'} disabled={!ok} onClick={onOrders}>Create and submit the orders</button>
      {!ok && <p className="text-xs text-ink-2">The order is held until the contract is signed, the details are complete, credit is approved and the appointments and billing are set up.</p>}
    </div>
  );
}

/* ------------------------------------------------------------------ shared bits */
function Box({ icon: Icon, title, note, children }: { icon: any; title: string; note?: string; children?: React.ReactNode }) {
  return (
    <div className="grid gap-3 rounded-xl border border-gray-200 bg-white p-4">
      <div><h3 className="flex items-center gap-2 font-semibold text-ink"><Icon className="size-4 text-violet-700" />{title}</h3>{note && <p className="text-xs text-ink-2">{note}</p>}</div>
      {children}
    </div>
  );
}
function Chip({ ok, text }: { ok: boolean; text: string }) {
  return <span className={'inline-flex items-center gap-1 rounded-full px-2 py-0.5 ' + (ok ? 'bg-green-100 text-green-800' : 'bg-gray-100 text-gray-600')}>{ok ? <Check className="size-3" /> : <Ban className="size-3" />}{text}</span>;
}
function Price({ l, money, small }: { l: DeskLine; money: (n?: number) => string; small?: boolean }) {
  const off = l.monthlyList != null && l.monthly != null && Number(l.monthly) < Number(l.monthlyList) - 0.005;
  return (
    <span className={(small ? 'text-xs ' : 'text-sm ') + 'tabular-nums'}>
      {off && <span className="mr-1 text-ink-2 line-through">{money(l.monthlyList)}</span>}
      {l.monthly ? <>{money(l.monthly)}<span className="text-ink-2">/m</span></> : null}
      {l.oneTime ? <span className="ml-1">{money(l.oneTime)}<span className="text-ink-2"> one-time</span></span> : null}
      {!l.monthly && !l.oneTime && <span className="text-ink-2">included</span>}
    </span>);
}
function Lines({ ls, money }: { ls: DeskLine[]; money: (n?: number) => string }) {
  return (
    <ul className="grid gap-2">
      {ls.map((r) => (
        <li key={r.id} className="grid gap-0.5">
          <span className="flex justify-between gap-2"><span className="font-medium">{r.name}</span><Price l={r} money={money} /></span>
          {(r.children ?? []).map((k) => <span key={k.id} className="flex justify-between gap-2 pl-3 text-xs text-ink-2"><span>{k.name}{(k.quantity ?? 1) > 1 ? ` × ${k.quantity}` : ''}</span><Price l={k} money={money} small /></span>)}
        </li>))}
    </ul>);
}
function Totals({ ls, money }: { ls?: { monthly: number; oneTime: number; monthlyList?: number } | null; money: (n?: number) => string }) {
  if (!ls) return null;
  const saving = ls.monthlyList != null ? Number(ls.monthlyList) - Number(ls.monthly) : 0;
  return (
    <div className="grid gap-0.5 border-t border-gray-200 pt-2">
      <span className="flex justify-between font-semibold"><span>Monthly</span><span className="tabular-nums">{money(ls.monthly)}</span></span>
      <span className="flex justify-between text-ink-2"><span>One-time</span><span className="tabular-nums">{money(ls.oneTime)}</span></span>
      {saving > 0.005 && <span className="flex justify-between text-xs text-green-700"><span>Saving a month</span><span className="tabular-nums">{money(saving)}</span></span>}
    </div>);
}

/* ------------------------------------------------------------------ 4 checkout (simulated BT services) */
function Checkout({ d, busy, run, onNext }: { d: Desk; busy: boolean; run: Run; onNext: () => void }) {
  const c = d.checkout;
  const site = d.sites.find((s) => s.id === d.siteId);
  const siteAddr = [site?.street, site?.city, site?.postcode].filter(Boolean).join(', ');
  const roots = d.onQuote?.roots ?? [];
  const [delivery, setDelivery] = useState<Record<string, string>>(c?.delivery ?? {});
  const [bill, setBill] = useState({ address: c?.billing?.address ?? siteAddr, method: c?.billing?.method ?? 'Direct Debit', ddBy: c?.billing?.ddBy ?? 'customer' });
  const [dir, setDir] = useState({ name: c?.director?.name ?? '', dob: c?.director?.dob ?? '' });
  const [slot, setSlot] = useState<Record<string, string>>({});
  useEffect(() => { setDelivery(c?.delivery ?? {}); }, [c?.delivery]);
  if (!c) return <p className="text-ink-2">Confirm the basket first.</p>;
  const ap = c.appointments ?? {};
  const credit = c.credit;
  const creditTone = credit?.status === 'Approved' ? 'bg-green-100 text-green-800' : credit?.status === 'Referred' ? 'bg-amber-100 text-amber-800' : 'bg-red-100 text-red-800';
  const pending = d.blockers.filter((b) => b.startsWith('Checkout') || b.startsWith('Credit'));
  const input = 'rounded border border-gray-300 px-2 py-1.5 text-sm text-ink';
  const appt = (kind: 'openreach' | 'expert', label: string) => (
    <div className="grid gap-1">
      <div className="text-xs font-medium text-ink">{label}</div>
      {ap[kind] ? <p className="flex items-center gap-1.5 text-sm text-green-800"><CheckCircle2 className="size-4" />{ap[kind].slot} <span className="font-mono text-xs text-ink-2">{ap[kind].ref}</span></p> : null}
      <div className="flex flex-wrap items-center gap-2">
        <select className={input} value={slot[kind] ?? ''} onChange={(e) => setSlot({ ...slot, [kind]: e.target.value })}><option value="">{ap[kind] ? 'Change the slot…' : 'Choose a slot…'}</option>{c.slots.map((x) => <option key={x}>{x}</option>)}</select>
        <button className={btn.neutral} disabled={busy || !slot[kind]} onClick={() => run('Booking the appointment…', 'book', { kind, slot: slot[kind] })}>Book</button>
      </div>
    </div>);
  return (
    <div className="grid gap-4 lg:grid-cols-[1fr_380px]">
      <div className="grid content-start gap-4">
        <Box icon={MapPin} title="Delivery" note="One delivery address for all products by default; a product can go to a different address.">
          {roots.map((r) => {
            const v = delivery[r.id] ?? 'site';
            return (
              <div key={r.id} className="grid gap-1 sm:grid-cols-[200px_1fr] sm:items-center">
                <span className="text-sm text-ink">{r.name}</span>
                <div className="flex flex-wrap gap-2">
                  <select className={input} value={v === 'site' ? 'site' : 'other'} onChange={(e) => setDelivery({ ...delivery, [r.id]: e.target.value === 'site' ? 'site' : '' })}><option value="site">Site address ({siteAddr})</option><option value="other">A different address</option></select>
                  {v !== 'site' && <input className={input + ' min-w-64 flex-1'} placeholder="Delivery address" value={v} onChange={(e) => setDelivery({ ...delivery, [r.id]: e.target.value })} />}
                </div>
              </div>);
          })}
          <button className={btn.neutral + ' w-fit'} disabled={busy} onClick={() => run('Saving delivery…', 'checkout', { delivery })}>Save delivery</button>
        </Box>
        <Box icon={Wrench} title="Appointments" note="From the booking service (simulated in this phase), starting from the activation date.">
          {c.needs.openreach ? appt('openreach', 'Openreach installation') : <p className="text-ink-2">No installation needed.</p>}
          {c.needs.expert && appt('expert', 'Expert Setup')}
        </Box>
        <Box icon={Building2} title="Billing" note="Set up once for the basket. Direct Debit can be set up by the customer (link by email) or by the agent; no bank details are kept here.">
          <div className="grid gap-2 sm:grid-cols-[1fr_auto_auto] sm:items-end">
            <label className="grid gap-1 text-xs text-ink-2">Billing address<input className={input} value={bill.address} onChange={(e) => setBill({ ...bill, address: e.target.value })} /></label>
            <label className="grid gap-1 text-xs text-ink-2">Payment<select className={input} value={bill.method} onChange={(e) => setBill({ ...bill, method: e.target.value })}><option>Direct Debit</option><option>Invoice</option></select></label>
            {bill.method === 'Direct Debit' && <label className="grid gap-1 text-xs text-ink-2">Set up by<select className={input} value={bill.ddBy} onChange={(e) => setBill({ ...bill, ddBy: e.target.value })}><option value="customer">The customer</option><option value="agent">The agent, now</option></select></label>}
          </div>
          {c.billing?.ddStatus && <p className="text-xs text-green-800">{c.billing.ddStatus}</p>}
          <button className={btn.neutral + ' w-fit'} disabled={busy || !bill.address} onClick={() => run('Saving billing…', 'checkout', { billing: { ...bill, ddStatus: c.billing?.ddBy === bill.ddBy && c.billing?.method === bill.method ? c.billing?.ddStatus : null } })}>Save billing</button>
        </Box>
        <Box icon={BadgePercent} title="Credit check" note="One check for the basket (simulated). A referral goes to the credit referral team; a decline cancels the whole order.">
          <div className="grid gap-2 sm:grid-cols-[1fr_180px_auto] sm:items-end">
            <label className="grid gap-1 text-xs text-ink-2">Director or proprietor<input className={input} value={dir.name} onChange={(e) => setDir({ ...dir, name: e.target.value })} /></label>
            <label className="grid gap-1 text-xs text-ink-2">Date of birth<input type="date" className={input} value={dir.dob} onChange={(e) => setDir({ ...dir, dob: e.target.value })} /></label>
            <button className={btn.brand} disabled={busy || !dir.name || !dir.dob} onClick={async () => { await run('Saving director details…', 'checkout', { director: dir }); await run('Running the credit check…', 'credit'); }}>Run credit check</button>
          </div>
          {credit && <p className="flex flex-wrap items-center gap-2"><span className={'rounded-full px-2 py-0.5 text-xs font-medium ' + creditTone}>{credit.status}</span><span className="text-ink-2">{credit.note}</span><span className="font-mono text-xs text-ink-2">{credit.ref}</span></p>}
          {c.opportunityClosed && <p className="text-xs text-green-800">Opportunity closed won (credit approved and contract signed).</p>}
        </Box>
      </div>
      <div className="grid content-start gap-3 rounded-xl border border-gray-200 bg-white p-4">
        <h3 className="font-semibold text-ink">{pending.length ? 'Still to do at checkout' : 'Checkout complete'}</h3>
        {pending.length ? <ul className="grid gap-1">{pending.map((b) => <li key={b} className="flex items-center gap-2 text-sm"><AlertTriangle className="size-4 text-amber-600" />{b.replace('Checkout: ', '')}</li>)}</ul> : <p className="flex items-center gap-2 text-green-800"><Check className="size-4" />Appointments, billing and credit are done.</p>}
        {c.offers.length > 0 && <div className="grid gap-1"><div className="text-xs font-medium text-ink">Offers on the basket</div>{c.offers.map((o) => <Chip key={o.code} ok={o.valid} text={`${o.name}: ${o.valid ? 'still valid' : 'no longer valid'}`} />)}</div>}
        <Messages d={d} />
        <button className={btn.brand + ' w-fit'} onClick={onNext}>Next: submit<ChevronRight className="size-4" /></button>
      </div>
    </div>
  );
}
function Messages({ d }: { d: Desk }) {
  const k = [...(d.checkout?.kcis ?? [])].reverse();
  if (!k.length) return null;
  return (
    <div className="grid gap-1"><div className="text-xs font-medium text-ink">Messages to the customer and the team</div>
      <ul className="grid gap-1">{k.map((m, i) => <li key={i} className="text-xs text-ink-2"><span className="mr-1 rounded bg-gray-100 px-1 text-gray-700">{m.channel}</span>{m.text} <span className="text-gray-400">{new Date(m.at).toLocaleString()}</span></li>)}</ul></div>);
}
function OrderRefs({ d }: { d: Desk }) {
  const o = d.checkout!.orders;
  return (
    <div className="grid gap-2 rounded-lg bg-gray-50 p-3 text-xs">
      <div className="font-medium text-ink">Order references</div>
      <div>Master order reference <span className="font-mono">{d.masterRef}</span>; each product's order refers to it:</div>
      <ul className="grid gap-0.5">{o.productRefs.map((r) => <li key={r.ref}><span className="font-mono">{r.ref}</span> {r.product}</li>)}</ul>
      {o.orders.length > 0 && <div className="text-ink-2">Orders: {o.orders.map((x) => `${x.number} (${x.primary ? 'master' : 'sub-order'}, ${x.status})`).join(' · ')}</div>}
      {o.kcis.length > 0 && <div className="grid gap-0.5"><div className="font-medium text-ink">Customer updates (KCIs)</div>{o.kcis.map((m, i) => <div key={i} className="text-ink-2"><b>{m.type}:</b> {m.text}</div>)}</div>}
      <Messages d={d} />
    </div>);
}
