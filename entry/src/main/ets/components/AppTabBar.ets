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
      this.tabItem($r('app.string.tab_hub'), 'hub', 'pages/GamePage')
      this.tabItem($r('app.string.tab_ask'), 'ask', 'pages/AiChatPage')
      this.tabItem($r('app.string.tab_career'), 'career', 'pages/HomePage')
      this.tabItem($r('app.string.tab_profile'), 'profile', 'pages/ProfilePage')
    }
    .width('100%')
    .height(56)
    .backgroundColor(Colors.BgCard)
    .border({ width: { top: 1 }, color: Colors.Divider })
  }

  @Builder
  tabItem(label: Resource, key: string, url: string) {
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
