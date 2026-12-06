import { useQuery } from '@tanstack/react-query'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth-context'
import { hasAnyRole } from '@/lib/roles'

/** Polls the count of newly submitted (untriaged) reports for the admin badges. */
export function useNewReportsCount(): number {
  const { session } = useAuth()
  const isAdmin = hasAnyRole(session?.user.roles, ['Admin'])

  const query = useQuery({
    queryKey: ['reports', 'new-count'],
    queryFn: async () => {
      const page = await api.listReports({ status: 'Submitted', limit: 1 })
      return page.total
    },
    enabled: isAdmin,
    staleTime: 15_000,
    refetchInterval: 30_000,
  })

  return query.data ?? 0
}
