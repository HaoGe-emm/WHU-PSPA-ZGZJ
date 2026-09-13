import type { APIRoute } from 'astro';
import { getSupabase } from '../../lib/supabase';
import { isAdmin, unauthorized } from '../../lib/auth';

export const prerender = false;

/**
 * 管理操作：
 * action=restore  | delete  （内容审核：恢复 / 永久删除）
 * action=verify   （资源认证）
 */
export const POST: APIRoute = async ({ request }) => {
  if (!isAdmin(request)) return unauthorized();

  const body = (await request.json().catch(() => ({}))) as { action?: string; table?: string; id?: string };
  const { action, table, id } = body;
  const allowedTables = ['evaluations', 'resources', 'tips', 'questions', 'answers'];
  if (!action || !table || !id || !allowedTables.includes(table)) {
    return json({ ok: false, error: '参数不合法' }, 400);
  }

  const sb = getSupabase();
  if (!sb) return json({ ok: true, demo: true, message: '演示模式：操作仅在本地生效' });

  if (action === 'restore') {
    const { error } = await sb.from(table).update({ is_hidden: false, report_count: 0 }).eq('id', id);
    return error ? json({ ok: false, error: error.message }, 500) : json({ ok: true });
  }
  if (action === 'delete') {
    const { error } = await sb.from(table).delete().eq('id', id);
    return error ? json({ ok: false, error: error.message }, 500) : json({ ok: true });
  }
  if (action === 'verify') {
    if (table !== 'resources') return json({ ok: false, error: '只有资源可认证' }, 400);
    const { error } = await sb.from(table).update({ is_verified: true }).eq('id', id);
    return error ? json({ ok: false, error: error.message }, 500) : json({ ok: true });
  }
  return json({ ok: false, error: '未知操作' }, 400);
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
