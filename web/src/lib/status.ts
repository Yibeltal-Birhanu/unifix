import type { Priority, ReportStatus } from './types'

export interface StatusMeta {
  /** User-facing label from docs/screens.md §6.5 — never the raw enum. */
  label: string
  badge: string
  dot: string
}

export const STATUS_META: Record<ReportStatus, StatusMeta> = {
  Submitted: {
    label: 'Submitted',
    badge: 'bg-slate-100 text-slate-700 ring-slate-200',
    dot: 'bg-slate-400',
  },
  UnderReview: {
    label: 'Being reviewed',
    badge: 'bg-blue-50 text-blue-700 ring-blue-200',
    dot: 'bg-blue-500',
  },
  Assigned: {
    label: 'Assigned',
    badge: 'bg-indigo-50 text-indigo-700 ring-indigo-200',
    dot: 'bg-indigo-500',
  },
  InProgress: {
    label: 'In progress',
    badge: 'bg-amber-50 text-amber-800 ring-amber-200',
    dot: 'bg-amber-500',
  },
  OnHold: {
    label: 'On hold',
    badge: 'bg-orange-50 text-orange-700 ring-orange-200',
    dot: 'bg-orange-500',
  },
  PendingVerification: {
    label: 'Awaiting check',
    badge: 'bg-purple-50 text-purple-700 ring-purple-200',
    dot: 'bg-purple-500',
  },
  Resolved: {
    label: 'Resolved',
    badge: 'bg-green-50 text-green-700 ring-green-200',
    dot: 'bg-green-500',
  },
  Rejected: {
    label: 'Not accepted',
    badge: 'bg-red-50 text-red-700 ring-red-200',
    dot: 'bg-red-500',
  },
  Reopened: {
    label: 'Reopened',
    badge: 'bg-red-50 text-[#C2410C] ring-red-200',
    dot: 'bg-[#EA580C]',
  },
  Withdrawn: {
    label: 'Withdrawn',
    badge: 'bg-slate-100 text-slate-600 ring-slate-200',
    dot: 'bg-slate-400',
  },
}

export const STATUS_ORDER: ReportStatus[] = [
  'Submitted',
  'UnderReview',
  'Assigned',
  'InProgress',
  'OnHold',
  'PendingVerification',
  'Resolved',
  'Rejected',
  'Reopened',
  'Withdrawn',
]

export const STATUS_OPTIONS: Array<{ value: ReportStatus; label: string }> =
  STATUS_ORDER.map((status) => ({ value: status, label: STATUS_META[status].label }))

export function isReportStatus(value: string | null | undefined): value is ReportStatus {
  return Boolean(value && value in STATUS_META)
}

function humanize(value: string): string {
  return value
    .replace(/([a-z0-9])([A-Z])/g, '$1 $2')
    .replace(/^./, (char) => char.toUpperCase())
}

export function statusMeta(status: string): StatusMeta {
  if (isReportStatus(status)) return STATUS_META[status]
  return {
    label: humanize(status),
    badge: 'bg-slate-100 text-slate-600 ring-slate-200',
    dot: 'bg-slate-400',
  }
}

export interface PriorityMeta {
  label: string
  badge: string
  dot: string
}

export const PRIORITY_META: Record<Priority, PriorityMeta> = {
  Urgent: {
    label: 'Urgent',
    badge: 'bg-red-50 text-red-700 ring-red-200',
    dot: 'bg-red-500',
  },
  High: {
    label: 'High',
    badge: 'bg-orange-50 text-orange-700 ring-orange-200',
    dot: 'bg-orange-500',
  },
  Normal: {
    label: 'Normal',
    badge: 'bg-slate-100 text-slate-700 ring-slate-200',
    dot: 'bg-slate-400',
  },
  Low: {
    label: 'Low',
    badge: 'bg-slate-50 text-slate-500 ring-slate-200',
    dot: 'bg-slate-300',
  },
}

export function priorityMeta(priority: string): PriorityMeta {
  if (priority === 'Urgent' || priority === 'High' || priority === 'Normal' || priority === 'Low') {
    return PRIORITY_META[priority]
  }
  return {
    label: humanize(priority),
    badge: 'bg-slate-100 text-slate-600 ring-slate-200',
    dot: 'bg-slate-400',
  }
}

/** Statuses that still require work (used for the dashboard "Open" KPI). */
export const OPEN_STATUSES: ReportStatus[] = [
  'Submitted',
  'UnderReview',
  'Assigned',
  'InProgress',
  'OnHold',
  'PendingVerification',
  'Reopened',
]
