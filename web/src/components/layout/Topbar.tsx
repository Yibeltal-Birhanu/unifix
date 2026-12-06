import { useState, type ReactNode } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { CheckCircleIcon, LogoutIcon, MenuIcon, ReportsIcon } from '@/components/icons'
import { Button } from '@/components/ui/Button'
import { useNewReportsCount } from '@/features/reports/useNewReportsCount'
import { usePendingVerificationCount } from '@/features/verification/usePendingVerificationCount'
import { useAuth } from '@/lib/auth-context'
import { cn } from '@/lib/cn'
import { initials } from '@/lib/format'
import { hasAnyRole } from '@/lib/roles'
import { focusRing } from '@/lib/styles'

function TopbarBadgeLink({
  to,
  count,
  title,
  ariaLabel,
  icon,
}: {
  to: string
  count: number
  title: string
  ariaLabel: string
  icon: ReactNode
}) {
  return (
    <Link
      to={to}
      title={title}
      aria-label={ariaLabel}
      className={cn(
        'relative grid h-9 w-9 place-items-center rounded-lg text-slate-600 transition-colors hover:bg-slate-100 hover:text-slate-900',
        focusRing,
      )}
    >
      {icon}
      {count > 0 ? (
        <span
          aria-hidden="true"
          className="absolute -top-1 -right-1 inline-flex h-[18px] min-w-[18px] items-center justify-center rounded-full bg-red-600 px-1 text-[10px] leading-none font-bold text-white tabular-nums ring-2 ring-white"
        >
          {count > 99 ? '99+' : count}
        </span>
      ) : null}
    </Link>
  )
}

export function Topbar({ onOpenSidebar }: { onOpenSidebar: () => void }) {
  const { session, signOut } = useAuth()
  const navigate = useNavigate()
  const [signingOut, setSigningOut] = useState(false)
  const newReportsCount = useNewReportsCount()
  const pendingVerificationCount = usePendingVerificationCount()

  const user = session?.user
  const university = user?.university
  const role = user?.roles?.[0] ?? 'Admin'
  const isAdmin = hasAnyRole(user?.roles, ['Admin'])

  async function handleSignOut() {
    setSigningOut(true)
    try {
      await signOut()
    } finally {
      setSigningOut(false)
      navigate('/login', { replace: true })
    }
  }

  return (
    <header className="sticky top-0 z-20 border-b border-line bg-white/90 backdrop-blur">
      <div className="flex h-16 items-center justify-between gap-4 px-4 sm:px-6 lg:px-8">
        <div className="flex min-w-0 items-center gap-3">
          <button
            type="button"
            onClick={onOpenSidebar}
            className={cn(
              'grid h-10 w-10 shrink-0 place-items-center rounded-lg text-slate-600 hover:bg-slate-100 hover:text-slate-900 lg:hidden',
              focusRing,
            )}
            aria-label="Open navigation"
            aria-controls="app-sidebar"
          >
            <MenuIcon className="h-5 w-5" />
          </button>

          <div className="min-w-0">
            <p className="truncate text-sm font-semibold text-slate-900">
              {university?.name ?? 'UniFix'}
            </p>
            <p className="truncate text-xs text-slate-500">Campus operations</p>
          </div>
          {university?.code ? (
            <span className="hidden rounded-md border border-line bg-slate-50 px-2 py-0.5 text-[11px] font-semibold tracking-wide text-slate-500 sm:inline">
              {university.code}
            </span>
          ) : null}
        </div>

        <div className="flex shrink-0 items-center gap-2 sm:gap-3">
          {isAdmin ? (
            <div className="flex items-center gap-1">
              <TopbarBadgeLink
                to={newReportsCount > 0 ? '/reports?status=Submitted' : '/reports'}
                count={newReportsCount}
                title={
                  newReportsCount > 0
                    ? `${newReportsCount} new submitted ${newReportsCount === 1 ? 'report' : 'reports'}`
                    : 'Reports queue'
                }
                ariaLabel={
                  newReportsCount > 0
                    ? `Reports queue, ${newReportsCount} new`
                    : 'Reports queue'
                }
                icon={<ReportsIcon className="h-5 w-5" />}
              />
              <TopbarBadgeLink
                to="/verification"
                count={pendingVerificationCount}
                title={
                  pendingVerificationCount > 0
                    ? `${pendingVerificationCount} awaiting verification`
                    : 'Verification queue'
                }
                ariaLabel={
                  pendingVerificationCount > 0
                    ? `Verification queue, ${pendingVerificationCount} pending`
                    : 'Verification queue'
                }
                icon={<CheckCircleIcon className="h-5 w-5" />}
              />
            </div>
          ) : null}
          <div className="hidden text-right md:block">
            <p className="text-sm font-medium text-slate-900">{user?.fullName ?? 'Administrator'}</p>
            <p className="text-xs text-slate-500">{role}</p>
          </div>
          <span
            className="grid h-9 w-9 shrink-0 place-items-center rounded-full bg-primary-soft text-xs font-semibold text-primary-strong"
            aria-hidden="true"
          >
            {initials(user?.fullName)}
          </span>
          <span className="sr-only">
            Signed in as {user?.fullName ?? 'Administrator'} ({role})
          </span>
          <Button
            variant="ghost"
            size="sm"
            onClick={handleSignOut}
            loading={signingOut}
            aria-label="Sign out"
          >
            {signingOut ? null : <LogoutIcon className="h-4 w-4" />}
            <span className="hidden sm:inline">Sign out</span>
          </Button>
        </div>
      </div>
    </header>
  )
}
