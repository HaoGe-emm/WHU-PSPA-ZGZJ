/**
 * Cloudflare R2（S3 兼容）上传
 * 未配置 R2 时返回 null，由调用方降级处理（演示模式下写入本地记录）。
 */
import { AwsClient } from 'aws4fetch';
import { env, hasR2 } from './env';

export interface UploadResult {
  url: string;
  key: string;
}

function safeName(name: string): string {
  return name.replace(/[^a-zA-Z0-9._\u4e00-\u9fa5-]/g, '_').slice(0, 80);
}

export async function uploadToR2(file: File, folder = 'resources'): Promise<UploadResult | null> {
  if (!hasR2()) return null;
  const { accessKeyId, secretAccessKey, endpoint, bucket, publicUrl } = env.r2;
  const key = `${folder}/${Date.now()}-${safeName(file.name)}`;
  const url = `${endpoint.replace(/\/$/, '')}/${bucket}/${key}`;

  const client = new AwsClient({ accessKeyId, secretAccessKey, service: 's3', region: 'auto' });
  const body = await file.arrayBuffer();
  const res = await client.fetch(url, {
    method: 'PUT',
    body,
    headers: { 'Content-Type': file.type || 'application/octet-stream' },
    aws: { signQuery: false },
  } as RequestInit & { aws?: unknown });

  if (!res.ok) {
    throw new Error(`R2 上传失败：${res.status} ${await res.text()}`);
  }
  const publicBase = publicUrl ? publicUrl.replace(/\/$/, '') : `${endpoint.replace(/\/$/, '')}/${bucket}`;
  return { url: `${publicBase}/${key}`, key };
}
