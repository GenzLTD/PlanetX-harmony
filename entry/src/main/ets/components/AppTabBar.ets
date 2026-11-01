/**
 * 与小程序、iOS 相同的四个入口。当前页用 replaceUrl，避免 Tab 越点越深。
 */
import { router } from '@kit.ArkUI';
import { Colors, Typography } from '../theme';

@Component
export struct AppTabBar {
  @Prop current: string = 'hub';

  build() {
    Row() {
      this.tabItem('母舰', 'hub', 'pages/GamePage')
      this.tabItem('问答', 'ask', 'pages/AiChatPage')
      this.tabItem('求职', 'career', 'pages/HomePage')
      this.tabItem('我的', 'profile', 'pages/ProfilePage')
    }
    .width('100%')
    .height(56)
    .backgroundColor(Colors.BgCard)
    .border({ width: { top: 1 }, color: Colors.Divider })
  }

  @Builder
  tabItem(label: string, key: string, url: string) {
    Column() {
      Text(label)
        .fontSize(Typography.FontSmall)
        .fontWeight(this.current === key ? Typography.WeightBold : Typography.WeightNormal)
        .fontColor(this.current === key ? Colors.Brand : Colors.TextTertiary)
    }
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Center)
    .layoutWeight(1)
    .height('100%')
    .onClick(() => {
      if (this.current !== key) {
        router.replaceUrl({ url: url });
      }
    })
  }
}
