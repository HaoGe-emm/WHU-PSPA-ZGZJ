import type { APIRoute } from 'astro';
import { getResources } from '../../lib/data';
import { createResource } from '../../lib/resources';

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
    owner_token: (form.get('owner_token') as string) || undefined,
  });
  return json(result, result.ok ? 200 : 400);
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
