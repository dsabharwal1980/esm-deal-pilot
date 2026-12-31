/** Plan groups that hold subscribers (mobile lines): offers on them are counted in subscribers, not sites. */
let subGroups = new Set<string>();
export function setSubscriberGroups(names?: string[]) { subGroups = new Set((names ?? []).map((n) => n.toLowerCase())); }
/** "40 sites" or "40 subscribers", from what the line applies to (for example "Field Technicians (group)") */
export function membersWord(appliesTo: string | undefined, n: number) {
  const g = String(appliesTo ?? '').replace(/\s*\(group\)\s*$/i, '').trim().toLowerCase();
  const sub = subGroups.has(g);
  return `${n} ${sub ? (n === 1 ? 'subscriber' : 'subscribers') : (n === 1 ? 'site' : 'sites')}`;
}
/** A change's title in the right words: "… for 8 sites" becomes "… for 8 subscribers" when it is for a group of subscribers. */
export function changeTitle(a: { card?: { title?: string }; result?: unknown } | null | undefined) {
  const t = a?.card?.title ?? '';
  const g = String((a?.result as any)?.summary?.sitesLabel ?? '').match(/^(.*?) \(group\)/)?.[1];
  return g && subGroups.has(g.toLowerCase()) ? t.replace(/(\d+) sites\b/g, '$1 subscribers').replace(/\b1 site\b/g, '1 subscriber') : t;
}
let counts: { sites: number; subscribers: number } | null = null;
export function setMemberCounts(m: { sites: number; subscribers: number } | null) { counts = m ? { sites: m.sites, subscribers: m.subscribers } : null; }
export function memberCounts() { return counts; }
export function isSubscriberGroup(name?: string) { return !!name && subGroups.has(name.toLowerCase()); }
