/**
 * 星际人格表 + 特质计算 — 母舰页与结果页共用（中英双语数据集）
 *
 * 取值与 shared-core/src/constants/personality.ts 保持一致。
 * 结果页按「显示名」查这张表，不解析 personality_detail：
 * 鸿蒙存的是 `tagline | desc` 拼接串，iOS 存的是 JSON，两端格式本来就不同。
 * 中文表是 canonical：后端已存的人格显示名以中文匹配；英文系统展示英文表。
 */

import { Res } from '../common/Res';

export interface PersonalityResult {
  name: string;
  emoji: string;
  tagline: string;
  desc: string;
  traits: string[];
}

interface PersonalityEntry {
  name: string;
  emoji: string;
  tagline: string;
  desc: string;
  traits: string[];
}

/** 中文人格表（canonical，与后端存的显示名匹配） */
const PERSONALITY_ZH: Record<string, PersonalityEntry> = {
  'creative_social': {
    name: '星云艺术家', emoji: '🎨',
    tagline: '创造力 + 感染力 = 你的超能力',
    desc: '你天生会讲故事。在团队里你是灵感的源头，你的想法总能点燃别人的热情。适合创意、内容、品牌向的工作。',
    traits: ['创造力爆表', '社交引力', '直觉驱动'],
  },
  'creative_thinker': {
    name: '黑洞程序员', emoji: '💻',
    tagline: '思维深度穿透事件视界',
    desc: '你对世界的理解超越表面。安静、深邃、逻辑严密。适合技术、研发、数据分析向的工作。',
    traits: ['深度思考', '逻辑严谨', '独立作战'],
  },
  'social_action': {
    name: '超新星领航员', emoji: '⭐',
    tagline: '你的能量可以点亮整个星系',
    desc: '你是人群中的太阳。行动力+社交力让你成为天然的Leader。适合管理、销售、创业向的工作。',
    traits: ['天然领袖', '行动力MAX', '感染力强'],
  },
  'social_supporter': {
    name: '双星星系守护者', emoji: '🌓',
    tagline: '你的存在就是别人的安全感',
    desc: '你是团队的粘合剂。善解人意、温暖可靠。适合HR、客服、教育、心理咨询向的工作。',
    traits: ['共情力强', '可靠后盾', '温暖磁场'],
  },
  'growth_balance': {
    name: '脉冲星修行者', emoji: '✨',
    tagline: '持续进化，但从不透支自己',
    desc: '你追求成长但不盲从。节奏感是你最强的武器。适合需要持续深耕的专业领域。',
    traits: ['长期主义', '自我节奏', '持续进化'],
  },
  'wanderer_balance': {
    name: '暗物质漫游者', emoji: '🌌',
    tagline: '你的自由就是你的引力',
    desc: '你不急着定义自己。在探索中你会找到属于自己的独特轨道。适合自由职业、跨界领域。',
    traits: ['自由灵魂', '跨界思维', '不被定义'],
  },
};

/** 英文人格表 — key/emoji 与中文表一致 */
const PERSONALITY_EN: Record<string, PersonalityEntry> = {
  'creative_social': {
    name: 'Nebula Artist', emoji: '🎨',
    tagline: 'Creativity + charisma = your superpower',
    desc: 'You are a natural storyteller. In a team you are the source of inspiration, and your ideas always ignite others. Great for creative, content, and brand roles.',
    traits: ['Overflowing creativity', 'Social gravity', 'Intuition-driven'],
  },
  'creative_thinker': {
    name: 'Black Hole Coder', emoji: '💻',
    tagline: 'Your thinking pierces the event horizon',
    desc: 'Your understanding of the world goes beyond the surface. Quiet, deep, and rigorous. Great for tech, R&D, and data roles.',
    traits: ['Deep thinker', 'Rigorous logic', 'Independent operator'],
  },
  'social_action': {
    name: 'Supernova Navigator', emoji: '⭐',
    tagline: 'Your energy can light up a whole galaxy',
    desc: 'You are the sun of any crowd. Drive plus people skills make you a natural leader. Great for management, sales, and startups.',
    traits: ['Natural leader', 'Maximum drive', 'Magnetic energy'],
  },
  'social_supporter': {
    name: 'Binary Star Guardian', emoji: '🌓',
    tagline: 'Your presence is other people\'s sense of safety',
    desc: 'You are the glue of the team. Empathetic, warm, and reliable. Great for HR, support, education, and counseling roles.',
    traits: ['Deep empathy', 'Reliable backbone', 'Warm aura'],
  },
  'growth_balance': {
    name: 'Pulsar Seeker', emoji: '✨',
    tagline: 'Keep evolving, never burn out',
    desc: 'You pursue growth without following the crowd. Rhythm is your strongest weapon. Great for fields that reward deep, sustained mastery.',
    traits: ['Long-termist', 'Own rhythm', 'Constant evolution'],
  },
  'wanderer_balance': {
    name: 'Dark Matter Wanderer', emoji: '🌌',
    tagline: 'Your freedom is your gravity',
    desc: 'You are in no rush to define yourself. Through exploration you will find your own unique orbit. Great for freelance and cross-domain work.',
    traits: ['Free spirit', 'Cross-domain mind', 'Unlabelable'],
  },
};

/** 按当前系统语言取人格 */
export function getPersonality(key: string): PersonalityResult | undefined {
  const table: Record<string, PersonalityEntry> = Res.isZh() ? PERSONALITY_ZH : PERSONALITY_EN;
  const entry: PersonalityEntry | undefined = table[key];
  if (entry === undefined) {
    return undefined;
  }
  return {
    name: entry.name,
    emoji: entry.emoji,
    tagline: entry.tagline,
    desc: entry.desc,
    traits: entry.traits,
  };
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

/** 后端已存的 personality_type（显示名）→ 人格；查不到返回 undefined。
 *  显示名可能来自中文表（后端历史数据）或英文表，两边都匹配。 */
export function findPersonalityByName(name: string): PersonalityResult | undefined {
  const keys: string[] = [
    'creative_social', 'creative_thinker', 'social_action',
    'social_supporter', 'growth_balance', 'wanderer_balance'
  ];
  for (let i = 0; i < keys.length; i++) {
    const zhEntry: PersonalityEntry | undefined = PERSONALITY_ZH[keys[i]];
    const enEntry: PersonalityEntry | undefined = PERSONALITY_EN[keys[i]];
    if ((zhEntry !== undefined && zhEntry.name === name) || (enEntry !== undefined && enEntry.name === name)) {
      return getPersonality(keys[i]);
    }
  }
  return undefined;
}

/** 人格显示名 → emoji（查不到给中性星球） */
export function getPersonalityEmoji(name: string): string {
  const p: PersonalityResult | undefined = findPersonalityByName(name);
  return p !== undefined ? p.emoji : '🪐';
}

/** 分享文案 — 与 iOS 保持同一句、同一 emoji（按当前语言出中/英版本） */
export function buildShareText(name: string, tagline: string): string {
  if (Res.isZh()) {
    return `🪐 我的星际人格是「${name}」！\n"${tagline}"\n\n👉 测测你的是什么星球身份？`;
  }
  return `🪐 My galactic personality is "${name}"!\n"${tagline}"\n\n👉 Find out your planet identity!`;
}
