-- ============================================================
-- 政管之珈 · Supabase 数据库结构
-- 在 Supabase 控制台 SQL Editor 中依次执行：schema.sql → seed.sql
-- ============================================================

create extension if not exists "pgcrypto";

-- ---------------------------- 教师 ----------------------------
create table if not exists public.teachers (
  id        uuid primary key default gen_random_uuid(),
  name      varchar(50)  not null,
  title     varchar(50),
  research  varchar(200),
  email       varchar(120),
  department  varchar(50),    -- 所属系所（如 政治学与行政学系）
  intro       text,
  created_at timestamptz default now()
);

-- ---------------------------- 课程 ----------------------------
create table if not exists public.courses (
  id         uuid primary key default gen_random_uuid(),
  code       varchar(20)  not null unique,
  name       varchar(200) not null,
  credit     int,
  category   varchar(50) check (category in ('通识必修课', '通识选修课', '公共基础课', '专业必修课', '专业选修课', '跨学院专业课')),
  grade      int,                    -- 建议修读年级
  syllabus   text,                   -- 教学大纲（Markdown）
  assessment text,                   -- 考核方式
  textbook   varchar(500),
  created_at timestamptz default now()
);

-- --------------------- 课程 - 教师关联 ---------------------
create table if not exists public.course_teachers (
  course_id  uuid references public.courses(id) on delete cascade,
  teacher_id uuid references public.teachers(id) on delete cascade,
  semester   varchar(20),            -- 如 2024-2025-1
  primary key (course_id, teacher_id, semester)
);

-- ---------------------------- 评价 ----------------------------
create table if not exists public.evaluations (
  id             uuid primary key default gen_random_uuid(),
  course_id      uuid references public.courses(id) on delete cascade,
  teacher_id     uuid references public.teachers(id) on delete set null,
  teacher_name   varchar(50),        -- 外院/未在教师库的老师，自由填写（与 teacher_id 二选一）
  teacher_names  text,               -- 本条评价的任课教师组合（分号分隔，如「叶娟丽;吕普生;陈刚」）：一条评价 = 一位同学上的这门课，可能由多位老师合授
  course_category varchar(50),       -- 本条评价的课程类型（如「通识选修课」「专业必修课」）：同名课程可能分属不同类型（通识/专业），按评价单独记录
  user_identity  varchar(50),        -- 匿名标识（系统分配随机昵称）
  student_grade  int check (student_grade between 0 and 100),  -- 学生本人成绩（百分制），选填
  assessment     text,               -- 考核方式及任务类型，如「闭卷考试（期末60%+平时40%）+ 小组报告」
  workload       int check (workload between 1 and 5),  -- 任务量（5=最多）
  comment        text not null,      -- 总体评价
  advice         text,               -- 学习建议 / 复习经验，选填
  is_anonymous   boolean default true,  -- 固定为 true（全部匿名）
  created_at     timestamptz default now(),
  report_count   int default 0,
  is_hidden      boolean default false,
  user_id        uuid,              -- 注册用户 id：登录后提交的内容绑定账号，跨设备可编辑（匿名时为空）
  owner_token    varchar(64),       -- 匿名编辑令牌：提交时生成，本人凭此修改/删除（列表查询不返回）
  edited_at      timestamptz,       -- 最后一次本人/管理员修改时间
  deleted_at     timestamptz        -- 软删除时间（本人或管理员删除）
);

-- ---------------------------- 资源 ----------------------------
create table if not exists public.resources (
  id               uuid primary key default gen_random_uuid(),
  course_id        uuid references public.courses(id) on delete set null,
  title            varchar(200) not null,
  type             varchar(50) check (type in ('课件', '笔记', '教材', '作业模板', '复习建议', '试卷及习题')),
  file_url         varchar(500) not null,
  extract_code     varchar(20),      -- 网盘提取码（主链接，即 links[0]）
  links            jsonb,            -- 全部下载地址：[{ "url": "...", "code": "..." }, ...]，与链接/提取码按顺序一一对应
  file_size        int default 0,    -- 字节，0 表示网盘链接
  uploader_name    varchar(50),
  uploader_contact varchar(100),
  description      text,
  is_verified      boolean default false,
  report_count     int default 0,
  is_hidden        boolean default false,
  created_at       timestamptz default now(),
  user_id          uuid,
  owner_token      varchar(64),
  edited_at        timestamptz,
  deleted_at       timestamptz
);

-- -------------------------- 生活 Tips -------------------------
create table if not exists public.tips (
  id             uuid primary key default gen_random_uuid(),
  category       varchar(30) check (category in ('购物', '美食', '交通', '娱乐', '学习', '其他')),
  title          varchar(200) not null,
  content        text,
  location       varchar(200),
  user_submitted varchar(50),
  vote_count     int default 0,
  report_count   int default 0,
  is_hidden      boolean default false,
  created_at     timestamptz default now(),
  user_id        uuid,
  owner_token    varchar(64),
  edited_at      timestamptz,
  deleted_at     timestamptz
);

