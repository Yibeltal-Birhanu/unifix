import { PlaceholderPage } from './PlaceholderPage'

export function DepartmentsPage() {
  return (
    <PlaceholderPage
      title="Departments"
      description="Departments route reports to the right maintenance team."
      week={4}
      summary="The report detail already shows the assigned department. Managing the department list arrives with the assignment workflow, so routing can be configured before technicians are assigned."
      bullets={[
        'Department list with category routing',
        'Create and rename departments',
        'Set the default team for each category',
        'Retire a department without losing history',
      ]}
    />
  )
}

export function AnalyticsPage() {
  return (
    <PlaceholderPage
      title="Analytics"
      description="SLA compliance, resolution times and campus trends."
      week={7}
      summary="Analytics is deliberately last: the numbers only become meaningful once the full workflow is running end to end. The definitions are already fixed in the API contract."
      bullets={[
        'Overview KPIs and SLA compliance',
        'Breakdown by category, building and department',
        '30-day trend and median resolution time',
        'CSV export of the filtered queue',
      ]}
    />
  )
}

export function SettingsPage() {
  return (
    <PlaceholderPage
      title="Settings"
      description="University profile, categories and notification defaults."
      week={4}
      summary="Category SLA hours drive the due dates you see on every report. Editing them arrives with the administration workflow so the queue and the configuration ship together."
      bullets={[
        'University profile and contact details',
        'Categories with default priority and SLA hours',
        'Notification defaults for the maintenance office',
        'Audit-friendly change history',
      ]}
    />
  )
}
