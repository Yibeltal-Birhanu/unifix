/** Single place for environment-derived values. */

export const API_BASE_URL: string =
  import.meta.env.VITE_API_BASE_URL ?? 'http://localhost:5080/api/v1'

/** API origin, used to resolve relative media URLs such as `/api/v1/media/…`. */
export const API_ORIGIN: string = (() => {
  try {
    return new URL(API_BASE_URL).origin
  } catch {
    return ''
  }
})()

/** Turn an API-relative media path into an absolute URL. */
export function resolveMediaUrl(url: string): string {
  if (/^https?:\/\//i.test(url)) return url
  return `${API_ORIGIN}${url.startsWith('/') ? '' : '/'}${url}`
}
