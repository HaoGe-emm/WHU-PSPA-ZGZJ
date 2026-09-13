# -*- coding: utf-8 -*-
"""
把填写好的《政管之珈》录入表导入为：
    1) supabase/seed.sql  —— 在 Supabase SQL Editor 执行，写入真实数据库
    2) src/data/seed.ts   —— 覆盖演示模式下的内置数据

用法：
    python scripts/import-from-xlsx.py --file 01_教师清单.xlsx --file 04_课程评价.xlsx --file 05_学习资源.xlsx --file 06_生活Tips.xlsx
    # 也支持单总表：
    python scripts/import-from-xlsx.py --file 政管之珈_数据录入模板.xlsx

数据流转（重要）：
    · 课程清单与课程-教师关联【不再手工填写】，由「课程评价」自动派生：
        - 每张评价里的「课程名称 + 课程类别」→ 一门课程（自动生成课程代码）
        - 评价里的「任课教师姓名」若能在「教师清单」匹配到 → 自动建立该课程与教师的关联
    · 评价默认全部匿名，不再收集昵称 / 邮箱 / 是否匿名。

规则：
    · 每个 Sheet 第 1 行为表头，第 2 行为说明，第 3 行起为数据
    · 最后一列「备注(不导入)」为「示例-请删除」的行会被自动忽略
    · 关键字段（课程名称、教师姓名、评价文字、资源标题）为空的行会被跳过
    · 课程名称 / 教师姓名的引用关系会被校验，错误汇总后中止输出
"""

import argparse
import datetime as dt
import os
import re
import uuid

from openpyxl import load_workbook

NS = uuid.UUID('6ba7b810-9dad-11d1-80b4-00c04fd430c8')  # URL namespace
FIRST_DATA_ROW = 3
DEFAULT_SEMESTER = '2024-2025-1'

COURSE_CATS = ['通识必修课', '通识选修课', '公共基础课', '专业必修课', '专业选修课', '跨学院专业课']
RES_TYPES = ['课件', '笔记', '教材', '作业模板', '复习建议', '试卷及习题']
TIP_CATS = ['食堂', '打印', '快递', '交通', '其他']


def stable_id(*parts):
    return str(uuid.uuid5(NS, 'zhengguan:' + ':'.join(str(p) for p in parts)))


def cell(row, key, _table=None):
    """读取单元格并转为去空格字符串（第三参数保留，仅为可读性）"""
    v = row.get(key)
    if v is None:
        return ''
    return str(v).strip()


def get_field(row, *names):
    """优先精确匹配，再按「键名包含候选子串」模糊匹配（应对表头被微调的情况）"""
    for n in names:
        if n in row:
            return str(row[n]).strip()
    for k in row:
        if k and any(n in str(k) for n in names):
            return str(row[k]).strip()
    return ''


def read_sheet(wb_list, name):
    """从多个工作簿中收集同名 Sheet 的数据行（Sheet 缺失则跳过，示例行自动忽略）"""
    rows = []
    for path, wb in wb_list:
        if name not in wb.sheetnames:
            continue
        ws = wb[name]
        headers = [c.value for c in ws[1]]
        for i, r in enumerate(ws.iter_rows(min_row=FIRST_DATA_ROW, values_only=True), start=FIRST_DATA_ROW):
            row = dict(zip(headers, r))
            if not any(v not in (None, '') for v in r):
                continue
            note = row.get('备注(不导入)')
            if note and '示例' in str(note):
                continue
            row['__source'] = f'{os.path.basename(path)} 第 {i} 行'
            rows.append(row)
    return rows


def sql_str(v):
    return "'" + str(v).replace("'", "''") + "'"


def sql_val(v, kind='str'):
    if v in (None, ''):
        return 'null'
    if kind == 'int':
        try:
            return str(int(float(v)))
        except (TypeError, ValueError):
            return 'null'
    if kind == 'num':
        try:
            return str(round(float(v), 4))
        except (TypeError, ValueError):
            return '0'
    if kind == 'bool':
        return 'true' if str(v).strip() in ('是', 'true', 'True', '1', 'Y', 'y') else 'false'
    return sql_str(v)


def js(v):
    if v is None:
        return "''"
    s = str(v).replace('\\', '\\\\').replace("'", "\\'").replace('\n', '\\n').replace('\r', '')
    return f"'{s}'"


