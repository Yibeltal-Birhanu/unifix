import { cn } from '@/lib/cn'
import { table } from '@/lib/styles'

export function Skeleton({ className }: { className?: string }) {
  return <div className={cn('animate-pulse rounded-md bg-slate-200/80', className)} aria-hidden="true" />
}

export function TableRowsSkeleton({
  rows = 8,
  columns = 9,
}: {
  rows?: number
  columns?: number
}) {
  return (
    <>
      {Array.from({ length: rows }, (_, rowIndex) => (
        <tr key={rowIndex} className="border-b border-line/70 last:border-0">
          {Array.from({ length: columns }, (_, columnIndex) => (
            <td key={columnIndex} className={table.td}>
              <Skeleton
                className={cn(
                  'h-4',
                  columnIndex === 0 ? 'w-24' : columnIndex === 1 ? 'w-full max-w-56' : 'w-16',
                )}
              />
            </td>
          ))}
        </tr>
      ))}
    </>
  )
}

export function CardSkeleton({ lines = 3 }: { lines?: number }) {
  return (
    <div className="space-y-3" aria-hidden="true">
      {Array.from({ length: lines }, (_, index) => (
        <Skeleton key={index} className={cn('h-4', index === lines - 1 ? 'w-2/3' : 'w-full')} />
      ))}
    </div>
  )
}
