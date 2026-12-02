import { useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useNavigate } from 'react-router-dom'
import { FacilitiesIcon } from '@/components/icons'
import { Button } from '@/components/ui/Button'
import { Card, CardBody, CardHeader } from '@/components/ui/Card'
import { Field, Select, TextInput } from '@/components/ui/Field'
import { Modal } from '@/components/ui/Modal'
import { PageHeader } from '@/components/ui/PageHeader'
import { TableRowsSkeleton } from '@/components/ui/Skeleton'
import { EmptyState, ErrorState } from '@/components/ui/States'
import { api, isApiError } from '@/lib/api'
import { cn } from '@/lib/cn'
import { formatNumber } from '@/lib/format'
import { table } from '@/lib/styles'
import type { FacilityLocation } from '@/lib/types'

interface FormState {
  parentLocationId: string
  name: string
  code: string
  type: string
  floorLabel: string
}

const EMPTY_FORM: FormState = {
  parentLocationId: '',
  name: '',
  code: '',
  type: 'Room',
  floorLabel: '',
}

const LOCATION_TYPES = ['Building', 'Floor', 'Room', 'Facility']

function orderedTree(locations: FacilityLocation[]): Array<{ location: FacilityLocation; depth: number }> {
  const byParent = new Map<string | null, FacilityLocation[]>()
  const ids = new Set(locations.map((location) => location.id))

  for (const location of [...locations].sort((a, b) => a.code.localeCompare(b.code))) {
    const parent = location.parentLocationId && ids.has(location.parentLocationId)
      ? location.parentLocationId
      : null
    const siblings = byParent.get(parent) ?? []
    siblings.push(location)
    byParent.set(parent, siblings)
  }

  const rows: Array<{ location: FacilityLocation; depth: number }> = []
  const visited = new Set<string>()
  const walk = (parent: string | null, depth: number) => {
    for (const location of byParent.get(parent) ?? []) {
      if (visited.has(location.id)) continue
      visited.add(location.id)
      rows.push({ location, depth })
      walk(location.id, depth + 1)
    }
  }
  walk(null, 0)
  // Defensive: a cycle in bad seed data should not hide a location entirely.
  for (const location of locations) {
    if (!visited.has(location.id)) rows.push({ location, depth: 0 })
  }
  return rows
}

