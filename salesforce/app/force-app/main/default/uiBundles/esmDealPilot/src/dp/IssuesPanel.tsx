import { useState } from 'react';
import { AlertTriangle, CheckCheck, Eye, FileSpreadsheet, Loader2, Mail, Wand2 } from 'lucide-react';
import { nx, type PlanIssue, type PlanRow, type PlanSummary } from '@/api/nx';

/**
 * "We read the customer's document": the Quote Planning Agent's findings as cards (one per kind of issue), each with the rows it affects,
 * the suggested fix and its confidence, and the one action that settles it: apply all the fixes, or ask the customer about the rest.
 * Nothing is written to the quote; every fix can still be edited row by row below.
 */
const QUESTION: Record<string, string> = {
  'Street missing': 'Please send the street address for this site.',
  'Postcode missing': 'Please send the postcode for this site.',
  'Postcode invalid': 'The postcode does not look right; please confirm it.',
  'Service not in catalogue': 'Which of our services do you need at this site?',
  'Town missing': 'Please confirm the town for this site.',
};
const csv = (v?: string | number | null) => `"${String(v ?? '').replace(/"/g, '""')}"`;

export default function IssuesPanel({ taskId, fileName, summary, activeIssue, onShow, onChanged, disabled }: {
  taskId: string; fileName?: string; summary?: PlanSummary; activeIssue?: string; onShow: (issue?: string) => void; onChanged: (msg?: string) => void; disabled?: boolean;
}) {
  const [busy, setBusy] = useState('');
  const issues = summary?.issues ?? [];
  if (!summary || summary.extracted === 0) return null;
  const toCheck = issues.filter((i) => i.issue !== 'Duplicate row');
  const fixable = issues.reduce((n, i) => n + (i.fixable || 0), 0);
  const fix = async (i?: PlanIssue, minConfidence?: number) => {
    setBusy(i?.issue ?? 'all');
    try {
      const r = await nx.planFix(taskId, { issue: i?.issue, minConfidence });
      onChanged(`${r.fixed.toLocaleString()} suggested fix${r.fixed === 1 ? '' : 'es'} applied${i ? ` (${i.issue.toLowerCase()})` : ''}. The rows are ready to accept; you can still edit any of them.`);
    } catch (e: any) { onChanged(String(e.message ?? e)); } finally { setBusy(''); }
  };
  const ask = async (i: PlanIssue) => {
    setBusy('ask:' + i.issue);
    try {
      const p = await nx.plan({ taskId, issue: i.issue, size: 2000 });
      const rows: PlanRow[] = p.rows;
      const head = ['Row', 'Site', 'Street', 'Town', 'Postcode', 'Service asked for', 'What we need'];
      const body = rows.map((r) => [r.row, r.site, r.street, r.city, r.postcode, r.requested, QUESTION[i.issue] ?? r.note].map(csv).join(','));
      const blob = new Blob([[head.map(csv).join(','), ...body].join('\n')], { type: 'text/csv' });
      const a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = `Questions for the customer - ${i.issue}.csv`; a.click();
      const mail = `Hello,\n\nThank you for the site list. Before we can quote ${rows.length} of the sites we need a little more information (${i.issue.toLowerCase()}). ` +
        `The attached list shows each site and what we need.\n\n${rows.slice(0, 5).map((r) => `- ${r.site ?? 'Row ' + r.row}: ${QUESTION[i.issue] ?? r.note ?? ''}`).join('\n')}${rows.length > 5 ? `\n- and ${rows.length - 5} more in the attached list` : ''}\n\nKind regards`;
      try { await navigator.clipboard.writeText(mail); } catch { /* clipboard not allowed: the list is still downloaded */ }
      onChanged(`The list of ${rows.length} sites with the question for each was downloaded, and a draft email to the customer was copied. Paste it into your email with the list attached.`);
    } catch (e: any) { onChanged(String(e.message ?? e)); } finally { setBusy(''); }
  };
  return (
    <section className="grid gap-3 rounded-2xl border border-gray-200 bg-white p-4 shadow-sm">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-ink-2">Quote Planning Agent</p>
          <h2 className="text-lg font-bold text-ink">We read the customer's document</h2>
          <p className="text-sm text-ink-2">Rows that are fine pass straight through. The rest are grouped by issue, with a suggested fix where the document or the postcode tells us; nothing is guessed.</p>
        </div>
        <div className="flex gap-4 text-center">
          <div><p className="text-2xl font-bold tabular-nums text-ink">{summary.extracted.toLocaleString()}</p><p className="text-[11px] text-ink-2">rows read</p></div>
          <div><p className="text-2xl font-bold tabular-nums text-ink">{summary.newSites.toLocaleString()}</p><p className="text-[11px] text-ink-2">ready</p></div>
          <div><p className="text-2xl font-bold tabular-nums text-amber-700">{toCheck.length}</p><p className="text-[11px] text-ink-2">things to check</p></div>
        </div>
      </div>
      {summary.document?.notSiteRequest && (
        <div className="flex flex-wrap items-center gap-3 rounded-xl border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-900">
          <AlertTriangle className="size-4" /><span className="min-w-0 flex-1"><b>This document does not look like a site request.</b> {summary.document.why} Its rows are held until you confirm.</span>
          <button disabled={disabled || !!busy} onClick={async () => { setBusy('confirm'); try { await nx.planConfirm(taskId); onChanged('Confirmed as a site request: the rows are checked as usual.'); } finally { setBusy(''); } }} className="rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white">It is a site request</button>
          <button disabled={disabled || !!busy} onClick={async () => { setBusy('reject'); try { await nx.planDecideAll(taskId, 'Rejected', {}); onChanged('All rows rejected: nothing from this document will be created.'); } finally { setBusy(''); } }} className="rounded-full border border-red-300 bg-white px-3 py-1 text-xs">Reject all rows</button>
        </div>)}
      {fileName && <p className="flex items-center gap-2 text-xs text-ink-2"><FileSpreadsheet className="size-4 text-green-700" /><b className="text-ink">{fileName}</b>· {summary.extracted.toLocaleString()} rows · columns recognised by their headings</p>}
      {issues.length === 0 && <p className="rounded-lg bg-green-50 p-2 text-sm text-green-800">No issues found: every row is ready to accept.</p>}
      <div className="grid gap-2">
        {issues.map((i) => {
          const on = activeIssue === i.issue;
          const askable = i.needsCustomer || i.issue === 'Service not in catalogue' || (i.rows > i.fixable && i.issue !== 'Duplicate row');
          return (
            <div key={i.issue} className={`grid gap-2 rounded-xl border p-3 sm:grid-cols-[1fr_auto] ${on ? 'border-brand ring-2 ring-tile' : 'border-gray-200'} ${i.issue === 'Duplicate row' ? 'bg-gray-50' : 'bg-note/10'}`}>
              <div className="flex gap-2">
                <AlertTriangle className={`mt-0.5 size-4 shrink-0 ${i.fixable ? 'text-amber-600' : 'text-red-600'}`} />
                <div>
                  <p className="font-semibold text-ink">{i.rows.toLocaleString()} {i.rows === 1 ? 'row' : 'rows'}: {i.issue.toLowerCase()} <span className="ml-1 rounded-full bg-white px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wide text-ink-2 ring-1 ring-gray-200">sheet</span></p>
                  <p className="text-sm text-ink-2">{i.hint}{i.fixable ? ` · ${i.fixable.toLocaleString()} with a suggested fix${i.confidence != null ? `, ${i.confidence}% confidence on average` : ''}` : ''}{i.fixable && i.rows > i.fixable ? ` · ${i.rows - i.fixable} need a person` : ''}</p>
                </div>
              </div>
              <div className="flex flex-wrap items-center gap-2 sm:justify-end">
                <button onClick={() => onShow(on ? undefined : i.issue)} className="inline-flex items-center gap-1 rounded-full border border-gray-300 bg-white px-3 py-1 text-xs font-medium hover:border-brand"><Eye className="size-3.5" />{on ? 'Show all rows' : `See the ${i.rows.toLocaleString()} affected rows`}</button>
                {i.fixable > 0 && <button disabled={disabled || !!busy} onClick={() => fix(i)} className="inline-flex items-center gap-1 rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white disabled:opacity-50">{busy === i.issue ? <Loader2 className="size-3.5 animate-spin" /> : <Wand2 className="size-3.5" />}Apply {i.fixable.toLocaleString()} fix{i.fixable === 1 ? '' : 'es'}</button>}
                {askable && <button disabled={!!busy} onClick={() => ask(i)} className="inline-flex items-center gap-1 rounded-full border border-gray-300 bg-white px-3 py-1 text-xs font-medium disabled:opacity-50">{busy === 'ask:' + i.issue ? <Loader2 className="size-3.5 animate-spin" /> : <Mail className="size-3.5" />}Ask customer about {(i.rows - i.fixable).toLocaleString()}</button>}
              </div>
            </div>
          );
        })}
      </div>
      {fixable > 0 && (
        <div className="flex flex-wrap items-center justify-end gap-2 border-t border-gray-100 pt-3">
          <span className="text-xs text-ink-2">Suggestions at 85% confidence or more are applied; lower ones stay for you to check.</span>
          <button disabled={disabled || !!busy} onClick={() => fix(undefined, 85)} className="inline-flex items-center gap-1 rounded-full bg-brand px-4 py-1.5 text-xs font-semibold text-white disabled:opacity-50">{busy === 'all' ? <Loader2 className="size-3.5 animate-spin" /> : <CheckCheck className="size-3.5" />}Accept all suggestions</button>
        </div>
      )}
    </section>
  );
}
