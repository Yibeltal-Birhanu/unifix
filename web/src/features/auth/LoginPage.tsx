import { useState, type FormEvent } from 'react'
import { Link, Navigate, useLocation, useNavigate } from 'react-router-dom'
import {
  AlertTriangleIcon,
  CheckCircleIcon,
  ClockIcon,
  ShieldIcon,
  WrenchIcon,
} from '@/components/icons'
import { Button } from '@/components/ui/Button'
import { Field, TextInput } from '@/components/ui/Field'
import { isApiError } from '@/lib/api'
import { useAuth } from '@/lib/auth-context'
import { cn } from '@/lib/cn'
import { focusRing } from '@/lib/styles'

function loginErrorMessage(error: unknown): string {
  if (isApiError(error)) {
    if (error.code === 'invalid_credentials' || error.status === 401) {
      return 'Email or password is incorrect.'
    }
    if (error.status === 423) {
      return 'This account is locked. Contact your administrator.'
    }
    if (error.status === 429) {
      return 'Too many sign-in attempts. Wait a few minutes and try again.'
    }
    return error.message
  }
  return 'Unable to sign in right now. Please try again.'
}

const FEATURES = [
  {
    icon: CheckCircleIcon,
    title: 'QR-first reporting',
    body: 'Every room carries a printable code, so a report arrives with its location already attached.',
  },
  {
    icon: ClockIcon,
    title: 'SLA visibility',
    body: 'See overdue work before it turns into a complaint, and keep response times honest.',
  },
  {
    icon: ShieldIcon,
    title: 'One status vocabulary',
    body: 'Students, teachers, community workers, technicians and administrators read the same labels for the same state.',
  },
]

