/**
 * AntiPeepGuard.ets — 防窥能力封装（DeviceSecurityKit dlpAntiPeep）
 *
 * 能力来源：系统防窥（信息隐藏）能力。
 * - 系统防窥开关检测 / 状态订阅 / 为主窗口设置系统防窥遮罩层；
 * - AntiPeepGuard：页面级防窥守卫。简历、候选人、薪资等敏感页挂载后
 *   自动订阅防窥状态；检测到他人注视（HIDE）或系统防窥开关开启时，
 *   为主窗口设置遮罩并回调通知页面刷新指示器。
 *
 * 依赖权限：ohos.permission.DLP_GET_HIDE_STATUS（system_grant，声明即授予）。
 * 设备不支持时全部静默降级，不影响页面正常展示。
 */

import { dlpAntiPeep } from '@kit.DeviceSecurityKit';
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';

const DOMAIN = 0x0000;
const TAG = 'AntiPeepGuard';

export interface AntiPeepCallback {
  onStatusChanged: (status: dlpAntiPeep.DlpAntiPeepStatus) => Promise<void>;
}

/** 设备是否支持防窥能力 */
export function canUseAntiPeep(): boolean {
  return canIUse('SystemCapability.Security.DlpAntiPeep');
}

/** 系统防窥开关是否开启 */
export async function isAntiPeepOn(): Promise<boolean> {
  try {
    const result: boolean = await dlpAntiPeep.isDlpAntiPeepSwitchOn();
    hilog.info(DOMAIN, TAG, 'isDlpAntiPeepSwitchOn: %{public}s', `${result}`);
    return result;
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    hilog.error(DOMAIN, TAG, 'isDlpAntiPeepSwitchOn failed: %{public}s', e.message);
    return false;
  }
}

/** 当前防窥状态（PASS=正常显示 / HIDE=信息隐藏中） */
export function getAntiPeepInfo(): dlpAntiPeep.DlpAntiPeepStatus {
  try {
    return dlpAntiPeep.getDlpAntiPeepInfo();
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    hilog.error(DOMAIN, TAG, 'getDlpAntiPeepInfo failed: %{public}s', e.message);
    return dlpAntiPeep.DlpAntiPeepStatus.PASS;
  }
}

/** 订阅防窥状态变化 */
export function listenOnAntiPeepStatus(antiPeepCB: AntiPeepCallback): boolean {
  try {
    dlpAntiPeep.on('dlpAntiPeep', (status: dlpAntiPeep.DlpAntiPeepStatus) => {
      if (antiPeepCB) {
        antiPeepCB.onStatusChanged(status);
      }
    });
    return true;
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    hilog.error(DOMAIN, TAG, 'on dlpAntiPeep failed: %{public}s', e.message);
    return false;
  }
}

/** 取消订阅防窥状态变化 */
export function listenOffAntiPeepStatus(): void {
  try {
    dlpAntiPeep.off('dlpAntiPeep');
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    hilog.error(DOMAIN, TAG, 'off dlpAntiPeep failed: %{public}s', e.message);
  }
}

/** 为主窗口设置系统防窥遮罩层 */
export function showSystemMaskLayer(windowId: number): Promise<boolean> {
  return new Promise((resolve) => {
    dlpAntiPeep.setAntiPeepMaskLayer(windowId).then(() => {
      hilog.info(DOMAIN, TAG, 'setAntiPeepMaskLayer ok, windowId=%{public}d', windowId);
      resolve(true);
    }).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'setAntiPeepMaskLayer failed: %{public}s', err.message);
      resolve(false);
    });
  });
}

/**
 * 页面级防窥守卫。
 *
 * 用法（敏感页）：
 *   aboutToAppear:     const ctx = this.getUIContext().getHostContext();
 *                      if (ctx !== undefined) { this.guard.attach(ctx, (active) => { this.protected = active; }); }
 *   aboutToDisappear:  this.guard.detach()
 */
export class AntiPeepGuard {
  private active: boolean = false;
  private context: common.Context | null = null;
  private onProtectedChange: ((active: boolean) => void) | null = null;
  private callback: AntiPeepCallback = {
    onStatusChanged: async (status: dlpAntiPeep.DlpAntiPeepStatus): Promise<void> => {
      await this.handleStatus(status);
    }
  };

  /** 挂载守卫：订阅状态并立即同步一次遮罩 */
  attach(context: common.Context, onProtectedChange: (active: boolean) => void): void {
    if (!canUseAntiPeep() || this.active) {
      return;
    }
    this.active = true;
    this.context = context;
    this.onProtectedChange = onProtectedChange;
    listenOnAntiPeepStatus(this.callback);
    this.syncMask(false);
  }

  /** 卸载守卫：取消订阅 */
  detach(): void {
    if (!this.active) {
      return;
    }
    listenOffAntiPeepStatus();
    this.active = false;
    this.context = null;
    this.onProtectedChange = null;
  }

  private async handleStatus(status: dlpAntiPeep.DlpAntiPeepStatus): Promise<void> {
    if (status === dlpAntiPeep.DlpAntiPeepStatus.HIDE) {
      // 检测到他人注视，强制加遮罩
      await this.syncMask(true);
    } else {
      // 状态恢复，重新按开关同步
      await this.syncMask(false);
      if (this.onProtectedChange !== null) {
        this.onProtectedChange(false);
      }
    }
  }

  /**
   * 同步防窥遮罩。
   * @param force 为 true 时跳过开关检测直接设置遮罩（窥屏回调触发）。
   */
  private async syncMask(force: boolean): Promise<void> {
    if (!this.active || this.context === null) {
      return;
    }
    try {
      const win: window.Window = await window.getLastWindow(this.context);
      const props: window.WindowProperties = win.getWindowProperties();
      const windowId: number = props.id;
      if (windowId < 0) {
        return;
      }
      const shouldApply: boolean = force || await isAntiPeepOn();
      if (!shouldApply) {
        return;
      }
      const ok: boolean = await showSystemMaskLayer(windowId);
      if (ok && this.onProtectedChange !== null) {
        this.onProtectedChange(true);
      }
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      hilog.error(DOMAIN, TAG, 'syncMask failed: %{public}s', e.message);
    }
  }
}
