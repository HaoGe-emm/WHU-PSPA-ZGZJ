/**
 * 统一数据访问层
 * - 配置了 Supabase → 查真实数据库
 * - 未配置（演示模式）→ 读取 src/data/seed.ts，页面功能完全一致
 */
import { getSupabase } from './supabase';
import { hasSupabase } from './env';
import * as seed from '../data/seed';
import type {
  Course,
  Teacher,
  Evaluation,
  Resource,
  Tip,
  Guide,
  Question,
  Answer,
  AnswerReply,
  ReceivedReply,
  MyAnswerActivity,
  MyReplyActivity,
} from './types';

export const isDemo = () => !hasSupabase();

export interface EvaluationView extends Evaluation {
  teacher_name?: string;
  course_name?: string;
}

export interface ResourceView extends Resource {
  course_name?: string;
}

/**
 * 列表查询一律使用显式字段，绝不返回 owner_token，
 * 否则任何访客都能从接口里拿到别人的编辑凭证。
 */
const EVAL_COLS =
  'id, user_id, course_id, teacher_id, teacher_name, teacher_names, course_category, user_identity, student_grade, assessment, workload, comment, advice, is_anonymous, created_at, report_count, is_hidden';
const RESOURCE_COLS =
  'id, user_id, course_id, title, type, file_url, extract_code, links, file_size, uploader_name, uploader_contact, description, is_verified, report_count, is_hidden, created_at';
const TIP_COLS = 'id, user_id, category, title, content, location, user_submitted, vote_count, report_count, is_hidden, created_at';
const GUIDE_COLS =
  'id, user_id, category, subcategory, title, description, file_url, extract_code, links, file_size, uploader_name, uploader_contact, vote_count, report_count, is_hidden, created_at';
const QUESTION_COLS = 'id, user_id, title, body, grade, author, created_at, is_hidden, report_count';
const ANSWER_COLS = 'id, user_id, question_id, body, author, created_at, vote_count, is_hidden, report_count';
const REPLY_COLS = 'id, user_id, answer_id, parent_id, body, author, created_at, vote_count, is_hidden, report_count';

const notHidden = (r: { is_hidden?: boolean }) => !r.is_hidden;

/* ------------------------------- 课程 ------------------------------- */

export async function getCourses(): Promise<Course[]> {
  const sb = getSupabase();
  if (!sb) return seed.courses;
  const { data } = await sb.from('courses').select('*').order('code');
  return (data as Course[]) ?? [];
}

export async function getCourse(id: string): Promise<Course | null> {
  const sb = getSupabase();
  if (!sb) return seed.courses.find((c) => c.id === id) ?? null;
  const { data } = await sb.from('courses').select('*').eq('id', id).maybeSingle();
  return (data as Course) ?? null;
}

/* ------------------------------- 教师 ------------------------------- */

export async function getTeachers(): Promise<Teacher[]> {
  const sb = getSupabase();
  if (!sb) return seed.teachers;
  const { data } = await sb.from('teachers').select('*').order('name');
  return (data as Teacher[]) ?? [];
}

export async function getTeacher(id: string): Promise<Teacher | null> {
  const sb = getSupabase();
  if (!sb) return seed.teachers.find((t) => t.id === id) ?? null;
  const { data } = await sb.from('teachers').select('*').eq('id', id).maybeSingle();
  return (data as Teacher) ?? null;
}

/** 某门课的任课教师（含学期） */
export async function getCourseTeachers(courseId: string): Promise<Array<Teacher & { semester: string }>> {
  const sb = getSupabase();
  if (!sb) {
    return seed.courseTeachers
      .filter((ct) => ct.course_id === courseId)
      .map((ct) => {
        const t = seed.teachers.find((x) => x.id === ct.teacher_id);
        return t ? { ...t, semester: ct.semester } : null;
      })
      .filter(Boolean) as Array<Teacher & { semester: string }>;
  }
  const { data } = await sb
    .from('course_teachers')
    .select('semester, teachers(*)')
    .eq('course_id', courseId);
  return ((data ?? []) as Array<{ semester: string; teachers: Teacher }>)
    .filter((r) => r.teachers)
    .map((r) => ({ ...r.teachers, semester: r.semester }));
}

