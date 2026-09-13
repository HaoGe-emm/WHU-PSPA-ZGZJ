/**
 * /api/mine —— 本人（或管理员）修改 / 删除自己提交的内容
 *
 * PUT    { table, id, token, patch }  修改内容字段
 * DELETE { table, id, token }         软删除（保留审计痕迹）
 *
 * 权限：管理员（HTTP Basic Auth）可直接操作任何内容；
 *      其他人必须提供提交时生成的 owner_token，且与库内一致。
 */
import type { APIRoute } from 'astro';
import {
  authorize,
  isOwnerTable,
  sanitizePatch,
  softDeleteOwned,
  updateOwned,
  type OwnerTable,
} from '../../lib/owner';
import { isDemo } from '../../lib/data';

export const prerender = false;

async function readBody(request: Request): Promise<Record<string, unknown>> {
  try {
    const json = (await request.json()) as Record<string, unknown>;
    if (json && typeof json === 'object') return json;
  } catch {
    /* 忽略：可能是空 body */
  }
  return {};
}

export const PUT: APIRoute = async ({ request, url }) => {
  const body = await readBody(request);
  const table = String(body.table ?? url.searchParams.get('table') ?? '');
  const id = String(body.id ?? url.searchParams.get('id') ?? '');
  const token = body.token != null ? String(body.token) : url.searchParams.get('token');
  const patch = (body.patch ?? {}) as Record<string, unknown>;

  if (!isOwnerTable(table)) return json({ ok: false, error: '不支持的内容类型' }, 400);
  if (!patch || typeof patch !== 'object' || Array.isArray(patch)) {
    return json({ ok: false, error: '缺少修改内容' }, 400);
  }

  const auth = await authorize(request, table, id, token);
  if (!auth.ok) return json({ ok: false, error: auth.error }, auth.status);

  const clean = await sanitizePatch(table as OwnerTable, patch, auth.asAdmin);
  if (!clean.ok) return json({ ok: false, error: clean.error }, 400);

  const res = await updateOwned(table as OwnerTable, id, clean.patch);
  if (!res.ok) return json({ ok: false, error: res.error }, 500);
  return json({ ok: true, demo: res.demo ?? isDemo(), asAdmin: auth.asAdmin, item: res.item });
};

export const DELETE: APIRoute = async ({ request, url }) => {
  const body = await readBody(request);
  const table = String(body.table ?? url.searchParams.get('table') ?? '');
  const id = String(body.id ?? url.searchParams.get('id') ?? '');
  const token = body.token != null ? String(body.token) : url.searchParams.get('token');

  if (!isOwnerTable(table)) return json({ ok: false, error: '不支持的内容类型' }, 400);

  const auth = await authorize(request, table, id, token);
  if (!auth.ok) return json({ ok: false, error: auth.error }, auth.status);

  const res = await softDeleteOwned(table as OwnerTable, id);
  if (!res.ok) return json({ ok: false, error: res.error }, 500);
  return json({ ok: true, demo: res.demo ?? isDemo(), asAdmin: auth.asAdmin });
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
