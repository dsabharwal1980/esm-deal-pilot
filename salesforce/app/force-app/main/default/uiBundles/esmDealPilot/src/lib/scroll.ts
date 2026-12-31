/** The nearest ancestor that scrolls (the middle panel on a wide screen), or null for the page. */
function scroller(el: HTMLElement): HTMLElement | null {
  for (let p = el.parentElement; p; p = p.parentElement) {
    const o = getComputedStyle(p).overflowY;
    if ((o === 'auto' || o === 'scroll') && p.scrollHeight > p.clientHeight) return p;
  }
  return null;
}
/**
 * Scrolls just enough to show the whole element (a prepared change with its Apply button), keeping what is above it in view when it fits.
 * The target is absolute, so asking again (while a scroll is still moving) lands in the same place.
 */
export function showWhole(el: HTMLElement | null) {
  if (!el) return;
  const box = scroller(el), r = el.getBoundingClientRect();
  const top = box ? box.getBoundingClientRect().top : 0, height = box ? box.clientHeight : window.innerHeight;
  const relTop = r.top - top, relBottom = r.bottom - top;
  if (relTop >= 0 && relBottom <= height) return;
  const delta = r.height + 16 <= height ? relBottom - height + 16 : relTop - 16;
  if (box) box.scrollTo({ top: Math.max(0, box.scrollTop + delta), behavior: 'smooth' });
  else window.scrollTo({ top: Math.max(0, window.scrollY + delta), behavior: 'smooth' });
}
