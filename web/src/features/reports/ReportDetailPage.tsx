import { useRef, useState, type ReactNode } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Link, useParams } from 'react-router-dom'
import {
  AlertTriangleIcon,
  ArrowLeftIcon,
  CalendarIcon,
  CheckCircleIcon,
  ImageIcon,
  RefreshIcon,
  StarIcon,
} from '@/components/icons'
import { PriorityBadge, StatusBadge } from '@/components/ui/Badge'
import { Button } from '@/components/ui/Button'
import { Card, CardBody, CardHeader } from '@/components/ui/Card'
import { Field, Select } from '@/components/ui/Field'
import { LinkButton } from '@/components/ui/LinkButton'
import { Modal } from '@/components/ui/Modal'
import { Skeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { api, isApiError } from '@/lib/api'
import { cn } from '@/lib/cn'
import { resolveMediaUrl } from '@/lib/config'
import { useAuth } from '@/lib/auth-context'
import {
  daysOverdue,
  formatDate,
  formatDateTime,
  formatRelative,
  initials,
} from '@/lib/format'
import { PRIORITY_META, STATUS_META } from '@/lib/status'
import { inputBase } from '@/lib/styles'
import { StudentVerificationCard } from './StudentVerificationCard'
import type {
  AssignReportPayload,
  ChangeStatusPayload,
  Priority,
  ReportDetail,
  ReportMedia,
  ReportStatus,
  SetPriorityPayload,
} from '@/lib/types'

/** Mirrors docs/domain-model.md §2.4 so the UI never offers an illegal edge. */
const TRANSITIONS: Record<ReportStatus, ReportStatus[]> = {
  Submitted: ['UnderReview', 'Rejected', 'Withdrawn'],
  UnderReview: ['Assigned', 'Rejected', 'Withdrawn'],
  Assigned: ['InProgress', 'UnderReview', 'OnHold', 'Rejected'],
  InProgress: ['PendingVerification', 'OnHold', 'UnderReview'],
  PendingVerification: ['Resolved', 'InProgress', 'OnHold'],
  OnHold: ['InProgress', 'Assigned', 'Rejected'],
  Resolved: ['Reopened'],
  Reopened: ['UnderReview', 'Assigned'],
  Rejected: ['Reopened'],
  Withdrawn: [],
}

const PRIORITIES: Priority[] = ['Low', 'Normal', 'High', 'Urgent']

const STATUS_ACTION: Record<ReportStatus, string> = {
  Submitted: 'Start review',
  UnderReview: 'Start review',
  Assigned: 'Assign technician',
  InProgress: 'Start or resume work',
  OnHold: 'Put on hold',
  PendingVerification: 'Submit for verification',
  Resolved: 'Resolve and close',
  Rejected: 'Reject report',
  Reopened: 'Reopen report',
  Withdrawn: 'Withdraw report',
}

const TERMINAL: ReportStatus[] = ['Resolved', 'Rejected', 'Withdrawn']
const ASSIGNABLE_STATUSES: ReportStatus[] = ['UnderReview', 'OnHold', 'Reopened', 'Assigned']

function requiresReason(from: ReportStatus, to: ReportStatus): boolean {
  return (
    to === 'Rejected' ||
    to === 'OnHold' ||
    to === 'Reopened' ||
    (from === 'OnHold' && to === 'InProgress') ||
    (from === 'PendingVerification' && to === 'InProgress')
  )
}

function withinReopenWindow(resolvedAt: string | null): boolean {
  if (!resolvedAt) return false
  return Date.now() - new Date(resolvedAt).getTime() <= 14 * 24 * 60 * 60 * 1000
}

function allowedTargets(
  from: ReportStatus,
  isAdmin: boolean,
  isTechnician: boolean,
  isReporter: boolean,
  resolvedAt: string | null,
): ReportStatus[] {
  return TRANSITIONS[from].filter((to) => {
    // Assignment has its own endpoint because it must create an assignment row.
    if (to === 'Assigned') return false
    if (to === 'Withdrawn') return isReporter
    if (to === 'Resolved') return isAdmin
    if (to === 'Rejected') return isAdmin
    if (to === 'UnderReview') return isAdmin
    if (to === 'PendingVerification') return isTechnician
    if (to === 'Reopened') return isAdmin || (isReporter && from === 'Resolved' && withinReopenWindow(resolvedAt))
    if (to === 'InProgress') {
      if (from === 'Assigned') return isTechnician
      if (from === 'OnHold') return isAdmin || isTechnician
      return isAdmin
    }
    if (to === 'OnHold') return from === 'PendingVerification' ? isAdmin : isAdmin || isTechnician
    return false
  })
}

function messageOf(error: unknown): string {
  if (isApiError(error)) return error.message
  return error instanceof Error ? error.message : 'The request could not be completed.'
}

function DetailSkeleton() {
  return (
    <div className="space-y-6" aria-hidden="true">
      <Skeleton className="h-4 w-32" />
      <div className="grid gap-6 lg:grid-cols-3">
        <div className="space-y-6 lg:col-span-2">
          <Card>
            <div className="space-y-4 p-6">
              <Skeleton className="h-3 w-28" />
              <Skeleton className="h-7 w-3/4" />
              <Skeleton className="h-4 w-full" />
              <Skeleton className="h-4 w-full" />
              <Skeleton className="h-4 w-2/3" />
            </div>
          </Card>
          <Card>
            <div className="grid grid-cols-3 gap-3 p-6">
              {Array.from({ length: 3 }, (_, index) => (
                <Skeleton key={index} className="aspect-[4/3] w-full rounded-lg" />
              ))}
            </div>
          </Card>
        </div>
        <div className="space-y-6">
          {Array.from({ length: 3 }, (_, index) => (
            <Card key={index}>
              <div className="space-y-3 p-5">
                <Skeleton className="h-4 w-24" />
                <Skeleton className="h-4 w-full" />
                <Skeleton className="h-4 w-2/3" />
              </div>
            </Card>
          ))}
        </div>
      </div>
    </div>
  )
}

function MediaThumb({
  media,
  index,
  onRetry,
}: {
  media: ReportMedia
  index: number
  onRetry: () => void
}) {
  const [failedSrc, setFailedSrc] = useState<string | null>(null)
  const autoRetried = useRef(false)
  const src = resolveMediaUrl(media.url)
  const kindLabel = media.kind === 'Completion' ? 'Completion' : 'Problem'
  const failed = failedSrc === src

  const retry = () => {
    setFailedSrc(null)
    onRetry()
  }

  return (
    <a
      href={failed ? undefined : src}
      target="_blank"
      rel="noreferrer"
      className="group relative block overflow-hidden rounded-lg border border-line bg-slate-100 focus-visible:ring-2 focus-visible:ring-primary/40 focus-visible:ring-offset-2 focus-visible:outline-none"
    >
      {failed ? (
        <div className="flex aspect-[4/3] flex-col items-center justify-center gap-2 text-slate-400">
          <ImageIcon className="h-6 w-6" />
          <span className="text-xs">Image unavailable</span>
          <button
            type="button"
            className="rounded-md border border-line bg-white px-3 py-1.5 text-xs font-medium text-slate-700 transition hover:bg-slate-50 focus-visible:ring-2 focus-visible:ring-primary/40 focus-visible:outline-none"
            onClick={(event) => {
              event.preventDefault()
              event.stopPropagation()
              retry()
            }}
          >
            Retry
          </button>
        </div>
      ) : (
        <img
          src={src}
          alt={`${kindLabel} photo ${index + 1}`}
          loading="lazy"
          className="aspect-[4/3] w-full object-cover transition-transform duration-200 group-hover:scale-[1.02]"
          onError={() => {
            setFailedSrc(src)
            if (!autoRetried.current) {
              autoRetried.current = true
              onRetry()
            }
          }}
        />
      )}
      <span className="absolute top-2 left-2 rounded bg-slate-900/70 px-1.5 py-0.5 text-[10px] font-medium tracking-wide text-white uppercase">
        {kindLabel}
      </span>
    </a>
  )
}

function DetailRow({
  label,
  children,
  danger = false,
}: {
  label: string
  children: ReactNode
  danger?: boolean
}) {
  return (
    <div className="flex items-start justify-between gap-4 py-2.5">
      <dt className="text-sm text-slate-500">{label}</dt>
      <dd className={cn('text-right text-sm font-medium', danger ? 'text-red-600' : 'text-slate-900')}>
        {children}
      </dd>
    </div>
  )
}

function FormError({ message }: { message: string | null }) {
  if (!message) return null
  return (
    <p
      role="alert"
      className="mb-4 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700"
    >
      {message}
    </p>
  )
}

type Dialog = 'assign' | 'status' | 'priority' | 'withdraw' | 'duplicate' | null

export function ReportDetailPage() {
  const { id = '' } = useParams()
  const { session } = useAuth()
  const queryClient = useQueryClient()

  const isAdmin = session?.user.roles.includes('Admin') ?? false
  const isTechnician = session?.user.roles.includes('Technician') ?? false

  const [dialog, setDialog] = useState<Dialog>(null)
  const [formError, setFormError] = useState<string | null>(null)
  const [conflict, setConflict] = useState(false)
  const [statusTarget, setStatusTarget] = useState<ReportStatus>('UnderReview')
  const [reason, setReason] = useState('')
  const [evidenceIds, setEvidenceIds] = useState<string[]>([])
  const [overridePriority, setOverridePriority] = useState<Priority>('High')
  const [overrideReason, setOverrideReason] = useState('')
  const [assignTechnician, setAssignTechnician] = useState('')
  const [assignDepartment, setAssignDepartment] = useState('')
  const [assignPriority, setAssignPriority] = useState<Priority | ''>('')
  const [assignNote, setAssignNote] = useState('')
  const [duplicateMasterId, setDuplicateMasterId] = useState('')
  const [duplicateNote, setDuplicateNote] = useState('')

  const reportQuery = useQuery({
    queryKey: ['report', id],
    queryFn: () => api.getReport(id),
    enabled: id.length > 0,
  })

  const duplicateCandidatesQuery = useQuery({
    queryKey: ['reports', 'duplicate-candidates', reportQuery.data?.location?.id, reportQuery.data?.category?.id, id],
    queryFn: () =>
      api.listReports({
        locationId: reportQuery.data?.location?.id ?? undefined,
        categoryId: reportQuery.data?.category?.id ?? undefined,
        limit: 20,
      }),
    enabled:
      isAdmin &&
      dialog === 'duplicate' &&
      !!reportQuery.data?.location?.id &&
      !!reportQuery.data?.category?.id,
  })

  const staffQuery = useQuery({
    queryKey: ['users'],
    queryFn: () => api.listUsers(),
    enabled: isAdmin,
    staleTime: 5 * 60_000,
  })

  const departmentsQuery = useQuery({
    queryKey: ['departments'],
    queryFn: () => api.listDepartments(),
    enabled: isAdmin,
    staleTime: 5 * 60_000,
  })

  const report = reportQuery.data
  const staff = staffQuery.data ?? []
  const departments = departmentsQuery.data ?? []
  const duplicateCandidates = (duplicateCandidatesQuery.data?.items ?? []).filter((item) => item.id !== id && !['Rejected','Withdrawn'].includes(item.status))
  const techniciansFor = (departmentId: string) =>
    staff.filter(
      (user) =>
        user.isActive &&
        user.roles.includes('Technician') &&
        user.departmentId === departmentId,
    )

  const onSuccess = (updated: ReportDetail) => {
    queryClient.setQueryData(['report', id], updated)
    void queryClient.invalidateQueries({ queryKey: ['reports'] })
    void queryClient.invalidateQueries({ queryKey: ['verification'] })
    void queryClient.invalidateQueries({ queryKey: ['analytics'] })
    setDialog(null)
    setFormError(null)
    setConflict(false)
  }

  const onError = (error: unknown) => {
    if (isApiError(error) && error.status === 409 && error.code === 'stale_row') {
      setConflict(true)
      setFormError(null)
      return
    }
    setFormError(messageOf(error))
  }

  const assignMutation = useMutation({
    mutationFn: (payload: AssignReportPayload) => api.assignReport(id, payload),
    onSuccess,
    onError,
  })

  const statusMutation = useMutation({
    mutationFn: (payload: ChangeStatusPayload) => api.changeReportStatus(id, payload),
    onSuccess,
    onError,
  })

  const priorityMutation = useMutation({
    mutationFn: (payload: SetPriorityPayload) => api.setReportPriority(id, payload),
    onSuccess,
    onError,
  })

  const withdrawMutation = useMutation({
    mutationFn: (rowVersion: string) => api.withdrawReport(id, rowVersion),
    onSuccess,
    onError,
  })

  const duplicateMutation = useMutation({
    mutationFn: (payload: { masterReportId: string; note?: string | null; rowVersion: string }) =>
      api.markDuplicate(id, payload),
    onSuccess,
    onError,
  })

  if (reportQuery.isPending) {
    return <DetailSkeleton />
  }

  if (reportQuery.isError) {
    const notFound = isApiError(reportQuery.error) && reportQuery.error.status === 404
    return (
      <div className="space-y-6">
        <Link
          to="/reports"
          className="inline-flex items-center gap-1.5 rounded-md text-sm font-medium text-slate-600 hover:text-primary"
        >
          <ArrowLeftIcon className="h-4 w-4" />
          Back to reports
        </Link>
        <Card>
          {notFound ? (
            <EmptyState
              title="Report not found"
              description="It may have been withdrawn, or it belongs to another university."
              icon={<AlertTriangleIcon className="h-6 w-6" />}
              action={<LinkButton to="/reports">Back to the report queue</LinkButton>}
            />
          ) : (
            <ErrorState
              title="Could not load this report"
              message={reportQuery.error.message}
              onRetry={() => {
                void reportQuery.refetch()
              }}
            />
          )}
        </Card>
      </div>
    )
  }

  if (!report) return null

  const late = daysOverdue(report.dueAt)
  const isReporter = session?.user.id === report.reporter?.id
  const technicians = assignDepartment ? techniciansFor(assignDepartment) : []
  // The lookups may still be loading when the dialog opens; fall back to the
  // first matching technician instead of leaving an invalid empty selection.
  const selectedTechnician = technicians.some((user) => user.id === assignTechnician)
    ? assignTechnician
    : (technicians[0]?.id ?? '')
  const completionMedia = report.media.filter((media) => media.kind === 'Completion')
  const targets = allowedTargets(
    report.status,
    isAdmin,
    isTechnician,
    isReporter,
    report.resolvedAt,
  )
  const terminal = TERMINAL.includes(report.status)
  const canAssign = isAdmin && ASSIGNABLE_STATUSES.includes(report.status)
  const busy =
    assignMutation.isPending ||
    statusMutation.isPending ||
    priorityMutation.isPending ||
    withdrawMutation.isPending ||
    duplicateMutation.isPending

  const openDialog = (next: Dialog) => {
    setFormError(null)
    setConflict(false)
    if (next === 'status') {
      const first = targets[0] ?? 'UnderReview'
      setStatusTarget(first)
      setReason('')
      setEvidenceIds(completionMedia.map((media) => media.id))
    }
    if (next === 'priority') {
      setOverridePriority(PRIORITIES.find((priority) => priority !== report.priority) ?? 'High')
      setOverrideReason('')
    }
    if (next === 'assign') {
      const currentDepartment = departments.find(
        (department) => department.id === report.department?.id,
      )
      const departmentId = currentDepartment?.id ?? departments[0]?.id ?? ''
      setAssignDepartment(departmentId)
      setAssignTechnician('')
      setAssignPriority('')
      setAssignNote('')
    }
    if (next === 'duplicate') {
      setDuplicateMasterId('')
      setDuplicateNote('')
    }
    setDialog(next)
  }

  const refresh = () => {
    setConflict(false)
    setFormError(null)
    void reportQuery.refetch()
  }

  const submitStatus = () => {
    if (!statusTarget) return
    if (requiresReason(report.status, statusTarget) && !reason.trim()) {
      setFormError('A reason is required for this status change.')
      return
    }
    if (
      statusTarget === 'PendingVerification' &&
      completionMedia.length === 0 &&
      evidenceIds.length === 0
    ) {
      setFormError('Upload completion evidence before submitting work for verification.')
      return
    }
    statusMutation.mutate({
      to: statusTarget,
      note: reason.trim() || null,
      rowVersion: report.rowVersion,
      evidenceMediaIds: statusTarget === 'PendingVerification' ? evidenceIds : undefined,
    })
  }

  const submitAssignment = () => {
    if (!assignDepartment) {
      setFormError('Choose a department.')
      return
    }
    if (!selectedTechnician) {
      setFormError('Choose a technician assigned to this department.')
      return
    }
    if (assignPriority && !assignNote.trim()) {
      setFormError('A reason is required when changing priority during assignment.')
      return
    }
    const payload: AssignReportPayload = {
      technicianId: selectedTechnician,
      departmentId: assignDepartment,
      priority: assignPriority || null,
      note: assignNote.trim() || null,
      rowVersion: report.rowVersion,
    }
    assignMutation.mutate(payload)
  }

  const submitPriority = () => {
    if (overridePriority === report.priority) {
      setFormError('Choose a different priority.')
      return
    }
    if (!overrideReason.trim()) {
      setFormError('A reason is required for a priority override.')
      return
    }
    priorityMutation.mutate({
      priority: overridePriority,
      reason: overrideReason.trim(),
      rowVersion: report.rowVersion,
    })
  }

  const submitDuplicate = () => {
    if (!duplicateMasterId) {
      setFormError('Choose the primary report to keep open.')
      return
    }
    duplicateMutation.mutate({
      masterReportId: duplicateMasterId,
      note: duplicateNote.trim() || undefined,
      rowVersion: report.rowVersion,
    })
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <Link
          to="/reports"
          className="inline-flex items-center gap-1.5 rounded-md text-sm font-medium text-slate-600 hover:text-primary"
        >
          <ArrowLeftIcon className="h-4 w-4" />
          Back to reports
        </Link>
        <p className="text-xs text-slate-500">Submitted {formatRelative(report.submittedAt)}</p>
      </div>

      {conflict ? (
        <Card className="border-red-200 bg-red-50/60">
          <CardBody className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <p className="text-sm font-medium text-red-800">Another edit won this race.</p>
              <p className="mt-1 text-xs text-red-700">
                This report changed since it was opened. Refresh before trying again.
              </p>
            </div>
            <Button variant="secondary" size="sm" onClick={refresh}>
              <RefreshIcon className="h-4 w-4" />
              Refresh report
            </Button>
          </CardBody>
        </Card>
      ) : null}

      <div className="grid items-start gap-6 lg:grid-cols-3">
        <div className="space-y-6 lg:col-span-2">
          <Card>
            <div className="p-6">
              <div className="flex flex-wrap items-center gap-2">
                <span className="rounded-md bg-slate-100 px-2 py-0.5 font-mono text-xs font-medium tracking-wide text-slate-600">
                  {report.referenceNumber}
                </span>
                <StatusBadge status={report.status} />
                <PriorityBadge priority={report.priority} />
                {report.isOverdue ? (
                  <span className="inline-flex items-center gap-1 rounded-full bg-red-50 px-2.5 py-1 text-xs font-medium text-red-700 ring-1 ring-red-200 ring-inset">
                    <AlertTriangleIcon className="h-3.5 w-3.5" />
                    Overdue
                  </span>
                ) : null}
                {report.feedback ? (
                  <span className="inline-flex items-center gap-1 rounded-full bg-green-50 px-2.5 py-1 text-xs font-medium text-green-700 ring-1 ring-green-200 ring-inset">
                    <StarIcon filled className="h-3.5 w-3.5 text-amber-500" />
                    {report.feedback.rating}/5 · Student verified
                  </span>
                ) : null}
              </div>

              <h1 className="mt-4 text-2xl font-semibold tracking-tight text-slate-900">
                {report.title}
              </h1>

              {report.duplicateOf ? (
                <div className="mt-4 rounded-lg border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-900">
                  <p className="font-medium">Duplicate report</p>
                  <p className="mt-1 text-amber-800">
                    This report was linked to primary report{' '}
                    <Link className="font-medium underline" to={`/reports/${report.duplicateOf.id}`}>
                      {report.duplicateOf.referenceNumber}
                    </Link>
                    . Track progress there.
                  </p>
                </div>
              ) : null}

              {report.duplicates && report.duplicates.length > 0 ? (
                <div className="mt-4 rounded-lg border border-slate-200 bg-slate-50 px-4 py-3 text-sm text-slate-800">
                  <p className="font-medium">Linked duplicate reports</p>
                  <div className="mt-2 flex flex-wrap gap-2">
                    {report.duplicates.map((dup) => (
                      <Link
                        key={dup.id}
                        to={`/reports/${dup.id}`}
                        className="inline-flex items-center gap-2 rounded-md border border-slate-200 bg-white px-2.5 py-1 text-xs text-slate-700 hover:border-primary/30 hover:text-primary"
                      >
                        <span className="font-mono">{dup.referenceNumber}</span>
                        <StatusBadge status={dup.status} />
                      </Link>
                    ))}
                  </div>
                </div>
              ) : null}

              <p className="mt-4 text-sm leading-relaxed whitespace-pre-line text-slate-600">
                {report.description}
              </p>

              <dl className="mt-6 grid gap-x-8 gap-y-1 border-t border-line/80 pt-4 sm:grid-cols-2">
                <DetailRow label="Location">
                  <span className="block">{report.location?.name ?? '—'}</span>
                  <span className="block text-xs font-normal text-slate-500">
                    {typeof report.location?.building === 'string'
                      ? report.location.building
                      : (report.location?.building?.name ?? '—')}
                  </span>
                </DetailRow>
                <DetailRow label="Category">{report.category?.name ?? '—'}</DetailRow>
                <DetailRow label="Submitted">{formatDateTime(report.submittedAt)}</DetailRow>
                <DetailRow label="Due">{formatDateTime(report.dueAt)}</DetailRow>
              </dl>
            </div>
          </Card>

          <Card>
            <CardHeader
              title="Photos"
              description={
                report.media.length > 0
                  ? `${report.media.length} attached to this report.`
                  : 'No photos were attached.'
              }
              action={<ImageIcon className="h-4 w-4 text-slate-400" />}
            />
            {report.media.length > 0 ? (
              <div className="grid grid-cols-2 gap-3 p-5 sm:grid-cols-3">
                {report.media.map((media, index) => (
                  <MediaThumb
  key={media.id}
  media={media}
  index={index}
  onRetry={() => {
    void reportQuery.refetch()
  }}
/>
                ))}
              </div>
            ) : (
              <EmptyState
                title="No photos"
                description="Problem and completion photos will appear here."
                icon={<ImageIcon className="h-6 w-6" />}
                className="py-10"
              />
            )}
          </Card>

          <Card>
            <CardHeader
              title="Timeline"
              description="Status history and assignment decisions, newest last."
            />
            <CardBody>
              {report.timeline.length === 0 ? (
                <p className="text-sm text-slate-500">No history has been recorded yet.</p>
              ) : (
                <ol className="relative space-y-6 border-l border-line pl-6">
                  {report.timeline.map((entry, index) => {
                    const sameStatus = entry.oldStatus === entry.newStatus
                    return (
                      <li key={`${entry.at}-${index}`} className="relative">
                        <span
                          className="absolute top-1.5 -left-[27px] h-2.5 w-2.5 rounded-full border-2 border-white bg-primary ring-1 ring-line"
                          aria-hidden="true"
                        />
                        <div className="flex flex-wrap items-center gap-2">
                          <StatusBadge status={entry.newStatus} />
                          <span className="text-xs text-slate-500">
                            {sameStatus
                              ? 'Details updated'
                              : entry.oldStatus
                                ? `Changed from ${STATUS_META[entry.oldStatus]?.label ?? entry.oldStatus}`
                                : 'Report created'}
                          </span>
                        </div>
                        <p className="mt-1.5 flex flex-wrap items-center gap-1.5 text-xs text-slate-500">
                          <CalendarIcon className="h-3.5 w-3.5" />
                          <time dateTime={entry.at}>{formatDateTime(entry.at)}</time>
                          <span aria-hidden="true">·</span>
                          <span>{entry.by ?? 'System'}</span>
                        </p>
                        {entry.note ? (
                          <p className="mt-2 rounded-lg bg-slate-50 px-3 py-2 text-sm leading-relaxed text-slate-600">
                            {entry.note}
                          </p>
                        ) : null}
                      </li>
                    )
                  })}
                </ol>
              )}
            </CardBody>
          </Card>
        </div>

        <div className="space-y-6">
          <Card>
            <CardHeader
              title="Workflow"
              description="Actions are limited to your role and the current status."
            />
            <CardBody className="pt-4">
              <div className="flex flex-wrap items-center gap-2">
                <StatusBadge status={report.status} className="px-3 py-1.5 text-sm" />
              </div>
              {report.isOverdue ? (
                <p className="mt-3 flex items-start gap-1.5 text-sm font-medium text-red-600">
                  <AlertTriangleIcon className="mt-0.5 h-4 w-4 shrink-0" />
                  Overdue by {late} {late === 1 ? 'day' : 'days'}.
                </p>
              ) : (
                <p className="mt-3 text-sm text-slate-500">Due {formatDate(report.dueAt)}.</p>
              )}

              <div className="mt-5 flex flex-col gap-2 border-t border-line/80 pt-4">
                {isAdmin && !terminal ? (
                  <Button
                    variant="secondary"
                    className="w-full"
                    disabled={busy || !canAssign}
                    onClick={() => openDialog('assign')}
                  >
                    Assign department &amp; technician
                  </Button>
                ) : null}
                {targets.length > 0 ? (
                  <Button
                    variant="primary"
                    className="w-full"
                    disabled={busy}
                    onClick={() => openDialog('status')}
                  >
                    Change status
                  </Button>
                ) : null}
                {isAdmin && !terminal ? (
                  <Button
                    variant="ghost"
                    className="w-full"
                    disabled={busy}
                    onClick={() => openDialog('priority')}
                  >
                    Override priority
                  </Button>
                ) : null}
                {isAdmin && !terminal && !report.duplicateOf ? (
                  <Button
                    variant="ghost"
                    className="w-full"
                    disabled={busy}
                    onClick={() => openDialog('duplicate')}
                  >
                    Mark as duplicate
                  </Button>
                ) : null}
                {isReporter && (report.status === 'Submitted' || report.status === 'UnderReview') ? (
                  <Button
                    variant="danger"
                    className="w-full"
                    disabled={busy}
                    onClick={() => openDialog('withdraw')}
                  >
                    Withdraw report
                  </Button>
                ) : null}
                {!isAdmin && !isTechnician && !isReporter ? (
                  <p className="text-xs text-slate-500">You have no workflow actions for this report.</p>
                ) : null}
                {isAdmin && report.status === 'Submitted' ? (
                  <p className="text-xs text-slate-500">
                    Start reviewing this report before assigning a department and technician.
                  </p>
                ) : null}
                {isAdmin && report.status === 'InProgress' ? (
                  <p className="text-xs text-slate-500">
                    Move an in-progress report back to review before assigning it.
                  </p>
                ) : null}
              </div>
            </CardBody>
          </Card>

          <StudentVerificationCard report={report} />

          <Card>
            <CardHeader title="Assignment" />
            <CardBody className="pt-4">
              {report.assignee ? (
                <div className="flex items-center gap-3">
                  <span className="grid h-10 w-10 shrink-0 place-items-center rounded-full bg-primary-soft text-xs font-semibold text-primary-strong">
                    {initials(report.assignee.fullName)}
                  </span>
                  <div className="min-w-0">
                    <p className="truncate text-sm font-medium text-slate-900">
                      {report.assignee.fullName}
                    </p>
                    <p className="text-xs text-slate-500">Technician</p>
                  </div>
                </div>
              ) : (
                <p className="text-sm text-slate-500">No technician has been assigned yet.</p>
              )}

              <dl className="mt-4 divide-y divide-line/70 border-t border-line/80">
                <DetailRow label="Department">{report.department?.name ?? 'Unassigned'}</DetailRow>
                <DetailRow label="Priority">
                  <PriorityBadge priority={report.priority} />
                </DetailRow>
                <DetailRow label="Category">{report.category?.name ?? '—'}</DetailRow>
              </dl>
            </CardBody>
          </Card>

          <Card>
            <CardHeader title="Reporter" />
            <CardBody className="pt-4">
              <div className="flex items-center gap-3">
                <span className="grid h-10 w-10 shrink-0 place-items-center rounded-full bg-slate-100 text-xs font-semibold text-slate-600">
                  {initials(report.reporter?.fullName)}
                </span>
                <div className="min-w-0">
                  <p className="truncate text-sm font-medium text-slate-900">
                    {report.reporter?.fullName ?? 'Unknown reporter'}
                  </p>
                  <p className="text-xs text-slate-500">Submitted the report</p>
                </div>
              </div>
            </CardBody>
          </Card>

          <Card>
            <CardHeader title="SLA" />
            <CardBody className="pt-2">
              <dl className="divide-y divide-line/70">
                <DetailRow label="Submitted">{formatDateTime(report.submittedAt)}</DetailRow>
                <DetailRow label="First response">
                  {formatDateTime(report.firstResponseAt)}
                </DetailRow>
                <DetailRow label="Due" danger={report.isOverdue}>
                  {formatDateTime(report.dueAt)}
                </DetailRow>
                <DetailRow label="Resolved">{formatDateTime(report.resolvedAt)}</DetailRow>
              </dl>
            </CardBody>
          </Card>
        </div>
      </div>

      <Modal
        open={dialog === 'assign'}
        onClose={() => setDialog(null)}
        title="Assign this report"
        description="Choose a department and technician. Both are recorded in the audit trail."
        footer={
          <>
            <Button variant="ghost" onClick={() => setDialog(null)} disabled={busy}>
              Cancel
            </Button>
            <Button
              onClick={submitAssignment}
              loading={assignMutation.isPending}
              disabled={busy || !selectedTechnician || !assignDepartment}
            >
              Assign report
            </Button>
          </>
        }
      >
        <FormError message={formError} />
        <div className="space-y-4">
          <Field label="Department" htmlFor="assign-department">
            <Select
              id="assign-department"
              value={assignDepartment}
              onChange={(event) => {
                setAssignDepartment(event.target.value)
                setAssignTechnician('')
              }}
              disabled={departmentsQuery.isPending}
            >
              <option value="">
                {departmentsQuery.isPending ? 'Loading departments…' : 'Choose a department'}
              </option>
              {departments.map((department) => (
                <option key={department.id} value={department.id}>
                  {department.name}
                </option>
              ))}
            </Select>
          </Field>
          <Field
            label="Technician"
            htmlFor="assign-technician"
            hint="Only technicians assigned to the selected department are shown."
          >
            <Select
              id="assign-technician"
              value={selectedTechnician}
              onChange={(event) => setAssignTechnician(event.target.value)}
              disabled={staffQuery.isPending || !assignDepartment || technicians.length === 0}
            >
              <option value="">
                {staffQuery.isPending
                  ? 'Loading technicians…'
                  : technicians.length === 0
                    ? 'No technician in this department'
                    : 'Choose a technician'}
              </option>
              {technicians.map((user) => (
                <option key={user.id} value={user.id}>
                  {user.fullName}
                </option>
              ))}
            </Select>
          </Field>
          <Field
            label="Priority override (optional)"
            htmlFor="assign-priority"
            hint="A reason is required whenever the priority changes."
          >
            <Select
              id="assign-priority"
              value={assignPriority}
              onChange={(event) => setAssignPriority(event.target.value as Priority | '')}
            >
              <option value="">Keep {report.priority}</option>
              {PRIORITIES.map((priority) => (
                <option key={priority} value={priority}>
                  {PRIORITY_META[priority].label}
                </option>
              ))}
            </Select>
          </Field>
          <Field label="Note (optional)" htmlFor="assign-note">
            <textarea
              id="assign-note"
              className={cn(inputBase, 'h-auto min-h-[6rem] py-2')}
              value={assignNote}
              onChange={(event) => setAssignNote(event.target.value)}
              placeholder="Why this technician, or why the priority changed"
            />
          </Field>
        </div>
      </Modal>

      <Modal
        open={dialog === 'status'}
        onClose={() => setDialog(null)}
        title="Change status"
        description={`Current status: ${STATUS_META[report.status].label}.`}
        footer={
          <>
            <Button variant="ghost" onClick={() => setDialog(null)} disabled={busy}>
              Cancel
            </Button>
            <Button onClick={submitStatus} loading={statusMutation.isPending} disabled={busy}>
              Apply change
            </Button>
          </>
        }
      >
        <FormError message={formError} />
        <div className="space-y-4">
          <Field label="Move to" htmlFor="status-target">
            <Select
              id="status-target"
              value={statusTarget}
              onChange={(event) => {
                const next = event.target.value as ReportStatus
                setStatusTarget(next)
                setEvidenceIds(completionMedia.map((media) => media.id))
              }}
            >
              {targets.map((target) => (
                <option key={target} value={target}>
                  {STATUS_ACTION[target]}
                </option>
              ))}
            </Select>
          </Field>
          <Field
            label={requiresReason(report.status, statusTarget) ? 'Reason (required)' : 'Note (optional)'}
            htmlFor="status-note"
            hint={
              statusTarget === 'Reopened'
                ? 'Reopening increments the reopen count and returns the report to the workflow.'
                : undefined
            }
          >
            <textarea
              id="status-note"
              className={cn(inputBase, 'h-auto min-h-[6rem] py-2')}
              value={reason}
              onChange={(event) => setReason(event.target.value)}
              placeholder="Explain this decision"
            />
          </Field>
          {statusTarget === 'PendingVerification' ? (
            <fieldset>
              <legend className="mb-1.5 text-sm font-medium text-slate-700">
                Completion evidence
              </legend>
              {completionMedia.length === 0 ? (
                <p className="rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-xs text-amber-800">
                  Upload a completion photo before submitting this task for verification.
                </p>
              ) : (
                <div className="space-y-2">
                  {completionMedia.map((media, index) => (
                    <label key={media.id} className="flex items-center gap-2 text-sm text-slate-700">
                      <input
                        type="checkbox"
                        className="h-4 w-4 accent-primary"
                        checked={evidenceIds.includes(media.id)}
                        onChange={(event) =>
                          setEvidenceIds((current) =>
                            event.target.checked
                              ? [...current, media.id]
                              : current.filter((value) => value !== media.id),
                          )
                        }
                      />
                      Completion photo {index + 1}
                    </label>
                  ))}
                </div>
              )}
            </fieldset>
          ) : null}
        </div>
      </Modal>

      <Modal
        open={dialog === 'priority'}
        onClose={() => setDialog(null)}
        title="Override priority"
        description="The SLA deadline is recomputed from the original submission time."
        footer={
          <>
            <Button variant="ghost" onClick={() => setDialog(null)} disabled={busy}>
              Cancel
            </Button>
            <Button onClick={submitPriority} loading={priorityMutation.isPending} disabled={busy}>
              Save priority
            </Button>
          </>
        }
      >
        <FormError message={formError} />
        <div className="space-y-4">
          <Field label="New priority" htmlFor="priority-value">
            <Select
              id="priority-value"
              value={overridePriority}
              onChange={(event) => setOverridePriority(event.target.value as Priority)}
            >
              {PRIORITIES.map((priority) => (
                <option key={priority} value={priority}>
                  {PRIORITY_META[priority].label}
                  {priority === report.priority ? ' (current)' : ''}
                </option>
              ))}
            </Select>
          </Field>
          <Field label="Reason (required)" htmlFor="priority-reason">
            <textarea
              id="priority-reason"
              className={cn(inputBase, 'h-auto min-h-[6rem] py-2')}
              value={overrideReason}
              onChange={(event) => setOverrideReason(event.target.value)}
              placeholder="Why is this priority changing?"
            />
          </Field>
        </div>
      </Modal>

      <Modal
        open={dialog === 'withdraw'}
        onClose={() => setDialog(null)}
        title="Withdraw this report?"
        description="Withdrawn reports are closed and cannot be edited afterwards."
        footer={
          <>
            <Button variant="ghost" onClick={() => setDialog(null)} disabled={busy}>
              Keep report
            </Button>
            <Button
              variant="danger"
              loading={withdrawMutation.isPending}
              disabled={busy}
              onClick={() => withdrawMutation.mutate(report.rowVersion)}
            >
              Withdraw report
            </Button>
          </>
        }
      >
        <FormError message={formError} />
        <p className="flex items-start gap-2 text-sm text-slate-600">
          <CheckCircleIcon className="mt-0.5 h-4 w-4 shrink-0 text-slate-400" />
          Only you, as the reporter, can withdraw this report while it is still in review.
        </p>
      </Modal>

      <Modal
        open={dialog === 'duplicate'}
        onClose={() => setDialog(null)}
        title="Mark as duplicate"
        description="Close this report as a duplicate and link it to the primary report. The reporter will receive updates from the primary report."
        footer={
          <>
            <Button variant="ghost" onClick={() => setDialog(null)} disabled={busy}>Cancel</Button>
            <Button loading={duplicateMutation.isPending} disabled={busy} onClick={submitDuplicate}>Mark duplicate</Button>
          </>
        }
      >
        <FormError message={formError} />
        <div className="space-y-4">
          <Field label="Primary report" htmlFor="duplicate-master">
            <Select id="duplicate-master" value={duplicateMasterId} onChange={(e) => setDuplicateMasterId(e.target.value)}>
              <option value="">Select primary report...</option>
              {duplicateCandidates.map((item) => (
                <option key={item.id} value={item.id}>{item.referenceNumber} - {item.title}</option>
              ))}
            </Select>
          </Field>
          {duplicateCandidatesQuery.isPending ? <p className="text-xs text-slate-500">Loading possible duplicates...</p> : null}
          {!duplicateCandidatesQuery.isPending && duplicateCandidates.length === 0 ? (
            <p className="text-xs text-slate-500">No open same-location/category reports found. Use the reports queue to pick the primary report if it is elsewhere.</p>
          ) : null}
          <Field label="Note (optional)" htmlFor="duplicate-note">
            <textarea id="duplicate-note" rows={3} value={duplicateNote} onChange={(e) => setDuplicateNote(e.target.value)} placeholder="Why is this the same issue?" className={inputBase} />
          </Field>
        </div>
      </Modal>
    </div>
  )
}
