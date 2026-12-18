import { API_BASE_URL } from './config'
import {
  clearStoredSession,
  notifySessionExpired,
  readStoredSession,
  writeStoredSession,
} from './session'
import type {
  AssignReportPayload,
  AuthResponse,
  Building,
  Category,
  CategorySetting,
  ChangeStatusPayload,
  CreateBuildingPayload,
  CreateCategoryPayload,
  CreateDepartmentPayload,
  CreateLocationPayload,
  CreateQrResponse,
  CreateUniversityPayload,
  CreateUserPayload,
  Department,
  DetailedAnalytics,
  Facility,
  FacilityLocation,
  Overview,
  Page,
  ProblemDetails,
  QrSummary,
  ReportDetail,
  ReportStatus,
  ReportSummary,
  SetPriorityPayload,
  University,
  UniversitySettings,
  UpdateBuildingPayload,
  UpdateCategoryPayload,
  UpdateDepartmentPayload,
  UpdateLocationPayload,
  UpdateUniversitySettingsPayload,
  UpdateUserPayload,
  UserDetail,
  VerificationDecisionPayload,
  VerificationQueueQuery,
  WorkUpdate,
} from './types'

export class ApiError extends Error {
  readonly status: number
  readonly code: string
  readonly traceId?: string
  readonly fieldErrors?: Record<string, string[]>

  constructor(status: number, code: string, message: string, problem?: ProblemDetails) {
    super(message)
    this.name = 'ApiError'
    this.status = status
    this.code = code
    this.traceId = problem?.traceId
    this.fieldErrors = problem?.errors
  }
}

export function isApiError(error: unknown): error is ApiError {
  return error instanceof ApiError
}

interface RequestOptions extends Omit<RequestInit, 'body'> {
  body?: unknown
  auth?: boolean
  retryOnUnauthorized?: boolean
}

type QueryValue = string | number | boolean | null | undefined

function buildQuery(params: Record<string, QueryValue>): string {
  const search = new URLSearchParams()
  for (const [key, value] of Object.entries(params)) {
    if (value === null || value === undefined || value === '') continue
    search.set(key, String(value))
  }
  const query = search.toString()
  return query ? `?${query}` : ''
}

function isProblemDetails(value: unknown): value is ProblemDetails {
  return (
    typeof value === 'object' &&
    value !== null &&
    ('code' in value || 'detail' in value || 'title' in value)
  )
}

async function readBody(response: Response): Promise<unknown> {
  if (response.status === 204) return null
  const contentType = response.headers.get('content-type') ?? ''
  try {
    if (contentType.includes('json')) return (await response.json()) as unknown
    const text = await response.text()
    return text.length > 0 ? text : null
  } catch {
    return null
  }
}

let refreshInFlight: Promise<string | null> | null = null

function refreshAccessToken(): Promise<string | null> {
  if (!refreshInFlight) {
    refreshInFlight = performRefresh().finally(() => {
      refreshInFlight = null
    })
  }
  return refreshInFlight
}

async function performRefresh(): Promise<string | null> {
  const session = readStoredSession()
  if (!session?.refreshToken) return null

  try {
    const response = await fetch(`${API_BASE_URL}/auth/refresh`, {
      method: 'POST',
      headers: { Accept: 'application/json', 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken: session.refreshToken }),
    })
    if (!response.ok) return null

    const data = (await response.json()) as AuthResponse
    if (!data?.accessToken) return null

    writeStoredSession({
      accessToken: data.accessToken,
      refreshToken: data.refreshToken ?? session.refreshToken,
      user: data.user ?? session.user,
    })
    return data.accessToken
  } catch {
    return null
  }
}

async function request<T>(path: string, options: RequestOptions = {}): Promise<T> {
  const {
    body,
    auth = true,
    retryOnUnauthorized = true,
    headers: initialHeaders,
    ...init
  } = options

  const headers = new Headers(initialHeaders)
  headers.set('Accept', 'application/json')

  const session = readStoredSession()
  if (auth && session) headers.set('Authorization', `Bearer ${session.accessToken}`)

  let payload: BodyInit | undefined
  if (body instanceof FormData) {
    payload = body
  } else if (body !== undefined) {
    headers.set('Content-Type', 'application/json')
    payload = JSON.stringify(body)
  }

  let response: Response
  try {
    response = await fetch(`${API_BASE_URL}${path}`, {
      ...init,
      headers,
      body: payload,
    })
  } catch {
    throw new ApiError(
      0,
      'network_error',
      'Could not reach the UniFix API. Check your connection and try again.',
    )
  }

  if (response.status === 401 && auth) {
    if (retryOnUnauthorized) {
      const token = await refreshAccessToken()
      if (token) {
        return request<T>(path, { ...options, retryOnUnauthorized: false })
      }
    }
    clearStoredSession()
    notifySessionExpired()
    throw new ApiError(
      401,
      'unauthorized',
      'Your session has expired. Please sign in again.',
    )
  }

  const data = await readBody(response)

  if (!response.ok) {
    const problem = isProblemDetails(data) ? data : undefined
    const message =
      problem?.detail ??
      problem?.title ??
      (typeof data === 'string' && data.length > 0 ? data : `Request failed (${response.status}).`)
    throw new ApiError(
      response.status,
      problem?.code ?? 'request_failed',
      message,
      problem,
    )
  }

  return data as T
}