/** 某位教师的所有课程 */
export async function getTeacherCourses(teacherId: string): Promise<Array<Course & { semester: string }>> {
  const sb = getSupabase();
  if (!sb) {
    return seed.courseTeachers
      .filter((ct) => ct.teacher_id === teacherId)
      .map((ct) => {
        const c = seed.courses.find((x) => x.id === ct.course_id);
        return c ? { ...c, semester: ct.semester } : null;
      })
      .filter(Boolean) as Array<Course & { semester: string }>;
  }
  const { data } = await sb
    .from('course_teachers')
    .select('semester, courses(*)')
    .eq('teacher_id', teacherId);
  return ((data ?? []) as Array<{ semester: string; courses: Course }>)
    .filter((r) => r.courses)
    .map((r) => ({ ...r.courses, semester: r.semester }));
}

/* --------------------------- 教师检索（学院 + 外院合并） --------------------------- */

export interface TeacherSearchItem {
  name: string;
  teacherId: string | null; // 学院老师才有 id（可跳 teachers/[id]）；外院老师为 null
  isInternal: boolean;
  title: string;
  evalCount: number;
  courseCount: number;
}

/** 从评价的 teacher_names / teacher_name 中拆出老师名 */
function evalTeacherNames(e: { teacher_names?: string | null; teacher_name?: string | null }): string[] {
  return (e.teacher_names || e.teacher_name || '')
    .split(/[;；]/)
    .map((s) => s.trim())
    .filter(Boolean);
}

/** 搜索老师：学院老师（teachers 表）+ 评价里出现的外院老师，按名字合并去重 */
export async function searchTeachers(keyword: string): Promise<TeacherSearchItem[]> {
  const [teachers, evaluations] = await Promise.all([getTeachers(), getEvaluations()]);
  const internalByName = new Map(teachers.map((t) => [t.name, t]));

  const evalCount = new Map<string, number>();
  const courseSets = new Map<string, Set<string>>();
  for (const e of evaluations) {
    for (const n of evalTeacherNames(e)) {
      evalCount.set(n, (evalCount.get(n) ?? 0) + 1);
      if (e.course_id) {
        let s = courseSets.get(n);
        if (!s) courseSets.set(n, (s = new Set()));
        s.add(e.course_id);
      }
    }
  }

  const names = new Set<string>([...internalByName.keys(), ...evalCount.keys()]);
  const kw = keyword.trim().toLowerCase();
  const items: TeacherSearchItem[] = [];
  for (const name of names) {
    if (kw && !name.toLowerCase().includes(kw)) continue;
    const t = internalByName.get(name);
    items.push({
      name,
      teacherId: t?.id ?? null,
      isInternal: !!t,
      title: t?.title ?? '',
      evalCount: evalCount.get(name) ?? 0,
      courseCount: courseSets.get(name)?.size ?? 0,
    });
  }
  items.sort((a, b) => b.evalCount - a.evalCount || a.name.localeCompare(b.name, 'zh'));
  return items;
}

/** 按老师名字聚合：学院老师记录（可选）+ 其全部评价 + 反查课程 */
export async function getTeacherByNameAggregate(name: string): Promise<{
  name: string;
  internal: Teacher | null;
  courses: Array<Course & { semester?: string }>;
  evaluations: EvaluationView[];
}> {
  const [teachers, evaluations, courses] = await Promise.all([getTeachers(), getEvaluations(), getCourses()]);
  const internal = teachers.find((t) => t.name === name) ?? null;

  const evals = evaluations.filter((e) => evalTeacherNames(e).includes(name));
  const courseIds = new Set(evals.map((e) => e.course_id).filter(Boolean) as string[]);
  const related = courses.filter((c) => courseIds.has(c.id));

  return { name, internal, courses: related, evaluations: evals };
}

/* ------------------------------- 评价 ------------------------------- */