export function LoginPage() {
  const { isAuthenticated, signIn } = useAuth()
  const navigate = useNavigate()
  const location = useLocation()

  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const state = location.state as { from?: string } | null
  const redirectTo =
    state?.from && state.from.startsWith('/') && !state.from.startsWith('/login')
      ? state.from
      : '/dashboard'

  if (isAuthenticated) return <Navigate to={redirectTo} replace />

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setError(null)
    setSubmitting(true)
    try {
      await signIn(email.trim(), password)
      navigate(redirectTo, { replace: true })
    } catch (caught) {
      setError(loginErrorMessage(caught))
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="flex min-h-screen bg-white">
      <aside className="relative hidden w-[46%] flex-col justify-between overflow-hidden bg-primary p-10 lg:flex xl:p-14">
        <div
          className="pointer-events-none absolute inset-0 opacity-40"
          style={{
            backgroundImage:
              'radial-gradient(circle at 15% 10%, rgba(255,255,255,0.22), transparent 42%), radial-gradient(circle at 85% 85%, rgba(0,0,0,0.28), transparent 55%)',
          }}
          aria-hidden="true"
        />
        <div className="relative">
          <div className="flex items-center gap-3">
            <span className="grid h-10 w-10 place-items-center rounded-xl bg-white/15 text-white ring-1 ring-white/20">
              <WrenchIcon className="h-5 w-5" />
            </span>
            <div className="leading-tight">
              <p className="text-lg font-semibold tracking-tight text-white">UniFix</p>
              <p className="text-[11px] font-medium tracking-[0.16em] text-white/60 uppercase">
                Campus operations
              </p>
            </div>
          </div>

          <h1 className="mt-16 max-w-md text-4xl leading-[1.15] font-semibold tracking-tight text-white xl:text-[2.75rem]">
            Campus facilities, one clear queue.
          </h1>
          <p className="mt-4 max-w-sm text-base leading-relaxed text-white/75">
            Review, triage and track every maintenance report from a single console built for
            the maintenance office.
          </p>

          <ul className="mt-12 max-w-sm space-y-6">
            {FEATURES.map((feature) => {
              const Icon = feature.icon
              return (
                <li key={feature.title} className="flex gap-3.5">
                  <span className="mt-0.5 grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-white/10 text-white ring-1 ring-white/15">
                    <Icon className="h-[18px] w-[18px]" />
                  </span>
                  <div>
                    <p className="text-sm font-semibold text-white">{feature.title}</p>
                    <p className="mt-1 text-sm leading-relaxed text-white/65">{feature.body}</p>
                  </div>
                </li>
              )
            })}
          </ul>
        </div>

        <p className="relative text-xs text-white/50">
          Wolaita Sodo University · Pilot programme · 2026
        </p>
      </aside>

      <main className="flex flex-1 items-center justify-center bg-canvas px-4 py-10 sm:px-8">
        <div className="w-full max-w-md">
          <div className="mb-8 flex items-center gap-2.5 lg:hidden">
            <span className="grid h-10 w-10 place-items-center rounded-xl bg-primary text-white">
              <WrenchIcon className="h-5 w-5" />
            </span>
            <div className="leading-tight">
              <p className="text-base font-semibold text-slate-900">UniFix</p>
              <p className="text-[11px] font-medium tracking-wide text-slate-500 uppercase">
                Admin console
              </p>
            </div>
          </div>

          <div className="rounded-card border border-line bg-white p-6 shadow-[0_8px_24px_rgba(15,23,42,0.06)] sm:p-8">
            <h2 className="text-xl font-semibold tracking-tight text-slate-900">
              Sign in to the admin console
            </h2>
            <p className="mt-1.5 text-sm text-slate-500">
              Use the account issued by your maintenance office.
            </p>

            {error ? (
              <div
                role="alert"
                className="mt-5 flex gap-2.5 rounded-lg border border-red-200 bg-red-50 px-3.5 py-3 text-sm text-red-700"
              >
                <AlertTriangleIcon className="mt-0.5 h-4 w-4 shrink-0" />
                <span>{error}</span>
              </div>
            ) : null}

            <form className="mt-6 space-y-5" onSubmit={handleSubmit} noValidate>
              <Field label="Email address" htmlFor="login-email">
                <TextInput
                  id="login-email"
                  name="email"
                  type="email"
                  autoComplete="email"
                  autoFocus
                  required
                  placeholder="you@wsu.edu.et"
                  value={email}
                  onChange={(event) => setEmail(event.target.value)}
                  aria-invalid={error ? true : undefined}
                />
              </Field>

              <Field label="Password" htmlFor="login-password">
                <div className="relative">
                  <TextInput
                    id="login-password"
                    name="password"
                    type={showPassword ? 'text' : 'password'}
                    autoComplete="current-password"
                    required
                    placeholder="Enter your password"
                    className="pr-16"
                    value={password}
                    onChange={(event) => setPassword(event.target.value)}
                    aria-invalid={error ? true : undefined}
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword((visible) => !visible)}
                    className={cn(
                      'absolute top-1/2 right-2 -translate-y-1/2 rounded-md px-2 py-1 text-xs font-medium text-slate-500 hover:bg-slate-100 hover:text-slate-700',
                      focusRing,
                    )}
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                    aria-pressed={showPassword}
                  >
                    {showPassword ? 'Hide' : 'Show'}
                  </button>
                </div>
              </Field>

              <div className="text-right">
                <Link
                  to="/forgot-password"
                  className={cn(focusRing, 'rounded text-sm font-medium text-primary underline underline-offset-2')}
                >
                  Forgot password?
                </Link>
              </div>

              <Button type="submit" className="w-full" loading={submitting}>
                {submitting ? 'Signing in…' : 'Sign in'}
              </Button>
            </form>
          </div>

          <p className="mt-6 text-center text-xs leading-relaxed text-slate-500">
            UniFix administration console. Accounts are issued by the maintenance office;
            contact your administrator if you cannot sign in.
          </p>
        </div>
      </main>
    </div>
  )
}
