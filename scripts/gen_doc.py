# -*- coding: utf-8 -*-
"""生成《政管之珈网站建设全流程技术文档》Word 文档"""
from docx import Document
from docx.shared import Pt, RGBColor, Cm
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml.ns import qn

OUT = r"D:\workbuddy\政管之珈网站建设全流程技术文档.docx"

doc = Document()

# ---------- 全局样式 ----------
style = doc.styles['Normal']
style.font.name = 'Calibri'
style.font.size = Pt(10.5)
style.element.rPr.rFonts.set(qn('w:eastAsia'), '微软雅黑')

def set_cn(run, name='微软雅黑'):
    run.font.name = name
    run._element.rPr.rFonts.set(qn('w:eastAsia'), name)

def h1(text):
    p = doc.add_heading(level=1)
    r = p.add_run(text)
    r.font.color.rgb = RGBColor(0x1F, 0x4E, 0x79)
    set_cn(r)
    return p

def h2(text):
    p = doc.add_heading(level=2)
    r = p.add_run(text)
    r.font.color.rgb = RGBColor(0x2E, 0x74, 0xB5)
    set_cn(r)
    return p

def h3(text):
    p = doc.add_heading(level=3)
    r = p.add_run(text)
    r.font.color.rgb = RGBColor(0x40, 0x40, 0x40)
    set_cn(r)
    return p

def para(text, bold=False):
    p = doc.add_paragraph()
    r = p.add_run(text)
    r.bold = bold
    set_cn(r)
    return p

def bullet(text, bold=False):
    p = doc.add_paragraph(style='List Bullet')
    r = p.add_run(text)
    r.bold = bold
    set_cn(r)
    return p

def kv(label, text):
    p = doc.add_paragraph()
    r1 = p.add_run(label)
    r1.bold = True
    set_cn(r1)
    r2 = p.add_run(text)
    set_cn(r2)
    return p

def table(headers, rows, widths=None):
    t = doc.add_table(rows=1, cols=len(headers))
    t.style = 'Light Grid Accent 1'
    hdr = t.rows[0].cells
    for i, h in enumerate(headers):
        hdr[i].text = ''
        r = hdr[i].paragraphs[0].add_run(h)
        r.bold = True
        set_cn(r)
    for row in rows:
        cells = t.add_row().cells
        for i, v in enumerate(row):
            cells[i].text = ''
            r = cells[i].paragraphs[0].add_run(str(v))
            set_cn(r)
    if widths:
        for i, w in enumerate(widths):
            for row in t.rows:
                row.cells[i].width = Cm(w)
    return t

# ============ 封面 ============
title = doc.add_paragraph()
title.alignment = WD_ALIGN_PARAGRAPH.CENTER
tr = title.add_run('政管之珈网站建设全流程技术文档')
tr.bold = True
tr.font.size = Pt(24)
tr.font.color.rgb = RGBColor(0x1F, 0x4E, 0x79)
set_cn(tr)

sub = doc.add_paragraph()
sub.alignment = WD_ALIGN_PARAGRAPH.CENTER
sr = sub.add_run('——从零到上线：每一步做了什么 + 需要学什么技术')
sr.font.size = Pt(13)
sr.font.color.rgb = RGBColor(0x60, 0x60, 0x60)
set_cn(sr)

doc.add_paragraph()

meta = doc.add_paragraph()
meta.alignment = WD_ALIGN_PARAGRAPH.CENTER
mr = meta.add_run(
    '项目：政管之珈（武汉大学政治与公共管理学院 · 信息共享与经验传承平台）\n'
    '站点：https://www.whu-pspa-zgzj.top\n'
    '技术栈：Astro 5 + Tailwind CSS + Supabase + Cloudflare R2 + Vercel\n'
    '用途：作为学习路线图，帮助读者掌握全流程所需技术，具备独立开发能力'
)
mr.font.size = Pt(10.5)
mr.font.color.rgb = RGBColor(0x40, 0x40, 0x40)
set_cn(mr)

doc.add_page_break()

