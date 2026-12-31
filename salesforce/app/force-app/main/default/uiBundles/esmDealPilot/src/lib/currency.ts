/** The org's currency (from the server), so every screen shows amounts the same way. Defaults to EUR until the app has loaded it. */
let code = 'EUR';
export function setCurrency(c?: string | null) { if (c) code = c; }
export function currencyCode() { return code; }
export function fmtMoney(n: number, opts: Intl.NumberFormatOptions = {}) { return new Intl.NumberFormat('en-IE', { style: 'currency', currency: code, ...opts }).format(n); }
export function sym() { return fmtMoney(0).replace(/[\d.,\s]/g, ''); }
