// components/HomePage.ets
import { formProvider, formBindingData } from '@kit.FormKit';
import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import promptAction from '@ohos.promptAction';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { preferences } from '@kit.ArkData';
import DatabaseHelper, { UserInfo, CommentData } from '../database/DatabaseHelper';
import {
  fetchWeatherById,
  fetchDailyForecast,
  searchCity,
  DailyForecast,
  CityInfo,
  getCityCoord,
  fetchWeatherNow,
  WeatherNow
} from '../service/weatherService';
import { getWeatherIconResource, getIconResource } from '../utils/IconUtils';

const LOG_DOMAIN: number = 0x0001;
const LOG_TAG: string = 'HomePage';

const ALERT_TYPES: string[] = ['暴雨预警', '高温预警', '大风预警', '空气质量预警'];
const ALERT_ICON_NAMES: string[] = ['rainy', 'hot', 'windy', 'air'];

@Component
export struct HomePage {
  @StorageProp('isLoggedIn') isLoggedIn: boolean = false;
  @StorageProp('userInfo') userInfo: UserInfo | null = null;
  @StorageLink('currentCity') currentCity: string = '广州';
  @StorageLink('currentCityId') currentCityId: string = '';

  @StorageProp('themeMode') themeMode: string = 'light';

  private getBgColor(): string {
    return this.themeMode === 'dark' ? '#ff3475cf' : '#F5F5F5';
  }

  private getCardBgColor(): string {
    return this.themeMode === 'dark' ? '#2D2D44' : '#FFFFFF';
  }

  private getWeatherBgColor(): string {
    return this.themeMode === 'dark' ? '#ff64aefd' : '#E8F5E9';
  }

  private getHeaderBgColor(): string {
    return this.themeMode === 'dark' ? '#ff3374cd' : '#F5F5F5';
  }

  private getTextColor(): string {
    return this.themeMode === 'dark' ? '#FFFFFF' : '#333333';
  }

  private getSubTextColor(): string {
    return this.themeMode === 'dark' ? '#AAAAAA' : '#666666';
  }

  // 天气数据
  @State temperature: string = '--°C';
  @State weatherDesc: string = '加载中...';
  @State weatherIconCode: string = '100';
  @State humidity: string = '--%';
  @State windSpeed: string = '-- km/h';
  @State pressure: string = '-- hPa';
  @State isLoading: boolean = false;
  @State refreshFlag: boolean = false;

  // 收藏状态
  @State isFavorited: boolean = false;

  // 7天预报
  @State forecast: DailyForecast[] = [];
  @State isForecastLoading: boolean = false;
  @State isForecastExpanded: boolean = false;

  // 评论
  @State comments: CommentData[] = [];
  @State commentInput: string = '';
  @State isSubmitting: boolean = false;

  // 订阅相关
  @State subscribedTypes: string[] = [];
  @State showDialog: boolean = false;
  @State selected: boolean[] = [false, false, false, false];

  // 搜索相关
  @State isSearching: boolean = false;
  @State searchKeyword: string = '';
  @State searchResults: CityInfo[] = [];

  aboutToAppear(): void {
    if (!this.currentCityId) {
      this.initDefaultCityId();
    }
    this.loadWeather();
    this.loadSubscriptionStatus();
    this.loadForecast();
    this.loadComments();
  }

