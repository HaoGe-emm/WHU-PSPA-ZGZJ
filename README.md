# 政管之珈（ZhengGuan ZhiJia）

武汉大学政治与公共管理学院 · 信息共享与经验传承平台

> 一个专业人数不多的学院，更该把信息攒下来。课程评价、学习资料、前辈经验——一届届传下去。

本项目为武汉大学政治与公共管理学院学生自建的学习生活信息中枢，主要为学院本科生（后续会努力构建研究生模块）提供课程资源、老师评价、发展指导和生活指南。（网站建设持续更新中）

A student-run hub for academic and campus life information at Wuhan University's School of Politics and Public Administration, primarily providing undergraduate students (with plans to develop a graduate student section in the future) with course resources, faculty evaluations, career guidance, and lifestyle tips. (The website is currently under continuous development.)

---

## 一、快速开始

```bash
# 1. 安装依赖
npm install

# 2. 复制环境变量模板（不填也能跑，进入演示模式）
cp .env.example .env

# 3. 本地启动
npm run dev        # http://localhost:4321

# 4. 构建（含 Pagefind 索引生成）
npm run build
npm run preview
```

**演示模式**：未配置 `SUPABASE_URL` 时，站点自动读取 `src/data/seed.ts` 中的示例数据（30 门课程 / 12 位教师 / 10 条评价 / 8 份资源 / 7 条 Tips / 5 个问答），
所有页面与交互（提交评价、上传资源、投稿 Tips、提问回答、举报、管理后台）均可完整体验，提交内容保存在浏览器 localStorage。

---

## 二、技术栈

| 用途 | 选型 | 说明 |
| --- | --- | --- |
| 框架 | Astro 4（hybrid 输出） | 默认静态预渲染，需要服务端的页面/接口走 Vercel Serverless |
| 样式 | TailwindCSS 3 | 移动优先响应式 |
| 部署 | Vercel | 关联 Git 仓库，push 自动部署 |
| 数据库 | Supabase PostgreSQL | 免费额度 500MB |
| 文档内容 | Git + Markdown | `src/content/guide/`，Astro Content Collections |
| 文件存储 | Cloudflare R2 | S3 兼容，≤5MB 直传；免费 10GB |
| 评论/问答 | Twikoo + MongoDB | 未配置时自动降级为站内实现 |
| 搜索 | Pagefind | `npm run build` 时生成索引，无后端 |
| 看板娘 | SVG 内置形象 / Live2D Cubism（可选） | 「晓劲」 |

---

## 三、目录结构

```
src/
├─ components/        组件（导航、看板娘、评价、Twikoo…）
├─ content/guide/     发展指导中心 Markdown（竞赛/升学/双学位/工具/模板）
├─ data/seed.ts       冷启动示例数据（演示模式数据源）
├─ layouts/Layout.astro
├─ lib/               env / supabase / data / r2 / identity / auth / resources
├─ pages/
│  ├─ index.astro          首页
│  ├─ courses/             课程列表、课程详情、评价
│  ├─ teachers/[id].astro  教师详情
│  ├─ resources/           资源列表、上传
│  ├─ qa/  ask.astro       问答区、提问
│  ├─ guide/               发展指导中心（Markdown 自动生成导航 + TOC）
│  ├─ tips/                生活服务站
│  ├─ search.astro         搜索（Pagefind + 服务端兜底）
│  ├─ admin/index.astro    管理后台（Basic Auth）
│  └─ api/                 evaluations / resources / tips / questions / answers / report / admin
├─ styles/global.css
supabase/
├─ schema.sql         表结构、索引、RLS、举报与投票函数
└─ seed.sql           初始化示例数据（由 scripts/gen-seed.mjs 生成）
```

---

## 四、数据库初始化

1. 在 Supabase 新建项目，进入 **SQL Editor**。
2. 依次执行 `supabase/schema.sql` → `supabase/seed.sql`。
3. 在 **Project Settings → API** 拿到 `URL`、`anon key`、`service_role key`，填入 Vercel 环境变量。

> 表结构导出文件即 `supabase/schema.sql`；也可在 Supabase 控制台用 Table Editor 的导出功能另存 CSV。

