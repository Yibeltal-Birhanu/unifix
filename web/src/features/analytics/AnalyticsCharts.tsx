import { useMemo, useState } from 'react'
import { StarIcon } from '@/components/icons'
import { cn } from '@/lib/cn'
import { formatNumber, formatShortDate } from '@/lib/format'
import { statusMeta } from '@/lib/status'
import type {
  AnalyticsBreakdownRow,
  RatingBucket,
  ReportStatus,
  StatusCount,
  TrendPoint,
} from '@/lib/types'

const STATUS_COLORS: Record<ReportStatus, string> = {
  Submitted: '#94A3B8',
  UnderReview: '#3B82F6',
  Assigned: '#6366F1',
  InProgress: '#F59E0B',
  OnHold: '#F97316',
  PendingVerification: '#A855F7',
  Resolved: '#10B981',
  Rejected: '#EF4444',
  Reopened: '#EA580C',
  Withdrawn: '#64748B',
}

function niceCeil(value: number): number {
  if (value <= 4) return 4
  const magnitude = Math.pow(10, Math.floor(Math.log10(value)))
  const normalized = value / magnitude
  const step = normalized <= 1 ? 1 : normalized <= 2 ? 2 : normalized <= 5 ? 5 : 10
  return step * magnitude
}

function smoothPath(points: Array<{ x: number; y: number }>): string {
  if (points.length === 0) return ''
  if (points.length === 1) return `M ${points[0].x} ${points[0].y}`

  let path = `M ${points[0].x.toFixed(2)} ${points[0].y.toFixed(2)}`
  for (let i = 0; i < points.length - 1; i++) {
    const p0 = points[Math.max(0, i - 1)]
    const p1 = points[i]
    const p2 = points[i + 1]
    const p3 = points[Math.min(points.length - 1, i + 2)]

    const cp1x = p1.x + (p2.x - p0.x) / 6
    const cp1y = p1.y + (p2.y - p0.y) / 6
    const cp2x = p2.x - (p3.x - p1.x) / 6
    const cp2y = p2.y - (p3.y - p1.y) / 6

    // Clamp control points horizontally so curves never overshoot vertically past neighbors.
    const minY = Math.min(p1.y, p2.y)
    const maxY = Math.max(p1.y, p2.y)
    const clampedCp1y = Math.min(maxY, Math.max(minY, cp1y))
    const clampedCp2y = Math.min(maxY, Math.max(minY, cp2y))

    path += ` C ${cp1x.toFixed(2)} ${clampedCp1y.toFixed(2)}, ${cp2x.toFixed(2)} ${clampedCp2y.toFixed(2)}, ${p2.x.toFixed(2)} ${p2.y.toFixed(2)}`
  }
  return path
}