# ============ 目录说明 ============
h1('关于这份文档')
para('这份文档完整记录了「政管之珈」网站从零到上线的全过程，并且在每一个环节都标注了「需要学习什么技术和知识」。')
para('它的设计目标是：你照着这份文档，把每一项标注的技术学下来、做一遍，就能获得独立从零做出一个类似网站（乃至任何内容型网站）的能力。')
para('阅读建议：')
bullet('先通读第 2、3 章，建立对「整个项目由哪些技术拼成」的整体认知；')
bullet('第 4 章是主体，按阶段推进，每阶段先看「做了什么」再对照「要学什么」；')
bullet('第 5 章是每项核心技术的深入学习要点；第 6 章是系统的学习路线；第 7 章是踩坑记录，非常实用。')

# ============ 第一章 ============
h1('一、项目概述')
h2('1.1 这个网站是什么')
para('政管之珈是面向武汉大学政治与公共管理学院同学的非官方信息共享平台，把「课程评价、学习资料、问答、发展经验、生活攻略」集中到一个地方，实现信息在一届届同学之间传承。')
h2('1.2 核心功能')
bullet('课程信息中心：搜课程、搜老师（学院老师 + 评价中出现的外院老师），查看每门课的评价、教师简介与任课情况')
bullet('学习资源库：课件资料共享，支持多网盘链接 + 提取码，支持 ≤5MB 文件直传')
bullet('问答区：提问、回答、楼中楼回复、点赞（高赞置顶）')
bullet('发展指导：竞赛 / 升学 / 考公考编 / 就业 / 证书 / 实用工具等经验分享')
bullet('生活服务 Tips：购物 / 美食 / 交通 / 娱乐 / 学习 / 其他')
bullet('「我的」页：汇总本机提交内容收到的点赞与回复；管理后台：审核举报、认证资源、系统状态自检')
h2('1.3 关键特点')
bullet('匿名站点，无需注册登录，零门槛使用')
bullet('内容归属基于浏览器本地存储（localStorage），本人可编辑删除')
bullet('全部使用免费额度（总年成本仅域名 ¥39）')

# ============ 第二章 ============
h1('二、技术栈总览')
para('下表是本项目用到的全部技术，以及它们的用途、免费额度、学习难度。这是你「需要学会」的清单。')
table(
    ['技术 / 平台', '在本项目中的作用', '免费额度', '难度'],
    [
        ['HTML / CSS / JavaScript', '网页三大件，一切页面的基础', '—', '入门'],
        ['TypeScript', '在 JS 上加了类型，写代码更安全', '—', '入门'],
        ['Tailwind CSS', '用「原子类」快速写样式的 CSS 框架', '开源免费', '入门'],
        ['Astro', '前端框架：页面/路由/组件，支持静态+服务端渲染', '开源免费', '中级'],
        ['Node.js + npm', '运行开发工具、安装依赖、跑构建', '开源免费', '入门'],
        ['PostgreSQL / SQL', '关系型数据库，存所有数据', '开源免费', '中级'],
        ['Supabase', '托管的 PostgreSQL + 现成 REST API + 账号系统', '免费 500MB / 5万MAU', '中级'],
        ['Git / GitHub', '代码版本管理 + 云端托管', '个人免费', '入门'],
        ['Vercel', '网站托管 + 服务端函数 + 自动部署', '免费 100GB带宽/月', '入门'],
        ['Cloudflare R2', '对象存储（S3 兼容），存上传的文件', '免费 10GB + 流量免费', '入门'],
        ['Python + openpyxl', '写脚本把 Excel 数据导入数据库', '开源免费', '入门'],
        ['域名 + DNS', '绑定自己的网址、国内访问', '¥39/年(.top)', '入门'],
    ]
)
para('一个直观的理解：HTML/CSS/JS 是「砖瓦水泥」，Astro 是「施工队」，Tailwind 是「装修风格」，Supabase 是「仓库（存数据）」，R2 是「仓库里存文件」，Vercel 是「房子盖好后对外出租的门面」，GitHub 是「设计图纸的版本管理」。', bold=False)