**主要表**：`courses` `teachers` `course_teachers` `evaluations` `resources` `tips` `questions` `answers` `reports`

**安全**：已启用 RLS——anon 只读与受限插入，更新/删除仅 service_role；服务端使用 `SUPABASE_SERVICE_ROLE_KEY`。用户内容还带「匿名编辑令牌」实现本人可改、他人不可改，见第十节。

---

## 五、环境变量（Vercel）

| 变量 | 必填 | 说明 |
| --- | --- | --- |
| `SUPABASE_URL` | 否* | 留空进入演示模式 |
| `SUPABASE_ANON_KEY` | 否* | 只读场景 |
| `SUPABASE_SERVICE_ROLE_KEY` | 否* | 服务端写入（**务必只放在服务端环境变量**） |
| `R2_ACCESS_KEY_ID` / `R2_SECRET_ACCESS_KEY` / `R2_ENDPOINT` / `R2_BUCKET_NAME` / `R2_PUBLIC_URL` | 否 | 未配置时上传走「网盘链接」模式 |
| `TWIKOO_ENV_ID` / `TWIKOO_MANAGER_EMAIL` | 否 | 未配置时问答区使用站内实现 |
| `ADMIN_USERNAME` / `ADMIN_PASSWORD` | 否 | 管理后台 Basic Auth，默认 `admin` / `zhengguan2024`，**务必修改** |
| `CLOUDRIVE_PROMPT` | 否 | 文件过大时的引导文案 |

\* 三个 Supabase 变量任一缺失即进入演示模式。

### Cloudflare R2 CORS 配置

在 R2 桶的 Settings → CORS 中添加：

```json
[
  {
    "AllowedOrigins": ["https://你的域名.vercel.app", "http://localhost:4321"],
    "AllowedMethods": ["GET", "PUT", "POST"],
    "AllowedHeaders": ["*"],
    "ExposeHeaders": ["ETag"],
    "MaxAgeSeconds": 3600
  }
]
```

---

## 六、部署到 Vercel

1. 推送代码到 GitHub（`main` 稳定分支，`dev` 开发分支）。
2. Vercel → **Add New Project** → 导入仓库。
3. Build Command：`npm run build`；Output Directory：`dist`；Framework：Astro（自动识别）。
4. 在 **Settings → Environment Variables** 填入上表变量。
5. Push 即自动部署；`astro build` 后会自动执行 `pagefind --site dist` 生成搜索索引。

---

## 七、功能对照

| 模块 | 状态 | 说明 |
| --- | --- | --- |
| 课程信息中心 | ✅ | 列表筛选（年级/类别/搜索）、详情、三维度评分评价、教师主页 |
| 学习资源库 | ✅ | 按课程与类型筛选、≤5MB 直传 R2、>5MB 引导网盘链接 + 提取码校验 |
| 问答与经验 | ✅ | 年级信息板、三种排序、提问/回答；Twikoo 可启用 |
| 发展指导中心 | ✅ | Markdown 目录自动生成导航与 TOC |
| 生活服务站 | ✅ | 分类 Tab、投稿、赞同、高赞置顶 |
| 晓劲看板娘 | ✅ | 首次/深夜/点击/模块/闲置交互，可关闭；支持 Live2D 模型 |
| 搜索 | ✅ | Pagefind 全文 + 服务端结构化检索兜底 |
| 举报与审核 | ✅ | 累计 3 次自动隐藏，管理后台恢复/删除/认证 |
| 响应式 | ✅ | PC 顶部导航，移动端底部 Tab |

---

## 八、真实数据录入与导入（Excel 模板）

不用懂 Git 也能维护数据：发 Excel 表给同学填，管理员跑一条命令导入。

### 1. 生成 / 获取模板

录制好的模板文件：《政管之珈_数据录入模板.xlsx》；也可随时重新生成：

```bash
pip install openpyxl
python scripts/gen-import-template.py --out 政管之珈_数据录入模板.xlsx
```

模板包含 6 个 Sheet：`填写说明` `课程清单` `教师清单` `课程-教师关联` `课程评价` `学习资源` `生活Tips`。

