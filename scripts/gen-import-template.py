# -*- coding: utf-8 -*-
"""
生成《政管之珈》线下数据录入模板 xlsx

用法：
    python scripts/gen-import-template.py                      # 输出到工作目录根
    python scripts/gen-import-template.py --out 路径.xlsx       # 自定义输出路径
    python scripts/gen-import-template.py --split-dir 录入表格  # 同时输出可分发文件

模板结构（每个数据 Sheet）：
    第 1 行 = 表头（导入脚本按表头识别字段）
    第 2 行 = 字段说明 / 填写要求
    第 3 行起 = 数据行（浅黄底色为示例行，最后一列标记「示例-请删除」，导入时自动忽略）

数据流转说明：
    · 教师清单（01）：已由管理员预填全院教师，学生一般无需再填。
    · 课程评价（04）：最核心的一张表。系统会据此【自动派生】出：
        - 课程清单（课程名称 + 课程类别，无需手工维护）
        - 课程-教师关联（评价中提到的、且能匹配「教师清单」的教师，自动建立关联）
    · 学习资源（05）、生活Tips（06）：独立填写，不依赖其他表。
"""

import argparse
import os
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.utils import get_column_letter

DATA_ROWS = 1000          # 下拉验证生效行数
FIRST_DATA_ROW = 3        # 数据起始行

HEADER_FILL = PatternFill('solid', fgColor='2F6846')   # 珞珈绿
NOTE_FILL = PatternFill('solid', fgColor='F1F5F4')
SAMPLE_FILL = PatternFill('solid', fgColor='FFF8DB')
THIN = Side(style='thin', color='D9DEDC')
BORDER = Border(left=THIN, right=THIN, top=THIN, bottom=THIN)

COURSE_CATS = '"通识必修课,通识选修课,公共基础课,专业必修课,专业选修课,跨学院专业课"'

