import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { AlertTriangleIcon, ClockIcon, ShieldIcon, UsersIcon } from '@/components/icons'
import { Button } from '@/components/ui/Button'
import { Card, CardBody, CardHeader } from '@/components/ui/Card'
import { Field, Select, TextInput } from '@/components/ui/Field'
import { Modal } from '@/components/ui/Modal'
import { PageHeader } from '@/components/ui/PageHeader'
import { TableRowsSkeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { ApiError, api } from '@/lib/api'
import { useAuth } from '@/lib/auth-context'
import { cn } from '@/lib/cn'
import { formatDateTime } from '@/lib/format'
import { table } from '@/lib/styles'
import type { UserDetail, UserRole } from '@/lib/types'

const ASSIGNABLE_ROLES: UserRole[] = [
  'Student',
  'Teacher',
  'CommunityWorker',
  'Technician',
  'Admin',
]

type Dialog =
  | { kind: 'create' }
  | { kind: 'roles'; user: UserDetail }
  | { kind: 'password'; user: UserDetail }
  | { kind: 'active'; user: UserDetail }
  | { kind: 'delete'; user: UserDetail }
  | null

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

function RoleList({ roles }: { roles: UserRole[] }) {
  if (roles.length === 0) return <span className="text-slate-400">—</span>
  return (
    <div className="flex flex-wrap gap-1.5">
      {roles.map((role) => (
        <span
          key={role}
          className={cn(
            'rounded-md px-2 py-0.5 text-xs font-medium ring-1 ring-inset',
            role === 'SuperAdmin' || role === 'Admin'
              ? 'bg-indigo-50 text-indigo-700 ring-indigo-200'
              : role === 'Technician'
                ? 'bg-amber-50 text-amber-700 ring-amber-200'
                : role === 'Teacher' || role === 'CommunityWorker'
                  ? 'bg-teal-50 text-teal-700 ring-teal-200'
                  : 'bg-slate-100 text-slate-600 ring-slate-200',
          )}
        >
          {role}
        </span>
      ))}
    </div>
  )
}

function RolePicker({
  selected,
  onChange,
  id = 'user-roles',
}: {
  selected: UserRole[]
  onChange: (roles: UserRole[]) => void
  id?: string
}) {
  return (
    <fieldset id={id} className="space-y-2">
      <legend className="mb-1.5 text-sm font-medium text-slate-700">Roles</legend>
      <div className="flex flex-wrap gap-2">
        {ASSIGNABLE_ROLES.map((role) => {
          const checked = selected.includes(role)
          return (
            <label
              key={role}
              className={cn(
                'flex cursor-pointer items-center gap-2 rounded-lg border px-3 py-2 text-sm transition',
                checked
                  ? 'border-primary/40 bg-primary-soft text-primary-strong'
                  : 'border-line bg-white text-slate-600 hover:bg-slate-50',
              )}
            >
              <input
                type="checkbox"
                className="h-4 w-4 accent-[var(--color-primary)]"
                checked={checked}
                onChange={() =>
                  onChange(
                    checked ? selected.filter((item) => item !== role) : [...selected, role],
                  )
                }
              />
              {role}
            </label>
          )
        })}
      </div>
      <p className="text-xs text-slate-500">
        SuperAdmin is a platform-only role and cannot be granted from here.
      </p>
    </fieldset>
  )
}

function CreateUserDialog({
  open,
  onClose,
  universities,
  departments,
  isSuperAdmin,
  onCreated,
}: {
  open: boolean
  onClose: () => void
  universities: { id: string; name: string; code: string }[]
  departments: { id: string; name: string; code: string }[]
  isSuperAdmin: boolean
  onCreated: (user: UserDetail) => void
}) {
  const [fullName, setFullName] = useState('')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [universityIdNumber, setUniversityIdNumber] = useState('')
  const [roles, setRoles] = useState<UserRole[]>(['Technician'])
  const [universityId, setUniversityId] = useState('')
  const [departmentId, setDepartmentId] = useState('')

  const mutation = useMutation({
    mutationFn: () =>
      api.createUser({
        fullName: fullName.trim(),
        email: email.trim(),
        password,
        roles,
        universityIdNumber: universityIdNumber.trim() || null,
        phone: null,
        universityId: isSuperAdmin ? universityId || null : null,
        departmentId: isSuperAdmin ? null : departmentId || null,
      }),
    onSuccess: (user) => {
      onCreated(user)
      setFullName('')
      setEmail('')
      setPassword('')
      setUniversityIdNumber('')
      setRoles(['Technician'])
      setDepartmentId('')
    },
  })

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    mutation.mutate()
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      title="Create account"
      description="The account is scoped to one university and cannot see another tenant's data."
      footer={
        <>
          <Button variant="secondary" onClick={onClose} disabled={mutation.isPending}>
            Cancel
          </Button>
          <Button type="submit" form="create-user-form" loading={mutation.isPending}>
            Create account
          </Button>
        </>
      }
    >
      {mutation.isError ? (
        <div
          role="alert"
          className="mb-5 flex gap-2.5 rounded-lg border border-red-200 bg-red-50 px-3.5 py-3 text-sm text-red-700"
        >
          <AlertTriangleIcon className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{describeError(mutation.error)}</span>
        </div>
      ) : null}

      <form id="create-user-form" onSubmit={submit} className="space-y-4" noValidate>
        <Field label="Full name" htmlFor="new-user-name">
          <TextInput
            id="new-user-name"
            autoFocus
            required
            value={fullName}
            onChange={(event) => setFullName(event.target.value)}
            placeholder="Selam Tesfaye"
          />
        </Field>
        <Field label="Email address" htmlFor="new-user-email">
          <TextInput
            id="new-user-email"
            type="email"
            required
            value={email}
            onChange={(event) => setEmail(event.target.value)}
            placeholder="selam@wsu.edu.et"
          />
        </Field>
        <Field
          label="Temporary password"
          htmlFor="new-user-password"
          hint="At least 9 characters, with upper and lower case letters and a digit."
        >
          <TextInput
            id="new-user-password"
            type="text"
            required
            autoComplete="new-password"
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            placeholder="Passw0rd!"
          />
        </Field>
        <RolePicker selected={roles} onChange={setRoles} />
        {roles.includes('Technician') && !isSuperAdmin ? (
          <Field
            label="Department"
            htmlFor="new-user-department"
            hint="Technicians only appear in this department's assignment list."
          >
            <Select
              id="new-user-department"
              required
              value={departmentId}
              onChange={(event) => setDepartmentId(event.target.value)}
            >
              <option value="">Select a department…</option>
              {departments.map((department) => (
                <option key={department.id} value={department.id}>
                  {department.name}
                </option>
              ))}
            </Select>
          </Field>
        ) : null}
        {roles.includes('Technician') && isSuperAdmin ? (
          <p className="text-xs text-amber-700">
            Create technicians for a university from that university's admin account so they
            can be assigned to a department.
          </p>
        ) : null}
        <Field label="University ID (optional)" htmlFor="new-user-university-id">
          <TextInput
            id="new-user-university-id"
            value={universityIdNumber}
            onChange={(event) => setUniversityIdNumber(event.target.value)}
            placeholder="UGR-WSU-0001"
          />
        </Field>
        {isSuperAdmin ? (
          <Field label="University" htmlFor="new-user-university">
            <Select
              id="new-user-university"
              required
              value={universityId}
              onChange={(event) => setUniversityId(event.target.value)}
            >
              <option value="">Select a university…</option>
              {universities.map((university) => (
                <option key={university.id} value={university.id}>
                  {university.name} ({university.code})
                </option>
              ))}
            </Select>
          </Field>
        ) : null}
      </form>
    </Modal>
  )
}

