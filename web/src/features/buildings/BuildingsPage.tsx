import { useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { BuildingsIcon } from '@/components/icons'
import { Button } from '@/components/ui/Button'
import { Card, CardHeader } from '@/components/ui/Card'
import { Field, TextInput } from '@/components/ui/Field'
import { Modal } from '@/components/ui/Modal'
import { PageHeader } from '@/components/ui/PageHeader'
import { TableRowsSkeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { api, isApiError } from '@/lib/api'
import { cn } from '@/lib/cn'
import { table } from '@/lib/styles'
import type { Building } from '@/lib/types'

interface FormState {
  name: string
  code: string
  addressNote: string
}

const EMPTY_FORM: FormState = { name: '', code: '', addressNote: '' }

export function BuildingsPage() {
  const queryClient = useQueryClient()
  const [editing, setEditing] = useState<Building | null>(null)
  const [creating, setCreating] = useState(false)
  const [form, setForm] = useState<FormState>(EMPTY_FORM)
  const [formError, setFormError] = useState<string | null>(null)

  const buildingsQuery = useQuery({
    queryKey: ['buildings', 'all'],
    queryFn: () => api.listBuildings(true),
    staleTime: 5 * 60_000,
  })

  const invalidate = () => {
    void queryClient.invalidateQueries({ queryKey: ['buildings'] })
    void queryClient.invalidateQueries({ queryKey: ['locations'] })
  }

  const save = useMutation({
    mutationFn: () =>
      editing
        ? api.updateBuilding(editing.id, {
            name: form.name,
            code: form.code,
            addressNote: form.addressNote || null,
          })
        : api.createBuilding({
            name: form.name,
            code: form.code,
            addressNote: form.addressNote || null,
          }),
    onSuccess: () => {
      invalidate()
      closeForm()
    },
    onError: (error: unknown) => setFormError(message(error)),
  })

  const toggle = useMutation({
    mutationFn: (building: Building) =>
      api.updateBuilding(building.id, { isActive: !building.isActive }),
    onSuccess: invalidate,
  })

  function closeForm() {
    setCreating(false)
    setEditing(null)
    setForm(EMPTY_FORM)
    setFormError(null)
  }

  function openCreate() {
    setEditing(null)
    setForm(EMPTY_FORM)
    setFormError(null)
    setCreating(true)
  }

  function openEdit(building: Building) {
    setCreating(false)
    setEditing(building)
    setForm({
      name: building.name,
      code: building.code,
      addressNote: building.addressNote ?? '',
    })
    setFormError(null)
  }

  const buildings = buildingsQuery.data ?? []

  return (
    <div className="space-y-6">
      <PageHeader
        title="Buildings"
        description="Campus buildings available for reporting."
        actions={<Button onClick={openCreate}>New building</Button>}
      />

      {buildingsQuery.isPending ? (
        <div className={table.wrapper}>
          <table className={table.table}>
            <thead className={table.head}>
              <tr>
                <th scope="col" className={table.th}>Code</th>
                <th scope="col" className={table.th}>Name</th>
                <th scope="col" className={table.th}>Status</th>
                <th scope="col" className={table.th}>Actions</th>
              </tr>
            </thead>
            <tbody className={table.tbody}>
              <TableRowsSkeleton rows={5} columns={4} />
            </tbody>
          </table>
        </div>
      ) : null}

      {buildingsQuery.isError ? (
        <Card>
          <ErrorState
            title="Could not load buildings"
            message={buildingsQuery.error.message}
            onRetry={() => void buildingsQuery.refetch()}
          />
        </Card>
      ) : null}

      {buildingsQuery.isSuccess && buildings.length === 0 ? (
        <Card>
          <EmptyState
            title="No buildings yet"
            description="Add the first building to start organising rooms and QR labels."
            icon={<BuildingsIcon className="h-6 w-6" />}
          />
        </Card>
      ) : null}

      {buildingsQuery.isSuccess && buildings.length > 0 ? (
        <Card className="overflow-hidden">
          <CardHeader
            title="All buildings"
            description={`${buildings.length} ${buildings.length === 1 ? 'building' : 'buildings'} in this university.`}
          />
          <div className="scroll-slim overflow-x-auto">
            <table className={table.table}>
              <caption className="sr-only">Buildings in this university</caption>
              <thead className={table.head}>
                <tr>
                  <th scope="col" className={table.th}>Code</th>
                  <th scope="col" className={table.th}>Name</th>
                  <th scope="col" className={table.th}>Status</th>
                  <th scope="col" className={table.th}>Actions</th>
                </tr>
              </thead>
              <tbody className={table.tbody}>
                {buildings.map((building) => (
                  <tr key={building.id} className={table.tr}>
                    <td className={cn(table.td, 'font-mono text-xs whitespace-nowrap text-slate-600')}>
                      {building.code}
                    </td>
                    <td className={cn(table.td, 'font-medium whitespace-nowrap text-slate-900')}>
                      {building.name}
                      {building.addressNote ? (
                        <span className="block text-xs font-normal text-slate-500">
                          {building.addressNote}
                        </span>
                      ) : null}
                    </td>
                    <td className={table.td}>
                      <span
                        className={cn(
                          'inline-flex items-center gap-1.5 text-sm',
                          building.isActive ? 'text-slate-700' : 'text-slate-400',
                        )}
                      >
                        <span
                          className={cn(
                            'h-1.5 w-1.5 rounded-full',
                            building.isActive ? 'bg-green-500' : 'bg-slate-300',
                          )}
                          aria-hidden="true"
                        />
                        {building.isActive ? 'Active' : 'Inactive'}
                      </span>
                    </td>
                    <td className={table.td}>
                      <div className="flex gap-1">
                        <Button variant="ghost" size="sm" onClick={() => openEdit(building)}>
                          Edit
                        </Button>
                        <Button
                          variant="ghost"
                          size="sm"
                          loading={toggle.isPending}
                          onClick={() => toggle.mutate(building)}
                        >
                          {building.isActive ? 'Deactivate' : 'Activate'}
                        </Button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>
      ) : null}

      {toggle.isError ? (
        <p className="text-sm text-red-600">{message(toggle.error)}</p>
      ) : null}

      <Modal
        open={creating || editing !== null}
        onClose={closeForm}
        title={editing ? 'Edit building' : 'New building'}
        description="Codes are unique within your university."
        footer={
          <>
            <Button variant="secondary" onClick={closeForm}>Cancel</Button>
            <Button loading={save.isPending} onClick={() => save.mutate()}>
              {editing ? 'Save changes' : 'Create building'}
            </Button>
          </>
        }
      >
        <div className="space-y-4">
          <Field label="Name" htmlFor="building-name">
            <TextInput
              id="building-name"
              value={form.name}
              onChange={(event) => setForm({ ...form, name: event.target.value })}
              placeholder="Block B"
            />
          </Field>
          <Field label="Code" htmlFor="building-code" hint="Short uppercase code, e.g. B.">
            <TextInput
              id="building-code"
              value={form.code}
              onChange={(event) => setForm({ ...form, code: event.target.value.toUpperCase() })}
              placeholder="B"
            />
          </Field>
          <Field label="Address note (optional)" htmlFor="building-note">
            <TextInput
              id="building-note"
              value={form.addressNote}
              onChange={(event) => setForm({ ...form, addressNote: event.target.value })}
              placeholder="Near the main gate"
            />
          </Field>
          {formError ? <p className="text-sm text-red-600">{formError}</p> : null}
        </div>
      </Modal>
    </div>
  )
}

function message(error: unknown): string {
  if (isApiError(error)) return error.message
  return error instanceof Error ? error.message : 'Something went wrong.'
}
