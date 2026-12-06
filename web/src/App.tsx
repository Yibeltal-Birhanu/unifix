import { Navigate, Route, Routes } from 'react-router-dom'
import { AppShell } from '@/components/layout/AppShell'
import {
  ChangePasswordPage,
  ForgotPasswordPage,
  ResetPasswordPage,
} from '@/features/auth/PasswordRecoveryPage'
import { LoginPage } from '@/features/auth/LoginPage'
import { RequireAuth } from '@/features/auth/RequireAuth'
import { RequireRoles } from '@/features/auth/RequireRoles'
import { AnalyticsPage } from '@/features/analytics/AnalyticsPage'
import { BuildingsPage } from '@/features/buildings/BuildingsPage'
import { DashboardPage } from '@/features/dashboard/DashboardPage'
import { DepartmentsPage } from '@/features/departments/DepartmentsPage'
import { FacilityDetailPage } from '@/features/facilities/FacilityDetailPage'
import { FacilityLandingPage } from '@/features/facilities/FacilityLandingPage'
import { FacilitiesPage } from '@/features/facilities/FacilitiesPage'
import { NotFoundPage } from '@/features/placeholders/NotFoundPage'
import { ReportDetailPage } from '@/features/reports/ReportDetailPage'
import { ReportsPage } from '@/features/reports/ReportsPage'
import { SettingsPage } from '@/features/settings/SettingsPage'
import { UniversitiesPage } from '@/features/universities/UniversitiesPage'
import { UsersPage } from '@/features/users/UsersPage'
import { VerificationDetailPage } from '@/features/verification/VerificationDetailPage'
import { VerificationQueuePage } from '@/features/verification/VerificationQueuePage'
import { useAuth } from '@/lib/auth-context'

/** Already signed-in visitors skip the login form. */
function LoginRoute() {
  const { isAuthenticated } = useAuth()
  return isAuthenticated ? <Navigate to="/dashboard" replace /> : <LoginPage />
}

export default function App() {
  return (
    <Routes>
      <Route path="/login" element={<LoginRoute />} />
      <Route path="/forgot-password" element={<ForgotPasswordPage />} />
      <Route path="/reset-password" element={<ResetPasswordPage />} />
      <Route path="/f/:token" element={<FacilityLandingPage />} />

      <Route
        element={
          <RequireAuth>
            <AppShell />
          </RequireAuth>
        }
      >
        <Route index element={<Navigate to="/dashboard" replace />} />
        <Route path="/dashboard" element={<DashboardPage />} />
        <Route path="/reports" element={<ReportsPage />} />
        <Route path="/reports/:id" element={<ReportDetailPage />} />
        <Route
          path="/verification"
          element={
            <RequireRoles allowed={['Admin']}>
              <VerificationQueuePage />
            </RequireRoles>
          }
        />
        <Route
          path="/verification/:id"
          element={
            <RequireRoles allowed={['Admin']}>
              <VerificationDetailPage />
            </RequireRoles>
          }
        />
        <Route path="/facilities" element={<FacilitiesPage />} />
        <Route path="/facilities/:id" element={<FacilityDetailPage />} />
        <Route path="/buildings" element={<BuildingsPage />} />
        <Route
          path="/departments"
          element={
            <RequireRoles allowed={['Admin']}>
              <DepartmentsPage />
            </RequireRoles>
          }
        />
        <Route
          path="/analytics"
          element={
            <RequireRoles allowed={['Admin']}>
              <AnalyticsPage />
            </RequireRoles>
          }
        />
        <Route
          path="/users"
          element={
            <RequireRoles allowed={['Admin', 'SuperAdmin']}>
              <UsersPage />
            </RequireRoles>
          }
        />
        <Route
          path="/universities"
          element={
            <RequireRoles allowed={['SuperAdmin']}>
              <UniversitiesPage />
            </RequireRoles>
          }
        />
        <Route path="/change-password" element={<ChangePasswordPage />} />
        <Route path="/settings" element={<SettingsPage />} />
        <Route path="*" element={<NotFoundPage />} />
      </Route>
    </Routes>
  )
}
