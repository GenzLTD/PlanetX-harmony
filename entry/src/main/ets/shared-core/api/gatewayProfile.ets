/**
 * BuildProfile 网关字段的 .ets 落点。
 *
 * 约束：.ts 文件禁止 import ArkTS 虚拟模块（BuildProfile 由 hvigor 生成，
 * 属 ArkTS 模块），所以编译期注入的这两个值只能从 .ets 导出；
 * shared-core 里需要它们的 .ets 文件从这里引用，config.ts 保持纯 TS。
 */

import BuildProfile from 'BuildProfile';

/** 本地联调开关：true → 本地网关源；false → 云端生产源。来自编译期 BuildProfile。 */
export const USE_LOCAL_GATEWAY: boolean = BuildProfile.USE_LOCAL_GATEWAY;

/** 编译期兜底地址，来自仓库根 local-gateway.env（hvigor 注入）。
 *  空字符串表示没有本机兜底。设置页保存的 local_gateway_origin 优先于这里。 */
export const LOCAL_GATEWAY_ORIGIN: string = BuildProfile.LOCAL_GATEWAY_ORIGIN;
