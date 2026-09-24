import type { APIRoute } from 'astro';
import { getSupabase, getAuthUserId } from '../../lib/supabase';
import { moderate, newId } from '../../lib/identity';
import { isValidToken, withoutToken } from '../../lib/owner';

export const prerender = false;

/** POST /api/replies —— 回复某条回答，或回复某条回复（parent_id） */
export const POST: APIRoute = async ({ request }) => {
  const body = (await request.json().catch(() => ({}))) as Record<string, string>;
  const answerId = String(body.answer_id ?? '');
  const parentId = body.parent_id ? String(body.parent_id) : null;
  const content = String(body.body ?? '').trim();
  const author = String(body.author ?? '匿名学姐学哥').trim() || '匿名学姐学哥';
  if (!answerId) return json({ ok: false, error: '缺少回答 ID' }, 400);

  const m = await moderate(content, 2);
  if (!m.ok) return json({ ok: false, error: m.reason }, 400);

  const item = {
    id: newId(),
    answer_id: answerId,
    parent_id: parentId,
    body: m.text,
    author,
    created_at: new Date().toISOString(),
    is_hidden: false,
    report_count: 0,
    user_id: await getAuthUserId(request),
    owner_token: isValidToken(body.owner_token) ? body.owner_token : null,
  };

  const sb = getSupabase();
  if (!sb) return json({ ok: true, demo: true, item: withoutToken(item as unknown as Record<string, unknown>) });
  const { data, error } = await sb.from('answer_replies').insert(item).select().maybeSingle();
  if (error) return json({ ok: false, error: error.message }, 500);
  const { owner_token: _t, ...safe } = (data ?? item) as Record<string, unknown>;
  return json({ ok: true, demo: false, item: safe });
};

/** 点赞回复：vote_count + 1（前端做乐观更新，localStorage 防重复） */
export const PATCH: APIRoute = async ({ request }) => {
  const body = (await request.json().catch(() => ({}))) as Record<string, string>;
  const id = String(body.id ?? '');
  if (!id) return json({ ok: false, error: '缺少 ID' }, 400);
  const sb = getSupabase();
  if (!sb) return json({ ok: true, demo: true });
  const { error } = await sb.rpc('vote_reply', { p_id: id });
  if (error) return json({ ok: false, error: error.message }, 500);
  return json({ ok: true });
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
