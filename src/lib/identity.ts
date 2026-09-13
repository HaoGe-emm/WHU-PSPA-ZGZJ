/**
 * 匿名身份 + 内容安全
 *
 * 说明：bad-words 的 `clean()` 依赖英文分词正则，纯中文文本会抛错
 * （splitRegex.exec() === null），因此这里以自研的中英词表过滤为主，
 * 对含拉丁字母的文本额外用 bad-words 做一次检测（失败静默降级）。
 */
import { randomUUID } from 'node:crypto';

/** 生成匿名标识，如「政管同学_2024001」，与用户填写的昵称分开存储 */
export function makeAnonymousId(yearHint?: string): string {
  const y = yearHint ?? String(new Date().getFullYear());
  const n = String(Math.floor(Math.random() * 9000) + 1000);
  return `政管同学_${y}${n}`;
}

export function newId(): string {
  return randomUUID();
}

/** 屏蔽词表（中英）：可按学院实际情况补充 */
export const BLOCKLIST = [
  // 中文
  '傻逼', '煞笔', '脑残', '去死', '智障', '滚蛋', '狗东西', '废物', '垃圾人',
  // 英文
  'fuck', 'shit', 'bitch', 'bastard', 'asshole', 'dick', 'idiot', 'stupid',
];

const hasLatin = (s: string) => /[a-zA-Z]/.test(s);

let enFilter: { isProfane: (s: string) => boolean } | null | undefined;

async function getEnglishFilter() {
  if (enFilter !== undefined) return enFilter;
  try {
    const mod = await import('bad-words');
    // @ts-expect-error bad-words 未提供完整类型
    const FilterCtor = mod.default ?? mod;
    const f = new FilterCtor();
    if (typeof f.isProfane !== 'function') throw new Error('bad API');
    f.isProfane('hello world');
    enFilter = { isProfane: (s: string) => f.isProfane(s) };
  } catch {
    enFilter = null; // 不可用则静默降级
  }
  return enFilter;
}

export interface ModerationResult {
  ok: boolean;
  text: string;
  reason?: string;
}

/** 把命中的屏蔽词替换为等长 * */
export function maskBlocked(text: string): string {
  let out = String(text ?? '');
  for (const w of BLOCKLIST) {
    if (!w) continue;
    const re = new RegExp(w.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'gi');
    out = out.replace(re, '*'.repeat(w.length));
  }
  return out;
}

/**
 * 内容审核：敏感词替换 + 长度校验
 * @param text 原文
 * @param minLength 最小有效长度（0 表示不校验）
 */
export async function moderate(text: string, minLength = 5): Promise<ModerationResult> {
  const raw = String(text ?? '');
  const cleaned = maskBlocked(raw);
  const hitBlocked = cleaned !== raw;

  if (hasLatin(raw)) {
    const f = await getEnglishFilter();
    if (f) {
      try {
        if (f.isProfane(raw)) {
          return { ok: false, text: cleaned, reason: '内容包含不文明用语，请修改后再提交' };
        }
      } catch {
        /* 忽略检测异常 */
      }
    }
  }

  if (hitBlocked) return { ok: false, text: cleaned, reason: '内容包含不文明用语，已自动处理，请修改后再提交' };
  if (minLength > 0 && cleaned.replace(/\s/g, '').length < minLength) {
    return { ok: false, text: cleaned, reason: `内容太短啦，请至少写 ${minLength} 个字` };
  }
  return { ok: true, text: cleaned };
}

export function escapeHtml(s: string): string {
  return String(s ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}
