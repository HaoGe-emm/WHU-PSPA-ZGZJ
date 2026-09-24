/**
 * 内容归属与编辑权限（服务端）
 *
 * 权限规则：
 * 1. 提交时浏览器生成随机令牌，随内容写入 owner_token，并保存在本机 localStorage；
 * 2. 修改 / 删除时携带令牌，服务端比对一致才放行（同浏览器 = 本人）；
 * 3. 管理员（HTTP Basic Auth，见 lib/auth.ts）可修改 / 删除任何内容；
 * 4. 列表查询一律不返回 owner_token（见 lib/data.ts 的显式字段列表），
 *    因此他人无法从页面或接口里窃取别人的编辑凭证。
 */
import { randomBytes, timingSafeEqual } from 'node:crypto';
import { getSupabase, getAuthUserId } from './supabase';
import { isAdmin } from './auth';
import { TIP_CATEGORIES, GUIDE_CATEGORIES, GUIDE_SUB_CATEGORIES } from './types';
import { moderate } from './identity';

export const OWNER_TABLES = ['evaluations', 'resources', 'tips', 'guides', 'questions', 'answers', 'answer_replies'] as const;
export type OwnerTable = (typeof OWNER_TABLES)[number];

export function isOwnerTable(t: unknown): t is OwnerTable {
  return typeof t === 'string' && (OWNER_TABLES as readonly string[]).includes(t);
}

/** 本人可修改的字段白名单（防止借修改接口篡改 report_count / is_hidden 等） */
export const EDITABLE_FIELDS: Record<OwnerTable, string[]> = {
  evaluations: ['teacher_id', 'teacher_name', 'student_grade', 'assessment', 'workload', 'comment', 'advice', 'course_category'],
  resources: ['title', 'type', 'description', 'file_url', 'extract_code', 'uploader_name', 'uploader_contact'],
  tips: ['category', 'title', 'content', 'location', 'user_submitted'],
  guides: ['category', 'subcategory', 'title', 'description', 'file_url', 'extract_code', 'uploader_name', 'uploader_contact'],
  questions: ['title', 'body', 'grade', 'author'],
  answers: ['body', 'author'],
  answer_replies: ['body', 'author'],
};

/** 仅管理员可改的字段（隐藏 / 恢复 / 认证） */
const ADMIN_ONLY_FIELDS: Record<OwnerTable, string[]> = {
  evaluations: ['is_hidden', 'deleted_at'],
  resources: ['is_hidden', 'deleted_at', 'is_verified'],
  tips: ['is_hidden', 'deleted_at'],
  guides: ['is_hidden', 'deleted_at'],
  questions: ['is_hidden', 'deleted_at'],
  answers: ['is_hidden', 'deleted_at'],
  answer_replies: ['is_hidden', 'deleted_at'],
};

/** 移除响应体里的 owner_token（演示模式下返回的是本地构造对象，也要去掉） */
export function withoutToken<T extends Record<string, unknown>>(row: T): T {
  const out = { ...(row as Record<string, unknown>) };
  delete out.owner_token;
  return out as T;
}

/** 生成匿名编辑令牌（32 位 URL 安全字符） */
export function makeOwnerToken(): string {
  return randomBytes(24).toString('base64url');
}

/** 令牌格式校验（只做格式校验，真正比对在 authorize 里做） */
export function isValidToken(v: unknown): v is string {
  return typeof v === 'string' && /^[A-Za-z0-9_-]{20,64}$/.test(v);
}

function safeEqual(a: string, b: string): boolean {
  const ab = Buffer.from(a, 'utf8');
  const bb = Buffer.from(b, 'utf8');
  if (ab.length !== bb.length) return false;
  return timingSafeEqual(ab, bb);
}

/* ------------------------------ 鉴权 ------------------------------ */

export type AuthorizeResult =
  | { ok: true; asAdmin: boolean; demo: boolean }
  | { ok: false; status: number; error: string };

/**
 * 校验「能否改动这条内容」。
 * 演示模式（未配置数据库）下内容只存在浏览器本地，服务端放行由前端本地处理。
 */
