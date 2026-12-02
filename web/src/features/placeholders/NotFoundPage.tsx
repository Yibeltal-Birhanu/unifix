import { AlertTriangleIcon } from '@/components/icons'
import { Card } from '@/components/ui/Card'
import { LinkButton } from '@/components/ui/LinkButton'
import { PageHeader } from '@/components/ui/PageHeader'
import { EmptyState } from '@/components/ui/States'

export function NotFoundPage() {
  return (
    <div className="space-y-6">
      <PageHeader
        title="Page not found"
        description="The address may be wrong, or the screen may have moved."
      />
      <Card>
        <EmptyState
          title="Nothing at this address"
          description="Use the sidebar to get back to the report queue or the dashboard."
          icon={<AlertTriangleIcon className="h-6 w-6" />}
          action={<LinkButton to="/dashboard">Go to dashboard</LinkButton>}
        />
      </Card>
    </div>
  )
}
