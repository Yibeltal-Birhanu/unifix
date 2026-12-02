import { useState, type FormEvent, type ReactNode } from 'react'
import { Link, useNavigate, useSearchParams } from 'react-router-dom'
import {
  AlertTriangleIcon,
  CheckCircleIcon,
  ClockIcon,
  ShieldIcon,
  WrenchIcon,
} from '@/components/icons'
import { Button } from '@/components/ui/Button'
import { Field, TextInput } from '@/components/ui/Field'
import { ApiError, api } from '@/lib/api'
import { focusRing } from '@/lib/styles'

function describeError(error: unknown): string {
  if (error instanceof ApiError) {
    if (error.fieldErrors) {
      const first = Object.values(error.fieldErrors)[0]?.[0]
      if (first) return first
    }
    return error.message
  }
  return 'The request could not be completed. Please try again.'
}

function AuthLayout({
  title,
  description,
  children,
}: {
  title: string
  description: string
  children: ReactNode
}) {
  return (
    <div className="flex min-h-screen items-center justify-center bg-canvas px-4 py-10">
      <div className="w-full max-w-md">
        <div className="mb-8 flex items-center gap-2.5">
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
          <h1 className="text-xl font-semibold tracking-tight text-slate-900">{title}</h1>
          <p className="mt-1.5 text-sm text-slate-500">{description}</p>
          {children}
        </div>
        <p className="mt-6 text-center text-xs text-slate-500">
          <Link to="/login" className={focusRing + ' rounded underline underline-offset-2'}>
            Back to sign in
          </Link>
        </p>
      </div>
    </div>
  )
}

function ErrorBanner({ message }: { message: string }) {
  return (
    <div
      role="alert"
      className="mt-5 flex gap-2.5 rounded-lg border border-red-200 bg-red-50 px-3.5 py-3 text-sm text-red-700"
    >
      <AlertTriangleIcon className="mt-0.5 h-4 w-4 shrink-0" />
      <span>{message}</span>
    </div>
  )
}

export function ForgotPasswordPage() {
  const [email, setEmail] = useState('')
  const [universityCode, setUniversityCode] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [sent, setSent] = useState(false)
  const [devToken, setDevToken] = useState<string | null>(null)

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setSubmitting(true)
    setError(null)
    try {
      const result = await api.forgotPassword(email.trim(), universityCode.trim())
      setDevToken(result.token)
      setSent(true)
    } catch (caught) {
      setError(describeError(caught))
    } finally {
      setSubmitting(false)
    }
  }

  if (sent) {
    return (
      <AuthLayout
        title="Check your email"
        description="If that address matches an active account, a reset link is on its way."
      >
        <div
          role="status"
          className="mt-6 flex gap-2.5 rounded-lg border border-green-200 bg-green-50 px-3.5 py-3 text-sm text-green-800"
        >
          <CheckCircleIcon className="mt-0.5 h-4 w-4 shrink-0" />
          <span>
            The link expires in 60 minutes. For your security, this page does not reveal
            whether the account exists.
          </span>
        </div>
        {devToken ? (
          <div className="mt-5 rounded-lg border border-amber-200 bg-amber-50 px-3.5 py-3 text-sm text-amber-900">
            <p className="flex items-center gap-2 font-medium">
              <ShieldIcon className="h-4 w-4" />
              Development mode
            </p>
            <p className="mt-1 text-xs leading-relaxed">
              No mail provider is configured in the prototype, so the token is shown here.
              Production returns nothing and delivers it by email instead.
            </p>
            <code className="mt-3 block break-all rounded bg-white/70 px-2 py-1.5 text-xs">
              {devToken}
            </code>
            <Link
              to={`/reset-password?token=${encodeURIComponent(devToken)}`}
              className={focusRing + ' mt-3 inline-block rounded font-medium underline underline-offset-2'}
            >
              Continue to reset password →
            </Link>
          </div>
        ) : null}
      </AuthLayout>
    )
  }

  return (
    <AuthLayout
      title="Reset your password"
      description="Enter your account email and we will send you a one-time reset link."
    >
      {error ? <ErrorBanner message={error} /> : null}
      <form className="mt-6 space-y-5" onSubmit={submit} noValidate>
        <Field label="Email address" htmlFor="forgot-email">
          <TextInput
            id="forgot-email"
            type="email"
            autoFocus
            required
            autoComplete="email"
            value={email}
            onChange={(event) => setEmail(event.target.value)}
            placeholder="you@wsu.edu.et"
          />
        </Field>
        <Field
          label="University code (optional)"
          htmlFor="forgot-university"
          hint="Needed only if the same email exists at more than one university."
        >
          <TextInput
            id="forgot-university"
            value={universityCode}
            onChange={(event) => setUniversityCode(event.target.value.toUpperCase())}
            placeholder="WSU"
            maxLength={8}
          />
        </Field>
        <Button type="submit" className="w-full" loading={submitting}>
          Send reset link
        </Button>
      </form>
      <p className="mt-5 flex items-center gap-2 text-xs text-slate-500">
        <ClockIcon className="h-4 w-4" />
        Reset links are single-use and expire after 60 minutes.
      </p>
    </AuthLayout>
  )
}

