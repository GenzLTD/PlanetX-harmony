/**
 * 隐私政策同意状态持久化
 *
 * 不使用 PersistentStorage.persistProp：实测其在冷启动时无法及时把磁盘值读回
 * AppStorage（盘上为 true 但页面仍读到默认 false），导致隐私门反复弹出。
 * 改用 @ohos.data.preferences 直读直写（与 looma_storage token 路径同机制，已验证可靠）。
 * 值统一以字符串 'true'/'false' 落盘，读取时显式解析，避免类型推断歧义。
 */

import preferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';

const PRIVACY_STORE_NAME = 'looma_storage';
const PRIVACY_KEY = 'px_privacy_agreed';
const AGE_KEY = 'px_age_confirmed';

export class PrivacyStore {
  /** 读取隐私政策同意状态；任何异常按未同意处理（安全默认） */
  static async loadAgreed(context: common.Context): Promise<boolean> {
    try {
      const pref = await preferences.getPreferences(context, PRIVACY_STORE_NAME);
      const value = await pref.get(PRIVACY_KEY, 'false');
      return value === 'true' || value === true;
    } catch (error) {
      return false;
    }
  }

  /** 持久化同意状态；落盘失败不阻断流程（AppStorage 内存态已生效，下次冷启动重弹门为可接受降级） */
  static async saveAgreed(context: common.Context): Promise<void> {
    try {
      const pref = await preferences.getPreferences(context, PRIVACY_STORE_NAME);
      await pref.put(PRIVACY_KEY, 'true');
      await pref.flush();
    } catch (error) {
      console.error('Failed to persist privacy agreement:', String(error));
    }
  }

  /** 读取年龄确认状态（未满 14 周岁不提供服务）；异常按未确认处理 */
  static async loadAgeConfirmed(context: common.Context): Promise<boolean> {
    try {
      const pref = await preferences.getPreferences(context, PRIVACY_STORE_NAME);
      const value = await pref.get(AGE_KEY, 'false');
      return value === 'true' || value === true;
    } catch (error) {
      return false;
    }
  }

  /** 持久化年龄确认状态 */
  static async saveAgeConfirmed(context: common.Context): Promise<void> {
    try {
      const pref = await preferences.getPreferences(context, PRIVACY_STORE_NAME);
      await pref.put(AGE_KEY, 'true');
      await pref.flush();
    } catch (error) {
      console.error('Failed to persist age confirmation:', String(error));
    }
  }
}
