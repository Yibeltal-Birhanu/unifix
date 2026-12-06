import { useState, type ReactNode } from 'react'
import { useQuery } from '@tanstack/react-query'
import {
  AlertTriangleIcon,
  AnalyticsIcon,
  CheckCircleIcon,
  ClockIcon,
  InboxIcon,
  StarIcon,
} from '@/components/icons'
import { Button } from '@/components/ui/Button'
import { Card, CardBody, CardHeader } from '@/components/ui/Card'
import { Field, Select } from '@/components/ui/Field'
import { PageHeader } from '@/components/ui/PageHeader'
import { CardSkeleton, Skeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { api, isApiError } from '@/lib/api'
import { cn } from '@/lib/cn'
import { formatNumber } from '@/lib/format'
import { table } from '@/lib/styles'
import type { AnalyticsBreakdownRow } from '@/lib/types'
import {
  ActivityTrendChart,
  BreakdownBarChart,
  SlaAndSatisfactionCard,
  StatusDonutChart,
} from './AnalyticsCharts'

type BreakdownTab = 'category' | 'building' | 'department'

const DAY_OPTIONS = [
  { value: 7, label: 'Last 7 days' },
  { value: 30, label: 'Last 30 days' },
  { value: 90, label: 'Last 90 days' },
] as const

function messageOf(error: unknown): string {
  if (isApiError(error)) return error.message
  return error instanceof Error ? error.message : 'Could not load analytics.'
}

function MetricCard({
  label,
  value,
  caption,
  icon,
  tone = 'neutral',
}: {
  label: string
  value: string
  caption: string
  icon: ReactNode
  tone?: 'primary' | 'success' | 'warning' | 'danger' | 'neutral'
}) {
  const toneClasses = {
    primary: 'bg-primary-soft text-primary',
    success: 'bg-green-50 text-green-600',
    warning: 'bg-amber-50 text-amber-500',
    danger: 'bg-red-50 text-red-600',
    neutral: 'bg-slate-100 text-slate-600',
  }[tone]

  return (
    <Card className="p-5">
      <div className="flex items-start justify-between gap-3">
        <div>
          <p className="text-[11px] font-semibold tracking-[0.12em] text-slate-500 uppercase">
            {label}
          </p>
          <p className="mt-2 text-2xl font-semibold tracking-tight text-slate-900 tabular-nums">
            {value}
          </p>
        </div>
        <span className={cn('grid h-10 w-10 shrink-0 place-items-center rounded-lg', toneClasses)}>
          {icon}
        </span>
      </div>
      <p className="mt-3 text-xs leading-relaxed text-slate-500">{caption}</p>
    </Card>
  )
}

function BreakdownTable({
  rows,
  entityLabel,
}: {
  rows: AnalyticsBreakdownRow[]
  entityLabel: string
}) {
  if (rows.length === 0) {
    return (
      <EmptyState
        title={`No ${entityLabel.toLowerCase()} data`}
        description="Adjust the time range or filters to inspect report breakdowns."
        className="py-10"
      />
    )
  }

  return (
    <div className="scroll-slim overflow-x-auto">
      <table className={table.table}>
        <thead className={table.head}>
          <tr>
            <th scope="col" className={table.th}>{entityLabel}</th>
            <th scope="col" className={table.th}>Total</th>
            <th scope="col" className={table.th}>Open</th>
            <th scope="col" className={table.th}>Resolved</th>
            <th scope="col" className={table.th}>Overdue</th>
            <th scope="col" className={table.th}>Avg resolution</th>
            <th scope="col" className={table.th}>SLA compliance</th>
          </tr>
        </thead>
        <tbody className={table.tbody}>
          {rows.map((row) => (
            <tr key={row.id ?? row.name} className={table.tr}>
              <td className={cn(table.td, 'font-medium text-slate-900')}>{row.name}</td>
              <td className={cn(table.td, 'tabular-nums')}>{formatNumber(row.total)}</td>
              <td className={cn(table.td, 'tabular-nums')}>{formatNumber(row.open)}</td>
              <td className={cn(table.td, 'tabular-nums')}>{formatNumber(row.resolved)}</td>
              <td className={cn(table.td, 'tabular-nums')}>
                <span className={row.overdue > 0 ? 'font-medium text-red-600' : 'text-slate-600'}>
                  {formatNumber(row.overdue)}
                </span>
              </td>
              <td className={cn(table.td, 'whitespace-nowrap text-slate-600 tabular-nums')}>
                {row.resolved > 0 ? `${row.averageResolutionHours.toFixed(1)} h` : '—'}
              </td>
              <td className={cn(table.td, 'min-w-[10rem]')}>
                <div className="flex items-center gap-2.5">
                  <div className="h-2 flex-1 overflow-hidden rounded-full bg-slate-100">
                    <div
                      className={cn(
                        'h-full rounded-full',
                        row.slaCompliancePercent >= 80
                          ? 'bg-emerald-500'
                          : row.slaCompliancePercent >= 50
                            ? 'bg-amber-500'
                            : 'bg-red-500',
                      )}
                      style={{ width: `${Math.min(100, Math.max(0, row.slaCompliancePercent))}%` }}
                    />
                  </div>
                  <span className="w-12 text-right text-xs font-medium text-slate-700 tabular-nums">
                    {row.resolved > 0 ? `${row.slaCompliancePercent.toFixed(0)}%` : '—'}
                  </span>
                </div>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

export function AnalyticsPage() {
  const [days, setDays] = useState(30)
  const [buildingId, setBuildingId] = useState('')
  const [categoryId, setCategoryId] = useState('')
  const [departmentId, setDepartmentId] = useState('')
  const [tab, setTab] = useState<BreakdownTab>('category')
  const [exporting, setExporting] = useState(false)
  const [exportError, setExportError] = useState<string | null>(null)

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
  const departmentsQuery = useQuery({
    queryKey: ['departments'],
    queryFn: () => api.listDepartments(),
    staleTime: 5 * 60_000,
  })

  const analyticsQuery = useQuery({
    queryKey: ['analytics', 'detailed', days, buildingId, categoryId, departmentId],
    queryFn: () =>
      api.detailedAnalytics({
        days,
        buildingId: buildingId || null,
        categoryId: categoryId || null,
        departmentId: departmentId || null,
      }),
  })

  async function handleExport() {
    setExporting(true)
    setExportError(null)
    try {
      await api.exportAnalyticsCsv({
        days,
        buildingId: buildingId || null,
        categoryId: categoryId || null,
        departmentId: departmentId || null,
      })
    } catch (error) {
      setExportError(messageOf(error))
    } finally {
      setExporting(false)
    }
  }

  function resetFilters() {
    setDays(30)
    setBuildingId('')
    setCategoryId('')
    setDepartmentId('')
  }

  const hasFilters = days !== 30 || buildingId !== '' || categoryId !== '' || departmentId !== ''
  const data = analyticsQuery.data

  return (
    <div className="space-y-6">
      <PageHeader
        title="Analytics"
        description="SLA compliance, resolution speed, campus trends, and student verification ratings."
        actions={
          <Button variant="secondary" loading={exporting} onClick={() => void handleExport()}>
            <AnalyticsIcon className="h-4 w-4" />
            Export CSV
          </Button>
        }
      />

      {exportError ? (
        <div
          role="alert"
          className="flex items-center gap-2 rounded-lg border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700"
        >
          <AlertTriangleIcon className="h-4 w-4 shrink-0" />
          <span>{exportError}</span>
        </div>
      ) : null}

      <Card>
        <CardHeader
          title="Scope & filters"
          description="Slice metrics by date range, building, category, or department."
          action={
            hasFilters ? (
              <Button variant="ghost" size="sm" onClick={resetFilters}>
                Reset filters
              </Button>
            ) : null
          }
        />
        <CardBody>
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <Field label="Time window" htmlFor="analytics-days">
              <Select
                id="analytics-days"
                value={String(days)}
                onChange={(event) => setDays(Number(event.target.value))}
              >
                {DAY_OPTIONS.map((opt) => (
                  <option key={opt.value} value={opt.value}>
                    {opt.label}
                  </option>
                ))}
              </Select>
            </Field>
            <Field label="Building" htmlFor="analytics-building">
              <Select
                id="analytics-building"
                value={buildingId}
                onChange={(event) => setBuildingId(event.target.value)}
              >
                <option value="">All buildings</option>
                {(buildingsQuery.data ?? []).map((building) => (
                  <option key={building.id} value={building.id}>
                    {building.name}
                  </option>
                ))}
              </Select>
            </Field>
            <Field label="Category" htmlFor="analytics-category">
              <Select
                id="analytics-category"
                value={categoryId}
                onChange={(event) => setCategoryId(event.target.value)}
              >
                <option value="">All categories</option>
                {(categoriesQuery.data ?? []).map((category) => (
                  <option key={category.id} value={category.id}>
                    {category.name}
                  </option>
                ))}
              </Select>
            </Field>
            <Field label="Department" htmlFor="analytics-department">
              <Select
                id="analytics-department"
                value={departmentId}
                onChange={(event) => setDepartmentId(event.target.value)}
              >
                <option value="">All departments</option>
                {(departmentsQuery.data ?? []).map((department) => (
                  <option key={department.id} value={department.id}>
                    {department.name}
                  </option>
                ))}
              </Select>
            </Field>
          </div>
        </CardBody>
      </Card>

      {analyticsQuery.isPending ? (
        <div className="space-y-6">
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-5">
            {Array.from({ length: 5 }, (_, index) => (
              <Card key={index} className="p-5">
                <Skeleton className="h-3 w-24" />
                <Skeleton className="mt-3 h-7 w-16" />
                <Skeleton className="mt-4 h-3 w-3/4" />
              </Card>
            ))}
          </div>
          <Card>
            <CardBody>
              <CardSkeleton lines={5} />
            </CardBody>
          </Card>
        </div>
      ) : analyticsQuery.isError ? (
        <Card>
          <ErrorState
            title="Could not load analytics"
            message={messageOf(analyticsQuery.error)}
            onRetry={() => void analyticsQuery.refetch()}
          />
        </Card>
      ) : data ? (
        <>
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-5">
            <MetricCard
              label="Total reports"
              value={formatNumber(data.totalReports)}
              caption={`${formatNumber(data.openReports)} open · ${formatNumber(data.resolvedReports)} resolved`}
              icon={<InboxIcon className="h-5 w-5" />}
              tone="primary"
            />
            <MetricCard
              label="SLA compliance"
              value={
                data.resolvedWithSlaCount > 0 ? `${data.slaCompliancePercent.toFixed(1)}%` : '—'
              }
              caption={
                data.resolvedWithSlaCount > 0
                  ? `${formatNumber(data.resolvedWithinSlaCount)} of ${formatNumber(data.resolvedWithSlaCount)} resolved on time`
                  : 'No resolved SLA-tracked reports in this period.'
              }
              icon={<CheckCircleIcon className="h-5 w-5" />}
              tone={data.slaCompliancePercent >= 80 ? 'success' : 'warning'}
            />
            <MetricCard
              label="Median resolution"
              value={data.resolvedReports > 0 ? `${data.medianResolutionHours.toFixed(1)} h` : '—'}
              caption={
                data.resolvedReports > 0
                  ? `Mean resolution: ${data.averageResolutionHours.toFixed(1)} h`
                  : 'No resolved reports in this window.'
              }
              icon={<ClockIcon className="h-5 w-5" />}
            />
            <MetricCard
              label="First response"
              value={
                data.averageFirstResponseHours > 0
                  ? `${data.averageFirstResponseHours.toFixed(1)} h`
                  : '—'
              }
              caption={`${formatNumber(data.overdueReports)} open reports currently overdue`}
              icon={<AlertTriangleIcon className="h-5 w-5" />}
              tone={data.overdueReports > 0 ? 'danger' : 'neutral'}
            />
            <MetricCard
              label="Student rating"
              value={
                data.satisfaction.count > 0
                  ? `${data.satisfaction.average.toFixed(1)} / 5`
                  : '—'
              }
              caption={
                data.satisfaction.count > 0
                  ? `${formatNumber(data.satisfaction.count)} student ${data.satisfaction.count === 1 ? 'rating' : 'ratings'}`
                  : 'No student feedback in this period.'
              }
              icon={<StarIcon filled className="h-5 w-5" />}
              tone="warning"
            />
          </div>

          <Card>
            <CardHeader
              title={`${data.days}-day activity trend`}
              description="Daily submitted vs resolved reports inside the selected scope. Hover any day to inspect counts."
            />
            <CardBody>
              <ActivityTrendChart points={data.trend} />
            </CardBody>
          </Card>

          <div className="grid gap-6 lg:grid-cols-2">
            <Card>
              <CardHeader
                title="Lifecycle status mix"
                description="Interactive share of reports across workflow stages."
              />
              <CardBody>
                <StatusDonutChart byStatus={data.byStatus} total={data.totalReports} />
              </CardBody>
            </Card>

            <Card>
              <CardHeader
                title="SLA & student verification"
                description="On-time completion gauge and post-resolution rating distribution."
              />
              <CardBody>
                <SlaAndSatisfactionCard
                  slaCompliancePercent={data.slaCompliancePercent}
                  resolvedWithinSlaCount={data.resolvedWithinSlaCount}
                  resolvedWithSlaCount={data.resolvedWithSlaCount}
                  averageResolutionHours={data.averageResolutionHours}
                  medianResolutionHours={data.medianResolutionHours}
                  satisfaction={data.satisfaction}
                  ratingDistribution={data.ratingDistribution}
                />
              </CardBody>
            </Card>
          </div>

          <Card className="overflow-hidden">
            <CardHeader
              title="Performance breakdown"
              description="Compare workload, resolution speed, and SLA compliance across teams and locations."
              action={
                <div className="inline-flex rounded-lg border border-line bg-slate-50 p-1">
                  {(
                    [
                      ['category', 'Category'],
                      ['building', 'Building'],
                      ['department', 'Department'],
                    ] as const
                  ).map(([key, label]) => (
                    <button
                      key={key}
                      type="button"
                      onClick={() => setTab(key)}
                      className={cn(
                        'rounded-md px-3 py-1.5 text-xs font-medium transition-colors',
                        tab === key
                          ? 'bg-white text-slate-900 shadow-xs'
                          : 'text-slate-600 hover:text-slate-900',
                      )}
                    >
                      {label}
                    </button>
                  ))}
                </div>
              }
            />
            <BreakdownBarChart
              rows={
                tab === 'category'
                  ? data.byCategory
                  : tab === 'building'
                    ? data.byBuilding
                    : data.byDepartment
              }
            />
            {tab === 'category' ? (
              <BreakdownTable rows={data.byCategory} entityLabel="Category" />
            ) : tab === 'building' ? (
              <BreakdownTable rows={data.byBuilding} entityLabel="Building" />
            ) : (
              <BreakdownTable rows={data.byDepartment} entityLabel="Department" />
            )}
          </Card>
        </>
      ) : null}
    </div>
  )
}