export function FacilitiesPage() {
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const [buildingId, setBuildingId] = useState('')
  const [creating, setCreating] = useState(false)
  const [form, setForm] = useState<FormState>(EMPTY_FORM)
  const [formError, setFormError] = useState<string | null>(null)

  const buildingsQuery = useQuery({
    queryKey: ['buildings'],
    queryFn: () => api.listBuildings(),
    staleTime: 5 * 60_000,
  })

  const buildings = buildingsQuery.data ?? []
  const selectedBuildingId =
    buildingId || buildings.find((building) => building.isActive)?.id || buildings[0]?.id || ''
  const selectedBuilding = buildings.find((building) => building.id === selectedBuildingId)

  const locationsQuery = useQuery({
    queryKey: ['locations', selectedBuildingId],
    queryFn: () => api.listLocations(selectedBuildingId),
    enabled: selectedBuildingId.length > 0,
  })

  const save = useMutation({
    mutationFn: () =>
      api.createLocation({
        buildingId: selectedBuildingId,
        parentLocationId: form.parentLocationId || null,
        name: form.name,
        code: form.code,
        type: form.type,
        floorLabel: form.floorLabel || null,
      }),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ['locations'] })
      closeForm()
    },
    onError: (error: unknown) => setFormError(message(error)),
  })

  function closeForm() {
    setCreating(false)
    setForm(EMPTY_FORM)
    setFormError(null)
  }

  const locations = locationsQuery.data ?? []
  const rows = orderedTree(locations)

  return (
    <div className="space-y-6">
      <PageHeader
        title="Facilities"
        description="Rooms and facilities by building, with QR label status."
        actions={
          <Button disabled={!selectedBuildingId} onClick={() => setCreating(true)}>
            New location
          </Button>
        }
      />

      <Card>
        <CardBody className="flex flex-wrap items-end gap-4 py-4">
          <Field
            label="Building"
            htmlFor="facilities-building"
            className="w-full max-w-sm"
            hint={
              selectedBuilding && locationsQuery.isSuccess
                ? `${formatNumber(locations.length)} locations in ${selectedBuilding.name}.`
                : undefined
            }
          >
            <Select
              id="facilities-building"
              value={selectedBuildingId}
              disabled={buildingsQuery.isPending || buildings.length === 0}
              onChange={(event) => {
                setBuildingId(event.target.value)
                closeForm()
              }}
            >
              {buildings.length === 0 ? <option value="">No buildings</option> : null}
              {buildings.map((building) => (
                <option key={building.id} value={building.id}>
                  {building.name}
                  {building.code ? ` (${building.code})` : ''}
                </option>
              ))}
            </Select>
          </Field>
        </CardBody>
      </Card>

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
            description="Add a building before organising rooms and QR labels."
            icon={<FacilitiesIcon className="h-6 w-6" />}
          />
        </Card>
      ) : null}

      {buildings.length > 0 && locationsQuery.isPending ? (
        <div className={table.wrapper}>
          <table className={table.table}>
            <thead className={table.head}>
              <tr>
                <th scope="col" className={table.th}>Code</th>
                <th scope="col" className={table.th}>Name</th>
                <th scope="col" className={table.th}>Type</th>
                <th scope="col" className={table.th}>Active</th>
                <th scope="col" className={table.th}>QR</th>
                <th scope="col" className={table.th}>Actions</th>
              </tr>
            </thead>
            <tbody className={table.tbody}>
              <TableRowsSkeleton rows={8} columns={6} />
            </tbody>
          </table>
        </div>
      ) : null}

      {locationsQuery.isError ? (
        <Card>
          <ErrorState
            title="Could not load locations"
            message={locationsQuery.error.message}
            onRetry={() => void locationsQuery.refetch()}
          />
        </Card>
      ) : null}

      {locationsQuery.isSuccess && locations.length === 0 ? (
        <Card>
          <EmptyState
            title="No locations in this building"
            description="Add floors, rooms and facilities to this building to get started."
            icon={<FacilitiesIcon className="h-6 w-6" />}
          />
        </Card>
      ) : null}

      {locationsQuery.isSuccess && rows.length > 0 ? (
        <Card className="overflow-hidden">
          <CardHeader
            title={selectedBuilding?.name ?? 'Locations'}
            description="Select a location to manage its QR label."
          />
          <div className="scroll-slim overflow-x-auto">
            <table className={table.table}>
              <caption className="sr-only">Locations in the selected building</caption>
              <thead className={table.head}>
                <tr>
                  <th scope="col" className={table.th}>Code</th>
                  <th scope="col" className={table.th}>Name</th>
                  <th scope="col" className={table.th}>Type</th>
                  <th scope="col" className={table.th}>Active</th>
                  <th scope="col" className={table.th}>QR</th>
                  <th scope="col" className={table.th}>Actions</th>
                </tr>
              </thead>
              <tbody className={table.tbody}>
                {rows.map(({ location, depth }) => (
                  <tr key={location.id} className={table.tr}>
                    <td className={cn(table.td, 'font-mono text-xs whitespace-nowrap text-slate-600')}>
                      {location.code}
                    </td>
                    <td className={cn(table.td, 'font-medium whitespace-nowrap text-slate-900')}>
                      <span style={{ paddingLeft: depth * 18 }}>
                        {depth > 0 ? <span className="mr-1.5 text-slate-300">└</span> : null}
                        {location.name}
                      </span>
                      {location.floorLabel ? (
                        <span className="block text-xs font-normal text-slate-500">
                          Floor {location.floorLabel}
                        </span>
                      ) : null}
                    </td>
                    <td className={cn(table.td, 'whitespace-nowrap')}>{location.type}</td>
                    <td className={table.td}>
                      <span
                        className={cn(
                          'inline-flex items-center gap-1.5 text-sm',
                          location.isActive ? 'text-slate-700' : 'text-slate-400',
                        )}
                      >
                        <span
                          className={cn(
                            'h-1.5 w-1.5 rounded-full',
                            location.isActive ? 'bg-green-500' : 'bg-slate-300',
                          )}
                          aria-hidden="true"
                        />
                        {location.isActive ? 'Active' : 'Inactive'}
                      </span>
                    </td>
                    <td className={table.td}>
                      <span
                        className={cn(
                          'inline-flex items-center gap-1.5 text-sm',
                          location.hasActiveQr ? 'font-medium text-green-700' : 'text-slate-500',
                        )}
                      >
                        <span
                          className={cn(
                            'h-1.5 w-1.5 rounded-full',
                            location.hasActiveQr ? 'bg-green-500' : 'bg-slate-300',
                          )}
                          aria-hidden="true"
                        />
                        {location.hasActiveQr ? 'Active' : 'None'}
                      </span>
                    </td>
                    <td className={table.td}>
                      <Button
                        variant="ghost"
                        size="sm"
                        onClick={() => navigate(`/facilities/${location.id}`)}
                      >
                        Manage
                      </Button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>
      ) : null}

      <Modal
        open={creating}
        onClose={closeForm}
        title="New location"
        description="Rooms can be nested under a floor or another location."
        footer={
          <>
            <Button variant="secondary" onClick={closeForm}>Cancel</Button>
            <Button loading={save.isPending} onClick={() => save.mutate()}>Create location</Button>
          </>
        }
      >
        <div className="space-y-4">
          <Field label="Parent location (optional)" htmlFor="location-parent">
            <Select
              id="location-parent"
              value={form.parentLocationId}
              onChange={(event) => setForm({ ...form, parentLocationId: event.target.value })}
            >
              <option value="">— Top level —</option>
              {locations.map((location) => (
                <option key={location.id} value={location.id}>
                  {location.code} — {location.name}
                </option>
              ))}
            </Select>
          </Field>
          <Field label="Name" htmlFor="location-name">
            <TextInput
              id="location-name"
              value={form.name}
              onChange={(event) => setForm({ ...form, name: event.target.value })}
              placeholder="Room 204"
            />
          </Field>
          <Field label="Code" htmlFor="location-code" hint="Unique within this building.">
            <TextInput
              id="location-code"
              value={form.code}
              onChange={(event) => setForm({ ...form, code: event.target.value.toUpperCase() })}
              placeholder="B-204"
            />
          </Field>
          <div className="grid grid-cols-2 gap-4">
            <Field label="Type" htmlFor="location-type">
              <Select
                id="location-type"
                value={form.type}
                onChange={(event) => setForm({ ...form, type: event.target.value })}
              >
                {LOCATION_TYPES.map((type) => (
                  <option key={type} value={type}>{type}</option>
                ))}
              </Select>
            </Field>
            <Field label="Floor label (optional)" htmlFor="location-floor">
              <TextInput
                id="location-floor"
                value={form.floorLabel}
                onChange={(event) => setForm({ ...form, floorLabel: event.target.value })}
                placeholder="2"
              />
            </Field>
          </div>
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
