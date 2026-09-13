# -*- coding: utf-8 -*-
"""
把《政管之珈》的 01_教师清单.xlsx + 04_课程评价副本.xlsx 合并导入为：
  1) supabase/seed.sql —— 新结构（含 owner_token / advice / assessment / workload）
  2) src/data/seed.ts —— 演示模式

合并策略（不丢数据）：
  - 95 位真实教师替换 12 位假名教师（假名教师 id 关联一并丢弃）
  - 39 条真实评价替换 10 条占位评价
  - 保留现有 30 门手写课程（含 syllabus / textbook / code / credit）
  - 新增评价派生、现有课程库没有的新课程
  - 评价里本院教师（在教师清单中）建立课程-教师关联；外院/未入库老师以 teacher_name 自由文本保留
  - 保留演示资源（修正旧分类四六级/网课推荐 → 试卷及习题）、Tips、问答

用法：
  python scripts/merge-evals.py \
    --teachers "D:/workbuddy/录入表格/01_教师清单.xlsx" \
    --evals "C:/Users/33778/OneDrive/文档/04_课程评价 副本(已自动还原).xlsx" \
    --existing-sql supabase/seed.sql --existing-ts src/data/seed.ts
"""
import argparse
import datetime as dt
import json
import os
import re
import uuid

from openpyxl import load_workbook

NS = uuid.UUID('6ba7b810-9dad-11d1-80b4-00c04fd430c8')
DEFAULT_SEMESTER = '2024-2025-1'
COURSE_CATS = ['通识必修课', '通识选修课', '公共基础课', '专业必修课', '专业选修课', '跨学院专业课']
RES_TYPES = ['课件', '笔记', '教材', '作业模板', '复习建议', '试卷及习题']


def stable_id(*parts):
    return str(uuid.uuid5(NS, 'zhengguan:' + ':'.join(str(p) for p in parts)))


def sql_str(v):
    if v is None:
        return 'null'
    return "'" + str(v).replace("'", "''") + "'"


def js(v):
    """转为 TS 单引号字符串字面量；None 返回 None 由调用方处理"""
    if v is None:
        return None
    s = str(v).replace('\\', '\\\\').replace("'", "\\'").replace('\n', '\\n').replace('\r', '')
    return "'" + s + "'"


def js_nullable(v):
    return 'null' if v is None else js(v)


def split_names(s):
    if not s:
        return []
    return [x.strip() for x in re.split(r'[;；,，、]', str(s)) if x.strip()]


def cell_str(row, key, default=''):
    v = row.get(key)
    return default if v is None else str(v).strip()


def to_int(v, default=0, lo=None, hi=None):
    try:
        n = int(float(v))
    except (TypeError, ValueError):
        return default
    if lo is not None:
        n = max(lo, n)
    if hi is not None:
        n = min(hi, n)
    return n


def read_teachers(path):
    wb = load_workbook(path, data_only=True)
    ws = wb['教师清单']
    headers = [c.value for c in ws[1]]
    teachers, seen = [], set()
    for r in ws.iter_rows(min_row=3, values_only=True):
        row = dict(zip(headers, r))
        name = (row.get('教师姓名') or '').strip()
        if not name or name in seen:
            continue
        note = row.get('备注(不导入)')
        if note and '示例' in str(note):
            continue
        seen.add(name)
        teachers.append({
            'id': stable_id('teacher', name),
            'name': name,
            'title': (row.get('职称') or '').strip(),
            'department': (row.get('所属系所') or '').strip(),
            'research': (row.get('研究方向') or '').strip(),
            'email': (row.get('邮箱') or '').strip(),
            'intro': (row.get('简介') or '').strip(),
        })
    return teachers


def read_evals(path):
    wb = load_workbook(path, data_only=True)
    ws = wb['课程评价']
    headers = [c.value for c in ws[1]]
    evals = []
    for i, r in enumerate(ws.iter_rows(min_row=3, values_only=True), start=3):
        row = dict(zip(headers, r))
        if not any(v not in (None, '') for v in r):
            continue
        note = row.get('备注(不导入)')
        if note and '示例' in str(note):
            continue
        row['__src'] = f'{os.path.basename(path)} 第 {i} 行'
        evals.append(row)
    return evals


def read_resources(path):
    """读取学习资源表（跳过说明行与示例行）"""
    wb = load_workbook(path, data_only=True)
    ws = wb['学习资源'] if '学习资源' in wb.sheetnames else wb[wb.sheetnames[0]]
    headers = [c.value for c in ws[1]]
    rows = []
    for i, r in enumerate(ws.iter_rows(min_row=3, values_only=True), start=3):
        vals = [('' if v is None else str(v).strip()) for v in r]
        if not any(vals):
            continue
        row = dict(zip(headers, vals))
        note = row.get('备注(不导入)')
        if note and '示例' in str(note):
            continue
        row['__src'] = f'{os.path.basename(path)} 第 {i} 行'
        rows.append(row)
    return rows


