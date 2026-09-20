import { defineConfig } from 'astro/config';
import tailwind from '@astrojs/tailwind';
import vercel from '@astrojs/vercel/serverless';

export default defineConfig({
  site: 'https://zhengguan-zhijia.vercel.app',
  // Astro 5：默认静态预渲染；声明了 `export const prerender = false` 的页面/接口走 Vercel Serverless
  // （Astro 5 移除了 'hybrid'，static + 按页 prerender=false 等效）
  output: 'static',
  // Astro 5 默认开启 checkOrigin（CSRF 校验），但在 Vercel serverless 后面判定的源不正确，
  // 会导致所有 POST/PATCH 写接口被 403 拦截。本站无登录/Cookie 会话，CSRF 无攻击面，关闭之。
  security: {
    checkOrigin: false,
  },
  // dev 服务器：监听所有地址。默认只绑到 IPv6 回环 [::1] 时，浏览器走 IPv4 的 localhost 会打不开
  server: {
    host: true,
    port: 4321,
  },
  adapter: vercel({
    // 需要服务端渲染的页面在各自文件中声明 export const prerender = false
    webAnalytics: { enabled: false },
  }),
  integrations: [tailwind({ applyBaseStyles: false })],
  markdown: {
    shikiConfig: { theme: 'github-dark', wrap: true },
  },
  vite: {
    ssr: {
      // 这两个包含浏览器专用语法，仅在 Node 侧使用时需要 external
      external: ['aws4fetch'],
    },
  },
});