SHEETS = {
    '教师清单': {
        'headers': ['所属系所', '教师姓名', '职称', '研究方向', '邮箱', '简介', '备注(不导入)'],
        'notes': ['必填（此表已预填全院教师，一般无需改动）', '必填，需与评价里出现的姓名一致',
                  '下拉：教授/副教授/讲师/助理教授/研究员/副研究员/特聘副研究员/聘期制讲师/博士后',
                  '选填，如：公共政策分析', '选填，仅后台可见，不在前端展示',
                  '选填，1-2 句话', '示例行请保持「示例-请删除」'],
        'widths': [18, 14, 12, 26, 26, 46, 18],
        'dv': {3: '"教授,副教授,讲师,助理教授,研究员,副研究员,特聘副研究员,聘期制讲师,博士后"'},
        'samples': [
            ['政治学与行政学系', '示例甲', '教授', '政治学理论、中国政治', 'example@whu.edu.cn', '长期从事政治学基础理论研究，主讲政治学原理。', '示例-请删除'],
            ['行政管理系', '示例乙', '副教授', '公共政策分析、政策评估', 'example2@whu.edu.cn', '研究方向为公共政策过程与政策评估方法。', '示例-请删除'],
        ],
    },
    '课程评价': {
        'headers': ['课程名称', '课程类别', '任课教师姓名', '学生成绩(百分制)', '考核方式及任务类型',
                    '任务量(1-5)', '总体评价', '学习建议（复习经验，选填）', '备注(不导入)'],
        'notes': ['必填，写全称，如「政治学原理」', '下拉六选一：通识必修课/通识选修课/公共基础课/专业必修课/专业选修课/跨学院专业课',
                  '选填；本院老师请在「教师清单」里找全名填写，外院老师直接填姓名；留空=该课程整体评价',
                  '选填，0-100，填你自己这门课的成绩',
                  '选填，如：闭卷考试（期末60%+平时40%）+ 小组报告 / 读书笔记',
                  '下拉 1-5，5 = 任务量最多',
                  '必填，建议 ≥30 字：上课节奏、考核方式、给分情况、收获',
                  '选填，写复习方法、资料推荐、踩坑提醒等经验，越具体越帮人', '示例行请保持「示例-请删除」'],
        'widths': [20, 14, 14, 14, 40, 12, 60, 60, 18],
        'dv': {2: COURSE_CATS, 6: '"1,2,3,4,5"'},
        'samples': [
            ['政治学原理', '专业必修课', '示例甲', 88, '期末闭卷（重点明确）+ 一次小组汇报', 3,
             '老师讲得很清楚，政治学框架一下就搭起来了。平时一次小组汇报，期末闭卷但重点明确，认真复习85+没问题。',
             '期末前两周背课件里标红的名词解释，配合近三年真题练手感；小组汇报提前组队、选题别太大。', '示例-请删除'],
            ['公共管理学', '专业必修课', '示例乙', 85, '小组政策分析报告', 5,
             '小组政策分析报告要认真做，占用时间多但收获大。老师反馈很细，给分看报告质量。',
             '政策分析报告越早开题越好，多找优秀范本拆结构；文献用知网高级检索能省不少时间。', '示例-请删除'],
        ],
    },
    '学习资源': {
        'headers': ['课程名称(可空)', '资源类型', '标题', '简介', '网盘链接/文件URL', '提取码',
                    '文件大小(MB)', '上传人昵称', '联系方式(选填)', '是否已认证', '备注(不导入)'],
        'notes': ['选填，填这门课在「课程评价」里用的全称；留空=通用资源', '下拉：课件/笔记/教材/作业模板/复习建议/试卷及习题',
                  '必填', '选填，说明资料内容与适用场景',
                  '必填，http/https 开头；网盘链接必须填提取码', '网盘资源必填，直传文件留空',
                  '直传文件填具体 MB 数，网盘资源留空', '必填，展示在资源卡片上',
                  '选填，QQ/微信，便于同学请教', '下拉：是/否，「是」则前端显示「已认证」标签',
                  '示例行请保持「示例-请删除」'],
        'widths': [16, 14, 34, 40, 42, 12, 12, 14, 18, 12, 18],
        'dv': {2: '"课件,笔记,教材,作业模板,复习建议,试卷及习题"', 10: '"是,否"'},
        'samples': [
            ['政治学原理', '笔记', '政治学原理 · 期末复习提纲（2024秋）', '按老师划的重点整理，含名词解释与简答题模板，共18页。',
             'https://pan.baidu.com/s/1xxxxxx', 'zg01', '', '阿政', '', '是', '示例-请删除'],
            ['', '课件', '公共管理学 · 全学期课件合集', '全学期12次课 PPT，含课堂补充案例。',
             'https://pan.quark.cn/s/xxxxxx', 'zg02', '', '珞珈山民', '', '否', '示例-请删除'],
        ],
    },
    '生活Tips': {
        'headers': ['分类', '标题', '内容', '位置', '提交人昵称', '备注(不导入)'],
        'notes': ['下拉：食堂/打印/快递/交通/其他', '必填', '必填，说清在哪、多少钱、什么时间',
                  '选填，如「图书馆一楼」', '必填', '示例行请保持「示例-请删除」'],
        'widths': [12, 34, 50, 20, 14, 18],
        'dv': {1: '"食堂,打印,快递,交通,其他"'},
        'samples': [
            ['打印', '图书馆打印店比文理学部便宜一半', '图书馆一楼打印店黑白0.1元/面，文理学部要0.2元。期末大量打印建议去图书馆。', '图书馆一楼', '打印侠', '示例-请删除'],
            ['食堂', '桂园食堂三楼晚8点后半价', '部分窗口晚8点后开始打折，复习到晚上的同学可以去碰碰运气。', '桂园食堂', '干饭人', '示例-请删除'],
        ],
    },
}

