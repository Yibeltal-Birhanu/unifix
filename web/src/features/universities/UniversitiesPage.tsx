import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { AlertTriangleIcon, CheckCircleIcon, ShieldIcon, WrenchIcon } from '@/components/icons'
import { Button } from '@/components/ui/Button'
import { Card, CardBody } from '@/components/ui/Card'
import { Field, TextInput } from '@/components/ui/Field'
import { Modal } from '@/components/ui/Modal'
import { PageHeader } from '@/components/ui/PageHeader'
import { TableRowsSkeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { ApiError, api } from '@/lib/api'
import { formatDate } from '@/lib/format'
import { table } from '@/lib/styles'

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

function CreateUniversityDialog({
  open,
  onClose,
  onCreated,
}: {
  open: boolean
  onClose: () => void
  onCreated: () => void
}) {
  const [name, setName] = useState('')
  const [code, setCode] = useState('')
  const [timezone, setTimezone] = useState('Africa/Addis_Ababa')

  const mutation = useMutation({
    mutationFn: () => api.createUniversity({ name: name.trim(), code: code.trim(), timezone }),
    onSuccess: () => {
      setName('')
      setCode('')
      setTimezone('Africa/Addis_Ababa')
      onCreated()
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
      title="Provision a university"
      description="Creates an empty tenant. Add an administrator from the Users screen afterwards."
      footer={
        <>
          <Button variant="secondary" onClick={onClose} disabled={mutation.isPending}>
            Cancel
          </Button>
          <Button type="submit" form="create-university-form" loading={mutation.isPending}>
            Create tenant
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
      <form id="create-university-form" onSubmit={submit} className="space-y-4" noValidate>
        <Field label="University name" htmlFor="new-university-name">
          <TextInput
            id="new-university-name"
            autoFocus
            required
            value={name}
            onChange={(event) => setName(event.target.value)}
            placeholder="Bahir Dar University"
          />
        </Field>
        <Field
          label="Code"
          htmlFor="new-university-code"
          hint="2–8 uppercase letters. Used in report references and the sign-in tenant hint."
        >
          <TextInput
            id="new-university-code"
            required
            maxLength={8}
            value={code}
            onChange={(event) => setCode(event.target.value.toUpperCase().replace(/[^A-Z]/g, ''))}
            placeholder="BDU"
          />
        </Field>
        <Field label="Timezone" htmlFor="new-university-timezone">
          <TextInput
            id="new-university-timezone"
            value={timezone}
            onChange={(event) => setTimezone(event.target.value)}
            placeholder="Africa/Addis_Ababa"
          />
        </Field>
      </form>
    </Modal>
  )
}

export function UniversitiesPage() {
  const queryClient = useQueryClient()
  const [open, setOpen] = useState(false)
  const [notice, setNotice] = useState<string | null>(null)

  const universitiesQuery = useQuery({
    queryKey: ['universities'],
    queryFn: () => api.listUniversities(),
  })
  const universities = universitiesQuery.data ?? []

  function onCreated() {
    setOpen(false)
    setNotice('Tenant created. Add its administrator from the Users screen.')
    void queryClient.invalidateQueries({ queryKey: ['universities'] })
  }

  return (
    <div className="space-y-6">
      <PageHeader
        title="Universities"
        description="Platform tenants. Each tenant owns its buildings, reports and accounts."
        actions={
          <Button onClick={() => setOpen(true)}>
            <WrenchIcon className="h-4 w-4" />
            Provision tenant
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

      <Card>
        <CardBody className="flex items-start gap-3 border-b border-line/80 py-4">
          <ShieldIcon className="mt-0.5 h-5 w-5 shrink-0 text-primary" />
          <div>
            <p className="text-sm font-medium text-slate-900">Tenant isolation is structural</p>
            <p className="mt-1 text-sm leading-relaxed text-slate-500">
              Every tenant-owned row carries a university ID, and database foreign keys reject
              cross-tenant references. Platform operators cannot read report content.
            </p>
          </div>
        </CardBody>

        {universitiesQuery.isPending ? (
          <div className="overflow-x-auto">
            <table className={table.table}>
              <tbody className={table.tbody}>
                <TableRowsSkeleton rows={3} columns={4} />
              </tbody>
            </table>
          </div>
        ) : universitiesQuery.isError ? (
          <ErrorState
            message={describeError(universitiesQuery.error)}
            onRetry={() => void universitiesQuery.refetch()}
          />
        ) : universities.length === 0 ? (
          <EmptyState
            title="No tenants yet"
            description="Provision the first university to start onboarding campuses."
            action={<Button onClick={() => setOpen(true)}>Provision tenant</Button>}
          />
        ) : (
          <div className="scroll-slim overflow-x-auto">
            <table className={table.table}>
              <thead className={table.head}>
                <tr>
                  <th className={table.th}>University</th>
                  <th className={table.th}>Code</th>
                  <th className={table.th}>Timezone</th>
                  <th className={table.th}>Status</th>
                  <th className={table.th}>Created</th>
                </tr>
              </thead>
              <tbody className={table.tbody}>
                {universities.map((university) => (
                  <tr key={university.id} className={table.tr}>
                    <td className={table.td}>
                      <span className="font-medium text-slate-900">{university.name}</span>
                    </td>
                    <td className={table.td}>
                      <span className="rounded-md bg-slate-100 px-2 py-0.5 text-xs font-semibold tracking-wide text-slate-600">
                        {university.code}
                      </span>
                    </td>
                    <td className={table.td}>{university.timezone}</td>
                    <td className={table.td}>
                      <span className="inline-flex items-center gap-1.5 text-sm text-green-700">
                        <CheckCircleIcon className="h-4 w-4" />
                        {university.isActive ? 'Active' : 'Inactive'}
                      </span>
                    </td>
                    <td className={table.td}>{formatDate(university.createdAt)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      <CreateUniversityDialog
        open={open}
        onClose={() => setOpen(false)}
        onCreated={onCreated}
      />
    </div>
  )
}
