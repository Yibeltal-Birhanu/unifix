import { Link, useParams } from 'react-router-dom'
import { Card, CardBody } from '@/components/ui/Card'
import { useQuery } from '@tanstack/react-query'
import { api, isApiError } from '@/lib/api'

/**
 * Browser fallback for the QR URL. The app scans the same URL; a student who opens it
 * on a laptop still sees which room they are standing in and how to continue.
 */
export function FacilityLandingPage() {
  const { token = '' } = useParams()
  const query = useQuery({
    queryKey: ['facility', token],
    queryFn: () => api.getFacility(token),
    enabled: token.length > 0,
    retry: false,
  })

  let title = 'Checking this code…'
  let message = 'Hold on while we look up this QR code.'
  if (query.error) {
    const error = query.error
    if (isApiError(error) && error.code === 'qr_revoked') {
      title = 'This code has been replaced'
      message = 'Scan the new label on the door, or ask the admin office for help.'
    } else {
      title = 'Code not recognised'
      message = 'This QR code is not valid. You can still report a problem by choosing the room manually in the app.'
    }
  } else if (query.data) {
    title = query.data.name
    message = `${query.data.building.name} · ${query.data.university.name}`
  }

  return (
    <div className="flex min-h-screen items-center justify-center bg-slate-50 px-4">
      <Card className="w-full max-w-md text-center">
        <CardBody className="space-y-4 py-10">
          <div className="mx-auto grid h-12 w-12 place-items-center rounded-xl bg-primary text-lg font-semibold text-white">
            U
          </div>
          <h1 className="text-xl font-semibold text-slate-900">{title}</h1>
          <p className="text-sm text-slate-600">{message}</p>
          {query.data ? (
            <p className="font-mono text-xs text-slate-500">{query.data.code}</p>
          ) : null}
          <Link
            to="/login"
            className="inline-block text-sm font-medium text-primary hover:underline"
          >
            Open UniFix →
          </Link>
        </CardBody>
      </Card>
    </div>
  )
}
