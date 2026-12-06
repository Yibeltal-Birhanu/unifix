import { NavLink } from 'react-router-dom'
import {
  AnalyticsIcon,
  BuildingsIcon,
  CheckCircleIcon,
  CloseIcon,
  DashboardIcon,
  DepartmentsIcon,
  FacilitiesIcon,
  ReportsIcon,
  SettingsIcon,
  ShieldIcon,
  UsersIcon,
  WrenchIcon,
} from '@/components/icons'
import { useNewReportsCount } from '@/features/reports/useNewReportsCount'
import { usePendingVerificationCount } from '@/features/verification/usePendingVerificationCount'
import { useAuth } from '@/lib/auth-context'
import { cn } from '@/lib/cn'
import { hasAnyRole } from '@/lib/roles'
import { focusRing } from '@/lib/styles'

interface NavItem {
  to: string
  label: string
  icon: typeof DashboardIcon
  badgeCount?: number
}

const OPERATIONS: NavItem[] = [
  { to: '/dashboard', label: 'Dashboard', icon: DashboardIcon },
  { to: '/reports', label: 'Reports', icon: ReportsIcon },
  { to: '/facilities', label: 'Facilities', icon: FacilitiesIcon },
  { to: '/buildings', label: 'Buildings', icon: BuildingsIcon },
]

const VERIFICATION_ADMIN: NavItem = {
  to: '/verification',
  label: 'Verification',
  icon: CheckCircleIcon,
}
const DEPARTMENTS_ADMIN: NavItem = {
  to: '/departments',
  label: 'Departments',
  icon: DepartmentsIcon,
}
const ANALYTICS_ADMIN: NavItem = {
  to: '/analytics',
  label: 'Analytics',
  icon: AnalyticsIcon,
}
const SETTINGS_ITEM: NavItem = { to: '/settings', label: 'Settings', icon: SettingsIcon }
const USER_ADMIN: NavItem = { to: '/users', label: 'Users', icon: UsersIcon }
const TENANT_ADMIN: NavItem = { to: '/universities', label: 'Universities', icon: WrenchIcon }

function NavSection({
  title,
  items,
  onNavigate,
}: {
  title: string
  items: NavItem[]
  onNavigate: () => void
}) {
  return (
    <div className="px-3">
      <p className="px-3 pb-2 text-[11px] font-semibold tracking-[0.14em] text-slate-500 uppercase">
        {title}
      </p>
      <ul className="space-y-1">
        {items.map((item) => {
          const Icon = item.icon
          return (
            <li key={item.to}>
              <NavLink
                to={item.to}
                onClick={onNavigate}
                className={({ isActive }) =>
                  cn(
                    'group flex items-center gap-3 rounded-lg px-3 py-2.5 text-sm font-medium transition-colors',
                    focusRing,
                    isActive
                      ? 'bg-primary-soft text-primary-strong'
                      : 'text-slate-600 hover:bg-slate-100 hover:text-slate-900',
                  )
                }
              >
                {({ isActive }) => (
                  <>
                    <Icon
                      className={cn(
                        'h-[18px] w-[18px] shrink-0',
                        isActive ? 'text-primary' : 'text-slate-500 group-hover:text-slate-600',
                      )}
                    />
                    <span className="truncate">{item.label}</span>
                    {item.badgeCount && item.badgeCount > 0 ? (
                      <span
                        aria-label={`${item.badgeCount} pending`}
                        className="ml-auto inline-flex h-5 min-w-[20px] items-center justify-center rounded-full bg-red-600 px-1.5 text-[11px] leading-none font-semibold text-white tabular-nums"
                      >
                        {item.badgeCount > 99 ? '99+' : item.badgeCount}
                      </span>
                    ) : null}
                  </>
                )}
              </NavLink>
            </li>
          )
        })}
      </ul>
    </div>
  )
}

export function Sidebar({
  open,
  onClose,
}: {
  open: boolean
  onClose: () => void
}) {
  const { session } = useAuth()
  const roles = session?.user.roles
  const isAdmin = hasAnyRole(roles, ['Admin'])
  const newReportsCount = useNewReportsCount()
  const pendingVerificationCount = usePendingVerificationCount()
  const operations = OPERATIONS.map((item) =>
    item.to === '/reports' && isAdmin ? { ...item, badgeCount: newReportsCount } : item,
  )
  const administration = [
    ...(isAdmin
      ? [{ ...VERIFICATION_ADMIN, badgeCount: pendingVerificationCount }]
      : []),
    ...(isAdmin ? [DEPARTMENTS_ADMIN, ANALYTICS_ADMIN] : []),
    ...(hasAnyRole(roles, ['Admin', 'SuperAdmin']) ? [USER_ADMIN] : []),
    ...(hasAnyRole(roles, ['SuperAdmin']) ? [TENANT_ADMIN] : []),
    SETTINGS_ITEM,
  ]

  return (
    <>
      <div
        className={cn(
          'fixed inset-0 z-30 bg-slate-900/40 transition-opacity lg:hidden',
          open ? 'opacity-100' : 'pointer-events-none opacity-0',
        )}
        onClick={onClose}
        aria-hidden="true"
      />
      <aside
        id="app-sidebar"
        className={cn(
          'fixed inset-y-0 left-0 z-40 flex w-64 flex-col border-r border-line bg-white transition-transform duration-200 ease-out lg:translate-x-0',
          open ? 'translate-x-0' : '-translate-x-full',
        )}
        aria-label="Main navigation"
      >
        <div className="flex h-16 items-center justify-between border-b border-line/80 px-5">
          <NavLink
            to="/dashboard"
            onClick={onClose}
            className={cn('flex items-center gap-2.5 rounded-lg', focusRing)}
          >
            <span className="grid h-9 w-9 place-items-center rounded-[10px] bg-primary text-white shadow-sm">
              <WrenchIcon className="h-[18px] w-[18px]" />
            </span>
            <span className="leading-tight">
              <span className="block text-base font-semibold tracking-tight text-slate-900">
                UniFix
              </span>
              <span className="block text-[11px] font-medium tracking-wide text-slate-500 uppercase">
                Admin console
              </span>
            </span>
          </NavLink>
          <button
            type="button"
            onClick={onClose}
            className={cn(
              'grid h-9 w-9 place-items-center rounded-lg text-slate-500 hover:bg-slate-100 hover:text-slate-900 lg:hidden',
              focusRing,
            )}
            aria-label="Close navigation"
          >
            <CloseIcon className="h-5 w-5" />
          </button>
        </div>

        <nav className="flex-1 space-y-6 overflow-y-auto py-5" aria-label="Sections">
          <NavSection title="Operations" items={operations} onNavigate={onClose} />
          <NavSection title="Administration" items={administration} onNavigate={onClose} />
        </nav>

        <div className="space-y-3 border-t border-line/80 p-4">
          <NavLink
            to="/change-password"
            onClick={onClose}
            className={cn(
              'flex items-center gap-2 rounded-lg px-3 py-2 text-xs font-medium text-slate-600 hover:bg-slate-100 hover:text-slate-900',
              focusRing,
            )}
          >
            <ShieldIcon className="h-4 w-4 text-slate-400" />
            Change password
          </NavLink>
          <div className="rounded-lg border border-line bg-slate-50/80 px-3.5 py-3">
            <p className="text-xs font-semibold text-slate-700">Tenant-scoped workspace</p>
            <p className="mt-1 text-xs leading-relaxed text-slate-500">
              Reports, accounts and facilities are isolated per university.
            </p>
          </div>
        </div>
      </aside>
    </>
  )
}
