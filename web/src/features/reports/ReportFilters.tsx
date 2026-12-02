import { SearchIcon } from '@/components/icons'
import { Button } from '@/components/ui/Button'
import { Card, CardBody, CardHeader } from '@/components/ui/Card'
import { Field, Select, TextInput } from '@/components/ui/Field'
import { cn } from '@/lib/cn'
import { focusRing } from '@/lib/styles'
import { PRIORITY_META, STATUS_OPTIONS } from '@/lib/status'
import type { Building, Category, Priority } from '@/lib/types'
import type { FilterPatch, ReportFilterState } from './useReportFilters'

const PRIORITIES = Object.keys(PRIORITY_META) as Priority[]

function OverdueToggle({
  checked,
  onChange,
}: {
  checked: boolean
  onChange: (checked: boolean) => void
}) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={checked}
      onClick={() => onChange(!checked)}
      className={cn(
        'flex h-10 w-full items-center gap-2.5 rounded-lg border px-3 text-sm font-medium transition-colors',
        focusRing,
        checked
          ? 'border-primary/30 bg-primary-soft text-primary-strong'
          : 'border-line bg-white text-slate-600 hover:border-slate-300 hover:bg-slate-50',
      )}
    >
      <span
        className={cn(
          'relative h-5 w-9 shrink-0 rounded-full transition-colors',
          checked ? 'bg-primary' : 'bg-slate-300',
        )}
        aria-hidden="true"
      >
        <span
          className={cn(
            'absolute top-0.5 left-0.5 h-4 w-4 rounded-full bg-white shadow transition-transform',
            checked && 'translate-x-4',
          )}
        />
      </span>
      <span>Overdue only</span>
    </button>
  )
}

export function ReportFilters({
  filters,
  searchText,
  activeCount,
  buildings,
  buildingsLoading,
  categories,
  categoriesLoading,
  onSearchChange,
  onChange,
  onReset,
}: {
  filters: ReportFilterState
  searchText: string
  activeCount: number
  buildings: Building[]
  buildingsLoading: boolean
  categories: Category[]
  categoriesLoading: boolean
  onSearchChange: (value: string) => void
  onChange: (patch: FilterPatch) => void
  onReset: () => void
}) {
  return (
    <Card>
      <CardHeader
        title="Filters"
        description="Filters are stored in the URL, so this view can be bookmarked or shared."
        action={
          activeCount > 0 ? (
            <Button variant="ghost" size="sm" onClick={onReset}>
              Clear filters
              <span className="ml-1 rounded-full bg-slate-200 px-1.5 text-[11px] font-semibold text-slate-600">
                {activeCount}
              </span>
            </Button>
          ) : null
        }
      />
      <CardBody>
        <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-12">
          <Field
            label="Search"
            htmlFor="report-search"
            className="xl:col-span-3"
            hint="Matches reference, title and location."
          >
            <div className="relative">
              <SearchIcon className="pointer-events-none absolute top-1/2 left-3 h-4 w-4 -translate-y-1/2 text-slate-400" />
              <TextInput
                id="report-search"
                type="search"
                className="pl-9"
                placeholder="Reference, title or room"
                value={searchText}
                onChange={(event) => onSearchChange(event.target.value)}
                autoComplete="off"
              />
            </div>
          </Field>

          <Field label="Status" htmlFor="report-status" className="xl:col-span-2">
            <Select
              id="report-status"
              value={filters.status ?? ''}
              onChange={(event) => onChange({ status: event.target.value || null })}
            >
              <option value="">All statuses</option>
              {STATUS_OPTIONS.map((option) => (
                <option key={option.value} value={option.value}>
                  {option.label}
                </option>
              ))}
            </Select>
          </Field>

          <Field label="Building" htmlFor="report-building" className="xl:col-span-2">
            <Select
              id="report-building"
              value={filters.buildingId}
              disabled={buildingsLoading}
              onChange={(event) => onChange({ buildingId: event.target.value || null })}
            >
              <option value="">All buildings</option>
              {buildings.map((building) => (
                <option key={building.id} value={building.id}>
                  {building.name}
                  {building.code ? ` (${building.code})` : ''}
                </option>
              ))}
            </Select>
          </Field>

          <Field label="Category" htmlFor="report-category" className="xl:col-span-2">
            <Select
              id="report-category"
              value={filters.categoryId}
              disabled={categoriesLoading}
              onChange={(event) => onChange({ categoryId: event.target.value || null })}
            >
              <option value="">All categories</option>
              {categories.map((category) => (
                <option key={category.id} value={category.id}>
                  {category.name}
                </option>
              ))}
            </Select>
          </Field>

          <Field label="Priority" htmlFor="report-priority" className="xl:col-span-2">
            <Select
              id="report-priority"
              value={filters.priority ?? ''}
              onChange={(event) => onChange({ priority: event.target.value || null })}
            >
              <option value="">All priorities</option>
              {PRIORITIES.map((priority) => (
                <option key={priority} value={priority}>
                  {PRIORITY_META[priority].label}
                </option>
              ))}
            </Select>
          </Field>

          <div className="xl:col-span-1">
            <span className="mb-1.5 block text-sm font-medium text-slate-700">SLA</span>
            <OverdueToggle
              checked={filters.overdue}
              onChange={(checked) => onChange({ overdue: checked ? 'true' : null })}
            />
          </div>
        </div>
      </CardBody>
    </Card>
  )
}