export function ChangePasswordPage() {
  const [currentPassword, setCurrentPassword] = useState('')
  const [newPassword, setNewPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [saved, setSaved] = useState(false)

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (newPassword !== confirmPassword) {
      setError('The two passwords do not match.')
      return
    }
    setSubmitting(true)
    setError(null)
    setSaved(false)
    try {
      await api.changePassword(currentPassword, newPassword)
      setCurrentPassword('')
      setNewPassword('')
      setConfirmPassword('')
      setSaved(true)
    } catch (caught) {
      setError(describeError(caught))
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="mx-auto max-w-xl space-y-6">
      <div>
        <h1 className="text-2xl font-semibold tracking-tight text-slate-900">Change password</h1>
        <p className="mt-1.5 text-sm text-slate-500">
          Changing your password signs out your other active sessions.
        </p>
      </div>
      <form
        onSubmit={submit}
        noValidate
        className="rounded-card border border-line bg-white p-6 shadow-[0_1px_2px_rgba(15,23,42,0.04)]"
      >
        {error ? <ErrorBanner message={error} /> : null}
        {saved ? (
          <div
            role="status"
            className="mb-5 flex gap-2.5 rounded-lg border border-green-200 bg-green-50 px-3.5 py-3 text-sm text-green-800"
          >
            <CheckCircleIcon className="mt-0.5 h-4 w-4 shrink-0" />
            <span>Your password has been changed.</span>
          </div>
        ) : null}
        <div className="space-y-5">
          <Field label="Current password" htmlFor="change-current">
            <TextInput
              id="change-current"
              type="password"
              autoFocus
              required
              autoComplete="current-password"
              value={currentPassword}
              onChange={(event) => setCurrentPassword(event.target.value)}
            />
          </Field>
          <Field
            label="New password"
            htmlFor="change-new"
            hint="At least 9 characters, with upper and lower case letters and a digit."
          >
            <TextInput
              id="change-new"
              type="password"
              required
              autoComplete="new-password"
              value={newPassword}
              onChange={(event) => setNewPassword(event.target.value)}
            />
          </Field>
          <Field label="Confirm new password" htmlFor="change-confirm">
            <TextInput
              id="change-confirm"
              type="password"
              required
              autoComplete="new-password"
              value={confirmPassword}
              onChange={(event) => setConfirmPassword(event.target.value)}
            />
          </Field>
        </div>
        <Button type="submit" className="mt-6" loading={submitting}>
          Change password
        </Button>
      </form>
    </div>
  )
}

export function ResetPasswordPage() {
  const navigate = useNavigate()
  const [searchParams] = useSearchParams()
  const [token, setToken] = useState(searchParams.get('token') ?? '')
  const [newPassword, setNewPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (newPassword !== confirmPassword) {
      setError('The two passwords do not match.')
      return
    }
    setSubmitting(true)
    setError(null)
    try {
      await api.resetPassword(token.trim(), newPassword)
      navigate('/login', { replace: true })
    } catch (caught) {
      setError(describeError(caught))
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <AuthLayout
      title="Choose a new password"
      description="Use at least 9 characters, with upper and lower case letters and a digit."
    >
      {error ? <ErrorBanner message={error} /> : null}
      <form className="mt-6 space-y-5" onSubmit={submit} noValidate>
        <Field label="Reset token" htmlFor="reset-token">
          <TextInput
            id="reset-token"
            autoFocus
            required
            value={token}
            onChange={(event) => setToken(event.target.value)}
            placeholder="Paste the token from your reset link"
          />
        </Field>
        <Field label="New password" htmlFor="reset-password">
          <TextInput
            id="reset-password"
            type="password"
            required
            autoComplete="new-password"
            value={newPassword}
            onChange={(event) => setNewPassword(event.target.value)}
          />
        </Field>
        <Field label="Confirm new password" htmlFor="reset-password-confirm">
          <TextInput
            id="reset-password-confirm"
            type="password"
            required
            autoComplete="new-password"
            value={confirmPassword}
            onChange={(event) => setConfirmPassword(event.target.value)}
          />
        </Field>
        <Button type="submit" className="w-full" loading={submitting}>
          Set new password
        </Button>
      </form>
      <p className="mt-5 text-xs text-slate-500">
        Resetting signs you out of every device. Sign in again with the new password.
      </p>
    </AuthLayout>
  )
}