export async function authorize(
  request: Request,
  table: string,
  id: string,
  token?: string | null
): Promise<AuthorizeResult> {
  if (!isOwnerTable(table)) return { ok: false, status: 400, error: '不支持的内容类型' };
  if (!id) return { ok: false, status: 400, error: '缺少内容 ID' };

  const admin = isAdmin(request);

  const sb = getSupabase();
  if (!sb) {
    // 演示模式：内容只存在浏览器本地，服务端无法比对库内令牌，
    // 但仍要求请求携带合法格式的令牌，保持与正式环境一致的权限语义。
    if (!admin && !isValidToken(token)) {
      return { ok: false, status: 401, error: '缺少编辑凭证：只有提交者本人（同一浏览器）或管理员可以修改' };
    }
    return { ok: true, asAdmin: admin, demo: true };
  }

  if (admin) return { ok: true, asAdmin: true, demo: false };

  // 登录账号归属：请求带上 JWT，服务端校验 user id 是否等于内容记录的 user_id
  const userId = await getAuthUserId(request);

  const { data, error } = await sb.from(table).select('id, owner_token, user_id').eq('id', id).maybeSingle();
  if (error) return { ok: false, status: 500, error: error.message };
  if (!data) return { ok: false, status: 404, error: '内容不存在或已被删除' };

  const row = data as { id: string; owner_token: string | null; user_id: string | null };
  const tokenOk = isValidToken(token) && !!row.owner_token && safeEqual(row.owner_token, token);
  const userOk = !!userId && !!row.user_id && row.user_id === userId;

  if (tokenOk || userOk) return { ok: true, asAdmin: false, demo: false };

  if (!userId && !isValidToken(token)) {
    return { ok: false, status: 401, error: '缺少编辑凭证：只有提交者本人（同一浏览器或登录账号）或管理员可以修改' };
  }
  return { ok: false, status: 403, error: '这不是你提交的内容，只有本人或管理员可以修改' };
}

/* --------------------------- 字段清洗与校验 --------------------------- */

export interface SanitizeResult {
  ok: boolean;
  error?: string;
  patch: Record<string, unknown>;
}

const str = (v: unknown, max: number) => String(v ?? '').trim().slice(0, max);

function clampInt(v: unknown, min: number, max: number): number | null {
  if (v == null || String(v).trim() === '') return null;
  const n = Number(v);
  if (!Number.isFinite(n)) return null;
  const r = Math.round(n);
  return r >= min && r <= max ? r : null;
}

/**
 * 按表白名单过滤 + 类型收敛 + 敏感词过滤。
 * 只返回允许写入的字段，杜绝越权改 report_count / created_at 等。
 */
