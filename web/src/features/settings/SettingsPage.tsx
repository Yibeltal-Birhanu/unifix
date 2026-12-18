import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  AlertTriangleIcon,
  CheckCircleIcon,
  ClockIcon,
  SettingsIcon,
  ShieldIcon,
} from '@/components/icons'
import { PriorityBadge } from '@/components/ui/Badge'
import { Button } from '@/components/ui/Button'
import { Card, CardBody, CardHeader } from '@/components/ui/Card'
import { Field, Select, TextInput } from '@/components/ui/Field'
import { LinkButton } from '@/components/ui/LinkButton'
import { Modal } from '@/components/ui/Modal'
import { PageHeader } from '@/components/ui/PageHeader'
import { CardSkeleton, TableRowsSkeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { api, isApiError } from '@/lib/api'
import { useAuth } from '@/lib/auth-context'
import { cn } from '@/lib/cn'
import { formatDateTime, formatNumber } from '@/lib/format'
import { PRIORITY_META } from '@/lib/status'
import { table } from '@/lib/styles'
import type { CategorySetting, Priority, UniversitySettings } from '@/lib/types'

const PRIORITIES: Priority[] = ['Low', 'Normal', 'High', 'Urgent']

const COMMON_TIMEZONES = [
  'Africa/Addis_Ababa',
  'Africa/Nairobi',
  'Africa/Cairo',
  'UTC',
  'Europe/London',
  'America/New_York',
]

interface CategoryFormState {
  name: string
  code: string
  defaultPriority: Priority
  slaHours: string
  sortOrder: string
  defaultDepartmentId: string
}

const EMPTY_CATEGORY: CategoryFormState = {
  name: '',
  code: '',
  defaultPriority: 'Normal',
  slaHours: '48',
  sortOrder: '0',
  defaultDepartmentId: '',
}

function errorMessage(error: unknown): string {
  if (isApiError(error)) {
    if (error.fieldErrors) {
      const first = Object.values(error.fieldErrors)[0]?.[0]
      if (first) return first
    }
    return error.message
  }
  return error instanceof Error ? error.message : 'The request could not be completed.'
}

function formatDurationHint(rawHours: string): string {
  const hours = Number(rawHours)
  if (!Number.isFinite(hours) || hours < 1) return 'Enter 1–8760h'
  if (hours % 24 === 0 && hours >= 24) {
    const days = hours / 24
    return `${hours}h (${days} ${days === 1 ? 'day' : 'days'})`
  }
  return `${hours} ${hours === 1 ? 'hour' : 'hours'}`
}

function PrioritySlaSection({
  settings,
  onSaved,
}: {
  settings: UniversitySettings
  onSaved: (updated: UniversitySettings) => void
}) {
  const [urgent, setUrgent] = useState(String(settings.urgentSlaHours ?? 4))
  const [high, setHigh] = useState(String(settings.highSlaHours ?? 24))
  const [normal, setNormal] = useState(String(settings.normalSlaHours ?? 72))
  const [low, setLow] = useState(String(settings.lowSlaHours ?? 168))
  const [error, setError] = useState<string | null>(null)

  const mutation = useMutation({
    mutationFn: () =>
      api.updateUniversitySettings({
        urgentSlaHours: Number(urgent),
        highSlaHours: Number(high),
        normalSlaHours: Number(normal),
        lowSlaHours: Number(low),
      }),
    onSuccess: (updated) => {
      setError(null)
      onSaved(updated)
    },
    onError: (err) => setError(errorMessage(err)),
  })

  function parseValid(value: string): number | null {
    const n = Number(value)
    return Number.isInteger(n) && n >= 1 && n <= 8760 ? n : null
  }

  function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (
      parseValid(urgent) === null ||
      parseValid(high) === null ||
      parseValid(normal) === null ||
      parseValid(low) === null
    ) {
      setError('Each priority time must be a whole number between 1 and 8760 hours.')
      return
    }
    setError(null)
    mutation.mutate()
  }

  function resetDefaults() {
    setUrgent('4')
    setHigh('24')
    setNormal('72')
    setLow('168')
    setError(null)
  }

  const dirty =
    Number(urgent) !== (settings.urgentSlaHours ?? 4) ||
    Number(high) !== (settings.highSlaHours ?? 24) ||
    Number(normal) !== (settings.normalSlaHours ?? 72) ||
    Number(low) !== (settings.lowSlaHours ?? 168)

  const rows: Array<{
    priority: Priority
    id: string
    value: string
    onChange: (value: string) => void
  }> = [
    { priority: 'Urgent', id: 'sla-urgent', value: urgent, onChange: setUrgent },
    { priority: 'High', id: 'sla-high', value: high, onChange: setHigh },
    { priority: 'Normal', id: 'sla-normal', value: normal, onChange: setNormal },
    { priority: 'Low', id: 'sla-low', value: low, onChange: setLow },
  ]

  return (
    <Card>
      <CardHeader
        title="Priority SLA adjustment"
        description="Set the maximum hours allowed for each priority level. Applies to new reports and future priority changes."
      />
      <CardBody>
        {error ? (
          <div
            role="alert"
            className="mb-4 flex gap-2 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700"
          >
            <AlertTriangleIcon className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{error}</span>
          </div>
        ) : null}

        <form onSubmit={handleSubmit} className="space-y-4" noValidate>
          <div className="divide-y divide-line/70">
            {rows.map((row) => (
              <div
                key={row.priority}
                className="flex flex-wrap items-center justify-between gap-3 py-3 first:pt-0"
              >
                <div className="space-y-1">
                  <PriorityBadge priority={row.priority} />
                  <p className="text-xs text-slate-500">{formatDurationHint(row.value)}</p>
                </div>
                <div className="flex items-center gap-2">
                  <label htmlFor={row.id} className="sr-only">
                    {row.priority} SLA hours
                  </label>
                  <TextInput
                    id={row.id}
                    type="number"
                    min={1}
                    max={8760}
                    required
                    className="w-28 text-right tabular-nums"
                    value={row.value}
                    onChange={(event) => row.onChange(event.target.value)}
                  />
                  <span className="inline-flex items-center gap-1 text-xs font-medium text-slate-500">
                    <ClockIcon className="h-3.5 w-3.5 text-slate-400" />
                    hrs
                  </span>
                </div>
              </div>
            ))}
          </div>

          <div className="flex flex-wrap items-center justify-between gap-3 border-t border-line/80 pt-4">
            <Button
              type="button"
              variant="ghost"
              size="sm"
              disabled={mutation.isPending}
              onClick={resetDefaults}
            >
              Reset defaults
            </Button>
            <Button type="submit" loading={mutation.isPending} disabled={!dirty}>
              Save priority times
            </Button>
          </div>
        </form>
      </CardBody>
    </Card>
  )
}

