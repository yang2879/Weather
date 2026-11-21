// pages/LoginPage.ets
import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import promptAction from '@ohos.promptAction';
import preferences from '@ohos.data.preferences';
import DatabaseHelper, { UserInfo } from '../database/DatabaseHelper';

@Entry
@Component
struct LoginPage {
  @State account: string = '';
  @State password: string = '';

  async handleLogin() {
    if (!this.account.trim() || !this.password.trim()) {
      promptAction.showToast({ message: '请输入账号和密码' });
      return;
    }

    // ✅ 1. 先获取 DatabaseHelper 实例
    const context = getContext(this) as common.UIAbilityContext;
    const db = DatabaseHelper.getInstance(context);

    try {
      const user = await db.login(this.account.trim(), this.password.trim());
      if (user) {
        // 2. 存入 AppStorage
        AppStorage.setOrCreate('isLoggedIn', true);
        AppStorage.setOrCreate('userInfo', user);

        // 3. 存入 Preferences（持久化）
        const prefs = await preferences.getPreferences(context, 'user_prefs');
        await prefs.put('isLoggedIn', true);
        await prefs.put('userInfo', JSON.stringify(user));
        await prefs.flush();

        // 4. 加载收藏列表
        // ✅ 注意：getFavorites 返回的是 string[]，不是 string
        const favorites = await db.getFavorites(user.account);
        AppStorage.setOrCreate('favorites', favorites);

        // 5. 提示并跳转首页
        promptAction.showToast({ message: `欢迎回来，${user.nickname}` });
        router.back();
      } else {
        promptAction.showToast({ message: '账号或密码错误' });
      }
    } catch (error) {
      console.error('登录异常：', error);
      promptAction.showToast({ message: '登录失败，请重试' });
    }
  }

  build() {
    Column() {
      Text('登录')
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .margin({ top: 60 })

      TextInput({ placeholder: '请输入账号' })
        .width('80%')
        .margin({ top: 30 })
        .onChange((value: string) => { this.account = value; })

      TextInput({ placeholder: '请输入密码' })
        .width('80%')
        .type(InputType.Password)
        .margin({ top: 16 })
        .onChange((value: string) => { this.password = value; })

      Button('登录')
        .width('80%')
        .height(44)
        .backgroundColor('#4A90D9')
        .borderRadius(22)
        .margin({ top: 30 })
        .onClick(() => {
          this.handleLogin();
        })

      Row({ space: 20 }) {
        Text('注册新账号')
          .fontColor('#4A90D9')
          .onClick(() => {
            router.pushUrl({ url: 'pages/RegisterPage' });
          })
        Text('忘记密码')
          .fontColor('#999')
      }
      .margin({ top: 20 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#FFFFFF')
  }
}