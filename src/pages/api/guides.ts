import type { APIRoute } from 'astro';
import { getSupabase } from '../../lib/supabase';
import { getGuides } from '../../lib/data';
import { createGuide } from '../../lib/guides';
import { getAuthUserId } from '../../lib/supabase';

export const prerender = false;

export const GET: APIRoute = async ({ url }) => {
  const category = url.searchParams.get('category') ?? undefined;
  const subcategory = url.searchParams.get('subcategory') ?? undefined;
  return json({ ok: true, items: await getGuides({ category, subcategory }) });
};

/** 提交发展指导条目（multipart/form-data：文件直传 或 网盘链接） */
export const POST: APIRoute = async ({ request }) => {
  let form: FormData;
  try {
    form = await request.formData();
  } catch {
    return json({ ok: false, error: '请使用 multipart/form-data 提交' }, 400);
  }
  const file = form.get('file');
  const result = await createGuide({
    category: String(form.get('category') ?? ''),
    subcategory: String(form.get('subcategory') ?? ''),
    title: String(form.get('title') ?? ''),
    description: String(form.get('description') ?? ''),
    uploader_name: String(form.get('uploader_name') ?? ''),
    uploader_contact: String(form.get('uploader_contact') ?? ''),
    file: file instanceof File && file.size > 0 ? file : null,
    link: (form.get('link') as string) || undefined,
    extract_code: (form.get('extract_code') as string) || undefined,
    links: parseLinks(form.get('links')),
    owner_token: (form.get('owner_token') as string) || undefined,
    user_id: await getAuthUserId(request),
  });
  return json(result, result.ok ? 200 : 400);
};

/** 解析前端提交的多对链接 JSON：[{url,code}, ...] */
function parseLinks(raw: FormDataEntryValue | null): { url: string; code?: string }[] | undefined {
  if (raw == null) return undefined;
  try {
    const arr = JSON.parse(String(raw));
    if (!Array.isArray(arr)) return undefined;
    return arr
      .filter((x) => x && typeof x.url === 'string' && x.url.trim())
      .map((x) => ({ url: String(x.url).trim(), code: x.code ? String(x.code).trim() : undefined }));
  } catch {
    return undefined;
  }
}

/** 点赞：vote_count + 1（前端的 localStorage 做防重复，这里做累加） */
export const PATCH: APIRoute = async ({ request }) => {
  const body = (await request.json().catch(() => ({}))) as Record<string, string>;
  const id = String(body.id ?? '');
  if (!id) return json({ ok: false, error: '缺少 ID' }, 400);
  const sb = getSupabase();
  if (!sb) return json({ ok: true, demo: true });
  const { error } = await sb.rpc('vote_guide', { p_id: id });
  if (error) return json({ ok: false, error: error.message }, 500);
  return json({ ok: true });
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
