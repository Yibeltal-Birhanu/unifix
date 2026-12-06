import { createContext, useContext } from 'react'
import type { StoredSession } from './session'
import type { UniversityRef } from './types'

export interface AuthContextValue {
  session: StoredSession | null
  isAuthenticated: boolean
  signIn: (email: string, password: string) => Promise<void>
  signOut: () => Promise<void>
  updateUniversity: (university: UniversityRef) => void
}

export const AuthContext = createContext<AuthContextValue | null>(null)

export function useAuth(): AuthContextValue {
  const context = useContext(AuthContext)
  if (!context) throw new Error('useAuth must be used inside <AuthProvider>')
  return context
}