function UniversityProfileSection({
  settings,
  onSaved,
}: {
  settings: UniversitySettings
  onSaved: (updated: UniversitySettings) => void
}) {
  const [name, setName] = useState(settings.name)
  const [code, setCode] = useState(settings.code)
  const [timezone, setTimezone] = useState(settings.timezone)
  const [joinCode, setJoinCode] = useState(settings.joinCode ?? '')
  const [error, setError] = useState<string | null>(null)

  const mutation = useMutation({
    mutationFn: () =>
      api.updateUniversitySettings({
        name: name.trim(),
        code: code.trim().toUpperCase(),
        timezone: timezone.trim(),
        joinCode: joinCode.trim().toUpperCase(),
      }),
    onSuccess: (updated) => {
      setError(null)
      onSaved(updated)
    },
    onError: (err) => setError(errorMessage(err)),
  })

  function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!name.trim()) {
      setError('University name is required.')
      return
    }
    const normalizedCode = code.trim().toUpperCase()
    if (!/^[A-Z]{2,8}$/.test(normalizedCode)) {
      setError('University code must be 2–8 uppercase letters.')
      return
    }
    if (!timezone.trim()) {
      setError('Timezone is required.')
      return
    }
    const normalizedJoinCode = joinCode.trim().toUpperCase()
    if (normalizedJoinCode && !/^[A-Z0-9]{6,32}$/.test(normalizedJoinCode)) {
      setError('Community join code must be 6–32 letters and digits, or empty to close sign-up.')
      return
    }
    mutation.mutate()
  }

  const normalizedCode = code.trim().toUpperCase()
  const dirty =
    name.trim() !== settings.name ||
    normalizedCode !== settings.code ||
    timezone.trim() !== settings.timezone ||
    joinCode.trim().toUpperCase() !== (settings.joinCode ?? '')

  return (
    <Card>
      <CardHeader
        title="University profile"
        description="Tenant display identity and local timezone used across reports and analytics."
      />
      <CardBody className="space-y-5">
        {error ? (
          <div
            role="alert"
            className="flex gap-2 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700"
          >
            <AlertTriangleIcon className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{error}</span>
          </div>
        ) : null}

        <form onSubmit={handleSubmit} className="grid gap-4 md:grid-cols-3" noValidate>
          <Field label="University name" htmlFor="settings-uni-name">
            <TextInput
              id="settings-uni-name"
              required
              value={name}
              onChange={(event) => setName(event.target.value)}
            />
          </Field>

          <Field
            label="University code"
            htmlFor="settings-uni-code"
            hint="2–8 uppercase letters. Applies to new report references; existing references stay unchanged."
          >
            <TextInput
              id="settings-uni-code"
              required
              maxLength={8}
              value={code}
              onChange={(event) =>
                setCode(event.target.value.toUpperCase().replace(/[^A-Z]/g, ''))
              }
            />
          </Field>

          <Field
            label="Timezone"
            htmlFor="settings-uni-tz"
            hint="IANA timezone identifier (e.g. Africa/Addis_Ababa)."
          >
            <TextInput
              id="settings-uni-tz"
              list="common-timezones"
              value={timezone}
              onChange={(event) => setTimezone(event.target.value)}
            />
            <datalist id="common-timezones">
              {COMMON_TIMEZONES.map((tz) => (
                <option key={tz} value={tz} />
              ))}
            </datalist>
          </Field>

          <Field
            label="Community join code"
            htmlFor="settings-join-code"
            hint="Community members need this code to sign up. Leave empty to close community sign-up."
          >
            <TextInput
              id="settings-join-code"
              maxLength={32}
              value={joinCode}
              onChange={(event) =>
                setJoinCode(event.target.value.toUpperCase().replace(/[^A-Z0-9]/g, ''))
              }
              placeholder="WSUOPEN26"
            />
          </Field>

          <div className="flex flex-wrap items-center justify-between gap-3 border-t border-line/80 pt-4 md:col-span-3">
            <div className="flex flex-wrap gap-4 text-xs text-slate-500">
              <span>
                <strong className="font-semibold text-slate-800 tabular-nums">
                  {formatNumber(settings.activeDepartmentsCount)}
                </strong>{' '}
                departments
              </span>
              <span>
                <strong className="font-semibold text-slate-800 tabular-nums">
                  {formatNumber(settings.activeCategoriesCount)}
                </strong>{' '}
                categories
              </span>
              <span>
                <strong className="font-semibold text-slate-800 tabular-nums">
                  {formatNumber(settings.activeBuildingsCount)}
                </strong>{' '}
                buildings
              </span>
              <span>
                <strong className="font-semibold text-slate-800 tabular-nums">
                  {formatNumber(settings.activeLocationsCount)}
                </strong>{' '}
                locations
              </span>
              <span>Last updated {formatDateTime(settings.updatedAt)}</span>
            </div>
            <Button type="submit" loading={mutation.isPending} disabled={!dirty}>
              Save profile
            </Button>
          </div>
        </form>
      </CardBody>
    </Card>
  )
}

