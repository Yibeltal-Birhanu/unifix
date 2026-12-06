import { useQuery } from '@tanstack/react-query'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth-context'
import { hasAnyRole } from '@/lib/roles'

/** Polls the admin verification queue total so topbar and sidebar badges stay current. */
export function usePendingVerificationCount(): number {
  const { session } = useAuth()
  const isAdmin = hasAnyRole(session?.user.roles, ['Admin'])

  const query = useQuery({
    queryKey: ['verification', 'count'],
    queryFn: async () => {
      const page = await api.listVerificationQueue({ limit: 1 })
      return page.total
    },
    enabled: isAdmin,
    staleTime: 15_000,
    refetchInterval: 30_000,
  })

  return query.data ?? 0
}
