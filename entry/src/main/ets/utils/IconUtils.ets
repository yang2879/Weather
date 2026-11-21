// utils/IconUtils.ets

// ---------- 获取天气图标资源 ----------
export function getWeatherIconResource(iconCode: string): Resource {
  const map: Record<string, Resource> = {
    // 晴
    '100': $r('app.media.ic_sunny'),
    '101': $r('app.media.ic_sunny'),
    '102': $r('app.media.ic_sunny'),
    '103': $r('app.media.ic_sunny'),
    '150': $r('app.media.ic_sunny'),
    // 多云
    '104': $r('app.media.ic_cloudy'),
    // 雨
    '300': $r('app.media.ic_rainy'),
    '301': $r('app.media.ic_rainy'),
    '302': $r('app.media.ic_rainy'),
    '303': $r('app.media.ic_rainy'),
    '304': $r('app.media.ic_rainy'),
    '305': $r('app.media.ic_rainy'),
    '306': $r('app.media.ic_rainy'),
    '307': $r('app.media.ic_rainy'),
    '308': $r('app.media.ic_rainy'),
    '309': $r('app.media.ic_rainy'),
    '310': $r('app.media.ic_rainy'),
    '311': $r('app.media.ic_rainy'),
    '312': $r('app.media.ic_rainy'),
    '313': $r('app.media.ic_rainy'),
    '314': $r('app.media.ic_rainy'),
    '315': $r('app.media.ic_rainy'),
    '316': $r('app.media.ic_rainy'),
    '317': $r('app.media.ic_rainy'),
    '318': $r('app.media.ic_rainy'),
    '399': $r('app.media.ic_rainy'),
    // 雪
    '400': $r('app.media.ic_snowy'),
    '401': $r('app.media.ic_snowy'),
    '402': $r('app.media.ic_snowy'),
    '403': $r('app.media.ic_snowy'),
    '404': $r('app.media.ic_snowy'),
    '405': $r('app.media.ic_snowy'),
    '406': $r('app.media.ic_snowy'),
    '407': $r('app.media.ic_snowy'),
    '408': $r('app.media.ic_snowy'),
    '409': $r('app.media.ic_snowy'),
    '410': $r('app.media.ic_snowy'),
    '499': $r('app.media.ic_snowy'),
    // 雾
    '500': $r('app.media.ic_foggy'),
    '501': $r('app.media.ic_foggy'),
    '502': $r('app.media.ic_foggy'),
    '503': $r('app.media.ic_foggy'),
    '504': $r('app.media.ic_foggy'),
    '507': $r('app.media.ic_foggy'),
    '508': $r('app.media.ic_foggy'),
    '509': $r('app.media.ic_foggy'),
    '510': $r('app.media.ic_foggy'),
    '511': $r('app.media.ic_foggy'),
    '512': $r('app.media.ic_foggy'),
    '513': $r('app.media.ic_foggy'),
    '514': $r('app.media.ic_foggy'),
    '515': $r('app.media.ic_foggy'),


  };
  return map[iconCode] || $r('app.media.ic_sunny');
}

// ---------- 获取通用图标资源 ----------
export function getIconResource(iconName: string): Resource {
  const map: Record<string, Resource> = {
    'rainy': $r('app.media.ic_rainy'),
    'hot': $r('app.media.ic_hot'),
    'windy': $r('app.media.ic_windy'),
    'air': $r('app.media.ic_air'),
    'loading': $r('app.media.ic_loading'),
    'write': $r('app.media.ic_write'),
    'arrow_up': $r('app.media.ic_arrow_up'),
    'arrow_down': $r('app.media.ic_arrow_down'),

    'favorite_filled': $r('app.media.ic_favorite_filled'),
    'favorite_empty': $r('app.media.ic_favorite_empty'),
    'search': $r('app.media.ic_search'),
    'calendar': $r('app.media.ic_calendar'),
    'bell': $r('app.media.ic_bell'),
    'comment': $r('app.media.ic_comment'),
    'star': $r('app.media.ic_star'),
    'lock': $r('app.media.ic_lock'),
    'profile': $r('app.media.ic_profile'),
    'order': $r('app.media.ic_order'),
    'settings': $r('app.media.ic_settings'),
    'sunscreen': $r('app.media.ic_sunscreen'),
    'umbrella': $r('app.media.ic_umbrella'),
    'humidity': $r('app.media.ic_humidity'),
    'fan': $r('app.media.ic_fan'),
    'scarf': $r('app.media.ic_scarf'),
    'thermos': $r('app.media.ic_thermos'),
    'location': $r('app.media.ic_location'),
    'close': $r('app.media.ic_close'),
    'refresh': $r('app.media.ic_refresh'),
    'placeholder': $r('app.media.ic_placeholder'),
    'arrow_right': $r('app.media.ic_arrow_right'),
    'home': $r('app.media.home_selected'),
    'favorite': $r('app.media.favorite_selected'),
    'ic_spread': $r('app.media.ic_spread'),
    'ic_shrink': $r('app.media.ic_shrink'),
    'theme': $r('app.media.ic_theme'),
    'info': $r('app.media.ic_info'),
  };
  return map[iconName] || $r('app.media.home_selected');
}