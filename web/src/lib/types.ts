/** Response shapes for the UniFix API (`/api/v1`). */

export type ReportStatus =
  | 'Submitted'
  | 'UnderReview'
  | 'Assigned'
  | 'InProgress'
  | 'OnHold'
  | 'PendingVerification'
  | 'Resolved'
  | 'Rejected'
  | 'Reopened'
  | 'Withdrawn'

export type Priority = 'Low' | 'Normal' | 'High' | 'Urgent'

export type UserRole =
  | 'Student'
  | 'Teacher'
  | 'CommunityWorker'
  | 'Technician'
  | 'Admin'
  | 'SuperAdmin'

export interface UniversityRef {
  id: string
  name: string
  code: string
}

export interface AuthUser {
  id: string
  fullName: string
  email: string
  roles: UserRole[] | string[]
  university: UniversityRef | null
}

export interface AuthResponse {
  accessToken: string
  expiresIn: number
  refreshToken?: string | null
  user: AuthUser
}

export interface ProblemDetails {
  type?: string
  title?: string
  status?: number
  code?: string
  detail?: string
  traceId?: string
  errors?: Record<string, string[]>
}

export interface Page<T> {
  items: T[]
  nextCursor: string | null
  total: number
}

export interface BuildingRef {
  id: string
  name: string
  code?: string
}

export interface CategoryRef {
  id: string
  name: string
  code?: string
  defaultPriority?: Priority
}

export interface UserRef {
  id: string
  fullName: string
}

export interface DepartmentRef {
  id: string
  name: string
}

/**
 * `building` is a plain label on list rows per the API examples, but the
 * detail contract shows an object. Accept both and normalise in the UI.
 */
export interface ReportLocationRef {
  id: string
  name: string
  code?: string
  building?: string | BuildingRef | null
}

export interface ReportSummary {
  id: string
  referenceNumber: string
  title: string
  status: ReportStatus
  priority: Priority
  rowVersion?: string
  submittedAt: string
  dueAt: string | null
  isOverdue: boolean
  location: ReportLocationRef | null
  category: CategoryRef | null
  assignee: UserRef | null
  department: DepartmentRef | null
  hasFeedback?: boolean
  feedbackRating?: number | null
}

export interface ReportMedia {
  id: string
  kind: 'Problem' | 'Completion' | string
  url: string
  contentType: string
  width?: number | null
  height?: number | null
}

export interface TimelineEntry {
  at: string
  oldStatus: ReportStatus | null
  newStatus: ReportStatus
  by: string | null
  note: string | null
}

/** Internal work notes and time logs exposed to admins during verification. */
export interface WorkUpdate {
  id: string
  type: string
  description: string
  statusFrom: ReportStatus | null
  statusTo: ReportStatus | null
  minutesSpent: number | null
  isInternal: boolean
  createdAt: string
  author: string | UserRef | null
}

export interface ReportFeedback {
  rating: number
  comment: string | null
  createdAt?: string | null
  submittedAt?: string | null
}

export interface ReportDuplicateLink {
  id: string
  referenceNumber: string
  status: ReportStatus
}

export interface ReportDetail {
  id: string
  referenceNumber: string
  title: string
  description: string
  status: ReportStatus
  priority: Priority
  rowVersion: string
  submittedAt: string
  firstResponseAt: string | null
  dueAt: string | null
  resolvedAt: string | null
  isOverdue: boolean
  location: ReportLocationRef | null
  category: CategoryRef | null
  reporter: UserRef | null
  department: DepartmentRef | null
  assignee: UserRef | null
  media: ReportMedia[]
  timeline: TimelineEntry[]
  feedback?: ReportFeedback | null
  duplicateOf?: ReportDuplicateLink | null
  duplicates?: ReportDuplicateLink[]
}

export interface Building {
  id: string
  name: string
  code: string
  addressNote?: string | null
  isActive: boolean
}

export interface FacilityLocation {
  id: string
  name: string
  code: string
  type: string
  buildingId: string
  buildingName: string
  parentLocationId?: string | null
  floorLabel?: string | null
  isActive: boolean
  hasActiveQr: boolean
}

export interface CreateBuildingPayload {
  name: string
  code: string
  addressNote?: string | null
}

export interface UpdateBuildingPayload {
  name?: string | null
  code?: string | null
  addressNote?: string | null
  isActive?: boolean | null
}

export interface CreateLocationPayload {
  buildingId: string
  parentLocationId?: string | null
  name: string
  code: string
  type: string
  floorLabel?: string | null
  description?: string | null
}

export interface UpdateLocationPayload {
  name?: string | null
  floorLabel?: string | null
  description?: string | null
  isActive?: boolean | null
}

export interface CreateQrResponse {
  token: string
  qrUrl: string
  qrCodeId: string
}

export interface QrSummary {
  qrCodeId: string
  tokenHint: string
  createdAt: string
  revokedAt: string | null
  revokeReason: string | null
}

export interface Facility {
  locationId: string
  name: string
  code: string
  type: string
  floor: string | null
  building: BuildingRef
  university: UniversityRef
  categories: CategoryRef[]
}

export interface Category {
  id: string
  name: string
  code: string
  defaultPriority: Priority
  slaHours: number
}

/** Identity administration (week 1). */

