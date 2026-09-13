/**
 * 从 src/data/seed.ts 生成 supabase/seed.sql
 * 用法：node --experimental-strip-types scripts/gen-seed.mjs
 */
import { writeFileSync } from 'node:fs';
import { courses, teachers, courseTeachers, evaluations, resources, tips, questions } from '../src/data/seed.ts';

const esc = (v) => {
  if (v === null || v === undefined) return 'null';
  if (typeof v === 'number') return String(v);
  if (typeof v === 'boolean') return v ? 'true' : 'false';
  return `'${String(v).replace(/'/g, "''")}'`;
};

const insert = (table, cols, rows) =>
  rows.length
    ? `INSERT INTO public.${table} (${cols.join(', ')}) VALUES\n${rows
        .map((r) => `  (${r.map(esc).join(', ')})`)
        .join(',\n')}\nON CONFLICT (id) DO NOTHING;\n`
    : `-- ${table}: 无数据\n`;

let sql = `-- 由 scripts/gen-seed.mjs 自动生成，请勿手工编辑\n-- 冷启动示例数据（教师姓名等为占位示例，请替换为真实名单）\n\nBEGIN;\n\n`;

sql += insert('teachers', ['id', 'name', 'title', 'department', 'research', 'email', 'intro'], teachers.map((t) => [t.id, t.name, t.title, t.department, t.research, t.email, t.intro]));

sql += '\n';
sql += insert(
  'courses',
  ['id', 'code', 'name', 'credit', 'category', 'grade', 'syllabus', 'assessment', 'textbook'],
  courses.map((c) => [c.id, c.code, c.name, c.credit, c.category, c.grade, c.syllabus, c.assessment, c.textbook])
);

sql += '\n';
if (courseTeachers.length) {
  sql += `INSERT INTO public.course_teachers (course_id, teacher_id, semester) VALUES\n`;
  sql += courseTeachers.map((ct) => `  (${esc(ct.course_id)}, ${esc(ct.teacher_id)}, ${esc(ct.semester)})`).join(',\n');
  sql += '\nON CONFLICT DO NOTHING;\n';
}

sql += '\n';
sql += insert(
  'evaluations',
  ['id', 'course_id', 'teacher_id', 'teacher_name', 'user_identity', 'score_grading', 'score_workload', 'score_teaching', 'comment', 'is_anonymous', 'created_at', 'report_count', 'is_hidden'],
  evaluations.map((e) => [e.id, e.course_id, e.teacher_id, e.teacher_name ?? null, e.user_identity, e.score_grading, e.score_workload, e.score_teaching, e.comment, e.is_anonymous, e.created_at, e.report_count, e.is_hidden])
);

sql += '\n';
sql += insert(
  'resources',
  ['id', 'course_id', 'title', 'type', 'file_url', 'extract_code', 'file_size', 'uploader_name', 'uploader_contact', 'description', 'is_verified', 'report_count', 'is_hidden', 'created_at'],
  resources.map((r) => [r.id, r.course_id, r.title, r.type, r.file_url, r.extract_code, r.file_size, r.uploader_name, r.uploader_contact, r.description, r.is_verified, r.report_count, r.is_hidden, r.created_at])
);

sql += '\n';
sql += insert(
  'tips',
  ['id', 'category', 'title', 'content', 'location', 'user_submitted', 'vote_count', 'report_count', 'is_hidden', 'created_at'],
  tips.map((t) => [t.id, t.category, t.title, t.content, t.location, t.user_submitted, t.vote_count, t.report_count, t.is_hidden, t.created_at])
);

sql += '\n';
sql += insert(
  'questions',
  ['id', 'title', 'body', 'grade', 'author', 'created_at', 'is_hidden', 'report_count'],
  questions.map((q) => [q.id, q.title, q.body, q.grade, q.author, q.created_at, q.is_hidden, q.report_count])
);

const answers = questions.flatMap((q) => q.answers ?? []);
sql += '\n';
sql += insert(
  'answers',
  ['id', 'question_id', 'body', 'author', 'created_at', 'is_hidden', 'report_count'],
  answers.map((a) => [a.id, a.question_id, a.body, a.author, a.created_at, a.is_hidden, a.report_count])
);

sql += '\nCOMMIT;\n';

writeFileSync(new URL('../supabase/seed.sql', import.meta.url), sql, 'utf8');
console.log('已生成 supabase/seed.sql');
