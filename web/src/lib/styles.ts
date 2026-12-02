/** Shared class fragments so tables, inputs and focus rings stay consistent. */

export const focusRing =
  'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary/40 focus-visible:ring-offset-2 focus-visible:ring-offset-white'

export const inputBase =
  'h-10 w-full rounded-lg border border-line bg-white px-3 text-sm text-slate-900 shadow-sm transition placeholder:text-slate-400 hover:border-slate-300 focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20 disabled:cursor-not-allowed disabled:bg-slate-50 disabled:text-slate-400'

export const table = {
  wrapper:
    'scroll-slim overflow-auto rounded-card border border-line bg-white shadow-[0_1px_2px_rgba(15,23,42,0.04)]',
  table: 'w-full min-w-full border-collapse text-left text-sm',
  head: 'sticky top-0 z-10 bg-slate-50/95 backdrop-blur',
  th: 'whitespace-nowrap px-4 py-3 text-xs font-semibold tracking-wide text-slate-500 uppercase',
  tbody: 'divide-y divide-line/80',
  tr: 'transition-colors hover:bg-slate-50/80',
  td: 'px-4 py-3.5 align-middle text-slate-700',
}
