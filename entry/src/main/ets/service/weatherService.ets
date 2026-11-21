// service/weatherService.ets
import http from '@ohos.net.http';
import { hilog } from '@kit.PerformanceAnalysisKit';

// ---------- 日志配置 ----------
const LOG_DOMAIN: number = 0x0001;
const LOG_TAG: string = 'WeatherService';

// ---------- 配置 ----------
const BASE_URL: string = 'https://n863yy7tp7.re.qweatherapi.com/v7';
const GEO_URL: string = 'https://n863yy7tp7.re.qweatherapi.com/geo/v2';
const API_KEY: string = 'cbe54079439f47259c7cbd0c25c8813c';

// ---------- 对外类型定义 ----------
export interface WeatherNow {
  temp: string;
  feelsLike: string;
  humidity: string;
  windSpeed: string;
  pressure: string;
  text: string;
  icon: string;
  windDir: string;
}

export interface DailyForecast {
  date: string;
  tempMax: string;
  tempMin: string;
  textDay: string;
  iconDay: string;
}

export interface CityInfo {
  name: string;
  id: string;
  adm1: string;
  adm2: string;
}

// ---------- API 响应内部类型 ----------
interface NowData {
  temp: string;
  feelsLike: string;
  humidity: string;
  windSpeed: string;
  pressure: string;
  text: string;
  icon: string;
  windDir: string;
}

interface NowResponse {
  code: string;
  now: NowData;
}

interface DailyData {
  fxDate: string;
  tempMax: string;
  tempMin: string;
  textDay: string;
  iconDay: string;
}

interface DailyResponse {
  code: string;
  daily: DailyData[];
}

interface LocationData {
  name: string;
  id: string;
  adm1: string;
  adm2: string;
}

interface CityResponse {
  code: string;
  location: LocationData[];
}

// ---------- 工具函数：安全 JSON 解析 ----------
function safeJsonParse<T>(jsonStr: string): T | null {
  try {
    return JSON.parse(jsonStr) as T;
  } catch (error) {
    hilog.error(LOG_DOMAIN, LOG_TAG, 'JSON 解析失败: %{public}s', JSON.stringify(error));
    return null;
  }
}

// ---------- 城市经纬度映射（降级方案） ----------
export const cityCoordMap: Record<string, string> = {
  '广州': '113.26,23.13',
  '北京': '116.40,39.90',
  '上海': '121.47,31.23',
  '深圳': '114.07,22.55',
  '杭州': '120.15,30.28',
  '成都': '104.06,30.67',
  '武汉': '114.30,30.60',
  '南京': '118.78,32.06',
  '重庆': '106.55,29.57',
  '西安': '108.94,34.34',
  '天津': '117.19,39.13',
  '苏州': '120.62,31.30',
  '长沙': '112.97,28.23',
  '郑州': '113.65,34.76',
  '东莞': '113.75,23.04',
  '青岛': '120.38,36.07',
  '沈阳': '123.43,41.80',
  '大连': '121.61,38.91',
  '厦门': '118.09,24.47',
  '昆明': '102.71,25.04',
};

export function getCityCoord(cityName: string): string | null {
  return cityCoordMap[cityName] || null;
}

// ---------- 通用请求方法 ----------
async function request<T>(url: string): Promise<T | null> {
  const httpRequest = http.createHttp();
  try {
    const response = await httpRequest.request(url, {
      method: http.RequestMethod.GET,
      connectTimeout: 10000,
      readTimeout: 10000,
    });
    if (response.responseCode === 200) {
      return safeJsonParse<T>(response.result as string);
    } else {
      hilog.error(LOG_DOMAIN, LOG_TAG, '网络请求失败，状态码: %{public}d', response.responseCode);
      return null;
    }
  } catch (error) {
    hilog.error(LOG_DOMAIN, LOG_TAG, '请求异常: %{public}s', JSON.stringify(error));
    return null;
  } finally {
    httpRequest.destroy();
  }
}

