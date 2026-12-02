/**
 * JobFairContent.ets — 招聘会服务静态内容与跳链配置位
 *
 * 职责（T002，spec/jobfair-ui-alignment）：
 * - 广东 21 地市人才政策数据（城市名清单）
 * - 场馆分区标签（1/2 号馆，占位可替换）
 * - 外部跳链目标清单 —— URL 全部空串占位（FR-003：禁止硬编码具体 URL），
 *   由运营后续配置；接入方统一经 ExternalLinkDialog 弹「取消/允许」确认
 * - AI 职业顾问快捷问题（≥4 条，US10）
 *
 * 纪律：本模块只放静态内容与配置位，不放业务逻辑、不发网络请求。
 */

/** 人才政策地市条目（US12） */
export interface JfPolicyCity {
  cityName: string;
  /** 二维码资源占位（本期统一占位图，后续替换） */
  qrResource: Resource;
}

/** 场馆分区标签（US11） */
export interface JfVenueZone {
  zoneId: string;
  zoneName: string;
  zoneKind: string; // city | industry | service
}

/** 外部跳链目标（US13，URL 留空占位） */
export interface JfExternalLink {
  linkKey: string;
  displayName: string;
  /** 本期一律空串；配置后由 ExternalLinkDialog 放行跳转 */
  url: string;
}

/** 场馆楼层信息 */
export interface JfVenueHall {
  hallId: string;
  hallName: string;
  hallImage: Resource;
  zones: JfVenueZone[];
}

export class JobFairContent {
  /** 活动名（横幅/头部） */
  static readonly FAIR_TITLE: string = '百万英才汇南粤';
  static readonly FAIR_SUBTITLE: string = '2026年秋季大型综合招聘会';

  /** 广东 21 地市（固定顺序：省会 + 特区 + 地级市） */
  static readonly GUANGDONG_CITIES: string[] = [
    '广州', '深圳', '珠海', '汕头', '佛山', '韶关', '湛江', '肇庆', '江门', '茂名',
    '惠州', '梅州', '汕尾', '河源', '阳江', '清远', '东莞', '中山', '潮州', '揭阳',
    '云浮',
  ];

  /** 人才政策地市条目（全部用占位二维码） */
  static readonly POLICY_CITIES: JfPolicyCity[] = JobFairContent.buildPolicyCities();

  /** 场馆位置（对标 693） */
  static readonly VENUE_NAME: string = '深圳会展中心（福田）';

  /** 应急联系（对标 693，状态待主办方公布） */
  static readonly EMERGENCY_ITEMS: string[] = ['会务咨询', '医疗救助', '安保求助'];

  /** AI 职业顾问快捷问题（对标 700，US10） */
  static readonly CAREER_QUICK_QUESTIONS: string[] = [
    '我适合什么岗位方向？',
    '简历怎么写更有竞争力？',
    '如何准备面试更从容？',
    '应届生如何选择第一份工作？',
  ];

  /** 1/2 号馆分区（占位数据，后续运营替换） */
  static readonly HALLS: JfVenueHall[] = [
    {
      hallId: 'hall1',
      hallName: '1号馆',
      hallImage: $r('app.media.venue_hall1'),
      zones: [
        { zoneId: 'h1-gz', zoneName: '广州展区', zoneKind: 'city' },
        { zoneId: 'h1-sz', zoneName: '深圳展区', zoneKind: 'city' },
        { zoneId: 'h1-fs', zoneName: '佛山展区', zoneKind: 'city' },
        { zoneId: 'h1-dg', zoneName: '东莞展区', zoneKind: 'city' },
        { zoneId: 'h1-zh', zoneName: '珠海展区', zoneKind: 'city' },
        { zoneId: 'h1-service', zoneName: '综合服务区', zoneKind: 'service' },
      ],
    },
    {
      hallId: 'hall2',
      hallName: '2号馆',
      hallImage: $r('app.media.venue_hall2'),
      zones: [
        { zoneId: 'h2-mfg', zoneName: '先进制造专区', zoneKind: 'industry' },
        { zoneId: 'h2-it', zoneName: '电子信息专区', zoneKind: 'industry' },
        { zoneId: 'h2-energy', zoneName: '新能源专区', zoneKind: 'industry' },
        { zoneId: 'h2-bio', zoneName: '生物医药专区', zoneKind: 'industry' },
        { zoneId: 'h2-service', zoneName: '现代服务专区', zoneKind: 'industry' },
      ],
    },
  ];

  /** 外部跳链目标清单 —— URL 本期全部空串（FR-003） */
  static readonly LINKS: JfExternalLink[] = [
    { linkKey: 'shenzhen_hr', displayName: '深圳人力资源', url: '' },
    { linkKey: 'gba_talent_port', displayName: '粤港澳大湾区广东人才港', url: '' },
    { linkKey: 'venue_navigation', displayName: '到场导航', url: '' },
  ];

  /** 按标识取跳链目标；未配置的标识返回内置「链接配置中」空目标 */
  static getLink(linkKey: string): JfExternalLink {
    const found = JobFairContent.LINKS.find((link: JfExternalLink): boolean => link.linkKey === linkKey);
    if (found) {
      return found;
    }
    return { linkKey: linkKey, displayName: '', url: '' };
  }

  private static buildPolicyCities(): JfPolicyCity[] {
    const cities: JfPolicyCity[] = [];
    for (const name of JobFairContent.GUANGDONG_CITIES) {
      cities.push({ cityName: name, qrResource: $r('app.media.qr_placeholder') });
    }
    return cities;
  }
}
