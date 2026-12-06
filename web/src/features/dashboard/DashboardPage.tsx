import { useMemo, type ReactNode } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import {
  AlertTriangleIcon,
  CheckCircleIcon,
  ChevronRightIcon,
  InboxIcon,
  ReportsIcon,
  StarIcon,
} from '@/components/icons'
import { PriorityBadge, StatusBadge } from '@/components/ui/Badge'
import { Card, CardHeader } from '@/components/ui/Card'
import { LinkButton } from '@/components/ui/LinkButton'
import { PageHeader } from '@/components/ui/PageHeader'
import { Skeleton, TableRowsSkeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth-context'
import { cn } from '@/lib/cn'
import { daysOverdue, formatDate, formatNumber } from '@/lib/format'
import { OPEN_STATUSES } from '@/lib/status'
import { table } from '@/lib/styles'

const KPI_TONES = {
  primary: 'bg-primary-soft text-primary',
  danger: 'bg-red-50 text-red-600',
  success: 'bg-green-50 text-green-600',
  neutral: 'bg-slate-100 text-slate-600',
} as const

type KpiTone = keyof typeof KPI_TONES

function KpiCard({
  label,
  value,
  caption,
  icon,
  tone,
}: {
  label: string
  value: string
  caption: string
  icon: ReactNode
  tone: KpiTone
}) {
  return (
    <Card className="p-5">
      <div className="flex items-start justify-between gap-3">
        <div>
          <p className="text-[11px] font-semibold tracking-[0.12em] text-slate-500 uppercase">
            {label}
          </p>
          <p className="mt-2 text-3xl font-semibold tracking-tight text-slate-900 tabular-nums">
            {value}
          </p>
        </div>
        <span className={cn('grid h-10 w-10 place-items-center rounded-lg', KPI_TONES[tone])}>
          {icon}
        </span>
      </div>
      <p className="mt-3 text-xs leading-relaxed text-slate-500">{caption}</p>
    </Card>
  )
}

function DashboardSkeleton() {
  return (
    <div className="space-y-6" aria-hidden="true">
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {Array.from({ length: 4 }, (_, index) => (
          <Card key={index} className="p-5">
            <div className="flex items-start justify-between">
              <div className="w-full space-y-3">
                <Skeleton className="h-3 w-20" />
                <Skeleton className="h-8 w-16" />
              </div>
              <Skeleton className="h-10 w-10 rounded-lg" />
            </div>
            <Skeleton className="mt-4 h-3 w-3/4" />
          </Card>
        ))}
      </div>
      <div className="grid gap-6 xl:grid-cols-3">
        <Card className="xl:col-span-2">
          <div className="border-b border-line/80 px-5 py-4">
            <Skeleton className="h-4 w-40" />
          </div>
          <div className="overflow-hidden">
            <table className={table.table}>
              <tbody>
                <TableRowsSkeleton rows={6} columns={5} />
              </tbody>
            </table>
          </div>
        </Card>
        <Card>
          <div className="border-b border-line/80 px-5 py-4">
            <Skeleton className="h-4 w-32" />
          </div>
          <div className="space-y-4 p-5">
            {Array.from({ length: 4 }, (_, index) => (
              <div key={index} className="space-y-2">
                <Skeleton className="h-4 w-full" />
                <Skeleton className="h-3 w-2/3" />
              </div>
            ))}
          </div>
        </Card>
      </div>
    </div>
  )
}

export function DashboardPage() {
  const { session } = useAuth()
  const universityName = session?.user.university?.name ?? 'your university'
  const isAdmin = session?.user.roles.includes('Admin') ?? false

  const reportsQuery = useQuery({
    queryKey: ['reports', 'dashboard'],
    queryFn: () => api.listReports({ limit: 100 }),
  })

  const overviewQuery = useQuery({
    queryKey: ['analytics', 'overview'],
    queryFn: () => api.overview(),
    enabled: isAdmin,
    staleTime: 60_000,
  })

  const reports = useMemo(() => reportsQuery.data?.items ?? [], [reportsQuery.data])

  const stats = useMemo(() => {
    const overview = overviewQuery.data
    if (isAdmin && overview) {
      return {
        submitted: overview.submittedToday,
        open: overview.open,
        overdue: overview.overdue,
        resolved: overview.resolvedThisWeek,
        satisfaction: overview.satisfaction,
        exact: true,
      }
    }
    // Students and technicians only see their own reports; the overview endpoint
    // is deliberately Admin-only, so their cards describe their visible scope.
    return {
      submitted: reportsQuery.data?.total ?? reports.length,
      open: reports.filter((report) => OPEN_STATUSES.includes(report.status)).length,
      overdue: reports.filter((report) => report.isOverdue).length,
      resolved: reports.filter((report) => report.status === 'Resolved').length,
      satisfaction: null,
      exact: false,
    }
  }, [isAdmin, overviewQuery.data, reports, reportsQuery.data?.total])

  const recent = reports.slice(0, 8)
  const isPending = reportsQuery.isPending || (isAdmin && overviewQuery.isPending)
  const isError = reportsQuery.isError || (isAdmin && overviewQuery.isError)
  const errorMessage = reportsQuery.isError
    ? reportsQuery.error.message
    : (overviewQuery.error as Error | null)?.message ?? 'Could not load dashboard figures.'
  const retryDashboard = () => {
    if (reportsQuery.isError) void reportsQuery.refetch()
    if (overviewQuery.isError) void overviewQuery.refetch()
  }
  const overdueReports = useMemo(
    () =>
      reports
        .filter((report) => report.isOverdue)
        .sort(
          (a, b) =>
            new Date(a.dueAt ?? 0).getTime() - new Date(b.dueAt ?? 0).getTime(),
        )
        .slice(0, 5),
    [reports],
  )

  return (
    <div className="space-y-6">
      <PageHeader
        title="Dashboard"
        description={`Maintenance activity across ${universityName}.`}
        actions={
          <LinkButton to="/reports">
            View report queue
            <ChevronRightIcon className="h-4 w-4" />
          </LinkButton>
        }
      />

      {isPending ? <DashboardSkeleton /> : null}

      {isError ? (
        <Card>
          <ErrorState
            title="Could not load the dashboard"
            message={errorMessage}
            onRetry={retryDashboard}
          />
        </Card>
      ) : null}

      {reportsQuery.isSuccess && (!isAdmin || overviewQuery.isSuccess) ? (
        <>
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <KpiCard
              label="Submitted"
              value={formatNumber(stats.submitted)}
              caption={stats.exact ? 'Reports submitted today.' : 'Reports visible to your role.'}
              icon={<InboxIcon className="h-5 w-5" />}
              tone="primary"
            />
            <KpiCard
              label="Open"
              value={formatNumber(stats.open)}
              caption="Still moving through the workflow."
              icon={<ReportsIcon className="h-5 w-5" />}
              tone="neutral"
            />
            <KpiCard
              label="Overdue"
              value={formatNumber(stats.overdue)}
              caption="Past the SLA due date and not closed."
              icon={<AlertTriangleIcon className="h-5 w-5" />}
              tone={stats.overdue > 0 ? 'danger' : 'neutral'}
            />
            <KpiCard
              label="Resolved"
              value={formatNumber(stats.resolved)}
              caption={stats.exact ? 'Verified in the last 7 days.' : 'Verified and closed.'}
              icon={<CheckCircleIcon className="h-5 w-5" />}
              tone="success"
            />
          </div>

          <div className="grid gap-6 xl:grid-cols-3">
            <Card className="overflow-hidden xl:col-span-2">
              <CardHeader
                title="Recent submissions"
                description="The latest reports entering the queue."
                action={
                  <Link
                    to="/reports"
                    className="rounded-md text-sm font-medium text-primary hover:text-primary-strong hover:underline"
                  >
                    View all
                  </Link>
                }
              />
              {recent.length === 0 ? (
                <EmptyState
                  title="No reports yet"
                  description="New submissions from students will appear here."
                />
              ) : (
                <div className="scroll-slim overflow-x-auto">
                  <table className={table.table}>
                    <thead className="bg-slate-50/80">
                      <tr>
                        <th scope="col" className={table.th}>
                          Reference
                        </th>
                        <th scope="col" className={table.th}>
                          Title
                        </th>
                        <th scope="col" className={table.th}>
                          Location
                        </th>
                        <th scope="col" className={table.th}>
                          Status
                        </th>
                        <th scope="col" className={table.th}>
                          Submitted
                        </th>
                      </tr>
                    </thead>
                    <tbody className={table.tbody}>
                      {recent.map((report) => (
                        <tr key={report.id} className={table.tr}>
                          <td className={cn(table.td, 'whitespace-nowrap')}>
                            <Link
                              to={`/reports/${report.id}`}
                              className="font-medium text-primary hover:underline"
                            >
                              {report.referenceNumber}
                            </Link>
                          </td>
                          <td className={cn(table.td, 'max-w-[18rem]')}>
                            <span className="block truncate text-slate-900" title={report.title}>
                              {report.title}
                            </span>
                          </td>
                          <td className={cn(table.td, 'whitespace-nowrap')}>
                            {report.location?.name ?? '—'}
                          </td>
                          <td className={table.td}>
                            <StatusBadge status={report.status} />
                          </td>
                          <td className={cn(table.td, 'whitespace-nowrap text-slate-500')}>
                            {formatDate(report.submittedAt)}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </Card>

            <div className="space-y-6">
              {stats.satisfaction ? (
                <Card className="p-5">
                  <div className="flex items-start justify-between gap-3">
                    <div>
                      <p className="text-[11px] font-semibold tracking-[0.12em] text-slate-500 uppercase">
                        Student verification rating
                      </p>
                      <p className="mt-2 flex items-baseline gap-1.5 text-3xl font-semibold tracking-tight text-slate-900 tabular-nums">
                        {stats.satisfaction.count > 0 ? stats.satisfaction.average.toFixed(1) : '—'}
                        <span className="text-base font-normal text-slate-500">/ 5</span>
                      </p>
                    </div>
                    <span className="grid h-10 w-10 place-items-center rounded-lg bg-amber-50 text-amber-500">
                      <StarIcon filled className="h-5 w-5" />
                    </span>
                  </div>
                  <p className="mt-3 text-xs leading-relaxed text-slate-500">
                    {stats.satisfaction.count === 0
                      ? 'No student ratings submitted yet.'
                      : `Based on ${formatNumber(stats.satisfaction.count)} verified student ${stats.satisfaction.count === 1 ? 'rating' : 'ratings'}.`}
                  </p>
                </Card>
              ) : null}

              <Card className="overflow-hidden">
              <CardHeader
                title="Overdue"
                description="Reports that need attention first."
                action={
                  <Link
                    to="/reports?overdue=true"
                    className="rounded-md text-sm font-medium text-primary hover:text-primary-strong hover:underline"
                  >
                    Filter
                  </Link>
                }
              />
              {overdueReports.length === 0 ? (
                <EmptyState
                  title="Nothing overdue"
                  description="Every open report is inside its SLA window."
                  icon={<CheckCircleIcon className="h-6 w-6" />}
                  className="py-12"
                />
              ) : (
                <ul className="divide-y divide-line/80">
                  {overdueReports.map((report) => {
                    const late = daysOverdue(report.dueAt)
                    return (
                      <li key={report.id} className="px-5 py-4">
                        <div className="flex items-start justify-between gap-3">
                          <div className="min-w-0">
                            <Link
                              to={`/reports/${report.id}`}
                              className="block truncate text-sm font-medium text-slate-900 hover:text-primary"
                              title={report.title}
                            >
                              {report.title}
                            </Link>
                            <p className="mt-0.5 truncate text-xs text-slate-500">
                              {report.referenceNumber} · {report.location?.name ?? '—'}
                            </p>
                          </div>
                          <PriorityBadge priority={report.priority} />
                        </div>
                        <p className="mt-2 text-xs font-medium text-red-600">
                          Due {formatDate(report.dueAt)} · {late} {late === 1 ? 'day' : 'days'} overdue
                        </p>
                      </li>
                    )
                  })}
                </ul>
              )}
            </Card>
            </div>
          </div>
        </>
      ) : null}
    </div>
  )
}
