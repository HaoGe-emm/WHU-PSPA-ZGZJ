/**
 * 匿名编辑令牌 · 浏览器端
 *
 * 流程：
 * 1. 提交内容前用 newOwnerToken() 生成随机令牌，随提交请求一起发送（存进 owner_token 列）；
 * 2. 提交成功后 saveOwnerToken() 把令牌写进本机 localStorage；
 * 3. 之后凡是本机有令牌的内容，页面会自动出现「编辑 / 删除」；
 * 4. 修改 / 删除走 /api/mine，服务端比对令牌；管理员（Basic Auth）无需令牌。
 *
 * 注意：令牌只存在提交者的浏览器里，服务端列表查询也不会返回它，
 * 所以其他人既拿不到也改不了别人的内容。
 */

import { TIP_CATEGORIES, GUIDE_CATEGORIES, GUIDE_SUB_CATEGORIES } from './types';
import { getCurrentUser, getSessionToken } from './auth-client';

export type OwnerTable = 'evaluations' | 'resources' | 'tips' | 'guides' | 'questions' | 'answers';

export interface OwnerField {
  key: string;
  label: string;
  type: 'text' | 'textarea' | 'number' | 'select';
  options?: string[];
  rows?: number;
  required?: boolean;
  min?: number;
  max?: number;
  maxlength?: number;
  placeholder?: string;
}

/** 每种内容允许编辑的字段（与服务端 owner.ts 的白名单保持一致） */
export const EDIT_SCHEMA: Record<OwnerTable, OwnerField[]> = {
  evaluations: [
    { key: 'comment', label: '总体评价', type: 'textarea', rows: 4, required: true, maxlength: 4000 },
    { key: 'advice', label: '学习建议 / 复习经验（选填）', type: 'textarea', rows: 3, maxlength: 2000 },
    { key: 'assessment', label: '考核方式及任务类型', type: 'text', maxlength: 500 },
    { key: 'workload', label: '任务量（1-5，5=最多）', type: 'number', min: 1, max: 5, required: true },
    { key: 'student_grade', label: '你的成绩（0-100，必填）', type: 'number', min: 0, max: 100, required: true },
    { key: 'course_category', label: '课程类型', type: 'select', options: ['通识必修课', '通识选修课', '公共基础课', '专业必修课', '专业选修课', '跨学院专业课'], required: true },
  ],
  resources: [
    { key: 'title', label: '标题', type: 'text', required: true, maxlength: 200 },
    {
      key: 'type',
      label: '类型',
      type: 'select',
      options: ['课件', '笔记', '教材', '作业模板', '复习建议', '试卷及习题'],
    },
    { key: 'description', label: '资源说明', type: 'textarea', rows: 3, maxlength: 2000 },
    { key: 'file_url', label: '文件 / 网盘链接', type: 'text', maxlength: 500 },
    { key: 'extract_code', label: '提取码', type: 'text', maxlength: 20 },
    { key: 'uploader_name', label: '分享者昵称', type: 'text', maxlength: 50 },
    { key: 'uploader_contact', label: '联系方式（选填）', type: 'text', maxlength: 100 },
  ],
  tips: [
    { key: 'title', label: '标题', type: 'text', required: true, maxlength: 200 },
    { key: 'category', label: '分类', type: 'select', options: [...TIP_CATEGORIES] },
    { key: 'content', label: '具体内容', type: 'textarea', rows: 4, maxlength: 2000 },
    { key: 'location', label: '位置', type: 'text', maxlength: 200 },
    { key: 'user_submitted', label: '署名', type: 'text', maxlength: 50 },
  ],
  guides: [
    { key: 'category', label: '分类', type: 'select', options: [...GUIDE_CATEGORIES], required: true },
    { key: 'subcategory', label: '子分类（仅「升学」需要选择）', type: 'select', options: ['', ...GUIDE_SUB_CATEGORIES] },
    { key: 'title', label: '标题', type: 'text', required: true, maxlength: 200 },
    { key: 'description', label: '简介', type: 'textarea', rows: 3, maxlength: 2000 },
    { key: 'file_url', label: '文件 / 网盘链接', type: 'text', maxlength: 500 },
    { key: 'extract_code', label: '提取码', type: 'text', maxlength: 20 },
    { key: 'uploader_name', label: '分享者昵称', type: 'text', maxlength: 50 },
    { key: 'uploader_contact', label: '联系方式（选填）', type: 'text', maxlength: 100 },
  ],
  questions: [
    { key: 'title', label: '标题', type: 'text', required: true, maxlength: 200 },
    { key: 'body', label: '详细描述', type: 'textarea', rows: 5, maxlength: 4000 },
    { key: 'grade', label: '年级分类', type: 'select', options: ['大一', '大二', '大三', '大四', '研究生'] },
    { key: 'author', label: '昵称', type: 'text', maxlength: 50 },
  ],
  answers: [
    { key: 'body', label: '回答内容', type: 'textarea', rows: 5, required: true, maxlength: 4000 },
    { key: 'author', label: '署名', type: 'text', maxlength: 50 },
  ],
};

