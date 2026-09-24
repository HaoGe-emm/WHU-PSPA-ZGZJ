import type { APIRoute } from 'astro';
import { getSupabase, getAuthUserId } from '../../lib/supabase';
import { getQuestions } from '../../lib/data';
import { hasTwikoo as hasTwikooCompat } from '../../lib/env';
import { moderate, newId } from '../../lib/identity';
import { isValidToken, withoutToken } from '../../lib/owner';

export const prerender = false;

/** GET /api/questions?grade=大一&q=关键词&sort=new|reply|hot */
export const GET: APIRoute = async ({ url }) => {
  const grade = url.searchParams.get('grade') ?? undefined;
  const q = url.searchParams.get('q') ?? undefined;
  const sort = url.searchParams.get('sort') ?? 'new';
  const list = await getQuestions({ grade, q });
  const sorted = [...list];
  if (sort === 'hot') {
    sorted.sort((a, b) => (b.answers?.length ?? 0) - (a.answers?.length ?? 0));
  } else if (sort === 'reply') {
    const last = (q: { answers?: { created_at: string }[]; created_at: string }) =>
      Math.max(+new Date(q.created_at), ...(q.answers ?? []).map((a) => +new Date(a.created_at)));
    sorted.sort((a, b) => last(b) - last(a));
  }
  return json({ ok: true, items: sorted, twikoo: hasTwikooCompat() });
};

/** POST /api/questions —— 创建问题（Twikoo 未配置时的内置实现） */
export const POST: APIRoute = async ({ request }) => {
  const body = (await request.json().catch(() => ({}))) as Record<string, string>;
  const title = String(body.title ?? '').trim();
  const content = String(body.body ?? '').trim();
  const grade = String(body.grade ?? '不限');
  const author = String(body.author ?? '匿名同学').trim() || '匿名同学';

  if (title.length < 4) return json({ ok: false, error: '标题至少 4 个字' }, 400);
  const mt = await moderate(title, 4);
  if (!mt.ok) return json({ ok: false, error: mt.reason }, 400);
  if (content) {
    const mb = await moderate(content, 0);
    if (!mb.ok) return json({ ok: false, error: mb.reason }, 400);
  }

  const item = {
    id: newId(),
    title: mt.text || title,
    body: content,
    grade,
    author,
    created_at: new Date().toISOString(),
    is_hidden: false,
    report_count: 0,
    user_id: await getAuthUserId(request),
    owner_token: isValidToken(body.owner_token) ? body.owner_token : null,
  };

  const sb = getSupabase();
  if (!sb) return json({ ok: true, demo: true, item: { ...withoutToken(item as unknown as Record<string, unknown>), answers: [] } });
  const { data, error } = await sb.from('questions').insert(item).select().maybeSingle();
  if (error) return json({ ok: false, error: error.message }, 500);
  const { owner_token: _t, ...safe } = (data ?? item) as Record<string, unknown>;
  return json({ ok: true, demo: false, item: { ...safe, answers: [] } });
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