def is_yes(v):
    return str(v).strip() in ('是', 'true', 'True', '1', 'Y', 'y')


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


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--file', required=True, action='append',
                    help='填写好的 xlsx 路径，可多次传入（多表合并，如拆分发给不同同学的场景）')
    ap.add_argument('--sql-out', default='supabase/seed.sql')
    ap.add_argument('--ts-out', default='src/data/seed.ts')
    ap.add_argument('--semester', default=DEFAULT_SEMESTER)
    args = ap.parse_args()

    files = args.file
    wb_list = []
    for f in files:
        if not os.path.exists(f):
            raise SystemExit(f'找不到文件：{f}')
        wb_list.append((f, load_workbook(f, data_only=True)))
    print(f'读取 {len(wb_list)} 个文件：' + '、'.join(os.path.basename(f) for f in files))
    print()

    teachers_raw = read_sheet(wb_list, '教师清单')
    evals_raw = read_sheet(wb_list, '课程评价')
    resources_raw = read_sheet(wb_list, '学习资源')
    tips_raw = read_sheet(wb_list, '生活Tips')

    if not (teachers_raw or evals_raw or resources_raw or tips_raw):
        raise SystemExit(
            '没有读到任何数据。请检查：\n'
            '  1. 数据是否填在第 3 行及以后（示例行会被自动忽略）\n'
            '  2. Sheet 名称是否为「教师清单 / 课程评价 / 学习资源 / 生活Tips」\n'
            '  3. --file 是否指向填好的表格（而不是空白模板）'
        )

    errors = []

    # ---------- 教师 ----------
    teachers, name_to_id = [], {}
    for r in teachers_raw:
        name = cell(r, '教师姓名', 'teachers')
        if not name:
            continue
        if name in name_to_id:
            errors.append(f'教师清单（{r.get("__source", "")}）：教师姓名重复：{name}')
            continue
        tid = stable_id('teacher', name)
        name_to_id[name] = tid
        teachers.append({
            'id': tid, 'name': name, 'title': cell(r, '职称') or '',
            'department': cell(r, '所属系所') or '',
            'research': cell(r, '研究方向'), 'email': cell(r, '邮箱'), 'intro': cell(r, '简介'),
        })

    # ---------- 由「课程评价」派生课程（课程名称 + 课程类别） ----------
    courses = []
    course_name_to = {}          # 课程名称 -> course dict
    course_order = []
    for r in evals_raw:
        name = cell(r, '课程名称', 'eval')
        if not name:
            continue
        if name in course_name_to:
            continue
        cat = cell(r, '课程类别') or '专业选修课'
        if cat not in COURSE_CATS:
            errors.append(f'课程评价（{r.get("__source", "")}）：课程类别「{cat}」不在允许范围内，已按「专业选修课」处理')
            cat = '专业选修课'
        course_name_to[name] = {
            'name': name, 'category': cat,
            'credit': 0, 'grade': 1, 'syllabus': '', 'assessment': '', 'textbook': '',
        }
        course_order.append(name)
    # 资源里提到的课程（若评价未覆盖）也补进去，类别缺省
    for r in resources_raw:
        name = cell(r, '课程名称(可空)')
        if name and name not in course_name_to:
            course_name_to[name] = {
                'name': name, 'category': '专业选修课',
                'credit': 0, 'grade': 1, 'syllabus': '', 'assessment': '', 'textbook': '',
            }
            course_order.append(name)

    for i, name in enumerate(course_order, start=1):
        c = course_name_to[name]
        cid = stable_id('course', name)
        c['id'] = cid
        c['code'] = f'C{i:04d}'      # 学生不填课程代码，自动生成
        courses.append(c)

    # ---------- 由「课程评价」派生课程-教师关联 ----------
    links = []
    seen_links = set()
    for r in evals_raw:
        name = cell(r, '课程名称', 'eval')
        tname = cell(r, '任课教师姓名')
        if not name or not tname:
            continue
        if name not in course_name_to:
            continue
        if tname not in name_to_id:      # 外院 / 未在清单的老师 → 不建立关联（评价里保留自由姓名）
            continue
        key = (course_name_to[name]['id'], name_to_id[tname], args.semester)
        if key in seen_links:
            continue
        seen_links.add(key)
        links.append({'course_id': key[0], 'teacher_id': key[1], 'semester': key[2]})

    # ---------- 评价 ----------
    def year_identity(seed_text):
        n = abs(hash(seed_text)) % 9000 + 1000
        return f"政管同学_{dt.date.today().year}{n}"

    evaluations = []
    for r in evals_raw:
        name = cell(r, '课程名称', 'eval')
        comment = get_field(r, '总体评价', '对老师的文字评价')
        if not name or not comment:
            continue
        if name not in course_name_to:
            errors.append(f'课程评价（{r.get("__source", "")}）：课程「{name}」未生成课程记录')
            continue
        tname = cell(r, '任课教师姓名')
        # 教师不在「教师清单」中（如外院老师）：不报错，改为自由填写姓名，不关联教师库
        teacher_id = name_to_id.get(tname) if tname else None
        teacher_name = None if teacher_id else (tname if tname else None)

        wl_raw = cell(r, '任务量(1-5)')
        if not wl_raw:
            errors.append(f'课程评价（{r.get("__source", "")}）：「任务量」为必填 1-5（课程：{name}）')
            continue
        workload = to_int(wl_raw, 3, 1, 5)

        sg = cell(r, '学生成绩(百分制)')
        student_grade = None
        if sg:
            try:
                student_grade = max(0, min(100, int(float(sg))))
            except (TypeError, ValueError):
                errors.append(f'课程评价（{r.get("__source", "")}）：学生成绩「{sg}」不是 0-100 的数字')
                continue

        evaluations.append({
            'id': stable_id('eval', name, tname, comment[:32]),
            'course_id': course_name_to[name]['id'],
            'teacher_id': teacher_id,
            'teacher_name': teacher_name,
            'user_identity': year_identity(name + comment[:16]),
            'student_grade': student_grade,
            'assessment': get_field(r, '考核方式及任务类型', '考核方式'),
            'workload': workload,
            'comment': comment,
            'advice': get_field(r, '学习建议', '复习经验'),
            'is_anonymous': True,
            'created_at': dt.datetime.now(dt.timezone.utc).isoformat(),
            'report_count': 0, 'is_hidden': False,
        })

    # ---------- 资源 ----------
    resources = []
    for r in resources_raw:
        title = cell(r, '标题', 'resources')
        url = cell(r, '网盘链接/文件URL', 'resources')
        if not title or not url:
            continue
        name = cell(r, '课程名称(可空)')
        course_id = None
        if name:
            if name not in course_name_to:
                errors.append(f'学习资源（{r.get("__source", "")}）：课程「{name}」在课程清单（由评价派生）中找不到，已置为通用资源')
            else:
                course_id = course_name_to[name]['id']
        if re.search(r'pan\.baidu|quark|aliyundrive|weiyun|lanzou|123pan', url, re.I) and not cell(r, '提取码'):
            errors.append(f'学习资源（{r.get("__source", "")}）：网盘链接缺少提取码（{title}）')
        rtype = cell(r, '资源类型') or '笔记'
        if rtype not in RES_TYPES:
            errors.append(f'学习资源（{r.get("__source", "")}）：资源类型「{rtype}」不在允许范围内')
            rtype = '笔记'
        size_mb = to_int(cell(r, '文件大小(MB)'), 0, 0, 5)
        resources.append({
            'id': stable_id('res', title, url),
            'course_id': course_id,
            'title': title,
            'type': rtype,
            'file_url': url,
            'extract_code': cell(r, '提取码'),
            'file_size': int(size_mb * 1024 * 1024),
            'uploader_name': cell(r, '上传人昵称') or '匿名同学',
            'uploader_contact': cell(r, '联系方式(选填)'),
            'description': cell(r, '简介'),
            'is_verified': is_yes(cell(r, '是否已认证')),
            'report_count': 0, 'is_hidden': False,
            'created_at': dt.datetime.now(dt.timezone.utc).isoformat(),
        })

    # ---------- Tips ----------
    tips = []
    for r in tips_raw:
        title = cell(r, '标题', 'tips')
        if not title:
            continue
        cat = cell(r, '分类') or '其他'
        if cat not in TIP_CATS:
            errors.append(f'生活Tips（{r.get("__source", "")}）：分类「{cat}」不在允许范围内')
            cat = '其他'
        tips.append({
            'id': stable_id('tip', title),
            'category': cat, 'title': title, 'content': cell(r, '内容'),
            'location': cell(r, '位置'), 'user_submitted': cell(r, '提交人昵称') or '匿名同学',
            'vote_count': 0, 'report_count': 0, 'is_hidden': False,
            'created_at': dt.datetime.now(dt.timezone.utc).isoformat(),
        })

    if errors:
        print('发现 %d 处问题，已中止导入：' % len(errors))
        for e in errors[:50]:
            print('  - ' + e)
        raise SystemExit(1)

    write_sql(args.sql_out, courses, teachers, links, evaluations, resources, tips)
    write_ts(args.ts_out, courses, teachers, links, evaluations, resources, tips,
             ', '.join(os.path.basename(f) for f in files))

    print(f'✓ 课程（由评价派生）{len(courses)} 门 / 教师 {len(teachers)} 位 / 关联（由评价派生）{len(links)} 条')
    print(f'✓ 评价 {len(evaluations)} 条 / 资源 {len(resources)} 份 / Tips {len(tips)} 条')
    print(f'✓ 已生成 {os.path.abspath(args.sql_out)}')
    print(f'✓ 已生成 {os.path.abspath(args.ts_out)}')