/* ------------------------------ 令牌存取 ------------------------------ */

const ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

/** 生成 32 位随机令牌（浏览器环境，不依赖 node:crypto） */
export function newOwnerToken(): string {
  const buf = new Uint8Array(24);
  if (globalThis.crypto?.getRandomValues) {
    globalThis.crypto.getRandomValues(buf);
  } else {
    for (let i = 0; i < buf.length; i++) buf[i] = Math.floor(Math.random() * 256);
  }
  let out = '';
  for (const b of buf) out += ALPHABET[b % ALPHABET.length];
  return out;
}

export function tokenKey(table: string, id: string): string {
  return `zg.token.${table}.${id}`;
}

export function saveOwnerToken(table: string, id: string, token: string): void {
  try {
    localStorage.setItem(tokenKey(table, id), token);
  } catch {
    /* 隐私模式下可能不可写，忽略 */
  }
}

export function getOwnerToken(table: string, id: string): string | null {
  try {
    return localStorage.getItem(tokenKey(table, id));
  } catch {
    return null;
  }
}

export function dropOwnerToken(table: string, id: string): void {
  try {
    localStorage.removeItem(tokenKey(table, id));
  } catch {
    /* 忽略 */
  }
}

/** 管理员模式标记：在管理后台登录成功后写入，之后全站可直接改动内容 */
export function isAdminMode(): boolean {
  try {
    return localStorage.getItem('zg.admin') === '1';
  } catch {
    return false;
  }
}

export function setAdminMode(on: boolean): void {
  try {
    if (on) localStorage.setItem('zg.admin', '1');
    else localStorage.removeItem('zg.admin');
  } catch {
    /* 忽略 */
  }
}

/* ------------------------------ 接口调用 ------------------------------ */

export interface MineResult {
  ok: boolean;
  error?: string;
  demo?: boolean;
  asAdmin?: boolean;
}

function localKeyFor(table: string, info: Record<string, unknown> = {}): string | null {
  if (table === 'evaluations') return `zg.evals.${String(info.course_id ?? '')}`;
  if (table === 'resources') return 'zg.resources';
  if (table === 'tips') return 'zg.tips';
  if (table === 'guides') return 'zg.guides';
  if (table === 'questions') return 'zg.questions';
  return null;
}

/** 演示模式下内容只存在 localStorage，服务端改不了，这里同步改本地副本 */
function patchLocal(table: string, id: string, patch: Record<string, unknown>, info: Record<string, unknown>) {
  const key = localKeyFor(table, info);
  if (!key) return;
  try {
    const arr = JSON.parse(localStorage.getItem(key) || '[]');
    if (!Array.isArray(arr)) return;
    const idx = arr.findIndex((x: Record<string, unknown>) => String(x?.id) === id);
    if (idx >= 0) {
      arr[idx] = { ...arr[idx], ...patch };
      localStorage.setItem(key, JSON.stringify(arr));
    }
  } catch {
    /* 忽略 */
  }
}

function removeLocal(table: string, id: string, info: Record<string, unknown>) {
  const key = localKeyFor(table, info);
  if (!key) return;
  try {
    const arr = JSON.parse(localStorage.getItem(key) || '[]');
    if (!Array.isArray(arr)) return;
    localStorage.setItem(
      key,
      JSON.stringify(arr.filter((x: Record<string, unknown>) => String(x?.id) !== id))
    );
  } catch {
    /* 忽略 */
  }
}

async function callMine(
  method: 'PUT' | 'DELETE',
  table: string,
  id: string,
  patch?: Record<string, unknown>
): Promise<MineResult> {
  const body: Record<string, unknown> = { table, id, token: getOwnerToken(table, id) ?? undefined };
  if (patch) body.patch = patch;
  const headers: Record<string, string> = { 'Content-Type': 'application/json' };
  const token = await getSessionToken().catch(() => null);
  if (token) headers['Authorization'] = `Bearer ${token}`;
  const res = await fetch('/api/mine', {
    method,
    credentials: 'include',
    headers,
    body: JSON.stringify(body),
  });
  const text = await res.text();
  let json: MineResult = { ok: false };
  try {
    json = JSON.parse(text) as MineResult;
  } catch {
    json = { ok: false, error: `服务端返回异常（${res.status}）` };
  }
  if (!json.ok && res.status === 401) json.error = json.error || '需要管理员身份认证';
  return json;
}

