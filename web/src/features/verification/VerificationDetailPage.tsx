import { useRef, useState, type ReactNode } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Link, useParams, useSearchParams } from 'react-router-dom'
import {
  AlertTriangleIcon,
  ArrowLeftIcon,
  CalendarIcon,
  CheckCircleIcon,
  ClockIcon,
  ImageIcon,
  RefreshIcon,
} from '@/components/icons'
import { NeutralBadge, PriorityBadge, StatusBadge } from '@/components/ui/Badge'
import { Button } from '@/components/ui/Button'
import { Card, CardBody, CardHeader } from '@/components/ui/Card'
import { Field } from '@/components/ui/Field'
import { LinkButton } from '@/components/ui/LinkButton'
import { Modal } from '@/components/ui/Modal'
import { PageHeader } from '@/components/ui/PageHeader'
import { CardSkeleton, Skeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { api, isApiError } from '@/lib/api'
import { cn } from '@/lib/cn'
import { resolveMediaUrl } from '@/lib/config'
import {
  buildingLabel,
  formatDateTime,
  formatNumber,
  formatRelative,
  initials,
} from '@/lib/format'
import { STATUS_META } from '@/lib/status'
import { inputBase } from '@/lib/styles'
import type {
  ReportDetail,
  ReportMedia,
  VerificationDecisionPayload,
  WorkUpdate,
} from '@/lib/types'

type Decision = 'resolve' | 'return' | null

function messageOf(error: unknown): string {
  if (isApiError(error)) return error.message
  return error instanceof Error ? error.message : 'The request could not be completed.'
}

function humanize(value: string): string {
  return value.replace(/([a-z0-9])([A-Z])/g, '$1 $2')
}

function authorName(author: WorkUpdate['author']): string {
  if (!author) return 'System'
  return typeof author === 'string' ? author : author.fullName
}

function DetailSkeleton() {
  return (
    <div className="space-y-6" aria-hidden="true">
      <Skeleton className="h-4 w-52" />
      <div className="grid gap-6 lg:grid-cols-3">
        <div className="space-y-6 lg:col-span-2">
          <Card>
            <div className="space-y-4 p-6">
              <Skeleton className="h-3 w-28" />
              <Skeleton className="h-7 w-3/4" />
              <Skeleton className="h-4 w-full" />
              <Skeleton className="h-4 w-2/3" />
            </div>
          </Card>
          <Card>
            <div className="grid grid-cols-3 gap-3 p-5">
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

/** Compact version of the report detail MediaThumb, scoped to verification. */
function VerificationMediaThumb({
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

function DetailRow({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="flex items-start justify-between gap-4 py-2.5">
      <dt className="text-sm text-slate-500">{label}</dt>
      <dd className="text-right text-sm font-medium text-slate-900">{children}</dd>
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

export function VerificationDetailPage() {
  const { id = '' } = useParams()
  const [searchParams] = useSearchParams()
  // Carried from the queue link for comparison only; decisions always use the
  // row version returned by getReport (or by the latest decision).
  const queuedRowVersion = searchParams.get('rowVersion')
  const queryClient = useQueryClient()

  const [decision, setDecision] = useState<Decision>(null)
  const [note, setNote] = useState('')
  const [formError, setFormError] = useState<string | null>(null)
  const [conflict, setConflict] = useState(false)
  const [success, setSuccess] = useState<string | null>(null)

  const reportQuery = useQuery({
    queryKey: ['report', id],
    queryFn: () => api.getReport(id),
    enabled: id.length > 0,
  })

  const workUpdatesQuery = useQuery({
    queryKey: ['work-updates', id],
    queryFn: () => api.getWorkUpdates(id),
    enabled: id.length > 0,
  })

  const onError = (error: unknown) => {
    if (isApiError(error) && error.status === 409 && error.code === 'stale_row') {
      setConflict(true)
      setFormError(null)
      return
    }
    setFormError(messageOf(error))
  }

  const onDecisionSuccess = (updated: ReportDetail, message: string) => {
    queryClient.setQueryData(['report', id], updated)
    void queryClient.invalidateQueries({ queryKey: ['verification'] })
    void queryClient.invalidateQueries({ queryKey: ['reports'] })
    void queryClient.invalidateQueries({ queryKey: ['analytics'] })
    setDecision(null)
    setNote('')
    setFormError(null)
    setConflict(false)
    setSuccess(message)
  }

  const resolveMutation = useMutation({
    mutationFn: (payload: VerificationDecisionPayload) => api.resolveReport(id, payload),
    onSuccess: (updated) =>
      onDecisionSuccess(
        updated,
        'Report resolved. It has left the verification queue.',
      ),
    onError,
  })

  const returnMutation = useMutation({
    mutationFn: (payload: VerificationDecisionPayload) => api.returnReportToWork(id, payload),
    onSuccess: (updated) =>
      onDecisionSuccess(
        updated,
        'Report returned to In progress. It has left the verification queue.',
      ),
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
          to="/verification"
          className="inline-flex items-center gap-1.5 rounded-md text-sm font-medium text-slate-600 hover:text-primary"
        >
          <ArrowLeftIcon className="h-4 w-4" />
          Back to verification queue
        </Link>
        <Card>
          {notFound ? (
            <EmptyState
              title="Report not found"
              description="It may have been withdrawn, decided already, or belong to another university."
              icon={<AlertTriangleIcon className="h-6 w-6" />}
              action={<LinkButton to="/verification">Back to the verification queue</LinkButton>}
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

  const report = reportQuery.data
  if (!report) return null

  const completionMedia = report.media.filter((media) => media.kind === 'Completion')
  const workUpdates = workUpdatesQuery.data ?? []
  const canDecide = report.status === 'PendingVerification'
  const busy = resolveMutation.isPending || returnMutation.isPending

  const openDecision = (next: Decision) => {
    setSuccess(null)
    setConflict(false)
    setFormError(null)
    setNote('')
    setDecision(next)
  }

  const refresh = () => {
    setConflict(false)
    setFormError(null)
    setSuccess(null)
    void reportQuery.refetch()
    void workUpdatesQuery.refetch()
  }

  const submitResolve = () => {
    resolveMutation.mutate({ note: note.trim() || undefined, rowVersion: report.rowVersion })
  }

  const submitReturn = () => {
    if (!note.trim()) {
      setFormError('Enter a reason before returning this report to work.')
      return
    }
    returnMutation.mutate({ note: note.trim(), rowVersion: report.rowVersion })
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <Link
          to="/verification"
          className="inline-flex items-center gap-1.5 rounded-md text-sm font-medium text-slate-600 hover:text-primary"
        >
          <ArrowLeftIcon className="h-4 w-4" />
          Back to verification queue
        </Link>
        <p className="text-xs text-slate-500">Submitted {formatRelative(report.submittedAt)}</p>
      </div>

      <PageHeader
        title={report.title}
        description={`${report.referenceNumber} · Review the completed work before deciding.`}
        actions={
          <>
            <StatusBadge status={report.status} className="px-3 py-1.5 text-sm" />
            <PriorityBadge priority={report.priority} />
          </>
        }
      />

      {success ? (
        <Card className="border-green-200 bg-green-50/60">
          <CardBody className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <p className="text-sm font-medium text-green-800">Decision saved</p>
              <p className="mt-1 text-xs text-green-700">{success}</p>
            </div>
            <LinkButton to="/verification" size="sm">
              Back to verification queue
            </LinkButton>
          </CardBody>
        </Card>
      ) : null}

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

      {!canDecide && !success ? (
        <Card className="border-amber-200 bg-amber-50/60">
          <CardBody>
            <p className="text-sm font-medium text-amber-800">
              This report is no longer awaiting verification.
            </p>
            <p className="mt-1 text-xs text-amber-700">
              Current status: {STATUS_META[report.status]?.label ?? report.status}. Verification
              actions are unavailable.
            </p>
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
                {report.isOverdue ? (
                  <span className="inline-flex items-center gap-1 rounded-full bg-red-50 px-2.5 py-1 text-xs font-medium text-red-700 ring-1 ring-red-200 ring-inset">
                    <AlertTriangleIcon className="h-3.5 w-3.5" />
                    Overdue
                  </span>
                ) : null}
              </div>

              <p className="mt-4 text-sm leading-relaxed whitespace-pre-line text-slate-600">
                {report.description}
              </p>

              <dl className="mt-6 grid gap-x-8 gap-y-1 border-t border-line/80 pt-4 sm:grid-cols-2">
                <DetailRow label="Location">
                  <span className="block">{report.location?.name ?? '—'}</span>
                  <span className="block text-xs font-normal text-slate-500">
                    {buildingLabel(report.location)}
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
              title="Completion photos"
              description={
                completionMedia.length > 0
                  ? `${completionMedia.length} photo${completionMedia.length === 1 ? '' : 's'} supplied by the technician.`
                  : 'No completion photos were supplied.'
              }
              action={<ImageIcon className="h-4 w-4 text-slate-400" />}
            />
            {completionMedia.length > 0 ? (
              <div className="grid grid-cols-2 gap-3 p-5 sm:grid-cols-3">
                {completionMedia.map((media, index) => (
                  <VerificationMediaThumb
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
                title="No completion photos"
                description="Ask the technician for evidence before resolving this report."
                icon={<ImageIcon className="h-6 w-6" />}
                className="py-10"
              />
            )}
          </Card>

          <Card>
            <CardHeader
              title="Internal work notes & time logs"
              description="Recorded by technicians while working on this report."
            />
            <CardBody>
              {workUpdatesQuery.isPending ? (
                <CardSkeleton lines={4} />
              ) : workUpdatesQuery.isError ? (
                <ErrorState
                  title="Could not load work notes"
                  message={workUpdatesQuery.error.message}
                  onRetry={() => {
                    void workUpdatesQuery.refetch()
                  }}
                />
              ) : workUpdates.length === 0 ? (
                <EmptyState
                  title="No work notes yet"
                  description="Technician notes and logged time will appear here once work is recorded."
                  icon={<ClockIcon className="h-6 w-6" />}
                  className="py-10"
                />
              ) : (
                <ul className="divide-y divide-line/80">
                  {workUpdates.map((update) => (
                    <li key={update.id} className="py-4 first:pt-0 last:pb-0">
                      <div className="flex flex-wrap items-center gap-2">
                        <NeutralBadge>{humanize(update.type)}</NeutralBadge>
                        {update.isInternal ? (
                          <NeutralBadge className="bg-purple-50 text-purple-700 ring-purple-200">
                            Internal
                          </NeutralBadge>
                        ) : null}
                        <span className="ml-auto inline-flex items-center gap-1 text-xs text-slate-500">
                          <ClockIcon className="h-3.5 w-3.5" />
                          {update.minutesSpent == null
                            ? '—'
                            : `${formatNumber(update.minutesSpent)} min`}
                        </span>
                      </div>
                      <p className="mt-2 text-sm leading-relaxed whitespace-pre-line text-slate-700">
                        {update.description}
                      </p>
                      <div className="mt-2 flex flex-wrap items-center gap-2 text-xs text-slate-500">
                        <span className="font-medium text-slate-600">
                          {authorName(update.author)}
                        </span>
                        <span aria-hidden="true">·</span>
                        <time dateTime={update.createdAt}>
                          {formatDateTime(update.createdAt)}
                        </time>
                        {update.statusFrom || update.statusTo ? (
                          <>
                            <span aria-hidden="true">·</span>
                            <span className="inline-flex flex-wrap items-center gap-1.5">
                              {update.statusFrom ? (
                                <StatusBadge status={update.statusFrom} />
                              ) : (
                                <span>Start</span>
                              )}
                              <span aria-hidden="true">→</span>
                              {update.statusTo ? (
                                <StatusBadge status={update.statusTo} />
                              ) : (
                                <span>—</span>
                              )}
                            </span>
                          </>
                        ) : null}
                      </div>
                    </li>
                  ))}
                </ul>
              )}
            </CardBody>
          </Card>

          <Card>
            <CardHeader
              title="Report history"
              description="Status changes and decisions, oldest first."
            />
            <CardBody>
              {report.timeline.length === 0 ? (
                <p className="text-sm text-slate-500">No history has been recorded yet.</p>
              ) : (
                <ol className="relative space-y-6 border-l border-line pl-6">
                  {report.timeline.map((entry, index) => (
                    <li key={`${entry.at}-${index}`} className="relative">
                      <span
                        className="absolute top-1.5 -left-[27px] h-2.5 w-2.5 rounded-full border-2 border-white bg-primary ring-1 ring-line"
                        aria-hidden="true"
                      />
                      <div className="flex flex-wrap items-center gap-2">
                        <StatusBadge status={entry.newStatus} />
                        <span className="text-xs text-slate-500">
                          {entry.oldStatus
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
                  ))}
                </ol>
              )}
            </CardBody>
          </Card>
        </div>

        <div className="space-y-6">
          <Card>
            <CardHeader
              title="Verification decision"
              description="Check the technician's completion photos and work notes, then approve the fix or return it for more work."
            />
            <CardBody className="pt-4">
              <div className="flex flex-col gap-2">
                <Button
                  className="w-full"
                  disabled={!canDecide || busy}
                  onClick={() => openDecision('resolve')}
                >
                  <CheckCircleIcon className="h-4 w-4" />
                  Approve fix
                </Button>
                <Button
                  variant="secondary"
                  className="w-full"
                  disabled={!canDecide || busy}
                  onClick={() => openDecision('return')}
                >
                  <RefreshIcon className="h-4 w-4" />
                  Return to InProgress
                </Button>
              </div>

              <dl className="mt-4 divide-y divide-line/70 border-t border-line/80">
                <DetailRow label="Current status">
                  <StatusBadge status={report.status} />
                </DetailRow>
                <DetailRow label="Row version">
                  <span className="font-mono text-xs text-slate-600" title={report.rowVersion}>
                    {report.rowVersion}
                  </span>
                </DetailRow>
              </dl>

              {queuedRowVersion && queuedRowVersion !== report.rowVersion ? (
                <p className="mt-3 rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-xs text-amber-800">
                  The queue snapshot is outdated. Decisions use the fresh row version above.
                </p>
              ) : null}
            </CardBody>
          </Card>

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
                    <p className="text-xs text-slate-500">Assigned technician</p>
                  </div>
                </div>
              ) : (
                <p className="text-sm text-slate-500">No technician has been assigned.</p>
              )}

              <dl className="mt-4 divide-y divide-line/70 border-t border-line/80">
                <DetailRow label="Department">{report.department?.name ?? 'Unassigned'}</DetailRow>
                <DetailRow label="Priority">
                  <PriorityBadge priority={report.priority} />
                </DetailRow>
                <DetailRow label="Category">{report.category?.name ?? '—'}</DetailRow>
                <DetailRow label="Due">{formatDateTime(report.dueAt)}</DetailRow>
              </dl>
            </CardBody>
          </Card>
        </div>
      </div>

      <Modal
        open={decision === 'resolve'}
        onClose={() => setDecision(null)}
        title="Approve this fix?"
        description="The report will be closed as Resolved, leave the verification queue and ask the reporter whether the problem is solved."
        footer={
          <>
            <Button variant="ghost" onClick={() => setDecision(null)} disabled={busy}>
              Cancel
            </Button>
            <Button onClick={submitResolve} loading={resolveMutation.isPending} disabled={busy}>
              Approve fix
            </Button>
          </>
        }
      >
        <FormError message={formError} />
        <Field label="Note (optional)" htmlFor="verification-resolve-note">
          <textarea
            id="verification-resolve-note"
            className={cn(inputBase, 'h-auto min-h-[6rem] py-2')}
            value={note}
            onChange={(event) => setNote(event.target.value)}
            placeholder="Optional closing note"
          />
        </Field>
      </Modal>

      <Modal
        open={decision === 'return'}
        onClose={() => setDecision(null)}
        title="Return to InProgress?"
        description="The technician can resume work. The reason is recorded in the report history."
        footer={
          <>
            <Button variant="ghost" onClick={() => setDecision(null)} disabled={busy}>
              Cancel
            </Button>
            <Button
              variant="secondary"
              onClick={submitReturn}
              loading={returnMutation.isPending}
              disabled={busy || !note.trim()}
            >
              Return to InProgress
            </Button>
          </>
        }
      >
        <FormError message={formError} />
        <Field
          label="Reason (required)"
          htmlFor="verification-return-note"
          hint="Explain what still needs work before this report is verified."
        >
          <textarea
            id="verification-return-note"
            className={cn(inputBase, 'h-auto min-h-[6rem] py-2')}
            value={note}
            onChange={(event) => setNote(event.target.value)}
            placeholder="Why is this work not ready yet?"
          />
        </Field>
        {!note.trim() ? (
          <p className="mt-2 text-xs text-slate-500">
            Enter a reason to enable the return action.
          </p>
        ) : null}
      </Modal>
    </div>
  )
}
