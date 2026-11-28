import { FormExtensionAbility, formBindingData, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';

const DOMAIN = 0x0000;
const TAG = 'EntryFormAbility';
const PREF_NAME = 'weather_pref';

export default class EntryFormAbility extends FormExtensionAbility {

  onAddForm(want: Want): formBindingData.FormBindingData {
    hilog.info(DOMAIN, TAG, 'onAddForm');
    let formId = want.parameters?.['ohos.extra.param.key.form_identity'] as string;

    // 添加时先给个占位，然后去读缓存
    const placeholderData: Record<string, string> = {
      'city': '打开App刷新', 'temp': '--', 'condition': '暂无数据', 'aqi': '--', 'updateTime': '--'
    };

    this.readCacheAndPush(formId);
    return formBindingData.createFormBindingData(placeholderData);
  }

  onUpdateForm(formId: string): void {
    hilog.info(DOMAIN, TAG, 'onUpdateForm');
    // 定时刷新时，去读缓存
    this.readCacheAndPush(formId);
  }

  // 核心逻辑：从 Preferences 读取主应用写下的缓存数据
  private async readCacheAndPush(formId: string): Promise<void> {
    try {
      const pref = await preferences.getPreferences(this.context, PREF_NAME);
      const cacheStr = await pref.get('cache_weather', '') as string;

      if (cacheStr) {
        // 有缓存，直接把缓存的数据推给卡片
        const cardData = JSON.parse(cacheStr) as Record<string, string>;
        this.pushUpdate(formId, cardData);
        hilog.info(DOMAIN, TAG, '✅ 从缓存成功读取并刷新卡片');
      } else {
        hilog.warn(DOMAIN, TAG, '⚠️ 没有缓存数据，等待主应用推送');
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, '读取缓存失败: %{public}s', JSON.stringify(e));
    }
  }

  private pushUpdate(formId: string, data: Record<string, string>): void {
    const bindingData = formBindingData.createFormBindingData(data);
    formProvider.updateForm(formId, bindingData)
      .then(() => { hilog.info(DOMAIN, TAG, '卡片刷新成功'); })
      .catch((err: BusinessError) => { hilog.error(DOMAIN, TAG, '卡片刷新失败'); });
  }

  onRemoveForm(formId: string): void {
    hilog.info(DOMAIN, TAG, 'onRemoveForm');
  }
}