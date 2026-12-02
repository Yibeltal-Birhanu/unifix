import { QueryClient } from '@tanstack/react-query'
import { isApiError } from './api'

export const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 30_000,
      refetchOnWindowFocus: false,
      retry: (failureCount, error) => {
        if (isApiError(error)) {
          // Auth, permission and not-found failures are not worth retrying.
          if ([401, 403, 404].includes(error.status)) return false
        }
        return failureCount < 1
      },
    },
    mutations: {
      retry: false,
    },
  },
})