# ============ 第三章 ============
h1('三、学习地图：你需要掌握的知识全景')
para('把上面那堆技术，按「知识领域」重新归类，就是一条清晰的学习地图。每个领域学完，对应项目里的一块能力。')
table(
    ['知识领域', '对应能力', '涉及技术'],
    [
        ['前端基础', '能写出页面、交互', 'HTML、CSS、JavaScript'],
        ['前端工程化', '会用框架搭站、组件化', 'Astro、Tailwind、TypeScript、npm'],
        ['数据库', '会设计表结构、写查询', 'SQL、PostgreSQL'],
        ['后端/接口', '会提供数据给前端、处理提交', 'Supabase、REST API、环境变量'],
        ['版本控制', '会管理代码、协作、回滚', 'Git、GitHub'],
        ['部署运维', '会把网站发布到公网', 'Vercel、Node 版本、适配器'],
        ['网络与域名', '会绑域名、让国内可访问', 'DNS、CNAME、实名认证'],
        ['文件存储', '会存/取用户上传的文件', '对象存储、S3 协议、R2'],
        ['数据处理', '会批量整理导入数据', 'Python、openpyxl'],
        ['安全与体验', '懂匿名站点的归属与权限', 'localStorage、CSRF、鉴权'],
    ]
)

# ============ 第四章 ============
h1('四、建设全流程（分 13 个阶段）')
para('下面是真实建设顺序，每个阶段包含三块：目标、做了什么、要学什么技术。')

h2('阶段 0 · 需求分析与定位')
kv('做了什么：', '想清楚「给谁用、解决什么问题、核心功能有哪些」。本项目的答案：给政管院同学用，解决「选课、找资料、问经验」信息分散的问题，核心是课程评价 + 资源库 + 问答。')
kv('要学什么：', '产品思维基础——会写「一句话定位 + 用户痛点 + 功能清单」。不需要技术，但决定后面一切。')

h2('阶段 1 · 页面与交互设计')
kv('做了什么：', '画出首页、课程页、资源页等每个页面的草图，确定导航结构（课程/资源/问答/发展指导/生活服务/我的）。')
kv('要学什么：', 'HTML 结构、CSS 布局（尤其是 Flexbox/Grid）、响应式设计（手机+电脑都好看）。')
bullet('学习要点：盒模型、选择器、Flexbox、Grid、媒体查询（@media）')
bullet('练手：把任何一个网页「照着敲一遍」，或做一个自己的简历页')

h2('阶段 2 · 搭建开发环境')
kv('做了什么：', '安装 Node.js，用 npm 初始化项目，用 Git 管理代码，推到 GitHub 私有仓库。')
kv('要学什么：', 'Node.js 与 npm 基础、Git 常用命令、GitHub 仓库与推送。')
bullet('关键命令：npm init / npm install / git init / git add / git commit / git push')
bullet('理解：package.json 是「项目清单」（依赖+脚本），package-lock.json 锁定版本')

h2('阶段 3 · 前端框架入门（Astro）')
kv('做了什么：', '用 Astro 搭建站点骨架：页面路由（src/pages 下每个 .astro 是一个页面）、可复用组件（如导航栏 SiteHeader）、布局（Layout）。')
kv('要学什么：', 'Astro 的核心概念：.astro 文件（类似 HTML 但能写 JS）、组件、路由、静态与动态页面。')
bullet('对应本项目的路由：/courses、/resources、/qa、/guide、/tips、/me、/admin 等')
bullet('理解：Astro 默认「静态优先」，页面在构建时就生成好 HTML，加载极快')

h2('阶段 4 · 数据建模（设计数据库）')
kv('做了什么：', '设计 11 张表：teachers（教师）、courses（课程）、course_teachers（任课关系）、evaluations（评价）、resources（资源）、tips（生活经验）、guides（发展指导）、questions（问题）、answers（回答）、answer_replies（回复）、reports（举报）。')
kv('要学什么：', '关系型数据库设计：表、字段、主键、外键、一对多/多对多关系、数据类型。')
bullet('核心概念：主键（每条记录的唯一 id）、外键（表之间的关联）、一对多（一门课多条评价）、多对多（一门课多位老师 → 用中间表 course_teachers）')
bullet('练手：设计一个「学生-课程-成绩」三张表的简单模型')
table(
    ['表', '作用', '关键关联'],
    [
        ['teachers', '教师（简介/职称/研究方向）', '被 course_teachers 引用'],
        ['courses', '课程', '被 evaluations/resources 引用'],
        ['course_teachers', '多对多：老师教哪些课', '连接 teachers 与 courses'],
        ['evaluations', '课程评价', '关联 course，含教师组合、评分'],
        ['resources', '学习资源', '关联 course，含多链接 links'],
        ['tips / guides', '生活经验 / 发展指导', '独立内容'],
        ['questions / answers / answer_replies', '问答 + 楼中楼回复', 'answer_replies 用 parent_id 自引用实现无限层级'],
        ['reports', '举报记录', '关联任意内容'],
    ]
)