def write_sql(path, courses, teachers, links, evaluations, resources, tips):
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    L = []
    L.append('-- 由 scripts/import-from-xlsx.py 自动生成')
    L.append('-- 用法：在 Supabase → SQL Editor 中执行（需先执行 schema.sql）')
    L.append('-- 采用固定 UUID，重复执行不会产生重复数据（ON CONFLICT DO NOTHING）')
    L.append('')
    L.append('BEGIN;')
    L.append('')

    def insert(table, cols, rows):
        if not rows:
            return
        L.append(f'INSERT INTO public.{table} ({", ".join(cols)}) VALUES')
        body = []
        for r in rows:
            body.append('  (' + ', '.join(r) + ')')
        L.append(',\n'.join(body) + f'\nON CONFLICT DO NOTHING;')
        L.append('')

    insert('teachers', ['id', 'name', 'title', 'department', 'research', 'email', 'intro'], [
        [sql_val(t['id']), sql_val(t['name']), sql_val(t['title']), sql_val(t['department']),
         sql_val(t['research']), sql_val(t['email']), sql_val(t['intro'])] for t in teachers])

    insert('courses', ['id', 'code', 'name', 'credit', 'category', 'grade', 'syllabus', 'assessment', 'textbook'], [
        [sql_val(c['id']), sql_val(c['code']), sql_val(c['name']), str(c['credit']),
         sql_val(c['category']), str(c['grade']), sql_val(c['syllabus']),
         sql_val(c['assessment']), sql_val(c['textbook'])] for c in courses])

    insert('course_teachers', ['course_id', 'teacher_id', 'semester'], [
        [sql_val(l['course_id']), sql_val(l['teacher_id']), sql_val(l['semester'])] for l in links])

    insert('evaluations', ['id', 'course_id', 'teacher_id', 'teacher_name', 'user_identity',
                           'student_grade', 'assessment', 'workload',
                           'comment', 'advice', 'is_anonymous', 'report_count', 'is_hidden'], [
        [sql_val(e['id']), sql_val(e['course_id']), sql_val(e['teacher_id']), sql_val(e.get('teacher_name')),
         sql_val(e['user_identity']),
         (str(e['student_grade']) if e['student_grade'] is not None else 'null'),
         sql_val(e['assessment']), str(e['workload']),
         sql_val(e['comment']), sql_val(e.get('advice')), 'true', '0', 'false'] for e in evaluations])

    insert('resources', ['id', 'course_id', 'title', 'type', 'file_url', 'extract_code',
                         'file_size', 'uploader_name', 'uploader_contact', 'description',
                         'is_verified', 'report_count', 'is_hidden'], [
        [sql_val(r['id']), sql_val(r['course_id']), sql_val(r['title']), sql_val(r['type']),
         sql_val(r['file_url']), sql_val(r['extract_code']), str(r['file_size']),
         sql_val(r['uploader_name']), sql_val(r['uploader_contact']), sql_val(r['description']),
         sql_val(r['is_verified'], 'bool'), '0', 'false'] for r in resources])

    insert('tips', ['id', 'category', 'title', 'content', 'location', 'user_submitted',
                    'vote_count', 'report_count', 'is_hidden'], [
        [sql_val(t['id']), sql_val(t['category']), sql_val(t['title']), sql_val(t['content']),
         sql_val(t['location']), sql_val(t['user_submitted']), '0', '0', 'false'] for t in tips])

    L.append('COMMIT;')
    with open(path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(L) + '\n')


