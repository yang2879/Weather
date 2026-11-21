// RegisterPage.ets
import { promptAction, router } from '@kit.ArkUI';
import DatabaseHelper from '../database/DatabaseHelper';
import { common } from '@kit.AbilityKit';

@Entry
@Component
export  struct RegisterPage {
  @State account: string = '';
  @State password: string = '';
  @State confirmPwd: string = '';
  @State nickname: string = '';

  build() {
    Column({ space: 20 }) {
      Text('注册')
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .margin({ top: 60 })

      TextInput({ placeholder: '请输入账号' })
        .width('80%')
        .onChange((v: string) => { this.account = v })

      TextInput({ placeholder: '请输入昵称' })
        .width('80%')
        .onChange((v: string) => { this.nickname = v })

      TextInput({ placeholder: '请输入密码' })
        .width('80%')
        .type(InputType.Password)
        .onChange((v: string) => { this.password = v })

      TextInput({ placeholder: '请确认密码' })
        .width('80%')
        .type(InputType.Password)
        .onChange((v: string) => { this.confirmPwd = v })

      Button('注册')
        .width('80%')
        .height(44)
        .backgroundColor('#34C759')
        .onClick(async () => {
          // 注册逻辑后续实现
          router.back();
          if (this.password !== this.confirmPwd) {
            promptAction.showToast({ message: '两次密码输入不一致' });
            return;
          }

          const context = getContext(this) as common.UIAbilityContext;
          const dbHelper = DatabaseHelper.getInstance(context);

          try {
            // 检查账号是否已被注册
            const existingUser = await dbHelper.getUserByAccount(this.account);
            if (existingUser) {
              promptAction.showToast({ message: '该账号已被注册' });
              return;
            }

            // 注册新用户
            await dbHelper.registerUser({
              account: this.account,
              password: this.password,
              nickname: this.nickname || this.account, // 如果昵称为空，用账号代替
            });

            promptAction.showToast({ message: '注册成功，请登录' });
            router.back(); // 返回登录页
          } catch (error) {
            console.error('注册异常：' + error);
            promptAction.showToast({ message: '注册失败，请重试' });
          }
        })

      Text('已有账号？去登录')
        .fontColor('#007AFF')
        .onClick(() => {
          router.pushUrl({ url: 'pages/LoginPage' });
        })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#FFFFFF')
  }
}