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
