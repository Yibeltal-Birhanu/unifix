import type { AuthUser } from './types'

const STORAGE_KEY = 'unifix.session'

export interface StoredSession {
  accessToken: string
  refreshToken: string | null
  user: AuthUser
}

type ExpiredHandler = () => void

let expiredHandler: ExpiredHandler | null = null

/** Registered once by the auth provider so a failed refresh can clear the UI. */
export function setSessionExpiredHandler(handler: ExpiredHandler | null): void {
  expiredHandler = handler
}

export function notifySessionExpired(): void {
  expiredHandler?.()
}

export function readStoredSession(): StoredSession | null {
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY)
    if (!raw) return null
    const parsed = JSON.parse(raw) as Partial<StoredSession> | null
    if (!parsed || typeof parsed.accessToken !== 'string' || !parsed.accessToken) {
      return null
    }
    if (!parsed.user || typeof parsed.user !== 'object') return null
    return {
      accessToken: parsed.accessToken,
      refreshToken:
        typeof parsed.refreshToken === 'string' && parsed.refreshToken.length > 0
          ? parsed.refreshToken
          : null,
      user: parsed.user,
    }
  } catch {
    return null
  }
}

export function writeStoredSession(session: StoredSession): void {
  try {
    window.localStorage.setItem(STORAGE_KEY, JSON.stringify(session))
  } catch {
    return
  }
}

export function clearStoredSession(): void {
  try {
    window.localStorage.removeItem(STORAGE_KEY)
  } catch {
    return
  }
}
