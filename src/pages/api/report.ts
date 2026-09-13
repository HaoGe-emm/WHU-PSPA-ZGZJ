import type { APIRoute } from 'astro';
import { getSupabase } from '../../lib/supabase';

export const prerender = false;

const ALLOWED = ['evaluations', 'resources', 'tips', 'guides', 'questions', 'answers'];

/**
 * 举报：计数 +1，累计 3 次自动隐藏（is_hidden = true）
 */
export const POST: APIRoute = async ({ request }) => {
  let body: { type?: string; id?: string; reason?: string };
  try {
    body = (await request.json()) as typeof body;
  } catch {
    return json({ ok: false, error: '请求格式错误' }, 400);
  }
  const { type, id, reason } = body;
  if (!type || !id || !ALLOWED.includes(type)) return json({ ok: false, error: '参数不合法' }, 400);

  const sb = getSupabase();
  if (!sb) {
    // 演示模式：告知前端自行在本地累计
    return json({ ok: true, demo: true, report_count: 1, hidden: false });
  }

  const { data, error } = await sb.rpc('report_content', {
    p_table: type,
    p_id: id,
    p_reason: reason ?? '',
  });
  if (error) return json({ ok: false, error: error.message }, 500);
  const row = Array.isArray(data) ? data[0] : data;
  return json({ ok: true, demo: false, report_count: row?.report_count ?? 1, hidden: Boolean(row?.is_hidden) });
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