def extract_urls(text):
    """从网盘分享文案中提取全部 http(s) 链接（按出现先后顺序）"""
    return re.findall(r'https?://[^\s，,。;；、]+', text or '')


def split_codes(text):
    """提取码可能有多个（空格 / 分号 / 逗号 / 顿号分隔），按顺序拆开"""
    if not text:
        return []
    parts = re.split(r'[\s；;，,、]+', str(text).strip())
    return [p for p in parts if p]


def pair_links(urls, codes):
    """链接与提取码按顺序一一对应；码不够时沿用最后一个码"""
    pairs = []
    for i, u in enumerate(urls):
        if i < len(codes):
            code = codes[i]
        else:
            code = codes[-1] if codes else ''
        pairs.append({'url': u, 'code': code})
    return pairs


def js_links(pairs):
    """生成 TS 的 ResourceLink[] 字面量"""
    if not pairs:
        return 'null'
    items = ', '.join("{ url: %s, code: %s }" % (js(p['url']), js(p['code'])) for p in pairs)
    return '[' + items + ']'


def sql_links(pairs):
    """生成 PostgreSQL jsonb 字面量"""
    if not pairs:
        return 'null'
    body = json.dumps(pairs, ensure_ascii=False).replace("'", "''")
    return "'" + body + "'::jsonb"


def norm_key(s):
    """课程名归一化：去掉空白与常见标点，用于宽松匹配"""
    return re.sub(r'[\s，,。.、；;：:（）()【】\[\]]', '', str(s or ''))


def match_course(name, course_by_name):
    """先精确匹配，再用归一化/字符重排做宽松匹配（如「当代中国政治与政府」↔「当代中国政府与政治」）"""
    if not name:
        return None
    if name in course_by_name:
        return course_by_name[name]
    nk = norm_key(name)
    for cname, c in course_by_name.items():
        if norm_key(cname) == nk:
            return c
    # 字符集合相同（忽略顺序与重复）视为同一门课
    target = sorted(set(nk))
    for cname, c in course_by_name.items():
        if sorted(set(norm_key(cname))) == target:
            return c
    return None


def parse_existing_courses(sql_text):
    block = sql_text[sql_text.find('INSERT INTO public.courses'):]
    block = block[:block.find('ON CONFLICT (id) DO NOTHING;')]
    pat = re.compile(
        r"\('([0-9a-f-]+)', '([^']*)', '([^']*)', (\d+), '([^']*)', (\d+), '([^']*)', '([^']*)', '([^']*)'\)"
    )
    courses = []
    for m in pat.finditer(block):
        courses.append({
            'id': m.group(1), 'code': m.group(2), 'name': m.group(3),
            'credit': int(m.group(4)), 'category': m.group(5), 'grade': int(m.group(6)),
            'syllabus': m.group(7), 'assessment': m.group(8), 'textbook': m.group(9),
        })
    return courses


def extract_ts_block(ts_text, var_name):
    start = ts_text.find(f'export const {var_name}')
    if start < 0:
        return None
    end = ts_text.find('];', start)
    if end < 0:
        return None
    return ts_text[start:end + len('];')]


