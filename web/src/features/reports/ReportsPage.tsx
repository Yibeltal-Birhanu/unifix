import { useInfiniteQuery, useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import {
  AlertTriangleIcon,
  ChevronRightIcon,
  SearchIcon,
  StarIcon,
} from '@/components/icons'
import { PriorityBadge, StatusBadge } from '@/components/ui/Badge'
import { Button } from '@/components/ui/Button'
import { Card } from '@/components/ui/Card'
import { PageHeader } from '@/components/ui/PageHeader'
import { TableRowsSkeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { api } from '@/lib/api'
import { cn } from '@/lib/cn'
import { formatDate, formatNumber } from '@/lib/format'
import { table } from '@/lib/styles'
import { ReportFilters } from './ReportFilters'
import { useReportFilters } from './useReportFilters'

const COLUMNS = [
  'Reference',
  'Title',
  'Location',
  'Category',
  'Priority',
  'Status',
  'Student verification',
  'Assignee',
  'Submitted',
  'Due',
] as const

function ReportTableHead() {
  return (
    <thead className={table.head}>
      <tr>
        {COLUMNS.map((column) => (
          <th key={column} scope="col" className={table.th}>
            {column}
          </th>
        ))}
      </tr>
    </thead>
  )
}

export function ReportsPage() {
  const { filters, searchText, setSearchText, update, reset, activeCount } = useReportFilters()

  const buildingsQuery = useQuery({
    queryKey: ['buildings'],
    queryFn: () => api.listBuildings(),
    staleTime: 5 * 60_000,
  })

  const categoriesQuery = useQuery({
    queryKey: ['categories'],
    queryFn: () => api.listCategories(),
    staleTime: 5 * 60_000,
  })

  const reportsQuery = useInfiniteQuery({
    queryKey: [
      'reports',
      'queue',
      filters.status,
      filters.buildingId,
      filters.categoryId,
      filters.priority,
      filters.q,
      filters.overdue,
    ],
    queryFn: ({ pageParam }) =>
      api.listReports({
        limit: 25,
        cursor: pageParam,
        status: filters.status,
        buildingId: filters.buildingId || null,
        categoryId: filters.categoryId || null,
        priority: filters.priority,
        q: filters.q || null,
        overdue: filters.overdue,
      }),
    initialPageParam: null as string | null,
    getNextPageParam: (lastPage) => lastPage.nextCursor ?? undefined,
  })

  const rows = reportsQuery.data?.pages.flatMap((page) => page.items) ?? []
  const total = reportsQuery.data?.pages[0]?.total ?? rows.length

  return (
    <div className="space-y-6">
      <PageHeader
        title="Reports"
        description="Every maintenance report in the university, newest first."
      />

      <ReportFilters
        filters={filters}
        searchText={searchText}
        activeCount={activeCount}
        buildings={buildingsQuery.data ?? []}
        buildingsLoading={buildingsQuery.isPending}
        categories={categoriesQuery.data ?? []}
        categoriesLoading={categoriesQuery.isPending}
        onSearchChange={setSearchText}
        onChange={update}
        onReset={reset}
      />

      {reportsQuery.isPending ? (
        <div className={table.wrapper}>
          <table className={cn(table.table, 'min-w-[1080px]')}>
            <ReportTableHead />
            <tbody className={table.tbody}>
              <TableRowsSkeleton rows={10} columns={COLUMNS.length} />
            </tbody>
          </table>
        </div>
      ) : null}

      {reportsQuery.isError ? (
        <Card>
          <ErrorState
            title="Could not load reports"
            message={reportsQuery.error.message}
            onRetry={() => {
              void reportsQuery.refetch()
            }}
          />
        </Card>
      ) : null}

      {reportsQuery.isSuccess && rows.length === 0 ? (
        <Card>
          <EmptyState
            title="No reports match these filters"
            description={
              activeCount > 0
                ? 'Try a different status, building or search term.'
                : 'New submissions from students will appear here as soon as they are filed.'
            }
            icon={<SearchIcon className="h-6 w-6" />}
            action={
              activeCount > 0 ? (
                <Button variant="secondary" size="sm" onClick={reset}>
                  Clear filters
                </Button>
              ) : undefined
            }
          />
        </Card>
      ) : null}

      {reportsQuery.isSuccess && rows.length > 0 ? (
        <Card className="overflow-hidden">
          <div className="scroll-slim max-h-[62vh] overflow-auto">
            <table className={cn(table.table, 'min-w-[1080px]')}>
              <caption className="sr-only">
                Report queue, newest first. Select a reference to open a report.
              </caption>
              <ReportTableHead />
              <tbody className={table.tbody}>
                {rows.map((report) => (
                  <tr key={report.id} className={cn('group', table.tr)}>
                    <td className={cn(table.td, 'whitespace-nowrap')}>
                      <Link
                        to={`/reports/${report.id}`}
                        className="inline-flex items-center gap-1 font-medium text-primary hover:underline"
                      >
                        {report.referenceNumber}
                        <ChevronRightIcon className="h-3.5 w-3.5 opacity-0 transition-opacity group-hover:opacity-100" />
                      </Link>
                    </td>
                    <td className={cn(table.td, 'max-w-[20rem]')}>
                      <Link
                        to={`/reports/${report.id}`}
                        className="block truncate text-slate-900 hover:text-primary"
                        title={report.title}
                      >
                        {report.title}
                      </Link>
                    </td>
                    <td className={table.td}>
                      <span className="block whitespace-nowrap text-slate-900">
                        {report.location?.name ?? '—'}
                      </span>
                      <span className="block text-xs text-slate-500">
                        {typeof report.location?.building === 'string'
                          ? report.location.building
                          : (report.location?.building?.name ?? '—')}
                      </span>
                    </td>
                    <td className={cn(table.td, 'whitespace-nowrap')}>
                      {report.category?.name ?? '—'}
                    </td>
                    <td className={table.td}>
                      <PriorityBadge priority={report.priority} />
                    </td>
                    <td className={table.td}>
                      <StatusBadge status={report.status} />
                    </td>
                    <td className={cn(table.td, 'whitespace-nowrap')}>
                      {report.feedbackRating != null ? (
                        <span className="inline-flex items-center gap-1 rounded-full bg-green-50 px-2.5 py-1 text-xs font-medium text-green-700 ring-1 ring-green-200 ring-inset tabular-nums">
                          <StarIcon filled className="h-3.5 w-3.5 text-amber-500" />
                          {report.feedbackRating}/5 · Verified
                        </span>
                      ) : report.hasFeedback ? (
                        <span className="inline-flex items-center rounded-full bg-green-50 px-2.5 py-1 text-xs font-medium text-green-700 ring-1 ring-green-200 ring-inset">
                          Verified
                        </span>
                      ) : report.status === 'Resolved' ? (
                        <span className="inline-flex items-center rounded-full bg-amber-50 px-2.5 py-1 text-xs font-medium text-amber-800 ring-1 ring-amber-200 ring-inset">
                          Awaiting
                        </span>
                      ) : (
                        <span className="text-slate-400">—</span>
                      )}
                    </td>
                    <td className={cn(table.td, 'whitespace-nowrap')}>
                      {report.assignee ? (
                        report.assignee.fullName
                      ) : (
                        <span className="text-slate-500">Unassigned</span>
                      )}
                    </td>
                    <td className={cn(table.td, 'whitespace-nowrap text-slate-500')}>
                      {formatDate(report.submittedAt)}
                    </td>
                    <td className={cn(table.td, 'whitespace-nowrap')}>
                      <span
                        className={cn(
                          'inline-flex items-center gap-1',
                          report.isOverdue ? 'font-medium text-red-600' : 'text-slate-600',
                        )}
                      >
                        {report.isOverdue ? (
                          <AlertTriangleIcon className="h-3.5 w-3.5" aria-hidden="true" />
                        ) : null}
                        {formatDate(report.dueAt)}
                        {report.isOverdue ? <span className="sr-only">(overdue)</span> : null}
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          <div className="flex flex-wrap items-center justify-between gap-3 border-t border-line bg-slate-50/60 px-5 py-3">
            <p className="text-xs text-slate-500" aria-live="polite">
              Showing {formatNumber(rows.length)} of {formatNumber(total)} reports
            </p>
            <div className="flex items-center gap-3">
              {reportsQuery.isFetchNextPageError ? (
                <span className="text-xs text-red-600">Could not load more reports.</span>
              ) : null}
              {reportsQuery.hasNextPage ? (
                <Button
                  variant="secondary"
                  size="sm"
                  loading={reportsQuery.isFetchingNextPage}
                  onClick={() => {
                    void reportsQuery.fetchNextPage()
                  }}
                >
                  Load more
                </Button>
              ) : (
                <span className="text-xs text-slate-500">End of list</span>
              )}
            </div>
          </div>
        </Card>
      ) : null}
    </div>
  )
}
