import type { ReactNode } from 'react'
import { ShieldIcon, WrenchIcon } from '@/components/icons'
import { Card, CardBody } from '@/components/ui/Card'
import { LinkButton } from '@/components/ui/LinkButton'
import { useAuth } from '@/lib/auth-context'
import { hasAnyRole } from '@/lib/roles'
import type { UserRole } from '@/lib/types'

/** Hides privileged routes from users without one of the required roles. */
export function RequireRoles({
  allowed,
  children,
}: {
  allowed: readonly UserRole[]
  children: ReactNode
}) {
  const { session } = useAuth()

  if (session && hasAnyRole(session.user.roles, allowed)) return <>{children}</>

  return (
    <Card className="mx-auto max-w-lg">
      <CardBody className="flex flex-col items-center py-12 text-center">
        <span className="mb-4 grid h-12 w-12 place-items-center rounded-full bg-slate-100 text-slate-500">
          <ShieldIcon className="h-6 w-6" />
        </span>
        <h1 className="text-lg font-semibold text-slate-900">Not available for your role</h1>
        <p className="mt-2 max-w-sm text-sm text-slate-500">
          This area is restricted to {allowed.join(' and ')} accounts. Ask your maintenance
          office if you believe you should have access.
        </p>
        <LinkButton to="/dashboard" className="mt-6">
          <WrenchIcon className="h-4 w-4" />
          Back to dashboard
        </LinkButton>
      </CardBody>
    </Card>
  )
}