def extract_sql_block(sql_text, table):
    start = sql_text.find(f'INSERT INTO public.{table}')
    if start < 0:
        return None
    end = sql_text.find('ON CONFLICT (id) DO NOTHING;', start)
    if end < 0:
        return None
    return sql_text[start:end + len('ON CONFLICT (id) DO NOTHING;')]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--teachers', default='D:/workbuddy/录入表格/01_教师清单.xlsx')
    ap.add_argument('--evals', default='C:/Users/33778/OneDrive/文档/04_课程评价 副本(已自动还原).xlsx')
    ap.add_argument('--resources', default='', help='学习资源 xlsx 路径；提供则导入资源并替换现有资源块')
    ap.add_argument('--existing-sql', default='supabase/seed.sql')
    ap.add_argument('--existing-ts', default='src/data/seed.ts')
    ap.add_argument('--sql-out', default='supabase/seed.sql')
    ap.add_argument('--ts-out', default='src/data/seed.ts')
    ap.add_argument('--semester', default=DEFAULT_SEMESTER)
    args = ap.parse_args()

    # ---------- 读数据 ----------
    teachers = read_teachers(args.teachers)
    teacher_by_name = {t['name']: t for t in teachers}
    evals_raw = read_evals(args.evals)

    with open(args.existing_sql, encoding='utf-8') as f:
        existing_sql = f.read()
    with open(args.existing_ts, encoding='utf-8') as f:
        existing_ts = f.read()

    existing_courses = parse_existing_courses(existing_sql)
    course_by_name = {c['name']: c for c in existing_courses}
    print(f'教师 {len(teachers)} 位 / 评价 {len(evals_raw)} 条 / 现有课程 {len(existing_courses)} 门')

    # ---------- 派生课程 ----------
    new_course_names = []
    for r in evals_raw:
        name = cell_str(r, '课程名称')
        if name and name not in course_by_name and name not in new_course_names:
            new_course_names.append(name)

    next_code = 3011031
    for name in new_course_names:
        cat = '专业选修课'
        # 用该课程第一条评价的类别
        for r in evals_raw:
            if cell_str(r, '课程名称') == name:
                cat = cell_str(r, '课程类别', '专业选修课')
                if cat not in COURSE_CATS:
                    cat = '专业选修课'
                break
        course_by_name[name] = {
            'id': stable_id('course', name), 'code': f'3011{next_code - 3011000:03d}',
            'name': name, 'credit': 0, 'category': cat, 'grade': 1,
            'syllabus': '', 'assessment': '', 'textbook': '',
        }
        next_code += 1

    # ---------- 派生关联 + 评价 ----------
    links = {}
    evaluations = []
    now = dt.datetime.now(dt.timezone.utc)
    for i, r in enumerate(evals_raw):
        cname = cell_str(r, '课程名称')
        comment = cell_str(r, '总体评价')
        if not cname or not comment:
            continue
        if cname not in course_by_name:
            continue
        cid = course_by_name[cname]['id']

        tnames = split_names(cell_str(r, '任课教师姓名'))
        in_dept = [t for t in tnames if t in teacher_by_name]
        out_dept = [t for t in tnames if t not in teacher_by_name]

        teacher_id = teacher_by_name[in_dept[0]]['id'] if in_dept else None
        teacher_name = ';'.join(out_dept) if out_dept else None
        # 本条评价涉及的完整任课教师组合（一位同学上的这门课，可能由多位老师合授）
        teacher_names_combo = ';'.join(tnames) if tnames else None

        # 关联：所有本院教师
        for t in in_dept:
            key = (cid, teacher_by_name[t]['id'], args.semester)
            links[key] = True

        workload = to_int(r.get('任务量(1-5)'), 3, 1, 5)
        sg_raw = cell_str(r, '学生成绩(百分制)')
        student_grade = to_int(sg_raw, 0, 0, 100) if sg_raw else None

        evaluations.append({
            'id': stable_id('eval', cname, ';'.join(tnames), comment[:32]),
            'course_id': cid,
            'teacher_id': teacher_id,
            'teacher_name': teacher_name,
            'teacher_names': teacher_names_combo,
            # 本条评价自己的课程类别（同名课程可能分通识/专业等不同类型）
            'course_category': cell_str(r, '课程类别') or None,
            'user_identity': f'政管同学_2025{i + 1:03d}',
            'student_grade': student_grade,
            'assessment': cell_str(r, '考核方式及任务类型'),
            'workload': workload,
            'comment': comment,
            'advice': cell_str(r, '学习建议（复习经验，选填）') or cell_str(r, '学习建议'),
            'is_anonymous': True,
            'created_at': (now - dt.timedelta(minutes=i)).isoformat(),
            'report_count': 0,
            'is_hidden': False,
        })

    # 保留课程 = 评价引用的课程 + 资源关联到的课程（去重、保持顺序）
    res_raw = read_resources(args.resources) if args.resources else []

    def _match_kept(cname):
        if not cname:
            return None
        return course_by_name.get(cname) or match_course(cname, course_by_name)

    kept_names = []
    for r in evals_raw:
        c = _match_kept(cell_str(r, '课程名称'))
        if c and c['name'] not in kept_names:
            kept_names.append(c['name'])
    for r in res_raw:
        c = _match_kept(cell_str(r, '课程名称(可空)'))
        if c and c['name'] not in kept_names:
            kept_names.append(c['name'])

    course_list = [course_by_name[n] for n in kept_names if n in course_by_name]
    link_list = [{'course_id': k[0], 'teacher_id': k[1], 'semester': k[2]} for k in links]
    kept_by_name = {c['name']: c for c in course_list}

    print(f'合并后：课程 {len(course_list)} 门（评价引用）/ 关联 {len(link_list)} 条 / 评价 {len(evaluations)} 条')

    # ---------- 学习资源（可选：从 xlsx 导入，替换现有资源）----------
    resources_list = None
    if args.resources:
        resources_list = []
        skipped = []
        for r in res_raw:
            title = cell_str(r, '标题')
            url_raw = cell_str(r, '网盘链接/文件URL')
            if not title or not url_raw:
                skipped.append(f"{r.get('__src', '')}：标题或链接为空，已跳过")
                continue
            rtype = cell_str(r, '资源类型') or '笔记'
            if rtype not in RES_TYPES:
                rtype = '笔记'
            cname = cell_str(r, '课程名称(可空)')
            c = match_course(cname, kept_by_name) if cname else None
            # 一个资源可能有多个链接 + 多个提取码，按顺序一一对应
            urls = extract_urls(url_raw)
            codes = split_codes(cell_str(r, '提取码'))
            pairs = pair_links(urls, codes)
            size_mb = to_int(cell_str(r, '文件大小(MB)'), 0, 0, 100000)
            resources_list.append({
                'id': stable_id('res', title, url_raw[:80]),
                'course_id': c['id'] if c else None,
                'title': title,
                'type': rtype,
                'file_url': (urls[0] if urls else url_raw)[:500],
                'extract_code': (codes[0] if codes else '')[:20],
                'links': pairs if pairs else None,
                'file_size': int(size_mb * 1024 * 1024),
                'uploader_name': cell_str(r, '上传人昵称') or '匿名同学',
                'uploader_contact': cell_str(r, '联系方式(选填)'),
                'description': cell_str(r, '简介'),
                'is_verified': cell_str(r, '是否已认证') in ('是', 'true', 'True', '1', 'Y', 'y'),
                'report_count': 0,
                'is_hidden': False,
                'created_at': now.isoformat(),
            })
        print(f'学习资源：读取 {len(res_raw)} 条 → 导入 {len(resources_list)} 条')
        for s in skipped:
            print('  - ' + s)

    # ---------- 复用块 ----------
    def _kfix(text):
        """统一称谓：学长→学哥（学长学姐/学姐学长→学姐学哥）"""
        if not text:
            return text
        return text.replace('学长学姐', '学姐学哥').replace('学姐学长', '学姐学哥').replace('学长', '学哥')

    # 生活 Tips 分类：旧分类映射到新体系（购物/美食/交通/娱乐/学习/其他）
    _TIP_CAT_MAP = {'打印': '学习', '食堂': '美食', '快递': '其他'}
    _TIP_EXTRA_TS = (
        "  { id: uuid(508), category: '购物', title: '校内超市开学季日用品最划算', "
        "content: '开学季和双十一前后，校内超市的洗衣液、纸巾等日用品折扣力度大，比校外便利店便宜不少。', "
        "location: '校内超市', user_submitted: '囤货党', vote_count: 15, report_count: 0, is_hidden: false, "
        "created_at: '2025-05-10T10:00:00Z' },\n"
        "  { id: uuid(509), category: '娱乐', title: '梅园操场周五晚常有露天电影', "
        "content: '周五晚上常有社团在操场放露天电影，带上外套和一点零食，氛围很放松。', "
        "location: '梅园操场', user_submitted: '夜猫子', vote_count: 11, report_count: 0, is_hidden: false, "
        "created_at: '2025-05-20T10:00:00Z' },\n"
    )
    _TIP_EXTRA_SQL = (
        ",\n"
        "  ('00000000-0000-4000-8000-000000000508', '购物', '校内超市开学季日用品最划算', "
        "'开学季和双十一前后，校内超市的洗衣液、纸巾等日用品折扣力度大，比校外便利店便宜不少。', "
        "'校内超市', '囤货党', 15, 0, false, '2025-05-10T10:00:00Z'),\n"
        "  ('00000000-0000-4000-8000-000000000509', '娱乐', '梅园操场周五晚常有露天电影', "
        "'周五晚上常有社团在操场放露天电影，带上外套和一点零食，氛围很放松。', "
        "'梅园操场', '夜猫子', 11, 0, false, '2025-05-20T10:00:00Z')"
    )

    def _tipfix_ts(text):
        """Tips 分类改名 + 追加两条演示 Tips（购物/娱乐）"""
        if not text:
            return text
        for old, new in _TIP_CAT_MAP.items():
            text = text.replace(f"category: '{old}'", f"category: '{new}'")
        if 'uuid(508)' not in text:
            i = text.rfind('];')
            if i >= 0:
                text = text[:i] + _TIP_EXTRA_TS + text[i:]
        return text

    def _tipfix_sql(text):
        """Tips 分类改名 + 追加两条演示 Tips（购物/娱乐），SQL 版"""
        if not text:
            return text
        for old, new in _TIP_CAT_MAP.items():
            text = text.replace(f", '{old}', ", f", '{new}', ")
        if '000000000508' not in text:
            text = text.replace('\nON CONFLICT (id) DO NOTHING;', _TIP_EXTRA_SQL + '\nON CONFLICT (id) DO NOTHING;', 1)
        return text

    res_ts = extract_ts_block(existing_ts, 'resources')
    tips_ts = _tipfix_ts(extract_ts_block(existing_ts, 'tips'))
    questions_ts = _kfix(extract_ts_block(existing_ts, 'questions'))

    # 演示增强：给示例回答注入点赞 / 回复，便于展示点赞与回复功能（接入真实数据后可移除）
    if questions_ts:
        _REPLY_DEMO = (
            "author: '学哥阿政', created_at: '2025-03-02T10:00:00Z', is_hidden: false, report_count: 0 }"
        )
        _REPLY_DEMO_NEW = (
            "author: '学哥阿政', created_at: '2025-03-02T10:00:00Z', is_hidden: false, vote_count: 6, report_count: 0, "
            "replies: [{ id: uuid(801), answer_id: uuid(701), body: '请问综合测评具体占多少比例？我们院今年好像改了。', "
            "author: '大一新生', created_at: '2025-03-04T10:00:00Z', vote_count: 2, is_hidden: false, report_count: 0, "
            "replies: [{ id: uuid(802), answer_id: uuid(701), parent_id: uuid(801), body: '以当年院里文件为准，一般不超过 10%，具体还是问教务最稳妥。', "
            "author: '学哥阿政', created_at: '2025-03-05T10:00:00Z', vote_count: 1, is_hidden: false, report_count: 0, "
            "replies: [{ id: uuid(803), answer_id: uuid(701), parent_id: uuid(802), body: '明白啦，谢谢学哥！那我再去教务确认一下具体比例。', "
            "author: '大一新生', created_at: '2025-03-06T10:00:00Z', vote_count: 3, is_hidden: false, report_count: 0 }] }] }] }"
        )
        questions_ts = (
            questions_ts
            .replace(_REPLY_DEMO, _REPLY_DEMO_NEW)
            .replace(
                "author: '保研成功人士', created_at: '2025-03-03T10:00:00Z', is_hidden: false, report_count: 0 }",
                "author: '保研成功人士', created_at: '2025-03-03T10:00:00Z', is_hidden: false, vote_count: 3, report_count: 0 }",
            )
            .replace(
                "author: '上岸学姐', created_at: '2025-05-11T10:00:00Z', is_hidden: false, report_count: 0 }",
                "author: '上岸学姐', created_at: '2025-05-11T10:00:00Z', is_hidden: false, vote_count: 2, report_count: 0 }",
            )
        )

    res_sql = extract_sql_block(existing_sql, 'resources')
    # 修正旧分类（与 src/data/seed.ts 当前一致）
    res_sql = res_sql.replace("'四六级 · 政管院同学高频备考资料', '四六级'", "'政管院各专业期末试卷及习题合集', '试卷及习题'")
    res_sql = res_sql.replace("'政治学研究方法 · 推荐网课清单', '网课推荐'", "'政治学研究方法 · 研究方法习题与案例集', '试卷及习题'")
    res_sql = res_sql.replace("https://pan.baidu.com/s/demo-siliuji", "https://pan.baidu.com/s/demo-shijuan")
    res_sql = res_sql.replace("'词汇 + 听力 + 写作模板，适合考前一个月冲刺。'", "'含近三年期末真题回忆版与配套练习，适合考前刷题巩固。'")
    res_sql = res_sql.replace("'含回归分析、质性编码两套网课链接与观看顺序建议。'", "'含研究设计、变量操作化等配套习题与课堂案例，帮助动手练方法。'")

    tips_sql = _tipfix_sql(extract_sql_block(existing_sql, 'tips'))
    questions_sql = _kfix(extract_sql_block(existing_sql, 'questions'))
    answers_sql = _kfix(extract_sql_block(existing_sql, 'answers'))

    # 发展指导条目：优先复用现有块，没有时才用内置演示数据（避免重新生成时丢失）
    guides_ts = extract_ts_block(existing_ts, 'guides') or DEFAULT_GUIDES_TS
    guides_sql = extract_sql_block(existing_sql, 'guides') or DEFAULT_GUIDES_SQL

    # ---------- 写 seed.ts ----------
    write_ts(args.ts_out, teachers, course_list, link_list, evaluations,
             resources_list, res_ts, tips_ts, guides_ts, questions_ts)

    # ---------- 写 seed.sql ----------
    write_sql(args.sql_out, teachers, course_list, link_list, evaluations,
              resources_list, res_sql, tips_sql, guides_sql, questions_sql, answers_sql)

    print(f'✓ 已生成 {os.path.abspath(args.sql_out)}')
    print(f'✓ 已生成 {os.path.abspath(args.ts_out)}')