export async function getEvaluations(opts: { courseId?: string; teacherId?: string } = {}): Promise<EvaluationView[]> {
  const sb = getSupabase();
  let rows: EvaluationView[];
  if (!sb) {
    rows = seed.evaluations.filter(
      (e) => (!opts.courseId || e.course_id === opts.courseId) && (!opts.teacherId || e.teacher_id === opts.teacherId)
    ) as EvaluationView[];
    rows = rows.map((e) => ({
      ...e,
      teacher_name: (e.teacher_id ? seed.teachers.find((t) => t.id === e.teacher_id)?.name : '') || e.teacher_name || '',
      course_name: seed.courses.find((c) => c.id === e.course_id)?.name ?? '',
    }));
  } else {
    let q = sb
      .from('evaluations')
      .select(`${EVAL_COLS}, teachers(name), courses(name)`)
      .order('created_at', { ascending: false });
    if (opts.courseId) q = q.eq('course_id', opts.courseId);
    if (opts.teacherId) q = q.eq('teacher_id', opts.teacherId);
    const { data } = await q;
    rows = ((data ?? []) as Array<Record<string, unknown>>).map((r) => ({
      ...(r as unknown as EvaluationView),
      teacher_name: (r.teachers as { name?: string } | null)?.name || (r.teacher_name as string) || '',
      course_name: (r.courses as { name?: string } | null)?.name ?? '',
    }));
  }
  return rows.filter(notHidden).sort((a, b) => +new Date(b.created_at) - +new Date(a.created_at));
}

export interface RatingSummary {
  count: number;
  workload: number; // 任务量均值（1-5）
  studentGrade: number; // 学生成绩均值（百分制，0 表示无数据）
}

export function summarize(list: Pick<Evaluation, 'workload' | 'student_grade'>[]): RatingSummary {
  if (!list.length) return { count: 0, workload: 0, studentGrade: 0 };
  const avg = (k: keyof Pick<Evaluation, 'workload' | 'student_grade'>) =>
    Math.round((list.reduce((s, e) => s + (Number(e[k]) || 0), 0) / list.length) * 10) / 10;
  const grades = list.filter((e) => e.student_grade != null).map((e) => e.student_grade as number);
  return {
    count: list.length,
    workload: avg('workload'),
    studentGrade: grades.length ? Math.round((grades.reduce((s, g) => s + g, 0) / grades.length) * 10) / 10 : 0,
  };
}

/* --------------------- 评价分组（课程 ↔ 教师 双向） --------------------- */

export interface TeacherEvalGroup {
  teacherId: string | null; // null = 外院老师（自由填写）或「未指定」
  teacherName: string; // 展示名
  teacherTitle?: string;
  semester?: string;
  items: EvaluationView[];
  summary: RatingSummary;
}

export interface CourseEvalGroup {
  courseId: string;
  courseName: string;
  credit?: number;
  category?: string;
  semester?: string;
  items: EvaluationView[];
  summary: RatingSummary;
}

/**
 * 一门课的评价按「任课教师」分组。
 * 以关联表教师为基础（保证暂无人评价的老师也出现），再归入评价里出现的其他老师。
 */
export function groupEvaluationsByTeacher(
  evaluations: EvaluationView[],
  teachers: Array<{ id: string; name: string; title?: string; semester?: string }>
): TeacherEvalGroup[] {
  const groups: TeacherEvalGroup[] = [];
  const byId = new Map<string, TeacherEvalGroup>();
  const byName = new Map<string, TeacherEvalGroup>();

  for (const t of teachers) {
    const g: TeacherEvalGroup = {
      teacherId: t.id,
      teacherName: t.name,
      teacherTitle: t.title,
      semester: t.semester,
      items: [],
      summary: summarize([]),
    };
    groups.push(g);
    byId.set(t.id, g);
    byName.set(t.name, g);
  }

  for (const e of evaluations) {
    let g = e.teacher_id ? byId.get(e.teacher_id) : undefined;
    if (!g && e.teacher_name) g = byName.get(e.teacher_name);
    if (!g) {
      const label = e.teacher_name || '未指定 / 多位老师（课程整体评价）';
      g = groups.find((x) => !x.teacherId && x.teacherName === label);
      if (!g) {
        g = { teacherId: null, teacherName: label, items: [], summary: summarize([]) };
        groups.push(g);
      }
    }
    g.items.push(e);
  }

  for (const g of groups) g.summary = summarize(g.items);
  groups.sort(
    (a, b) =>
      b.items.length - a.items.length ||
      Number(!a.teacherId) - Number(!b.teacherId) ||
      a.teacherName.localeCompare(b.teacherName, 'zh')
  );
  return groups;
}

/**
 * 一门课的评价按「任课教师组合」分组。
 *
 * 语义：一条评价 = 一位同学上的这门课；该同学这门课可能由多位老师合授
 * （如「叶娟丽;吕普生;陈刚」），因此这些老师应作为**一块整体信息**呈现，
 * 而不是拆成单人各自一块。同一门课若由不同老师组合开设（另一批同学），
 * 则各自成块。
 */
