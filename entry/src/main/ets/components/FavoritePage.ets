// components/FavoritePage.ets
import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import promptAction from '@ohos.promptAction';
import { hilog } from '@kit.PerformanceAnalysisKit';
import DatabaseHelper, { UserInfo } from '../database/DatabaseHelper';
import {
  fetchWeatherNow,
  fetchWeatherById,
  searchCity,
  WeatherNow,
  CityInfo,
  getCityCoord
} from '../service/weatherService';
import { getWeatherIconResource, getIconResource } from '../utils/IconUtils';

const LOG_DOMAIN: number = 0x0001;
const LOG_TAG: string = 'FavoritePage';

interface CityWeatherData {
  weather: WeatherNow | null;
  cityId: string | null;
  isLoading: boolean;
  error: boolean;
}

// ---------- 卡片子组件 ----------
@Component
struct CityCardItem {
  @Prop cityName: string = '';
  @Prop weather: WeatherNow | null = null;
  @Prop isLoading: boolean = false;
  @Prop error: boolean = false;

  // ✅ 子组件中绑定主题
  @StorageProp('themeMode') themeMode: string = 'light';

  // 辅助方法：子组件内部使用
  private getCardBgColor(): string {
    return this.themeMode === 'dark' ? '#ff3a8caa' : '#FFFFFF';
  }

  onToggleFavorite?: () => void;
  onSelectCity?: () => void;

  build() {
    Row() {
      // 天气图标
      Column() {
        if (this.isLoading) {
          Image(getIconResource('loading'))
            .width(40)
            .height(40)
        } else if (this.weather && !this.error) {
          Image(getWeatherIconResource(this.weather.icon))
            .width(40)
            .height(40)
        } else {
          Image(getIconResource('placeholder'))
            .width(40)
            .height(40)
        }
      }
      .width(60).height(60)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      // 城市名 + 天气描述
      Column({ space: 4 }) {
        Text(this.cityName).fontSize(18).fontWeight(FontWeight.Medium).fontColor('#999')
        if (this.isLoading) {
          Text('加载中...').fontSize(14).fontColor('#999')
        } else if (this.weather && !this.error) {
          Text(this.weather.text).fontSize(14).fontColor('#666')
        } else {
          Text('暂无数据').fontSize(14).fontColor('#999')
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .padding({ left: 12 })

      // 温度 + 删除按钮
      Column({ space: 6 }) {
        if (this.isLoading) {
          Text('--°').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#CCC')
        } else if (this.weather && !this.error) {
          Text(`${this.weather.temp}°`).fontSize(24).fontWeight(FontWeight.Bold).fontColor('#ff57d350')
        } else {
          Text('--°').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#CCC')
        }

        Image(getIconResource('close'))
          .width(20)
          .height(20)
          .fillColor('#FF3B30')
          .onClick(() => {
            if (this.onToggleFavorite) {
              this.onToggleFavorite();
            }
          })
      }
      .alignItems(HorizontalAlign.End)
      .padding({ right: 4 })
    }
    .width('100%')
    .height(80)
    .backgroundColor(this.getCardBgColor()) // ✅ 使用子组件自己的方法
    .borderRadius(12)
    .padding({ left: 16, right: 12 })
    .onClick(() => {
      if (this.onSelectCity) {
        this.onSelectCity();
      }
    })
  }
}

// ---------- 主组件 ----------
@Component
export struct FavoritePage {
  @StorageProp('isLoggedIn') isLoggedIn: boolean = false;
  @StorageProp('userInfo') userInfo: UserInfo | null = null;
  @StorageLink('favorites') @Watch('onFavoritesChanged') favorites: string[] = [];
  @StorageLink('currentCity') currentCity: string = '广州';
  @StorageLink('currentCityId') currentCityId: string = '';
  @StorageLink('currentTabIndex') currentTabIndex: number = 0;

  // ✅ 关键修复：在主组件中绑定主题
  @StorageProp('themeMode') themeMode: string = 'light';

  @State cityWeatherMap: Record<string, CityWeatherData | undefined> = {};
  @State isRefreshing: boolean = false;

  // ✅ 关键修复：在主组件中定义辅助方法
  private getBgColor(): string {
    return this.themeMode === 'dark' ? '#ff3475cf' : '#F5F5F5';
  }

  private getCardBgColor(): string {
    return this.themeMode === 'dark' ? '#ff406ea1' : '#FFFFFF';
  }

  aboutToAppear(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '========== FavoritePage aboutToAppear ==========');
    this.loadAllCityWeather();
  }

  onFavoritesChanged(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '========== 收藏列表已变化，刷新天气数据 ==========');
    this.loadAllCityWeather();
  }