-- ------------------- 发展指导（用户提交的条目） -------------------
create table if not exists public.guides (
  id               uuid primary key default gen_random_uuid(),
  category         varchar(20) not null check (category in ('竞赛', '升学', '考公考编', '就业', '证书', '实用工具', '其他')),
  subcategory      varchar(30),      -- 仅「升学」时有值：保研 / 考研 / 留学 / 双学位、辅修及微专业
  title            varchar(200) not null,
  description      text,
  file_url         varchar(500) not null,  -- ≤5MB 直传的 R2 地址，或网盘链接
  extract_code     varchar(20),      -- 网盘提取码
  links            jsonb,            -- 全部下载地址：[{ "url": "...", "code": "..." }, ...]，与链接/提取码按顺序一一对应
  file_size        int default 0,    -- 字节，0 表示网盘链接
  uploader_name    varchar(50),
  uploader_contact varchar(100),     -- 联系方式（选填）
  vote_count       int default 0,    -- 点赞数（高赞在前）
  report_count     int default 0,
  is_hidden        boolean default false,
  created_at       timestamptz default now(),
  user_id          uuid,
  owner_token      varchar(64),
  edited_at        timestamptz,
  deleted_at       timestamptz
);

-- ------------------- 问答（Twikoo 未配置时的兜底） -------------------
create table if not exists public.questions (
  id           uuid primary key default gen_random_uuid(),
  title        varchar(200) not null,
  body         text,
  grade        varchar(20),         -- 年级信息板
  author       varchar(50),
  email        varchar(120),
  created_at   timestamptz default now(),
  user_id      uuid,
  is_hidden    boolean default false,
  report_count int default 0,
  owner_token  varchar(64),
  edited_at    timestamptz,
  deleted_at   timestamptz
);

create table if not exists public.answers (
  id           uuid primary key default gen_random_uuid(),
  question_id  uuid references public.questions(id) on delete cascade,
  body         text not null,
  author       varchar(50),
  created_at   timestamptz default now(),
  user_id      uuid,
  vote_count   int default 0,
  is_hidden    boolean default false,
  report_count int default 0,
  owner_token  varchar(64),
  edited_at    timestamptz,
  deleted_at   timestamptz
);

-- 回答的回复（可多层嵌套：parent_id 指向被回复的那条回复，null = 直接回复回答）
create table if not exists public.answer_replies (
  id           uuid primary key default gen_random_uuid(),
  answer_id    uuid references public.answers(id) on delete cascade,
  parent_id    uuid references public.answer_replies(id) on delete cascade,
  body         text not null,
  author       varchar(50),
  created_at   timestamptz default now(),
  user_id      uuid,
  vote_count   int default 0,
  is_hidden    boolean default false,
  report_count int default 0,
  owner_token  varchar(64),
  edited_at    timestamptz,
  deleted_at   timestamptz
);

-- ---------------------------- 索引 ----------------------------
create index if not exists idx_evaluations_course on public.evaluations(course_id);
create index if not exists idx_evaluations_teacher on public.evaluations(teacher_id);
create index if not exists idx_evaluations_hidden on public.evaluations(is_hidden);
create index if not exists idx_resources_course on public.resources(course_id);
create index if not exists idx_resources_type on public.resources(type);
create index if not exists idx_tips_category on public.tips(category);
create index if not exists idx_guides_category on public.guides(category);
create index if not exists idx_questions_grade on public.questions(grade);
create index if not exists idx_answers_question on public.answers(question_id);
create index if not exists idx_answer_replies_answer on public.answer_replies(answer_id);

-- ============================================================
-- 举报：计数 +1，累计 3 次自动隐藏
-- ============================================================
create or replace function public.report_content(p_table text, p_id uuid, p_reason text default '')
returns table (report_count int, is_hidden boolean)
language plpgsql
security definer
as $$
declare
  v_count int;
  v_hidden boolean;
begin
  if p_table not in ('evaluations', 'resources', 'tips', 'guides', 'questions', 'answers', 'answer_replies') then
    raise exception 'unsupported table: %', p_table;
  end if;

  execute format(
    'update public.%I set report_count = coalesce(report_count, 0) + 1 where id = $1 returning report_count',
    p_table
  ) into v_count using p_id;

  if v_count is null then
    raise exception 'record not found';
  end if;

  if v_count >= 3 then
    execute format('update public.%I set is_hidden = true where id = $1', p_table) using p_id;
    v_hidden := true;
  else
    v_hidden := false;
  end if;

  -- 记录举报明细（便于后台复核）
  insert into public.reports(table_name, record_id, reason) values (p_table, p_id, p_reason);

  return query select v_count, v_hidden;
end;
$$;

create table if not exists public.reports (
  id         uuid primary key default gen_random_uuid(),
  table_name varchar(30),
  record_id  uuid,
  reason     text,
  created_at timestamptz default now()
);

-- ============================================================
-- Tips 赞同（防止重复计数由前端 localStorage 兜底，这里做累加）
-- ============================================================
create or replace function public.vote_tip(p_id uuid)
returns void
language sql
security definer
as $$
  update public.tips set vote_count = coalesce(vote_count, 0) + 1 where id = p_id;
