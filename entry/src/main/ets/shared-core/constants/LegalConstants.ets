/**
 * 法务与合规常量 — 镜像 @looma/shared-core/src/constants/legal.ts
 * 措辞按 Harmony 平台适配：登录标识为华为账号/邮箱（小程序为微信 openid）。
 *
 * 消费方：Index 隐私门（摘要）、LegalPage（完整政策/用户协议/授权管理）。
 * 红线：未经同意不发起任何网络请求（AGC 提审硬要求）。
 */

/** 运营主体信息（权威来源：站点页脚 © 行） */
export class LegalInfo {
  /** 工商全称 */
  static readonly OPERATOR_NAME: string = '深伯乐（深圳）科技有限公司';
  /** 联系邮箱 */
  static readonly OPERATOR_CONTACT: string = 'privacy@szbolent.com.cn';
  /** ICP 备案号 */
  static readonly OPERATOR_ICP: string = '粤ICP备2026134984号-1';
  /** 工商注册地址 */
  static readonly OPERATOR_ADDRESS: string =
    '深圳市南山区西丽街道松坪山社区松坪街2号三星科健公司办公楼厂房C2025';
  /** 保存期限口径 */
  static readonly DATA_RETENTION: string =
    '账号存续期间处理；注销后对邮箱、账号标识等予以匿名化，审计日志按法规留存不少于6个月。';
  /** 年龄门槛（周岁） */
  static readonly MIN_AGE: number = 14;
}

/** 隐私政策摘要 — 隐私门卡片内滚动区 */
export const LEGAL_PRIVACY_SUMMARY: string = [
  `运营主体：${LegalInfo.OPERATOR_NAME}`,
  `联系方式：${LegalInfo.OPERATOR_CONTACT}`,
  `ICP 备案号：${LegalInfo.OPERATOR_ICP}`,
  `注册地址：${LegalInfo.OPERATOR_ADDRESS}`,
  `保存期限：${LegalInfo.DATA_RETENTION}`,
  '处理目的：账号登录、简历解析与职位匹配、AI 问答、人格测评。',
  '第三方：华为账号登录与应用内支付（若开放）；大模型默认本机/租户内推理。若启用云端模型将单独征得同意并告知。'
].join('\n');

/** 完整隐私政策正文（LegalPage「隐私政策」区） */
export const LEGAL_PRIVACY_FULL: string = [
  '一、运营者',
  `本应用由「${LegalInfo.OPERATOR_NAME}」运营。`,
  `联系邮箱 ${LegalInfo.OPERATOR_CONTACT}。`,
  `ICP 备案号：${LegalInfo.OPERATOR_ICP}。`,
  `注册地址：${LegalInfo.OPERATOR_ADDRESS}。`,
  '',
  '二、我们处理的信息',
  '1. 账号信息：经华为账号授权或邮箱注册取得的账号标识、可选绑定的邮箱。',
  '2. 求职材料：您主动粘贴或上传的简历文本、解析结构化结果、匹配结果中的职位 id。',
  '3. 授权记录：您对求职核心处理、AI 问答、对话记忆等范围的同意与撤回。',
  '4. 设备与日志：为保障安全与排障所需的基础运行日志；不含可有可无的通讯录、相册等权限。',
  '',
  '三、处理目的与法律依据',
  `为履行与您的服务合同、在征得单独同意后完成求职匹配、人格测评与 AI 问答；年龄门槛为满 ${LegalInfo.MIN_AGE} 周岁。`,
  '',
  '四、第三方与模型',
  '1. 华为：账号登录、应用内支付（若开放）。',
  '2. 大模型：默认本机或租户内模型处理未脱敏简历；云端模型仅在您另行同意且运营方开启相应开关后使用。',
  '3. 我们不会把简历导入无关的外部知识库。',
  '',
  '五、保存与跨境',
  `${LegalInfo.DATA_RETENTION}`,
  '默认不向境外提供个人信息；若未来需要跨境，将另行告知并取得同意。',
  '',
  '六、您的权利',
  '您可查阅本页政策、在「我的-隐私与法务」撤回单项授权、申请更正，或在同页发起账号注销（应用内一键完成，无需邮件申请）。',
  '撤回授权不影响撤回前基于同意已开展的处理。注销即刻生效且不可恢复，注销后我们将对邮箱、账号标识等信息删除或匿名化处理。',
  '',
  '七、未成年人',
  `未满 ${LegalInfo.MIN_AGE} 周岁请勿使用本服务。`,
  '',
  '八、政策更新',
  '重大变更将通过应用内提示告知；继续使用视为知悉更新内容（依法须重新征得同意的情形除外）。'
].join('\n');

/** 用户协议摘要（LegalPage「用户协议」区） */
export const LEGAL_TERMS_SUMMARY: string = [
  '一、服务说明',
  'PlanetX 提供求职相关工具与 AI 辅助能力。匹配结果仅供参考，不构成录用承诺；投递与否由您本人决定。',
  '',
  '二、账号',
  '您须通过华为账号或邮箱登录使用。禁止冒用他人身份或利用本服务从事违法活动。',
  '',
  '三、付费',
  '若版本开放会员付费，价款以支付页展示为准，经应用内支付完成。未开放付费时，付费入口将关闭，不提供模拟支付；展示套餐说明中的价格以产品契约 payment.v1（CN：Supporter ¥29 / Pro ¥99）为准。',
  '',
  '四、免责',
  '因网络、第三方或不可抗力导致的中断，我们将在合理范围内协助处理，但不承诺绝对可用性。',
  '',
  '五、联系与备案',
  `意见与投诉：${LegalInfo.OPERATOR_CONTACT}`,
  `ICP 备案号：${LegalInfo.OPERATOR_ICP}`,
  `© 运营主体 ${LegalInfo.OPERATOR_NAME}`
].join('\n');

/** 授权范围标签（PIPL 同意门） — 与小程序 CONSENT_SCOPE_LABELS 同源 */
export const CONSENT_SCOPE_LABELS: Record<string, string> = {
  'jobseeker_core': '求职核心处理',
  'credit_query': '企业风险查询',
  'report_share': '匹配报告对外分享',
  'ask_rag': 'AI 知识库问答',
  'navigator_memory': '对话记忆持久化',
  'profile_share': '分享人格分析结果',
  'mbti_analyze': 'MBTI 性格测评'
};

/** 产品面可撤回的主授权（与小程序 legal 页同清单） */
export const REVOCABLE_SCOPES: string[] = [
  'jobseeker_core',
  'credit_query',
  'report_share',
  'ask_rag',
  'navigator_memory',
  'profile_share',
  'mbti_analyze'
];