export function SettingsPage() {
  const { session, updateUniversity } = useAuth()
  const queryClient = useQueryClient()
  const isAdmin = session?.user.roles.includes('Admin') ?? false

  const [includeInactive, setIncludeInactive] = useState(false)
  const [creating, setCreating] = useState(false)
  const [editing, setEditing] = useState<CategorySetting | null>(null)
  const [form, setForm] = useState<CategoryFormState>(EMPTY_CATEGORY)
  const [formError, setFormError] = useState<string | null>(null)
  const [notice, setNotice] = useState<string | null>(null)

  const universityQuery = useQuery({
    queryKey: ['settings', 'university'],
    queryFn: () => api.getUniversitySettings(),
    enabled: isAdmin,
  })

  const categoriesQuery = useQuery({
    queryKey: ['categories', 'manage', includeInactive],
    queryFn: () => api.manageCategories(includeInactive),
    enabled: isAdmin,
  })

  const departmentsQuery = useQuery({
    queryKey: ['departments'],
    queryFn: () => api.listDepartments(),
    enabled: isAdmin,
  })

  const invalidate = () => {
    void queryClient.invalidateQueries({ queryKey: ['categories'] })
    void queryClient.invalidateQueries({ queryKey: ['departments'] })
    void queryClient.invalidateQueries({ queryKey: ['settings'] })
  }

  const saveCategory = useMutation({
    mutationFn: () => {
      const sla = Number(form.slaHours)
      const order = Number(form.sortOrder) || 0
      if (editing) {
        return api.updateCategory(editing.id, {
          name: form.name.trim(),
          code: form.code.trim().toUpperCase(),
          defaultPriority: form.defaultPriority,
          slaHours: sla,
          sortOrder: order,
          defaultDepartmentId: form.defaultDepartmentId || null,
          clearDefaultDepartment: form.defaultDepartmentId === '',
        })
      }
      return api.createCategory({
        name: form.name.trim(),
        code: form.code.trim().toUpperCase(),
        defaultPriority: form.defaultPriority,
        slaHours: sla,
        sortOrder: order,
        defaultDepartmentId: form.defaultDepartmentId || null,
      })
    },
    onSuccess: (saved) => {
      invalidate()
      closeModal()
      setNotice(
        editing
          ? `Updated category “${saved.name}” (${saved.slaHours}h SLA).`
          : `Created category “${saved.name}”.`,
      )
    },
    onError: (err) => setFormError(errorMessage(err)),
  })

  const toggleCategory = useMutation({
    mutationFn: (category: CategorySetting) =>
      api.updateCategory(category.id, { isActive: !category.isActive }),
    onSuccess: (updated) => {
      invalidate()
      setNotice(
        updated.isActive
          ? `Reactivated category “${updated.name}”.`
          : `Retired category “${updated.name}”. Existing reports keep their category reference.`,
      )
    },
    onError: (err) => setNotice(errorMessage(err)),
  })

  function openCreate() {
    setEditing(null)
    setForm(EMPTY_CATEGORY)
    setFormError(null)
    setCreating(true)
  }

  function openEdit(category: CategorySetting) {
    setCreating(false)
    setEditing(category)
    setForm({
      name: category.name,
      code: category.code,
      defaultPriority: category.defaultPriority,
      slaHours: String(category.slaHours),
      sortOrder: String(category.sortOrder),
      defaultDepartmentId: category.defaultDepartmentId ?? '',
    })
    setFormError(null)
  }

  function closeModal() {
    setCreating(false)
    setEditing(null)
    setForm(EMPTY_CATEGORY)
    setFormError(null)
  }

  function handleCategorySubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const sla = Number(form.slaHours)
    if (!form.name.trim() || !form.code.trim()) {
      setFormError('Category name and code are required.')
      return
    }
    if (!Number.isInteger(sla) || sla < 1 || sla > 8760) {
      setFormError('SLA hours must be a whole number between 1 and 8760.')
      return
    }
    setFormError(null)
    saveCategory.mutate()
  }

  const categories = categoriesQuery.data ?? []
  const departments = departmentsQuery.data ?? []

  return (
    <div className="space-y-6">
      <PageHeader
        title="Settings"
        description={
          isAdmin
            ? 'University profile, issue categories with SLA targets, and workflow policies.'
            : 'Account overview and workspace preferences.'
        }
        actions={
          <LinkButton to="/change-password" variant="secondary" size="sm">
            <ShieldIcon className="h-4 w-4" />
            Change password
          </LinkButton>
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

      {!isAdmin ? (
        <Card>
          <CardHeader
            title="Account"
            description="Your signed-in profile and workspace role."
          />
          <CardBody className="space-y-2 text-sm text-slate-700">
            <p>
              <span className="text-slate-500">Name:</span>{' '}
              <span className="font-medium text-slate-900">{session?.user.fullName}</span>
            </p>
            <p>
              <span className="text-slate-500">Email:</span> {session?.user.email}
            </p>
            <p>
              <span className="text-slate-500">Roles:</span> {session?.user.roles.join(', ')}
            </p>
          </CardBody>
        </Card>
      ) : (
        <>
          {universityQuery.isPending ? (
            <Card>
              <CardBody>
                <CardSkeleton lines={3} />
              </CardBody>
            </Card>
          ) : universityQuery.isError ? (
            <Card>
              <ErrorState
                title="Could not load university profile"
                message={errorMessage(universityQuery.error)}
                onRetry={() => void universityQuery.refetch()}
              />
            </Card>
          ) : universityQuery.data ? (
            <UniversityProfileSection
              key={`${universityQuery.data.id}-${universityQuery.data.updatedAt}`}
              settings={universityQuery.data}
              onSaved={(updated) => {
                queryClient.setQueryData(['settings', 'university'], updated)
                void queryClient.invalidateQueries({ queryKey: ['settings', 'university'] })
                void queryClient.invalidateQueries({ queryKey: ['universities'] })
                updateUniversity({
                  id: updated.id,
                  name: updated.name,
                  code: updated.code,
                })
                setNotice('University profile saved.')
              }}
            />
          ) : null}

          <Card className="overflow-hidden">
            <CardHeader
              title="Categories & SLA targets"
              description="Default priority and SLA hours drive due dates on new reports. Updates apply to future submissions."
              action={
                <div className="flex flex-wrap items-center gap-3">
                  <label className="inline-flex cursor-pointer items-center gap-2 text-xs text-slate-600">
                    <input
                      type="checkbox"
                      className="h-4 w-4 rounded accent-[var(--color-primary)]"
                      checked={includeInactive}
                      onChange={(event) => setIncludeInactive(event.target.checked)}
                    />
                    Show retired
                  </label>
                  <Button size="sm" onClick={openCreate}>
                    <SettingsIcon className="h-4 w-4" />
                    New category
                  </Button>
                </div>
              }
            />

            {categoriesQuery.isPending ? (
              <div className="overflow-hidden">
                <table className={table.table}>
                  <tbody className={table.tbody}>
                    <TableRowsSkeleton rows={5} columns={6} />
                  </tbody>
                </table>
              </div>
            ) : categoriesQuery.isError ? (
              <ErrorState
                title="Could not load categories"
                message={errorMessage(categoriesQuery.error)}
                onRetry={() => void categoriesQuery.refetch()}
              />
            ) : categories.length === 0 ? (
              <EmptyState
                title="No categories configured"
                description="Add a category with default priority and SLA hours to start accepting reports."
                action={<Button onClick={openCreate}>New category</Button>}
              />
            ) : (
              <div className="scroll-slim overflow-x-auto">
                <table className={table.table}>
                  <thead className={table.head}>
                    <tr>
                      <th scope="col" className={table.th}>Code</th>
                      <th scope="col" className={table.th}>Category</th>
                      <th scope="col" className={table.th}>Default priority</th>
                      <th scope="col" className={table.th}>SLA hours</th>
                      <th scope="col" className={table.th}>Default department</th>
                      <th scope="col" className={table.th}>Status</th>
                      <th scope="col" className={table.th}>
                        <span className="sr-only">Actions</span>
                      </th>
                    </tr>
                  </thead>
                  <tbody className={table.tbody}>
                    {categories.map((category) => (
                      <tr key={category.id} className={table.tr}>
                        <td className={cn(table.td, 'font-mono text-xs whitespace-nowrap text-slate-600')}>
                          {category.code}
                        </td>
                        <td className={cn(table.td, 'font-medium text-slate-900')}>
                          {category.name}
                        </td>
                        <td className={table.td}>
                          <PriorityBadge priority={category.defaultPriority} />
                        </td>
                        <td className={cn(table.td, 'whitespace-nowrap text-slate-700 tabular-nums')}>
                          {category.slaHours}h
                        </td>
                        <td className={cn(table.td, 'whitespace-nowrap text-slate-600')}>
                          {category.defaultDepartmentName ?? (
                            <span className="text-slate-400">Unassigned</span>
                          )}
                        </td>
                        <td className={table.td}>
                          <span
                            className={cn(
                              'inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium ring-1 ring-inset',
                              category.isActive
                                ? 'bg-green-50 text-green-700 ring-green-200'
                                : 'bg-slate-100 text-slate-600 ring-slate-200',
                            )}
                          >
                            {category.isActive ? 'Active' : 'Retired'}
                          </span>
                        </td>
                        <td className={table.td}>
                          <div className="flex justify-end gap-2">
                            <Button size="sm" variant="secondary" onClick={() => openEdit(category)}>
                              Edit
                            </Button>
                            <Button
                              size="sm"
                              variant="ghost"
                              disabled={toggleCategory.isPending}
                              onClick={() => toggleCategory.mutate(category)}
                            >
                              {category.isActive ? 'Retire' : 'Reactivate'}
                            </Button>
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </Card>

          <div className="grid gap-6 lg:grid-cols-2">
            {universityQuery.data ? (
              <PrioritySlaSection
                key={`sla-${universityQuery.data.id}-${universityQuery.data.updatedAt}`}
                settings={universityQuery.data}
                onSaved={(updated) => {
                  queryClient.setQueryData(['settings', 'university'], updated)
                  void queryClient.invalidateQueries({ queryKey: ['settings', 'university'] })
                  setNotice('Priority SLA times updated.')
                }}
              />
            ) : (
              <Card>
                <CardBody>
                  <CardSkeleton lines={4} />
                </CardBody>
              </Card>
            )}

            <Card>
              <CardHeader
                title="Active notification rules"
                description="In-app inbox alerts delivered automatically during the report lifecycle."
              />
              <CardBody className="space-y-3 text-sm text-slate-600">
                <ul className="space-y-2.5">
                  {[
                    'Admins notified when a student submits a new report or reopens a resolved report.',
                    'Assigned technician notified when work is returned from verification for rework.',
                    'Student reporter notified when a report is resolved or rejected.',
                    'Technician and admins notified when a student submits verification feedback & rating.',
                  ].map((rule) => (
                    <li key={rule} className="flex items-start gap-2">
                      <CheckCircleIcon className="mt-0.5 h-4 w-4 shrink-0 text-emerald-600" />
                      <span>{rule}</span>
                    </li>
                  ))}
                </ul>
                <div className="flex flex-wrap gap-2 border-t border-line/80 pt-3">
                  <LinkButton to="/departments" variant="secondary" size="sm">
                    Manage department routing
                  </LinkButton>
                  <LinkButton to="/users" variant="ghost" size="sm">
                    Manage staff accounts
                  </LinkButton>
                </div>
              </CardBody>
            </Card>
          </div>
        </>
      )}

      <Modal
        open={creating || editing !== null}
        onClose={closeModal}
        title={editing ? `Edit category · ${editing.name}` : 'New category'}
        description="Categories classify student reports and set default SLA due dates."
        footer={
          <>
            <Button variant="secondary" onClick={closeModal} disabled={saveCategory.isPending}>
              Cancel
            </Button>
            <Button type="submit" form="category-form" loading={saveCategory.isPending}>
              {editing ? 'Save changes' : 'Create category'}
            </Button>
          </>
        }
      >
        {formError ? (
          <div
            role="alert"
            className="mb-4 flex gap-2 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700"
          >
            <AlertTriangleIcon className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{formError}</span>
          </div>
        ) : null}
        <form id="category-form" onSubmit={handleCategorySubmit} className="space-y-4" noValidate>
          <Field label="Category name" htmlFor="cat-name">
            <TextInput
              id="cat-name"
              autoFocus
              required
              value={form.name}
              onChange={(event) => setForm((prev) => ({ ...prev, name: event.target.value }))}
              placeholder="Electrical"
            />
          </Field>
          <Field
            label="Code"
            htmlFor="cat-code"
            hint="2–16 uppercase letters, digits, hyphens or underscores."
          >
            <TextInput
              id="cat-code"
              required
              maxLength={16}
              value={form.code}
              onChange={(event) =>
                setForm((prev) => ({
                  ...prev,
                  code: event.target.value.toUpperCase().replace(/[^A-Z0-9_-]/g, ''),
                }))
              }
              placeholder="ELEC"
            />
          </Field>
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Default priority" htmlFor="cat-priority">
              <Select
                id="cat-priority"
                value={form.defaultPriority}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    defaultPriority: event.target.value as Priority,
                  }))
                }
              >
                {PRIORITIES.map((priority) => (
                  <option key={priority} value={priority}>
                    {PRIORITY_META[priority].label}
                  </option>
                ))}
              </Select>
            </Field>
            <Field label="SLA hours (1–8760)" htmlFor="cat-sla">
              <TextInput
                id="cat-sla"
                type="number"
                min={1}
                max={8760}
                required
                value={form.slaHours}
                onChange={(event) => setForm((prev) => ({ ...prev, slaHours: event.target.value }))}
              />
            </Field>
          </div>
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Sort order" htmlFor="cat-order">
              <TextInput
                id="cat-order"
                type="number"
                value={form.sortOrder}
                onChange={(event) => setForm((prev) => ({ ...prev, sortOrder: event.target.value }))}
              />
            </Field>
            <Field label="Default department (optional)" htmlFor="cat-dept">
              <Select
                id="cat-dept"
                value={form.defaultDepartmentId}
                onChange={(event) =>
                  setForm((prev) => ({ ...prev, defaultDepartmentId: event.target.value }))
                }
              >
                <option value="">Unassigned</option>
                {departments.map((department) => (
                  <option key={department.id} value={department.id}>
                    {department.name}
                  </option>
                ))}
              </Select>
            </Field>
          </div>
        </form>
      </Modal>
    </div>
  )
}
