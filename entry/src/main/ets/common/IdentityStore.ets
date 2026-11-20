/**
 * 星际身份持久化 — 镜像小程序 enter.ts 的「无身份先进引导」语义
 *
 * 与 PrivacyStore 同机制：@ohos.data.preferences 直读直写（looma_storage），
 * 不用 PersistentStorage（冷启动读回不及时，见 PrivacyStore 注释）。
 */

import preferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';

const IDENTITY_STORE_NAME = 'looma_storage';
const IDENTITY_KEY = 'px_identity';

export class IdentityStore {
  /** 读取已选身份；空串 = 未选择（先进引导页） */
  static async load(context: common.Context): Promise<string> {
    try {
      const pref = await preferences.getPreferences(context, IDENTITY_STORE_NAME);
      const value = await pref.get(IDENTITY_KEY, '');
      return typeof value === 'string' ? value : '';
    } catch (error) {
      return '';
    }
  }

  /** 持久化身份选择；落盘失败不阻断（AppStorage 内存态已生效，冷启动重选为可接受降级） */
  static async save(context: common.Context, identity: string): Promise<void> {
    try {
      const pref = await preferences.getPreferences(context, IDENTITY_STORE_NAME);
      await pref.put(IDENTITY_KEY, identity);
      await pref.flush();
    } catch (error) {
      console.error('Failed to persist identity:', String(error));
    }
  }
}