export interface TeacherGroupEval {
  key: string; // 分组标识（教师姓名分号连接；无教师时为 __unspecified__）
  teacherNames: string[]; // 该组合的任课教师姓名
  teacherRefs: Array<{ id: string; name: string; title?: string; semester?: string } | null>; // 对应的教师记录（本院教师可跳教师页；外院为 null）
  items: EvaluationView[];
  summary: RatingSummary;
}

export function groupEvaluationsByTeacherGroup(
  evaluations: EvaluationView[],
  teachers: Array<{ id: string; name: string; title?: string; semester?: string }>
): TeacherGroupEval[] {
  const byName = new Map(teachers.map((t) => [t.name, t]));
  const map = new Map<string, TeacherGroupEval>();

  for (const e of evaluations) {
    const raw = (e.teacher_names || e.teacher_name || '').trim();
    const names = raw
      ? raw
          .split(/[;；]/)
          .map((s) => s.trim())
          .filter(Boolean)
      : [];
    const key = names.length ? names.join(';') : '__unspecified__';
    let g = map.get(key);
    if (!g) {
      g = {
        key,
        teacherNames: names,
        teacherRefs: names.map((n) => byName.get(n) ?? null),
        items: [],
        summary: summarize([]),
      };
      map.set(key, g);
    }
    g.items.push(e);
  }

  const groups = [...map.values()];
  for (const g of groups) g.summary = summarize(g.items);
  groups.sort(
    (a, b) =>
      b.items.length - a.items.length ||
      Number(a.teacherNames.length === 0) - Number(b.teacherNames.length === 0) ||
      a.teacherNames.join(',').localeCompare(b.teacherNames.join(','), 'zh')
  );
  return groups;
}

/** 某位教师的评价按「课程」分组（以任课列表为基础，保证无评价的课程也出现） */
export function groupEvaluationsByCourse(
  evaluations: EvaluationView[],
  courses: Array<{ id: string; name: string; credit?: number; category?: string; semester?: string }>
): CourseEvalGroup[] {
  const groups: CourseEvalGroup[] = [];
  const byId = new Map<string, CourseEvalGroup>();

  for (const c of courses) {
    const g: CourseEvalGroup = {
      courseId: c.id,
      courseName: c.name,
      credit: c.credit,
      category: c.category,
      semester: c.semester,
      items: [],
      summary: summarize([]),
    };
    groups.push(g);
    byId.set(c.id, g);
  }

  for (const e of evaluations) {
    let g = byId.get(e.course_id);
    if (!g) {
      g = { courseId: e.course_id, courseName: e.course_name || '未登记课程', items: [], summary: summarize([]) };
      groups.push(g);
      byId.set(e.course_id, g);
    }
    g.items.push(e);
  }

  for (const g of groups) g.summary = summarize(g.items);
  groups.sort((a, b) => b.items.length - a.items.length || a.courseName.localeCompare(b.courseName, 'zh'));
  return groups;
}

/* ------------------------------- 资源 ------------------------------- */

export async function getResources(opts: { courseId?: string; type?: string; q?: string } = {}): Promise<ResourceView[]> {
  const sb = getSupabase();
  let rows: ResourceView[];
  if (!sb) {
    const kw = opts.q?.trim().toLowerCase();
    rows = seed.resources.filter(
      (r) =>
        (!opts.courseId || r.course_id === opts.courseId) &&
        (!opts.type || r.type === opts.type) &&
        (!kw || `${r.title} ${r.description ?? ''}`.toLowerCase().includes(kw))
    ) as ResourceView[];
    rows = rows.map((r) => ({ ...r, course_name: seed.courses.find((c) => c.id === r.course_id)?.name ?? '通用' }));
  } else {
    let q = sb.from('resources').select(`${RESOURCE_COLS}, courses(name)`).order('created_at', { ascending: false });
    if (opts.courseId) q = q.eq('course_id', opts.courseId);
    if (opts.type) q = q.eq('type', opts.type);
    if (opts.q?.trim()) {
      const kw = opts.q.trim().replace(/[%_]/g, '\\$&'); // 转义 ilike 通配符，防误匹配/注入
      q = q.or(`title.ilike.%${kw}%,description.ilike.%${kw}%`);
    }
    const { data } = await q;
    rows = ((data ?? []) as Array<Record<string, unknown>>).map((r) => ({
      ...(r as unknown as ResourceView),
      course_name: (r.courses as { name?: string } | null)?.name ?? '通用',
    }));
  }
  return rows.filter(notHidden);
}