function RolesDialog({
  user,
  departments,
  isSuperAdmin,
  onClose,
  onSaved,
}: {
  user: UserDetail
  departments: { id: string; name: string; code: string }[]
  isSuperAdmin: boolean
  onClose: () => void
  onSaved: (user: UserDetail) => void
}) {
  const [roles, setRoles] = useState<UserRole[]>(user.roles)
  const [departmentId, setDepartmentId] = useState(user.departmentId ?? '')
  const mutation = useMutation({
    mutationFn: () =>
      api.updateUser(user.id, {
        roles,
        departmentId: isSuperAdmin ? undefined : departmentId || null,
      }),
    onSuccess: onSaved,
  })

  return (
    <Modal
      open
      onClose={onClose}
      title={`Roles & department · ${user.fullName}`}
      description="Changing roles takes effect on the next token refresh."
      footer={
        <>
          <Button variant="secondary" onClick={onClose} disabled={mutation.isPending}>
            Cancel
          </Button>
          <Button loading={mutation.isPending} onClick={() => mutation.mutate()}>
            Save changes
          </Button>
        </>
      }
    >
      {mutation.isError ? (
        <p role="alert" className="mb-4 text-sm text-red-700">
          {describeError(mutation.error)}
        </p>
      ) : null}
      <RolePicker selected={roles} onChange={setRoles} />
      {roles.includes('Technician') && !isSuperAdmin ? (
        <Field
          label="Department"
          htmlFor="user-department"
          hint="Determines which assignment list includes this technician."
        >
          <Select
            id="user-department"
            required
            value={departmentId}
            onChange={(event) => setDepartmentId(event.target.value)}
          >
            <option value="">Select a department…</option>
            {departments.map((department) => (
              <option key={department.id} value={department.id}>
                {department.name}
              </option>
            ))}
          </Select>
        </Field>
      ) : null}
    </Modal>
  )
}

