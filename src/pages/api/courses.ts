import type { APIRoute } from 'astro';
import { randomBytes } from 'node:crypto';
import { getSupabase, getAuthUserId } from '../../lib/supabase';
import { getCourses, isDemo } from '../../lib/data';
import { createEvaluation } from '../../lib/evaluations';
import { newId } from '../../lib/identity';

export const prerender = false;

const COURSE_CATS = ['通识必修课', '通识选修课', '公共基础课', '专业必修课', '专业选修课', '跨学院专业课'];

/**
 * 提交「课程 + 评价」：
 * 1. 按课程名匹配已有课程（精确、忽略大小写与首尾空格）→ 关联；
 * 2. 匹配不到则新建课程（生成 code）；
 * 3. 在该课程下创建评价。
 */
export const POST: APIRoute = async ({ request }) => {
  let body: Record<string, unknown>;
  try {
    body = (await request.json()) as Record<string, unknown>;
  } catch {
    return json({ ok: false, error: '请求格式错误' }, 400);
  }

  const courseName = String(body.course_name ?? '').trim();
  const courseCategory = String(body.course_category ?? '').trim();
  if (courseName.length < 2) return json({ ok: false, error: '请填写课程名' }, 400);
  if (!COURSE_CATS.includes(courseCategory)) return json({ ok: false, error: '请选择课程类别' }, 400);

  // 1. 匹配已有课程
  const all = await getCourses();
  const existing = all.find((c) => c.name.trim().toLowerCase() === courseName.toLowerCase());

  let courseId: string;
  let course: { id: string; name: string; category: string };
  let created = false;

  const sb = getSupabase();
  if (existing) {
    courseId = existing.id;
    course = { id: existing.id, name: existing.name, category: existing.category };
  } else if (sb) {
    // 新建课程（生成一个唯一 code）
    const code = 'X' + randomBytes(4).toString('hex').toUpperCase();
    const { data, error } = await sb
      .from('courses')
      .insert({ code, name: courseName, credit: 0, category: courseCategory, grade: 0, syllabus: '', assessment: '', textbook: '' })
      .select('id, name, category')
      .maybeSingle();
    if (error) return json({ ok: false, error: error.message }, 500);
    course = { id: (data as { id: string }).id, name: (data as { name: string }).name, category: (data as { category: string }).category };
    courseId = course.id;
    created = true;
  } else {
    // 演示模式：构造虚拟课程（前端会把它存进 localStorage 的 zg.courses）
    courseId = newId();
    course = { id: courseId, name: courseName, category: courseCategory };
    created = true;
  }

  // 2. 创建评价（评价的课程类型默认跟随课程类别，允许用户改）
  const evalCategory = String(body.eval_category ?? '').trim() || courseCategory;
  const result = await createEvaluation({
    course_id: courseId,
    course_name: course.name, // 演示模式下新建课程时用于回填名称
    teacher_id: body.teacher_id ? String(body.teacher_id) : null,
    teacher_name: String(body.teacher_name ?? '').trim().slice(0, 200) || null,
    teacher_names: String(body.teacher_names ?? '').trim().slice(0, 300) || null,
    course_category: evalCategory,
    student_grade: clampGrade(body.student_grade),
    assessment: String(body.assessment ?? '').trim().slice(0, 500),
    workload: clampScore(body.workload),
    comment: String(body.comment ?? '').trim(),
    advice: String(body.advice ?? '').trim(),
    owner_token: String(body.owner_token ?? '') || null,
    user_id: await getAuthUserId(request),
  });
  if (!result.ok) return json(result, 400);

  return json({ ok: true, demo: isDemo(), course, created, item: result.item });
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
