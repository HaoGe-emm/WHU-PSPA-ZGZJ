import type { APIRoute } from 'astro';
import { getEvaluations, isDemo } from '../../lib/data';
import { createEvaluation } from '../../lib/evaluations';
import { getAuthUserId } from '../../lib/supabase';

export const prerender = false;

/** GET /api/evaluations?course_id=xxx */
export const GET: APIRoute = async ({ url }) => {
  const courseId = url.searchParams.get('course_id') ?? undefined;
  const teacherId = url.searchParams.get('teacher_id') ?? undefined;
  const list = await getEvaluations({ courseId, teacherId });
  return json({ ok: true, demo: isDemo(), items: list });
};

/** POST /api/evaluations */
export const POST: APIRoute = async ({ request }) => {
  let body: Record<string, unknown>;
  try {
    body = (await request.json()) as Record<string, unknown>;
  } catch {
    return json({ ok: false, error: '请求格式错误' }, 400);
  }

  const result = await createEvaluation({
    course_id: String(body.course_id ?? ''),
    teacher_id: body.teacher_id ? String(body.teacher_id) : null,
    teacher_name: String(body.teacher_name ?? '').trim().slice(0, 200) || null,
    teacher_names: String(body.teacher_names ?? '').trim().slice(0, 300) || null,
    course_category: String(body.course_category ?? '').trim() || null,
    student_grade: clampGrade(body.student_grade),
    assessment: String(body.assessment ?? '').trim().slice(0, 500),
    workload: clampScore(body.workload),
    comment: String(body.comment ?? '').trim(),
    advice: String(body.advice ?? '').trim(),
    owner_token: String(body.owner_token ?? '') || null,
    user_id: await getAuthUserId(request),
  });
  return json(result, result.ok ? 200 : 400);
};

function clampScore(v: unknown): number | null {
  const n = Number(v);
  if (!Number.isFinite(n)) return null;
  const r = Math.round(n);
  return r >= 1 && r <= 5 ? r : null;
}

function clampGrade(v: unknown): number | null {
  if (v == null || String(v).trim() === '') return null;
  const n = Number(v);
  if (!Number.isFinite(n)) return null;
  const r = Math.round(n);
  return r >= 0 && r <= 100 ? r : null;
}

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
