import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { env, hasSupabase } from './env';

let cached: SupabaseClient | null = null;

/** 服务端 client：优先使用 service role key（可绕过 RLS 写入） */
export function getSupabase(): SupabaseClient | null {
  if (!hasSupabase()) return null;
  if (cached) return cached;
  const key = env.supabaseServiceKey || env.supabaseAnonKey;
  cached = createClient(env.supabaseUrl, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  return cached;
}

/** 只读 anon client（留给需要 RLS 场景） */
export function getAnonSupabase(): SupabaseClient | null {
  if (!hasSupabase() || !env.supabaseAnonKey) return null;
  return createClient(env.supabaseUrl, env.supabaseAnonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

/**
 * 用 Supabase 校验一个用户的 JWT（access_token），返回其 user id；无效则返回 null。
 * 服务端用它来判断「这条内容是不是这个登录用户发的」。
 */
export async function getUserIdFromJwt(jwt: string): Promise<string | null> {
  if (!jwt || !hasSupabase()) return null;
  try {
    const anon = getAnonSupabase();
    if (!anon) return null;
    const { data } = await anon.auth.getUser(jwt);
    return data?.user?.id ?? null;
  } catch {
    return null;
  }
}

/** 从请求头 Authorization: Bearer <jwt> 里解析出用户 id；未登录返回 null */
export async function getAuthUserId(request: Request): Promise<string | null> {
  const header = request.headers.get('authorization') ?? '';
  if (!header.startsWith('Bearer ')) return null;
  return getUserIdFromJwt(header.slice(7));
}