export function ActivityTrendChart({ points }: { points: TrendPoint[] }) {
  const [mode, setMode] = useState<'area' | 'bars'>('area')
  const [hoverIndex, setHoverIndex] = useState<number | null>(null)

  const width = 820
  const height = 270
  const padLeft = 40
  const padRight = 18
  const padTop = 18
  const padBottom = 34
  const plotW = width - padLeft - padRight
  const plotH = height - padTop - padBottom
  const baselineY = padTop + plotH

  const maxRaw = Math.max(1, ...points.flatMap((p) => [p.submitted, p.resolved]))
  const yMax = niceCeil(maxRaw)
  const yTicks = [0, 0.25, 0.5, 0.75, 1].map((ratio) => Math.round(yMax * ratio))

  const totalSubmitted = points.reduce((sum, p) => sum + p.submitted, 0)
  const totalResolved = points.reduce((sum, p) => sum + p.resolved, 0)
  const resolutionRate =
    totalSubmitted > 0 ? Math.round((totalResolved / totalSubmitted) * 100) : 0

  const coords = useMemo(() => {
    const count = Math.max(1, points.length)
    return points.map((p, index) => {
      const x =
        count === 1
          ? padLeft + plotW / 2
          : padLeft + (index / (count - 1)) * plotW
      const ySubmitted = baselineY - (p.submitted / yMax) * plotH
      const yResolved = baselineY - (p.resolved / yMax) * plotH
      return { x, ySubmitted, yResolved, point: p }
    })
  }, [points, plotW, plotH, baselineY, yMax])

  const submittedLine = useMemo(
    () => smoothPath(coords.map((c) => ({ x: c.x, y: c.ySubmitted }))),
    [coords],
  )
  const resolvedLine = useMemo(
    () => smoothPath(coords.map((c) => ({ x: c.x, y: c.yResolved }))),
    [coords],
  )

  const submittedArea =
    coords.length > 0
      ? `${submittedLine} L ${coords[coords.length - 1].x.toFixed(2)} ${baselineY} L ${coords[0].x.toFixed(2)} ${baselineY} Z`
      : ''
  const resolvedArea =
    coords.length > 0
      ? `${resolvedLine} L ${coords[coords.length - 1].x.toFixed(2)} ${baselineY} L ${coords[0].x.toFixed(2)} ${baselineY} Z`
      : ''

  const active = hoverIndex !== null ? coords[hoverIndex] : null
  const labelEvery = points.length <= 10 ? 1 : points.length <= 31 ? 5 : 14
  const barGroupWidth = plotW / Math.max(1, points.length)
  const barWidth = Math.max(3, Math.min(12, barGroupWidth * 0.34))

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex flex-wrap items-center gap-5 text-xs">
          <div className="flex items-center gap-2">
            <span className="h-2.5 w-2.5 rounded-full bg-[#0F766E]" aria-hidden="true" />
            <span className="text-slate-600">Submitted</span>
            <span className="font-semibold text-slate-900 tabular-nums">
              {formatNumber(totalSubmitted)}
            </span>
          </div>
          <div className="flex items-center gap-2">
            <span className="h-2.5 w-2.5 rounded-full bg-[#10B981]" aria-hidden="true" />
            <span className="text-slate-600">Resolved</span>
            <span className="font-semibold text-slate-900 tabular-nums">
              {formatNumber(totalResolved)}
            </span>
          </div>
          <div className="hidden items-center gap-1.5 rounded-full bg-slate-100 px-2.5 py-0.5 text-slate-600 sm:inline-flex">
            <span>Throughput</span>
            <span className="font-semibold text-slate-900 tabular-nums">{resolutionRate}%</span>
          </div>
        </div>

        <div className="inline-flex rounded-lg border border-line bg-slate-50 p-0.5">
          {(
            [
              ['area', 'Area trend'],
              ['bars', 'Daily bars'],
            ] as const
          ).map(([key, label]) => (
            <button
              key={key}
              type="button"
              onClick={() => setMode(key)}
              className={cn(
                'rounded-md px-2.5 py-1 text-xs font-medium transition-colors',
                mode === key
                  ? 'bg-white text-slate-900 shadow-xs'
                  : 'text-slate-600 hover:text-slate-900',
              )}
            >
              {label}
            </button>
          ))}
        </div>
      </div>

      <div className="relative">
        <svg
          viewBox={`0 0 ${width} ${height}`}
          className="h-64 w-full overflow-visible select-none"
          role="img"
          aria-label="Daily submitted and resolved report trend chart"
          onMouseLeave={() => setHoverIndex(null)}
        >
          <defs>
            <linearGradient id="unifix-submitted-grad" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#0F766E" stopOpacity="0.28" />
              <stop offset="100%" stopColor="#0F766E" stopOpacity="0.02" />
            </linearGradient>
            <linearGradient id="unifix-resolved-grad" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#10B981" stopOpacity="0.26" />
              <stop offset="100%" stopColor="#10B981" stopOpacity="0.02" />
            </linearGradient>
          </defs>

          {yTicks.map((tick) => {
            const y = baselineY - (tick / yMax) * plotH
            return (
              <g key={tick}>
                <line
                  x1={padLeft}
                  y1={y}
                  x2={width - padRight}
                  y2={y}
                  stroke={tick === 0 ? '#CBD5E1' : '#E2E8F0'}
                  strokeDasharray={tick === 0 ? undefined : '4 4'}
                  strokeWidth={1}
                />
                <text
                  x={padLeft - 10}
                  y={y + 4}
                  textAnchor="end"
                  className="fill-slate-400 text-[11px] tabular-nums"
                >
                  {tick}
                </text>
              </g>
            )
          })}

          {mode === 'area' ? (
            <>
              <path d={submittedArea} fill="url(#unifix-submitted-grad)" />
              <path d={resolvedArea} fill="url(#unifix-resolved-grad)" />
              <path
                d={submittedLine}
                fill="none"
                stroke="#0F766E"
                strokeWidth={2.5}
                strokeLinecap="round"
              />
              <path
                d={resolvedLine}
                fill="none"
                stroke="#10B981"
                strokeWidth={2.5}
                strokeLinecap="round"
              />
            </>
          ) : (
            coords.map((c, index) => {
              const center =
                padLeft + index * barGroupWidth + barGroupWidth / 2
              const hSub = Math.max(c.point.submitted > 0 ? 3 : 0, baselineY - c.ySubmitted)
              const hRes = Math.max(c.point.resolved > 0 ? 3 : 0, baselineY - c.yResolved)
              const isHover = hoverIndex === index
              return (
                <g key={c.point.date} opacity={hoverIndex === null || isHover ? 1 : 0.45}>
                  <rect
                    x={center - barWidth - 1}
                    y={baselineY - hSub}
                    width={barWidth}
                    height={hSub}
                    rx={2.5}
                    fill="#0F766E"
                  />
                  <rect
                    x={center + 1}
                    y={baselineY - hRes}
                    width={barWidth}
                    height={hRes}
                    rx={2.5}
                    fill="#10B981"
                  />
                </g>
              )
            })
          )}

          {active ? (
            <g>
              <line
                x1={
                  mode === 'area'
                    ? active.x
                    : padLeft + (hoverIndex ?? 0) * barGroupWidth + barGroupWidth / 2
                }
                y1={padTop}
                x2={
                  mode === 'area'
                    ? active.x
                    : padLeft + (hoverIndex ?? 0) * barGroupWidth + barGroupWidth / 2
                }
                y2={baselineY}
                stroke="#64748B"
                strokeDasharray="3 3"
                strokeWidth={1.2}
              />
              {mode === 'area' ? (
                <>
                  <circle
                    cx={active.x}
                    cy={active.ySubmitted}
                    r={5.5}
                    fill="#0F766E"
                    stroke="#FFFFFF"
                    strokeWidth={2.5}
                  />
                  <circle
                    cx={active.x}
                    cy={active.yResolved}
                    r={5.5}
                    fill="#10B981"
                    stroke="#FFFFFF"
                    strokeWidth={2.5}
                  />
                </>
              ) : null}
            </g>
          ) : null}

          {coords.map((c, index) => {
            const showLabel =
              index === 0 || index === coords.length - 1 || index % labelEvery === 0
            const xCenter =
              mode === 'area'
                ? c.x
                : padLeft + index * barGroupWidth + barGroupWidth / 2
            const hitX =
              mode === 'area'
                ? index === 0
                  ? padLeft
                  : (coords[index - 1].x + c.x) / 2
                : padLeft + index * barGroupWidth
            const hitW =
              mode === 'area'
                ? index === 0 || index === coords.length - 1
                  ? plotW / Math.max(1, coords.length - 1) / 2
                  : (coords[index + 1].x - coords[index - 1].x) / 2
                : barGroupWidth

            return (
              <g key={c.point.date}>
                {showLabel ? (
                  <text
                    x={xCenter}
                    y={height - 10}
                    textAnchor="middle"
                    className="fill-slate-500 text-[11px] tabular-nums"
                  >
                    {formatShortDate(c.point.date)}
                  </text>
                ) : null}
                <rect
                  x={Math.max(padLeft, hitX)}
                  y={padTop}
                  width={Math.max(4, hitW)}
                  height={plotH}
                  fill="transparent"
                  onMouseEnter={() => setHoverIndex(index)}
                />
              </g>
            )
          })}
        </svg>

        {active ? (
          <div
            className="pointer-events-none absolute top-2 z-10 min-w-[11rem] rounded-xl border border-slate-800/80 bg-slate-900/95 px-3.5 py-2.5 text-xs text-white shadow-lg backdrop-blur"
            style={{
              left: `${Math.min(76, Math.max(6, (active.x / width) * 100))}%`,
              transform: 'translateX(-50%)',
            }}
          >
            <p className="font-semibold text-slate-100">{formatShortDate(active.point.date)}</p>
            <div className="mt-1.5 space-y-1">
              <div className="flex items-center justify-between gap-4">
                <span className="inline-flex items-center gap-1.5 text-slate-300">
                  <span className="h-2 w-2 rounded-full bg-teal-400" />
                  Submitted
                </span>
                <span className="font-semibold tabular-nums">
                  {formatNumber(active.point.submitted)}
                </span>
              </div>
              <div className="flex items-center justify-between gap-4">
                <span className="inline-flex items-center gap-1.5 text-slate-300">
                  <span className="h-2 w-2 rounded-full bg-emerald-400" />
                  Resolved
                </span>
                <span className="font-semibold tabular-nums">
                  {formatNumber(active.point.resolved)}
                </span>
              </div>
            </div>
          </div>
        ) : null}
      </div>
    </div>
  )
}