$$;

create or replace function public.vote_answer(p_id uuid)
returns void
language sql
security definer
as $$
  update public.answers set vote_count = coalesce(vote_count, 0) + 1 where id = p_id;
$$;

create or replace function public.vote_reply(p_id uuid)
returns void
language sql
security definer
as $$
  update public.answer_replies set vote_count = coalesce(vote_count, 0) + 1 where id = p_id;
$$;

create or replace function public.vote_guide(p_id uuid)
returns void
language sql
security definer
as $$
  update public.guides set vote_count = coalesce(vote_count, 0) + 1 where id = p_id;
$$;

-- ============================================================
-- 课程评分汇总视图（便于前端直接读取）
-- ============================================================
create or replace view public.course_rating as
select
  c.id as course_id,
  count(e.id) filter (where e.is_hidden = false) as evaluation_count,
  round(avg(e.workload) filter (where e.is_hidden = false)::numeric, 1)       as avg_workload,
  round(avg(e.student_grade) filter (where e.is_hidden = false)::numeric, 1)  as avg_grade
from public.courses c
left join public.evaluations e on e.course_id = c.id
group by c.id;

-- ============================================================
-- 兼容升级：已建库补加「本人编辑令牌」相关列 + 评价的任课教师组合列（可重复执行）
-- ============================================================
do $$
declare t text;
begin
  foreach t in array array['evaluations','resources','tips','guides','questions','answers'] loop
    execute format('alter table public.%I add column if not exists owner_token varchar(64)', t);
    execute format('alter table public.%I add column if not exists edited_at timestamptz', t);
    execute format('alter table public.%I add column if not exists deleted_at timestamptz', t);
  end loop;
end $$;

alter table public.evaluations add column if not exists teacher_names text;
alter table public.evaluations add column if not exists course_category varchar(50);
alter table public.resources add column if not exists links jsonb;
alter table public.guides add column if not exists links jsonb;
alter table public.answers add column if not exists vote_count int default 0;
alter table public.answer_replies add column if not exists vote_count int default 0;
alter table public.answer_replies add column if not exists parent_id uuid references public.answer_replies(id) on delete cascade;

comment on column public.evaluations.owner_token is '匿名编辑令牌：提交时生成并写入本机，本人凭此修改/删除；列表查询一律不返回';

-- 兼容升级：resources.type 分类约束从旧值（四六级/网课推荐）更新为新值（试卷及习题），可重复执行
alter table public.resources drop constraint if exists resources_type_check;
alter table public.resources add constraint resources_type_check
  check (type in ('课件', '笔记', '教材', '作业模板', '复习建议', '试卷及习题'));

-- 兼容升级：tips.category 分类约束从旧值（食堂/打印/快递/交通）更新为新值（购物/美食/交通/娱乐/学习/其他），可重复执行
alter table public.tips drop constraint if exists tips_category_check;
alter table public.tips add constraint tips_category_check
  check (category in ('购物', '美食', '交通', '娱乐', '学习', '其他'));

-- ============================================================
-- RLS：anon 只读 + 受限插入；更新/删除仅 service_role
-- ============================================================
alter table public.teachers        enable row level security;
alter table public.courses         enable row level security;
alter table public.course_teachers enable row level security;
alter table public.evaluations     enable row level security;
alter table public.resources       enable row level security;
alter table public.tips            enable row level security;
alter table public.guides          enable row level security;
alter table public.questions       enable row level security;
alter table public.answers         enable row level security;
alter table public.answer_replies  enable row level security;
alter table public.reports         enable row level security;

-- 基础数据：所有人可读
do $$
declare t text;
begin
  foreach t in array array['teachers','courses','course_teachers'] loop
    execute format('drop policy if exists p_read_%s on public.%I', t, t);
    execute format('create policy p_read_%s on public.%I for select using (true)', t, t);
  end loop;
end $$;

-- 用户内容：可读（未隐藏的由前端过滤），可插入
do $$
declare t text;
begin
  foreach t in array array['evaluations','resources','tips','guides','questions','answers','answer_replies'] loop
    execute format('drop policy if exists p_read_%s on public.%I', t, t);
    execute format('create policy p_read_%s on public.%I for select using (true)', t, t);
    execute format('drop policy if exists p_insert_%s on public.%I', t, t);
    execute format('create policy p_insert_%s on public.%I for insert with check (true)', t, t);
  end loop;
end $$;

create policy p_insert_reports on public.reports for insert with check (true);
create policy p_read_reports on public.reports for select using (true);

-- ============ 可选注册：给内容表加 user_id（生产库增量升级用） ============
alter table public.evaluations     add column if not exists user_id uuid;
alter table public.resources       add column if not exists user_id uuid;
alter table public.tips            add column if not exists user_id uuid;
alter table public.guides          add column if not exists user_id uuid;
alter table public.questions       add column if not exists user_id uuid;
alter table public.answers         add column if not exists user_id uuid;
alter table public.answer_replies  add column if not exists user_id uuid;
