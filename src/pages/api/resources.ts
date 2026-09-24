import type { APIRoute } from 'astro';
import { getResources } from '../../lib/data';
import { createResource } from '../../lib/resources';
import { getAuthUserId } from '../../lib/supabase';

export const prerender = false;

export const GET: APIRoute = async ({ url }) => {
  const courseId = url.searchParams.get('course_id') ?? undefined;
  const type = url.searchParams.get('type') ?? undefined;
  const items = await getResources({ courseId, type });
  return json({ ok: true, items });
};

export const POST: APIRoute = async ({ request }) => {
  let form: FormData;
  try {
    form = await request.formData();
  } catch {
    return json({ ok: false, error: '请使用 multipart/form-data 提交' }, 400);
  }
  const file = form.get('file');
  const result = await createResource({
    course_id: (form.get('course_id') as string) || null,
    title: String(form.get('title') ?? ''),
    type: String(form.get('type') ?? ''),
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

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