export async function requestEdit(
  table: OwnerTable,
  id: string,
  patch: Record<string, unknown>,
  info: Record<string, unknown> = {}
): Promise<MineResult> {
  const r = await callMine('PUT', table, id, patch);
  if (r.ok && r.demo) patchLocal(table, id, patch, info);
  return r;
}

export async function requestDelete(
  table: OwnerTable,
  id: string,
  info: Record<string, unknown> = {}
): Promise<MineResult> {
  const r = await callMine('DELETE', table, id);
  if (r.ok) {
    removeLocal(table, id, info);
    dropOwnerToken(table, id);
  }
  return r;
}

/* ------------------------------- 界面 ------------------------------- */

interface OwnerInfo {
  table: OwnerTable;
  id: string;
  fields?: Record<string, unknown>;
  course_id?: string;
  user_id?: string | null;
}

let modalEl: HTMLDivElement | null = null;

function ensureModal(): HTMLDivElement {
  if (modalEl) return modalEl;
  const wrap = document.createElement('div');
  wrap.id = 'zg-owner-modal';
  wrap.className = 'fixed inset-0 z-[60] hidden items-center justify-center bg-black/50 p-4';
  wrap.innerHTML = `
    <div class="w-full max-w-lg max-h-[85vh] overflow-auto rounded-xl bg-white p-5 shadow-xl">
      <h3 class="mb-1 text-lg font-semibold text-slate-900" data-role="title">编辑我的内容</h3>
      <p class="muted mb-3 text-xs" data-role="hint"></p>
      <form data-role="form" class="space-y-3"></form>
      <p class="mt-2 text-sm" data-role="msg"></p>
      <div class="mt-4 flex gap-2">
        <button type="button" class="btn-ghost flex-1" data-role="cancel">取消</button>
        <button type="button" class="btn-primary flex-1" data-role="save">保存修改</button>
      </div>
    </div>`;
  document.body.appendChild(wrap);
  wrap.addEventListener('click', (e) => {
    if (e.target === wrap) closeModal();
  });
  modalEl = wrap;
  return wrap;
}

function closeModal() {
  const m = ensureModal();
  m.classList.add('hidden');
  m.classList.remove('flex');
}

function buildField(f: OwnerField, value: unknown): HTMLElement {
  const box = document.createElement('div');
  const label = document.createElement('label');
  label.className = 'label';
  label.textContent = f.label + (f.required ? '（必填）' : '');
  box.appendChild(label);

  let input: HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement;
  if (f.type === 'textarea') {
    input = document.createElement('textarea');
    (input as HTMLTextAreaElement).rows = f.rows ?? 3;
    input.className = 'input';
    input.value = value == null ? '' : String(value);
  } else if (f.type === 'select') {
    input = document.createElement('select');
    input.className = 'input';
    for (const opt of f.options ?? []) {
      const o = document.createElement('option');
      o.value = opt;
      o.textContent = opt;
      if (String(value ?? '') === opt) o.selected = true;
      (input as HTMLSelectElement).appendChild(o);
    }
  } else {
    input = document.createElement('input');
    input.className = 'input';
    if (f.type === 'number') {
      (input as HTMLInputElement).type = 'number';
      if (f.min != null) (input as HTMLInputElement).min = String(f.min);
      if (f.max != null) (input as HTMLInputElement).max = String(f.max);
    } else {
      (input as HTMLInputElement).type = 'text';
    }
    input.value = value == null ? '' : String(value);
  }
  if (f.maxlength && input instanceof HTMLInputElement) input.maxLength = f.maxlength;
  if (f.placeholder && !(input instanceof HTMLSelectElement)) input.placeholder = f.placeholder;
  input.dataset.field = f.key;
  box.appendChild(input);
  return box;
}

