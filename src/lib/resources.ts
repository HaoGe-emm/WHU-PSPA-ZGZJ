/**
 * 资源上传 / 读取的统一入口
 * - ≤5MB：上传至 Cloudflare R2
 * - >5MB：拒绝并要求填写网盘链接 + 提取码
 */
import { getSupabase } from './supabase';
import { uploadToR2 } from './r2';
import { env, hasR2, MAX_UPLOAD_BYTES } from './env';
import { moderate, newId } from './identity';
import { isValidToken, withoutToken } from './owner';
import type { Resource } from './types';

export const RESOURCE_TYPES = ['课件', '笔记', '教材', '作业模板', '复习建议', '试卷及习题'] as const;

/** 网盘链接必须有提取码 */
export function validateDriveLink(url: string, code: string): { ok: boolean; error?: string } {
  const u = url.trim();
  if (!/^https?:\/\//i.test(u)) return { ok: false, error: '请填写完整的链接（需以 http/https 开头）' };
  const isDrive = /(pan\.baidu|yun\.baidu|quark|aliyundrive|weiyun|lanzou|123pan|tianyi|uc\.cn)/i.test(u);
  if (isDrive && !code.trim()) return { ok: false, error: '网盘链接必须填写提取码' };
  return { ok: true };
}

export interface CreateResourceInput {
  course_id?: string | null;
  title: string;
  type: string;
  description: string;
  uploader_name: string;
  uploader_contact?: string;
  file?: File | null;
  link?: string;
  extract_code?: string;
  links?: { url: string; code?: string }[]; // 多对网盘链接+提取码（按顺序一一对应）
  owner_token?: string; // 匿名编辑令牌（浏览器生成，本人凭此修改/删除）
  user_id?: string | null; // 注册用户 id（登录后提交的内容绑定账号）
}

export interface CreateResult {
  ok: boolean;
  demo?: boolean;
  error?: string;
  item?: Resource;
  notice?: string;
}

export async function createResource(input: CreateResourceInput): Promise<CreateResult> {
  const title = String(input.title ?? '').trim();
  const desc = String(input.description ?? '').trim();
  if (title.length < 2) return { ok: false, error: '标题至少 2 个字' };

  const mt = await moderate(title, 2);
  if (!mt.ok) return { ok: false, error: mt.reason };
  if (desc) {
    const md = await moderate(desc, 0);
    if (!md.ok) return { ok: false, error: md.reason };
  }

  let fileUrl = '';
  let extractCode = String(input.extract_code ?? '').trim();
  let fileSize = 0;
  let notice: string | undefined;
  let links: { url: string; code?: string }[] | null = null;

  if (input.file && input.file.size > 0) {
    if (input.file.size > MAX_UPLOAD_BYTES) {
      return {
        ok: false,
        error: `文件超过 ${Math.floor(MAX_UPLOAD_BYTES / 1024 / 1024)}MB：${env.cloudDrivePrompt}`,
        notice: 'switch-to-link',
      };
    }
    if (!hasR2()) {
      // 演示模式：不落盘，仅记录文件名
      fileUrl = `demo://local/${input.file.name}`;
      fileSize = input.file.size;
      notice = '未配置 R2，演示模式下仅记录文件信息（不会真正保存文件）';
    } else {
      try {
        const up = await uploadToR2(input.file);
        if (!up) return { ok: false, error: '文件存储未配置，请改用网盘链接' };
        fileUrl = up.url;
        fileSize = input.file.size;
      } catch (err) {
        return { ok: false, error: (err as Error).message };
      }
    }
  } else {
    // 网盘链接：支持多对（links 数组，按顺序一一对应），兼容单对（link/extract_code）
    const pairs: { url: string; code: string }[] = [];
    if (Array.isArray(input.links)) {
      for (const p of input.links) {
        const u = String(p?.url ?? '').trim();
        if (u) pairs.push({ url: u, code: String(p?.code ?? '').trim() });
      }
    }
    if (pairs.length === 0 && input.link) {
      pairs.push({ url: String(input.link).trim(), code: extractCode });
    }
    if (pairs.length === 0) {
      return { ok: false, error: '请上传文件或填写网盘链接' };
    }
    for (const p of pairs) {
      const v = validateDriveLink(p.url, p.code);
      if (!v.ok) return { ok: false, error: v.error };
    }
    fileUrl = pairs[0].url;
    extractCode = pairs[0].code;
    links = pairs;
  }

  const item: Resource = {
    id: newId(),
    course_id: input.course_id || null,
    title: mt.text || title,
    type: (RESOURCE_TYPES as readonly string[]).includes(input.type) ? (input.type as Resource['type']) : '笔记',
    file_url: fileUrl,
    extract_code: extractCode,
    links,
    file_size: fileSize,
    uploader_name: String(input.uploader_name ?? '匿名同学').trim().slice(0, 50) || '匿名同学',
    uploader_contact: String(input.uploader_contact ?? '').trim().slice(0, 100),
    description: desc,
    is_verified: false,
    report_count: 0,
    is_hidden: false,
    created_at: new Date().toISOString(),
    user_id: input.user_id ?? null,
    owner_token: isValidToken(input.owner_token) ? input.owner_token : null,
  };

  const sb = getSupabase();
  if (!sb) return { ok: true, demo: true, item: withoutToken(item as unknown as Record<string, unknown>) as unknown as Resource, notice: notice ?? '演示模式：资源仅保存在本地浏览器' };
  const { data, error } = await sb.from('resources').insert(item).select().maybeSingle();
  if (error) return { ok: false, error: error.message };
  const safe = { ...(((data as Resource) ?? item) as Resource) };
  delete safe.owner_token; // 令牌不回传前端
  return { ok: true, demo: false, item: safe, notice };
}