GUIDE = [
    ('政管之珈 · 数据录入模板', 'title'),
    ('用途：把真实的课程评价、教师、资源、生活 Tips 一次性整理好，由管理员导入网站与数据库。', ''),
    ('', ''),
    ('【填写步骤】', 'h'),
    ('1. 每个 Sheet 的第 1 行是表头（请不要改名、不要调整列顺序）；第 2 行是填写要求。', ''),
    ('2. 浅黄底色的是示例行，最后一列标记了「示例-请删除」，正式导入前请把这些行删掉（不删也会被自动忽略）。', ''),
    ('3. 带下拉箭头的列请从下拉里选，避免系统识别不了同义词（如「专业必修课」不要写成「必修」）。', ''),
    ('4. 「课程清单」和「课程-教师关联」无需手工填写：系统会从「课程评价」里自动提取课程名称与类别，', ''),
    ('   并根据评价中提到的教师（与「教师清单」匹配）自动建立「课程-教师」关联。你只需认真填好「课程评价」。', ''),
    ('5. 「课程评价」里的教师姓名请与「教师清单」里的全名保持一致；外院老师不在清单里，直接填姓名即可。', ''),
    ('6. 填完发回给管理员即可，不需要懂 Git 或数据库。', ''),
    ('', ''),
    ('【重要提醒】', 'h'),
    ('· 评价请基于真实学习体验、客观理性表达，禁止人身攻击与不实信息；违规内容会被举报隐藏。', ''),
    ('· 所有评价默认匿名发布，无需填写昵称与邮箱；前端统一以「政管同学_2024001」这类随机标识展示。', ''),
    ('· 分享资料请确认已获得原作者授权，大文件（>5MB）请传百度网盘/夸克网盘，链接必须附提取码。', ''),
    ('· 涉及保研、双学位等政策信息，请以学院教务办正式文件为准。', ''),
    ('', ''),
    ('【Sheet 说明】', 'h'),
    ('· 教师清单（01）：姓名需与评价里出现的写法完全一致；此表已预填全院教师，一般无需再填。', ''),
    ('· 课程评价（04）：最核心的一张表，系统据它自动生成课程清单与课程-教师关联；建议发动学长学姐各写 5-8 条真实评价。', ''),
    ('· 学习资源（05）：初始放 3-5 份核心课程笔记/课件（经授权），可按课程名称关联。', ''),
    ('· 生活Tips（06）：食堂/打印/快递/交通的小经验，点赞超 10 次会自动置顶。', ''),
]


def style_header(ws, ncol):
    for c in range(1, ncol + 1):
        cell = ws.cell(row=1, column=c)
        cell.font = Font(bold=True, color='FFFFFF', size=11)
        cell.fill = HEADER_FILL
        cell.alignment = Alignment(horizontal='center', vertical='center', wrap_text=True)
        cell.border = BORDER
    ws.row_dimensions[1].height = 26


def style_notes(ws, ncol):
    for c in range(1, ncol + 1):
        cell = ws.cell(row=2, column=c)
        cell.font = Font(size=9, color='64748B', italic=True)
        cell.fill = NOTE_FILL
        cell.alignment = Alignment(horizontal='left', vertical='center', wrap_text=True)
        cell.border = BORDER
    ws.row_dimensions[2].height = 46


def build_sheet(ws, conf):
    headers, notes, widths = conf['headers'], conf['notes'], conf['widths']
    ws.append(headers)
    ws.append(notes)
    style_header(ws, len(headers))
    style_notes(ws, len(headers))

    for i, w in enumerate(widths, start=1):
        ws.column_dimensions[get_column_letter(i)].width = w

    for sample in conf.get('samples', []):
        ws.append(sample)
        r = ws.max_row
        for c in range(1, len(headers) + 1):
            cell = ws.cell(row=r, column=c)
            cell.fill = SAMPLE_FILL
            cell.border = BORDER
            cell.alignment = Alignment(vertical='top', wrap_text=True)

    end_row = FIRST_DATA_ROW + DATA_ROWS
    for col_idx, formula in conf.get('dv', {}).items():
        letter = get_column_letter(col_idx)
        dv = DataValidation(type='list', formula1=formula, allow_blank=True, showDropDown=False)
        dv.error = '请从下拉列表中选择'
        dv.errorTitle = '取值不在允许范围内'
        dv.prompt = '请从下拉列表中选择'
        dv.promptTitle = '选择'
        ws.add_data_validation(dv)
        dv.add(f'{letter}{FIRST_DATA_ROW}:{letter}{end_row}')

    ws.freeze_panes = f'A{FIRST_DATA_ROW}'