export async function sanitizePatch(
  table: OwnerTable,
  raw: Record<string, unknown>,
  asAdmin: boolean
): Promise<SanitizeResult> {
  const allow = new Set(EDITABLE_FIELDS[table]);
  if (asAdmin) for (const f of ADMIN_ONLY_FIELDS[table]) allow.add(f);

  const picked: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(raw)) {
    if (allow.has(k)) picked[k] = v;
  }
  if (Object.keys(picked).length === 0) return { ok: false, error: '没有可修改的内容', patch: {} };

  const out: Record<string, unknown> = {};

  if (table === 'evaluations') {
    if ('teacher_id' in picked) out.teacher_id = str(picked.teacher_id, 60) || null;
    if ('teacher_name' in picked) out.teacher_name = str(picked.teacher_name, 50) || null;
    if ('student_grade' in picked) {
      // 成绩为必填项（0-100），不允许改空
      const g = clampInt(picked.student_grade, 0, 100);
      if (g == null) return { ok: false, error: '请填写你的成绩（百分制 0-100）', patch: {} };
      out.student_grade = g;
    }
    if ('assessment' in picked) out.assessment = str(picked.assessment, 500);
    if ('course_category' in picked) {
      const cat = str(picked.course_category, 50);
      if (!cat) return { ok: false, error: '请选择课程类型', patch: {} };
      out.course_category = cat;
    }
    if ('advice' in picked) {
      const a = str(picked.advice, 2000);
      if (a) {
        const ma = await moderate(a, 0);
        if (!ma.ok) return { ok: false, error: '学习建议：' + ma.reason, patch: {} };
        out.advice = ma.text;
      } else {
        out.advice = '';
      }
    }
    if ('workload' in picked) {
      const w = clampInt(picked.workload, 1, 5);
      if (!w) return { ok: false, error: '任务量需要在 1-5 之间', patch: {} };
      out.workload = w;
    }
    if ('comment' in picked) {
      const c = str(picked.comment, 4000);
      // 与提交一致：总体评价不限最少字数，仅做敏感词过滤
      const mc = await moderate(c, 0);
      if (!mc.ok) return { ok: false, error: mc.reason, patch: {} };
      out.comment = mc.text;
    }
  }

  if (table === 'resources') {
    if ('title' in picked) {
      const t = str(picked.title, 200);
      const mt = await moderate(t, 2);
      if (!mt.ok) return { ok: false, error: mt.reason, patch: {} };
      out.title = mt.text;
    }
    if ('type' in picked) out.type = str(picked.type, 20);
    if ('description' in picked) {
      const d = str(picked.description, 2000);
      if (d) {
        const md = await moderate(d, 0);
        if (!md.ok) return { ok: false, error: md.reason, patch: {} };
        out.description = md.text;
      } else {
        out.description = '';
      }
    }
    if ('file_url' in picked) out.file_url = str(picked.file_url, 500);
    if ('extract_code' in picked) out.extract_code = str(picked.extract_code, 20);
    if ('uploader_name' in picked) out.uploader_name = str(picked.uploader_name, 50) || '匿名同学';
    if ('uploader_contact' in picked) out.uploader_contact = str(picked.uploader_contact, 100);
  }

  if (table === 'tips') {
    const title = 'title' in picked ? str(picked.title, 200) : null;
    const content = 'content' in picked ? str(picked.content, 2000) : null;
    if (title !== null) {
      if (title.length < 2) return { ok: false, error: '标题至少 2 个字', patch: {} };
      out.title = title;
    }
    if (content !== null) out.content = content;
    if (title !== null || content !== null) {
      const m = await moderate(`${title ?? ''} ${content ?? ''}`.trim(), 2);
      if (!m.ok) return { ok: false, error: m.reason, patch: {} };
    }
    if ('category' in picked) {
      const c = str(picked.category, 30);
      if (c && !(TIP_CATEGORIES as readonly string[]).includes(c)) {
        return { ok: false, error: '分类不合法', patch: {} };
      }
      out.category = c;
    }
    if ('location' in picked) out.location = str(picked.location, 200);
    if ('user_submitted' in picked) out.user_submitted = str(picked.user_submitted, 50) || '匿名同学';
  }

  if (table === 'guides') {
    let cat = '';
    if ('category' in picked) {
      cat = str(picked.category, 20);
      if (!(GUIDE_CATEGORIES as readonly string[]).includes(cat)) {
        return { ok: false, error: '分类不合法', patch: {} };
      }
      out.category = cat;
    }
    if ('subcategory' in picked) {
      const sub = str(picked.subcategory, 30);
      if (cat && cat !== '升学' && sub) return { ok: false, error: '只有「升学」需要选择子分类', patch: {} };
      if (sub && !(GUIDE_SUB_CATEGORIES as readonly string[]).includes(sub)) {
        return { ok: false, error: '升学子分类不合法', patch: {} };
      }
      out.subcategory = sub || null;
    }
    if ('title' in picked) {
      const t = str(picked.title, 200);
      if (t.length < 2) return { ok: false, error: '标题至少 2 个字', patch: {} };
      const mt = await moderate(t, 2);
      if (!mt.ok) return { ok: false, error: mt.reason, patch: {} };
      out.title = mt.text;
    }
    if ('description' in picked) {
      const d = str(picked.description, 2000);
      if (d) {
        const md = await moderate(d, 0);
        if (!md.ok) return { ok: false, error: md.reason, patch: {} };
        out.description = md.text;
      } else {
        out.description = '';
      }
    }
    if ('file_url' in picked) out.file_url = str(picked.file_url, 500);
    if ('extract_code' in picked) out.extract_code = str(picked.extract_code, 20);
    if ('uploader_name' in picked) out.uploader_name = str(picked.uploader_name, 50) || '匿名同学';
    if ('uploader_contact' in picked) out.uploader_contact = str(picked.uploader_contact, 100);
  }

  if (table === 'questions') {
    if ('title' in picked) {
      const t = str(picked.title, 200);
      if (t.length < 4) return { ok: false, error: '标题至少 4 个字', patch: {} };
      const mt = await moderate(t, 4);
      if (!mt.ok) return { ok: false, error: mt.reason, patch: {} };
      out.title = mt.text;
    }
    if ('body' in picked) {
      const b = str(picked.body, 4000);
      if (b) {
        const mb = await moderate(b, 0);
        if (!mb.ok) return { ok: false, error: mb.reason, patch: {} };
        out.body = mb.text;
      } else {
        out.body = '';
      }
    }
    if ('grade' in picked) out.grade = str(picked.grade, 20) || '不限';
    if ('author' in picked) out.author = str(picked.author, 50) || '匿名同学';
  }

  if (table === 'answers') {
    if ('body' in picked) {
      const b = str(picked.body, 4000);
      const mb = await moderate(b, 5);
      if (!mb.ok) return { ok: false, error: mb.reason, patch: {} };
      out.body = mb.text;
    }
    if ('author' in picked) out.author = str(picked.author, 50) || '匿名学姐学哥';
  }

  if (table === 'answer_replies') {
    if ('body' in picked) {
      const b = str(picked.body, 4000);
      const mb = await moderate(b, 2);
      if (!mb.ok) return { ok: false, error: mb.reason, patch: {} };
      out.body = mb.text;
    }
    if ('author' in picked) out.author = str(picked.author, 50) || '匿名学姐学哥';
  }

  if (asAdmin) {
    if ('is_hidden' in picked) out.is_hidden = Boolean(picked.is_hidden);
    if ('deleted_at' in picked) out.deleted_at = picked.deleted_at ? new Date(String(picked.deleted_at)).toISOString() : null;
    if (table === 'resources' && 'is_verified' in picked) out.is_verified = Boolean(picked.is_verified);
  }

  return { ok: true, patch: out };
}

