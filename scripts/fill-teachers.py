#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""从武汉大学政治与公共管理学院官网抓取教师信息，写入 01_教师清单.xlsx。
教师列表来自 https://pspa.whu.edu.cn/szdw/xyjs.htm （按系所分类）。
"""
import re
import html as ihtml
import time
import urllib.request
from openpyxl import load_workbook

XLSX = "D:/workbuddy/录入表格/01_教师清单.xlsx"

# (所属系所, 姓名, 职称, 个人页URL) —— 顺序与官网一致，按系所分组
TEACHERS = [
    # 政治学与行政学系
    ("政治学与行政学系", "刘伟", "教授", "https://pspa.whu.edu.cn/info/1013/1191.htm"),
    ("政治学与行政学系", "柳新元", "教授", "https://pspa.whu.edu.cn/info/1013/1171.htm"),
    ("政治学与行政学系", "吕普生", "教授", "https://pspa.whu.edu.cn/info/1013/1181.htm"),
    ("政治学与行政学系", "申建林", "教授", "https://pspa.whu.edu.cn/info/1013/1161.htm"),
    ("政治学与行政学系", "叶娟丽", "教授", "https://pspa.whu.edu.cn/info/1013/1201.htm"),
    ("政治学与行政学系", "曹龙虎", "副教授", "https://pspa.whu.edu.cn/info/1014/1221.htm"),
    ("政治学与行政学系", "陈刚", "副教授", "https://pspa.whu.edu.cn/info/1014/1211.htm"),
    ("政治学与行政学系", "陈浩宇", "副教授", "https://pspa.whu.edu.cn/info/1014/58941.htm"),
    ("政治学与行政学系", "杜姣", "副教授", "https://pspa.whu.edu.cn/info/1014/1251.htm"),
    ("政治学与行政学系", "冯川", "副教授", "https://pspa.whu.edu.cn/info/1014/1261.htm"),
    ("政治学与行政学系", "冯先祥", "特聘副研究员", "https://pspa.whu.edu.cn/info/1015/58951.htm"),
    ("政治学与行政学系", "付小刚", "讲师", "https://pspa.whu.edu.cn/info/1016/1301.htm"),
    ("政治学与行政学系", "朱海英", "讲师", "https://pspa.whu.edu.cn/info/1016/1291.htm"),
    ("政治学与行政学系", "刘景南", "聘期制讲师", "https://pspa.whu.edu.cn/info/1017/1321.htm"),
    ("政治学与行政学系", "吴金兴", "聘期制讲师", "https://pspa.whu.edu.cn/info/1017/66811.htm"),
    ("政治学与行政学系", "田可", "博士后", "https://pspa.whu.edu.cn/info/1018/1331.htm"),
    ("政治学与行政学系", "张诗瑶", "博士后", "https://pspa.whu.edu.cn/info/1018/60451.htm"),
    # 国际关系学系
    ("国际关系学系", "阮建平", "教授", "https://pspa.whu.edu.cn/info/1020/1341.htm"),
    ("国际关系学系", "封永平", "副教授", "https://pspa.whu.edu.cn/info/1021/1351.htm"),
    ("国际关系学系", "冯存万", "副教授", "https://pspa.whu.edu.cn/info/1021/1401.htm"),
    ("国际关系学系", "刘天阳", "副教授", "https://pspa.whu.edu.cn/info/1021/1391.htm"),
    ("国际关系学系", "刘早荣", "副教授", "https://pspa.whu.edu.cn/info/1021/1371.htm"),
    ("国际关系学系", "申红果", "副教授", "https://pspa.whu.edu.cn/info/1021/1381.htm"),
    ("国际关系学系", "邢瑞磊", "副教授", "https://pspa.whu.edu.cn/info/1021/1361.htm"),
    ("国际关系学系", "刘旻玮", "特聘副研究员", "https://pspa.whu.edu.cn/info/1022/1411.htm"),
    ("国际关系学系", "尹楠楠", "特聘副研究员", "https://pspa.whu.edu.cn/info/1022/60441.htm"),
    ("国际关系学系", "戴红霞", "讲师", "https://pspa.whu.edu.cn/info/1023/1431.htm"),
    ("国际关系学系", "葛建廷", "讲师", "https://pspa.whu.edu.cn/info/1023/1441.htm"),
    ("国际关系学系", "何祥武", "讲师", "https://pspa.whu.edu.cn/info/1023/1421.htm"),
    ("国际关系学系", "黄贝", "聘期制讲师", "https://pspa.whu.edu.cn/info/1024/1451.htm"),
    ("国际关系学系", "蔡琨", "博士后", "https://pspa.whu.edu.cn/info/1025/66831.htm"),
    ("国际关系学系", "黄可而", "博士后", "https://pspa.whu.edu.cn/info/1025/1471.htm"),
    ("国际关系学系", "刘唯哲", "博士后", "https://pspa.whu.edu.cn/info/1025/66821.htm"),
    ("国际关系学系", "刘燚爽", "博士后", "https://pspa.whu.edu.cn/info/1025/1461.htm"),
    ("国际关系学系", "师亚楠", "博士后", "https://pspa.whu.edu.cn/info/1025/60501.htm"),
    # 行政管理系
    ("行政管理系", "操小娟", "教授", "https://pspa.whu.edu.cn/info/1027/1511.htm"),
    ("行政管理系", "陈世香", "教授", "https://pspa.whu.edu.cn/info/1027/1521.htm"),
    ("行政管理系", "丁煌", "教授", "https://pspa.whu.edu.cn/info/1027/1481.htm"),
    ("行政管理系", "容志", "教授", "https://pspa.whu.edu.cn/info/1027/1531.htm"),
    ("行政管理系", "上官莉娜", "教授", "https://pspa.whu.edu.cn/info/1027/1491.htm"),
    ("行政管理系", "吴湘玲", "教授", "https://pspa.whu.edu.cn/info/1027/1501.htm"),
    ("行政管理系", "常荔", "副教授", "https://pspa.whu.edu.cn/info/1028/1581.htm"),
    ("行政管理系", "东晓", "副教授", "https://pspa.whu.edu.cn/info/1028/1551.htm"),
    ("行政管理系", "刘重春", "副教授", "https://pspa.whu.edu.cn/info/1028/1541.htm"),
    ("行政管理系", "楼笛晴", "副教授", "https://pspa.whu.edu.cn/info/1028/1601.htm"),
    ("行政管理系", "潘墨涛", "副教授", "https://pspa.whu.edu.cn/info/1028/61501.htm"),
    ("行政管理系", "石书伟", "副教授", "https://pspa.whu.edu.cn/info/1028/1561.htm"),
    ("行政管理系", "田蕴祥", "副教授", "https://pspa.whu.edu.cn/info/1028/1591.htm"),
    ("行政管理系", "王少辉", "副教授", "https://pspa.whu.edu.cn/info/1028/1571.htm"),
    ("行政管理系", "向淼", "副教授", "https://pspa.whu.edu.cn/info/1028/1611.htm"),
    ("行政管理系", "戴鹏飞", "特聘副研究员", "https://pspa.whu.edu.cn/info/1029/66791.htm"),
    ("行政管理系", "杜梦冰", "特聘副研究员", "https://pspa.whu.edu.cn/info/1029/61801.htm"),
    ("行政管理系", "梁哲浩", "特聘副研究员", "https://pspa.whu.edu.cn/info/1029/60471.htm"),
    ("行政管理系", "黄菁", "讲师", "https://pspa.whu.edu.cn/info/1030/1631.htm"),
    ("行政管理系", "黄景驰", "讲师", "https://pspa.whu.edu.cn/info/1030/58931.htm"),
    ("行政管理系", "吴乐艳", "博士后", "https://pspa.whu.edu.cn/info/1032/63331.htm"),
    ("行政管理系", "肖舒婷", "博士后", "https://pspa.whu.edu.cn/info/1032/1661.htm"),
    # 公共事业管理系
    ("公共事业管理系", "孙菊", "教授", "https://pspa.whu.edu.cn/info/1131/1681.htm"),
    ("公共事业管理系", "姚强", "教授", "https://pspa.whu.edu.cn/info/1131/59891.htm"),
    ("公共事业管理系", "张亮", "教授", "https://pspa.whu.edu.cn/info/1131/1671.htm"),
    ("公共事业管理系", "高娟", "副教授", "https://pspa.whu.edu.cn/info/1132/1711.htm"),
    ("公共事业管理系", "李伯阳", "副教授", "https://pspa.whu.edu.cn/info/1132/1741.htm"),
    ("公共事业管理系", "李小华", "副教授", "https://pspa.whu.edu.cn/info/1132/1691.htm"),
    ("公共事业管理系", "石超明", "副教授", "https://pspa.whu.edu.cn/info/1132/1701.htm"),
    ("公共事业管理系", "夏冕", "副教授", "https://pspa.whu.edu.cn/info/1132/1721.htm"),
    ("公共事业管理系", "李浩淼", "特聘副研究员", "https://pspa.whu.edu.cn/info/1133/1751.htm"),
    ("公共事业管理系", "孙杨", "讲师", "https://pspa.whu.edu.cn/info/1134/1761.htm"),
    ("公共事业管理系", "谢涛", "博士后", "https://pspa.whu.edu.cn/info/1136/60461.htm"),
    # 公共经济与社会保障系
    ("公共经济与社会保障系", "李运华", "教授", "https://pspa.whu.edu.cn/info/1034/1801.htm"),
    ("公共经济与社会保障系", "孟颖颖", "教授", "https://pspa.whu.edu.cn/info/1034/1831.htm"),
    ("公共经济与社会保障系", "王增文", "教授", "https://pspa.whu.edu.cn/info/1034/1811.htm"),
    ("公共经济与社会保障系", "向运华", "教授", "https://pspa.whu.edu.cn/info/1034/1791.htm"),
    ("公共经济与社会保障系", "杨红燕", "教授", "https://pspa.whu.edu.cn/info/1034/1821.htm"),
    ("公共经济与社会保障系", "张奇林", "教授", "https://pspa.whu.edu.cn/info/1034/1781.htm"),
    ("公共经济与社会保障系", "傅征", "副教授", "https://pspa.whu.edu.cn/info/1035/1901.htm"),
    ("公共经济与社会保障系", "洪丽", "副教授", "https://pspa.whu.edu.cn/info/1035/1881.htm"),
    ("公共经济与社会保障系", "刘伟兵", "副教授", "https://pspa.whu.edu.cn/info/1035/1851.htm"),
    ("公共经济与社会保障系", "薛惠元", "副教授", "https://pspa.whu.edu.cn/info/1035/1891.htm"),
    ("公共经济与社会保障系", "杨海文", "副教授", "https://pspa.whu.edu.cn/info/1035/1841.htm"),
    ("公共经济与社会保障系", "张平", "副教授", "https://pspa.whu.edu.cn/info/1035/1861.htm"),
    ("公共经济与社会保障系", "赵青", "副教授", "https://pspa.whu.edu.cn/info/1035/1871.htm"),
    ("公共经济与社会保障系", "黄汝婷", "特聘副研究员", "https://pspa.whu.edu.cn/info/1036/1911.htm"),
    ("公共经济与社会保障系", "马雪杨", "特聘副研究员", "https://pspa.whu.edu.cn/info/1036/58961.htm"),
    ("公共经济与社会保障系", "刘俊宇", "讲师", "https://pspa.whu.edu.cn/info/1037/1921.htm"),
    ("公共经济与社会保障系", "张郧", "讲师", "https://pspa.whu.edu.cn/info/1037/1931.htm"),
    ("公共经济与社会保障系", "叶菁", "博士后", "https://pspa.whu.edu.cn/info/1039/1941.htm"),
    # 教育政策与管理系
    ("教育政策与管理系", "陈新忠", "教授", "https://pspa.whu.edu.cn/info/1041/1981.htm"),
    ("教育政策与管理系", "殷朝晖", "教授", "https://pspa.whu.edu.cn/info/1041/1961.htm"),
    ("教育政策与管理系", "韩立龙", "副教授", "https://pspa.whu.edu.cn/info/1042/2011.htm"),
    ("教育政策与管理系", "王碧云", "副教授", "https://pspa.whu.edu.cn/info/1042/2031.htm"),
    ("教育政策与管理系", "吴慧平", "副教授", "https://pspa.whu.edu.cn/info/1042/1991.htm"),
    ("教育政策与管理系", "吴青", "副教授", "https://pspa.whu.edu.cn/info/1042/2001.htm"),
    ("教育政策与管理系", "陈峥", "讲师", "https://pspa.whu.edu.cn/info/1044/2041.htm"),
    ("教育政策与管理系", "廖旭梅", "讲师", "https://pspa.whu.edu.cn/info/1044/2051.htm"),
    ("教育政策与管理系", "胡艺玲", "博士后", "https://pspa.whu.edu.cn/info/1046/2061.htm"),
]


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    return urllib.request.urlopen(req, timeout=25).read().decode("utf-8", "ignore")


def to_text(h):
    h = re.sub(r"<script.*?</script>", " ", h, flags=re.S | re.I)
    h = re.sub(r"<style.*?</style>", " ", h, flags=re.S | re.I)
    h = re.sub(r"<head.*?</head>", " ", h, flags=re.S | re.I)
    t = re.sub(r"<[^>]+>", "\n", h)
    t = ihtml.unescape(t)
    lines = [l.strip() for l in t.splitlines() if l.strip()]
    return "\n".join(lines)


def extract(text, keys, stops, maxlen):
    for k in keys:
        i = text.find(k)
        if i >= 0:
            seg = text[i + len(k):]
            for s in stops:
                j = seg.find(s)
                if j >= 0:
                    seg = seg[:j]
            seg = seg.strip().lstrip("：:，,。. \t")
            return seg[:maxlen]
    return ""


def parse(h):
    text = to_text(h)
    emails = re.findall(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}", text)
    seen, uniq = set(), []
    for e in emails:
        if e.lower() not in seen:
            seen.add(e.lower())
            uniq.append(e)
    emails = uniq
    research = extract(text, ["研究方向", "研究领域"],
                       ["研究成果", "科研", "一、", "二、", "个人简介", "个人基本情况"], 150)
    bio = extract(text, ["个人简介", "个人基本情况"],
                  ["研究方向", "研究成果", "科研", "一、", "二、"], 220)
    return emails, research, bio


def main():
    wb = load_workbook(XLSX)
    ws = wb["教师清单"]
    ws.delete_rows(3, ws.max_row - 2)
    ok, miss_email, miss_research, fail = 0, 0, 0, 0
    for dept, name, title, url in TEACHERS:
        try:
            emails, research, bio = parse(fetch(url))
            ok += 1
        except Exception as e:
            emails, research, bio = [], "", f"[抓取失败：{e}]"
            fail += 1
        email = next((e for e in emails if "whu.edu.cn" in e.lower()), emails[0] if emails else "")
        if not email:
            miss_email += 1
        if not research:
            miss_research += 1
        ws.append([dept, name, title, research, email, bio, ""])
        time.sleep(0.25)
    wb.save(XLSX)
    print(f"总计 {len(TEACHERS)} 位：抓取成功 {ok}，失败 {fail}")
    print(f"缺邮箱 {miss_email} 位，缺研究方向 {miss_research} 位（均留空，不影响导入）")
    print("已写入：", XLSX)


if __name__ == "__main__":
    main()