h2('阶段 5 · 数据层与后端（Supabase）')
kv('做了什么：', '建 Supabase 项目，用它的 REST API 做「数据库的对外接口」：前端直接通过 supabase-js 读写数据，省去自己写后端服务器。')
kv('要学什么：', 'Supabase 是什么（托管 PostgreSQL + 自动生成 REST API）、如何用 supabase-js 查询、环境变量管理（URL + key）。')
bullet('关键：数据库地址和密钥通过环境变量（SUPABASE_URL / SUPABASE_ANON_KEY）注入，绝不写死在代码里')
bullet('理解：本项目「无后端也能跑」的演示模式——没配 Supabase 时自动读仓库里的种子数据')

h2('阶段 6 · 核心功能实现（分模块）')
para('这是工作量最大的部分，每个模块都是「数据层 + 页面 + 接口」的组合。')
bullet('课程评价：提交评价、按教师组合分组展示、评分汇总')
bullet('搜索老师：合并学院老师 + 评价中的外院老师，按名去重')
bullet('资源/发展指导：多网盘链接 + 提取码，文件直传，按课程匹配')
bullet('问答：提问、回答、楼中楼（parent_id 自引用 + 递归组件）、点赞、高赞置顶')
bullet('点赞防重复：用 localStorage 记录「已点过」，避免同一设备重复点赞')
bullet('我的页：按本机 token 汇总收到的点赞与回复')
kv('要学什么：', '前端数据流（异步请求、状态、DOM 操作）、表单处理、JSON 数据、递归组件渲染。')
bullet('重点：理解「服务端渲染(SSR)」与「浏览器端脚本(client-side)」的分工——页面骨架在服务器生成，点赞/提交等交互在浏览器里跑')

h2('阶段 7 · 数据导入（Python 脚本）')
kv('做了什么：', '写 scripts/merge-evals.py，用 Python 读 Excel（教师清单/课程评价/学习资源），生成 seed.sql 和 seed.ts，把真实数据灌进数据库。')
kv('要学什么：', 'Python 基础 + openpyxl 读 Excel + 生成 SQL/TS 文本文件。')
bullet('这是「自动化数据处理」的典型场景：把人工整理的 Excel 变成结构化的数据库数据')

h2('阶段 8 · 文件存储（Cloudflare R2）')
kv('做了什么：', '建 R2 桶，拿到 S3 兼容凭证，用 aws4fetch 在服务端把用户上传的文件传到 R2，公开地址供下载。')
kv('要学什么：', '对象存储概念、S3 协议（PUT/GET 对象）、Access Key / Secret 的用法、公开读权限。')
bullet('理解：对象存储和数据库的区别——数据库存「结构化小数据」，对象存储存「文件大件」')

h2('阶段 9 · 部署上线（Vercel）')
kv('做了什么：', '把 GitHub 仓库连到 Vercel，配置 Node 版本、环境变量，每次 push 自动部署。')
kv('要学什么：', '部署平台的基本概念：构建、运行时、环境变量、服务端函数。')
bullet('关键概念：适配器（@astrojs/vercel）把 Astro 项目打包成 Vercel 能跑的形式；Node 版本要和适配器匹配')

h2('阶段 10 · 域名与国内访问')
kv('做了什么：', '买 .top 域名、实名认证、在阿里云配 CNAME 到 cname-china.vercel-dns.com，Vercel 里绑定域名并自动签发 HTTPS 证书。')
kv('要学什么：', 'DNS 基础（A 记录 / CNAME 记录）、域名解析流程、HTTPS 证书、国内访问的 CDN 优化线路。')

h2('阶段 11 · 匿名站点机制')
kv('做了什么：', '用浏览器 localStorage 存「我是作者」的 token（zg.owner.*）、点赞记录（zg.voted.*）、我的回答/回复 id，实现本人可编辑删除、点赞防重复、收通知。')
kv('要学什么：', '浏览器 Web Storage（localStorage/sessionStorage）、前端状态持久化、无登录体系的归属设计思路。')

h2('阶段 12 · 管理后台与运营维护')
kv('做了什么：', '加 /admin 后台：内容审核（举报恢复/删除）、资源认证、系统状态自检（各服务是否配置正常）、管理员模式（全站内容可编辑删除）。')
kv('要学什么：', '权限/鉴权基础（HTTP Basic Auth）、后台管理设计、以及运维常识（数据库暂停恢复、免费额度、域名续费）。')