每个 Sheet 的结构固定：**第 1 行表头（不要改名/调列序）、第 2 行填写要求、第 3 行起填数据**。
关键列都带下拉选择（课程类别、评分 1-5、资源类型、是否匿名等），避免同义词导致导入失败。
浅黄底色的是**示例行**，最后一列标记为「示例-请删除」，导入时会被自动忽略。

### 2. 导入

```bash
python scripts/import-from-xlsx.py --file 收集到的表格.xlsx
```

默认生成到 `--sql-out supabase/seed.sql`（导入 Supabase）和 `--ts-out src/data/seed.ts`（演示数据）。
也可 `--sql-out`/`--ts-out` 指定输出路径（正式入库前建议先输出到别处检查）。

### 3. 导入前会自动校验

- 课程代码重复、教师姓名重复
- 「课程-教师关联 / 课程评价 / 学习资源」引用了不存在的课程代码或教师姓名
- 网盘链接（百度/夸克/阿里/微云/蓝奏等）缺少提取码
- 资源类型、Tips 分类不在允许范围内

有错即中止并列出具体行号，改完重跑即可。ID 采用稳定 UUID（基于课程代码/标题生成），
重复导入不会产生重复数据（SQL 带 `ON CONFLICT DO NOTHING`）。

### 4. 顺序建议

1. 先录「教师清单」→「课程清单」（后面几张表引用它们）
2. 再录「课程-教师关联」
3. 然后「课程评价」（冷启动最关键，建议发动 2-3 位学长学姐各写 5-8 条）
4. 最后「学习资源」「生活Tips」

> 注：问答区的数据来自站内提交 / Twikoo，不在模板范围内，导入后 `questions` 为空属正常。

---

## 九、内容贡献

- **长文/政策**：在 `src/content/guide/<分类>/` 下新增 Markdown，frontmatter 见已有文件，提 PR 即可。
- **课程/教师数据**：推荐用 Excel 模板录入，见第九节；也支持直接改 `src/data/seed.ts` 后运行 `node --experimental-strip-types scripts/gen-seed.mjs` 重新生成 `supabase/seed.sql`。
- **不会 Git**：在问答区发帖或联系维护同学代为录入。

---

## 十、内容编辑与删除权限

本站不设注册登录，但保证「谁提交、谁能改」：

- **匿名编辑令牌**：用户提交内容时，浏览器自动生成一段随机令牌，随内容一起写入数据库的 `owner_token` 列，并保存在提交者的本机浏览器里。
- **本人可改可删**：持有令牌的那台设备，在对应内容下方会自动出现「✏️ 编辑 / 🗑 删除」，修改或删除走 `POST /api/mine`，服务端比对令牌一致才放行。
- **他人不可改**：令牌只存在提交者的浏览器里，列表接口（`lib/data.ts`）用显式字段查询、绝不返回 `owner_token`，因此他人拿不到凭证，请求会被拒绝（403）。
- **管理员可改一切**：管理后台（HTTP Basic Auth）登录后写入 `zg.admin` 标记，全站任意内容下方都会出现编辑 / 删除，且可直接隐藏/恢复内容。
- **软删除**：用户删除只置 `is_hidden = true` + 记录 `deleted_at`，不物理删除，保留被举报内容的审计痕迹；管理员可在后台恢复或永久删除。
- **换设备 / 清缓存**：令牌丢了就无法再编辑（内容仍保留），需联系管理员代改。

> 相关字段：`evaluations` / `resources` / `tips` / `questions` / `answers` 五张表均含 `owner_token`、`edited_at`、`deleted_at`。已建库可通过 `supabase/schema.sql` 末尾的幂等 `ALTER TABLE ... ADD COLUMN IF NOT EXISTS` 直接升级。

---

## 十一、注意事项

- 示例数据中的**教师姓名、邮箱、评价内容为占位示例**，上线前请替换为真实名单。
- 保研、双学位等政策类内容请以学院教务办正式文件为准，站点仅做整理与索引。
- 请定期备份 Supabase 数据（免费项目长期不活跃可能被暂停）。