# 发展指导：用户提交条目的演示数据（分类 竞赛 / 升学·保研·考研·留学·双学位、辅修及微专业 / 实用工具）
# 首次生成或现有文件里还没有 guides 块时使用，之后一律复用现有块，避免重新生成时丢失。
DEFAULT_GUIDES_TS = """export const guides: Guide[] = [
  { id: uuid(901), category: '竞赛', subcategory: null, title: '全国大学生市场调查与分析大赛 · 历年优秀报告合集', description: '近三届国赛一二等奖报告 + 评分标准，选题和问卷设计可直接参考。', file_url: 'https://pan.quark.cn/s/9a1b2c3d4e5f', extract_code: 'zgzj', file_size: 0, uploader_name: '扬灵', uploader_contact: 'balalax54+whdxzgzj@gmail.com', vote_count: 28, report_count: 0, is_hidden: false, created_at: '2025-09-01T10:00:00Z' },
  { id: uuid(902), category: '竞赛', subcategory: null, title: '美赛 O 奖论文 + LaTeX 排版模板', description: '美赛 MCM/ICM 优秀论文若干篇，附可直接套用的 LaTeX 模板。', file_url: 'https://pan.baidu.com/s/1AbCdEfGhIjKlMnOpQrStUv', extract_code: 'mm99', file_size: 0, uploader_name: '数模小队长', uploader_contact: '', vote_count: 21, report_count: 0, is_hidden: false, created_at: '2025-09-06T10:00:00Z' },
  { id: uuid(903), category: '升学', subcategory: '保研', title: '政管院保研夏令营经验包（简历 + 面试题）', description: '个人陈述模板、中英文面试常见问题清单，以及几所目标院校的夏令营时间线。', file_url: 'https://pan.quark.cn/s/b2c3d4e5f6a7', extract_code: 'by01', file_size: 0, uploader_name: '已上岸的学哥', uploader_contact: 'balalax54+whdxzgzj@gmail.com', vote_count: 35, report_count: 0, is_hidden: false, created_at: '2025-09-10T10:00:00Z' },
  { id: uuid(904), category: '升学', subcategory: '考研', title: '政治学考研专业课真题与笔记（含院校对比）', description: '政治学原理、中外政治制度两门专业课的真题与整理笔记，另附几所院校的参考书目对比。', file_url: 'https://pan.baidu.com/s/1ZyXwVuTsRqPoNmLkJiHgF', extract_code: 'ky88', file_size: 0, uploader_name: '考研搭子', uploader_contact: '', vote_count: 24, report_count: 0, is_hidden: false, created_at: '2025-09-12T10:00:00Z' },
  { id: uuid(905), category: '升学', subcategory: '双学位、辅修及微专业', title: '双学位 / 辅修 / 微专业申请材料与培养方案汇总', description: '往年申请表样张、常见问题答复，以及法学 / 经济学双学位与微专业的培养方案对照。', file_url: 'https://pan.quark.cn/s/c3d4e5f6a7b8', extract_code: 'sx02', file_size: 0, uploader_name: '辅修过来人', uploader_contact: '', vote_count: 17, report_count: 0, is_hidden: false, created_at: '2025-09-15T10:00:00Z' },
  { id: uuid(906), category: '实用工具', subcategory: null, title: 'Zotero + LaTeX 论文写作模板包', description: 'Zotero 常用样式与文献库结构说明，配一套课程论文 LaTeX 模板。', file_url: 'https://pan.baidu.com/s/1QwErTyUiOpAsDfGhJkLzX', extract_code: 'tool', file_size: 0, uploader_name: '工具控', uploader_contact: '', vote_count: 13, report_count: 0, is_hidden: false, created_at: '2025-09-18T10:00:00Z' },
  { id: uuid(907), category: '升学', subcategory: '留学', title: '政治学 / 公共管理方向留学申请资料包', description: '选校定位、语言成绩要求、推荐信与个人陈述（SOP）要点，附几个热门项目的申请时间线。', file_url: 'https://pan.quark.cn/s/d4e5f6a7b8c9', extract_code: 'lx03', file_size: 0, uploader_name: '准备出国的同学', uploader_contact: '', vote_count: 9, report_count: 0, is_hidden: false, created_at: '2025-09-20T10:00:00Z' },
];"""

