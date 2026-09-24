export interface Teacher {
  id: string;
  name: string;
  title: string; // 职称
  department: string; // 所属系所（按专业分类）
  research: string; // 研究方向
  email: string;
  intro: string;
}

export interface Course {
  id: string;
  code: string;
  name: string;
  credit: number;
  category:
    | '通识必修课'
    | '通识选修课'
    | '公共基础课'
    | '专业必修课'
    | '专业选修课'
    | '跨学院专业课';
  grade: number; // 建议修读年级
  syllabus: string; // Markdown
  assessment: string;
  textbook: string;
}

export interface CourseTeacher {
  course_id: string;
  teacher_id: string;
  semester: string;
}

export interface Evaluation {
  id: string;
  course_id: string;
  teacher_id: string | null;
  teacher_name?: string | null; // 外院/未在教师库的老师，自由填写
  teacher_names?: string | null; // 本条评价的任课教师组合（分号分隔，如「叶娟丽;吕普生;陈刚」）：一条评价 = 一位同学上的这门课，可能多位老师合授
  course_category?: string | null; // 本条评价的课程类型（如「通识选修课」「专业必修课」）；同名课程可能分属不同类型，按评价单独记录
  user_identity: string; // 系统分配的匿名标识，如「政管同学_2024001」
  student_grade: number | null; // 学生本人成绩（百分制 0-100），选填
  assessment: string; // 考核方式及任务类型，如「闭卷考试（期末60%+平时40%）+ 小组报告」
  workload: number; // 任务量 1-5（5=最多）
  comment: string; // 总体评价
  advice: string; // 学习建议 / 复习经验，选填
  is_anonymous: boolean; // 固定为 true（全部匿名）
  created_at: string;
  report_count: number;
  is_hidden: boolean;
  user_id?: string | null; // 注册用户 id（登录后提交的内容绑定账号，跨设备可编辑）
  user_id?: string | null; // 注册用户 id（登录后提交的内容绑定账号，跨设备可编辑）
  owner_token?: string; // 匿名编辑令牌（仅写入/校验时用，列表查询不返回前端）
  edited_at?: string | null;
  deleted_at?: string | null; // 软删除时间（本人或管理员删除，保留审计痕迹）
}

export interface ResourceLink {
  url: string;
  code?: string; // 该链接对应的提取码
}

export interface Resource {
  id: string;
  course_id: string | null;
  title: string;
  type: '课件' | '笔记' | '教材' | '作业模板' | '复习建议' | '试卷及习题';
  file_url: string;
  extract_code: string;
  links?: ResourceLink[] | null; // 多个下载地址（与提取码按顺序一一对应）
  file_size: number;
  uploader_name: string;
  uploader_contact: string;
  description: string;
  is_verified: boolean;
  report_count: number;
  is_hidden: boolean;
  created_at: string;
  user_id?: string | null; // 注册用户 id（登录后提交的内容绑定账号，跨设备可编辑）
  owner_token?: string;
}

/** 生活 Tips 分类（顺序即页面筛选/下拉的展示顺序） */
export const TIP_CATEGORIES = ['购物', '美食', '交通', '娱乐', '学习', '其他'] as const;
export type TipCategory = (typeof TIP_CATEGORIES)[number];

export interface Tip {
  id: string;
  category: TipCategory;
  title: string;
  content: string;
  location: string;
  user_submitted: string;
  vote_count: number;
  report_count: number;
  is_hidden: boolean;
  created_at: string;
  user_id?: string | null; // 注册用户 id（登录后提交的内容绑定账号，跨设备可编辑）
  owner_token?: string;
}

export interface Question {
  id: string;
  title: string;
  body: string;
  grade: string; // 年级信息板
  author: string;
  created_at: string;
  answers: Answer[];
  is_hidden: boolean;
  report_count: number;
  user_id?: string | null; // 注册用户 id（登录后提交的内容绑定账号，跨设备可编辑）
  owner_token?: string;
}export interface AnswerReply {
  id: string;
  answer_id: string;
  parent_id?: string | null; // 被回复的回复 id（null = 直接回复该回答）
  body: string;
  author: string;
  created_at: string;
  vote_count?: number; // 点赞数
  replies?: AnswerReply[]; // 该回复的子回复（递归）
  is_hidden: boolean;
  report_count: number;
  user_id?: string | null; // 注册用户 id（登录后提交的内容绑定账号，跨设备可编辑）
  owner_token?: string;
}

export interface Answer {
  id: string;
  question_id: string;
  body: string;
  author: string;
  created_at: string;
  vote_count?: number; // 点赞数，点赞前三的回答置顶
  replies?: AnswerReply[]; // 对该回答的回复
  is_hidden: boolean;
  report_count: number;
  user_id?: string | null; // 注册用户 id（登录后提交的内容绑定账号，跨设备可编辑）
  owner_token?: string;
}

/* ------------------- 「我的」：本人收到的回复 / 点赞 ------------------- */

/** 我收到的一条回复（展示用精简字段） */
export interface ReceivedReply {
  id: string;
  author: string;
  body: string;
  created_at: string;
}

/** 我的某条回答所收到的互动统计 */
export interface MyAnswerActivity {
  id: string;
  question_id: string;
  question_title: string;
  body: string;
  author: string;
  created_at: string;
  vote_count: number; // 收到的点赞数
  reply_count: number; // 收到的回复数（含任意层级）
  received: ReceivedReply[]; // 收到的回复明细（扁平，按时间升序）
}

/** 我的某条回复所收到的互动统计 */
export interface MyReplyActivity {
  id: string;
  answer_id: string;
  question_id: string;
  question_title: string;
  body: string;
  author: string;
  created_at: string;
  vote_count: number;
  reply_count: number;
  received: ReceivedReply[];
}

/* ------------------- 发展指导：用户提交条目 ------------------- */

/** 发展指导分类（顺序即页面筛选展示顺序） */
export const GUIDE_CATEGORIES = ['竞赛', '升学', '考公考编', '就业', '证书', '实用工具', '其他'] as const;
export type GuideCategory = (typeof GUIDE_CATEGORIES)[number];

/** 升学子类（仅当分类为「升学」时使用） */
export const GUIDE_SUB_CATEGORIES = ['保研', '考研', '留学', '双学位、辅修及微专业'] as const;
export type GuideSubCategory = (typeof GUIDE_SUB_CATEGORIES)[number];

/** 用户提交的发展指导条目（≤5MB 直传 / >5MB 用网盘链接；联系方式选填；可点赞） */
export interface Guide {
  id: string;
  category: GuideCategory;
  subcategory?: string | null; // 仅「升学」时有值（保研 / 考研 / 留学 / 双学位、辅修及微专业）
  title: string;
  description: string;
  file_url: string;
  extract_code: string;
  links?: ResourceLink[] | null; // 多个下载地址（与提取码按顺序一一对应），主链接仍在 file_url/extract_code
  file_size: number;
  uploader_name: string;
  uploader_contact: string;
  vote_count: number;
  report_count: number;
  is_hidden: boolean;
  created_at: string;
  user_id?: string | null; // 注册用户 id（登录后提交的内容绑定账号，跨设备可编辑）
  owner_token?: string;
}