def write_ts(path, courses, teachers, links, evaluations, resources, tips, src):
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    L = []
    L.append('/**')
    L.append(' * 演示模式数据 —— 由 scripts/import-from-xlsx.py 自动生成')
    L.append(f' * 数据源：{os.path.basename(src)}')
    L.append(' *')
    L.append(' * 未配置 Supabase 环境变量时，站点读取本文件；配置后将读取真实数据库。')
    L.append(' */')
    L.append("import type { Course, Teacher, CourseTeacher, Evaluation, Resource, Tip, Question } from '../lib/types';")
    L.append('')

    L.append('export const teachers: Teacher[] = [')
    for t in teachers:
        L.append(f"  {{ id: {js(t['id'])}, name: {js(t['name'])}, title: {js(t['title'])}, "
                 f"department: {js(t['department'])}, "
                 f"research: {js(t['research'])}, email: {js(t['email'])}, intro: {js(t['intro'])} }},")
    L.append('];')
    L.append('')

    L.append('export const courses: Course[] = [')
    for c in courses:
        L.append(f"  {{ id: {js(c['id'])}, code: {js(c['code'])}, name: {js(c['name'])}, "
                 f"credit: {c['credit']}, category: {js(c['category'])}, grade: {c['grade']}, "
                 f"syllabus: {js(c['syllabus'])}, assessment: {js(c['assessment'])}, "
                 f"textbook: {js(c['textbook'])} }},")
    L.append('];')
    L.append('')

    L.append('export const courseTeachers: CourseTeacher[] = [')
    for l in links:
        L.append(f"  {{ course_id: {js(l['course_id'])}, teacher_id: {js(l['teacher_id'])}, "
                 f"semester: {js(l['semester'])} }},")
    L.append('];')
    L.append('')

    L.append('export const evaluations: Evaluation[] = [')
    for e in evaluations:
        tid = js(e['teacher_id']) if e['teacher_id'] else 'null'
        tname = js(e.get('teacher_name')) if e.get('teacher_name') else 'null'
        sg = e['student_grade'] if e['student_grade'] is not None else 'null'
        L.append(f"  {{ id: {js(e['id'])}, course_id: {js(e['course_id'])}, teacher_id: {tid}, teacher_name: {tname}, "
                 f"user_identity: {js(e['user_identity'])}, student_grade: {sg}, "
                 f"assessment: {js(e['assessment'])}, "
                 f"workload: {e['workload']}, "
                 f"comment: {js(e['comment'])}, advice: {js(e.get('advice'))}, is_anonymous: true, "
                 f"created_at: {js(e['created_at'])}, report_count: 0, is_hidden: false }},")
    L.append('];')
    L.append('')

    L.append('export const resources: Resource[] = [')
    for r in resources:
        cid = js(r['course_id']) if r['course_id'] else 'null'
        L.append(f"  {{ id: {js(r['id'])}, course_id: {cid}, title: {js(r['title'])}, "
                 f"type: {js(r['type'])}, file_url: {js(r['file_url'])}, extract_code: {js(r['extract_code'])}, "
                 f"file_size: {r['file_size']}, uploader_name: {js(r['uploader_name'])}, "
                 f"uploader_contact: {js(r['uploader_contact'])}, description: {js(r['description'])}, "
                 f"is_verified: {'true' if r['is_verified'] else 'false'}, report_count: 0, "
                 f"is_hidden: false, created_at: {js(r['created_at'])} }},")
    L.append('];')
    L.append('')

    L.append('export const tips: Tip[] = [')
    for t in tips:
        L.append(f"  {{ id: {js(t['id'])}, category: {js(t['category'])}, title: {js(t['title'])}, "
                 f"content: {js(t['content'])}, location: {js(t['location'])}, "
                 f"user_submitted: {js(t['user_submitted'])}, vote_count: 0, report_count: 0, "
                 f"is_hidden: false, created_at: {js(t['created_at'])} }},")
    L.append('];')
    L.append('')

    L.append('// 问答区内容由站内提交产生（模板未收录），这里保留为空数组')
    L.append('export const questions: Question[] = [];')
    L.append('')

    with open(path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(L))


if __name__ == '__main__':
    main()