export function StatusDonutChart({
  byStatus,
  total,
}: {
  byStatus: StatusCount[]
  total: number
}) {
  const [hovered, setHovered] = useState<string | null>(null)
  const nonZero = byStatus.filter((s) => s.count > 0)

  const size = 180
  const strokeWidth = 22
  const radius = (size - strokeWidth) / 2
  const circumference = 2 * Math.PI * radius

  const segments = useMemo(() => {
    const items: Array<{
      status: ReportStatus
      label: string
      count: number
      percent: number
      color: string
      dashArray: string
      dashOffset: number
    }> = []
    let cumulative = 0
    for (const item of nonZero) {
      const fraction = total > 0 ? item.count / total : 0
      const length = fraction * circumference
      const gap = nonZero.length > 1 ? 3 : 0
      const visible = Math.max(0, length - gap)
      items.push({
        status: item.status,
        label: statusMeta(item.status).label,
        count: item.count,
        percent: total > 0 ? Math.round(fraction * 100) : 0,
        color: STATUS_COLORS[item.status] ?? '#94A3B8',
        dashArray: `${visible} ${circumference - visible}`,
        dashOffset: -cumulative,
      })
      cumulative += length
    }
    return items
  }, [nonZero, total, circumference])

  const activeSegment = hovered
    ? segments.find((s) => s.status === hovered) ?? null
    : null

  if (total === 0) {
    return (
      <div className="flex h-48 items-center justify-center text-sm text-slate-500">
        No reports in this window.
      </div>
    )
  }

  return (
    <div className="grid items-center gap-6 sm:grid-cols-[190px_1fr]">
      <div className="relative mx-auto h-[180px] w-[180px]">
        <svg viewBox={`0 0 ${size} ${size}`} className="h-full w-full -rotate-90">
          <circle
            cx={size / 2}
            cy={size / 2}
            r={radius}
            fill="none"
            stroke="#F1F5F9"
            strokeWidth={strokeWidth}
          />
          {segments.map((seg) => (
            <circle
              key={seg.status}
              cx={size / 2}
              cy={size / 2}
              r={radius}
              fill="none"
              stroke={seg.color}
              strokeWidth={hovered === seg.status ? strokeWidth + 3 : strokeWidth}
              strokeDasharray={seg.dashArray}
              strokeDashoffset={seg.dashOffset}
              strokeLinecap="butt"
              opacity={hovered === null || hovered === seg.status ? 1 : 0.35}
              className="cursor-pointer transition-all duration-150"
              onMouseEnter={() => setHovered(seg.status)}
              onMouseLeave={() => setHovered(null)}
            />
          ))}
        </svg>
        <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center text-center">
          <span className="text-2xl font-semibold tracking-tight text-slate-900 tabular-nums">
            {activeSegment ? formatNumber(activeSegment.count) : formatNumber(total)}
          </span>
          <span className="mt-0.5 max-w-[100px] truncate text-[11px] font-medium text-slate-500">
            {activeSegment ? `${activeSegment.label} (${activeSegment.percent}%)` : 'Total reports'}
          </span>
        </div>
      </div>

      <ul className="space-y-2">
        {segments.map((seg) => (
          <li
            key={seg.status}
            onMouseEnter={() => setHovered(seg.status)}
            onMouseLeave={() => setHovered(null)}
            className={cn(
              'flex cursor-pointer items-center justify-between gap-3 rounded-lg px-2.5 py-1.5 text-xs transition-colors',
              hovered === seg.status ? 'bg-slate-100' : 'hover:bg-slate-50',
            )}
          >
            <span className="flex items-center gap-2 font-medium text-slate-700">
              <span
                className="h-2.5 w-2.5 shrink-0 rounded-full"
                style={{ backgroundColor: seg.color }}
              />
              {seg.label}
            </span>
            <span className="text-slate-600 tabular-nums">
              <strong className="font-semibold text-slate-900">{formatNumber(seg.count)}</strong>{' '}
              <span className="text-slate-400">({seg.percent}%)</span>
            </span>
          </li>
        ))}
      </ul>
    </div>
  )
}

