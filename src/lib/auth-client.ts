/**
 * 可选注册 · 浏览器端账号客户端
 *
 * 用 Supabase Auth（邮箱 + 密码）实现「可选注册」：不注册照旧匿名使用，
 * 注册并登录后，提交的内容会绑定到账号（user_id），跨设备可编辑 / 删除。
 *
 * 配置（Supabase URL / anon key）由 Layout 在页面里注入到 window.__ZG_SUPABASE__，
 * 避免在客户端暴露额外环境变量。
 */
import { createClient, type SupabaseClient } from '@supabase/supabase-js';

declare global {
  interface Window {
    __ZG_SUPABASE__?: { url: string; anonKey: string };
  }
}

let cached: SupabaseClient | null = null;

function client(): SupabaseClient | null {
  if (cached) return cached;
  const cfg = typeof window !== 'undefined' ? window.__ZG_SUPABASE__ : undefined;
  if (!cfg?.url || !cfg?.anonKey) return null;
  // persistSession 默认 true：登录状态存浏览器 localStorage，跨刷新保留
  cached = createClient(cfg.url, cfg.anonKey);
  return cached;
}

export interface AuthUser {
  id: string;
  email: string | undefined;
}

export async function getCurrentUser(): Promise<AuthUser | null> {
  const c = client();
  if (!c) return null;
  try {
    const { data } = await c.auth.getSession();
    const u = data.session?.user;
    return u ? { id: u.id, email: u.email } : null;
  } catch {
    return null;
  }
}

export async function getSessionToken(): Promise<string | null> {
  const c = client();
  if (!c) return null;
  try {
    const { data } = await c.auth.getSession();
    return data.session?.access_token ?? null;
  } catch {
    return null;
  }
}

export async function signUp(email: string, password: string): Promise<{ ok: boolean; error?: string }> {
  const c = client();
  if (!c) return { ok: false, error: '未连接数据库，无法注册' };
  const { error } = await c.auth.signUp({ email, password });
  if (error) return { ok: false, error: error.message };
  return { ok: true };
}

export async function signIn(email: string, password: string): Promise<{ ok: boolean; error?: string }> {
  const c = client();
  if (!c) return { ok: false, error: '未连接数据库，无法登录' };
  const { error } = await c.auth.signInWithPassword({ email, password });
  if (error) return { ok: false, error: error.message };
  return { ok: true };
}

export async function signOut(): Promise<void> {
  const c = client();
  if (!c) return;
  try {
    await c.auth.signOut();
  } catch {
    /* 忽略 */
  }
}
