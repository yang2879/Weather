import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window, router } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  private selectPage: string = 'pages/Index';

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      let error = err as BusinessError;
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(error));
    }

    hilog.info(DOMAIN, 'testTag', 'Ability onCreate, launchReason: %{public}d', launchParam.launchReason);
    this.parseCardWant(want);
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', 'Ability onNewWant, launchReason: %{public}d', launchParam.launchReason);
    this.parseCardWant(want);

    // 如果 App 已经在后台，直接路由跳转
    router.pushUrl({
      url: this.selectPage
    }).catch((err: BusinessError) => {
      hilog.error(DOMAIN, 'testTag', 'Failed to pushUrl. Cause: %{public}s', JSON.stringify(err));
    });
  }

  private parseCardWant(want: Want): void {
    if (want.parameters?.params === undefined) {
      return;
    }
    try {
      const params = JSON.parse(want.parameters.params as string) as Record<string, string>;
      if (params.targetPage) {
        this.selectPage = params.targetPage;
        hilog.info(DOMAIN, 'testTag', 'Parsed targetPage: %{public}s', this.selectPage);
      }
    } catch (err) {
      let error = err as BusinessError;
      hilog.error(DOMAIN, 'testTag', 'Failed to parse params. Cause: %{public}s', error.message);
    }
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');
    windowStage.loadContent(this.selectPage, (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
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