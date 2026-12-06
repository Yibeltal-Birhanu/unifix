import { useCallback, useEffect, useMemo, useState, type ReactNode } from 'react'
import { api } from './api'
import { AuthContext, type AuthContextValue } from './auth-context'
import { queryClient } from './queryClient'
import {
  clearStoredSession,
  readStoredSession,
  setSessionExpiredHandler,
  writeStoredSession,
  type StoredSession,
} from './session'
import type { UniversityRef } from './types'

export function AuthProvider({ children }: { children: ReactNode }) {
  const [session, setSession] = useState<StoredSession | null>(() => readStoredSession())

  useEffect(() => {
    setSessionExpiredHandler(() => {
      queryClient.clear()
      setSession(null)
    })
    return () => setSessionExpiredHandler(null)
  }, [])

  const userId = session?.user.id

  useEffect(() => {
    if (!userId) return
    let active = true
    void api
      .me()
      .then((user) => {
        if (!active) return
        setSession((current) => {
          if (!current) return null
          const next: StoredSession = { ...current, user }
          writeStoredSession(next)
          return next
        })
      })
      .catch(() => {
        // Keep stored session when offline or on transient errors; 401 is handled by api.ts.
      })
    return () => {
      active = false
    }
  }, [userId])

  const signIn = useCallback(async (email: string, password: string) => {
    const response = await api.login(email, password)
    const next: StoredSession = {
      accessToken: response.accessToken,
      refreshToken: response.refreshToken ?? null,
      user: response.user,
    }
    queryClient.clear()
    writeStoredSession(next)
    setSession(next)
  }, [])

  const signOut = useCallback(async () => {
    const current = readStoredSession()
    try {
      await api.logout(current?.refreshToken ?? null)
    } catch {
      // Logging out locally is what matters; the server call is best effort.
    }
    clearStoredSession()
    queryClient.clear()
    setSession(null)
  }, [])

  const updateUniversity = useCallback((university: UniversityRef) => {
    setSession((current) => {
      if (!current) return null
      const next: StoredSession = {
        ...current,
        user: {
          ...current.user,
          university,
        },
      }
      writeStoredSession(next)
      return next
    })
  }, [])

  const value = useMemo<AuthContextValue>(
    () => ({
      session,
      isAuthenticated: session !== null,
      signIn,
      signOut,
      updateUniversity,
    }),
    [session, signIn, signOut, updateUniversity],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}
