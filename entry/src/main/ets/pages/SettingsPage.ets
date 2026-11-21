// pages/SettingsPage.ets
import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import preferences from '@ohos.data.preferences';
import promptAction from '@ohos.promptAction';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { getIconResource } from '../utils/IconUtils';

const LOG_DOMAIN: number = 0x0001;
const LOG_TAG: string = 'SettingsPage';

@Entry
@Component
struct SettingsPage {
  @State themeMode: string = 'light';
  @State appVersion: string = '1.0.0';

  aboutToAppear() {
    this.loadSettings();
  }

  async loadSettings() {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const prefs = await preferences.getPreferences(context, 'settings_prefs');
      // 使用 as string 进行类型断言
      this.themeMode = await prefs.get('themeMode', 'light') as string;

      this.applyTheme(this.themeMode);
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '加载设置失败: %{public}s', JSON.stringify(error));
    }
  }

  // ---------- 保存设置 ----------
  async saveSettings(key: string, value: string) {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const prefs = await preferences.getPreferences(context, 'settings_prefs');
      await prefs.put(key, value);
      await prefs.flush();
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '保存设置失败: %{public}s', JSON.stringify(error));
    }
  }

  // ---------- 应用主题 ----------
  applyTheme(mode: string) {
    AppStorage.setOrCreate('themeMode', mode);
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const window = context.windowStage?.getMainWindowSync();
      if (window) {
        if (mode === 'dark') {
          window.setWindowBackgroundColor('#1A1A2E');
        } else {
          window.setWindowBackgroundColor('#F5F5F5');
        }
      }
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '应用主题失败: %{public}s', JSON.stringify(error));
    }
  }

  // ---------- 切换主题 ----------
  switchTheme() {
    const newMode = this.themeMode === 'light' ? 'dark' : 'light';
    this.themeMode = newMode;
    this.applyTheme(newMode);
    this.saveSettings('themeMode', newMode);
    promptAction.showToast({
      message: newMode === 'light' ? '已切换浅色模式' : '已切换深色模式'
    });
  }

  // ---------- 关于弹窗 ----------
  showAboutDialog() {
    promptAction.showDialog({
      title: '关于天气应用',
      message: `知天气 v${this.appVersion}\n\n一款基于 HarmonyOS 的天气应用\n提供实时天气、7天预报、城市收藏等功能\n\n数据来源：和风天气 API\n\n© 2026 杨乔峰`,
      buttons: [
        { text: '确定', color: '#4A90D9' }
      ]
    });
  }

  // ---------- UI 构建 ----------
  build() {
    Column() {
      // 顶部导航
      Row() {
        Text('‹')
          .fontSize(32)
          .fontWeight(FontWeight.Bold)
          .margin({ left: 16 })
          .onClick(() => {
            router.back();
          })
        Text('设置')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .margin({ left: 12 })
          .layoutWeight(1)
      }
      .width('100%')
      .height(56)
      .backgroundColor('#FFFFFF')

      // 设置内容
      Column({ space: 16 }) {
        // ---------- 主题切换 ----------
        Row() {
          Row() {
            Image(getIconResource('theme'))
              .width(24)
              .height(24)
              .margin({ right: 16 })
              .fillColor('#4A90D9')
            Column() {
              Text('深色模式')
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
              Text(this.themeMode === 'light' ? '已关闭' : '已开启')
                .fontSize(13)
                .fontColor('#999')
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Toggle({ type: ToggleType.Switch, isOn: this.themeMode === 'dark' })
              .onChange((isOn: boolean) => {
                this.switchTheme();
              })
          }
          .width('100%')
          .height(56)
          .backgroundColor(
            this.themeMode === 'dark'
              ? 'rgba(40, 40, 60, 0.5)'
              : 'rgba(255, 255, 255, 0.4)'
          )
          .backdropBlur(20)
          .border({
            width: 0.5,
            color: this.themeMode === 'dark'
              ? 'rgba(255, 255, 255, 0.1)'
              : 'rgba(255, 255, 255, 0.3)'
          })
          .padding({ left: 16, right: 16 })
          .borderRadius(12)
        }

        // ---------- 关于应用 ----------
        Column() {
          Row() {
            Row() {
              Image(getIconResource('info'))
                .width(24)
                .height(24)
                .margin({ right: 16 })
                .fillColor('#4A90D9')
              Column() {
                Text('关于应用')
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                Text(`版本 ${this.appVersion}`)
                  .fontSize(13)
                  .fontColor('#999')
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')
            .height(56)
            .backgroundColor('#FFFFFF')
            .padding({ left: 16, right: 16 })
            .borderRadius(12)
            .onClick(() => {
              this.showAboutDialog();
            })
          }
        }
      }
      .padding({ left: 16, right: 16, bottom: 20 })
      .margin({ top: 12 })
      .layoutWeight(1)
      .backgroundColor('#F5F5F5')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
  }
}