def build_guide(ws):
    ws.column_dimensions['A'].width = 112
    ws.sheet_view.showGridLines = False
    for i, (text, kind) in enumerate(GUIDE, start=1):
        cell = ws.cell(row=i, column=1, value=text)
        cell.alignment = Alignment(vertical='center', wrap_text=True)
        if kind == 'title':
            cell.font = Font(size=18, bold=True, color='2F6846')
            ws.row_dimensions[i].height = 32
        elif kind == 'h':
            cell.font = Font(size=12, bold=True, color='2F6846')
            ws.row_dimensions[i].height = 22
        else:
            cell.font = Font(size=10, color='334155')
            ws.row_dimensions[i].height = 18


# ------------------------------------------------------------------
# 拆分版：每张表一个独立文件，方便分发给不同同学并行填写
#   注意：01 教师清单已由管理员预填，不在此处重新生成（避免覆盖真实数据）。
# ------------------------------------------------------------------
AUDIENCE = {
    '教师清单': '已有全院教师，一般无需再填；如需补充新人请联系管理员',
    '课程评价': '大三、大四的学长学姐（每人 5-8 条，最核心的一张表）',
    '学习资源': '笔记记得好、愿意分享的同学（1-2 人）',
    '生活Tips': '所有人，随手填，门槛最低',
}

SPLIT_NOTES = {
    '课程评价': [
        '· 请基于真实学习体验客观评价：一条好评价 = 上课节奏 + 考核方式 + 给分情况 + 实际收获。',
        '· 「总体评价」建议 30 字以上，越具体越有用；禁止人身攻击与不实信息，违规内容会被举报隐藏。',
        '· 「课程名称」写全称（与同学保持一致即可），系统会据此自动建立课程清单，无需另填课程表。',
        '· 「课程类别」下拉六选一，以培养方案归类为准（例如经济学原理常由经管院开设，归「跨学院专业课」）。',
        '· 「任课教师姓名」选填：本院老师请在「教师清单」里找全名；外院老师直接填姓名；留空=该课程整体评价。',
        '· 「任务量」为必填的 1-5 星下拉；「学生成绩」「考核方式及任务类型」「学习建议」选填。',
        '· 「学习建议」选填：写复习经验、资料推荐、踩坑提醒，越具体越帮学弟学妹。',
        '· 默认匿名：无需填写昵称与邮箱，前端显示的是系统随机生成的「政管同学_2024xxxx」标识。',
        '· 建议一人写一页：把自己上过的课按「印象最深」排个序，挑前 5-8 门写。',
    ],
    '学习资源': [
        '· 分享前请确认已获得原作者（老师或同学）授权，课件类尤其注意。',
        '· 大文件（>5MB）请传到百度网盘 / 夸克网盘，然后把链接和提取码填进来；网盘链接没有提取码会被拒绝。',
        '· 「课程名称(可空)」可留空（表示通用资源，如试卷及习题、PPT 模板）；填了就写这门课在「课程评价」里的全称。',
        '· 「是否已认证」填「是」的话，前端会显示绿色「已认证」标签，建议只给经过核实、质量可靠的资料标「是」。',
        '· 「文件大小」只有直接上传的文件才填；网盘资源留空。',
    ],
    '生活Tips': [
        '· 一条好 Tip = 说清在哪、多少钱、什么时间。比如「图书馆一楼打印 0.1 元/面，比文理学部便宜一半」。',
        '· 「分类」从下拉里选：食堂 / 打印 / 快递 / 交通 / 其他。',
        '· 点赞超过 10 次的 Tips 会自动置顶，好内容不会被埋掉。',
        '· 门槛最低的一张表，随手想到随手记，五行也算帮忙了。',
    ],
}

