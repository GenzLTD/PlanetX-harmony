import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import { GatewayConfig } from '../platform-adapter/GatewayConfig';
import { Res } from '../common/Res';
import { PrivacyStore } from '../security/PrivacyStore';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');

    // 人格测评断点续答：AppStorage 随进程结束清空，这里挂到 PersistentStorage 上
    PersistentStorage.persistProp('px_personality_step', 0);
    PersistentStorage.persistProp('px_personality_counts', '{}');

    // i18n：逻辑代码经 Res.get($r(...)) 读取字符串资源
    Res.init(this.context);

    // 初始化平台适配器：baseUrl 运行时解析（云端固定；本地联调地址可被
    // 设置页 GatewayConfig 覆盖，替换旧硬编码 IP 方案）
    GatewayConfig.resolveBaseUrl(this.context).then((baseUrl: string) => {
      return PlatformAdapterFactory.initialize(this.context, baseUrl);
    }).then(() => {
      hilog.info(DOMAIN, 'testTag', '%{public}s', 'Platform adapters initialized');
    }).catch((err: Error) => {
      hilog.error(DOMAIN, 'testTag', 'Failed to initialize platform: %{public}s', err.message);
    });
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    // 先把持久化的隐私同意状态读回 AppStorage，再加载首页：
    // 保证隐私门判定使用的是磁盘值而不是 @StorageLink 的本地默认值（P1 修复）
    PrivacyStore.loadAgreed(this.context).then((agreed: boolean) => {
      AppStorage.setOrCreate('px_privacy_agreed', agreed);
      windowStage.loadContent('pages/Index', (err) => {
        if (err.code) {
          hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
          return;
        }
        hilog.info(DOMAIN, 'testTag', '%{public}s', 'Succeeded in loading the content.');
      });
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}