# ============ 第五章 ============
h1('五、核心技术深度学习要点')
para('以下每一项，都是「能独立开发」绕不开的核心知识。建议按顺序吃透。')

h2('5.1 HTML / CSS / JavaScript')
bullet('HTML：语义化标签（header/nav/section/ul）、表单（input/button/select）')
bullet('CSS：盒模型、定位（relative/absolute/fixed/sticky）、Flexbox、Grid、响应式')
bullet('JavaScript：变量/函数/数组/对象、DOM 操作、事件、fetch 请求、JSON')

h2('5.2 Tailwind CSS')
bullet('核心思想：用一堆「原子类」（如 p-4、text-sm、flex）直接拼样式，不用写 CSS 文件')
bullet('关键：看官方文档的 Utility 列表，理解响应式前缀（sm: md: lg:）和暗色模式')

h2('5.3 Astro')
bullet('.astro 组件：frontmatter（--- 之间写 JS）+ 模板')
bullet('路由：src/pages 文件即路由；动态路由用 [id].astro')
bullet('静态 vs 服务端渲染：prerender 的用法，何时需要 SSR')

h2('5.4 TypeScript')
bullet('为 JS 加类型：interface、类型标注、泛型')
bullet('价值：写代码时编辑器能提前报错，重构更安全')

h2('5.5 数据库与 SQL')
bullet('SQL 基础：SELECT / INSERT / UPDATE / DELETE、WHERE、JOIN、GROUP BY')
bullet('表设计：主键、外键、范式、索引')
bullet('本项目常见查询：按课程查评价、按教师查课程、点赞数排序')

h2('5.6 Supabase')
bullet('三件套：项目、数据库（Postgres）、REST API')
bullet('supabase-js：from(表名).select()、.insert()、.eq() 等链式查询')
bullet('环境变量：URL、anon key（公开）、service_role key（绕过权限，慎用）')

h2('5.7 Git 与 GitHub')
bullet('核心：工作区 → 暂存区 → 提交 → 远程仓库')
bullet('常用：clone / add / commit / push / pull / branch / merge / log / reset')
bullet('协作：PR（Pull Request）、冲突解决')

h2('5.8 部署（Vercel）')
bullet('理解：连接仓库 → 自动构建（npm run build）→ 部署产物')
bullet('环境变量：在平台配置，运行时注入，改完要重新部署')
bullet('服务端函数：动态接口在云上跑，有冷启动')

h2('5.9 网络与域名')
bullet('DNS：域名 → IP 的解析；A 记录指向 IP，CNAME 记录指向另一个域名')
bullet('HTTPS：证书保证加密，Vercel 自动签发')
bullet('国内访问：默认 .vercel.app 域名在国内被干扰，绑自定义域名 + 国内优化线路解决')

h2('5.10 对象存储（S3 / R2）')
bullet('概念：桶（bucket）、对象（object）、键（key）')
bullet('S3 协议：PUT 上传 / GET 下载，用 Access Key + Secret 做签名认证')
bullet('R2 特色：出站流量免费，S3 兼容')

# ============ 第六章 ============
h1('六、从零到独立开发的学习路线')
para('假设你从零开始，按下面的顺序，每步配合练手，大约 3~6 个月能具备独立做出类似网站的能力。')
table(
    ['阶段', '学什么', '练手项目', '大致用时'],
    [
        ['第 1 月', 'HTML + CSS + Flexbox/Grid', '做一个个人主页 / 简历页', '3~4 周'],
        ['第 2 月', 'JavaScript 基础 + DOM + fetch', '做一个待办清单 / 天气查询页', '3~4 周'],
        ['第 3 月', 'Tailwind + 一个前端框架（Astro）', '把个人主页重构成 Astro 站', '3~4 周'],
        ['第 4 月', 'SQL + Supabase', '做「留言板」：能提交、能读、存数据库', '3~4 周'],
        ['第 5 月', 'Git/GitHub + Vercel 部署 + 域名', '把留言板部署上线，绑域名', '2~3 周'],
        ['第 6 月', '对象存储 + Python 数据处理 + 综合实战', '复刻一个「政管之珈」简化版', '持续'],
    ]
)
para('学习资源建议（免费为主）：')
bullet('MDN 官方文档（HTML/CSS/JS 最权威）')
bullet('Tailwind CSS 官方文档')
bullet('Astro 官方文档（有中文）')
bullet('Supabase 官方文档 + 官方教程')
bullet('SQL 练习：SQLZoo、LeetCode 数据库题')
bullet('Git：廖雪峰 Git 教程、Pro Git 免费电子书')

