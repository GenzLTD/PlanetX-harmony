/**
 * PlanetX 元服务 · 情绪板色板（对齐 2026-08-07 HARMONY_TOKEN_CONSTRAINT_DIFF）
 *
 * 真源：
 * - 鸿蒙蓝 #007DFF（系统主色 / 主 CTA）
 * - 品牌橙 #FF7B32、紫 #875DEF（小面积：选中态 / 图标 / 标签）
 * - 浅灰底 + 白卡片；禁止暗色底、强发光、游戏霓虹
 */

// ==================== 品牌 / 系统 ====================

/** 鸿蒙蓝 — 系统主色、主 CTA、进度条、链接 */
export const HarmonyBlue = '#007DFF';
/** @deprecated 使用 HarmonyBlue */
export const Accent = HarmonyBlue;

/** 鸿蒙蓝浅底 — chip / 角标 */
export const HarmonyBlueSoft = '#E8F2FF';

/** 品牌橙 — 选中描边、小标签、图标点缀（非默认主 CTA） */
export const Brand = '#FF7B32';

/** 品牌紫 — 小面积图标渐变终点 */
export const Purple = '#875DEF';

/** 功能绿 */
export const Success = '#22C55E';

/** 警告 */
export const Warning = '#F59E0B';

/** 危险 */
export const Danger = '#EF4444';

/** 青色（次要功能色，小面积） */
export const Cyan = '#06B6D4';

// ==================== 中性结构色 ====================

/** T1 主文字 */
export const TextPrimary = '#182431';

/** T2 次文字 */
export const TextSecondary = '#666666';

/** T3 弱文字 / 说明 */
export const TextTertiary = '#999999';

/** 反色文字 */
export const TextInverse = '#FFFFFF';

/** 页面底 — 浅灰 */
export const BgPage = '#F1F3F5';

/** 卡片 / 主容器 — 白 */
export const BgCard = '#FFFFFF';

/** 兼容旧名：主背景 = 卡片白 */
export const BgPrimary = BgCard;

/** 次级底 = 页面灰 */
export const BgSecondary = BgPage;

/** 次级表面（小艺建议条等） */
export const BgSurface = '#F7F8FA';

/** 输入框 / 弱分区底 */
export const BgTertiary = '#E9ECEF';

/** 分割线 */
export const Divider = '#E5E5E5';

/** 默认边框 */
export const BorderDefault = '#E5E5E5';

/** 浅边框 / 选项描边 */
export const BorderLight = '#E8ECF2';

/** 选中描边（品牌橙） */
export const BorderSelected = Brand;

/** 标签浅蓝底 */
export const TagBlueBg = HarmonyBlueSoft;

/** 标签橙浅底 */
export const TagBrandBg = '#FFF1EA';

/** 标签紫浅底 */
export const TagPurpleBg = '#F3EEFF';

// ==================== 阴影（极轻，优先留白分区） ====================

export const ShadowSm = 'rgba(24, 36, 49, 0.04)';
export const ShadowDefault = 'rgba(24, 36, 49, 0.06)';
