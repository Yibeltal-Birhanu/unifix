import { CheckCircleIcon, ClockIcon, RefreshIcon, StarIcon } from '@/components/icons'
import { Card, CardBody, CardHeader } from '@/components/ui/Card'
import { cn } from '@/lib/cn'
import { formatDateTime } from '@/lib/format'
import type { ReportDetail } from '@/lib/types'

/**
 * Displays the student's post-resolution confirmation ("Is the problem solved?")
 * and 1-5 rating/feedback for both Admin and Technician viewers.
 */
export function StudentVerificationCard({ report }: { report: ReportDetail }) {
  const feedback = report.feedback
  const isResolved = report.status === 'Resolved'
  const isReopened = report.status === 'Reopened'

  if (!feedback && !isResolved && !isReopened) {
    return null
  }

  const feedbackDate = feedback?.createdAt ?? feedback?.submittedAt ?? null
  const latestReopenNote = isReopened
    ? [...report.timeline].reverse().find((entry) => entry.newStatus === 'Reopened')?.note
    : null

  return (
    <Card>
      <CardHeader
        title="Student verification"
        description="Post-resolution confirmation and rating from the reporter."
      />
      <CardBody className="space-y-4 pt-4">
        {feedback ? (
          <>
            <div className="flex flex-wrap items-center justify-between gap-2">
              <span
                className={cn(
                  'inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-xs font-medium ring-1 ring-inset',
                  isReopened
                    ? 'bg-amber-50 text-amber-800 ring-amber-200'
                    : 'bg-green-50 text-green-700 ring-green-200',
                )}
              >
                {isReopened ? (
                  <RefreshIcon className="h-3.5 w-3.5" />
                ) : (
                  <CheckCircleIcon className="h-3.5 w-3.5" />
                )}
                {isReopened ? 'Reopened after rating' : 'Verified by student'}
              </span>
              {feedbackDate ? (
                <time dateTime={feedbackDate} className="text-xs text-slate-500">
                  {formatDateTime(feedbackDate)}
                </time>
              ) : null}
            </div>

            <div className="flex items-center gap-1.5" aria-label={`Rated ${feedback.rating} out of 5`}>
              <div className="flex items-center gap-0.5">
                {[1, 2, 3, 4, 5].map((star) => (
                  <StarIcon
                    key={star}
                    filled={star <= feedback.rating}
                    className={cn(
                      'h-4 w-4',
                      star <= feedback.rating ? 'text-amber-500' : 'text-slate-300',
                    )}
                  />
                ))}
              </div>
              <span className="ml-1 text-sm font-semibold text-slate-900 tabular-nums">
                {feedback.rating}/5
              </span>
            </div>

            {feedback.comment ? (
              <blockquote className="rounded-lg border border-line/80 bg-slate-50 px-3.5 py-2.5 text-sm leading-relaxed text-slate-700">
                “{feedback.comment}”
              </blockquote>
            ) : (
              <p className="text-xs text-slate-500">No written comment was provided.</p>
            )}
          </>
        ) : isReopened ? (
          <>
            <span className="inline-flex items-center gap-1.5 rounded-full bg-amber-50 px-2.5 py-1 text-xs font-medium text-amber-800 ring-1 ring-amber-200 ring-inset">
              <RefreshIcon className="h-3.5 w-3.5" />
              Reopened by student
            </span>
            <p className="text-sm leading-relaxed text-slate-600">
              {latestReopenNote
                ? latestReopenNote
                : 'The student reported that the issue still needs attention.'}
            </p>
          </>
        ) : (
          <>
            <span className="inline-flex items-center gap-1.5 rounded-full bg-amber-50 px-2.5 py-1 text-xs font-medium text-amber-800 ring-1 ring-amber-200 ring-inset">
              <ClockIcon className="h-3.5 w-3.5" />
              Awaiting student verification
            </span>
            <p className="text-sm leading-relaxed text-slate-600">
              The fix was approved by the maintenance office. The student has not yet confirmed the
              result or submitted a rating.
            </p>
          </>
        )}
      </CardBody>
    </Card>
  )
}