DEFAULT_GUIDES_SQL = """INSERT INTO public.guides (id, category, subcategory, title, description, file_url, extract_code, file_size, uploader_name, uploader_contact, vote_count, report_count, is_hidden, created_at) VALUES
  ('00000000-0000-4000-8000-000000000901', '竞赛', NULL, '全国大学生市场调查与分析大赛 · 历年优秀报告合集', '近三届国赛一二等奖报告 + 评分标准，选题和问卷设计可直接参考。', 'https://pan.quark.cn/s/9a1b2c3d4e5f', 'zgzj', 0, '扬灵', 'balalax54+whdxzgzj@gmail.com', 28, 0, false, '2025-09-01T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000902', '竞赛', NULL, '美赛 O 奖论文 + LaTeX 排版模板', '美赛 MCM/ICM 优秀论文若干篇，附可直接套用的 LaTeX 模板。', 'https://pan.baidu.com/s/1AbCdEfGhIjKlMnOpQrStUv', 'mm99', 0, '数模小队长', '', 21, 0, false, '2025-09-06T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000903', '升学', '保研', '政管院保研夏令营经验包（简历 + 面试题）', '个人陈述模板、中英文面试常见问题清单，以及几所目标院校的夏令营时间线。', 'https://pan.quark.cn/s/b2c3d4e5f6a7', 'by01', 0, '已上岸的学哥', 'balalax54+whdxzgzj@gmail.com', 35, 0, false, '2025-09-10T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000904', '升学', '考研', '政治学考研专业课真题与笔记（含院校对比）', '政治学原理、中外政治制度两门专业课的真题与整理笔记，另附几所院校的参考书目对比。', 'https://pan.baidu.com/s/1ZyXwVuTsRqPoNmLkJiHgF', 'ky88', 0, '考研搭子', '', 24, 0, false, '2025-09-12T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000905', '升学', '双学位、辅修及微专业', '双学位 / 辅修 / 微专业申请材料与培养方案汇总', '往年申请表样张、常见问题答复，以及法学 / 经济学双学位与微专业的培养方案对照。', 'https://pan.quark.cn/s/c3d4e5f6a7b8', 'sx02', 0, '辅修过来人', '', 17, 0, false, '2025-09-15T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000906', '实用工具', NULL, 'Zotero + LaTeX 论文写作模板包', 'Zotero 常用样式与文献库结构说明，配一套课程论文 LaTeX 模板。', 'https://pan.baidu.com/s/1QwErTyUiOpAsDfGhJkLzX', 'tool', 0, '工具控', '', 13, 0, false, '2025-09-18T10:00:00Z'),
  ('00000000-0000-4000-8000-000000000907', '升学', '留学', '政治学 / 公共管理方向留学申请资料包', '选校定位、语言成绩要求、推荐信与个人陈述（SOP）要点，附几个热门项目的申请时间线。', 'https://pan.quark.cn/s/d4e5f6a7b8c9', 'lx03', 0, '准备出国的同学', '', 9, 0, false, '2025-09-20T10:00:00Z')
ON CONFLICT (id) DO NOTHING;"""