export function SlaAndSatisfactionCard({
  slaCompliancePercent,
  resolvedWithinSlaCount,
  resolvedWithSlaCount,
  averageResolutionHours,
  medianResolutionHours,
  satisfaction,
  ratingDistribution,
}: {
  slaCompliancePercent: number
  resolvedWithinSlaCount: number
  resolvedWithSlaCount: number
  averageResolutionHours: number
  medianResolutionHours: number
  satisfaction: { average: number; count: number }
  ratingDistribution: RatingBucket[]
}) {
  const size = 124
  const stroke = 12
  const r = (size - stroke) / 2
  const circ = 2 * Math.PI * r
  const clamped = Math.min(100, Math.max(0, slaCompliancePercent))
  const filled = resolvedWithSlaCount > 0 ? (clamped / 100) * circ : 0
  const ringColor =
    resolvedWithSlaCount === 0
      ? '#CBD5E1'
      : clamped >= 80
        ? '#10B981'
        : clamped >= 50
          ? '#F59E0B'
          : '#EF4444'

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center gap-5 rounded-xl border border-line/80 bg-slate-50/60 p-4">
        <div className="relative h-[124px] w-[124px] shrink-0">
          <svg viewBox={`0 0 ${size} ${size}`} className="h-full w-full -rotate-90">
            <circle
              cx={size / 2}
              cy={size / 2}
              r={r}
              fill="none"
              stroke="#E2E8F0"
              strokeWidth={stroke}
            />
            <circle
              cx={size / 2}
              cy={size / 2}
              r={r}
              fill="none"
              stroke={ringColor}
              strokeWidth={stroke}
              strokeDasharray={`${filled} ${circ - filled}`}
              strokeLinecap="round"
            />
          </svg>
          <div className="absolute inset-0 flex flex-col items-center justify-center text-center">
            <span className="text-xl font-semibold text-slate-900 tabular-nums">
              {resolvedWithSlaCount > 0 ? `${slaCompliancePercent.toFixed(0)}%` : '—'}
            </span>
            <span className="text-[10px] font-medium tracking-wide text-slate-500 uppercase">
              On-time SLA
            </span>
          </div>
        </div>

        <div className="min-w-[11rem] flex-1 space-y-2.5 text-xs">
          <div className="flex items-center justify-between">
            <span className="text-slate-500">Within SLA</span>
            <span className="font-semibold text-emerald-700 tabular-nums">
              {formatNumber(resolvedWithinSlaCount)} / {formatNumber(resolvedWithSlaCount)}
            </span>
          </div>
          <div className="flex items-center justify-between">
            <span className="text-slate-500">Median resolution</span>
            <span className="font-semibold text-slate-900 tabular-nums">
              {medianResolutionHours > 0 ? `${medianResolutionHours.toFixed(1)} h` : '—'}
            </span>
          </div>
          <div className="flex items-center justify-between">
            <span className="text-slate-500">Mean resolution</span>
            <span className="font-semibold text-slate-900 tabular-nums">
              {averageResolutionHours > 0 ? `${averageResolutionHours.toFixed(1)} h` : '—'}
            </span>
          </div>
        </div>
      </div>

      <div className="space-y-3">
        <div className="flex items-center justify-between">
          <div>
            <p className="text-xs font-semibold text-slate-700">Student verification ratings</p>
            <p className="text-[11px] text-slate-500">
              {satisfaction.count > 0
                ? `${formatNumber(satisfaction.count)} verified student ${satisfaction.count === 1 ? 'rating' : 'ratings'}`
                : 'No student feedback submitted yet.'}
            </p>
          </div>
          <div className="flex items-center gap-1.5 rounded-lg bg-amber-50 px-2.5 py-1 text-amber-800 ring-1 ring-amber-200 ring-inset">
            <StarIcon filled className="h-4 w-4 text-amber-500" />
            <span className="text-sm font-semibold tabular-nums">
              {satisfaction.count > 0 ? `${satisfaction.average.toFixed(1)} / 5` : '—'}
            </span>
          </div>
        </div>

        <div className="space-y-2">
          {ratingDistribution.map((bucket) => {
            const pct =
              satisfaction.count > 0
                ? Math.round((bucket.count / satisfaction.count) * 100)
                : 0
            return (
              <div key={bucket.rating} className="flex items-center gap-3">
                <span className="inline-flex w-10 items-center gap-1 text-xs font-medium text-slate-700 tabular-nums">
                  {bucket.rating}
                  <StarIcon filled className="h-3.5 w-3.5 text-amber-500" />
                </span>
                <div className="h-2 flex-1 overflow-hidden rounded-full bg-slate-100">
                  <div
                    className="h-full rounded-full bg-amber-500 transition-all duration-300"
                    style={{ width: `${pct}%` }}
                  />
                </div>
                <span className="w-16 text-right text-xs text-slate-600 tabular-nums">
                  {formatNumber(bucket.count)} ({pct}%)
                </span>
              </div>
            )
          })}
        </div>
      </div>
    </div>
  )
}