/* ------------------------------ 写入 ------------------------------ */

export interface WriteResult {
  ok: boolean;
  demo?: boolean;
  error?: string;
  item?: Record<string, unknown> | null;
}

/** 应用修改（写 edited_at，便于后台审计） */
export async function updateOwned(
  table: OwnerTable,
  id: string,
  patch: Record<string, unknown>
): Promise<WriteResult> {
  const sb = getSupabase();
  if (!sb) return { ok: true, demo: true, item: { id, ...patch } };
  const { data, error } = await sb
    .from(table)
    .update({ ...patch, edited_at: new Date().toISOString() })
    .eq('id', id)
    .select()
    .maybeSingle();
  if (error) return { ok: false, error: error.message };
  const { owner_token: _drop, ...safe } = (data ?? {}) as Record<string, unknown>;
  return { ok: true, item: safe };
}

/**
 * 软删除：不物理删除，置 is_hidden + deleted_at，
 * 保留被举报内容的审计痕迹，管理员可在后台恢复。
 */
export async function softDeleteOwned(table: OwnerTable, id: string): Promise<WriteResult> {
  const sb = getSupabase();
  if (!sb) return { ok: true, demo: true, item: { id, is_hidden: true } };
  const { data, error } = await sb
    .from(table)
    .update({ is_hidden: true, deleted_at: new Date().toISOString() })
    .eq('id', id)
    .select('id')
    .maybeSingle();
  if (error) return { ok: false, error: error.message };
  if (!data) return { ok: false, error: '内容不存在' };
  return { ok: true, item: { id } };
}