/* -------------------------------- Tips ------------------------------ */

export async function getTips(opts: { category?: string } = {}): Promise<Tip[]> {
  const sb = getSupabase();
  if (!sb) {
    const rows = seed.tips.filter((t) => !opts.category || t.category === opts.category);
    return rows
      .filter(notHidden)
      .sort((a, b) => (b.vote_count >= 10 ? 1 : 0) - (a.vote_count >= 10 ? 1 : 0) || b.vote_count - a.vote_count || +new Date(b.created_at) - +new Date(a.created_at));
  }
  let q = sb.from('tips').select(TIP_COLS);
  if (opts.category) q = q.eq('category', opts.category);
  const { data } = await q;
  return ((data as Tip[]) ?? [])
    .filter(notHidden)
    .sort((a, b) => (b.vote_count >= 10 ? 1 : 0) - (a.vote_count >= 10 ? 1 : 0) || b.vote_count - a.vote_count || +new Date(b.created_at) - +new Date(a.created_at));
}

/* ---------------------------- 发展指导（用户分享） --------------------------- */

/**
 * 排序：每个分类「点赞前三」置顶（按赞数、其次时间倒序），
 * 其余条目统一按时间倒序排列。
 */
function sortGuides(rows: Guide[]): Guide[] {
  const visible = rows.filter(notHidden);
  const topIds = new Set<string>();
  const byCat = new Map<string, Guide[]>();
  for (const g of visible) {
    const k = g.category;
    if (!byCat.has(k)) byCat.set(k, []);
    byCat.get(k)!.push(g);
  }
  for (const arr of byCat.values()) {
    arr.sort((a, b) => (b.vote_count ?? 0) - (a.vote_count ?? 0) || +new Date(b.created_at) - +new Date(a.created_at));
    for (const g of arr.slice(0, 3)) topIds.add(g.id);
  }
  return visible.sort((a, b) => {
    const pa = topIds.has(a.id);
    const pb = topIds.has(b.id);
    if (pa !== pb) return pa ? -1 : 1;
    if (pa && pb) return (b.vote_count ?? 0) - (a.vote_count ?? 0) || +new Date(b.created_at) - +new Date(a.created_at);
    return +new Date(b.created_at) - +new Date(a.created_at);
  });
}

export async function getGuides(opts: { category?: string; subcategory?: string; q?: string } = {}): Promise<Guide[]> {
  const kw = (opts.q ?? '').trim().toLowerCase();
  const sb = getSupabase();
  if (!sb) {
    return sortGuides(
      (seed.guides as Guide[]).filter(
        (g) =>
          (!opts.category || g.category === opts.category) &&
          (!opts.subcategory || (g.subcategory ?? '') === opts.subcategory) &&
          (!kw || `${g.title} ${g.description ?? ''}`.toLowerCase().includes(kw))
      )
    );
  }
  let q = sb.from('guides').select(GUIDE_COLS);
  if (opts.category) q = q.eq('category', opts.category);
  if (opts.subcategory) q = q.eq('subcategory', opts.subcategory);
  if (kw) {
    const escaped = kw.replace(/[%_]/g, '\\$&');
    q = q.or(`title.ilike.%${escaped}%,description.ilike.%${escaped}%`);
  }
  const { data } = await q;
  return sortGuides((data as Guide[]) ?? []);
}

/* ---------------------------- 问答（兜底） --------------------------- */

export async function getQuestions(opts: { grade?: string; q?: string } = {}): Promise<Question[]> {
  const sb = getSupabase();
  const kw = (opts.q ?? '').trim().toLowerCase();
  if (!sb) {
    let rows = seed.questions.filter((x) => !opts.grade || x.grade === opts.grade);
    if (kw) rows = rows.filter((x) => `${x.title}${x.body ?? ''}`.toLowerCase().includes(kw));
    return rows
      .filter(notHidden)
      .sort((a, b) => +new Date(b.created_at) - +new Date(a.created_at));
  }
  let q = sb.from('questions').select(`${QUESTION_COLS}, answers(${ANSWER_COLS})`).order('created_at', { ascending: false });
  if (opts.grade) q = q.eq('grade', opts.grade);
  if (kw) q = q.or(`title.ilike.%${kw}%,body.ilike.%${kw}%`);
  const { data } = await q;
  return (((data ?? []) as Question[]) || [])
    .filter(notHidden)
    .map((x) => ({
      ...x,
      answers: ((x.answers ?? []) as Question['answers']).filter(notHidden),
    }));
}