def write_ts(path, teachers, courses, links, evaluations, resources, res_ts, tips_ts, guides_ts, questions_ts):
    L = []
    L.append('/**')
    L.append(' * 演示模式数据 —— 由 scripts/merge-evals.py 生成')
    L.append(' * 数据源：01_教师清单.xlsx + 04_课程评价副本.xlsx + 现有课程库')
    L.append(' * 未配置 Supabase 环境变量时，站点读取本文件；配置后将读取真实数据库。')
    L.append(' */')
    L.append("import type { Course, Teacher, CourseTeacher, Evaluation, Resource, Tip, Guide, Question } from '../lib/types';")
    L.append('')
    L.append("const uuid = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;")
    L.append('')

    L.append('export const teachers: Teacher[] = [')
    for t in teachers:
        L.append(f"  {{ id: {js(t['id'])}, name: {js(t['name'])}, title: {js(t['title'])}, department: {js(t['department'])}, research: {js(t['research'])}, email: {js(t['email'])}, intro: {js(t['intro'])} }},")
    L.append('];')
    L.append('')

    L.append('export const courses: Course[] = [')
    for c in courses:
        # 演示假字段（大纲/教材/考核方式/学分/建议年级）已不再展示，统一清空
        L.append(f"  {{ id: {js(c['id'])}, code: {js(c['code'])}, name: {js(c['name'])}, credit: 0, category: {js(c['category'])}, grade: 0, syllabus: '', assessment: '', textbook: '' }},")
    L.append('];')
    L.append('')

    L.append('export const courseTeachers: CourseTeacher[] = [')
    for l in links:
        L.append(f"  {{ course_id: {js(l['course_id'])}, teacher_id: {js(l['teacher_id'])}, semester: {js(l['semester'])} }},")
    L.append('];')
    L.append('')

    L.append('export const evaluations: Evaluation[] = [')
    for e in evaluations:
        L.append(f"  {{ id: {js(e['id'])}, course_id: {js(e['course_id'])}, teacher_id: {js_nullable(e['teacher_id'])}, teacher_name: {js_nullable(e['teacher_name'])}, teacher_names: {js_nullable(e['teacher_names'])}, course_category: {js_nullable(e['course_category'])}, user_identity: {js(e['user_identity'])}, student_grade: {e['student_grade'] if e['student_grade'] is not None else 'null'}, assessment: {js(e['assessment'])}, workload: {e['workload']}, comment: {js(e['comment'])}, advice: {js(e['advice'])}, is_anonymous: true, created_at: {js(e['created_at'])}, report_count: 0, is_hidden: false }},")
    L.append('];')
    L.append('')

    if resources is not None:
        L.append('export const resources: Resource[] = [')
        for r in resources:
            cid = js(r['course_id']) if r['course_id'] else 'null'
            L.append(f"  {{ id: {js(r['id'])}, course_id: {cid}, title: {js(r['title'])}, type: {js(r['type'])}, file_url: {js(r['file_url'])}, extract_code: {js(r['extract_code'])}, links: {js_links(r['links'])}, file_size: {r['file_size']}, uploader_name: {js(r['uploader_name'])}, uploader_contact: {js(r['uploader_contact'])}, description: {js(r['description'])}, is_verified: {'true' if r['is_verified'] else 'false'}, report_count: 0, is_hidden: false, created_at: {js(r['created_at'])} }},")
        L.append('];')
        L.append('')
    elif res_ts:
        L.append(res_ts)
        L.append('')
    if tips_ts:
        L.append(tips_ts)
        L.append('')
    if guides_ts:
        L.append(guides_ts)
        L.append('')
    if questions_ts:
        L.append(questions_ts)
        L.append('')

    with open(path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(L) + '\n')


