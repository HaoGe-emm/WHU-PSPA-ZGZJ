/**
 * /api/mine-activity —— 「我的」页：查询本人回答 / 回复所收到的回复与点赞
 *
 * POST { answers: string[], replies: string[] }
 *   → { ok, demo, answers: MyAnswerActivity[], replies: MyReplyActivity[] }
 *
 * 站点匿名、无账号体系，故仅按本机记录的 id 查询（不校验归属，也无法校验）。
 * 这些 id 只能从调用者自己的浏览器 localStorage 得到。
 */
import type { APIRoute } from 'astro';
import { getMyActivity, isDemo } from '../../lib/data';

export const prerender = false;

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}

export const POST: APIRoute = async ({ request }) => {
  let body: Record<string, unknown> = {};
  try {
    const parsed = (await request.json()) as Record<string, unknown>;
    if (parsed && typeof parsed === 'object') body = parsed;
  } catch {
    /* 空 body 视为查询空集合 */
  }

  const ids = (v: unknown, cap: number) =>
    Array.isArray(v) ? Array.from(new Set(v.map(String).filter(Boolean))).slice(0, cap) : [];

  const answers = ids(body.answers, 200);
  const replies = ids(body.replies, 500);

  const res = await getMyActivity({ answers, replies });
  return json({ ok: true, demo: isDemo(), ...res });
};