function openEditor(info: OwnerInfo, schema: OwnerField[], isAdmin: boolean, onDone: () => void) {
  const m = ensureModal();
  const form = m.querySelector('[data-role="form"]') as HTMLFormElement;
  const msg = m.querySelector('[data-role="msg"]') as HTMLParagraphElement;
  const hint = m.querySelector('[data-role="hint"]') as HTMLParagraphElement;
  const title = m.querySelector('[data-role="title"]') as HTMLHeadingElement;

  title.textContent = isAdmin ? '管理员编辑内容' : '编辑我提交的内容';
  hint.textContent = isAdmin
    ? '管理员可修改任何内容；保存后立即对所有人生效。'
    : '只有提交时使用的这台设备可以修改；保存后内容立即更新。';
  msg.textContent = '';
  msg.className = 'mt-2 text-sm';
  form.innerHTML = '';

  for (const f of schema) {
    form.appendChild(buildField(f, info.fields?.[f.key]));
  }

  const saveBtn = m.querySelector('[data-role="save"]') as HTMLButtonElement;
  const cancelBtn = m.querySelector('[data-role="cancel"]') as HTMLButtonElement;
  const onSave = async () => {
    const patch: Record<string, unknown> = {};
    let bad = '';
    for (const f of schema) {
      const el = form.querySelector<HTMLElement>(`[data-field="${f.key}"]`) as
        | HTMLInputElement
        | HTMLTextAreaElement
        | HTMLSelectElement
        | null;
      if (!el) continue;
      const raw = el.value;
      if (f.required && String(raw).trim() === '') bad = f.label + '不能为空';
      if (f.type === 'number') {
        const n = String(raw).trim() === '' ? null : Number(raw);
        if (n != null && (!Number.isFinite(n) || (f.min != null && n < f.min) || (f.max != null && n > f.max))) {
          bad = `${f.label}需要在 ${f.min ?? 0}-${f.max ?? 100} 之间`;
        }
        patch[f.key] = n;
      } else {
        patch[f.key] = String(raw);
      }
    }
    if (bad) {
      msg.textContent = bad;
      msg.className = 'mt-2 text-sm text-rose-600';
      return;
    }
    saveBtn.disabled = true;
    msg.textContent = '保存中…';
    msg.className = 'mt-2 text-sm text-slate-500';
    const r = await requestEdit(info.table, info.id, patch, info);
    saveBtn.disabled = false;
    if (!r.ok) {
      msg.textContent = r.error || '保存失败';
      msg.className = 'mt-2 text-sm text-rose-600';
      return;
    }
    msg.textContent = '已保存 ✓';
    msg.className = 'mt-2 text-sm text-emerald-600';
    setTimeout(() => {
      closeModal();
      onDone();
    }, 500);
  };

  saveBtn.onclick = onSave;
  cancelBtn.onclick = () => closeModal();
  form.onsubmit = (e) => {
    e.preventDefault();
    onSave();
  };

  m.classList.remove('hidden');
  m.classList.add('flex');
}

/**
 * 扫描页面上的 [data-owner] 元素：本机持有令牌（或登录账号归属、或管理员模式）时注入编辑 / 删除按钮。
 * 在页面脚本里调用一次即可；动态插入的节点可再次调用。
 */
export function initOwnerUI(root: ParentNode = document): void {
  void applyOwnerUI(root);
}

async function applyOwnerUI(root: ParentNode): Promise<void> {
  const admin = isAdminMode();
  const uid = await getCurrentUser()
    .then((u) => u?.id ?? null)
    .catch(() => null);
  const nodes = Array.from(root.querySelectorAll<HTMLElement>('[data-owner]'));
  for (const el of nodes) {
    let info: OwnerInfo;
    try {
      info = JSON.parse(el.dataset.owner || '{}') as OwnerInfo;
    } catch {
      continue;
    }
    const { table, id } = info;
    if (!table || !id || !(table in EDIT_SCHEMA)) continue;
    const owned =
      Boolean(getOwnerToken(table, id)) || (uid != null && info.user_id != null && info.user_id === uid);
    if (!owned && !admin) continue;
    if (el.querySelector(':scope > .zg-owner-bar')) continue;

    const schema = EDIT_SCHEMA[table as OwnerTable];
    const bar = document.createElement('div');
    bar.className = 'zg-owner-bar mt-2 flex items-center gap-2';

    const tip = document.createElement('span');
    tip.className = 'text-xs text-slate-400';
    tip.textContent = admin ? '管理员' : '我提交的';
    bar.appendChild(tip);

    const editBtn = document.createElement('button');
    editBtn.className = 'btn-ghost px-3 py-1.5 text-xs';
    editBtn.textContent = '✏️ 编辑';
    editBtn.addEventListener('click', () => openEditor(info, schema, admin, () => location.reload()));
    bar.appendChild(editBtn);

    const delBtn = document.createElement('button');
    delBtn.className = 'btn-ghost px-3 py-1.5 text-xs text-rose-600';
    delBtn.textContent = '🗑 删除';
    delBtn.addEventListener('click', async () => {
      if (!confirm(admin ? '管理员删除：确认删除这条内容？' : '确认删除我提交的这条内容？删除后将不再公开展示。')) return;
      delBtn.disabled = true;
      const r = await requestDelete(table as OwnerTable, id, info);
      delBtn.disabled = false;
      if (!r.ok) {
        alert(r.error || '删除失败');
        return;
      }
      location.reload();
    });
    bar.appendChild(delBtn);

    el.appendChild(bar);
  }
}

if (typeof document !== 'undefined') {
  const boot = () => initOwnerUI();
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
}
