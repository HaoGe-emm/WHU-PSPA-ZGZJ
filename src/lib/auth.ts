import { env } from './env';

/** 是否为管理员请求（HTTP Basic Auth） */
export function isAdmin(request: Request): boolean {
  const header = request.headers.get('authorization') ?? '';
  if (!header.startsWith('Basic ')) return false;
  let decoded = '';
  try {
    decoded = atob(header.slice(6));
  } catch {
    return false;
  }
  const idx = decoded.indexOf(':');
  if (idx < 0) return false;
  return decoded.slice(0, idx) === env.admin.username && decoded.slice(idx + 1) === env.admin.password;
}

/** 401 响应（header 必须为 ASCII） */
export function unauthorized(): Response {
  return new Response('Unauthorized', {
    status: 401,
    headers: {
      'WWW-Authenticate': 'Basic realm="ZhengGuanZhiJia Admin", charset="UTF-8"',
      'Content-Type': 'text/plain; charset=utf-8',
    },
  });
}