// ---------- 实时天气 ----------
export async function fetchWeatherNow(city: string): Promise<WeatherNow | null> {
  hilog.info(LOG_DOMAIN, LOG_TAG, 'fetchWeatherNow 开始，城市: %{public}s', city);
  const url = `${BASE_URL}/weather/now?location=${encodeURIComponent(city)}&key=${API_KEY}`;
  const response = await request<NowResponse>(url);
  if (response?.code === '200') {
    const now = response.now;
    hilog.info(LOG_DOMAIN, LOG_TAG, '获取实时天气成功，温度: %{public}s°C', now.temp);
    const result: WeatherNow = {
      temp: now.temp,
      feelsLike: now.feelsLike,
      humidity: now.humidity,
      windSpeed: now.windSpeed,
      pressure: now.pressure,
      text: now.text,
      icon: now.icon,
      windDir: now.windDir,
    };
    return result;
  }
  hilog.error(LOG_DOMAIN, LOG_TAG, '和风API返回错误，城市: %{public}s，错误码: %{public}s', city, response?.code || 'unknown');
  return null;
}

// ---------- 7天预报 ----------
export async function fetchDailyForecast(city: string): Promise<DailyForecast[] | null> {
  hilog.info(LOG_DOMAIN, LOG_TAG, 'fetchDailyForecast 开始，城市: %{public}s', city);
  const url = `${BASE_URL}/weather/7d?location=${encodeURIComponent(city)}&key=${API_KEY}`;
  const response = await request<DailyResponse>(url);
  if (response?.code === '200') {
    hilog.info(LOG_DOMAIN, LOG_TAG, '获取7天预报成功，城市: %{public}s', city);
    const result: DailyForecast[] = response.daily.map((day: DailyData) => {
      const item: DailyForecast = {
        date: day.fxDate,
        tempMax: day.tempMax,
        tempMin: day.tempMin,
        textDay: day.textDay,
        iconDay: day.iconDay,
      };
      return item;
    });
    return result;
  }
  hilog.error(LOG_DOMAIN, LOG_TAG, '和风API返回错误(预报)，城市: %{public}s，错误码: %{public}s', city, response?.code || 'unknown');
  return null;
}

// ---------- 城市搜索 ----------
export async function searchCity(keyword: string): Promise<CityInfo[]> {
  hilog.info(LOG_DOMAIN, LOG_TAG, 'searchCity 开始，关键词: %{public}s', keyword);
  const url = `${GEO_URL}/city/lookup?location=${encodeURIComponent(keyword)}&key=${API_KEY}`;
  const response = await request<CityResponse>(url);
  if (response?.code === '200' && response.location) {
    hilog.info(LOG_DOMAIN, LOG_TAG, '城市搜索成功，关键词: %{public}s，找到 %{public}d 个结果', keyword, response.location.length);
    const result: CityInfo[] = response.location.map((loc: LocationData) => {
      const item: CityInfo = {
        name: loc.name,
        id: loc.id,
        adm1: loc.adm1,
        adm2: loc.adm2,
      };
      return item;
    });
    return result;
  }
  hilog.error(LOG_DOMAIN, LOG_TAG, '城市搜索API返回错误，关键词: %{public}s，错误码: %{public}s', keyword, response?.code || 'unknown');
  return [];
}

// ---------- 根据城市ID获取天气 ----------
export async function fetchWeatherById(cityId: string): Promise<WeatherNow | null> {
  hilog.info(LOG_DOMAIN, LOG_TAG, 'fetchWeatherById 开始，城市ID: %{public}s', cityId);
  const url = `${BASE_URL}/weather/now?location=${cityId}&key=${API_KEY}`;
  const response = await request<NowResponse>(url);
  if (response?.code === '200') {
    const now = response.now;
    hilog.info(LOG_DOMAIN, LOG_TAG, '根据ID获取天气成功，温度: %{public}s°C', now.temp);
    const result: WeatherNow = {
      temp: now.temp,
      feelsLike: now.feelsLike,
      humidity: now.humidity,
      windSpeed: now.windSpeed,
      pressure: now.pressure,
      text: now.text,
      icon: now.icon,
      windDir: now.windDir,
    };
    return result;
  }
  hilog.error(LOG_DOMAIN, LOG_TAG, '和风API返回错误(ID)，城市ID: %{public}s，错误码: %{public}s', cityId, response?.code || 'unknown');
  return null;
}