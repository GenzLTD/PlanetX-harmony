/**
 * 星际人格表 + 特质计算 — 母舰页与结果页共用
 *
 * 取值与 shared-core/src/constants/personality.ts 保持一致。
 * 结果页按「显示名」查这张表，不解析 personality_detail：
 * 鸿蒙存的是 `tagline | desc` 拼接串，iOS 存的是 JSON，两端格式本来就不同。
 */

export interface PersonalityResult {
  name: string;
  emoji: string;
  tagline: string;
  desc: string;
  traits: string[];
}

/** Top2 特质组合 → 人格 */
export function getPersonality(key: string): PersonalityResult | undefined {
  if (key === 'creative_social') {
    return {
      name: '星云艺术家', emoji: '🎨',
      tagline: '创造力 + 感染力 = 你的超能力',
      desc: '你天生会讲故事。在团队里你是灵感的源头，你的想法总能点燃别人的热情。适合创意、内容、品牌向的工作。',
      traits: ['创造力爆表', '社交引力', '直觉驱动'],
    };
  }
  if (key === 'creative_thinker') {
    return {
      name: '黑洞程序员', emoji: '💻',
      tagline: '思维深度穿透事件视界',
      desc: '你对世界的理解超越表面。安静、深邃、逻辑严密。适合技术、研发、数据分析向的工作。',
      traits: ['深度思考', '逻辑严谨', '独立作战'],
    };
  }
  if (key === 'social_action') {
    return {
      name: '超新星领航员', emoji: '⭐',
      tagline: '你的能量可以点亮整个星系',
      desc: '你是人群中的太阳。行动力+社交力让你成为天然的Leader。适合管理、销售、创业向的工作。',
      traits: ['天然领袖', '行动力MAX', '感染力强'],
    };
  }
  if (key === 'social_supporter') {
    return {
      name: '双星星系守护者', emoji: '🌓',
      tagline: '你的存在就是别人的安全感',
      desc: '你是团队的粘合剂。善解人意、温暖可靠。适合HR、客服、教育、心理咨询向的工作。',
      traits: ['共情力强', '可靠后盾', '温暖磁场'],
    };
  }
  if (key === 'growth_balance') {
    return {
      name: '脉冲星修行者', emoji: '✨',
      tagline: '持续进化，但从不透支自己',
      desc: '你追求成长但不盲从。节奏感是你最强的武器。适合需要持续深耕的专业领域。',
      traits: ['长期主义', '自我节奏', '持续进化'],
    };
  }
  if (key === 'wanderer_balance') {
    return {
      name: '暗物质漫游者', emoji: '🌌',
      tagline: '你的自由就是你的引力',
      desc: '你不急着定义自己。在探索中你会找到属于自己的独特轨道。适合自由职业、跨界领域。',
      traits: ['自由灵魂', '跨界思维', '不被定义'],
    };
  }
  return undefined;
}

/** 特质 fallback 映射 */
export function getFallbackPersonality(trait: string): PersonalityResult {
  if (trait === 'creative' || trait === 'social') {
    return getPersonality('creative_social')!;
  }
  if (trait === 'thinker') {
    return getPersonality('creative_thinker')!;
  }
  if (trait === 'action') {
    return getPersonality('social_action')!;
  }
  if (trait === 'growth') {
    return getPersonality('growth_balance')!;
  }
  if (trait === 'wanderer') {
    return getPersonality('wanderer_balance')!;
  }
  return getPersonality('creative_social')!;
}

interface TraitCount {
  key: string;
  count: number;
}

/** 对 traitCounts 按计数降序排列，取 Top2 组合查找人格 */
export function computePersonality(traitCounts: Map<string, number>): PersonalityResult {
  const entries: TraitCount[] = [];
  traitCounts.forEach((count: number, key: string) => {
    entries.push({ key, count });
  });
  // 冒泡排序（降序）
  for (let i = 0; i < entries.length; i++) {
    for (let j = i + 1; j < entries.length; j++) {
      if (entries[j].count > entries[i].count) {
        const tmp: TraitCount = entries[i];
        entries[i] = entries[j];
        entries[j] = tmp;
      }
    }
  }
  const topTwo: string[] = [];
  for (let i = 0; i < Math.min(2, entries.length); i++) {
    topTwo.push(entries[i].key);
  }
  const key: string = topTwo[0] + '_' + topTwo[1];
  const result: PersonalityResult | undefined = getPersonality(key);
  if (result !== undefined) {
    return result;
  }
  return getFallbackPersonality(topTwo[0]);
}

/** 后端已存的 personality_type（显示名）→ 人格；查不到返回 undefined */
export function findPersonalityByName(name: string): PersonalityResult | undefined {
  const keys: string[] = [
    'creative_social', 'creative_thinker', 'social_action',
    'social_supporter', 'growth_balance', 'wanderer_balance'
  ];
  for (let i = 0; i < keys.length; i++) {
    const p: PersonalityResult | undefined = getPersonality(keys[i]);
    if (p !== undefined && p.name === name) {
      return p;
    }
  }
  return undefined;
}

/** 人格显示名 → emoji（查不到给中性星球） */
export function getPersonalityEmoji(name: string): string {
  const p: PersonalityResult | undefined = findPersonalityByName(name);
  return p !== undefined ? p.emoji : '🪐';
}

/** 分享文案 — 与 iOS 保持同一句、同一 emoji */
export function buildShareText(name: string, tagline: string): string {
  return `🪐 我的星际人格是「${name}」！\n"${tagline}"\n\n👉 测测你的是什么星球身份？`;
}