function PasswordDialog({
  user,
  onClose,
  onSaved,
}: {
  user: UserDetail
  onClose: () => void
  onSaved: () => void
}) {
  const [password, setPassword] = useState('')
  const mutation = useMutation({
    mutationFn: () => api.updateUser(user.id, { newPassword: password }),
    onSuccess: () => {
      setPassword('')
      onSaved()
    },
  })

  return (
    <Modal
      open
      onClose={onClose}
      title={`Reset password · ${user.fullName}`}
      description="All active sessions for this account are signed out immediately."
      footer={
        <>
          <Button variant="secondary" onClick={onClose} disabled={mutation.isPending}>
            Cancel
          </Button>
          <Button
            loading={mutation.isPending}
            disabled={password.length === 0}
            onClick={() => mutation.mutate()}
          >
            Reset password
          </Button>
        </>
      }
    >
      {mutation.isError ? (
        <p role="alert" className="mb-4 text-sm text-red-700">
          {describeError(mutation.error)}
        </p>
      ) : null}
      <Field
        label="New temporary password"
        htmlFor="reset-user-password"
        hint="At least 9 characters, with upper and lower case letters and a digit."
      >
        <TextInput
          id="reset-user-password"
          type="text"
          autoFocus
          autoComplete="new-password"
          value={password}
          onChange={(event) => setPassword(event.target.value)}
          placeholder="Passw0rd!"
        />
      </Field>
    </Modal>
  )
}

function ActiveDialog({
  user,
  onClose,
  onSaved,
}: {
  user: UserDetail
  onClose: () => void
  onSaved: (user: UserDetail) => void
}) {
  const deactivating = user.isActive
  const mutation = useMutation({
    mutationFn: () => api.updateUser(user.id, { isActive: !deactivating }),
    onSuccess: onSaved,
  })

  return (
    <Modal
      open
      onClose={onClose}
      title={deactivating ? 'Deactivate account' : 'Reactivate account'}
      description={
        deactivating
          ? 'The user cannot sign in, but their history stays intact.'
          : 'The user can sign in again with their existing password.'
      }
      footer={
        <>
          <Button variant="secondary" onClick={onClose} disabled={mutation.isPending}>
            Cancel
          </Button>
          <Button
            variant={deactivating ? 'danger' : 'primary'}
            loading={mutation.isPending}
            onClick={() => mutation.mutate()}
          >
            {deactivating ? 'Deactivate' : 'Reactivate'}
          </Button>
        </>
      }
    >
      {mutation.isError ? (
        <p role="alert" className="text-sm text-red-700">
          {describeError(mutation.error)}
        </p>
      ) : null}
      <p className="text-sm text-slate-600">
        {user.fullName} · {user.email}
      </p>
    </Modal>
  )
}

