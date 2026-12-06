import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { AlertTriangleIcon, DepartmentsIcon, UsersIcon } from '@/components/icons'
import { PriorityBadge } from '@/components/ui/Badge'
import { Button } from '@/components/ui/Button'
import { Card, CardHeader } from '@/components/ui/Card'
import { Field, Select, TextInput } from '@/components/ui/Field'
import { Modal } from '@/components/ui/Modal'
import { PageHeader } from '@/components/ui/PageHeader'
import { TableRowsSkeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { api, isApiError } from '@/lib/api'
import { cn } from '@/lib/cn'
import { formatNumber } from '@/lib/format'
import { table } from '@/lib/styles'
import type { CategorySetting, Department } from '@/lib/types'

interface DepartmentFormState {
  name: string
  code: string
  email: string
}

const EMPTY_FORM: DepartmentFormState = { name: '', code: '', email: '' }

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

export function DepartmentsPage() {
  const queryClient = useQueryClient()
  const [includeInactive, setIncludeInactive] = useState(false)
  const [creating, setCreating] = useState(false)
  const [editing, setEditing] = useState<Department | null>(null)
  const [form, setForm] = useState<DepartmentFormState>(EMPTY_FORM)
  const [formError, setFormError] = useState<string | null>(null)
  const [notice, setNotice] = useState<string | null>(null)

  const departmentsQuery = useQuery({
    queryKey: ['departments', 'manage', includeInactive],
    queryFn: () => api.listDepartments(includeInactive),
  })

  const categoriesQuery = useQuery({
    queryKey: ['categories', 'manage', false],
    queryFn: () => api.manageCategories(false),
  })

  const invalidate = () => {
    void queryClient.invalidateQueries({ queryKey: ['departments'] })
    void queryClient.invalidateQueries({ queryKey: ['categories'] })
  }

  const saveDepartment = useMutation({
    mutationFn: () =>
      editing
        ? api.updateDepartment(editing.id, {
            name: form.name.trim(),
            code: form.code.trim().toUpperCase(),
            email: form.email.trim(),
          })
        : api.createDepartment({
            name: form.name.trim(),
            code: form.code.trim().toUpperCase(),
            email: form.email.trim() || null,
          }),
    onSuccess: (saved) => {
      invalidate()
      closeModal()
      setNotice(
        editing
          ? `Updated department “${saved.name}”.`
          : `Created department “${saved.name}”.`,
      )
    },
    onError: (error) => setFormError(errorMessage(error)),
  })

  const toggleActive = useMutation({
    mutationFn: (department: Department) =>
      api.updateDepartment(department.id, { isActive: !(department.isActive ?? true) }),
    onSuccess: (updated) => {
      invalidate()
      setNotice(
        updated.isActive === false
          ? `Retired “${updated.name}”. Existing assignment history remains intact.`
          : `Reactivated “${updated.name}”.`,
      )
    },
    onError: (error) => setNotice(errorMessage(error)),
  })

  const routeCategory = useMutation({
    mutationFn: ({ categoryId, departmentId }: { categoryId: string; departmentId: string | null }) =>
      api.setCategoryDefaultDepartment(categoryId, departmentId),
    onSuccess: (updated) => {
      invalidate()
      setNotice(
        updated.defaultDepartmentName
          ? `Default team for “${updated.name}” set to ${updated.defaultDepartmentName}.`
          : `Cleared default team for “${updated.name}”.`,
      )
    },
    onError: (error) => setNotice(errorMessage(error)),
  })

  function openCreate() {
    setEditing(null)
    setForm(EMPTY_FORM)
    setFormError(null)
    setCreating(true)
  }

  function openEdit(department: Department) {
    setCreating(false)
    setEditing(department)
    setForm({
      name: department.name,
      code: department.code,
      email: department.email ?? '',
    })
    setFormError(null)
  }

  function closeModal() {
    setCreating(false)
    setEditing(null)
    setForm(EMPTY_FORM)
    setFormError(null)
  }

  function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!form.name.trim() || !form.code.trim()) {
      setFormError('Department name and code are required.')
      return
    }
    setFormError(null)
    saveDepartment.mutate()
  }

  const departments = departmentsQuery.data ?? []
  const activeDepartments = departments.filter((department) => department.isActive !== false)
  const categories = categoriesQuery.data ?? []
  const categoryNameById = new Map(categories.map((category) => [category.id, category.name]))
  const totalTechnicians = activeDepartments.reduce(
    (sum, department) => sum + (department.technicianCount ?? 0),
    0,
  )
  const routedCount = categories.filter((category) => category.defaultDepartmentId != null).length

  return (
    <div className="space-y-6">
      <PageHeader
        title="Departments"
        description="Manage maintenance teams, technician capacity, and default category routing."
        actions={
          <div className="flex flex-wrap items-center gap-3">
            <label className="inline-flex cursor-pointer items-center gap-2 text-sm text-slate-600">
              <input
                type="checkbox"
                className="h-4 w-4 rounded accent-[var(--color-primary)]"
                checked={includeInactive}
                onChange={(event) => setIncludeInactive(event.target.checked)}
              />
              Show retired
            </label>
            <Button onClick={openCreate}>
              <DepartmentsIcon className="h-4 w-4" />
              New department
            </Button>
          </div>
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

      <div className="grid gap-4 sm:grid-cols-3">
        <Card className="p-5">
          <div className="flex items-start justify-between gap-3">
            <div>
              <p className="text-[11px] font-semibold tracking-[0.12em] text-slate-500 uppercase">
                Active departments
              </p>
              <p className="mt-2 text-3xl font-semibold tracking-tight text-slate-900 tabular-nums">
                {formatNumber(activeDepartments.length)}
              </p>
            </div>
            <span className="grid h-10 w-10 place-items-center rounded-lg bg-primary-soft text-primary">
              <DepartmentsIcon className="h-5 w-5" />
            </span>
          </div>
          <p className="mt-3 text-xs text-slate-500">Available in assignment queues.</p>
        </Card>

        <Card className="p-5">
          <div className="flex items-start justify-between gap-3">
            <div>
              <p className="text-[11px] font-semibold tracking-[0.12em] text-slate-500 uppercase">
                Active technicians
              </p>
              <p className="mt-2 text-3xl font-semibold tracking-tight text-slate-900 tabular-nums">
                {formatNumber(totalTechnicians)}
              </p>
            </div>
            <span className="grid h-10 w-10 place-items-center rounded-lg bg-slate-100 text-slate-600">
              <UsersIcon className="h-5 w-5" />
            </span>
          </div>
          <p className="mt-3 text-xs text-slate-500">Assigned across active maintenance units.</p>
        </Card>

        <Card className="p-5">
          <div className="flex items-start justify-between gap-3">
            <div>
              <p className="text-[11px] font-semibold tracking-[0.12em] text-slate-500 uppercase">
                Routed categories
              </p>
              <p className="mt-2 text-3xl font-semibold tracking-tight text-slate-900 tabular-nums">
                {formatNumber(routedCount)}
                <span className="text-base font-normal text-slate-500">
                  {' '}
                  / {formatNumber(categories.length)}
                </span>
              </p>
            </div>
            <span className="grid h-10 w-10 place-items-center rounded-lg bg-green-50 text-green-600">
              <DepartmentsIcon className="h-5 w-5" />
            </span>
          </div>
          <p className="mt-3 text-xs text-slate-500">Categories with a default team configured.</p>
        </Card>
      </div>

      {departmentsQuery.isPending ? (
        <div className={table.wrapper}>
          <table className={table.table}>
            <thead className={table.head}>
              <tr>
                <th className={table.th}>Code</th>
                <th className={table.th}>Department</th>
                <th className={table.th}>Technicians</th>
                <th className={table.th}>Open reports</th>
                <th className={table.th}>Default categories</th>
                <th className={table.th}>Status</th>
                <th className={table.th}>Actions</th>
              </tr>
            </thead>
            <tbody className={table.tbody}>
              <TableRowsSkeleton rows={5} columns={7} />
            </tbody>
          </table>
        </div>
      ) : departmentsQuery.isError ? (
        <Card>
          <ErrorState
            title="Could not load departments"
            message={errorMessage(departmentsQuery.error)}
            onRetry={() => void departmentsQuery.refetch()}
          />
        </Card>
      ) : departments.length === 0 ? (
        <Card>
          <EmptyState
            icon={<DepartmentsIcon className="h-6 w-6" />}
            title="No departments yet"
            description="Create a maintenance department so technicians and reports can be routed."
            action={<Button onClick={openCreate}>New department</Button>}
          />
        </Card>
      ) : (
        <Card className="overflow-hidden">
          <CardHeader
            title="Maintenance departments"
            description="Retiring a department hides it from new assignments without deleting historical reports."
          />
          <div className="scroll-slim overflow-x-auto">
            <table className={table.table}>
              <thead className={table.head}>
                <tr>
                  <th scope="col" className={table.th}>Code</th>
                  <th scope="col" className={table.th}>Department</th>
                  <th scope="col" className={table.th}>Technicians</th>
                  <th scope="col" className={table.th}>Open reports</th>
                  <th scope="col" className={table.th}>Default categories</th>
                  <th scope="col" className={table.th}>Status</th>
                  <th scope="col" className={table.th}>
                    <span className="sr-only">Actions</span>
                  </th>
                </tr>
              </thead>
              <tbody className={table.tbody}>
                {departments.map((department) => {
                  const active = department.isActive !== false
                  const routedIds = department.defaultCategoryIds ?? []
                  return (
                    <tr key={department.id} className={table.tr}>
                      <td className={cn(table.td, 'font-mono text-xs whitespace-nowrap text-slate-600')}>
                        {department.code}
                      </td>
                      <td className={table.td}>
                        <p className="font-medium text-slate-900">{department.name}</p>
                        {department.email ? (
                          <p className="mt-0.5 text-xs text-slate-500">{department.email}</p>
                        ) : null}
                      </td>
                      <td className={cn(table.td, 'tabular-nums')}>
                        {formatNumber(department.technicianCount ?? 0)}
                      </td>
                      <td className={cn(table.td, 'tabular-nums')}>
                        {formatNumber(department.openReportCount ?? 0)}
                      </td>
                      <td className={table.td}>
                        {routedIds.length === 0 ? (
                          <span className="text-xs text-slate-400">None</span>
                        ) : (
                          <div className="flex flex-wrap gap-1.5">
                            {routedIds.map((categoryId) => (
                              <span
                                key={categoryId}
                                className="rounded-md bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-700"
                              >
                                {categoryNameById.get(categoryId) ?? 'Category'}
                              </span>
                            ))}
                          </div>
                        )}
                      </td>
                      <td className={table.td}>
                        <span
                          className={cn(
                            'inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium ring-1 ring-inset',
                            active
                              ? 'bg-green-50 text-green-700 ring-green-200'
                              : 'bg-slate-100 text-slate-600 ring-slate-200',
                          )}
                        >
                          {active ? 'Active' : 'Retired'}
                        </span>
                      </td>
                      <td className={table.td}>
                        <div className="flex justify-end gap-2">
                          <Button size="sm" variant="secondary" onClick={() => openEdit(department)}>
                            Edit
                          </Button>
                          <Button
                            size="sm"
                            variant="ghost"
                            disabled={toggleActive.isPending}
                            onClick={() => toggleActive.mutate(department)}
                          >
                            {active ? 'Retire' : 'Reactivate'}
                          </Button>
                        </div>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        </Card>
      )}

      <Card className="overflow-hidden">
        <CardHeader
          title="Category routing"
          description="Set the default maintenance department suggested when triaging each category."
        />
        {categoriesQuery.isPending ? (
          <div className="overflow-hidden">
            <table className={table.table}>
              <tbody className={table.tbody}>
                <TableRowsSkeleton rows={5} columns={4} />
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
            title="No active categories"
            description="Create categories in Settings before configuring routing."
          />
        ) : (
          <div className="scroll-slim overflow-x-auto">
            <table className={table.table}>
              <thead className={table.head}>
                <tr>
                  <th scope="col" className={table.th}>Category</th>
                  <th scope="col" className={table.th}>Default priority</th>
                  <th scope="col" className={table.th}>SLA target</th>
                  <th scope="col" className={table.th}>Default department</th>
                </tr>
              </thead>
              <tbody className={table.tbody}>
                {categories.map((category: CategorySetting) => (
                  <tr key={category.id} className={table.tr}>
                    <td className={table.td}>
                      <p className="font-medium text-slate-900">{category.name}</p>
                      <p className="font-mono text-xs text-slate-500">{category.code}</p>
                    </td>
                    <td className={table.td}>
                      <PriorityBadge priority={category.defaultPriority} />
                    </td>
                    <td className={cn(table.td, 'whitespace-nowrap text-slate-600 tabular-nums')}>
                      {category.slaHours}h
                    </td>
                    <td className={cn(table.td, 'min-w-[14rem]')}>
                      <Select
                        aria-label={`Default department for ${category.name}`}
                        value={category.defaultDepartmentId ?? ''}
                        disabled={routeCategory.isPending}
                        onChange={(event) =>
                          routeCategory.mutate({
                            categoryId: category.id,
                            departmentId: event.target.value || null,
                          })
                        }
                      >
                        <option value="">No default department</option>
                        {activeDepartments.map((department) => (
                          <option key={department.id} value={department.id}>
                            {department.name} ({department.code})
                          </option>
                        ))}
                      </Select>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      <Modal
        open={creating || editing !== null}
        onClose={closeModal}
        title={editing ? `Edit department · ${editing.name}` : 'New department'}
        description="Codes are unique per university and used across assignment queues."
        footer={
          <>
            <Button variant="secondary" onClick={closeModal} disabled={saveDepartment.isPending}>
              Cancel
            </Button>
            <Button type="submit" form="department-form" loading={saveDepartment.isPending}>
              {editing ? 'Save changes' : 'Create department'}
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
        <form id="department-form" onSubmit={handleSubmit} className="space-y-4" noValidate>
          <Field label="Department name" htmlFor="dept-name">
            <TextInput
              id="dept-name"
              autoFocus
              required
              value={form.name}
              onChange={(event) => setForm((prev) => ({ ...prev, name: event.target.value }))}
              placeholder="Electrical Maintenance"
            />
          </Field>
          <Field
            label="Code"
            htmlFor="dept-code"
            hint="2–16 uppercase letters, digits, hyphens or underscores."
          >
            <TextInput
              id="dept-code"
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
          <Field label="Contact email (optional)" htmlFor="dept-email">
            <TextInput
              id="dept-email"
              type="email"
              value={form.email}
              onChange={(event) => setForm((prev) => ({ ...prev, email: event.target.value }))}
              placeholder="electrical@wsu.edu.et"
            />
          </Field>
        </form>
      </Modal>
    </div>
  )
}
