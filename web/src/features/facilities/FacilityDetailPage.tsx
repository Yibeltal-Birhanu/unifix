import { useEffect, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import QRCode from 'qrcode'
import { Link, useParams } from 'react-router-dom'
import { Button } from '@/components/ui/Button'
import { Card, CardBody, CardHeader } from '@/components/ui/Card'
import { Field, TextInput } from '@/components/ui/Field'
import { Modal } from '@/components/ui/Modal'
import { PageHeader } from '@/components/ui/PageHeader'
import { ErrorState } from '@/components/ui/States'
import { api } from '@/lib/api'
import type { CreateQrResponse } from '@/lib/types'

type ConfirmAction = 'generate' | 'revoke' | null

export function FacilityDetailPage() {
  const { id = '' } = useParams()
  const queryClient = useQueryClient()
  const [confirmAction, setConfirmAction] = useState<ConfirmAction>(null)
  const [confirmCode, setConfirmCode] = useState('')
  const [issued, setIssued] = useState<CreateQrResponse | null>(null)
  const [qrPreview, setQrPreview] = useState<string>('')
  const [actionError, setActionError] = useState<string | null>(null)

  const locationQuery = useQuery({
    queryKey: ['location', id],
    queryFn: () => api.getLocation(id),
    enabled: id.length > 0,
  })

  const qrQuery = useQuery({
    queryKey: ['qr', id],
    queryFn: () => api.getQrMetadata(id),
    enabled: id.length > 0,
    retry: false,
  })

  const location = locationQuery.data

  useEffect(() => {
    if (!issued) return
    let active = true
    void QRCode.toDataURL(issued.qrUrl, {
      width: 260,
      margin: 1,
      color: { dark: '#0F766E', light: '#FFFFFF' },
    }).then((url) => {
      if (active) setQrPreview(url)
    })
    return () => {
      active = false
    }
  }, [issued])

  const refresh = () => {
    void queryClient.invalidateQueries({ queryKey: ['qr', id] })
    void queryClient.invalidateQueries({ queryKey: ['location', id] })
    void queryClient.invalidateQueries({ queryKey: ['locations'] })
  }

  const generate = useMutation({
    mutationFn: () => api.generateQr(id),
    onSuccess: (result) => {
      setActionError(null)
      setConfirmAction(null)
      setConfirmCode('')
      setQrPreview('')
      setIssued(result)
      refresh()
    },
    onError: (error: unknown) => setActionError(text(error)),
  })

  const revoke = useMutation({
    mutationFn: () => api.revokeQr(id, 'Revoked from facility page'),
    onSuccess: () => {
      setActionError(null)
      setConfirmAction(null)
      setConfirmCode('')
      refresh()
    },
    onError: (error: unknown) => setActionError(text(error)),
  })

  const activate = useMutation({
    mutationFn: () => api.updateLocation(id, { isActive: true }),
    onSuccess: refresh,
    onError: (error: unknown) => setActionError(text(error)),
  })

  const label = useMutation({
    mutationFn: () => api.downloadQrLabel(id),
    onError: (error: unknown) => setActionError(text(error)),
  })

  function openConfirm(action: Exclude<ConfirmAction, null>) {
    setActionError(null)
    setConfirmCode('')
    setConfirmAction(action)
  }

  const canConfirm = Boolean(location) && confirmCode.trim() === location?.code

  if (locationQuery.isPending) {
    return <p className="text-sm text-slate-500">Loading location…</p>
  }

  if (locationQuery.isError || !location) {
    return (
      <Card>
        <ErrorState
          title="Could not load location"
          message={locationQuery.isError ? locationQuery.error.message : 'Location not found.'}
          onRetry={() => void locationQuery.refetch()}
        />
      </Card>
    )
  }

  const hasQr = qrQuery.data !== undefined

  return (
    <div className="space-y-6">
      <PageHeader
        title={location.name}
        description={`${location.buildingName} · ${location.code} · ${location.type}`}
        actions={
          <Link to="/facilities" className="text-sm font-medium text-primary hover:underline">
            ← Back to facilities
          </Link>
        }
      />

      <Card>
        <CardHeader
          title="Location details"
          description={location.isActive ? 'This location is active.' : 'This location is inactive and cannot be used for reporting.'}
        />
        <CardBody>
          <dl className="grid gap-4 sm:grid-cols-3">
            <div>
              <dt className="text-xs text-slate-500">Code</dt>
              <dd className="font-mono text-sm text-slate-900">{location.code}</dd>
            </div>
            <div>
              <dt className="text-xs text-slate-500">Floor</dt>
              <dd className="text-sm text-slate-900">{location.floorLabel ?? '—'}</dd>
            </div>
            <div>
              <dt className="text-xs text-slate-500">QR status</dt>
              <dd className="text-sm text-slate-900">
                {location.hasActiveQr ? 'Active code' : 'No active code'}
              </dd>
            </div>
          </dl>
          {!location.isActive ? (
            <div className="mt-4">
              <Button
                variant="secondary"
                size="sm"
                loading={activate.isPending}
                onClick={() => activate.mutate()}
              >
                Reactivate location
              </Button>
            </div>
          ) : null}
        </CardBody>
      </Card>

      <Card>
        <CardHeader
          title="QR code"
          description={
            hasQr && qrQuery.data
              ? `Current code ends in ${qrQuery.data.tokenHint}. The full token is never shown again.`
              : 'No code has been issued for this location yet.'
          }
        />
        <CardBody className="space-y-4">
          <div className="flex flex-wrap gap-2">
            <Button
              disabled={!location.isActive}
              onClick={() => openConfirm('generate')}
            >
              {hasQr ? 'Rotate code' : 'Generate code'}
            </Button>
            <Button
              variant="secondary"
              disabled={!hasQr}
              onClick={() => openConfirm('revoke')}
            >
              Revoke code
            </Button>
            <Button
              variant="secondary"
              disabled={!hasQr}
              loading={label.isPending}
              onClick={() => label.mutate()}
            >
              Download A6 label
            </Button>
          </div>
          {actionError ? <p className="text-sm text-red-600">{actionError}</p> : null}
          <p className="text-xs text-slate-500">
            Rotating or revoking immediately invalidates any printed label for this room.
          </p>
        </CardBody>
      </Card>

      <Modal
        open={confirmAction !== null}
        onClose={() => setConfirmAction(null)}
        title={confirmAction === 'generate' ? 'Issue a new QR code' : 'Revoke this QR code'}
        description="This invalidates the label currently on the door."
        footer={
          <>
            <Button variant="secondary" onClick={() => setConfirmAction(null)}>Cancel</Button>
            <Button
              variant={confirmAction === 'revoke' ? 'danger' : 'primary'}
              disabled={!canConfirm}
              loading={generate.isPending || revoke.isPending}
              onClick={() => {
                if (confirmAction === 'generate') generate.mutate()
                else revoke.mutate()
              }}
            >
              {confirmAction === 'generate' ? 'Issue code' : 'Revoke code'}
            </Button>
          </>
        }
      >
        <div className="space-y-4">
          <p className="text-sm text-slate-600">
            Type <span className="font-mono font-semibold text-slate-900">{location.code}</span>{' '}
            to confirm.
          </p>
          <Field label="Room code" htmlFor="confirm-code">
            <TextInput
              id="confirm-code"
              value={confirmCode}
              onChange={(event) => setConfirmCode(event.target.value)}
              autoComplete="off"
            />
          </Field>
        </div>
      </Modal>

      <Modal
        open={issued !== null}
        onClose={() => setIssued(null)}
        title="QR code issued"
        description="Copy or print this label now — the full token is shown once."
        width="lg"
        footer={
          <>
            <Button variant="secondary" onClick={() => setIssued(null)}>Done</Button>
            <Button
              loading={label.isPending}
              onClick={() => label.mutate()}
            >
              Download label PDF
            </Button>
          </>
        }
      >
        {issued ? (
          <div className="space-y-4">
            <div className="flex flex-col items-center gap-3 rounded-lg border border-line bg-slate-50 p-4">
              {qrPreview ? (
                <img src={qrPreview} alt="QR code for this room" className="h-48 w-48" />
              ) : (
                <div className="h-48 w-48 animate-pulse rounded bg-slate-200" />
              )}
              <p className="font-mono text-sm font-semibold text-slate-900">{issued.token}</p>
              <p className="text-xs text-slate-500">Short code: {issued.token.slice(-5)}</p>
            </div>
            <p className="rounded-md bg-amber-50 px-3 py-2 text-xs text-amber-800">
              Anyone with this code can report a problem at {location.name}. Store it safely and
              print the label before closing this dialog.
            </p>
          </div>
        ) : null}
      </Modal>
    </div>
  )
}

function text(error: unknown): string {
  return error instanceof Error ? error.message : 'Something went wrong.'
}
