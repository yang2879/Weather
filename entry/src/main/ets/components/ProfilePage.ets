// components/ProfilePage.ets
import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import preferences from '@ohos.data.preferences';
import promptAction from '@ohos.promptAction';
import { UserInfo } from '../database/DatabaseHelper';
import { getIconResource } from '../utils/IconUtils';

@Component
export struct ProfilePage {
  @StorageProp('isLoggedIn') isLoggedIn: boolean = false;
  @StorageProp('userInfo') userInfo: UserInfo | null = null;
  @StorageProp('themeMode') themeMode: string = 'light';

  // 退出登录
  async logout() {
    try {
      AppStorage.setOrCreate('isLoggedIn', false);
      AppStorage.setOrCreate('userInfo', null);
      AppStorage.setOrCreate('favorites', []);

      // 2. ✅ 清除 Preferences
      const context = getContext(this) as common.UIAbilityContext;
      const prefs = await preferences.getPreferences(context, 'user_prefs');
      await prefs.put('isLoggedIn', false);
      await prefs.put('userInfo', '');
      await prefs.flush();

      promptAction.showToast({ message: '已退出登录' });
    } catch (error) {
      console.error('退出登录失败：', error);
    }
  }

  goToLogin() {
    router.pushUrl({ url: 'pages/LoginPage' });
  }

  // 获取头像字符
  private getAvatarText(): string {
    const nickname = this.userInfo?.nickname || '?';
    if (nickname.length === 0) return '?';
    const firstChar = nickname.charAt(0);
    const code = firstChar.charCodeAt(0);
    if ((code >= 65 && code <= 90) || (code >= 97 && code <= 122) || (code >= 48 && code <= 57)) {
      return firstChar.toUpperCase();
    }
    if (code >= 0x4E00 && code <= 0x9FFF) {
      return firstChar;
    }
    return '?';
  }

  @Builder
  menuItem(title: string, icon: Resource, action: () => void) {
    Row() {
      Image(icon)
        .width(24)
        .height(24)
        .margin({ right: 16 })
        .fillColor(this.themeMode === 'dark' ? '#D0D0E0' : '#1A2A4A')
      Text(title)
        .fontSize(18)
        .fontColor(this.themeMode === 'dark' ? '#D0D0E0' : '#1A2A4A')
      Blank()
      Image(getIconResource('arrow_right'))
        .width(20)
        .height(20)
        .fillColor(this.themeMode === 'dark' ? '#8888A0' : '#B0B8C8')
    }
    .width('100%')
    .height(52)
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
    .borderRadius(12)
    .padding({ left: 16, right: 16 })
    .shadow({
      radius: 8,
      color: 'rgba(0, 20, 50, 0.06)',
      offsetX: 0,
      offsetY: 2
    })
    .onClick(() => { action(); })
  }

  build() {
    Column() {
      if (!this.isLoggedIn) {
        // 未登录界面
        Column() {
          Image(getIconResource('profile'))
            .width(64)
            .height(64)
            .margin({ top: 80 })
            .fillColor(this.themeMode === 'dark' ? '#8888A0' : '#6A8AAA')
          Text('请先登录')
            .fontSize(18)
            .fontColor(this.themeMode === 'dark' ? '#A0A0B8' : '#4A6A8A')
            .margin({ top: 20 })
          Button('去登录')
            .width(120).height(40).fontSize(16)
            .backgroundColor(
              this.themeMode === 'dark'
                ? 'rgba(40, 40, 60, 0.5)'
                : 'rgba(255, 255, 255, 0.4)'
            )
            .backdropBlur(20)
            .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')
            .border({
              width: 0.5,
              color: this.themeMode === 'dark'
                ? 'rgba(255, 255, 255, 0.1)'
                : 'rgba(255, 255, 255, 0.3)'
            })
            .borderRadius(20)
            .margin({ top: 30 })
            .onClick(() => { this.goToLogin(); })
        }
        .width('100%').height('100%')
        .justifyContent(FlexAlign.Center)
        .linearGradient(
          this.themeMode === 'dark'
            ? {
            angle: 135,
            colors: [
              ['#0F0F1A', 0.0],
              ['#1A1A2E', 0.5],
              ['#252540', 1.0]
            ]
          }
            : {
            angle: 135,
            colors: [
              ['#E8F0FE', 0.0],
              ['#D4E4F7', 0.4],
              ['#C5D9F2', 0.7],
              ['#B0C8E8', 1.0]
            ]
          }
        )
      } else {
        // 已登录界面
        Column() {
          // 头像 - 毛玻璃风格
          Column() {
            Text(this.getAvatarText())
              .fontSize(48)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')
          }
          .width(100).height(100).borderRadius(50)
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
          .shadow({
            radius: 12,
            color: 'rgba(0, 20, 50, 0.1)',
            offsetX: 0,
            offsetY: 4
          })
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .margin({ top: 40 })

          // 昵称
          Text(this.userInfo?.nickname || '未设置昵称')
            .fontSize(22)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')
            .margin({ top: 16 })

          // 账号
          Text(`账号：${this.userInfo?.account || ''}`)
            .fontSize(16)
            .fontColor(this.themeMode === 'dark' ? '#A0A0B8' : '#4A6A8A')
            .margin({ top: 6 })

          // 菜单列表
          Column({ space: 8 }) {
            // 我的订阅
            this.menuItem('我的订阅', getIconResource('bell'), () => {
              if (!this.isLoggedIn) {
                promptAction.showToast({ message: '请先登录' });
                return;
              }
              router.pushUrl({ url: 'pages/SubscriptionPage' });
            })
            // 设置
            this.menuItem('设置', getIconResource('settings'), () => {
              router.pushUrl({ url: 'pages/SettingsPage' });
            })
          }
          .width('100%')
          .padding({ top: 30, left: 20, right: 20 })

          // 退出登录按钮 - 毛玻璃风格
          Button('退出登录')
            .width('80%').height(44)
            .backgroundColor(
              this.themeMode === 'dark'
                ? 'rgba(40, 40, 60, 0.5)'
                : 'rgba(255, 255, 255, 0.4)'
            )
            .backdropBlur(20)
            .fontColor(this.themeMode === 'dark' ? '#FF6B6B' : '#E04040')
            .fontSize(16)
            .border({
              width: 0.5,
              color: this.themeMode === 'dark'
                ? 'rgba(255, 100, 100, 0.2)'
                : 'rgba(255, 100, 100, 0.3)'
            })
            .borderRadius(22)
            .margin({ top: 40 })
            .shadow({
              radius: 8,
              color: 'rgba(255, 50, 50, 0.08)',
              offsetX: 0,
              offsetY: 2
            })
            .onClick(() => { this.logout(); })
        }
        .width('100%').height('100%')
        .alignItems(HorizontalAlign.Center)
        .linearGradient(
          this.themeMode === 'dark'
            ? {
            angle: 135,
            colors: [
              ['#0F0F1A', 0.0],
              ['#1A1A2E', 0.5],
              ['#252540', 1.0]
            ]
          }
            : {
            angle: 135,
            colors: [
              ['#E8F0FE', 0.0],
              ['#D4E4F7', 0.4],
              ['#C5D9F2', 0.7],
              ['#B0C8E8', 1.0]
            ]
          }
        )
      }
    }
    .width('100%').height('100%')
  }
}