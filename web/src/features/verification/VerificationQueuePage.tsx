import { useCallback, useEffect, useState } from 'react'
import { useInfiniteQuery, useQuery } from '@tanstack/react-query'
import { Link, useSearchParams } from 'react-router-dom'
import {
  AlertTriangleIcon,
  ChevronRightIcon,
  RefreshIcon,
  SearchIcon,
} from '@/components/icons'
import { PriorityBadge } from '@/components/ui/Badge'
import { Button } from '@/components/ui/Button'
import { Card, CardBody, CardHeader } from '@/components/ui/Card'
import { Field, Select, TextInput } from '@/components/ui/Field'
import { PageHeader } from '@/components/ui/PageHeader'
import { TableRowsSkeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { api } from '@/lib/api'
import { cn } from '@/lib/cn'
import { buildingLabel, formatDate, formatNumber } from '@/lib/format'
import { PRIORITY_META } from '@/lib/status'
import { table } from '@/lib/styles'
import type { Priority } from '@/lib/types'

const PRIORITIES = Object.keys(PRIORITY_META) as Priority[]

const COLUMNS = [
  'Reference',
  'Title',
  'Location',
  'Category',
  'Priority',
  'Assignee',
  'Department',
  'Submitted',
  'Due',
] as const

type FilterKey = 'buildingId' | 'categoryId' | 'priority' | 'q'
type FilterPatch = Partial<Record<FilterKey, string | null>>

/**
 * Queue filters mirror useReportFilters (URL-backed and debounced), but only
 * expose fields supported by the dedicated verification endpoint.
 */
function useVerificationFilters() {
  const [searchParams, setSearchParams] = useSearchParams()

  const buildingId = searchParams.get('buildingId') ?? ''
  const categoryId = searchParams.get('categoryId') ?? ''
  const priority = PRIORITIES.find((value) => value === searchParams.get('priority')) ?? null
  const q = searchParams.get('q') ?? ''

  const update = useCallback(
    (patch: FilterPatch) => {
      setSearchParams(
        (previous) => {
          const next = new URLSearchParams(previous)
          for (const [key, value] of Object.entries(patch)) {
            if (value === null || value === '') next.delete(key)
            else next.set(key, value)
          }
          return next
        },
        { replace: true },
      )
    },
    [setSearchParams],
  )

  const [searchText, setSearchText] = useState(q)
  const [lastQuery, setLastQuery] = useState(q)

  if (q !== lastQuery) {
    setLastQuery(q)
    setSearchText(q)
  }

  useEffect(() => {
    if (searchText === q) return
    const timer = window.setTimeout(() => {
      update({ q: searchText.trim() || null })
    }, 300)
    return () => window.clearTimeout(timer)
  }, [searchText, q, update])

  const reset = useCallback(() => {
    setSearchText('')
    setSearchParams(new URLSearchParams(), { replace: true })
  }, [setSearchParams])

  const activeCount = [buildingId, categoryId, priority, q].filter(Boolean).length

  return { buildingId, categoryId, priority, q, searchText, setSearchText, update, reset, activeCount }
}

function QueueTableHead() {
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

export function VerificationQueuePage() {
  const filters = useVerificationFilters()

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

  const queueQuery = useInfiniteQuery({
    queryKey: [
      'verification',
      'queue',
      filters.buildingId,
      filters.categoryId,
      filters.priority,
      filters.q,
    ],
    queryFn: ({ pageParam }) =>
      api.listVerificationQueue({
        limit: 25,
        cursor: pageParam,
        buildingId: filters.buildingId || null,
        categoryId: filters.categoryId || null,
        priority: filters.priority,
        q: filters.q || null,
      }),
    initialPageParam: null as string | null,
    getNextPageParam: (lastPage) => lastPage.nextCursor ?? undefined,
  })

  // The endpoint is scoped to PendingVerification; keep the guard in case a
  // report is decided while this page is open.
  const rows = (queueQuery.data?.pages.flatMap((page) => page.items) ?? []).filter(
    (report) => report.status === 'PendingVerification',
  )
  const total = queueQuery.data?.pages[0]?.total ?? rows.length
  const refreshing = queueQuery.isFetching && !queueQuery.isPending

  return (
    <div className="space-y-6">
      <PageHeader
        title="Verification queue"
        description="Completed work submitted by technicians, waiting for an admin decision."
        actions={
          <>
            {refreshing ? <span className="text-xs text-slate-500">Refreshing…</span> : null}
            <Button
              variant="secondary"
              size="sm"
              loading={refreshing}
              disabled={queueQuery.isPending}
              onClick={() => {
                void queueQuery.refetch()
              }}
            >
              {!refreshing ? <RefreshIcon className="h-4 w-4" /> : null}
              Refresh
            </Button>
          </>
        }
      />

      <Card>
        <CardHeader
          title="Filters"
          description="Filters are stored in the URL, so this view can be bookmarked or shared."
          action={
            filters.activeCount > 0 ? (
              <Button variant="ghost" size="sm" onClick={filters.reset}>
                Clear filters
                <span className="ml-1 rounded-full bg-slate-200 px-1.5 text-[11px] font-semibold text-slate-600">
                  {filters.activeCount}
                </span>
              </Button>
            ) : null
          }
        />
        <CardBody>
          <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
            <Field
              label="Search"
              htmlFor="verification-search"
              hint="Matches reference, title and location."
            >
              <div className="relative">
                <SearchIcon className="pointer-events-none absolute top-1/2 left-3 h-4 w-4 -translate-y-1/2 text-slate-400" />
                <TextInput
                  id="verification-search"
                  type="search"
                  className="pl-9"
                  placeholder="Reference, title or room"
                  value={filters.searchText}
                  onChange={(event) => filters.setSearchText(event.target.value)}
                  autoComplete="off"
                />
              </div>
            </Field>

            <Field label="Building" htmlFor="verification-building">
              <Select
                id="verification-building"
                value={filters.buildingId}
                disabled={buildingsQuery.isPending}
                onChange={(event) => filters.update({ buildingId: event.target.value || null })}
              >
                <option value="">All buildings</option>
                {buildingsQuery.data?.map((building) => (
                  <option key={building.id} value={building.id}>
                    {building.name}
                    {building.code ? ` (${building.code})` : ''}
                  </option>
                ))}
              </Select>
            </Field>

            <Field label="Category" htmlFor="verification-category">
              <Select
                id="verification-category"
                value={filters.categoryId}
                disabled={categoriesQuery.isPending}
                onChange={(event) => filters.update({ categoryId: event.target.value || null })}
              >
                <option value="">All categories</option>
                {categoriesQuery.data?.map((category) => (
                  <option key={category.id} value={category.id}>
                    {category.name}
                  </option>
                ))}
              </Select>
            </Field>

            <Field label="Priority" htmlFor="verification-priority">
              <Select
                id="verification-priority"
                value={filters.priority ?? ''}
                onChange={(event) => filters.update({ priority: event.target.value || null })}
              >
                <option value="">All priorities</option>
                {PRIORITIES.map((priority) => (
                  <option key={priority} value={priority}>
                    {PRIORITY_META[priority].label}
                  </option>
                ))}
              </Select>
            </Field>
          </div>
        </CardBody>
      </Card>

      {queueQuery.isPending ? (
        <div className={table.wrapper}>
          <table className={cn(table.table, 'min-w-[1080px]')}>
            <QueueTableHead />
            <tbody className={table.tbody}>
              <TableRowsSkeleton rows={10} columns={COLUMNS.length} />
            </tbody>
          </table>
        </div>
      ) : null}

      {queueQuery.isError ? (
        <Card>
          <ErrorState
            title="Could not load the verification queue"
            message={queueQuery.error.message}
            onRetry={() => {
              void queueQuery.refetch()
            }}
          />
        </Card>
      ) : null}

      {queueQuery.isSuccess && rows.length === 0 ? (
        <Card>
          <EmptyState
            title="Nothing to verify"
            description={
              filters.activeCount > 0
                ? 'No awaiting-check reports match these filters. Try clearing them.'
                : 'Reports will appear here once a technician submits completed work for verification.'
            }
            icon={<SearchIcon className="h-6 w-6" />}
            action={
              filters.activeCount > 0 ? (
                <Button variant="secondary" size="sm" onClick={filters.reset}>
                  Clear filters
                </Button>
              ) : undefined
            }
          />
        </Card>
      ) : null}

      {queueQuery.isSuccess && rows.length > 0 ? (
        <Card className="overflow-hidden">
          <div className="scroll-slim max-h-[62vh] overflow-auto">
            <table className={cn(table.table, 'min-w-[1080px]')}>
              <caption className="sr-only">
                Reports awaiting verification. Select a reference to review a report.
              </caption>
              <QueueTableHead />
              <tbody className={table.tbody}>
                {rows.map((report) => (
                  <tr key={report.id} className={cn('group', table.tr)}>
                    <td className={cn(table.td, 'whitespace-nowrap')}>
                      <Link
                        to={`/verification/${report.id}?rowVersion=${encodeURIComponent(report.rowVersion ?? '')}`}
                        className="inline-flex items-center gap-1 font-medium text-primary hover:underline"
                      >
                        {report.referenceNumber}
                        <ChevronRightIcon className="h-3.5 w-3.5 opacity-0 transition-opacity group-hover:opacity-100" />
                      </Link>
                    </td>
                    <td className={cn(table.td, 'max-w-[20rem]')}>
                      <Link
                        to={`/verification/${report.id}?rowVersion=${encodeURIComponent(report.rowVersion ?? '')}`}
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
                        {buildingLabel(report.location)}
                      </span>
                    </td>
                    <td className={cn(table.td, 'whitespace-nowrap')}>
                      {report.category?.name ?? '—'}
                    </td>
                    <td className={table.td}>
                      <PriorityBadge priority={report.priority} />
                    </td>
                    <td className={cn(table.td, 'whitespace-nowrap')}>
                      {report.assignee?.fullName ?? (
                        <span className="text-slate-400">Unassigned</span>
                      )}
                    </td>
                    <td className={cn(table.td, 'whitespace-nowrap')}>
                      {report.department?.name ?? (
                        <span className="text-slate-400">Unassigned</span>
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
              Showing {formatNumber(rows.length)} of {formatNumber(total)} awaiting check
            </p>
            <div className="flex items-center gap-3">
              {queueQuery.isFetchNextPageError ? (
                <span className="text-xs text-red-600">Could not load more reports.</span>
              ) : null}
              {queueQuery.hasNextPage ? (
                <Button
                  variant="secondary"
                  size="sm"
                  loading={queueQuery.isFetchingNextPage}
                  onClick={() => {
                    void queueQuery.fetchNextPage()
                  }}
                >
                  Load more
                </Button>
              ) : (
                <span className="text-xs text-slate-400">End of list</span>
              )}
            </div>
          </div>
        </Card>
      ) : null}
    </div>
  )
}
