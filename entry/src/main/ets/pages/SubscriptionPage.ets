// pages/SubscriptionPage.ets
import { router } from '@kit.ArkUI';
import DatabaseHelper, { UserInfo, Subscription } from '../database/DatabaseHelper';
import { common } from '@kit.AbilityKit';
import promptAction from '@ohos.promptAction';
import { getIconResource } from '../utils/IconUtils';
import { hilog } from '@kit.PerformanceAnalysisKit';
import preferences from '@ohos.data.preferences';

const LOG_DOMAIN: number = 0x0001;
const LOG_TAG: string = 'SubscriptionPage';

@Entry
@Component
struct SubscriptionPage {
  @StorageProp('isLoggedIn') isLoggedIn: boolean = false;
  @StorageProp('userInfo') userInfo: UserInfo | null = null;
  @State subscriptions: Subscription[] = [];

  aboutToAppear() {
    hilog.info(LOG_DOMAIN, LOG_TAG, '========== SubscriptionPage aboutToAppear ==========');
    // ✅ 先确保 userInfo 有值
    this.initPage();
  }

  async initPage() {
    // ✅ 如果 userInfo 为空，尝试从 Preferences 恢复
    if (!this.userInfo) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'userInfo 为空，尝试从 Preferences 恢复');
      await this.restoreUserInfo();
    }
    // ✅ 加载订阅数据
    await this.loadSubscriptions();
  }

  // ✅ 从 Preferences 恢复用户信息
  async restoreUserInfo(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const prefs = await preferences.getPreferences(context, 'user_prefs');
      const isLoggedIn = await prefs.get('isLoggedIn', false) as boolean;
      const userInfoStr = await prefs.get('userInfo', '') as string;

      hilog.info(LOG_DOMAIN, LOG_TAG, '恢复检查: isLoggedIn=%{public}s, hasUserInfo=%{public}s',
        String(isLoggedIn), userInfoStr ? 'true' : 'false');

      if (isLoggedIn && userInfoStr) {
        const userInfo = JSON.parse(userInfoStr) as UserInfo;
        AppStorage.setOrCreate('isLoggedIn', true);
        AppStorage.setOrCreate('userInfo', userInfo);
        // ✅ 更新组件属性
        this.userInfo = userInfo;
        this.isLoggedIn = true;
        hilog.info(LOG_DOMAIN, LOG_TAG, '✅ 用户信息恢复成功: %{public}s', userInfo.account);
      } else {
        hilog.warn(LOG_DOMAIN, LOG_TAG, '⚠️ 未找到有效的登录信息');
      }
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '恢复用户信息失败: %{public}s', JSON.stringify(error));
    }
  }

  async loadSubscriptions(retryCount: number = 0): Promise<void> {
    // ✅ 检查登录状态
    if (!this.isLoggedIn || !this.userInfo) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, '⚠️ 未登录或用户信息为空，跳过加载');
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'isLoggedIn: %{public}s', this.isLoggedIn ? 'true' : 'false');
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'userInfo: %{public}s', this.userInfo ? JSON.stringify(this.userInfo) : 'null');
      return;
    }

    const context = getContext(this) as common.UIAbilityContext;
    const db = DatabaseHelper.getInstance(context);

    // ✅ 检查数据库是否已初始化
    if (!db.isReady()) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, '数据库未就绪，等待中... 重试次数: %{public}d', retryCount);
      if (retryCount < 10) {
        await this.delay(150);
        return this.loadSubscriptions(retryCount + 1);
      } else {
        hilog.error(LOG_DOMAIN, LOG_TAG, '数据库初始化超时，跳过加载订阅');
        this.subscriptions = [];
        return;
      }
    }

    hilog.info(LOG_DOMAIN, LOG_TAG, 'DatabaseHelper 实例获取成功，账号: %{public}s', this.userInfo.account);

    try {
      const list = await db.getSubscriptions(this.userInfo.account);
      hilog.info(LOG_DOMAIN, LOG_TAG, '✅ 加载订阅成功: %{public}d条', list.length);

      for (const item of list) {
        hilog.info(LOG_DOMAIN, LOG_TAG, '  📌 订阅: %{public}s → %{public}s', item.cityName, item.alertType);
      }

      this.subscriptions = list;
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '❌ 加载订阅失败: %{public}s', JSON.stringify(error));
      this.subscriptions = [];
    }
  }

  // ✅ 辅助方法：延迟
  delay(ms: number): Promise<void> {
    return new Promise(resolve => setTimeout(resolve, ms));
  }

  async cancelSubscription(cityName: string, alertType: string): Promise<void> {
    if (!this.isLoggedIn || !this.userInfo) {
      promptAction.showToast({ message: '请先登录' });
      return;
    }
    const context = getContext(this) as common.UIAbilityContext;
    const db = DatabaseHelper.getInstance(context);
    try {
      await db.removeSubscription(this.userInfo.account, cityName, alertType);
      this.subscriptions = this.subscriptions.filter(
        item => !(item.cityName === cityName && item.alertType === alertType)
      );
      promptAction.showToast({ message: '已取消该提醒' });
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '取消失败: %{public}s', JSON.stringify(error));
      promptAction.showToast({ message: '取消失败' });
    }
  }

  build() {
    Column() {
      Row() {
        Row() {
          Image(getIconResource('bell'))
            .width(24)
            .height(24)
            .margin({ right: 8 })
          Text('我的订阅')
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
        }
        .margin({ left: 16 })
        Blank()
        Text('← 返回')
          .fontSize(16)
          .margin({ right: 16 })
          .onClick(() => {
            router.back();
          })
      }
      .width('100%')
      .height(56)
      .backgroundColor('#FFFFFF')

      if (this.subscriptions.length === 0) {
        Column() {
          Image(getIconResource('bell'))
            .width(60)
            .height(60)
            .margin({ top: 60 })
            .fillColor('#CCC')
          Text('暂无订阅')
            .fontSize(16)
            .fontColor('#999')
          Text('在首页天气卡片下方可订阅提醒')
            .fontSize(14)
            .fontColor('#CCC')
            .margin({ top: 8 })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 12 }) {
          ForEach(this.subscriptions, (item: Subscription) => {
            ListItem() {
              Row() {
                Column({ space: 4 }) {
                  Row() {
                    Image(getIconResource('location'))
                      .width(16)
                      .height(16)
                      .margin({ right: 4 })
                    Text(item.cityName)
                      .fontSize(16)
                      .fontWeight(FontWeight.Medium)
                  }
                  Row() {
                    Image(getIconResource('bell'))
                      .width(14)
                      .height(14)
                      .margin({ right: 4 })
                      .fillColor('#666')
                    Text(item.alertType)
                      .fontSize(14)
                      .fontColor('#666')
                  }
                  Text(item.createTime)
                    .fontSize(12)
                    .fontColor('#999')
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Button('取消')
                  .width(60)
                  .height(30)
                  .fontSize(13)
                  .backgroundColor('#FF3B30')
                  .borderRadius(14)
                  .onClick(() => {
                    this.cancelSubscription(item.cityName, item.alertType);
                  })
              }
              .width('100%')
              .padding(14)
              .backgroundColor('#FFFFFF')
              .borderRadius(12)
            }
          }, (item: Subscription) => item.id.toString())
        }
        .padding({ left: 16, right: 16, top: 12 })
        .layoutWeight(1)
        .backgroundColor('#F5F5F5')
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }
}