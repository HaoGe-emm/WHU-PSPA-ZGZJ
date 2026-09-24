/**
 * 课程评价创建（抽自 api/evaluations.ts，供评价接口与「提交课程及评价」接口复用）
 */
import { getSupabase } from './supabase';
import { getCourse } from './data';
import { moderate, makeAnonymousId, newId } from './identity';
import { isValidToken, withoutToken } from './owner';

export interface CreateEvaluationInput {
  course_id: string;
  course_name?: string; // 演示模式下新建课程时传入，跳过数据库查询课程
  teacher_id?: string | null;
  teacher_name?: string | null;
  teacher_names?: string | null;
  course_category: string | null;
  student_grade: number | null;
  assessment?: string;
  workload: number | null;
  comment: string;
  advice?: string;
  owner_token?: string | null;
  user_id?: string | null;
}

export interface CreateEvaluationResult {
  ok: boolean;
  demo?: boolean;
  error?: string;
  item?: Record<string, unknown>;
}

export async function createEvaluation(input: CreateEvaluationInput): Promise<CreateEvaluationResult> {
  const courseId = String(input.course_id ?? '');
  const teacherId = input.teacher_id || null;
  const teacherName = input.teacher_name || null;
  const teacherNames = input.teacher_names || null;
  const courseCategory = input.course_category || null;
  const comment = String(input.comment ?? '').trim();
  const advice = String(input.advice ?? '').trim();
  const workload = input.workload;
  const studentGrade = input.student_grade;
  const ownerToken = isValidToken(input.owner_token) ? input.owner_token : null;

  if (!courseId) return { ok: false, error: '缺少课程 ID' };
  if (!teacherNames && !teacherId) return { ok: false, error: '请填写任课教师姓名' };
  if (!workload) return { ok: false, error: '请选择任务量' };
  if (!comment) return { ok: false, error: '请填写总体评价' };
  if (studentGrade == null) return { ok: false, error: '请填写你的成绩（百分制 0-100）' };

  const course = input.course_name ? { id: courseId, name: input.course_name } : await getCourse(courseId);
  if (!course) return { ok: false, error: '课程不存在' };

  if (!courseCategory) return { ok: false, error: '请选择课程类型' };

  // 总体评价不限最少字数（0 = 不做长度校验，仅做敏感词过滤）
  const m = await moderate(comment, 0);
  if (!m.ok) return { ok: false, error: m.reason };

  let adviceFinal = advice;
  if (advice) {
    const ma = await moderate(advice, 0);
    if (!ma.ok) return { ok: false, error: '学习建议' + ma.reason };
    adviceFinal = ma.text;
  }

  const item = {
    id: newId(),
    course_id: courseId,
    teacher_id: teacherId,
    teacher_name: teacherName,
    teacher_names: teacherNames,
    course_category: courseCategory,
    user_identity: makeAnonymousId(),
    student_grade: studentGrade,
    assessment: String(input.assessment ?? '').trim().slice(0, 500),
    workload,
    comment: m.text,
    advice: adviceFinal,
    is_anonymous: true,
    created_at: new Date().toISOString(),
    report_count: 0,
    is_hidden: false,
    user_id: input.user_id ?? null,
    owner_token: ownerToken,
  };

  const sb = getSupabase();
  if (!sb) {
    return { ok: true, demo: true, item: { ...withoutToken(item as unknown as Record<string, unknown>), course_name: course.name } };
  }
  const { data, error } = await sb.from('evaluations').insert(item).select().maybeSingle();
  if (error) return { ok: false, error: error.message };
  const { owner_token: _t, ...safe } = (data ?? {}) as Record<string, unknown>; // 令牌不回传前端
  return { ok: true, demo: false, item: { ...safe, course_name: course.name } };
}
