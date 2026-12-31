import { AlertTriangle, CheckCircle2, CircleSlash, Info, RotateCcw, ShieldCheck } from 'lucide-react';
import { membersWord } from './memberWords';
import { fmtMoney } from '@/lib/currency';

type Trace = { stage?: string; step?: string; detail?: string | null; ok?: boolean; ms?: number };
type Check = { label?: string; message?: string; ok?: boolean; severity?: string; stage?: string; count?: number };

const eur = (n: unknown) => (typeof n === 'number' || (typeof n === 'string' && n !== '' && !isNaN(Number(n))))
  ? fmtMoney(Number(n)) : '';
/** "Business Postpaid PRO Plan + Device lines (group) (8 sites)" -> "the group Business Postpaid PRO Plan + Device lines (8 subscribers)" */
function where(label?: string) {
  if (!label) return '';
  const m = label.match(/^(.*?) \(group\) \((\d+) sites?\)$/);
  return m ? `the group ${m[1]} (${membersWord(m[1], Number(m[2]))})` : label.replace(/\((\d+) sites\)/, '($1 sites)');
}
const SAID: Record<string, string> = {
  'Find the offer': 'Found the offer in the catalogue',
  'Find the sites': 'Found where it goes',
  'Check the settings': 'Settings',
  'Find the promotion': 'Promotion',
  'built and priced by ESM': 'ESM built it in a working cart and priced it',
  'No ESM background job running': 'No ESM background job was running on the quote',
  'Read the plans asked for': 'Read the plans asked for and matched each to ESM\'s catalogue',
};
/** the engine's own step names, in plain words */
const plain = (step?: string) => SAID[step ?? ''] ?? String(step ?? '').replace(/^verification judge: read back against the preview$/i, 'Read the quote back and compared it with the preview').replace(/^[a-z ]*judge: /i, '').replace(/^./, (c) => c.toUpperCase());
const RISK: Record<string, string> = {
  Allow: 'You can apply it yourself.',
  Approve: 'It needs an approver before it is applied.',
  Block: 'It cannot be applied as it is.',
};

/**
 * "Why?" on a prepared change, in plain words: what was asked, how ESM worked it out, what was checked (passed or not), the money,
 * who can apply it, and what happens after Apply (the check against the quote, undo). Built from the change's own record.
 */