def write_sql(path, teachers, courses, links, evaluations, resources, res_sql, tips_sql, guides_sql, questions_sql, answers_sql):
    L = []
    L.append('-- 由 scripts/merge-evals.py 自动生成')
    L.append('-- 用法：在 Supabase → SQL Editor 中执行（需先执行 schema.sql）')
    L.append('-- 采用固定 UUID，重复执行不会产生重复数据（ON CONFLICT DO NOTHING）')
    L.append('')
    L.append('BEGIN;')
    L.append('')

    L.append('INSERT INTO public.teachers (id, name, title, department, research, email, intro) VALUES')
    L.append(',\n'.join(
        f"  ({sql_str(t['id'])}, {sql_str(t['name'])}, {sql_str(t['title'])}, {sql_str(t['department'])}, {sql_str(t['research'])}, {sql_str(t['email'])}, {sql_str(t['intro'])})"
        for t in teachers))
    L.append('ON CONFLICT (id) DO NOTHING;')
    L.append('')

    L.append('INSERT INTO public.courses (id, code, name, credit, category, grade, syllabus, assessment, textbook) VALUES')
    L.append(',\n'.join(
        f"  ({sql_str(c['id'])}, {sql_str(c['code'])}, {sql_str(c['name'])}, 0, {sql_str(c['category'])}, 0, '', '', '')"
        for c in courses))
    L.append('ON CONFLICT (id) DO NOTHING;')
    L.append('')

    if links:
        L.append('INSERT INTO public.course_teachers (course_id, teacher_id, semester) VALUES')
        L.append(',\n'.join(
            f"  ({sql_str(l['course_id'])}, {sql_str(l['teacher_id'])}, {sql_str(l['semester'])})"
            for l in links))
        L.append('ON CONFLICT DO NOTHING;')
        L.append('')

    L.append('INSERT INTO public.evaluations (id, course_id, teacher_id, teacher_name, teacher_names, course_category, user_identity, student_grade, assessment, workload, comment, advice, is_anonymous, created_at, report_count, is_hidden) VALUES')
    L.append(',\n'.join(
        f"  ({sql_str(e['id'])}, {sql_str(e['course_id'])}, {sql_str(e['teacher_id'])}, {sql_str(e['teacher_name'])}, {sql_str(e['teacher_names'])}, {sql_str(e['course_category'])}, {sql_str(e['user_identity'])}, {sql_str(e['student_grade'])}, {sql_str(e['assessment'])}, {e['workload']}, {sql_str(e['comment'])}, {sql_str(e['advice'])}, true, {sql_str(e['created_at'])}, 0, false)"
        for e in evaluations))
    L.append('ON CONFLICT (id) DO NOTHING;')
    L.append('')

    if resources is not None:
        L.append('INSERT INTO public.resources (id, course_id, title, type, file_url, extract_code, links, file_size, uploader_name, uploader_contact, description, is_verified, report_count, is_hidden, created_at) VALUES')
        L.append(',\n'.join(
            f"  ({sql_str(r['id'])}, {sql_str(r['course_id'])}, {sql_str(r['title'])}, {sql_str(r['type'])}, {sql_str(r['file_url'])}, {sql_str(r['extract_code'])}, {sql_links(r['links'])}, {r['file_size']}, {sql_str(r['uploader_name'])}, {sql_str(r['uploader_contact'])}, {sql_str(r['description'])}, {'true' if r['is_verified'] else 'false'}, 0, false, {sql_str(r['created_at'])})"
            for r in resources))
        L.append('ON CONFLICT (id) DO NOTHING;')
        L.append('')
    elif res_sql:
        L.append(res_sql)
        L.append('')
    if tips_sql:
        L.append(tips_sql)
        L.append('')
    if guides_sql:
        L.append(guides_sql)
        L.append('')
    if questions_sql:
        L.append(questions_sql)
        L.append('')
    if answers_sql:
        L.append(answers_sql)
        L.append('')

    L.append('COMMIT;')
    with open(path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(L) + '\n')


if __name__ == '__main__':
    main()