function DeleteDialog({
  user,
  onClose,
  onDeleted,
}: {
  user: UserDetail
  onClose: () => void
  onDeleted: () => void
}) {
  const mutation = useMutation({
    mutationFn: () => api.deleteUser(user.id),
    onSuccess: onDeleted,
  })

  return (
    <Modal
      open
      onClose={onClose}
      title={`Delete account: ${user.fullName}`}
      description="The account is removed from this university and cannot sign in again. Report history is preserved."
      footer={
        <>
          <Button variant="secondary" onClick={onClose} disabled={mutation.isPending}>
            Cancel
          </Button>
          <Button variant="danger" loading={mutation.isPending} onClick={() => mutation.mutate()}>
            Delete account
          </Button>
        </>
      }
    >
      {mutation.isError ? (
        <p role="alert" className="text-sm text-red-700">
          {describeError(mutation.error)}
        </p>
      ) : null}
      <p className="text-sm text-slate-600">
        {user.fullName} - {user.email}
      </p>
    </Modal>
  )
}

export function UsersPage() {
  const queryClient = useQueryClient()
  const { session } = useAuth()
  const isSuperAdmin = session?.user.roles.includes('SuperAdmin') ?? false
  const [dialog, setDialog] = useState<Dialog>(null)
  const [notice, setNotice] = useState<string | null>(null)
  const [queueError, setQueueError] = useState<string | null>(null)

  const usersQuery = useQuery({
    queryKey: ['users'],
    queryFn: () => api.listUsers(),
  })
  const pendingQuery = useQuery({
    queryKey: ['users', 'pending'],
    queryFn: () => api.listUsers('Pending'),
  })
  const universitiesQuery = useQuery({
    queryKey: ['universities'],
    queryFn: () => api.listUniversities(),
    enabled: isSuperAdmin,
  })
  const departmentsQuery = useQuery({
    queryKey: ['departments'],
    queryFn: () => api.listDepartments(),
    enabled: !isSuperAdmin,
  })

  const users = usersQuery.data ?? []
  const pending = pendingQuery.data ?? []
  const universities = universitiesQuery.data ?? []
  const departments = departmentsQuery.data ?? []

  const decide = useMutation({
    mutationFn: ({ user, action }: { user: UserDetail; action: 'approve' | 'reject' }) =>
      action === 'approve' ? api.approveUser(user.id) : api.rejectUser(user.id),
    onSuccess: (user, vars) => {
      setQueueError(null)
      refresh(
        vars.action === 'approve'
          ? `${user.fullName} approved; they can sign in now.`
          : `${user.fullName}'s sign-up request declined.`,
      )
    },
    onError: (error) => setQueueError(describeError(error)),
  })

  function refresh(message?: string) {
    setDialog(null)
    if (message) setNotice(message)
    void queryClient.invalidateQueries({ queryKey: ['users'] })
  }

  return (
    <div className="space-y-6">
      <PageHeader
        title="Users"
        description="Accounts for this university, scoped by tenant and role."
        actions={
          <Button onClick={() => setDialog({ kind: 'create' })}>
            <UsersIcon className="h-4 w-4" />
            New account
          </Button>
        }
      />

      {notice ? (
        <div
          role="status"
          className="flex items-center justify-between gap-3 rounded-lg border border-green-200 bg-green-50 px-4 py-3 text-sm text-green-800"
        >
          <span>{notice}</span>
          <button
            type="button"
            onClick={() => setNotice(null)}
            className="text-green-700 underline underline-offset-2"
          >
            Dismiss
          </button>
        </div>
      ) : null}

      {pending.length > 0 ? (
        <Card>
          <CardHeader
            title={`Join requests (${pending.length})`}
            description="Self-registered members wait here. Only an approved account can sign in, so check the university ID before approving."
          />
          <CardBody className="space-y-3">
            {queueError ? (
              <div
                role="alert"
                className="flex gap-2.5 rounded-lg border border-red-200 bg-red-50 px-3.5 py-3 text-sm text-red-700"
              >
                <AlertTriangleIcon className="mt-0.5 h-4 w-4 shrink-0" />
                <span>{queueError}</span>
              </div>
            ) : null}
            <ul className="divide-y divide-line/70">
              {pending.map((user) => (
                <li
                  key={user.id}
                  className="flex flex-wrap items-center justify-between gap-3 py-3 first:pt-0 last:pb-0"
                >
                  <div className="min-w-0 space-y-1">
                    <p className="truncate font-medium text-slate-900">{user.fullName}</p>
                    <p className="truncate text-xs text-slate-500">
                      {user.email}
                      {user.universityIdNumber ? (
                        <span className="ml-2 rounded bg-slate-100 px-1.5 py-0.5 font-mono text-[11px] text-slate-600">
                          {user.universityIdNumber}
                        </span>
                      ) : null}
                      {user.university ? (
                        <span className="ml-2 text-slate-400">· {user.university.code}</span>
                      ) : null}
                    </p>
                    <RoleList roles={user.roles} />
                  </div>
                  <div className="flex shrink-0 gap-2">
                    <Button
                      size="sm"
                      loading={decide.isPending}
                      onClick={() => decide.mutate({ user, action: 'approve' })}
                    >
                      Approve
                    </Button>
                    <Button
                      size="sm"
                      variant="secondary"
                      disabled={decide.isPending}
                      onClick={() => decide.mutate({ user, action: 'reject' })}
                    >
                      Decline
                    </Button>
                  </div>
                </li>
              ))}
            </ul>
          </CardBody>
        </Card>
      ) : null}

      {usersQuery.isPending ? (
        <div className={table.wrapper}>
          <table className={table.table}>
            <thead className={table.head}>
              <tr>
                <th className={table.th}>Name</th>
                <th className={table.th}>Roles</th>
                {!isSuperAdmin ? <th className={table.th}>Department</th> : null}
                {isSuperAdmin ? <th className={table.th}>University</th> : null}
                <th className={table.th}>Status</th>
                <th className={table.th}>Last sign-in</th>
                <th className={table.th}>Actions</th>
              </tr>
            </thead>
            <tbody className={table.tbody}>
              <TableRowsSkeleton rows={6} columns={6} />
            </tbody>
          </table>
        </div>
      ) : usersQuery.isError ? (
        <Card>
          <ErrorState
            message={describeError(usersQuery.error)}
            onRetry={() => void usersQuery.refetch()}
          />
        </Card>
      ) : users.length === 0 ? (
        <Card>
          <EmptyState
            icon={<UsersIcon className="h-6 w-6" />}
            title="No accounts yet"
            description="Create an account for a technician or administrator to get started."
            action={<Button onClick={() => setDialog({ kind: 'create' })}>New account</Button>}
          />
        </Card>
      ) : (
        <div className={table.wrapper}>
          <table className={table.table}>
            <thead className={table.head}>
              <tr>
                <th className={table.th}>Name</th>
                <th className={table.th}>Roles</th>
                {!isSuperAdmin ? <th className={table.th}>Department</th> : null}
                {isSuperAdmin ? <th className={table.th}>University</th> : null}
                <th className={table.th}>Status</th>
                <th className={table.th}>Last sign-in</th>
                <th className={table.th}>
                  <span className="sr-only">Actions</span>
                </th>
              </tr>
            </thead>
            <tbody className={table.tbody}>
              {users.map((user) => {
                const locked = !!user.lockedUntil && new Date(user.lockedUntil) > new Date()
                return (
                  <tr key={user.id} className={table.tr}>
                    <td className={table.td}>
                      <p className="font-medium text-slate-900">{user.fullName}</p>
                      <p className="mt-0.5 text-xs text-slate-500">{user.email}</p>
                      {user.universityIdNumber ? (
                        <p className="mt-0.5 font-mono text-[11px] text-slate-400">
                          {user.universityIdNumber}
                        </p>
                      ) : null}
                    </td>
                    <td className={table.td}>
                      <RoleList roles={user.roles} />
                    </td>
                    {!isSuperAdmin ? (
                      <td className={table.td}>
                        <span className="text-sm text-slate-600">
                          {departments.find((department) => department.id === user.departmentId)
                            ?.name ?? '—'}
                        </span>
                      </td>
                    ) : null}
                    {isSuperAdmin ? (
                      <td className={table.td}>
                        <span className="text-sm">{user.university?.code ?? 'Platform'}</span>
                      </td>
                    ) : null}
                    <td className={table.td}>
                      <div className="flex flex-wrap items-center gap-1.5">
                        <span
                          className={cn(
                            'inline-flex items-center rounded-full px-2 py-0.5 text-xs font-medium ring-1 ring-inset',
                            user.isActive
                              ? 'bg-green-50 text-green-700 ring-green-200'
                              : 'bg-slate-100 text-slate-600 ring-slate-200',
                          )}
                        >
                          {user.isActive ? 'Active' : 'Inactive'}
                        </span>
                        {user.approvalStatus === 'Pending' ? (
                          <span className="inline-flex items-center gap-1 rounded-full bg-amber-50 px-2 py-0.5 text-xs font-medium text-amber-700 ring-1 ring-amber-200 ring-inset">
                            <ClockIcon className="h-3 w-3" />
                            Awaiting approval
                          </span>
                        ) : null}
                        {user.approvalStatus === 'Rejected' ? (
                          <span className="inline-flex items-center rounded-full bg-red-50 px-2 py-0.5 text-xs font-medium text-red-700 ring-1 ring-red-200 ring-inset">
                            Declined
                          </span>
                        ) : null}
                        {locked ? (
                          <span className="inline-flex items-center gap-1 rounded-full bg-amber-50 px-2 py-0.5 text-xs font-medium text-amber-700 ring-1 ring-amber-200 ring-inset">
                            <ClockIcon className="h-3 w-3" />
                            Locked
                          </span>
                        ) : null}
                      </div>
                    </td>
                    <td className={table.td}>
                      <span className="text-sm text-slate-600">
                        {formatDateTime(user.lastLoginAt)}
                      </span>
                    </td>
                    <td className={table.td}>
                      <div className="flex flex-wrap justify-end gap-1.5">
                        <Button
                          size="sm"
                          variant="secondary"
                          onClick={() => setDialog({ kind: 'roles', user })}
                        >
                          Roles
                        </Button>
                        <Button
                          size="sm"
                          variant="ghost"
                          onClick={() => setDialog({ kind: 'password', user })}
                        >
                          Password
                        </Button>
                        <Button
                          size="sm"
                          variant="ghost"
                          onClick={() => setDialog({ kind: 'active', user })}
                        >
                          {user.isActive ? 'Deactivate' : 'Reactivate'}
                        </Button>
                        <Button
                          size="sm"
                          variant="ghost"
                          onClick={() => setDialog({ kind: 'delete', user })}
                        >
                          Delete
                        </Button>
                      </div>
                    </td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
      )}

      <p className="flex items-center gap-2 text-xs text-slate-500">
        <ShieldIcon className="h-4 w-4" />
        Deactivating an account never deletes its report history. Password resets revoke all
        active sessions.
      </p>

      <CreateUserDialog
        open={dialog?.kind === 'create'}
        onClose={() => setDialog(null)}
        universities={universities}
        departments={departments}
        isSuperAdmin={isSuperAdmin}
        onCreated={() => refresh('Account created.')}
      />
      {dialog?.kind === 'roles' ? (
        <RolesDialog
          key={dialog.user.id}
          user={dialog.user}
          departments={departments}
          isSuperAdmin={isSuperAdmin}
          onClose={() => setDialog(null)}
          onSaved={() => refresh('Roles and department updated.')}
        />
      ) : null}
      {dialog?.kind === 'password' ? (
        <PasswordDialog
          key={dialog.user.id}
          user={dialog.user}
          onClose={() => setDialog(null)}
          onSaved={() => refresh('Password reset; the user must sign in again.')}
        />
      ) : null}
      {dialog?.kind === 'active' ? (
        <ActiveDialog
          key={dialog.user.id}
          user={dialog.user}
          onClose={() => setDialog(null)}
          onSaved={() => refresh('Account updated.')}
        />
      ) : null}
      {dialog?.kind === 'delete' ? (
        <DeleteDialog
          key={dialog.user.id}
          user={dialog.user}
          onClose={() => setDialog(null)}
          onDeleted={() => refresh('Account deleted.')}
        />
      ) : null}
    </div>
  )
}
