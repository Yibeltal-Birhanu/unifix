import { useCallback, useEffect, useState } from 'react'
import { useSearchParams } from 'react-router-dom'
import { isReportStatus } from '@/lib/status'
import type { Priority, ReportStatus } from '@/lib/types'

const PRIORITIES: Priority[] = ['Low', 'Normal', 'High', 'Urgent']

export interface ReportFilterState {
  status: ReportStatus | null
  buildingId: string
  categoryId: string
  priority: Priority | null
  q: string
  overdue: boolean
}

export type FilterPatch = Record<string, string | null>

/**
 * Report filters live in the URL so a supervisor can share a filtered queue.
 * The search box is debounced (300 ms) before it is written to the URL.
 */
export function useReportFilters() {
  const [searchParams, setSearchParams] = useSearchParams()

  const statusParam = searchParams.get('status')
  const priorityParam = searchParams.get('priority')
  const filters: ReportFilterState = {
    status: isReportStatus(statusParam) ? statusParam : null,
    buildingId: searchParams.get('buildingId') ?? '',
    categoryId: searchParams.get('categoryId') ?? '',
    priority: PRIORITIES.find((value) => value === priorityParam) ?? null,
    q: searchParams.get('q') ?? '',
    overdue: searchParams.get('overdue') === 'true',
  }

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

  const [searchText, setSearchText] = useState(filters.q)
  const [lastQuery, setLastQuery] = useState(filters.q)

  // Keep the input in sync when the URL changes (back/forward, clear filters).
  if (filters.q !== lastQuery) {
    setLastQuery(filters.q)
    setSearchText(filters.q)
  }

  useEffect(() => {
    if (searchText === filters.q) return
    const timer = window.setTimeout(() => {
      update({ q: searchText.trim() || null })
    }, 300)
    return () => window.clearTimeout(timer)
  }, [searchText, filters.q, update])

  const reset = useCallback(() => {
    setSearchText('')
    setSearchParams(new URLSearchParams(), { replace: true })
  }, [setSearchParams])

  const activeCount = [
    filters.status,
    filters.buildingId,
    filters.categoryId,
    filters.priority,
    filters.q,
    filters.overdue,
  ].filter(Boolean).length

  return { filters, searchText, setSearchText, update, reset, activeCount }
}
