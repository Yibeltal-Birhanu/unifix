import { CheckCircleIcon, ClockIcon } from '@/components/icons'
import { Card } from '@/components/ui/Card'
import { PageHeader } from '@/components/ui/PageHeader'

export interface PlaceholderPageProps {
  title: string
  description: string
  week: number
  summary: string
  bullets: string[]
}

export function PlaceholderPage({
  title,
  description,
  week,
  summary,
  bullets,
}: PlaceholderPageProps) {
  return (
    <div className="space-y-6">
      <PageHeader title={title} description={description} />

      <Card>
        <div className="flex flex-col items-center px-6 py-16 text-center">
          <span className="mb-5 inline-flex items-center gap-2 rounded-full border border-line bg-slate-50 px-3 py-1 text-xs font-medium text-slate-600">
            <ClockIcon className="h-3.5 w-3.5" />
            Coming in week {week}
          </span>
          <h2 className="max-w-lg text-xl font-semibold tracking-tight text-slate-900">
            This screen is next in the build plan.
          </h2>
          <p className="mt-2 max-w-xl text-sm leading-relaxed text-slate-500">{summary}</p>

          <ul className="mt-8 grid w-full max-w-xl gap-3 text-left sm:grid-cols-2">
            {bullets.map((bullet) => (
              <li
                key={bullet}
                className="flex items-start gap-2.5 rounded-lg border border-line bg-slate-50/60 px-3.5 py-3 text-sm text-slate-600"
              >
                <CheckCircleIcon className="mt-0.5 h-4 w-4 shrink-0 text-primary" />
                <span>{bullet}</span>
              </li>
            ))}
          </ul>
        </div>
      </Card>
    </div>
  )
}