  // ---------- 初始化默认城市ID ----------
  async initDefaultCityId(): Promise<void> {
    try {
      const results: CityInfo[] = await searchCity('广州');
      if (results.length > 0) {
        this.currentCityId = results[0].id;
        hilog.info(LOG_DOMAIN, LOG_TAG, '默认城市ID初始化成功: %{public}s', this.currentCityId);
      }
    } catch (error) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, '默认城市ID获取失败，将使用经纬度降级');
    }
  }

  // ---------- 加载天气数据 ----------
  async loadWeather(): Promise<void> {
    if (!this.currentCity) {
      return;
    }
    this.isLoading = true;
    hilog.info(LOG_DOMAIN, LOG_TAG, '开始加载天气数据，城市: %{public}s', this.currentCity);

    try {
      let weather: WeatherNow | null = null;

      if (this.currentCityId) {
        weather = await fetchWeatherById(this.currentCityId);
        if (weather) {
          hilog.info(LOG_DOMAIN, LOG_TAG, '通过ID获取天气成功');
        }
      }

      if (!weather) {
        const coord: string | null = getCityCoord(this.currentCity);
        if (coord) {
          weather = await fetchWeatherNow(coord);
          if (weather) {
            hilog.info(LOG_DOMAIN, LOG_TAG, '通过经纬度获取天气成功');
          }
        }
      }

      if (weather) {
        hilog.info(LOG_DOMAIN, LOG_TAG, '✅ now 对象: %{public}s', JSON.stringify(weather));
        this.temperature = `${weather.temp}°C`;
        this.weatherDesc = weather.text;
        this.weatherIconCode = weather.icon;
        this.humidity = `${weather.humidity}%`;
        this.windSpeed = `${weather.windSpeed} km/h`;
        this.pressure = `${weather.pressure} hPa`;
        hilog.info(LOG_DOMAIN, LOG_TAG, '✅ 赋值后: 温度=%{public}s, 湿度=%{public}s, 风速=%{public}s, 气压=%{public}s',
          this.temperature, this.humidity, this.windSpeed, this.pressure);
        await this.checkFavoriteStatus();
        this.refreshFlag = !this.refreshFlag;

        // 👇 ✅ 核心新增：主动推送给卡片，并写入本地缓存
        this.syncDataToCardAndCache(weather);
      } else {
        this.temperature = '--°C';
        this.weatherDesc = '获取失败';
      }
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '加载天气异常: %{public}s', JSON.stringify(error));
      this.temperature = '--°C';
      this.weatherDesc = '加载失败';
    } finally {
      this.isLoading = false;
    }
  }

  // 将数据同步给桌面卡片并缓存到本地
  async syncDataToCardAndCache(weather: WeatherNow): Promise<void> {
    const now = new Date();
    const timeStr = `${now.getHours().toString().padStart(2, '0')}:${now.getMinutes().toString().padStart(2, '0')}`;

    const cardData: Record<string, string> = {
      'city': this.currentCity,
      'temp': weather.temp,
      'condition': weather.text,
      'aqi': `湿度 ${weather.humidity}%`,
      'updateTime': timeStr
    };

    // 1. 写入 Preferences 缓存，供卡片下次自己刷新时秒开使用
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const pref = await preferences.getPreferences(context, 'weather_pref');
      await pref.put('cache_weather', JSON.stringify(cardData));
      await pref.flush();
    } catch (e) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '写入卡片缓存失败');
    }

    // 2. ✅ 核心修改：从 Preferences 读取已保存的 formId 列表，进行推送
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const pref = await preferences.getPreferences(context, 'weather_pref');
      const idsStr = await pref.get('form_ids', '[]') as string;
      const formIds: string[] = JSON.parse(idsStr);

      if (formIds.length > 0) {
        const bindingData = formBindingData.createFormBindingData(cardData);
        for (const formId of formIds) {
          await formProvider.updateForm(formId, bindingData);
        }
        hilog.info(LOG_DOMAIN, LOG_TAG, '✅ 已向 %{public}d 个卡片推送数据', formIds.length);
      } else {
        hilog.info(LOG_DOMAIN, LOG_TAG, '当前没有已添加的卡片');
      }
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '推送到卡片失败: %{public}s', JSON.stringify(error));
    }
  }

  // ---------- 格式化日期显示 ----------
  formatDateDisplay(dateStr: string): string {
    try {
      let date: Date;
      if (dateStr.includes('-')) {
        const parts = dateStr.split('-');
        date = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
      } else {
        const parts = dateStr.split('/');
        const now = new Date();
        date = new Date(now.getFullYear(), Number(parts[0]) - 1, Number(parts[1]));
      }

      const month = String(date.getMonth() + 1).padStart(2, '0');
      const day = String(date.getDate()).padStart(2, '0');
      const weekdays = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
      const weekday = weekdays[date.getDay()];

      return `${month}/${day} ${weekday}`;
    } catch (error) {
      return dateStr;
    }
  }

  // ---------- 检查收藏状态 ----------
  async checkFavoriteStatus(): Promise<void> {
    if (!this.isLoggedIn || !this.userInfo) {
      this.isFavorited = false;
      return;
    }
    const context = getContext(this) as common.UIAbilityContext;
    const db = DatabaseHelper.getInstance(context);
    try {
      const exists: boolean = await db.isFavorite(this.userInfo.account, this.currentCity);
      this.isFavorited = exists;
      hilog.debug(LOG_DOMAIN, LOG_TAG, '收藏状态: %{public}s -> %{public}s', this.currentCity, exists ? '已收藏' : '未收藏');
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '检查收藏状态失败: %{public}s', JSON.stringify(error));
    }
  }

  // ---------- 切换收藏 ----------
  async toggleFavorite(): Promise<void> {
    if (!this.isLoggedIn || !this.userInfo) {
      promptAction.showToast({ message: '请先登录' });
      router.pushUrl({ url: 'pages/LoginPage' });
      return;
    }
    const context = getContext(this) as common.UIAbilityContext;
    const db = DatabaseHelper.getInstance(context);
    try {
      if (this.isFavorited) {
        await db.removeFavorite(this.userInfo.account, this.currentCity);
        this.isFavorited = false;
        promptAction.showToast({ message: `已取消收藏 ${this.currentCity}` });
      } else {
        await db.addFavorite(this.userInfo.account, this.currentCity);
        this.isFavorited = true;
        promptAction.showToast({ message: `已收藏 ${this.currentCity}` });
      }
      const favorites: string[] = await db.getFavorites(this.userInfo.account);
      AppStorage.setOrCreate('favorites', favorites);
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '切换收藏失败: %{public}s', JSON.stringify(error));
      promptAction.showToast({ message: '操作失败，请重试' });
    }
  }

  // ---------- 加载7天预报 ----------
  async loadForecast(): Promise<void> {
    if (!this.currentCity) {
      return;
    }
    this.isForecastLoading = true;
    hilog.info(LOG_DOMAIN, LOG_TAG, '开始加载7天预报: %{public}s', this.currentCity);

    try {
      let forecast: DailyForecast[] | null = null;
      if (this.currentCityId) {
        forecast = await fetchDailyForecast(this.currentCityId);
      }
      if (!forecast) {
        const coord: string | null = getCityCoord(this.currentCity);
        if (coord) {
          forecast = await fetchDailyForecast(coord);
        }
      }
      if (forecast && forecast.length > 0) {
        this.forecast = forecast;
        hilog.info(LOG_DOMAIN, LOG_TAG, '预报加载成功: %{public}d天', forecast.length);
      } else {
        this.forecast = this.getMockForecast();
        hilog.warn(LOG_DOMAIN, LOG_TAG, '预报获取失败，使用模拟数据');
      }
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '预报加载异常: %{public}s', JSON.stringify(error));
      this.forecast = this.getMockForecast();
    } finally {
      this.isForecastLoading = false;
    }
  }

  // 模拟预报数据
  getMockForecast(): DailyForecast[] {
    const now: Date = new Date();
    const iconCodes: string[] = ['100', '104', '300', '305', '100', '104', '104'];
    const texts: string[] = ['晴', '多云', '小雨', '阴', '晴', '多云', '阴'];
    const result: DailyForecast[] = [];
    for (let i: number = 0; i < 7; i++) {
      const d: Date = new Date(now);
      d.setDate(d.getDate() + i);
      const item: DailyForecast = {
        date: `${d.getMonth() + 1}/${d.getDate()}`,
        tempMax: `${Math.floor(Math.random() * 8) + 25}`,
        tempMin: `${Math.floor(Math.random() * 8) + 18}`,
        textDay: texts[i % texts.length],
        iconDay: iconCodes[i % iconCodes.length]
      };
      result.push(item);
    }
    return result;
  }

  // ---------- 加载评论 ----------
  async loadComments(retryCount: number = 0): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const db = DatabaseHelper.getInstance(context);

      if (!db.isReady()) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, '数据库未就绪，等待中... 重试次数: %{public}d', retryCount);
        if (retryCount < 10) {
          await this.delay(150);
          return this.loadComments(retryCount + 1);
        } else {
          hilog.error(LOG_DOMAIN, LOG_TAG, '数据库初始化超时，跳过加载评论');
          this.comments = [];
          return;
        }
      }

      const list: CommentData[] = await db.getComments(this.currentCity);
      this.comments = list;
      hilog.info(LOG_DOMAIN, LOG_TAG, '评论加载成功: %{public}d条', this.comments.length);
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '评论加载异常: %{public}s', JSON.stringify(error));
      this.comments = [];
    }
  }

  // ✅ 辅助方法：延迟
  delay(ms: number): Promise<void> {
    return new Promise(resolve => setTimeout(resolve, ms));
  }

  // ---------- 发表评论 ----------
  async submitComment(): Promise<void> {
    if (!this.isLoggedIn || !this.userInfo) {
      promptAction.showToast({ message: '请先登录再评论' });
      router.pushUrl({ url: 'pages/LoginPage' });
      return;
    }
    const content: string = this.commentInput.trim();
    if (!content) {
      promptAction.showToast({ message: '请输入评论内容' });
      return;
    }

    this.isSubmitting = true;
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const db = DatabaseHelper.getInstance(context);
      await db.addComment(
        this.currentCity,
        this.userInfo.account,
        this.userInfo.nickname || this.userInfo.account,
        content
      );
      this.commentInput = '';
      await this.loadComments();
      promptAction.showToast({ message: '评论成功 ✅' });
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '评论失败: %{public}s', JSON.stringify(error));
      promptAction.showToast({ message: '评论失败，请重试' });
    } finally {
      this.isSubmitting = false;
    }
  }

  // ---------- 搜索城市 ----------
  async performSearch(): Promise<void> {
    const keyword: string = this.searchKeyword.trim();
    if (!keyword) {
      this.searchResults = [];
      return;
    }
    hilog.info(LOG_DOMAIN, LOG_TAG, '搜索关键词: %{public}s', keyword);
    try {
      const results: CityInfo[] = await searchCity(keyword);
      this.searchResults = results;
      if (results.length === 0) {
        promptAction.showToast({ message: '未找到相关城市' });
      }
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '搜索异常: %{public}s', JSON.stringify(error));
      promptAction.showToast({ message: '搜索失败，请重试' });
    }
  }

  // ---------- 选择城市 ----------
  selectCity(city: CityInfo): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '选择城市: %{public}s, ID: %{public}s', city.name, city.id);
    this.currentCity = city.name;
    this.currentCityId = city.id;
    this.isSearching = false;
    this.searchKeyword = '';
    this.searchResults = [];

    // ✅ 核心新增：将新城市同步到 Preferences，供桌面卡片读取
    const context = getContext(this) as common.UIAbilityContext;
    preferences.getPreferences(context, 'weather_pref').then((pref) => {
      pref.put('last_city', city.name).then(() => {
        pref.flush(); // 必须 flush 才能真正写入磁盘
        hilog.info(LOG_DOMAIN, LOG_TAG, '✅ 已将城市同步到桌面卡片: %{public}s', city.name);
      });
    }).catch((err: Error) => {
      hilog.error(LOG_DOMAIN, LOG_TAG, '同步城市到卡片失败: %{public}s', JSON.stringify(err));
    });

    this.loadWeather();
    this.loadSubscriptionStatus();
    this.loadForecast();
    this.loadComments();
    promptAction.showToast({ message: `切换到 ${city.name}` });
  }

  // ---------- 打开搜索 ----------
  openSearch(): void {
    this.isSearching = true;
    this.searchKeyword = '';
    this.searchResults = [];
  }

  // ---------- 关闭搜索 ----------
  closeSearch(): void {
    this.isSearching = false;
    this.searchKeyword = '';
    this.searchResults = [];
  }

  // ---------- 加载订阅状态 ----------
  async loadSubscriptionStatus(): Promise<void> {
    if (!this.isLoggedIn || !this.userInfo) {
      this.subscribedTypes = [];
      return;
    }
    const context = getContext(this) as common.UIAbilityContext;
    const db = DatabaseHelper.getInstance(context);
    try {
      const types: string[] = await db.getSubscriptionsByCity(this.userInfo.account, this.currentCity);
      this.subscribedTypes = types;
      hilog.debug(LOG_DOMAIN, LOG_TAG, '订阅状态加载成功，订阅数: %{public}d', types.length);
    } catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '加载订阅状态失败: %{public}s', JSON.stringify(error));
    }
  }

  // ---------- 打开订阅弹窗 ----------
  openDialog(): void {
    this.selected = ALERT_TYPES.map((t: string) => this.subscribedTypes.includes(t));
    this.showDialog = true;
  }

  // ---------- 确认订阅 ----------
  async confirmSubscribe(): Promise<void> {
    if (!this.isLoggedIn || !this.userInfo) {
      promptAction.showToast({ message: '请先登录' });
      return;
    }
    const context = getContext(this) as common.UIAbilityContext;
    const db = DatabaseHelper.getInstance(context);
    try {
      await db.cancelSubscriptionByCity(this.userInfo.account, this.currentCity);
      const toAdd: string[] = [];
      this.selected.forEach((checked: boolean, index: number) => {
        if (checked) {
          toAdd.push(ALERT_TYPES[index]);
        }
      });
      for (const type of toAdd) {
        await db.addSubscription(this.userInfo.account, this.currentCity, type);
        hilog.info(LOG_DOMAIN, LOG_TAG, '添加订阅: %{public}s - %{public}s', this.currentCity, type);
      }
      this.subscribedTypes = toAdd;
      this.showDialog = false;

      const verify = await db.getSubscriptions(this.userInfo.account);
      hilog.info(LOG_DOMAIN, LOG_TAG, '订阅验证: 共 %{public}d 条', verify.length);

      hilog.info(LOG_DOMAIN, LOG_TAG, '订阅更新成功，订阅数: %{public}d', toAdd.length);
      promptAction.showToast({ message: `✅ 已订阅 ${toAdd.length} 种提醒` });
    }catch (error) {
      hilog.error(LOG_DOMAIN, LOG_TAG, '订阅失败: %{public}s', JSON.stringify(error));
      promptAction.showToast({ message: '订阅失败，请重试' });
    }
  }

  // ---------- 切换选中 ----------
  toggleSelect(index: number): void {
    this.selected[index] = !this.selected[index];
  }

  // ---------- UI 构建 ----------
  build() {
    Column() {
      // 顶部：城市名 + 收藏 + 搜索
      Row() {
        Text(this.currentCity)
          .fontSize(22)
          .fontWeight(FontWeight.Medium)
          .margin({ left: 20 })
          .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')

        Blank()
        // ✅ 收藏按钮 - 使用图片
        Image(this.isFavorited ? getIconResource('favorite_filled') : getIconResource('favorite_empty'))
          .width(28)
          .height(28)
          .margin({ right: 12 })
          .onClick(() => { this.toggleFavorite(); })
        // ✅ 搜索按钮 - 使用图片
        Image(getIconResource('search'))
          .width(24)
          .height(24)
          .margin({ right: 20 })
          .onClick(() => { this.openSearch(); })
      }
      .width('100%')
      .height(40)
      .margin({ top: 12 })
      .backgroundColor('transparent')

      // 天气显示区域
      Column() {
        if (this.isLoading) {
          Text('加载中...').fontSize(48).fontWeight(FontWeight.Bold).margin({ top: 10 })
        } else {
          Text(this.temperature).fontSize(48).fontWeight(FontWeight.Bold).margin({ top: 10 })
            .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')

        }
        // ✅ 天气图标 - 使用图片
        Image(getWeatherIconResource(this.weatherIconCode))
          .width(60)
          .height(60)
          .margin({ top: 10 })
        Text(this.weatherDesc).fontSize(18).fontColor('#888').margin({ top: 6 })
          .fontColor(this.themeMode === 'dark' ? '#D0D0E0' : '#2A4A6A')


        Row() {
          Column() {
            Text('湿度').fontSize(14).fontColor('#888')
            Text(this.humidity).fontSize(18).fontWeight(FontWeight.Medium).margin({ top: 4 })
              .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')

          }
          Column() {
            Text('风速').fontSize(14).fontColor('#888')
            Text(this.windSpeed).fontSize(18).fontWeight(FontWeight.Medium).margin({ top: 4 })
              .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')

          }
          Column() {
            Text('气压').fontSize(14).fontColor('#888')
            Text(this.pressure).fontSize(18).fontWeight(FontWeight.Medium).margin({ top: 4 })
              .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')

          }
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceAround)
        .margin({ top: 16 })
      }
      .width('100%')
      .padding({ top: 10, bottom: 16 })
      .onClick(() => {
        this.loadWeather();
        this.loadForecast();
        this.loadComments();
        promptAction.showToast({ message: '刷新中...' });
      })
      // ✅ 毛玻璃样式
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
      // 订阅区域
      if (this.isLoggedIn) {
        Row() {
          if (this.subscribedTypes.length > 0) {
            Row() {
              // ✅ 订阅图标 - 使用图片
              Image(getIconResource('bell'))
                .width(18)
                .height(18)
                .margin({ right: 8 })
              Text(`已订阅 ${this.subscribedTypes.length} 种提醒`)
                .fontSize(14)
                .fontColor('#4CAF50')
              Blank()
              Text('修改').fontSize(14).fontColor('#4A90D9')
                .onClick(() => { this.openDialog(); })
            }
            .width('90%')
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
            .backgroundColor('transparent')
            .borderRadius(20)
            .onClick(() => { this.openDialog(); })
          } else {
            Row() {
              Image(getIconResource('bell'))
                .width(18)
                .height(18)
                .margin({ right: 8 })
              Text('订阅天气提醒')
                .fontSize(16)
                .fontColor('#FFFFFF')
            }
            .width('60%')
            .height(40)
            .backgroundColor('#4A90D9')
            .borderRadius(20)
            .justifyContent(FlexAlign.Center)
            .onClick(() => { this.openDialog(); })
          }
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .margin({ top: 12 })
      } else {
        Row() {
          Image(getIconResource('bell'))
            .width(16)
            .height(16)
            .margin({ right: 6 })
          Text('登录后可订阅天气提醒')
            .fontSize(14)
            .fontColor('#999')
        }
        .margin({ top: 12 })
        .onClick(() => { router.pushUrl({ url: 'pages/LoginPage' }); })
      }

      // 滚动内容
      Scroll() {
        Column({ space: 16 }) {
          this.ForecastCard()
          this.CommentCard()
        }
        .padding({ left: 16, right: 16, bottom: 20 })
        .margin({ top: 12 })
      }
      .layoutWeight(1)
      .backgroundColor('transparent')

      // 搜索覆盖层
      if (this.isSearching) {
        this.SearchOverlay()
      }
      // 订阅弹窗
      if (this.showDialog) {
        this.SubscribeDialog()
      }
    }
    .width('100%')
    .height('100%')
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

  // ---------- 7天预报卡片 ----------
  @Builder
  ForecastCard() {
    Column() {
      Row() {
        Row() {
          Image(getIconResource('calendar'))
            .width(22)
            .height(22)
            .margin({ right: 8 })
          Text('7天预报')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')

        }
        Blank()
        if (this.isForecastLoading) {
          Text('加载中...').fontSize(14).fontColor('#999')
        } else {
          Row() {
            Text(`${this.forecast.length}天`)
              .fontSize(14)
              .fontColor('#999')
            Image(this.isForecastExpanded ? getIconResource('ic_shrink') : getIconResource('ic_spread'))
              .width(16)
              .height(16)
              .margin({ left: 8 })
          }
          .onClick(() => {
            this.isForecastExpanded = !this.isForecastExpanded;
          })
        }
      }
      .width('100%')
      .padding({ bottom: 12 })

      if (this.isForecastLoading) {
        Column() {
          Image(getIconResource('loading'))
            .width(32)
            .height(32)
          Text('加载中...').fontSize(14).fontColor('#999').margin({ top: 4 })
        }
        .width('100%')
        .height(200)
        .justifyContent(FlexAlign.Center)
      } else {
        Column({ space: 6 }) {
          ForEach(this.forecast, (day: DailyForecast, index: number) => {
            if (index === 0 || this.isForecastExpanded) {
              Row() {
                Text(index === 0 ? '今天' : this.formatDateDisplay(day.date))
                  .fontSize(15)
                  .width(50)
                Image(getWeatherIconResource(day.iconDay || '100'))
                  .width(28)
                  .height(28)
                  .margin({ left: 8 })
                  .width(40)
                Text(day.textDay || '晴')
                  .fontSize(14)
                  .fontColor('#666')
                  .layoutWeight(1)
                  .margin({ left: 8 })
                Text(`${day.tempMin}°`)
                  .fontSize(14)
                  .fontColor('#999')
                Text(' ~ ')
                  .fontSize(14)
                  .fontColor('#999')
                Text(`${day.tempMax}°`)
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#FF6B35')
              }
              .width('100%')
              .padding({ left: 12, right: 12, top: 10, bottom: 10 })
              .backgroundColor(index % 2 === 0 ? '#FAFAFA' : '#FFFFFF')
              .borderRadius(8)
            }
          }, (day: DailyForecast, index: number) => `${index}`)
        }
        .width('100%')
        .padding({ top: 4 })
      }
    }
    .width('100%')
    .padding(16)
    .borderRadius(12)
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
  }

  // ---------- 评论区卡片 ----------
  @Builder
  CommentCard() {
    Column() {
      Row() {
        Row() {
          Image(getIconResource('comment'))
            .width(22)
            .height(22)
            .margin({ right: 8 })
          Text('评论区')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.themeMode === 'dark' ? '#FFFFFF' : '#1A2A4A')

        }
        Blank()
        Text(`${this.comments.length}条`)
          .fontSize(14)
          .fontColor('#999')
      }
      .width('100%')
      .padding({ bottom: 12 })

      if (this.comments.length === 0) {
        Column() {
          Image(getIconResource('write'))
            .width(36)
            .height(36)
            .margin({ top: 16 })
          Text('暂无评论，快来发表第一条吧！')
            .fontSize(14)
            .fontColor('#999')
            .margin({ top: 6, bottom: 16 })
        }
        .width('100%')
      } else {
        List({ space: 8 }) {
          ForEach(this.comments, (comment: CommentData) => {
            ListItem() {
              Column({ space: 2 }) {
                Row() {
                  Text(comment.userNickname)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#4A90D9')
                  Text(` · ${this.currentCity}`)
                    .fontSize(13)
                    .fontColor('#999')
                  Blank()
                  Text(comment.createTime)
                    .fontSize(12)
                    .fontColor('#CCC')
                }
                .width('100%')
                Text(comment.content)
                  .fontSize(15)
                  .fontColor('#333')
                  .width('100%')
                  .padding({ top: 2 })
              }
              .width('100%')
              .padding({ left: 12, right: 12, top: 10, bottom: 10 })
              .backgroundColor('#FAFAFA')
              .borderRadius(8)
            }
          }, (comment: CommentData) => `${comment.id}`)
        }
        .width('100%')
        .height(180)
      }

      Divider().margin({ top: 8, bottom: 8 })

      if (this.isLoggedIn) {
        Row() {
          TextInput({
            placeholder: '说点什么...',
            text: this.commentInput
          })
            .width('72%')
            .height(38)
            .backgroundColor('#F5F5F5')
            .borderRadius(20)
            .padding({ left: 16 })
            .onChange((value: string) => {
              this.commentInput = value;
            })
            .onSubmit(() => {
              this.submitComment();
            })
          Button(this.isSubmitting ? '发送中' : '发送')
            .width('27%')
            .height(38)
            .fontSize(14)
            .backgroundColor('#4A90D9')
            .borderRadius(20)
            .enabled(!this.isSubmitting)
            .onClick(() => {
              this.submitComment();
            })
        }
        .width('100%')
        .margin({ top: 4 })
      } else {
        Row() {
          Text('登录后可发表评论')
            .fontSize(14)
            .fontColor('#999')
            .width('100%')
            .textAlign(TextAlign.Center)
            .padding({ top: 10, bottom: 10 })
        }
        .width('100%')
        .backgroundColor('#F5F5F5')
        .borderRadius(20)
        .onClick(() => {
          router.pushUrl({ url: 'pages/LoginPage' });
        })
      }
    }
    .width('100%')
    .padding(16)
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
  }

  // ---------- 搜索覆盖层 ----------
  @Builder
  SearchOverlay() {
    Column() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0,0,0,0.5)')
        .onClick(() => { this.closeSearch(); })

      Column() {
        Row() {
          TextInput({ placeholder: '输入城市名', text: this.searchKeyword })
            .width('80%')
            .height(40)
            .backgroundColor('#F5F5F5')
            .borderRadius(20)
            .padding({ left: 16 })
            .onChange((value: string) => {
              this.searchKeyword = value;
            })
            .onSubmit(() => {
              this.performSearch();
            })
          Button('搜索')
            .width('24%')
            .height(40)
            .fontSize(16)
            .backgroundColor('#4A90D9')
            .borderRadius(20)
            .onClick(() => { this.performSearch(); })
        }
        .width('90%')
        .margin({ top: 20 })

        if (this.searchResults.length > 0) {
          List({ space: 8 }) {
            ForEach(this.searchResults, (item: CityInfo) => {
              ListItem() {
                Row() {
                  Column({ space: 4 }) {
                    Text(item.name).fontSize(18).fontWeight(FontWeight.Medium)
                    Text(`${item.adm1} · ${item.adm2}`).fontSize(14).fontColor('#888')
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                  Text('选择 →').fontSize(14).fontColor('#4A90D9')
                }
                .width('100%')
                .padding(12)
                .backgroundColor('#FFFFFF')
                .borderRadius(12)
                .onClick(() => { this.selectCity(item); })
              }
            })
          }
          .width('90%')
          .height('60%')
          .margin({ top: 12 })
        } else if (this.searchKeyword.length > 0 && this.searchResults.length === 0) {
          Text('未找到相关城市')
            .fontSize(16)
            .fontColor('#999')
            .margin({ top: 30 })
        }

        Blank()
        Button('取消')
          .width('90%')
          .height(40)
          .backgroundColor('#E0E0E0')
          .fontColor('#666')
          .borderRadius(22)
          .margin({ bottom: 20 })
          .onClick(() => { this.closeSearch(); })
      }
      .width('100%')
      .height('80%')
      .backgroundColor('#FFFFFF')
      .borderRadius({ topLeft: 20, topRight: 20 })
      .position({ x: 0, y: '20%' })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .position({ x: 0, y: 0 })
  }

  // ---------- 订阅弹窗 ----------
  @Builder
  SubscribeDialog() {
    Column() {
      Column()
        .width('100%').height('100%')
        .backgroundColor('rgba(0,0,0,0.4)')
        .onClick(() => { this.showDialog = false; })

      Column() {
        Text('选择提醒类型（可多选）')
          .fontSize(20).fontWeight(FontWeight.Bold).margin({ bottom: 16 })

        Column({ space: 8 }) {
          ForEach(ALERT_TYPES, (type: string, index: number) => {
            Row() {
              Image(getIconResource(ALERT_ICON_NAMES[index]))
                .width(24)
                .height(24)
                .margin({ right: 12 })
              Text(type).fontSize(16).layoutWeight(1)
              Text(this.selected[index] ? '✅' : '⬜').fontSize(22)
                .onClick(() => { this.toggleSelect(index); })
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .backgroundColor(this.selected[index] ? '#E3F2FD' : '#F5F5F5')
            .borderRadius(8)
            .onClick(() => { this.toggleSelect(index); })
          })
        }
        .width('100%')

        Row({ space: 12 }) {
          Button('取消')
            .width('45%').height(40)
            .backgroundColor('#E0E0E0').fontColor('#666')
            .borderRadius(20)
            .onClick(() => { this.showDialog = false; })
          Button('确认订阅')
            .width('45%').height(40)
            .backgroundColor('#4A90D9').fontColor('#FFFFFF')
            .borderRadius(20)
            .onClick(() => { this.confirmSubscribe(); })
        }
        .width('100%')
        .margin({ top: 16 })
      }
      .width('80%')
      .padding(20)
      .backgroundColor('#FFFFFF')
      .borderRadius(16)
      .position({ x: '10%', y: '30%' })
    }
    .width('100%')
    .height('100%')
    .position({ x: 0, y: 0 })
  }
}