import { cn } from '@/lib/cn'
import { priorityMeta, statusMeta } from '@/lib/status'

const BADGE_BASE =
  'inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-xs font-medium whitespace-nowrap ring-1 ring-inset'

export function StatusBadge({ status, className }: { status: string; className?: string }) {
  const meta = statusMeta(status)
  return (
    <span className={cn(BADGE_BASE, meta.badge, className)}>
      <span className={cn('h-1.5 w-1.5 rounded-full', meta.dot)} aria-hidden="true" />
      {meta.label}
    </span>
  )
}

export function PriorityBadge({
  priority,
  className,
}: {
  priority: string
  className?: string
}) {
  const meta = priorityMeta(priority)
  return (
    <span className={cn(BADGE_BASE, meta.badge, className)}>
      <span className={cn('h-1.5 w-1.5 rounded-full', meta.dot)} aria-hidden="true" />
      {meta.label}
    </span>
  )
}

export function NeutralBadge({ children, className }: { children: string; className?: string }) {
  return (
    <span
      className={cn(
        BADGE_BASE,
        'bg-slate-100 text-slate-600 ring-slate-200',
        className,
      )}
    >
      {children}
    </span>
  )
}