/** 把扁平的回复列表按 parent_id 组装成嵌套树（入参需已按时间升序） */
function buildReplyTree(rows: AnswerReply[]): AnswerReply[] {
  const byId = new Map<string, AnswerReply>();
  const roots: AnswerReply[] = [];
  for (const r of rows) byId.set(r.id, { ...r, replies: [] });
  for (const r of rows) {
    const node = byId.get(r.id)!;
    const pid = r.parent_id ?? null;
    const parent = pid ? byId.get(pid) : undefined;
    if (parent) (parent.replies ??= []).push(node);
    else roots.push(node);
  }
  // 每一层：点赞前三置顶（按赞数降序，赞相同按时间升序），其余按发布时间升序
  const orderLevel = (list: AnswerReply[]) => {
    const ranked = [...list].sort(
      (a, b) => (b.vote_count ?? 0) - (a.vote_count ?? 0) || +new Date(a.created_at) - +new Date(b.created_at)
    );
    const top = ranked.slice(0, 3);
    const rest = ranked.slice(3).sort((a, b) => +new Date(a.created_at) - +new Date(b.created_at));
    list.splice(0, list.length, ...top, ...rest);
    for (const n of list) if (n.replies?.length) orderLevel(n.replies);
  };
  orderLevel(roots);
  return roots;
}

export async function getQuestion(id: string): Promise<Question | null> {
  const sb = getSupabase();
  if (!sb) return seed.questions.find((q) => q.id === id) ?? null;
  const { data } = await sb.from('questions').select(`${QUESTION_COLS}, answers(${ANSWER_COLS})`).eq('id', id).maybeSingle();
  if (!data) return null;
  const row = data as Question;
  const answers = (row.answers ?? []).filter(notHidden);
  // 回复单独查询（扁平），再按 parent_id 构建任意层级的嵌套树
  const answerIds = answers.map((a) => a.id);
  let flat: AnswerReply[] = [];
  if (answerIds.length) {
    const { data: reps } = await sb
      .from('answer_replies')
      .select(REPLY_COLS)
      .in('answer_id', answerIds)
      .order('created_at', { ascending: true });
    flat = ((reps ?? []) as AnswerReply[]).filter(notHidden);
  }
  return {
    ...row,
    answers: answers.map((a) => ({ ...a, replies: buildReplyTree(flat.filter((r) => r.answer_id === a.id)) })),
  };
}

/* ------------- 「我的」：本人回答/回复所收到的回复与点赞 ------------- */

/** 从扁平回复列表统计每个节点的后代数量（任意层级） */
function descendantCounts(rows: AnswerReply[]): Map<string, number> {
  const children = new Map<string, string[]>();
  for (const r of rows) {
    const pid = r.parent_id ?? '';
    const list = children.get(pid);
    if (list) list.push(r.id);
    else children.set(pid, [r.id]);
  }
  const counts = new Map<string, number>();
  const walk = (id: string): number => {
    const cached = counts.get(id);
    if (cached != null) return cached;
    let n = 0;
    for (const c of children.get(id) ?? []) n += 1 + walk(c);
    counts.set(id, n);
    return n;
  };
  for (const r of rows) walk(r.id);
  return counts;
}

const toReceived = (r: AnswerReply): ReceivedReply => ({
  id: r.id,
  author: r.author,
  body: r.body,
  created_at: r.created_at,
});
const byTimeAsc = (a: { created_at: string }, b: { created_at: string }) =>
  +new Date(a.created_at) - +new Date(b.created_at);

/**
 * 查询「我」的回答与回复所收到的点赞 / 回复。
 * 站点匿名、无账号体系，故只按本机记录的 id 查询（不校验归属）。
 */
