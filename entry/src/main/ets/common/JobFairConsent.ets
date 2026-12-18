/**
 * JobFairConsent — 招聘会服务「求职核心处理」授权引导（US2/US3 等收藏链路）
 *
 * 收藏/预约/反馈/在线简历/服务记录挂 require_consent("jobseeker_core")。
 * 投递另挂 application_submit，求职核心包不能代替投递同意。
 * 新注册用户首次使用返回 403 consent_required。
 * 本 helper 与 JobDetailPage/AiChatPage 的既有授权模式一致：
 * 弹窗引导 → 用户允许 → POST /v1/compliance/consent/grant → 调用方重试原请求。
 */

import { UIContext } from '@kit.ArkUI';
import type { INetworkAdapter } from '../platform-adapter/interfaces';

/** 授权状态响应：GET /v1/compliance/consent/status */
interface ConsentStatusResp {
  status?: Record<string, Object>;
}

export class JobFairConsent {
  /** 查询是否已授权 jobseeker_core */
  static async hasJobseekerConsent(adapter: INetworkAdapter): Promise<boolean> {
    const resp = await adapter.get<ConsentStatusResp>('/v1/compliance/consent/status');
    if (resp.success && resp.data && resp.data.status) {
      return resp.data.status['jobseeker_core'] === true;
    }
    return false;
  }

  /** 弹窗引导授权 jobseeker_core；用户允许则调用授权端点，返回是否授权成功 */
  static async ensureJobseekerConsent(adapter: INetworkAdapter): Promise<boolean> {
    const uiContext: UIContext | undefined = UIContext.getLastFocusedUIContext();
    if (uiContext === undefined) {
      return false; // 无前台 UI 实例时无法弹窗，视为用户未授权
    }
    const dialog = await uiContext.getPromptAction().showDialog({
      title: $r('app.string.jf_consent_title'),
      message: $r('app.string.jf_consent_message'),
      buttons: [
        { text: $r('app.string.jf_btn_cancel'), color: '#6B7280' },
        { text: $r('app.string.jf_btn_allow'), color: '#2563EB' }
      ]
    });
    if (dialog.index !== 1) {
      return false;
    }
    return JobFairConsent.grantJobseekerConsent(adapter);
  }

  /** 直接调用授权端点（不再弹窗） */
  static async grantJobseekerConsent(adapter: INetworkAdapter): Promise<boolean> {
    const grantBody: Record<string, Object> = { 'scope': 'jobseeker_core' };
    const grant = await adapter.post<Record<string, Object>>('/v1/compliance/consent/grant', grantBody);
    return grant.success;
  }

  /** 投递单独同意。求职核心授权不能代替这一次。 */
  static async ensureApplicationConsent(adapter: INetworkAdapter): Promise<boolean> {
    const uiContext: UIContext | undefined = UIContext.getLastFocusedUIContext();
    if (uiContext === undefined) {
      return false;
    }
    const dialog = await uiContext.getPromptAction().showDialog({
      title: $r('app.string.jf_consent_title'),
      message: $r('app.string.jf_apply_consent_message'),
      buttons: [
        { text: $r('app.string.jf_btn_cancel'), color: '#6B7280' },
        { text: $r('app.string.jf_btn_allow'), color: '#2563EB' }
      ]
    });
    if (dialog.index !== 1) {
      return false;
    }
    const grantBody: Record<string, Object> = { 'scope': 'application_submit' };
    const grant = await adapter.post<Record<string, Object>>('/v1/compliance/consent/grant', grantBody);
    return grant.success;
  }

  /** 登录成功后的一次性引导：未授权则弹窗引导（用户拒绝不阻塞流程） */
  static async guideAfterLogin(adapter: INetworkAdapter): Promise<void> {
    try {
      const granted: boolean = await JobFairConsent.hasJobseekerConsent(adapter);
      if (!granted) {
        await JobFairConsent.ensureJobseekerConsent(adapter);
      }
    } catch (_error) {
      // 授权引导失败不阻塞登录流程
    }
  }
}
