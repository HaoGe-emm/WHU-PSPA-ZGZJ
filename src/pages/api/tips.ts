import type { APIRoute } from 'astro';
import { getSupabase, getAuthUserId } from '../../lib/supabase';
import { getTips } from '../../lib/data';
import { moderate, newId } from '../../lib/identity';
import { isValidToken, withoutToken } from '../../lib/owner';
import { TIP_CATEGORIES } from '../../lib/types';

export const prerender = false;

export const GET: APIRoute = async ({ url }) => {
  const category = url.searchParams.get('category') ?? undefined;
  return json({ ok: true, items: await getTips({ category }) });
};

/** 投稿 Tips */
export const POST: APIRoute = async ({ request }) => {
  const body = (await request.json().catch(() => ({}))) as Record<string, string>;
  const category = String(body.category ?? '其他');
  const title = String(body.title ?? '').trim();
  const content = String(body.content ?? '').trim();
  const location = String(body.location ?? '').trim();
  const userSubmitted = String(body.user_submitted ?? '').trim() || '匿名同学';

  if (!(TIP_CATEGORIES as readonly string[]).includes(category)) return json({ ok: false, error: '分类不合法' }, 400);
  if (title.length < 2) return json({ ok: false, error: '标题至少 2 个字' }, 400);
  const m = await moderate(`${title} ${content}`, 5);
  if (!m.ok) return json({ ok: false, error: m.reason }, 400);

  const item = {
    id: newId(),
    category,
    title,
    content,
    location,
    user_submitted: userSubmitted,
    vote_count: 0,
    report_count: 0,
    is_hidden: false,
    created_at: new Date().toISOString(),
    user_id: await getAuthUserId(request),
    owner_token: isValidToken(body.owner_token) ? body.owner_token : null,
  };

  const sb = getSupabase();
  if (!sb) return json({ ok: true, demo: true, item: withoutToken(item as unknown as Record<string, unknown>) });
  const { data, error } = await sb.from('tips').insert(item).select().maybeSingle();
  if (error) return json({ ok: false, error: error.message }, 500);
  const { owner_token: _t, ...safe } = (data ?? item) as Record<string, unknown>;
  return json({ ok: true, demo: false, item: safe });
};

/** 赞同：vote_count + 1（500 错误已处理，前端做乐观更新） */
export const PATCH: APIRoute = async ({ request }) => {
  const body = (await request.json().catch(() => ({}))) as Record<string, string>;
  const id = String(body.id ?? '');
  if (!id) return json({ ok: false, error: '缺少 ID' }, 400);
  const sb = getSupabase();
  if (!sb) return json({ ok: true, demo: true });
  const { error } = await sb.rpc('vote_tip', { p_id: id });
  if (error) return json({ ok: false, error: error.message }, 500);
  return json({ ok: true });
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