export function BreakdownBarChart({ rows }: { rows: AnalyticsBreakdownRow[] }) {
  const top = rows.slice(0, 8)
  const maxTotal = Math.max(1, ...top.map((r) => r.total))

  if (top.length === 0) return null

  return (
    <div className="border-b border-line/80 bg-slate-50/40 px-5 py-4">
      <div className="mb-3 flex flex-wrap items-center justify-between gap-2 text-xs">
        <span className="font-medium text-slate-600">Workload comparison (top {top.length})</span>
        <div className="flex items-center gap-4 text-slate-500">
          <span className="inline-flex items-center gap-1.5">
            <span className="h-2 w-2 rounded-full bg-emerald-500" />
            Resolved
          </span>
          <span className="inline-flex items-center gap-1.5">
            <span className="h-2 w-2 rounded-full bg-primary" />
            In progress / Open
          </span>
          <span className="inline-flex items-center gap-1.5">
            <span className="h-2 w-2 rounded-full bg-red-500" />
            Overdue
          </span>
        </div>
      </div>

      <div className="space-y-2.5">
        {top.map((row) => {
          const onTrackOpen = Math.max(0, row.open - row.overdue)
          const resolvedPct = (row.resolved / maxTotal) * 100
          const openPct = (onTrackOpen / maxTotal) * 100
          const overduePct = (row.overdue / maxTotal) * 100

          return (
            <div key={row.id ?? row.name} className="grid items-center gap-3 sm:grid-cols-[180px_1fr_56px]">
              <span className="truncate text-xs font-medium text-slate-700" title={row.name}>
                {row.name}
              </span>
              <div className="flex h-3 overflow-hidden rounded-full bg-slate-200/70">
                {resolvedPct > 0 ? (
                  <div
                    className="h-full bg-emerald-500"
                    style={{ width: `${resolvedPct}%` }}
                    title={`Resolved: ${row.resolved}`}
                  />
                ) : null}
                {openPct > 0 ? (
                  <div
                    className="h-full bg-primary"
                    style={{ width: `${openPct}%` }}
                    title={`Open (on track): ${onTrackOpen}`}
                  />
                ) : null}
                {overduePct > 0 ? (
                  <div
                    className="h-full bg-red-500"
                    style={{ width: `${overduePct}%` }}
                    title={`Overdue: ${row.overdue}`}
                  />
                ) : null}
              </div>
              <span className="text-right text-xs font-semibold text-slate-700 tabular-nums">
                {formatNumber(row.total)}
              </span>
            </div>
          )
        })}
      </div>
    </div>
  )
}
