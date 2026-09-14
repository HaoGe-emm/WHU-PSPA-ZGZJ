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
  file_size        int default 0,    -- 字节，0 表示网盘链接
  uploader_name    varchar(50),
  uploader_contact varchar(100),     -- 联系方式（选填）
  vote_count       int default 0,    -- 点赞数（高赞在前）
  report_count     int default 0,
  is_hidden        boolean default false,
  created_at       timestamptz default now(),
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


-- 由 scripts/merge-evals.py 自动生成
-- 用法：在 Supabase → SQL Editor 中执行（需先执行 schema.sql）
-- 采用固定 UUID，重复执行不会产生重复数据（ON CONFLICT DO NOTHING）

BEGIN;

INSERT INTO public.teachers (id, name, title, department, research, email, intro) VALUES
  ('d680b208-c1c3-5a52-b93d-23f29185bcfc', '刘伟', '教授', '政治学与行政学系', '基层治理与地方政治，政治心理与行为，当代中国政治的运行机制', 'wu-liuwei@163.com', '刘伟，
1978年10月生，河南信阳人。武汉大学政治与公共管理学院院长，湖北政治建设研究院院长，湖北省政治学会会长，
教育部高等学校政治学类专业教学指导委员会委员
，
国家社科基金重大项目首席专家；三级教授，中外政治制度专业硕导、博导，政治学博士后流动站合作导师；武汉大学纪检监察研究院双聘导师；武汉大学学位评定委员会委员，武汉大学学术委员会委员；武汉大学弘毅学堂责任教授；武汉大学地方政治研究中心主任；
中国政治学会常务理事兼副秘书长、'),
  ('b462a4c5-63d9-5faa-b38b-ec60f0f8f6fa', '柳新元', '教授', '政治学与行政学系', '主要从事广义的政治经济学（包括古典政治经济学、马克思主义政治经济学、新政治经济学、比较政治经济学等）研究', 'xinyuanliu66@163.com', '男，1966年8月生。中共党员，湖北黄冈市人。1988年毕业于华中师范大学政法学院政教系，获法学学士学位。1991年毕业与武汉大学商学院，获经济学硕士学位。1991年7月被分配到武大政治理论系从事教学工作。1993年9月晋升为讲师，1999年9月晋升为副教授。其间，1997年考入武大商学院攻读经济学博士，2000年6月获得经济学博士学位；2001年2月在南京大学商学院理论经济学博士后流动站做在职博士后研究工作，2003年10月出站。20'),
  ('56c21f98-dcc5-56c5-ad52-94d672eae611', '吕普生', '教授', '政治学与行政学系', '为福利政治与公共服务、政治学基础理论、中国政府治理创新。国家社科基金
重大项目首席专家
，主持国家社会科学基金重大、一般、青年项目等10余项研究课题；出版专著2部，参撰著作5部；在《政治学研究》《民族研究》《中国行政管理》《中国软科学》《中国社会科学（内部文稿）》等刊物上发表学术论文50余篇。', 'lvpusheng@163.com', '个人简介
吕普生，男，1982年6月生，湖南宜章人，北京大学政治学博士，现为武汉大学政治与公共管理学院
教授
，政治学理论专业
博士生导师，珞珈青年学者，
入选湖北省高校马克思主义中青年理论家培育计划，兼任湖北政治建设研究院副院长，北京大学国家治理研究院兼职研究员。主要'),
  ('db127bf5-b2c9-53ed-adec-c3e695c75d5c', '申建林', '教授', '政治学与行政学系', '西方政治思想史、现当代西方政治理论、政治学理论与方法。', 'shenjianlin2000@163.com', '申建林，男，湖北浠水人，1966年10月出生，武汉大学政治与公共管理学院教授，政治学理论专业博士生导师，政治学与行政学系主任。1994年获武汉大学西方哲学专业硕士学位（硕士学位论文：《康德的自然目的和自由思想研究》，导师：邓晓芒教授），2004年获武汉大学政治学理论专业博士学位（博士学位论文：《西方自然法理论的演进》，导师：谭君久教授），2007年进入吉林大学法学院博士后流动站从事西方政治哲学和西方法哲学研究（博士后研究论题：《当代西方'),
  ('66b3e24c-825a-57e7-9d3c-a1cf91adcfcb', '叶娟丽', '教授', '政治学与行政学系', '政治学理论与方法、当代中国政治', 'yejuanli@whu.edu.cn', '教育背景
1986.09 – 1990.07 学士，武汉大学
导师：刘德厚
论文：试论宗族观念对农村基层政治社会生活的影响
1990.09 – 1993.07 硕士，武汉大学
导师：刘德厚
论文：中国宗族政治文化及其改造
1997.09 – 2002.06 博士，武汉大学
导师：刘德厚
论文：行为主义政治学方法论及其限度分析
2004.09 – 2005.08 访问学者，韩国汉阳大学亚太研究中心
合作导师：柳世熙（유세희）
2019.0'),
  ('10f02111-81e2-5f40-8c9f-fa0553e98179', '曹龙虎', '副教授', '政治学与行政学系', '政治学基础理论、政治概念史、发展政治学', 'caolonghu@whu.edu.cn', '教育经历
2011年9月——2015年7月，南京大学政府管理学院，政治学理论专业，获法学博士学位
2012年9月——2013年9月，威斯康星大学麦迪逊分校（
University of Wisconsin-Madison
），联合培养博士生
2009年9月——2011年7月，南京大学政府管理学院，政治学理论专业，获法学硕士学位
2005年9月——2009年7月，武汉大学政治与公共管理学院，政治学与行政学专业，获法学学士学位
工作经历
2'),
  ('c25c8af3-7f9e-57d1-80eb-73fb373661df', '陈刚', '副教授', '政治学与行政学系', '比较政治制度、比较政治的学科发展史、政治理论', 'chengang_wuhan@163.com', '教育经历
2001年——2005年，武汉大学政治与公共管理学院政治学理论专业，博士
1998年——2001年，武汉大学政治与公共管理学院中外政治制度专业，硕士
1994年——1998年，武汉大学政治与公共管理学院行政管理专业，学士
工作经历
2003年11月至今，武汉大学政治与公共管理学院
社会兼职
湖北省政治学会常务理事
讲授课程
《西方政治制度》（本科生，大类平台课）
《比较政治和政治制度》（研究生，学科通开课）
所获奖励
2025'),
  ('74d49a35-bbd2-5895-a5c2-4a9697c0fe6c', '陈浩宇', '副教授', '政治学与行政学系', '政治学理论，西方政治思想史，政治哲学，文艺复兴时期和现代早期的政治理论', 'chenhaoyu@whu.edu.cn', '教育经历
2016年9月——2020年7月，北京大学政府管理学院，政治学理论专业，获法学博士学位
2018年11月——2019年10月，牛津大学，联合培养博士生
2014年9月——2016年7月，北京大学政府管理学院，政治学理论专业，获法学硕士学位
2010年9月——2014年7月，北京大学元培学院，“政治学、经济学与哲学”专业，获法学学士学位
工作经历
2024年8月至今，武汉大学政治与公共管理学院，副教授、硕士生导师
2023年9月'),
  ('d04c0eb3-c47e-5d9b-88c7-5bc815cb310a', '杜姣', '副教授', '政治学与行政学系', '基层治理与地方政治、村民自治、农村政治学', 'dj90_dujiao@126.com', '教育经历
2014—2018年，华中科技大学公共管理学院，博士
2012—2014年，华中科技大学社会学院，硕士
2008—2012年，华中科技大学社会学院，学士
工作经历
2019年至今，武汉大学政治与公共管理学院
社会兼职
担任经济社会体制比较、中南大学学报（社会科学版）、公共行政评论、暨南学报（哲学社会科学版）、南京农业大学学报（社会科学版）等多个
CSSCI
来源期刊的审稿人
讲授课程
地方政府概论、
当代中国政府与政治'),
  ('eb9a1281-7cf9-5187-9977-ae528dbfbc0b', '冯川', '副教授', '政治学与行政学系', '农村社会与基层治理，城乡社会发展，国家政权建设', 'fengchuan28111@126.com', '教育经历
2014—2019年，日本东京大学综合文化研究科 博士
2011—2014年，华中科技大学社会学系 硕士
2009—2011年，华中科技大学外国语学院日语系 学士
2007—2011年，华中科技大学社会学系 学士
工作经历
2019—2023，武汉大学政治与公共管理学院 特聘副研究员
2024—   ，
武汉大学政治与公共管理学院 副教授
社会兼职
《中国农村经济》（CSSCI）匿名评审
《探索》（CSSCI）匿名评审
《公共'),
  ('d422d55d-7859-546b-96b4-f5a573c57cdc', '冯先祥', '特聘副研究员', '政治学与行政学系', '近代中国的政治学史。我不打算建构一套政治学人的系谱，叠加谁出版什么，何时与何地出版等细节，也不打算阐述他们的天下国家关怀以及学术成就。我希望从权力
/
知识的视角，分析政治学人的档案史料，理解近代中国政治学知识生产的脉络。我已经出版了多篇中、英文论文与书评，也正在学习
Python
以及数据分析的相', '', '于
2021
年
7
月加入武汉大学政治与公共管理学院，目前的职称是特聘副研究员。我的背景既有政治学，也有历史学。而两个学科的交汇处便是我的'),
  ('f58fb0da-6b5b-5b39-a76c-b6251f9f33bc', '付小刚', '讲师', '政治学与行政学系', '中国政治文化与政治思想', 'cwcccd@sina.com', '教育经历
2002年——2006年，就读于武汉大学政治学理论专业，获法学博士学位
1999年——2002年，就读于武汉大学中外政治制度专业，获法学硕士学位
1995年——1999年，就读于武汉大学行政管理学专业，获法学学士学位
工作经历
2006年，就职于武汉大学政治与公共管理学院。'),
  ('c16e5f13-5314-5f3c-b707-a70c643f6e1f', '朱海英', '讲师', '政治学与行政学系', '当代中国政治、社会科学研究方法、比较政治', 'longzhu76@yeah.net', '教育经历
2002年9月——2005年12月，就读于武汉大学政治与公共管理学院，政治学理论专业，获法学博士学位
1999年9月——2002年7月，就读于武汉大学政治与公共管理学院，中外政治制度专业，获法学硕士学位
1995年9月——1999年7月，就读于吉林大学行政学院，获法学学士学位
工作经历
2005年12月——，就职于武汉大学政治与公共管理学院，从事教学'),
  ('a69090c5-6e07-54e4-8743-71b968b16de8', '刘景南', '聘期制讲师', '政治学与行政学系', '为比较政治，国际关系，以及国际政治经济；研究兴趣包括全球化，国际贸易，国际和平与政治发展等。曾在《国际政治经济评论》和《东亚研究期刊》等海外高水平学术刊物上发表多篇论文。多次参与国际研究协会等海外学术机构主办的国际学术会议。并为《政治期刊》等高水平英文期刊担任审稿人。
教育经历
2015
年
9
月', 'jingnan@whu.edu.cn', '刘景南，男，于美国威斯康星大学密尔沃基分校获政治科学专业哲学博士学位，现为武汉大学政治与公共管理学院聘期制讲师。主要'),
  ('78d4df02-bd39-545f-816f-322e35006fec', '吴金兴', '聘期制讲师', '政治学与行政学系', '中国政治与政治；中国政府运行机制；府际协作；基层治理；社会保障', 'wujinxing119@163.com', '教育经历
2022年9月——2026年6月，南开大学周恩来政府管理学院，博士
2019年9月——2022年1月，清华大学公共管理学院，硕士
2011年9月——2015年7月，北京邮电大学自动化学院，学士
工作经历
2015年7月——2021年4月，厦门海关
2026年7月—至今，武汉大学政治与公共管理学院
社会兼职
南开大学中国政府发展研究中心兼职研究员
《公共管理评论》等期刊匿名审稿人
所获奖励
获第四届费孝通勤学奖优秀
硕士
论文提'),
  ('0d7cc830-253e-5446-b1ed-ce876244a204', '田可', '博士后', '政治学与行政学系', '魏晋南北朝隋唐史、中国传统政治制度与政治文化', 'renwentk@whu.edu.cn', '教育经历
2017.09—2021.12，武汉大学历史学院暨中国三至九世纪研究所，历史学博士
2011.09—2017.06，郑州大学历史学院人文学科实验班（本硕连读），历史学学士、硕士
工作经历
2022.01至今，武汉大学政治与公共管理学院重点资助博士后、助理研究员
讲授及担任助教的课程
本科生：《史学论文写作》（2018）、《政治学原理》（2022&2023）、《中国传统政治思想》（2023）课程助教
研究生：《中国古代政治制度史'),
  ('243ccabb-7726-5d1c-beae-68b041efe270', '张诗瑶', '博士后', '政治学与行政学系', '为纪检监察、党内法规、全面从严治党、行政法及地方法制、中国共产党、行政学及国家行政管理。参与国家社科基金重大研究专项项目、
中央纪委国家监委
委托课题、湖北省纪委委托课题多项，撰写多项涉及纪检监察和党内监督的研究报告。出版专著1部，主编专著1部，参与撰写著作1部，在《内蒙古社会科学》《党内法规研究》', 'zhangshy@whu.edu.cn', '张诗瑶，中共党员，法学博士。现任武汉大学政治与公共管理学院重点资助博士后。主要'),
  ('11fc6371-6797-5b8c-b29b-a69448d72e92', '阮建平', '教授', '国际关系学系', '主要从事美国对外战略、地缘政治和国际政治经济学研究。', '', '阮建平，经济学博士，武汉大学政治与公共管理学院教授。主要从事美国对外战略、地缘政治、国际政治经济学、极地海洋和中国外交研究。迄今为止，共发表专业学术论文60余篇、国际时事评论50余篇。出版专著2本，教材2本，参编3本，作为第一副主编编著4本。主持国家社科基金重大项目1项、重点项目1项、青年项目1项，教育部人文社科项目1项、湖北省社科项目2项以及其它项目若干项。作为子课题负责人参与社科基金重大项目5项、教育部重大项目5项、中国工程院重大咨'),
  ('786bad82-6159-570b-aef8-a3ef6fe79361', '封永平', '副教授', '国际关系学系', '主要从事地缘政治、美国外交与中美关系研究', 'fengyongping@whu.edu.cn', '封永平，河北邯郸人，法学博士，2006毕业于华东师范大学国际关系与地区发展研究院。现任武汉大学政治与公共管理学院国际关系学系副教授，2014年在美国美利坚大学访学，主要从事国际关系理论、美国外交与中美关系研究。参与撰写国家课题及学术著作多部，并在《国际政治科学》、《现代国际关系》、《国外社会科学》等专业刊物上发表学术论文十余篇。
教育经历
2014-2015  American University（美利坚大学），访问学者
2003-2'),
  ('b493719e-f2ad-53d5-894d-c4c2f1b4a6a3', '冯存万', '副教授', '国际关系学系', '欧洲一体化、中欧关系、气候外交、国际安全', 'cunwhu@163.com', '冯存万，山西太原人,1998年于东北大学获法学学士学位，2001年于武汉大学获法学硕士学位，2006年于武汉大学获法学博士学位。现任武汉大学政治与公共管理学院国际关系学系副教授，硕士研究生导师。
教育经历
2001.09-2006.07 武汉大学政治与公共管理学院，博士
1998.09-2001.07 武汉大学政治与公共管理学院，硕士
1994.09-1998.07 东北大学文法学院，学士
工作经历
2015.09-2016.09  英'),
  ('c7bc8227-0bd0-5f38-8baf-556008abefd0', '刘天阳', '副教授', '国际关系学系', '非传统安全（公共安全与反恐、文化安全、安全心理学、边疆安全等）
周边外交与次国家政府间外交', 'tianyang.l@vip.163.com', '教育经历
澳大利亚墨尔本大学    哲学博士
澳大利亚莫纳什大学    反恐怖主义研究硕士
澳大利亚悉尼大学     社会法学研究学士
工作经历
2019至今，武汉大学政治与公共管理学院
专业兼职
武汉大学欧美同学会副秘书长
中国国际关系学会经济外交研究分会会员
武汉大学经济外交中心研究员
PLoS ONE期刊编委会成员
Political Geography, Journal of Ethnic and Migration Studi'),
  ('924df0dc-94e0-5dc5-ab35-684bc4806949', '刘早荣', '副教授', '国际关系学系', '中国外交战略
中美关系  中美日三边关系', 'zaorongliu@whu.edu.cn', '教育经历
2001年9月——2008年6月，就读于武汉大学世界史专业，获史学博士学位
1990年9月——1993年6月，就读于武汉大学政治与行政学院中共党史专业，获法学硕士学位
1984年9月——1988年6月，就读于华中师范大学历史学专业，获文学学士学位
工作经历
1993年7月——至今，     武汉大学政治与公共管理学院      教学与'),
  ('f409e2f3-7f36-560a-9a9e-6e0d61123d0a', '申红果', '副教授', '国际关系学系', '当代英国外交，冷战国际史，二十世纪大国外交', '', '教育经历
2002-2005，南京大学专门史（国际关系史），历史学博士
1999-2002，华中师范大学世界史，历史学硕士
1995-1999，华中师范大学历史教育，历史学学士
工作经历
2005-2021，武汉大学政治与公共管理学院
学术交流
除参与学术会议外，2014年9月至2015年9月在英国布里斯托大学School of Sociology, Politics and International Studies访学。
讲授课程'),
  ('205f1976-0578-5464-b082-5bc81f270307', '邢瑞磊', '副教授', '国际关系学系', '国际关系理论，欧洲问题。
讲授课程
本科生课程：高级英语，全球治理概论
研究生课程：国际关系理论
学术交流
1. 2013年11月，上海，华东政法大学“比较视野下的全球治理”学术会议。
2. 2013年12月，武汉，“欧盟决策机制与中欧关系”。
3. 2014年8月，太原，新时期中国-中东欧关系与人', 'xingruilei@163.com', '2009年毕业于中国人民大学国际关系学院，获法学（政治学）博士学位；2009-2012年，上海华东政法大学博士后研究人员，华东政法大学政治学研究院讲师。现为武汉大学政治与公共管理学院国际关系学系副教授。读博期间，受联合培养博士生项目资助，先后在比利时布鲁塞尔自由大学(VUB)、联合国大学比较区域一体化研究所(UNU-CRIS)、欧洲学院和德国波恩大学欧洲问题研究中心（ZEI）等高校与研究机构访学和学习。主要'),
  ('73266c63-8287-547d-a710-d5eaeb2f4b5b', '刘旻玮', '特聘副研究员', '国际关系学系', '', 'liuminwei@whu.edu.cn', '教育经历
2016年9月——2021年7月，中国人民大学国际关系学院 博士
2018年11月——2019年11月，英国伦敦大学国王学院联合培养博士研究生
2013年9月——2015年7月，外交学院 硕士
2009年9月——2011年7月，上海交通大学国际与公共事务学院 学士
2007年9月——2011年7月，上海交通大学媒体与设计学院 学士
工作经历
2015年7月——2016年7月，就职于天津外国语大学滨海外事学院法学系，从事教学工作'),
  ('ee9ca595-87cd-5a46-be06-9e876015362b', '尹楠楠', '特聘副研究员', '国际关系学系', '为美国科技政策、新兴技术治理和东南亚地区安全。主持国家社会科学基金青年项目
1
项，参与国家社会科学基金重大项目、国家高端智库重大项目多项。在《美国研究》《南开学报（哲学社会科学版）》《国际政治研究》《国际安全研究》《国际展望》等期刊发表多篇文章，
1
篇被人大复印资料全文转载。
教育经历
2019', 'yinnannan1992@163.com', '尹楠楠，浙江大学历史学博士，厦门大学世界史博士后，武汉大学政治与公共管理学院特聘副研究员，浙江大学美国研究中心兼职研究员。主要'),
  ('27f4b7b3-5391-543e-8572-03bee625e0e3', '戴红霞', '讲师', '国际关系学系', '美国外交、中美关系', 'ylsyls321@163.com', '教育经历
1999年9月—2002年7月，就读于南京大学世界史专业，获博士学位
1996年9月—1999年7月，就读于陕西师范大学世界史专业，获硕士学位
1992年9月—1996年7月，就读于武汉大学分校历史系专业，获学士学位
工作经历
2002年7月至今，武汉大学，教师'),
  ('d4a51795-93fe-5e6a-a1b1-cea8f9c6ff35', '葛建廷', '讲师', '国际关系学系', '日本政治与外交；国际关系', 'katu@whu.edu.cn', '教育经历
2009年4月—2012年3月，就读于日本创价大学大学社会学专业，获博士学位
2007年4月—2009年3月，就读于日本创价大学社会学专业，获硕士学位
2002年9月—2006年7月，就读于日本杏林大学综合政策专业，获学士学位
工作经历
2012年7月至今，就职于武汉大学政治与公共管理学院
讲授课程
《当代日本政治与外交》 《东亚一体化概论》
所获奖励
日本国公益信托安田和风纪念亚洲青少年交流基金（YASUDA ASIAN F'),
  ('2cd7ca0b-de8e-5163-96e8-a58dd42cb90c', '何祥武', '讲师', '国际关系学系', '中国对外战略与对外关系研究
发展中国家研究', 'hawkman007@tom.com', '教育经历
2004年9月——2008年7月，复旦大学国际关系与公共事务学院（国际关系专业、中国对外战略与对外关系研究），法学博士
1999年9月——2002年7月，北京大学国际关系学院（国际政治学专业、南亚研究），法学硕士
1992年9月——1997年7月，北京大学国际关系学院，外交学与外事管理专业，法学学士
讲授课程
本科生课程：当代西方国际关系理论、发展中国家政治经济概论
指导国际关系理论、发展中国家概况等方面的学习问题'),
  ('a39c57d5-6895-50f8-840f-8c32a50a77ec', '黄贝', '聘期制讲师', '国际关系学系', '数字时代国际安全，中国海外利益安全，日本外交与中日关系', 'beihuang@whu.edu.cn', '教育经历
2020年9月—2024
年7月，
清华大学社会科学学院
国际关系学系
博士
2015年9月—2017
年9月，
日本庆应义塾大学
政
策与媒体研究
科
硕士
2014年9月—2017
年7月，
复旦大学国际关系与公共事务学院
国际政治系
硕士
2010年9月—2014
年9月，
复旦大学国际关系与公共事务学院
国际政治系
学士
工作经历
2024年7月至今，武汉大学政治与公共管理学院'),
  ('d7f43b71-39d5-5690-b316-28a72b13cb0c', '蔡琨', '博士后', '国际关系学系', '为全球价值链、地缘经济学、知识流动与创新网络研究等。在《
World Economy
》、《
China Economic Review
》、《
Scientific Data
》等期刊发表论文数篇，担任
World Economy
等期刊匿名审稿人。
教育经历
201
9
年
9
月
——
2
0', 'kuncai@whu.edu.cn', '蔡琨，对外经济贸易大学经济学博士毕业。武汉大学政治与公共管理学院国际关系学系重点资助博士后。主要'),
  ('aba2f2cf-c2a2-59c2-816b-f4e2976869b7', '黄可而', '博士后', '国际关系学系', '国际经济法、国际法与国际关系', 'keerhuang1997@gmail.com', '黄可而，中共党员，法学博士。现任武汉大学政治与公共管理学院弘毅博士后。主要研究领域为国际经济法、国际法与国际关系，研究兴趣包括国际经贸政策、投资争端解决、
经贸
补贴规制。在《中国法学（英文版）》《亚太法律评论》《亚洲
WTO
暨国际卫生法与政策期刊》《国际经贸探索》《亚洲国际法杂志》等期刊发表中英文论文数篇，参与撰写的智库报告多篇获有关部门采纳。
教育经历
2019/09-2024/06
，武汉大学法学院，国际法学，法学博士（硕博连读'),
  ('b481a3da-31fc-52cd-beb1-ccd68fd4b0cc', '刘唯哲', '博士后', '国际关系学系', '为国际法、国际海洋法。
刘唯哲参与国家社会科学基金重大专项等多项', 'kellyliu2017@163.com', '刘唯哲，女，90后，武汉大学理学/法学双学士、国际法学博士，美国乔治华盛顿大学法学硕士，现任武汉大学政治与公共管理学院博士后研究员，主要'),
  ('32581c86-d846-51c9-aec9-2951e8872ffe', '刘燚爽', '博士后', '国际关系学系', '国际贸易投资，绿色金融发展，气候政策评估', 'vanavampire@whu.edu.cn', '刘燚爽，中共党员，华中师范大学经济学和武汉大学法学双学士，武汉大学经济学硕士，武汉大学经济学博士。现武汉大学政治与公共管理学院博士后，主要研究领域为国际贸易投资、绿色金融发展、气候政策评估。迄今发表中英文期刊文章十余篇，获国家某部委批示一份。受邀担任Economic Analysis and Policy、Financial Innovation、International Review of Economics & Finance等S'),
  ('863a07a9-3355-52d7-a135-82f2e2181e15', '师亚楠', '博士后', '国际关系学系', '为外空法治、外空环境治理、新疆域治理、外空危机管控与治理等。
教育经历
2022年9月—2023年9月，剑桥大学劳特派特国际法中心，联合培养博士
2021年9月—2025年6月，武汉大学国际公法专业，博士学位
2018年9月—2021年6月，武汉大学国际法专业，硕士学位
2014年9月—2018年6', '1027@whu.edu.cn', '师亚楠，法学博士，现任武汉大学政治与公共管理学院重点资助博士后。主要'),
  ('62008dc6-76ab-5a8f-a0cd-6c12eaf38361', '操小娟', '教授', '行政管理系', '主要从事行政法学、土地政策和法规、环境政策和法规的教学和研究工作。', 'cxiaojuan2011@163.com', '操小娟，女，法学博士，武汉大学政治与公共管理学院教授，博士生导师。主要从事行政法学、土地政策和法规、环境政策和法规的教学和研究工作。近年来在《中国软科学》、《中国土地科学》等专业期刊上发表研究论文30余篇，出版专著1本，主持和参加纵向和横向课题9项。'),
  ('2934b8dc-f820-5c27-9ee8-0ddab71d22b8', '陈世香', '教授', '行政管理系', '专长于比较公共行政、公共文化服务与公共政策创新、国家应急管理体制比较', 'csxcsx1973@126.com', '陈世香，男，1973年12月出生，湖北鄂州人，教授，博士生导师，主要从事行政管理与公共政策专业教学与研究，专长于比较公共行政、公共文化服务与公共政策创新、国家应急管理体制比较等领域研究。现任武汉大学工会副主席（兼），
武汉大学
MPA教育中心主任，武汉大学政治与公共管理学院行政管理系主任，武汉大学地方政府公共服务创新研究中心主任，
兼任中国管理现代化研究会公共管理专业委员会理事会理事、湖北省公共管理专业学位研究生教育指导委员会委员兼秘书'),
  ('fe9f9b97-582e-5efe-9818-215f0b121c46', '丁煌', '教授', '行政管理系', '', 'dhfx@whu.edu.cn', '丁煌，法学（政治学）博士，公共管理学和国际法双学科博士生导师，武汉大学二级教授、“珞珈学者”特聘教授，曾任武汉大学政治与公共管理学院院长，现任武汉大学国家治理与公共政策研究中心主任、武汉大学机关事务管理研究中心主任、 湖北省改革智库-----武汉大学政府治理创新研究中心主任，兼任国务院学位委员会公共管理学科评议组成员兼联合召集人、全国公共管理专业学位研究生（MPA）教育指导委员会委员、国际行政科学专家委员会委员、中国行政管理学会常务理事'),
  ('bd04c03e-6c94-5e98-a60e-61266b515594', '容志', '教授', '行政管理系', '国家治理现代化、城市治理、应急管理', 'charlyrong@whu.edu.cn', '容志，男，
1980
年生，复旦大学管理学博士，武汉大学政治与公共管理学院教授，博士生导师。曾赴美国哈佛大学肯尼迪政府学院、加拿大阿尔伯塔大学商学院访学。在《政治学研究》、《管理世界》、《中国行政管理》、《光明日报》等国内外重要学术期刊、报刊上发表论文
100
余篇。出版专著
3
部，主编
1
部，合著
2
部。主持国家哲学社会科学基金项目、民政部重点委托项目和省部级哲学社会科学基金项目共
10
项，参与国家哲学社会科学基金重大项目、重'),
  ('db55803b-b43c-5846-aa22-3a5a2d2986d0', '上官莉娜', '教授', '行政管理系', '专业方向为城市基层治理、数字政府治理、公共政策的理论与实践。', '', '上官莉娜，女，武汉大学政治与公共管理学院行政管理系教授、博士生导师。2005年12月毕业于武汉大学法学院，获法学博士学位（宪法学与行政法学专业），法国雷恩政治学院访问学者。国家社科基金通讯评审专家和成果鉴定专家、教育部学位论文评审专家、湖北省行政管理学会常务理事、湖北省人民检察院特约检察员、湖北省政协提案委员会应用型智库专家、湖北省统战理论研究会理事、湖北省参政党理论研究专委会研究员、湖北省高校领导科学研究会理事、湖北省公共管理研究会理'),
  ('b743f398-d3ce-5d1b-90c8-9aafa4ab4f36', '吴湘玲', '教授', '行政管理系', '主要', '437633612@qq.com', '教授，博士生导师，1967年生，湖北通城人。2005年获武汉大学社会保障专业博士学位，1994年来武汉大学任教至今。1996年晋升为讲师，2001年晋升为副教授，2006年晋升为教授，现为武汉大学政治与公共管理学院行政管理系教师。主讲的本科生、研究生课程有：《公共管理学》、《非营利组织管理》、《公文写作》，是国家精品课程《公共管理学》、《行政学原理》的主讲教师之一。主要'),
  ('32e3a4cd-502b-52de-9c17-923c75850720', '常荔', '副教授', '行政管理系', '公共组织行为与人力资源管理、公共部门知识管理、人才战略与政策', 'lisa_chang@126.com', '教育经历
2008—2009
University of California, Berkeley
（美国加州大学伯克利分校），访问学者
1999—2002  管理学博士 华中科技大学管理学院
1996—1999  管理学硕士  武汉理工大学管理学院
1992—1996  工学学士  武汉理工大学材料科学与工程学院
工作经历
2002年7月至今，武汉大学政治与公共管理学院
社会兼职
湖北省智库国家治理与公共政策研究中心研究员
武汉大学机'),
  ('7d9ca0bd-cb72-55d8-9507-0fdeef09f473', '东晓', '副教授', '行政管理系', '', '', '东晓，女，1966年出生，管理学博士，副教授，硕士生导师，1997-2003年曾在日本学习和研究。主要方向为地方政府管理，公务员制度以及中日公共管理比较研究。先后在国内外学术专业期刊上发表论文二十余篇，参编教材一本，主持和参入纵向和横向课题6项。'),
  ('da0bd8b7-383c-5e5c-a6a4-c1e90608f1ff', '刘重春', '副教授', '行政管理系', '', 'zcliu007@sina.com', '刘重春，男，博士，现为武汉大学政治与公共管理学院行政管理系副教授。硕士毕业之后，曾在地方党政机关从事多年组织人事管理工作，熟悉中国行政管理的具体运作过程，积累了较丰富的实际工作经验。返回学校之后，主要研究中国政府组织人事管理，并承担本科生、研究生教学工作，开设的课程有“国家公务员制度”、“公文写作与处理”、“行政组织理论专题研究”。2007－2008年，受韩国高等教育财团资助，赴韩国延世大学作为期一年的访问学者。近年来，先后发表论文十余'),
  ('a122989e-fc4d-5301-bd5f-3c75efbf00e6', '楼笛晴', '副教授', '行政管理系', '地方治理，政治参与，地方人大，中国式现代化进程和政治文明发展等', 'dlou@whu.edu.cn', '楼笛晴，女，1978年出生，本科毕业于外交学院，博士毕业于Texas A&M University – College Station，合作导师Jon R. Bond与史天健教授（杜克大学），美国国家科学基金会研究奖励，优秀毕业生荣誉等。2008年始任美国新泽西州莱德大学（Rider University）政治学系助理教授，Pi Sigma Alpha全美政治学荣誉生联合会莱德大学分会指导老师，美国政治学学会会员，美国中西部政治学学会会'),
  ('e2e4d802-de09-5423-b721-d94d8122e1d3', '潘墨涛', '副教授', '行政管理系', '政府改革的理论与实践；精益政府理论与实践；组织文化；制度理论', 'pmt19861130@126.com', '潘墨涛博士，现任武汉大学政治与公共管理学院副教授。2017年毕业于国家行政学院，获公共管理博士学位，导师为李军鹏教授；2018至2021年于清华大学公共管理学院做博士后研究工作，合作导师为胡鞍钢教授、孟建军研究员。
教育经历
2014.9——2017.7  国家行政学院公共管理教研部，博士研究生
2010.9——2013.7  黑龙江大学政府管理学院，硕士研究生
2006.9——2010.7  黑龙江大学哲学与公共管理学院，本科生
工作'),
  ('97547b07-c082-5c38-b850-e7daf811fc74', '石书伟', '副教授', '行政管理系', '行政监督、政府法治、房地产与建筑工程管理。
研究方向
主要研究方向：行政监督、政府法治、房地产与建筑工程管理。', 'shisw0158@163.com', '石书伟，男，1968年12月30日出生，汉族，法学博士，副教授，武汉大学政治与公共管理学院教师。
主要'),
  ('721176d1-ef52-5fb5-bea6-a7ca6518e53a', '田蕴祥', '副教授', '行政管理系', '公共部门人力资源管理、劳动就业政策、社会政策、公私协力、台湾社会治理问题等', 'yhtien@whu.edu.cn', '教育经历
2005年9月——2008年10月，法国图尔大学管理学专业，获管理学博士学位
2004年9月——2005年7月，法国图尔大学管理学专业，获研究型管理学硕士学位
2004年1月——2004年8月，法国格勒诺布尔大学，法语中心进修
2001年9月——2003年7月，台湾东吴大学政治学专业，获社会科学硕士学位
1997年9月——2001年6月，台湾成功大学企业管理专业，获管理学学士学位
工作经历
2012年12月——至今，武汉大学政'),
  ('f8f72833-9e82-5a69-8fcb-125c533c09bd', '王少辉', '副教授', '行政管理系', '数字政府，数字治理，电子政务', 'shuiwang@whu.edu.cn', '教育经历
2015-2016，美国纽约州立大学奥尔巴尼分校，访问学者
2004-2007，武汉大学信息管理学院，管理学博士
2001-2004，武汉大学信息管理学院，管理学硕士
1995-1999，中南财经政法大学，法学学士
工作经历
2007年至今，武汉大学政治与公共管理学院任教
2011年至今，武汉大学地方政府公共服务创新研究中心研究员
社会兼职
湖北省公共管理研究会理事
湖北省行政管理学会理事
湖北省预算绩效管理评审专家
《电子政'),
  ('79933f42-c6c9-53f9-9d48-9e77779583a2', '向淼', '副教授', '行政管理系', '为地方治理与法治、行政执法与政府监管。主持国家社会科学基金青年项目、武汉大学自主', 'xiangmiao08@whu.edu.cn', '向淼，90后，中共党员，浙江大学法学学士、管理学博士，哈佛大学访问学者（博士联合培养项目），武汉大学政治与公共管理学院副教授，浙江大学社会治理研究院兼职研究员。主要'),
  ('b54c0da6-6890-5639-bcf8-1358e8246728', '戴鹏飞', '特聘副研究员', '行政管理系', '数字公共治理、政企合作、牵头机构工作机制', 'dpf19930313@163.com', '教育经历
2018年9月——2023年9月，吉林大学行政管理专业，管理学博士学位
2015年9月——2018年6月，华中师范大学政府经济学专业，法学硕士学位
2011年9月——2015年6月，南昌大学行政管理专业，管理学学士学位
工作经历
2026年6月——今，武汉大学政治与公共管理学院  副研究员
2023年12月——2026年4月，吉林大学行政学院  博士后
所获奖励
中国行政管理学会年会一等奖（
2020
）
中国行政管理学会年会'),
  ('683b0a0f-f86b-5453-8fc6-8e65989da68a', '杜梦冰', '特聘副研究员', '行政管理系', '公共政策、行为公共管理、数智公共治理', '', '杜梦冰，美国康奈尔大学（
Cornell University
）区域与城市规划（
City and Regional Planning
）硕士、香港城市大学（
City University of Hong Kong
）公共政策（
Public Policy
）博士，武汉大学政治与公共管理学院副研究员。研究领域为公共政策、行为公共管理、数智公共治理。相关成果发表于
Public Administration, Public Manag'),
  ('5bd522e5-b9b7-5cc7-9aa3-e2dc604c805b', '梁哲浩', '特聘副研究员', '行政管理系', '为数字公共治理、政治传播、行为公共管理。主持教育部人文社', '00036261@whu.edu.cn', '梁哲浩，华中科技大学管理学博士、博士后，香港城市大学访问学者（博士联合培养），武汉大学政治与公共管理学院特聘副研究员。主要'),
  ('061143e3-4fad-51c0-bfad-a3fa931c39ca', '黄菁', '讲师', '行政管理系', '公共政策分析、数字治理', 'jeanhuang@whu.edu.cn', '教育经历
2006年—2009年，武汉大学信息管理学院 管理学博士
2003年—2006年，武汉大学信息管理学院 管理学硕士
1999年—2003年，武汉大学信息管理学院 管理学学士、经济学学士
工作经历
2009年-2012年 浙江大学公共管理学院博士后、讲师
讲授课程
社会科学研究方法、社会调查原理与方法、行政学原理'),
  ('c06a1791-abd3-5a36-b69a-555cfce75f8c', '黄景驰', '讲师', '行政管理系', '公共财政（PPP和预算绩效评价），公共部门财务管理（政府会计、机关运行成本、政府资产管理与公共服务共享），政策分析与政策转移（文本分析、中英公共政策比较研究）', 'huangjc@whu.edu.cn', '教育经历
2006年——2011年，英国德蒙福特大学莱斯特商学院 博士
2003年——2004年，英国德蒙福特大学莱斯特商学院 硕士
1998年——2003年，英国考文垂大学 学士
工作经历
2013年——今，武汉大学政治与公共管理学院         讲师
2015年——今，武汉大学地方公共服务创新研究中心   研究员
2019年——今，武汉大学机关事务管理研究中心      研究员
社会兼职
湖北省财政厅、发改委PPP专家（政策、咨'),
  ('58dba47e-a0b1-5a2e-8e82-2ba5fb8e27f1', '吴乐艳', '博士后', '行政管理系', '为数据治理与科学计量学，研究兴趣包括公共数据治理、', '', '吴乐艳，中共党员，武汉大学管理学博士，荷兰莱顿大学联合培养博士，武汉大学政治与公共管理学院弘毅博士后。主要'),
  ('de04eb48-1b5b-5efa-a426-ea8360c18c3e', '肖舒婷', '博士后', '行政管理系', '为政治传播与政治心理、地方政府与政治。主持国家社会科学基金项目
1
项，参与国家社会科学基金重大项目及省部级', 'xiaost@whu.edu.cn', '肖舒婷，
1995
年
10
月生，湖南郴州人，武汉大学政治学博士，现为武汉大学政治与公共管理学院弘毅博士后。
主要'),
  ('dfe91049-ff78-548d-a8d4-ebf889fa6970', '孙菊', '教授', '公共事业管理系', '医药卫生体制改革理论与政策研究、卫生经济、医疗保障、健康治理', 'sunphh@126.com', '孙菊，教授，博士生导师，现任武汉大学健康研究院副院长，公共事业管理系系主任，兼任政协湖北省委员会社会和法制委员会应用型智库专家、湖北省民政服务标准化技术委员会委员、中国人民大学健康保障研究中心特聘研究员、国家医疗保障研究院华科基地特聘研究员、中国医疗保健国际交流促进会健康保障分会常务理事、中国医疗保健国际交流促进会基层卫生分会委员、中国卫生经济学会医疗保险专业委员会委员。2013-2014美国杜克大学全球健康研究中心访问学者。主要从事健'),
  ('f022af21-e53a-5cf8-b5c4-654daf8e693c', '姚强', '教授', '公共事业管理系', '卫生经济、卫生服务、健康保障、健康公平和科学计量学等', 'yaoqianghero@126.com', '姚强，管理学博士、武汉大学政治与公共管理学院教授、博士研究生导师，公共事业管理系副主任，武汉大学健康治理研究中心副主任，武汉大学社会保障研究中心、国家医疗保障研究院华科基地研究员，澳大利亚
La Trobe
大学访问学者。湖北省支付方式改革（
DRG/DIP
付费）省级专家，武汉市医保数据工作组成员。中国卫生经济学会卫生经济理论与政策专业委员会委员，中国医保研究会支付方式改革专委会委员，中国医保研究会药物经济学专委会委员，中国医药教育协'),
  ('e09b469f-293b-569f-9ad9-7e478573afac', '张亮', '教授', '公共事业管理系', '健康政策与管理、健康体系整合、医院管理、医疗保障、农村卫生管理', 'zhangliang@mails.tjmu.edu.cn', '1961年4月出生，汉族，河南省洛阳偃师人，二级教授、博士生导师，民建会员，享受国务院政府特殊津贴。主持研究课题50余项（其中国家自然科学基金重点项目1项、面上项目5），在国内外刊物发表论文450篇，出版学术著作及规划教材40多部，获中华医学科技奖卫生管理奖等国家、省部级科技奖若干项。
教学及获奖情况
1、主讲课程
本科生：《管理学基础》、《卫生事业管理》、《药品政策学》、《综合素质训练》
硕士生：《卫生政策与管理》、《卫生项目管理》'),
  ('923a800c-bac4-5c1c-b5e0-b7cd9f4fadc4', '高娟', '副教授', '公共事业管理系', '政府绩效评价与经济增长质量、卫生政策、公共事业管理', '59734886@qq.com', '高娟，女，管理学博士（2011）。
2011年于武汉大学政治与公共管理学院获得管理学博士学位。
2011年9月至2014年12月，于武汉大学信息管理学院从事博士后研究工作。
2015年1月至2019年7月，于武汉大学质量发展战略研究院从事政府绩效与经济增长质量等领域的研究。'),
  ('e31178a8-2388-5a83-9625-a141c85b9c24', '李伯阳', '副教授', '公共事业管理系', '老年人慢性病服务体系管理研究、连续性卫生服务研究、整合型健康服务体系研究
NCDs Service Management for Older People; Continuity of Care; Integrated Care', 'liboyang@whu.edu.cn', '本科至博士毕业于华中科技大学同济医学院，武汉大学政治与公共管理学院公共管理博士后；德国格赖夫斯瓦尔德大学访问学者；2021年至今武汉大学政治与公共管理学院硕士生导师，副教授；2019年至今任世界卫生组织西太区域办公室全民健康覆盖处顾问（目前为兼职顾问）；研究领域聚焦慢性病服务体系管理研究、连续性卫生服务研究、整合型健康服务体系研究；发表数十篇同行评议中英文学术论文、出版专著一部、参与编著多部著作和教材。Social Health and'),
  ('0945a633-e07f-58b9-b6a6-735e055475c1', '李小华', '副教授', '公共事业管理系', '卫生政策与管理、公共政策与管理', 'audrey321@sina.com', '教育经历
2009-2010
University of British Columbia
访问学者
2003-2004
University of Southampton
访问学者
2002-2007 武汉大学政治与公共管理学院，管理学博士
1995-1998 华东师范大学心理学专业，教育学硕士
1985-1989 华东师范大学心理学专业，教育学学士
工作经历
1989.6至今武汉大学政治与公共管理学院
社会兼职
中国卫生经济学会基层'),
  ('bb8a8429-87b5-5683-bc35-c61c69f93fe0', '石超明', '副教授', '公共事业管理系', '卫生政策与法规、国外公共事业管理理论与实践', 'scm1221@whu.edu.cn', '教育访学经历
2010-2011  美国肯塔基大学公共卫生学院、公共政策与事务学院，访问学者
2003-2006  法学博士，武汉大学政治与公共管理学院
1999-2002  经济学硕士，华中师范大学经济学院
1991-1995  法学学士，华中师范大学法商学院
工作经历
1995-1997湖北医科大学人文与社会学系
1997-2000 湖北医科大学卫生管理学院
2000-2003 武汉大学政治与行政学院
2004-至今 武汉大学政治与'),
  ('f388c994-8db4-5b13-a52c-a52b8ab0e7b7', '夏冕', '副教授', '公共事业管理系', '卫生经济与医院管理', '00009803@whu.edu.cn', '夏冕，女 ，中国共产党党员，1980年出生。华中科技大学管理学博士（2010），武汉大学师资博士后（2012），澳大利亚La trobe大学心理与公共卫生学院访问学者（2014）。武汉大学政治与公共管理学院副教授、硕士生导师，武汉大学健康治理研究中心副主任。中国卫生经济学会青委会委员，湖北省卫生事业管理委员会委员，武汉市卫生管理专委会委员。主要的教学与'),
  ('9d25bb56-337c-5136-bc5f-6e94dc5d703f', '李浩淼', '特聘副研究员', '公共事业管理系', '农村卫生政策与卫生管理；医疗保障；老年衰弱测量与治理', 'lihaomiao@whu.edu.cn', '教育经历
2014年9月--2019年6月，华中科技大学同济医学院医药卫生管理学院社会医学与卫生事业管理，管理学博士
2009年9月--2014年6月，武汉科技大学医学院预防医学，医学学士
工作经历
2019年6月——2021年7月，武汉大学人民医院，助理研究员
社会兼职
湖北省医疗保险研究会青年学者委员会委员；
国际期刊《Psychosomatic Medicine Research》青年编委；多个国内外期刊审稿人。
所获奖励
指导本'),
  ('bee42abc-64fb-5481-8231-73de36dd99e2', '孙杨', '讲师', '公共事业管理系', '主要要研究领域为社会医学与卫生事业管理，具体研究兴趣包括卫生系统管理与规制、卫生政策效果评估及全球健康治理等。', 'yangsun@whu.edu.cn', '孙杨，男，1983年9月出生，医学学士（2006）管理学博士（2011）。
2011年于华中科技大学同济医学院获管理学博士学位。2011年7月至2013年7月，北京大学中国卫生发展研究中心（CCHDS）从事博士后研究工作。曾在中山大学附属第一医院、广东省珠海市卫生局及卫生部医管司短期工作。'),
  ('0d8fe169-dec9-5601-bad4-8c6a6397ab60', '谢涛', '博士后', '公共事业管理系', '健康服务体系、机器学习、儿童和青少年健康及健康素养', 'xietaobask@whu.edu.cn', '谢涛，中共党员，管理学博士。现任武汉大学政治与公共管理学院弘毅博士后。主要研究领域为健康服务体系、机器学习、儿童和青少年健康及健康素养，研究兴趣包括医疗服务、公立医院管理、行为预测等。本人已发表期刊论文
11
篇，其中以第一作者分别于
Social Science & Medicine, Journal of affective disorders  BMC Public Health
期刊发表论文。另以共同第一作者发表
1
篇
SCI'),
  ('614a8884-3774-58ec-819c-110373d5c003', '李运华', '教授', '公共经济与社会保障系', '劳动法、社会保障法、卫生法、信托法和社会立法政策
参与立法项目
1.《就业促进法》
2.《社会保险法》
3.《港澳台居民在内地参保暂行办法》
4.《湖北省集体合同条例》
5.《湖北省实施<中华人民共和国工会法>办法》
6.《湖北省华侨权益保护条例》
7.《湖北省宗教事务条例》
8.《湖北省反家庭暴力', 'lee1898@whu.edu.cn', '李运华，民商法学博士，现任武汉大学社会保障研究中心法学教授，公共经济与社会保障专业博士生导师，卫生法和卫生政策研究所所长，湖北今天律师事务所资深执业律师。主要从事劳动法、社会保障法、信托法、卫生法和社会立法政策等领域的教学和研究工作。作为负责人主持完成10余项国家级-省部级课题研究，在核心期刊发表研究论文50余篇；参与近20件国家和地方立法的调研论证工作；代表性著作有《就业权研究》《社会保障国际冲突与协调合作法律研究》。
教育背景
19'),
  ('07169503-b190-5af9-a9de-e9dfd56d4f5c', '孟颖颖', '教授', '公共经济与社会保障系', '社会保障基本理论与政策；医疗保障与健康公平；养老保障与共同富裕；公共危机管理
通讯地址：
湖北省武汉市武昌区八一路299号武汉大学社会保障研究中心（邮编：430072）
研究方向
社会保障基本理论与政策；医疗保障与健康公平；养老保障与共同富裕；公共危机管理', 'mengyingying0903@126.com', '孟颖颖，管理学博士，武汉大学政治与公共管理学院教授、博士生导师，公共经济与社会保障系主任、
武汉大学人文社会科学优秀青年学者
、武汉大学珞珈青年学者。教育部人文社科重点研究基地武汉大学社会保障研究中心研究员，美国加州大学伯克利分校、香港中文大学访问学者。教育部公共管理类学科教学指导委员会劳动与社会保障专业分委员会委员；教育部学位与研究生教育发展中心通讯评议专家；马克思主义理论研究和建设工程重点编写教材《社会保障概论》编写组成员；湖北省重'),
  ('7107644b-ba8f-5497-9163-c0ebe4945671', '王增文', '教授', '公共经济与社会保障系', '社会保障理论与实践；贫困理论与实践；危机与风险管理', 'wzwlm922@163.com', '王增文，管理学博士、武汉大学政治与公共管理学院副院长，教授、博士生导师，国家级人才工程入选者，省楚天学者，教育部人文社科重点研究基地武汉大学社会保障研究中心主任，健康大数据与社会保障研究所所长，教育部高等学校公共管理类专业教学指导委员会委员，校学评委社科学部学评会委员，院教授委员会副主任委员、MPA教指委主任委员、学评会委员；瑞典Lund大学访问学者，先后破格晋升为副教授、教授。国家留学基金项目会评专家；国家自然科学基金、国家社会科学基'),
  ('5c10c04c-8ba8-5d34-aa31-901de1350206', '向运华', '教授', '公共经济与社会保障系', '社会保障政策与民生问题、危机管理与保险', 'xiangyunhua@163.com', '向运华，男，博士，教授、博士生导师。1972年11月生于湖北宜昌。1993年本科毕业于武汉大学经济学院金融与保险系，1999年研究生毕业于武汉大学经济学院（商学院）金融专业保险学方向，获经济学硕士学位，2003年毕业于武汉大学社会保障专业，获管理学博士学位。2010年中国社科院理论经济学博士后出站，2011年9月-2012年9月国家留学基金公派美国加州大学伯克利分校访问学者。1993年起任教于武汉大学，《社会保障研究》杂志副主编，《管理'),
  ('189a1ac3-de40-5357-a310-d39ce29617e2', '杨红燕', '教授', '公共经济与社会保障系', '长期护理保险；养老服务；
医疗保障
与公共财政', 'yhyhyang@yeah.net', '杨红燕，女，管理学博士，武汉大学政治与公共管理学院教授，博士生导师，教育部人文社会科学重点研究基地武汉大学社会保障研究中心“健康老龄化研究所”所长，国家医保局长期护理保险咨询专家、国家社会科学基金通讯评审专家、国家自然科学基金通讯评审专家、中国博士后科学基金评审专家、中国医疗保险研究会专家、湖北省医保局专家、河南省民政厅专家、湖北省财政厅专家、湖北省卫生经济学会理事、湖北省公共管理研究会理事、中国注册会计师，英国牛津大学访问学者。《公共'),
  ('76e2e5cc-f702-5b4c-b142-a6ff4885c97e', '张奇林', '教授', '公共经济与社会保障系', '社会保障理论与政策、医疗卫生政策、慈善与非营利组织、社会救助与社会福利', '', '张奇林，男，湖北洪湖人，管理学博士，武汉大学政治与公共管理学院教授、博导，公共经济与社会保障系主任，中国社会保障学会理事、教学委员会委员，中国慈善联合会学术委员会委员。主要研究领域：社会保障理论与政策、医疗卫生政策、慈善与非营利组织、社会救助与社会福利。近年来在《世界经济》、《中国软科学》、《美国研究》等刊物上发表学术论文五十余篇，著有《中华慈善事业》（合著，第二作者）、《美国医疗保障制度研究》、《中国医疗保障制度改革研究——以美国为借'),
  ('d3251c7e-07e5-5c01-8b03-86e90891dc23', '傅征', '副教授', '公共经济与社会保障系', '', '', '傅征，女，经济学博士，现任武汉大学社会保障研究中心（国家人文社会科学重点研究基地）专职研究员，武汉大学政治与公共管理学院公共经济与社会保障系副教授。具备经济学、数学和管理学等多学科背景，近年来主要从事定量分析方法及其应用、公共经济管理和社会保障等相关领域的教学研究工作。公开发表中英文学术论文18篇，出版教材1本，参译译著1部，作为子课题负责人（或主要参加者）参与多项重大课题。'),
  ('3f2c06e4-4436-5f9c-b8d6-183b333797d8', '洪丽', '副教授', '公共经济与社会保障系', '公共政策与共同富裕；养老保障；公共经济管理', 'vichong1101@163.com', '教育经历
2007.09——2010.06，武汉大学经济与管理学院，经济学博士
2002.09——2005.06，武汉大学经济与管理学院，经济学硕士
1998.09——2002.06，湖北大学商学院，管理学学士
工作经历
2018.09—2019.08，渥太华大学，访问学者
2014.06—至今， 武汉大学政治与公共管理学院，讲师、副教授
2012.06—2014.05，武汉大学政治与公共管理学院，师资博士后
2010.07—2012.'),
  ('ab246c68-ed91-5ab3-a990-8bd485c36482', '刘伟兵', '副教授', '公共经济与社会保障系', '养老保险、精算方法及系统理论方法的研究与应用', '83255272@qq.com', '教育经历
2005年——2008年 武汉大学水利水电学院 博士
2002年——2005年 武汉大学数学与统计学院 硕士
工作经历
2008年——至今 武汉大学政治与公共管理学院 副教授
讲授课程
《保险精算》、《系统方法及其应用》'),
  ('0a51676b-e232-51a8-b249-6dc25cf15a14', '薛惠元', '副教授', '公共经济与社会保障系', '为：社会保障理论与政策、养老保障、社会救助、社会保险精算、风险管理。近年来，出版学术专著1部，合著、参著10部，参编教材7部；在《中国软科学》《中国人口.资源与环境》《经济管理》《保险研究》《人民日报内参》、Energy Economics、The International Journal of', 'xuehuiyuan198204@163.com', '薛惠元，武汉大学管理学博士（2011），博士后（2013），美国佐治亚大学（The University of Georgia）公共与国际事务学院访问学者（2016.9-2017.8，国家留学基金委全额资助），“马工程”重点教材《社会保障概论》编写组成员。现为教育部人文社会科学重点研究基地武汉大学社会保障研究中心副主任、专职研究员，武汉大学政治与公共管理学院副教授、硕士生导师。曾任武汉大学政治与公共管理学院公共经济与社会保障系副系主任、'),
  ('a32b246a-8b7c-583f-a5f6-1b191892717a', '杨海文', '副教授', '公共经济与社会保障系', '', '', ''),
  ('b60d6a1a-25ab-588f-abec-993cca79988d', '张平', '副教授', '公共经济与社会保障系', '公共经济学，发展经济学', 'zpwhu@163.com', '教育经历
2007年-2010年，武汉大学经济与管理学院，经济学博士
工作经历
2012年至今，武汉大学政治与公共管理学院
2010年——2012年，复旦大学经济学院博士后
社会兼职
《经济学（季刊）》、《数量经济技术经济研究》、《经济科学》等期刊审稿人。
讲授课程
《政治经济学》（本科生专业必修课）
《中级宏观经济学》（本科生专业必修课）
《中国经济改革与政府经济管理》（研究生专业课）
《公共经济管理前沿问题研究》（研究生专业课）
所'),
  ('843e6462-7262-55ee-83f4-435474947aa6', '赵青', '副教授', '公共经济与社会保障系', '养老与医疗保障理论及政策分析；变革劳动力市场与社会保障改革', 'zhao.qing@whu.edu.cn', '教育经历
2013年——2017年，中国人民大学公共管理学院 博士
2015年——2016年，英国牛津大学联合培养博士研究生
2011年——2013年，中国人民大学公共管理学院 硕士
2007年——2011年，武汉大学政治与公共管理学院 学士
工作经历
2017年——2021年，武汉大学政治与公共管理学院博士后、特聘副研究员
社会兼职
China Economic Review
、
Journal of Aging & Social P'),
  ('99680c76-b045-576e-8686-54430784bd28', '黄汝婷', '特聘副研究员', '公共经济与社会保障系', '公共环境政策、环境公平、气候治理', 'huang@whu.edu.cn', '教育经历
2017年9月——2021年6月，就读于厦门大学能源经济学专业，获博士学位
2014年9月——2017年6月，就读于厦门大学能源经济学专业，获硕士学位
2010年9月——2014年7月，就读于江西财经大学经济学专业，获学士学位
工作经历
2021年8月——至今，
武汉大学政治与公共管理学院，特聘讲师、特聘副研究员'),
  ('997df946-39fc-532c-9d0d-fab845fc9b09', '马雪杨', '特聘副研究员', '公共经济与社会保障系', '劳动就业、生育和社会保障', 'xueyangma@yeah.net', '教育背景
2018.10
—
2022.3
澳大利亚悉尼大学
社会学和社会政策系
哲学博士
2015.9
—
2018.6
四川大学
社会保障系
管理学硕士
2011.9
—
2015.6
中国矿业大学
社会工作系
法学学士
工作经历
2022.10
-
2025.03
武汉大学
政治与公共管理学院博士后、助理研究员
2025.04
至今
武汉大学
政治与公共管理学院特聘副研究员'),
  ('9f1c5fb8-4500-59a0-b206-1591f38ab1f6', '刘俊宇', '讲师', '公共经济与社会保障系', '公共经济 资本市场', '', '教育经历
1999-2004 经济学博士 武汉大学经济与管理学院西方经济学专业
1996-1999 经济学硕士 武汉大学商学院金融工程专业
1992-1996 经济学学士 武汉大学管理学院国际金融专业
工作经历
2002年至今 武汉大学政治与公共管理学院教师
社会兼职
武汉大学社会保障研究中心专职研究员
湖北省公共管理研究会会员
讲授课程
《中级微观经济学》（本科生专业选修课）
《公共金融与投资》（本科生专业选修课）
所获奖励
湖北省公'),
  ('629255ff-513c-5857-9d3f-9f21c5a88ffa', '张郧', '讲师', '公共经济与社会保障系', '社会保险、养老产业、养老服务', '178211630@qq.com', '教育经历
2008年—2011年，武汉大学政治与公共管理学院 博士
2006年—2008年，武汉大学政治与公共管理学院 硕士
2002年—2006年，中国人民大学财政与金融学院 学士
工作经历
2019年3月—2019年8月，香港中文大学访问学者
2013年12月—2016年6月，武汉大学政治与公共管理学院博士后
2011年7月—2013年11月，国家开发银行湖北省分行客户经理
社会兼职
湖北省公共管理研究会理事
讲授课程
社会保险、社'),
  ('eaf1b399-6af2-5f23-97f8-98760a905684', '叶菁', '博士后', '公共经济与社会保障系', '包括长期护理保险、健康老龄化、老年人社会参与。曾主持教育部人文社科青年基金项目一项，参与多项国家自然科学基金及教育部规划基金项目。在Innovation in Aging、Scientific Reports等SCI/SSCI/CSSCI期刊发表论文多篇，并于重点出版社出版学术专著一部。参与撰写多份', '', '叶菁，95后，香港中文大学社会学学士、美国马里兰大学社会学博士，武汉大学政治与公共管理学院弘毅博士后。主要'),
  ('768488c5-d553-5218-b570-99570e534884', '陈新忠', '教授', '教育政策与管理系', '高等教育分流与社会分层流动、教育教学与高校管理、行业大学与产业强国', '00033619@whu.edu.cn', '陈新忠，男，1968年5月出生，河南新乡人，华中师范大学教育学院高等教育学专业2007级博士研究生。现任武汉大学政治与公共管理学院教授，博士生导师。国家社会科学基金重大项目首席专家、国家重大人才工程评审专家、中国社会科学评价研究院期刊评价专家，任湖北省高等学校领导科学研究会学术委员会委员等职，兼任多本学术期刊审稿专家，曾获湖北省第六次优秀高等教育'),
  ('9efafbe6-e8b2-5d8a-ad13-c263eb4782b5', '殷朝晖', '教授', '教育政策与管理系', '高等教育管理 教育与科技政策 比较教育', 'yinzhaohui@whu.edu.cn', '殷朝晖，教育学博士，武汉大学政治与公共管理学院教授，博士生导师。兼任中国现场统计研究会教育统计与管理学会理事，湖北省教育经济学会常务理事，湖北省教育法律与政策研究会常务理事等。在《比较教育研究》《中国高等教育》《教育发展研究》《教育科学》《清华大学教育研究》《国家教育行政学院学报》《江苏高教》《大学教育科学》《高校教育管理》《学位与研究生教育》《自然辩证法研究》《研究与发展管理》和《科学学与科学技术管理》等CSSCI期刊和 Comput'),
  ('6c514e4c-a805-54f4-b7c8-e95839df1457', '韩立龙', '副教授', '教育政策与管理系', '', '', ''),
  ('4806529f-22dc-55a4-b8a9-9b0ecdb04204', '王碧云', '副教授', '教育政策与管理系', '教育评价学、教育研究方法', '', '王碧云，毕业于北京师范大学教育管理专业，中共党员。
讲授课程
教育科学研究方法、高校教务管理、教育调查与统计、教育研究中的量化研究方法（基础）
社会兼职
湖北省高等教育学会会员
湖北省大学生学习学研究会理事
所获奖励
1.《中国电力教育发展战略研究》 中国高教学会第三届优秀高教'),
  ('195b58b6-766c-5e67-ad4a-56f602eaa9b5', '吴慧平', '副教授', '教育政策与管理系', '为比较教育研究、STEM教育研究、课程与教学研究。主持国家级项目3项，省部级项目2项，作为主要成员参加国家级、省部级项目6项。出版专著《西方大学的共同治理》（北京师范大学出版社，2010）译著《创新型教学的固定模式与即兴发挥》（社会科学文献出版社，2014年）在中国教育报、比较教育研究、学位与研究生', '', '吴慧平，女，教育学博士，2007年毕业于北京师范大学教育学院。现为武汉大学政治与公共管理学院副教授，主要'),
  ('50849cdb-1bf7-5fd4-b3e1-508718b8b04b', '吴青', '副教授', '教育政策与管理系', '基于科学计量的教育评价，高等教育，教育技术', 'wuqing@whu.edu.cn', '吴青，武汉大学政治与公共管理学院副教授，硕士生导师，计算机博士，教育经济与管理博士后，加拿大约克大学教育学院访问学者。
主讲课程
课程与教学研究方法专题、教育调查与统计、课程与教学理论专题、学习科学与技术'),
  ('6e888c83-73c1-57ef-8cfe-33ea05f2e2b3', '陈峥', '讲师', '教育政策与管理系', '为积极教育，教师专业发展。主持湖北省教育科学规划重点课题两项，专著一部，译著三部，在SSCI与CSSCI期刊发表多篇文章，数篇被人大复印资料转载。与中小学有广泛而深入的合作，致力于用', 'zhengzhengc2@qq.com', '陈峥， 香港中文大学教育学哲学博士，武汉大学政治与公共管理学院讲师，硕士生导师。主要'),
  ('fdce31ad-d2c6-59a0-aa26-0704159a57ff', '廖旭梅', '讲师', '教育政策与管理系', '为大学生学习与发展、高等教育管理。在《高等教育研究》《中国高教研究》《中国大学教学》等期刊发表学术论文多篇，出版专著《大学生自主学习：影响因素与有效路径》。主持全国教育科学“十三五”规划教育部青年课题“大学生自主学习能力提升工作坊构建与成效追踪研究”、基础学科拔尖学生培养计划
2.0
研究课题“拔尖', 'liaoxumei@whu.edu.cn', '廖旭梅，
1984
年生，江西赣州人。武汉大学政治与公共管理学院讲师。主要'),
  ('29588df1-36d7-5b10-a85e-9b2d562a989c', '胡艺玲', '博士后', '教育政策与管理系', '为高等教育政策与管理、高等教育数字化、高等教育评价。近年来，先后主持和参与全国教育科学“十四五”规划2021年度课题（国家一般项目）、教育部人文社会科学研究项目（一般项目）、华中师范大学研究生教育创新计划等多项课题，并撰写学术著作1部，在《研究生教育研究》等杂志发表10余篇文章。
教育背景
2019', '', '胡艺玲，90后，中共党员，华中师范大学教育学博士，武汉大学政治与公共管理学院重点资助博士后、助理研究员。主要')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.courses (id, code, name, credit, category, grade, syllabus, assessment, textbook) VALUES
  ('888f1386-84da-5bf0-ac6d-6a72423ff163', '3011031', '大学交际英语3', 0, '公共基础课', 0, '', '', ''),
  ('3e21e480-0b5d-5a22-b079-25fe3f4707bb', '3011032', '四史', 0, '公共基础课', 0, '', '', ''),
  ('ab22c1f4-b820-5587-8cc8-1453a5771d00', '3011033', '国家安全教育', 0, '公共基础课', 0, '', '', ''),
  ('84fcd9de-66ff-531c-a7d8-2093cab79cc7', '3011034', '高等数学E', 0, '公共基础课', 0, '', '', ''),
  ('97fec8dd-c086-5211-b201-85d445bdce66', '3011035', '思想道德与法治', 0, '公共基础课', 0, '', '', ''),
  ('75823166-e2d6-5ef7-bdde-cd2242d2c9c9', '3011036', '大学生心理健康', 0, '公共基础课', 0, '', '', ''),
  ('8dacc1c2-4564-5fec-b110-e7d42752972f', '3011037', '形势与政策', 0, '公共基础课', 0, '', '', ''),
  ('0eb07102-c599-5de0-88e5-a7f53299325d', '3011038', '素质体育1', 0, '公共基础课', 0, '', '', ''),
  ('a6925499-cbe4-554e-a3b3-decad72bf3f5', '3011039', '人文社科经典导引', 0, '通识必修课', 0, '', '', ''),
  ('eb0cb9ea-319e-5015-b344-54c68c974fd6', '3011040', '中国哲学智慧', 0, '通识选修课', 0, '', '', ''),
  ('00000000-0000-4000-8000-000000000226', '3011026', '经济学原理', 0, '跨学院专业课', 0, '', '', ''),
  ('00000000-0000-4000-8000-000000000201', '3011001', '政治学原理', 0, '专业必修课', 0, '', '', ''),
  ('391aff59-0add-5748-bf37-ffccea986946', '3011041', '大学交际英语4', 0, '公共基础课', 0, '', '', ''),
  ('f0c16a24-f48c-5847-bae6-90549b062ac2', '3011042', '管理学', 0, '公共基础课', 0, '', '', ''),
  ('54a88436-eb4e-5f15-97b0-62f21ba5d9bf', '3011043', '军事理论与技能', 0, '公共基础课', 0, '', '', ''),
  ('d61ba187-e10b-52cc-8bb7-e64566e75faa', '3011044', '线性代数B', 0, '公共基础课', 0, '', '', ''),
  ('5192b3bb-380e-56e7-9033-0702f9f09094', '3011045', '概率论与数理统计B', 0, '公共基础课', 0, '', '', ''),
  ('e4f552e6-62bd-581a-a9c6-73f840671dbb', '3011046', '马克思主义基本原理', 0, '公共基础课', 0, '', '', ''),
  ('c5803ab1-3b0f-53a6-aa36-49b1b4870aa1', '3011047', '中国近现代史纲要', 0, '公共基础课', 0, '', '', ''),
  ('03785b36-1b08-5025-8abe-4fde364e3622', '3011048', '大思政实践课', 0, '公共基础课', 0, '', '', ''),
  ('dc4f8fd7-b1be-5406-8d21-f495cb295872', '3011049', '素质体育2', 0, '公共基础课', 0, '', '', ''),
  ('925e23ec-8d41-5c7f-b4af-46d07b39c70f', '3011050', '中国精神导引', 0, '通识必修课', 0, '', '', ''),
  ('0c3df9fe-fa4e-528c-9b67-2e9359ccc761', '3011051', '自然科学经典导引', 0, '通识必修课', 0, '', '', ''),
  ('00000000-0000-4000-8000-000000000211', '3011011', '公共经济学', 0, '专业必修课', 0, '', '', ''),
  ('e6c3d705-b2dd-5851-85f3-f7f7dbda6b60', '3011052', '社会科学研究方法', 0, '专业必修课', 0, '', '', ''),
  ('29dddc18-6dae-502b-a4ec-eca37a8ca74f', '3011053', '公共管理', 0, '专业必修课', 0, '', '', ''),
  ('39aa461c-e7ca-52c2-a836-da42cd628025', '3011054', '非遗艺术之美', 0, '通识选修课', 0, '', '', ''),
  ('e62aa4a0-a368-5907-bc97-3ab51797f27d', '3011055', '文学概论', 0, '跨学院专业课', 0, '', '', ''),
  ('dce4cc63-7e8f-5951-89a7-8e37a4d90866', '3011056', '魅力化学', 0, '跨学院专业课', 0, '', '', ''),
  ('577beb70-4263-541d-aef1-c4229fdd09f2', '3011057', '数据科学导论B', 0, '公共基础课', 0, '', '', ''),
  ('1795172b-8e3f-54dc-b144-604f53df7aec', '3011058', '习近平新时代中国特色社会主义思想概论', 0, '公共基础课', 0, '', '', ''),
  ('24158f51-1ff2-5d6e-8be0-40e3cf167fdd', '3011059', '数字政府概论', 0, '专业必修课', 0, '', '', ''),
  ('1c6b0071-0a73-5d2a-a4e0-628a3fe733b4', '3011060', '现代国际关系', 0, '专业选修课', 0, '', '', ''),
  ('c20f9b30-4c6d-5682-ad1d-136a9622bcd2', '3011061', '政治人类学', 0, '专业选修课', 0, '', '', ''),
  ('95032857-c3a2-5bef-99b7-2d04b7137898', '3011062', '决策理论与方法', 0, '专业必修课', 0, '', '', ''),
  ('ee3e837c-1229-5dec-93d3-04a68db9631f', '3011063', '行政学原理', 0, '专业必修课', 0, '', '', ''),
  ('49371c4d-2363-582f-a7a6-e99e01491ceb', '3011064', '世界经济概论', 0, '专业选修课', 0, '', '', ''),
  ('15d728c2-1478-5940-9282-6246a7e4f865', '3011065', '公共组织财务管理', 0, '专业选修课', 0, '', '', ''),
  ('00000000-0000-4000-8000-000000000204', '3011004', '当代中国政府与政治', 0, '专业必修课', 0, '', '', '')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.course_teachers (course_id, teacher_id, semester) VALUES
  ('00000000-0000-4000-8000-000000000226', '3f2c06e4-4436-5f9c-b8d6-183b333797d8', '2024-2025-1'),
  ('00000000-0000-4000-8000-000000000226', '683b0a0f-f86b-5453-8fc6-8e65989da68a', '2024-2025-1'),
  ('00000000-0000-4000-8000-000000000201', '66b3e24c-825a-57e7-9d3c-a1cf91adcfcb', '2024-2025-1'),
  ('00000000-0000-4000-8000-000000000201', '56c21f98-dcc5-56c5-ad52-94d672eae611', '2024-2025-1'),
  ('00000000-0000-4000-8000-000000000201', 'c25c8af3-7f9e-57d1-80eb-73fb373661df', '2024-2025-1'),
  ('00000000-0000-4000-8000-000000000211', 'b462a4c5-63d9-5faa-b38b-ec60f0f8f6fa', '2024-2025-1'),
  ('e6c3d705-b2dd-5851-85f3-f7f7dbda6b60', '0945a633-e07f-58b9-b6a6-735e055475c1', '2024-2025-1'),
  ('e6c3d705-b2dd-5851-85f3-f7f7dbda6b60', 'bee42abc-64fb-5481-8231-73de36dd99e2', '2024-2025-1'),
  ('e6c3d705-b2dd-5851-85f3-f7f7dbda6b60', 'c16e5f13-5314-5f3c-b707-a70c643f6e1f', '2024-2025-1'),
  ('e6c3d705-b2dd-5851-85f3-f7f7dbda6b60', '061143e3-4fad-51c0-bfad-a3fa931c39ca', '2024-2025-1'),
  ('29dddc18-6dae-502b-a4ec-eca37a8ca74f', '923a800c-bac4-5c1c-b5e0-b7cd9f4fadc4', '2024-2025-1'),
  ('24158f51-1ff2-5d6e-8be0-40e3cf167fdd', 'f8f72833-9e82-5a69-8fcb-125c533c09bd', '2024-2025-1'),
  ('1c6b0071-0a73-5d2a-a4e0-628a3fe733b4', '27f4b7b3-5391-543e-8572-03bee625e0e3', '2024-2025-1'),
  ('c20f9b30-4c6d-5682-ad1d-136a9622bcd2', 'eb9a1281-7cf9-5187-9977-ae528dbfbc0b', '2024-2025-1'),
  ('95032857-c3a2-5bef-99b7-2d04b7137898', 'a122989e-fc4d-5301-bd5f-3c75efbf00e6', '2024-2025-1'),
  ('00000000-0000-4000-8000-000000000211', 'dfe91049-ff78-548d-a8d4-ebf889fa6970', '2024-2025-1'),
  ('00000000-0000-4000-8000-000000000211', 'c06a1791-abd3-5a36-b69a-555cfce75f8c', '2024-2025-1'),
  ('ee3e837c-1229-5dec-93d3-04a68db9631f', 'fe9f9b97-582e-5efe-9818-215f0b121c46', '2024-2025-1'),
  ('ee3e837c-1229-5dec-93d3-04a68db9631f', '79933f42-c6c9-53f9-9d48-9e77779583a2', '2024-2025-1'),
  ('ee3e837c-1229-5dec-93d3-04a68db9631f', '2934b8dc-f820-5c27-9ee8-0ddab71d22b8', '2024-2025-1'),
  ('ee3e837c-1229-5dec-93d3-04a68db9631f', 'da0bd8b7-383c-5e5c-a6a4-c1e90608f1ff', '2024-2025-1'),
  ('ee3e837c-1229-5dec-93d3-04a68db9631f', '061143e3-4fad-51c0-bfad-a3fa931c39ca', '2024-2025-1'),
  ('ee3e837c-1229-5dec-93d3-04a68db9631f', 'f8f72833-9e82-5a69-8fcb-125c533c09bd', '2024-2025-1'),
  ('49371c4d-2363-582f-a7a6-e99e01491ceb', '11fc6371-6797-5b8c-b29b-a69448d72e92', '2024-2025-1'),
  ('15d728c2-1478-5940-9282-6246a7e4f865', 'c06a1791-abd3-5a36-b69a-555cfce75f8c', '2024-2025-1')
ON CONFLICT DO NOTHING;

INSERT INTO public.evaluations (id, course_id, teacher_id, teacher_name, teacher_names, course_category, user_identity, student_grade, assessment, workload, comment, advice, is_anonymous, created_at, report_count, is_hidden) VALUES
  ('e6c16326-745a-5c44-8e1e-0f35ae851c48', '888f1386-84da-5bf0-ac6d-6a72423ff163', null, '邓芳玲', '邓芳玲', '公共基础课', '政管同学_2025001', '87', '闭卷考试 小测 小组作业 口语测试 网课和网上刷题  写作文  考勤', 5, '慢班英语，和快班比稍微简单，但是和快班比更不容易考高分（学校规定的比例）考试题很难，但是不用怀疑自己的水平。事情超级多。很累', '1，不要买二手课文教材，因为每一个教材后面都有一次性的码，网上做题必须用新书的码，老书的不行。2，网上的题可以在QQ群里找人自动化刷，也可以买答案，微信公众号：高校教材课后答案也有部分免费答案；考试的听力会从网上题目的音频中选几个，但是问的问题不一样，建议弄懂每一段音频的意思3，红黄蓝绿色的阅读题这几本书最好买已经写完的二手，可以少写作业。考试的阅读题会从中选择一篇原文，但是问的题目不一样', true, '2026-09-11T01:00:42.691339+00:00', 0, false),
  ('92b0d283-5a96-565b-a99b-03421f911946', '3e21e480-0b5d-5a22-b079-25fe3f4707bb', null, 'aa', 'aa', '公共基础课', '政管同学_2025002', '95', '网课 线上考试', 1, '四选一就可以了，很水，好拿分', '可以找人刷课，也可以自己在GitHub上找刷课插件，考试千万不要用ai搜题，要在QQ群里买答案，因为ai的答案很多都不对，只用ai得分很低', true, '2026-09-11T00:59:42.691339+00:00', 0, false),
  ('f48dcd86-490e-5342-af23-8d92f878edb6', 'ab22c1f4-b820-5587-8cc8-1453a5771d00', null, 'aa', 'aa', '公共基础课', '政管同学_2025003', '80', '网课 线上考试', 1, '。。。', '可以找人刷课，也可以自己在GitHub上找刷课插件，考试可以偷偷用豆包，线上考试很容易忘，一定记得时间', true, '2026-09-11T00:58:42.691339+00:00', 0, false),
  ('3e943593-511f-5ed6-a86e-8061b8996180', '84fcd9de-66ff-531c-a7d8-2093cab79cc7', null, '安丰稳', '安丰稳', '公共基础课', '政管同学_2025004', '100', '作业 期中开卷考试 期末闭卷 不点名', 3, '很多同学听不懂安老师的口音，一句话都不懂', '好好做作业，看B站宋浩，复习做往年试卷', true, '2026-09-11T00:57:42.691339+00:00', 0, false),
  ('fd8a5a4e-9da7-5936-b37e-e6b18afa535e', '97fec8dd-c086-5211-b201-85d445bdce66', null, '陈武', '陈武', '公共基础课', '政管同学_2025005', '90', '小组拍视频，闭卷考试 考勤', 2, '会发红包，水课，考试前老师会划范围，背一下就行了', '背', true, '2026-09-11T00:56:42.691339+00:00', 0, false),
  ('424c6303-71cb-511d-88cb-4ec521b43051', '75823166-e2d6-5ef7-bdde-cd2242d2c9c9', null, '聂玉秀', '聂玉秀', '公共基础课', '政管同学_2025006', '88', '开卷考试（写自己的成长心路历程）一次小组作业 考勤', 1, '水课，但是分数背刺我了', '', true, '2026-09-11T00:55:42.691339+00:00', 0, false),
  ('81fc4c3e-7c20-5dbd-ab23-60ea08345f76', '8dacc1c2-4564-5fec-b110-e7d42752972f', null, '辅导员', '辅导员', '公共基础课', '政管同学_2025007', '90', '考勤 看老师安排', 1, '会讲一些保研考公就业之类的政策，最好去听', '', true, '2026-09-11T00:54:42.691339+00:00', 0, false),
  ('a78fd870-7cf0-58bb-9088-77680a57bf4f', '0eb07102-c599-5de0-88e5-a7f53299325d', null, '覃寅寅', '覃寅寅', '公共基础课', '政管同学_2025008', '93', '早上六点去排练，校运动会上表演', 5, '结课早，因为每天都排练，运动会后就结课。分给的高（辛苦分） 这种排练课随机分布，如果不想上，就换普通的课（练太极）', '', true, '2026-09-11T00:53:42.691339+00:00', 0, false),
  ('74b4a2af-cea6-5283-bedf-6f0b2bd86b42', 'a6925499-cbe4-554e-a3b3-decad72bf3f5', null, '张晶', '张晶', '通识必修课', '政管同学_2025009', '84', '考试现场写论文，可以带教科书。小班讨论 出勤 小组展示 作业（包括但不限于每人脱稿演讲、辩论、情景剧等等）', 5, '听天由命吧，我特别积极，还是分很低，主要靠运气。事情特别多，导引课我恨你，你毁了我的大一', '', true, '2026-09-11T00:52:42.691339+00:00', 0, false),
  ('6cbcb4c7-3595-5bc4-964c-5f9cd41e1d7c', 'eb0cb9ea-319e-5015-b344-54c68c974fd6', null, '储昭华', '储昭华', '通识选修课', '政管同学_2025010', '91', '两次考勤，纸上写名字和学号（一次是运动会晚上，一次是下大雨，感觉老师就是看看你有没有诚意，可以请同学代签） 两篇论文 可ai不查重', 1, '中华文化模块，事少给分高。讲的是儒法墨道的学说，老师知识渊博，鞭辟入里，在PPT外延伸了很多东西，和高中知识不太一样，让人耳目一新（也有可能是因为我才疏学浅）', '', true, '2026-09-11T00:51:42.691339+00:00', 0, false),
  ('40e85b32-ec54-531f-b79d-951654d2e504', '00000000-0000-4000-8000-000000000226', '3f2c06e4-4436-5f9c-b8d6-183b333797d8', null, '洪丽;杜梦冰', '专业必修课', '政管同学_2025011', '92', '平时作业 考勤 闭卷考试 （坐在前两排杜老师可能会加分）', 4, '老师们很好，课很难，像政治+数学物理', '好好听课 好好写作业，考试会从作业里面选题目。注重理解，不注重背，B站看网课', true, '2026-09-11T00:50:42.691339+00:00', 0, false),
  ('d0fd7a26-307b-56d2-b56b-35262048e767', '00000000-0000-4000-8000-000000000201', '66b3e24c-825a-57e7-9d3c-a1cf91adcfcb', null, '叶娟丽;吕普生;陈刚', '专业必修课', '政管同学_2025012', '92', '两篇论文 小组展示 作业 读书（读书报告最好选中国历代政治得失这本书，因为以后其他老师的课也可以选这本书，可以直接把这一次的报告交上去 嘿嘿嘿） 课堂发言 考勤 闭卷考试', 4, '本院新生导引课，很好得分', '', true, '2026-09-11T00:49:42.691339+00:00', 0, false),
  ('c08ed64b-8dac-5bac-9cfc-947c61f53ca3', '391aff59-0add-5748-bf37-ffccea986946', null, '邓芳玲', '邓芳玲', '公共基础课', '政管同学_2025013', '87', '闭卷考试 小测 小组作业 口语测试 网课和网上刷题  写作文  考勤', 3, '不出意外和上学期是同一个老师', '同大学交际英语3', true, '2026-09-11T00:48:42.691339+00:00', 0, false),
  ('e8e3c0c3-3dfa-5abf-ab93-de6a59f4de33', 'f0c16a24-f48c-5847-bae6-90549b062ac2', null, '温兴琦', '温兴琦', '公共基础课', '政管同学_2025014', '82', '闭卷考 小组报告 作业 考勤 企业参观', 2, '得分难，可以学其他东西，打游戏玩手机不要被发现，否则老师会一直点你的名，还会找你谈话', '', true, '2026-09-11T00:47:42.691339+00:00', 0, false),
  ('1f5d1c9d-5bda-5579-b71f-788fe28d993d', '54a88436-eb4e-5f15-97b0-62f21ba5d9bf', null, '陆保生', '陆保生', '公共基础课', '政管同学_2025015', '90', '军训分+闭卷考试分', 1, '事少 给考试范围  水课', '', true, '2026-09-11T00:46:42.691339+00:00', 0, false),
  ('7f5f0e28-3ea3-5b48-b458-1e267c3217c9', 'd61ba187-e10b-52cc-8bb7-e64566e75faa', null, '涂振汉', '涂振汉', '公共基础课', '政管同学_2025016', '90', '作业+闭卷考试', 3, '老师讲课很认真耐心', '好好做作业，看B站，复习做往年试卷', true, '2026-09-11T00:45:42.691339+00:00', 0, false),
  ('8b01f54e-0533-5bb1-8dcf-4af74b0d0d22', '5192b3bb-380e-56e7-9033-0702f9f09094', null, '李姗娜', '李姗娜', '公共基础课', '政管同学_2025017', '74', '作业+闭卷考试', 3, '老师讲课很认真耐心', '好好做作业，看B站，复习做往年试卷，我那一年的题目超级难，所以有余力的话，做一些理工科线代的题目吧', true, '2026-09-11T00:44:42.691339+00:00', 0, false),
  ('4bcbeb20-2710-52fe-babe-faaefea08e3d', 'e4f552e6-62bd-581a-a9c6-73f840671dbb', null, '龚玉敏', '龚玉敏', '公共基础课', '政管同学_2025018', '90', '作业+闭卷考试，考勤', 1, '事少给分高，考勤少，这个老师划范围，其他老师有的不划', '可以在网上买整合资料，买3块钱以下的，贵的根本不值', true, '2026-09-11T00:43:42.691339+00:00', 0, false),
  ('fb02471c-972d-5287-9055-14eb30e055fa', 'c5803ab1-3b0f-53a6-aa36-49b1b4870aa1', null, '卢勇', '卢勇', '公共基础课', '政管同学_2025019', '92', '小组展示 作业 每个人都要做PPT讲一个近代中国人物，翻转课堂（一个小组要讲40min）闭卷考试 考勤', 5, '个人PPT和40min的翻转课堂很痛苦', '', true, '2026-09-11T00:42:42.691339+00:00', 0, false),
  ('3cc1b16e-48f6-5e8e-979f-cca76177c04a', '03785b36-1b08-5025-8abe-4fde364e3622', null, '赵天鹭', '赵天鹭', '公共基础课', '政管同学_2025020', '95', '暑期项目+开学小组PPT展示', 2, '给分很好，不用害怕写项目书', '', true, '2026-09-11T00:41:42.691339+00:00', 0, false),
  ('492f5783-6cc8-501e-b74c-ab72c02c4e8e', 'dc4f8fd7-b1be-5406-8d21-f495cb295872', null, '崔德刚', '崔德刚', '公共基础课', '政管同学_2025021', '94', '出勤 （每次都点名）太极拳 乐跑 体测', 2, '老师很好，如果该学期规定的是把立定跳远和50m的成绩作为最终成绩的一部分的话，老师会放水', '', true, '2026-09-11T00:40:42.691339+00:00', 0, false),
  ('328be965-ec6f-5de3-acf4-14dfd5bea0e6', '925e23ec-8d41-5c7f-b4af-46d07b39c70f', null, '谢皓', '谢皓', '通识必修课', '政管同学_2025022', '90', '忘了，但是比人文导引事少，有课堂小测', 3, '比人文和自然导引强一点', '导引课我恨你', true, '2026-09-11T00:39:42.691339+00:00', 0, false),
  ('1fe808f9-59ed-559d-ae2a-8bed152694bb', '0c3df9fe-fa4e-528c-9b67-2e9359ccc761', null, '黄劲松', '黄劲松', '通识必修课', '政管同学_2025023', '87', '经常小班研讨，和人文导引差不多', 5, '听天由命吧，我特别积极，还是分很低，主要靠运气。事情特别多，导引课我恨你', '导引课我恨你', true, '2026-09-11T00:38:42.691339+00:00', 0, false),
  ('b2d3a277-1dc4-5dfc-bc1a-99b3e71464cc', '00000000-0000-4000-8000-000000000211', 'b462a4c5-63d9-5faa-b38b-ec60f0f8f6fa', null, '柳新元', '通识选修课', '政管同学_2025024', '93', '不考勤 无作业 考试可以用手机', 1, '注意这是通识课，不是那个专业课。柳老师特别好，很爱护政管院的学生，只要写的多，就分高', '不用复习', true, '2026-09-11T00:37:42.691339+00:00', 0, false),
  ('88025a24-7a11-57cd-888e-926d5db02f37', 'e6c3d705-b2dd-5851-85f3-f7f7dbda6b60', '0945a633-e07f-58b9-b6a6-735e055475c1', '夏守智', '李小华;孙杨;朱海英;夏守智;黄菁', '专业必修课', '政管同学_2025025', '84', '开卷考试，小组调研，考勤 作业', 4, '特别难，考试内容书上PPT上完全找不到，胡乱编的', '好好听课？毕竟复习没有用', true, '2026-09-11T00:36:42.691339+00:00', 0, false),
  ('d787762c-0148-5732-911f-1d8c9c60799c', '29dddc18-6dae-502b-a4ec-eca37a8ca74f', '923a800c-bac4-5c1c-b5e0-b7cd9f4fadc4', null, '高娟', '专业必修课', '政管同学_2025026', '86', '考勤 作业 闭卷考试', 3, '老师考试前画的范围，第一次画的一点都没考，只考了第二次画的', '', true, '2026-09-11T00:35:42.691339+00:00', 0, false),
  ('7d7270dd-1a0a-5aa8-b547-558bf8410dde', '39aa461c-e7ca-52c2-a836-da42cd628025', null, '杨青', '杨青', '通识选修课', '政管同学_2025027', '96', '做手工 汇报展示', 4, '老师人很好，很体谅学生，可以做陶艺或者扎染，但是要交50左右材料费，特别热门的通识课，很难抢，给分极高', '', true, '2026-09-11T00:34:42.691339+00:00', 0, false),
  ('759646d2-5673-5419-838b-20e59190b255', 'e62aa4a0-a368-5907-bc97-3ab51797f27d', null, '张国庆', '张国庆', '跨学院专业课', '政管同学_2025028', '66', '读书+书中知识的小测（问ai） 点名提问 背英文诗（很短） 英语论文可ai', 3, '不要被我的成绩吓到，66分是因为我生病住院很久没去，任务也很多没完成，和老师说了，他努力捞我了', '基本上全英授课，提问也尽量让用英语回答', true, '2026-09-11T00:33:42.691339+00:00', 0, false),
  ('78c80be5-f12f-529a-b5e5-42742053f576', 'dce4cc63-7e8f-5951-89a7-8e37a4d90866', null, '付磊;曾梦琪', '付磊;曾梦琪', '跨学院专业课', '政管同学_2025029', '88', '每节课结束写一两句感受，不考勤，不提问，一页对该课的感受结课', 1, '神仙跨专！！！不要被我的88分吓到，我是因为生病住院很多课后感想没交，绝大多数都是90+', '', true, '2026-09-11T00:32:42.691339+00:00', 0, false),
  ('c5e14e80-d9ed-5c1f-8e7b-27b3e262f52d', '577beb70-4263-541d-aef1-c4229fdd09f2', null, '王翀', '王翀', '公共基础课', '政管同学_2025030', '87', '小组调研，个人报告，个人论文，每节课都考勤，闭卷考试', 5, '每个老师的这个课都差不多，学校统一规定的，任务量极大', '给的考试范围很多很杂，要提前背', true, '2026-09-11T00:31:42.691339+00:00', 0, false),
  ('1aba691b-00df-5282-ab57-c6be0d80f497', '1795172b-8e3f-54dc-b144-604f53df7aec', null, '李美幸', '李美幸', '公共基础课', '政管同学_2025031', '96', '每节课都点名（但是不去也没事，不计入总分） 小组案例分析报告+PPT展示 闭卷考试', 2, '水课', '很难背', true, '2026-09-11T00:30:42.691339+00:00', 0, false),
  ('1f511554-7888-5e83-afd4-f50f578f40bf', '24158f51-1ff2-5d6e-8be0-40e3cf167fdd', 'f8f72833-9e82-5a69-8fcb-125c533c09bd', null, '王少辉', '专业必修课', '政管同学_2025032', '90', '小组调研展示30min，企业参观，闭卷考试', 3, '会点名提问，认真做分数不会低', '给范围，但是内容很多很多', true, '2026-09-11T00:29:42.691339+00:00', 0, false),
  ('736415f0-3886-5e1d-9c0a-7fd3ff1c090d', '1c6b0071-0a73-5d2a-a4e0-628a3fe733b4', '27f4b7b3-5391-543e-8572-03bee625e0e3', null, '戴红霞', '专业选修课', '政管同学_2025033', '80', '不考勤 无作业 不提问 只有闭卷考试', 1, '考试老师一点都不捞，很严厉，不好好复习容易不及格，得高分难，说实话我感觉老师讲得很好，但是如果不感兴趣会觉得很枯燥。平时没有任何任务，不去都行', '老师的PPT内容极少，要在PPT的基础上做特别多的笔记，老师也不发任何资料，全部靠自己，但是每年的题目变化不大，可以问问上届考什么。', true, '2026-09-11T00:28:42.691339+00:00', 0, false),
  ('a27f71f2-068e-5c26-8007-32f561959a14', 'c20f9b30-4c6d-5682-ad1d-136a9622bcd2', 'eb9a1281-7cf9-5187-9977-ae528dbfbc0b', null, '冯川', '专业选修课', '政管同学_2025034', '93', '两篇论文，可ai ，不考勤，无作业', 1, '冯川老师万岁！！！优先选他的课！人好事少给分高', '', true, '2026-09-11T00:27:42.691339+00:00', 0, false),
  ('d30fe003-85d9-5992-a9cf-8af7561e2101', '95032857-c3a2-5bef-99b7-2d04b7137898', 'a122989e-fc4d-5301-bd5f-3c75efbf00e6', null, '楼笛晴', '专业必修课', '政管同学_2025035', '80', '1，每节课都有随堂测验（不可看书不可ai）；2、点名提问；3、不能看手机带电脑干和课程无关的事；4、闭卷考试50%；5、每两周一篇时政评价（总分16）；6、论文（必须和老师讨论，并且写开题报告）', 5, '楼老师喜欢：一，第一次课给我们立了好多规矩，反反复复强调；二，上课不让看手机；三，不让带电脑；四，讲课很无聊，基本上只念PPT；五，每周都有时事评论的作业，打分；六，每节课都考试，不让看书，死死盯着我们；七，写论文必须和她见面详谈，选题她同意之后才可以写，要开题报告＋论文；八，我们考试的时候，她会念她写的这学期的感想，我感觉很打扰我思考；九，喜欢点名，基本上每个学生都会记住，谁没来一下子就看出来了；十，考试题量特别大，堪比高考文综', '需要努力', true, '2026-09-11T00:26:42.691339+00:00', 0, false),
  ('92d76e7a-57a3-574d-abca-1a29021d7bb1', '00000000-0000-4000-8000-000000000211', 'dfe91049-ff78-548d-a8d4-ebf889fa6970', null, '孙菊;黄景驰', '专业必修课', '政管同学_2025036', '89', '考勤5% 课堂表现5% 小组论文40% 闭卷考50%', 3, '不给复习范围，只有十几个ppt，两百页的资料', '已燃尽', true, '2026-09-11T00:25:42.691339+00:00', 0, false),
  ('1ad676be-44cd-5229-99c5-9c4e33625c81', 'ee3e837c-1229-5dec-93d3-04a68db9631f', 'fe9f9b97-582e-5efe-9818-215f0b121c46', null, '丁煌;向淼;陈世香;刘重春;黄菁;王少辉', '专业必修课', '政管同学_2025037', '83', '网课，学习通测试 行政政策建议书 闭卷考试', 2, '有复习范围', '', true, '2026-09-11T00:24:42.691339+00:00', 0, false),
  ('4d73e8ef-e9d9-5d18-a1e3-8c569b69e3a2', '49371c4d-2363-582f-a7a6-e99e01491ceb', '11fc6371-6797-5b8c-b29b-a69448d72e92', '熊灵', '熊灵;阮建平', '专业选修课', '政管同学_2025038', '92', '几乎不考勤，小组作业 两篇论文', 2, '事比较少，给分不错', '', true, '2026-09-11T00:23:42.691339+00:00', 0, false),
  ('72391dc8-c087-51e8-beec-3abe7570def3', '15d728c2-1478-5940-9282-6246a7e4f865', 'c06a1791-abd3-5a36-b69a-555cfce75f8c', null, '黄景驰', '专业选修课', '政管同学_2025039', '90', '纸上签字考勤 开卷考试（不难）论文，做题', 2, '小学期课，8天上完，给分好，老师讲课贴合实际，考试简单', '做平时的练习题，把PPT打印出来带到考场', true, '2026-09-11T00:22:42.691339+00:00', 0, false)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.resources (id, course_id, title, type, file_url, extract_code, links, file_size, uploader_name, uploader_contact, description, is_verified, report_count, is_hidden, created_at) VALUES
  ('ac37983e-379c-5c7a-a24e-c5304eab4c1e', null, '四六级', '试卷及习题', 'https://pan.quark.cn/s/7765e566cca6', 'ANJf', '[{"url": "https://pan.quark.cn/s/7765e566cca6", "code": "ANJf"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '四级六级的听力 真题 作文模板 答案 单词等等', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('c122fe09-37c4-5423-ad0b-0eb3fc73b33e', null, '荆霄鹏硬笔书法集合', '教材', 'https://pan.quark.cn/s/ec39301c7b9a?pwd=NGu4', 'NGu4', '[{"url": "https://pan.quark.cn/s/ec39301c7b9a?pwd=NGu4", "code": "NGu4"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '荆霄鹏硬笔书法集合', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('8d89c0a5-df58-570b-a96c-eb613cad4254', '1795172b-8e3f-54dc-b144-604f53df7aec', '习概', '笔记', 'https://pan.quark.cn/s/d70fa547622a', 'Mj4q', '[{"url": "https://pan.quark.cn/s/d70fa547622a", "code": "Mj4q"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('19843270-1f6a-5c1e-8c63-e59d29b3d405', null, 'PPT模板', '作业模板', 'https://pan.quark.cn/s/9946b7263d2b', 'HiQM', '[{"url": "https://pan.quark.cn/s/9946b7263d2b", "code": "HiQM"}, {"url": "https://pan.baidu.com/s/12tkiJgaIQBbyFUQ_CB0ytw?pwd=5775", "code": "5775"}, {"url": "https://pan.baidu.com/s/1OUzeJqxYKL5XxiYgSb4AwA", "code": "etgh"}, {"url": "https://pan.baidu.com/s/1oaSi5l5Vs77Us7ZybNvrlQ", "code": "sytb"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', 'ai做的PPT大多数很普通，如果需要更高级的PPT用来比赛之类的，最好在B站上系统学一下，最后链接有Excel素材', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('6aa45cee-e90a-57a1-a5d5-1106e4aeb0d6', null, 'stata免费安装包', '教材', 'https://pan.baidu.com/s/1UXp94IomeK9AvXIakzp2xg?pwd=8888', '8888', '[{"url": "https://pan.baidu.com/s/1UXp94IomeK9AvXIakzp2xg?pwd=8888", "code": "8888"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '统计学相关课程需要用到的统计工具', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('7715937f-04ee-5a1a-aa25-c585c1cea82a', '84fcd9de-66ff-531c-a7d8-2093cab79cc7', '宋浩高数笔记', '笔记', 'https://pan.quark.cn/s/7ae61edf75ae?pwd=SuV6', 'SuV6', '[{"url": "https://pan.quark.cn/s/7ae61edf75ae?pwd=SuV6", "code": "SuV6"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('917266e2-a1fb-58ab-b69d-682b1555edaf', '84fcd9de-66ff-531c-a7d8-2093cab79cc7', '高数往年试卷', '试卷及习题', 'https://pan.baidu.com/s/1E4fEQSlMSNBIZklPmxe-zg?pwd=1q38', '1q38', '[{"url": "https://pan.baidu.com/s/1E4fEQSlMSNBIZklPmxe-zg?pwd=1q38", "code": "1q38"}, {"url": "https://pan.baidu.com/s/1raeX_f0sAH-seiNAIMvEQw", "code": "qpid"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('d32fc513-b00e-5116-9dbc-328f5698ad08', '84fcd9de-66ff-531c-a7d8-2093cab79cc7', '高数考研笔记', '笔记', 'https://pan.baidu.com/s/1aNnb8vlX8BtURy5eOWOpnw', 'f746', '[{"url": "https://pan.baidu.com/s/1aNnb8vlX8BtURy5eOWOpnw", "code": "f746"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', true, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('09b3084f-b825-5e9a-bdda-cd2fcd0c991e', 'd61ba187-e10b-52cc-8bb7-e64566e75faa', '线代', '课件', 'https://pan.baidu.com/s/149RLAPFAsMvqTWv4xo_8pw', '9ud5', '[{"url": "https://pan.baidu.com/s/149RLAPFAsMvqTWv4xo_8pw", "code": "9ud5"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('dd99f852-007d-5268-9bcb-6e6ae4927307', 'd61ba187-e10b-52cc-8bb7-e64566e75faa', '线代历年试卷 真题', '试卷及习题', 'https://pan.baidu.com/s/1HYc6zeheiLLPJafB8J-9pg', '8k52', '[{"url": "https://pan.baidu.com/s/1HYc6zeheiLLPJafB8J-9pg", "code": "8k52"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('bc5050b7-d2e7-5169-aaa2-02189c53c1ec', '54a88436-eb4e-5f15-97b0-62f21ba5d9bf', '军理思考题及答案、复习', '试卷及习题', 'https://pan.baidu.com/s/1Ks2LlkyOuvPV6FnEG7Q5Zg', '6r38', '[{"url": "https://pan.baidu.com/s/1Ks2LlkyOuvPV6FnEG7Q5Zg", "code": "6r38"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('b13343bf-3b14-5b90-8475-542e4da83baa', '1c6b0071-0a73-5d2a-a4e0-628a3fe733b4', '现代国际关系、国际关系史笔记、考研、试卷', '笔记', 'https://pan.baidu.com/s/1nEPXr2AQdpIeHfByNFOJcw', 'a7nd', '[{"url": "https://pan.baidu.com/s/1nEPXr2AQdpIeHfByNFOJcw", "code": "a7nd"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('322a00fd-0bd0-56d1-b11c-c845334ebe46', '29dddc18-6dae-502b-a4ec-eca37a8ca74f', '公共管理试卷 资料', '试卷及习题', 'https://pan.baidu.com/s/1OsKHhAmgSnobJ6nxLE9dgA', '6hbj', '[{"url": "https://pan.baidu.com/s/1OsKHhAmgSnobJ6nxLE9dgA", "code": "6hbj"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('f3650a82-8cf7-5505-ac29-e6e215c08992', '00000000-0000-4000-8000-000000000226', '宏观经济和微观经济', '教材', 'https://pan.baidu.com/s/1441ovm1Zg9HlLY09jglezA', 'gsjq', '[{"url": "https://pan.baidu.com/s/1441ovm1Zg9HlLY09jglezA", "code": "gsjq"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '宏观经济和微观经济 试卷 教材 习题 笔记 资料', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('0abf4c16-aef6-5f0f-ac06-d2e8f200bd75', '00000000-0000-4000-8000-000000000211', '公共经济学（专业课）试卷 教材 笔记', '试卷及习题', 'https://pan.baidu.com/s/1aVzSin-qGQShzZTTPVPzfA', '6gm4', '[{"url": "https://pan.baidu.com/s/1aVzSin-qGQShzZTTPVPzfA", "code": "6gm4"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('bea01015-6ec5-5ac1-adf3-904cbfc5b4b0', 'ee3e837c-1229-5dec-93d3-04a68db9631f', '行政学原理作业——政策建议书', '复习建议', 'https://pan.baidu.com/s/17c_NMEP8ThR7_G2wpRTPvA', '96s4', '[{"url": "https://pan.baidu.com/s/17c_NMEP8ThR7_G2wpRTPvA", "code": "96s4"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('6131ffef-d626-53ec-bf00-e95586e71879', 'ee3e837c-1229-5dec-93d3-04a68db9631f', '行政学原理试卷 笔记 考研', '作业模板', 'https://pan.baidu.com/s/1VK__gyT83uCABtMejnK2fw', 'ux2u', '[{"url": "https://pan.baidu.com/s/1VK__gyT83uCABtMejnK2fw", "code": "ux2u"}, {"url": "https://pan.baidu.com/s/1wdgdh7uRe_laktrjqHpOfw", "code": "ux2u"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '政策建议书写法 评价标准 优秀示例', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('6fba5469-89ce-5e41-b86e-7da3245bb6b1', null, '英语听力学习', '教材', 'https://pan.baidu.com/s/1Ynf5ZMwZE1OFJ_8QoGE7IA', 'd865', '[{"url": "https://pan.baidu.com/s/1Ynf5ZMwZE1OFJ_8QoGE7IA", "code": "d865"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '海绵宝宝纯英、中英双字版', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('bb0ff71a-52f2-5e44-9b59-3527cfff4d78', null, '武汉大学130周年限定计划表', '笔记', 'https://pan.baidu.com/s/1Plfmd2rB4E4BtJQi2PSHPg', 'v3rr', '[{"url": "https://pan.baidu.com/s/1Plfmd2rB4E4BtJQi2PSHPg", "code": "v3rr"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('400e4f8e-daea-5cb4-a147-d0264479180d', '00000000-0000-4000-8000-000000000204', '当代中国政治与政府教材第二版', '教材', 'https://pan.baidu.com/s/1IrHbTMHBF9dS4dHVq5ImrQ', 'u78k', '[{"url": "https://pan.baidu.com/s/1IrHbTMHBF9dS4dHVq5ImrQ", "code": "u78k"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('d1da9c05-4140-5d18-97fd-e1825db9ccc0', null, 'Python', '教材', 'https://pan.baidu.com/s/11teZuPNsXuxw1SoHcUKNaQ', '6jdn', '[{"url": "https://pan.baidu.com/s/11teZuPNsXuxw1SoHcUKNaQ", "code": "6jdn"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00'),
  ('9459d8e1-1575-5218-a09a-744733606022', '95032857-c3a2-5bef-99b7-2d04b7137898', '楼老师布置的时评、论文示例', '作业模板', 'https://pan.baidu.com/s/1tXO4lHPFZSWPvGcwvjkVKQ', 'jkua', '[{"url": "https://pan.baidu.com/s/1tXO4lHPFZSWPvGcwvjkVKQ", "code": "jkua"}]'::jsonb, 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', '', false, 0, false, '2026-09-11T01:00:42.691339+00:00')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.tips (id, category, title, content, location, user_submitted, vote_count, report_count, is_hidden, created_at) VALUES
  ('00000000-0000-4000-8000-000000000501', '学习', '图书馆打印店比文理学部便宜一半', '图书馆一楼打印店黑白 0.1 元/面，文理学部要 0.2 元。期末大量打印建议去图书馆，支持扫码自助。', '图书馆一楼', '打印侠', 42, 0, false, '2024-09-05T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000502', '美食', '桂园食堂三楼晚 8 点后半价', '桂园食堂三楼部分窗口晚 8 点以后开始打折，复习到晚上的同学可以去碰碰运气。', '桂园食堂', '干饭人', 31, 0, false, '2024-09-10T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000503', '其他', '樱园快递点取件避开中午 12 点', '中午放学取件高峰要排 15 分钟以上，建议上午课前或下午 3 点后去。', '樱园快递服务中心', '快递小达人', 18, 0, false, '2024-10-01T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000504', '交通', '校车环线末班车时间', '校内环线校车夏季末班车约 22:30，冬季提前半小时，赶夜路的同学注意时间。', '校车站点', '通勤选手', 25, 0, false, '2024-10-15T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000505', '其他', '院楼自习室插座位置图', '院楼 3 楼自习室靠窗一排有插座，共 8 个，早上 8 点前基本能占到。', '院楼 3 楼自习室', '插座猎人', 12, 0, false, '2024-11-02T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000506', '学习', '毕业论文装订去校门口那家', '校门口的装订店支持线装 + 封面烫金，比校内便宜且当天可取。', '校门口文具店', '毕业生', 9, 0, false, '2025-03-01T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000507', '美食', '梅园食堂早餐 7 点前不用排队', '梅园的包子和热干面很稳，7 点前去基本不用等。', '梅园食堂', '早起鸟', 7, 0, false, '2025-04-05T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000508', '购物', '校内超市开学季日用品最划算', '开学季和双十一前后，校内超市的洗衣液、纸巾等日用品折扣力度大，比校外便利店便宜不少。', '校内超市', '囤货党', 15, 0, false, '2025-05-10T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000509', '娱乐', '梅园操场周五晚常有露天电影', '周五晚上常有社团在操场放露天电影，带上外套和一点零食，氛围很放松。', '梅园操场', '夜猫子', 11, 0, false, '2025-05-20T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000510', '其他', '校外医药费报销', '如果在校外就医，先到校医院开转诊单，再校外就医，保留发票，在智慧珞珈报销，最多可报 70%。转诊单有效期一个月，一个月内可反复治疗拿药，所有医药费均可报销。若没开转诊单，可先校外就医保留发票，之后补开转诊单（请医生备注补开某年某月），一样可报销。发票有效期两年。', '校医院', '扬灵', 0, 0, false, '2025-06-10T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000511', '学习', '图书馆黑白打印比打印店便宜一半', '图书馆黑白打印比打印店便宜一半。', '图书馆一楼', '扬灵', 0, 0, false, '2025-06-11T10:00:00Z')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.guides (id, category, subcategory, title, description, file_url, extract_code, file_size, uploader_name, uploader_contact, vote_count, report_count, is_hidden, created_at) VALUES
  ('00000000-0000-4000-8000-000000000901', '竞赛', NULL, '全国大学生市场调查与分析大赛 · 历年优秀报告合集', '近三届国赛一二等奖报告 + 评分标准，选题和问卷设计可直接参考。', 'https://pan.quark.cn/s/9a1b2c3d4e5f', 'zgzj', 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', 28, 0, false, '2025-09-01T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000902', '竞赛', NULL, '美赛 O 奖论文 + LaTeX 排版模板', '美赛 MCM/ICM 优秀论文若干篇，附可直接套用的 LaTeX 模板。', 'https://pan.baidu.com/s/1AbCdEfGhIjKlMnOpQrStUv', 'mm99', 0, '数模小队长', '', 21, 0, false, '2025-09-06T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000903', '升学', '保研', '政管院保研夏令营经验包（简历 + 面试题）', '个人陈述模板、中英文面试常见问题清单，以及几所目标院校的夏令营时间线。', 'https://pan.quark.cn/s/b2c3d4e5f6a7', 'by01', 0, '已上岸的学哥', 'balalax54+whdxzgzj@gmail.com', 35, 0, false, '2025-09-10T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000904', '升学', '考研', '政治学考研专业课真题与笔记（含院校对比）', '政治学原理、中外政治制度两门专业课的真题与整理笔记，另附几所院校的参考书目对比。', 'https://pan.baidu.com/s/1ZyXwVuTsRqPoNmLkJiHgF', 'ky88', 0, '考研搭子', '', 24, 0, false, '2025-09-12T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000905', '升学', '双学位、辅修及微专业', '双学位 / 辅修 / 微专业申请材料与培养方案汇总', '往年申请表样张、常见问题答复，以及法学 / 经济学双学位与微专业的培养方案对照。', 'https://pan.quark.cn/s/c3d4e5f6a7b8', 'sx02', 0, '辅修过来人', '', 17, 0, false, '2025-09-15T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000906', '实用工具', NULL, 'Zotero + LaTeX 论文写作模板包', 'Zotero 常用样式与文献库结构说明，配一套课程论文 LaTeX 模板。', 'https://pan.baidu.com/s/1QwErTyUiOpAsDfGhJkLzX', 'tool', 0, '工具控', '', 13, 0, false, '2025-09-18T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000907', '升学', '留学', '政治学 / 公共管理方向留学申请资料包', '选校定位、语言成绩要求、推荐信与个人陈述（SOP）要点，附几个热门项目的申请时间线。', 'https://pan.quark.cn/s/d4e5f6a7b8c9', 'lx03', 0, '准备出国的同学', '', 9, 0, false, '2025-09-20T10:00:00Z')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.questions (id, title, body, grade, author, created_at, is_hidden, report_count) VALUES
  ('00000000-0000-4000-8000-000000000601', '保研排名怎么算？专业前百分之多少比较稳？', '想了解院内保研名额和排名计算口径，是看加权平均分还是综合测评？', '2022级', '迷茫的三年級', '2025-03-01T10:00:00Z', false, 0),
  ('00000000-0000-4000-8000-000000000602', '社会调查方法的小组选题有什么推荐？', '想做一个院内同学能配合完成的调查，样本量不用太大，求选题灵感。', '2023级', '问卷苦手', '2025-03-20T10:00:00Z', false, 0),
  ('00000000-0000-4000-8000-000000000603', '双学位/辅修申请流程是怎样的？学分怎么转换？', '看到发展指导中心有政策原文，想确认一下申请时间节点。', '2023级', '卷王预备役', '2025-04-01T10:00:00Z', false, 0),
  ('00000000-0000-4000-8000-000000000604', '公共管理案例大赛组队，还缺 1 人', '目前 3 人（2 行政 1 政治），缺一位会做数据或 PPT 的同学，欢迎联系。', '2022级', '案例队长', '2025-04-15T10:00:00Z', false, 0),
  ('00000000-0000-4000-8000-000000000605', '求推荐考公行测教材和刷题节奏', '大三下开始准备，想问一下前辈们行测怎么安排时间。', '2022级', '考公人', '2025-05-10T10:00:00Z', false, 0)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.answers (id, question_id, body, author, created_at, is_hidden, report_count) VALUES
  ('00000000-0000-4000-8000-000000000701', '00000000-0000-4000-8000-000000000601', '一般是前六学期加权平均分排名，综合测评占比较小，具体以当年院里文件为准，建议直接找教务老师确认。', '学长阿政', '2025-03-02T10:00:00Z', false, 0),
  ('00000000-0000-4000-8000-000000000702', '00000000-0000-4000-8000-000000000601', '补充一下，竞赛加分有上限，别为了加分乱报比赛。', '保研成功人士', '2025-03-03T10:00:00Z', false, 0),
  ('00000000-0000-4000-8000-000000000703', '00000000-0000-4000-8000-000000000602', '我们当时做的是「校内自习室使用行为调查」，样本好收、变量也够，推荐。', '调查小队', '2025-03-21T10:00:00Z', false, 0),
  ('00000000-0000-4000-8000-000000000704', '00000000-0000-4000-8000-000000000605', '先模块刷题再套卷，资料分析性价比最高，建议优先拿下。', '上岸学姐', '2025-05-11T10:00:00Z', false, 0)
ON CONFLICT (id) DO NOTHING;

COMMIT;