/** Downloads a binary response (currently the A6 QR label PDF) without leaving the SPA. */
async function downloadFile(path: string, fallbackName: string): Promise<void> {
  const fetchWithAuth = async (retry: boolean): Promise<Response> => {
    const session = readStoredSession()
    const headers = new Headers()
    if (session) headers.set('Authorization', `Bearer ${session.accessToken}`)
    const response = await fetch(`${API_BASE_URL}${path}`, { headers })
    if (response.status === 401 && retry) {
      const token = await refreshAccessToken()
      if (token) return fetchWithAuth(false)
      clearStoredSession()
      notifySessionExpired()
    }
    return response
  }

  let response: Response
  try {
    response = await fetchWithAuth(true)
  } catch {
    throw new ApiError(
      0,
      'network_error',
      'Could not reach the UniFix API. Check your connection and try again.',
    )
  }

  if (!response.ok) {
    const data = await readBody(response)
    const problem = isProblemDetails(data) ? data : undefined
    throw new ApiError(
      response.status,
      problem?.code ?? 'request_failed',
      problem?.title ?? `Download failed (${response.status}).`,
      problem,
    )
  }

  const disposition = response.headers.get('content-disposition') ?? ''
  const named = disposition.match(/filename="?([^";]+)"?/i)?.[1]
  const blob = await response.blob()
  const url = URL.createObjectURL(blob)
  const anchor = document.createElement('a')
  anchor.href = url
  anchor.download = named ?? fallbackName
  document.body.appendChild(anchor)
  anchor.click()
  anchor.remove()
  URL.revokeObjectURL(url)
}

export interface AnalyticsQuery {
  days?: number
  buildingId?: string | null
  categoryId?: string | null
  departmentId?: string | null
}

export interface ReportQuery {
  limit?: number
  cursor?: string | null
  status?: ReportStatus | null
  buildingId?: string | null
  categoryId?: string | null
  locationId?: string | null
  priority?: string | null
  assigneeId?: string | null
  from?: string | null
  to?: string | null
  q?: string | null
  overdue?: boolean
}

