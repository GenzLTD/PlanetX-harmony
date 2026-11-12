import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { PlatformAdapterFactory } from '../platform-adapter/PlatformFactory';
import { DEFAULT_CONFIG } from '../shared-core/api/config';
import { Res } from '../common/Res';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');

    // 人格测评断点续答：AppStorage 随进程结束清空，这里挂到 PersistentStorage 上
    PersistentStorage.persistProp('px_personality_step', 0);
    PersistentStorage.persistProp('px_personality_counts', '{}');

    // 首启隐私门：隐私政策同意状态持久化，未同意前应用不发任何网络请求
    PersistentStorage.persistProp('px_privacy_agreed', false);

    // i18n：逻辑代码经 Res.get($r(...)) 读取字符串资源
    Res.init(this.context);

    // 初始化平台适配器，传入海外生产环境 baseUrl
    PlatformAdapterFactory.initialize(this.context, DEFAULT_CONFIG.baseUrl).then(() => {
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

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', '%{public}s', 'Succeeded in loading the content.');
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