export default function WhyPanel({ result, extra }: { result: any; extra?: { subtitle?: string; body: string }[] }) {
  const r = result ?? {}; const s = r.summary ?? {}; const inputs = r.inputs ?? {};
  const trace: Trace[] = (r.trace ?? []).filter((t: Trace) => t.stage !== 'understand' && t.stage !== 'check after try' && t.stage !== 'decide');
  const checks: Check[] = r.checks ?? [];
  const asked = Object.entries(inputs).filter(([, v]) => v !== null && v !== '' && typeof v !== 'object').map(([k, v]) => `${k.replace(/([A-Z])/g, ' $1').toLowerCase()}: ${v}`);
  const n = Number(s.locations ?? 0);
  const each = s.recurringEach != null ? eur(s.recurringEach) : '';
  const tookMs = (r.trace ?? []).find((t: Trace) => t.stage === 'try')?.ms;
  const steps: { label: string; amount?: number }[] = s.priceSteps ?? [];
  const head = 'mb-1 text-[11px] font-semibold uppercase tracking-wide text-ink-2';
  const subs = membersWord(String(s.sitesLabel ?? '').replace(/ \(group\).*$/, ''), 2).endsWith('subscribers');
  const words = (x?: string) => { let t = String(x ?? '').replace(/Within (\d{4,})\b/, (_m, k) => `Within ${eur(Number(k)).replace(/\.00$/, '')}`); if (subs) t = t.replace(/\bsites\b/g, 'lines').replace(/\bsite\b/g, 'line').replace(/\bSites\b/g, 'Lines'); return t; };
  const listTotal = steps.reduce((a: number, p: any) => a + (Number(p.amount) || 0), 0);
  return (
    <div className="mt-2 grid gap-3 rounded-lg border border-gray-200 bg-page/60 p-3 text-xs text-ink">
      <section>
        <p className={head}>What was asked</p>
        <p>{r.label ?? r.capability}{asked.length ? ` · ${asked.join(' · ')}` : ''}</p>
        <p className="text-ink-2">Prepared {r.surface ? `in ${r.surface}` : ''}{r.caller && r.caller !== 'IDE' ? ` through ${r.caller}` : ''}{r.createdDate ? ` on ${new Date(r.createdDate).toLocaleString()}` : ''}. Nothing on the quote changes until Apply.</p>
      </section>
      {trace.length > 0 && (
        <section>
          <p className={head}>How ESM worked it out</p>
          <ol className="grid gap-1">
            {trace.map((t, i) => (
              <li key={i} className="flex gap-2"><span className="mt-0.5 inline-flex size-4 shrink-0 items-center justify-center rounded-full bg-white text-[10px] font-semibold text-ink-2 ring-1 ring-gray-200">{i + 1}</span>
                <span>{plain(t.step)}{t.detail && t.detail !== t.step ? <>: <b className="font-medium">{t.step === 'Find the sites' ? where(t.detail) : t.detail}</b></> : ''}{t.stage === 'try' && tookMs && tookMs >= 100 ? <span className="text-ink-2"> ({(tookMs / 1000).toFixed(1)} s)</span> : null}</span></li>))}
          </ol>
        </section>)}
      {checks.length > 0 && (
        <section>
          <p className={head}>What was checked</p>
          <ul className="grid gap-1">
            {checks.map((c, i) => (
              <li key={i} className="flex items-start gap-2">
                {c.ok ? <CheckCircle2 className="mt-0.5 size-3.5 shrink-0 text-green-700" /> : c.severity === 'Block' ? <CircleSlash className="mt-0.5 size-3.5 shrink-0 text-red-700" /> : <AlertTriangle className="mt-0.5 size-3.5 shrink-0 text-amber-700" />}
                <span><b className="font-medium">{words(c.label)}</b>{c.message && c.message !== c.label ? `: ${words(c.message)}` : ''}<span className="text-ink-2"> · {c.ok ? 'passed' : c.severity === 'Block' ? 'stops the change' : 'a warning to look at'}, {c.stage === 'before' ? 'checked before ESM prepared it' : 'checked on what ESM prepared'}</span></span></li>))}
          </ul>
        </section>)}
      {(s.recurringTotal != null || s.takesOff != null) && (
        <section>
          <p className={head}>The money</p>
          {n > 1 && each && <p>{each} a month each × {membersWord(s.sitesLabel?.replace(/ \(group\).*$/, ''), n)} = <b>{eur(s.recurringTotal)} a month</b>{s.oneTimeTotal ? ` · ${eur(s.oneTimeEach)} one-time each, ${eur(s.oneTimeTotal)} in total` : ''}</p>}
          {!(n > 1 && each) && s.recurringTotal != null && <p><b>{eur(s.recurringTotal)} a month</b>{s.oneTimeTotal ? ` · ${eur(s.oneTimeTotal)} one-time` : ''}</p>}
          {s.takesOff != null && <p>Takes off {eur(s.takesOff)}</p>}
          {steps.length > 0 && <p className="text-ink-2">{listTotal === 0 && Number(s.recurringEach) > 0 ? `The bundle itself lists at ${eur(0)}; the ${eur(s.recurringEach)} comes from its parts (plan, device, options), each priced by ESM.` : `Price build: ${steps.map((p: any) => `${p.label}${p.amount != null ? ` ${eur(p.amount)}` : ''}`).join(' → ')}.`} Every figure comes from ESM's pricing, with the quote's discounts and promotions included.</p>}
        </section>)}
      {r.decision && (
        <section>
          <p className={head}>Who can apply it</p>
          <p className="flex items-start gap-2"><ShieldCheck className="mt-0.5 size-3.5 shrink-0 text-brand" /><span>Risk {String(r.risk ?? '').toLowerCase() || 'not set'}: {RISK[r.decision] ?? r.decision}{r.reason ? <span className="text-ink-2"> ({r.reason.replace(/\.$/, '')})</span> : null}</span></p>
        </section>)}
      <section>
        <p className={head}>After Apply</p>
        {r.status === 'Verified' && r.readBack?.details && <p className="flex items-start gap-2"><CheckCircle2 className="mt-0.5 size-3.5 shrink-0 text-green-700" /><span>Checked on the quote: {r.readBack.details}</span></p>}
        {r.status === 'Mismatch' && <p className="flex items-start gap-2"><AlertTriangle className="mt-0.5 size-3.5 shrink-0 text-amber-700" /><span>Checked on the quote, and it differs from the preview{r.readBack?.details ? `: ${r.readBack.details}` : ''}.</span></p>}
        {r.status !== 'Verified' && r.status !== 'Mismatch' && <p className="flex items-start gap-2"><Info className="mt-0.5 size-3.5 shrink-0 text-ink-2" /><span>ESM applies exactly this, then reads the quote back to check it matches what you saw here.</span></p>}
        {r.canUndo !== false && <p className="mt-1 flex items-start gap-2"><RotateCcw className="mt-0.5 size-3.5 shrink-0 text-ink-2" /><span>{r.undoAfter ?? 'Undo stays available: ESM reverses it and the quote is back as it was.'}</span></p>}
      </section>
      {(extra ?? []).filter((x) => x.body?.trim()).length > 0 && (
        <section>
          <p className={head}>More detail</p>
          <ul className="list-disc pl-5">{(extra ?? []).flatMap((x) => x.body.split('\n').filter(Boolean)).map((l, i) => <li key={i}>{l}</li>)}</ul>
        </section>)}
    </div>
  );
}
