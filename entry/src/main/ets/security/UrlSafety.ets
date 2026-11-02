/**
 * UrlSafety.ets — 外链安全检测（DeviceSecurityKit safetyDetect）
 *
 * 打开浏览器前的防钓鱼/防恶意检测：
 * - 威胁类型覆盖恶意网站、钓鱼网站、其他风险；
 * - 云端检测失败时按 CHECK_FAILED 返回，由调用方决定放行策略。
 */

import { safetyDetect } from '@kit.DeviceSecurityKit';
import { BusinessError } from '@kit.BasicServicesKit';

export enum UrlSafetyVerdict {
  SAFE = 'safe',
  RISK = 'risk',
  CHECK_FAILED = 'check_failed'
}

export interface UrlSafetyResult {
  verdict: UrlSafetyVerdict;
  url: string;
  threatType: safetyDetect.UrlThreatType;
  threatLabel: string;
  detail: string;
}

export class UrlSafety {
  /**
   * 检测 URL 是否存在威胁（云端检测，需网络）。
   * 检测失败（断网/服务不可用/超频）返回 CHECK_FAILED，不抛异常。
   */
  static async check(url: string): Promise<UrlSafetyResult> {
    const request: safetyDetect.UrlCheckRequest = { urls: [url] };
    try {
      const response: safetyDetect.UrlCheckResponse = await safetyDetect.checkUrlThreat(request);
      const results: safetyDetect.UrlCheckResult[] = response.results;
      if (results.length === 0) {
        return {
          verdict: UrlSafetyVerdict.CHECK_FAILED,
          url: url,
          threatType: safetyDetect.UrlThreatType.NORMAL,
          threatLabel: '',
          detail: '检测结果为空'
        };
      }
      const first: safetyDetect.UrlCheckResult = results[0];
      const threat: safetyDetect.UrlThreatType = first.threat;
      if (threat === safetyDetect.UrlThreatType.NORMAL) {
        return {
          verdict: UrlSafetyVerdict.SAFE,
          url: url,
          threatType: threat,
          threatLabel: '',
          detail: '安全'
        };
      }
      return {
        verdict: UrlSafetyVerdict.RISK,
        url: url,
        threatType: threat,
        threatLabel: UrlSafety.threatLabel(threat),
        detail: '链接存在安全风险'
      };
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      return {
        verdict: UrlSafetyVerdict.CHECK_FAILED,
        url: url,
        threatType: safetyDetect.UrlThreatType.NORMAL,
        threatLabel: '',
        detail: `检测失败: ${e.message}`
      };
    }
  }

  static threatLabel(threat: safetyDetect.UrlThreatType): string {
    if (threat === safetyDetect.UrlThreatType.MALWARE) {
      return '恶意网站';
    }
    if (threat === safetyDetect.UrlThreatType.PHISHING) {
      return '钓鱼网站';
    }
    if (threat === safetyDetect.UrlThreatType.OTHERS) {
      return '风险网站';
    }
    return '未知风险';
  }
}
