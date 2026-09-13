/**
 * 统一读取环境变量：本地 Node 用 process.env，Astro/Vite 用 import.meta.env。
 * 未配置任何 Supabase 变量时，站点自动进入「演示模式」，读取仓库内种子数据，
 * 保证没有后端也能完整浏览所有页面。
 */

type EnvSource = Record<string, string | undefined>;

function readEnv(key: string): string | undefined {
  const proc = (globalThis as { process?: { env?: EnvSource } }).process;
  const fromProcess = proc?.env?.[key];
  if (fromProcess) return fromProcess;
  const meta = (import.meta as unknown as { env?: EnvSource }).env;
  return meta?.[key];
}

export const env = {
  get supabaseUrl() {
    return readEnv('SUPABASE_URL') || '';
  },
  get supabaseAnonKey() {
    return readEnv('SUPABASE_ANON_KEY') || '';
  },
  get supabaseServiceKey() {
    return readEnv('SUPABASE_SERVICE_ROLE_KEY') || '';
  },
  get r2() {
    return {
      accessKeyId: readEnv('R2_ACCESS_KEY_ID') || '',
      secretAccessKey: readEnv('R2_SECRET_ACCESS_KEY') || '',
      endpoint: readEnv('R2_ENDPOINT') || '',
      bucket: readEnv('R2_BUCKET_NAME') || 'zhenguan-yi',
      publicUrl: readEnv('R2_PUBLIC_URL') || '',
    };
  },
  get twikoo() {
    return {
      envId: readEnv('TWIKOO_ENV_ID') || '',
      managerEmail: readEnv('TWIKOO_MANAGER_EMAIL') || '',
    };
  },
  get admin() {
    return {
      username: readEnv('ADMIN_USERNAME') || 'admin',
      password: readEnv('ADMIN_PASSWORD') || 'zhengguan2024',
    };
  },
  get cloudDrivePrompt() {
    return readEnv('CLOUDRIVE_PROMPT') || '文件超过 5MB，请上传至百度网盘或夸克网盘后粘贴链接';
  },
};

/** 是否挂载了真实 Supabase 后端 */
export function hasSupabase(): boolean {
  return Boolean(env.supabaseUrl && (env.supabaseAnonKey || env.supabaseServiceKey));
}

/** 是否配置了 Cloudflare R2 */
export function hasR2(): boolean {
  return Boolean(env.r2.accessKeyId && env.r2.secretAccessKey && env.r2.endpoint);
}

/** 是否配置了 Twikoo（否则问答区降级为内置实现） */
export function hasTwikoo(): boolean {
  return Boolean(env.twikoo.envId);
}

export const MAX_UPLOAD_BYTES = 5 * 1024 * 1024; // 5MB
