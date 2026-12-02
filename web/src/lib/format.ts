import type { ReportLocationRef } from './types'

const DATE_TIME_FORMAT = new Intl.DateTimeFormat('en-GB', {
  day: '2-digit',
  month: 'short',
  year: 'numeric',
  hour: '2-digit',
  minute: '2-digit',
  hour12: false,
})

const DATE_FORMAT = new Intl.DateTimeFormat('en-GB', {
  day: '2-digit',
  month: 'short',
  year: 'numeric',
})

const SHORT_DATE_FORMAT = new Intl.DateTimeFormat('en-GB', {
  day: '2-digit',
  month: 'short',
})

function toDate(value: string | null | undefined): Date | null {
  if (!value) return null
  const date = new Date(value)
  return Number.isNaN(date.getTime()) ? null : date
}

export function formatDateTime(value: string | null | undefined): string {
  const date = toDate(value)
  return date ? DATE_TIME_FORMAT.format(date) : '—'
}

export function formatDate(value: string | null | undefined): string {
  const date = toDate(value)
  return date ? DATE_FORMAT.format(date) : '—'
}

export function formatShortDate(value: string | null | undefined): string {
  const date = toDate(value)
  return date ? SHORT_DATE_FORMAT.format(date) : '—'
}

export function formatRelative(value: string | null | undefined): string {
  const date = toDate(value)
  if (!date) return '—'
  const minutes = Math.round((date.getTime() - Date.now()) / 60_000)
  const relative = new Intl.RelativeTimeFormat('en', { numeric: 'auto' })
  if (Math.abs(minutes) < 60) return relative.format(minutes, 'minute')
  const hours = Math.round(minutes / 60)
  if (Math.abs(hours) < 24) return relative.format(hours, 'hour')
  const days = Math.round(hours / 24)
  if (Math.abs(days) < 30) return relative.format(days, 'day')
  return relative.format(Math.round(days / 30), 'month')
}

export function initials(fullName: string | null | undefined): string {
  if (!fullName) return '?'
  const parts = fullName.trim().split(/\s+/).filter(Boolean)
  if (parts.length === 0) return '?'
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase()
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase()
}

export function buildingLabel(location: ReportLocationRef | null | undefined): string {
  if (!location?.building) return '—'
  return typeof location.building === 'string' ? location.building : location.building.name
}

export function locationLabel(location: ReportLocationRef | null | undefined): string {
  if (!location) return '—'
  const building = buildingLabel(location)
  return building === '—' ? location.name : `${location.name} · ${building}`
}

/** Whole days a report is past its due date; 0 when not yet due. */
export function daysOverdue(dueAt: string | null | undefined): number {
  const date = toDate(dueAt)
  if (!date) return 0
  const diff = Date.now() - date.getTime()
  if (diff <= 0) return 0
  return Math.max(1, Math.floor(diff / 86_400_000))
}

export function formatNumber(value: number): string {
  return new Intl.NumberFormat('en').format(value)
}
