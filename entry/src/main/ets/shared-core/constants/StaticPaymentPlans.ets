/**
 * 本地静态 CN 套餐（仅展示） — 镜像小程序 utils/static-payment-plans.ts
 *
 * 价格/名称/plan_id 同步自 looma-zervi/backend/contracts/payment.v1.json CN 切片：
 * free ¥0 / supporter ¥29 / pro ¥99。
 * 展示特性为 PlanetX 真实能力（人格测评/职位匹配/简历解析），非契约诗词遗留。
 * 结算保持关闭：本版本不开放付费，无模拟支付路径。
 */

/** 静态套餐定义 */
export class StaticPaymentPlan {
  tier: string;
  name: string;
  priceMonthly: number;
  planId: string;
  features: string[];

  constructor(tier: string, name: string, priceMonthly: number, planId: string, features: string[]) {
    this.tier = tier;
    this.name = name;
    this.priceMonthly = priceMonthly;
    this.planId = planId;
    this.features = features;
  }
}

/** CN 展示套餐 */
export const STATIC_CN_PLANS: StaticPaymentPlan[] = [
  new StaticPaymentPlan('free', '免费版', 0, 'free_monthly_cn', [
    '人格测评（基础）',
    '基础职位匹配',
    '每日 3 次简历解析'
  ]),
  new StaticPaymentPlan('supporter', '支持者版', 29, 'supporter_monthly_cn', [
    '进阶职位匹配',
    '无限简历解析',
    '每日 100 次 AI 对话',
    'PlanetX 支持者徽章'
  ]),
  new StaticPaymentPlan('pro', '专业版', 99, 'pro_monthly_cn', [
    '支持者全部功能',
    '完整职位匹配',
    '无限 AI 对话',
    '进阶数据分析',
    '优先客服支持'
  ])
];

/** 档位排序（判断「已拥有更高版本」） */
export const TIER_ORDER: Record<string, number> = {
  'free': 0,
  'supporter': 1,
  'pro': 2,
  'enterprise': 3
};

/** 定价卡片视图模型 */
export class PricingCard {
  tier: string;
  name: string;
  price: string;
  features: string[];
  isCurrent: boolean;
  buttonText: string;
  disabled: boolean;

  constructor(tier: string, name: string, price: string, features: string[],
    isCurrent: boolean, buttonText: string, disabled: boolean) {
    this.tier = tier;
    this.name = name;
    this.price = price;
    this.features = features;
    this.isCurrent = isCurrent;
    this.buttonText = buttonText;
    this.disabled = disabled;
  }
}

/** 档位中文名（Profile/定价页通用） */
export const TIER_LABELS: Record<string, string> = {
  'free': '免费版',
  'supporter': '赞助版',
  'pro': '专业版',
  'enterprise': '企业版'
};

/**
 * 由静态套餐构建展示卡片。本版本 paymentsClosed 恒为 true。
 */
export function buildPricingCards(plans: StaticPaymentPlan[], currentTier: string,
  paymentsClosed: boolean): PricingCard[] {
  const currentOrder: number = TIER_ORDER[currentTier] ?? 0;
  const cards: PricingCard[] = [];

  for (let i = 0; i < plans.length; i++) {
    const plan: StaticPaymentPlan = plans[i];
    const tierOrder: number = TIER_ORDER[plan.tier] ?? 0;
    const isCurrent: boolean = plan.tier === currentTier;
    const isLower: boolean = tierOrder <= currentOrder;

    let buttonText: string = '—';
    let disabled: boolean = true;

    if (isCurrent) {
      buttonText = '当前版本';
      disabled = true;
    } else if (isLower) {
      buttonText = '已拥有更高版本';
      disabled = true;
    } else if (paymentsClosed && plan.tier !== 'free') {
      buttonText = '暂未开放付费';
      disabled = true;
    } else if (plan.tier !== 'free') {
      buttonText = `¥${plan.priceMonthly}/月`;
      disabled = false;
    }

    const priceLabel: string = plan.priceMonthly > 0 ? `¥${plan.priceMonthly}/月` : '免费';
    cards.push(new PricingCard(plan.tier, plan.name, priceLabel, plan.features,
      isCurrent, buttonText, disabled));
  }
  return cards;
}