export interface UserDetail {
  id: string
  fullName: string
  email: string
  roles: UserRole[]
  isActive: boolean
  mustChangePassword: boolean
  failedLoginCount: number
  lockedUntil: string | null
  lastLoginAt: string | null
  university: UniversityRef | null
  departmentId: string | null
  /** University membership number (UGR-WSU-0001), when the account has one. */
  universityIdNumber: string | null
  /** Approved | Pending | Rejected. Only Approved accounts can sign in. */
  approvalStatus: string | null
  approvedAt: string | null
}

export interface University {
  id: string
  name: string
  code: string
  timezone: string
  isActive: boolean
  createdAt: string
}

export interface CreateUserPayload {
  fullName: string
  email: string
  password: string
  roles: UserRole[]
  universityIdNumber?: string | null
  phone?: string | null
  universityId?: string | null
  departmentId?: string | null
}

export interface UpdateUserPayload {
  fullName?: string | null
  phone?: string | null
  isActive?: boolean | null
  roles?: UserRole[] | null
  newPassword?: string | null
  departmentId?: string | null
}

export interface CreateUniversityPayload {
  name: string
  code: string
  timezone?: string | null
}

/** Week 4 administration. */

export interface Department {
  id: string
  name: string
  code: string
  email?: string | null
  isActive?: boolean
  technicianCount?: number
  openReportCount?: number
  defaultCategoryIds?: string[]
}

export interface CreateDepartmentPayload {
  name: string
  code: string
  email?: string | null
}

export interface UpdateDepartmentPayload {
  name?: string | null
  code?: string | null
  email?: string | null
  isActive?: boolean | null
}

export interface CategorySetting {
  id: string
  name: string
  code: string
  defaultPriority: Priority
  slaHours: number
  sortOrder: number
  isActive: boolean
  defaultDepartmentId: string | null
  defaultDepartmentName: string | null
}

export interface CreateCategoryPayload {
  name: string
  code: string
  defaultPriority: Priority
  slaHours: number
  sortOrder?: number
  defaultDepartmentId?: string | null
}

export interface UpdateCategoryPayload {
  name?: string | null
  code?: string | null
  defaultPriority?: Priority | null
  slaHours?: number | null
  sortOrder?: number | null
  isActive?: boolean | null
  defaultDepartmentId?: string | null
  clearDefaultDepartment?: boolean
}

export interface UniversitySettings {
  id: string
  name: string
  code: string
  timezone: string
  isActive: boolean
  createdAt: string
  updatedAt: string
  activeDepartmentsCount: number
  activeCategoriesCount: number
  activeBuildingsCount: number
  activeLocationsCount: number
  urgentSlaHours: number
  highSlaHours: number
  normalSlaHours: number
  lowSlaHours: number
  /** Community sign-up code; null means community sign-up is closed. */
  joinCode: string | null
}

export interface UpdateUniversitySettingsPayload {
  name?: string | null
  code?: string | null
  timezone?: string | null
  urgentSlaHours?: number | null
  highSlaHours?: number | null
  normalSlaHours?: number | null
  /** Null leaves the code unchanged; an empty string closes community sign-up. */
  joinCode?: string | null
  lowSlaHours?: number | null
}

export interface RatingBucket {
  rating: number
  count: number
}

export interface AnalyticsBreakdownRow {
  id: string | null
  name: string
  total: number
  open: number
  resolved: number
  overdue: number
  averageResolutionHours: number
  slaCompliancePercent: number
}

export interface DetailedAnalytics {
  days: number
  totalReports: number
  openReports: number
  resolvedReports: number
  overdueReports: number
  resolvedWithinSlaCount: number
  resolvedWithSlaCount: number
  slaCompliancePercent: number
  averageResolutionHours: number
  medianResolutionHours: number
  averageFirstResponseHours: number
  satisfaction: { average: number; count: number }
  ratingDistribution: RatingBucket[]
  byStatus: StatusCount[]
  trend: TrendPoint[]
  byCategory: AnalyticsBreakdownRow[]
  byBuilding: AnalyticsBreakdownRow[]
  byDepartment: AnalyticsBreakdownRow[]
}

export interface StatusCount {
  status: ReportStatus
  count: number
}

export interface TrendPoint {
  date: string
  submitted: number
  resolved: number
}

export interface Overview {
  submittedToday: number
  open: number
  overdue: number
  resolvedThisWeek: number
  averageResolutionHours: number
  byStatus: StatusCount[]
  last7Days: TrendPoint[]
  satisfaction: { average: number; count: number }
}

export interface AssignReportPayload {
  technicianId: string
  departmentId: string | null
  priority?: Priority | null
  note?: string | null
  rowVersion: string
}

export interface ChangeStatusPayload {
  to: ReportStatus
  note?: string | null
  rowVersion: string
  evidenceMediaIds?: string[]
}

/** Query accepted by the dedicated admin verification queue endpoint. */
export interface VerificationQueueQuery {
  limit?: number
  cursor?: string | null
  buildingId?: string | null
  categoryId?: string | null
  priority?: string | null
  q?: string | null
}

/** Shared by POST /reports/{id}/resolve and /return-to-work. */
export interface VerificationDecisionPayload {
  note?: string
  rowVersion: string
}

export interface SetPriorityPayload {
  priority: Priority
  reason: string
  rowVersion: string
}
