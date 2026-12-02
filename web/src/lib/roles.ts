import type { UserRole } from './types'

/** True when the user holds at least one of the required roles. */
export function hasAnyRole(
  roles: readonly string[] | undefined,
  allowed: readonly UserRole[],
): boolean {
  if (!roles) return false
  return allowed.some((role) => roles.includes(role))
}
