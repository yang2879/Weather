// pages/Index.ets（底部导航容器）
import { HomePage } from '../components/HomePage';
import { ProfilePage } from '../components/ProfilePage';
import { FavoritePage } from '../components/FavoritePage';
import { common } from '@kit.AbilityKit';
import DatabaseHelper, { UserInfo } from '../database/DatabaseHelper';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { getIconResource } from '../utils/IconUtils';
import { preferences } from '@kit.ArkData';

// ---------- hilog 配置 ----------
const LOG_DOMAIN: number = 0x0001;
const LOG_TAG: string = 'WeatherDB';

@Entry
@Component
struct Index {
  @State isDbReady: boolean = false;
  @StorageLink('currentTabIndex') currentTabIndex: number = 0;
  @StorageProp('themeMode') themeMode: string = 'light';

  // TabBar 构建器
  @Builder
  TabBarBuilder(label: string, icon: Resource, selectedIcon: Resource, isSelected: boolean) {
    Column() {
      Image(isSelected ? selectedIcon : icon)
        .width(26)
        .height(26)
        .fillColor(isSelected ? '#4A90D9' : (this.themeMode === 'dark' ? '#8888A0' : '#B0B8C8'))
      Text(label)
        .fontSize(12)
        .fontColor(isSelected ? '#4A90D9' : (this.themeMode === 'dark' ? '#8888A0' : '#B0B8C8'))
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding({ top: 6, bottom: 6 })
  }

  aboutToAppear() {
    this.initApp();
  }

  async initApp() {
    try {
      const context = getContext(this) as common.UIAbilityContext;

      // 1. 获取 DatabaseHelper 实例（触发初始化）
      const db = DatabaseHelper.getInstance(context);
      hilog.info(LOG_DOMAIN, LOG_TAG, '等待数据库初始化...');

      // 2. ✅ 等待数据库初始化完成
      await db.waitForReady();
      hilog.info(LOG_DOMAIN, LOG_TAG, '✅ 数据库初始化完成');

      // 3. 恢复登录状态
      await this.restoreLoginState();

      // 4. 设置默认城市
      AppStorage.setOrCreate('currentCity', '广州');
      AppStorage.setOrCreate('currentCityId', '');

    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '应用初始化失败: %{public}s', JSON.stringify(error));
    }
  }

  async restoreLoginState() {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const prefs = await preferences.getPreferences(context, 'user_prefs');

      // ✅ 关键：使用 as string 和 as boolean 类型断言
      const isLoggedIn = await prefs.get('isLoggedIn', false) as boolean;
      const userInfoStr = await prefs.get('userInfo', '') as string;

      if (isLoggedIn && userInfoStr) {
        // ✅ 现在 userInfoStr 是 string 类型，可以安全传入 JSON.parse
        const userInfo = JSON.parse(userInfoStr) as UserInfo;
        AppStorage.setOrCreate('isLoggedIn', true);
        AppStorage.setOrCreate('userInfo', userInfo);

        const db = DatabaseHelper.getInstance(context);
        const favorites = await db.getFavorites(userInfo.account);
        AppStorage.setOrCreate('favorites', favorites);

        hilog.info(LOG_DOMAIN, LOG_TAG, '登录状态恢复成功');
      } else {
        AppStorage.setOrCreate('isLoggedIn', false);
        AppStorage.setOrCreate('userInfo', null);
      }
    } catch (error) {
      console.error('恢复登录状态失败:', error);
      AppStorage.setOrCreate('isLoggedIn', false);
      AppStorage.setOrCreate('userInfo', null);
    }
  }

  build() {
    Column() {
      // 顶部标题栏 - 透明
      Row() {
        Text('知天气')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')
          .margin({ left: 16 })
        Blank()
        Image($r('app.media.ic_location'))
          .width(24)
          .height(24)
          .fillColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')
          .margin({ right: 16 })
      }
      .width('100%')
      .height(56)
      .backgroundColor('transparent')

      // 底部导航 Tabs
      Tabs({ index: this.currentTabIndex }) {
        TabContent() {
          HomePage()
        }
        .tabBar(this.TabBarBuilder('首页',
          getIconResource('home'),
          getIconResource('home_selected'),
          this.currentTabIndex === 0))

        TabContent() {
          FavoritePage()
        }
        .tabBar(this.TabBarBuilder('收藏',
          getIconResource('favorite'),
          getIconResource('favorite_selected'),
          this.currentTabIndex === 1))

        TabContent() {
          ProfilePage()
        }
        .tabBar(this.TabBarBuilder('我的',
          getIconResource('profile'),
          getIconResource('profile_selected'),
          this.currentTabIndex === 2))
      }
      .barMode(BarMode.Fixed)
      .barPosition(BarPosition.End)
      .onChange((index: number) => {
        this.currentTabIndex = index;
      })
      .layoutWeight(1)
      // ✅ 关键：导航栏毛玻璃效果
      .backgroundColor('transparent')
      .barBackgroundColor(
        this.themeMode === 'dark'
          ? 'rgba(20, 20, 35, 0.7)'
          : 'rgba(255, 255, 255, 0.7)'
      )
      .backdropBlur(25)
      .border({
        width: 0.5,
        color: this.themeMode === 'dark'
          ? 'rgba(255, 255, 255, 0.08)'
          : 'rgba(255, 255, 255, 0.3)'
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('transparent')
    .expandSafeArea([SafeAreaType.SYSTEM])
  }
}