export async function getMyActivity(input: {
  answers?: string[];
  replies?: string[];
}): Promise<{ answers: MyAnswerActivity[]; replies: MyReplyActivity[] }> {
  const answerIds = Array.from(new Set((input.answers ?? []).map(String).filter(Boolean)));
  const replyIds = Array.from(new Set((input.replies ?? []).map(String).filter(Boolean)));
  const sb = getSupabase();

  /* ---------- 演示模式：从 seed 里查 ---------- */
  if (!sb) {
    const flat: AnswerReply[] = [];
    const collectFlat = (rs: AnswerReply[]) => {
      for (const r of rs) {
        flat.push(r);
        collectFlat(r.replies ?? []);
      }
    };
    const answerMap = new Map<string, { a: Answer; qtitle: string }>();
    for (const q of seed.questions) {
      for (const a of q.answers ?? []) {
        answerMap.set(a.id, { a, qtitle: q.title });
        collectFlat(a.replies ?? []);
      }
    }
    const counts = descendantCounts(flat);
    const answers = answerIds
      .map((id) => {
        const hit = answerMap.get(id);
        if (!hit) return null;
        const received = flat
          .filter((r) => r.answer_id === id && !r.is_hidden)
          .sort(byTimeAsc)
          .map(toReceived);
        const out: MyAnswerActivity = {
          id,
          question_id: hit.a.question_id,
          question_title: hit.qtitle,
          body: hit.a.body,
          author: hit.a.author,
          created_at: hit.a.created_at,
          vote_count: hit.a.vote_count ?? 0,
          reply_count: received.length,
          received,
        };
        return out;
      })
      .filter((x): x is MyAnswerActivity => x != null);
    const replies = replyIds
      .map((id) => {
        const r = flat.find((x) => x.id === id);
        if (!r) return null;
        const hit = answerMap.get(r.answer_id);
        const received = flat
          .filter((x) => x.answer_id === r.answer_id && !x.is_hidden && x.id !== r.id && isDescendantOf(flat, x.id, r.id))
          .sort(byTimeAsc)
          .map(toReceived);
        const out: MyReplyActivity = {
          id,
          answer_id: r.answer_id,
          question_id: hit?.a.question_id ?? '',
          question_title: hit?.qtitle ?? '',
          body: r.body,
          author: r.author,
          created_at: r.created_at,
          vote_count: r.vote_count ?? 0,
          reply_count: counts.get(r.id) ?? received.length,
          received,
        };
        return out;
      })
      .filter((x): x is MyReplyActivity => x != null);
    return { answers, replies };
  }

  /* ---------- Supabase 模式：查库 ---------- */
  const { data: ansRows } = answerIds.length
    ? await sb
        .from('answers')
        .select('id, question_id, body, author, created_at, vote_count')
        .in('id', answerIds)
    : { data: [] as Answer[] };
  const myAnswers = ((ansRows ?? []) as Answer[]).filter(notHidden);

  const { data: repRows } = replyIds.length
    ? await sb
        .from('answer_replies')
        .select('id, answer_id, body, author, created_at, vote_count')
        .in('id', replyIds)
    : { data: [] as AnswerReply[] };
  const myReplies = ((repRows ?? []) as AnswerReply[]).filter(notHidden);

  // 需要统计后代的回答集合
  const scopeAnswerIds = Array.from(
    new Set([...myAnswers.map((a) => a.id), ...myReplies.map((r) => r.answer_id)].filter(Boolean))
  );
  let flat: AnswerReply[] = [];
  if (scopeAnswerIds.length) {
    const { data: allReps } = await sb
      .from('answer_replies')
      .select(REPLY_COLS)
      .in('answer_id', scopeAnswerIds);
    flat = ((allReps ?? []) as AnswerReply[]).filter(notHidden);
  }
  const counts = descendantCounts(flat);

  // 我的回复所属回答 → 题目
  const replyAnswerIds = Array.from(new Set(myReplies.map((r) => r.answer_id).filter(Boolean)));
  const { data: parentAnsRows } = replyAnswerIds.length
    ? await sb.from('answers').select('id, question_id').in('id', replyAnswerIds)
    : { data: [] as Array<{ id: string; question_id: string }> };
  const ansQuestion = new Map<string, string>();
  for (const a of (parentAnsRows ?? []) as Array<{ id: string; question_id: string }>) {
    ansQuestion.set(a.id, a.question_id);
  }

  // 题目标题
  const qids = Array.from(
    new Set([
      ...myAnswers.map((a) => a.question_id),
      ...myReplies.map((r) => ansQuestion.get(r.answer_id) ?? ''),
    ].filter(Boolean))
  );
  const titleMap = new Map<string, string>();
  if (qids.length) {
    const { data: qs } = await sb.from('questions').select('id, title').in('id', qids);
    for (const q of (qs ?? []) as Array<{ id: string; title: string }>) titleMap.set(q.id, q.title);
  }

  const answers: MyAnswerActivity[] = myAnswers.map((a) => {
    const received = flat
      .filter((r) => r.answer_id === a.id)
      .sort(byTimeAsc)
      .map(toReceived);
    return {
      id: a.id,
      question_id: a.question_id,
      question_title: titleMap.get(a.question_id) ?? '',
      body: a.body,
      author: a.author,
      created_at: a.created_at,
      vote_count: a.vote_count ?? 0,
      reply_count: received.length,
      received,
    };
  });

  const replies: MyReplyActivity[] = myReplies.map((r) => {
    const qid = ansQuestion.get(r.answer_id) ?? '';
    const received = flat
      .filter((x) => x.answer_id === r.answer_id && x.id !== r.id && isDescendantOf(flat, x.id, r.id))
      .sort(byTimeAsc)
      .map(toReceived);
    return {
      id: r.id,
      answer_id: r.answer_id,
      question_id: qid,
      question_title: titleMap.get(qid) ?? '',
      body: r.body,
      author: r.author,
      created_at: r.created_at,
      vote_count: r.vote_count ?? 0,
      reply_count: counts.get(r.id) ?? received.length,
      received,
    };
  });
  return { answers, replies };
}