export const api = {
  login(email: string, password: string): Promise<AuthResponse> {
    return request<AuthResponse>('/auth/login', {
      method: 'POST',
      body: { email, password },
      auth: false,
      retryOnUnauthorized: false,
    })
  },

  logout(refreshToken: string | null): Promise<void> {
    return request<void>('/auth/logout', {
      method: 'POST',
      body: { refreshToken },
      retryOnUnauthorized: false,
    })
  },

  me(): Promise<AuthResponse['user']> {
    return request<AuthResponse['user']>('/me')
  },

  listReports(query: ReportQuery = {}): Promise<Page<ReportSummary>> {
    return request<Page<ReportSummary>>(
      `/reports${buildQuery({
        limit: query.limit,
        cursor: query.cursor,
        status: query.status,
        buildingId: query.buildingId,
        categoryId: query.categoryId,
        locationId: query.locationId,
        priority: query.priority,
        assigneeId: query.assigneeId,
        from: query.from,
        to: query.to,
        q: query.q,
        overdueOnly: query.overdue ? 'true' : undefined,
      })}`,
    )
  },

  listVerificationQueue(query: VerificationQueueQuery = {}): Promise<Page<ReportSummary>> {
    return request<Page<ReportSummary>>(
      `/reports/verification${buildQuery({
        buildingId: query.buildingId,
        categoryId: query.categoryId,
        priority: query.priority,
        q: query.q,
        cursor: query.cursor,
        limit: query.limit,
      })}`,
    )
  },

  getReport(id: string): Promise<ReportDetail> {
    return request<ReportDetail>(`/reports/${encodeURIComponent(id)}`)
  },

  duplicateHint(locationId: string, categoryId: string): Promise<{ hasOpenReport: boolean; openCount: number; latestReferenceNumber: string | null; latestSubmittedAt: string | null }> {
    return request(`/reports/duplicate-hint${buildQuery({ locationId, categoryId })}`)
  },

  getWorkUpdates(id: string): Promise<WorkUpdate[]> {
    return request<WorkUpdate[]>(`/reports/${encodeURIComponent(id)}/work-updates`)
  },

  resolveReport(id: string, payload: VerificationDecisionPayload): Promise<ReportDetail> {
    return request<ReportDetail>(`/reports/${encodeURIComponent(id)}/resolve`, {
      method: 'POST',
      body: payload,
    })
  },

  returnReportToWork(id: string, payload: VerificationDecisionPayload): Promise<ReportDetail> {
    return request<ReportDetail>(`/reports/${encodeURIComponent(id)}/return-to-work`, {
      method: 'POST',
      body: payload,
    })
  },

  markDuplicate(id: string, payload: { masterReportId: string; note?: string | null; rowVersion: string }): Promise<ReportDetail> {
    return request<ReportDetail>(`/reports/${encodeURIComponent(id)}/mark-duplicate`, {
      method: 'POST',
      body: payload,
    })
  },

  assignReport(id: string, payload: AssignReportPayload): Promise<ReportDetail> {
    return request<ReportDetail>(`/reports/${encodeURIComponent(id)}/assign`, {
      method: 'POST',
      body: payload,
    })
  },

  changeReportStatus(id: string, payload: ChangeStatusPayload): Promise<ReportDetail> {
    return request<ReportDetail>(`/reports/${encodeURIComponent(id)}/status`, {
      method: 'PATCH',
      body: payload,
    })
  },

  setReportPriority(id: string, payload: SetPriorityPayload): Promise<ReportDetail> {
    return request<ReportDetail>(`/reports/${encodeURIComponent(id)}/priority`, {
      method: 'PATCH',
      body: payload,
    })
  },

  withdrawReport(id: string, rowVersion: string): Promise<ReportDetail> {
    return request<ReportDetail>(`/reports/${encodeURIComponent(id)}/withdraw`, {
      method: 'POST',
      body: { rowVersion },
    })
  },

  overview(): Promise<Overview> {
    return request<Overview>('/analytics/overview')
  },

  detailedAnalytics(query: AnalyticsQuery = {}): Promise<DetailedAnalytics> {
    return request<DetailedAnalytics>(
      `/analytics/detailed${buildQuery({
        days: query.days,
        buildingId: query.buildingId,
        categoryId: query.categoryId,
        departmentId: query.departmentId,
      })}`,
    )
  },

  exportAnalyticsCsv(query: AnalyticsQuery = {}): Promise<void> {
    return downloadFile(
      `/analytics/export${buildQuery({
        days: query.days,
        buildingId: query.buildingId,
        categoryId: query.categoryId,
        departmentId: query.departmentId,
      })}`,
      'unifix-analytics.csv',
    )
  },

  listBuildings(includeInactive = false): Promise<Building[]> {
    return request<Building[]>(`/buildings${buildQuery({ includeInactive })}`)
  },

  createBuilding(payload: CreateBuildingPayload): Promise<Building> {
    return request<Building>('/buildings', { method: 'POST', body: payload })
  },

  updateBuilding(id: string, payload: UpdateBuildingPayload): Promise<Building> {
    return request<Building>(`/buildings/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: payload,
    })
  },

  listLocations(
    buildingId?: string | null,
    includeInactive = false,
    q?: string | null,
  ): Promise<FacilityLocation[]> {
    return request<FacilityLocation[]>(
      `/locations${buildQuery({ buildingId, includeInactive, q })}`,
    )
  },

  getLocation(id: string): Promise<FacilityLocation | null> {
    return request<FacilityLocation | null>(`/locations/${encodeURIComponent(id)}`)
  },

  createLocation(payload: CreateLocationPayload): Promise<FacilityLocation> {
    return request<FacilityLocation>('/locations', { method: 'POST', body: payload })
  },

  updateLocation(id: string, payload: UpdateLocationPayload): Promise<FacilityLocation> {
    return request<FacilityLocation>(`/locations/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: payload,
    })
  },

  getFacility(token: string): Promise<Facility> {
    return request<Facility>(`/facilities/${encodeURIComponent(token)}`, { auth: false })
  },

  generateQr(locationId: string): Promise<CreateQrResponse> {
    return request<CreateQrResponse>(`/locations/${encodeURIComponent(locationId)}/qr`, {
      method: 'POST',
    })
  },

  revokeQr(locationId: string, reason?: string): Promise<void> {
    return request<void>(`/locations/${encodeURIComponent(locationId)}/qr/revoke`, {
      method: 'POST',
      body: { reason: reason ?? null },
    })
  },

  getQrMetadata(locationId: string): Promise<QrSummary> {
    return request<QrSummary>(`/locations/${encodeURIComponent(locationId)}/qr`)
  },

  downloadQrLabel(locationId: string): Promise<void> {
    return downloadFile(
      `/locations/${encodeURIComponent(locationId)}/qr/label.pdf`,
      `unifix-label-${locationId}.pdf`,
    )
  },

  listCategories(): Promise<Category[]> {
    return request<Category[]>('/categories')
  },

  manageCategories(includeInactive = false): Promise<CategorySetting[]> {
    return request<CategorySetting[]>(
      `/categories/manage${buildQuery({ includeInactive: includeInactive ? 'true' : undefined })}`,
    )
  },

  createCategory(payload: CreateCategoryPayload): Promise<CategorySetting> {
    return request<CategorySetting>('/categories', { method: 'POST', body: payload })
  },

  updateCategory(id: string, payload: UpdateCategoryPayload): Promise<CategorySetting> {
    return request<CategorySetting>(`/categories/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: payload,
    })
  },

  setCategoryDefaultDepartment(
    categoryId: string,
    departmentId: string | null,
  ): Promise<CategorySetting> {
    return request<CategorySetting>(
      `/categories/${encodeURIComponent(categoryId)}/default-department`,
      {
        method: 'PUT',
        body: { departmentId },
      },
    )
  },

  listDepartments(includeInactive = false): Promise<Department[]> {
    return request<Department[]>(
      `/departments${buildQuery({ includeInactive: includeInactive ? 'true' : undefined })}`,
    )
  },

  createDepartment(payload: CreateDepartmentPayload): Promise<Department> {
    return request<Department>('/departments', { method: 'POST', body: payload })
  },

  updateDepartment(id: string, payload: UpdateDepartmentPayload): Promise<Department> {
    return request<Department>(`/departments/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: payload,
    })
  },

  getUniversitySettings(): Promise<UniversitySettings> {
    return request<UniversitySettings>('/settings/university')
  },

  updateUniversitySettings(
    payload: UpdateUniversitySettingsPayload,
  ): Promise<UniversitySettings> {
    return request<UniversitySettings>('/settings/university', {
      method: 'PATCH',
      body: payload,
    })
  },

  listUsers(approvalStatus?: string): Promise<UserDetail[]> {
    const suffix = approvalStatus
      ? `?approvalStatus=${encodeURIComponent(approvalStatus)}`
      : ''
    return request<UserDetail[]>(`/users${suffix}`)
  },

  createUser(payload: CreateUserPayload): Promise<UserDetail> {
    return request<UserDetail>('/users', { method: 'POST', body: payload })
  },

  /** Lets a self-registered account sign in. */
  approveUser(id: string): Promise<UserDetail> {
    return request<UserDetail>(`/users/${encodeURIComponent(id)}/approve`, {
      method: 'POST',
    })
  },

  /** Declines a self-registered account; it can never sign in. */
  rejectUser(id: string): Promise<UserDetail> {
    return request<UserDetail>(`/users/${encodeURIComponent(id)}/reject`, {
      method: 'POST',
    })
  },

  updateUser(id: string, payload: UpdateUserPayload): Promise<UserDetail> {
    return request<UserDetail>(`/users/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: payload,
    })
  },

  deleteUser(id: string): Promise<UserDetail> {
    return request<UserDetail>(`/users/${encodeURIComponent(id)}`, {
      method: 'DELETE',
    })
  },

  listUniversities(): Promise<University[]> {
    return request<University[]>('/universities')
  },

  createUniversity(payload: CreateUniversityPayload): Promise<University> {
    return request<University>('/universities', { method: 'POST', body: payload })
  },

  forgotPassword(email: string, universityCode?: string): Promise<{ token: string | null }> {
    return request<{ token: string | null }>('/auth/forgot-password', {
      method: 'POST',
      body: { email, universityCode: universityCode || null },
      auth: false,
      retryOnUnauthorized: false,
    })
  },

  resetPassword(token: string, newPassword: string): Promise<void> {
    return request<void>('/auth/reset-password', {
      method: 'POST',
      body: { token, newPassword },
      auth: false,
      retryOnUnauthorized: false,
    })
  },

  changePassword(currentPassword: string, newPassword: string): Promise<void> {
    return request<void>('/me/password', {
      method: 'POST',
      body: { currentPassword, newPassword },
    })
  },
}