# ============ 第七章 ============
h1('七、踩坑经验总结（本项目的真实教训）')
para('这些是我们实际开发中踩过的坑，提前知道能少走很多弯路。')
table(
    ['#', '问题', '原因', '解决/教训'],
    [
        ['1', '部署一直失败', 'Node 版本与旧适配器不匹配', '升级 Astro 5 + 新适配器，统一用 Node 22'],
        ['2', '升级后所有提交报 403', 'Astro 5 默认开启 CSRF 校验，在 Vercel 后误判', '关闭 checkOrigin（无登录站点无此攻击面）'],
        ['3', '文件传上去打不开', 'R2 公开地址环境变量里混入一个全角「）」', '环境变量的「值」也要防手滑混入中文标点'],
        ['4', 'R2 一直显示未配置', '变量名看似对，其实粘贴时带入了不可见字符', 'Vercel 变量名务必手打，不要粘贴'],
        ['5', 'R2 凭证搞混', '把 cfat_ 开头的 Token value 当成了 Secret', '要复制的是 Secret Access Key，不是 Token value'],
        ['6', '变量名「改名」无效', 'Vercel 环境变量名创建后不可改，Edit 只能改值', '改名字 = 删除旧的 + 新建正确的'],
        ['7', 'git push 卡死', '便携版 git 的 credential helper 无对应程序', '禁用 helper + 用 HTTP/1.1 推送'],
        ['8', 'curl 发中文表单报「分类不合法」', 'Git Bash 下 curl -F 传中文被编码破坏', '测中文接口用 Python urllib 发 multipart'],
        ['9', 'vercel.app 国内打不开', '该域名在国内被墙/DNS 污染', '绑自定义域名 + 国内优化 CNAME'],
        ['10', 'Supabase 免费库暂停', '连续 7 天无访问自动暂停', '有人访问就不停；停了后台点 Restore 即可'],
        ['11', '环境变量改了不生效', 'Vercel 环境变量是运行时读取，改完要 Redeploy', '改完变量必须重新部署'],
    ]
)

# ============ 第八章 附录 ============
h1('八、附录：关键命令与变量清单')

h2('8.1 常用命令')
para('npm install（装依赖） / npm run dev（本地开发） / npm run build（构建） / npm run preview（本地预览构建结果）')
para('git add -A / git commit -m "说明" / git push origin main')

h2('8.2 环境变量清单')
table(
    ['变量名', '作用', '来源'],
    [
        ['SUPABASE_URL', '数据库地址', 'Supabase 项目设置'],
        ['SUPABASE_ANON_KEY', '公开访问密钥', 'Supabase 项目设置'],
        ['SUPABASE_SERVICE_ROLE_KEY', '管理员密钥（绕过权限，慎用）', 'Supabase 项目设置'],
        ['R2_ACCESS_KEY_ID', 'R2 S3 用户名', 'Cloudflare R2 token'],
        ['R2_SECRET_ACCESS_KEY', 'R2 S3 密码', 'Cloudflare R2 token'],
        ['R2_ENDPOINT', 'R2 S3 地址', 'https://<账户ID>.r2.cloudflarestorage.com'],
        ['R2_BUCKET_NAME', 'R2 桶名', 'Cloudflare R2'],
        ['R2_PUBLIC_URL', 'R2 公开下载域名', 'https://pub-xxx.r2.dev'],
        ['ADMIN_USERNAME / ADMIN_PASSWORD', '管理后台账号密码', '自定义'],
    ]
)

h2('8.3 数据库表清单')
para('teachers、courses、course_teachers、evaluations、resources、tips、guides、questions、answers、answer_replies、reports —— 共 11 张表，见阶段 4 的详细说明。')

h2('8.4 技术版本')
para('Astro 5.18.2 · Tailwind CSS 3.4.14 · @astrojs/vercel 9.0.5 · @supabase/supabase-js 2.45.4 · aws4fetch 1.0.20 · pagefind 1.1.0 · Node ≥22')

doc.save(OUT)
print('SAVED:', OUT)