/** x 是否为 anc 的后代（沿 parent_id 向上查找） */
function isDescendantOf(rows: AnswerReply[], xId: string, ancId: string): boolean {
  const byId = new Map(rows.map((r) => [r.id, r]));
  let cur = byId.get(xId)?.parent_id ?? null;
  let guard = 0;
  while (cur && guard++ < 100) {
    if (cur === ancId) return true;
    cur = byId.get(cur)?.parent_id ?? null;
  }
  return false;
}

/* ------------------------------ 统计 ------------------------------- */

export async function getStats() {
  const [c, e, r, t] = await Promise.all([getCourses(), getEvaluations(), getResources(), getTips()]);
  return { courses: c.length, evaluations: e.length, resources: r.length, tips: t.length };
}

/* ------------------------- 被举报内容（后台） ------------------------ */

export interface ReportedItem {
  source: string;
  id: string;
  title: string;
  excerpt: string;
  report_count: number;
  is_hidden: boolean;
  created_at: string;
}

export async function getReported(): Promise<ReportedItem[]> {
  const sb = getSupabase();
  if (!sb) {
    const out: ReportedItem[] = [];
    for (const ev of seed.evaluations.filter((x) => x.report_count > 0))
      out.push({ source: 'evaluations', id: ev.id, title: '课程评价', excerpt: ev.comment.slice(0, 60), report_count: ev.report_count, is_hidden: ev.is_hidden, created_at: ev.created_at });
    for (const rs of seed.resources.filter((x) => x.report_count > 0))
      out.push({ source: 'resources', id: rs.id, title: rs.title, excerpt: rs.description.slice(0, 60), report_count: rs.report_count, is_hidden: rs.is_hidden, created_at: rs.created_at });
    for (const tp of seed.tips.filter((x) => x.report_count > 0))
      out.push({ source: 'tips', id: tp.id, title: tp.title, excerpt: tp.content.slice(0, 60), report_count: tp.report_count, is_hidden: tp.is_hidden, created_at: tp.created_at });
    for (const gd of seed.guides.filter((x) => x.report_count > 0))
      out.push({ source: 'guides', id: gd.id, title: gd.title, excerpt: (gd.description ?? '').slice(0, 60), report_count: gd.report_count, is_hidden: gd.is_hidden, created_at: gd.created_at });
    return out;
  }
  const tables: Array<[string, string]> = [
    ['evaluations', 'comment'],
    ['resources', 'title'],
    ['tips', 'title'],
    ['guides', 'title'],
  ];
  const out: ReportedItem[] = [];
  for (const [table, excerptKey] of tables) {
    const { data } = await sb
      .from(table)
      .select('id, report_count, is_hidden, created_at, ' + excerptKey)
      .gt('report_count', 0);
    for (const row of (data ?? []) as Array<Record<string, never>>) {
      const r = row as unknown as Record<string, string | number | boolean>;
      out.push({
        source: table,
        id: String(r.id),
        title: table,
        excerpt: String(r[excerptKey] ?? '').slice(0, 80),
        report_count: Number(r.report_count ?? 0),
        is_hidden: Boolean(r.is_hidden),
        created_at: String(r.created_at ?? ''),
      });
    }
  }
  return out;
}