  async loadAllCityWeather(): Promise<void> {
    if (this.isRefreshing) {
      hilog.debug(LOG_DOMAIN, LOG_TAG, '正在刷新中，跳过重复请求');
      return;
    }
    this.isRefreshing = true;

    hilog.info(LOG_DOMAIN, LOG_TAG, '========== loadAllCityWeather 开始 ==========');
    if (!this.isLoggedIn || !this.userInfo) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, '未登录，跳过加载');
      this.isRefreshing = false;
      return;
    }

    if (this.favorites.length === 0) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, '收藏列表为空，跳过加载');
      this.cityWeatherMap = {};
      this.isRefreshing = false;
      return;
    }

    for (const city of this.favorites) {
      const data: CityWeatherData = {
        weather: null,
        cityId: null,
        isLoading: true,
        error: false
      };
      this.cityWeatherMap[city] = data;
    }

    const promises: Promise<void>[] = this.favorites.map((city: string) => this.loadCityWeather(city));
    await Promise.all(promises);
    hilog.info(LOG_DOMAIN, LOG_TAG, '========== loadAllCityWeather 完成 ==========');
    this.isRefreshing = false;
  }

  async loadCityWeather(cityName: string): Promise<void> {
    hilog.info(LOG_DOMAIN, LOG_TAG, '========== 开始加载城市: %{public}s ==========', cityName);

    try {
      let weather: WeatherNow | null = null;

      const coord: string | null = getCityCoord(cityName);
      hilog.info(LOG_DOMAIN, LOG_TAG, '经纬度映射: %{public}s -> %{public}s', cityName, coord || '未找到');

      if (coord) {
        weather = await fetchWeatherNow(coord);
        hilog.info(LOG_DOMAIN, LOG_TAG, 'fetchWeatherNow 返回: %{public}s', weather ? '成功' : 'null');
      }

      if (!weather) {
        hilog.info(LOG_DOMAIN, LOG_TAG, '尝试搜索+ID方式: %{public}s', cityName);
        const results: CityInfo[] = await searchCity(cityName);
        if (results.length > 0) {
          const cityId: string = results[0].id;
          weather = await fetchWeatherById(cityId);
        }
      }

      const newData: CityWeatherData = {
        weather: weather,
        cityId: null,
        isLoading: false,
        error: !weather
      };
      this.cityWeatherMap[cityName] = newData;

      if (weather) {
        hilog.info(LOG_DOMAIN, LOG_TAG, '✅ 加载成功: %{public}s, 温度: %{public}s°C', cityName, weather.temp);
      } else {
        hilog.error(LOG_DOMAIN, LOG_TAG, '❌ 加载失败: %{public}s', cityName);
      }
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '异常: %{public}s', JSON.stringify(error));
      const errorData: CityWeatherData = {
        weather: null,
        cityId: null,
        isLoading: false,
        error: true
      };
      this.cityWeatherMap[cityName] = errorData;
    }

    hilog.info(LOG_DOMAIN, LOG_TAG, '========== 完成加载: %{public}s ==========', cityName);
  }

  async refreshData(): Promise<void> {
    hilog.info(LOG_DOMAIN, LOG_TAG, '手动刷新收藏天气');
    await this.loadAllCityWeather();
    promptAction.showToast({ message: '已刷新' });
  }

  async toggleFavorite(cityName: string): Promise<void> {
    if (!this.isLoggedIn || !this.userInfo) {
      promptAction.showToast({ message: '请先登录' });
      return;
    }

    const context = getContext(this) as common.UIAbilityContext;
    const db = DatabaseHelper.getInstance(context);

    try {
      await db.removeFavorite(this.userInfo.account, cityName);
      const updated: string[] = this.favorites.filter((c: string) => c !== cityName);
      AppStorage.setOrCreate('favorites', updated);
      promptAction.showToast({ message: `已取消收藏 ${cityName}` });
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '取消收藏失败: %{public}s', JSON.stringify(error));
      promptAction.showToast({ message: '操作失败，请重试' });
    }
  }

  selectCity(cityName: string): void {
    this.currentCity = cityName;
    const data: CityWeatherData | undefined = this.cityWeatherMap[cityName];
    if (data && data.cityId) {
      this.currentCityId = data.cityId;
    }
    this.currentTabIndex = 0;
    promptAction.showToast({ message: `切换到 ${cityName}` });
  }

  build() {
    Column() {
      Row() {
        Text('我的收藏')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .margin({ left: 20 })
          .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')

        Blank()
        // 刷新按钮
        Image(getIconResource('refresh'))
          .width(20)
          .height(20)
          .margin({ right: 20 })
          .onClick(() => {
            this.refreshData();
          })
      }
      .width('100%')
      .height(56)
      .padding({ top: 8 })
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
        color: 'rgba(0, 20, 50, 0.08)',
        offsetX: 0,
        offsetY: 4
      })

      if (!this.isLoggedIn) {
        Column() {
          Image(getIconResource('lock'))
            .width(60)
            .height(60)
            .margin({ top: 80 })
            .fillColor('#999')
          Text('请先登录查看收藏').fontSize(16).fontColor('#999').margin({ top: 20 })
          Button('去登录')
            .width(120).height(40).fontSize(16)
            .backgroundColor('#4A90D9').borderRadius(20).margin({ top: 30 })
            .onClick(() => {
              router.pushUrl({ url: 'pages/LoginPage' });
            })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(this.getBgColor()) // ✅ 使用主组件的 getBgColor
      } else if (this.favorites.length === 0) {
        Column() {
          Image(getIconResource('star'))
            .width(60)
            .height(60)
            .margin({ top: 80 })
            .fillColor('#FFD700')
          Text('暂无收藏城市').fontSize(16).fontColor('#999').margin({ top: 20 })
          Text('在首页点击 ❤️ 收藏城市').fontSize(14).fontColor('#CCC').margin({ top: 8 })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(this.getBgColor()) // ✅ 使用主组件的 getBgColor
      } else {
        List({ space: 12 }) {
          ForEach(this.favorites, (cityName: string) => {
            ListItem() {
              CityCardItem({
                cityName: cityName,
                weather: this.cityWeatherMap[cityName]?.weather || null,
                isLoading: this.cityWeatherMap[cityName]?.isLoading || false,
                error: this.cityWeatherMap[cityName]?.error || false,
                onToggleFavorite: () => { this.toggleFavorite(cityName); },
                onSelectCity: () => { this.selectCity(cityName); }
              })
            }
          }, (cityName: string) => cityName)
        }
        .width('100%')
        .height('100%')
        .padding({ left: 16, right: 16, top: 12 })
        .backgroundColor('transparent')  // ✅ 透明背景
      }
    }
    .width('100%')
    .height('100%')
    .linearGradient(
      this.themeMode === 'dark'
        ? { angle: 135, colors: [['#0F0F1A', 0.0], ['#1A1A2E', 0.5], ['#252540', 1.0]] }
        : { angle: 135, colors: [['#E8F0FE', 0.0], ['#D4E4F7', 0.4], ['#C5D9F2', 0.7], ['#B0C8E8', 1.0]] }
    )  }
}