# 拆分文件只生成「需要学生填写」的空白表（01 教师清单已预填，单独分发）
SPLIT_ORDER = ['课程评价', '学习资源', '生活Tips']
SPLIT_PREFIX = {'课程评价': '04', '学习资源': '05', '生活Tips': '06'}

COMMON_RULES = [
    '1. 第 1 行是表头，请不要改名、不要插入或调整列顺序（系统按表头识别字段）。',
    '2. 第 2 行是填写要求；数据从第 3 行开始填。',
    '3. 浅黄底色的是示例行，最后一列写着「示例-请删除」，发回来之前请把它们删掉（忘删也会自动跳过）。',
    '4. 带下拉箭头的列请从下拉里选：比如「专业必修」不能写成「必修」，否则系统识别不了。',
    '5. 填完直接把整个文件发回给管理员就行，不需要懂 Git 或数据库。',
]


def build_split_guide(ws, sheet_name, notes):
    ws.column_dimensions['A'].width = 110
    ws.sheet_view.showGridLines = False
    row = 1

    def put(text, size=10, bold=False, color='334155', height=18):
        nonlocal row
        c = ws.cell(row=row, column=1, value=text)
        c.font = Font(size=size, bold=bold, color=color)
        c.alignment = Alignment(vertical='center', wrap_text=True)
        ws.row_dimensions[row].height = height
        row += 1

    put('政管之珈 · ' + sheet_name, size=18, bold=True, color='2F6846', height=32)
    put('这张表交给谁：' + AUDIENCE.get(sheet_name, ''), size=10, color='0F766E')
    row += 1
    put('【填写规则】', size=12, bold=True, color='2F6846', height=22)
    for r in COMMON_RULES:
        put(r)
    row += 1
    put('【这张表的注意事项】', size=12, bold=True, color='2F6846', height=22)
    for n in notes:
        put(n)
    row += 1
    put('【隐私说明】', size=12, bold=True, color='2F6846', height=22)
    put('· 所有评价默认匿名：无需填写昵称与邮箱，前端统一以「政管同学_2024xxxx」这类随机标识展示。')
    put('· 评价请客观理性，涉及政策的信息请以学院教务办正式通知为准。')


def build_split_file(path, sheet_name, conf):
    wb = Workbook()
    data_ws = wb.active
    data_ws.title = sheet_name
    build_sheet(data_ws, conf)
    guide_ws = wb.create_sheet('填写说明', 0)
    build_split_guide(guide_ws, sheet_name, SPLIT_NOTES.get(sheet_name, []))
    wb.save(path)
    return path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--out', default='政管之珈_数据录入模板.xlsx')
    parser.add_argument('--split-dir', help='同时输出按表拆分的独立文件到该目录（不含已预填的 01 教师清单）')
    args = parser.parse_args()

    wb = Workbook()
    guide = wb.active
    guide.title = '填写说明'
    build_guide(guide)

    for name, conf in SHEETS.items():
        ws = wb.create_sheet(name)
        build_sheet(ws, conf)

    out = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out) or '.', exist_ok=True)
    wb.save(out)
    print(f'已生成（总表）：{out}')

    if args.split_dir:
        d = os.path.abspath(args.split_dir)
        os.makedirs(d, exist_ok=True)
        print(f'\n已生成（拆分版，可直接分发，01 教师清单请单独用已预填文件）：{d}')
        for name in SPLIT_ORDER:
            p = build_split_file(os.path.join(d, f'{SPLIT_PREFIX[name]}_{name}.xlsx'), name, SHEETS[name])
            print(f'  - {os.path.basename(p)}   交给：{AUDIENCE.get(name, "")}')

    for name in SHEETS:
        print(f'  Sheet「{name}」：{len(SHEETS[name]["samples"])} 行示例')


if __name__ == '__main__':
    main()
