/**
 * PlanetX 品牌设计 Token — 对齐 Colors 真源（HARMONY_TOKEN_CONSTRAINT_DIFF）
 *
 * 规则：
 * - 主 CTA / 进度 / 系统属性 → HarmonyBlue
 * - 选项选中 / 小标签 / 图标点缀 → Brand 橙紫
 * - 禁止再写第二套 hex；本文件只做组件级封装
 */

import {
  HarmonyBlue,
  HarmonyBlueSoft,
  Brand,
  Purple,
  Success,
  TextPrimary,
  TextSecondary,
  TextTertiary,
  TextInverse,
  BgPage,
  BgCard,
  BgSurface,
  BorderDefault,
  BorderLight,
  TagBrandBg
} from '../theme/Colors';

// ─── 圆角 ───
export const RadiusCard = 24;
export const RadiusInner = 16;
export const RadiusButton = 24;

// ─── 品牌色（别名，统一指向 Colors）───
export const BluePrimary = HarmonyBlue;
export const BlueLight = HarmonyBlueSoft;
export const OrangePlanetX = Brand;
export const OrangeLight = TagBrandBg;
export const PurpleAccent = Purple;

// ─── 卡片阴影 ───
export const ShadowCard: ShadowOptions = {
  radius: 16,
  color: '#0F182431',
  offsetX: 0,
  offsetY: 4
} as ShadowOptions;

// ─── 主 CTA 投影（鸿蒙蓝轻影）───
export const ShadowCTA: ShadowOptions = {
  radius: 10,
  color: '#40007DFF',
  offsetX: 0,
  offsetY: 4
} as ShadowOptions;

// ─── 毛玻璃 ───
export const BlurStyleCard = BlurStyle.COMPONENT_ULTRA_THICK;

// ─── 头像堆叠色板 ───
export const AvatarColors: string[] = [
  Brand,
  HarmonyBlue,
  Purple,
  Success
];

// ─── 按钮状态：主 CTA = 鸿蒙蓝 ───
export const BtnDisabledBg = '#F0F0F0';
export const BtnDisabledText = '#CCCCCC';
export const BtnEnabledBg = BluePrimary;
export const BtnEnabledText = TextInverse;

// ─── 选项状态：选中 = 品牌橙 ───
export const OptionBorderNormal = BorderLight;
export const OptionBorderSelected = OrangePlanetX;
export const OptionBgNormal = BgCard;
export const OptionBgSelected = OrangeLight;
export const OptionTextNormal = TextPrimary;
export const OptionTextSelected = TextPrimary;
export const OptionKeyMuted = TextTertiary;

// ─── 搜索条 ───
export const SearchBg = BgSurface;
export const SearchTextColor = TextTertiary;
export const SearchHeight = 42;

// ─── 页面背景渐变 ───
export function createPageGradient(): LinearGradient {
  return {
    direction: GradientDirection.Bottom,
    colors: [
      [BgPage, 0.0],
      [BgCard, 1.0]
    ]
  };
}

// ─── 进度条 ───
export const ProgressTrackBg = BorderDefault;
export function createProgressGradient(): LinearGradient {
  return {
    direction: GradientDirection.Right,
    colors: [
      [BluePrimary, 0],
      [BluePrimary, 1]
    ]
  };
}
export const ProgressHeight = 6;

// ─── 导出中性色供页面少写 hex ───
export {
  TextPrimary,
  TextSecondary,
  TextTertiary,
  TextInverse,
  BgPage,
  BgCard,
  BgSurface,
  BorderDefault,
  BorderLight
};
